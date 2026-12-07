# Grand Hotel Heist

[![Publish to Roblox](https://github.com/Alexey-Stp/roblox-food-thief/actions/workflows/publish.yml/badge.svg)](https://github.com/Alexey-Stp/roblox-food-thief/actions/workflows/publish.yml)
[![Latest release](https://img.shields.io/github/v/release/Alexey-Stp/roblox-food-thief)](https://github.com/Alexey-Stp/roblox-food-thief/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

## What is it?

A co-op PvE heist game on Roblox, in English and Russian. Players sneak into the Grand Hotel, steal food from 3 floors of increasingly dangerous creatures, evade guards, and bring it back to their base to sell for money or store for points. Above it all floats the Sky Castle, with the Castle Keeper's quests.

**Every merge to `main` is a release.** GitHub Actions publishes it to Roblox in about a minute, and the next server you join runs it. See [Releases](#releases).

## Gameplay Loop

1. Enter the hotel → steal food from tables (press **E**)
2. Evade floor creatures (Wolves → Bears → Occultists) and **Hunter Guards** (blue-uniform NPCs). Creatures see you only in line of sight, or hear you within 12 studs; lose them behind a wall and they search where they last saw you
3. Fight back with the **Bat** (always in your backpack) — knock out guards and creatures (they respawn later). Creatures show a health bar and pay everyone who helped defeat them
4. Return to base → sell food at the Market Stall for Money
5. Store food in your personal **Fridge** (levels 1–10, saved between sessions) to boost its sell value before cashing out
6. Put a food item into the **Food Multiplier** at the base (press **E**) and come back a minute later to collect two
7. Open the **Lucky Prize Box** at the base for $5–50, once every 30 seconds
8. Give food to teammates (**F** key near a player) or drop it (**G** key) for coordination
9. At night: grab the **Flying Carpet** near the restaurant entrance to fly over walls (one carpet per player)
10. Watch the sky — **Airplanes** occasionally fly over and drop free food
11. Ride the glass **Sky Elevator** (behind the hotel) up to the **Sky Castle**: a Great Hall with healing food and a carpet chest, a library, a picture gallery, a throne room, and three towers with their own lifts and beacons. Knights, ghosts and bats roam it (see Castle creatures). Nobody can hurt other players in the castle. After your first ride, the purple **Sky Portal** next to the elevator takes you straight up, and the **Home** portal in the courtyard takes you back down
12. Scores, money, upgrades, fridge level and carried food persist between sessions via DataStore
13. **Christmas** 🎄: snow everywhere, a giant twinkling tree between the hotel and the base, presents to open (press **E**), snowmen, candy canes and a card from Pip the little cloud dragon
14. **Quests** 📜: a chain of quests (tracker on the left) that pay Money and Score: steal, sell, find the Sky Elevator behind the hotel, ride it up, meet the Castle Keeper, light the three tower beacons, find the lost library key, and **Clear the Castle** by defeating 5 castle creatures. Talk to the Keeper (press **E**) for a hint about your current quest
15. **Pip's letters** ✉: Pip the little cloud dragon hid 8 glowing letters around the world. Each letter's riddle leads to the next; press **L** to read the ones you found again
16. **Christmas Mystery** 🎄: six animals in red scarves each tell a clue about who leaves the presents under the big tree (see [Christmas Mystery](#christmas-mystery))

## Key Controls

| Key | Action |
|-----|--------|
| E | Pick up food / use lift / store food in fridge / use machines and chests / talk to the Castle Keeper |
| R (hold) | Upgrade your fridge (at a fridge) |
| F | Give equipped food to nearest player (≤12 studs) |
| G | Drop equipped food as world pickup |
| WASD + Space / Shift | Fly while the Flying Carpet is equipped |
| L | Open Pip's letters and, at Christmas, the 🎄 Mystery tab (or click the ✉ button under the clock) |
| Enter | Next line of a dialogue (or click **Next**) |
| E / R / T | Elevator buttons: each destination shown gets its own key |
| ⚙ EN / ⚙ RU button | Settings, right of the clock: play in English or Русский (Russian). Roblox's own menu (Esc → Settings → language) switches it too. The game starts in Russian when your Roblox language is Russian, and remembers your choice |

## Hotel Floors

| Floor | Creature   | Difficulty |
|-------|------------|------------|
| 1     | Wolves     | Easy       |
| 2     | Bears      | Medium     |
| 3     | Occultists | Hard       |

Two lifts join the floors (press **E** on the platform): the east lift runs between floors 1 and 2, the west lift between 2 and 3. Or take the stairs inside the hotel: along the north wall up to floor 2, along the south wall up to floor 3.

### Fighting creatures

- **Watch for the "!"**: before a creature attacks it stops, its eyes flare and a red **!** appears over its head. Step out of reach or behind a wall before it strikes and the attack misses.
- **A landed attack** costs HP (wolf 10, bear 15, occultist 20, knight 20, ghost or bat 5) and pushes you back, except a bat's. Wolves, bears, occultists and knights also knock **one** food item out of your hands: it lands behind you with its price intact, so you can pick it back up. A ghost steals one food item instead, and a bat takes none.
- **Hit first**: a bat hit stuns a creature for a moment and cancels a wind-up. Hitting a creature makes it come after you, food or not.
- **Rewards**: when a creature is defeated, everyone who hit it in the last 10 seconds gets the full reward (see Scoring). Only hits from inside the creature's own area count.
- **Safe spots**: creatures leave you alone next to Pip's letters and the Christmas Mystery's animals, and while a dialogue or a letter is open (a few seconds, at most once every 20 s). Hunter Guards respect the reading time too.

### Castle creatures

- **Knights** patrol the courtyard and the picture gallery. They are slow and tough, and they attack anyone, food or not. You can always walk away from one.
- **Ghosts** haunt the library. They float through walls. A ghost's hit **steals** one food item instead of knocking it out, and the ghost flies off with it: a 🍕 bobs over its head and it ignores everyone. Defeat it to get the food back: it drops where the ghost was, price intact.
- **Bats** circle outside the three towers. They are small and fast and attack anyone, but they don't knock you back.
- **Safe arrivals**: nothing attacks you right at the castle gate, the Sky Portal landing, the castle lift's Library stop or a tower door.

## Scoring & Economy

| Action                          | Reward                            |
|---------------------------------|-----------------------------------|
| Steal food item                 | +10 Score                         |
| Store food in fridge            | +25 Score (once per item)         |
| Sell food at stall              | +Money (varies by food type)      |
| Fridge Level N sell bonus       | ×(1 + 0.3×N) on sell price        |
| Collect air-dropped food        | No score bonus; sells at base price |
| Collect food from the Food Multiplier | +50 Score per item; sells at base price |
| Open the Lucky Prize Box        | +$5–50 (once every 30 s per player) |
| Buy Speed Boost                 | −100 Money: +2 WalkSpeed, up to 32 |
| Buy Jump Boost                  | −150 Money: +5 JumpPower, up to 80 |
| Open a Christmas present        | $20–60 or a Gingerbread / Candy Cane (one per player every 10 min) |
| Finish a quest step             | Money + Score (set per step in `Config.QUEST_REWARDS`) |
| Find one of Pip's letters       | +$15, +25 Score (first time only) |
| Hear a Christmas Mystery clue   | +$20, +25 Score (first time only) |
| Solve the Christmas Mystery     | +$500, +500 Score and a Gingerbread (once) |
| Open the Sky Castle carpet chest | +$50 and a Flying Carpet (once every 30 s per player) |
| Defeat a wolf / bear / occultist | +$10 / $20 / $35 and +5 / 10 / 15 Score, for everyone who hit it in the last 10 s |
| Defeat a knight / ghost / bat   | +$40 / $25 / $5 and +20 / 10 / 3 Score, for everyone who hit it in the last 10 s |

You can carry at most 25 food items. The shop won't charge you once you're at the speed / jump cap (`Config.MAX_WALK_SPEED` = 32, twice normal speed / `MAX_JUMP_POWER` = 80, a jump of about 16 studs, so the 25-stud floors still need the stairs). Saves from the old 500 cap load at the new cap. Food from the **Food Multiplier** can't be multiplied again.

## Development Setup

**Prerequisites:** Roblox Studio with the [Rojo](https://rojo.space) plugin, and Rojo 7.x. On Windows the repo root has `rojo.exe` (7.6.1, as in `aftman.toml`); CI builds with 7.4.4.

```bash
./rojo.exe serve default.project.json               # live-sync into Studio
./rojo.exe build default.project.json -o game.rbxl  # build a place file
```

In Studio, open the Rojo plugin, click **Connect**, then press **Play**.

Before opening a pull request, run what CI runs (LuaJIT with busted, Selene 0.27.1, StyLua 0.20.0):

```bash
busted                # tests, on a mock of the Roblox API (tests/mock/RobloxMock.lua)
selene src/           # lint; run `selene generate-roblox-std` once first
stylua --check src/   # format check (tabs); drop --check to fix
```

## Project Structure

```
src/
├── server/
│   ├── Main.server.lua             entry point — wires all modules
│   └── modules/
│       ├── Config.lua              all constants & food type definitions
│       ├── GameSystems.lua         leaderboard, money, DataStore persistence
│       ├── LanguageSystem.lua      the ⚙ language buttons (SetLanguage): validates, debounces, hands to GameSystems
│       ├── RestaurantBuilder.lua   hotel construction (floors, lifts, doors, staircases, parkour)
│       ├── FoodSystem.lua          food spawning & E-key pickup
│       ├── EnemyAI.lua             creature kinds: sight, search, telegraphed attacks, fliers, ghost theft, rewards
│       ├── BaseBuilder.lua         safe base: fridges, shop, sell stand, Food Multiplier, Prize Box
│       ├── DayNight.lua            day/night cycle & lighting
│       ├── BatCombat.lua           server-validated bat: creatures, guards, castle crates, players (PvP on)
│       ├── FoodInventory.lua       food give & drop between players
│       ├── RefrigeratorSystem.lua  fridge levelling & sell-value bonus
│       ├── FlyingCarpet.lua        night carpet spawn + server flight validation
│       ├── AirplaneSystem.lua      fly-by airplane schedule + food drops
│       ├── HunterAI.lua            guard NPCs with pathfinding & catch logic
│       ├── ChestSystem.lua         loot chests + server-validated guns
│       ├── SkyCastle.lua           3-floor sky castle, towers, Sky Elevator, portals, gallery
│       ├── AmbientCreatures.lua    cosmetic dogs & cats
│       ├── WorldPopulation.lua     places imported buildings, spawns outdoor enemies
│       ├── ChristmasDecor.lua      seasonal tree, presents, snowmen, lights (Config.SEASONAL_THEME)
│       ├── ChristmasMystery.lua    the Christmas Mystery: messenger animals, clues, the Mystery Present
│       ├── MysteryModels.lua       builds the mystery's animals, present and sign
│       ├── QuestSystem.lua         Castle Keeper quest chain + Pip's hidden letters
│       ├── LiftUtil.lua            multi-stop glass elevator builder
│       ├── NpcUtil.lua             NPC helpers: fair damage, safe spots, line of sight, paths
│       ├── SkinUtil.lua            dresses creatures in skin models from ServerStorage.CreatureSkins
│       └── ToolUtil.lua            food-tool factory, IsFood checks, teleports
├── client/
│   ├── Effects.client.lua          hit flash, sparkle FX, bat hit sound
│   ├── CreatureFX.client.lua       creature wind-up "!", strike flash, hit sparks, a ghost's stolen 🍕 (local only)
│   ├── FlyingCarpetClient.client.lua  carpet flight input (WASD + Space/Shift)
│   ├── FridgeClient.client.lua     per-player fridge display, give/drop keys
│   ├── BaseEffects.client.lua      the Food Multiplier's pulsing status light (local only)
│   ├── Hud.client.lua              heads-up display + notification toasts
│   ├── HealthBar.client.lua        your own health bar at the bottom of the screen
│   ├── EventState.lua              hands the latest server update to every client script that listens
│   ├── BatClient / WeaponClient    bat swing & gun input
│   ├── AirplaneClient.client.lua   animates the fly-by airplane
│   ├── AmbientBirds.client.lua     cosmetic birds
│   ├── DayNightLighting.client.lua day/night colour blend
│   ├── DayNightUI.client.lua       day/night indicator
│   ├── ChristmasClient.client.lua  twinkling lights + falling snow (local only)
│   ├── Music.client.lua            quiet Christmas music for this player while the theme is on
│   ├── MusicPlayer.lua             the playlist: shuffled rounds, fades, skips a track that won't load
│   ├── QuestUI.client.lua          quest tracker, Keeper dialogue, quest-complete banner
│   ├── LetterUI.client.lua         Pip's letter popup, letters list (L key)
│   ├── MysteryPage.lua             the 🎄 Mystery tab: countdown, suspects board, clues found
│   ├── MysteryClient.client.lua    the mystery's local effects: animals' bob, Pip's finale, fireworks, gold star
│   ├── Localizer.client.lua        shows prompts, signs, tool names and NPC tags in the player's language
│   ├── RobloxLanguage.lua          follows the language picked in Roblox's own menu
│   └── SettingsUI.client.lua       ⚙ Settings button: English / Русский, Music On / Off
└── shared/
    ├── RemoteEvents.lua            centralised RemoteEvent definitions
    ├── BuildUtil.lua               part / label / block-art helpers (server + client)
    ├── Locale.lua                  translation helper: language choice, templates, plurals, story overlay
    ├── LocaleStamp.lua             stamps prompts, signs, tools and NPC tags with keys each client renders
    ├── MusicTracks.lua             the Christmas playlist (Roblox-licensed APM tracks) and its volume
    ├── MysteryRules.lua            the mystery's rules for server and client: sleeps left, next clue, suspects
    ├── StringsEn.lua               every UI string in English
    ├── StringsRu.lua               the same strings in Russian (same keys, same order)
    ├── StoryContent.lua            all story text and block-art pictures — edit to change the story
    └── StoryContentRu.lua          the story's Russian text (same ids, text fields only)

src/world/                  → Workspace: imported buildings and models (WorldPopulation places them)
src/assets/CreatureSkins/   → ServerStorage.CreatureSkins: one <kind>.rbxmx skin model per creature kind
src/materials/              → MaterialService: MaterialVariant textures that fill Config.SURFACES slots
tests/                      busted specs (spec/) and the Roblox mock they run on (mock/RobloxMock.lua)
```

## Releases

Every merge to `main` is a release, and about a minute later anyone can play it:

1. The [Publish to Roblox](.github/workflows/publish.yml) workflow builds the place with Rojo and publishes it through the Open Cloud API.
2. New servers run the new version straight away, so join a new server to play it. Servers already running keep the version they started with until they close; restarting the servers from Creator Hub moves everyone over at once.
3. The workflow records the release on GitHub: a [release](https://github.com/Alexey-Stp/roblox-food-thief/releases) tagged `v<N>`, where N is the Roblox place version, listing the pull requests merged since the previous one, and a deployment to the `roblox` environment (**Deployments** on the repo page).

Publishes never overlap, and a run whose commit is already behind `main` skips the upload, since the run for the newer commit publishes it; so an older build can't land after a newer one. Pull requests and pushes to other branches only run the checks: automatic publishing happens only on a merge. To roll back, revert the pull request on GitHub and merge the revert, which releases the old code as a new version.

A publish can also be started by hand (Actions → Publish to Roblox → **Run workflow**), and it makes a release too. It publishes the branch picked under **Use workflow from**, and there is only one live game, so pick `main` for a production publish.

## CI/CD

| Trigger           | Action                                          |
|-------------------|-------------------------------------------------|
| Merge to `main`, or **Run workflow** | Build, publish to Roblox through the Open Cloud API, create the GitHub release and deployment |
| Pull request to `main`, push to any other branch | Rojo build check + Selene lint + StyLua format + busted tests |

Required GitHub secrets for the publish pipeline (repository secrets; the `roblox` environment needs none of its own):

| Secret                | Description                                    |
|-----------------------|------------------------------------------------|
| `ROBLOX_API_KEY`      | API key with *Universe Place Management: write* |
| `ROBLOX_UNIVERSE_ID`  | Game ID (Studio → File → Game Settings)        |
| `ROBLOX_PLACE_ID`     | Place ID from the game URL on Roblox.com       |

## Adding a Food Type

1. Open [src/server/modules/Config.lua](src/server/modules/Config.lua)
2. Add an entry to the `FOOD_TYPES` table:

```lua
{
    name        = "Taco",
    color       = BrickColor.new("Bright orange"),
    size        = Vector3.new(2, 0.8, 1.5),
    texture     = "rbxassetid://YOUR_IMAGE_ID",  -- hotbar icon + picture on top
    sellPrice   = 18,
    rarity      = "Common",  -- "Common" | "Rare" | "Epic"
},
```

3. Give it a name in both languages, at the same place in [src/shared/StringsEn.lua](src/shared/StringsEn.lua) and [src/shared/StringsRu.lua](src/shared/StringsRu.lua):

```lua
["food.Taco"] = "Taco", -- StringsEn.lua
["food.Taco"] = "Тако", -- StringsRu.lua
```

Those two entries are all a new food needs (a spec fails if step 3 is missing).

**The picture.** `texture` is the food's hotbar icon and the picture on top of it in the world, so pick one of its own: in Studio, Toolbox → Images (or the Creator Store), a free icon with a transparent background. Use the *Image* id: a Decal's own id shows nothing. In Studio, put the decal on a part and copy the id from its `Texture`. The bat, guns and carpet icons are `Config.TOOL_ICONS`.

## Creature Skins & Textures

Creatures are built from blocks in code. To give a kind a real model, add a **skin**: any model you're allowed to use, such as a free model from the Creator Store or one you made with Studio's AI generator. Don't copy art from other games.

1. In Studio, insert the model into Workspace (Toolbox → Creator Store).
2. Delete every Script, LocalScript and ModuleScript inside it. A spec fails on any script in a skin file, because free models often hide code.
3. Rename the model to the creature kind: `wolf`, `bear`, `occultist`, `knight`, `ghost` or `bat`.
4. Right-click it → **Save to File…** → `src/assets/CreatureSkins/<kind>.rbxmx`, then delete it from Workspace. Rojo syncs the file into `ServerStorage.CreatureSkins`. A model you drop into that folder in Studio is removed by `rojo serve`, so the file is what counts.
5. Play. Each creature of that kind wears a copy, sized to its block body and standing on its feet. If it faces the wrong way, sits too low or looks too small, tune it in `Config.CREATURE_SKINS` (`yaw` in degrees, `lift` in studs, `scale` as a multiplier).

The hidden blocks stay underneath as the hitboxes, so bat and gun hits, the "!" warning and the health bar work as before. Skins don't animate. Delete the file to get the blocks back.

The occultist ships with a skin: `occultist.rbxmx` is a copy of the Ram Monster model from `src/world`, with its sounds removed (every occultist gets a copy). `CreatureSkins_spec` checks it.

**Textures.** The big world, hotel and castle surfaces use Roblox's 2022 materials, set in `Config.SURFACES`. Each slot also names a texture slot (`variant`). To give a surface your own texture:

1. In Studio, create a MaterialVariant under MaterialService (Material Generator, or a free texture from the Creator Store).
2. Set its **Name** to the slot's `variant` (for example `CastleWall`) and its **BaseMaterial** to the slot's `material` (for example Cobblestone).
3. Right-click it → **Save to File…** → `src/materials/<Name>.rbxmx`.

An empty slot shows the built-in material.

## Story & Quests

All story text lives in [src/shared/StoryContent.lua](src/shared/StoryContent.lua): the Castle Keeper's quest steps, his dialogue, Pip's 8 letters and the block-art pictures. Edit that file to change the story; a new quest step also needs its reward in `Config.QUEST_REWARDS` (a spec checks every step has one).

- A quest step is done when its `id` is saved in the player's story flags, so **never rename a released step or letter id**. New steps can be added anywhere in the chain.
- `trigger = { kind, id?, count?, unique? }` says what completes a step. The kinds are listed in `StoryContent.TRIGGER_KINDS`, and systems report them with `ToolUtil.questEvent`.
- Players can get ahead of the story: riding the Sky Elevator and finding the library key set story flags named in `StoryContent.FLAGS`, and a step's `doneIfFlag` completes it at once when it comes up. Beacons lit early count for "Light the Beacons" the same way.
- The Castle Keeper's hint for a step is the dialogue `hint_<step id>`. Steps without one get `keeper_idle`.
- Every letter has an `anchor`: the spot it lies at. `Main.server.lua` passes each built spot to `QuestSystem.registerLetters`.
- A letter with `requiresFlag` can't be read until the player has that story flag (the treasure room letter waits for the Shadow Knight); its `sealedText` is the toast shown until then.
- `StoryContent.CHILD_NAME` is the name the letters and the Christmas card are addressed to. The published place is public, so anyone who plays can read it. Its Russian forms (one per grammatical case) are in `StoryContentRu`, keyed by the name: renaming the child needs a row there too (a spec checks).
- The Russian story is [src/shared/StoryContentRu.lua](src/shared/StoryContentRu.lua): the same ids with Russian text. A changed or new English line needs its Russian line too; `StoryContent_spec` fails on a text field with no translation.

## Languages

The game is in English and Russian. Players switch with the ⚙ EN / ⚙ RU button right of the clock, or in Roblox's own menu (Esc → Settings) once Russian is turned on in Creator Hub; a player whose Roblox language is Russian starts in Russian.

- UI text lives in one file per language, [src/shared/StringsEn.lua](src/shared/StringsEn.lua) and [src/shared/StringsRu.lua](src/shared/StringsRu.lua), with the same keys in the same order (a spec checks). Server code sends keys (`ToolUtil.notify(RemoteEvents, player, "notify.sold", { n = 3, money = 40 })`), and prompts and signs are stamped with keys that each client shows in its own language.
- In Creator Hub → Localization, turn **Russian** on as a supported language, so Roblox's own menu (Esc → Settings) offers Русский; picking it there switches the game. Keep **Automatic Translation** off for this experience, so Roblox doesn't machine-translate on top of the hand-written Russian.

## Seasonal Theme

`Config.SEASONAL_THEME = "christmas"` turns on the Christmas decorations. Set it to `nil` after the holidays: the decorations, snow, presents and music disappear, and Gingerbread / Candy Cane already in players' saved inventories still load and sell.

While the theme is on, each player hears quiet Christmas music: a shuffled playlist of eight APM Music tracks, which Roblox licenses for every game. Each track fades in, and a track that won't load is skipped. The ⚙ Settings panel has a **Music On / Off** switch; it affects only that player and lasts until they leave. To swap a track, find another in Studio (Toolbox → Audio → Music, or the Creator Store), put its asset id in [MusicTracks.lua](src/shared/MusicTracks.lua) and update the id list in `MusicTracks_spec`.

## Christmas Mystery

While the Christmas theme is on, a second story runs alongside the Castle Keeper's quests: **who leaves the presents under the big tree?**

- Six animals in red scarves are hiding around the world, from the Safe Base all the way up to the Sky Castle. Walk up to one and press **E** to talk. Each one tells you a clue and points you to an animal you haven't met yet. You can meet them in any order.
- Press **L** and open the **🎄 Mystery** tab to read your clues again, see which suspects are ruled out, and count the sleeps until Christmas Eve. Clues you are still missing come with a hint.
- The **Mystery Present** sits under the big Christmas tree. Once you have all six clues, open it on Christmas Eve (Central European Time) to find out who it was.

Your clues are saved, so you can come back over several days. Story text lives in `StoryContent.MYSTERY`, and the dates, rewards and animal spots in the `MYSTERY_*` values in [Config.lua](src/server/modules/Config.lua).

## License

The code is under the [MIT License](LICENSE). Models imported into `src/world` and `src/assets`, and the Roblox assets the game loads by id (images, music), keep their creators' terms.
