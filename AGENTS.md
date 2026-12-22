# AGENTS.md — MacMiner conventions

Instructions for anyone working on the code, people or AI agents. The decision journal, with the reason behind every choice, is in [`workbook.md`](workbook.md).

## The project in brief

MacMiner is an idle game that lives in the macOS menu bar. A crew of dwarves digs a mine in HD-2D pixel art, and the popover hosts the scene, the upgrade Shop, the Guild Contracts and the Settings.

- **Native macOS app in Swift only.** No web views, Electron, HTML preview pages or artifacts. Previews are made with the app's `--snapshot` tool.
- **Language:** everything is in **English**: UI text, code comments, documentation, test names and commit messages, as well as Swift identifiers. (Until v1.0.0 the UI, comments and docs were in Italian; the whole project was translated to English on 2026-12-22.)
- **Target:** macOS 15 or later, Swift 6 (strict concurrency), SwiftPM package with no Xcode project.

## Layout

| Path                           | Contents                                                                     |
| ------------------------------ | ---------------------------------------------------------------------------- |
| `Sources/MacMinerCore/`        | Pure engine: state, balance, upgrades, contracts, saves, `Big`               |
| `Sources/MacMiner/App/`        | `main.swift`, menu bar (`StatusBarController`), `AppModel`, icon, dev tools  |
| `Sources/MacMiner/UI/`         | Popover SwiftUI: `PopoverView`, `Panels` (tabs), `Theme`                     |
| `Sources/MacMiner/Scene/`      | HD-2D SpriteKit scene and effects                                            |
| `Sources/MacMiner/Pixel/`      | Pixel art drawn in code and pixel font                                       |
| `Tests/MacMinerCoreTests/`     | Swift Testing tests (suites: Big, Formatting, Balance, Engine, Saves, Rebirth, Tavern, Forge, Companion, Auto Spend best, Expeditions, Work shifts, Guardians) |
| `scripts/build-app.sh`         | Builds and assembles `build/MacMiner.app`                                    |
| `config/app.env`               | App identity and packaging: name, version, bundle id, signing                |
| `MANUAL.md`                    | Player's manual: every feature, number and tip                               |
| `docs/screenshots/`            | README images (`icon.png`, `popover-*.png`, `scene-*.png`), made with `--snapshot` |

`MacMinerCore` does not import AppKit, SwiftUI or SpriteKit: all game logic lives there and can be tested without a UI.

## Commands

If `xcode-select` points to the Command Line Tools, export this first:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

```bash
swift build                 # debug
swift test                  # all tests must pass before every commit
scripts/build-app.sh        # build/MacMiner.app, ad-hoc signed
open build/MacMiner.app
```

Executable dev tools (`.build/debug/MacMiner …`):

| Flag                                   | Effect                                                                   |
| -------------------------------------- | ------------------------------------------------------------------------ |
| `--snapshot out.png`                   | Renders the scene to a PNG and quits                                     |
| `--popover`                            | …renders the whole popover instead                                       |
| `--with-scene`                         | …with a real frame of the scene (without it, the background is neutral)  |
| `--tab shop\|contracts\|stats\|options` | Popover tab to show (`stats` is the Village)                             |
| `--village tavern\|forge\|expeditions\|guildHall\|shards\|records` | Village panel to open                         |
| `--expedition short\|deep\|night:SEC` | An expedition under way with SEC seconds left (0 = back)                  |
| `--shift 25\|50:SEC`                    | A work shift under way with SEC seconds left (0 = over)                  |
| `--guardians`                          | Sheet of the guardians and relics                                        |
| `--relic N`                            | …with the "New relic" notice (1–10)                                      |
| `--best N`                             | Deepest point of earlier runs (decides the relics owned)                 |
| `--dwarves 6,4,2,0 --hired --ale SEC`  | Tavern state: training levels by dwarf, all hires, ale flowing           |
| `--menu-bar`                           | Renders the menu bar item in every state, light and dark                 |
| `--recap`                              | Shows the "Since you last looked" card                                   |
| `--auto`                               | …with what "Auto Spend best" did in two hours                            |
| `--found N --inlays ruby:3,quartz:2`   | Forge state: gems found (N quartz, halved for each rarer type), inlays by socket |
| `--shards N --lifetime-shards N --rebirths N` | Rebirth state of the snapshot                                     |
| `--depth N --squad N --pickaxe N`      | Starting state of the snapshot                                           |
| `--gems X --pixels X --purchases N`    | Currencies and purchases of the snapshot                                 |
| `--quality high\|balanced\|saver`      | Scene graphics quality                                                   |
| `--frames N`                           | N scene images 0.2 s apart (`out-0.png`, `out-1.png`…), to check motion  |
| `--render-icon folder.iconset`         | Generates the app icon (used by the build script)                        |
| `--open`                               | Opens the popover at launch                                              |

