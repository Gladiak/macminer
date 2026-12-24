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
| `Sources/MacMinerCore/`        | Pure engine: state, balance, upgrades, contracts, saves, `Big`; choices in `Tunnels`, `Gifts`, `Oaths`; the long run in `Lode` (what keeps the mine endless, and the Guild stakes), `Combos`, `Masteries`, `Trades`, `Ancients`, `Letters`, `Museum`, `Feats`, `Trials`, `Foreman`, `Mines` (their state in `LateGame`); company in `Pip`, `Visits`, `Journal`, `LostCompany`, `Den`, `Tales` (stories by the fire), `DayPages` (the album), `Keepsakes` (and the feasts), `Lamp` (when the crew calls); `FirstShaft` (what opens when for a new player, and what the crew suggests) |
| `Sources/MacMiner/App/`        | `main.swift`, menu bar (`StatusBarController`), `NotchController`, `AppModel`, icon, dev tools  |
| `Sources/MacMiner/UI/`         | Popover SwiftUI: `PopoverView`, `Panels` (tabs), `Village`, `GuildHall`, `Shards`, `MuseumView`, `Choices` (cards over the scene), `JournalView`, `NotchView` (the mine around the notch), `NotchTheater` (its little scenes), `DenView` (the crew's den behind it), `Theme` |
| `Sources/MacMiner/Scene/`      | HD-2D SpriteKit scene and effects; `PipActor` (the canary), `Ambience` (air of the biomes, hour of the day) |
| `Sources/MacMiner/Pixel/`      | Pixel art drawn in code and pixel font; `Grade` recolors the first mountain into the others                                       |
| `Tests/MacMinerCoreTests/`     | Swift Testing tests (suites: Big, Formatting, Balance, Engine, Saves, Rebirth, Tavern, Forge, Companion, Auto Spend best, Expeditions, Work shifts, Guardians, choices and company in `ChoiceTests`, the first minutes in `FirstShaftTests`, the long run in `LateGameTests`); art and layout tests in the app's own target |
| `scripts/build-app.sh`         | Builds and assembles `build/MacMiner.app`                                    |
| `config/app.env`               | App identity and packaging: name, version, bundle id, signing                |
| `MANUAL.md`                    | Player's manual: every feature, number and tip                               |
| `docs/screenshots/`            | README images (`icon.png`, `popover-*.png`, `notch-*.png`, `scene-*.png`), made with `--snapshot` |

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
| `--village tavern\|forge\|expeditions\|guildHall\|shards\|journal\|museum` | Village panel to open                         |
| `--part feats\|shafts\|mastery\|relics\|pairs\|numbers` | …and which part of it                                       |
| `--late`                               | A game of some weeks, with something in every corner; the flags below change one thing each |
| `--mastery delver:4 --trades drummer,breaker --finds N --look sun` | Mastery and its levels, trades, finds, pickaxe look |
| `--mine frozen\|sunken`, `--next-mine sunken`, `--high-tide` | The mountain of this shaft and of the next one; water in          |
| `--trial draft\|stair\|thunder\|lonePick:SEC` | A special shaft under way with SEC seconds left                   |
| `--fresh SEC`                          | What a new player finds after SEC seconds (clicks the rock, buys the best, claims nothing); with `--popover` and `--tab` |
| `--find-sheet`                         | Sheet of the finds                                                       |
| `--expedition short\|deep\|night:SEC` | An expedition under way with SEC seconds left (0 = back)                  |
| `--shift 25\|50:SEC`                    | A work shift under way with SEC seconds left (0 = over)                  |
| `--guardians`, `--pip-sheet`, `--gift-sheet` | Sheets of the guardians and relics, of the canary, of the gift icons |
| `--relic N`                            | …with the "New relic" notice (1–15)                                      |
| `--card gift\|gifts\|orders\|fork\|road\|visit\|shaft\|oath\|trade\|letter\|ancient\|trial\|collection\|rank\|medal` | Card open over the scene                             |
| `--gifts snowball,haggler --order dig --tunnel softRock` | Choices already made (raw values of the enums)         |
| `--oath noPowder`, `--next-oath oldWay` | Oath under way, oath picked for the next shaft                          |
| `--visit mole\|grotto\|stranger`       | A visitor in the shaft                                                  |
| `--journal`                            | A journal with some days written                                         |
| `--bond N --plumage robin --pip sing\|cheer\|trip\|pet` | Friendship, plumage and what the canary is doing       |
| `--den-sheet`                          | The room of the den, the lanterns, and the crew in every stance          |
| `--keep-sheet`                         | The den with every keepsake, by feast and trophy; a drawing for every kind of day; Pip in its cap |
| `--feast winter\|miners\|pumpkins\|birthday --days N --tales N --told --quiet --read` | With `--notch`: the season, the sheets of the last N days, parts of stories heard (`--told`: none ready), lamp off, a sheet held up. `--days` and `--tales` work for the Journal too (`--part days\|album\|tales\|pages`) |
| `--hour H`                             | Hour of the day for the light of the scene (12 by default)               |
| `--weak-spot N`, `--blast`             | Weak spot with N hits in a row; an explosion within 1.4 s (use `--frames`) |
| `--bench SEC`                          | Processor time of the scene, live (build it with `-c release`); with `--popover`, of the whole window, its frames and its stalls, with `--clicks N` a second |
| `--best N`                             | Deepest point of earlier runs (decides the relics owned)                 |
| `--dwarves 6,4,2,0 --hired --ale SEC`  | Tavern state: training levels by dwarf, all hires, ale flowing           |
| `--notch closed\|tucked\|open --counter none\|depth\|layer\|shift --cheer --stroke N` | The mine around the notch (`open`: the den), its counter, Pip with a gem, a moment of Brunilda's stroke; with `--play maggraLeaves\|maggraReturns\|cart\|lantern\|lunch\|mole\|stretch --frames N` a little scene, 0.5 s apart; with `--bench SEC` the real panel, on the screen for about a minute, with the processor time of WindowServer too |
| `--menu-bar`                           | Renders the menu bar item in every state, light and dark                 |
| `--recap`                              | Shows the "Since you last looked" card                                   |
| `--away HOURS`                         | The "Welcome back" card after HOURS away                                 |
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
- **The mine has no wall** (`Lode`): below 500 m income compounds with the time spent digging, so layers settle on a steady time at any depth, without a Rebirth too. `endlessWithoutARebirth` checks it over forty days. Prices and income leave what a `Double` holds after some 5,500 m: compare them as `Big`, never through `doubleValue`.
- "Spend best" and "Auto Spend best" are the same round, `autoSpend(byHand:)`. New things to buy or collect go there. **Choices never do** (gifts, tunnels, roads, orders, oaths, visitors, trades, masteries, letters, special shafts): a new choice joins `hasChoice`, which lights the lamp.
- A new choice must be worth taking: measure one day of play with and without it. Give it a price or a match with something else, or everybody will take it every time.
- `aMonth` plays thirty days and fails when an opening has nothing to do, when ten days bring no new depth, or when nothing new happens for four days.
- **The first shaft opens one thing at a time** (`FirstShaft`), and says the next step in one short line (`Nudge`). Both follow from the game, nothing is saved, and nothing applies after a Rebirth. A new feature needs its own depth, at least ten seconds of play away from the others (`FirstShaftTests`), and never in the first half minute.
- No streaks across days, no daily rewards, nothing that expires with a loss.
- Numbers that can grow without limit use `Big` (mantissa × 10^exponent), not `Double`. To display them use `NumberFormat` (`short`, `rate`, `multiplier`, `percent`, `duration`), which uses English formatting with a decimal point ("1.23K", "×1.50", "7.4%").
- Randomness in the engine is deterministic: use `WorldHash` with the game's seed, not `random()`. Purely visual scene effects may be random.

## Saves

The current version is 12. They live in `~/Library/Application Support/MacMiner/save.json`, with backups in `backups/`. The file contains the schema version and an FNV-1a checksum of the re-encoded state.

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
- Tabs: Shop, Contracts, Village, Settings. The Village shows one card per building (Tavern, Forge, Expeditions, Guild Hall, Core Shards, and Journal and Museum side by side); a card opens its panel. The panel header has a "‹ Village" button (also ⌘[) and mini buildings that jump straight to another building; a second click on the Village tab goes back to the overview, and the open building is kept when switching tabs. Guild Hall, Core Shards, Museum and Journal have parts (`Segmented`, 22 pt at the top); the open part lives in `AppModel`, so buttons elsewhere can lead to it. Shop rows share the available height and always have two lines: name, level and next doubling on top; below, the gain in the unit the player cares about ("+36% pixels/s", "×3.20 pixels/s" from +100% up) and the concrete consequence. In ×10/MAX the extra levels go in the level chip ("Lv 18 +11"), not in the price.
- Spacing comes from `Space` in `Theme.swift` (12 pt panel edge, 5 pt between rows, 8 pt inset): no button touches its row's edge or the element next to it. Buttons use `PlateButtonStyle` (brass for the main action, iron for the others, red outline for destructive ones), prices use `PricePlate`, levels use `LevelChip`; don't use the stock macOS button look.
- Buttons over the scene (`SceneActions`) stay at the sides, 140 pt each: the choice on the left, the visitor on the right. The middle belongs to the guardians' faces and the weak spots.
- No row may widen the popover: `shopWidth` in `PanelTests` measures the Shop rows with every chip on. Chips use `fixedSize`; if one doesn't fit, drop another, don't truncate.
- **No border appears on hover, selection, focus or "ready" states.** Outlines are always the same; a state shows with the fill, a chip, a dot or the text color. The popover has `focusEffectDisabled()`, so no system focus ring either.
- Icons are pixel art (`Sprites` in `Pixel/`): the Pixels currency is a gold nugget (`Sprites.nugget`). SF Symbols only for small UI glyphs (chevrons, close, pause).
- Every upgrade must make its effect clear: value before → after, % gain and concrete consequence (`UpgradePreview`).
- Colors only from `Theme`, which uses the [Catppuccin Mocha](https://catppuccin.com/palette/) palette: Crust/Mantle/Base backgrounds, Surface borders, pastel accents under the dwarven token names (brass = Yellow, bronze = Peach, copper = Maroon, ember = Flamingo, gem = Sky). No hex values in views. **No purple in the UI**: no Mauve or Lavender (the crystals in the scene are another matter).
- In the scene everything in the rock (blocks, strata, torches, biome borders) has a fixed world position and only the camera moves. Nothing may jump back when a layer breaks; only the crew and its terraces go down with the depth. Hidden nodes must stay near the screen: the tilt-shift effect node renders the bounds of all its children.
- The depth in the scene is a thin dashed line with small figures at its right end (`updateOverlay`). It is drawn at one point per pixel, half the size of the other pixel art, and stays still on the screen at the exact depth of the dig.
- Fonts: SF Pro in the popover (the lost pages in the Journal are the one exception, in serif), pixel font (`PixelFont`) in the scene. Pixel art is drawn in code in `Pixel/` and always scaled with a *nearest* filter.
- With the popover open `SceneWatchdog` checks that the scene keeps drawing, and restarts or rebuilds the `SKView` if it stops. Don't keep other references to `skView`: it can be replaced.
- **The notch** (an option, off by default) is for company, the window is for managing: no choices, purchases, cards or copies of the window in it. Closed, its sprites make short gestures at the pace of the scene (one-shot Core Animation keyframes, `NotchView.live`) with long pauses in which nothing is drawn: never slow motion, never a loop. Pip is the messenger (`NotchNews`): a parcel or a sign beside it only for what a click can answer, never during a work shift. The two ears are always the same width: what the counter adds on the right, Brunilda's corner fills on the left (cart, pit prop, chips), each piece only where there is room. During a work shift the lantern is the timer: its oil goes down.
- **The little scenes** (`NotchTheater`): the camera is a tunnel, whoever goes in on one side comes out on the other. `Playbill` decides when: a few a day, 8 minutes apart, never during a shift, at night or on pause. Missing one costs nothing. `curtain()` puts everything back at once, and runs whenever the notch opens or tucks.
- **The lamp** (`Lamp`) decides when the crew calls, for the menu bar and for the sign beside Pip: something waits nearly all day, so it lights for half an hour at most and then rests three hours, or until three hours after the last look. Only the end of a work shift calls at once. `hasChoice` and `needsAttention` say what waits, never when to say it: don't light anything with them.
- **What stays** follows from the game (`Keepsake`) and is never sold, saved or announced. Stories (`Tale`) and sheets (`DayPage`) wait for as long as it takes and can also be read in the Journal, for whoever has no notch. Feasts give nothing but something to look at.
- **The den** (`DenView`) opens after the pointer has rested on the notch, never by itself, never while a mouse button is down, and it isn't there in full-screen spaces. Who is in and what they say comes from `Den` in Core, and it changes no number. It moves only while it is open. A new thing in it needs a hint (`NotchCaption.hint`) and an answer to the click. The notch asks for no permission: macOS doesn't say where other menu bar icons are, so the ears go in while the pointer is on the menu bar.
- **A view never asks the system anything while it draws** (login item, notifications, files): every such question waits for another process, and views are drawn twice a second and at every click. Ask once, away from the main thread, and keep the answer in `AppModel` (`checkLogin`). `--popover --bench 10 --clicks 6` tells how long the main thread was held up: nothing over 16 ms.
- With the popover closed the app must not use CPU: the scene is paused and the menu bar item updates once per second.
- The menu bar icon (`MenuBarIcon`) is a dwarf with a gem beard, a template image: the beard fills with the layer (always full when layers last under 10 s) or, during a work shift, with the time of the shift, and the helmet lamp lights orange when the crew calls. The light is a separate view (`MenuBarLamp`), because a template image has no color.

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
