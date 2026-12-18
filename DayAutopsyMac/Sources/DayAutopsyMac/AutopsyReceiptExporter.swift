import AppKit
import DayAutopsyCore
import SwiftUI

struct AutopsyReceiptCardView: View {
    let rangeLabel: String
    let dateString: String
    let blueprintName: String
    let focusScore: Int
    let focusScoreLabel: String
    let focusSeconds: Int
    let driftSeconds: Int
    let escapes: Int
    let bestStreakSeconds: Int
    let twinDeltaMinutes: Int
    let blueprint: ReferenceBlueprint
    let events: [AttentionEvent]
    let topTargets: [AttentionTargetSummary]
    let hideAppNames: Bool
    let mirrorMode: Bool
    let briefHeadline: String
    let briefEvidence: String

    private var driftAccent: Color {
        mirrorMode ? Color(red: 0.48, green: 0.54, blue: 0.68) : .red
    }

    private var accentColor: Color {
        if mirrorMode {
            switch focusScore {
            case 80...100: return .green
            case 55...79: return .teal
            default: return Color(red: 0.58, green: 0.65, blue: 0.78)
            }
        }
        switch focusScore {
        case 80...100: return .green
        case 55...79: return .blue
        case 30...54: return .orange
        default: return .red
        }
    }

    private var deltaText: String {
        if twinDeltaMinutes == 0 { return "On pace with Twin" }
        let absMin = abs(twinDeltaMinutes)
        let h = absMin / 60
        let m = absMin % 60
        let fmt = h > 0 ? "\(h)h \(m)m" : "\(m)m"
        return twinDeltaMinutes > 0 ? "+\(fmt) ahead of Twin" : "−\(fmt) behind Twin"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(hideAppNames ? "DAYAUTOPSY · STUDY RECEIPT (PRIVATE)" : "DAYAUTOPSY · REALITY RECEIPT")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text("\(rangeLabel) — \(dateString)")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                    Text(blueprintName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(focusScore)")
                        .font(.system(size: 38, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(accentColor)
                    Text(focusScoreLabel.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(accentColor)
                }
            }

            // Stats row
            HStack(spacing: 12) {
                statTile("DEEP FOCUS", WorkspaceMonitor.formatDetailedDuration(focusSeconds), .green)
                statTile(mirrorMode ? "OFF-TRACK" : "DRIFT TIME", WorkspaceMonitor.formatDetailedDuration(driftSeconds), driftAccent)
                statTile(mirrorMode ? "SHIFTS" : "ESCAPES", "\(escapes)", .orange)
                statTile("BEST STREAK", WorkspaceMonitor.formatCompactDuration(bestStreakSeconds), .blue)
            }

            // Compact Dual-Track DNA Strip
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("REFERENCE TWIN VS. REALITY (06:00–24:00)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(deltaText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(twinDeltaMinutes >= 0 ? .green : .orange)
                }

                miniBlueprintStrip
                miniTelemetryStrip
            }

            // Top targets (privacy-redacted if hideAppNames is true)
            if !topTargets.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(hideAppNames ? "TOP SESSIONS (APP NAMES HIDDEN)" : "TOP APPS & SITES")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)

                    ForEach(Array(topTargets.prefix(3).enumerated()), id: \.element.id) { idx, target in
                        HStack {
                            Circle()
                                .fill(categoryColor(target.category))
                                .frame(width: 7, height: 7)
                            Text(hideAppNames ? "Protected \(categoryLabel(target.category)) #\(idx + 1)" : target.displayName)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Text(WorkspaceMonitor.formatDetailedDuration(target.totalSeconds))
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            // Forensic Brief box (zero gimmick — derived from live ProtocolBrief)
            VStack(alignment: .leading, spacing: 4) {
                Text(briefHeadline.uppercased())
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(accentColor)
                Text(briefEvidence)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))

            // Footer
            HStack {
                Text("100% local · Zero cloud telemetry · Zero screenshots")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("DayAutopsy for macOS")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(28)
        .frame(width: 620)
        .background(
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.09, blue: 0.11), Color(red: 0.05, green: 0.05, blue: 0.07)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func statTile(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
    }

    private var miniBlueprintStrip: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.07))
                ForEach(blueprint.blocks) { block in
                    let x = xPos(block.startHour, width: geo.size.width)
                    let w = max(2, xPos(block.endHour, width: geo.size.width) - x)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(categoryColor(block.category).opacity(block.category == .deepFocus ? 0.85 : 0.35))
                        .frame(width: max(2, w - 1), height: 14)
                        .offset(x: x)
                }
            }
        }
        .frame(height: 14)
    }

    private var miniTelemetryStrip: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.07))
                ForEach(events, id: \.id) { event in
                    let start = hourFraction(event.timestamp)
                    let end = start + (Double(max(event.durationSeconds, 45)) / 3600.0)
                    let cs = max(6.0, min(24.0, start))
                    let ce = max(cs, min(24.0, end))
                    if ce > 6.0 && cs < 24.0 {
                        let x = xPos(cs, width: geo.size.width)
                        let w = max(2, xPos(ce, width: geo.size.width) - x)
                        Rectangle()
                            .fill(categoryColor(event.category))
                            .frame(width: w, height: 14)
                            .offset(x: x)
                    }
                }
            }
        }
        .frame(height: 14)
    }

    private func xPos(_ hour: Double, width: CGFloat) -> CGFloat {
        let clamped = max(6.0, min(24.0, hour))
        return CGFloat((clamped - 6.0) / 18.0) * width
    }

    private func hourFraction(_ date: Date) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60.0 + Double(c.second ?? 0) / 3600.0
    }

    private func categoryColor(_ category: AttentionCategory) -> Color {
        switch category {
        case .deepFocus: return .green
        case .neutralUtility: return Color.gray.opacity(0.6)
        case .drift: return driftAccent
        }
    }

    private func categoryLabel(_ category: AttentionCategory) -> String {
        switch category {
        case .deepFocus: return "Focus"
        case .neutralUtility: return "Utility"
        case .drift: return mirrorMode ? "Off-Track" : "Drift"
        }
    }
}

