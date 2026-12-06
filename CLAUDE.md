# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# Grand Hotel Heist

A cooperative PvE Roblox heist game. Players steal food from 3 hotel floors (Wolves → Bears → Occultists), evade Hunter Guards, and bring the food back to a Safe Base to sell for Money or store in an upgradeable Fridge. Written in Luau and synced into Studio with Rojo. Gameplay details and controls are in [README.md](README.md).

## Commands

The Windows binaries `rojo.exe` and `stylua.exe` sit in the repo root. CI pins Rojo 7.4.4, Selene 0.27.1 and StyLua 0.20.0.

```bash
./rojo.exe serve default.project.json            # live-sync to Studio (Rojo plugin → Connect → Play)
./rojo.exe build default.project.json -o game.rbxl   # build place file (CI "build" job)

selene generate-roblox-std   # one-time: generates roblox.yml for std = "roblox"
selene src/                  # lint (CI "lint" job)
./stylua.exe --check src/    # format check (CI "format" job); drop --check to apply
./stylua.exe src/

busted                                      # run all specs (LuaJIT + busted, from repo root)
busted tests/spec/FoodSystem_spec.lua       # run one spec file
busted --filter "steal" tests/spec          # run tests whose names match a pattern
```

CI ([.github/workflows/pr-checks.yml](.github/workflows/pr-checks.yml)) runs build, lint, format and test on every PR and on every push to a non-`main` branch. A push to `main` builds and publishes the place to Roblox through the Open Cloud API ([publish.yml](.github/workflows/publish.yml)).

StyLua uses **tabs** ([.stylua.toml](.stylua.toml)) and only checks `src/`. Specs under `tests/` use spaces and are not format-checked.

## Testing outside Studio

Tests run under plain LuaJIT, not Roblox. `.busted` loads [tests/mock/RobloxMock.lua](tests/mock/RobloxMock.lua) as a helper. The helper:
- sets up mock Roblox globals and services (`Vector3`, `BrickColor`, `Instance`, `game:GetService`, `task`, and so on)
- adds `./?.lua` to `package.path`, so specs load modules by file path: `require("src.server.modules.Config")`
- provides reset helpers such as `resetWorkspace()`

Specs reload a module with fresh state by clearing `package.loaded["src.server.modules.X"] = nil` before calling `require` again. If a module uses a Roblox API the mock doesn't cover, extend `RobloxMock.lua` and leave the module unchanged. The mock also resolves sibling requires such as `require(script.Parent.ToolUtil)`: indexing an unknown name on the mock `script.Parent` returns a reference to `src/server/modules/<Name>.lua` or `src/shared/<Name>.lua`. Mock instances don't resolve children by indexing, so code uses `FindFirstChild("Handle")` and not `tool.Handle`. Specs that test cooldowns replace `os.clock` with a fake clock and restore it in `after_each`.

Mock behaviour specs rely on:
- Signals (`Destroying`, `AncestryChanged`, `Humanoid.Died`, `Player.CharacterAdded` / `CharacterRemoving`) are fired from a spec with `signal:_fire(...)`. `Destroy()` fires `Destroying` on the instance and every descendant.
- `task.spawn` is a no-op and `task.delay` runs its callback at once. A spec that needs to drive an AI loop or hold a timer swaps them locally and restores them (see `spawnWithLoop` and `runTicks` in [EnemyAI_spec.lua](tests/spec/EnemyAI_spec.lua), which also drive a fake `os.clock`).
- `workspace:Raycast` returns `workspace._raycastResult`, which `resetWorkspace()` clears.

Selene lints specs with [tests/selene.toml](tests/selene.toml), which uses `lua51+busted` as defined in [selene.toml](selene.toml) at the root. The root [selene.toml](selene.toml) applies `std = "roblox"` to `src/`.

## Architecture

**Rojo mapping** ([default.project.json](default.project.json)):

| Folder | Roblox location |
|--------|-----------------|
| `src/server/` | `ServerScriptService/GameServer` |
| `src/client/` | `StarterPlayer/StarterPlayerScripts/GameClient` |
| `src/shared/` | `ReplicatedStorage/Shared` |
| `src/world/` | `Workspace` (imported `.rbxmx` buildings and models; `WorldPopulation` positions them at runtime) |

