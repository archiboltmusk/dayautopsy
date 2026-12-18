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
        name: "INI-CET / NEET-PG High-Yield Rhythm",
        shortName: "Full Day (11.8h)",
        subtitle: "07:00–23:00 Reference Twin blueprint",
        blocks: [
            ReferenceBlock(
                title: "Morning High-Yield Recall",
                startHour: 7.0,
                endHour: 9.0,
                category: .deepFocus,
                note: "Anki reviews and BTR volatile tables before any feed exposure."
            ),
            ReferenceBlock(
                title: "Breakfast & Reset",
                startHour: 9.0,
                endHour: 9.5,
                category: .neutralUtility,
                note: "Hydrate, eat, screen-free transition."
            ),
            ReferenceBlock(
                title: "Core Subject Deep Block",
                startHour: 9.5,
                endHour: 12.0,
                category: .deepFocus,
                note: "Primary textbook / Goodnotes annotation block."
            ),
            ReferenceBlock(
                title: "Short Stretch Break",
                startHour: 12.0,
                endHour: 12.25,
                category: .neutralUtility,
                note: "Stand up, walk, eye reset."
            ),
            ReferenceBlock(
                title: "MCQ & PYQ Sprint",
                startHour: 12.25,
                endHour: 13.5,
                category: .deepFocus,
                note: "Timed custom module + option-elimination review."
            ),
            ReferenceBlock(
                title: "Lunch & Decompression",
                startHour: 13.5,
                endHour: 14.75,
                category: .neutralUtility,
                note: "Meal and brief rest without endless scrolling."
            ),
            ReferenceBlock(
                title: "Integrated Notes & Images",
                startHour: 14.75,
                endHour: 17.0,
                category: .deepFocus,
                note: "Radiopaedia, Osmosis, AMBOSS, and PDF consolidation."
            ),
            ReferenceBlock(
                title: "Evening Walk / Tea",
                startHour: 17.0,
                endHour: 17.75,
                category: .neutralUtility,
                note: "Sunlight and physical reset."
            ),
            ReferenceBlock(
                title: "Error-Log & Active Recall",
                startHour: 17.75,
                endHour: 20.0,
                category: .deepFocus,
                note: "Incorrect MCQ notebook + rapid image recall."
            ),
            ReferenceBlock(
                title: "Dinner & Reset",
                startHour: 20.0,
                endHour: 21.0,
                category: .neutralUtility,
                note: "Unplug from desk and recharge."
            ),
            ReferenceBlock(
                title: "Nightly Consolidation",
                startHour: 21.0,
                endHour: 22.5,
                category: .deepFocus,
                note: "High-yield revision cards and next-day target lock."
            ),
            ReferenceBlock(
                title: "Wind-Down & Autopsy",
                startHour: 22.5,
                endHour: 23.0,
                category: .neutralUtility,
                note: "Review Dual-Track DNA Strip and set tomorrow's rule."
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
