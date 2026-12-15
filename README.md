# DayAutopsy

**Stop wondering what you did wrong at the end of the day. See the forensic reality.**

DayAutopsy is a privacy-first behavioral telemetry and focus system for the **Apple ecosystem** (macOS, iOS, iPadOS, and Safari). Instead of showing vague daily totals (*"Safari: 3h 12m, Instagram: 1h 45m"*) or relying on dumb timers that you bypass, DayAutopsy performs a **10:00 PM forensic autopsy** of your day—reconstructing the exact timeline of **intent vs. escape**.

---

## Why Current Tools Fail

1. **Aggregate Totals Hide Avoidance:** When Screen Time says *"Safari: 3 hours,"* your brain rationalizes *"I was studying."* It hides the fact that you opened 44 random tabs between 2-minute PDF glances.
2. **Blockers Fight Symptoms Without Diagnosis:** Blocking Instagram after you've already spent 40 minutes scrolling in bed doesn't fix the dopamine priming that fractured your morning.
3. **Cross-Device Blind Spots:** You wake up scrolling on iPhone, "study" on Mac or iPad, and bounce to your phone whenever study friction hits. No single device sees the full loop.

---

## The DayAutopsy Thesis: Reality Solves the Problem

When you see an undeniable, second-by-second mirror of your day at 10:00 PM, you stop blaming "lack of willpower" and see the exact mechanism:

- **Morning Priming Tax (MPT):** How many minutes of high-novelty feeds (Instagram, Facebook, Reels, Shorts) you consumed within 30 minutes of waking up—and how long it delayed your first real study block.
- **Time-to-First-Escape (TTFE):** The median time between opening a **Study Anchor** (Anki, GoodNotes, textbook PDF, lecture portal) and fleeing to social media or a random browser search.
- **Longest Unbroken Block (LUB) & Fragmentation Index:** Your longest contiguous deep-study streak vs. switches per study hour.
- **Illusion-of-Work Ratio (IWR):** Browser time spent on verified study domains vs. random search/browse rabbit holes.

> **Example 10:00 PM Verdict:**
> *"You opened your study apps 21 times today, but your longest unbroken session was **9 minutes**. You lost the day at **7:14 AM** with a 38-minute Reels session before touching your desk, and escaped to Instagram **16 times** within 4 minutes of opening a PDF. **Tomorrow's Rule:** Instagram stays shielded until your first 25-minute Study Anchor completes."*

---

## The 3-Act Daily Loop

1. **Morning — The Wake-Up Mirror & Earned Unlock**
   - Lock Screen widget shows yesterday's **Morning Priming Tax** and **Longest Unbroken Block**.
   - Optional **Earned Unlock** (`ManagedSettings`): Social apps stay shielded until you complete your first unbroken 25-minute Study Anchor.
2. **Daytime — Passive Telemetry + Study Anchor**
   - **macOS Menubar Daemon** tracks app switches, active window titles, and wake/idle state locally.
   - **Safari / Browser WebExtension** classifies active domains (`study`, `social`, `rabbit_hole`, `neutral`).
   - **iOS / iPadOS Live Activity** (`ActivityKit`) anchors active study sessions and flags every leave-event as an **Escape**.
3. **10:00 PM — The Nightly Autopsy Receipt**
   - Unified cross-device **24-Hour Strip** (Deep Study / Social Escape / Random Browse / Idle).
   - Four forensic numbers + a one-sentence diagnosis + one concrete rule for tomorrow morning.

---

## Apple Ecosystem Architecture

| Layer | Technology | Role |
| :--- | :--- | :--- |
| **macOS Telemetry** | `NSWorkspace`, `AXUIElement`, `IOKit` | Millisecond app/window switch & wake-time logging |
| **Browser Layer** | `SFSafariWebExtension` (iOS, iPadOS, macOS) | Domain & tab-switch classification (Study vs. Rabbit-Hole) |
| **iOS / iPadOS** | `FamilyControls`, `DeviceActivity`, `ManagedSettings` | Category totals, threshold events, & Earned Unlock shields |
| **iOS Switch Hook** | `AppIntents` + Shortcuts Automation | Captures exact open timestamps for social apps on iOS |
| **Study Anchor** | `ActivityKit` + `FocusFilter` | Lock Screen Live Activity & Focus-mode integration |
| **Unified Sync** | `SwiftData` + `CloudKit` (Private DB) | Merges iPhone + iPad + Mac events into one 24h timeline |

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full technical design, data models, and Apple privacy/entitlement workarounds, and [`docs/AUTOPSY_METRICS_AND_UX.md`](docs/AUTOPSY_METRICS_AND_UX.md) for scoring formulas and UI specs.

---

## Build Roadmap

- **Phase 1 — macOS Menubar + Safari Extension (MVP):** Local `NSWorkspace` + window-title + domain classifier, SQLite/SwiftData event log, and the 10:00 PM Autopsy Receipt window. *(Zero App Store entitlement blockers; immediate daily utility.)*
- **Phase 2 — iOS Companion + Shortcuts Bridge:** `ActivityKit` Study Anchor, `FamilyControls` / `DeviceActivity` integration, and optional Shortcuts Automation hook for exact iOS social-open timestamps.
- **Phase 3 — CloudKit Unified Timeline & Earned Unlocks:** Cross-device iCloud merge + `ManagedSettings` morning shields unlocked only by completing a verified Study Anchor.
- **Phase 4 — Polish & TestFlight:** Onboarding, custom domain/app tagging, and weekly trend autopsies.

---

## Privacy Guarantee

All behavioral telemetry, window titles, and domain logs stay **100% on-device** and in your **private iCloud container** (`CloudKit` private database). Zero third-party analytics, zero cloud servers, zero data leaves your Apple ID.
