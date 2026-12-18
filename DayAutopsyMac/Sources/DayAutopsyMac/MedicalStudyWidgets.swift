import Charts
import DayAutopsyCore
import SwiftUI

enum MedicalSubject: String, CaseIterable, Identifiable, Codable {
    case anatomy = "Anatomy"
    case physiology = "Physiology"
    case biochemistry = "Biochemistry"
    case pathology = "Pathology"
    case pharmacology = "Pharmacology"
    case microbiology = "Microbiology"
    case fmt = "FMT"
    case psm = "PSM"
    case ent = "ENT"
    case ophthalmology = "Ophthalmology"
    case medicine = "Medicine"
    case surgery = "Surgery"
    case obg = "OBG"
    case pediatrics = "Pediatrics"
    case orthopedics = "Orthopedics"
    case dermatology = "Dermatology"
    case psychiatry = "Psychiatry"
    case radiology = "Radiology"
    case anaesthesia = "Anaesthesia"

    var id: String { rawValue }
}

struct GrandTestEntry: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let corrects: Int
    let weakSubjects: [String]

    init(id: UUID = UUID(), date: Date = Date(), corrects: Int, weakSubjects: [String]) {
        self.id = id
        self.date = date
        self.corrects = max(0, min(200, corrects))
        self.weakSubjects = weakSubjects
    }
}

struct SubjectDecayRow: Identifiable {
    let subject: MedicalSubject
    let lastTouched: Date?
    let daysAgo: Int?

    var id: String { subject.id }

    var label: String {
        guard let days = daysAgo else { return "Never" }
        if days == 0 { return "Today" }
        if days == 1 { return "1d ago" }
        return "\(days)d ago"
    }

    var tint: Color {
        guard let days = daysAgo else { return .secondary }
        switch days {
        case 0...3: return .green
        case 4...10: return .orange
        default: return .red
        }
    }
}

struct GrandTestAndDecaySection: View {
    @ObservedObject var monitor: WorkspaceMonitor

    private var repeatingWeakSubjects: [String] {
        let recent = Array(monitor.grandTests.sorted(by: { $0.date > $1.date }).prefix(3))
        guard recent.count >= 2 else { return [] }
        var counts: [String: Int] = [:]
        for entry in recent {
            for subj in Set(entry.weakSubjects) where !subj.isEmpty {
                counts[subj, default: 0] += 1
            }
        }
        return counts.filter { $0.value >= 2 }.sorted { $0.value > $1.value }.map(\.key)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            grandTestCard
                .frame(maxWidth: .infinity)

            subjectDecayCard
                .frame(maxWidth: .infinity)
        }
    }

    private var grandTestCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Grand Test Score Log")
                        .font(.headline)
                    Text("Corrects / 200 · Local-only trend")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !repeatingWeakSubjects.isEmpty {
                    Text("Repeat miss: \(repeatingWeakSubjects.prefix(2).joined(separator: ", "))")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: .orange)
                }
            }

            if monitor.grandTests.isEmpty {
                Text("Log your last 2–3 Grand Tests to catch silent subject decay hidden behind noisy total scores.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                let chronological = monitor.grandTests.sorted { $0.date < $1.date }
                Chart(chronological) { entry in
                    LineMark(
                        x: .value("Date", entry.date),
                        y: .value("Corrects", entry.corrects)
                    )
                    .foregroundStyle(Color.cyan)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))

                    PointMark(
                        x: .value("Date", entry.date),
                        y: .value("Corrects", entry.corrects)
                    )
                    .foregroundStyle(Color.cyan)
                }
                .chartYScale(domain: 0...200)
                .frame(height: 120)

                VStack(spacing: 4) {
                    ForEach(monitor.grandTests.sorted(by: { $0.date > $1.date }).prefix(3)) { entry in
                        HStack(spacing: 8) {
                            Text(entry.date, format: .dateTime.day().month(.abbreviated))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 48, alignment: .leading)
                            Text("\(entry.corrects)/200")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(.cyan)
                            Text(entry.weakSubjects.joined(separator: ", "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                monitor.removeGrandTest(id: entry.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.035)))
                    }
                }
            }

            Divider().opacity(0.3)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    TextField("Corrects (0–200)", text: $monitor.gtCorrectsDraft)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                        .onSubmit { monitor.addGrandTest() }

                    Button("Log GT") {
                        monitor.addGrandTest()
                    }
                    .liquidGlassButton(prominent: true)
                    .disabled(Int(monitor.gtCorrectsDraft.trimmingCharacters(in: .whitespaces)) == nil)
                }

                HStack(spacing: 6) {
                    Picker("Weak 1", selection: $monitor.gtWeakSubject1) {
                        ForEach(MedicalSubject.allCases) { subj in
                            Text(subj.rawValue).tag(subj)
                        }
                    }
                    .labelsHidden()

                    Picker("Weak 2", selection: $monitor.gtWeakSubject2) {
                        ForEach(MedicalSubject.allCases) { subj in
                            Text(subj.rawValue).tag(subj)
                        }
                    }
                    .labelsHidden()

                    Picker("Weak 3", selection: $monitor.gtWeakSubject3) {
                        ForEach(MedicalSubject.allCases) { subj in
                            Text(subj.rawValue).tag(subj)
                        }
                    }
                    .labelsHidden()
                }
                .controlSize(.small)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private var subjectDecayCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Subject Revision Decay")
                        .font(.headline)
                    Text("19 subjects sorted oldest-touched first")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            ScrollView {
                VStack(spacing: 5) {
                    ForEach(monitor.subjectDecayRows) { row in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(row.tint)
                                .frame(width: 6, height: 6)
                            Text(row.subject.rawValue)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            Text(row.label)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(row.tint)
                            Button("Studied") {
                                monitor.markSubjectStudied(row.subject)
                            }
                            .font(.caption2.weight(.semibold))
                            .buttonStyle(.plain)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .liquidGlassCapsule(tint: .green)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.035)))
                    }
                }
            }
            .frame(height: 225)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }
}
