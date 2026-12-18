import AppKit
import Foundation

enum BrowserInspector {
    /// AppleScript URL templates for Safari / Orion (WebKit) and Chromium-based browsers.
    private static let urlScriptByBundleID: [String: String] = [
        // WebKit browsers
        "com.apple.Safari": "tell application \"Safari\" to if (count of windows) > 0 then get URL of current tab of front window",
        "com.apple.SafariTechnologyPreview": "tell application \"Safari Technology Preview\" to if (count of windows) > 0 then get URL of current tab of front window",
        "com.kagi.kagimacOS": "tell application \"Orion\" to if (count of windows) > 0 then get URL of current tab of front window",

        // Chromium-based browsers
        "com.google.Chrome": "tell application \"Google Chrome\" to if (count of windows) > 0 then get URL of active tab of front window",
        "com.google.Chrome.canary": "tell application \"Google Chrome Canary\" to if (count of windows) > 0 then get URL of active tab of front window",
        "company.thebrowser.Browser": "tell application \"Arc\" to if (count of windows) > 0 then get URL of active tab of front window",
        "com.brave.Browser": "tell application \"Brave Browser\" to if (count of windows) > 0 then get URL of active tab of front window",
        "com.microsoft.edgemac": "tell application \"Microsoft Edge\" to if (count of windows) > 0 then get URL of active tab of front window",
        "com.vivaldi.Vivaldi": "tell application \"Vivaldi\" to if (count of windows) > 0 then get URL of active tab of front window",
        "com.operasoftware.Opera": "tell application \"Opera\" to if (count of windows) > 0 then get URL of active tab of front window",
        "org.chromium.Chromium": "tell application \"Chromium\" to if (count of windows) > 0 then get URL of active tab of front window",
        "net.imput.helium": "tell application \"Helium\" to if (count of windows) > 0 then get URL of active tab of front window",
        "com.sigmaos.sigmaos.macos": "tell application \"SigmaOS\" to if (count of windows) > 0 then get URL of active tab of front window"
    ]

    /// AppleScript title templates for context-aware classification (e.g., YouTube lectures vs. doomscrolling).
    private static let titleScriptByBundleID: [String: String] = [
        // WebKit browsers
        "com.apple.Safari": "tell application \"Safari\" to if (count of windows) > 0 then get name of current tab of front window",
        "com.apple.SafariTechnologyPreview": "tell application \"Safari Technology Preview\" to if (count of windows) > 0 then get name of current tab of front window",
        "com.kagi.kagimacOS": "tell application \"Orion\" to if (count of windows) > 0 then get name of current tab of front window",

        // Chromium-based browsers
        "com.google.Chrome": "tell application \"Google Chrome\" to if (count of windows) > 0 then get title of active tab of front window",
        "com.google.Chrome.canary": "tell application \"Google Chrome Canary\" to if (count of windows) > 0 then get title of active tab of front window",
        "company.thebrowser.Browser": "tell application \"Arc\" to if (count of windows) > 0 then get title of active tab of front window",
        "com.brave.Browser": "tell application \"Brave Browser\" to if (count of windows) > 0 then get title of active tab of front window",
        "com.microsoft.edgemac": "tell application \"Microsoft Edge\" to if (count of windows) > 0 then get title of active tab of front window",
        "com.vivaldi.Vivaldi": "tell application \"Vivaldi\" to if (count of windows) > 0 then get title of active tab of front window",
        "com.operasoftware.Opera": "tell application \"Opera\" to if (count of windows) > 0 then get title of active tab of front window",
        "org.chromium.Chromium": "tell application \"Chromium\" to if (count of windows) > 0 then get title of active tab of front window",
        "net.imput.helium": "tell application \"Helium\" to if (count of windows) > 0 then get title of active tab of front window",
        "com.sigmaos.sigmaos.macos": "tell application \"SigmaOS\" to if (count of windows) > 0 then get title of active tab of front window"
    ]

