import Foundation

#if ENABLE_SWIFTDATA
import SwiftData

@Model
public final class AttentionEvent {
    public var id: UUID
    public var timestamp: Date
    public var bundleIdentifier: String
    public var appName: String
    public var domainOrTitle: String
    public var categoryRaw: String
    public var durationSeconds: Int
    public var isEscapeFromFocus: Bool

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        bundleIdentifier: String,
        appName: String,
        domainOrTitle: String,
        category: AttentionCategory,
        durationSeconds: Int = 0,
        isEscapeFromFocus: Bool = false
    ) {
        self.id = id
        self.timestamp = timestamp
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.domainOrTitle = domainOrTitle
        self.categoryRaw = category.rawValue
        self.durationSeconds = durationSeconds
        self.isEscapeFromFocus = isEscapeFromFocus
    }

    public var category: AttentionCategory {
        get {
            AttentionCategory(rawValue: categoryRaw) ?? .neutralUtility
        }
        set {
            categoryRaw = newValue.rawValue
        }
    }
}
#else
public final class AttentionEvent: Identifiable, Codable {
    public var id: UUID
    public var timestamp: Date
    public var bundleIdentifier: String
    public var appName: String
    public var domainOrTitle: String
    public var categoryRaw: String
    public var durationSeconds: Int
    public var isEscapeFromFocus: Bool

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        bundleIdentifier: String,
        appName: String,
        domainOrTitle: String,
        category: AttentionCategory,
        durationSeconds: Int = 0,
        isEscapeFromFocus: Bool = false
    ) {
        self.id = id
        self.timestamp = timestamp
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.domainOrTitle = domainOrTitle
        self.categoryRaw = category.rawValue
        self.durationSeconds = durationSeconds
        self.isEscapeFromFocus = isEscapeFromFocus
    }

    public var category: AttentionCategory {
        get {
            AttentionCategory(rawValue: categoryRaw) ?? .neutralUtility
        }
        set {
            categoryRaw = newValue.rawValue
        }
    }
}
#endif
