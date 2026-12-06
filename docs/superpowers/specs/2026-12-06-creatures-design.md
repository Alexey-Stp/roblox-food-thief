# Phase 3: Smarter, fairer creatures (and castle creatures)

Design, 2026-12-06. Phase 3 of the "next level" plan (`C:\Users\2ndst\.claude\plans\i-want-to-create-lovely-snowflake.md`). Built on top of `feature/christmas-mystery`.

Marked **(my call)**: decisions the designer made. The user asked for this phase ("start Phase 3 creatures") and approved the proposals below ("yes, write the design"). Everything not marked is either theirs or carried over from the approved master plan.

## Intent

The user asked for "smarter and fairer creatures with more variety". The player it is built for is Agata, aged 8 to 11. She sometimes plays with friends.

What a player meets today (from the code):

- **Creatures hurt by touch.** If a creature's torso touches you, or you bump into it, you lose 15 HP every 0.5 s with no warning. That is 30 damage a second. The touch also deletes **all** the food you carry (`ToolUtil.confiscateFood`) and throws you 50 studs.
- **They can see and walk through walls.** A creature notices any food carrier on its floor within 80 studs, even through walls. It then walks straight at them with `MoveTo` and gets stuck on the walls.
- **Beating one gives you nothing.** No coins, no score, no health bar. The only reason to fight is to clear the way.
- **The imported zombie (`src/world/NPC.rbxmx`) breaks every rule.**
  - Its Torso has a "Killbrick Script" that sets your Health to 0 when you touch it.
  - Its own "Basic Monster" AI (`ZombieScript`) chases and damages players by its own rules.
  - It is the unfairest thing in the game for an 8-year-old.
- **Hunter Guards.**
  - When a guard catches a thief, only that guard stops chasing. Its partners keep chasing the player after the teleport.
  - A guard can catch a thief through a wall.
- **The Sky Castle has no enemies.** Its rooms are empty, and the Keeper's quest chain stops at `find_key`.

**What the user wants:**
- Fights she can read and win: every hit is announced and can be dodged.
- A hit costs her a little, not everything.
- Creatures that seem to live in their place.
- A reason to fight, and castle rooms that feel guarded.

## Goals

- **Every creature attack is announced.** The creature stops, a red "!" appears over it, and the hit lands 0.7 s later, only if you are still in reach and in sight. Stepping away dodges it.
- **A hit knocks one food item out of your hands.** It lands on the ground and you can pick it back up. You never lose your whole haul to one bump.
- **Creatures can't see through walls.**
  - They need line of sight, or you must be within 12 studs (they "hear" you).
  - They path around walls and search where they last saw you.
  - If you hit one, it comes after you.
- **Health bars** show over every creature.
- **Defeating a creature pays coins and score** to everyone who helped.
- **Three new castle kinds** (3b), each with a behaviour you can tell apart:
  - **Knights:** slow and tough, with a long wind-up.
  - **Ghosts:** steal one food and float away; defeat the ghost to get it back.
  - **Bats:** small, quick, in pairs.
- **A new Keeper quest step**, `clear_castle`: defeat 5 castle creatures.
- **Places and moments where no creature attacks:**
  - the mystery animals, Pip's letters and every castle arrival are safe spots;
  - a short reading grace covers any dialogue or letter that opens elsewhere.

  She is never hit while reading or the moment she arrives.

## Non-goals

- The boss (Phase 4) and pets (Phase 5).
- Changing the Hunter Guards' job. They still take all your food and send you back to the entrance; that is their role. Only the two fairness bugs get fixed.
- New weapons. No change to bat or gun damage or cooldowns.
- Imported animation assets. Creatures stay part-built; the motion comes from movement and client effects.
- Difficulty settings, or creatures that get stronger at night.
- Bringing the imported zombie to life as a creature kind. It becomes a harmless landmark (see below); adopting it is a later idea.

