# MacMiner — Project workbook

> Project journal: decisions, notes, open questions. New decisions are appended at the bottom of the **Decision log** (§10).

**Status:** 🟢 v1.6.0 (an endless mine, a gentler start, choices, Pip, the long run, two more mountains, the mine around the notch, the den and company that remembers). Overview in `README.md`, conventions in `AGENTS.md`.
**Name:** _macMiner_ (working title)

---

## 1. Vision

An idle game for macOS that lives **only in the menu bar**. A dwarf-shaped icon shows the **pixels mined per second**; clicking it opens a popover with the **HD-2D style mine** and the **upgrade** shop, paid for in **gems** found at random while digging. The game keeps going with the popover closed and with the app quit (offline progress).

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

### v1.1–v1.3: Village (design in §5b)

- [x] **v1.1 Rebirth** in the Guild Hall: Core Shards from 500 m, passive +5% per lifetime shard, shard tree (done 2026-12-22)
- [x] **v1.4 Companion pack:** menu bar dot, "Since you last looked", Spend best, Round of ale 30 min every 2 h (done 2026-12-22)
- [x] **v1.5 Expeditions:** Maggra Deepdelve leads 1, 4 or 8 h expeditions for rare gems (done 2026-12-22)
- [x] **v1.3 Forge:** Grenna the Smith, pickaxe sockets, gem inlays (done 2026-12-22)
- [x] **v1.2 Tavern:** dwarf levels and abilities, Odo the Lamplighter, Round of ale (done 2026-12-22; the Smith arrives with the Forge, the Scout with Expeditions)
- [ ] **v1.3 Forge:** pickaxe sockets, gem inlays by type and grade
- [x] Crew tab becomes **Village**: Tavern, Guild Hall, Core Shards and Records cards; the Forge joins in v1.3

### Later

- [x] Expeditions (Maggra Deepdelve): done in v1.5
- [ ] Gemologist: a permanent bonus for completing a biome's gem set
- [ ] Forks in the shaft every 100 m (gem-rich or pixel-rich branch)
- [ ] Guardian layers every 100 m, with a reward
- [ ] Rotating merchant offer
- [ ] Achievements with a small permanent multiplier
- [ ] Pickaxe and miner skins
- [ ] Widget (WidgetKit) for Notification Center / the desktop
- [ ] Save sync via iCloud
- Avoid: daily login rewards and other fear-of-missing-out mechanics.

## 5. Upgrades and endless balance

Model reworked on 2026-12-22 because the game was painfully slow: the simulation gave **3 purchases in the first hour** and one gem every ~3 minutes. On top of that every level was worth +5%, which was imperceptible. Numbers in `Sources/MacMinerCore/Balance.swift` and `Upgrades.swift`; the `pacing` test checks the pacing on every change.

**Rules**
- **Stepped effects:** `effect = (1 + step × level) × 2^milestones`. Milestones fall every 25 levels (25, 50, 75…): there the effect doubles and the pickaxe changes material (Wood → Stone → Iron → Gold → Diamond → Obsidian).
- **Per-upgrade costs**, with no global inflation: `cost = base × g^min(lv, 20) × g_late^max(0, lv − 20)`. Growth is steep in the first 20 levels (~×1.75), so purchases come right away and then thin out, and gentler afterwards (~×1.25), so there is no wall in the long run.
- `HP(d) = 10 × 1.045^d`; the wooden pickaxe deals 5 damage (2 hits per layer).
- Pixels per layer = HP × Minecart, so px/s = DPS × Minecart and income doesn't depend on depth. Below 500 m it also grows with the time spent digging (§5j).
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

**Clear effects.** Every Shop row leads with the gain in pixels/s or gems/s ("+36% pixels/s", "×3.20 pixels/s" from +100% up), followed by the concrete consequence or, when there is none, the stat before → after: "Hits per layer: 3 → 2", "Ilsa joins!", "One gem every ~40 blocks → ~30". It also shows the next milestone. The **Best buy!** tip marks the best income increase per cost, separately for pixels and for gems.

**Guild Contracts.** There are always 3 active, each of a different type: break N layers, reach X m, find N gems, buy N levels, land N hits with the mouse. Targets are computed from the current speed, for about 2–4 minutes of play (depth accounts for layers getting harder). The reward is `2 + contracts/3` gems and `30 + 6 × contracts` seconds of pixel production (it grows up to 40 contracts). They have a tab of their own, with a dot when one is ready to claim.

**Simulated pacing** (a player who always buys "Best buy!" and claims contracts, without ever clicking):

| Time   | Depth      | Purchases | Wait between purchases |
| ------ | ---------- | --------- | ---------------------- |
| 11 s   | —          | first     | —                      |
| 5 min  | 113 m      | 40        | ~15 s                  |
| 1 h    | 216 m      | 86        | ~1 min                 |
| 4 h    | 328 m      | 162       | ~5 min                 |
| 1 d    | 479 m      | 304       | ~10 min                |
| 7 d    | 1,033 m    | 1,284     | ~7 min (615 m and ~2.5 h before the lode, §5j) |

Before the rework, after 1 h you were at 87 m with 3 purchases. In the long run the pacing slows down a lot: prestige (phase 2) will be the way to start over.

**A month and a half (review of 2026-12-23).** Four players simulated for 45 days: *companion* (looks every two hours, sleeps eight), *worker* (four looks a day, weekdays only, Mac asleep at night), *auto* (Auto Spend best), *keen* (every hour, ninety seconds on the weak spots). All of them choose gifts, tunnels, roads and oaths without a plan and do a Rebirth when the shards double theirs or purchases dry up.

What was wrong:

1. **The mine closed down after two weeks.** The Ancestral Pick added +25% of the first shaft's damage per level, so each level was worth less than the one before, while the rock grows by 4.5% per meter. Shafts ended between 700 and 950 m for a month. The companion saw 1,000 m on day 38, and never the five pages below.
2. **The Old Way became impossible.** Without shards every shaft is the first one, and the second goal was 750 m. A player stuck on it lost days.
3. **Nothing new to find below 1,000 m**, except pages.

What changed: the Ancestral Pick compounds (×1.25 per level); The Old Way asks 50 m more per seal instead of 250; five relics at 1,200, 1,400, 1,600, 1,800 and 2,000 m, which change a rule like the others.

| Landmark | Companion, before | Companion | Worker | Auto | Keen |
| --- | --- | --- | --- | --- | --- |
| First Rebirth | day 2 | day 2 | day 2 | 8 h | 14 h |
| 800 m | day 8 | day 6 | day 10 | day 3 | day 5 |
| 1,000 m | day 38 | day 16 | day 39 | day 8 | day 12 |
| 1,400 m | never | day 37 | never | day 16 | day 24 |
| 2,000 m | never | never | never | day 34 | never |
| Deepest in 45 days | 1,011 m | 1,588 m | 1,072 m | 2,397 m | 1,899 m |
| Seals (of 25) | 9 | 18 | 7 | 25 | 23 |

The first two days are the same as before. The median opening finds 14 to 34 purchases for the companion, and fewer than three about one time in eighteen. A shaft lasts two to three days, about one for the keen player. The test `aMonth` keeps this from going back.

**After §5f** (same players, same 45 days, taking turns among the three mountains):

| Landmark | Companion | Worker | Auto | Keen |
| --- | --- | --- | --- | --- |
| 1,000 m | day 12 | day 24 | day 6 | day 8 |
| 1,400 m | day 33 | never | day 15 | day 19 |
| 2,000 m | never | never | day 28 | day 38 |
| Deepest in 45 days | 1,697 m | 1,170 m | 2,722 m | 2,238 m |
| Rank | Guild Master | Stonewarden | Deep Lord | Deep Lord |
| Finds (of 28) | 28 | 20 | 28 | 28 |

The first Rebirth stays where it was, on day 2. Without the new rules the companion gets to 1,677 m: they add things to decide, not a slope. Each mastery ends within 60 m of the others, each mountain within 100 m.

**What was still weak before §5f:** the shard tree is full after three weeks except for the Ancestral Pick; most novelties come in the first two days (some thirty of them), then one every day or two; a shaft's last hours have few purchases, which is the signal for a Rebirth but can feel slow; the worker needs almost six weeks for 1,000 m.