**Server boot order.** [Main.server.lua](src/server/Main.server.lua) is the only server Script. Every system is a ModuleScript in `src/server/modules/` with no global state and no top-level side effects: services such as the DataStore are opened in `init`. Main wires them in three phases:
1. `X.init(deps...)`: pass in dependencies such as `RemoteEvents`, `Config` and `GameSystems`, and connect remote handlers. `GameSystems.init` runs first because players may already be in the server. `QuestSystem.init` comes after it: it hooks `GameSystems.onDataReady` and also handles players who finished loading earlier. `ChristmasMystery.init` comes after `QuestSystem.init`, which it receives.
2. Build the world: `RestaurantBuilder.build(Config)` returns the per-floor food positions, which then go to `FoodSystem.spawnAll`, and the hotel's letter spots. After that come `BaseBuilder.build()`, `SkyCastle.build()` (returns the castle refs: Keeper prompt, lifts, beacons, doors, portals, floor heights and walkable floor/courtyard bounds, letter spots), `ChristmasDecor.build()` (last, so it can decorate everything above), `ChristmasMystery.build()` (the mystery's animals, present and sign), `QuestSystem.registerLetters(anchors)` with the letter spots from all three builders (a Part anchor gets a prompt, a Vector3 anchor gets a scroll), `QuestSystem.registerKeeper(castle.keeperPrompt)`, the creature/guard/chest `spawnAll()` calls, and the per-floor `EnemyAI.spawn` loop.
3. Start the loops: `DayNight.start`, `AirplaneSystem.start` and `FlyingCarpet.start`.

`RefrigeratorSystem.registerFridges()` runs right after `BaseBuilder.build()`. Anything that decorates built objects must be called explicitly after the build, not deferred.

