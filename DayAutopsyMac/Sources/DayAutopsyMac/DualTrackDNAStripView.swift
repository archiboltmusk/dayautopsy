import DayAutopsyCore
import SwiftUI

struct DualTrackDNAStripView: View {
    let blueprint: ReferenceBlueprint
    let events: [AttentionEvent]
    var isPro: Bool = true
    var mirrorMode: Bool = false
    var selectedRange: HistoryRange = .today
    var actualFocusSeconds: Int = 0
    var studyStack: StudyStack = .universal
    @Binding var selectedBlockID: UUID?
    var onUnlockPro: (() -> Void)? = nil

    private let startHour: Double = 6.0
    private let endHour: Double = 24.0
    private let tickHours: [Int] = [6, 9, 12, 15, 18, 21, 24]

    private var driftColor: Color {
        mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
    }

    private var nowHour: Double {
        if selectedRange == .yesterday { return 24.0 }
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60.0 + Double(c.second ?? 0) / 3600.0
    }

    private var activeBlock: ReferenceBlock? {
        guard selectedRange == .today else { return nil }
        return blueprint.blocks.first { nowHour >= $0.startHour && nowHour < $0.endHour }
    }

    private var inspectedBlock: ReferenceBlock? {
        if let id = selectedBlockID, let match = blueprint.blocks.first(where: { $0.id == id }) {
            return match
        }
        return activeBlock ?? blueprint.blocks.first { $0.category == .deepFocus }
    }

    private var expectedFocusMinutes: Int {
        var totalHours = 0.0
        for block in blueprint.blocks where block.category == .deepFocus {
            if nowHour <= block.startHour { continue }
            let end = min(nowHour, block.endHour)
            if end > block.startHour {
                totalHours += (end - block.startHour)
            }
        }
        return Int((totalHours * 60.0).rounded())
    }

    private var totalBlueprintFocusMinutes: Int {
        blueprint.blocks.filter { $0.category == .deepFocus }.reduce(0) { $0 + $1.durationMinutes }
    }

    private var deltaText: String {
        let actualMin = actualFocusSeconds / 60
        let expected = selectedRange == .last7Days
            ? totalBlueprintFocusMinutes * 6 + expectedFocusMinutes
            : expectedFocusMinutes
        let delta = actualMin - expected
        if delta == 0 { return "On pace" }
        let absMin = abs(delta)
        let h = absMin / 60
        let m = absMin % 60
        let fmt = h > 0 ? "\(h)h \(m)m" : "\(m)m"
        return delta > 0 ? "+\(fmt) ahead" : "-\(fmt) behind"
    }