**v3** saves: levels, gems and records are kept. Spendable pixels start from zero. If with the new HP the current layer would be too hard, the game climbs back up to a layer that breaks in ~10 s. New fields are only written if they differ from their initial value, so the checksum of v1/v2 files stays valid.

## 5b. Expansion: Rebirth, Tavern, Forge (design draft)

Chosen on 2026-12-22 from the feature analysis, in this order: Rebirth → Tavern → Forge. The open questions are answered (§9, items 9–15). Every number below is still a **first draft**: before implementing, each feature gets a simulation run and the `pacing` test is extended.

**Problems these features solve**

1. The long tail stalls: after one day a purchase every ~30 min, after a week every ~2 h (§5).
2. Late in a run pixels have only four ever more expensive upgrades to go to.
3. Gem types only change the value of a find; the collection is just a counter.
4. Dwarves are cosmetic: only their number matters.
5. A session has one decision only: which upgrade to buy.

**Where they live in the popover.** The **Crew** tab becomes **Village**. It shows one card per building: **Tavern** (v1.2), **Forge** (v1.3), **Guild Hall** (the Rebirth), **Core Shards** (the tree) and **Records** (stats, crew and gem collection); the **Forge** (v1.3). Clicking a card replaces the tab content with its panel, with a back arrow; nothing scrolls. Optional later: a small camp on the surface, at the top of the scene, that grows with the buildings.

### Rebirth ("Guild Hall")

**Status: implemented in v1.1** (`Rebirth.swift`, `GameEngine` › Rebirth, `UI/Village.swift`).

The run ends by choice: the Guild opens a new shaft, and the crew starts again from the surface, stronger.

- **When:** available from **500 m** of max depth in the current run: about a day with today's pacing (user's choice). The 1000 m of the original plan is out of reach: a week of play gives ~615 m. Until the first Rebirth the Tavern and the Forge carry the late part of the run: they are the pixel and gem sinks that fill the 30-minute gaps between upgrades.
- **Reward: Core Shards.** `shards = floor(((maxDepth − 150) / 50)^1.6)` for the run.

  | Max depth of the run | Shards | Passive bonus if it is the first Rebirth |
  | -------------------- | ------ | ---------------------------------------- |
  | 500 m                | 22     | +110%                                    |
  | 615 m                | 35     | +175%                                    |
  | 750 m                | 53     | +265%                                    |
  | 1000 m               | 93     | +465%                                    |

  The Guild Hall always shows "Rebirth now: +N shards", and how many more meters give the next shard.
- **Passive bonus:** every shard **ever earned** gives +5% to pixels and gems (`× (1 + 0.05 × lifetime shards)`). Spending shards does not lower it, so spending is never a loss.
- **Shard tree** (spending): small, readable, one row per node.

  | Node            | Effect per level                                  | Cost (shards) | Max |
  | --------------- | ------------------------------------------------- | ------------- | --- |
  | Ancestral Pick  | damage ×1.25, compounding (was +25%, see "A month and a half" in §5) | 1, 2, 3…      | —   |
  | Guild Discount  | upgrade costs −5%                                 | 2, 4, 6…      | 10  |
  | Head Start      | start each run with Pickaxe, Crew, Minecart at Lv 5 × level | 3, 6, 9… | 5 |
  | Deep Lift       | start each run at 25 m × level (at most half the best depth) | 4, 8, 12… | 8 |
  | Long Shifts     | +2 h offline cap                                  | 2, 4, 6…      | 6   |
  | Lucky Lamps     | +1% base gem chance                               | 3, 6, 9…      | 5   |
  | Contract Ledger | contract rewards +25%                             | 2, 4, 6…      | 8   |
  | Fourth Contract | one more active contract                          | 15            | 1   |

- **What resets:** depth, pixels, gems, upgrade levels, Tavern levels, active contracts, gem vein.
- **What stays:** shards and shard tree, max depth ever reached, gems found by type (the collection), Forge sockets and inlays, hired dwarves, settings, statistics.
- **Pacing targets:** first Rebirth after about a day (500 m); the second run reaches 500 m in about a third of the time (~8 h), and each further run a little faster; before the first Rebirth, with Tavern and Forge, the wait between purchases (of any kind) after one day stays under 10 min.
- **Simulated (test `rebirthPacing`, two weeks).** The greedy player trains the dwarves at the Tavern, inlays gems at the Forge, rebirths when the shards on offer are at least double the lifetime shards, or after 2 h without purchases, and spends shards on the cheapest node:

  | Run | Reaches 500 m after | Rebirth at (total time) | v1.1, without the Tavern |
  | --- | ------------------- | ----------------------- | ------------------------ |
  | 1   | 11 h 33 min         | 11 h 33 min             | 1 d 5 h                  |
  | 2   | 1 h 09 min          | 2 d 8 h                 | 4 h 23 min               |
  | 3   | 21 min              | 5 d 6 h                 | 1 h 25 min               |
  | 4   | 9 min               | 6 d 22 h                | 41 min                   |
  | 5–8 | 2 min → 37 s        | every ~1.5 days         | 27 → 8 min               |

  With Tavern and Forge (v1.3). After two weeks: 7 Rebirths, 344 lifetime shards (+1,720%), deepest point 821 m (v1.1: 6 Rebirths, 242 shards, 729 m). The first Rebirth now comes after about half a day, not a day: the test's bound moved from 12 h to 9 h (§10). Later runs race through the first 500 m and then slow down on the harder layers: the Rebirth is the main progression and each run goes a little deeper. The test checks: at least two Rebirths in two weeks, the first run reaching 500 m within 12 h–3 days, and the second run at least twice as fast.
- **Confirmation:** a native `NSAlert` with what is lost and what is gained, and an automatic backup of the save before the reset.

### Tavern

**Status: implemented in v1.2** (`Tavern.swift`, `GameEngine` › Tavern, `TavernView` in `UI/Village.swift`). What changed from the draft below, after simulating it:

- **Capped abilities instead of milestones.** With open-ended levels (`(1 + step × level) × 2^milestones`) the idle player reached 500 m after **1 hour** instead of a day: every DPS multiplier is reinvested in upgrades and compounds, and even 4× cost growth only delayed it. Each ability now approaches a cap like the Lantern does, `1 + cap × (1 − 0.88^level)`, and stops at level 20 (92% of the cap): Brunilda +25% swings, Durgo +30% damage, Ilsa +60% gem value plus half her level as Geologist levels for rarity. Bofrik stops at level 10 (+10 h offline, +50% offline yield). Training costs stay `base × 1.9^level`.
- **Hires one at a time.** Only Odo Lanternwick is hired in v1.2: his price is 30 layers' worth of HP at 300 m (162M pixels). Grenna Ashforge arrives with the Forge (v1.3), Maggra Deepdelve with the Expeditions.
- **Simulated (test `tavernPacing`).** The idle player trains whenever a level beats the best pixel upgrade per pixel spent and never drinks ale: first 500 m after **16 h** (1 d 5 h without the Tavern), 530 m at one day (473 m), all three abilities at level 20 within the first day, Odo hired at 1 h 27 min. One purchase every ~17 min at one day, against ~25 min without: the Forge should bring it under 10 min.
- **Round of ale** as designed (lengthened in v1.4: 30 min every 2 h); it is shown as a pill on the scene while it flows. Training and hires are in the Tavern only; the Shop's "Best buy!" still looks at upgrades alone.

**Draft (2026-12-22):**

The dwarves stop being decoration: each one levels up and has an ability of their own. Levels are paid in **pixels**, which gives pixels a second destination.

- **Unlock:** from the start (it is the first card of the Village).
- **Dwarf levels:** a dwarf can be trained once they have joined. Cost `base × 1.9^level` in pixels, with `base` = 500, 2,000, 8,000, 30,000 in joining order. Effects use the same steps as upgrades: `(1 + step × level) × 2^(milestones)`, with a milestone every 25 levels.

  | Dwarf              | Ability                                      | Step  |
  | ------------------ | -------------------------------------------- | ----- |
  | Brunilda Ironbeard | Rallying cry: swings/s of the whole crew     | +0.10 |
  | Durgo Darkhammer   | Heavy blow: damage per hit                   | +0.12 |
  | Ilsa Goldeye       | Keen eye: gem value, more weight to rare gems | +0.08 |
  | Bofrik Whitestone  | Old habits: offline cap +1 h and offline yield +5% | per level |