## Anti-goals: failures even if it works

- **Damage she can't see coming:** a one-shot kill, a hit from behind with no "!", or a hit through a wall.
- **Being attacked while reading:** a clue from a mystery animal, a Pip letter, or the Keeper's dialogue, including a dialogue that pops up where a quest step finishes.
- **Creatures waiting where she arrives in the castle:** the gate, the Sky Portal landing, and the castle and tower lift doors.
  - The hotel's lift doors are left as they are **(my call)**. Hotel floors are the heist, meant to be risky, and the wind-up already gives a warning when you step out.
- **Earning rewards with no risk:** hitting creatures from places where they can't fight back.
- **A creature she can't beat alone** with the bat and some dodging.
- **Server lag from pathfinding:** twenty-odd creatures each computing paths every tick.
- **Outdoor guarding changing behaviour.** Players already know it: creatures guard their spawn area within `CREATURE_GUARD_RADIUS` and leave you alone in the hotel.
- **Rewards paid twice** for one defeat, or to someone who only tapped the creature long ago.

## Constraints

- **CLAUDE.md architecture:**
  - Dependencies go in through `init`; no cross-module requires except stateless helpers (`NpcUtil`, `ToolUtil`, `BuildUtil`).
  - One controller loop per NPC owns every `MoveTo`, and stops on `Destroying` or `Humanoid.Died`. `NpcUtil.respawnOnDeath` respawns.
  - `AssemblyLinearVelocity` for knockback.
  - A nil-safe `os.clock` debounce.
  - Cosmetic effects run on the client; the server owns state that affects play.
- **Spec-loaded code must be LuaJIT-safe:** no `+=`, `continue`, type annotations, `math.clamp`, `table.find` or `string.split`.
- **`Config_spec` pins** `HIT_DAMAGE = 15`, `DETECTION_RANGE = 80`, a positive `HIT_DEBOUNCE`, and three `LEVEL_SPEEDS` entries with chase > wander. The kinds table reads from these constants rather than replacing them.
- **The place is public.** No player name is ever inserted into text.
- **Imported models.** Every Script in a `src/world` model runs on the live server. CLAUDE.md says to delete the ones a model doesn't need.
- **Every merge into `main` publishes the place.** The user decides releases. Push and open PRs only when asked.
- **`SEASONAL_THEME` stays on** until after Christmas Eve. The mystery animals are in the world.

## Approaches considered

