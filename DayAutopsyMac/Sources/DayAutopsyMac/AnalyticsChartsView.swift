import Charts
import DayAutopsyCore
import SwiftUI

struct FocusScoreRingCard: View {
    let score: Int
    let label: String
    let longestStreakSeconds: Int
    var mirrorMode: Bool = false

    private var progress: Double {
        max(0, min(1, Double(score) / 100.0))
    }

    private var ringColor: Color {
        if mirrorMode {
            switch score {
            case 80...100: return .green
            case 55...79: return .teal
            default: return Color(red: 0.48, green: 0.54, blue: 0.68)
            }
        }
        switch score {
        case 80...100: return .green
        case 55...79: return .blue
        case 30...54: return .orange
        default: return .red
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.10), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: max(0.02, progress))
                    .stroke(
                        AngularGradient(
                            colors: [ringColor.opacity(0.5), ringColor, ringColor.opacity(0.85)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 9, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: ringColor.opacity(0.35), radius: 6)
                    .animation(.easeOut(duration: 0.4), value: progress)

                VStack(spacing: 0) {
                    Text("\(score)")
                        .font(.title2.weight(.bold).monospacedDigit())
                    Text("/100")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 74, height: 74)

            VStack(alignment: .leading, spacing: 4) {
                Text("Focus Score")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(label)
                    .font(.headline)
                    .foregroundStyle(ringColor)
                Text("Best streak: \(WorkspaceMonitor.formatCompactDuration(longestStreakSeconds))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: ringColor)
    }
}

struct GhostPacerChartView: View {
    let series: [CumulativePoint]
    let deltaMinutes: Int
    let isPro: Bool
    var onUnlockPro: (() -> Void)? = nil

    private var deltaText: String {
        if deltaMinutes == 0 {
            return "On pace with Twin"
        }
        let absMin = abs(deltaMinutes)
        let h = absMin / 60
        let m = absMin % 60
        let formatted = h > 0 ? "\(h)h \(m)m" : "\(m)m"
        return deltaMinutes > 0 ? "+\(formatted) ahead" : "-\(formatted) behind"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cumulative Ghost Pacer")
                        .font(.headline)
                    Text("Deep focus hours vs. Reference Twin")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(deltaText)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(deltaMinutes >= 0 ? .green : .orange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .liquidGlassCapsule(tint: deltaMinutes >= 0 ? .green : .orange)
            }

            ZStack {
                Chart(series) { point in
                    if point.series == "Your Focus" {
                        AreaMark(
                            x: .value("Hour", point.hour),
                            y: .value("Focus Hours", point.cumulativeHours)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.green.opacity(0.38), Color.green.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("Hour", point.hour),
                            y: .value("Focus Hours", point.cumulativeHours),
                            series: .value("Series", point.series)
                        )
                        .foregroundStyle(Color.green)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                    } else if isPro {
                        LineMark(
                            x: .value("Hour", point.hour),
                            y: .value("Focus Hours", point.cumulativeHours),
                            series: .value("Series", point.series)
                        )
                        .foregroundStyle(Color.cyan.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 1.8, dash: [5, 4]))
                        .interpolationMethod(.catmullRom)
                    }
                }
                .chartXScale(domain: 6...24)
                .chartXAxis {
                    AxisMarks(values: [6, 9, 12, 15, 18, 21, 24]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
                        AxisValueLabel {
                            if let hour = value.as(Int.self) {
                                Text(String(format: "%02d", hour))
                                    .font(.caption2.monospacedDigit())
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel {
                            if let hrs = value.as(Double.self) {
                                Text("\(Int(hrs))h")
                                    .font(.caption2.monospacedDigit())
                            }
                        }
                    }
                }
                .frame(height: 190)

                if !isPro {
                    VStack {
                        Spacer()
                        Button {
                            onUnlockPro?()
                        } label: {
                            Label("Unlock Twin Curve (Pro)", systemImage: "lock.fill")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                        .liquidGlassCapsule(tint: .blue, interactive: true)
                        .padding(.bottom, 8)
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }
}

struct HourlyStackedBarChartView: View {
    let buckets: [HourlyAttentionBucket]
    var mirrorMode: Bool = false

    private var driftColor: Color {
        mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hourly Breakdown")
                        .font(.headline)
                    Text("Minutes logged per hour (06:00–24:00)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 10) {
                    legendDot(.green, "Focus")
                    legendDot(.gray.opacity(0.6), "Neutral")
                    legendDot(driftColor, mirrorMode ? "Off-Track" : "Drift")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Chart {
                ForEach(buckets) { bucket in
                    BarMark(
                        x: .value("Hour", bucket.label),
                        y: .value("Minutes", bucket.focusMinutes)
                    )
                    .foregroundStyle(Color.green.gradient)
                    .cornerRadius(3)

                    BarMark(
                        x: .value("Hour", bucket.label),
                        y: .value("Minutes", bucket.neutralMinutes)
                    )
                    .foregroundStyle(Color.gray.opacity(0.45))

                    BarMark(
                        x: .value("Hour", bucket.label),
                        y: .value("Minutes", bucket.driftMinutes)
                    )
                    .foregroundStyle(driftColor.gradient)
                    .cornerRadius(3)
                }
            }
            .chartXAxis {
                AxisMarks(values: ["06", "09", "12", "15", "18", "21", "23"]) { value in
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            Text(label)
                                .font(.caption2.monospacedDigit())
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    AxisValueLabel {
                        if let mins = value.as(Double.self) {
                            Text("\(Int(mins))m")
                                .font(.caption2.monospacedDigit())
                        }
                    }
                }
            }
            .frame(height: 190)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(label)
        }
    }
}

struct TopTargetsChartView: View {
    let targets: [AttentionTargetSummary]
    var mirrorMode: Bool = false
    let onSetCategory: (String, AttentionCategory) -> Void

    private var driftColor: Color {
        mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
    }

    private var maxSeconds: Int {
        max(1, targets.first?.totalSeconds ?? 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Top Apps & Domains")
                        .font(.headline)
                    Text("Tap a tag to override Focus / Neutral / \(mirrorMode ? "Off-Track" : "Drift") instantly")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if targets.isEmpty {
                Text("Switch between apps to populate your ranked breakdown.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 10) {
                    ForEach(targets) { target in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(target.displayName)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                if target.detail != "App" {
                                    Text("· \(target.detail)")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(WorkspaceMonitor.formatDetailedDuration(target.totalSeconds))
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)

                                HStack(spacing: 4) {
                                    tagPill("F", target.category == .deepFocus, .green) {
                                        onSetCategory(target.key, .deepFocus)
                                    }
                                    tagPill("N", target.category == .neutralUtility, .gray) {
                                        onSetCategory(target.key, .neutralUtility)
                                    }
                                    tagPill("D", target.category == .drift, driftColor) {
                                        onSetCategory(target.key, .drift)
                                    }
                                }
                            }

                            GeometryReader { geo in
                                let fraction = CGFloat(target.totalSeconds) / CGFloat(maxSeconds)
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.08))
                                    Capsule()
                                        .fill(categoryColor(target.category).gradient)
                                        .frame(width: max(4, geo.size.width * fraction))
                                }
                            }
                            .frame(height: 6)
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func tagPill(_ title: String, _ isActive: Bool, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(.bold))
                .frame(width: 22, height: 19)
                .foregroundStyle(isActive ? color : .secondary)
        }
        .buttonStyle(.plain)
        .liquidGlassCapsule(tint: isActive ? color : nil, interactive: true)
    }

    private func categoryColor(_ category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus: return .green
        case .neutralUtility: return .gray
        case .drift: return driftColor
        }
    }
}
