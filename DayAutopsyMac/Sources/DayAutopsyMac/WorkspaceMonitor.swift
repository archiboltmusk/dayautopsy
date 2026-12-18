import AppKit
import Combine
import DayAutopsyCore
import Foundation
import SwiftUI

#if ENABLE_SWIFTDATA
import SwiftData
#endif

struct HourlyAttentionBucket: Identifiable {
    let hour: Int
    var focusMinutes: Double
    var neutralMinutes: Double
    var driftMinutes: Double

    var id: Int { hour }
    var label: String { String(format: "%02d", hour) }
    var totalMinutes: Double { focusMinutes + neutralMinutes + driftMinutes }
}

struct AttentionTargetSummary: Identifiable {
    let key: String
    let displayName: String
    let detail: String
    let totalSeconds: Int
    let category: AttentionCategory

    var id: String { key }
}

struct CumulativePoint: Identifiable {
    let series: String
    let hour: Double
    let cumulativeHours: Double

    var id: String { "\(series)-\(hour)" }
}

@MainActor
final class WorkspaceMonitor: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var currentAppName: String = "—"
    @Published var currentDomain: String = ""
    @Published var currentCategory: AttentionCategory = .neutralUtility
    @Published var focusSecondsToday: Int = 0
    @Published var driftSecondsToday: Int = 0
    @Published var neutralSecondsToday: Int = 0
    @Published var escapeCountToday: Int = 0
    @Published var longestFocusStreakSeconds: Int = 0
    @Published var eventsToday: [AttentionEvent] = []
    @Published var activeBlueprint: ReferenceBlueprint = .medicalExamHighYield
    @Published private(set) var customOverrides: [String: String] = [:]

    let anchorAppNames: Set<String> = [
        "preview",
        "goodnotes",
        "anki",
        "obsidian"
    ]

    let anchorDomains: Set<String> = [
        "pubmed.ncbi.nlm.nih.gov",
        "radiopaedia.org",
        "osmosis.org",
        "amboss.com"
    ]

    let driftAppNames: Set<String> = [
        "instagram",
        "facebook",
        "twitter",
        "x",
        "reddit",
        "youtube",
        "tiktok"
    ]

    let driftDomains: Set<String> = [
        "instagram.com",
        "facebook.com",
        "x.com",
        "twitter.com",
        "reddit.com",
        "youtube.com"
    ]

    private let ignoredBundleIdentifiers: Set<String> = [
        "com.dayautopsy.mac"
    ]

    private let ignoredAppNames: Set<String> = [
        "dayautopsy",
        "dayautopsymac"
    ]

    private let overridesDefaultsKey = "dayautopsy.category.overrides"

    private var timer: Timer?
    private var appSwitchObserver: NSObjectProtocol?
    private var currentEvent: AttentionEvent?
    private var lastObservedCategory: AttentionCategory = .neutralUtility
    private var lastTickDate: Date = Date()
    private var ticksSinceSave: Int = 0

    #if ENABLE_SWIFTDATA
    private let modelContainer: ModelContainer?
    private let modelContext: ModelContext?
    #else
    private let storageURL: URL
    #endif

    var statusBadge: String {
        "● \(Self.formatCompactDuration(focusSecondsToday))  ○ \(Self.formatCompactDuration(driftSecondsToday))  ↗ \(escapeCountToday)"
    }

    var statusColor: Color {
        if !isRunning {
            return .secondary
        }
        switch currentCategory {
        case .deepFocus:
            return .green
        case .drift:
            return .red
        case .neutralUtility:
            return .orange
        }
    }

    var focusRatio: Double {
        let tracked = focusSecondsToday + driftSecondsToday
        guard tracked > 0 else { return 0 }
        return Double(focusSecondsToday) / Double(tracked)
    }

    var focusScore: Int {
        let tracked = focusSecondsToday + driftSecondsToday
        guard tracked > 0 else { return 0 }
        let ratioScore = focusRatio * 75.0
        let streakBonus = min(25.0, (Double(longestFocusStreakSeconds) / 3600.0) * 25.0)
        let escapePenalty = min(25.0, Double(escapeCountToday) * 3.0)
        let raw = ratioScore + streakBonus - escapePenalty
        return max(0, min(100, Int(raw.rounded())))
    }

    var focusScoreLabel: String {
        let tracked = focusSecondsToday + driftSecondsToday
        guard tracked > 0 else { return "Warming Up" }
        switch focusScore {
        case 80...100: return "Locked In"
        case 55...79: return "Solid Rhythm"
        case 30...54: return "Fragmented"
        default: return "High Drift"
        }
    }

    var expectedTwinFocusSecondsSoFar: Int {
        let nowHour = hourFraction(from: Date())
        let seconds = expectedTwinFocusHours(atHour: nowHour) * 3600.0
        return Int(seconds.rounded())
    }

    var twinDeltaMinutes: Int {
        (focusSecondsToday - expectedTwinFocusSecondsSoFar) / 60
    }

    var cumulativeSeries: [CumulativePoint] {
        var points: [CumulativePoint] = []
        let nowHour = max(6.0, min(24.0, hourFraction(from: Date())))

        // Reference Twin cumulative curve (06:00 -> 24:00)
        for step in stride(from: 6.0, through: 24.0, by: 0.5) {
            points.append(
                CumulativePoint(
                    series: "Reference Twin",
                    hour: step,
                    cumulativeHours: expectedTwinFocusHours(atHour: step)
                )
            )
        }

        // Actual live cumulative curve (06:00 -> now)
        let chronological = eventsToday.sorted { $0.timestamp < $1.timestamp }
        var runningFocusHours = 0.0
        var eventIndex = 0
        let sampleEnd = max(6.5, nowHour)

        for step in stride(from: 6.0, through: sampleEnd, by: 0.5) {
            while eventIndex < chronological.count {
                let ev = chronological[eventIndex]
                let evHour = hourFraction(from: ev.timestamp)
                if evHour <= step {
                    if ev.category == .deepFocus {
                        runningFocusHours += Double(ev.durationSeconds) / 3600.0
                    }
                    eventIndex += 1
                } else {
                    break
                }
            }
            points.append(
                CumulativePoint(
                    series: "Your Focus",
                    hour: step,
                    cumulativeHours: runningFocusHours
                )
            )
        }

        // Include exact current focus total at nowHour
        if nowHour > 6.0 {
            points.append(
                CumulativePoint(
                    series: "Your Focus",
                    hour: nowHour,
                    cumulativeHours: Double(focusSecondsToday) / 3600.0
                )
            )
        }

        return points
    }

    var hourlyBreakdown: [HourlyAttentionBucket] {
        var buckets = (6...23).map { HourlyAttentionBucket(hour: $0, focusMinutes: 0, neutralMinutes: 0, driftMinutes: 0) }
        let calendar = Calendar.current

        for event in eventsToday {
            let hour = calendar.component(.hour, from: event.timestamp)
            guard hour >= 6 && hour <= 23 else { continue }
            let idx = hour - 6
            let minutes = Double(event.durationSeconds) / 60.0
            switch event.category {
            case .deepFocus:
                buckets[idx].focusMinutes += minutes
            case .neutralUtility:
                buckets[idx].neutralMinutes += minutes
            case .drift:
                buckets[idx].driftMinutes += minutes
            }
        }

        return buckets
    }

    var topTargets: [AttentionTargetSummary] {
        var grouped: [String: (displayName: String, detail: String, seconds: Int, category: AttentionCategory)] = [:]

        for event in eventsToday {
            let key = overrideKey(appName: event.appName, domain: event.domainOrTitle)
            let displayName = event.domainOrTitle.isEmpty ? event.appName : event.domainOrTitle
            let detail = event.domainOrTitle.isEmpty ? "App" : event.appName
            if let existing = grouped[key] {
                grouped[key] = (
                    displayName: existing.displayName,
                    detail: existing.detail,
                    seconds: existing.seconds + event.durationSeconds,
                    category: event.category
                )
            } else {
                grouped[key] = (
                    displayName: displayName,
                    detail: detail,
                    seconds: event.durationSeconds,
                    category: event.category
                )
            }
        }

        return grouped
            .map { key, value in
                AttentionTargetSummary(
                    key: key,
                    displayName: value.displayName,
                    detail: value.detail,
                    totalSeconds: value.seconds,
                    category: value.category
                )
            }
            .sorted { $0.totalSeconds > $1.totalSeconds }
            .prefix(6)
            .map { $0 }
    }

    init() {
        if let saved = UserDefaults.standard.dictionary(forKey: overridesDefaultsKey) as? [String: String] {
            self.customOverrides = saved
        }

        #if ENABLE_SWIFTDATA
        let schema = Schema([AttentionEvent.self])
        if let container = try? ModelContainer(for: schema) {
            self.modelContainer = container
            self.modelContext = ModelContext(container)
        } else if let inMemory = try? ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
        ) {
            self.modelContainer = inMemory
            self.modelContext = ModelContext(inMemory)
        } else {
            self.modelContainer = nil
            self.modelContext = nil
        }
        #else
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = appSupport.appendingPathComponent("DayAutopsy", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.storageURL = folder.appendingPathComponent("events.json")
        #endif

        loadTodayEvents()
        start()
    }

    deinit {
        timer?.invalidate()
        if let observer = appSwitchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        lastTickDate = Date()

        appSwitchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            Task { @MainActor [weak self] in
                self?.captureApplication(app)
            }
        }

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            captureApplication(frontmost)
        }

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        timer?.invalidate()
        timer = nil

        if let observer = appSwitchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            appSwitchObserver = nil
        }

        persistEvents()
    }

    func toggleMonitoring() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    func setCategory(_ category: AttentionCategory, forKey key: String) {
        let normalizedKey = key.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        customOverrides[normalizedKey] = category.rawValue
        UserDefaults.standard.set(customOverrides, forKey: overridesDefaultsKey)

        // Re-classify existing events today immediately
        var previousCategory: AttentionCategory = .neutralUtility
        for event in eventsToday.sorted(by: { $0.timestamp < $1.timestamp }) {
            let newCategory = classify(appName: event.appName, domain: event.domainOrTitle)
            event.category = newCategory
            event.isEscapeFromFocus = (previousCategory == .deepFocus && newCategory == .drift)
            previousCategory = newCategory
        }

        if let current = currentEvent {
            currentCategory = current.category
            lastObservedCategory = current.category
        }

        recalculateTotals()
        persistEvents()
        objectWillChange.send()
    }

    func overrideKey(appName: String, domain: String) -> String {
        let normalizedDomain = domain.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if !normalizedDomain.isEmpty {
            return "domain:\(normalizedDomain)"
        }
        let normalizedApp = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return "app:\(normalizedApp)"
    }

    private func isSelfApp(bundleIdentifier: String, appName: String) -> Bool {
        if ignoredBundleIdentifiers.contains(bundleIdentifier.lowercased()) {
            return true
        }
        return ignoredAppNames.contains(appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func tick() {
        let now = Date()
        let delta = max(1, Int(now.timeIntervalSince(lastTickDate).rounded()))
        lastTickDate = now

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            let bundleID = frontmost.bundleIdentifier ?? "unknown.bundle"
            let appName = frontmost.localizedName ?? bundleID

            // Exclude DayAutopsy itself from telemetry logs
            if isSelfApp(bundleIdentifier: bundleID, appName: appName) {
                return
            }

            let domain = BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID, appName: appName)
                ? (BrowserInspector.activeDomainOrLabel(for: bundleID, appName: appName) ?? "")
                : ""

            if let event = currentEvent,
               event.bundleIdentifier == bundleID,
               event.domainOrTitle == domain {
                event.durationSeconds += delta
            } else {
                recordSwitch(bundleIdentifier: bundleID, appName: appName, domain: domain, at: now)
                currentEvent?.durationSeconds += delta
            }
        }

        recalculateTotals()

        ticksSinceSave += 1
        if ticksSinceSave >= 10 {
            ticksSinceSave = 0
            persistEvents()
        }
    }

    private func captureApplication(_ app: NSRunningApplication) {
        let bundleID = app.bundleIdentifier ?? "unknown.bundle"
        let appName = app.localizedName ?? bundleID

        // Exclude DayAutopsy itself from context switches
        if isSelfApp(bundleIdentifier: bundleID, appName: appName) {
            return
        }

        let domain = BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID, appName: appName)
            ? (BrowserInspector.activeDomainOrLabel(for: bundleID, appName: appName) ?? "")
            : ""

        if let current = currentEvent,
           current.bundleIdentifier == bundleID,
           current.domainOrTitle == domain {
            return
        }

        recordSwitch(bundleIdentifier: bundleID, appName: appName, domain: domain, at: Date())
    }

    private func recordSwitch(bundleIdentifier: String, appName: String, domain: String, at timestamp: Date) {
        let category = classify(appName: appName, domain: domain)
        let isEscape = (lastObservedCategory == .deepFocus && category == .drift)

        let event = AttentionEvent(
            timestamp: timestamp,
            bundleIdentifier: bundleIdentifier,
            appName: appName,
            domainOrTitle: domain,
            category: category,
            durationSeconds: 0,
            isEscapeFromFocus: isEscape
        )

        currentEvent = event
        currentAppName = appName
        currentDomain = domain
        currentCategory = category
        lastObservedCategory = category

        eventsToday.insert(event, at: 0)
        #if ENABLE_SWIFTDATA
        modelContext?.insert(event)
        #endif
        persistEvents()
        recalculateTotals()
    }

    func classify(appName: String, domain: String) -> AttentionCategory {
        let normalizedApp = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedDomain = domain.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // User one-click overrides take highest priority
        if !normalizedDomain.isEmpty,
           let raw = customOverrides["domain:\(normalizedDomain)"],
           let override = AttentionCategory(rawValue: raw) {
            return override
        }
        if let raw = customOverrides["app:\(normalizedApp)"],
           let override = AttentionCategory(rawValue: raw) {
            return override
        }

        if !normalizedDomain.isEmpty {
            if anchorDomains.contains(where: { matchesDomain(normalizedDomain, target: $0) }) {
                return .deepFocus
            }
            if driftDomains.contains(where: { matchesDomain(normalizedDomain, target: $0) }) {
                return .drift
            }
        }

        if anchorAppNames.contains(normalizedApp) {
            return .deepFocus
        }

        if driftAppNames.contains(normalizedApp) {
            return .drift
        }

        return .neutralUtility
    }

    private func matchesDomain(_ candidate: String, target: String) -> Bool {
        candidate == target || candidate.hasSuffix(".\(target)")
    }

    private func expectedTwinFocusHours(atHour hour: Double) -> Double {
        var total = 0.0
        for block in activeBlueprint.blocks where block.category == .deepFocus {
            if hour <= block.startHour { continue }
            let overlapEnd = min(hour, block.endHour)
            if overlapEnd > block.startHour {
                total += (overlapEnd - block.startHour)
            }
        }
        return total
    }

    private func hourFraction(from date: Date) -> Double {
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hour = Double(components.hour ?? 0)
        let minute = Double(components.minute ?? 0) / 60.0
        let second = Double(components.second ?? 0) / 3600.0
        return hour + minute + second
    }

    private func loadTodayEvents() {
        let startOfDay = Calendar.current.startOfDay(for: Date())

        #if ENABLE_SWIFTDATA
        guard let modelContext else { return }
        let descriptor = FetchDescriptor<AttentionEvent>(
            predicate: #Predicate { $0.timestamp >= startOfDay },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )

        if let fetched = try? modelContext.fetch(descriptor) {
            eventsToday = fetched.filter { !isSelfApp(bundleIdentifier: $0.bundleIdentifier, appName: $0.appName) }
            if let mostRecent = eventsToday.first {
                lastObservedCategory = mostRecent.category
                currentAppName = mostRecent.appName
                currentDomain = mostRecent.domainOrTitle
                currentCategory = mostRecent.category
            }
            recalculateTotals()
        }
        #else
        guard let data = try? Data(contentsOf: storageURL) else {
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode([AttentionEvent].self, from: data) else {
            return
        }

        let today = decoded
            .filter { $0.timestamp >= startOfDay && !isSelfApp(bundleIdentifier: $0.bundleIdentifier, appName: $0.appName) }
            .sorted { $0.timestamp > $1.timestamp }

        eventsToday = today
        if let mostRecent = today.first {
            lastObservedCategory = mostRecent.category
            currentAppName = mostRecent.appName
            currentDomain = mostRecent.domainOrTitle
            currentCategory = mostRecent.category
        }
        recalculateTotals()
        #endif
    }

    private func recalculateTotals() {
        var focus = 0
        var drift = 0
        var neutral = 0
        var escapes = 0
        var currentStreak = 0
        var bestStreak = 0

        for event in eventsToday.sorted(by: { $0.timestamp < $1.timestamp }) {
            switch event.category {
            case .deepFocus:
                focus += event.durationSeconds
                currentStreak += event.durationSeconds
                if currentStreak > bestStreak {
                    bestStreak = currentStreak
                }
            case .drift:
                drift += event.durationSeconds
                currentStreak = 0
            case .neutralUtility:
                neutral += event.durationSeconds
                if event.durationSeconds > 120 {
                    currentStreak = 0
                }
            }
            if event.isEscapeFromFocus {
                escapes += 1
            }
        }

        focusSecondsToday = focus
        driftSecondsToday = drift
        neutralSecondsToday = neutral
        escapeCountToday = escapes
        longestFocusStreakSeconds = bestStreak
    }

    private func persistEvents() {
        #if ENABLE_SWIFTDATA
        try? modelContext?.save()
        #else
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(eventsToday) {
            try? data.write(to: storageURL, options: .atomic)
        }
        #endif
    }

    static func formatCompactDuration(_ totalSeconds: Int) -> String {
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        if hours > 0 {
            return "\(hours)h\(String(format: "%02d", minutes))m"
        }
        return "\(minutes)m"
    }

    static func formatDetailedDuration(_ totalSeconds: Int) -> String {
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        }
        return "\(seconds)s"
    }
}