    /// Fallback matching by localized app name for forks whose bundle ID varies.
    private static let chromiumAppNames: Set<String> = [
        "google chrome",
        "google chrome canary",
        "arc",
        "brave browser",
        "microsoft edge",
        "vivaldi",
        "opera",
        "chromium",
        "helium",
        "dia"
    ]

    /// Browsers without standard AppleScript URL access (use window title fallback).
    private static let titleOnlyBrowserBundleIDs: Set<String> = [
        "org.mozilla.firefox",
        "app.zen-browser.zen",
        "org.mozilla.firefoxdeveloperedition",
        "org.torproject.torbrowser"
    ]

    static func isSupportedBrowser(bundleIdentifier: String, appName: String = "") -> Bool {
        if urlScriptByBundleID[bundleIdentifier] != nil || titleOnlyBrowserBundleIDs.contains(bundleIdentifier) {
            return true
        }
        let lower = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return chromiumAppNames.contains(lower) || lower.contains("firefox") || lower.contains("safari")
    }

    static func activeDomainOrLabel(for bundleIdentifier: String, appName: String) -> String? {
        let context = activeContext(for: bundleIdentifier, appName: appName)
        if !context.domain.isEmpty {
            return context.domain
        }
        return context.title.isEmpty ? nil : context.title
    }

    /// Returns both normalized domain and active tab/window title so mixed sites like YouTube can be classified by context.
    static func activeContext(for bundleIdentifier: String, appName: String) -> (domain: String, title: String) {
        let domain = activeDomain(for: bundleIdentifier, appName: appName) ?? ""
        let title = activeTabTitle(for: bundleIdentifier, appName: appName) ?? frontWindowTitle(for: appName) ?? ""
        return (domain, title)
    }

    static func activeURL(for bundleIdentifier: String, appName: String = "") -> String? {
        let source: String
        if let matched = urlScriptByBundleID[bundleIdentifier] {
            source = matched
        } else {
            let cleanName = appName.replacingOccurrences(of: "\"", with: "")
            let lower = cleanName.lowercased()
            guard chromiumAppNames.contains(lower) else {
                return nil
            }
            source = "tell application \"\(cleanName)\" to if (count of windows) > 0 then get URL of active tab of front window"
        }

        return runAppleScript(source)
    }

    static func activeTabTitle(for bundleIdentifier: String, appName: String = "") -> String? {
        let source: String
        if let matched = titleScriptByBundleID[bundleIdentifier] {
            source = matched
        } else {
            let cleanName = appName.replacingOccurrences(of: "\"", with: "")
            let lower = cleanName.lowercased()
            guard chromiumAppNames.contains(lower) else {
                return nil
            }
            source = "tell application \"\(cleanName)\" to if (count of windows) > 0 then get title of active tab of front window"
        }

        return runAppleScript(source)
    }

    static func activeDomain(for bundleIdentifier: String, appName: String = "") -> String? {
        guard let urlString = activeURL(for: bundleIdentifier, appName: appName),
              let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return nil
        }

        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private static func frontWindowTitle(for appName: String) -> String? {
        let cleanName = appName.replacingOccurrences(of: "\"", with: "")
        guard !cleanName.isEmpty else { return nil }

        let source = """
        tell application "System Events"
            if exists process "\(cleanName)" then
                tell process "\(cleanName)"
                    if (count of windows) > 0 then
                        return name of front window
                    end if
                end tell
            end if
        end tell
        """

        guard let rawTitle = runAppleScript(source) else {
            return nil
        }

        // Clean browser suffixes like " — Mozilla Firefox"
        let trimmed = rawTitle
            .replacingOccurrences(of: " — Mozilla Firefox", with: "")
            .replacingOccurrences(of: " — Zen Browser", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return trimmed.count > 64 ? String(trimmed.prefix(64)) + "…" : trimmed
    }

    private static func runAppleScript(_ source: String) -> String? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            return nil
        }

        let result = script.executeAndReturnError(&error)
        if error != nil {
            return nil
        }

        guard let value = result.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return nil
        }

        return value
    }
}