    private var deltaColor: Color {
        let actualMin = actualFocusSeconds / 60
        let expected = selectedRange == .last7Days
            ? totalBlueprintFocusMinutes * 6 + expectedFocusMinutes
            : expectedFocusMinutes
        return actualMin >= expected ? .green : (mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .orange)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reality Mirror Timeline")
                        .font(.headline)
                    Text("06:00–24:00 · Click any ideal block to inspect")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 12) {
                    legend
                    if isPro {
                        Text(deltaText)
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(deltaColor)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .liquidGlassCapsule(tint: deltaColor)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                // Ideal Reference Twin track (tall, labeled, clickable)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Reference Twin")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if isPro && selectedRange == .today {
                            Text("\(Self.formatMinutes(expectedFocusMinutes)) of \(Self.formatMinutes(totalBlueprintFocusMinutes)) banked")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }

                    GeometryReader { geo in
                        let width = geo.size.width
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.primary.opacity(0.06))

                            ForEach(blueprint.blocks) { block in
                                let x = xPosition(forHour: block.startHour, width: width)
                                let blockWidth = max(4, xPosition(forHour: block.endHour, width: width) - x - 2)
                                let isActive = (selectedRange == .today && nowHour >= block.startHour && nowHour < block.endHour)
                                let isSelected = (inspectedBlock?.id == block.id)
                                let isFocus = (block.category == .deepFocus)

                                Button {
                                    selectedBlockID = block.id
                                } label: {
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(color(for: block.category).gradient.opacity(isFocus ? (isActive ? 0.95 : 0.72) : 0.28))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? Color.white.opacity(0.9) : (isActive ? Color.cyan : Color.clear),
                                                        lineWidth: isSelected ? 1.5 : 1.0
                                                    )
                                            )

                                        if blockWidth >= 38 && isFocus {
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(Self.compactBlockTitle(block.title, width: blockWidth))
                                                    .font(.system(size: 9.5, weight: .bold))
                                                    .foregroundStyle(.white)
                                                    .lineLimit(1)
                                                if blockWidth >= 56 {
                                                    Text(Self.compactRange(block.startHour, block.endHour))
                                                        .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                                                        .foregroundStyle(.white.opacity(0.82))
                                                        .lineLimit(1)
                                                }
                                            }
                                            .padding(.horizontal, 5)
                                        }
                                    }
                                    .frame(width: blockWidth, height: 50)
                                }
                                .buttonStyle(.plain)
                                .offset(x: x)
                                .help("\(block.title) (\(block.timeRangeFormatted)) — \(block.personalizedNote(for: studyStack))")
                            }
                            .blur(radius: isPro ? 0 : 4)
                            .opacity(isPro ? 1 : 0.42)

                            // Faint Ultradian 90-minute BRAC energy wave overlay
                            if isPro {
                                ultradianWaveOverlay(width: width, height: 50)
                                    .allowsHitTesting(false)
                            }

                            nowMarker(width: width, height: 54)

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
                        .frame(height: 50)
                        .clipped()
                    }
                    .frame(height: 50)
                }

                // Your live telemetry track
                VStack(alignment: .leading, spacing: 5) {
                    Text("Your Live Telemetry")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    GeometryReader { geo in
                        let width = geo.size.width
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
                                    let isFragment = event.durationSeconds < 120
                                    let segHeight: CGFloat = event.category == .deepFocus
                                        ? (event.durationSeconds >= 1800 ? 32 : (isFragment ? 16 : 26))
                                        : (isFragment ? 12 : 20)
                                    let segOpacity: Double = isFragment ? 0.50 : 1.0

                                    RoundedRectangle(cornerRadius: isFragment ? 1 : 2.5, style: .continuous)
                                        .fill(color(for: event.category).gradient.opacity(segOpacity))
                                        .frame(width: segWidth, height: segHeight)
                                        .offset(x: x)
                                        .help("\(event.appName)\(event.domainOrTitle.isEmpty ? "" : " (\(event.domainOrTitle))") — \(WorkspaceMonitor.formatDetailedDuration(event.durationSeconds))")
                                }
                            }

                            nowMarker(width: width, height: 36)
                        }
                        .frame(height: 32)
                        .clipped()
                    }
                    .frame(height: 32)
                }

                hourAxis

                // Single-line inline inspector for the clicked (or currently active) Reference Twin block
                if isPro, let block = inspectedBlock {
                    inlineInspectorStrip(for: block)
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func inlineInspectorStrip(for block: ReferenceBlock) -> some View {
        let isCompleted = (selectedRange == .yesterday) || (nowHour >= block.endHour)
        let isActive = (selectedRange == .today && nowHour >= block.startHour && nowHour < block.endHour)
        let statusLabel = isActive ? "NOW" : (isCompleted ? "DONE" : "UPCOMING")
        let statusColor: Color = isActive ? .cyan : (isCompleted ? .green : .secondary)

        return HStack(spacing: 10) {
            Text(statusLabel)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(statusColor)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(statusColor.opacity(0.16)))

            Text(block.timeRangeFormatted)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)

            Text(block.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)

            let note = block.personalizedNote(for: studyStack)
            if !note.isEmpty {
                Text("— \(note)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Text(Self.formatMinutes(block.durationMinutes))
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(block.category == .deepFocus ? .green : .secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(statusColor.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(statusColor.opacity(0.22), lineWidth: 0.7)
                )
        )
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

    private func ultradianWaveOverlay(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            let steps = 96
            for i in 0...steps {
                let ratio = CGFloat(i) / CGFloat(steps)
                let hour = startHour + Double(ratio) * (endHour - startHour)
                let amp = BioPhysicsEngine.ultradianAmplitude(atHour: hour)
                let x = ratio * width
                let y = height - CGFloat(amp) * (height - 10) - 5
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
        }
        .stroke(Color.white.opacity(0.28), style: StrokeStyle(lineWidth: 1.1, dash: [3, 3]))
    }

    @ViewBuilder
    private func nowMarker(width: CGFloat, height: CGFloat) -> some View {
        if selectedRange == .today && nowHour >= startHour && nowHour <= endHour {
            Rectangle()
                .fill(Color.primary.opacity(0.95))
                .frame(width: 2, height: height)
                .shadow(color: .white.opacity(0.6), radius: 3)
                .offset(x: xPosition(forHour: nowHour, width: width))
        }
    }

    private var legend: some View {
        HStack(spacing: 10) {
            legendItem(color: .green, label: "Focus")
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

    private static func formatMinutes(_ totalMinutes: Int) -> String {
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h > 0 { return String(format: "%dh %02dm", h, m) }
        return "\(m)m"
    }

    private static func compactRange(_ start: Double, _ end: Double) -> String {
        let sH = Int(start)
        let eH = Int(end)
        return String(format: "%02d–%02d", sH, eH)
    }

    private static func compactBlockTitle(_ full: String, width: CGFloat) -> String {
        if width >= 115 { return full }
        let words = full.split(separator: " ")
        if let first = words.first {
            return String(first)
        }
        return full
    }
}
