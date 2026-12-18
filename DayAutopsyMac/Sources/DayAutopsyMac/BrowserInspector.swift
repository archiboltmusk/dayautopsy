import Foundation

enum BrowserInspector {
    private static let supportedBrowsers: [String: String] = [
        "com.apple.Safari": "tell application \"Safari\" to if (count of windows) > 0 then get URL of current tab of front window",
        "com.google.Chrome": "tell application \"Google Chrome\" to if (count of windows) > 0 then get URL of active tab of front window",
        "company.thebrowser.Browser": "tell application \"Arc\" to if (count of windows) > 0 then get URL of active tab of front window"
    ]

    static func isSupportedBrowser(bundleIdentifier: String) -> Bool {
        supportedBrowsers[bundleIdentifier] != nil
    }

    static func activeURL(for bundleIdentifier: String) -> String? {
        guard let source = supportedBrowsers[bundleIdentifier] else {
            return nil
        }

        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            return nil
        }

        let result = script.executeAndReturnError(&error)
        if error != nil {
            return nil
        }

        guard let urlString = result.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else {
            return nil
        }

        return urlString
    }

    static func activeDomain(for bundleIdentifier: String) -> String? {
        guard let urlString = activeURL(for: bundleIdentifier),
              let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return nil
        }

        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