- **New hires:** three specialists can be hired with pixels when depth allows. They do not dig in the shaft (the scene keeps four dwarves) and they unlock something instead:

  | Dwarf            | Role        | Hired from | Unlocks / effect                              |
  | ---------------- | ----------- | ---------- | --------------------------------------------- |
  | Grenna Ashforge  | Smith       | 150 m      | The **Forge**                                 |
  | Odo Lanternwick  | Lamplighter | 300 m      | +2% base gem chance, gem vein lasts 50% longer |
  | Maggra Deepdelve | Scout       | 450 m      | Expeditions (v1.5)                            |

  Hires survive the Rebirth.
- **Round of ale:** costs 4 minutes of current pixel production and doubles production for 10 minutes. Cooldown 1 h, no effect on offline progress. It rewards opening the popover without forcing it: there is no penalty for not using it.
- **Panel layout:** one row per dwarf (face, name, level, ability before → after, Train button), plus the Round of ale button at the bottom. With 4 dwarves and 3 hires it fits in the panel like the Shop does.

### Forge

**Status: implemented in v1.3** (`Forge.swift`, `GameEngine` › Forge, `ForgeView` in `UI/Village.swift`). What changed from the draft below, after simulating it:

- **The collection limits the total grades of a type**, not each inlay: holding N grades of Ruby on the whole pickaxe needs 5, 15, 45, 135… rubies found (`5 × 3^(N − 1)`). With the draft's per-inlay rule (`5 × 2^(grade − 1)`) every socket held Quartz 5 and the first 500 m came after 7 h 23 min; even `3^` per inlay gave 8 h. The new rule also pushes toward varied builds, which is the point of the Forge.
- **Softer bonuses per grade:** Quartz +4% swings, Ruby +5% damage, Sapphire +1% crit chance (crits ×5, so +4% average damage), Emerald +0.4% gem chance, Amethyst +8% gem value, Diamond +4% damage and gem value. With the draft's values the run was again halved.
- **Bulk finds count by type.** Layers broken in bulk (offline, very high DPS) used to add only Quartz to the collection; they now add each type in proportion to its odds, so the Forge also progresses while away.
- **Sockets** follow the best pickaxe tier ever bought (`bestPickaxeLevel`, kept through the Rebirth). Grenna is hired at the Tavern from 150 m for 30 layers' worth of HP at that depth (221K pixels).
- **Simulated (test `forgePacing`):** with Tavern and Forge the idle player reaches 500 m after **11 h 33 min** (Tavern only 16 h, neither 1 d 5 h), with Quartz 3, Ruby 3, Sapphire 3, Emerald 2 set. The second run takes 1 h 09 min. One purchase every ~25–30 min at one day: the "under 10 min" target in the Rebirth section is **not met** and stays open (§9).
- **Not done yet:** the inlaid gems on the pickaxe in the Shop icon and on the Dig Boss's pickaxe in the scene.

**Draft (2026-12-22):**

Gem types finally matter: the Smith inlays gems in the pickaxe, and every type gives a different bonus.