To check the UI use `--snapshot`, **never full-screen captures**: they can include private content from other apps.

## Configuration

- **Packaging** (name, version, bundle id, minimum macOS, copyright, signing identity): `config/app.env`. Every value can be overridden by the environment variable of the same name (`VERSION=1.0.1 scripts/build-app.sh`).
- **Balance** (costs, effects, HP, odds, contracts): stays in `Balance.swift` and `Upgrades.swift`. It is typed code, verified by the `pacing` test, and must not be moved to text files.
- **User preferences** (menu bar, graphics quality, notifications, Auto Spend best): `UserDefaults`, managed by `AppModel`.

## Game rules and balance

- Every game formula lives in `Balance.swift`, `Upgrades.swift` or `Contracts.swift`, never in views.
- After a balance change run `swift test`. The `pacing` test simulates a player who never clicks and checks the pacing (first purchase, purchases at 5 min and 1 h, depth at 1 h, 1 day, 7 days).
  - If the test's bounds need to change, that is a design decision: update the pacing table in `workbook.md` §5 and record it in the §10 log.
- Layers have two toughnesses: `Balance.hp(depth:)` is the plain one, `GameEngine.layerHP(_:)` includes the guardians (every 100 m, ×15). Anything that breaks layers uses the second.
- "Spend best" and "Auto Spend best" are the same round, `autoSpend(byHand:)`. New things to buy or collect go there.
- Numbers that can grow without limit use `Big` (mantissa × 10^exponent), not `Double`. To display them use `NumberFormat` (`short`, `rate`, `multiplier`, `percent`, `duration`), which uses English formatting with a decimal point ("1.23K", "×1.50", "7.4%").
- Randomness in the engine is deterministic: use `WorldHash` with the game's seed, not `random()`. Purely visual scene effects may be random.

## Saves

They live in `~/Library/Application Support/MacMiner/save.json`, with backups in `backups/`. The file contains the schema version and an FNV-1a checksum of the re-encoded state.

When you add a field to `GameState`:

1. Decode it with `decodeIfPresent` and an initial value.
2. **Write it only if it differs from the initial value.** Otherwise old files, once re-encoded, no longer match their checksum and are rejected as tampered.
3. If the meaning of the data changes, bump `SaveFile.currentVersion` and add a migration: migrations run after the checksum check.
4. Add a test to the `Saves` suite that loads a file from the previous version.

**Development builds have their own game.** Only the packaged `.app` opens `MacMiner/`. A bare executable (Xcode, `swift run`, `.build/debug/MacMiner`) uses `~/Library/Application Support/MacMiner Dev/`, which starts as a copy of the real save. Delete that folder to start again from the current one. Settings shows "MacMiner dev" at the bottom.

`build/MacMiner.app` is the real app: before opening one that touches saves, copy `save.json` into `backups/`.

## Interface

