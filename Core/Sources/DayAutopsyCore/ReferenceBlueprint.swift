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
    public let subtitle: String
    public let blocks: [ReferenceBlock]

    public init(
        id: UUID = UUID(),
        name: String,
        subtitle: String,
        blocks: [ReferenceBlock]
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.blocks = blocks
    }

    public var totalFocusHours: Double {
        let minutes = blocks
            .filter { $0.category == .deepFocus }
            .reduce(0) { $0 + $1.durationMinutes }
        return Double(minutes) / 60.0
    }

    public static let medicalExamHighYield = ReferenceBlueprint(
        name: "INI-CET / NEET-PG High-Yield Rhythm",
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
}
