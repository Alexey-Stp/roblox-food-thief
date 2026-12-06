# Movement caps, creature skins, surface slots: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cap movement at speed 32 / jump 80. Let creatures wear skin models the user supplies. Give the world's main surfaces 2022 materials and named texture slots.

**Architecture:**
- Movement changes `Config` and two small functions in `GameSystems`.
- Skins come from a new stateless helper, `SkinUtil`, which `EnemyAI.spawn` calls after it builds the block model.
- Surfaces come from a `Config.SURFACES` palette, applied by `BuildUtil.applySurface` in the hotel, castle and Christmas builders.

**Tech Stack:** Luau, Rojo 7.4.4, busted on LuaJIT with `tests/mock/RobloxMock.lua`, Selene, StyLua (tabs, `src/` only).

**Spec:** `docs/superpowers/specs/2026-12-06-movement-skins-textures-design.md`

## Global Constraints

- `MAX_WALK_SPEED = 32`, `MAX_JUMP_POWER = 80`, `SPEED_BOOST = 2`, `JUMP_BOOST = 5`. Shop costs stay at 100 / 150.
- Skin files go in `src/assets/CreatureSkins/<kind>.rbxmx` → `ServerStorage.CreatureSkins`. Texture files go in `src/materials/*.rbxmx` → `MaterialService`.
- No module requires another system. `SkinUtil` is a stateless helper, like `NpcUtil`.
- A module never changes because the mock lacks an API: extend `RobloxMock.lua` instead.
- Asset files under `src/assets` and `src/materials` contain no scripts.

## Review Focus

1. A saved value of 500 / 500, or a non-number, loads as 32 / 80 or as the defaults; it never errors. Pinned in Task 1.
2. A skin that contains scripts, a Humanoid or joints never brings them into Workspace. Pinned in Task 2.
3. A skin with zero height, or an empty skin model, returns false and keeps the block look. Pinned in Task 2.
4. Block parts stay queryable, so bat and gun hits still land on a skinned creature. Pinned in Task 2.
5. In the Christmas season the ground's grass variant doesn't override the snow. Pinned in Task 4.

---

### Task 1: Movement caps

**Files:**
- Modify: `src/server/modules/Config.lua:73-81`
- Modify: `src/server/modules/GameSystems.lua:241-263`
- Test: `tests/spec/GameSystems_spec.lua:447`, `tests/spec/Config_spec.lua:196`

- [ ] **Step 1: Tests**
  - GameSystems_spec: "loads stats and clamps out-of-range WalkSpeed / JumpPower saves to the cap". A save of MAX+1 loads as MAX.
  - New case: a save of 500 / 500 loads as 32 / 80.
  - New case: a NaN or string save loads as the defaults.
  - New case: `applySettings` sets `humanoid.UseJumpPower == true`.
  - Config_spec: "max jump stays under one floor", meaning `MAX_JUMP_POWER^2 / (2 * 196.2) < FLOOR_HEIGHT`.
- [ ] **Step 2:** Run `busted tests/spec/GameSystems_spec.lua tests/spec/Config_spec.lua`. Expect the new cases to FAIL.
- [ ] **Step 3: Code**
  - Set the Config values above.
  - `loadMovementValue(saved, default, max)`: a non-number or NaN returns `default`; anything else returns `clamp(saved, default, max)`.
  - `applySettings` also sets `UseJumpPower = true`.
- [ ] **Step 4:** Run the same specs. Expect PASS.

### Task 2: Creature skins

**Files:**
- Create: `src/server/modules/SkinUtil.lua`, `tests/spec/SkinUtil_spec.lua`, `src/assets/CreatureSkins/.gitkeep`
- Modify: `src/server/modules/EnemyAI.lua` (`spawn`), `src/server/modules/Config.lua` (`CREATURE_SKINS`), `default.project.json`, `tests/mock/RobloxMock.lua`, `tests/spec/WorldModels_spec.lua`, `tests/spec/EnemyAI_spec.lua`

**Interfaces:**
- Produces:
  - `SkinUtil.apply(Config, model, torso, kindName) -> boolean`
  - `SkinUtil.FOLDER = "CreatureSkins"`
  - `SkinUtil.SKIN_NAME = "Skin"`
  - `Config.CREATURE_SKINS[kind] = { scale = number?, yaw = number? (degrees), lift = number? (studs) }`
- The mock gains:
  - `Instance:Clone()`
  - inheritance in `IsA` (BasePart, LuaSourceContainer, JointInstance, Constraint, BodyMover)
  - `CFrame.new(v).Position`
  - Model `GetExtentsSize`, `GetBoundingBox`, `GetPivot`, `PivotTo`, `GetScale` and `ScaleTo`

