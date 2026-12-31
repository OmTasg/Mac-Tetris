# Stacker - Falling Tetra Blocks (macOS)

A native macOS menu bar puzzle app built in Swift & SwiftUI — floating cleanly above your workspace with persistent game state, study/focus locks, clean-board break prompts, stealth showcase autopilot, and detailed run telemetry.

---

## 📸 Demo & Screenshots

| Live Autopilot Demo | Classic + Break Guard | Cyberpunk 2099 Theme |
| :---: | :---: | :---: |
| <img src="docs/screenshots/gameplay-demo.gif" alt="Live Showcase Gameplay Demo" width="230" /> | <img src="docs/screenshots/gameplay-classic.png" alt="Classic Gameplay with Break Guard" width="230" /> | <img src="docs/screenshots/gameplay-cyberpunk.png" alt="Cyberpunk 2099 Gameplay Backdrop" width="230" /> |

| All-Time Stats & Ranks | 20-Tier Themes Gallery | Study Lock (Gargantua) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/analytics-stats.png" alt="All-Time Score Analytics Dashboard" width="230" /> | <img src="docs/screenshots/themes-gallery.png" alt="Themes and Customizations Tab" width="230" /> | <img src="docs/screenshots/study-lock.png" alt="Study Lock Gargantua Shader" width="230" /> |

---

## ✨ Features

- **Always-on-Top Menu Bar Overlay**:
  - Lives in the top macOS menu bar and opens anchored cleanly in the upper-right corner above all windows and full-screen spaces (`NSWindow.Level.floating`).
  - Automatically pauses and hides when clicking outside the window, switching apps, pressing global `Esc`, or pressing `⌘W`.
  - **Quick Window Transparency**: Cycle presets (`100%` → `85%` → `70%` → `50%` → `100%`) directly from the bottom-right footer pill or fine-tune in `5%` increments (`30%`–`100%`) via `[`/`-` and `]`/`=` — persisted in `UserDefaults`.

- **Study Lock (Focus Timer & Accountability)**:
  - Lock Stacker out for preset blocks (**15m, 25m, 45m, 60m, 90m, 120m**) or custom **5–180 minute** slider intervals while safely preserving your active board and score.
  - Persists countdown across restarts and shows remaining time in the footer and right-click menu bar menu.
  - **Strict Mode & Friction Unlock**: Enable Strict Lock to disable early unlocking completely, or require typing a full accountability sentence character-for-character (with Copy/Paste/Edit menu keybind support) to break a lock early.
  - Tracks **Completed**, **Total Locked** time, **Gave Up** count, and **Discipline %** across the lock modal, active lock screen, and Stats tab.

- **Break Guard (Clean-Board Focus Prompt)**:
  - One-click toggle via the footer bell icon (`🔔`), pressing **`N`**, the Study Lock tab switch, or the right-click menu bar menu; displays a glowing amber **`● Break ON`** pill in the bottom bar when armed.
  - Detects clean low-board stopping points (`0`-block clears, line clears down to `<= 14` blocks across `<= 2` rows with `<= 1` hole, or `<= 16` blocks across `<= 3` rows with `0` holes after clearing), automatically pauses the game, and opens the Study Lock prompt with a one-click **`Lock & Close App`** button.
  - Enforces strict cooldowns (`3–4` pieces after skipping), disables modal `✕` dismissal during an active nudge, and requires explicit two-tap skip confirmation alongside escalating accountability warnings on repeat skips.

