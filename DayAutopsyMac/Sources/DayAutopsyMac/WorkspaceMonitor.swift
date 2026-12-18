import AppKit
import Combine
import CoreGraphics
import DayAutopsyCore
import Foundation
import SwiftUI

#if ENABLE_SWIFTDATA
import SwiftData
#endif

enum HistoryRange: String, CaseIterable, Identifiable {
    case today = "Today"
    case yesterday = "Yesterday"
    case last7Days = "7 Days"

    var id: String { rawValue }
}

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
    @Published var isIdle: Bool = false
    @Published var idleSeconds: Int = 0
    @Published var currentAppName: String = "—"
    @Published var currentDomain: String = ""
    @Published var currentCategory: AttentionCategory = .neutralUtility
    @Published var focusSecondsToday: Int = 0
    @Published var driftSecondsToday: Int = 0
    @Published var neutralSecondsToday: Int = 0
    @Published var escapeCountToday: Int = 0
    @Published var longestFocusStreakSeconds: Int = 0
    @Published var selectedRange: HistoryRange = .today
    @Published private(set) var allEvents: [AttentionEvent] = []
    @Published var eventsToday: [AttentionEvent] = []
    @Published var activeBlueprint: ReferenceBlueprint = .medicalExamHighYield
    @Published private(set) var customOverrides: [String: String] = [:]

    let idleThresholdSeconds: TimeInterval = 120.0

    let anchorAppNames: Set<String> = [
        "preview",
        "goodnotes",
        "anki",
        "obsidian"
    ]

    let anchorDomains: Set<String> = [
        // International / reference
        "pubmed.ncbi.nlm.nih.gov",
        "radiopaedia.org",
        "osmosis.org",
        "amboss.com",
        // Indian NEET-PG / INI-CET platforms
        "marrow.com",
        "prepladder.com",
        "cerebellumacademy.com",
        "damsdelhi.com",
        "doctutorials.com"
    ]

    let driftAppNames: Set<String> = [
        "instagram",
        "facebook",
        "twitter",
        "x",
        "reddit",
        "youtube",
        "tiktok",
        "telegram"
    ]

    let driftDomains: Set<String> = [
        "instagram.com",
        "facebook.com",
        "x.com",
        "twitter.com",
        "reddit.com",
        "youtube.com",
        "web.telegram.org"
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

    // MARK: - Menu Bar Readouts (Always Today)

    var statusBadge: String {
        let base = "● \(Self.formatCompactDuration(focusSecondsToday))  ○ \(Self.formatCompactDuration(driftSecondsToday))  ↗ \(escapeCountToday)"
        return isIdle ? "\(base)  AFK" : base
    }

    var statusColor: Color {
        if !isRunning || isIdle {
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

    // MARK: - Range-Filtered Analytics

    var selectedEvents: [AttentionEvent] {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())

        switch selectedRange {
        case .today:
            return allEvents.filter { $0.timestamp >= startOfToday }
        case .yesterday:
            guard let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) else {
                return []
            }
            return allEvents.filter { $0.timestamp >= startOfYesterday && $0.timestamp < startOfToday }
        case .last7Days:
            guard let startOfWindow = calendar.date(byAdding: .day, value: -6, to: startOfToday) else {
                return allEvents
            }
            return allEvents.filter { $0.timestamp >= startOfWindow }
        }
    }

    var selectedStats: (focusSeconds: Int, driftSeconds: Int, neutralSeconds: Int, escapes: Int, bestStreakSeconds: Int) {
        Self.computeStats(for: selectedEvents)
    }

    var selectedFocusRatio: Double {
        let stats = selectedStats
        let tracked = stats.focusSeconds + stats.driftSeconds
        guard tracked > 0 else { return 0 }
        return Double(stats.focusSeconds) / Double(tracked)
    }

    var selectedFocusScore: Int {
        let stats = selectedStats
        let tracked = stats.focusSeconds + stats.driftSeconds
        guard tracked > 0 else { return 0 }
        let ratioScore = selectedFocusRatio * 75.0
        let streakBonus = min(25.0, (Double(stats.bestStreakSeconds) / 3600.0) * 25.0)
        let escapePenalty = min(25.0, Double(stats.escapes) * (selectedRange == .last7Days ? 0.8 : 3.0))
        let raw = ratioScore + streakBonus - escapePenalty
        return max(0, min(100, Int(raw.rounded())))
    }

    var selectedFocusScoreLabel: String {
        let stats = selectedStats
        let tracked = stats.focusSeconds + stats.driftSeconds
        guard tracked > 0 else { return "Warming Up" }
        switch selectedFocusScore {
        case 80...100: return "Locked In"
        case 55...79: return "Solid Rhythm"
        case 30...54: return "Fragmented"
        default: return "High Drift"
        }
    }

    var selectedTargetHours: Double {
        selectedRange == .last7Days
            ? activeBlueprint.totalFocusHours * 7.0
            : activeBlueprint.totalFocusHours
    }

    var twinDeltaMinutes: Int {
        let actualFocus = selectedStats.focusSeconds
        let expectedHours: Double
        switch selectedRange {
        case .today:
            expectedHours = expectedTwinFocusHours(atHour: hourFraction(from: Date()))
        case .yesterday:
            expectedHours = activeBlueprint.totalFocusHours
        case .last7Days:
            expectedHours = activeBlueprint.totalFocusHours * 6.0 + expectedTwinFocusHours(atHour: hourFraction(from: Date()))
        }
        return (actualFocus - Int((expectedHours * 3600.0).rounded())) / 60
    }

    var cumulativeSeries: [CumulativePoint] {
        var points: [CumulativePoint] = []
        let isToday = (selectedRange == .today)
        let is7Days = (selectedRange == .last7Days)
        let dayDivisor = is7Days ? 7.0 : 1.0
        let sampleEnd = isToday ? max(6.5, min(24.0, hourFraction(from: Date()))) : 24.0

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

        // Actual cumulative focus curve (for 7 Days, normalized as daily average per hour slot)
        let chronological = selectedEvents.sorted { $0.timestamp < $1.timestamp }
        var runningFocusHours = 0.0

        for step in stride(from: 6.0, through: sampleEnd, by: 0.5) {
            var bucketFocus = 0.0
            for ev in chronological where ev.category == .deepFocus {
                let evHour = hourFraction(from: ev.timestamp)
                if evHour <= step {
                    bucketFocus += Double(ev.durationSeconds) / 3600.0
                }
            }
            runningFocusHours = bucketFocus / dayDivisor
            points.append(
                CumulativePoint(
                    series: "Your Focus",
                    hour: step,
                    cumulativeHours: runningFocusHours
                )
            )
        }

        if isToday && sampleEnd > 6.0 {
            points.append(
                CumulativePoint(
                    series: "Your Focus",
                    hour: sampleEnd,
                    cumulativeHours: Double(selectedStats.focusSeconds) / 3600.0
                )
            )
        }

        return points
    }

    var hourlyBreakdown: [HourlyAttentionBucket] {
        var buckets = (6...23).map { HourlyAttentionBucket(hour: $0, focusMinutes: 0, neutralMinutes: 0, driftMinutes: 0) }
        let calendar = Calendar.current

        for event in selectedEvents {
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

        for event in selectedEvents {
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

        loadEvents()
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
        isIdle = false
        idleSeconds = 0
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

        var previousCategory: AttentionCategory = .neutralUtility
        for event in allEvents.sorted(by: { $0.timestamp < $1.timestamp }) {
            let newCategory = classify(appName: event.appName, domain: event.domainOrTitle)
            event.category = newCategory
            event.isEscapeFromFocus = (previousCategory == .deepFocus && newCategory == .drift)
            previousCategory = newCategory
        }

        if let current = currentEvent {
            currentCategory = current.category
            lastObservedCategory = current.category
        }

        refreshTodayTotals()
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

    /// Returns seconds since last keyboard, mouse, or trackpad input across the session.
    static func systemIdleSeconds() -> TimeInterval {
        guard let anyEvent = CGEventType(rawValue: ~0) else {
            return 0
        }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyEvent)
    }

    private func tick() {
        let now = Date()
        let delta = max(1, Int(now.timeIntervalSince(lastTickDate).rounded()))
        lastTickDate = now

        // Pause Focus/Drift accumulation when user is idle/AFK >= 2 minutes
        let idle = Self.systemIdleSeconds()
        idleSeconds = Int(idle.rounded())
        if idle >= idleThresholdSeconds {
            isIdle = true
            return
        } else if isIdle {
            isIdle = false
        }

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            let bundleID = frontmost.bundleIdentifier ?? "unknown.bundle"
            let appName = frontmost.localizedName ?? bundleID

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

        refreshTodayTotals()

        ticksSinceSave += 1
        if ticksSinceSave >= 10 {
            ticksSinceSave = 0
            persistEvents()
        }
    }

    private func captureApplication(_ app: NSRunningApplication) {
        let bundleID = app.bundleIdentifier ?? "unknown.bundle"
        let appName = app.localizedName ?? bundleID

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

        allEvents.insert(event, at: 0)
        #if ENABLE_SWIFTDATA
        modelContext?.insert(event)
        #endif
        persistEvents()
        refreshTodayTotals()
    }

    func classify(appName: String, domain: String) -> AttentionCategory {
        let normalizedApp = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedDomain = domain.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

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

    private func loadEvents() {
        let retentionStart = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()

        #if ENABLE_SWIFTDATA
        guard let modelContext else { return }
        let descriptor = FetchDescriptor<AttentionEvent>(
            predicate: #Predicate { $0.timestamp >= retentionStart },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )

        if let fetched = try? modelContext.fetch(descriptor) {
            allEvents = fetched.filter { !isSelfApp(bundleIdentifier: $0.bundleIdentifier, appName: $0.appName) }
            if let mostRecent = allEvents.first {
                lastObservedCategory = mostRecent.category
                currentAppName = mostRecent.appName
                currentDomain = mostRecent.domainOrTitle
                currentCategory = mostRecent.category
            }
            refreshTodayTotals()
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

        allEvents = decoded
            .filter { $0.timestamp >= retentionStart && !isSelfApp(bundleIdentifier: $0.bundleIdentifier, appName: $0.appName) }
            .sorted { $0.timestamp > $1.timestamp }

        if let mostRecent = allEvents.first {
            lastObservedCategory = mostRecent.category
            currentAppName = mostRecent.appName
            currentDomain = mostRecent.domainOrTitle
            currentCategory = mostRecent.category
        }
        refreshTodayTotals()
        #endif
    }

    private func refreshTodayTotals() {
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let today = allEvents.filter { $0.timestamp >= startOfDay }
        eventsToday = today

        let stats = Self.computeStats(for: today)
        focusSecondsToday = stats.focusSeconds
        driftSecondsToday = stats.driftSeconds
        neutralSecondsToday = stats.neutralSeconds
        escapeCountToday = stats.escapes
        longestFocusStreakSeconds = stats.bestStreakSeconds
    }

    private static func computeStats(for events: [AttentionEvent]) -> (focusSeconds: Int, driftSeconds: Int, neutralSeconds: Int, escapes: Int, bestStreakSeconds: Int) {
        var focus = 0
        var drift = 0
        var neutral = 0
        var escapes = 0
        var currentStreak = 0
        var bestStreak = 0

        for event in events.sorted(by: { $0.timestamp < $1.timestamp }) {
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

        return (focus, drift, neutral, escapes, bestStreak)
    }

    private func persistEvents() {
        #if ENABLE_SWIFTDATA
        try? modelContext?.save()
        #else
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(allEvents) {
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
