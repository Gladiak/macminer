<p align="center">
  <img src="docs/screenshots/icon.png" width="160" alt="MacMiner icon: a dwarf with a raised pickaxe in front of a gem">
</p>

<h1 align="center">MacMiner</h1>

<p align="center">
  <b>⛏️ A dwarven mine in your Mac's menu bar.</b><br>
  A native macOS idle game in HD-2D pixel art. No sounds, no hurry, one canary. 🐤
</p>

<p align="center">
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-1f1f1f?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI + SpriteKit" src="https://img.shields.io/badge/SwiftUI-SpriteKit-0A84FF">
</p>

---

You have meetings. They have pickaxes. 🍺

Next to the clock sits a dwarf showing the **pixels per second** your crew is producing. One click opens the mine: four dwarves dig layer after layer, ever deeper, even when you're not looking and even when the app is closed. They don't need you. They're just happier when you drop by.

Open it, buy an upgrade, choose a gift, pet the canary, close it. A visit lasts thirty seconds, and your boss will think you were checking the time.

<p align="center">
  <img src="docs/screenshots/popover-shop.png" width="368" alt="The MacMiner popover: the mine scene in the Crystal Caverns and the upgrade Shop">
</p>

## ⛏️ How to play

The essentials are below. The [player's manual](MANUAL.md) has every feature, number and tip, for those who read manuals. (Dwarves don't. It shows.)

