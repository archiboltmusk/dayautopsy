import DayAutopsyCore
import SwiftUI

struct DualTrackDNAStripView: View {
    let blueprint: ReferenceBlueprint
    let events: [AttentionEvent]
    var isPro: Bool = true
    var mirrorMode: Bool = false
    var onUnlockPro: (() -> Void)? = nil

    private let startHour: Double = 6.0
    private let endHour: Double = 24.0
    private let tickHours: [Int] = [6, 9, 12, 15, 18, 21, 24]

    private var driftColor: Color {
        mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reality Mirror Timeline")
                        .font(.headline)
                    Text("06:00–24:00 · Ideal blueprint vs. live execution")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                legend
            }

            VStack(alignment: .leading, spacing: 12) {
                trackRow(label: "Reference Twin") { width in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.primary.opacity(0.06))

                        ForEach(blueprint.blocks) { block in
                            let x = xPosition(forHour: block.startHour, width: width)
                            let blockWidth = max(2, xPosition(forHour: block.endHour, width: width) - x)

                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(color(for: block.category).gradient.opacity(block.category == .deepFocus ? 0.9 : 0.4))
                                .frame(width: max(2, blockWidth - 2), height: 30)
                                .offset(x: x)
                                .help("\(block.title) (\(block.timeRangeFormatted)) — \(block.note)")
                        }
                        .blur(radius: isPro ? 0 : 3)
                        .opacity(isPro ? 1 : 0.45)

                        nowMarker(width: width)

                        if !isPro {
                            Button {
                                onUnlockPro?()
                            } label: {
                                Label("Unlock Reference Twin (Pro)", systemImage: "lock.fill")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                            }
                            .buttonStyle(.plain)
                            .liquidGlassCapsule(tint: .blue, interactive: true)
                            .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                    .frame(height: 30)
                    .clipped()
                }

                trackRow(label: "Your Live Telemetry") { width in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.primary.opacity(0.06))

                        ForEach(events, id: \.id) { event in
                            let start = hourFraction(from: event.timestamp)
                            let end = start + (Double(max(event.durationSeconds, 45)) / 3600.0)
                            let clampedStart = max(startHour, min(endHour, start))
                            let clampedEnd = max(clampedStart, min(endHour, end))

                            if clampedEnd > startHour && clampedStart < endHour {
                                let x = xPosition(forHour: clampedStart, width: width)
                                let segWidth = max(2, xPosition(forHour: clampedEnd, width: width) - x)

                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(color(for: event.category).gradient)
                                    .frame(width: segWidth, height: 30)
                                    .offset(x: x)
                                    .help("\(event.appName)\(event.domainOrTitle.isEmpty ? "" : " (\(event.domainOrTitle))") — \(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))")
                            }
                        }

                        nowMarker(width: width)
                    }
                    .frame(height: 30)
                    .clipped()
                }

                hourAxis
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func trackRow<Content: View>(label: String, @ViewBuilder content: @escaping (CGFloat) -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            GeometryReader { geo in
                content(geo.size.width)
            }
            .frame(height: 30)
        }
    }

    private var hourAxis: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                ForEach(tickHours, id: \.self) { hour in
                    let x = xPosition(forHour: Double(hour), width: geo.size.width)
                    let label = String(format: "%02d:00", hour)
                    Text(label)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                        .position(
                            x: min(max(x, 18), max(18, geo.size.width - 18)),
                            y: 8
                        )
                }
            }
        }
        .frame(height: 16)
    }

    @ViewBuilder
    private func nowMarker(width: CGFloat) -> some View {
        let nowHour = hourFraction(from: Date())
        if nowHour >= startHour && nowHour <= endHour {
            Rectangle()
                .fill(Color.primary.opacity(0.95))
                .frame(width: 2, height: 32)
                .shadow(color: .white.opacity(0.6), radius: 3)
                .offset(x: xPosition(forHour: nowHour, width: width))
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            legendItem(color: .green, label: "Deep Focus")
            legendItem(color: .gray.opacity(0.55), label: "Neutral")
            legendItem(color: driftColor, label: mirrorMode ? "Off-Track" : "Drift")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
        }
    }

    private func xPosition(forHour hour: Double, width: CGFloat) -> CGFloat {
        let clamped = max(startHour, min(endHour, hour))
        let ratio = (clamped - startHour) / (endHour - startHour)
        return CGFloat(ratio) * width
    }

    private func hourFraction(from date: Date) -> Double {
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hour = Double(components.hour ?? 0)
        let minute = Double(components.minute ?? 0) / 60.0
        let second = Double(components.second ?? 0) / 3600.0
        return hour + minute + second
    }

    private func color(for category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus:
            return .green
        case .neutralUtility:
            return .gray.opacity(0.48)
        case .drift:
            return driftColor
        }
    }
}
