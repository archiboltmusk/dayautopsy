# DayAutopsy

**A native macOS-first forensic reality mirror for your attention.**

DayAutopsy compares live app and browser telemetry side-by-side against an ideal **Reference Twin** day blueprint (such as the **INI-CET / NEET-PG High-Yield Rhythm**, `07:00–23:00`). Instead of passive daily screen-time totals, it exposes exact context switches, drift time, and **attention escapes** (`Deep Focus → Drift`) in real time.

---

## Dual-Track Mirror Architecture

```text
┌───────────────────────────────────────────────────────────────────┐
│  Reference Twin (06:00–24:00)  [■■■ Focus ■■■][ Neutral ][■■■]    │
│  Your Live Telemetry           [■][R][■][■■][  Neutral  ][■][R]   │
└───────────────────────────────────────────────────────────────────┘
```

- **Top Track — Reference Twin:** Loaded from `DayAutopsyCore` (`ReferenceBlueprint.medicalExamHighYield`), mapping 07:00–23:00 deep-focus blocks and intentional recovery windows.
- **Bottom Track — Live Telemetry:** Recorded locally by `WorkspaceMonitor` via `NSWorkspace.didActivateApplicationNotification`, a 1-second timer, and `BrowserInspector` (`NSAppleScript` active-tab URL inspection for Safari, Google Chrome, and Arc).
- **Menu Bar Pulse:** Live `● Focus  ○ Drift  ↗ Escapes` readout inside a SwiftUI `MenuBarExtra` (`.window` style), paired with the full **Reality Mirror** companion window.

### Default Classification Rules

| Category | Apps | Browser Domains |
| :--- | :--- | :--- |
| **Deep Focus** (`.deepFocus`) | `Preview`, `Goodnotes`, `Anki`, `Obsidian` | `pubmed.ncbi.nlm.nih.gov`, `radiopaedia.org`, `osmosis.org`, `amboss.com` |
| **Drift** (`.drift`) | `Instagram`, `Facebook`, `X`, `Twitter`, `Reddit`, `YouTube`, `TikTok` | `instagram.com`, `facebook.com`, `x.com`, `twitter.com`, `reddit.com`, `youtube.com` |
| **Neutral Utility** (`.neutralUtility`) | All other apps | All other domains |

---

## Monorepo Layout

- `Core/` — Shared Swift Package (`DayAutopsyCore`, macOS 14+ & iOS 17+)
  - `AttentionCategory` (`.deepFocus`, `.neutralUtility`, `.drift`)
  - `AttentionEvent` (`SwiftData` `@Model`)
  - `ReferenceBlock` & `ReferenceBlueprint` (including `medicalExamHighYield`)
- `DayAutopsyMac/` — Native macOS Menu Bar + Companion Window executable (`swift run`)
  - `BrowserInspector.swift` — Safari, Google Chrome, and Arc active tab URL reader
  - `WorkspaceMonitor.swift` — `@MainActor ObservableObject` telemetry engine & local SwiftData store
  - `DualTrackDNAStripView.swift` — Horizontal 06:00–24:00 Reference Twin vs. Live Telemetry strip
  - `MirrorDashboardView.swift` — Metric cards, Dual-Track DNA Strip, and Recent Context Switches
  - `DayAutopsyApp.swift` — `@main` `MenuBarExtra` + `Window("DayAutopsy — Reality Mirror")`
- `DayAutopsyMobile/` — Placeholder for Phase 2 (iOS/iPadOS `FamilyControls`, `DeviceActivityMonitor`, `ManagedSettings`, `CloudKit`)
- `DayAutopsyWatch/` — Placeholder for Phase 3 (watchOS complications & haptic nudges)
- `docs/` — Architecture and metrics specifications

---

## Build & Run (macOS 14+)

```bash
cd DayAutopsyMac
swift build
swift run
```

Zero third-party dependencies. Native Swift, SwiftUI, AppKit, and SwiftData.

---

## macOS Automation Permission Setup

To read the active tab URL in **Safari**, **Google Chrome**, or **Arc**, macOS requires Automation permission for `NSAppleScript`:

1. Launch `DayAutopsyMac` and switch to Safari, Google Chrome, or Arc.
2. When macOS prompts for permission to control your browser, click **Allow**.
3. If you previously declined the prompt or want to verify permissions manually, open:
   **System Settings → Privacy & Security → Automation**
4. Find `DayAutopsyMac` (or **Terminal** if launched via `swift run`) and enable the toggles for **Safari**, **Google Chrome**, and/or **Arc**.

Without Automation permission, DayAutopsy still tracks active macOS applications cleanly—it simply skips domain-level inspection for browsers.

---

## Roadmap

- **Phase 1 — `DayAutopsyMac` (Current):** Native menu bar pulse, browser domain inspection, local `SwiftData` event log, Dual-Track DNA Strip, and Reality Mirror companion window.
- **Phase 2 — `DayAutopsyMobile`:** iOS/iPadOS companion using `FamilyControls`, `DeviceActivityMonitor`, `ManagedSettings` Earned Unlock shields, and private `CloudKit` sync.
- **Phase 3 — `DayAutopsyWatch`:** Glanceable watchOS complications and haptic nudges on attention escapes.

---

## Privacy Guarantee

All telemetry, app switches, domain logs, and `SwiftData` records stay **100% local on your Mac**. Zero third-party SDKs, zero analytics servers, and zero external network calls.
