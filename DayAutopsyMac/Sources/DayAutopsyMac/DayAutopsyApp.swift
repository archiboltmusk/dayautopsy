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
        .defaultSize(width: 1020, height: 740)

        MenuBarExtra {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(monitor.statusColor)
                        .frame(width: 9, height: 9)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(monitor.currentAppName)
                            .font(.subheadline.weight(.semibold))
                        if !monitor.currentDomain.isEmpty {
                            Text(monitor.currentDomain)
                                .font(.caption)
                                .foregroundStyle(.secondary)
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
                    statPill(label: "Drift", value: WorkspaceMonitor.formatCompactDuration(monitor.driftSecondsToday), color: .red)
                    statPill(label: "Escapes", value: "\(monitor.escapeCountToday)", color: .orange)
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

                    Button {
                        monitor.toggleMonitoring()
                    } label: {
                        Label(
                            monitor.isRunning ? "Pause Tracking" : "Resume Tracking",
                            systemImage: monitor.isRunning ? "pause.circle" : "play.circle"
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .liquidGlassButton()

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
            .frame(width: 280)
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
