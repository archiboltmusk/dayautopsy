import DayAutopsyCore
import SwiftUI

struct DualTrackDNAStripView: View {
    let blueprint: ReferenceBlueprint
    let events: [AttentionEvent]
    var isPro: Bool = true
    var onUnlockPro: (() -> Void)? = nil

    private let startHour: Double = 6.0
    private let endHour: Double = 24.0
    private let tickHours: [Int] = [6, 9, 12, 15, 18, 21, 24]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Dual-Track DNA Strip")
                    .font(.headline)
                Spacer()
                legend
            }

            VStack(alignment: .leading, spacing: 10) {
                trackRow(label: "Reference Twin") { width in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(0.06))

                        ForEach(blueprint.blocks) { block in
                            let x = xPosition(forHour: block.startHour, width: width)
                            let blockWidth = max(2, xPosition(forHour: block.endHour, width: width) - x)

                            RoundedRectangle(cornerRadius: 3)
                                .fill(color(for: block.category).opacity(block.category == .deepFocus ? 0.85 : 0.45))
                                .frame(width: max(2, blockWidth - 1), height: 28)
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
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color(nsColor: .windowBackgroundColor).opacity(0.92)))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                    .frame(height: 28)
                    .clipped()
                }

                trackRow(label: "Your Live Telemetry") { width in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(0.06))

                        ForEach(events, id: \.id) { event in
                            let start = hourFraction(from: event.timestamp)
                            let end = start + (Double(max(event.durationSeconds, 45)) / 3600.0)
                            let clampedStart = max(startHour, min(endHour, start))
                            let clampedEnd = max(clampedStart, min(endHour, end))

                            if clampedEnd > startHour && clampedStart < endHour {
                                let x = xPosition(forHour: clampedStart, width: width)
                                let segWidth = max(2, xPosition(forHour: clampedEnd, width: width) - x)

                                Rectangle()
                                    .fill(color(for: event.category))
                                    .frame(width: segWidth, height: 28)
                                    .offset(x: x)
                                    .help("\(event.appName)\(event.domainOrTitle.isEmpty ? "" : " (\(event.domainOrTitle))") — \(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))")
                            }
                        }

                        nowMarker(width: width)
                    }
                    .frame(height: 28)
                    .clipped()
                }

                hourAxis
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

    private func trackRow<Content: View>(label: String, @ViewBuilder content: @escaping (CGFloat) -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            GeometryReader { geo in
                content(geo.size.width)
            }
            .frame(height: 28)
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
                .fill(Color.primary.opacity(0.85))
                .frame(width: 1.5, height: 30)
                .offset(x: xPosition(forHour: nowHour, width: width))
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            legendItem(color: .green, label: "Deep Focus")
            legendItem(color: .gray.opacity(0.55), label: "Neutral")
            legendItem(color: .red, label: "Drift")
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
            return .gray.opacity(0.5)
        case .drift:
            return .red
        }
    }
}
