import DayAutopsyCore
import SwiftUI

struct MirrorDashboardView: View {
    @ObservedObject var monitor: WorkspaceMonitor
    @ObservedObject var licenseManager: LicenseManager
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4),
                    spacing: 12
                ) {
                    metricCard(
                        title: "Deep Focus",
                        value: WorkspaceMonitor.formatDetailedDuration(monitor.focusSecondsToday),
                        subtitle: String(format: "Target: %.1fh", monitor.activeBlueprint.totalFocusHours),
                        tint: .green
                    )
                    metricCard(
                        title: "Drift Time",
                        value: WorkspaceMonitor.formatDetailedDuration(monitor.driftSecondsToday),
                        subtitle: "High-novelty escapes",
                        tint: .red
                    )
                    metricCard(
                        title: "Attention Escapes",
                        value: "\(monitor.escapeCountToday)",
                        subtitle: "Focus → Drift switches",
                        tint: .orange
                    )
                    metricCard(
                        title: "Focus Ratio",
                        value: "\(Int((monitor.focusRatio * 100).rounded()))%",
                        subtitle: "Focus / (Focus + Drift)",
                        tint: .blue
                    )
                }

                DualTrackDNAStripView(
                    blueprint: monitor.activeBlueprint,
                    events: monitor.eventsToday,
                    isPro: licenseManager.isPro,
                    onUnlockPro: { licenseManager.showLicenseSheet = true }
                )

                recentSwitchesSection
            }
            .padding(20)
        }
        .frame(minWidth: 760, minHeight: 540)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            if !hasCompletedOnboarding {
                licenseManager.showOnboardingSheet = true
            }
        }
        .sheet(isPresented: $licenseManager.showOnboardingSheet) {
            OnboardingView {
                hasCompletedOnboarding = true
                licenseManager.showOnboardingSheet = false
            }
        }
        .sheet(isPresented: $licenseManager.showLicenseSheet) {
            LicenseView(licenseManager: licenseManager)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("DayAutopsy — Reality Mirror")
                    .font(.title2.weight(.semibold))
                Text("\(monitor.activeBlueprint.name) • \(monitor.activeBlueprint.subtitle)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                licenseManager.showLicenseSheet = true
            } label: {
                Label(
                    licenseManager.isPro ? licenseManager.tier.rawValue : "Upgrade to Pro",
                    systemImage: licenseManager.isPro ? "checkmark.seal.fill" : "lock.open"
                )
                .font(.caption.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .tint(licenseManager.isPro ? .green : .blue)

            HStack(spacing: 6) {
                Circle()
                    .fill(monitor.statusColor)
                    .frame(width: 8, height: 8)
                Text(monitor.currentDomain.isEmpty ? monitor.currentAppName : "\(monitor.currentAppName) · \(monitor.currentDomain)")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.primary.opacity(0.06)))

            Button(monitor.isRunning ? "Pause" : "Resume") {
                monitor.toggleMonitoring()
            }
            .buttonStyle(.borderedProminent)
            .tint(monitor.isRunning ? .secondary : .green)
        }
    }

    private func metricCard(title: String, value: String, subtitle: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var recentSwitchesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Context Switches")
                    .font(.headline)
                Spacer()
                Text("\(monitor.eventsToday.count) events today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if monitor.eventsToday.isEmpty {
                Text("No app switches recorded yet today. Keep working and DayAutopsy will populate your timeline.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(monitor.eventsToday.prefix(25)), id: \.id) { event in
                        HStack(spacing: 12) {
                            Text(event.timestamp, format: .dateTime.hour().minute().second())
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 72, alignment: .leading)

                            Circle()
                                .fill(badgeColor(for: event.category))
                                .frame(width: 8, height: 8)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.appName)
                                    .font(.subheadline.weight(.medium))
                                if !event.domainOrTitle.isEmpty {
                                    Text(event.domainOrTitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            if event.isEscapeFromFocus {
                                Text("↗ Escape")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.red.opacity(0.12)))
                            }

                            Text(event.category.shortLabel)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(badgeColor(for: event.category))
                                .frame(width: 52, alignment: .trailing)

                            Text(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 64, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)

                        Divider()
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
    }

    private func badgeColor(for category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus:
            return .green
        case .neutralUtility:
            return .gray
        case .drift:
            return .red
        }
    }
}
