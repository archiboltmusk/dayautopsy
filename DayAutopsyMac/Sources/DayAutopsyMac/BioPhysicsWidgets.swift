import DayAutopsyCore
import SwiftUI

/// Compact 1-row biological & behavioral physics pulse strip on Today.
struct BioPulseStripView: View {
    @ObservedObject var monitor: WorkspaceMonitor

    private var stage: FocusIgnitionStage {
        FocusIgnitionStage.from(
            runSeconds: monitor.currentFocusRunSeconds,
            isFocus: monitor.currentCategory == .deepFocus && !monitor.isIdle
        )
    }

    private var reloadTax: Int {
        BioPhysicsEngine.reloadTaxMinutes(escapes: monitor.selectedStats.escapes)
    }

    private var lateMinutes: Int {
        BioPhysicsEngine.detectedLateNightMinutes(in: monitor.allEvents)
    }

    private var circadian: CircadianPhase {
        CircadianPhase.current()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                // Focus Ignition / Momentum gauge
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(stage.color)
                            .frame(width: 7, height: 7)
                        Text(stage.rawValue)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(stage.color)
                        Text("· \(stage.caption)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.08))
                            Capsule()
                                .fill(stage == .ignition ? Color.orange.gradient : Color.green.gradient)
                                .frame(width: max(4, geo.size.width * monitor.currentFocusMomentum))
                        }
                    }
                    .frame(height: 5)
                }
                .frame(minWidth: 200, maxWidth: .infinity)

                // Reload Tax pill (Forensic asymmetric cost)
                if monitor.selectedStats.escapes > 0 {
                    Label("~\(reloadTax)m reload tax", systemImage: "bolt.slash")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(monitor.driftColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: monitor.driftColor)
                        .help("Each escape from Deep Focus carries an estimated ~15m cognitive reload cost.")
                }

                // Horizon countdown (Forensic lens) or Circadian status (Compassionate lens)
                if monitor.mirrorModeEnabled {
                    Label(circadian.rawValue, systemImage: "sun.haze")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(circadian.accentColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: circadian.accentColor)
                        .help(circadian.shortHint)
                } else {
                    Label(BioPhysicsEngine.timeUntilBedtime(), systemImage: "moon.stars")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule()
                }

                // 20-20-20 eye-strain indicator
                if monitor.eyeBreakPulse {
                    Label("20-20-20", systemImage: "eye")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: .cyan)
                        .help("20 minutes of active screen focus — glance 20 feet away for 20 seconds.")
                }

                // 1-click NSDR recovery prompt during the 13:30–15:30 adenosine dip
                if circadian == .postLunchDip && monitor.selectedRange == .today {
                    Button {
                        monitor.logNSDRBlock(minutes: 15)
                    } label: {
                        Label("Log 15m NSDR", systemImage: "lungs.fill")
                            .font(.caption2.weight(.semibold))
                    }
                    .liquidGlassButton()
                    .tint(.indigo)
                }
            }

            // Conditional soft banners: posture/hydration transition OR sleep-debt gate OR milestone stamp
            if let posture = monitor.postureCueText {
                HStack(spacing: 8) {
                    Image(systemName: "figure.stand")
                        .font(.caption2)
                        .foregroundStyle(.teal)
                    Text(posture)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Got it") {
                        monitor.postureCueText = nil
                    }
                    .font(.caption2.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(.teal)
                }
            } else if lateMinutes >= 20 && monitor.selectedRange == .today {
                HStack(spacing: 8) {
                    Image(systemName: "bed.double")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    Text("Screen activity detected \(lateMinutes)m past 00:30 — Sleep-Debt Gate \(monitor.sleepDebtGateEnabled ? "adjusted target gently" : "available").")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(monitor.sleepDebtGateEnabled ? "Use full target" : "Adjust target") {
                        monitor.toggleSleepDebtGate()
                    }
                    .font(.caption2.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(.orange)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 16, tint: stage == .flowPeak ? .cyan : nil)
    }
}

/// Ultra-compact Zeigarnik "Next Open Loop" + Implementation Intention (If–Then) bar.
struct OpenLoopAnchorCard: View {
    @ObservedObject var monitor: WorkspaceMonitor

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.uturn.right.circle")
                    .font(.caption)
                    .foregroundStyle(.cyan)
                TextField("Next open loop (e.g. Renal Acid-Base Q14)", text: $monitor.nextOpenLoop)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .onSubmit { monitor.saveBioAnchors() }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.05)))

            HStack(spacing: 6) {
                Image(systemName: "bolt.horizontal")
                    .font(.caption)
                    .foregroundStyle(.green)
                TextField("If–Then cue (e.g. After coffee → 25 PYQs)", text: $monitor.ifThenAnchor)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .onSubmit { monitor.saveBioAnchors() }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.05)))

            if let stamp = monitor.lastLockedMilestoneLabel {
                Text(stamp)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .liquidGlassCapsule(tint: .green)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassCard(cornerRadius: 14)
    }
}

/// Compact glucose/meal slump correlation card inside Insights.
struct MealSlumpInsightsCard: View {
    let events: [AttentionEvent]
    var mirrorMode: Bool = false

    private var analysis: MealSlumpAnalysis {
        BioPhysicsEngine.analyzeMealSlump(events: events)
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.indigo.opacity(0.14))
                Image(systemName: "fork.knife.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.indigo)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("Post-Meal Slump Correlation")
                    .font(.subheadline.weight(.semibold))
                if analysis.mealCount == 0 {
                    Text("Log a 'Planned Break / Meal' offline block to measure drift in the 90m window after eating.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(
                        String(
                            format: "%d meal/break%@ logged · Avg %.0fm %@ in next 90m (vs %.0fm baseline)%@",
                            analysis.mealCount,
                            analysis.mealCount == 1 ? "" : "s",
                            analysis.avgPostMealDriftMinutes,
                            mirrorMode ? "off-track" : "drift",
                            analysis.baselineDriftPer90m,
                            analysis.hasSlumpSignal ? " — try a 10m walk or NSDR after lunch." : " — steady energy!"
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if analysis.mealCount > 0 {
                Text(analysis.hasSlumpSignal ? "Slump Detected" : "Steady")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(analysis.hasSlumpSignal ? .orange : .green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .liquidGlassCapsule(tint: analysis.hasSlumpSignal ? .orange : .green)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 18)
    }
}
