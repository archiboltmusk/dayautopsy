import AppKit
import Combine
import DayAutopsyCore
import Foundation
import SwiftUI

#if ENABLE_SWIFTDATA
import SwiftData
#endif

@MainActor
final class WorkspaceMonitor: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var currentAppName: String = "—"
    @Published var currentDomain: String = ""
    @Published var currentCategory: AttentionCategory = .neutralUtility
    @Published var focusSecondsToday: Int = 0
    @Published var driftSecondsToday: Int = 0
    @Published var escapeCountToday: Int = 0
    @Published var eventsToday: [AttentionEvent] = []
    @Published var activeBlueprint: ReferenceBlueprint = .medicalExamHighYield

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

    init() {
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

    private func tick() {
        let now = Date()
        let delta = max(1, Int(now.timeIntervalSince(lastTickDate).rounded()))
        lastTickDate = now

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            let bundleID = frontmost.bundleIdentifier ?? "unknown.bundle"
            let appName = frontmost.localizedName ?? bundleID
            let domain = BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID)
                ? (BrowserInspector.activeDomain(for: bundleID) ?? "")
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
        let domain = BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID)
            ? (BrowserInspector.activeDomain(for: bundleID) ?? "")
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

    private func loadTodayEvents() {
        let startOfDay = Calendar.current.startOfDay(for: Date())

        #if ENABLE_SWIFTDATA
        guard let modelContext else { return }
        let descriptor = FetchDescriptor<AttentionEvent>(
            predicate: #Predicate { $0.timestamp >= startOfDay },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )

        if let fetched = try? modelContext.fetch(descriptor) {
            eventsToday = fetched
            if let mostRecent = fetched.first {
                lastObservedCategory = mostRecent.category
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
            .filter { $0.timestamp >= startOfDay }
            .sorted { $0.timestamp > $1.timestamp }

        eventsToday = today
        if let mostRecent = today.first {
            lastObservedCategory = mostRecent.category
        }
        recalculateTotals()
        #endif
    }

    private func recalculateTotals() {
        var focus = 0
        var drift = 0
        var escapes = 0

        for event in eventsToday {
            switch event.category {
            case .deepFocus:
                focus += event.durationSeconds
            case .drift:
                drift += event.durationSeconds
            case .neutralUtility:
                break
            }
            if event.isEscapeFromFocus {
                escapes += 1
            }
        }

        focusSecondsToday = focus
        driftSecondsToday = drift
        escapeCountToday = escapes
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