@MainActor
enum AutopsyReceiptExporter {
    static func exportPNG(monitor: WorkspaceMonitor, hideAppNames: Bool? = nil) {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy"
        let dateString = formatter.string(from: Date())

        let fileFormatter = DateFormatter()
        fileFormatter.dateFormat = "yyyy-MM-dd"
        let fileDate = fileFormatter.string(from: Date())

        let redact = hideAppNames ?? monitor.receiptHideAppNames
        let stats = monitor.selectedStats
        let brief = monitor.protocolBrief
        let card = AutopsyReceiptCardView(
            rangeLabel: monitor.selectedRange.rawValue,
            dateString: dateString,
            blueprintName: monitor.activeBlueprint.name,
            focusScore: monitor.selectedFocusScore,
            focusScoreLabel: monitor.selectedFocusScoreLabel,
            focusSeconds: stats.focusSeconds,
            driftSeconds: stats.driftSeconds,
            escapes: stats.escapes,
            bestStreakSeconds: stats.bestStreakSeconds,
            twinDeltaMinutes: monitor.twinDeltaMinutes,
            blueprint: monitor.activeBlueprint,
            events: monitor.selectedEvents,
            topTargets: monitor.topTargets,
            hideAppNames: redact,
            mirrorMode: monitor.mirrorModeEnabled,
            briefHeadline: brief.headline,
            briefEvidence: brief.evidence
        )
        .environment(\.colorScheme, .dark)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 2.0

        guard let cgImage = renderer.cgImage else {
            return
        }

        let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            return
        }

        let suffix = redact ? "-Private" : ""
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "DayAutopsy-Receipt-\(fileDate)\(suffix).png"
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true

        if panel.runModal() == .OK, let url = panel.url {
            try? pngData.write(to: url, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    static func exportYPTProofPNG(monitor: WorkspaceMonitor) {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy"
        let dateString = formatter.string(from: Date())

        let fileFormatter = DateFormatter()
        fileFormatter.dateFormat = "yyyy-MM-dd"
        let fileDate = fileFormatter.string(from: Date())

        let stats = monitor.selectedStats
        let card = YPTProofCardView(
            dateString: dateString,
            blueprintShortName: monitor.activeBlueprint.shortName,
            focusSeconds: stats.focusSeconds,
            bestStreakSeconds: stats.bestStreakSeconds,
            mcqsToday: monitor.mcqsSolvedToday,
            mcqGoal: monitor.dailyMcqGoal,
            mcqStreakDays: monitor.mcqStreakDays,
            focusScore: monitor.selectedFocusScore
        )
        .environment(\.colorScheme, .dark)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 2.0

        guard let cgImage = renderer.cgImage else { return }
        let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = bitmapRep.representation(using: .png, properties: [:]) else { return }

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "DayAutopsy-CheckIn-\(fileDate).png"
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true

        if panel.runModal() == .OK, let url = panel.url {
            try? pngData.write(to: url, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}

struct YPTProofCardView: View {
    let dateString: String
    let blueprintShortName: String
    let focusSeconds: Int
    let bestStreakSeconds: Int
    let mcqsToday: Int
    let mcqGoal: Int
    let mcqStreakDays: Int
    let focusScore: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("DAILY STUDY CHECK-IN")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.green)
                    Text(dateString)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(blueprintShortName)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }

            HStack(spacing: 12) {
                proofTile("DEEP FOCUS", WorkspaceMonitor.formatDetailedDuration(focusSeconds), .green)
                proofTile("MCQS SOLVED", "\(mcqsToday) / \(mcqGoal)", .cyan)
            }

            HStack(spacing: 12) {
                proofTile("BEST STREAK", WorkspaceMonitor.formatCompactDuration(bestStreakSeconds), .blue)
                proofTile("MCQ STREAK", "\(mcqStreakDays)d", .orange)
                proofTile("SCORE", "\(focusScore)%", .green)
            }

            HStack {
                Text("Verified locally · App names hidden")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("DayAutopsy")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(24)
        .frame(width: 460)
        .background(
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.10, blue: 0.12), Color(red: 0.04, green: 0.05, blue: 0.07)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func proofTile(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.05)))
    }
}
