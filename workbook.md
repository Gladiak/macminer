# MacMiner — Project workbook

> Project journal: decisions, notes, open questions. New decisions are appended at the bottom of the **Decision log** (§10).

**Status:** 🟢 v1.0.0, first playable version, fully in English. Overview in `README.md`, conventions in `AGENTS.md`.
**Name:** _macMiner_ (working title)

---

## 1. Vision

An idle game for macOS that lives **only in the menu bar**. A pickaxe-shaped icon shows the **pixels mined per second**; clicking it opens a popover with the **HD-2D style mine** and the **upgrade** shop, paid for in **gems** found at random while digging. The game keeps going with the popover closed and with the app quit (offline progress).

**Inspiration:** _Pixel Miner_ (Pebble, WearGa, 2015). The store page only gives the pitch: _"Become the greatest miner in the Pixelverse. How deep can you go?"_. It doesn't list the mechanics, so the ones described here are our own interpretation. From the reference we take the core idea: **depth as progression**.

Principles:

- **Zero weight:** with the popover closed the app must not use CPU (no rendering, title updated once per second).
- **At a glance:** the menu bar tells you right away how much you're producing.
- **30-second sessions:** open, buy an upgrade, close.

## 2. Core loop

1. A **dwarf crew** digs on its own, **one layer at a time** (a layer is 3 blocks wide, under the Dig Boss's feet).
2. Every layer has **HP** that grows with depth and yields **pixels**, which grow too. With every hit the blocks **crack**; when the HP runs out they **shatter** into shards.
3. Every broken block may contain a **gem**. Gems are **visible in advance**, embedded in the blocks below the miner: they build anticipation.
4. Gems → **upgrades** → faster digging → greater depth → **new layers (biomes)** and new upgrades.
5. A click on the scene lands an extra **manual hit**, for those who want to play actively.

## 3. Currencies

Two currencies (user decision of 2026-12-22, revising the initial "pixels can't be spent" choice):

| Currency       | How you get it                                     | What it pays for                                                |
| -------------- | -------------------------------------------------- | --------------------------------------------------------------- |
| **Pixels** (px) | Every broken layer (layer HP × Minecart)          | Digging upgrades: Pickaxe, Dwarf Crew, Minecart, Drill          |
| **Gems** 💎    | Random finds in blocks, Contracts                  | Special upgrades: Lantern, Dynamite, Geologist, Elevator        |

A gem find is always worth a whole number: `type value × (1 + 1% per meter) × Geologist`, rounded.

Gem types (draft): the value is how many gems a find is worth.

| Gem      | Value | Rarity | From  |
| -------- | ----- | ------ | ----- |
| Quartz   | 1     | 50%    | 0 m   |
| Ruby     | 2     | 25%    | 0 m   |
| Sapphire | 3     | 13%    | 50 m  |
| Emerald  | 5     | 8%     | 200 m |
| Amethyst | 8     | 3%     | 200 m |
| Diamond  | 25    | 1%     | 500 m |

## 4. Features to build

### MVP (v0.1)

- [ ] Menu-bar-only app (`LSUIElement`, no Dock icon)
- [ ] Status item: pixel-art pickaxe (template image, adapts to light/dark theme) + px/s, updated once per second
- [ ] Configurable display: icon only / icon + px/s / icon + px/s + gems
- [ ] Icon animation when a gem is found (flash of about 1 s)
- [ ] Left click: game popover. Right click: menu (Open, Pause, Launch at login, Settings…, Quit)
- [ ] Popover: HUD (pixels, px/s, gems, depth), HD-2D scene, Upgrades / Stats / Settings tabs
- [ ] Scene: animated dwarf crew, stepped layers, gems visible in blocks, particles, floating text, layer HP bar
- [ ] Multi-stage block breaking: shake on hit, cracks that widen with damage, glowing cracks and dust when the block is about to give way, shattering into 9 shards
- [ ] Dwarves with their own name, role, colors and one-liners (speech bubbles when they find a gem), listed in Stats
- [ ] Idle simulation: swings/s, damage, layer HP, pixel yield, gem odds
- [ ] Shop: 8 upgrades with **exponential cost**, buy ×1 / ×10 / MAX, unlocked by depth
- [ ] Autosave and **offline progress** (base cap 8 h) with a "Welcome back" screen
- [ ] **Export / Import save** (`.json` file): format, version and checksum checks; "current / from file" comparison and confirmation before replacing; automatic backup of the current game
- [ ] Stats: total pixels, blocks, gems by type, max depth, play time
- [ ] Settings: graphics quality (High / Balanced / Saver), menu bar content, launch at login, notifications, reset

### v0.2

- [ ] 5 complete biomes with their own palette, lights and gems
- [ ] Events: _Gem vein_ (odds ×3 for a limited time), clickable _Chest_, _Dynamite_
- [ ] System notifications for rare gems (opt-in)
- [ ] Achievements
- [ ] Optional sounds (hit, gem, purchase)

### v0.3+

- [ ] **Prestige, "Rebirth from the Core":** at 1000 m the run resets in exchange for _Core Shards_, which give a permanent multiplier
- [ ] Pickaxe and miner skins
- [ ] Widget (WidgetKit) for Notification Center / the desktop
- [ ] Save sync via iCloud

## 5. Upgrades and endless balance

Model reworked on 2026-12-22 because the game was painfully slow: the simulation gave **3 purchases in the first hour** and one gem every ~3 minutes. On top of that every level was worth +5%, which was imperceptible. Numbers in `Sources/MacMinerCore/Balance.swift` and `Upgrades.swift`; the `pacing` test checks the pacing on every change.

**Rules**
- **Stepped effects:** `effect = (1 + step × level) × 2^milestones`. Milestones fall every 25 levels (25, 50, 75…): there the effect doubles and the pickaxe changes material (Wood → Stone → Iron → Gold → Diamond → Obsidian).
- **Per-upgrade costs**, with no global inflation: `cost = base × g^min(lv, 20) × g_late^max(0, lv − 20)`. Growth is steep in the first 20 levels (~×1.75), so purchases come right away and then thin out, and gentler afterwards (~×1.25), so there is no wall in the long run.
- `HP(d) = 10 × 1.045^d`; the wooden pickaxe deals 5 damage (2 hits per layer).
- Pixels per layer = HP × Minecart, so px/s = DPS × Minecart and income doesn't depend on depth.
- `P(gem per block) = 2% + 18% × (1 − 0.9^Lantern)`, ×3 during a gem vein.
- Dynamite: every 30 s an explosion worth `6 s × (1 + lv − 1) × 2^milestones` of digging.

| Upgrade         | Currency | Effect (step per level)                 | Base   | g / g late  | Unlock  |
| --------------- | -------- | --------------------------------------- | ------ | ----------- | ------- |
| Pickaxe         | px       | damage per hit, +0.75 (×5 damage)       | 50     | 1.75 / 1.25 | —       |
| Dwarf Crew      | px       | swings/s, +0.3; dwarves at Lv 1, 4, 10  | 140    | 1.77 / 1.26 | —       |
| Minecart        | px       | pixels per layer, +0.5                  | 350    | 1.79 / 1.27 | —       |
| Lantern         | 💎       | gem odds (capped at 20%)                | 3      | 1.6 / 1.35  | —       |
| Drill           | px       | damage, +0.1                            | 15,000 | 1.81 / 1.28 | 100 m   |
| Dynamite        | 💎       | seconds of digging per explosion        | 8      | 1.6 / 1.35  | 200 m   |
| Geologist       | 💎       | gem value, +0.25; rarer gems            | 15     | 1.7 / 1.4   | 350 m   |
| Elevator        | 💎       | offline cap: 8 h + 2 h per level        | 20     | 2 / 2       | 500 m   |

**Clear effects.** Every Shop row shows before → after and the % gain in pixels/s or gems/s. Below it there is a detail bar with the concrete consequence: "Hits per layer: 3 → 2", "Ilsa joins!", "One gem every ~40 blocks → ~30". It also shows the next milestone. The **Best buy!** tip marks the best income increase per cost, separately for pixels and for gems.

**Guild Contracts.** There are always 3 active, each of a different type: break N layers, reach X m, find N gems, buy N levels, land N hits with the mouse. Targets are computed from the current speed, for about 2–4 minutes of play (depth accounts for layers getting harder). The reward is `2 + contracts/3` gems and `30 + 6 × contracts` seconds of pixel production (it grows up to 40 contracts). They have a tab of their own, with a dot when one is ready to claim.

**Simulated pacing** (a player who always buys "Best buy!" and claims contracts, without ever clicking):

| Time   | Depth      | Purchases | Wait between purchases |
| ------ | ---------- | --------- | ---------------------- |
| 11 s   | —          | first     | —                      |
| 5 min  | 120 m      | 43        | ~16 s                  |
| 1 h    | 229 m      | 89        | ~2.5 min               |
| 4 h    | 335 m      | 165       | ~6.5 min               |
| 1 d    | 474 m      | 294       | ~30 min                |
| 7 d    | 615 m      | 422       | ~2 h                   |

Before the rework, after 1 h you were at 87 m with 3 purchases. In the long run the pacing slows down a lot: prestige (phase 2) will be the way to start over.

**v3** saves: levels, gems and records are kept. Spendable pixels start from zero. If with the new HP the current layer would be too hard, the game climbs back up to a layer that breaks in ~10 s. New fields are only written if they differ from their initial value, so the checksum of v1/v2 files stays valid.

## 6. Biomes

| Biome                | Depth      | Mood (HD-2D lighting)                    |
| -------------------- | ---------- | ---------------------------------------- |
| Topsoil              | 0–50 m     | Roots, clay, warm torches                |
| Bedrock              | 50–200 m   | Wooden beams, hanging lanterns           |
| Crystal Caverns      | 200–500 m  | Glowing purple crystals, bokeh           |
| Magma Seams          | 500–1000 m | Lava cracks, orange glow, haze           |
| Ancient Core         | 1000 m+    | Golden ruins, access to prestige         |

## 6b. The dwarf crew

The miners are **fantasy-style dwarves**: horned helmet with a lamp, bushy beard, stocky build. Each one has their own name, role, colors (beard, tunic, helmet) and one-liners. Original names, not taken from existing works.

| Dwarf              | Role                               | Arrives with  | Look                                      |
| ------------------ | ---------------------------------- | ------------- | ----------------------------------------- |
| Brunilda Ironbeard | Dig Boss (main character)          | start         | Red beard, green tunic                    |
| Durgo Darkhammer   | Rockbreaker                        | Crew Lv 1     | Black beard, blue tunic, dark helmet      |
| Ilsa Goldeye       | Gem Seeker                         | Crew Lv 4     | Blond beard, purple tunic                 |
| Bofrik Whitestone  | Veteran                            | Crew Lv 10    | White beard, red tunic, brass helmet      |

Ideas for later: passive abilities per dwarf (for example Ilsa +gems), skins, new dwarves at higher levels.

## 7. HD-2D art direction

Crisp pixel art (12–16 px tiles, 10×12 sprites) inside a scene with "diorama" depth and light. Render layers, from the back:

1. **Background** in parallax (0.55×), blurred and darkened
2. **Blocks and characters** in crisp pixel art, _nearest_ filter; procedural cracks and pixel-art shards
3. **Dynamic lighting:** ambient darkness, carved out by lights (helmet lamp, torches, gems)
4. Additive **bloom and glows**
5. **Floating dust** that sparkles near the lights
6. **Foreground** in parallax (1.35×), heavily blurred, for depth of field
7. **Tilt-shift:** blurred top and bottom bands (miniature effect)
8. **Vignette and color grading** (cool shadows, warm highlights)

"Dwarven" UI: soft black and gunmetal gray backgrounds, iron borders, hammered brass buttons, copper levels, ember orange accents. No purple (user request). Pixel font in the scene, SF Pro in the popover.
App icon: a dwarf with a raised pickaxe in front of a floating gem, in 48×48 pixel art composited at 1024 px with lights, blurred background, rays and bokeh (`App/AppIcon.swift`).
Quality: **High** (all layers), **Balanced** (no tilt-shift or floating dust), **Saver** (flat pixels, 15 fps).

## 8. Technical architecture

- ✅ **Native macOS app in Swift** (user decision, 2026-12-22). No web views or artifacts.
- **Language and UI:** Swift 6 + SwiftUI for the popover content. AppKit (`NSStatusItem` + `NSPopover`) for the menu bar, because it gives more control than `MenuBarExtra`: right click, title with fixed-width digits, animated icon.
- **Scene rendering:** **SpriteKit** in an `SKView` inside the popover. The three planes (background, scene, foreground) are 184×122 pixel art drawn in software and loaded into `SKMutableTexture` with a _nearest_ filter. Lights are two half-resolution maps with a linear filter: darkness in `.multiply`, glows in `.add`. Blurs with `CIGaussianBlur`, tilt-shift with a custom `CIFilter` (`CIMaskedVariableBlur`).
  - _Rejected:_ SceneKit, which Apple deprecated (WWDC25).
  - _Alternative:_ RealityKit with sprites on 3D planes ("true" HD-2D). More faithful, but heavier and more complex for a menu bar app. To be reconsidered if SpriteKit isn't enough.
- **Engine separate from rendering:** `GameEngine` in pure, testable Swift, with a 10 Hz logic tick; all formulas live in `Balance.swift`.
- **Persistence:** `Codable` JSON in `~/Library/Application Support/MacMiner/save.json`, with schema version and FNV-1a checksum. Saved every 30 s, when the popover closes, on quit and before sleep.
- **Export / import:** `NSSavePanel` / `NSOpenPanel` on a `.json` file with `app`, `version`, `savedAt`, `state`, `checksum`. Import rejects invalid, altered or newer-version files; it shows the comparison and asks for confirmation; it saves a backup of the current game to `Application Support/MacMiner/backups/`. Saves from old versions go through the schema migrations.
- **Offline:** on return, and after the Mac wakes from sleep, the elapsed time is computed and simulated analytically (not tick by tick), within the Elevator cap. The "Welcome back" summary appears if you were away for more than 60 s.
- **Notifications:** only for rare gems (Emerald or better), optional, silent, at most one every 10 minutes.
- **Launch at login:** `SMAppService.mainApp`.
- **Big numbers:** `Big` type (mantissa × 10^exponent), formatted as K / M / B / T / aa…zz, then in scientific notation. Per-second values (`NumberFormat.rate`) always show at least three significant digits (e.g. gems/s "0.0123"), so every purchase is noticeable.
- **Power saving:** `SKView.isPaused = true` with the popover closed; menu bar title updated at 1 Hz.
- **Target:** macOS 15 or later.
- **Project:** SwiftPM package, with no Xcode project.
  - `Sources/MacMinerCore`: engine, balance, numbers, saves; testable.
  - `Sources/MacMiner`: `App/`, `UI/`, `Scene/`, `Pixel/`.
  - `Tests/MacMinerCoreTests`: Swift Testing.
- **Build:** `scripts/build-app.sh` creates `build/MacMiner.app` with `Info.plist` (LSUIElement), an icon generated by the app (`--render-icon` + `iconutil`) and ad-hoc signing. With `SIGN_IDENTITY="Developer ID Application: …"` it signs with hardened runtime. To distribute it afterwards: `ditto -c -k --keepParent build/MacMiner.app MacMiner.zip`, `xcrun notarytool submit MacMiner.zip --keychain-profile <profile> --wait`, `xcrun stapler staple build/MacMiner.app`.
- **Configuration:** version, bundle id, minimum macOS, copyright and signing identity live in `config/app.env`, read by `scripts/build-app.sh` (environment variables of the same name take precedence). Balance stays in Swift (`Balance.swift`, `Upgrades.swift`), because it is typed and verified by the `pacing` test. User preferences live in `UserDefaults`.
- **Toolchain:** if `xcode-select` points to the Command Line Tools, export `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (the script does this on its own). Tests: `swift test`.
- **Dev tools:** `MacMiner --snapshot out.png [--popover [--with-scene] [--tab shop|contracts|stats|options]] [--depth N] …` renders the scene or the popover to a PNG (full list of flags in `AGENTS.md`); `--open` opens the popover at launch.

## 9. Open questions

1. **Spendable pixels?** no, only score, milestones and prestige; upgrades are paid only in gems. Alternative: small purchases in pixels (for example cosmetics).
2. **Minimum macOS version:** 15
3. **Graphic assets:** pixel art generated in code, as in the preview.
4. **Final name** MacMiner.
5. **Distribution:** personal use only or a downloadable notarized app
6. **Sounds:** no, for now it must be silent.
7. **Actual gem drop rate** it's an endless idle game, start slowly to then ensure infinite progression
8. **Rendering in Swift:** SpriteKit

## 10. Decision log

| Date       | Decision                                                                            | Status             |
| ---------- | ----------------------------------------------------------------------------------- | ------------------ |
| 2026-12-22 | Initialized the git repo and this workbook                                          | ✅                 |
| 2026-12-22 | Menu-bar-only game: pickaxe icon + px/s, popover on click                           | ✅ user request    |
| 2026-12-22 | Upgrades paid in gems (random drops), exponential costs                             | ✅ user request    |
| 2026-12-22 | HD-2D art style                                                                     | ✅ user request    |
| 2026-12-22 | UI preview as an interactive HTML page in `docs/mockups/`                           | ✅                 |
| 2026-12-22 | Native macOS app in Swift; previews as local files in the repo, not as artifacts    | ✅ user request    |
| 2026-12-22 | Stack details: SwiftUI + AppKit + SpriteKit                                         | ✅ user answer     |
| 2026-12-22 | Pixels as score, not spendable                                                      | ✅ user answer     |
| 2026-12-22 | Miners = a crew of fantasy dwarves with names and personalities                     | ✅ user request    |
| 2026-12-22 | Save import, in addition to export                                                  | ✅ user request    |
| 2026-12-22 | Multi-stage block breaking (cracks, then shattering)                                | ✅ user request    |
| 2026-12-22 | macOS 15 minimum; name MacMiner; pixel art generated in code; silent app            | ✅ user answer     |
| 2026-12-22 | Distribution: personal use (ad-hoc signing) or Developer ID + notarization          | ✅ user answer     |
| 2026-12-22 | Endless balance with global inflation ρ = 1.05 and `Big` numbers                    | ✅                 |
| 2026-12-22 | SwiftPM package + build script instead of an Xcode project                          | ✅                 |
| 2026-12-22 | Import and reset confirmations with native `NSAlert`s instead of a popover modal    | ✅                 |
| 2026-12-22 | "Epic" HD-2D app icon: dwarf, raised pickaxe, floating gem                          | ✅ user request    |
| 2026-12-22 | UI in soft black / gunmetal with dwarven metals (brass, bronze, copper)             | ✅ user request    |
| 2026-12-22 | Every purchase visible: damage/HP ×100 (whole px/s from 100), per-second values with 3 digits | ✅ user request |
| 2026-12-22 | Removed all HTML mockups (`docs/mockups/`)                                          | ✅ user request    |
| 2026-12-22 | Two-currency economy: pixels for digging, gems for specials                         | ✅ user request    |
| 2026-12-22 | Stepped effects doubling every 25 levels; per-upgrade costs                         | ✅ user request    |
| 2026-12-22 | Shop with before → after, concrete consequence, milestone and "Best buy!" tip       | ✅ user request    |
| 2026-12-22 | Guild Contracts (3 short goals) in a tab of their own                               | ✅ user request    |
| 2026-12-22 | Popover without scrolling: fixed panel, one row per upgrade, details at the bottom  | ✅ user request    |
| 2026-12-22 | Fix: v1/v2 saves were flagged as "tampered" after new fields were added             | ✅                 |
| 2026-12-22 | Version 1.0.0: first playable version                                               | ✅ user request    |
| 2026-12-22 | `README.md` with screenshots generated by `--snapshot`, `AGENTS.md` with the conventions | ✅ user request |
| 2026-12-22 | `config/app.env` for packaging data; balance stays in Swift                         | ✅                 |
| 2026-12-22 | Whole project translated to English: app UI, code comments, tests, docs             | ✅ user request    |

## 11. Notes

- A menu bar app is always running: every timer must be justified. No rendering with the popover closed.
- Gems visible in advance in the blocks below the miner are the main source of "just one more minute". Keep them.
- The Lantern ties balance and graphics together (more levels, more light): look for other upgrades with a visual effect (Pickaxe → material, Miners → helpers).
- In the preview the numbers are sped up to show gems, unlocks and biome changes within a few seconds. In the real app the first layer takes ~10 s: the slow start is deliberate.
- The hit animation is separate from the damage, which is continuous, and runs at most at 3 swings/s, even with very high DPS.
- Gems in blocks are deterministic (hash of the seed), so the scene shows them before the block breaks.
- Possible next steps: "Rebirth from the Core" prestige at 1000 m, milestones, notarization.
