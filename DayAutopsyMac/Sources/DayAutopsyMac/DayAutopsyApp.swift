import AppKit
import SwiftUI

@main
struct DayAutopsyApp: App {
    @StateObject private var monitor = WorkspaceMonitor()
    @StateObject private var licenseManager = LicenseManager()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("DayAutopsy — Reality Mirror", id: "reality-mirror") {
            MirrorDashboardView(monitor: monitor, licenseManager: licenseManager)
        }
        .defaultSize(width: 1100, height: 760)
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    MacAppIconView(
                        bundleIdentifier: monitor.currentBundleID,
                        appName: monitor.currentAppName,
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(monitor.statusColor)
                                .frame(width: 7, height: 7)
                            Text(monitor.currentAppName)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                        }
                        if !monitor.currentDomain.isEmpty {
                            Text(monitor.currentDomain)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Text(licenseManager.isPro ? licenseManager.tier.rawValue : "Free")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(licenseManager.isPro ? .green : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(tint: licenseManager.isPro ? .green : nil)
                }

                HStack(spacing: 10) {
                    statPill(label: "Focus", value: WorkspaceMonitor.formatCompactDuration(monitor.focusSecondsToday), color: .green)
                    statPill(label: monitor.mirrorModeEnabled ? "Off-Track" : "Drift", value: WorkspaceMonitor.formatCompactDuration(monitor.driftSecondsToday), color: monitor.driftColor)
                    statPill(label: "MCQs", value: "\(monitor.mcqsSolvedToday)", color: .cyan)
                }

                // Quick MCQ Counter row
                HStack(spacing: 6) {
                    Text("\(monitor.mcqsSolvedToday)/\(monitor.dailyMcqGoal) Qs")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("+25") { monitor.addMCQs(25) }
                        .font(.caption2.weight(.bold))
                        .buttonStyle(.plain)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(tint: .cyan)
                    Button("+50") { monitor.addMCQs(50) }
                        .font(.caption2.weight(.bold))
                        .buttonStyle(.plain)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(tint: .cyan)
                }

                // Live deterministic status brief (zero gimmick)
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(monitor.protocolBrief.severity.accentColor(mirrorMode: monitor.mirrorModeEnabled))
                        .frame(width: 2.5, height: 18)
                    Text(monitor.protocolBrief.headline)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.05)))

                VStack(spacing: 8) {
                    Button {
                        if monitor.recoveryRemainingSeconds > 0 {
                            monitor.cancelRecoveryBlock()
                        } else {
                            monitor.startRecoveryBlock(minutes: 25, switchToAnchor: true)
                        }
                    } label: {
                        Label(
                            monitor.recoveryRemainingSeconds > 0 ? "Cancel Recovery Sprint" : "Start 25m Recovery Block",
                            systemImage: monitor.recoveryRemainingSeconds > 0 ? "stop.circle" : "timer"
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .liquidGlassButton(prominent: true)
                    .tint(monitor.recoveryRemainingSeconds > 0 ? .secondary : .green)

                    Button {
                        openWindow(id: "reality-mirror")
                        NSApp.activate(ignoringOtherApps: true)
                    } label: {
                        Label("Open Reality Mirror", systemImage: "rectangle.split.2x1")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .liquidGlassButton()

                    Menu {
                        Section("Deep Focus") {
                            Button("Hardcopy Notes · 30m") {
                                monitor.logOfflineBlock(label: "Hardcopy Notes", minutes: 30, category: .deepFocus)
                            }
                            Button("Hardcopy Notes · 60m") {
                                monitor.logOfflineBlock(label: "Hardcopy Notes", minutes: 60, category: .deepFocus)
                            }
                            Button("iPad / Marrow App · 30m") {
                                monitor.logOfflineBlock(label: "iPad / Marrow App", minutes: 30, category: .deepFocus)
                            }
                            Button("iPad / Marrow App · 60m") {
                                monitor.logOfflineBlock(label: "iPad / Marrow App", minutes: 60, category: .deepFocus)
                            }
                        }
                        Section("Neutral / Duty") {
                            Button("Ward Duty / Rounds · 60m") {
                                monitor.logOfflineBlock(label: "Ward Duty / Rounds", minutes: 60, category: .neutralUtility)
                            }
                            Button("Planned Break / Meal · 30m") {
                                monitor.logOfflineBlock(label: "Planned Break / Meal", minutes: 30, category: .neutralUtility)
                            }
                        }
                    } label: {
                        Label("Log Offline Block", systemImage: "plus.circle")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .liquidGlassButton()

                    HStack(spacing: 8) {
                        Button {
                            monitor.toggleMonitoring()
                        } label: {
                            Label(
                                monitor.isRunning ? "Pause" : "Resume",
                                systemImage: monitor.isRunning ? "pause.circle" : "play.circle"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .liquidGlassButton()

                        Button {
                            monitor.mirrorModeEnabled.toggle()
                        } label: {
                            Label(
                                monitor.mirrorModeEnabled ? "Mirror" : "Standard",
                                systemImage: "circle.lefthalf.filled"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .liquidGlassButton()
                    }

                    Button(role: .destructive) {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        Label("Quit DayAutopsy", systemImage: "power")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderless)
                    .padding(.top, 2)
                }
            }
            .padding(14)
            .frame(width: 296)
        } label: {
            Text(monitor.eyeBreakPulse ? "◉ 20-20-20" : monitor.statusBadge)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
        }
        .menuBarExtraStyle(.window)
    }

    private func statPill(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .liquidGlassCard(cornerRadius: 12, tint: color)
    }
}
