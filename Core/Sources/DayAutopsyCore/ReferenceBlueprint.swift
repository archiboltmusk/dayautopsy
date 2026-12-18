import Foundation

public struct ReferenceBlock: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let startHour: Double
    public let endHour: Double
    public let category: AttentionCategory
    public let note: String

    public init(
        id: UUID = UUID(),
        title: String,
        startHour: Double,
        endHour: Double,
        category: AttentionCategory,
        note: String = ""
    ) {
        self.id = id
        self.title = title
        self.startHour = startHour
        self.endHour = endHour
        self.category = category
        self.note = note
    }

    public var durationMinutes: Int {
        Int(((endHour - startHour) * 60.0).rounded())
    }

    public var timeRangeFormatted: String {
        "\(Self.formatHour(startHour))–\(Self.formatHour(endHour))"
    }

    private static func formatHour(_ value: Double) -> String {
        let totalMinutes = Int((value * 60.0).rounded())
        let hour = totalMinutes / 60
        let minute = totalMinutes % 60
        return String(format: "%02d:%02d", hour, minute)
    }
}

public struct ReferenceBlueprint: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let shortName: String
    public let subtitle: String
    public let blocks: [ReferenceBlock]

    public init(
        id: UUID = UUID(),
        name: String,
        shortName: String = "",
        subtitle: String,
        blocks: [ReferenceBlock]
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName.isEmpty ? name : shortName
        self.subtitle = subtitle
        self.blocks = blocks
    }

    public var totalFocusHours: Double {
        let minutes = blocks
            .filter { $0.category == .deepFocus }
            .reduce(0) { $0 + $1.durationMinutes }
        return Double(minutes) / 60.0
    }

    public static let allPresets: [ReferenceBlueprint] = [
        .medicalExamHighYield,
        .postDutySalvage,
        .grandTestDay,
        .maintenanceDay
    ]

    public static let medicalExamHighYield = ReferenceBlueprint(
        name: "INI-CET / NEET-PG Realistic 10h Rhythm",
        shortName: "Full Day (10.0h)",
        subtitle: "07:30–22:30 Reddit topper-verified routine (no 14h burnout)",
        blocks: [
            ReferenceBlock(
                title: "Anki Due Reviews (Capped)",
                startHour: 7.5,
                endHour: 9.0,
                category: .deepFocus,
                note: "Clear due Anki cards (i_anki / MangoMedic / AIR 54) before any feed. Cap retention ~0.8 so cards never swallow the day."
            ),
            ReferenceBlock(
                title: "Breakfast & Reset",
                startHour: 9.0,
                endHour: 9.5,
                category: .neutralUtility,
                note: "Hydrate, eat, zero scrolling transition."
            ),
            ReferenceBlock(
                title: "Core RR & BTR Annotation",
                startHour: 9.5,
                endHour: 12.0,
                category: .deepFocus,
                note: "Marrow RR / PrepLadder / BTR single-source read in GoodNotes or Preview. No switching platforms."
            ),
            ReferenceBlock(
                title: "Short Stretch Break",
                startHour: 12.0,
                endHour: 12.25,
                category: .neutralUtility,
                note: "Stand up, walk, eye reset."
            ),
            ReferenceBlock(
                title: "Custom Module (All Tags)",
                startHour: 12.25,
                endHour: 13.5,
                category: .deepFocus,
                note: "25–50 rotating MCQs across 3 subjects (Marrow QBank / Reflex PYQs) + option-elimination review."
            ),
            ReferenceBlock(
                title: "Lunch & Decompression",
                startHour: 13.5,
                endHour: 15.0,
                category: .neutralUtility,
                note: "Full break after lunch — protects afternoon retention."
            ),
            ReferenceBlock(
                title: "First Aid / Visual Recall",
                startHour: 15.0,
                endHour: 17.0,
                category: .deepFocus,
                note: "Pathoma, Sketchy Micro/Pharm, Radiopaedia, or volatile tables for 1st/2nd yr INI-CET depth."
            ),
            ReferenceBlock(
                title: "Gym / Walk & Tea",
                startHour: 17.0,
                endHour: 18.0,
                category: .neutralUtility,
                note: "Physical reset — toppers protect workouts 3–5×/week to prevent burnout."
            ),
            ReferenceBlock(
                title: "PYQ Sprint & Error Book",
                startHour: 18.0,
                endHour: 19.75,
                category: .deepFocus,
                note: "Timed 50–100 PYQs (Reflex / Marrow). Log every wrong & guessed question in your Error Book."
            ),
            ReferenceBlock(
                title: "Dinner & Unplug",
                startHour: 19.75,
                endHour: 21.0,
                category: .neutralUtility,
                note: "Full screen-free meal and rest."
            ),
            ReferenceBlock(
                title: "Nightly Error-Book Recall",
                startHour: 21.0,
                endHour: 22.0,
                category: .deepFocus,
                note: "Skim today's Error Book misses + one volatile BTR sheet, then lock tomorrow's 3 subjects."
            ),
            ReferenceBlock(
                title: "Wind-Down & Sleep Protection",
                startHour: 22.0,
                endHour: 22.5,
                category: .neutralUtility,
                note: "Check Mirror Timeline, export YPT Check-In, sleep 7.5–8h."
            )
        ]
    )

    public static let postDutySalvage = ReferenceBlueprint(
        name: "Post-Duty 2-Hour Salvage",
        shortName: "Post-Duty (2.0h)",
        subtitle: "19:00–21:30 realistic sprint for interns & residents",
        blocks: [
            ReferenceBlock(
                title: "Due Recall & Volatile Cards",
                startHour: 19.0,
                endHour: 19.75,
                category: .deepFocus,
                note: "45m only — clear overdue Anki cards or one weak-subject sheet."
            ),
            ReferenceBlock(
                title: "Water, Meal & Decompression",
                startHour: 19.75,
                endHour: 20.0,
                category: .neutralUtility,
                note: "15m screen-free reset after ward duty."
            ),
            ReferenceBlock(
                title: "Timed PYQ Module (30–50 Qs)",
                startHour: 20.0,
                endHour: 20.75,
                category: .deepFocus,
                note: "One tight Marrow/PrepLadder/INI-CET PYQ set — no browsing."
            ),
            ReferenceBlock(
                title: "Error-Log Lock-In",
                startHour: 20.75,
                endHour: 21.25,
                category: .deepFocus,
                note: "Review only wrong & guessed questions, then stop clean."
            ),
            ReferenceBlock(
                title: "Shutdown & Sleep Protection",
                startHour: 21.25,
                endHour: 21.5,
                category: .neutralUtility,
                note: "Bank the 2h win without guilt about full-day targets."
            )
        ]
    )

    public static let grandTestDay = ReferenceBlueprint(
        name: "Weekend Grand Test & Review",
        shortName: "Grand Test (7.5h)",
        subtitle: "09:00–19:30 exam simulation & deep error autopsy",
        blocks: [
            ReferenceBlock(
                title: "Full Grand Test Simulation",
                startHour: 9.0,
                endHour: 12.5,
                category: .deepFocus,
                note: "Unbroken 3.5h exam window matching real INI-CET / NEET-PG stamina."
            ),
            ReferenceBlock(
                title: "Lunch & Mental Reset",
                startHour: 12.5,
                endHour: 14.0,
                category: .neutralUtility,
                note: "Step away from screens before reviewing scores."
            ),
            ReferenceBlock(
                title: "Deep Error Autopsy",
                startHour: 14.0,
                endHour: 16.5,
                category: .deepFocus,
                note: "Tag every miss as Recall Gap, Silly Error, or Concept Confusion."
            ),
            ReferenceBlock(
                title: "Tea & Walk",
                startHour: 16.5,
                endHour: 17.5,
                category: .neutralUtility,
                note: "Physical reset before evening patching."
            ),
            ReferenceBlock(
                title: "Weak-Subject Patch Block",
                startHour: 17.5,
                endHour: 19.0,
                category: .deepFocus,
                note: "Hit the single subject that declined most across your last 3 mocks."
            ),
            ReferenceBlock(
                title: "Export Receipt & Lock Week",
                startHour: 19.0,
                endHour: 19.5,
                category: .neutralUtility,
                note: "Export weekly Receipt PNG and close study tabs."
            )
        ]
    )

    public static let maintenanceDay = ReferenceBlueprint(
        name: "Maintenance / Burnout Day",
        shortName: "Burnout (4.0h)",
        subtitle: "10:00–17:00 minimum-viable rhythm to protect consistency",
        blocks: [
            ReferenceBlock(
                title: "Due Reviews & Volatile Cards",
                startHour: 10.0,
                endHour: 11.0,
                category: .deepFocus,
                note: "1h light recall only — Anki due cards or one BTR page."
            ),
            ReferenceBlock(
                title: "Guilt-Free Break & Meal",
                startHour: 11.0,
                endHour: 12.5,
                category: .neutralUtility,
                note: "Sunlight, lunch, zero comparison scrolling."
            ),
            ReferenceBlock(
                title: "Light Concept Consolidation",
                startHour: 12.5,
                endHour: 14.0,
                category: .deepFocus,
                note: "1.5h familiar notes or rapid revision — no new heavy topics."
            ),
            ReferenceBlock(
                title: "Rest & Walk",
                startHour: 14.0,
                endHour: 15.0,
                category: .neutralUtility,
                note: "Physical reset away from desk."
            ),
            ReferenceBlock(
                title: "Timed PYQ Module (50 Qs)",
                startHour: 15.0,
                endHour: 16.0,
                category: .deepFocus,
                note: "Keep MCQ muscle memory warm without overloading."
            ),
            ReferenceBlock(
                title: "Error-Log Patch & Shutdown",
                startHour: 16.0,
                endHour: 16.5,
                category: .deepFocus,
                note: "Review misses from today's 50 Qs, then stop clean."
            ),
            ReferenceBlock(
                title: "Full Evening Off",
                startHour: 16.5,
                endHour: 17.0,
                category: .neutralUtility,
                note: "Bank the 4.0h win so tomorrow starts recovered."
            )
        ]
    )
}
