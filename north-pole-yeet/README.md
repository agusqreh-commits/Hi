# North Pole Yeet!

A Christmas throwing simulator for Roblox, built from the *North Pole Yeet Roblox Pack* design document. Grab festive throwables, charge your throw on a glowing launch pad, and yeet them through bullseye rings, into chimneys and at the Holiday Yeti for combo payouts.

Open `NorthPoleYeet.rbxl` in Roblox Studio and press Play. To rebuild it from source, run `./build.sh` (needs [Rojo](https://rojo.space) 7+).

## Gameplay

- **Throwing:** stand on a THROW pad. Hold click, **F**, R2 or the on-screen **THROW!** button, then release. The needle swings across the power bar. Releasing in the gold Sweet Spot gives a **Perfect Yeet** (1.5× distance and coins, rainbow trail). Aim with the camera: the dotted arc shows the path. Press **E** to cycle your unlocked throwables.
- **Scoring:** coins come from distance plus target bonuses. That total is multiplied by the ring combo, your coin multipliers, the throwable's multiplier, the zone's multiplier and the Perfect bonus. Targets:
  - Rings multiply the combo (×2 / ×3 / ×5).
  - Chimneys, bullseyes, snowmen, conveyor presents, icebergs, gumdrops, sky islands, balloons, stars, planets and the Sleigh Chute add bonus coins. Most of the later targets also add to the combo.
  - The Yeti has a shared HP bar. Defeating it pays a coin piñata to the whole server. Hitting it with the Golden Sleigh starts a 2× **Server Cheer Burst**.
- **Upgrades:** Throw Power, Grip Strength (unlocks heavier throwables), Sweet Spot width and Coin Multiplier.
- **Throwables:** Snowball, Present, Candy Cane, Bauble, Gingerbread Man, Golden Sleigh, Lollipop, Snow Globe and Star Comet. Each has its own physics and perk.
- **Pets:** every zone has its own egg (Holiday, Toy, Frost, Candy, Cloud and Cosmic) with 4–6 pets from Common up to Epic, Legendary and one Mythic (the Starlight Reindeer, 0.05%). Your best pets are equipped automatically and boost throw power and coins. Epic-or-better hatches are announced to the whole server.
- **Zones** (portals lead to the previous and next zone; the ZONES tab reaches all of them):
  - Cozy Toy Village (starter).
  - Santa's Toy Workshop: 5,000 coins or a 200m throw.
  - Aurora Glacier Peak: 35,000 coins or a 500m throw.
  - Candy Cane Forest: 150K coins or an 800m throw.
  - Snowglobe Sky Islands (lower gravity): 600K coins or a 1,100m throw.
  - Starlight Galaxy (low gravity): 2.5M coins or a 1,500m throw.
  - Rebirth resets your progress for a permanent +50% boost.
- **Rewards:** a 7-day login streak, playtime gifts during each session, a Lucky Wheel (a free spin every 15 minutes plus earned spins) with timed 2x Coins, 2x Power and Lucky Hatch boosts, and one-time coin rewards for distance milestones.
- **Quests:** Santa Coach gives three daily quests.

## Testing without clicking around

- **Automatic self-test:** press Play in Studio and, after about 20 seconds, the Output window prints a `[SelfTest]` report. It throws every throwable from every launch pad, plus a fully upgraded Golden Sleigh, using the real projectile code. Each throw is checked for flying the predicted distance, landing, and stopping, and anything it hit first is named. The report also checks every zone's pad, spawn ground, rings, targets, prompts and portals, and that ground covers the whole runway. Copy the report and send it to report bugs. To turn it off, set the Workspace attribute `SkipSelfTest` to `true`.
- **QA tour:** in Studio, press **▶ QA TOUR** (bottom-left). The camera flies through 27 key spots across all six zones and plays the throw effects. It then opens every shop tab and plays an egg hatch (a free demo). At the end it shows the self-test report in a copyable box. Start a screen recording first (Win+Alt+R) to capture everything in one video.
- **Offline self-test:** `lune run tools/selftest/selftest.luau src` runs the same zone checks and throws without Studio, in about 10 seconds. It builds the real world and flies every throw as an arc against the solid parts, so it catches throws that get blocked or hit the roof. It doesn't simulate bounces or rolling. It exits with code 1 if anything fails.
- **Preview renderer:** `tools/preview/` renders the models and zones in a browser, without Studio. See its README.

## Project layout

```text
default.project.json        Rojo manifest
assets/ShopGui.rbxm         Tabbed Shop UI ScreenGui (free kit by BlaineCreates)
assets/EggKit.rbxm          Sounds, particle bursts and rarity gradients from the Fake an Egg place
src/shared/                 Config (all balancing), Formulas, Remotes, ModelFactory (procedural models)
src/server/                 Main, WorldBuilder (zones 1-3), ExpansionZones (zones 4-6), WorldTypes, DataManager, ThrowService, ShopService, RewardsService, QuestService, BossService, SelfTest
tools/preview/              Browser renderer for models and zones (Lune + three.js)
tools/selftest/             Offline self-test (Lune)
tools/lib/                  Builds the world under Lune for both tools
src/client/                 ClientController, HUD, VFX, ShopClient, EggHatch, PetFollower, Environment, ClientState, RewardsUI, QATour
src/shop/ShopConfig.luau    Shop kit config: Upgrades / Throwables / Pets / Zones tabs
```

All models, NPCs and maps are built from Parts when the server starts, so the game has no mesh uploads. The only asset IDs are the sounds and particle textures that come with the Egg Kit.

## Notes

- Progress saves with DataStoreService. Enable *Studio Access to API Services* to test saving in Studio. Without it, the game runs with in-memory data.
- Balancing lives in `src/shared/Config.luau`.
- The shop kit's GamePass prompt path is not used: every item is bought with Jingle Coins on the server.