- **Stealth Showcase Autopilot Mode**:
  - Cycle continuously through **3 Speed Levels** (`1 → 2 → 3 → 1`) with **`` ` ``** (Backtick / Tilde) — **Level 1** (~1.5 PPS natural human pace) → **Level 2** (~2.9 PPS pro speed) → **Level 3** (~9.5 PPS fast overdrive) — shown by a small header speed indicator pill (`1`/`2`/`3` bars), and press **`1`** or **`Escape`** once to stop auto-play cleanly.
  - Powered by a 2-ply + 3rd-piece expectimax survival solver with full BFS reachability (including wall-kicks and overhang tucks), dynamic downstacking, and near-zero death risk.
  - Absorbs manual gameplay keys while active so tapping along does not interfere, and immediately restores your exact pre-showcase human score, high score, board, piece bag, and timer when toggled off — with zero pollution to saved scores or analytics.

- **Tuned Controls, Survival Rules & Anti-Drought 7-Bag**:
  - **60 FPS Synchronized Input**: Filters macOS key repeats, pairs an `83ms` (`5`-frame) initial hold threshold with matched `3.25`-frame (`~54ms`) glide speed for both lateral holds and soft drops, and clears completed lines instantaneously with zero spawn gap delays.
  - **15 Playable Rows & Ceiling Amnesty**: Game over occurs only when settled blocks remain strictly above the red ceiling line (`rows 0..<3`), with expanded ground lock delay (`+10` frames) and move resets (`10` vs `6`) when playing near the top.
  - **Smart 7-Bag Generator**: Prevents I-piece droughts beyond `7–8` pieces, blocks triple consecutive `S`/`Z` floods, and boosts stabilizing piece draws while in the danger zone.
  - **Compact HUD**: Clean `32pt` top-left Next Piece indicator with geometrically centered previews, live active-only stopwatch (`MM:SS`), and a minimal capsule footer.

- **Scoring (+20% Boosted), Persistence & Analytics**:
  - **Scoring**: `+12` per placement, `+1.2`/row soft drop, `+2.4`/row hard drop, and compounding line clears (`90` single, `225` double, `428` triple, `731` Tetris).
  - **Background Persistence**: Saves active game state (`gamestate.json`) and score/analytics history (`scores.json`) asynchronously to `~/Library/Application Support/Stacker/`, reopening cleanly paused right where you left off.
  - **Leaderboard, Analytics, Customizations & Career Ranks**: Top 50 scores leaderboard (with live `LIVE` rank preview when beating your best) alongside an uncapped **All-Time Cumulative Score** (`allRuns` + full career history across every finished and mid-run restarted game ever played, never limited to top 50) powering a **20-tier Rank & Theme System** (`Novice Stacker` → `Apex Supernova` up to `1B` points), plus a dedicated **Themes** tab with interactive **Full Preview** (previewing live gameplay, Study Lock screens, menus, pause, and game-over states before unlocking) featuring sleek static themes early on and custom GPU-accelerated Metal shader themes (`Metaball Lava`, `Outrun Horizon`, `Voronoi Glass`, `Digital Matrix`, `Space Odyssey`, `Midnight City`, `Cyberpunk 2099`, `Gargantua`, `Strange Attractor`, `Nimitz Auroras`, `Hyper Tunnel`, `Apex Supernova`) with subtle, non-distracting `15fps` gameplay ambience while keeping classic gameplay and pure flat neon blocks untouched, strictly active-gameplay time tracking, **Player Archetype** badges, **Tetris Rate** meter, **Danger Zone Survival Time**, and **Piece Radar** breakdown.

---

## 🎮 Controls

| Action | Primary Key | Secondary / Alternate |
| :--- | :--- | :--- |
| **Move Left / Right** | `Left Arrow` / `Right Arrow` | `A` / `D` (Hold to glide smoothly) |
| **Soft Drop** | `Down Arrow` | `S` (Matches lateral hold glide speed) |
| **Hard Drop** | `Spacebar` | — |
| **Rotate Clockwise** | `Up Arrow` | `W` or `E` |
| **Rotate Counter-Clockwise** | `Q` | — |
| **Pause / Resume** | `P` | Click `❚❚` / `▶`, canvas click, or press any movement key / `Spacebar` |
| **Restart (After Game Over)** | `Spacebar` | `R` or click Game Over screen (`⌘R` intentionally disabled mid-run) |
| **Toggle Break Guard** | `N` | Footer `🔔` / `Break ON` pill or right-click menu bar icon |
| **Toggle Showcase Mode** | `` ` `` (Backtick) | `~` (Cycles Speed `1→2→3→1`; press `1` or `Esc` to stop) |
| **Opacity Down / Up** | `[` / `]` | `-` / `=` (`5%` steps) or click footer `%` pill |
| **Hide Popup Window** | `Escape` (Global) / `⌘W` | Header `✕` button, click outside window, or menu bar icon |
| **Quit App** | `⌘Q` | Right-click Menu Bar icon → Quit |

---

## 📦 Download & Install (macOS 13+, Apple Silicon & Intel)

### Option 1: One-Line Installer (Recommended — Auto-Updates Enabled)
```bash
curl -fsSL https://github.com/OmTasg/Mac-Tetris/releases/latest/download/install.sh | bash
```

### Option 2: Graphical `.dmg` Installer
1. Download **`Stacker-v1.1.0-Installer.dmg`** (or the latest release) from the [Releases](https://github.com/OmTasg/Mac-Tetris/releases/latest) page.
2. Open the `.dmg` and drag **Stacker.app** into **Applications**.
3. On first launch, if macOS asks because the app is ad-hoc signed, right-click **Stacker.app** → **Open** (or run `xattr -cr /Applications/Stacker.app`).

Stacker automatically checks GitHub Releases for newer versions and lets you install & relaunch with one click from the menu bar (`Check for Updates…`).

---

## 🚀 Build From Source

Build and launch from terminal:
```bash
./run.sh
```
Or open the bundled app directly:
```bash
open Stacker.app
```
