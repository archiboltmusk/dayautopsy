import AppKit
import DayAutopsyCore
import Foundation
import UserNotifications

enum CoachingCadence: String, CaseIterable, Identifiable {
    case quiet = "Quiet"
    case coach = "Coach"
    case relentless = "Relentless"

    var id: String { rawValue }

    var dailyCap: Int {
        switch self {
        case .quiet: return 2
        case .coach: return 5
        case .relentless: return 10
        }
    }

    var driftTriggerSeconds: Int {
        switch self {
        case .quiet: return Int.max // No live drift pushes in Quiet mode
        case .coach: return 360     // 6m in peak window
        case .relentless: return 180 // 3m in peak window
        }
    }

    var strainTriggerSeconds: Int {
        switch self {
        case .quiet: return Int.max
        case .coach: return 9000      // 150m continuous focus
        case .relentless: return 7200 // 120m continuous focus
        }
    }

    var subtitle: String {
        switch self {
        case .quiet: return "Morning Readiness + Evening Autopsy only (2/day)"
        case .coach: return "Adds 13:00/19:00 pacing & peak drift intercept (5/day)"
        case .relentless: return "Adds NSDR, strain guard, 21:00 streak rescue (10/day)"
        }
    }
}

@MainActor
final class CoachingNotificationEngine: NSObject, UNUserNotificationCenterDelegate {
    static let shared = CoachingNotificationEngine()

    private let categoryDrift = "DAYAUTOPSY_DRIFT"
    private let categoryNSDR = "DAYAUTOPSY_NSDR"
    private let categoryRescue = "DAYAUTOPSY_RESCUE"
    private let categoryBrief = "DAYAUTOPSY_BRIEF"

    private let actionStartRecovery = "ACTION_START_RECOVERY"
    private let actionSnooze15 = "ACTION_SNOOZE_15"
    private let actionLogNSDR = "ACTION_LOG_NSDR"
    private let actionAdd25MCQs = "ACTION_ADD_25_MCQS"
    private let actionOpenMirror = "ACTION_OPEN_MIRROR"

    private let sentDateKey = "dayautopsy.coaching.sentDate"
    private let sentCountKey = "dayautopsy.coaching.sentCount"
    private let firedSlotsKey = "dayautopsy.coaching.firedSlots"
    private let lastSentTimestampKey = "dayautopsy.coaching.lastSentAt"

    private weak var monitor: WorkspaceMonitor?
    private var lastEvaluationDate: Date = .distantPast
    private let minimumCooldownSeconds: TimeInterval = 45 * 60

    private override init() {
        super.init()
    }

    private var canUseNotifications: Bool {
        Bundle.main.bundleIdentifier != nil
    }

    func configure(monitor: WorkspaceMonitor) {
        self.monitor = monitor
        guard canUseNotifications else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        registerCategories(center)
    }

    private func registerCategories(_ center: UNUserNotificationCenter) {
        let recover = UNNotificationAction(
            identifier: actionStartRecovery,
            title: "Start 25m Recovery",
            options: [.foreground]
        )
        let snooze = UNNotificationAction(
            identifier: actionSnooze15,
            title: "Snooze 15m",
            options: []
        )
        let logNSDR = UNNotificationAction(
            identifier: actionLogNSDR,
            title: "Log 15m NSDR",
            options: []
        )
        let addMCQs = UNNotificationAction(
            identifier: actionAdd25MCQs,
            title: "+25 MCQs",
            options: []
        )
        let openMirror = UNNotificationAction(
            identifier: actionOpenMirror,
            title: "Open Mirror",
            options: [.foreground]
        )

        let driftCat = UNNotificationCategory(identifier: categoryDrift, actions: [recover, snooze], intentIdentifiers: [])
        let nsdrCat = UNNotificationCategory(identifier: categoryNSDR, actions: [logNSDR, openMirror], intentIdentifiers: [])
        let rescueCat = UNNotificationCategory(identifier: categoryRescue, actions: [addMCQs, openMirror], intentIdentifiers: [])
        let briefCat = UNNotificationCategory(identifier: categoryBrief, actions: [openMirror], intentIdentifiers: [])

        center.setNotificationCategories([driftCat, nsdrCat, rescueCat, briefCat])
    }

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        guard canUseNotifications else {
            completion(false)
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }

