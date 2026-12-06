# Phase 3 Creatures Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make creature fights fair and readable, and fill the Sky Castle with creatures.
- **Fair fights:** a telegraphed wind-up you can dodge, one food item knocked out per hit, sight and hearing, pathing, rewards for helpers, safe spots and a reading grace.
- **Castle creatures:** knights, ghosts and bats, plus a `clear_castle` quest step.

**Architecture:**
- **NpcUtil** gains the shared NPC rules: 3D footprint, safe spots, line of sight, `canBeAttacked`, `followPath` (moved from HunterAI), `damageNpc` with `Hitter` tags, and `recentHitters`.
- **EnemyAI** gets a single controller loop per creature with states (wander, chase, search, windup, resolve, recover, stagger), driven by a `Config.CREATURE_KINDS` table.
- **Damage.** All NPC damage goes through `NpcUtil.damageNpc`.
- **Client.** A new `CreatureFX` client script renders the `AttackState` telegraph locally.
- **The castle** (Part B) adds kinds, a castle area mode, fliers, and SkyCastle `creatureSpots` that Main spawns.

**Tech Stack:** Luau with Rojo 7.4.4. busted on LuaJIT with `tests/mock/RobloxMock.lua`. selene 0.27.1. StyLua 0.20.0.

**Spec:** [docs/superpowers/specs/2026-12-06-creatures-design.md](../specs/2026-12-06-creatures-design.md)

## Global Constraints

- **Git**
  - **Part A** (Tasks 1–11) is built on `feature/creatures`, which already holds the design commit and is based on `feature/christmas-mystery`.
  - **Part B** (Tasks 12–17) is built on `feature/castle-creatures`, cut from the end of Part A.
  - Commit once per task. Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
  - Never commit `stylua.exe` or `stylua.zip`.
  - **Never push or open a PR.** The user decides releases.
- **CLAUDE.md rules**
  - Dependencies come in through `init`. Only stateless helpers are required directly: `NpcUtil`, `ToolUtil`, `BuildUtil`.
  - One controller loop per NPC owns every `MoveTo`, and stops on `Destroying` or `Humanoid.Died`.
  - Use `AssemblyLinearVelocity` for knockback.
  - Use only `task.*`.
  - `os.clock` debounces are nil-safe (`if last and now - last < cd`).
  - Cosmetic effects go on the client.
  - Text for one player goes through `ToolUtil.notify`.
- **LuaJIT-safe code.** Everything under `src/server/modules` and `src/shared` is loaded by specs.
  - Don't use `+=`, `continue`, type annotations, backtick strings, `math.clamp`, `table.find` or `string.split`.
  - The mock's `Vector3` has no unary minus and no division: write `v * -1` and `v * (1 / n)`.
  - If a Roblox API is missing from the mock, extend `RobloxMock.lua`.
- **Pinned values that must not change:** `Config.HIT_DAMAGE = 15`, `DETECTION_RANGE = 80`, `HIT_DEBOUNCE > 0`, and the 3 `LEVEL_SPEEDS` entries.
- **New Config values (exact):**
  - `CREATURE_HEARING_RANGE = 12`
  - `CREATURE_SAFE_RADIUS = 12`
  - `CREATURE_STAGGER = 0.4`
  - `CREATURE_HELPER_WINDOW = 10`
  - `CREATURE_SEARCH_TIME = 4`
  - `READING_GRACE_PER_LINE = 2.5`
  - `READING_GRACE_MIN = 4`
  - `READING_GRACE_MAX = 12`
  - `READING_GRACE_COOLDOWN = 20`
  - `DROPPED_FOOD_LIFETIME = 60`
- **Names (exact)**
  - The tag `NpcUtil.SAFE_TAG = "CreatureSafe"`, with the part attribute `SafeRadius`.
  - Model attributes: `IsCreature`, `CreatureKind`, `AreaMin`, `AreaMax`, `AttackState` (`"windup"` / `"strike"` / `"miss"` / nil), `LastHitBy`, `LastHitAt`, `LastHitStagger`, and `CarryingFood` (Part B).
  - Player attributes: `ReadingUntil` and `ReadingGraceAt`.
  - `Hitter` `ObjectValue` children carry the attribute `At`.
- **Public place.** No player `Name` or `DisplayName` in any text.
- **Running tests**
  - The suite is `busted`. On this machine run a spec with `sh $SUITE <spec>`, where `SCRATCH=C:/Users/2ndst/AppData/Local/Temp/claude/s/947945648380/scratchpad` and `SUITE=$SCRATCH/ci/suite.sh`. It runs busted in Docker and prints the `successes /` line and any failures.
  - The full CI check is `sh $SCRATCH/ci/check.sh`, which runs busted and `selene src/` and checks StyLua on an LF copy.
  - The build is `./rojo.exe build default.project.json -o C:/Users/2ndst/AppData/Local/Temp/claude/s/947945648380/scratchpad/check.rbxl`.
- **Formatting.** Format only the files you changed: `./stylua.exe <files>`. Never `./stylua.exe src/`. `src/` uses tabs; specs use spaces.

## Review Focus

1. **A target who respawns, leaves or dies during a wind-up.** No error. The attack misses and the creature goes back to wander. Pinned in Task 8.
2. **Safe spots or `avoid` boxes that cover a creature's whole area.** Wander-goal picking gives up after a bounded number of tries instead of hanging the server. Pinned in Task 7, and again for castle areas in Task 12.
3. **A helper who leaves before the kill.** They aren't paid, everyone else is, and there's no error. Pinned in Tasks 3 and 9.
4. **A creature destroyed mid-wind-up.** The loop ends and no strike lands afterwards. Pinned in Task 8.
5. **An attacker outside the creature's area, or a hit that doesn't count.** No chase out of the area and no stagger. Pinned in Tasks 3 and 8.

---

# Part A: Fair fights (branch `feature/creatures`, PR #20)

### Task 1: NpcUtil safety and sight helpers, plus the new Config values

**Files:**
- Modify: `src/server/modules/NpcUtil.lua`
- Modify: `src/server/modules/Config.lua` (creature section, near `CREATURE_GUARD_RADIUS`)
- Test: `tests/spec/NpcUtil_spec.lua`

**Interfaces:**
- **Produces:**
  - `NpcUtil.SAFE_TAG`
  - `NpcUtil.insideHotelFootprint(config, position) -> boolean`, now 3D
  - `NpcUtil.inSafeSpot(config, position) -> boolean`
  - `NpcUtil.hasLineOfSight(fromPos, toPart, ignoreList) -> boolean`
  - The Config values listed in Global Constraints. Every one is added in this task.

- [ ] **Step 1: Write the failing tests** in `NpcUtil_spec.lua`.
  - Keep the existing `c + Vector3.new(10, 60, -10)` assertion. Y 60.5 is inside the new band, which runs from -4.5 to 90.5.
  - Add these tests:

```lua
it("is false above the hotel, e.g. in the Sky Castle", function()
    local Config, NpcUtil = loadConfig(), loadNpcUtil()
    assert.is_false(NpcUtil.insideHotelFootprint(Config, Vector3.new(0, 302, 150)))
end)

describe("inSafeSpot", function()
    local function safePart(pos, radius)
        local p = Instance.new("Part"); p.Position = pos; p.Parent = workspace
        if radius then p:SetAttribute("SafeRadius", radius) end
        game:GetService("CollectionService"):AddTag(p, "CreatureSafe")
        return p
    end
    before_each(function() resetServices(); resetWorkspace() end)

    it("is true within CREATURE_SAFE_RADIUS (12) of a tagged part", function()
        local Config, NpcUtil = loadConfig(), loadNpcUtil()
        safePart(Vector3.new(100, 0, 0))
        assert.equals("CreatureSafe", NpcUtil.SAFE_TAG)
        assert.is_true(NpcUtil.inSafeSpot(Config, Vector3.new(111, 0, 0)))
        assert.is_false(NpcUtil.inSafeSpot(Config, Vector3.new(113, 0, 0)))
    end)
    it("uses the part's SafeRadius attribute when set", function()
        local Config, NpcUtil = loadConfig(), loadNpcUtil()
        safePart(Vector3.new(0, 0, 0), 20)
        assert.is_true(NpcUtil.inSafeSpot(Config, Vector3.new(19, 0, 0)))
    end)
    it("ignores a tagged part that was removed from the world", function()
        local Config, NpcUtil = loadConfig(), loadNpcUtil()
        safePart(Vector3.new(0, 0, 0)):Destroy()
        assert.is_false(NpcUtil.inSafeSpot(Config, Vector3.new(1, 0, 0)))
    end)
end)

describe("hasLineOfSight", function()
    before_each(function() resetWorkspace() end)
    it("is clear when the ray hits nothing", function()
        local target = Instance.new("Part"); target.Position = Vector3.new(10, 0, 0)
        assert.is_true(loadNpcUtil().hasLineOfSight(Vector3.new(0, 0, 0), target, {}))
    end)
    it("is blocked when the ray hits a wall", function()
        local target = Instance.new("Part"); target.Position = Vector3.new(10, 0, 0)
        workspace._raycastResult = { Instance = Instance.new("Part"), Position = Vector3.new(5, 0, 0) }
        assert.is_false(loadNpcUtil().hasLineOfSight(Vector3.new(0, 0, 0), target, {}))
    end)
end)
```

  Also add a `Config_spec` test: the ten new constants equal the values in Global Constraints.

- [ ] **Step 2: Run them and watch them fail.**
  - Run: `sh $SUITE tests/spec/NpcUtil_spec.lua tests/spec/Config_spec.lua`
  - Expected: failures, including `attempt to call field 'inSafeSpot' (a nil value)`.

- [ ] **Step 3: Implement.**
  - **`insideHotelFootprint`.** Add the Y band: `position.Y >= center.Y - 5` and `position.Y <= center.Y + config.HOTEL_SIZE.Y + 15`.
  - **`inSafeSpot`.** Loop `CollectionService:GetTagged(NpcUtil.SAFE_TAG)`, skip parts whose `Parent` is nil, and compare the 3D distance with `part:GetAttribute("SafeRadius") or config.CREATURE_SAFE_RADIUS`.
  - **`hasLineOfSight`.** Raycast from `fromPos` along `toPart.Position - fromPos` with `RaycastParams` set to Exclude `ignoreList`. It's clear when the result is nil.

- [ ] **Step 4: Run the tests again.**
  - Run: `sh $SUITE tests/spec/NpcUtil_spec.lua tests/spec/Config_spec.lua`, then the whole suite with `sh $SUITE`.
  - Expected: all pass. EnemyAI and HunterAI specs still pass, because their positions are at Y 5 or less.

- [ ] **Step 5: Commit** `NpcUtil.lua`, `Config.lua` and both specs: `feat(creatures): 3D hotel footprint, safe spots and line of sight in NpcUtil`.

### Task 2: Reading grace, and tagging letters and messengers as safe spots

**Files:**
- Modify: `src/server/modules/ToolUtil.lua`
- Modify: `src/server/modules/NpcUtil.lua`
- Modify: `src/server/modules/QuestSystem.lua` (`fireClient`, line 49; `attachLetter`, line 293)
- Modify: `src/server/modules/ChristmasMystery.lua` (`fireClient`, line 63)
- Modify: `src/server/modules/MysteryModels.lua` (`buildMessenger`, line 249)
- Test: `tests/spec/ToolUtil_spec.lua`, `tests/spec/NpcUtil_spec.lua`, `tests/spec/QuestSystem_spec.lua`, `tests/spec/ChristmasMystery_spec.lua`

**Interfaces:**
- **Consumes:** Task 1's `NpcUtil.inSafeSpot` and `NpcUtil.SAFE_TAG`, and the `READING_GRACE_*` constants.
- **Produces:**
  - `ToolUtil.startReadingGrace(config, player, lineCount) -> boolean`, true when granted. A `lineCount` of nil means `READING_GRACE_MAX`.
  - `ToolUtil.inReadingGrace(player) -> boolean`
  - `ToolUtil.endReadingGrace(player)`
  - `NpcUtil.canBeAttacked(config, player, position) -> boolean`

- [ ] **Step 1: Write the failing tests.** Use a fake `os.clock` with `clock.now`, restored in `after_each`.

```lua
-- ToolUtil_spec
it("startReadingGrace lasts 2.5 s per line, at least 4 and at most 12", function()
    local p = Instance.new("Player")
    clock.now = 100
    assert.is_true(ToolUtil.startReadingGrace(Config, p, 1))   -- 4 s (min)
    assert.equals(104, p:GetAttribute("ReadingUntil"))
    local q = Instance.new("Player")
    ToolUtil.startReadingGrace(Config, q, 3)                     -- 7.5 s
    assert.equals(107.5, q:GetAttribute("ReadingUntil"))
    local r = Instance.new("Player")
    ToolUtil.startReadingGrace(Config, r, nil)                   -- letter: max
    assert.equals(112, r:GetAttribute("ReadingUntil"))
end)
it("refuses a second grace within READING_GRACE_COOLDOWN (20 s), allows it after", function()
    local p = Instance.new("Player")
    clock.now = 0.5   -- os.clock starts near 0: the first grace must still be granted
    assert.is_true(ToolUtil.startReadingGrace(Config, p, 2))
    clock.now = 10
    assert.is_false(ToolUtil.startReadingGrace(Config, p, 2))
    clock.now = 21
    assert.is_true(ToolUtil.startReadingGrace(Config, p, 2))
end)
it("inReadingGrace is true until ReadingUntil and false after endReadingGrace", function()
    local p = Instance.new("Player"); clock.now = 0
    ToolUtil.startReadingGrace(Config, p, 2)
    clock.now = 4.9; assert.is_true(ToolUtil.inReadingGrace(p))
    ToolUtil.endReadingGrace(p); assert.is_false(ToolUtil.inReadingGrace(p))
end)

-- NpcUtil_spec
it("canBeAttacked is false inside a safe spot and during a reading grace", ...)
--   player outside any spot, no grace → true; same position near a tagged part → false;
--   away from spots but after startReadingGrace → false.

-- QuestSystem_spec
it("starts a reading grace when the Keeper speaks or a letter opens", ...)
--   talkToKeeper(player) → player:GetAttribute("ReadingUntil") ~= nil.
--   A fresh player who reads a letter → ReadingUntil == now + 12.
it("tags every letter part CreatureSafe", ...)
--   after attachLetter / placeLetter, the part is in CollectionService:GetTagged("CreatureSafe").

-- ChristmasMystery_spec
it("starts a reading grace when a messenger speaks", ...)
it("tags each messenger's Body part CreatureSafe", ...)
```

- [ ] **Step 2: Run them and watch them fail.**
  - Run: `sh $SUITE tests/spec/ToolUtil_spec.lua tests/spec/NpcUtil_spec.lua tests/spec/QuestSystem_spec.lua tests/spec/ChristmasMystery_spec.lua`
  - Expected: failures on the missing functions and attributes.