1. **One PR for all of Phase 3** (the master plan's shape). One big review, and the castle content waits on the engine rewrite.
2. **Two PRs.** Chosen by the user.
   - **3a: fair fights for the creatures that exist today.** The shared engine, rewards, safe spots, the guard and zombie fixes, and the "!" telegraph.
   - **3b: castle creatures and the `clear_castle` step.**
   - Each PR is small enough to review and play-test on its own. 3a fixes what players already meet.
3. **Tune the numbers only.** Keep touch damage and just lengthen the debounce. Rejected: it doesn't fix seeing through walls, getting stuck, or the missing warning, and the missing warning is the main unfairness.

How an attack works was a second choice:
- A **telegraphed wind-up attack** (chosen) makes every hit readable and dodgeable.
- Keeping **touch damage with a longer debounce** would still hurt without warning, and bumping into a creature you are hitting would still cost you.

## Decided

- **Release (the user):**
  - 3a on `feature/creatures` becomes PR #20, based on #19 (`feature/christmas-mystery`).
  - 3b on `feature/castle-creatures` becomes PR #21, based on #20.
  - The stack stays a straight line.
- **Safe spots (the user):** a small safe circle around each mystery animal.
- **Starting numbers (the user):**
  - 0.7 s wind-up with a "!".
  - Damage 10, 15 and 20 for the creatures on hotel floors 1, 2 and 3.
  - One food item knocked out per hit, which can be picked back up.
  - 10, 20 and 35 coins, shared with helpers.
  - The zombie's own script switched off.
- **Carried over from the master plan:**
  - The NpcUtil helpers.
  - All NPC damage goes through one function.
  - `Config.CREATURE_KINDS`.
  - The controller states.
  - Line of sight plus 12-stud hearing.
  - Aggro when hit.
  - The `AttackState` attribute.
  - `ToolUtil.dropFoodTool` extracted from FoodInventory.
  - Rewards for everyone who hit in the last 10 s, plus the `defeated` quest event.
  - Built-in health bars.
  - Flying movement for ghosts and bats.
  - The two Hunter Guard fixes.
  - Castle placement by floor.
  - `clear_castle` (defeat 5).
  - `CreatureFX.client.lua`.

---

## 3a: Fair fights (PR #20)

### What the player sees

A wolf on hotel floor 1 notices you as you come around a corner carrying a pizza. Through a wall it would not have; if you sneak past within 12 studs, it hears you. It runs at you and goes around the tables instead of grinding into them. When it is close it **stops**: its eyes flash, a red **"!"** pops over its head and it growls. 0.7 s later it bites.

- **If you stepped back:** it misses, pauses for a second, and comes again.
- **If you didn't:**
  - you lose 10 HP and the screen flashes;
  - you are pushed back;
  - your pizza drops on the floor behind you.

You can grab the pizza if you dare. You swing the bat: the wolf flinches for a moment, which cancels its bite, and its health bar drops. Your friend hits it once too. When it falls, you both get +10 coins and some score, each with a toast.

### Creature kinds: `Config.CREATURE_KINDS`

Each entry has these fields:
- `hp`
- `damage`
- `windup` (s)
- `attackRange` (studs)
- `recover` (s)
- `speeds` (chase and wander)
- `targets`: `"food"` (chases only food carriers) or `"any"`
- `foodKnock`: items knocked out per hit
- `knockback`: `{ horizontal, up }` speed on a landed hit. Today's `{ 50, 20 }` for the hotel kinds **(my call)**.
- `reward`: `{ money, score }`
- `agent`: pathfinding agent radius and height
- `flies`: true for ghost and bat (3b)

| Kind | Where | hp | damage | windup | range | speeds | targets | reward (money) |
|---|---|---|---|---|---|---|---|---|
| wolf | hotel floor 1, outdoor level 1 | 80 | 10 | 0.7 | 6 | `LEVEL_SPEEDS[1]` | food | 10 |
| bear | hotel floor 2, outdoor level 2 | 120 | `HIT_DAMAGE` (15) | 0.7 | 6 | `LEVEL_SPEEDS[2]` | food | 20 |
| occultist | hotel floor 3, outdoor level 3 | 100 | 20 | 0.7 | 6 | `LEVEL_SPEEDS[3]` | food | 35 |

- Damage, wind-up, food knock-out and money are the user's numbers. hp, range, recover and score are **(my call)**.
  - Today every creature has 100 HP, which is 5 bat hits.
  - Wolf 80 is 4 hits; bear 120 is 6 hits, because it's tough; occultist 100 is 5 hits, because it's already the fastest.
  - `recover` is 1.0 s for all three, and `foodKnock` is 1.
- **Score:** a new `Config.SCORE_DEFEAT = { wolf = 5, bear = 10, occultist = 15 }` sits next to the other `SCORE_*` values. Each kind reads its score from it **(my call)**.
- **Hotel level numbers 1, 2 and 3 still mean wolf, bear and occultist.** `RestaurantBuilder`'s floor loop and `WorldPopulation`'s `level` fields don't change.
- **Money balance, a known trade-off.**
  - Three occultists respawning every 20 s can pay more per minute than stealing food, which sells for 8–30.
  - The amounts are the user's; all tuning lives in Config.
  - Worth watching in play-testing.

### Spawning

`EnemyAI.spawn(name, startPosition, Config, levelOrKind, opts)`:
- `levelOrKind` is the old level number or a kind name.
- `opts.mode` is `"hotel"`, `"outdoor"` or `"castle"`.
  - When it is left out, the mode comes from the spawn position as today, using the 3D footprint test.
- `"castle"` takes:
  - `opts.bounds`: a min/max box the creature lives in;
  - `opts.avoid`: a list of boxes it never enters;
  - `opts.questId`.
- The respawn closure passes the same arguments and `opts` again.

### The controller loop (one per creature, ticking every 0.25 s as today)

| State | What it does | Leaves when |
|---|---|---|
| **wander** | Walks to random goals in its area, as today. Goals are never inside a safe spot, an `avoid` box, or outside `bounds`. | It notices a target, which moves it to chase. |
| **chase** | Runs at the target. Uses a direct `MoveTo` while the line is clear, otherwise `NpcUtil.followPath`, recomputed at most every 1.5 s. | The target is within `attackRange` and in sight (→ windup). Sight is lost (→ search). The target leaves the area, enters a safe spot, or dies (→ wander). |
| **search** | Walks to the target's last-seen spot, then turns and looks around for about 4 s. | It sees the target again (→ chase), or time runs out (→ wander). |
| **windup** | Stops moving, sets the model attribute `AttackState = "windup"` and waits `windup` seconds. | Always moves to resolve, unless a **stagger** cancels it (→ recover). |
| **resolve** | The hit lands only if the target is still alive, within `attackRange`, in line of sight and outside every safe spot. Sets `AttackState = "strike"` (hit) or `"miss"`. | Moves to recover. |
| **recover** | Stands for `recover` seconds. `AttackState` is cleared. | Moves to chase if the target is still valid, otherwise to wander. |

- **Noticing a target.** A player is noticed when they are in the creature's area (the same floor, guard-radius and footprint rules as today) and one of these holds:
  - they are within `DETECTION_RANGE` with a clear line of sight;
  - they are within **12 studs** (`Config.CREATURE_HEARING_RANGE`), sight or not.
- **Kinds with `targets = "food"`** only notice food carriers (`ToolUtil.hasFood`), as today.
- **Aggro.** A creature that is hit makes its attacker the target, carrying food or not, as long as the attacker is in its area. Aggro never pulls a creature outside its area.
- **Stagger.** A bat hit puts the creature into a 0.4 s stagger (`Config.CREATURE_STAGGER`) and gives it a small knockback. A stagger during a wind-up cancels the attack. This is the skill reward for hitting first.
- **Ownership.** The loop is the only thing that calls `MoveTo`. Wait-based states read `os.clock()` rather than yielding, so a stagger or death is seen on the next tick.

### A landed hit

- **Damage.** The target takes `damage`, and `HitFlash` is fired to them.
- **Knockback.** Away from the creature, by the kind's `knockback`.
- **Food.** `foodKnock` food items are dropped as world pickups 4 studs behind the player, on the side away from the creature.
  - The equipped food tool goes first, otherwise any carried food **(my call)**.
  - Drops use the new `ToolUtil.dropFoodTool(tool, position)`, extracted from `FoodInventory.spawnDroppedFood`. It keeps `CurrentSellPrice`, `Rarity`, `StoredAtLevel` and `Multiplied`, and uses `spawnFoodPickup`, so pickup limits, the one-shot guard and the `DROPPED_FOOD_LIFETIME` despawn all apply.
  - `FoodInventory` calls the extracted function.
- **No more torso `Touched` damage.** Bumping into a creature does nothing.

### Safe spots

- **What makes a spot safe.** Any part tagged `CreatureSafe` (CollectionService). The radius is the part's `SafeRadius` attribute, or `Config.CREATURE_SAFE_RADIUS = 12` by default.
- **What creatures do around them:**
  - no wander goal is picked inside one;
  - a player inside one can't be noticed or targeted (a chase becomes search);
  - an attack whose target stepped inside during the wind-up misses.
- **Tagged in 3a:**
  - each mystery animal's root part (the user's decision);
  - every Pip letter part, i.e. every part tagged `PipLetter` **(my call)**, the same protection for the same reason (reading).