- [ ] **Step 1: SkinUtil_spec**
  - Without a `CreatureSkins` folder or a matching model, it returns false, the model has no `Skin` child and the block Transparency stays 0.
  - With a skin holding a Script, a Humanoid, a Weld and two Parts:
    - it returns true
    - `model.Skin` exists
    - the skin has no Script, Humanoid or Weld
    - each skin part has `Anchored == false`, `CanCollide == false`, `CanQuery == false`, `CanTouch == false`, `Massless == true` and a WeldConstraint with `Part0 == torso`
    - the block parts have `Transparency == 1` and `CanQuery ~= false`
  - The template in ServerStorage is unchanged: it still holds its Script.
  - Scale: block height 4 and skin height 2 give `GetScale() == 2`. With `CREATURE_SKINS.wolf.scale = 1.5` it is 3.
  - A skin with zero height returns false and leaves no `Skin` child.
  - EnemyAI_spec: spawning a wolf with `ServerStorage.CreatureSkins.wolf` present gives the model a `Skin` child.
- [ ] **Step 2:** Run `busted tests/spec/SkinUtil_spec.lua`. Expect FAIL (no module).
- [ ] **Step 3: Implement `SkinUtil.apply`**
  1. Find the template.
  2. Clone it and strip the classes listed in the spec before parenting the clone.
  3. Measure the blocks with `model:GetBoundingBox()`.
  4. Scale the skin by `blocks.Y / skin.Y * (tweak.scale or 1)`.
  5. Move its bounding-box bottom centre onto the blocks' bottom centre plus `lift`, turned by `yaw` about that point.
  6. Weld each skin part to the torso.
  7. Hide the block parts.
- [ ] **Step 4:** Add the mapping to `default.project.json`. Extend WorldModels_spec: every `.rbxmx` under `src/assets` and `src/materials` holds no `*Script` item.
- [ ] **Step 5:** Wire `SkinUtil.apply` into `EnemyAI.spawn` right after `build(...)`. Run `busted`. Expect all PASS.

### Task 3: Surface palette and helper

**Files:**
- Modify: `src/server/modules/Config.lua` (`SURFACES`), `src/shared/BuildUtil.lua` (`applySurface`)
- Test: `tests/spec/BuildUtil_spec.lua`, `tests/spec/Config_spec.lua`

**Interfaces:**
- Produces:
  - `BuildUtil.applySurface(part, surface) -> part`, which sets Material, Color and MaterialVariant (`surface.variant or ""`).
  - `Config.SURFACES[slot] = { material, color, variant }` for the slots `ground`, `path`, `snow`, `hotelWall`, `hotelFloor1`, `hotelFloor2`, `hotelFloor3`, `hotelShaft`, `castleWall`, `castleFloor2`, `castleFloor3`, `castlePlatform`, `castleRoof`.

- [ ] **Step 1: Tests**
  - BuildUtil: "applySurface sets material, colour and variant".
  - Config: "every surface has a material, a colour and a unique variant name".
- [ ] **Step 2:** Run them. Expect FAIL.
- [ ] **Step 3:** Implement. Run them. Expect PASS.

### Task 4: Builders use the slots

**Files:**
- Modify: `src/server/modules/RestaurantBuilder.lua` (ground, hills, path, outer walls, GroundFloor, `Slab<f>` → `hotelFloor<f+1>`, lift shafts)
- Modify: `src/server/modules/SkyCastle.lua` (buildWall stone pieces and merlons → `castleWall`; SkyFloor → `castlePlatform`; KeepFloor_F2 / F3; KeepRoof and TowerDeck → `castleRoof`)
- Modify: `src/server/modules/ChristmasDecor.lua` (`addSnow` → `snow`)
- Modify: `default.project.json` (MaterialService, `src/materials/.gitkeep`)
- Test: `tests/spec/RestaurantBuilder_spec.lua:182,405`, `tests/spec/ChristmasDecor_spec.lua:194`, `tests/spec/SkyCastle_spec.lua`

- [ ] **Step 1: Tests**
  - Slab and path assertions compare with `Config.SURFACES.hotelFloor2/3.material` and `Config.SURFACES.path.material`.
  - ChristmasDecor: the ground's MaterialVariant equals `Config.SURFACES.snow.variant`.
  - SkyCastle: a `CastleWall` part carries the `castleWall` variant.
- [ ] **Step 2:** Run them. Expect FAIL.
- [ ] **Step 3:** Switch those parts to the slots. Run `busted`. Expect all PASS.

### Task 5: Docs and full verification

- [ ] README section "Creature skins and textures" (the steps in the spec). CLAUDE.md: the Rojo table, a SkinUtil bullet, `Config.SURFACES`, the movement caps.
- [ ] Run `busted`, `selene src/` and `./stylua.exe --check src/`. Then `./rojo.exe build default.project.json -o <scratch>/game.rbxl`. Everything should pass, and the build must accept `Use2022Materials`; otherwise drop the property and say so in the README.
