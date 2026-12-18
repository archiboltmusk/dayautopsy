import AppKit
import DayAutopsyCore
import Foundation
import SwiftUI

/// Biological, physical, and psychological models powering DayAutopsy's adaptive telemetry.
enum CircadianPhase: String {
    case cortisolPeak = "Cortisol Peak"
    case middayFlow = "Midday Flow"
    case postLunchDip = "Adenosine Dip"
    case amberWindDown = "Amber Wind-Down"
    case melatoninGuard = "Melatonin Guard"

    static func current(at date: Date = Date()) -> CircadianPhase {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = Double(components.hour ?? 12) + Double(components.minute ?? 0) / 60.0
        switch hour {
        case 6.0..<11.0:
            return .cortisolPeak
        case 11.0..<13.5:
            return .middayFlow
        case 13.5..<15.5:
            return .postLunchDip
        case 15.5..<21.5:
            return .amberWindDown
        default:
            return .melatoninGuard
        }
    }

    var shortHint: String {
        switch self {
        case .cortisolPeak: return "Highest analytical output"
        case .middayFlow: return "Steady consolidation window"
        case .postLunchDip: return "10–15m NSDR beats forcing it"
        case .amberWindDown: return "Warm light · active recall"
        case .melatoninGuard: return "Protect sleep architecture"
        }
    }

    var accentColor: Color {
        switch self {
        case .cortisolPeak: return .cyan
        case .middayFlow: return .teal
        case .postLunchDip: return .indigo
        case .amberWindDown: return .orange
        case .melatoninGuard: return Color(red: 0.72, green: 0.42, blue: 0.28)
        }
    }

    var bloomColors: (primary: Color, secondary: Color) {
        switch self {
        case .cortisolPeak:
            return (.cyan, .blue)
        case .middayFlow:
            return (.green, .teal)
        case .postLunchDip:
            return (.indigo, .teal)
        case .amberWindDown:
            return (.orange, Color(red: 0.85, green: 0.45, blue: 0.25))
        case .melatoninGuard:
            return (Color(red: 0.65, green: 0.30, blue: 0.20), .indigo)
        }
    }
}

enum FocusIgnitionStage: String {
    case idle = "Standby"
    case ignition = "Ignition"
    case locked = "Locked"
    case flowPeak = "Deep Flow"

    static func from(runSeconds: Int, isFocus: Bool) -> FocusIgnitionStage {
        guard isFocus, runSeconds > 0 else { return .idle }
        if runSeconds < 300 { return .ignition }     // 0–4m: overcoming static friction
        if runSeconds < 5400 { return .locked }      // 5–89m: kinetic focus velocity
        return .flowPeak                              // 90m+: full ultradian peak
    }

    var color: Color {
        switch self {
        case .idle: return .secondary
        case .ignition: return .orange
        case .locked: return .green
        case .flowPeak: return .cyan
        }
    }

    var caption: String {
        switch self {
        case .idle: return "Start 5m to break static friction"
        case .ignition: return "0–4m ramp · static friction"
        case .locked: return "Kinetic momentum active"
        case .flowPeak: return "90m+ peak · take a 15m trough"
        }
    }
}

struct MealSlumpAnalysis {
    let mealCount: Int
    let avgPostMealDriftMinutes: Double
    let baselineDriftPer90m: Double

    var hasSlumpSignal: Bool {
        mealCount > 0 && avgPostMealDriftMinutes > baselineDriftPer90m + 5.0
    }
}

enum BioPhysicsEngine {
    /// 90-minute Basic Rest-Activity Cycle (BRAC) curve normalized to 0...1.
    static func ultradianAmplitude(atHour hour: Double) -> Double {
        let minutesFromWake = max(0, (hour - 6.0) * 60.0)
        // Period = 90 minutes; starts rising near wake, subtle dip in 13:30–15:30 post-lunch zone
        let baseWave = 0.5 + 0.42 * sin((2.0 * Double.pi * minutesFromWake) / 90.0 - Double.pi / 2.0)
        let dipPenalty = (hour >= 13.5 && hour <= 15.5) ? 0.18 : 0.0
        return max(0.08, min(0.95, baseWave - dipPenalty))
    }