- **3b adds** every castle arrival (see 3b placement).

The test is `NpcUtil.inSafeSpot(position)`. It reads the tagged parts each time, which is cheap at about 25 parts. Nothing has to be passed through Main. The tags come from the builders that already make these parts.

### Reading grace (my call)

A dialogue can open away from any safe spot, for example the completion lines when the third beacon is lit. Each time the server sends a player `ShowDialogue` or `ShowLetter`, it gives them a short **reading grace**.

- **The helper.** `ToolUtil.startReadingGrace(player, lineCount)` sets the Player attribute `ReadingUntil = os.clock() + seconds`.
  - The grace lasts 2.5 s per line, at least 4 s and at most 12 s (`Config.READING_GRACE_PER_LINE`, `_MIN`, `_MAX`).
- **Who calls it.** QuestSystem and ChristmasMystery, wherever they fire those events.
- **What it protects.** While it lasts, creatures don't notice or target the player, and an attack in its wind-up misses.
- **When it ends early.** The moment the player damages an NPC (`damageNpc` clears it).
- **Limit.** One grace per player per 20 s, so re-opening a dialogue can't be used to stay immune.
- **Why the server sets a time,** rather than the client reporting when the panel closes: a cheating client can't stay immune, and no new remote is needed.

`NpcUtil.canBeAttacked(player, position)` combines the two rules: the player is outside every safe spot and has no reading grace.

