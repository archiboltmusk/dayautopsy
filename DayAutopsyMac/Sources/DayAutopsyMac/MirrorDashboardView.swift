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
        monitor.sortedDisplayedEvents
    }

    private var uncategorized: [AttentionTargetSummary] {
        monitor.uncategorizedTargets
    }

    var body: some View {
        ZStack {
            LiquidGlassBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    // Soft Drift Intervention Banner (after 10m continuous drift)
                    if monitor.showDriftBanner {
                        driftInterventionBanner
                    }

                    // History range switcher + status pills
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
                                .padding(.vertical, 5)
                                .liquidGlassCapsule(tint: .orange)
                        }

                        if !uncategorized.isEmpty {
                            Label("\(uncategorized.count) untagged", systemImage: "tray.full.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.cyan)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .liquidGlassCapsule(tint: .cyan)
                        }

                        Spacer()

                        Text("\(displayedEvents.count) switches in \(monitor.selectedRange.rawValue)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Rize-style Uncategorized Inbox
                    if !uncategorized.isEmpty {
                        uncategorizedInboxCard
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
                            title: monitor.driftTitle,
                            value: WorkspaceMonitor.formatDetailedDuration(stats.driftSeconds),
                            subtitle: monitor.mirrorModeEnabled ? "Unplanned detours" : "High-novelty escapes",
                            tint: monitor.driftColor
                        )
                        metricCard(
                            title: monitor.escapeTitle,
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
                        events: monitor.selectedEvents,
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
                .padding(22)
            }
        }
        .frame(minWidth: 960, minHeight: 720)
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
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("DayAutopsy — Reality Mirror")
                    .font(.title2.weight(.semibold))
                Text("\(monitor.activeBlueprint.name) • \(monitor.activeBlueprint.subtitle)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Mirror Mode toggle (calm non-judgmental palette)
            Button {
                monitor.mirrorModeEnabled.toggle()
            } label: {
                Label(
                    monitor.mirrorModeEnabled ? "Mirror" : "Standard",
                    systemImage: monitor.mirrorModeEnabled ? "circle.lefthalf.filled" : "flame"
                )
                .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()
            .help("Toggle calm non-judgmental Mirror Mode palette")

            // Export Receipt PNG menu (Standard + Anonymous for YPT/Telegram)
            Menu {
                Button {
                    AutopsyReceiptExporter.exportPNG(monitor: monitor, hideAppNames: false)
                } label: {
                    Label("Export Full Receipt PNG", systemImage: "photo")
                }
                Button {
                    AutopsyReceiptExporter.exportPNG(monitor: monitor, hideAppNames: true)
                } label: {
                    Label("Export Anonymous PNG (Hide Apps)", systemImage: "eye.slash")
                }
            } label: {
                Label("Export Receipt", systemImage: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()

            Button {
                licenseManager.showLicenseSheet = true
            } label: {
                Label(
                    licenseManager.isPro ? licenseManager.tier.rawValue : "Upgrade to Pro",
                    systemImage: licenseManager.isPro ? "checkmark.seal.fill" : "lock.open"
                )
                .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()
            .tint(licenseManager.isPro ? .green : .blue)

            HStack(spacing: 6) {
                Circle()
                    .fill(monitor.statusColor)
                    .frame(width: 8, height: 8)
                Text(monitor.isIdle ? "AFK (paused)" : (monitor.currentDomain.isEmpty ? monitor.currentAppName : "\(monitor.currentAppName) · \(monitor.currentDomain)"))
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .liquidGlassCapsule(tint: monitor.statusColor)

            Button(monitor.isRunning ? "Pause" : "Resume") {
                monitor.toggleMonitoring()
            }
            .liquidGlassButton(prominent: true)
            .tint(monitor.isRunning ? .secondary : .green)
        }
    }

    private var driftInterventionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.title3)
                .foregroundStyle(monitor.mirrorModeEnabled ? .teal : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(WorkspaceMonitor.formatCompactDuration(monitor.continuousDriftSeconds)) continuous \(monitor.mirrorModeEnabled ? "off-track time" : "drift") detected")
                    .font(.subheadline.weight(.semibold))
                Text("No guilt — ready to jump back into your current focus block?")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Snooze 15m") {
                monitor.snoozeDriftNudge(minutes: 15)
            }
            .liquidGlassButton()
            Button("Got it") {
                monitor.showDriftBanner = false
            }
            .liquidGlassButton(prominent: true)
            .tint(.green)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, tint: monitor.mirrorModeEnabled ? .teal : .orange)
    }

    private var uncategorizedInboxCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Uncategorized Inbox", systemImage: "tray.full")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("Tag once — applies to history automatically")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            ForEach(uncategorized) { target in
                HStack(spacing: 10) {
                    Text(target.displayName)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Text(target.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(WorkspaceMonitor.formatDetailedDuration(target.totalSeconds))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        quickTagButton("F", tint: .green) {
                            monitor.setCategory(.deepFocus, forKey: target.key)
                        }
                        quickTagButton("N", tint: .gray) {
                            monitor.setCategory(.neutralUtility, forKey: target.key)
                        }
                        quickTagButton("D", tint: monitor.driftColor) {
                            monitor.setCategory(.drift, forKey: target.key)
                        }
                    }
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: .cyan)
    }

    private func quickTagButton(_ label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption2.weight(.bold))
                .frame(width: 22, height: 20)
        }
        .buttonStyle(.plain)
        .foregroundStyle(tint)
        .liquidGlassCapsule(tint: tint, interactive: true)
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
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: tint)
    }

    private var recentSwitchesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Context Switches")
                    .font(.headline)
                Spacer()
                Button {
                    monitor.sortChronological.toggle()
                } label: {
                    Label(
                        monitor.sortChronological ? "Oldest first" : "Latest first",
                        systemImage: monitor.sortChronological ? "arrow.up" : "arrow.down"
                    )
                    .font(.caption2.weight(.semibold))
                }
                .liquidGlassButton()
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
                                    .foregroundStyle(monitor.driftColor)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .liquidGlassCapsule(tint: monitor.driftColor)
                            }

                            Text(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 52, alignment: .trailing)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)

                        Divider().opacity(0.45)
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func badgeColor(for category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus: return .green
        case .neutralUtility: return .gray
        case .drift: return monitor.driftColor
        }
    }
}
