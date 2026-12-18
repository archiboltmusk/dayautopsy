import AppKit
import Foundation

struct BrowserContextResult: Sendable {
    let domain: String
    let title: String
    let permissionDenied: Bool

    static let empty = BrowserContextResult(domain: "", title: "", permissionDenied: false)
}

enum BrowserInspector {
    private static let separator = "|||DA_SEP|||"

    /// Combined AppleScript templates returning "URL|||DA_SEP|||Title" in a single IPC call.
    private static let combinedScriptByBundleID: [String: String] = [
        // WebKit browsers
        "com.apple.Safari": "tell application \"Safari\" to if (count of windows) > 0 then return (URL of current tab of front window as text) & \"|||DA_SEP|||\" & (name of current tab of front window as text)",
        "com.apple.SafariTechnologyPreview": "tell application \"Safari Technology Preview\" to if (count of windows) > 0 then return (URL of current tab of front window as text) & \"|||DA_SEP|||\" & (name of current tab of front window as text)",
        "com.kagi.kagimacOS": "tell application \"Orion\" to if (count of windows) > 0 then return (URL of current tab of front window as text) & \"|||DA_SEP|||\" & (name of current tab of front window as text)",

        // Chromium-based browsers
        "com.google.Chrome": "tell application \"Google Chrome\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "com.google.Chrome.canary": "tell application \"Google Chrome Canary\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "company.thebrowser.Browser": "tell application \"Arc\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "com.brave.Browser": "tell application \"Brave Browser\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "com.microsoft.edgemac": "tell application \"Microsoft Edge\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "com.vivaldi.Vivaldi": "tell application \"Vivaldi\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "com.operasoftware.Opera": "tell application \"Opera\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "org.chromium.Chromium": "tell application \"Chromium\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "net.imput.helium": "tell application \"Helium\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)",
        "com.sigmaos.sigmaos.macos": "tell application \"SigmaOS\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"|||DA_SEP|||\" & (title of active tab of front window as text)"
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
        if combinedScriptByBundleID[bundleIdentifier] != nil || titleOnlyBrowserBundleIDs.contains(bundleIdentifier) {
            return true
        }
        let lower = appName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return chromiumAppNames.contains(lower) || lower.contains("firefox") || lower.contains("safari")
    }

    /// Returns domain, tab/window title, and whether macOS Automation permission (-1743) was denied.
    /// Designed to be safely callable from a background thread to avoid main-thread UI stalls.
    static func activeContext(for bundleIdentifier: String, appName: String) -> BrowserContextResult {
        if titleOnlyBrowserBundleIDs.contains(bundleIdentifier) {
            let titleResult = frontWindowTitle(for: appName)
            return BrowserContextResult(domain: "", title: titleResult.value ?? "", permissionDenied: titleResult.permissionDenied)
        }

        let source: String
        if let matched = combinedScriptByBundleID[bundleIdentifier] {
            source = matched
        } else {
            let cleanName = appName.replacingOccurrences(of: "\"", with: "")
            let lower = cleanName.lowercased()
            guard chromiumAppNames.contains(lower) else {
                let titleResult = frontWindowTitle(for: appName)
                return BrowserContextResult(domain: "", title: titleResult.value ?? "", permissionDenied: titleResult.permissionDenied)
            }
            source = "tell application \"\(cleanName)\" to if (count of windows) > 0 then return (URL of active tab of front window as text) & \"\(separator)\" & (title of active tab of front window as text)"
        }

        let scriptResult = runAppleScript(source)
        if scriptResult.permissionDenied {
            return BrowserContextResult(domain: "", title: "", permissionDenied: true)
        }

        guard let combined = scriptResult.value, !combined.isEmpty else {
            return .empty
        }

        let parts = combined.components(separatedBy: separator)
        let rawURL = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rawTitle = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""

        var domain = ""
        if let url = URL(string: rawURL), let host = url.host?.lowercased(), !host.isEmpty {
            domain = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }

        return BrowserContextResult(domain: domain, title: rawTitle, permissionDenied: false)
    }

    private static func frontWindowTitle(for appName: String) -> (value: String?, permissionDenied: Bool) {
        let cleanName = appName.replacingOccurrences(of: "\"", with: "")
        guard !cleanName.isEmpty else { return (nil, false) }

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

        let result = runAppleScript(source)
        if result.permissionDenied {
            return (nil, true)
        }
        guard let rawTitle = result.value else {
            return (nil, false)
        }

        let trimmed = rawTitle
            .replacingOccurrences(of: " — Mozilla Firefox", with: "")
            .replacingOccurrences(of: " — Zen Browser", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let shortened = trimmed.count > 64 ? String(trimmed.prefix(64)) + "…" : trimmed
        return (shortened, false)
    }

    private static func runAppleScript(_ source: String) -> (value: String?, permissionDenied: Bool) {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            return (nil, false)
        }

        let result = script.executeAndReturnError(&error)
        if let err = error {
            let code = (err[NSAppleScript.errorNumber] as? Int) ?? 0
            // -1743 = errAEEventNotPermitted (Automation permission denied in System Settings)
            return (nil, code == -1743)
        }

        guard let value = result.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return (nil, false)
        }

        return (value, false)
    }
}