### All NPC damage goes through `NpcUtil.damageNpc(model, attacker, amount)`

- **The function.** It always calls `TakeDamage`, so bat and gun damage are unchanged.
- **Only fair hits count (my call).** A hit counts only when the attacker stands inside the creature's area and outside every safe spot, so the creature could fight back. Only a counting hit:
  - records the attacker as a `Hitter` `ObjectValue` child (Value = Player, attribute `At = os.clock()`), or refreshes an existing one;
  - sets the model attribute `LastHitBy` (the attacker's UserId), which the controller reads for aggro and stagger;
  - clears the attacker's reading grace.
- **What that means in play.** Hits from a safe spot, or from outside the area (for example a gun at long range), still hurt the creature but earn no reward.
- **Areas as attributes.** EnemyAI publishes each creature's area as the model attributes `AreaMin` and `AreaMax`, a box:
  - the floor's band of the hotel footprint;
  - the spawn point ± `CREATURE_GUARD_RADIUS` for outdoor creatures;
  - `bounds` in the castle.
- **Models without them** (Hunter Guards) count every hit.
- **Why attributes (my call):** they keep NpcUtil stateless.
- **Callers.** BatCombat (bat) and ChestSystem (guns) switch to it, for both guards and creatures.
  - Only the bat causes a stagger. Guns don't, so ranged play can't lock a creature in place **(my call)**.

### Defeat

- **Who is paid.** On `Died`, every Player in a `Hitter` tag stamped within the last **10 s** who is still in the game gets the kind's full reward through `GameSystems.addMoney`, plus score through the existing score path.
  - Each helper gets the full amount; it isn't split **(my call: helping a friend never costs you)**.
- **Toast and quest event.** Each helper gets a toast ("+10 coins — wolf defeated!") and `ToolUtil.questEvent(..., "defeated", opts.questId or kind)`.
- **Paying once.** The payout runs once per death, guarded by the existing `defeated` flag in `respawnOnDeath`.
- **Reaching GameSystems.** EnemyAI's `init` now takes the services it pays through (`GameSystems`). Main passes them in.

### Health bars

`Humanoid.HealthDisplayType = AlwaysOn` with `HealthDisplayDistance = 60`, on the part named `Head` that every builder already makes.

### NpcUtil additions

- **`insideHotelFootprint` becomes 3D.** Y must lie between `HOTEL_CENTER.Y - 5` and `HOTEL_CENTER.Y + HOTEL_SIZE.Y + 15`. Today a player in the Sky Castle (Y ≈ 302) counts as "in the hotel", because the castle overlaps the hotel's X/Z.
- **`hasLineOfSight(fromPos, toPart, ignoreList)`**: one raycast that ignores the creature and the target's character.
- **`followPath(state, humanoid, root, target, agentParams)`**: moved from HunterAI. `CreatePath` and `ComputeAsync` run inside a `pcall`, with an agent size per kind. HunterAI calls it.
- **`damageNpc`**, as above.
- **`inSafeSpot(position)` and `canBeAttacked(player, position)`**, as above.

### Hunter Guards (HunterAI)

- **Catch reset.** A catch ends the chase of **every** guard whose target is that player, not just the one that caught.
- **Line of sight.** A catch needs line of sight from the guard to the player.
- **Reading grace.** Guards respect it: no catch while it lasts.
  - They don't respect safe spots **(my call)**. The mystery cat stands in the guards' lobby, and a permanent hiding place there would make the guards toothless. The grace protects the moment she is reading the clue.

### The imported zombie (my call: stronger than "switch off its script")

Delete three scripts from `src/world/NPC.rbxmx`, following the CLAUDE.md rule for imported models:
- **Killbrick Script:** on the Torso; kills on touch.
- **ZombieScript:** its own chase-and-damage AI.
- **Ragdoll:** death effects for a zombie that can no longer die.

**Why delete rather than switch off.** Switching them off from `WorldPopulation` would leave the kill brick live for the 2 s before `populate()` runs.

**What stays.** Animate and Sound (both harmless). The zombie stands as a landmark, and its EnemyAI patrols (`ZombiePatrol1/2`) still guard the spot.

**`WorldModels_spec`** gets a check that no `src/world` script source calls `TakeDamage` or sets `Health = 0`. The pizza restaurant's door `Touched` handlers are unaffected.

### Client: `src/client/CreatureFX.client.lua`

- **Watching.** Watches models with `IsCreature` (CollectionService, or `DescendantAdded` on workspace filtered by the attribute) for `AttackState`.
- **On `"windup"`:**
  - a red **"!"** BillboardGui over the Head;
  - the eyes brighten;
  - a short growl, played locally.
- **On `"strike"`:** a quick red flash on the creature.
- **On a hit taken.** When a creature's Humanoid health drops, a small white spark at the creature, on every client. It reads the replicated health, so no new event is needed.
- **Why it's in 3a, not 3b (my call).** The "!" is what makes 3a fair. Shipping the wind-up without it would be a hidden telegraph.

---

## 3b: Castle creatures (PR #21)

### New kinds (my call: numbers)

| Kind | hp | damage | windup | range | speeds (chase/wander) | targets | foodKnock | reward (money) | score |
|---|---|---|---|---|---|---|---|---|---|
| knight | 200 | 20 | 1.0 | 7 | 12 / 6 | any | 1 | 40 | 20 |
| ghost | 60 | 5 | 0.7 | 6 | 18 / 8 | food | steals 1 | 25 | 10 |
| bat | 30 | 5 | 0.5 | 5 | 22 / 12 | any | 0 | 5 | 3 |

- **Knight:** armoured, slow and tough. Its chase speed of 12 is below the default walk speed of 16, so you can always walk away. The 1.0 s wind-up is the most readable in the game.
- **Ghost:** a pale, see-through, non-colliding body that glides and can pass through furniture. It stays inside its bounds.
  - **The steal.** A landed hit takes one food item. The ghost then carries it, with a food-coloured glow, and flees for 6 s.
  - **While carrying,** it doesn't target anyone.
  - **Getting the food back.** Defeating the ghost drops the stolen item as a pickup, with its metadata, through `ToolUtil.dropFoodTool`.
- **Bat:** small and fast. Comes in pairs. It circles the outside of a tower and dives at players on the ground nearby.
  - **No knockback** (`knockback = { 0, 0 }`). A 5-damage nip shouldn't throw anyone.
- **Knight and ghost knockback:** `{ 50, 20 }`, the same as the hotel kinds.
- **How ghosts and bats move.**
  - **Movement.** `AlignPosition` and `AlignOrientation` on a server-owned root (`flies = true`). They never pathfind.
  - **The Humanoid** is kept only for health and the health bar.
  - **Model layout.** Body parts are direct children of the model, so the bat's radius query and the FX script find them.

### Placement (my call)

| Where | Creatures | Area (`bounds` / `avoid` from SkyCastle refs) |
|---|---|---|
| Courtyard | 2 knights | `courtyard`, avoiding the keep's box (`floorBounds[1]` widened to the keep walls) |
| F1 Great Hall | none | The rest stop: Keeper, healing food, the castle lift |
| F2 Library half | 2 ghosts | The west half of `floorBounds[2]` |
| F2 Gallery half | 1 knight | The east half of `floorBounds[2]` |
| F3 Throne room | none | Reserved for the Phase 4 boss |
| Around each of the 3 towers | 2 bats | Outside the tower walls: tower x/z ± 20, clipped to `courtyard`, 3–16 studs above the platform. The tower itself is an `avoid` box. |
| Tower decks | none | Ledges 5 studs wide, 44 studs up, with a 2-stud parapet. The lift opens onto them and the beacon is lit there. No place for a fight. |

- That's 11 castle creatures. All spawn with `opts.mode = "castle"` and `opts.questId = "castle"`.
- **The first plan put bats on the tower decks (my call to move them).** The builder check showed the decks are where the tower lifts open and where the `keeper_key` lines appear. A knockback there could throw her off the tower.
- **Spawning.**
  - `SkyCastle.build()` returns a new `creatureSpots` ref, a list of `{ kind, position, bounds, avoid }` entries.
  - Main spawns each through `EnemyAI.spawn`, next to the other `spawnAll()` calls.
  - SkyCastle doesn't require EnemyAI.
- **Safe arrivals (my call).** `SkyCastle` adds invisible, non-colliding `CreatureSafe` parts at every castle arrival:

| Arrival | `SafeRadius` |
|---|---|
| The gate | 20 |
| The Sky Portal landing | 12 (also covers the Home portal pad, 10 studs away) |
| The castle lift's F2 doorway | 12 |
| Each tower's ground-floor door | 12 |

  The F1 and F3 lift doors and the tower decks have no creatures.

### Quest step `clear_castle`

- **Where it goes.** It is added after `find_key`, with trigger `{ kind = "defeated", id = "castle", count = 5 }`. Phase 4 later appends `defeat_boss`.
- **Text.** A title, the step text, the Keeper's `hint_clear_castle` line and a reward in line with the other castle steps all go in `StoryContent`. The builder writes the wording, in the Keeper's voice.
- **Counting.** Every helper on a defeat gets the event, so friends progress together. `count` progress lasts one session, the same as every other count step. Five defeats is a few minutes' play.

### Client additions

CreatureFX gives ghosts a fade-in "!" and bats a squeak in place of the growl. It also gives a ghost that is carrying food a small bobbing food icon, driven by a `CarryingFood` attribute.

---

## Left to the builder

- Exact wording of toasts and of the `clear_castle` step and hint.
- The look of the knight, ghost and bat models, built from parts in the style of the existing wolf, bear and occultist builders.
- Search look-around motion, wander-goal retries, and how the loop spreads path requests (at most one per creature per 1.5 s).
- The `hasLineOfSight` ray origin (eye height) and target point (HRP).
- Spawn points inside each castle area.
- Agent radius and height per kind.
- Whether `CreatureFX` finds creatures by tag or by attribute scan.

## Tests (specs to write)

**3a**
- `NpcUtil_spec`:
  - the 3D footprint (true at y = 60.5, false at y = 302);
  - `hasLineOfSight` with the mock's `_raycastResult` blocked and clear;
  - `damageNpc` tags the hitter, refreshes `At`, and sets `LastHitBy`;
  - a hit from a safe spot, or from outside `AreaMin`/`AreaMax`, still damages but records no hitter;
  - a counting hit clears the attacker's reading grace;
  - `canBeAttacked` is false inside a safe spot and during a reading grace;
  - `followPath` with `NoPath` falls back to a direct `MoveTo`.
- `ToolUtil_spec` / `QuestSystem_spec` / `ChristmasMystery_spec`:
  - `ShowDialogue` and `ShowLetter` start a reading grace of the right length (min 4, max 12);
  - a second grace within 20 s is refused.
- `EnemyAI_spec`. The 7 `Touched` tests are rewritten as attack tests:
  - **Wind-up and dodging:**
    - the wind-up sets `AttackState`;
    - no damage when the target left range during the wind-up;
    - no damage without line of sight;
    - no damage inside a safe spot;
    - damage by kind (10/15/20);
    - a stagger cancels the wind-up.
  - **Food knock-out:**
    - one food item knocked out, keeping its metadata;
    - a player without food loses nothing.
  - **Defeat rewards:**
    - killer and helpers within 10 s are paid, and a stale hitter is not;
    - paid once per death;
    - a `defeated` quest event fires with the kind.
  - **Sight and aggro:**
    - hearing within 12 studs through a wall;
    - no notice through a wall beyond 12;
    - aggro on a player without food.
  - **Unchanged:**
    - outdoor guard-radius behaviour;
    - the existing `MoveTo(hrp.Position)` tests still pass (the path status is `NoPath`).
- `HunterAI_spec`:
  - a catch resets every guard chasing that player;
  - no catch without line of sight;
  - no catch during a reading grace;
  - path following is delegated.
- `BatCombat_spec` / `ChestSystem_spec`: hits go through `damageNpc`, and only the bat staggers.
- `FoodInventory_spec` / `ToolUtil_spec`: `dropFoodTool` keeps the price metadata, and FoodInventory still drops food the same way.
- `WorldModels_spec`: no world script kills on touch or calls `TakeDamage`.
- `Config_spec`: every kind has the required fields, and the old pins still hold.

**3b**
- `EnemyAI_spec`:
  - castle goals stay inside `bounds` and outside `avoid`;
  - the ghost steals one item, flees, and drops it on defeat with its metadata;
  - a flier uses Align constraints and never calls `MoveTo`.
- `SkyCastle_spec`:
  - every `creatureSpots` entry lies inside its bounds;
  - none is on F1, F3 or a tower deck;
  - every castle arrival (gate, portal landing, castle-lift F2 door, tower doors) has a `CreatureSafe` part, and no spawn is inside one.
- `EnemyAI_spec`: a bat's landed hit causes no knockback.
- `QuestSystem_spec`: `clear_castle` counts `defeated:castle` from helpers and ignores `defeated:wolf`.
- `StoryContent_spec`: the new step's ids and its hint exist.

## Docs

- **README:** how creatures fight (the "!", dodging, health bars, rewards, knocked-out food); safe spots; the castle creatures.
- **CLAUDE.md:**
  - `NpcUtil.damageNpc` is the only way to damage an NPC;
  - creature kinds and `opts.mode`;
  - the `AttackState` and `CreatureSafe` conventions;
  - the reading grace: every new `ShowDialogue` / `ShowLetter` sender calls `ToolUtil.startReadingGrace`;
  - only fair hits count, through the `AreaMin` / `AreaMax` attributes;
  - `ToolUtil.dropFoodTool`;
  - the zombie's scripts are gone.
