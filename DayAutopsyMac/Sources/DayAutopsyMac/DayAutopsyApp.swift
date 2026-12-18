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
                    statPill(label: "Score", value: "\(monitor.selectedFocusScore)%", color: .blue)
                }

                VStack(spacing: 8) {
                    Button {
                        openWindow(id: "reality-mirror")
                        NSApp.activate(ignoringOtherApps: true)
                    } label: {
                        Label("Open Reality Mirror", systemImage: "rectangle.split.2x1")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .liquidGlassButton(prominent: true)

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
            Text(monitor.statusBadge)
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
