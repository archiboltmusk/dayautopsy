import DayAutopsyCore
import SwiftUI

struct ReferenceTwinProgressCard: View {
    let blueprint: ReferenceBlueprint
    let actualFocusSeconds: Int
    let selectedRange: HistoryRange
    var isPro: Bool = true
    var mirrorMode: Bool = false
    var onUnlockPro: (() -> Void)? = nil

    private var nowHour: Double {
        if selectedRange == .yesterday {
            return 24.0
        }
        let comps = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        return Double(comps.hour ?? 0)
            + Double(comps.minute ?? 0) / 60.0
            + Double(comps.second ?? 0) / 3600.0
    }

    private var nowTimeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date())
    }

    private var focusBlocks: [ReferenceBlock] {
        blueprint.blocks.filter { $0.category == .deepFocus }
    }

    private var activeBlock: ReferenceBlock? {
        guard selectedRange == .today else { return nil }
        return blueprint.blocks.first { nowHour >= $0.startHour && nowHour < $0.endHour }
    }

    private var expectedFocusMinutes: Int {
        var totalHours = 0.0
        for block in focusBlocks {
            if nowHour <= block.startHour { continue }
            let end = min(nowHour, block.endHour)
            if end > block.startHour {
                totalHours += (end - block.startHour)
            }
        }
        return Int((totalHours * 60.0).rounded())
    }

    private var totalBlueprintFocusMinutes: Int {
        focusBlocks.reduce(0) { $0 + $1.durationMinutes }
    }

    private var deltaMinutes: Int {
        let actualMinutes = actualFocusSeconds / 60
        let expected = (selectedRange == .last7Days)
            ? totalBlueprintFocusMinutes * 6 + expectedFocusMinutes
            : expectedFocusMinutes
        return actualMinutes - expected
    }

    private var headerTitle: String {
        switch selectedRange {
        case .today: return "Reference Twin · So Far Today"
        case .yesterday: return "Reference Twin · Full Day Schedule"
        case .last7Days: return "Reference Twin · Daily Blueprint"
        }
    }

    private var deltaBadgeText: String {
        if deltaMinutes == 0 { return "On pace" }
        let absMin = abs(deltaMinutes)
        let h = absMin / 60
        let m = absMin % 60
        let formatted = h > 0 ? "\(h)h \(m)m" : "\(m)m"
        return deltaMinutes > 0 ? "+\(formatted) ahead" : "-\(formatted) behind"
    }

    private var deltaBadgeColor: Color {
        if deltaMinutes >= 0 { return .green }
        return mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .orange
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(headerTitle)
                        .font(.headline)
                    Text(subtitleText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(deltaBadgeText)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(deltaBadgeColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .liquidGlassCapsule(tint: deltaBadgeColor)
            }

            ZStack {
                VStack(alignment: .leading, spacing: 10) {
                    if selectedRange == .today {
                        activeNowStrip
                    }

                    VStack(spacing: 6) {
                        ForEach(focusBlocks) { block in
                            focusBlockRow(block)
                        }
                    }
                }
                .blur(radius: isPro ? 0 : 4)
                .opacity(isPro ? 1 : 0.4)

                if !isPro {
                    Button {
                        onUnlockPro?()
                    } label: {
                        Label("Unlock Twin Schedule (Pro)", systemImage: "lock.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCapsule(tint: .blue, interactive: true)
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 20)
    }

    private var subtitleText: String {
        let banked = Self.formatMinutes(expectedFocusMinutes)
        let total = Self.formatMinutes(totalBlueprintFocusMinutes)
        switch selectedRange {
        case .today:
            return "\(blueprint.name) · \(banked) of \(total) banked by \(nowTimeString)"
        case .yesterday:
            return "\(blueprint.name) · \(total) target deep focus"
        case .last7Days:
            return "\(blueprint.name) · \(total)/day target rhythm"
        }
    }

    @ViewBuilder
    private var activeNowStrip: some View {
        if let block = activeBlock {
            let elapsedMin = max(0, Int(((nowHour - block.startHour) * 60.0).rounded()))
            let totalMin = max(1, block.durationMinutes)
            let remainingMin = max(0, totalMin - elapsedMin)
            let progress = max(0.0, min(1.0, Double(elapsedMin) / Double(totalMin)))
            let accent: Color = block.category == .deepFocus ? .cyan : .gray

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(accent)
                        .frame(width: 7, height: 7)
                    Text("Right now (\(block.timeRangeFormatted))")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(accent)
                    Text("· \(block.title)")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Spacer()
                    Text("\(remainingMin)m left")
                        .font(.caption2.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if !block.note.isEmpty {
                    Text(block.note)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.08))
                        Capsule()
                            .fill(accent.gradient)
                            .frame(width: max(4, geo.size.width * CGFloat(progress)))
                    }
                }
                .frame(height: 4)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(accent.opacity(0.24), lineWidth: 0.7)
                    )
            )
        } else {
            let firstStart = blueprint.blocks.map(\.startHour).min() ?? 7.0
            let message = nowHour < firstStart
                ? "Before first blueprint block — prep your desk and avoid feeds."
                : "Blueprint complete for today — protect sleep and close study tabs."
            HStack(spacing: 8) {
                Image(systemName: nowHour < firstStart ? "sunrise" : "moon.stars")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
        }
    }

    private func focusBlockRow(_ block: ReferenceBlock) -> some View {
        let isCompleted: Bool = {
            if selectedRange == .yesterday { return true }
            return nowHour >= block.endHour
        }()
        let isActive: Bool = {
            guard selectedRange == .today else { return false }
            return nowHour >= block.startHour && nowHour < block.endHour
        }()
        let elapsedMin = max(0, min(block.durationMinutes, Int(((nowHour - block.startHour) * 60.0).rounded())))

        let statusIcon: String = isCompleted ? "checkmark.circle.fill" : (isActive ? "circle.inset.filled" : "circle")
        let statusColor: Color = isCompleted ? .green : (isActive ? .cyan : .secondary.opacity(0.55))

        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: statusIcon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(statusColor)
                .padding(.top, 2)

            Text(block.timeRangeFormatted)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(isActive ? .primary : .secondary)
                .frame(width: 78, alignment: .leading)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(block.title)
                    .font(.caption.weight(isActive ? .bold : .semibold))
                    .foregroundStyle(isCompleted || isActive ? .primary : .secondary)
                if !block.note.isEmpty {
                    Text(block.note)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            if isActive {
                Text("\(Self.formatMinutes(elapsedMin)) / \(Self.formatMinutes(block.durationMinutes))")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.cyan)
                    .padding(.top, 2)
            } else {
                Text(Self.formatMinutes(block.durationMinutes))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(isCompleted ? Color.green : Color.secondary.opacity(0.6))
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isActive ? Color.cyan.opacity(0.08) : Color.primary.opacity(isCompleted ? 0.04 : 0.02))
        )
    }

    private static func formatMinutes(_ totalMinutes: Int) -> String {
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h > 0 {
            return String(format: "%dh %02dm", h, m)
        }
        return "\(m)m"
    }
}
