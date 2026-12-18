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

            HStack(spacing: 0) {
                sidebar
                    .frame(width: 224)

                Divider().opacity(0.35)

                VStack(spacing: 0) {
                    topBar
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)

                    Divider().opacity(0.28)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if monitor.showDriftBanner {
                                driftInterventionBanner
                            }

                            if monitor.automationPermissionDenied {
                                automationPermissionBanner
                            }

                            switch monitor.selectedTab {
                            case .today:
                                todayView
                            case .timeline:
                                timelineView
                            case .insights:
                                insightsView
                            case .inbox:
                                inboxAndRulesView
                            }
                        }
                        .padding(24)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 1000, minHeight: 720)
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
        .alert("Delete all local data?", isPresented: $monitor.showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Everything", role: .destructive) {
                monitor.deleteAllData()
            }
        } message: {
            Text("This permanently removes all logged events, custom rules, and study keywords from this Mac.")
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Brand header
            HStack(spacing: 10) {
                BrandMarkView(size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text("DayAutopsy")
                        .font(.system(size: 15, weight: .bold))
                    Text(licenseManager.isPro ? licenseManager.tier.rawValue : "Free Edition")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(licenseManager.isPro ? .green : .secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 18)

            // Navigation tabs
            VStack(spacing: 4) {
                ForEach(DashboardTab.allCases) { tab in
                    sidebarRow(tab)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            // Quick utility controls
            VStack(spacing: 8) {
                Button {
                    monitor.mirrorModeEnabled.toggle()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: monitor.mirrorModeEnabled ? "circle.lefthalf.filled" : "flame.fill")
                            .font(.caption)
                            .foregroundStyle(monitor.mirrorModeEnabled ? .teal : .orange)
                        Text(monitor.mirrorModeEnabled ? "Mirror Mode On" : "Standard Mode")
                            .font(.caption.weight(.medium))
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )

                Button {
                    licenseManager.showLicenseSheet = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: licenseManager.isPro ? "checkmark.seal.fill" : "sparkles")
                            .font(.caption)
                            .foregroundStyle(licenseManager.isPro ? .green : .blue)
                        Text(licenseManager.isPro ? "Manage License" : "Upgrade to Pro")
                            .font(.caption.weight(.semibold))
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill((licenseManager.isPro ? Color.green : Color.blue).opacity(0.11))
                )
            }
            .padding(.horizontal, 12)

            // Pinned Live Session card with real macOS app icon
            HStack(spacing: 10) {
                MacAppIconView(bundleIdentifier: monitor.currentBundleID, appName: monitor.currentAppName, size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(monitor.statusColor)
                            .frame(width: 6, height: 6)
                        Text(monitor.isIdle ? "AFK · Paused" : monitor.currentAppName)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    Text(monitor.currentDomain.isEmpty ? (monitor.isRunning ? "Tracking live" : "Paused") : monitor.currentDomain)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .liquidGlassCard(cornerRadius: 14, tint: monitor.statusColor)
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
        .background(Color.black.opacity(0.18))
    }

    private func sidebarRow(_ tab: DashboardTab) -> some View {
        let isSelected = (monitor.selectedTab == tab)
        return Button {
            monitor.selectedTab = tab
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .frame(width: 18)

                Text(tab.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)

                Spacer()

                if tab == .inbox && !uncategorized.isEmpty {
                    Text("\(uncategorized.count)")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.cyan.opacity(0.85)))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.11))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7)
                        )
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Minimal Top Bar

    private var topBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(monitor.selectedTab.rawValue)
                    .font(.title2.weight(.bold))
                Text("\(monitor.activeBlueprint.name) • \(displayedEvents.count) switches")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("Range", selection: $monitor.selectedRange) {
                ForEach(HistoryRange.allCases) { range in
                    Text(range.rawValue).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 210)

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
                Divider()
                Button {
                    AutopsyReceiptExporter.exportYPTProofPNG(monitor: monitor)
                } label: {
                    Label("Export Group Check-In (YPT)", systemImage: "person.2.badge.key")
                }
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()

            Button(monitor.isRunning ? "Pause" : "Resume") {
                monitor.toggleMonitoring()
            }
            .liquidGlassButton(prominent: true)
            .tint(monitor.isRunning ? .secondary : .green)
        }
    }

    private var quickActionStrip: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(ReferenceBlueprint.allPresets) { preset in
                    Button {
                        monitor.selectBlueprint(preset)
                    } label: {
                        HStack {
                            Text(preset.name)
                            if preset.name == monitor.activeBlueprint.name {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Label(monitor.activeBlueprint.shortName, systemImage: "calendar.badge.clock")
                    .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()

            Menu {
                ForEach(StudyStack.allCases) { stack in
                    Button {
                        monitor.selectStudyStack(stack)
                    } label: {
                        HStack {
                            Text(stack.rawValue)
                            if stack == monitor.studyStack {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Label(monitor.studyStack.shortLabel, systemImage: "books.vertical")
                    .font(.caption.weight(.semibold))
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
                Label("Log Offline", systemImage: "plus.circle")
                    .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()

            Menu {
                Button("+10 MCQs") { monitor.addMCQs(10) }
                Button("+25 MCQs") { monitor.addMCQs(25) }
                Button("+50 MCQs") { monitor.addMCQs(50) }
                Divider()
                Button("Reset Today's MCQs", role: .destructive) { monitor.resetMCQsToday() }
            } label: {
                Label("\(monitor.mcqsSolvedToday)/\(monitor.dailyMcqGoal) Qs", systemImage: "checklist")
                    .font(.caption.weight(.semibold).monospacedDigit())
            }
            .liquidGlassButton()

            Spacer()

            if monitor.mcqStreakDays > 0 {
                Text("\(monitor.mcqStreakDays)d MCQ streak")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .liquidGlassCapsule(tint: .cyan)
            }
        }
    }

    // MARK: - Today Tab

    private var todayView: some View {
        VStack(alignment: .leading, spacing: 18) {
            quickActionStrip

            // Asymmetric hero: Focus Score ring left + 3 quiet vital rows right
            HStack(alignment: .top, spacing: 14) {
                FocusScoreRingCard(
                    score: monitor.selectedFocusScore,
                    label: monitor.selectedFocusScoreLabel,
                    longestStreakSeconds: stats.bestStreakSeconds,
                    mirrorMode: monitor.mirrorModeEnabled
                )
                .frame(maxWidth: 310)

                VStack(spacing: 10) {
                    quietStatRow(
                        icon: "bolt.fill",
                        title: "Deep Focus",
                        value: WorkspaceMonitor.formatDetailedDuration(stats.focusSeconds),
                        detail: String(format: "Target %.1fh", monitor.selectedTargetHours),
                        tint: .green
                    )
                    quietStatRow(
                        icon: monitor.mirrorModeEnabled ? "water.waves" : "exclamationmark.triangle.fill",
                        title: monitor.driftTitle,
                        value: WorkspaceMonitor.formatDetailedDuration(stats.driftSeconds),
                        detail: monitor.mirrorModeEnabled ? "Unplanned detours" : "High-novelty escapes",
                        tint: monitor.driftColor
                    )
                    quietStatRow(
                        icon: "arrow.up.right",
                        title: monitor.escapeTitle,
                        value: "\(stats.escapes)",
                        detail: "Focus → Drift switches",
                        tint: .orange
                    )
                }
                .frame(maxWidth: .infinity)
            }

            protocolBriefCard(monitor.protocolBrief)

            BioPulseStripView(monitor: monitor)

            OpenLoopAnchorCard(monitor: monitor)

            DualTrackDNAStripView(
                blueprint: monitor.activeBlueprint,
                events: monitor.selectedEvents,
                isPro: licenseManager.isPro,
                mirrorMode: monitor.mirrorModeEnabled,
                selectedRange: monitor.selectedRange,
                actualFocusSeconds: stats.focusSeconds,
                studyStack: monitor.studyStack,
                selectedBlockID: $monitor.selectedTwinBlockID,
                onUnlockPro: { licenseManager.showLicenseSheet = true }
            )

            // Compact Top Apps preview with real macOS icons
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Top Sessions")
                        .font(.headline)
                    Spacer()
                    Button("View full timeline →") {
                        monitor.selectedTab = .timeline
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                }

                if displayedEvents.isEmpty {
                    emptyStateView(
                        icon: "sparkles",
                        title: "Quiet slate for \(monitor.selectedRange.rawValue)",
                        subtitle: "Keep studying in Anki, Marrow, Preview, or your browser — switches appear here automatically."
                    )
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(monitor.topTargets.prefix(3)) { target in
                            let match = monitor.selectedEvents.first {
                                monitor.overrideKey(appName: $0.appName, domain: $0.domainOrTitle) == target.key
                            }
                            HStack(spacing: 10) {
                                MacAppIconView(
                                    bundleIdentifier: match?.bundleIdentifier ?? "",
                                    appName: match?.appName ?? target.detail,
                                    size: 28
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(target.displayName)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                    Text(WorkspaceMonitor.formatDetailedDuration(target.totalSeconds))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(categoryColor(target.category))
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.primary.opacity(0.045))
                            )
                        }
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(cornerRadius: 20)
        }
    }

    // MARK: - Timeline Tab (Rize-inspired vertical timeline)

    private var timelineView: some View {
        let filtered = monitor.filteredTimelineEvents
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Text("Vertical Activity Log")
                    .font(.headline)

                Picker("Filter", selection: $monitor.timelineFilter) {
                    ForEach(TimelineFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)

                Spacer()

                Button {
                    monitor.sortChronological.toggle()
                } label: {
                    Label(
                        monitor.sortChronological ? "Oldest first" : "Latest first",
                        systemImage: monitor.sortChronological ? "arrow.up" : "arrow.down"
                    )
                    .font(.caption.weight(.semibold))
                }
                .liquidGlassButton()
            }

            if filtered.isEmpty {
                emptyStateView(
                    icon: "clock",
                    title: "No matching events for \(monitor.selectedRange.rawValue)",
                    subtitle: "Switch filter pills or keep studying to populate your vertical timeline."
                )
            } else {
                VStack(spacing: 6) {
                    ForEach(filtered.prefix(monitor.timelineDisplayLimit), id: \.id) { event in
                        let key = monitor.overrideKey(appName: event.appName, domain: event.domainOrTitle)
                        let accent = categoryColor(event.category)

                        HStack(spacing: 12) {
                            Text(event.timestamp, format: monitor.selectedRange == .last7Days ? .dateTime.weekday(.abbreviated).hour().minute() : .dateTime.hour().minute())
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: monitor.selectedRange == .last7Days ? 76 : 46, alignment: .leading)

                            RoundedRectangle(cornerRadius: 2)
                                .fill(accent)
                                .frame(width: 3, height: 28)

                            MacAppIconView(bundleIdentifier: event.bundleIdentifier, appName: event.appName, size: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.domainOrTitle.isEmpty ? event.appName : event.domainOrTitle)
                                    .font(.callout.weight(.medium))
                                    .lineLimit(1)
                                Text(event.domainOrTitle.isEmpty ? "Native App" : event.appName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if event.isEscapeFromFocus {
                                Label("Escape", systemImage: "arrow.up.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(monitor.driftColor)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .liquidGlassCapsule(tint: monitor.driftColor)
                            }

                            Text(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 58, alignment: .trailing)

                            HStack(spacing: 3) {
                                quickTagButton("F", active: event.category == .deepFocus, tint: .green) {
                                    monitor.setCategory(.deepFocus, forKey: key)
                                }
                                quickTagButton("N", active: event.category == .neutralUtility, tint: .gray) {
                                    monitor.setCategory(.neutralUtility, forKey: key)
                                }
                                quickTagButton("D", active: event.category == .drift, tint: monitor.driftColor) {
                                    monitor.setCategory(.drift, forKey: key)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.primary.opacity(0.04))
                        )
                    }

                    if filtered.count > monitor.timelineDisplayLimit {
                        Button("Show more (\(filtered.count - monitor.timelineDisplayLimit) remaining)") {
                            monitor.timelineDisplayLimit += 50
                        }
                        .liquidGlassButton()
                        .padding(.top, 6)
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 20)
    }

    // MARK: - Insights Tab

    private var insightsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            GhostPacerChartView(
                series: monitor.cumulativeSeries,
                deltaMinutes: monitor.twinDeltaMinutes,
                isPro: licenseManager.isPro,
                onUnlockPro: { licenseManager.showLicenseSheet = true }
            )

            HStack(alignment: .top, spacing: 14) {
                HourlyStackedBarChartView(buckets: monitor.hourlyBreakdown, mirrorMode: monitor.mirrorModeEnabled)
                    .frame(maxWidth: .infinity)

                TopTargetsChartView(targets: monitor.topTargets, mirrorMode: monitor.mirrorModeEnabled) { key, category in
                    monitor.setCategory(category, forKey: key)
                }
                .frame(maxWidth: .infinity)
            }

            GrandTestAndDecaySection(monitor: monitor)

            MealSlumpInsightsCard(events: monitor.allEvents, mirrorMode: monitor.mirrorModeEnabled)
        }
    }

    // MARK: - Inbox & Rules Tab

    private var inboxAndRulesView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Uncategorized Inbox
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Uncategorized Inbox", systemImage: "tray.full")
                        .font(.headline)
                    Spacer()
                    Text("Tag once — applies across your entire history")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if uncategorized.isEmpty {
                    emptyStateView(
                        icon: "checkmark.circle.fill",
                        title: "Inbox zero",
                        subtitle: "Every active app and website in this window is already categorized."
                    )
                } else {
                    ForEach(uncategorized) { target in
                        let match = monitor.selectedEvents.first {
                            monitor.overrideKey(appName: $0.appName, domain: $0.domainOrTitle) == target.key
                        }
                        HStack(spacing: 12) {
                            MacAppIconView(
                                bundleIdentifier: match?.bundleIdentifier ?? "",
                                appName: match?.appName ?? target.detail,
                                size: 24
                            )
                            VStack(alignment: .leading, spacing: 1) {
                                Text(target.displayName)
                                    .font(.callout.weight(.medium))
                                Text(target.detail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(WorkspaceMonitor.formatDetailedDuration(target.totalSeconds))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                quickTagButton("F", active: false, tint: .green) {
                                    monitor.setCategory(.deepFocus, forKey: target.key)
                                }
                                quickTagButton("N", active: false, tint: .gray) {
                                    monitor.setCategory(.neutralUtility, forKey: target.key)
                                }
                                quickTagButton("D", active: false, tint: monitor.driftColor) {
                                    monitor.setCategory(.drift, forKey: target.key)
                                }
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.045)))
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(cornerRadius: 20)

            // Custom rules
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Your Custom Rules")
                        .font(.headline)
                    Spacer()
                    Text("\(monitor.customOverrides.count) rules")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if monitor.customOverrides.isEmpty {
                    Text("No custom overrides yet. Tag any app or domain above to save a permanent rule.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(monitor.customOverrides.keys.sorted(), id: \.self) { key in
                        let rawCat = monitor.customOverrides[key] ?? ""
                        let cat = AttentionCategory(rawValue: rawCat) ?? .neutralUtility
                        HStack(spacing: 10) {
                            Circle().fill(categoryColor(cat)).frame(width: 7, height: 7)
                            Text(key.replacingOccurrences(of: "domain:", with: "").replacingOccurrences(of: "app:", with: ""))
                                .font(.callout.weight(.medium))
                            Text(key.hasPrefix("domain:") ? "Domain" : "App")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(cat == .deepFocus ? "Focus" : (cat == .drift ? (monitor.mirrorModeEnabled ? "Off-Track" : "Drift") : "Neutral"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(categoryColor(cat))
                            Button {
                                monitor.removeOverride(forKey: key)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Reset rule to default")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.035)))
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(cornerRadius: 20)

            // Custom Study Keywords card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Custom Study Keywords", systemImage: "text.magnifyingglass")
                        .font(.headline)
                    Spacer()
                    Text("\(monitor.focusTitleKeywords.count) built-in + \(monitor.customKeywords.count) custom")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("YouTube and browser tabs matching these keywords are promoted to Deep Focus automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    TextField("e.g. robbins, surgery notes, eeg", text: $monitor.keywordDraft)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { monitor.addCustomKeyword() }

                    Button("Add") {
                        monitor.addCustomKeyword()
                    }
                    .liquidGlassButton(prominent: true)
                    .disabled(monitor.keywordDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if !monitor.customKeywords.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(monitor.customKeywords, id: \.self) { keyword in
                                HStack(spacing: 5) {
                                    Text(keyword)
                                        .font(.caption.weight(.medium))
                                    Button {
                                        monitor.removeCustomKeyword(keyword)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .liquidGlassCapsule(tint: .green)
                            }
                        }
                    }
                }
            }
            .padding(18)
            .liquidGlassCard(cornerRadius: 20)

            // Bevel-style Smart Coaching Notifications card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Coaching Notifications", systemImage: "bell.badge.waveform")
                        .font(.headline)
                    Spacer()
                    let readiness = CoachingNotificationEngine.computeReadinessScore(monitor: monitor)
                    Text("Readiness \(readiness)% · \(CoachingNotificationEngine.shared.sentCountToday())/\(monitor.coachingCadence.dailyCap) today")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: .cyan)
                }

                Toggle(isOn: Binding(
                    get: { monitor.coachingNotificationsEnabled },
                    set: { monitor.setCoachingNotificationsEnabled($0) }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Enable Smart Coaching Pushes")
                            .font(.callout.weight(.medium))
                        Text("Native macOS notifications with Start Recovery, NSDR, and +25 MCQ action buttons. Never interrupts active Locked/Deep Flow blocks.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                HStack(spacing: 12) {
                    Picker("Cadence", selection: Binding(
                        get: { monitor.coachingCadence },
                        set: { monitor.selectCoachingCadence($0) }
                    )) {
                        ForEach(CoachingCadence.allCases) { cadence in
                            Text(cadence.rawValue).tag(cadence)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 260)

                    Text(monitor.coachingCadence.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    Button {
                        if !monitor.coachingNotificationsEnabled {
                            monitor.setCoachingNotificationsEnabled(true)
                        }
                        CoachingNotificationEngine.shared.sendTestBrief(monitor: monitor)
                    } label: {
                        Label("Send Test Brief", systemImage: "paperplane")
                            .font(.caption.weight(.semibold))
                    }
                    .liquidGlassButton()
                }
            }
            .padding(18)
            .liquidGlassCard(cornerRadius: 20)

            // App & Data Privacy card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("App & Data Privacy", systemImage: "lock.shield")
                        .font(.headline)
                    Spacer()
                    Text("100% local · Zero cloud")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

                Toggle(isOn: Binding(
                    get: { monitor.launchAtLoginEnabled },
                    set: { monitor.setLaunchAtLogin($0) }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Launch at Login")
                            .font(.callout.weight(.medium))
                        Text("Starts quietly in the menu bar when you sign in to macOS.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Toggle(isOn: Binding(
                    get: { monitor.acousticCuesEnabled },
                    set: { monitor.setAcousticCues($0) }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Acoustic Focus Cues")
                            .font(.callout.weight(.medium))
                        Text("Subtle harmonic chimes at block start, 90m lock-in, and recovery end.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Toggle(isOn: Binding(
                    get: { monitor.sleepDebtGateEnabled },
                    set: { _ in monitor.toggleSleepDebtGate() }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sleep-Debt Target Gate")
                            .font(.callout.weight(.medium))
                        Text("Automatically softens today's Reference Twin target after late-night screen activity (00:30–04:30).")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                if let error = monitor.launchAtLoginError {
                    Text(error)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }

                Divider().opacity(0.35)

                HStack(spacing: 10) {
                    Button {
                        monitor.exportCSV()
                    } label: {
                        Label("Export CSV", systemImage: "tablecells")
                    }
                    .liquidGlassButton()

                    Button {
                        monitor.revealDataFile()
                    } label: {
                        Label("Reveal events.json", systemImage: "folder")
                    }
                    .liquidGlassButton()

                    Spacer()

                    Button(role: .destructive) {
                        monitor.showDeleteConfirmation = true
                    } label: {
                        Label("Delete All Data", systemImage: "trash")
                    }
                    .liquidGlassButton()
                    .tint(.red)
                }
            }
            .padding(18)
            .liquidGlassCard(cornerRadius: 20)
        }
    }

    // MARK: - Components

    private func quietStatRow(icon: String, title: String, value: String, detail: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxHeight: .infinity)
        .liquidGlassCard(cornerRadius: 16)
    }

    private func protocolBriefCard(_ brief: ProtocolBrief) -> some View {
        let accent = brief.severity.accentColor(mirrorMode: monitor.mirrorModeEnabled)
        return HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 2)
                .fill(accent)
                .frame(width: 3)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(brief.headline)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    if monitor.recoveryCompletedToday > 0 {
                        Text("\(monitor.recoveryCompletedToday) sprint\(monitor.recoveryCompletedToday == 1 ? "" : "s") completed")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.green)
                    }
                }

                Text(brief.evidence)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(alignment: .top, spacing: 16) {
                    ForEach(Array(brief.steps.enumerated()), id: \.offset) { idx, step in
                        HStack(alignment: .top, spacing: 6) {
                            Text("\(idx + 1).")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(accent)
                            Text(step)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 8)

            if let label = brief.primaryActionLabel {
                Button(label) {
                    if monitor.recoveryRemainingSeconds > 0 {
                        monitor.cancelRecoveryBlock()
                    } else {
                        monitor.startRecoveryBlock(minutes: brief.recoveryMinutes, switchToAnchor: true)
                    }
                }
                .liquidGlassButton(prominent: monitor.recoveryRemainingSeconds == 0)
                .tint(monitor.recoveryRemainingSeconds > 0 ? .secondary : .green)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 18, tint: accent)
    }

    private var automationPermissionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.trianglebadge.exclamationmark")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Browser Automation access denied")
                    .font(.subheadline.weight(.semibold))
                Text("Allow DayAutopsy in System Settings → Privacy & Security → Automation to read active browser domains and lecture titles.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings") {
                monitor.openAutomationSettings()
            }
            .liquidGlassButton(prominent: true)
            .tint(.orange)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, tint: .orange)
    }

    private var driftInterventionBanner: some View {
        let brief = monitor.protocolBrief
        let accent = brief.severity.accentColor(mirrorMode: monitor.mirrorModeEnabled)
        return HStack(alignment: .center, spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(accent)
                .frame(width: 3, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(brief.headline)
                    .font(.subheadline.weight(.semibold))
                Text(brief.evidence)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Snooze 15m") {
                monitor.snoozeDriftNudge(minutes: 15)
            }
            .liquidGlassButton()
            Button("Return to Focus (25m)") {
                monitor.startRecoveryBlock(minutes: 25, switchToAnchor: true)
            }
            .liquidGlassButton(prominent: true)
            .tint(.green)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, tint: accent)
    }

    private func quickTagButton(_ label: String, active: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 22, height: 20)
                .foregroundStyle(active ? .white : tint)
                .background(
                    Capsule().fill(active ? tint : tint.opacity(0.14))
                )
        }
        .buttonStyle(.plain)
    }

    private func emptyStateView(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    private func categoryColor(_ category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus: return .green
        case .neutralUtility: return .gray
        case .drift: return monitor.driftColor
        }
    }
}
