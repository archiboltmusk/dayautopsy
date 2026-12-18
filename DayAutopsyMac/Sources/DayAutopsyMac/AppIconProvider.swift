import AppKit
import SwiftUI

/// Loads and caches native macOS app icons by bundle ID, plus bundled brand artwork.
@MainActor
final class AppIconProvider {
    static let shared = AppIconProvider()

    private var iconCache: [String: NSImage] = [:]
    private var brandMarkImage: NSImage?
    private var heroImage: NSImage?

    private init() {}

    func appIcon(bundleIdentifier: String, appName: String = "") -> NSImage? {
        let key = bundleIdentifier.lowercased()
        if let cached = iconCache[key] {
            return cached
        }

        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            iconCache[key] = icon
            return icon
        }

        if !appName.isEmpty {
            let guessPath = "/Applications/\(appName).app"
            if FileManager.default.fileExists(atPath: guessPath) {
                let icon = NSWorkspace.shared.icon(forFile: guessPath)
                iconCache[key] = icon
                return icon
            }
        }

        return nil
    }

    func bundledImage(named resourceName: String, ext: String = "png") -> NSImage? {
        if resourceName == "BrandMark", let brandMarkImage { return brandMarkImage }
        if resourceName == "OnboardingHero", let heroImage { return heroImage }

        let candidates: [URL?] = [
            Bundle.main.url(forResource: resourceName, withExtension: ext),
            Bundle.main.resourceURL?.appendingPathComponent("\(resourceName).\(ext)"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Packaging/Assets/\(resourceName).\(ext)")
        ]

        for candidate in candidates.compactMap({ $0 }) {
            if FileManager.default.fileExists(atPath: candidate.path),
               let img = NSImage(contentsOf: candidate) {
                if resourceName == "BrandMark" { brandMarkImage = img }
                if resourceName == "OnboardingHero" { heroImage = img }
                return img
            }
        }

        return nil
    }
}

/// Reusable crisp app icon view with graceful SF Symbol fallback.
struct MacAppIconView: View {
    let bundleIdentifier: String
    let appName: String
    var size: CGFloat = 24

    var body: some View {
        if let nsImage = AppIconProvider.shared.appIcon(bundleIdentifier: bundleIdentifier, appName: appName) {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .fill(Color.primary.opacity(0.08))
                Image(systemName: "app.fill")
                    .font(.system(size: size * 0.5))
                    .foregroundStyle(.secondary)
            }
            .frame(width: size, height: size)
        }
    }
}

/// Reusable DayAutopsy glass prism brand mark.
struct BrandMarkView: View {
    var size: CGFloat = 28

    var body: some View {
        if let nsImage = AppIconProvider.shared.bundledImage(named: "BrandMark") {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                .shadow(color: Color.green.opacity(0.25), radius: 6, y: 2)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.08, green: 0.14, blue: 0.18), Color(red: 0.04, green: 0.06, blue: 0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
                    )
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundStyle(.green)
            }
            .frame(width: size, height: size)
        }
    }
}
