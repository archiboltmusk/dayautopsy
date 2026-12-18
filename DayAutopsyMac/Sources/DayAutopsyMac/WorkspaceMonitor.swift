import AppKit
import Combine
import CoreGraphics
import DayAutopsyCore
import Foundation
import ServiceManagement
import SwiftUI

#if ENABLE_SWIFTDATA
import SwiftData
#endif

enum DashboardTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case timeline = "Timeline"
    case insights = "Insights"
    case inbox = "Inbox & Rules"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .today: return "circle.circle"
        case .timeline: return "list.bullet.below.rectangle"
        case .insights: return "chart.xyaxis.line"
        case .inbox: return "tray.full"
        }
    }
}

enum HistoryRange: String, CaseIterable, Identifiable {
    case today = "Today"
    case yesterday = "Yesterday"
    case last7Days = "7 Days"

    var id: String { rawValue }
}

enum TimelineFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case focus = "Focus"
    case drift = "Drift"
    case escapes = "Escapes"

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
    @Published var selectedTab: DashboardTab = .today
    @Published var currentBundleID: String = ""
    @Published var currentAppName: String = "—"
    @Published var currentDomain: String = ""
    @Published var currentTitle: String = ""
    @Published var currentCategory: AttentionCategory = .neutralUtility
    @Published var focusSecondsToday: Int = 0
    @Published var driftSecondsToday: Int = 0
    @Published var neutralSecondsToday: Int = 0
    @Published var escapeCountToday: Int = 0
    @Published var longestFocusStreakSeconds: Int = 0
    @Published var continuousDriftSeconds: Int = 0
    @Published var showDriftBanner: Bool = false
    @Published var recoveryRemainingSeconds: Int = 0
    @Published var recoveryCompletedToday: Int = 0
    @Published var lastFocusApp: (bundleID: String, appName: String)? = nil
    @Published var selectedRange: HistoryRange = .today
    @Published private(set) var allEvents: [AttentionEvent] = []
    @Published var eventsToday: [AttentionEvent] = []
    @Published var activeBlueprint: ReferenceBlueprint = .medicalExamHighYield
    @Published private(set) var customOverrides: [String: String] = [:]
    @Published private(set) var customKeywords: [String] = []
    @Published var keywordDraft: String = ""
    @Published var launchAtLoginEnabled: Bool = false
    @Published var launchAtLoginError: String? = nil
    @Published var showDeleteConfirmation: Bool = false
    @Published var timelineFilter: TimelineFilter = .all
    @Published var timelineDisplayLimit: Int = 50
    @Published var automationPermissionDenied: Bool = false
    @Published var selectedTwinBlockID: UUID? = nil
    @Published var studyStack: StudyStack = .universal

    // Bio-physics, psychology & biohack state (100% local UserDefaults)
    @Published var currentFocusMomentum: Double = 0.0
    @Published var currentFocusRunSeconds: Int = 0
    @Published var eyeBreakPulse: Bool = false
    @Published var lastLockedMilestoneLabel: String? = nil
    @Published var postureCueText: String? = nil
    @Published var nextOpenLoop: String = ""
    @Published var ifThenAnchor: String = ""
    @Published var acousticCuesEnabled: Bool = true
    @Published var sleepDebtGateEnabled: Bool = false
    @Published var coachingNotificationsEnabled: Bool = false
    @Published var coachingCadence: CoachingCadence = .coach

    // Indian medical prep state (100% local UserDefaults)
    @Published private(set) var subjectLastTouched: [String: Date] = [:]
    @Published private(set) var mcqHistory: [String: Int] = [:]
    @Published var dailyMcqGoal: Int = 100
    @Published private(set) var grandTests: [GrandTestEntry] = []
    @Published var gtCorrectsDraft: String = ""
    @Published var gtWeakSubject1: MedicalSubject = .medicine
    @Published var gtWeakSubject2: MedicalSubject = .surgery
    @Published var gtWeakSubject3: MedicalSubject = .pathology

    // User preferences (persisted in UserDefaults)
    @Published var mirrorModeEnabled: Bool {
        didSet { UserDefaults.standard.set(mirrorModeEnabled, forKey: mirrorModeDefaultsKey) }
    }
    @Published var sortChronological: Bool {
        didSet { UserDefaults.standard.set(sortChronological, forKey: sortChronologicalDefaultsKey) }
    }
    @Published var driftNudgeEnabled: Bool {
        didSet {
            UserDefaults.standard.set(driftNudgeEnabled, forKey: driftNudgeDefaultsKey)
            if !driftNudgeEnabled { showDriftBanner = false }
        }
    }
    @Published var receiptHideAppNames: Bool {
        didSet { UserDefaults.standard.set(receiptHideAppNames, forKey: receiptPrivacyDefaultsKey) }
    }

    let idleThresholdSeconds: TimeInterval = 120.0
    let driftNudgeThresholdSeconds: Int = 600 // 10 minutes continuous drift

    let anchorAppNames: Set<String> = [
        "preview",
        "goodnotes",
        "notability",
        "pdf expert",
        "skim",
        "anki",
        "obsidian",
        "notion",
        "books"
    ]

    let anchorDomains: Set<String> = [
        // International / reference
        "pubmed.ncbi.nlm.nih.gov",
        "radiopaedia.org",
        "osmosis.org",
        "amboss.com",
        "uworld.com",
        "sketchy.com",
        "pathoma.com",
        "ankiweb.net",
        // Indian NEET-PG / INI-CET platforms
        "marrow.com",
        "prepladder.com",
        "cerebellumacademy.com",
        "damsdelhi.com",
        "doctutorials.com",
        "reflexprep.com"
    ]

    /// Domains where tab title determines whether the session is Focus (e.g., medical lecture) or Drift.
    let contextAwareDomains: Set<String> = [
        "youtube.com",
        "youtu.be",
        "m.youtube.com"
    ]

    /// Keywords in tab titles that promote a context-aware site (like YouTube) from Drift to Deep Focus.
    let focusTitleKeywords: [String] = [
        "marrow", "prepladder", "cerebellum", "dams", "doctutorials", "reflex", "btr",
        "anki", "mangomedic", "i_anki", "panacea", "neet", "ini-cet", "inicet", "rapid revision",
        "pathology", "pharmacology", "microbiology", "anatomy", "physiology",
        "biochemistry", "medicine", "surgery", "pediatrics", "paediatrics",
        "obg", "gynecology", "obstetrics", "radiology", "psychiatry",
        "dermatology", "psm", "community medicine", "fmt", "forensic",
        "ent", "ophthalmology", "orthopedics", "orthopaedics", "anesthesia",
        "anaesthesia", "qbank", "grand test", "pyq", "mcq", "lecture", "custom module",
        "error book", "mistake notebook", "zainab vora",
        "usmle", "first aid", "sketchy", "pathoma", "boards and beyond",
        "ninja nerd", "osmosis", "armando", "clinical case", "ecg"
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
    private let keywordsDefaultsKey = "dayautopsy.study.keywords"
    private let subjectLastTouchedKey = "dayautopsy.medical.subjectLastTouched"
    private let mcqHistoryKey = "dayautopsy.medical.mcqHistory"
    private let mcqGoalKey = "dayautopsy.medical.mcqGoal"
    private let grandTestsKey = "dayautopsy.medical.grandTests"
    private let blueprintDefaultsKey = "dayautopsy.blueprint.name"
    private let studyStackDefaultsKey = "dayautopsy.study.stack"
    private let openLoopDefaultsKey = "dayautopsy.bio.openLoop"
    private let ifThenDefaultsKey = "dayautopsy.bio.ifThen"
    private let acousticCuesDefaultsKey = "dayautopsy.bio.acousticCues"
    private let sleepDebtGateDefaultsKey = "dayautopsy.bio.sleepDebtGate"
    private let coachingEnabledDefaultsKey = "dayautopsy.coaching.enabled"
    private let coachingCadenceDefaultsKey = "dayautopsy.coaching.cadence"
    private let mirrorModeDefaultsKey = "dayautopsy.ui.mirrorMode"
    private let sortChronologicalDefaultsKey = "dayautopsy.ui.sortChronological"
    private let driftNudgeDefaultsKey = "dayautopsy.nudge.enabled"
    private let receiptPrivacyDefaultsKey = "dayautopsy.receipt.hideApps"

    private var timer: Timer?
    private var appSwitchObserver: NSObjectProtocol?
    private var currentEvent: AttentionEvent?
    private var lastObservedCategory: AttentionCategory = .neutralUtility
    private var lastTickDate: Date = Date()
    private var ticksSinceSave: Int = 0
    private var driftNudgeSnoozedUntil: Date = .distantPast
    private var continuousScreenFocusSeconds: Int = 0
    private var eyePulseRemainingSeconds: Int = 0
    private var lastNeutralLookupSeconds: Int = 0
    private var reached90mMilestone: Bool = false
    private var cachedBrowserBundleID: String = ""
    private var cachedBrowserContext: BrowserContextResult = .empty
    private var lastBrowserPollDate: Date = .distantPast
    private var isBrowserPollInFlight: Bool = false
    private var subjectFocusAccumulator: [String: Int] = [:]
    private let browserPollIntervalSeconds: TimeInterval = 4.0
    private let focusIdleThresholdSeconds: TimeInterval = 600.0 // 10m for hands-free lectures/reading

    #if ENABLE_SWIFTDATA
    private let modelContainer: ModelContainer?
    private let modelContext: ModelContext?
    #else
    private let storageURL: URL
    #endif

    // MARK: - Palette helpers (respects Mirror Mode)

    var driftColor: Color {
        mirrorModeEnabled ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
    }

    var driftTitle: String {
        mirrorModeEnabled ? "Off-Track Time" : "Drift Time"
    }

    var escapeTitle: String {
        mirrorModeEnabled ? "Context Shifts" : "Attention Escapes"
    }

    // MARK: - Menu Bar Readouts (Always Today)

    var protocolBrief: ProtocolBrief {
        RecoveryProtocolEngine.evaluate(monitor: self)
    }

    var statusBadge: String {
        if !isRunning {
            return "○ Paused"
        }
        if isIdle {
            return "● AFK · \(Self.formatCompactDuration(focusSecondsToday))"
        }
        if recoveryRemainingSeconds > 0 {
            let m = recoveryRemainingSeconds / 60
            let s = recoveryRemainingSeconds % 60
            return String(format: "● %02d:%02d · Recovery", m, s)
        }
        let targetRaw = currentDomain.isEmpty ? currentAppName : currentDomain
        let shortTarget = Self.shortLabel(targetRaw)
        return "● \(selectedFocusScore)% · \(shortTarget)"
    }

    var statusColor: Color {
        if !isRunning || isIdle {
            return .secondary
        }
        switch currentCategory {
        case .deepFocus:
            return .green
        case .drift:
            return driftColor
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

    var sortedDisplayedEvents: [AttentionEvent] {
        if sortChronological {
            return selectedEvents.sorted { $0.timestamp < $1.timestamp }
        }
        return selectedEvents.sorted { $0.timestamp > $1.timestamp }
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
        if mirrorModeEnabled {
            switch selectedFocusScore {
            case 80...100: return "Steady"
            case 55...79: return "Balanced"
            case 30...54: return "Scattered"
            default: return "Observing"
            }
        }
        switch selectedFocusScore {
        case 80...100: return "Locked In"
        case 55...79: return "Solid Rhythm"
        case 30...54: return "Fragmented"
        default: return "High Drift"
        }
    }

    var selectedTargetHours: Double {
        let base = selectedRange == .last7Days
            ? activeBlueprint.totalFocusHours * 7.0
            : activeBlueprint.totalFocusHours
        if selectedRange == .today {
            let lateMin = BioPhysicsEngine.detectedLateNightMinutes(in: allEvents)
            return base * BioPhysicsEngine.sleepAdjustedScale(lateNightMinutes: lateMin, gateEnabled: sleepDebtGateEnabled)
        }
        return base
    }

    var twinDeltaMinutes: Int {
        let actualFocus = selectedStats.focusSeconds
        let expectedHours: Double
        switch selectedRange {
        case .today:
            let lateMin = BioPhysicsEngine.detectedLateNightMinutes(in: allEvents)
            let scale = BioPhysicsEngine.sleepAdjustedScale(lateNightMinutes: lateMin, gateEnabled: sleepDebtGateEnabled)
            expectedHours = expectedTwinFocusHours(atHour: hourFraction(from: Date())) * scale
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
        groupedTargets(from: selectedEvents)
            .prefix(6)
            .map { $0 }
    }

    var filteredTimelineEvents: [AttentionEvent] {
        switch timelineFilter {
        case .all:
            return sortedDisplayedEvents
        case .focus:
            return sortedDisplayedEvents.filter { $0.category == .deepFocus }
        case .drift:
            return sortedDisplayedEvents.filter { $0.category == .drift }
        case .escapes:
            return sortedDisplayedEvents.filter { $0.isEscapeFromFocus }
        }
    }

    /// Rize-style inbox: uncategorized apps/domains (.neutralUtility) that haven't been manually tagged yet.
    var uncategorizedTargets: [AttentionTargetSummary] {
        let nonOffline = selectedEvents.filter { $0.bundleIdentifier != "com.dayautopsy.offline" }
        return groupedTargets(from: nonOffline)
            .filter { target in
                target.category == .neutralUtility
                    && customOverrides[target.key] == nil
                    && target.totalSeconds >= 10
            }
            .prefix(5)
            .map { $0 }
    }

    private func groupedTargets(from events: [AttentionEvent]) -> [AttentionTargetSummary] {
        var grouped: [String: (displayName: String, detail: String, seconds: Int, category: AttentionCategory)] = [:]

        for event in events {
            let key = overrideKey(appName: event.appName, domain: event.domainOrTitle)
            let displayName = event.domainOrTitle.isEmpty ? event.appName : normalizedDomainRoot(event.domainOrTitle)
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
    }

    init() {
        let defaults = UserDefaults.standard
        if let saved = defaults.dictionary(forKey: overridesDefaultsKey) as? [String: String] {
            self.customOverrides = saved
        }
        if let savedKeywords = defaults.stringArray(forKey: keywordsDefaultsKey) {
            self.customKeywords = savedKeywords
        }
        if let savedSubjectsData = defaults.data(forKey: subjectLastTouchedKey),
           let decodedSubjects = try? JSONDecoder().decode([String: Date].self, from: savedSubjectsData) {
            self.subjectLastTouched = decodedSubjects
        }
        if let savedMcqHistory = defaults.dictionary(forKey: mcqHistoryKey) as? [String: Int] {
            self.mcqHistory = savedMcqHistory
        }
        let savedGoal = defaults.integer(forKey: mcqGoalKey)
        if savedGoal > 0 {
            self.dailyMcqGoal = savedGoal
        }
        if let savedGTData = defaults.data(forKey: grandTestsKey),
           let decodedGTs = try? JSONDecoder().decode([GrandTestEntry].self, from: savedGTData) {
            self.grandTests = decodedGTs
        }
        if #available(macOS 13.0, *) {
            self.launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
        }
        self.mirrorModeEnabled = defaults.bool(forKey: mirrorModeDefaultsKey)
        self.sortChronological = defaults.bool(forKey: sortChronologicalDefaultsKey)
        self.driftNudgeEnabled = defaults.object(forKey: driftNudgeDefaultsKey) == nil
            ? true
            : defaults.bool(forKey: driftNudgeDefaultsKey)
        self.receiptHideAppNames = defaults.bool(forKey: receiptPrivacyDefaultsKey)
        if let savedBlueprint = defaults.string(forKey: blueprintDefaultsKey),
           let matched = ReferenceBlueprint.allPresets.first(where: { $0.name == savedBlueprint }) {
            self.activeBlueprint = matched
        }
        if let savedStack = defaults.string(forKey: studyStackDefaultsKey),
           let matchedStack = StudyStack(rawValue: savedStack) {
            self.studyStack = matchedStack
        }
        self.nextOpenLoop = defaults.string(forKey: openLoopDefaultsKey) ?? ""
        self.ifThenAnchor = defaults.string(forKey: ifThenDefaultsKey) ?? ""
        self.acousticCuesEnabled = defaults.object(forKey: acousticCuesDefaultsKey) == nil
            ? true
            : defaults.bool(forKey: acousticCuesDefaultsKey)
        self.sleepDebtGateEnabled = defaults.bool(forKey: sleepDebtGateDefaultsKey)
        self.coachingNotificationsEnabled = defaults.bool(forKey: coachingEnabledDefaultsKey)
        if let rawCadence = defaults.string(forKey: coachingCadenceDefaultsKey),
           let parsedCadence = CoachingCadence(rawValue: rawCadence) {
            self.coachingCadence = parsedCadence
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
        CoachingNotificationEngine.shared.configure(monitor: self)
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
        continuousDriftSeconds = 0
        showDriftBanner = false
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

    func snoozeDriftNudge(minutes: Int = 15) {
        driftNudgeSnoozedUntil = Date().addingTimeInterval(TimeInterval(minutes * 60))
        showDriftBanner = false
    }

    func startRecoveryBlock(minutes: Int = 25, switchToAnchor: Bool = true) {
        recoveryRemainingSeconds = max(60, minutes * 60)
        showDriftBanner = false
        continuousDriftSeconds = 0
        BioPhysicsEngine.playCue(.blockStart, enabled: acousticCuesEnabled)

        if switchToAnchor, let anchor = lastFocusApp,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: anchor.bundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in }
        }
    }

    func cancelRecoveryBlock() {
        recoveryRemainingSeconds = 0
    }

    func selectBlueprint(_ blueprint: ReferenceBlueprint) {
        activeBlueprint = blueprint
        UserDefaults.standard.set(blueprint.name, forKey: blueprintDefaultsKey)
        objectWillChange.send()
    }

    func selectStudyStack(_ stack: StudyStack) {
        studyStack = stack
        UserDefaults.standard.set(stack.rawValue, forKey: studyStackDefaultsKey)
        objectWillChange.send()
    }

    func saveBioAnchors() {
        let defaults = UserDefaults.standard
        defaults.set(nextOpenLoop.trimmingCharacters(in: .whitespacesAndNewlines), forKey: openLoopDefaultsKey)
        defaults.set(ifThenAnchor.trimmingCharacters(in: .whitespacesAndNewlines), forKey: ifThenDefaultsKey)
    }

    func toggleSleepDebtGate() {
        sleepDebtGateEnabled.toggle()
        UserDefaults.standard.set(sleepDebtGateEnabled, forKey: sleepDebtGateDefaultsKey)
        objectWillChange.send()
    }

    func setCoachingNotificationsEnabled(_ enabled: Bool) {
        if enabled {
            CoachingNotificationEngine.shared.requestAuthorization { [weak self] granted in
                guard let self else { return }
                self.coachingNotificationsEnabled = granted
                UserDefaults.standard.set(granted, forKey: self.coachingEnabledDefaultsKey)
            }
        } else {
            coachingNotificationsEnabled = false
            UserDefaults.standard.set(false, forKey: coachingEnabledDefaultsKey)
        }
    }

    func selectCoachingCadence(_ cadence: CoachingCadence) {
        coachingCadence = cadence
        UserDefaults.standard.set(cadence.rawValue, forKey: coachingCadenceDefaultsKey)
        objectWillChange.send()
    }

    func setAcousticCues(_ enabled: Bool) {
        acousticCuesEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: acousticCuesDefaultsKey)
    }

    func logNSDRBlock(minutes: Int = 15) {
        logOfflineBlock(label: "NSDR / Neural Recovery", minutes: minutes, category: .deepFocus)
        postureCueText = "NSDR logged — prefrontal cortex reset complete."
        BioPhysicsEngine.playCue(.lockMilestone, enabled: acousticCuesEnabled)
    }

    func setCategory(_ category: AttentionCategory, forKey key: String) {
        let normalizedKey = key.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        customOverrides[normalizedKey] = category.rawValue
        UserDefaults.standard.set(customOverrides, forKey: overridesDefaultsKey)
        reclassifyAllEvents()
    }

    func removeOverride(forKey key: String) {
        let normalizedKey = key.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        customOverrides.removeValue(forKey: normalizedKey)
        UserDefaults.standard.set(customOverrides, forKey: overridesDefaultsKey)
        reclassifyAllEvents()
    }

    func addCustomKeyword() {
        let cleaned = keywordDraft.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        keywordDraft = ""
        guard !customKeywords.contains(cleaned), !focusTitleKeywords.contains(cleaned) else { return }
        customKeywords.append(cleaned)
        customKeywords.sort()
        UserDefaults.standard.set(customKeywords, forKey: keywordsDefaultsKey)
    }

    func removeCustomKeyword(_ keyword: String) {
        customKeywords.removeAll { $0 == keyword }
        UserDefaults.standard.set(customKeywords, forKey: keywordsDefaultsKey)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
            launchAtLoginError = nil
        } catch {
            launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
            launchAtLoginError = "Move DayAutopsy.app to /Applications to enable Launch at Login."
        }
    }

    func logOfflineBlock(label: String, minutes: Int, category: AttentionCategory) {
        let duration = max(60, minutes * 60)
        let startDate = Date().addingTimeInterval(-TimeInterval(duration))
        let event = AttentionEvent(
            timestamp: startDate,
            bundleIdentifier: "com.dayautopsy.offline",
            appName: "Offline Study",
            domainOrTitle: label,
            category: category,
            durationSeconds: duration,
            isEscapeFromFocus: false
        )
        allEvents.insert(event, at: 0)
        allEvents.sort { $0.timestamp > $1.timestamp }
        #if ENABLE_SWIFTDATA
        modelContext?.insert(event)
        #endif
        persistEvents()
        refreshTodayTotals()
        objectWillChange.send()
    }

    func exportCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "DayAutopsy-Events.csv"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let formatter = ISO8601DateFormatter()
        var lines: [String] = ["Timestamp,App,DomainOrTitle,Category,DurationSeconds,IsEscape"]
        for event in allEvents.sorted(by: { $0.timestamp < $1.timestamp }) {
            let ts = formatter.string(from: event.timestamp)
            let app = Self.csvEscape(event.appName)
            let domain = Self.csvEscape(event.domainOrTitle)
            let cat = Self.csvEscape(event.category.rawValue)
            lines.append("\(ts),\(app),\(domain),\(cat),\(event.durationSeconds),\(event.isEscapeFromFocus)")
        }
        let csv = lines.joined(separator: "\n")
        try? csv.write(to: url, atomically: true, encoding: .utf8)
    }

    func revealDataFile() {
        #if !ENABLE_SWIFTDATA
        if !FileManager.default.fileExists(atPath: storageURL.path) {
            persistEvents()
        }
        NSWorkspace.shared.activateFileViewerSelecting([storageURL])
        #endif
    }

    // MARK: - Indian Medical Prep (Subject Decay, Daily MCQs, Grand Tests)

    private static func dayKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    var mcqsSolvedToday: Int {
        mcqHistory[Self.dayKey(for: Date()), default: 0]
    }

    var mcqStreakDays: Int {
        let calendar = Calendar.current
        var streak = 0
        var checkDate = calendar.startOfDay(for: Date())
        while mcqHistory[Self.dayKey(for: checkDate), default: 0] > 0 {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: checkDate) else { break }
            checkDate = prev
        }
        return streak
    }

    var subjectDecayRows: [SubjectDecayRow] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return MedicalSubject.allCases.map { subject in
            let last = subjectLastTouched[subject.rawValue]
            let days = last.flatMap { calendar.dateComponents([.day], from: calendar.startOfDay(for: $0), to: today).day }
            return SubjectDecayRow(subject: subject, lastTouched: last, daysAgo: days)
        }
        .sorted { lhs, rhs in
            switch (lhs.daysAgo, rhs.daysAgo) {
            case (nil, nil): return lhs.subject.rawValue < rhs.subject.rawValue
            case (nil, _): return true
            case (_, nil): return false
            case let (l?, r?): return l == r ? lhs.subject.rawValue < rhs.subject.rawValue : l > r
            }
        }
    }

    func addMCQs(_ delta: Int) {
        let key = Self.dayKey(for: Date())
        let updated = max(0, mcqHistory[key, default: 0] + delta)
        mcqHistory[key] = updated
        UserDefaults.standard.set(mcqHistory, forKey: mcqHistoryKey)
        objectWillChange.send()
    }

    func resetMCQsToday() {
        let key = Self.dayKey(for: Date())
        mcqHistory[key] = 0
        UserDefaults.standard.set(mcqHistory, forKey: mcqHistoryKey)
        objectWillChange.send()
    }

    func markSubjectStudied(_ subject: MedicalSubject, at date: Date = Date()) {
        subjectLastTouched[subject.rawValue] = date
        if let data = try? JSONEncoder().encode(subjectLastTouched) {
            UserDefaults.standard.set(data, forKey: subjectLastTouchedKey)
        }
        objectWillChange.send()
    }

    func addGrandTest() {
        guard let corrects = Int(gtCorrectsDraft.trimmingCharacters(in: .whitespaces)) else { return }
        let uniqueWeak = Array(Set([gtWeakSubject1.rawValue, gtWeakSubject2.rawValue, gtWeakSubject3.rawValue])).sorted()
        let entry = GrandTestEntry(date: Date(), corrects: corrects, weakSubjects: uniqueWeak)
        grandTests.append(entry)
        gtCorrectsDraft = ""
        if let data = try? JSONEncoder().encode(grandTests) {
            UserDefaults.standard.set(data, forKey: grandTestsKey)
        }
        objectWillChange.send()
    }

    func removeGrandTest(id: UUID) {
        grandTests.removeAll { $0.id == id }
        if let data = try? JSONEncoder().encode(grandTests) {
            UserDefaults.standard.set(data, forKey: grandTestsKey)
        }
        objectWillChange.send()
    }

    func deleteAllData() {
        #if ENABLE_SWIFTDATA
        for event in allEvents {
            modelContext?.delete(event)
        }
        try? modelContext?.save()
        #else
        try? FileManager.default.removeItem(at: storageURL)
        #endif

        allEvents.removeAll()
        eventsToday.removeAll()
        customOverrides.removeAll()
        customKeywords.removeAll()
        subjectLastTouched.removeAll()
        mcqHistory.removeAll()
        grandTests.removeAll()
        gtCorrectsDraft = ""
        keywordDraft = ""
        currentEvent = nil
        lastFocusApp = nil
        lastObservedCategory = .neutralUtility
        focusSecondsToday = 0
        driftSecondsToday = 0
        neutralSecondsToday = 0
        escapeCountToday = 0
        longestFocusStreakSeconds = 0
        continuousDriftSeconds = 0
        recoveryRemainingSeconds = 0
        recoveryCompletedToday = 0
        showDriftBanner = false

        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: overridesDefaultsKey)
        defaults.removeObject(forKey: keywordsDefaultsKey)
        defaults.removeObject(forKey: subjectLastTouchedKey)
        defaults.removeObject(forKey: mcqHistoryKey)
        defaults.removeObject(forKey: mcqGoalKey)
        defaults.removeObject(forKey: grandTestsKey)
        defaults.removeObject(forKey: blueprintDefaultsKey)
        defaults.removeObject(forKey: studyStackDefaultsKey)
        defaults.removeObject(forKey: openLoopDefaultsKey)
        defaults.removeObject(forKey: ifThenDefaultsKey)
        defaults.removeObject(forKey: acousticCuesDefaultsKey)
        defaults.removeObject(forKey: sleepDebtGateDefaultsKey)
        defaults.removeObject(forKey: coachingEnabledDefaultsKey)
        defaults.removeObject(forKey: coachingCadenceDefaultsKey)
        activeBlueprint = .medicalExamHighYield
        studyStack = .universal
        nextOpenLoop = ""
        ifThenAnchor = ""
        acousticCuesEnabled = true
        sleepDebtGateEnabled = false
        coachingNotificationsEnabled = false
        coachingCadence = .coach
        currentFocusMomentum = 0.0
        currentFocusRunSeconds = 0
        eyeBreakPulse = false
        lastLockedMilestoneLabel = nil
        postureCueText = nil
        objectWillChange.send()
    }

    private static func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    private func reclassifyAllEvents() {
        var previousCategory: AttentionCategory = .neutralUtility
        for event in allEvents.sorted(by: { $0.timestamp < $1.timestamp }) {
            if event.bundleIdentifier == "com.dayautopsy.offline" {
                previousCategory = event.category
                continue
            }
            let newCategory = classify(appName: event.appName, domain: event.domainOrTitle, title: "")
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
        let cleanDomain = normalizedDomainRoot(domain).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanDomain.isEmpty {
            return "domain:\(cleanDomain)"
        }
        let normalizedApp = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return "app:\(normalizedApp)"
    }

    /// Collapses full URLs, paths, or "www." prefixes to a clean domain root for accurate rollups.
    private func normalizedDomainRoot(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return "" }

        // Preserve synthetic "youtube.com · Study" tag
        if value.contains(" · Study") {
            return value
        }

        if let url = URL(string: value), let host = url.host, !host.isEmpty {
            value = host
        } else if value.contains("/"), let first = value.split(separator: "/").first {
            // Only strip path if it looks like a domain (contains a dot and no spaces)
            if first.contains(".") && !first.contains(" ") {
                value = String(first)
            }
        }

        let lower = value.lowercased()
        if lower.hasPrefix("www.") {
            return String(value.dropFirst(4))
        }
        return value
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

    func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    private var effectiveIdleThreshold: TimeInterval {
        currentCategory == .deepFocus ? focusIdleThresholdSeconds : idleThresholdSeconds
    }

    private func tick() {
        let now = Date()
        let delta = max(1, Int(now.timeIntervalSince(lastTickDate).rounded()))
        lastTickDate = now

        // Adaptive idle threshold: 10m during Deep Focus (hands-free lectures/reading), 2m otherwise.
        let idle = Self.systemIdleSeconds()
        idleSeconds = Int(idle.rounded())
        if idle >= effectiveIdleThreshold {
            isIdle = true
            continuousDriftSeconds = 0
            showDriftBanner = false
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

            // Refresh browser context off the main thread every ~4s (never blocks UI).
            if BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID, appName: appName) {
                pollBrowserAsyncIfNeeded(bundleID: bundleID, appName: appName, force: cachedBrowserBundleID != bundleID)
            }

            let context = resolvedCachedContext(bundleID: bundleID, appName: appName)

            if let event = currentEvent,
               event.bundleIdentifier == bundleID,
               event.domainOrTitle == context.label {
                event.durationSeconds += delta
            } else {
                recordSwitch(bundleIdentifier: bundleID, appName: appName, label: context.label, title: context.title, at: now)
                currentEvent?.durationSeconds += delta
            }

            // Remember most recent Deep Focus anchor app & auto-stamp matching MedicalSubject after 5m.
            if currentCategory == .deepFocus {
                lastFocusApp = (bundleID: bundleID, appName: appName)
                accumulateSubjectFocus(title: context.title, label: context.label, deltaSeconds: delta)

                // Activation Energy Ramp (0–4m Ignition -> 5m+ Locked -> 90m+ Deep Flow)
                lastNeutralLookupSeconds = 0
                currentFocusRunSeconds += delta
                continuousScreenFocusSeconds += delta
                let rampGain = Double(delta) / 1800.0 // reaches full 1.0 momentum at ~30m sustained focus
                currentFocusMomentum = min(1.0, currentFocusMomentum + rampGain)

                // 20-20-20 Eye-Strain Micro-Pulse (zero modal popups)
                if continuousScreenFocusSeconds >= 1200 {
                    continuousScreenFocusSeconds = 0
                    eyeBreakPulse = true
                    eyePulseRemainingSeconds = 20
                }

                // 90m Ultradian Peak Lock-In Stamp + Hydration/Posture Checkpoint
                if currentFocusRunSeconds >= 5400 && !reached90mMilestone {
                    reached90mMilestone = true
                    let mins = currentFocusRunSeconds / 60
                    lastLockedMilestoneLabel = "Locked · \(mins)m"
                    postureCueText = "90m ultradian peak hit — stand up, drop shoulders, drink water (2m)."
                    BioPhysicsEngine.playCue(.lockMilestone, enabled: acousticCuesEnabled)
                }
            } else if currentCategory == .neutralUtility {
                // Momentum Decay: gentle coast during brief <90s lookups instead of binary streak reset
                lastNeutralLookupSeconds += delta
                if lastNeutralLookupSeconds <= 90 {
                    currentFocusMomentum = max(0.0, currentFocusMomentum - Double(delta) * 0.0012)
                } else {
                    currentFocusRunSeconds = 0
                    reached90mMilestone = false
                    currentFocusMomentum = max(0.0, currentFocusMomentum - Double(delta) * 0.008)
                }
                continuousScreenFocusSeconds = 0
            } else {
                // Sustained drift collapses kinetic momentum
                currentFocusRunSeconds = 0
                reached90mMilestone = false
                continuousScreenFocusSeconds = 0
                lastNeutralLookupSeconds = 0
                currentFocusMomentum = max(0.0, currentFocusMomentum - Double(delta) * 0.02)
            }

            if eyePulseRemainingSeconds > 0 {
                eyePulseRemainingSeconds = max(0, eyePulseRemainingSeconds - delta)
                if eyePulseRemainingSeconds == 0 {
                    eyeBreakPulse = false
                }
            }

            // Live 25m Recovery Block countdown (automatically paused when idle)
            if recoveryRemainingSeconds > 0 {
                recoveryRemainingSeconds = max(0, recoveryRemainingSeconds - delta)
                if recoveryRemainingSeconds == 0 {
                    recoveryCompletedToday += 1
                    postureCueText = "Recovery sprint done — stand up, drop shoulders, sip water (2m)."
                    BioPhysicsEngine.playCue(.blockEnd, enabled: acousticCuesEnabled)
                }
            }

            // Soft Drift Intervention tracker
            if currentCategory == .drift {
                continuousDriftSeconds += delta
                if driftNudgeEnabled && continuousDriftSeconds >= driftNudgeThresholdSeconds && now >= driftNudgeSnoozedUntil {
                    showDriftBanner = true
                }
            } else {
                continuousDriftSeconds = 0
                showDriftBanner = false
            }
        }

        refreshTodayTotals()
        CoachingNotificationEngine.shared.evaluateIfNeeded(monitor: self)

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

        if BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID, appName: appName) {
            pollBrowserAsyncIfNeeded(bundleID: bundleID, appName: appName, force: true)
        }

        let context = resolvedCachedContext(bundleID: bundleID, appName: appName)

        if let current = currentEvent,
           current.bundleIdentifier == bundleID,
           current.domainOrTitle == context.label {
            return
        }

        recordSwitch(bundleIdentifier: bundleID, appName: appName, label: context.label, title: context.title, at: Date())
    }

    private func pollBrowserAsyncIfNeeded(bundleID: String, appName: String, force: Bool) {
        guard !isBrowserPollInFlight else { return }
        if !force && Date().timeIntervalSince(lastBrowserPollDate) < browserPollIntervalSeconds {
            return
        }
        isBrowserPollInFlight = true
        lastBrowserPollDate = Date()

        Task.detached(priority: .utility) { [weak self] in
            let result = BrowserInspector.activeContext(for: bundleID, appName: appName)
            await MainActor.run {
                guard let self else { return }
                self.isBrowserPollInFlight = false
                self.cachedBrowserBundleID = bundleID
                self.cachedBrowserContext = result
                self.automationPermissionDenied = result.permissionDenied
            }
        }
    }

    private func resolvedCachedContext(bundleID: String, appName: String) -> (label: String, title: String) {
        guard BrowserInspector.isSupportedBrowser(bundleIdentifier: bundleID, appName: appName) else {
            return ("", "")
        }
        guard cachedBrowserBundleID == bundleID else {
            return ("", "")
        }

        let ctx = cachedBrowserContext
        let rootDomain = normalizedDomainRoot(ctx.domain)

        // Promote YouTube/mixed-use tabs to a clean "domain · Study" label when a lecture keyword matches.
        if !rootDomain.isEmpty,
           contextAwareDomains.contains(where: { matchesDomain(rootDomain.lowercased(), target: $0) }),
           isStudyTitle(ctx.title) {
            return ("\(rootDomain) · Study", ctx.title)
        }

        if !rootDomain.isEmpty {
            return (rootDomain, ctx.title)
        }

        return (ctx.title, ctx.title)
    }

    private func accumulateSubjectFocus(title: String, label: String, deltaSeconds: Int) {
        let haystack = "\(title) \(label)".lowercased()
        guard !haystack.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        for subject in MedicalSubject.allCases {
            let needle = subject.rawValue.lowercased()
            if haystack.contains(needle) {
                let updated = subjectFocusAccumulator[subject.rawValue, default: 0] + deltaSeconds
                subjectFocusAccumulator[subject.rawValue] = updated
                if updated >= 300 {
                    subjectFocusAccumulator[subject.rawValue] = 0
                    markSubjectStudied(subject)
                }
            }
        }
    }

    private func isStudyTitle(_ title: String) -> Bool {
        let lower = title.lowercased()
        guard !lower.isEmpty else { return false }
        if focusTitleKeywords.contains(where: { lower.contains($0) }) {
            return true
        }
        return customKeywords.contains(where: { lower.contains($0) })
    }

    private func recordSwitch(bundleIdentifier: String, appName: String, label: String, title: String, at timestamp: Date) {
        let category = classify(appName: appName, domain: label, title: title)
        let isEscape = (lastObservedCategory == .deepFocus && category == .drift)

        let event = AttentionEvent(
            timestamp: timestamp,
            bundleIdentifier: bundleIdentifier,
            appName: appName,
            domainOrTitle: label,
            category: category,
            durationSeconds: 0,
            isEscapeFromFocus: isEscape
        )

        currentEvent = event
        currentBundleID = bundleIdentifier
        currentAppName = appName
        currentDomain = label
        currentTitle = title
        currentCategory = category
        lastObservedCategory = category

        allEvents.insert(event, at: 0)
        #if ENABLE_SWIFTDATA
        modelContext?.insert(event)
        #endif
        persistEvents()
        refreshTodayTotals()
    }

    func classify(appName: String, domain: String, title: String = "") -> AttentionCategory {
        let normalizedApp = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedDomain = normalizedDomainRoot(domain).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // Explicit user override always wins
        if !normalizedDomain.isEmpty,
           let raw = customOverrides["domain:\(normalizedDomain)"],
           let override = AttentionCategory(rawValue: raw) {
            return override
        }
        if let raw = customOverrides["app:\(normalizedApp)"],
           let override = AttentionCategory(rawValue: raw) {
            return override
        }

        // Study-tagged YouTube or matching tab title -> Deep Focus
        if normalizedDomain.hasSuffix(" · study") {
            return .deepFocus
        }
        if !normalizedDomain.isEmpty,
           contextAwareDomains.contains(where: { matchesDomain(normalizedDomain, target: $0) }),
           isStudyTitle(title) {
            return .deepFocus
        }

        if !normalizedDomain.isEmpty {
            if anchorDomains.contains(where: { matchesDomain(normalizedDomain, target: $0) }) {
                return .deepFocus
            }
            if driftDomains.contains(where: { matchesDomain(normalizedDomain, target: $0) }) {
                return .drift
            }
        }

        // Window-title keyword fallback for Firefox/Zen when domain isn't exposed
        if !normalizedDomain.isEmpty && isStudyTitle(normalizedDomain) {
            return .deepFocus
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

    static func shortLabel(_ raw: String) -> String {
        let clean = raw
            .replacingOccurrences(of: "www.", with: "")
            .replacingOccurrences(of: ".com", with: "")
            .replacingOccurrences(of: ".org", with: "")
            .replacingOccurrences(of: ".net", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return "Idle" }
        let capitalized = clean.prefix(1).uppercased() + clean.dropFirst()
        return capitalized.count > 14 ? String(capitalized.prefix(14)) + "…" : capitalized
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