- ⛏️ **Dig.** The crew breaks one layer at a time, and every layer yields **pixels**. Deeper layers are harder and worth more. While you watch, **weak spots** glitter in the rock: hit them in a row and the crew will pretend it was their idea.
- 💎 **Find gems.** Any block can hide a gem, from Quartz to Diamond. Gems show up embedded in the rock before the crew gets there. Every now and then a **gem vein** opens up and triples the odds for a few seconds.
- 🛒 **Upgrade.** Pixels pay for the digging tools (Pickaxe, Crew, Minecart, Drill). Gems pay for the specials (Lantern, Dynamite, Geologist, Elevator). Every Shop row shows what changes, before → after, and how much more it yields. The **Best buy** tag marks the best purchase.
- 📈 **Hit milestones.** Every 25 levels an upgrade's effect doubles and the pickaxe moves to a new material, from Wood to Obsidian. At level 50 a tool takes one of two **roads**.
- 📣 **Give orders.** Dig, Haul, Prospect or Steady: tell the crew where to put its strength. They will obey, muttering.
- 📜 **Complete contracts.** The Guild always offers three goals that take a few minutes, such as "Reach 150 m", "Find 6 gems" or "Land 20 pickaxe hits". The reward is gems and pixels.
- 🍺 **The Tavern.** Train the four dwarves with pixels: each one has an ability that grows level after level (more swings, heavier blows, better gems, longer shifts while you're away). Hire Odo the Lamplighter from 300 m, and stand the crew a round of ale to double pixels for half an hour. This is called management.
- 🔥 **The Forge.** Hire Grenna the Smith and she inlays your gems in the pickaxe: every type gives its own bonus (Quartz swings, Ruby damage, Sapphire critical hits, Emerald more gems, Amethyst richer gems, Diamond a bit of everything). Gems found unlock higher grades, and a better pickaxe opens more sockets, up to six.
- 🏕️ **Expeditions.** From 450 m Maggra the Scout sets out for 1, 4 or 8 hours, even with your Mac off, and comes back with rare gems for the collection and the Forge.
- ♻️ **Rebirth.** From 500 m the Guild Hall lets you open a new shaft: the run starts over in exchange for **Core Shards**. Every shard ever earned adds +5% to pixels and gems for good, and shards buy permanent bonuses on the shard tree. Feeling brave? Swear an **oath** first: no dynamite, no ale, or worse.
- 👹 **Face the guardians.** Every 100 m a troll, a golem, a wyrm or a warden blocks the shaft. It won't move and it won't discuss it. When it falls you choose **one gift out of three**, for the rest of the run: sixteen gifts, and some get along suspiciously well. The first time, it may also leave one of fifteen **relics**, which change a rule of the game for good.
- 🗺️ **Choose the tunnel.** At every biome border the shaft forks: more gems, softer rock, a cellar full of mushrooms. Each tunnel gives something and takes something.
- 🐤 **Meet Pip.** Every mine needs a canary. Yours gets fonder of you every day, wears nine plumages and contributes nothing to production. Nobody dares to bring it up.
- 📖 **Read the journal.** The dwarves write down their days. And somebody who dug here before you left 24 **lost pages** on the way to the bottom.
- ⏲️ **Work in shifts.** Start a shift of 25 or 50 minutes and the dwarf's beard becomes its timer. At the end the crew has rare gems for you; stopping early costs nothing.
- 👀 **Made to glance at.** The dwarf in the menu bar fills his gem beard as the layer breaks, and his helmet lamp lights up when something waits for you: a contract, a shift, Maggra, a Rebirth or a choice. Open the popover and a small card tells you what happened since you last looked; **Spend best** claims the contracts and buys the best upgrades, training and inlays in one click. Turn on **Auto Spend best** in the Settings and the crew does all of it by itself while the popover is closed, expeditions included; the Rebirth and the choices wait for you.
- 🌙 **Come back whenever.** Offline progress is calculated when you return, up to 8 hours plus 2 for every Elevator level. No streaks, no daily rewards, no guilt. The dwarves have enough of that on their own.

<p align="center">
  <img src="docs/screenshots/popover-gift.png" width="300" alt="A guardian's gifts: three to choose from, each with its effect">
  &nbsp;
  <img src="docs/screenshots/popover-journal.png" width="300" alt="The journal: the first of the lost pages, signed by the clerk of the Ninth Company">
  &nbsp;
  <img src="docs/screenshots/popover-contracts.png" width="300" alt="Contracts tab: three Guild goals with progress bars and rewards">
  &nbsp;
  <img src="docs/screenshots/popover-village.png" width="300" alt="Village tab: one small diorama for each of the seven buildings">
  &nbsp;
  <img src="docs/screenshots/popover-tavern.png" width="300" alt="Tavern: the four dwarves with their training levels, the specialists to hire and the Round of ale">
  &nbsp;
  <img src="docs/screenshots/popover-forge.png" width="300" alt="Forge: six pickaxe sockets and the six gem types with their grades">
  &nbsp;
  <img src="docs/screenshots/popover-expeditions.png" width="300" alt="Expeditions: Maggra on a Deep survey, back in an hour and a half">
</p>

## 🏔️ The mine

MacMiner draws its pixel art in Swift. Each biome has its own rock faces, ledges and lighting. Roots give way to timber supports, crystal clusters, lava streams and gold inlays. Beyond 2,000 meters the biomes repeat with new colors. The light follows your clock, from a rosy dawn to a blue night, and dynamite leaves smoke, rubble and no eyebrows.

<p align="center">
  <img src="docs/screenshots/scene-topsoil.png" width="32%" alt="Topsoil with roots and grassy ledges">
  <img src="docs/screenshots/scene-bedrock.png" width="32%" alt="Bedrock with timber supports and ore veins">
  <img src="docs/screenshots/scene-crystal-caverns.png" width="32%" alt="Crystal Caverns lit by cyan and violet crystals">
</p>
<p align="center">
  <img src="docs/screenshots/scene-magma-seams.png" width="32%" alt="Magma Seams with glowing lava flows">
  <img src="docs/screenshots/scene-ancient-core.png" width="32%" alt="Ancient Core with gilded pillars and runes">
  <img src="docs/screenshots/scene-guardian.png" width="32%" alt="The crew fighting the Lava Wyrm at 500 m, with a weak spot shining on it">
</p>

Each dwarf shifts their weight, swings and recovers at a different pace. Watch for Ilsa’s quick second strike and Bofrik’s slow wind-up.

| Dwarf              | Role        | Joins        | Known for |
| ------------------ | ----------- | ------------ | --------- |
| Brunilda Ironbeard | Dig Boss    | right away   | having planned it all along |
| Durgo Darkhammer   | Rockbreaker | Crew Lv 1    | apologizing to trolls, then hitting them again |
| Ilsa Goldeye       | Gem Seeker  | Crew Lv 4    | talking to sapphires |
| Bofrik Whitestone  | Veteran     | Crew Lv 10   | the good old days, all of them |
| Pip                | Canary      | was already here | sitting |

## ✨ Features

- **Native and lightweight.** Swift 6, AppKit, SwiftUI and SpriteKit. With the popover closed the scene is paused and the menu bar updates once per second.
- **Your choice of menu bar:** pixels per second, gems and depth in any combination, or the icon alone.
- **Three graphics quality levels:** High, Balanced and Saver, for your battery.
- **Portable saves.** You can export and import your game as a `.json` file, for example to move it to another Mac. Every file has a checksum, and importing first backs up the game in progress.
- **Optional notifications** for rare gems, without sounds.
- **Optional launch at login.**
- **Limitless numbers.** A dedicated numeric type holds values far beyond the limits of `Double`, for a game that can go on forever.

## 📦 Installation

**Download** (Apple silicon, macOS 15 or later): get the zip from the [latest release](https://github.com/Gladiak/macminer/releases/latest), unzip it and move `MacMiner.app` to `/Applications`. The app is not notarized, so macOS blocks the first launch: open **System Settings › Privacy & Security** and choose **Open Anyway**.

**Build it yourself:** you need macOS 15 or later and Xcode 16 or later, for Swift 6.

```bash
git clone https://github.com/Gladiak/macminer.git MacMiner
cd MacMiner
scripts/build-app.sh
open build/MacMiner.app
```

To keep it, copy `build/MacMiner.app` to `/Applications`.

The save file lives in `~/Library/Application Support/MacMiner/`.

## 🛠️ Development

```bash
swift build      # debug build
swift test       # balance, a month of simulated play, saves, layout
```

- `Sources/MacMinerCore` contains the game engine, in pure, tested Swift.
- `Sources/MacMiner` contains the app: menu bar, popover and scene.
- Version, bundle id and signing are set in [`config/app.env`](config/app.env).
- Project conventions are in [`AGENTS.md`](AGENTS.md). Design decisions, with their reasons, are in [`workbook.md`](workbook.md).

The screenshots on this page are generated by the app itself:

```bash
.build/debug/MacMiner --snapshot docs/screenshots/popover-shop.png --popover --with-scene --tab shop --depth 230 --pickaxe 12 --squad 10 --gems 9 --pixels 40000
.build/debug/MacMiner --snapshot docs/screenshots/popover-gift.png --popover --with-scene --tab shop --depth 340 --pickaxe 48 --squad 20 --gems 60 --pixels 900000000 --best 640 --gifts snowball,trophyWall --card gift
.build/debug/MacMiner --snapshot docs/screenshots/popover-journal.png --popover --with-scene --tab stats --village journal --journal --depth 620 --pickaxe 80 --squad 14 --plumage robin --bond 40
.build/debug/MacMiner --snapshot docs/screenshots/popover-village.png --popover --with-scene --tab stats --depth 520 --pickaxe 50 --squad 12 --gems 40 --pixels 90000 --shards 12 --lifetime-shards 30 --rebirths 1 --dwarves 14,12,9,3 --hired --inlays ruby:2 --expedition night:9000
.build/debug/MacMiner --snapshot docs/screenshots/popover-tavern.png --popover --with-scene --tab stats --village tavern --depth 340 --pickaxe 40 --squad 12 --gems 40 --pixels 3000000 --dwarves 8,6,3,2 --ale 312
.build/debug/MacMiner --snapshot docs/screenshots/popover-forge.png --popover --with-scene --tab stats --village forge --depth 420 --pickaxe 80 --squad 14 --gems 2400 --hired --found 200 --inlays quartz:3,ruby:2,sapphire:2
.build/debug/MacMiner --snapshot docs/screenshots/popover-expeditions.png --popover --with-scene --tab stats --village expeditions --depth 480 --pickaxe 80 --squad 12 --gems 900 --hired --found 160 --expedition deep:5400
.build/debug/MacMiner --snapshot docs/screenshots/popover-contracts.png --popover --with-scene --tab contracts --depth 140 --pickaxe 9 --squad 6 --gems 5 --pixels 9000
.build/debug/MacMiner --snapshot docs/screenshots/scene-guardian.png --depth 500 --pickaxe 75 --squad 10 --weak-spot 4
.build/debug/MacMiner --snapshot docs/screenshots/scene-topsoil.png --depth 36 --pickaxe 0 --squad 1
.build/debug/MacMiner --snapshot docs/screenshots/scene-crystal-caverns.png --depth 230 --pickaxe 50 --squad 10
.build/debug/MacMiner --snapshot docs/screenshots/scene-magma-seams.png --depth 520 --pickaxe 75 --squad 10
.build/debug/MacMiner --snapshot docs/screenshots/scene-bedrock.png --depth 124 --pickaxe 9 --squad 10
.build/debug/MacMiner --snapshot docs/screenshots/scene-ancient-core.png --depth 1240 --pickaxe 100 --squad 10
```

## 💡 Inspiration

MacMiner borrows the idea of depth as progression from *Pixel Miner* (Pebble, 2015). Graphics, characters, mechanics and code are original.
