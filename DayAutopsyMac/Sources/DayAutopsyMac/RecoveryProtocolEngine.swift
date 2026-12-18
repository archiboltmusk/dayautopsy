import DayAutopsyCore
import Foundation
import SwiftUI

enum ProtocolSeverity {
    case steady
    case caution
    case drifting
    case neutral

    func accentColor(mirrorMode: Bool) -> Color {
        switch self {
        case .steady:
            return .green
        case .caution:
            return mirrorMode ? .teal : .orange
        case .drifting:
            return mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
        case .neutral:
            return .secondary
        }
    }
}

struct ProtocolBrief {
    let headline: String
    let evidence: String
    let steps: [String]
    let severity: ProtocolSeverity
    let primaryActionLabel: String?
    let recoveryMinutes: Int
}

@MainActor
enum RecoveryProtocolEngine {
    static func evaluate(monitor: WorkspaceMonitor, now: Date = Date()) -> ProtocolBrief {
        let stats = monitor.selectedStats
        let tracked = stats.focusSeconds + stats.driftSeconds
        let currentHour = hourFraction(from: now)
        let activeBlock = monitor.activeBlueprint.blocks.first { currentHour >= $0.startHour && currentHour < $0.endHour }
        let nextFocus = monitor.activeBlueprint.blocks.first { $0.category == .deepFocus && $0.startHour > currentHour }
        let remainingBlueprintHours = remainingFocusHours(blueprint: monitor.activeBlueprint, fromHour: currentHour)
        let anchorName = monitor.lastFocusApp?.appName ?? "your study app"
        let activeTarget = monitor.currentDomain.isEmpty ? monitor.currentAppName : monitor.currentDomain

        // 0. Active 25-minute recovery sprint
        if monitor.recoveryRemainingSeconds > 0 {
            let mins = monitor.recoveryRemainingSeconds / 60
            let secs = monitor.recoveryRemainingSeconds % 60
            let countdown = String(format: "%02d:%02d", mins, secs)
            let blockText = activeBlock.map { "\($0.title) (\($0.timeRangeFormatted))" } ?? "current block"
            return ProtocolBrief(
                headline: "Recovery block active · \(countdown)",
                evidence: "Running an unbroken sprint for \(blockText). Clock pauses automatically if you go idle.",
                steps: [
                    "Stay in \(anchorName) until the countdown hits 00:00.",
                    "Keep chat and feed tabs closed until the sprint finishes."
                ],
                severity: .steady,
                primaryActionLabel: "Cancel Sprint",
                recoveryMinutes: 25
            )
        }

        // 1. Fresh empty window
        if tracked == 0 {
            let nextLabel = nextFocus.map { "Next blueprint block: \($0.title) (\($0.timeRangeFormatted))." }
                ?? "Switch into a focus app or study tab to begin logging."
            return ProtocolBrief(
                headline: "No tracked session yet",
                evidence: nextLabel,
                steps: [
                    "Open your primary study window (Anki, Marrow, Preview, or Obsidian).",
                    "Run a 25-minute unbroken block to establish today's baseline."
                ],
                severity: .neutral,
                primaryActionLabel: "Start 25m Block",
                recoveryMinutes: 25
            )
        }

        // 2. AFK / Idle paused
        if monitor.isIdle {
            let idleFmt = WorkspaceMonitor.formatCompactDuration(monitor.idleSeconds)
            let blockLabel = activeBlock?.title ?? "your current block"
            return ProtocolBrief(
                headline: "Tracking paused after \(idleFmt) idle",
                evidence: "No keyboard or pointer activity detected. Deep Focus and Drift timers are frozen.",
                steps: [
                    "Close distracting tabs before resuming \(blockLabel).",
                    "Start a clean 25-minute block when you sit back down."
                ],
                severity: .neutral,
                primaryActionLabel: "Start 25m Block",
                recoveryMinutes: 25
            )
        }

        // 3. Continuous drift >= 10 minutes
        if monitor.continuousDriftSeconds >= monitor.driftNudgeThresholdSeconds {
            let driftFmt = WorkspaceMonitor.formatCompactDuration(monitor.continuousDriftSeconds)
            let deltaText = formatDelta(monitor.twinDeltaMinutes)
            let nextText = activeBlock.map { "\($0.title) (\($0.timeRangeFormatted))" } ?? "your next focus block"
            return ProtocolBrief(
                headline: "\(driftFmt) continuous \(monitor.mirrorModeEnabled ? "off-track time" : "drift") on \(activeTarget)",
                evidence: "Current gap vs. Reference Twin: \(deltaText). \(stats.escapes) focus-to-drift switch\(stats.escapes == 1 ? "" : "es") logged.",
                steps: [
                    "Close or minimize \(activeTarget) before returning.",
                    "Jump back to \(anchorName) for one 25-minute unbroken block inside \(nextText)."
                ],
                severity: .drifting,
                primaryActionLabel: "Return to Focus (25m)",
                recoveryMinutes: 25
            )
        }

        // 4. High fragmentation (>= 5 escapes in Today/Yesterday)
        if monitor.selectedRange != .last7Days && stats.escapes >= 5 {
            let topDrift = monitor.topTargets.first { $0.category == .drift }?.displayName ?? "feed tabs"
            return ProtocolBrief(
                headline: "\(stats.escapes) context escapes detected",
                evidence: "Top interruption source: \(topDrift). Best unbroken streak so far is \(WorkspaceMonitor.formatCompactDuration(stats.bestStreakSeconds)).",
                steps: [
                    "Close \(topDrift) instead of keeping it open in a background tab.",
                    "Full-screen \(anchorName) and run one 25-minute single-window block."
                ],
                severity: .caution,
                primaryActionLabel: "Start 25m Sprint",
                recoveryMinutes: 25
            )
        }

        // 5. Behind Reference Twin by > 45 minutes
        if monitor.twinDeltaMinutes < -45 {
            let behindFmt = formatMinutes(abs(monitor.twinDeltaMinutes))
            let remFmt = String(format: "%.1fh", remainingBlueprintHours)
            let focusTarget = activeBlock?.category == .deepFocus ? activeBlock?.title : nextFocus?.title
            return ProtocolBrief(
                headline: "\(behindFmt) behind Reference Twin",
                evidence: "\(WorkspaceMonitor.formatCompactDuration(stats.focusSeconds)) deep focus logged; \(remFmt) remain in today's blueprint.",
                steps: [
                    "Do not try to make up lost hours at once — protect \(focusTarget ?? "the next scheduled block").",
                    "Start a 25-minute block in \(anchorName) to stabilize your pace."
                ],
                severity: .caution,
                primaryActionLabel: "Start 25m Recovery",
                recoveryMinutes: 25
            )
        }

        // 6. On pace or ahead of blueprint (quiet confirmation)
        let deltaText = formatDelta(monitor.twinDeltaMinutes)
        let streakFmt = WorkspaceMonitor.formatCompactDuration(stats.bestStreakSeconds)
        let rangeNote: String
        switch monitor.selectedRange {
        case .today:
            rangeNote = activeBlock.map { "Current block: \($0.title) until \(formatHour($0.endHour))." }
                ?? "All scheduled blueprint blocks are complete."
        case .yesterday:
            rangeNote = "Full-day summary for yesterday against \(monitor.activeBlueprint.shortName)."
        case .last7Days:
            rangeNote = "7-day cumulative view against \(monitor.activeBlueprint.shortName)."
        }
        return ProtocolBrief(
            headline: monitor.twinDeltaMinutes >= 0 ? "On pace · \(deltaText)" : "Steady rhythm · \(deltaText)",
            evidence: "Best streak: \(streakFmt). \(rangeNote)",
            steps: [
                "Hold the current window until the block boundary.",
                "Step away from the screen during scheduled breaks instead of opening feed tabs."
            ],
            severity: .steady,
            primaryActionLabel: nil,
            recoveryMinutes: 25
        )
    }

    private static func remainingFocusHours(blueprint: ReferenceBlueprint, fromHour hour: Double) -> Double {
        var total = 0.0
        for block in blueprint.blocks where block.category == .deepFocus {
            if block.endHour <= hour { continue }
            let start = max(hour, block.startHour)
            total += max(0, block.endHour - start)
        }
        return total
    }

    private static func hourFraction(from date: Date) -> Double {
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        return Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60.0 + Double(components.second ?? 0) / 3600.0
    }

    private static func formatMinutes(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }

    private static func formatDelta(_ deltaMinutes: Int) -> String {
        if deltaMinutes == 0 { return "0m delta vs Twin" }
        let sign = deltaMinutes > 0 ? "+" : "−"
        return "\(sign)\(formatMinutes(abs(deltaMinutes))) vs Twin"
    }

    private static func formatHour(_ hour: Double) -> String {
        let h = Int(hour)
        let m = Int(((hour - Double(h)) * 60.0).rounded())
        return String(format: "%02d:%02d", h, m)
    }
}