To add a new system, require it with `safeRequire` and add it to every phase it needs. Systems don't require each other; they get their dependencies through `init` (for example, `FlyingCarpet` is passed into `SkyCastle` and `ChestSystem`). The exceptions are stateless helpers that any module may require:
- [ToolUtil.lua](src/server/modules/ToolUtil.lua) (`require(script.Parent.ToolUtil)`): tool tags, food tools and world food pickups (`spawnFoodPickup`, `dropFoodTool`), `spawnableFoodTypes` / `giftFoodTypes`, fridge pricing, `notify`, `fireClient` (server → one client, with the reading grace for `ShowDialogue` / `ShowLetter`), `onCooldown` (the nil-safe debounce), `teleport`, `questEvent`, `insideBox`, `inSafeZone`, `pvpAllowed` and the reading grace (`startReadingGrace` / `inReadingGrace` / `endReadingGrace`).
- [LiftUtil.lua](src/server/modules/LiftUtil.lua) (`require(script.Parent.LiftUtil)`): `build(parent, opts)` makes a multi-stop glass elevator (servo platform, destination buttons that answer only a player inside the cab, call buttons whose call is kept until the cab can take it, the `RidingLift` Player attribute on riders during a trip, rescue of riders who slip through the floor) and returns `moveTo` / `currentStop` / `riders`. `onArrive(stop, riders)` gets only the riders who reached the stop, so a rider who died on the way earns no ride credit.
- [NpcUtil.lua](src/server/modules/NpcUtil.lua) (`require(script.Parent.NpcUtil)`): the hotel footprint test (3D: it ends above the roof), `respawnOnDeath`, `inSafeSpot`, `canBeAttacked` (no safe spot, no reading grace), `hasLineOfSight`, `followPath` (pathfinding with a per-kind agent size, used by creatures and guards; at most one path compute per 1.5 s per NPC, found or not), and `damageNpc` / `recentHitters`.
  - `damageNpc(config, model, attacker, amount, stagger)` is the only way to damage an NPC. The damage always lands, but the hit only counts (a `Hitter` tag for rewards, `LastHitBy` / `LastHitAt` for aggro, and for a bat hit `StaggerAt` / `StaggerBy`, which a later gun hit leaves alone) when the attacker stands inside the model's `AreaMin` / `AreaMax` box, passes the model's `InArea` BindableFunction when it has one (`NpcUtil.AREA_CHECK`; EnemyAI publishes each creature's exact area this way), and is outside every safe spot. The hit is credited before the damage lands, so a killing blow always counts.
- [BuildUtil.lua](src/shared/BuildUtil.lua) (shared, so client scripts can use it too): `makePart` (`decor = true` makes a part non-colliding and invisible to bat/raycast queries), `makePrompt` (a ProximityPrompt: key E, no line-of-sight check, then your props), `makeSnowCloud` (an invisible cloud with a `Snowfall` emitter: the camera snow and the child's finale), `addLabel`, `cross`, and `buildPixelArt` for block-art pictures. Server modules require it with `require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BuildUtil"))`; the mock resolves that path too.

[StoryContent.lua](src/shared/StoryContent.lua) is pure data in `Shared`: the child's name (`CHILD_NAME`), the quest chain and dialogue, Pip's letters and card text, and the block-art grids. Main passes it to the modules that need it through `init`.

**Client/server boundary.** All RemoteEvents, plus the server-only `FoodStolenServer` BindableEvent, are created idempotently in [src/shared/RemoteEvents.lua](src/shared/RemoteEvents.lua) with `getOrCreate`. That file is the event index: each entry names its direction and sender → handler. Add every new event there, with the same comment. Each client LocalScript fires input to the server; the server validates it (range, cooldown, raycast) and applies the result:
- `BatCombat` damages players (only when `Config.PVP_ENABLED`), guards (`Guard_*` models), creatures (models with `IsCreature`) and breakable castle parts. Guards and creatures are damaged through `NpcUtil.damageNpc`; a bat hit staggers, a gun hit doesn't. It finds targets with one `GetPartBoundsInRadius` query, never a workspace scan. The bat and the guns (`ChestSystem`) ask `ToolUtil.pvpAllowed` before hurting a player: PvP must be on and neither player may be inside the Sky Castle (box `Config.SKY_CASTLE_BOUNDS`), judged by both players' `HumanoidRootPart` as well as the point that was hit.
- A server-to-client event that more than one client script needs goes through [EventState.lua](src/client/EventState.lua): `EventState.get(name).subscribe(fn)`. Roblox hands events that arrive before anyone listens to the first connection only, so a second direct listener can miss the join-time update; a subscriber gets the latest payload at once. `QuestUpdate` (QuestUI, LetterUI) and `MysteryUpdate` (LetterUI, MysteryClient) work this way.
- Prefer server-side ProximityPrompts over client remotes for world interactions: sell stand, shop, fridges, chests and the multiplier all handle `Triggered` on the server.
- Flying carpets send nothing. `FlyingCarpet` samples each rider's `HumanoidRootPart` on the server and rubber-bands illegal speed or height. Server-initiated teleports must use `ToolUtil.teleport`, which stamps `LastServerTeleport` so the validator doesn't snap the player back. Players with the `RidingLift` attribute are skipped, and their baseline restarts after the trip.
- `Notify` (toast, shown by `Hud`) is the only way to give one player text feedback: send it with `ToolUtil.notify(RemoteEvents, player, text)`. A ProximityPrompt's text is shared by everyone, so keep `ActionText` the same for all players.

**Creatures** (`EnemyAI.spawn(name, position, Config, levelOrKind, opts)`). `levelOrKind` is a hotel level (mapped through `Config.CREATURE_LEVEL_KINDS`) or a `Config.CREATURE_KINDS` name; each kind sets health, damage, wind-up, reach, speeds, `targets` (`"food"` or `"any"`), food knocked out, knockback, reward, pathfinding agent size, `flies` and the optional `steals`.
- **Mode** (`opts.mode`, or chosen from the spawn position). A `"hotel"` creature patrols the floor it spawned on (from its height) and only notices players on that floor. An `"outdoor"` creature (spawned by `WorldPopulation`) guards its spawn point: it chases only players within `Config.CREATURE_GUARD_RADIUS` of that point (measured horizontally) and ignores players inside the hotel. A `"castle"` creature stays inside `opts.bounds` and out of every `opts.avoid` box. The area is published as the model's `AreaMin` / `AreaMax` attributes.
- **Noticing.** A player is noticed in the creature's area with a clear line of sight within `DETECTION_RANGE`, or within `CREATURE_HEARING_RANGE` through walls, and only while `NpcUtil.canBeAttacked`. A lost target is searched for: the creature walks to the last-seen spot for at most `CREATURE_SEARCH_WALK`, then looks around for `CREATURE_SEARCH_TIME`. A counted hit from a player in the area makes them the target, food or not.
- **Attacks are telegraphed.** In reach (the kind's `attackRange` across the floor, within 8 studs up or down) and in sight, the creature stops and sets the model attribute `AttackState = "windup"`; after the kind's `windup` the hit lands only if that same target, with the same character (a respawn is a miss), is still in reach, inside the creature's area, in sight and attackable (`"strike"`), otherwise `"miss"`; the attribute clears when it recovers. A landed hit damages, fires `HitFlash`, knocks `foodKnock` food out with `ToolUtil.dropFoodTool` and pushes the player away. A counted bat hit staggers the creature (cancelling a wind-up) even if the batter has left the area by the next tick; only the chase needs the attacker still inside. `CreatureFX` draws the "!" and the flashes on each client from `AttackState`, re-reading it if the `Head` replicates late. Bumping into a creature does nothing.
- **Fliers** (`flies`: ghost, bat) hover on an `AlignPosition` and an `AlignOrientation` on the Torso; their Humanoid only holds health (`EvaluateStateMachine = false`) and never walks or pathfinds. Every move in `EnemyAI` goes through one `moveTo`, which sets the align goal for a flier. A flier's parts never collide, its chase and search goals are clamped into its area, and its wander goals hover 3.5–8 studs above its area's floor (the area itself starts at the floor, so it sees players standing there). A kind with zero knockback leaves the player's velocity alone.
- **Theft** (`steals`, the ghost). A landed hit takes the player's first food tool: it is parented to nil and the model gets `CarryingFood = <FoodId>`. The ghost flees for 6 s, then notices nobody until it is defeated. Defeat drops the tool with `ToolUtil.dropFoodTool`; if the model is removed without a defeat, the tool is destroyed.
- **Defeat** pays every player in `NpcUtil.recentHitters(model, CREATURE_HELPER_WINDOW)` the kind's reward and fires `questEvent "defeated"` (id `opts.questId` or the kind).
- **Safe spots.** Parts tagged `CreatureSafe` (`NpcUtil.SAFE_TAG`; radius `SafeRadius` attribute or `CREATURE_SAFE_RADIUS`) protect players near them: Pip's letters and the mystery's messengers are tagged. No wander goal is picked inside one.

**Sky Castle** (`SkyCastle`, centred on `Config.SKY_CASTLE_CENTER`). The structure lives in a `SkyCastle` model. Its only breakable parts are the storeroom crates in its one `Castle` sub-model, rebuilt after `CASTLE_BARRICADE_RESPAWN`. Everything the castle gates is per player in a shared world: magic doors and the Sky Portal check the triggering player's story flags and move them with `ToolUtil.teleport`; anyone else gets a toast. Beacon flames are shared, and the quest credit goes to whoever lit it. The Castle Keeper is built from plain parts (no Humanoid, no `IsCreature`, no `Guard_` name), so no weapon can target him. All lifts, including the ground-to-castle Sky Elevator, are `LiftUtil` lifts.
- **Castle creatures.** `build()` returns `creatureSpots` (`{ kind, name, position, bounds, avoid, questId }`): knights in the courtyard and the gallery, ghosts in the library, two bats outside each tower. Main spawns each in castle mode with the spot's `questId`, which is `StoryContent.CASTLE_QUEST_ID`: the `clear_castle` trigger counts `defeated` events with that id, so every castle creature must carry it.
- **Safe arrivals.** Each way in has an invisible `CreatureSafe` part: the gate (radius 20), the Sky Portal landing, the castle lift's Library door and each tower door (12). Keep a new arrival point safe the same way.

**Quests and Pip's letters.** `QuestSystem` runs the Castle Keeper's quest chain and Pip's letters; all their text is data in `StoryContent`. A player's current step is the first `QUESTS` entry whose id isn't one of their story flags.
- Systems report progress with `ToolUtil.questEvent(RemoteEvents, player, kind, id)`, which fires the server-only `QuestEvent` BindableEvent. Kinds are listed in `StoryContent.TRIGGER_KINDS`; `StoryContent_spec` scans every call site for unknown kinds, so write the kind as a string literal. Steals arrive through `FoodStolenServer`.
- Only the current step counts an event. The step's flag is added before its reward is paid, so nothing pays twice. Events are ignored until `GameSystems.isDataReady(player)`, and so is every reward that depends on saved state (letters, Christmas presents, mystery clues): until the load finishes, the saved flags and cooldowns are still empty, so a rejoin would pay again.
- `count` progress lasts one session. A `unique` step saves one `"stepId:id"` flag per distinct id, so its progress survives leaving; keep those ids short (saved ids over 64 characters are dropped on load). Unique progress is saved even before the step comes up, and the step completes as soon as it is current if it is already full (beacons lit early).
- Things the world remembers whatever the current step (rode the Sky Elevator, picked up the key) are story flags named in `StoryContent.FLAGS`, in the `kind:id` shape of quest events. Systems set them with `GameSystems.addStoryFlag`; a step with `doneIfFlag` completes the moment it becomes current if the player already has that flag, and gates (the Sky Portal, magic doors) check the flag, never a step id.
- The Castle Keeper's Talk prompt calls `QuestSystem.talkToKeeper`: it counts a `talk keeper` step, otherwise shows the dialogue `hint_<step id>` (or `keeper_idle` / `keeper_done`).
- Step and letter ids are saved: never rename a released one.
- Prompts work through walls, so a letter with `requiresFlag` stays sealed until the player has that story flag: the toast shows its `sealedText`, and nothing is recorded or paid. Letter 8 in the treasure room needs `FLAGS.BOSS_DEFEATED`.
- Clients get their state from `QuestUpdate`, `ShowDialogue` and `ShowLetter` (`QuestUI`, `LetterUI`). Every server code path sends `ShowDialogue` and `ShowLetter` through `ToolUtil.fireClient(Config, RemoteEvents, name, player, payload)`, which first calls `ToolUtil.startReadingGrace` (line count from the payload, nil for a letter), so creatures and guards leave the reader alone for a few seconds. A dialogue the player can't trigger again (a step's `completeDialogue`) passes `oneOff = true` and gets its grace even inside the 20 s cooldown. Letter text is read from `StoryContent` on the client, so the server sends only ids. Letter parts are tagged `PipLetter`; `LetterUI` relabels the prompts of letters this player already read, locally.

**Cosmetic work runs on the client.** The airplane model (`AirplaneFlight` event → `AirplaneClient`), the birds (`AmbientBirds`), the day/night colour blend (`DayNightLighting`) and the Food Multiplier's pulsing status light (`BaseEffects`, which animates parts tagged `MultiplierLight`) are animated locally. The server only owns state that affects gameplay: `Lighting.ClockTime`, the `DayLength` attribute on Lighting, the multiplier light's `Busy` attribute, and air-drop food. Unanchored NPCs and loot call `ToolUtil.claimNetworkOwnership` so clients can't move them.

**Food is identified by a tag, and its state lives on the tool.** Always build food with `ToolUtil.makeFoodTool(foodType, opts)`. It tags the handle with `IsFood=true` and sets `FoodId`, `BaseSellPrice`, `CurrentSellPrice`, `Rarity`, `StoredAtLevel` and `Multiplied`. Every system that confiscates, sells, stores, gives, drops, multiplies or saves food selects tools with `ToolUtil.isFood` / `getFoodTools`. Never select food by excluding the bat or carpet: that rule is how weapons used to be sold and confiscated. Other tools carry `IsBat`, `IsCarpet` or `IsWeapon` and are never food.

Prices: the fridge sets `CurrentSellPrice` with `ToolUtil.fridgePrice`, always from `BaseSellPrice` so the bonus never compounds. It only processes items whose `StoredAtLevel` is below the player's level, and pays the store Score once per item. The sell stand pays the tool's `CurrentSellPrice` attribute; `Config.FOOD_TYPES` prices only seed new tools. Food Multiplier output is tagged `Multiplied` and can't be multiplied again.

Every way of picking up food respects `Config.MAX_FOOD_CARRIED`: check it with `ToolUtil.hasRoomForFood` / `freeFoodSlots`. Spawn food lying in the world (drops, air drops) with `ToolUtil.spawnFoodPickup`, which already applies the limit, the one-shot guard and the despawn timer. Turn a carried food tool into such a pickup with `ToolUtil.dropFoodTool(config, remoteEvents, tool, position)`, which keeps its price data (the G key drop and creature hits both use it).

Only `FlyingCarpet.giveCarpet(player, isNightCarpet)` creates carpet tools (one per player). The single night carpet is tied to the tool's lifetime: the tool is destroyed when its holder's character is removed (respawn or leaving), and whenever the tool is destroyed the world carpet respawns.

**Persistence.** Only `GameSystems` touches the DataStore, and every change to it follows the data-safety rules listed at the top of [GameSystems.lua](src/server/modules/GameSystems.lua): every DataStore call in `pcall`, one save in flight per player with the newest snapshot queued, and saved food that hasn't been handed back yet (`settings.pendingInventory`) kept in each save. It uses key `"PlayerData_v3"` (bump the suffix for breaking shape changes; the inventory loader accepts both old plain names and new metadata tables). It saves leaderstats, food inventory with price metadata, WalkSpeed/JumpPower, the per-player fridge level, `collectedFood`, and the story sets `story` (quest flags), `letters` and `pets` plus `activePet`.
- Story sets are saved as sorted id lists and merged on load with anything earned during the load window. When a load finishes or gives up, GameSystems sets the Player attribute `DataLoaded` and runs the `onDataReady` callbacks.
- **Data-safety rule:** a player is saved only after their load succeeded (`settings.loaded`). If every load retry fails, the session runs unsaved rather than overwriting the real record with defaults.
- Loads retry with backoff, saves use `UpdateAsync`, and `BindToClose` saves in parallel and waits for them to finish.
- Movement settings are saved from the cache, never from the live Humanoid, which may be stunned. Purchases call `GameSystems.updateSettings` (clamped to `MAX_WALK_SPEED` / `MAX_JUMP_POWER`) and then `applySettings`. Money changes go through `addMoney` / `trySpend`; a `{ money, score }` reward goes through `payReward`.
- The fridge level is published as the Player attribute `FridgeLevel`. `RefrigeratorSystem` adds `FridgeNextCost`, `FridgeBonusPct` and `FridgeMaxLevel`, and `FridgeClient` renders them locally, because Config isn't replicated to clients.
- Score values come from `Config.SCORE_*`.

**Content/tuning** (food types, creature names, floor geometry, asset IDs, day length, and every reward: `QUEST_REWARDS` by step id, `LETTER_REWARD`, `MYSTERY_*`) all lives in [Config.lua](src/server/modules/Config.lua). To add a food type, add an entry to `Config.FOOD_TYPES` (`name`, `color`, `size`, `texture`, `sideTexture`, `sellPrice`, `rarity` = `"Common" | "Rare" | "Epic"`). No other code changes are needed. Entries with `giftOnly = true` (Christmas treats) never spawn on tables or in air drops: code that picks a random or cycling food type must go through `ToolUtil.spawnableFoodTypes`. Story text and pictures live in `StoryContent`, not Config.

**Seasonal theme.** `Config.SEASONAL_THEME = "christmas"` makes `ChristmasDecor.build()` (called last in the build phase) add snow, trees, presents and lights; `nil` turns it all off. The server publishes the theme as the `SeasonalTheme` attribute on `workspace`, and `ChristmasClient` twinkles bulbs tagged `XmasLight` and adds local snowfall. Decorations live in their own `ChristmasDecor` model, never in a `Castle` model (the bat breaks `Wall`/`Door` parts there).

**The Christmas Mystery** (`ChristmasMystery`, text in `StoryContent.MYSTERY`, spots and tuning in `Config.MYSTERY_*`) is a separate story for Agata, not part of the Keeper's chain. Six messenger animals (built by the stateless server helper `MysteryModels`, in their own `ChristmasMystery` model) each tell one clue, in any order, and point to the next missing one. The pure rules (who counts as the child, sleeps until Christmas Eve, next missing clue, suspects board) live in the shared `MysteryRules`, used by server and client.
- `playerKind(player)` is `"child"` (name or display name contains `CHILD_NAME`, or the UserId is in `MYSTERY_CHILD_USER_IDS`), `"friend"` (a Roblox friend of a child in the server, checked with `IsFriendsWith` in `pcall` and cached) or `"other"`. Never insert a player's name into text: the child's name always comes from `CHILD_NAME`.
- Everything that singles her out goes to her own screen only (`ShowDialogue` with an `icon`, `Notify`, `MysteryUpdate`). Prompts, the sign and the present's tag are public and never name her. Leaderstats are public too, so the finale pays her the same `MYSTERY_FINALE_REWARD` as everyone: her special present is the finale on her own screen. No line before the finale names Pip.
- Progress is story flags: `clue:<id>` per clue, `mystery:finale`, `keepsake:star`. A clue is flagged before it pays. Nothing is built off-season, but players who found clues still get a read-only `MysteryUpdate`.
- The present opens only when all clues are found and `os.time() >= Config.MYSTERY_FINALE_AT`. `mystery:finale` is added before anything pays, so a second open replays the finale (`PlayFinale` + dialogue, to the opener only) without paying again. The `keepsake:star` sparkle is re-applied on every spawn, even after the season.
- On the client, `MysteryUpdate` goes through `EventState` (see Client/server boundary). `MysteryClient` does the local-only effects: envelope dimming, the messengers' idle bob and turn (from their `Face` attribute), Pip's finale flight, the child's fireworks and snow, and her gold star. A clue's optional `night` line is said first at night.

## Conventions

| Topic | Rule |
|-------|------|
| Threading | `task.wait/spawn/delay` only, never legacy `wait()` / `spawn()` |
| Physics | Use `AssemblyLinearVelocity` for knockback and flight. `BodyVelocity` is deprecated |
| Client-only visuals | Effects that only one player should see go in `Effects.client.lua` and are triggered by a RemoteEvent (an earlier screen flash showed for every player) |
| Debounce | Repeating interactions use `ToolUtil.onCooldown(stamps, player.UserId, seconds)`, an `os.clock()` timestamp debounce that is nil-safe (`if last and now - last < cd`). Never use `now - (last or 0)`: `os.clock()` starts near 0, so the first use would be blocked. Don't use `tick()` |
| Reward cooldowns | A cooldown on a reward that a player could skip by rejoining (the Christmas presents) goes through `GameSystems.tryStartCooldown(player, key, seconds)`, which saves `os.time()` end times with the player. Never keep one in a module-local table cleared on `PlayerRemoving` |
| One-shot prompts | Guard prompts that hand out a single reward (food pickup, chests, drops) with a local `taken`/`opened` flag. Two players can trigger in the same frame |
| Tool handling | Classify tools by their handle tag with `ToolUtil.isFood` / `isCarpet` / `isBat` / `isWeapon`; client scripts read the same attribute. Never classify by tool name or by "not a bat" |
| Night detection | Poll `Lighting.ClockTime` directly (≥20 or <6 = night). Don't call into `DayNight` from other modules |
| AI loops | One controller loop per NPC owns every `MoveTo` call (no spawned move threads). Stop on `Destroying` or `Humanoid.Died`. `NpcUtil.respawnOnDeath` removes the body and respawns defeated NPCs after `*_RESPAWN_TIME`; it counts `Died` or health reaching 0 as the defeat, because fliers run without the Humanoid state machine |
| Moving platforms | Lifts are unanchored, server-owned platforms driven by a servo `PrismaticConstraint`, so physics carries the riders. New lifts use `LiftUtil.build`. Never write CFrames on client-owned characters every frame |
| Imported models | Every Script inside a `src/world` model runs on the live game server. Delete the scripts a model doesn't need before committing it. `WorldModels_spec` fails on hidden code loaders (`require` of a stored asset id, `GetProductInfo`, `getfenv`/`setfenv`, `loadstring`, `LogService:ClearOutput`, `NumberPose` values) and on scripts that hurt players (`TakeDamage`, `Health = 0`): NPC damage rules live in `EnemyAI` only, so the zombie model's kill brick, damage AI and ragdoll scripts were deleted |
