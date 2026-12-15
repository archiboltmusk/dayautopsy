# DayAutopsy — Apple Ecosystem Architecture

This document defines the technical architecture, Apple API boundaries, data schemas, and privacy model for **DayAutopsy** across **macOS**, **iOS/iPadOS**, and **Safari**.

---

## 1. System Overview

DayAutopsy operates as a **local-first, multi-device telemetry pipeline** synced exclusively through the user's private iCloud (`CloudKit` Private Database):

1. **Collectors** (macOS daemon, Safari WebExtension, iOS `DeviceActivity` + Shortcuts hook) emit lightweight `DeviceEvent` records.
2. **Classifier** maps apps, window titles, and domains into four states: `study`, `social`, `rabbit_hole`, or `neutral`.
3. **CloudKit Sync Engine** (`SwiftData` + `CloudKit`) merges events from iPhone, iPad, and Mac into a single chronological stream.
4. **Autopsy Engine** runs at 10:00 PM (or on-demand) to compute forensic metrics, detect escape patterns, and generate the **Autopsy Receipt**.
5. **Enforcement Layer** (`ManagedSettings`) applies optional **Earned Unlock** shields on iOS/iPadOS for the next morning.

---

## 2. Platform Collectors & Apple API Reality

### 2.1 macOS Daemon (SwiftUI Menubar App)
macOS provides the highest-resolution telemetry without requiring Screen Recording permissions:
- **App Switches:** `NSWorkspace.shared.notificationCenter` observing `NSWorkspace.didActivateApplicationNotification` gives exact bundle IDs and timestamps.
- **Window Title & Active Context:** Accessibility API (`AXUIElementCopyAttributeValue` for `kAXTitleAttribute` / `kAXFocusedWindowAttribute`) distinguishes *studying a textbook PDF in Preview* from *watching unrelated videos* or *browsing random tabs*.
- **Wake & Idle Detection:**
  - `NSWorkspace.screensDidWakeNotification` / `sessionDidBecomeActiveNotification` marks morning wake-up on Mac.
  - `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown / .mouseMoved)` detects passive idle gaps (> 3 minutes without input).

### 2.2 Browser Telemetry (`SFSafariWebExtension`)
A single **Safari WebExtension** (Manifest V3) ships inside both the macOS and iOS/iPadOS app bundles:
- Observes `tabs.onActivated`, `tabs.onUpdated` (URL/title changes), and `windows.onFocusChanged`.
- Extracts only the **hostname + normalized path category** (never full form inputs or page contents) and passes classified events to the host app via `browser.runtime.sendNativeMessage` (macOS) or App Group `UserDefaults` / `FileManager` container (iOS).
- **Optional Chrome/Brave/Arc Support (macOS):** Companion Chromium MV3 extension communicating via Native Messaging Host to the same local SQLite/SwiftData store.

### 2.3 iOS & iPadOS (`FamilyControls` + `DeviceActivity` + Shortcuts Bridge)
Apple's Screen Time framework (`FamilyControls`, `DeviceActivity`, `ManagedSettings`) enforces strict privacy sandboxing:
- **What `DeviceActivity` gives you:**
  - Category and app usage totals inside a sandboxed `DeviceActivityReport` SwiftUI extension.
  - Threshold callbacks in `DeviceActivityMonitor` (e.g., firing `eventDidReachThreshold` after 5 minutes of Social Media).
- **The Apple Constraint:** `DeviceActivity` does **not** expose raw, per-second app-open timestamps directly to the main app process.
- **DayAutopsy's Workaround (Hybrid Telemetry):**
  1. **DeviceActivity Thresholds:** Register incremental 1-minute / 5-minute / 15-minute `DeviceActivityEvent` thresholds on `SocialNetworking` and `Entertainment` categories to log coarse burst timestamps in the shared App Group container.
  2. **Shortcuts Automation Hook (Power-User Mode):** Provide a 1-tap **AppIntent** (*"Log App Open"*) that users can bind to iOS Personal Automation (*"When Instagram, Facebook, or YouTube is opened → Run DayAutopsy Log"*). This records exact, zero-latency open timestamps without violating App Store rules.
  3. **Study Anchor (`ActivityKit` + `FocusFilter`):** When the user starts a Study Anchor (or activates "Study Focus"), a Live Activity runs on the Lock Screen/Dynamic Island. Any `DeviceActivity` threshold hit or Shortcuts trigger while a Study Anchor is active is immediately tagged as an **Escape Event**.

---

## 3. Core Data Model (`SwiftData` + `CloudKit`)

```swift
enum ActivityCategory: String, Codable {
    case study        // Anki, GoodNotes, Notion, verified study domains/PDFs
    case social       // Instagram, Facebook, X, TikTok, Reddit, YouTube Shorts
    case rabbitHole   // Unclassified random searches, news, shopping, wikis
    case neutral      // System utilities, Finder, Messages, Calls
}

@Model
final class DeviceEvent {
    var id: UUID
    var deviceId: String          // e.g., "iPhone", "MacBook-Pro", "iPad"
    var timestamp: Date
    var endTimestamp: Date?
    var bundleId: String?         // e.g., "com.burbn.instagram"
    var domain: String?           // e.g., "instagram.com", "ncbi.nlm.nih.gov"
    var contextTitle: String?     // Sanitized window/tab title
    var category: ActivityCategory
    var isStudyAnchorActive: Bool
}

@Model
final class StudySession {
    var id: UUID
    var startTime: Date
    var endTime: Date?
    var targetMinutes: Int
    var escapeCount: Int
    var longestUnbrokenSeconds: TimeInterval
}
```

---

## 4. App Store Review & Entitlements Strategy

- **Entitlement:** `com.apple.developer.family-controls` (Family Controls Individual/Distribution) is required for iOS `FamilyControls` / `ManagedSettings`.
- **Phase 1 Independence:** Because macOS (`NSWorkspace` + `AXUIElement` + `SFSafariWebExtension`) requires **zero** special Apple entitlements, Phase 1 can be built, tested, and shipped (via direct DMG/notarized build or Mac App Store) immediately while the `FamilyControls` entitlement request is in review.
- **Privacy Nutrition Label:** "Data Not Collected" — all `DeviceEvent` data resides in local `SwiftData` storage and the user's private `CloudKit` container.