- **Unlock:** hire Grenna Ashforge at the Tavern (150 m). Half the gems spent come back when a socket is emptied.
- **Sockets:** the pickaxe has 1 socket, plus 1 for each pickaxe tier ever reached (Stone 2, Iron 3, Gold 4, Diamond 5, Obsidian 6). Sockets and inlays survive the Rebirth.
- **Inlays:** each socket holds one gem type at a **grade** (1, 2, 3…). The same type can fill more sockets.
  - **Cost:** gem currency, `cost = 10 × 3^(grade − 1)` × the type's value.
  - **Requirement:** having found at least `5 × 2^(grade − 1)` gems of that type, ever. Finds are not consumed: the collection becomes progress.
  - **Swap:** emptying a socket gives back half the gems spent (user's choice).

  | Gem      | Bonus per grade                         |
  | -------- | --------------------------------------- |
  | Quartz   | +6% swings/s                            |
  | Ruby     | +10% damage                             |
  | Sapphire | +3% critical hit chance (a crit hits ×5) |
  | Emerald  | +0.5% gem chance (above the Lantern cap) |
  | Amethyst | +10% gem value                          |
  | Diamond  | +5% to everything                       |

- **Choices:** with few sockets the player chooses a build: Ruby and Quartz to dig faster, Emerald and Amethyst to farm gems before a Rebirth, Diamond when there is one to spare.
- **Visual:** inlaid gems appear on the pickaxe head in the shop icon and on the Dig Boss's pickaxe in the scene.
- **Panel layout:** the six sockets in a row (empty, locked or filled), and under them the six gem types with found count, grade and Inlay button.

### Companion pack (v1.4)

MacMiner works while you work: you open it now and then, collect, and close it (§9, answer 16). Pacing is measured **per opening**.

- **Menu bar lamp.** The icon is a dwarf with a gem beard. The helmet lamp lights orange when something waits: a finished contract, Maggra or a Rebirth. Off while the popover is open. The beard fills with the current layer, in 12 steps; when layers last under 10 s it stays full, because at one update per second it would only flicker. No extra CPU: the item already updates once a second.
- **Since you last looked.** Opening the popover after at least 10 minutes shows a small card over the scene: meters, pixels and gems gained, purchases waiting, contracts done, Rebirth and ale ready, and a Spend best button. It closes by itself after 12 s. After a real absence (app closed, Mac asleep) the Welcome back report is shown instead.
- **Spend best.** One click in the Shop header (and in the card) plays one round of the automatic player described below, plus the pack of a finished work shift; it also works with the game paused (`autoSpend(byHand: true)`). Until 2026-12-22 the button left Core Shards, ale, Elevator and expeditions to the player. `GameEngine.spendBest()` is the part that only looks at income: the greedy player of the pacing simulations.
- **Auto Spend best** (Settings, off by default; `AutoSpend.swift`, `GameEngine.autoSpend()`). While the popover is closed and the game is not paused, a round every 10 s runs everything:
  - contracts and Maggra's pack, Core Shards (cheapest node first), specialists;
  - the best purchases in each currency across Shop, Tavern and Forge (the "Best buy" rule);
  - the Round of ale, when no pixel purchase pays back within its 30 min: pixels are saved for it first. Earlier in a run, stopping purchases for the ale slows the crew down;
  - the Elevator and Bofrik's training, which only help offline, when they cost at most 5 min of income;
  - Maggra on the short scout, the best one per hour when she never waits.

  The **Rebirth stays manual**: it resets the run. With the option on, the menu bar lamp only means a Rebirth, Maggra's notification is not sent, and the "Since you last looked" card says what was done. Opening the popover stops it. Simulated (test `autoPacing`): 500 m after 9 h 10 min, against 11 h 18 min for a player who presses Spend best all the time. Saving up for specialists was tried too and changed nothing.
- **Round of ale:** 30 min of ×2 pixels for 12 min of income, every 2 h (was 10 min every hour, which rewarded opening often).
- **Simulated (test `companionPacing`):** a player who opens every 2 h, presses Spend best and drinks a round finds 26–65 purchases waiting on day 1, 7–27 on day 2 and 3–8 on day 3, plus 1–2 contracts almost every time; the ale is always ready again. The test asks for at least 3 purchases per opening on days 1–3. By day 4 openings find 2–5: the late run flattens until the next Rebirth.

### Expeditions (v1.5)

**Status: implemented in v1.5** (`Expeditions.swift`, `GameEngine` › Expeditions, `ExpeditionsView` in `UI/Village.swift`), as designed below. Simulated (`companionPacing`, opening every 2 h and sending the short scout each time): 37 expeditions in 4 days, and a collection of 135 Sapphires, 103 Emeralds, 49 Amethysts and 18 Diamonds (about 5 Diamonds without expeditions), with Quartz 4, Ruby 4, Sapphire 4, Amethyst 3 and Emerald 3 inlaid. Purchases waiting per opening are unchanged. The companion player, who spends only every 2 h, passes 450 m and hires Maggra after about a day (the continuous player reaches 500 m in ~11.5 h). Maggra's return also sends a notification when the popover is closed, under the same setting as rare gems (now called "Notifications").

The companion loop in its purest form: send someone away, come back later for the pack. Designed on 2026-12-22 from the roadmap line "Maggra sends a dwarf away for 1–8 h".

- **Unlock:** hire Maggra Deepdelve, the Scout, at the Tavern from 450 m (30 layers' worth of HP at that depth, like the other hires). She is kept through the Rebirth.
- **Who goes:** Maggra leads every expedition herself, so the crew keeps digging. Sending one of the four diggers away would cut income and punish the player for using the feature.
- **Three lengths**, chosen for the moments a companion game is opened:

  | Expedition   | Length | Rare finds | Per hour |
  | ------------ | ------ | ---------- | -------- |
  | Short scout  | 1 h    | 3          | 3        |
  | Deep survey  | 4 h    | 10         | 2.5      |
  | Night march  | 8 h    | 18         | 2.25     |

  Short ones pay more per hour for those who open often; the long one covers a night or a workday.
- **The loot is rare gems only** (Sapphire, Emerald, Amethyst, Diamond; weights 50 / 30 / 15 / 5, shifted toward rare by the Geologist and Ilsa as in the mine). They count for the collection, so expeditions are the steady way to raise the rare grades at the Forge, and they are worth their gem value at the **deepest point ever reached**, so after a Rebirth the loot does not shrink. They give no pixels and no shards: an income bonus would compound like the Tavern's first draft did.
- **Time:** an expedition counts real time, also with the app closed or the Mac asleep, with no offline cap. One expedition at a time; the pack waits until it is opened.
- **Signals:** the menu bar lamp also lights when Maggra is back; the "Since you last looked" card says so; Spend best opens the pack. Starting a new expedition stays a choice of the player, unless Auto Spend best is on.
- Randomness is deterministic (`WorldHash`, with the game's seed and the expedition's serial number).

### Technical notes

- Save **v4**: new fields `shards`, `lifetimeShards`, `shardTree`, `rebirths`, `dwarfLevels`, `hires`, `aleUntil`, `aleCooldownUntil`, `sockets`. As for v3, they are written only when different from their default (§8, AGENTS.md).
- All new formulas go in `Balance.swift` / a new `Village.swift` in MacMinerCore, with tests.
- `UpgradePreview` gets the same treatment for dwarves and inlays: before → after and gain in %.
- The `pacing` test learns to Rebirth (greedy: rebirth from 500 m when the shards on offer are at least double the lifetime shards, or after 2 h without purchases).

## 5c. Where the game can grow (proposals)

**Status: proposals of 2026-12-22. A, B and C are done, and part of F (oaths, merchant, plumages); D and E are not decided.** Numbers are first guesses to be simulated. The choice is question 17 in §9.

**What is missing today**

1. Every run is the same shaft: after a Rebirth you only go through it faster.
2. Depth has no events: 300 m and 310 m feel alike.
3. "Spend best" and "Auto Spend best" answer the only recurring question, what to buy. New features must bring choices the greedy rule can't make.
4. The game lives next to your work but knows nothing about it.

**Rule learned from the Tavern (§5b):** any income multiplier is reinvested and compounds. Rewards here are gems, finds, relics with a cap or cosmetics, never open-ended multipliers.

### A. Work shifts (small): done

The one idea only a menu bar game can have. Built on 2026-12-22, save v8.

- **Two lengths:** 25 and 50 minutes, started from the top of the Contracts tab or the right-click menu. One at a time.
- **Pay:** one rare gem every 12.5 minutes (2 and 4), picked and valued like Maggra's. No pixels and no multiplier.
- **No penalty:** opening the popover changes nothing, and ending early pays what was earned so far.
- **Timer:** the beard of the menu bar icon follows the shift, the lamp lights at the end, and a silent notification is sent if notifications are on, also with Auto Spend best.
- **Auto Spend best leaves the pack alone:** the end of a shift is a signal for the player. The Spend best button collects it.
- **Clock:** it stops with the pause and runs while the Mac sleeps, without the offline cap. It continues through a Rebirth.
- **Pacing:** with back-to-back 50-minute shifts for the first 8 hours, 500 m comes after 10 h 04 min instead of 11 h 18 min (11% sooner). `shiftPacing` fails beyond 15%.
- Records shows full shifts and total time. Shifts per week was dropped: it needs a history in the save.

### B. Guardians and relics (medium): done

Built on 2026-12-22 (`Guardians.swift`, `GuardianArt.swift`).

- **Where:** at every multiple of 100 m, in every run. Stone Troll in the Bedrock, Crystal Golem, Lava Wyrm, Core Warden, by biome.
- **Toughness:** 15 layers of HP, and 15 layers of pixels, so income does not stop. Clicks count double. Damage left over when it falls goes on as normal damage.
- **Reward:** 2 rare gems each time, valued like Maggra's; the first time, one of ten relics (100–1,000 m).
- **Relics change a rule** and never multiply the income: clicks ×2, veins twice as long, ale at the start of a run, explosions as contract hits, explosions ×3 on guardians, +1 gem per expedition, +1 per full shift, full refund of sockets, half the training and half the gems kept in a Rebirth. The full list is in `MANUAL.md`.
- **Nothing new in the save:** a relic is owned when the deepest point ever reached is past its guardian. Players who were already deeper get theirs at once.
- **Scene:** a face as wide as the shaft and three layers tall, asleep in the rock until the crew stands on it. It blinks, glares at each blow and cracks all over. No gems show in its rows. Name and time left stand above the layer bar.
- **Bulk digging** (time away, very high damage) stops at the same guardians: `GameEngine.breakable`.
- **Simulated (test `guardianPacing`, idle player):** 50 s at 100 m, 5 min at 200, 12 min at 300, 27 min at 400, 1 h 27 min at 500. The test asks for less than 2 h each.
- **Effect on the pacing:** 500 m after 11 h 03 min instead of 11 h 33 min with Tavern and Forge, because the rare gems and relics outweigh the stops. Spend best all the time 10 h 48 min, Auto Spend best 8 h 42 min, back-to-back shifts 9 h 42 min. The second run takes 50 min. These replace the figures given in §5b and in A above.

### C. Forks in the shaft (medium): done, see §5d

At each biome border the crew finds two tunnels and you choose one until the next border: "Gem gallery: more gems, fewer pixels", "Soft rock: thinner layers, no veins", "Old ruins: a second guardian, a better relic". If you don't choose, the crew takes the main shaft with no bonus and no penalty. Runs become different, and the choice depends on what you need: gems for the Forge or depth for shards.

### D. The Museum (medium): done, see §5f

A new Village building run by a Gemologist. While digging the crew finds fossils, coins and old dwarven tools, a few for each biome. A complete set gives a small capped bonus and fills a display case. It is the long-term collection for players who have finished the shard tree.

### E. New mines (large): done, see §5f

After the first descent to 1,000 m the Guild Hall offers other mountains for a Rebirth: a frozen mine where layers are harder but gems are whole clusters, a sunken one where pumps must keep up. Each has its own biomes, rule and record. It is the second layer of prestige, and it needs new art.

### F. Smaller additions

- **Rebirth challenges** (done: the oaths, §5d): a run with a rule ("no Dynamite", "only Quartz") for a one-time shard prize.
- **The surface camp:** the buildings you own appear on the meadow and grow, visible at the start of each run.
- **Merchant** (done: the mole, §5d): now and then an offer to trade one gem type of the collection for another.
- **Skins** for pickaxes and dwarves, earned with records.
- **Shortcuts actions and a widget:** pour the ale or read the depth from macOS.

**Suggested order:** A, then B, then C. A is small and unique to this game. B gives depth its landmarks and C needs them. D and E come once these have shown what players enjoy.

## 5d. Choices and company (built in the night of 2026-12-22)

Two aims: decisions "Spend best" can't take, and a mine with some character. Save v9. Rule for all of it: nothing asks for attention, nothing is lost by staying away, no streaks and no daily rewards.

- **Tunnels** (`Tunnels.swift`): at each biome border two tunnels out of six, picked by the seed, until the next border. Each has a gain and a price. No choice means the Main Shaft.
- **Tool roads:** at level 50 the four digging tools take one of two roads until the Rebirth, a steady +10–12% or something special.
- **Oaths** (`Oaths.swift`): five rules for a run, each kept up to five times, for Core Shards and a seal. Goals start at 500 m and go 250 m deeper with each seal (50 for The Old Way). Reaching the goal lifts the rule; breaking an oath only loses the prize.
- **Pip** (`Pip.swift`, `PipActor`, `PipArt`): a canary on a swing. The friendship only goes up (first look of the day 2 points, three caresses 1 each, a full shift 2; 125 for the last level, about a month). Nine plumages, from the user's sheet of birds. It gives no income, on purpose: a bird with a bonus would be an upgrade.
- **Journal** (`Journal.swift`): the save keeps only the facts (kind, depth, what, how many); the words are found when it is read. The dwarves write in turns, each in character. A day keeps its weightiest entries.
- **Visits** (`Visits.swift`): every 3 to 5 hours a mole selling collection gems, a grotto with two rare gems, or a light far away. They don't light the lamp.
- **The mine breathes** (`Ambience.swift`): dust, drips, spores and embers by biome and tunnel; light that follows the clock.
- **Dynamite** explodes in pixel-art smoke, rubble and sparks, like a guardian's fall, instead of the word BOOM.

**The lost pages (spoilers).** 24 pages by the clerk of the Ninth Company, from 25 to 2,500 m. The bottom of the mine is the top of the next one. Whoever goes through forgets, and starts again as the next company: the same four dwarves, the same canary. The Core Shards are what the hands remember. That is what a Rebirth is, and the player is the Boss. The clerk stayed between two shafts to leave the pages, and is the light seen far off in the rock.

## 5e. Gifts, orders and weak spots (built in the night of 2026-12-22)

Asked for as "new features useful for the progression and interesting to play, not filler".

- **Gifts** (`Gifts.swift`): every fallen guardian offers three of sixteen; one stays until the Rebirth. Many lean on something else (ale, tunnels, relics, other gifts), so the right one depends on the run. A shaft that starts deep finds the gifts of the guardians above it at the entrance.
- **Orders:** Steady, Dig, Haul, Prospect, free to change at any time. Digging faster also raises pixels and gems, so Dig divides them by its own factor first.
- **Weak spots:** only while the popover is open, one every 4–8 s, worth 3 s of digging and up to 7.2 s in a streak, a gem every fifth hit. A miss costs one step. An hour of hitting all of them is worth 400 m against 387: a pastime, not a duty.
- **Every gift and order is measured** over a simulated day against a run without it. Golden Rubble, Loaded Dice, Deep Veins, Snowball and the Dig order were too weak and were raised. Overtime and Heavy Hands depend on the player.

## 5f. The long run (built on 2026-12-23)

Ten proposals, all approved at once ("implementa tutti i punti proposti"). The aim is the second month: things that change *how* one digs, spread from day 2 to week 6. Save v10; the state is in `LateGame`, absent from the file until something in it changes.

| # | What | Opens | Main numbers |
| --- | --- | --- | --- |
| 1 | Gift pairs (`Combos`) | first two gifts that match | 12 pairs, discovered by holding them |
| 2 | Mastery (`Masteries`) | 150 shards ever | 1 of 3 branches, 8 levels then the capstone (80 shards); free to change in the first 100 m |
| 3 | Trades (`Trades`) | dwarf at the top, and 1, 2, 3, 4 Rebirths | 1 of 2 each, 8 pairs |
| 4 | Ancients (`Ancients`) | every 500 m | 40 layers, 3 phases, weak sides ×2 to ×5 |
| 5 | Letters and maps (`Letters`) | with Maggra | every long trip, 1 short in 4; 4 places |
| 6 | Museum (`Museum`) | first find | 28 finds, 7 sets, odds 40% per stretch, 3 spares for 1 |
| 7 | Feats and ranks (`Feats`) | always | 14 × 5 stars, 8 ranks, +10% contracts each |
| 8 | Special shafts (`Trials`) | 500 m | 4 rules, one hour, 5 medals of 3 to 15 shards |
| 9 | The foreman (`Foreman`) | 8 Rebirths | takes only what was taken twice, off by default |
| 10 | Other mountains (`Mines`) | 1,000 m | shards ×1.25; Frostpeak ×0.8/×1.5 pace, Sunken Mine tides of 90 min |

- **A special shaft parks the real one** (`Run`), which goes on earning as if the player were away. One hour of real time, so it is never a chore and never a trap.
- **Bonuses change rules rather than multiply income**, as for the relics. Where they do multiply they are small and exclusive.
- **Records became the Museum.** Guild Hall and Core Shards got parts instead of more buildings: seven is what the header holds.
- **The other mountains share the drawings of the first.** `Grade` keeps the light of every pixel and gives the rock one hue and what shines another. Snow on the ledges, falling snow, bubbles and a tide complete them.
- **An ancient shows its phases** with the jewels of its crown.

## 5g. The notch: company, not a second window (built on 2026-12-23)

The first version opened on the live mine, half a copy of the window. Rule since then: **the window is for managing, the notch is for company.** No choices, prices or cards in it.

- **The little scenes.** The camera is a tunnel. Seven scenes: Maggra leaves, Maggra returns, Durgo and the cart, Pip and the lantern, lunch, the mole, the stretch after a shift. Most are told by something that happened in the game. 8 minutes between two, 3 hours between two of Maggra's, one of its own every 70–130 minutes.
- **The den.** Who is on a break changes every 15 minutes, by the seed. It shows what the player has collected and the hour of the day. Talking gives nothing, so nobody has to.
- **The lantern.** The oil is the timer of the work shift, in place of the ring: no figure to follow, only a level that goes down.
- **Left out:** music, calendar and files dragged on the notch. Other apps do that, and here they would take away character.

## 5h. Company that remembers (built on 2026-12-23)

Five additions, none of which gives or costs anything. State in `LateGame` (`tales`, `taleDay`, `days`, `daySeen`), save v11.

- **The lamp calls less.** In a simulated month something was waiting for 98–100% of working hours: a lamp that is always on says nothing. Now it lights for half an hour at most, then rests three hours: 2.8 calls a day. A player who only looks when called digs as deep as before (1998 m against 2002 in a month with Auto Spend best, 1050 against 1177 without).
- **Stories by the fire.** One for each of the crew, four parts, a part every two days, about forty days in all. One story at a time, and none expires. *Spoilers:* Durgo's first troll asked him what he was doing, and he has been apologizing in case it is the same one. Ilsa's sapphire hums, and something below hums the other half. Behind Maggra's door there is Maggra. Bofrik sets a sixth bowl, for the clerk of the Ninth Company. Brunilda wrote the last page of the plan herself.
- **The sheets.** One a day, from six in the evening, made of the day's heaviest facts. The journal forgets after 84 entries, the album after a thousand days: about 40 KB a year. Only facts are saved, words and drawings are made when read. The drawings are the game's own sprites turned into pencil.
- **What stays in the den.** Each thing follows from the game, so there is nothing to save and nothing to buy: rug, marks, trophy, two pictures, a seal, and one object for each story told to the end.
- **The feasts.** Four, by the date, back every year. No gifts and no countdown: a reward would turn them into an appointment.

## 5i. The first ten minutes (built on 2026-12-23)

A new game was simulated second by second, with somebody who clicks for a minute and buys what the Shop recommends. **Some thirty new things turned up in the first minute**: a weak spot after 5 s, a lost page at 23 s, crew orders at 28 s, a fork at 53 s, and a Village of seven buildings of which five had nothing in them. A story asked to be read ten seconds into the game. And on the first launch nothing opened at all: only one more icon in the menu bar.

- **The mine opens by itself** when there is no save, and whenever MacMiner is opened again while it runs.
- **One thing at a time** (`FirstShaft.swift`). Seconds are those of the simulated player:

| Opens | Before | Now |
| --- | --- | --- |
| Weak spots | 5 s | 10 m, 16 s |
| Tavern | 0 s | 30 m, 27 s |
| Journal | 0 s | 60 m, 1 min 15 s |
| First fork | 50 m, 53 s | 80 m, 2 min 15 s |
| Guild Hall | 0 s | 100 m, 3 min 45 s |
| First gift | 4 to 5 min | the same |
| Museum | 0 s | 110 m, 6 min |
| Crew orders | 30 m, 28 s | 120 m, 7 min |
| Forge, Expeditions, Core Shards | 0 s (empty) | 150, 450 and 500 m |

- **The crew says the next step** (`Nudge`), one short line over the layer bar: click the rock, buy the Pickaxe, the Lantern, the weak spot, the contract, the Tavern, and at last that the window can be closed. They follow from the game, so there is nothing to save, and they end at 140 m.
- **Smaller:** ×10 and MAX come after ten purchases; the Shop recommends nothing in gems before the first gem; the income says "pixels/s", so the nugget has a name.
- After a Rebirth nothing of this applies. The curve is the same: `pacing` and `aMonth` give the numbers they gave.

## 5j. The lode: an endless mine (built on 2026-12-24)

**What was wrong.** The author, on day 3 with 757 shards and 14 Rebirths: "around 1,000 m it slows down enormously; it should be an infinite progression even without a Rebirth". The save says 45 minutes a layer at 1,257 m, and the simulation gives 115 a day later. It was a wall, and the formulas say why. HP grows by 4.5% a meter forever. Tools double every 25 levels, which cost ×265 to ×480, so damage only grows like income to the power of 0.36, and with a steady income that is a power of time. Depth was the logarithm of time: every layer took longer than the one before, twice as long every 26 m. No price would have cured it, only moved it.

**The rule** (`Lode`). Below 500 m the income compounds with the time spent digging: `lode = e^(0.15 × hours × (1 + shards)^0.2)`. Damage then grows at a steady rate, like the rock, and layers settle on a steady time. Strength decides where that begins, shards how fast it goes: every doubling of the shards is worth 15%.

- Counted in time and not in depth: with a bonus by the meter a strong crew would fall forever and a weak one would still meet a wall. Here everybody finds a balance.
- Rock the crew already dug in an earlier shaft gives the lode back ten times as fast. With only four times, and a pace that grew less with many shards, a Rebirth was a loss for a veteran: from the author's save, 6,350 m in 45 days against 8,751 without.
- Averaged exactly over a stretch, so a night in one piece and a night in two-minute pieces pay the same.
- None in special shafts (their medals were measured without) and none from the shards under The Old Way.
- Nothing changes above 500 m: `pacing` gives the numbers it gave up to one day.

**Guild stakes** (`Stake`). Relics end at 2,000 m and pages at 2,500, which now come in the second week: `aMonth` found nine days with nothing new. At every biome border from 2,250 m, the first time, 3 shards plus 1% of those earned. The first version paid 5% of a Rebirth there, and whoever never did one sped up to 190 m a day.

| Player | Before | Now |
| --- | --- | --- |
| Every two hours, no Rebirth: 1,000 m | never (827 m on day 45) | day 7 |
| … on day 45 | 827 m | 3,852 m |
| Every two hours, with Rebirths: 1,000 m | day 15 | day 4 |
| … on day 30 | 1,379 m | 6,141 m |
| The author's save, Auto Spend best, no Rebirth, after 10 days | 1,339 m | 2,985 m |
| … after 60 days: no Rebirth / with | – | 11,367 m / 13,368 m |

A year without a Rebirth, measured before the stakes, gave 16,958 m at an even pace, with 5 to 37 minutes a layer at every checkpoint after the first week. Income passes 1e308 at about 5,500 m: the scores of "Best buy" are now `Big`, or the recommendations would have gone silent there. Milestones no longer stop at level 5,000.

**Still thin:** gem upgrades. Their prices grow by 35% a level and gem value only with the depth, so deep down they are rare: after a year without a Rebirth the Lantern is at level 42.

## 6. Biomes

| Biome                | Depth      | Mood (HD-2D lighting)                    |
| -------------------- | ---------- | ---------------------------------------- |
| Topsoil              | 0–50 m     | Roots, clay, warm torches                |
| Bedrock              | 50–200 m   | Wooden beams, hanging lanterns           |
| Crystal Caverns      | 200–500 m  | Glowing purple crystals, bokeh           |
| Magma Seams          | 500–1000 m | Lava cracks, orange glow, haze           |
| Ancient Core         | 1000 m+    | Golden ruins, access to prestige         |

## 6b. The dwarf crew

Each dwarf has a distinct build, beard, helmet and digging rhythm. The portraits in the popover use the same face artwork as the miners in the scene.

| Dwarf              | Role                               | Arrives with  | Look                                      |
| ------------------ | ---------------------------------- | ------------- | ----------------------------------------- |
| Brunilda Ironbeard | Dig Boss (main character)          | start         | Red beard, green tunic                    |
| Durgo Darkhammer   | Rockbreaker                        | Crew Lv 1     | Black beard, blue tunic, dark helmet      |
| Ilsa Goldeye       | Gem Seeker                         | Crew Lv 4     | Blond beard, teal tunic                   |
| Bofrik Whitestone  | Veteran                            | Crew Lv 10    | White beard, red tunic, brass helmet      |

Ideas for later: passive abilities per dwarf (for example Ilsa +gems), skins, new dwarves at higher levels.

## 7. HD-2D art direction

The 368×244 scene uses 24×24 tiles. Each dwarf stands about one block tall. Two texture pixels fit in one world pixel on the 184×122 effects grid. SpriteKit reuses terrain nodes and caches animation frames for the current pickaxe tier. Each biome has its own far wall, blocks and strata (roots, ore, tunnels, crystals, lava, gold), described under "The descent". Gems follow the engine’s predictions.

The layers render in this order.

1. **Background** in parallax (0.55×), slightly blurred: the far wall of the shaft, one repeating panel per biome
2. **Blocks and characters** in crisp pixel art, _nearest_ filter; procedural cracks and pixel-art shards
3. **Dynamic lighting:** ambient darkness, carved out by lights (helmet lamp, torches, gems)
4. Additive **bloom and glows**
5. **Floating dust** that sparkles near the lights
6. **Foreground** in parallax (1.35×), heavily blurred, for depth of field
7. **Tilt-shift:** blurred top and bottom bands (miniature effect)
8. **Vignette and color grading** (cool shadows, warm highlights)

**The descent.** The rock has a fixed place in the world and only the camera moves:

- The view sinks with the progress of the layer (one block per layer), so it scrolls all the time. When the layer breaks there is no jump or shake: the crew drops one block onto the next layer.
- The two outer columns on each side are never dug: they are the walls of the shaft and close it up to the top. The terraces between them go down with the crew.
- What is in the rock comes from a 20-row sheet per biome, repeated and sometimes mirrored. Each block shows its own piece, so tunnels, ore and crystals rise, leave at the top and go away when dug. The crew leaves a torch on the walls every four rows.
- The meadow (forest, tree, grass, mushrooms) exists only at the surface and is gone within about ten meters.
- A biome border is a real place: its first blocks show up below, interlocked with the old ones over two rows, then it crosses the scene with a ragged edge on the far wall. The name of the biome appears when the crew reaches it.

UI in the **Catppuccin Mocha** palette (https://catppuccin.com/palette/), for a softer, pastel look: Crust/Mantle/Base backgrounds, Surface borders, Text/Subtext text; the dwarven token names stay, mapped to pastel accents (brass → Yellow, bronze → Peach, copper → Maroon, ember → Flamingo, gems → Sky, Green and Red). Brass buttons are a Yellow → Peach plate. No purple: Mauve and Lavender are not used (user request). The scene keeps its own palette. Pixel font in the scene, SF Pro in the popover.
App icon: a dwarf with a raised pickaxe in front of a floating gem, in 48×48 pixel art composited at 1024 px with lights, blurred background, rays and bokeh (`App/AppIcon.swift`).
Quality: **High** (all layers), **Balanced** (no tilt-shift, 30 fps), **Saver** (no tilt-shift, blur, dust or foreground, 15 fps).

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

**Village expansion (§5b)**: answered by the user on 2026-12-22.

9. **Name of the prestige:** "Rebirth" with "Core Shards".
10. **Rebirth threshold:** 500 m (first Rebirth after about a day).
11. **Tavern levels:** reset with the Rebirth.
12. **Round of ale:** keep it.
13. **Village tab:** replaces the Crew tab.
14. **New dwarves:** Grenna Ashforge (Smith), Odo Lanternwick (Lamplighter), Maggra Deepdelve (Scout), as proposed.
15. **Forge swap:** emptying a socket gives back half the gems.
16. **Open (2026-12-22): pacing with all three features.** With Tavern and Forge the idle player reaches 500 m after ~11.5 h instead of the planned day, and at one day buys something only every ~25–30 min (target: under 10 min). Options: (a) keep it, a faster game; (b) raise the Rebirth threshold back toward a day (e.g. 550 m); (c) slow the base curve (HP growth). *Author's answer (2026-12-22):* (a), keep it faster. MacMiner is a companion game: it works while you work, you open it now and then, collect and close it. The first Rebirth inside the first workday is right. Pacing is measured per opening, not per minute: what waits when you come back after 1–3 h (test `companionPacing`), and the "one purchase every 10 min" target is dropped. Next: the companion pack (menu bar signal, summary on opening, Spend best, a longer Round of ale), then Expeditions.
17. **Open (2026-12-22, closed on 2026-12-23): what comes next.** Proposals in §5c: A work shifts, B guardians and relics, C forks in the shaft, D the Museum, E new mines, F smaller additions. Suggested order: A, B, C. *Author's answer:* A first, then B (both done). C and part of F done in the night of 2026-12-22, on a free hand from the author ("hai piena libertà"). D and E still open.

18. **Open (2026-12-23): other mountains or home?** Frostpeak and the Sunken Mine end some 90 m deeper than the first mountain after 45 days, because of the ×1.25 shards. Keep the small reward for traveling, or bring it to par?
19. **Open (2026-12-23): special shafts and the clock.** An hour of real time, also while away. Should they last as long as the player likes, with the record per hour?
20. **Open (2026-12-23): does the notch stay?** After some working days with it: is it company or a distraction? Are the little scenes too many or too few?
21. **Open (2026-12-23): is the lamp quiet enough?** Three hours of rest, half an hour of light. Too rare, or still too much? Should it be a setting?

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
| 2026-12-22 | Expansion order: Rebirth → Tavern → Forge, in a Village tab (draft in §5b)        | ✅ user request |
| 2026-12-22 | Village answers: "Rebirth" + "Core Shards" from 500 m; Tavern levels reset; Round of ale kept; Village replaces Crew; new dwarves as proposed; Forge swap refunds half | ✅ user answer |
| 2026-12-22 | UI palette switched to Catppuccin Mocha (pastel), scene unchanged (variant B of the preview) | ✅ user request |
| 2026-12-22 | Adopt the approved RPG pixel art for all four dwarves, portraits, blocks and five biomes. Keep miners about one tile tall so the crew and upcoming gems stay visible. Animate full-body strikes independently of damage to preserve pacing. Group rapid reward popups on the side wall to keep the crew visible. | ✅ user request |
| 2026-12-22 | v1.1 Rebirth implemented: Village tab with Guild Hall, Core Shards and Records; save v4 | ✅ user request |
| 2026-12-22 | v1.2 Tavern implemented: dwarf training with capped abilities (open-ended levels made the first 500 m take 1 h), Odo the Lamplighter, Round of ale; save v5 | ✅ user request; caps decided in simulation |
| 2026-12-22 | v1.3 Forge implemented: the collection limits the total grades per gem type, softer bonuses, bulk finds by type; save v6. First Rebirth now ~half a day (rebirthPacing bound 12 h → 9 h) | ✅ user request; numbers decided in simulation |
| 2026-12-22 | Pacing kept faster (first Rebirth ~half a day); measured per opening instead of per minute. v1.4 companion pack: menu bar dot, "Since you last looked", Spend best, Round of ale 30 min every 2 h | ✅ user answer (§9, 16) and request |
| 2026-12-22 | v1.5 Expeditions: Maggra leads them herself (the crew keeps digging), 1/4/8 h, rare gems only valued at the deepest point, real time without cap, no pixels or shards; save v7 | ✅ user request; design by Claude, recorded in §5b |
| 2026-12-22 | Village cards show each building in pixel art (`Pixel/VillageArt.swift`) on a strip of grass, without a border, instead of SF Symbols; a dot marks the buildings with something waiting. Chosen over a 2×3 grid and a village map | ✅ user request ("too basic"; picked the list variant without the icon border) |
| 2026-12-22 | Village buildings redrawn in HD-2D (72×60 at Retina density, 7-tone ramps lit from the top left, textured materials, light pass with bloom, embers and contact shadows), each card a small diorama with a blurred dusk backdrop, bloom and vignette. Chosen over the same sprites on a grass strip | ✅ user request ("in stile 2d-hd"; picked the diorama) |
| 2026-12-22 | Popover UX pass ("polish" option): one spacing scale (`Space`: 12 pt edge, 5 pt between rows, buttons inset in their rows), one button family (`PlateButtonStyle`: brass, iron, red outline) also in Settings, pixel-art icons for Pixels (gold nugget), depth and the Tavern hires, levels as a grey "Lv N" chip instead of pink numbers, prices that stay legible and fill up as savings grow, the HUD shows the income under the pixels, the Shop detail bar on one line ("×2 at Lv 25"), the recap card at the top of the scene and Spend best shown once while it is up. Chosen over a game-style HUD with currencies over the scene and a bottom dock | ✅ user request ("buttons stuck to other elements, icons that don't speak"; picked option A) |
| 2026-12-22 | Shop rows rewritten on two lines and the detail bar removed: the gain in the unit the player cares about comes first ("+36% pixels/s", a multiplier from +100% up), then the concrete consequence or the stat in words, falling back to shorter text instead of truncating; ×10/MAX counts move to the level chip ("Lv 18 +11"); locked upgrades show no price. The ×2 milestone appears only for upgrades that actually double | ✅ user feedback (screenshot in MAX mode: "non si legge niente", "le stringhe relative ai bonus non sono fruibili") |
| 2026-12-22 | Village navigation: a roomier "‹ Village" button (28 pt, also ⌘[), mini buildings in the panel header to jump between buildings without going back (with the same dot as the cards), a second click on the Village tab returns to the overview, and the open building survives a tab switch. Chosen over a single strip of buildings with an icon-only back button | ✅ user request ("il torna al villaggio è troppo stretto, ottimizza la navigazione"; picked option A) |
| 2026-12-22 | The scene really descends: rock, strata and torches fixed in the world, camera sinking with the progress of the layer, no jump or shake when it breaks, walls that close the shaft, meadow only in the first meters, biome borders that cross the scene (§7). Before, backdrop and props were a fixed picture that bounced one block at every layer | ✅ user feedback ("il nano sembra stare sempre in superficie"; "la superficie dovrebbe sparire e si dovrebbero vedere i cambi di biomi") |
| 2026-12-22 | Village spacing: the panel is 24 pt taller (300 → 324), pinned to the top, and the header has a fixed height, so the switcher no longer moves (the Tavern overflowed by some 16 pt and was centered, pushing it up). Tavern hires as three tiles, Core Shards in two columns, Forge rows with one short effect, Records and Guild Hall in groups that fill the panel, contracts that share the height (four fit). `PanelTests` checks that everything fits | ✅ user feedback ("cambia l'altezza del selettore aree villaggio", "compressa e ballerina"); layout by Claude |
| 2026-12-22 | No borders that appear on hover, selection or focus, anywhere in the popover: the state shows with the fill, a chip, a dot or the text color | ✅ user request |
| 2026-12-22 | "Auto Spend best" option in Settings (off by default): with the popover closed the game buys, trains, hires, inlays, claims, drinks and sends expeditions by itself (§5b). It reverses "the ale, the Elevator and new expeditions are left to the player" only when it is on; the Rebirth stays manual | ✅ user request; Rebirth manual confirmed by the user ("Resta manuale"); thresholds by Claude, from simulations |
| 2026-12-22 | First public GitHub release is **1.0.0**, and the app reports the same version. The v1.1–v1.5 labels in this document are development milestones, all included in it | ✅ user request; app version aligned by Claude |
| 2026-12-22 | New menu bar icon instead of the pixel pickaxe: a dwarf with a gem beard that fills with the layer and a helmet lamp that replaces the orange dot. Smooth shapes rather than pixel art: at 18 pt a 16-pixel grid was too coarse | ✅ user choice ("4 Barba di gemma") among 20 proposals |
| 2026-12-22 | Menu bar text: pixels/s, gems and depth switch on and off one by one, instead of three fixed modes; the old setting carries over | ✅ user request ("add the meters, as you do with the gems"); independent switches by Claude |
| 2026-12-22 | `MANUAL.md`, the player's manual, in English like the rest of the project | ✅ user request |
| 2026-12-22 | Work shifts of 25 and 50 minutes that pay rare gems, with the beard as timer; Auto Spend best does not collect them; save v8 | ✅ user choice (idea A of §5c); details by Claude |
| 2026-12-22 | Depth in the scene: a very thin dashed line with small figures at its right end replaces the large figures. Still on the screen, at the exact depth of the dig | ✅ user request; position by Claude |
| 2026-12-22 | The Spend best button plays the same round as Auto Spend best: also Core Shards, ale, Elevator and Bofrik when cheap, short scout | ✅ user request |
| 2026-12-22 | Guardians every 100 m and ten relics (idea B of §5c); relics derived from the deepest point, so old saves receive those already passed; the crew's names left Records to make room for the shelf (they are in the Tavern) | ✅ user request; design by Claude |
| 2026-12-22 | Scene watchdog: after a long idle the scene sometimes stayed still while the game went on. Cause not reproduced (likely SpriteKit not resuming its display link); the app now restarts the view when the popover appears and whenever frames stop for 0.8 s | ✅ user report; fix by Claude |
| 2026-12-22 | Release **1.1.0**, not 1.0.1: it adds features, and its saves (v8) do not open in 1.0.0 | ✅ user request |
| 2026-12-22 | Development builds play their own game in `MacMiner Dev`, copied once from the real one: two instances were writing the same save | ✅ user request |
| 2026-12-22 | A night of free work to make the game "epic, with character, a discreet daily companion": tunnels, tool roads, oaths, Pip, journal and lost pages, visitors, a mine that breathes (§5d); save v9. No sounds, no daily rewards, no streaks, Rebirth still manual | ✅ user request; plan approved ("Procedi"), details by Claude |
| 2026-12-22 | Nine plumages for Pip after the user's sheet of birds | ✅ user request ("idee per pip") |
| 2026-12-22 | Guardian gifts, crew orders and weak spots (§5e) | ✅ user request ("features useful for the progression, not filler"); design by Claude, numbers decided in simulation |
| 2026-12-22 | Dynamite explodes in pixel-art particles like a fallen guardian, no more BOOM | ✅ user request |
| 2026-12-22 | Scene 40% cheaper for the processor: baked blurs, cached tilt-shift mask, lights every other frame | ✅ user request ("optimize everything") |
| 2026-12-22 | Buttons over the scene at the sides, and a test on the width of the Shop rows, which a chip too many could widen together with the popover | ✅ user request ("always check layout and alignment") |
| 2026-12-22 | README with emoji and a jolly tone, manual with every addition | ✅ user request |
| 2026-12-23 | Review of the progression over 45 days: Ancestral Pick compounds, The Old Way +50 m per seal, five relics from 1,200 to 2,000 m (§5) | ✅ user request; changes by Claude, from simulations |
| 2026-12-23 | The open window costs half as much processor time: 16% to 9% at 60 frames, 7.6% after the engine reads its state without copies | ✅ user request ("si ottimizza") |
| 2026-12-23 | All ten proposals for the long run (§5f): gift pairs, masteries, trades, ancients, letters and maps, Museum, feats and ranks, special shafts, foreman, two mountains; save v10 | ✅ user request; design by Claude, numbers decided in simulation |
| 2026-12-23 | Records is now the Museum; Guild Hall, Core Shards and Museum have parts at the top of their panel | ✅ design by Claude, inside the request to check layout and navigation |
| 2026-12-23 | Release **1.2.0**: only new features, and its saves (v10) do not open in 1.1.0 | ✅ user request |
| 2026-12-23 | Prototype: the mine around the notch, off by default. Closed, Brunilda and Pip on its sides; with the pointer on it, the live scene. A strip on the desktop was dropped. Cost of the closed notch: app 0.1%, WindowServer about 2% while Brunilda works; open, about 9% of processor time like the window | ✅ user idea ("giocare con il notch") and go-ahead for the prototype; design by Claude |
| 2026-12-23 | In the notch Pip is the messenger: a parcel (shift over, Maggra back) or a question sign (a choice), a gem after a good find; packs open from the notch; a counter beside it, depth by default. Brunilda moved five times too slowly there (one stroke stretched over a whole sequence): now short gestures at the pace of the mine, then long pauses | ✅ user report and request ("give Pip a practical sense"); design by Claude |
| 2026-12-23 | The two sides of the notch have the same width. Brunilda's gets a corner of the mine: a cart that fills with the layer and takes a lump after her strokes, a pit prop with a lantern, chips where the pickaxe lands | ✅ user request; design by Claude |
| 2026-12-23 | Release **1.3.0**: the mine around the notch, still off by default. Saves stay at v10, so 1.2.0 opens them | ✅ user request |
| 2026-12-23 | The notch is no copy of the window: answering choices there is dropped, and it opens on the crew's den in place of the live mine. Added the little scenes and the lantern as the timer of the work shift (§5g) | ✅ user request ("I don't want a clone of the popup", "implement everything"); design by Claude |
| 2026-12-23 | Company that remembers (§5h): a lamp that calls a few times a day, stories by the fire, a drawn page for each day, a den that keeps things, four feasts; save v11 | ✅ user request ("implement everything"); design by Claude |
| 2026-12-23 | Release **1.4.0**: the den, the little scenes, the quieter lamp, stories, day pages, keepsakes and feasts. Its saves (v11) do not open in 1.3.0 | ✅ user request |
| 2026-12-23 | Manual and README images brought up to 1.4.0: the notch, the den, stories and day pages have their own chapters; previews no longer follow the date they are taken on | ✅ user request |
| 2026-12-23 | The scene no longer stutters with the Settings open: the panel asked macOS about the login item at every redraw, about 41 ms each time, twice a second and at every click (48 frames a second with 6 clicks a second, now 60). It is asked when the Settings open, away from the main thread; the window bench now measures stalls | ✅ user report |
| 2026-12-23 | Release **1.4.1**: only the fix for the stutter with the Settings open. Saves stay at v11 | ✅ user request |
| 2026-12-23 | The first ten minutes (§5i): the mine opens by itself on the first launch, features open one at a time, the crew says the next step. First fork from 50 to 80 m in the first shaft only, crew orders from 30 to 120 m | ✅ user request ("the first ten minutes"); design by Claude |
| 2026-12-23 | Release **1.5.0**: the first ten minutes. Saves stay at v11, so 1.4 opens them | ✅ user request |
| 2026-12-24 | "Welcome back" adds up every absence since the last look. A sleeping Mac wakes up by itself every quarter of an hour, and each wake replaced the report before it: after a night the card told only the last two minutes, "+0". The work was never lost, only its report. With no layer broken the card says how far the layer is, and shorter naps say nothing | ✅ user report |
| 2026-12-24 | The mine is endless without a Rebirth too: the lode and the Guild stakes (§5j). The pace of the whole late game changes, and content above 2,500 m comes three to six times as soon. Save v12 | ✅ user request ("it should be an infinite progression even without a Rebirth"); design and numbers by Claude, from simulations |
| 2026-12-24 | A contract pays at least an average find in gems: a crew with 3 million was still paid about twenty. Day 1 stays at 413 m, day 30 within 5% of what it was | ✅ found in a check of the game, asked by the user; design by Claude |
| 2026-12-24 | Release **1.6.0**: the endless mine and the report of a whole night. Its saves (v12) do not open in 1.5 | ✅ user request |

## 11. Notes

- A menu bar app is always running: every timer must be justified. No rendering with the popover closed.
- Gems visible in advance in the blocks below the miner are the main source of "just one more minute". Keep them.
- The Lantern ties balance and graphics together (more levels, more light): look for other upgrades with a visual effect (Pickaxe → material, Miners → helpers).
- In the preview the numbers are sped up to show gems, unlocks and biome changes within a few seconds. In the real app the first layer takes ~10 s: the slow start is deliberate.
- Damage remains continuous. In a base cycle of 6.4 seconds, Brunilda strikes five times, Durgo four, Ilsa eight in pairs and Bofrik three. Crew upgrades speed up the cycle by up to 24% so the poses stay readable at high DPS.
- Gems in blocks are deterministic (hash of the seed), so the scene shows them before the block breaks.
- Possible next steps: "Rebirth from the Core" prestige at 1000 m, milestones, notarization.
