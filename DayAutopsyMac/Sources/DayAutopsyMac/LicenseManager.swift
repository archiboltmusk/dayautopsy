import Foundation

@MainActor
final class LicenseManager: ObservableObject {
    enum Tier: String {
        case free = "Free"
        case pro = "Pro"
        case supporter = "Supporter"
    }

    @Published private(set) var tier: Tier = .free
    @Published private(set) var licenseKey: String = ""
    @Published var keyDraft: String = ""
    @Published var statusMessage: String = ""
    @Published var showLicenseSheet: Bool = false
    @Published var showOnboardingSheet: Bool = false

    var isPro: Bool {
        tier == .pro || tier == .supporter
    }

    private let defaultsKey = "dayautopsy.license.key"
    private let defaultsTierKey = "dayautopsy.license.tier"

    init() {
        let savedKey = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        let savedTier = UserDefaults.standard.string(forKey: defaultsTierKey) ?? ""
        if !savedKey.isEmpty, let parsed = Tier(rawValue: savedTier), parsed != .free {
            self.licenseKey = savedKey
            self.keyDraft = savedKey
            self.tier = parsed
        }
    }

    /// Validates a license key locally and unlocks Pro / Supporter features.
    /// Accepted formats for Phase 1 offline testing:
    /// - `DA-PRO-XXXX-XXXX`
    /// - `DA-SUP-XXXX-XXXX`
    /// Replace or supplement with Lemon Squeezy / Paddle API verification before public launch.
    @discardableResult
    func activate(rawKey: String) -> Bool {
        let normalized = rawKey
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        guard !normalized.isEmpty else {
            statusMessage = "Enter a license key first."
            return false
        }

        guard let matchedTier = Self.validateFormat(normalized) else {
            statusMessage = "Invalid key format. Expected DA-PRO-XXXX-XXXX or DA-SUP-XXXX-XXXX."
            return false
        }

        licenseKey = normalized
        keyDraft = normalized
        tier = matchedTier
        statusMessage = "\(matchedTier.rawValue) unlocked on this Mac."

        UserDefaults.standard.set(normalized, forKey: defaultsKey)
        UserDefaults.standard.set(matchedTier.rawValue, forKey: defaultsTierKey)
        return true
    }

    func deactivate() {
        licenseKey = ""
        keyDraft = ""
        tier = .free
        statusMessage = "Reverted to Free tier."

        UserDefaults.standard.removeObject(forKey: defaultsKey)
        UserDefaults.standard.removeObject(forKey: defaultsTierKey)
    }

    private static func validateFormat(_ key: String) -> Tier? {
        let parts = key.split(separator: "-")
        guard parts.count == 4, parts[0] == "DA" else {
            return nil
        }

        let segmentValid = parts[2].count == 4 && parts[3].count == 4
            && parts[2].allSatisfy(\.isHexDigit)
            && parts[3].allSatisfy(\.isHexDigit)

        guard segmentValid else {
            return nil
        }

        if parts[1] == "PRO" {
            return .pro
        }
        if parts[1] == "SUP" {
            return .supporter
        }
        return nil
    }
}
