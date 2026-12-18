# DayAutopsy — Forensic Metrics & UX Specification

The goal of DayAutopsy's UX is **clinical clarity without preachiness**. Numbers must be immediately intuitive, impossible to rationalize away, and paired with one actionable rule for tomorrow.

---

## 1. Forensic Metrics & Formulas

### 1.1 Morning Priming Tax (MPT)
Measures how much high-novelty stimulation occurred before the first real study effort.
- **Wake Anchor ($T_{\text{wake}}$):** First device unlock/wake event after a $\ge 4\text{ hour}$ overnight gap (typically between 4:00 AM and 12:00 PM).
- **First Study Anchor ($T_{\text{study\_1}}$):** First `study` block lasting $\ge 5\text{ continuous minutes}$.
- **Formula:**
  $$\text{MPT}_{\text{minutes}} = \sum_{t \in [T_{\text{wake}},\, T_{\text{wake}} + 30\text{m}]} \text{Duration}(t, \text{social} \cup \text{rabbitHole})$$
  Plus **Startup Latency:** $T_{\text{study\_1}} - T_{\text{wake}}$.

### 1.2 Time-to-First-Escape (TTFE)
Measures how quickly study friction triggers an avoidance switch.
- For every `study` block $S_i$ that is followed within $60\text{ seconds}$ by a `social` or `rabbitHole` event:
  $$\text{TTFE}_i = \text{End}(S_i) - \text{Start}(S_i)$$
- **Reported Metric:** Median $\text{TTFE}$ across all study attempts today (e.g., *"3m 40s"*).

### 1.3 Longest Unbroken Block (LUB) & Fragmentation Index (AFI)
- **LUB:** $\max_i \text{Duration}(S_i)$ where $S_i$ has zero `social` or `rabbitHole` interruptions.
- **Attention Fragmentation Index (AFI):**
  $$\text{AFI} = \frac{\text{Total Escape Switches during Study Windows}}{\text{Total Study Hours}}$$
  *(Lower is better. AFI > 8/hr indicates severe micro-escape loops.)*

### 1.4 Illusion-of-Work Ratio (IWR)
Exposes "fake studying" inside browsers (e.g., 3 hours in Safari where 2 hours were random searches).
- $$\text{IWR} = \frac{\text{Browser Time in } \text{rabbitHole} \cup \text{social}}{\text{Total Browser Time}}$$

---

## 2. Classification Heuristics (On-Device)

Events are classified in priority order:
1. **Explicit User Rules:** User-pinned study apps/domains (e.g., `ankiweb.net`, `GoodNotes`, `Obsidian`, `Coursera`, `PubMed`, local PDFs) always map to `study`.
2. **Known Social / Video Feeds:** `instagram.com`, `facebook.com`, `x.com`, `twitter.com`, `tiktok.com`, `reddit.com`, `youtube.com/shorts` → `social`.
3. **Search & Rabbit-Hole Detection:**
   - Search engines (`google.com/search`, `duckduckgo.com`) start as `neutral` for 20 seconds; if followed by a non-study domain or $> 3$ rapid unrelated queries in 5 minutes, the sequence is tagged `rabbitHole`.
4. **Everything Else:** `neutral` (utilities, Finder, Settings, Messages).

---

## 3. The 10:00 PM Autopsy Receipt (UX Layout)

The nightly notification opens a single-screen **Autopsy Receipt** designed to be read in 15 seconds:

1. **The Dual-Strip Time Mirror (Top):**
   - **Strip 1 — Your Reality:** Horizontal timeline from $T_{\text{wake}}$ to 10:00 PM (`Green` = Deep Study, `Red` = Social Escape, `Amber` = Random Browse, `Slate` = Neutral/Idle). Visually exposes "confetti days" (tiny green slivers shredded by red/amber bars).
   - **Strip 2 — Ideal Counterpart Mirror (Same Hours):** Directly stacked below Strip 1, aligned to the exact same $T_{\text{wake}}$–10:00 PM window, showing what a disciplined counterpart did in those exact minutes (15m screen-free wake → 75m unbroken study blocks → 15m intentional resets).
   - **Ideal Mirror Delta:** Displays exact deep-study hours lost (e.g., `-3h 40m`) across the same clock.
2. **The 3 Vital Signs (Middle):**
   - **Morning Tax:** `38m social before studying`
   - **Median Before Escape:** `4m 12s`
   - **Ideal Mirror Delta & Best Block:** `-3h 40m` (`11m` best block, `19 escapes`)
3. **The 1-Line Verdict (Bottom):**
   - Generated deterministically from the dominant failure mode:
     - *High MPT:* "You didn't run out of willpower at 4 PM—you primed your brain for Reels at 7:12 AM, trailing your ideal counterpart by 3h 40m."
     - *Low TTFE + High IWR:* "You sat at your desk for 3 hours, but switched to random tabs every 4 minutes."
4. **Tomorrow's Single Rule (CTA Button):**
   - `[ Apply Earned Unlock: Lock Social until first 25m Study Block ]`
