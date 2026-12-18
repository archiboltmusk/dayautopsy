import DayAutopsyCore
import SwiftUI

struct MirrorDashboardView: View {
    @ObservedObject var monitor: WorkspaceMonitor
    @ObservedObject var licenseManager: LicenseManager
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false

    private var stats: (focusSeconds: Int, driftSeconds: Int, neutralSeconds: Int, escapes: Int, bestStreakSeconds: Int) {
        monitor.selectedStats
    }

    private var displayedEvents: [AttentionEvent] {
        monitor.selectedEvents
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                // History range switcher
                HStack(spacing: 12) {
                    Picker("Range", selection: $monitor.selectedRange) {
                        ForEach(HistoryRange.allCases) { range in
                            Text(range.rawValue).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 240)

                    if monitor.isIdle {
                        Label("Paused · AFK (\(WorkspaceMonitor.formatCompactDuration(monitor.idleSeconds)))", systemImage: "moon.zzz.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.orange.opacity(0.14)))
                    }

                    Spacer()

                    Text("\(displayedEvents.count) switches in \(monitor.selectedRange.rawValue)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Hero row: Focus Score Ring + 3 Vital Metrics
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(minimum: 230), spacing: 12),
                        GridItem(.flexible(minimum: 150), spacing: 12),
                        GridItem(.flexible(minimum: 150), spacing: 12),
                        GridItem(.flexible(minimum: 150), spacing: 12)
                    ],
                    spacing: 12
                ) {
                    FocusScoreRingCard(
                        score: monitor.selectedFocusScore,
                        label: monitor.selectedFocusScoreLabel,
                        longestStreakSeconds: stats.bestStreakSeconds
                    )

                    metricCard(
                        title: "Deep Focus",
                        value: WorkspaceMonitor.formatDetailedDuration(stats.focusSeconds),
                        subtitle: String(format: "Target: %.1fh", monitor.selectedTargetHours),
                        tint: .green
                    )
                    metricCard(
                        title: "Drift Time",
                        value: WorkspaceMonitor.formatDetailedDuration(stats.driftSeconds),
                        subtitle: "High-novelty escapes",
                        tint: .red
                    )
                    metricCard(
                        title: "Attention Escapes",
                        value: "\(stats.escapes)",
                        subtitle: "Focus → Drift switches",
                        tint: .orange
                    )
                }

                // Native Swift Charts Row
                HStack(alignment: .top, spacing: 12) {
                    GhostPacerChartView(
                        series: monitor.cumulativeSeries,
                        deltaMinutes: monitor.twinDeltaMinutes,
                        isPro: licenseManager.isPro,
                        onUnlockPro: { licenseManager.showLicenseSheet = true }
                    )
                    HourlyStackedBarChartView(buckets: monitor.hourlyBreakdown)
                }

                DualTrackDNAStripView(
                    blueprint: monitor.activeBlueprint,
                    events: displayedEvents,
                    isPro: licenseManager.isPro,
                    onUnlockPro: { licenseManager.showLicenseSheet = true }
                )

                // Top Apps Ranked Chart + Recent Switches side-by-side
                HStack(alignment: .top, spacing: 12) {
                    TopTargetsChartView(targets: monitor.topTargets) { key, category in
                        monitor.setCategory(category, forKey: key)
                    }
                    .frame(maxWidth: .infinity)

                    recentSwitchesSection
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(20)
        }
        .frame(minWidth: 920, minHeight: 680)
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
                AutopsyReceiptExporter.exportPNG(monitor: monitor)
            } label: {
                Label("Export Receipt", systemImage: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.bordered)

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
                Text(monitor.isIdle ? "AFK (paused)" : (monitor.currentDomain.isEmpty ? monitor.currentAppName : "\(monitor.currentAppName) · \(monitor.currentDomain)"))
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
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
                Text("\(displayedEvents.count) events")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if displayedEvents.isEmpty {
                Text("No app switches recorded for \(monitor.selectedRange.rawValue).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(displayedEvents.prefix(8)), id: \.id) { event in
                        HStack(spacing: 10) {
                            Text(event.timestamp, format: monitor.selectedRange == .last7Days ? .dateTime.weekday(.abbreviated).hour().minute() : .dateTime.hour().minute())
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: monitor.selectedRange == .last7Days ? 74 : 44, alignment: .leading)

                            Circle()
                                .fill(badgeColor(for: event.category))
                                .frame(width: 7, height: 7)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.appName)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                if !event.domainOrTitle.isEmpty {
                                    Text(event.domainOrTitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }

                            Spacer()

                            if event.isEscapeFromFocus {
                                Text("↗")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(Color.red.opacity(0.14)))
                            }

                            Text(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 52, alignment: .trailing)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)

                        Divider()
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func badgeColor(for category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus: return .green
        case .neutralUtility: return .gray
        case .drift: return .red
        }
    }
}