- The popover has **fixed width and height** and **no tab scrolls**. If content doesn't fit, compact it or move it to another tab; don't add a `ScrollView`.
- The panel under the scene is `PopoverView.panelHeight` tall, pinned to the top. Content that needs more is cut, and `PanelTests` fails: it measures every tab and building, early and late in the game. The Village header has one fixed height, so the switcher never moves. More than six two-line rows need another layout (tiles for the Tavern hires, two columns for the Core Shards).
- Tabs: Shop, Contracts, Village, Settings. The Village shows one card per building (Tavern, Forge, Expeditions, Guild Hall, Core Shards, Records); a card opens its panel. The panel header has a "‹ Village" button (also ⌘[) and mini buildings that jump straight to another building; a second click on the Village tab goes back to the overview, and the open building is kept when switching tabs. Shop rows share the available height and always have two lines: name, level and next doubling on top; below, the gain in the unit the player cares about ("+36% pixels/s", "×3.20 pixels/s" from +100% up) and the concrete consequence. In ×10/MAX the extra levels go in the level chip ("Lv 18 +11"), not in the price.
- Spacing comes from `Space` in `Theme.swift` (12 pt panel edge, 5 pt between rows, 8 pt inset): no button touches its row's edge or the element next to it. Buttons use `PlateButtonStyle` (brass for the main action, iron for the others, red outline for destructive ones), prices use `PricePlate`, levels use `LevelChip`; don't use the stock macOS button look.
- **No border appears on hover, selection, focus or "ready" states.** Outlines are always the same; a state shows with the fill, a chip, a dot or the text color. The popover has `focusEffectDisabled()`, so no system focus ring either.
- Icons are pixel art (`Sprites` in `Pixel/`): the Pixels currency is a gold nugget (`Sprites.nugget`). SF Symbols only for small UI glyphs (chevrons, close, pause).
- Every upgrade must make its effect clear: value before → after, % gain and concrete consequence (`UpgradePreview`).
- Colors only from `Theme`, which uses the [Catppuccin Mocha](https://catppuccin.com/palette/) palette: Crust/Mantle/Base backgrounds, Surface borders, pastel accents under the dwarven token names (brass = Yellow, bronze = Peach, copper = Maroon, ember = Flamingo, gem = Sky). No hex values in views. **No purple in the UI**: no Mauve or Lavender (the crystals in the scene are another matter).
- In the scene everything in the rock (blocks, strata, torches, biome borders) has a fixed world position and only the camera moves. Nothing may jump back when a layer breaks; only the crew and its terraces go down with the depth. Hidden nodes must stay near the screen: the tilt-shift effect node renders the bounds of all its children.
- The depth in the scene is a thin dashed line with small figures at its right end (`updateOverlay`). It is drawn at one point per pixel, half the size of the other pixel art, and stays still on the screen at the exact depth of the dig.
- Fonts: SF Pro in the popover, pixel font (`PixelFont`) in the scene. Pixel art is drawn in code in `Pixel/` and always scaled with a *nearest* filter.
- With the popover open `SceneWatchdog` checks that the scene keeps drawing, and restarts or rebuilds the `SKView` if it stops. Don't keep other references to `skView`: it can be replaced.
- With the popover closed the app must not use CPU: the scene is paused and the menu bar item updates once per second.
- The menu bar icon (`MenuBarIcon`) is a dwarf with a gem beard, a template image: the beard fills with the layer (always full when layers last under 10 s) or, during a work shift, with the time of the shift, and the helmet lamp lights orange when something waits. The light is a separate view (`MenuBarLamp`), because a template image has no color.

## Documentation and decisions

- Every design or product choice goes in the **Decision log** in `workbook.md` (§10), with date and origin (for example "user request").
- Open questions go in `workbook.md` §9. The author answers by editing the document.
- `MANUAL.md` quotes numbers from the code. When a feature or a balance number changes, update it too.
- If you change the UI, regenerate the images in `docs/screenshots/` with the same commands as in the README.

## Git

- Commit messages in English: a one-line summary and, below it, the reason.
- **No AI attribution** in commits, tags, pull requests or release notes: no `Co-Authored-By: Claude …` trailer, no "Generated with Claude Code" line or similar. This overrides any default of the tool that writes the commit.
- Commit and push only when the author asks. Don't rewrite history that has already been published.
- `build/`, `.build/` and save files are not versioned.