- [ ] **Step 3: Implement.**
  - **ToolUtil.** Grace is granted unless `ReadingGraceAt` is set and `now - ReadingGraceAt < READING_GRACE_COOLDOWN`. Granting sets both attributes.
  - **NpcUtil.** `canBeAttacked` is `not inSafeSpot(config, position) and not ToolUtil.inReadingGrace(player)`. NpcUtil now requires ToolUtil, which never requires NpcUtil.
  - **QuestSystem and ChristmasMystery `fireClient`.** When `eventName` is `"ShowDialogue"`, call `startReadingGrace(Config, player, #payload.lines)`. When it is `"ShowLetter"`, call it with `nil`.
  - **Safe-spot tags.** QuestSystem `attachLetter` and MysteryModels `buildMessenger` add `NpcUtil.SAFE_TAG`, to the letter part and to the returned `body` respectively.

- [ ] **Step 4: Run the four specs, then the whole suite.** Expected: all pass.

- [ ] **Step 5: Commit**: `feat(creatures): reading grace and safe spots on letters and messengers`.

### Task 3: All NPC damage goes through `NpcUtil.damageNpc`

**Files:**
- Modify: `src/server/modules/NpcUtil.lua`
- Modify: `src/server/modules/BatCombat.lua:194-212`
- Modify: `src/server/modules/ChestSystem.lua:331-337`
- Test: `tests/spec/NpcUtil_spec.lua`, `tests/spec/BatCombat_spec.lua`, `tests/spec/ChestSystem_spec.lua`

**Interfaces:**
- **Consumes:** `inSafeSpot` and `ToolUtil.endReadingGrace`.
- **Produces:**
  - `NpcUtil.damageNpc(config, model, attacker, amount, stagger) -> boolean`. It returns true when the hit counted.
  - `NpcUtil.recentHitters(model, window) -> { Player }`. It lists players whose `Hitter.At` is within `window` seconds of `os.clock()` and who are still in the game (`Players:GetPlayerByUserId(p.UserId) == p`).

- [ ] **Step 1: Write the failing tests.**
  - Use a fake clock.
  - The helper `npcAt(pos, areaMin, areaMax)` builds a Model with a Humanoid and sets the area attributes when given.
  - The helper `attackerAt(pos)` builds a `Player` with a Character model containing a `HumanoidRootPart` and adds it to `Players._playerList`.

```lua
it("always deals the damage", function()            -- counted or not
    local npc = npcAt(Vector3.new(0,0,0), Vector3.new(-10,-10,-10), Vector3.new(10,10,10))
    NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(500,0,0)), 20, false)
    assert.equals(80, npc:FindFirstChildOfClass("Humanoid").Health)
end)
it("a hit from inside the area counts: tags the hitter, stamps At and LastHit*", function()
    clock.now = 50
    local p = attackerAt(Vector3.new(5,0,0))
    local npc = npcAt(Vector3.new(0,0,0), Vector3.new(-10,-10,-10), Vector3.new(10,10,10))
    assert.is_true(NpcUtil.damageNpc(Config, npc, p, 20, true))
    local tag = npc:FindFirstChild("Hitter")
    assert.equals(p, tag.Value); assert.equals(50, tag:GetAttribute("At"))
    assert.equals(p.UserId, npc:GetAttribute("LastHitBy"))
    assert.equals(50, npc:GetAttribute("LastHitAt"))
    assert.is_true(npc:GetAttribute("LastHitStagger"))
end)
it("a second hit by the same player refreshes one tag", ...)            -- one Hitter child, At updated
it("a hit from outside AreaMin/AreaMax does not count and sets no LastHitBy", ...)
it("a hit from inside a safe spot does not count", ...)
it("a model without area attributes (a guard) counts every hit", ...)
it("a counted hit ends the attacker's reading grace", ...)
it("recentHitters lists hitters within the window only", ...)   -- At 0 and 8, now 12, window 10 → only the second
it("recentHitters skips a hitter who left the game", ...)       -- removed from Players._playerList → excluded

-- BatCombat_spec
it("damages a creature through damageNpc, with stagger", ...)
--   creature model (IsCreature) in range → Health -BAT_DAMAGE, Hitter tag present, LastHitStagger == true
-- ChestSystem_spec
it("a gun hit on a creature counts but never staggers", ...)
--   guardInLineOfFire-style creature → Hitter tag present, LastHitStagger == false
```

- [ ] **Step 2: Run them and watch them fail.**
  - Run: `sh $SUITE tests/spec/NpcUtil_spec.lua tests/spec/BatCombat_spec.lua tests/spec/ChestSystem_spec.lua`
  - Expected: failures; `damageNpc` is nil.

- [ ] **Step 3: Implement `damageNpc` and `recentHitters`.**
  - A hit counts when the attacker has a character `HumanoidRootPart`, that position is inside `AreaMin`/`AreaMax` (component-wise; skipped when either attribute is missing), and it is not in a safe spot.
  - Only a counted hit creates or refreshes the tag, sets `LastHitBy`, `LastHitAt` and `LastHitStagger`, and calls `ToolUtil.endReadingGrace`.
  - BatCombat calls `NpcUtil.damageNpc(Config, model, player, Config.BAT_DAMAGE, true)`. ChestSystem calls `damageNpc(..., damage, false)`.

- [ ] **Step 4: Run the three specs, then the whole suite.** Expected: all pass. The existing guard tests are unchanged.

- [ ] **Step 5: Commit**: `feat(creatures): route NPC damage through NpcUtil.damageNpc with hitter tags`.

### Task 4: `followPath` moves to NpcUtil, and the Hunter Guard fixes

**Files:**
- Modify: `src/server/modules/NpcUtil.lua`
- Modify: `src/server/modules/HunterAI.lua` (delete `computePath` and `followPath` at lines 196–250; change `catchPlayer` at 157 and the CHASE branch at 299)
- Test: `tests/spec/NpcUtil_spec.lua`, `tests/spec/HunterAI_spec.lua`

**Interfaces:**
- **Consumes:** `hasLineOfSight`, `canBeAttacked`, and `ToolUtil.inReadingGrace`.
- **Produces:** `NpcUtil.followPath(state, humanoid, root, targetPos, agent)`.
  - `state.path` is the cache.
  - `agent` is `{ radius, height }` or nil, which means 1.5 and 5.
  - Paths are recomputed after 1.5 s or 8 studs of target drift, and waypoints count as reached within 3 studs. These are the constants moved from HunterAI.

- [ ] **Step 1: Write the failing tests.**

```lua
-- NpcUtil_spec
it("followPath falls back to a direct MoveTo when no path is found", ...)
--   PathfindingService._status nil (NoPath) → humanoid MoveTo called with targetPos
it("followPath walks to waypoint 2 of a found path and passes the agent size", ...)
--   _status = Enum.PathStatus.Success, _waypoints = {{Position=a},{Position=b},{Position=c}}
--   → MoveTo(b); the path's _params.AgentRadius == agent.radius
```

  In `HunterAI_spec`, add a helper `spawnGuardsWithLoops(HunterAI)` that captures each `task.spawn`'d loop, and `tickGuard(loop)` that runs one pass, like `runOneTick` in `EnemyAI_spec`. Put guards in CHASE with `RemoteEvents.FoodStolenServer:Fire(player, foodPos)`.

```lua
it("a catch ends the chase of every guard chasing that player", ...)
--   two guards chasing P; P within GUARD_CATCH_RANGE of guard 1 → tick guard 1 (P's food confiscated)
--   → tick guard 2: its WalkSpeed is GUARD_PATROL_SPEED (RETURN), not GUARD_CHASE_SPEED
it("does not catch through a wall", ...)        -- workspace._raycastResult = a wall → P keeps their food
it("does not catch during a reading grace", ...) -- ToolUtil.startReadingGrace(Config, P, 2) first → P keeps their food
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/NpcUtil_spec.lua tests/spec/HunterAI_spec.lua`.