    func refreshAuthorizationStatus(completion: @escaping (Bool) -> Void) {
        guard canUseNotifications else {
            completion(false)
            return
        }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                completion(settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional)
            }
        }
    }

    /// Computes a Bevel-style 0–100 Cognitive Readiness Score from late-night screen strain and focus recovery.
    static func computeReadinessScore(monitor: WorkspaceMonitor) -> Int {
        let lateMin = BioPhysicsEngine.detectedLateNightMinutes(in: monitor.allEvents)
        let latePenalty = min(35, Int((Double(lateMin) * 0.55).rounded()))

        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
        let yesterdayFocusSec = monitor.allEvents
            .filter { $0.timestamp >= startOfYesterday && $0.timestamp < startOfToday && $0.category == .deepFocus }
            .reduce(0) { $0 + $1.durationSeconds }
        let yesterdayHours = Double(yesterdayFocusSec) / 3600.0
        // Ideal yesterday strain is 6–9h; extreme overwork (>10.5h) mildly lowers readiness
        let overworkPenalty = yesterdayHours > 10.5 ? min(15, Int((yesterdayHours - 10.5) * 6.0)) : 0
        let recoveryBonus = min(10, monitor.recoveryCompletedToday * 3)

        let raw = 86 - latePenalty - overworkPenalty + recoveryBonus
        return max(30, min(98, raw))
    }

    func sentCountToday() -> Int {
        resetIfNewDay()
        return UserDefaults.standard.integer(forKey: sentCountKey)
    }

    /// Evaluates Bevel-style coaching triggers safely (throttled to ~60s, respects flow lock & cooldown).
    func evaluateIfNeeded(monitor: WorkspaceMonitor) {
        guard canUseNotifications, monitor.coachingNotificationsEnabled else { return }
        let now = Date()
        guard now.timeIntervalSince(lastEvaluationDate) >= 60 else { return }
        lastEvaluationDate = now

        resetIfNewDay()
        let cadence = monitor.coachingCadence
        let sentCount = UserDefaults.standard.integer(forKey: sentCountKey)
        guard sentCount < cadence.dailyCap else { return }

        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let hourFloat = Double(comps.hour ?? 0) + Double(comps.minute ?? 0) / 60.0
        let stage = FocusIgnitionStage.from(
            runSeconds: monitor.currentFocusRunSeconds,
            isFocus: monitor.currentCategory == .deepFocus && !monitor.isIdle
        )
        let isDeepFlow = (stage == .locked || stage == .flowPeak)

        // 1. Morning Cognitive Readiness Brief (07:30–10:30, once/day)
        if hourFloat >= 7.5 && hourFloat < 10.5 && !hasFiredSlot("morning_brief") {
            let readiness = Self.computeReadinessScore(monitor: monitor)
            let lateMin = BioPhysicsEngine.detectedLateNightMinutes(in: monitor.allEvents)
            let targetStr = String(format: "%.1fh", monitor.selectedTargetHours)
            let openLoop = monitor.nextOpenLoop.trimmingCharacters(in: .whitespacesAndNewlines)
            var body = lateMin >= 20
                ? "Late screen detected (\(lateMin)m past 00:30). Adjusted target: \(targetStr)."
                : "Peak cortisol window active until 11:00. Target: \(targetStr)."
            if !openLoop.isEmpty {
                body += " Open loop: \(openLoop)"
            }
            send(
                slot: "morning_brief",
                title: "Readiness \(readiness)% · DayAutopsy Brief",
                body: body,
                category: categoryBrief
            )
            return
        }

        // 2. Evening Autopsy Digest (22:15–23:30, once/day)
        if hourFloat >= 22.25 && hourFloat < 23.5 && !hasFiredSlot("evening_autopsy") {
            let focusStr = WorkspaceMonitor.formatCompactDuration(monitor.focusSecondsToday)
            let body = "Score \(monitor.selectedFocusScore)% · \(focusStr) focus · \(monitor.mcqsSolvedToday) MCQs. Save tomorrow's open loop."
            send(
                slot: "evening_autopsy",
                title: "Evening Autopsy · Day Complete",
                body: body,
                category: categoryBrief
            )
            return
        }

        // Cooldown guard for mid-day coaching nudges
        let lastSent = UserDefaults.standard.double(forKey: lastSentTimestampKey)
        if lastSent > 0 && now.timeIntervalSince1970 - lastSent < minimumCooldownSeconds {
            return
        }

        // 3. Peak-Window Drift Intercept (Coach / Relentless)
        if cadence != .quiet,
           monitor.currentCategory == .drift,
           !monitor.isIdle,
           monitor.continuousDriftSeconds >= cadence.driftTriggerSeconds {
            let mins = monitor.continuousDriftSeconds / 60
            let isPeak = hourFloat >= 6.0 && hourFloat < 11.0
            let title = isPeak ? "Peak window · \(mins)m drift" : "\(mins)m drift detected"
            let body = "Each focus escape adds ~15m reload tax. Return now with a 25m sprint?"
            send(
                slot: nil,
                title: title,
                body: body,
                category: categoryDrift
            )
            return
        }

        // 4. Strain Ceiling / Burnout Guard (only after 120–150m continuous active focus)
        if cadence != .quiet && monitor.currentFocusRunSeconds >= cadence.strainTriggerSeconds && !hasFiredSlot("strain_\(Int(hourFloat))") {
            let mins = monitor.currentFocusRunSeconds / 60
            send(
                slot: "strain_\(Int(hourFloat))",
                title: "High cognitive strain · \(mins)m continuous",
                body: "Step off-screen for 10–15m to lock in consolidation before accuracy drops.",
                category: categoryNSDR
            )
            return
        }

        // Never interrupt active Locked / Deep Flow blocks for scheduled pacing reminders
        guard !isDeepFlow else { return }

        // 5. Reference Twin Pacing Checkpoints (13:00 & 19:00, Coach / Relentless)
        if cadence != .quiet {
            if hourFloat >= 13.0 && hourFloat < 14.0 && !hasFiredSlot("pace_13") {
                sendPaceCheckpoint(slot: "pace_13", monitor: monitor)
                return
            }
            if hourFloat >= 19.0 && hourFloat < 20.0 && !hasFiredSlot("pace_19") {
                sendPaceCheckpoint(slot: "pace_19", monitor: monitor)
                return
            }
        }

        // 6. Adenosine Dip NSDR Prompt (13:45–15:15, Relentless)
        if cadence == .relentless && hourFloat >= 13.75 && hourFloat < 15.25 && !hasFiredSlot("nsdr_dip") {
            send(
                slot: "nsdr_dip",
                title: "Adenosine dip window",
                body: "A 15m NSDR reset restores prefrontal clarity faster than forcing low-yield reading.",
                category: categoryNSDR
            )
            return
        }

        // 7. Nightly Streak & Subject-Decay Rescue (21:00–21:45, Relentless)
        if cadence == .relentless && hourFloat >= 21.0 && hourFloat < 21.75 && !hasFiredSlot("nightly_rescue") {
            let remaining = max(0, monitor.dailyMcqGoal - monitor.mcqsSolvedToday)
            let decayed = monitor.subjectDecayRows.first { ($0.daysAgo ?? 99) >= 10 }
            if remaining > 0 {
                send(
                    slot: "nightly_rescue",
                    title: "\(remaining) MCQs left today",
                    body: "Knock out one quick block to protect your \(max(1, monitor.mcqStreakDays))d streak.",
                    category: categoryRescue
                )
            } else if let subject = decayed {
                let ago = subject.daysAgo.map { "\($0)d" } ?? "a while"
                send(
                    slot: "nightly_rescue",
                    title: "Decay alert · \(subject.subject.rawValue)",
                    body: "Untouched for \(ago). Queue a 20m recall review tomorrow.",
                    category: categoryBrief
                )
            }
        }
    }

    private func sendPaceCheckpoint(slot: String, monitor: WorkspaceMonitor) {
        let delta = monitor.twinDeltaMinutes
        let absMin = abs(delta)
        let fmt = absMin >= 60 ? "\(absMin / 60)h \(absMin % 60)m" : "\(absMin)m"
        let title = delta >= 0 ? "+\(fmt) ahead of Reference Twin" : "-\(fmt) behind Reference Twin"
        let body = delta >= 0
            ? "Strong pace — protect your recovery breaks and keep momentum clean."
            : "One focused 45m sprint closes a huge chunk of the gap before your next block."
        send(slot: slot, title: title, body: body, category: categoryBrief)
    }

    func sendTestBrief(monitor: WorkspaceMonitor) {
        let readiness = Self.computeReadinessScore(monitor: monitor)
        let focusStr = WorkspaceMonitor.formatCompactDuration(monitor.focusSecondsToday)
        let openLoop = monitor.nextOpenLoop.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = openLoop.isEmpty
            ? "Live pace: \(focusStr) focus · \(monitor.mcqsSolvedToday) MCQs. Coaching cadence: \(monitor.coachingCadence.rawValue)."
            : "Live pace: \(focusStr) focus · Open loop: \(openLoop)"
        send(
            slot: nil,
            title: "Readiness \(readiness)% · Bevel Coach Test",
            body: body,
            category: categoryDrift,
            bypassCap: true
        )
    }

    private func send(slot: String?, title: String, body: String, category: String, bypassCap: Bool = false) {
        guard canUseNotifications else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category

        let reqID = slot ?? "da-\(UUID().uuidString)"
        let request = UNNotificationRequest(identifier: reqID, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            guard error == nil else { return }
            DispatchQueue.main.async {
                if let slot {
                    self.markSlotFired(slot)
                }
                if !bypassCap {
                    let count = UserDefaults.standard.integer(forKey: self.sentCountKey)
                    UserDefaults.standard.set(count + 1, forKey: self.sentCountKey)
                    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: self.lastSentTimestampKey)
                }
                self.monitor?.objectWillChange.send()
            }
        }
    }

    // MARK: - UNUserNotificationCenterDelegate (Action Buttons)

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        Task { @MainActor [weak self] in
            guard let self, let monitor = self.monitor else { return }
            switch action {
            case self.actionStartRecovery:
                monitor.startRecoveryBlock(minutes: 25, switchToAnchor: true)
                NSApp.activate(ignoringOtherApps: true)
            case self.actionSnooze15:
                monitor.snoozeDriftNudge(minutes: 15)
            case self.actionLogNSDR:
                monitor.logNSDRBlock(minutes: 15)
            case self.actionAdd25MCQs:
                monitor.addMCQs(25)
            default:
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        completionHandler()
    }

    // MARK: - Daily Slot Persistence

    private func todayKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private func resetIfNewDay() {
        let today = todayKey()
        let defaults = UserDefaults.standard
        if defaults.string(forKey: sentDateKey) != today {
            defaults.set(today, forKey: sentDateKey)
            defaults.set(0, forKey: sentCountKey)
            defaults.removeObject(forKey: firedSlotsKey)
        }
    }

    private func hasFiredSlot(_ slot: String) -> Bool {
        let slots = UserDefaults.standard.stringArray(forKey: firedSlotsKey) ?? []
        return slots.contains(slot)
    }

    private func markSlotFired(_ slot: String) {
        var slots = UserDefaults.standard.stringArray(forKey: firedSlotsKey) ?? []
        if !slots.contains(slot) {
            slots.append(slot)
            UserDefaults.standard.set(slots, forKey: firedSlotsKey)
        }
    }
}
