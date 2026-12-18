import Foundation

public enum StudyStack: String, CaseIterable, Identifiable, Codable, Sendable {
    case universal = "Universal"
    case marrowOnly = "Marrow Only"
    case prepladder = "PrepLadder / DAMS"
    case btr = "BTR / Rapid Rev"
    case ankiQBank = "Anki + QBank"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .universal: return "Universal"
        case .marrowOnly: return "Marrow"
        case .prepladder: return "Prep/DAMS"
        case .btr: return "BTR"
        case .ankiQBank: return "Anki+QBank"
        }
    }
}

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

    /// Returns a stack-tailored note when the user selects a specific prep setup,
    /// keeping the underlying blueprint 100% universal and tool-agnostic.
    public func personalizedNote(for stack: StudyStack) -> String {
        guard stack != .universal else { return note }

        switch (stack, title) {
        // Marrow Only
        case (.marrowOnly, "Active Recall"), (.marrowOnly, "Due Recall & Volatile Facts"):
            return "Clear Marrow Bookmarks, Pearls, and yesterday's wrong Qs before any feed."
        case (.marrowOnly, "Core Reading & Notes"):
            return "Single-source Marrow RR notes (or main notes for weak subjects) — stay in one tab."
        case (.marrowOnly, "Mixed Custom Module"), (.marrowOnly, "Timed PYQ Module (30–50 Qs)"), (.marrowOnly, "Timed PYQ Module (50 Qs)"):
            return "Marrow Custom Module: 3 rotating subjects, all tags on, timed + review guesses."
        case (.marrowOnly, "Images & High-Yield Tables"):
            return "Marrow Image-Based Pearls, volatile tables, and Schema/radiology slides."
        case (.marrowOnly, "Timed PYQ Sprint"):
            return "Marrow NEET-PG & INI-CET PYQ module (50–100 Qs) + immediate miss review."
        case (.marrowOnly, "Error-Book Consolidation"), (.marrowOnly, "Error-Log Lock-In"):
            return "Review today's Marrow wrong/guessed bookmarks and lock tomorrow's 3 subjects."

        // PrepLadder / DAMS
        case (.prepladder, "Active Recall"), (.prepladder, "Due Recall & Volatile Facts"):
            return "Review PrepLadder Treasures / DAMS high-yield flashcards & bookmarked misses."
        case (.prepladder, "Core Reading & Notes"):
            return "Rapid Revision notes or class workbook annotation — single source only."
        case (.prepladder, "Mixed Custom Module"), (.prepladder, "Timed PYQ Module (30–50 Qs)"), (.prepladder, "Timed PYQ Module (50 Qs)"):
            return "Custom QBank module across 3 subjects + option-elimination review."
        case (.prepladder, "Images & High-Yield Tables"):
            return "Clinical images, Treasures charts, and volatile one-liners."
        case (.prepladder, "Timed PYQ Sprint"):
            return "50–100 timed previous-year questions + error tagging."
        case (.prepladder, "Error-Book Consolidation"), (.prepladder, "Error-Log Lock-In"):
            return "Skim today's mistake notebook and set tomorrow's 3 subjects."

        // BTR / Rapid Rev
        case (.btr, "Active Recall"), (.btr, "Due Recall & Volatile Facts"):
            return "Recall yesterday's BTR volatile sheets & red-starred facts before any feed."
        case (.btr, "Core Reading & Notes"):
            return "Read & annotate BTR / rapid-revision sheets merged with your base notes."
        case (.btr, "Mixed Custom Module"), (.btr, "Timed PYQ Module (30–50 Qs)"), (.btr, "Timed PYQ Module (50 Qs)"):
            return "25–50 rotating PYQs to test compression recall under a timer."
        case (.btr, "Images & High-Yield Tables"):
            return "Compiled image PDFs, integrated tables, and volatile numbers."
        case (.btr, "Timed PYQ Sprint"):
            return "50–100 timed PYQs — add only missing repeat concepts to your sheets."
        case (.btr, "Error-Book Consolidation"), (.btr, "Error-Log Lock-In"):
            return "Skim your chhoti copy / error log and lock tomorrow's revision pages."

        // Anki + QBank
        case (.ankiQBank, "Active Recall"), (.ankiQBank, "Due Recall & Volatile Facts"):
            return "Clear due Anki cards (i_anki / MangoMedic / AIR 54) — cap retention ~0.8 late in prep."
        case (.ankiQBank, "Core Reading & Notes"):
            return "Single-source RR notes or textbook block — unsuspend cards only for weak spots."
        case (.ankiQBank, "Mixed Custom Module"), (.ankiQBank, "Timed PYQ Module (30–50 Qs)"), (.ankiQBank, "Timed PYQ Module (50 Qs)"):
            return "Timed 25–50 mixed QBank/Reflex PYQs across 3 rotating subjects."
        case (.ankiQBank, "Images & High-Yield Tables"):
            return "First Aid, Pathoma, Sketchy Micro/Pharm, and Radiopaedia visual recall."
        case (.ankiQBank, "Timed PYQ Sprint"):
            return "50–100 timed PYQs (Reflex / QBank) + make cards only for repeat misses."
        case (.ankiQBank, "Error-Book Consolidation"), (.ankiQBank, "Error-Log Lock-In"):
            return "Skim missed-question cards/error log and set tomorrow's 3 subjects."

        default:
            return note
        }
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
        subtitle: "07:30–22:30 sustainable high-yield routine (works with any stack)",
        blocks: [
            ReferenceBlock(
                title: "Active Recall",
                startHour: 7.5,
                endHour: 9.0,
                category: .deepFocus,
                note: "Spaced recall of volatile facts: flashcards, bookmarked Qs, or yesterday's wrong-answer log before any feed."
            ),
            ReferenceBlock(
                title: "Breakfast & Reset",
                startHour: 9.0,
                endHour: 9.5,
                category: .neutralUtility,
                note: "Hydrate, eat, zero scrolling transition."
            ),
            ReferenceBlock(
                title: "Core Reading & Notes",
                startHour: 9.5,
                endHour: 12.0,
                category: .deepFocus,
                note: "Single-source revision notes or main textbook block. Stick to one platform — don't hop resources."
            ),
            ReferenceBlock(
                title: "Short Stretch Break",
                startHour: 12.0,
                endHour: 12.25,
                category: .neutralUtility,
                note: "Stand up, walk, eye reset."
            ),
            ReferenceBlock(
                title: "Mixed Custom Module",
                startHour: 12.25,
                endHour: 13.5,
                category: .deepFocus,
                note: "25–50 rotating MCQs across 3 subjects (all tags on) + option-elimination review."
            ),
            ReferenceBlock(
                title: "Lunch & Decompression",
                startHour: 13.5,
                endHour: 15.0,
                category: .neutralUtility,
                note: "Full break after lunch — protects afternoon retention."
            ),
            ReferenceBlock(
                title: "Images & High-Yield Tables",
                startHour: 15.0,
                endHour: 17.0,
                category: .deepFocus,
                note: "Clinical images, pathology/radiology slides, mnemonics, and volatile tables."
            ),
            ReferenceBlock(
                title: "Gym / Walk & Tea",
                startHour: 17.0,
                endHour: 18.0,
                category: .neutralUtility,
                note: "Physical reset 3–5×/week to prevent burnout and protect retention."
            ),
            ReferenceBlock(
                title: "Timed PYQ Sprint",
                startHour: 18.0,
                endHour: 19.75,
                category: .deepFocus,
                note: "50–100 timed previous-year questions + immediate review of every miss and lucky guess."
            ),
            ReferenceBlock(
                title: "Dinner & Unplug",
                startHour: 19.75,
                endHour: 21.0,
                category: .neutralUtility,
                note: "Full screen-free meal and rest."
            ),
            ReferenceBlock(
                title: "Error-Book Consolidation",
                startHour: 21.0,
                endHour: 22.0,
                category: .deepFocus,
                note: "Skim today's mistakes + weak-topic summary, then lock tomorrow's 3 subjects."
            ),
            ReferenceBlock(
                title: "Wind-Down & Sleep",
                startHour: 22.0,
                endHour: 22.5,
                category: .neutralUtility,
                note: "Check Mirror Timeline, export Check-In, protect 7.5–8h sleep."
            )
        ]
    )

    public static let postDutySalvage = ReferenceBlueprint(
        name: "Post-Duty 2-Hour Salvage",
        shortName: "Post-Duty (2.0h)",
        subtitle: "19:00–21:30 realistic sprint for interns & residents",
        blocks: [
            ReferenceBlock(
                title: "Due Recall & Volatile Facts",
                startHour: 19.0,
                endHour: 19.75,
                category: .deepFocus,
                note: "45m only — clear bookmarked misses, volatile tables, or one weak-subject sheet."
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
                note: "One tight previous-year question set — no browsing."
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
                title: "Due Recall & Volatile Facts",
                startHour: 10.0,
                endHour: 11.0,
                category: .deepFocus,
                note: "1h light recall only — bookmarked facts or one short revision sheet."
            ),
            ReferenceBlock(
                title: "Guilt-Free Break & Meal",
                startHour: 11.0,
                endHour: 12.5,
                category: .neutralUtility,
                note: "Sunlight, lunch, zero comparison scrolling."
            ),
            ReferenceBlock(
                title: "Core Reading & Notes",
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
                title: "Error-Log Lock-In",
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