- [ ] **Step 3: Implement.**
  - **Move the path code.** Move `computePath` and `followPath` into NpcUtil. `CreatePath` goes inside the `pcall` with `ComputeAsync`. HunterAI calls `NpcUtil.followPath(data, humanoid, torso, targetPos, nil)`.
  - **Catch rules.** In the CHASE branch, a catch needs `dist <= GUARD_CATCH_RANGE`, plus `NpcUtil.hasLineOfSight(torso.Position, targetHRP, { model, target.Character })`, plus `not ToolUtil.inReadingGrace(target)`. Safe spots are deliberately not checked.
  - **Reset every guard.** `catchPlayer` calls `endChase(d)` for every `guardData` entry whose `target == player`.

- [ ] **Step 4: Run both specs, then the whole suite.** Expected: all pass.

- [ ] **Step 5: Commit**: `feat(guards): shared path following; a catch resets every chasing guard and needs line of sight`.

### Task 5: `ToolUtil.dropFoodTool`, extracted from FoodInventory

**Files:**
- Modify: `src/server/modules/ToolUtil.lua`
- Modify: `src/server/modules/FoodInventory.lua:17-44, 101-103`
- Modify: `src/server/modules/Config.lua` (`DROPPED_FOOD_LIFETIME` was added in Task 1; FoodInventory's local constant goes)
- Test: `tests/spec/ToolUtil_spec.lua`

**Interfaces:**
- **Produces:** `ToolUtil.dropFoodTool(config, remoteEvents, tool, position) -> boolean`.
  - It spawns the pickup through `spawnFoodPickup` with the tool's `CurrentSellPrice`, `StoredAtLevel` and `Multiplied`, its handle size, the name `<food>_Dropped`, `lifetime = config.DROPPED_FOOD_LIFETIME` and `maxCarried = config.MAX_FOOD_CARRIED`.
  - On success it **destroys the tool**. It returns false and leaves the tool alone for an unknown food type.

- [ ] **Step 1: Write the failing tests.**

```lua
it("dropFoodTool keeps the price data and removes the tool", function()
    local foodType = Config.FOOD_TYPES[1]
    local tool = ToolUtil.makeFoodTool(foodType, { currentPrice = 99, storedAtLevel = 2, multiplied = true })
    tool.Parent = backpack
    assert.is_true(ToolUtil.dropFoodTool(Config, nil, tool, Vector3.new(1, 2, 3)))
    assert.is_nil(tool.Parent)
    local drop = workspace:FindFirstChild(foodType.name .. "_Dropped")
    drop:FindFirstChildOfClass("ProximityPrompt").Triggered:_fire(picker)
    local h = picker.Backpack:GetChildren()[1]:FindFirstChild("Handle")
    assert.equals(99, h:GetAttribute("CurrentSellPrice"))
    assert.equals(2, h:GetAttribute("StoredAtLevel"))
    assert.is_true(h:GetAttribute("Multiplied"))
end)
it("dropFoodTool refuses a tool of an unknown food type", ...)  -- returns false, tool kept
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/ToolUtil_spec.lua`.

- [ ] **Step 3: Implement it, and make FoodInventory's DropFood handler call `ToolUtil.dropFoodTool(Config, RemoteEvents, foodTool, hrp.Position + Vector3.new(0, -2, 0))`.**

- [ ] **Step 4: Run the whole suite.** Expected: all pass.

- [ ] **Step 5: Commit**: `refactor(food): ToolUtil.dropFoodTool shared by dropping and creature hits`.

### Task 6: `Config.CREATURE_KINDS` for the hotel kinds

**Files:**
- Modify: `src/server/modules/Config.lua`
- Test: `tests/spec/Config_spec.lua`

**Interfaces:**
- **Produces:**
  - `Config.CREATURE_LEVEL_KINDS = { "wolf", "bear", "occultist" }`
  - `Config.SCORE_DEFEAT = { wolf = 5, bear = 10, occultist = 15 }`
  - `Config.CREATURE_KINDS[kind]`, with the fields `label`, `hp`, `damage`, `windup`, `attackRange`, `recover`, `speeds`, `targets`, `foodKnock`, `knockback`, `reward`, `agent` and `flies`.
  - The tables use **named keys**: `knockback = { horizontal = 50, up = 20 }`, `reward = { money = 10, score = … }` and `agent = { radius = 2, height = 3 }`. In the table below, `{a, b}` is shorthand for those keys in that order.

| kind | label | hp | damage | windup | attackRange | recover | speeds | targets | foodKnock | knockback | reward | agent |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wolf | `"wolf"` | 80 | 10 | 0.7 | 6 | 1.0 | `LEVEL_SPEEDS[1]` | `"food"` | 1 | {50, 20} | {10, SCORE_DEFEAT.wolf} | {2, 3} |
| bear | `"bear"` | 120 | `HIT_DAMAGE` | 0.7 | 6 | 1.0 | `LEVEL_SPEEDS[2]` | `"food"` | 1 | {50, 20} | {20, SCORE_DEFEAT.bear} | {3, 5} |
| occultist | `"occultist"` | 100 | 20 | 0.7 | 6 | 1.0 | `LEVEL_SPEEDS[3]` | `"food"` | 1 | {50, 20} | {35, SCORE_DEFEAT.occultist} | {2, 6} |

`flies = false` for all three.

- [ ] **Step 1: Write the failing tests.**

```lua
it("maps the three hotel levels to wolf, bear and occultist", function()
    assert.are.same({ "wolf", "bear", "occultist" }, Config.CREATURE_LEVEL_KINDS)
end)
it("gives every kind the fields EnemyAI reads", function()
    for name, k in pairs(Config.CREATURE_KINDS) do
        for _, f in ipairs({ "label", "hp", "damage", "windup", "attackRange", "recover", "speeds",
                             "targets", "foodKnock", "knockback", "reward", "agent" }) do
            assert.not_nil(k[f], name .. "." .. f)
        end
        assert.is_true(k.targets == "food" or k.targets == "any", name)
        assert.is_true(k.speeds.chase > k.speeds.wander, name)
        assert.equals(Config.SCORE_DEFEAT[name], k.reward.score)
    end
end)
it("uses the user's damage and money: 10/15/20 and 10/20/35", function()
    local k = Config.CREATURE_KINDS
    assert.are.same({ 10, 15, 20 }, { k.wolf.damage, k.bear.damage, k.occultist.damage })
    assert.are.same({ 10, 20, 35 }, { k.wolf.reward.money, k.bear.reward.money, k.occultist.reward.money })
    assert.equals(0.7, k.wolf.windup)
end)
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/Config_spec.lua`.
- [ ] **Step 3: Add the table** after `LEVEL_SPEEDS` and `HIT_DAMAGE`, so the references resolve.
- [ ] **Step 4: Run `sh $SUITE tests/spec/Config_spec.lua`.** Expected: all pass, including the old pins.
- [ ] **Step 5: Commit**: `feat(creatures): creature kinds table in Config`.

### Task 7: EnemyAI, part 1: kinds, areas, health bars, noticing and movement

**Files:**
- Modify: `src/server/modules/EnemyAI.lua` (`makeBehaviour` at 349 and `spawn` at 382; the `Touched` handler at 413–460 is deleted)
- Test: `tests/spec/EnemyAI_spec.lua`

**Interfaces:**
- **Consumes:** `CREATURE_KINDS`, `CREATURE_LEVEL_KINDS`, `inSafeSpot`, `canBeAttacked`, `hasLineOfSight` and `followPath`.
- **Produces:**
  - `EnemyAI.spawn(name, startPosition, Config, levelOrKind, opts) -> Model`.
    - `levelOrKind` is a number (mapped through `CREATURE_LEVEL_KINDS`) or a kind name.
    - `opts` may be nil; `opts.mode` is `"hotel"`, `"outdoor"` or `"castle"`. Part B adds castle mode.
  - The model attributes `IsCreature = true`, `CreatureKind`, and `AreaMin`/`AreaMax`:
    - hotel: the footprint X/Z with the floor's Y band, `floorY ± FLOOR_HEIGHT*0.6`;
    - outdoor: spawn ± `CREATURE_GUARD_RADIUS` in X/Z, and ± `FLOOR_HEIGHT*0.6` in Y.
  - The controller state is a table `ctrl` local to the spawned loop, with fields `state`, `target`, `aggro`, `lastSeen`, `path` and `stateAt`. The loop ticks every 0.25 s.

- [ ] **Step 1: Update the spec helpers and write the failing tests.**
  - **`makePlayer`.** It now builds `Instance.new("Player")`, then sets `Name`, `UserId`, `Character` and `Backpack` on it, so players have attributes. The character table is unchanged.
  - **Fake clock.** `local clock = { now = 0 }`. `before_each` sets `os.clock = function() return clock.now end`, and `after_each` restores it.
  - **`runTicks(loop, n, between)`.** It replaces `task.wait` to advance `clock.now` by its argument (default 0.25) and stops with `STOP_AFTER_ONE_TICK` after `n` waits. `between(i)` runs before tick `i + 1`, so a test can move players between ticks. `runOneTick(loop)` becomes `runTicks(loop, 1)`.
  - **Delete the 8 tests** under "touch handler: damage", "touch handler: food confiscation" (except the `IsCreature` test, which moves to "spawn") and "touch handler: debounce". Task 8 adds their replacements.
  - **Keep** the "outdoor guard area" tests unchanged. They must still pass: `workspace._raycastResult` is nil, so sight is clear, and MoveTo is called with the same `hrp.Position` object.

```lua
it("sets the kind's health and an always-on health bar", function()
    local model = EnemyAI.spawn("Growler", Vector3.new(0, 5, 0), Config, 1)
    local h = model:FindFirstChildOfClass("Humanoid")
    assert.equals(80, h.MaxHealth); assert.equals(80, h.Health)
    assert.equals(Enum.HumanoidHealthDisplayType.AlwaysOn, h.HealthDisplayType)
    assert.equals(60, h.HealthDisplayDistance)
    assert.equals("wolf", model:GetAttribute("CreatureKind"))
end)
it("accepts a kind name instead of a level", ...)         -- spawn(..., "bear") → CreatureKind "bear", has RightArm
it("publishes its area as AreaMin/AreaMax", ...)          -- outdoor spawn at (400,5,400): AreaMin.X == 340, AreaMax.X == 460
it("ignores a food carrier behind a wall beyond hearing range", ...)
--   thief 40 studs away, workspace._raycastResult = a wall → after 1 tick WalkSpeed == wander
it("hears a food carrier within 12 studs through a wall", ...)
--   thief 10 studs away, wall → WalkSpeed == chase
it("ignores a food carrier standing in a safe spot", ...)
it("ignores a food carrier during a reading grace", ...)
it("searches the last-seen spot after losing sight, then wanders", ...)
--   tick 1 sees thief at A (chase); between: wall + thief moves 40 studs away
--   → tick 2 MoveTo(A) (search); after CREATURE_SEARCH_TIME more ticks near A → WalkSpeed == wander
it("never picks a wander goal inside a safe spot, and gives up after bounded tries", ...)
--   a safe spot (SafeRadius 500) covers the whole area → runTicks(loop, 3) returns (no hang),
--   and no MoveTo goal lies inside the spot
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/EnemyAI_spec.lua`.

- [ ] **Step 3: Implement.**
  - **Mode.** `mode = opts and opts.mode`. When it is nil, the mode is `"hotel"` if `insideHotelFootprint(Config, startPosition)`, otherwise `"outdoor"`.
  - **Hotel floor.** The floor index comes from the spawn height: `math.floor((startPosition.Y - HOTEL_CENTER.Y) / FLOOR_HEIGHT) + 1`, kept within 1..`FLOOR_COUNT`. Main's hotel loop spawns each level on its own floor, so the result is unchanged.
  - **Behaviour.** `makeBehaviour(Config, startPosition, kind, mode, opts)` returns `{ homeY, inArea(pos), pickGoal(), areaMin, areaMax }`. `inArea` is today's `canSee` geometry, without the food check.
  - **Wander goals.** `pickGoal` tries at most 8 random goals, skipping any `inSafeSpot`. If all 8 fail it returns nil, and the loop stays put this tick.
  - **Noticing.** A player is noticed when:
    - they are `inArea`;
    - `canBeAttacked` is true;
    - `targets == "any"`, or `ToolUtil.hasFood(player)`, or they are the aggro target;
    - and one of these holds: `dist < DETECTION_RANGE` with line of sight from `torso.Position` to the HRP (ignoring the model and the character), or `dist <= CREATURE_HEARING_RANGE`.
  - **Chase.** `humanoid:MoveTo(hrp.Position)` when the line is clear; otherwise `NpcUtil.followPath(ctrl, humanoid, torso, hrp.Position, kind.agent)`.
  - **Search.** Search lasts `CREATURE_SEARCH_TIME` after reaching `lastSeen` (within 4 studs).
  - **Health and attributes.** Set `MaxHealth` and `Health = kind.hp`, `HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn` and `HealthDisplayDistance = 60`. Publish the attributes.
  - **Respawn.** The respawn closure passes `levelOrKind` and `opts` back to `spawn`.

- [ ] **Step 4: Run `sh $SUITE tests/spec/EnemyAI_spec.lua`, then the whole suite.** Expected: all pass.

- [ ] **Step 5: Commit**: `feat(creatures): kinds, areas, health bars, sight and hearing, search`.

### Task 8: EnemyAI, part 2: the telegraphed attack, food knock-out, stagger and aggro

**Files:**
- Modify: `src/server/modules/EnemyAI.lua`
- Test: `tests/spec/EnemyAI_spec.lua`

**Interfaces:**
- **Consumes:** `ToolUtil.dropFoodTool` (Task 5), the `LastHit*` attributes (Task 3), `Config.CREATURE_STAGGER`, and `RemoteEvents.HitFlash`.
- **Produces** the state flow:
  1. **chase → windup** when the target is `dist <= attackRange` and in sight. The creature stops (`MoveTo(torso.Position)`) and sets `AttackState = "windup"`.
  2. **windup → resolve** when `now - stateAt >= kind.windup`. On a hit it sets `AttackState = "strike"`, otherwise `"miss"`.
  3. **resolve → recover.**
  4. **recover → chase or wander** after `kind.recover`. Leaving recover clears `AttackState`.
  - **stagger.** Entered on a new `LastHitAt` with `LastHitStagger == true`. It lasts `CREATURE_STAGGER`, clears `AttackState`, and pushes the torso 20 studs/s away from the attacker. A stagger during windup cancels the attack.
  - **aggro.** A new `LastHitAt` whose attacker (`Players:GetPlayerByUserId(LastHitBy)`) is `inArea` becomes the target, with `ctrl.aggro = player`.

- [ ] **Step 1: Write the failing tests.**
  - These go in a new `describe("attack")`.
  - Each spawns with `spawnWithLoop`, with the thief 4 studs from the torso.
  - Each runs ticks with `runTicks`.
  - Each records `HitFlash` through `remoteEvents.HitFlash.FireClient = function(_, p) ... end`, after `EnemyAI.init(remoteEvents, gameSystems)`.

```lua
it("winds up before it strikes: AttackState is 'windup' and no damage yet", ...)
--   after 1 tick: model:GetAttribute("AttackState") == "windup", player Health == 100
it("deals the kind's damage after the wind-up", ...)
--   levels 1/2/3 → after the wind-up ticks Health is 90 / 85 / 80; AttackState == "strike"
it("misses when the target steps out of range during the wind-up", ...)
--   between(1): move hrp 15 studs away → Health 100, AttackState == "miss"
it("misses when a wall comes between them", ...)            -- between(1): set _raycastResult
it("misses when the target steps into a safe spot", ...)
it("knocks one food item out, keeping its price data, and the rest stays", ...)
--   backpack: 2 makeFoodTool items (one currentPrice 77) → after the strike 1 left in the
--   backpack and a "<food>_Dropped" part in workspace
it("a player without food loses nothing but HP", ...)       -- bat-only backpack keeps the bat
it("pushes the target away by the kind's knockback", ...)   -- hrp.AssemblyLinearVelocity.Y == 20
it("a bat hit during the wind-up cancels the attack (stagger)", ...)
--   between(1): NpcUtil.damageNpc(Config, model, thief, 20, true) → Health 100, AttackState nil
it("turns on an attacker without food", ...)
--   foodless player in area hits it (damageNpc counted) → next tick WalkSpeed == chase
it("does not chase an attacker outside its area", ...)       -- Review Focus 5
--   attacker beyond AreaMax hits (damageNpc not counted) → stays wandering, no stagger
it("misses without error when the target's character is gone mid-wind-up", ...)  -- Review Focus 1
--   between(1): player.Character = nil → no error, AttackState == "miss", then wander
it("stops when destroyed mid-wind-up and never strikes", ...)  -- Review Focus 4
--   between(1): model:Destroy() → the loop returns (runTicks accepts a normal return here), Health 100
```

  `runTicks` takes an `allowReturn` flag for the last case.

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/EnemyAI_spec.lua`.

- [ ] **Step 3: Implement the state flow.**
  - **A landed hit:**
    - `humanoidHit:TakeDamage(kind.damage)` and `HitFlash:FireClient(player)`.
    - For `i = 1, kind.foodKnock`, take `ToolUtil.getFoodTools(player)[1]` and drop it with `dropFoodTool(Config, RemoteEvents, tool, dropPos)`. `dropPos` is `hrp.Position + flatAway * 4 + Vector3.new(0, -2, 0)`, where `flatAway` is the unit X/Z direction from the torso to the player.
    - Knockback: `hrp.AssemblyLinearVelocity = flatAway * kind.knockback.horizontal + Vector3.new(0, kind.knockback.up, 0)`.
  - **What goes.** Delete the old hit `Sound`, the `lastHit` table, and the `Touched` connection.

- [ ] **Step 4: Run `sh $SUITE tests/spec/EnemyAI_spec.lua`, then the whole suite.** Expected: all pass.

- [ ] **Step 5: Commit**: `feat(creatures): telegraphed attack, food knock-out, stagger and aggro`.

### Task 9: EnemyAI, part 3: defeat rewards and the quest event

**Files:**
- Modify: `src/server/modules/EnemyAI.lua` (`init`, and the `stop` callback passed to `respawnOnDeath`)
- Modify: `src/server/Main.server.lua:46`
- Test: `tests/spec/EnemyAI_spec.lua`

**Interfaces:**
- **Consumes:** `NpcUtil.recentHitters`, `GameSystems.addMoney`, `GameSystems.addScore`, `ToolUtil.notify` and `ToolUtil.questEvent`.
- **Produces:**
  - `EnemyAI.init(remoteEvents, gameSystems)`. Main passes `GameSystems`.
  - On the first `Died`, every player in `recentHitters(model, CREATURE_HELPER_WINDOW)` gets:
    - `addMoney(p, reward.money)` and `addScore(p, reward.score)`;
    - the toast `("+%d coins — %s defeated!"):format(money, kind.label)`;
    - `questEvent(RemoteEvents, p, "defeated", opts.questId or kindName)`.

- [ ] **Step 1: Write the failing tests.** The fake `gameSystems` records `addMoney` and `addScore`. The fake `remoteEvents` records `Notify` and `QuestEvent`.

```lua
it("pays every helper who hit within 10 s the full reward", ...)
--   wolf; A hits at t=0, B at t=5, C at t=-20 (stale); die at t=8 → A and B get 10 coins + 5 score each, C nothing
it("pays once even if Died fires twice", ...)
it("skips a helper who left the game", ...)                  -- Review Focus 3
it("toasts each helper and fires a defeated quest event with the kind", ...)
--   Notify text == "+10 coins — wolf defeated!"; QuestEvent (p, "defeated", "wolf")
it("uses opts.questId for the quest event when given", ...)  -- spawn(..., 1, { questId = "castle" }) → id "castle"
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/EnemyAI_spec.lua`.
- [ ] **Step 3: Implement.** Guard every call with `if GameSystems then`, because specs may init without it. Change Main to `EnemyAI.init(RemoteEvents, GameSystems)`.
- [ ] **Step 4: Run `sh $SUITE`.** Expected: all pass.
- [ ] **Step 5: Commit**: `feat(creatures): defeat rewards for every recent helper and a defeated quest event`.

### Task 10: Remove the zombie's harmful scripts

**Files:**
- Modify: `src/world/NPC.rbxmx`. Delete three whole `<Item class="Script">` blocks: "Killbrick Script" (from line 554), "ZombieScript" (from 1704, including its child `Animation` items) and "Ragdoll" (from 2833, including its child `CamAttach` LocalScript).
- Test: `tests/spec/WorldModels_spec.lua`

- [ ] **Step 1: Write the failing test.**

```lua
it("contain no script that hurts or kills players", function()
    local problems = {}
    for _, path in ipairs(models) do
        for _, script in ipairs(scriptsIn(readFile(path))) do
            if script.source:find("TakeDamage") or script.source:find("Health%s*=%s*0") then
                table.insert(problems, ("%s: %s %q"):format(path, script.class, script.name))
            end
        end
    end
    assert.are.same({}, problems)
end)
```

- [ ] **Step 2: Run it and watch it fail.**
  - Run: `sh $SUITE tests/spec/WorldModels_spec.lua`
  - Expected: the test fails, listing Killbrick Script, ZombieScript and Ragdoll.
- [ ] **Step 3: Delete the three blocks.** Use a Python script in the scratchpad that removes each `<Item class="Script" referent="…">` block by matching its `Name`, balancing nested `<Item>` tags. Check that the file is still well-formed XML with `python -c "import xml.dom.minidom,sys; xml.dom.minidom.parse(sys.argv[1])" src/world/NPC.rbxmx`.
- [ ] **Step 4: Run the spec, then the Rojo build.**
  - Run: `sh $SUITE tests/spec/WorldModels_spec.lua`, then the Rojo build.
  - Expected: 4/4 pass and the build succeeds. Animate, Sound and LocalSound remain.
- [ ] **Step 5: Commit**: `fix(world): remove the zombie's kill brick, damage AI and ragdoll scripts`.

### Task 11: CreatureFX client, docs, and the Part A check

**Files:**
- Create: `src/client/CreatureFX.client.lua`
- Modify: `README.md` (creatures section), `CLAUDE.md` (Architecture: NpcUtil helper list, the creature paragraph, the Conventions table)

**What it does:**
- **Finding creatures.** It watches workspace for models with `IsCreature` (`DescendantAdded`, plus a scan at start) and connects to `GetAttributeChangedSignal("AttackState")`.
- **On `"windup"`:**
  - a red "!" BillboardGui over the `Head` part (`StudsOffset` 0, 3, 0; `AlwaysOnTop`);
  - the eye `PointLight` goes to `Brightness = 8`;
  - a growl `Sound` played locally.
- **On `"strike"`:** a brief red `Highlight` for 0.15 s.
- **On nil:** everything is removed or restored.
- **When struck.** On each Humanoid `HealthChanged` drop, a small white spark: a `ParticleEmitter:Emit(8)` on a temporary attachment.
- **Never** touches the server state.

- [ ] **Step 1: Write the client script.** It is client-only and loaded by no spec; selene checks it.
- [ ] **Step 2: Update the docs.**
  - **README:** the "!" and dodging, health bars, rewards, knocked-out food, safe spots, the reading grace.
  - **CLAUDE.md, NpcUtil entry:** `damageNpc` is the only way to damage an NPC (only fair hits count, through `AreaMin`/`AreaMax`); `canBeAttacked`, `inSafeSpot`, `followPath`, `hasLineOfSight`.
  - **CLAUDE.md, creature paragraph:** kinds, `opts.mode`, the `AttackState` and `CreatureSafe` conventions.
  - **CLAUDE.md, reading grace:** every new `ShowDialogue` / `ShowLetter` sender calls `ToolUtil.startReadingGrace`.
  - **CLAUDE.md, food:** drops go through `ToolUtil.dropFoodTool`.
  - **CLAUDE.md, imported models:** the zombie's harmful scripts are gone.
- [ ] **Step 3: Run the full check.**
  - Run: `sh $SCRATCH/ci/check.sh`, then the Rojo build.
  - Expected: busted is all green, `selene src/` reports 0 errors and 0 warnings, StyLua shows no `Diff in`, and the build succeeds.
- [ ] **Step 4: Commit**: `feat(creatures): CreatureFX telegraph on the client; docs`.
- [ ] **Step 5: Part A is done.** Run the whole-branch review of Part A, from the merge base with `feature/christmas-mystery`, before starting Part B. Then cut the next branch with `git checkout -b feature/castle-creatures`.

---

# Part B: Castle creatures (branch `feature/castle-creatures`, PR #21)

### Task 12: Castle mode, the castle kinds, and the knight

**Files:**
- Modify: `src/server/modules/Config.lua` (`CREATURE_KINDS` and `SCORE_DEFEAT` gain the castle kinds)
- Modify: `src/server/modules/EnemyAI.lua` (`makeBehaviour` castle branch, plus a new `buildKnight`)
- Test: `tests/spec/EnemyAI_spec.lua`, `tests/spec/Config_spec.lua`

**Interfaces:**
- **Produces:**
  - `SCORE_DEFEAT.knight = 20`, `.ghost = 10` and `.bat = 3`.
  - Three new kinds:

| kind | hp | damage | windup | attackRange | recover | speeds (chase/wander) | targets | foodKnock | knockback | money | agent | flies |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| knight | 200 | 20 | 1.0 | 7 | 1.0 | 12 / 6 | any | 1 | {50, 20} | 40 | {2.5, 7} | false |
| ghost | 60 | 5 | 0.7 | 6 | 1.0 | 18 / 8 | food | 0 (it steals instead) | {50, 20} | 25 | {2, 5} | true |
| bat | 30 | 5 | 0.5 | 5 | 1.0 | 22 / 12 | any | 0 | {0, 0} | 5 | {1, 2} | true |

  - **Castle mode.** `opts = { mode = "castle", bounds = { min, max }, avoid = { {min, max}, ... }, questId }`.
    - `inArea(pos)` is inside `bounds` and outside every `avoid` box.
    - `pickGoal` takes a random point inside `bounds`, rejecting `avoid` boxes and safe spots, with at most 8 tries.
    - `AreaMin` and `AreaMax` are `bounds`.

- [ ] **Step 1: Write the failing tests.**

```lua
it("keeps castle wander goals inside its bounds and out of its avoid boxes", ...)
--   bounds (0,300,0)-(60,320,60), avoid (0,300,0)-(30,320,30); 50 ticks → every MoveTo goal in bounds and not in avoid
it("notices a player only inside its castle area", ...)       -- knight (targets any): foodless player in area → chase; in avoid box → no
it("gives up on wander goals when avoid boxes cover the whole castle area", ...)  -- Review Focus 2
it("spawns a knight by kind name with 200 HP and a Head", ...)
-- Config_spec: knight/ghost/bat present with the numbers above (same named-key shapes as Task 6);
--   bat.knockback.horizontal == 0 and bat.knockback.up == 0
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/EnemyAI_spec.lua tests/spec/Config_spec.lua`.
- [ ] **Step 3: Implement.**
  - **`buildKnight(name, pos)`.** Armour-grey parts in the style of `buildBear`. It needs a `Torso`, a `Head`, a `Humanoid` and an eye `PointLight`, and returns the same tuple as the other builders.
  - **`BUILDERS`.** Key it by kind name: `wolf`, `bear`, `occultist`, `knight`.
- [ ] **Step 4: Run `sh $SUITE`.** Expected: all pass.
- [ ] **Step 5: Commit**: `feat(castle): castle area mode, castle kinds and the knight`.

### Task 13: Fliers: the ghost and the bat

**Files:**
- Modify: `src/server/modules/EnemyAI.lua` (new `buildGhost` and `buildBat`; a flier branch in the loop's movement)
- Test: `tests/spec/EnemyAI_spec.lua`

**Interfaces:**
- **Produces.** For `kind.flies`:
  - **Setup.** The `Torso` carries an `Attachment`, an `AlignPosition` (`MaxVelocity = speed`, `Responsiveness = 30`) and an `AlignOrientation`. The Humanoid has `EvaluateStateMachine = false`.
  - **Movement.** It sets `align.Position` to the goal, and never calls `MoveTo` or `followPath`. Chase goes to `hrp.Position + Vector3.new(0, 2, 0)`. Windup holds the current position.
  - **Model layout.** All body parts are direct children of the model. The ghost's parts have `CanCollide = false`.

- [ ] **Step 1: Write the failing tests.**

```lua
it("moves a flier with AlignPosition and never calls MoveTo", ...)
--   spawn bat in castle mode with a thief in range; humanoid.MoveTo replaced with an error; 3 ticks pass;
--   torso:FindFirstChildOfClass("AlignPosition").Position == thief hrp.Position + (0,2,0)
it("builds the ghost with non-colliding parts", ...)
it("a bat's landed hit causes no knockback", ...)            -- hrp.AssemblyLinearVelocity stays (0,0,0); Health 95
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/EnemyAI_spec.lua`.
- [ ] **Step 3: Implement** the two builders (part-built, the same tuple) and the flier movement branch.
- [ ] **Step 4: Run `sh $SUITE`.** Expected: all pass.
- [ ] **Step 5: Commit**: `feat(castle): flying ghosts and bats`.

### Task 14: The ghost steals one food item and gives it back on defeat

**Files:**
- Modify: `src/server/modules/EnemyAI.lua`
- Test: `tests/spec/EnemyAI_spec.lua`

**Interfaces:**
- **Produces.** For the `ghost` kind, a landed hit does three things:
  - it takes `getFoodTools(player)[1]`, parents it to `nil` and keeps it in `ctrl.stolen`;
  - it sets `CarryingFood = <FoodId>`;
  - it enters a `flee` state for 6 s, moving away from the thief inside its bounds.

  While `ctrl.stolen` is set, the ghost notices nobody. On defeat it calls `ToolUtil.dropFoodTool(Config, RemoteEvents, ctrl.stolen, torso.Position)`. If the ghost is destroyed without dying, the stolen tool is destroyed.

- [ ] **Step 1: Write the failing tests.**

```lua
it("a ghost's hit steals one food item and it flees", ...)
--   thief with 2 food → after the strike 1 left, model CarryingFood == food name, next ticks move away
it("a ghost carrying food ignores food carriers", ...)
it("defeating the ghost drops the stolen food with its price data", ...)
--   Died → "<food>_Dropped" in workspace; picking it up gives CurrentSellPrice 77
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/EnemyAI_spec.lua`.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run `sh $SUITE`.** Expected: all pass.
- [ ] **Step 5: Commit**: `feat(castle): ghosts steal one food item and drop it when defeated`.

### Task 15: Castle placement and safe arrivals

**Files:**
- Modify: `src/server/modules/SkyCastle.lua` (`build()` returns `creatureSpots`; it adds `CreatureSafe` parts)
- Modify: `src/server/Main.server.lua` (spawn the castle creatures after the hotel loop)
- Test: `tests/spec/SkyCastle_spec.lua`

**Interfaces:**
- **Produces:** `refs.creatureSpots`, a list of `{ kind, name, position, bounds = {min, max}, avoid = { {min, max}, ... } }`. Main spawns each with `EnemyAI.spawn(spot.name, spot.position, Config, spot.kind, { mode = "castle", bounds = spot.bounds, avoid = spot.avoid, questId = "castle" })`.

**The placement.** All positions are `rel(x, y, z)` relative to the castle; `F2 = SkyCastle.FLOOR_Y[2]`.

| kind | name(s) | position(s) | bounds | avoid |
|---|---|---|---|---|
| knight ×2 | "Castle Knight" | `rel(35, 3, 35)`, `rel(55, 3, -20)` | `refs.courtyard` | keep box `rel(KEEP.xMin, 0, KEEP.zMin)`–`rel(KEEP.xMax, F2, KEEP.zMax)`; castle lift `rel(18, 0, 5)`–`rel(30, F2, 17)`; each tower `rel(x-7, 0, z-7)`–`rel(x+7, F2, z+7)`; storeroom `rel(-65, 0, -65)`–`rel(-51, F2, -51)` |
| ghost ×2 | "Library Ghost" | `rel(-25, F2 + 3, -15)`, `rel(-30, F2 + 3, -40)` | west half: `{ min = fb.min, max = Vector3.new(rel(0, 0, 0).X, fb.max.Y, fb.max.Z) }`, where `fb = floorBounds[2]` | none |
| knight ×1 | "Gallery Knight" | `rel(25, F2 + 1, -35)` | east half: `{ min = Vector3.new(rel(0, 0, 0).X, fb.min.Y, fb.min.Z), max = fb.max }` | none |
| bat ×2 per tower | "Tower Bat" | `rel(x - sx*15 ± 3, 10, z - sz*15)`, where sx and sz are the signs of the tower's x and z | X/Z box `rel(x - 20, 3, z - 20)`–`rel(x + 20, 16, z + 20)`, clipped to `courtyard` | that tower's box |

**The `CreatureSafe` parts.** Each is an invisible part with `Anchored`, and with `CanCollide`, `CanQuery` and `CanTouch` all false, in the `SkyCastle` model:

| Arrival | Position | `SafeRadius` |
|---|---|---|
| The gate | `refs.gate` | 20 |
| The Sky Portal landing | `rel(-30, 4, 40)` | 12 |
| The castle lift's F2 door | `rel(24, F2 + 1, KEEP.zMax - KEEP_WALL - 2)` | 12 |
| Each tower door | `rel(x, 1, z) + DIRS[tower.door].dir * 9` | 12 |

- [ ] **Step 1: Write the failing tests.**

```lua
it("lists 11 castle creatures, each inside its bounds and out of its avoid boxes", ...)
it("puts no creature on the Great Hall floor, the throne floor or a tower deck", ...)
--   no spot Y within 2 studs of floors[1] inside the keep box, none ≥ floors[3] - 1, none ≥ G + 40
it("guards every castle arrival with a CreatureSafe part, and no creature spawns inside one", ...)
--   gate (radius 20), portal landing, castle-lift F2 door, 3 tower doors; NpcUtil.inSafeSpot(Config, spot.position) false
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/SkyCastle_spec.lua`.
- [ ] **Step 3: Implement.** In Main, after the hotel creature loop, add `for _, spot in ipairs(castle.creatureSpots) do EnemyAI.spawn(...) end`.
- [ ] **Step 4: Run `sh $SUITE`, then the Rojo build.** Expected: all pass and the build succeeds.
- [ ] **Step 5: Commit**: `feat(castle): place knights, ghosts and bats; safe circles at every castle arrival`.

### Task 16: The `clear_castle` quest step

**Files:**
- Modify: `src/shared/StoryContent.lua` (append to `QUESTS` after `find_key`; add `DIALOGUE.hint_clear_castle` and `DIALOGUE.keeper_castle_clear`)
- Test: `tests/spec/QuestSystem_spec.lua`, `tests/spec/StoryContent_spec.lua`

**Interfaces:**
- **Produces** the step:
  - `id = "clear_castle"`
  - `title = "Clear the Castle"`
  - `text`, plus `tip` (short, for the messengers)
  - `trigger = { kind = "defeated", id = "castle", count = 5 }`
  - `reward = { money = 100, score = 100 }`
  - `completeDialogue = "keeper_castle_clear"`

  The Keeper's voice is the builder's wording.

- [ ] **Step 1: Write the failing tests.**

```lua
-- QuestSystem_spec
it("clear_castle counts defeated:castle events, from any helper, up to 5", ...)
--   player whose current step is clear_castle (all earlier step flags set): 4 × handleEvent(p, "defeated", "castle")
--   → not done; 5th → story flag "clear_castle" set, money +100
it("clear_castle ignores defeated:wolf", ...)
-- StoryContent_spec (existing tests cover title/text/tip/known kind/completeDialogue);
it("has a Keeper hint for clear_castle", ...)   -- StoryContent.DIALOGUE.hint_clear_castle has lines
```

- [ ] **Step 2: Run them and watch them fail.** Run: `sh $SUITE tests/spec/QuestSystem_spec.lua tests/spec/StoryContent_spec.lua`.
- [ ] **Step 3: Add the data.**
- [ ] **Step 4: Run `sh $SUITE`.** Expected: all pass.
- [ ] **Step 5: Commit**: `feat(quests): clear_castle, defeat 5 castle creatures`.

### Task 17: CreatureFX for castle kinds, docs, and the Part B check

**Files:**
- Modify: `src/client/CreatureFX.client.lua`
- Modify: `README.md`, `CLAUDE.md` (Sky Castle paragraph: creatures, safe arrivals, `creatureSpots`)

**What changes:**
- **By kind.** CreatureFX reads `CreatureKind`. Ghosts get a fade-in "!" (`TextTransparency` tweened from 1 to 0). Bats get a high-pitched squeak instead of the growl.
- **Carried food.** While a ghost's `CarryingFood` attribute is set, it shows a small bobbing food icon: a BillboardGui `TextLabel` "🍕" moved by a local `RenderStepped` offset.

- [ ] **Step 1: Make the client changes.**
- [ ] **Step 2: Update the docs.**
  - **README:** the castle creatures, the ghost that steals and how to get the food back, "Clear the Castle".
  - **CLAUDE.md:** the castle creatures and safe arrival parts; fliers use Align constraints; the `questId = "castle"` rule.
- [ ] **Step 3: Run the full check.**
  - Run: `sh $SCRATCH/ci/check.sh`, then the Rojo build.
  - Expected: all green, and the build succeeds.
- [ ] **Step 4: Commit**: `feat(castle): castle creature effects; docs`.
- [ ] **Step 5: Part B is done.** Run the whole-branch review of Part B, from `feature/creatures`.

## Play-test list (Studio, two players)

**Part A:**
- A wolf on floor 1 goes round tables.
- The "!" shows and the bite can be dodged.
- A pizza drops and can be picked back up.
- The health bar drops.
- Both players are paid.
- Standing by the cat in the lobby keeps creatures off; guards still chase until you read the clue.
- The zombie no longer kills on touch.

**Part B:**
- Arrival by the elevator, the portal, the lifts and the tower doors is quiet.
- Knights can be walked away from.
- A ghost steals and returns food.
- Bats circle the towers without knocking anyone back.
- Five defeats complete "Clear the Castle".