    /// Asymmetric cognitive reload cost (~15m per context escape from Deep Focus).
    static func reloadTaxMinutes(escapes: Int) -> Int {
        max(0, escapes * 15)
    }

    /// Detects screen activity past 00:30 AM within the past 24 hours.
    static func detectedLateNightMinutes(in events: [AttentionEvent]) -> Int {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        var lateSeconds = 0
        for event in events where event.timestamp >= startOfToday && event.bundleIdentifier != "com.dayautopsy.offline" {
            let comps = calendar.dateComponents([.hour, .minute], from: event.timestamp)
            let hour = Double(comps.hour ?? 0) + Double(comps.minute ?? 0) / 60.0
            if hour >= 0.5 && hour <= 4.5 {
                lateSeconds += event.durationSeconds
            }
        }
        return lateSeconds / 60
    }

    /// Softened target multiplier when sleep debt is detected.
    static func sleepAdjustedScale(lateNightMinutes: Int, gateEnabled: Bool) -> Double {
        guard gateEnabled, lateNightMinutes >= 20 else { return 1.0 }
        return lateNightMinutes >= 60 ? 0.75 : 0.85
    }

    /// Time remaining until user's target bedtime (default 23:30).
    static func timeUntilBedtime(bedtimeHour: Double = 23.5, now: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let current = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60.0
        let remaining = max(0, bedtimeHour - current)
        if remaining <= 0 { return "Past bedtime" }
        let totalMin = Int((remaining * 60.0).rounded())
        let h = totalMin / 60
        let m = totalMin % 60
        return h > 0 ? "\(h)h \(m)m left" : "\(m)m left"
    }

    /// Correlates drift minutes in the 90m window following each logged meal/break offline block.
    static func analyzeMealSlump(events: [AttentionEvent]) -> MealSlumpAnalysis {
        let meals = events.filter {
            $0.bundleIdentifier == "com.dayautopsy.offline" &&
                ($0.domainOrTitle.localizedCaseInsensitiveContains("meal") ||
                 $0.domainOrTitle.localizedCaseInsensitiveContains("break"))
        }
        guard !meals.isEmpty else {
            return MealSlumpAnalysis(mealCount: 0, avgPostMealDriftMinutes: 0, baselineDriftPer90m: 0)
        }

        var postMealDriftTotal = 0.0
        for meal in meals {
            let mealEnd = meal.timestamp.addingTimeInterval(TimeInterval(meal.durationSeconds))
            let windowEnd = mealEnd.addingTimeInterval(90 * 60)
            let driftSec = events
                .filter { $0.category == .drift && $0.timestamp >= mealEnd && $0.timestamp <= windowEnd }
                .reduce(0) { $0 + $1.durationSeconds }
            postMealDriftTotal += Double(driftSec) / 60.0
        }

        let avgPostMeal = postMealDriftTotal / Double(meals.count)
        let totalFocusPlusDrift = events
            .filter { $0.bundleIdentifier != "com.dayautopsy.offline" }
            .reduce(0) { $0 + $1.durationSeconds }
        let totalDriftMin = Double(events.filter { $0.category == .drift }.reduce(0) { $0 + $1.durationSeconds }) / 60.0
        let windows = max(1.0, Double(totalFocusPlusDrift) / (90.0 * 60.0))
        let baseline = totalDriftMin / windows

        return MealSlumpAnalysis(
            mealCount: meals.count,
            avgPostMealDriftMinutes: avgPostMeal,
            baselineDriftPer90m: baseline
        )
    }

    /// Quiet native macOS acoustic cues for Pavlovian focus conditioning.
    enum CueKind {
        case blockStart
        case lockMilestone
        case blockEnd
    }

    static func playCue(_ kind: CueKind, enabled: Bool) {
        guard enabled else { return }
        let name: String
        let volume: Float
        switch kind {
        case .blockStart:
            name = "Glass"
            volume = 0.25
        case .lockMilestone:
            name = "Pop"
            volume = 0.20
        case .blockEnd:
            name = "Submarine"
            volume = 0.28
        }
        DispatchQueue.main.async {
            if let sound = NSSound(named: NSSound.Name(name)) {
                sound.volume = volume
                sound.play()
            }
        }
    }
}
