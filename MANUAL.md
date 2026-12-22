# MacMiner: player's manual

MacMiner is an idle game that lives in your Mac's menu bar. Four dwarves dig a mine while you work. You open it now and then, collect, decide what to buy next, and close it. A visit lasts thirty seconds, and nothing is lost if you stay away.

- [Your first five minutes](#your-first-five-minutes)
- [The menu bar](#the-menu-bar)
- [The mine](#the-mine)
- [The Shop](#the-shop)
- [Guardians and relics](#guardians-and-relics)
- [Work shifts](#work-shifts)
- [Guild Contracts](#guild-contracts)
- [The Village](#the-village): [Tavern](#tavern), [Forge](#forge), [Expeditions](#expeditions), [Guild Hall and Rebirth](#guild-hall-and-rebirth), [Core Shards](#core-shards), [Records](#records)
- [Spend best and Auto Spend best](#spend-best-and-auto-spend-best)
- [While you are away](#while-you-are-away)
- [Settings and saves](#settings-and-saves)
- [Tips](#tips)
- [Questions](#questions)

## Your first five minutes

1. Click the dwarf in the menu bar. The mine opens and the crew is already digging.
2. Wait a few seconds for the first **pixels**, then buy a **Pickaxe** level in the Shop.
3. Keep buying the upgrade marked **Best buy**, or press **Spend best** to let the game do it.
4. When a gem turns up, spend it on the **Lantern**: more gems will follow.
5. Open **Contracts** and claim what is complete. Then close the window and go back to work.

<p align="center">
  <img src="docs/screenshots/popover-shop.png" width="320" alt="The mine and the Shop">
</p>

## The menu bar

The icon tells you two things without opening the game:

- **The beard** is a gem that fills up as the crew breaks the current layer. Early on layers break too fast to follow, so it stays full until a layer takes 10 seconds or more. During a [work shift](#work-shifts) it is the timer of the shift.
- **The helmet lamp** lights up orange when something waits for you: a finished contract or work shift, Maggra back from an expedition, or a Rebirth.

Next to it you can show pixels per second, your gems (◆) and the depth in meters, in any combination: choose in **Settings › Menu bar**.

Left click opens the mine. Right click opens a menu to start or end a work shift, pause, export or import your save, and quit.

## The mine

The crew breaks one layer after another, and every layer is one meter. The deeper you go, the harder the layers (+4.5% per meter) and the more pixels they give.

- **The dashed line** marks how deep the crew has got, with the meters at its right end.
- **Click the scene** to land an extra hit. It is worth a quarter of a second of digging, or one pickaxe hit if that is more.
- **Gems** hide in the blocks. You can see them in the rock before the crew reaches them.
- **Gem veins** open every 8 to 15 minutes and triple the chance of gems for 30 seconds.

### The two currencies

| Currency | Comes from | Pays for |
| --- | --- | --- |
| **Pixels** | every layer, contracts | Pickaxe, Crew, Minecart, Drill, dwarf training, specialists, ale |
| **Gems** | blocks, contracts, expeditions | Lantern, Dynamite, Geologist, Elevator, Forge inlays |

### Gem types

A find is worth more gems the rarer it is, plus 1% for every meter of depth. The game also counts how many of each type you have ever found: that collection is what the Forge needs.

| Gem | Base value | Found from |
| --- | --- | --- |
| Quartz | 1 | the surface |
| Ruby | 2 | the surface |
| Sapphire | 3 | 50 m |
| Emerald | 5 | 200 m |
| Amethyst | 8 | 200 m |
| Diamond | 25 | 500 m |

### Biomes

| Biome | From |
| --- | --- |
| Topsoil | 0 m |
| Bedrock | 50 m |
| Crystal Caverns | 200 m |
| Magma Seams | 500 m |
| Ancient Core | 1,000 m |

Beyond 2,000 m the biomes come back in new colors.

## Guardians and relics

Every 100 m a guardian blocks the shaft: a Stone Troll, a Crystal Golem, a Lava Wyrm or a Core Warden, depending on the biome. You can see it asleep in the rock a few meters before you reach it.

A guardian is as tough as **15 layers**, and pays pixels for all of them. The first one lasts about a minute, the one at 500 m over an hour. The crew beats it without you, but **your clicks count double** against it.

Every guardian leaves **2 rare gems**, in every run. The first time each of the first ten falls, it also leaves a **relic**, which stays with you for good:

| From | Relic | What changes |
| --- | --- | --- |
| 100 m | Troll's Knuckle | your clicks hit twice as hard |
| 200 m | Echo Crystal | gem veins last twice as long |
| 300 m | Miner's Horn | every new shaft starts with a round of ale |
| 400 m | Long Fuse | explosions count as hits for contracts |
| 500 m | Wyrm's Fang | explosions hit guardians three times as hard |
| 600 m | Brass Compass | one more gem from every expedition |
| 700 m | Hourglass | one more gem from every full shift |
| 800 m | Ember Tongs | emptying a socket gives all its gems back |
| 900 m | Crew Banner | the dwarves keep half their training in a Rebirth |
| 1,000 m | Heart of the Core | half of your gems survive a Rebirth |

They stand on a shelf in the Village, under **Records**. If you had already dug past a guardian when they arrived, its relic is yours.

## The Shop

| Upgrade | Paid in | What it does | Unlocks at |
| --- | --- | --- | --- |
| **Pickaxe** | pixels | more damage per hit | start |
| **Crew** | pixels | more swings per second; new dwarves join at Lv 1, 4 and 10 | start |
| **Minecart** | pixels | more pixels from every layer | start |
| **Lantern** | gems | higher gem chance, up to 20% per block | start |
| **Drill** | pixels | multiplies the damage | 100 m |
| **Dynamite** | gems | an explosion every 30 seconds | 200 m |
| **Geologist** | gems | gems are worth more, rare ones turn up more often | 350 m |
| **Elevator** | gems | +2 hours of digging while you are away | 500 m |

- **Every 25 levels** the effect of an upgrade doubles. The Pickaxe also changes material: Wood, Stone, Iron, Gold, Diamond, Obsidian. The Lantern and the Elevator have no doublings.
- **×1, ×10, MAX** choose how many levels a click buys.
- **Best buy** marks the purchase that raises your income most for its price, one for pixels and one for gems.
- A price you can't afford yet fills up like a bar as you save.

## Work shifts

A shift is a timer for your own work. Start one of **25 or 50 minutes** at the top of the Contracts tab, or by right clicking the icon, and go on with what you have to do. The beard in the menu bar fills as time passes. When it ends the lamp lights up and the crew has a pack of rare gems for you: **2 for 25 minutes, 4 for 50**, Sapphire or better, valued at the deepest point you have ever reached.

- **Nothing is lost.** You can open the game as often as you like. If you end a shift early you keep what it has earned so far: one gem every 12 and a half minutes.
- With **Notifications** on, a silent one tells you when the shift is over.
- Pausing the game pauses the shift. Time with the Mac asleep counts.
- Records shows your full shifts and the time spent on them.

## Guild Contracts

Three short goals are always open: break layers, reach a depth, find gems, buy levels, or land hits by clicking the scene. They are sized to take a few minutes at your current speed. Claim a finished one and a new one arrives right away.

Each contract pays gems and some seconds of your pixel production. Both grow with the number of contracts you have completed, up to 40.

## The Village

Each building has its own panel. The small buildings at the top jump from one to another, and an orange dot marks the ones with something for you. **‹ Village** (or ⌘[) goes back.

### Tavern

**Train the crew** with pixels. Each dwarf has an ability:

| Dwarf | Joins at | Ability | Best level |
| --- | --- | --- | --- |
| Brunilda Ironbeard | start | more swings for the whole crew, up to about +23% | 20 |
| Durgo Darkhammer | Crew Lv 1 | more damage, up to about +28% | 20 |
| Ilsa Goldeye | Crew Lv 4 | richer gems, up to about +55%, and more rare ones | 20 |
| Bofrik Whitestone | Crew Lv 10 | +1 hour away and +5% earnings away, per level | 10 |

**Hire specialists** once. They stay with you for good, even after a Rebirth:

| Specialist | From | Price | What you get |
| --- | --- | --- | --- |
| Grenna, the Smith | 150 m | 221K pixels | opens the Forge |
| Odo, the Lamplighter | 300 m | 163M pixels | +2% gem chance, gem veins last 50% longer |
| Maggra, the Scout | 450 m | 120B pixels | opens the Expeditions |

**Round of ale:** pay 12 minutes of income and pixels are doubled for 30 minutes. You can pour one every 2 hours. It only works while MacMiner is running, so don't order it just before you shut down your Mac.

### Forge

Grenna sets gems in your pickaxe. Your pickaxe has one socket, plus one for every material it has ever reached, up to six.

| Gem | Each grade gives |
| --- | --- |
| Quartz | +4% swings |
| Ruby | +5% damage |
| Sapphire | +1% chance of a critical hit (×5 damage) |
| Emerald | +0.4% gem chance |
| Amethyst | +8% gem value |
| Diamond | +4% damage and gem value |

- **To inlay a gem** you pay gems and you need a big enough collection: 5 finds of that type for the first grade, then 15, 45, 135 and so on. Finds are not used up. Grades of the same type add up across the whole pickaxe.
- **Emptying a socket** gives back half the gems you spent, or all of them with the Ember Tongs.
- Sockets and inlays survive a Rebirth.

### Expeditions

Maggra leaves for real hours, also with your Mac off, and comes back with rare gems only (Sapphire or better). They are valued at the deepest point you have ever reached.

| Expedition | Time | Rare gems |
| --- | --- | --- |
| Short scout | 1 hour | 3 |
| Deep survey | 4 hours | 10 |
| Night march | 8 hours | 18 |

Short trips bring more per hour, long ones suit a night or a workday. Her pack waits until you open it.

### Guild Hall and Rebirth

From **500 m** you can open a new shaft. The run starts over and you earn **Core Shards**: 22 at 500 m, 35 at 615 m, 53 at 750 m, 93 at 1,000 m.

| Starts over | Stays with you |
| --- | --- |
| depth, pixels, gems | Core Shards and everything bought with them |
| Shop levels | specialists |
| dwarf training | Forge sockets and inlays |
| active contracts | relics, gem collection and records |

Every shard you have ever earned adds **+5% to pixels and gems for good**, also after you spend it. The first run takes about 11 hours of digging to reach 500 m; the second gets there in about one.

The game asks for confirmation and saves a backup first.

### Core Shards

Spend shards on permanent bonuses:

| Bonus | Per level | Levels |
| --- | --- | --- |
| Ancestral Pick | +25% damage | no limit |
| Guild Discount | −5% upgrade costs | 10 |
| Head Start | Pickaxe, Crew and Minecart start 5 levels higher | 5 |
| Deep Lift | start 25 m deeper, at most half your record | 8 |
| Long Shifts | +2 hours while away | 6 |
| Lucky Lamps | +1% gem chance | 5 |
| Contract Ledger | +25% contract rewards | 8 |
| Fourth Contract | one more contract | 1 |

### Records

Your deepest point, your Rebirths, statistics, the shelf of relics and the gem collection. Click a relic to read what it does.

## Spend best and Auto Spend best

**Spend best**, in the Shop, plays a whole round in one click:

- claims contracts, opens Maggra's pack and the one of a finished shift;
- spends Core Shards, cheapest bonus first;
- hires specialists and buys the best upgrades, training and inlays you can afford;
- pours the ale when no purchase would pay back sooner, and saves up for it if needed;
- buys the Elevator and trains Bofrik when they are cheap;
- sends Maggra on the 1-hour expedition.

To choose Core Shards or a longer expedition yourself, do it before you press it.

**Auto Spend best**, in the Settings, plays the same round every 10 seconds **while the window is closed**. The only difference is the pack of a shift, which it leaves for you. It stops as soon as you open the window.

The **Rebirth and your work shifts are always yours**: the lamp lights up when one is ready.

## While you are away

- **Window closed, Mac on:** the game goes on as usual.
- **Mac asleep, or MacMiner not running:** the crew digs up to 8 hours, more with the Elevator, Long Shifts and Bofrik. You get a "Welcome back" report.
- **Expeditions** have no such limit.
- If the window was closed for more than 10 minutes, a card tells you what changed since you last looked.

## Settings and saves

- **Menu bar:** what to show next to the dwarf.
- **Graphics quality:** High, Balanced or Saver. The scene stops completely while the window is closed.
- **Auto Spend best**, **Launch at login**, **Notifications** (silent; an Emerald or better, Maggra's return, or the end of a shift).
- **Export and Import:** your game as a `.json` file, for example to move it to another Mac. Importing saves a backup of the current game first.
- **Backups:** opens the folder with the automatic copies.
- **Start over** resets everything, Core Shards included, after saving a backup.

The game saves every 30 seconds, when you close the window and when you quit.

## Tips

- **Push an upgrade over the next multiple of 25.** The doubling is worth far more than a normal level.
- **Buy the Lantern early.** Every other gem purchase comes sooner.
- **Click on guardians.** It is the moment when your clicks are worth the most.
- **Pour the ale at the start of a work session**, not at the end.
- **Spread your inlays.** The first grades of a type are cheap in both gems and finds; the fourth needs 135.
- **Send Maggra on the Night march in the evening** and on short scouts during the day.
- **When to do a Rebirth:** as soon as you like the first time. After that, wait until the shards on offer are about double all those you have earned, or until purchases take hours.
- **First shards:** Ancestral Pick and Guild Discount are cheap and help every run.

## Questions

**The crew has been at the same depth for a while.** Look down: it is probably on a guardian. The line above the bar tells you how long it will take.

**Can I lose anything by not playing?** No. There are no daily rewards and nothing expires. You only stop earning once the offline limit is reached.

**The beard in the menu bar is always full.** Your layers break in less than 10 seconds. It starts moving deeper down.

**A contract asks me to land hits.** Click the scene. Auto Spend best can't do this one for you, but with the Long Fuse the dynamite can.

**macOS says it can't open the app.** MacMiner is not notarized. Open **System Settings › Privacy & Security** and choose **Open Anyway**.

**Where is my save?** In `~/Library/Application Support/MacMiner/`.
