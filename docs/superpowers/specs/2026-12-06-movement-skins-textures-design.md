# Realistic movement, creature skins, world textures

## Context

Three requests from the user:

1. **Speed and jump reach 500.** The shop caps (`Config.MAX_WALK_SPEED` / `MAX_JUMP_POWER`) are both 500. At that cap a player crosses the 1000-stud map in about 2 s and jumps about 640 studs, which is higher than the Sky Castle (Y 300). That skips the Sky Elevator and the hotel stairs.
2. **Creatures have no images.** All six kinds (wolf, bear, occultist, knight, ghost, bat) are block models built in code in `EnemyAI.lua`. The user asked to reuse art from *99 Nights in the Forest*. We won't do that: those assets belong to that game's creators, and Roblox doesn't let another experience load them. Instead, the **user picks skins**: free Creator Store models, or models made with Studio's AI generator. The code fits each skin onto the existing creature and keeps the block look as the fallback.
3. **Textures for the world and castle.** Walls already use built-in materials (hotel Concrete, castle Slate), but they look flat. **Decision:** retune the surfaces with Roblox's 2022 materials and give each surface a named texture slot (`MaterialVariant`). The user can later fill a slot with a free Creator Store texture or one from Studio's Material Generator.

Work on a new branch (we're on `main`). Following the repo convention, save this design to `docs/superpowers/specs/2026-12-06-movement-skins-textures-design.md` and the task list to `docs/superpowers/plans/`.

---

## 1. Movement caps: speed 32, jump 80 (user's choice)

**Config** ([Config.lua:71-81](../../../src/server/modules/Config.lua#L71-L81)):
- `MAX_WALK_SPEED = 32` (twice the default 16). Players outrun wolves (16) and bears (24) but not occultists (36), so floor 3 stays the hardest.
- `MAX_JUMP_POWER = 80`, a jump of about 16 studs (height = JP² / (2 × 196.2)). That is less than `FLOOR_HEIGHT` 25, so floors still need the stairs or lifts.
- Smaller steps: `SPEED_BOOST = 2` (8 purchases), `JUMP_BOOST = 5` (6 purchases). *My call:* costs stay at 100 / 150.

**Saved values above the new cap** ([GameSystems.lua:255-263](../../../src/server/modules/GameSystems.lua#L255-L263) `loadMovementValue`): today a value above the cap resets to the default. Players who paid their way to 500 would lose everything. *My call:* clamp to the new cap instead (keep the non-number → default branch, and add a NaN guard). Update the comment there.

**Jump always takes effect:** in `applySettings` ([GameSystems.lua:241](../../../src/server/modules/GameSystems.lua#L241)), set `humanoid.UseJumpPower = true`. Otherwise a place whose StarterPlayer uses JumpHeight silently ignores both the JumpPower upgrades and the stun's `JumpPower = 0`.

**Tests:**
- [GameSystems_spec.lua:447](../../../tests/spec/GameSystems_spec.lua#L447): out-of-range saves now load at the cap. Add a case where a saved 500 / 500 loads as 32 / 80, and assert `UseJumpPower` after apply.
- [Config_spec.lua:196](../../../tests/spec/Config_spec.lua#L196): add an invariant that the max jump height stays below `FLOOR_HEIGHT`.
- `BaseBuilder_spec` already works from the constants.
- README line 82 needs no number change. Check that nothing else in the README says 500.

## 2. Creature skins (user's choice: skins they pick)

**Where skins live:**
- New Rojo mapping `ServerStorage.CreatureSkins` ← `src/assets/CreatureSkins/` in [default.project.json](../../../default.project.json). The folder is kept in git with a placeholder; confirm Rojo ignores it.
- One `.rbxmx` model per kind, named after the kind: `wolf`, `bear`, `occultist`, `knight`, `ghost`, `bat`.
- ServerStorage keeps the originals hidden. The server clones a skin into the creature, which replicates to clients.

**New stateless helper** `src/server/modules/SkinUtil.lua` (`require(script.Parent.SkinUtil)`, the same pattern as `NpcUtil`). Its function is `SkinUtil.apply(Config, model, torso, kindName) -> boolean`:
1. Find `ServerStorage.CreatureSkins[kindName]`. If it is missing or not a Model, return false and leave the block look unchanged.
2. Clone the skin, then strip every `LuaSourceContainer`, `Humanoid`, `AnimationController`, `ProximityPrompt`, `ClickDetector`, `JointInstance`, `Constraint` and `BodyMover` from it **before** parenting. Scripts would run in Workspace, and a second Humanoid would break the `FindFirstChildOfClass("Humanoid")` lookups.
3. Fit the skin:
   - Scale it with `Model:ScaleTo` so its height matches the block model's height (`GetExtentsSize`).
   - Align the bottom centres of the two bounding boxes.
   - Turn it to face −Z like the blocks.
   - Apply the per-kind tweaks from the new `Config.CREATURE_SKINS = { wolf = { scale = 1, yaw = 0, lift = 0 }, … }`. Missing entries use those defaults.
4. Set every skin BasePart to `Anchored = false`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`, and weld it to `torso` with a WeldConstraint. Parent the skin to the model as `Skin`.
5. Set the block parts to `Transparency = 1`, but keep them. They stay the hitboxes for `BatCombat`'s `GetPartBoundsInRadius` and guns, the `Head` anchor for CreatureFX's "!", and the flier's `AlignPosition` root. `EyeGlow` stays.

**Wiring:** in `EnemyAI.spawn` ([EnemyAI.lua:719-720](../../../src/server/modules/EnemyAI.lua#L719-L720)), call `SkinUtil.apply(Config, model, torso, kindName)` right after `build(...)`. Respawns go through `spawn`, so they get re-skinned.

**What already works with no change:**
- The strike flash is a `Highlight` on the model, so it covers the skin.
- Health bars and the theft/defeat logic don't look at visuals.

**Safety scan:** extend [WorldModels_spec.lua](../../../tests/spec/WorldModels_spec.lua) to read `src/assets/**.rbxmx` (and `src/materials`). These files must contain **no scripts at all**: skins and textures are cosmetic, while free models often hide loaders.

**Mock:** add `ScaleTo`, `GetScale`, `GetExtentsSize`, `GetBoundingBox`, `GetPivot` and `PivotTo` to Model in [RobloxMock.lua](../../../tests/mock/RobloxMock.lua). Add ServerStorage children if they're missing.

**New `SkinUtil_spec`:**
- With no skin, apply returns false and nothing changes.
- With a skin: it is cloned into the model, and scripts, Humanoids and joints are stripped.
- Skin parts are welded, massless, and don't collide or answer queries.
- Block parts are transparent but still queryable.
- The Config tweaks are applied.
- An `EnemyAI_spec` case shows `spawn` applies the skin.

**Not in scope:**
- Skins don't animate: a mesh skin glides while the hidden legs walk. Animation can come later.
- Guards (`HunterAI`), ambient animals and the mystery messengers keep their current looks.

## 3. Textures: 2022 materials and named slots (user's choice)

**Turn on 2022 materials and map the slots:** in [default.project.json](../../../default.project.json) add:
```
"MaterialService": { "$className": "MaterialService", "$path": "src/materials",
                     "$properties": { "Use2022Materials": true } }
```
`src/materials/` holds the user's `MaterialVariant` `.rbxmx` files, plus a placeholder. If Rojo 7.4.4 rejects the property, drop it and note that in the README.

**One palette:** add `Config.SURFACES`, where each entry is `{ material = Enum.Material.X, color = Color3, variant = "SlotName" }`. Starting slots (*my calls*, to be tuned by eye in Studio):

| Slot | Used by | Material |
|---|---|---|
| `ground` | `Ground`, `Hill` (RestaurantBuilder) | LeafyGrass |
| `path` | `EntrancePath_*` | Cobblestone |
| `snow` | ChristmasDecor `addSnow` (also clears the grass variant) | Snow |
| `hotelWall` | hotel outer walls | Brick |
| `hotelFloor1/2/3` | `GroundFloor` / `Slab*`, themed per floor | Marble / WoodPlanks / Slate |
| `hotelShaft` | `LiftShaft_*` | Concrete |
| `castleWall` | SkyCastle `box` default and `buildWall` stone | Cobblestone |
| `castleFloor2/3` | `KeepFloor_F2/F3` | WoodPlanks / Marble |
| `castlePlatform` | `buildPlatform` | Pebble |
| `castleRoof` | roof and merlons | RoofShingles / Slate |

**The helper:** add `BuildUtil.applySurface(part, surface)` in [BuildUtil.lua](../../../src/shared/BuildUtil.lua). It sets `Material`, `Color` and `MaterialVariant`. A variant name with no matching `MaterialVariant` falls back to the built-in material, so empty slots look fine. Builders call it, or pass `surface =` to `makePart`, in place of their hard-coded material and colour for those parts. Parts outside the table (furniture, neon, glass, decor) don't change.

**Tests:**
- [RestaurantBuilder_spec.lua:182](../../../tests/spec/RestaurantBuilder_spec.lua#L182) and [:405](../../../tests/spec/RestaurantBuilder_spec.lua#L405) currently assert Concrete and Cobblestone. Change them to assert the material of the matching `Config.SURFACES` slot.
- [ChristmasDecor_spec.lua:194](../../../tests/spec/ChristmasDecor_spec.lua#L194): also assert that the variant was cleared or set to the snow slot.
- `BuildUtil_spec`: `applySurface` sets all three fields.
- `Config_spec`: every surface has a material, a colour and a unique variant name.

## 4. Docs

- **README:** new section "Creature skins and textures". To add a skin:
  1. Insert a free model (or a Studio AI model) into Workspace.
  2. Delete its scripts.
  3. Rename it to the kind's name.
  4. *Save to File* as `src/assets/CreatureSkins/<kind>.rbxmx`. Rojo serve deletes unknown children under mapped folders, so a skin only stays if it is saved to a file.
  5. Tune `Config.CREATURE_SKINS`.

  For a texture: make or insert a `MaterialVariant` whose name is the slot name and whose base material is the slot's material, then *Save to File* into `src/materials/`.
- **CLAUDE.md:** add the two new Rojo mappings to the table, a `SkinUtil` bullet to the stateless helpers, a short paragraph on `Config.SURFACES`, and the movement caps. Use the `mattpocock-skills:writing-for-agents` skill when editing it.

## Verification

- `busted` (all specs), `selene src/`, `./stylua.exe --check src/`.
- `./rojo.exe build default.project.json -o game.rbxl`. This proves the new mappings work and that `Use2022Materials` is accepted.
- In Studio (`rojo serve` → Play):
  - **Movement:** the HUD starts at 16 / 50. Buying stops at 32 / 80 with "Already at the maximum!". A jump can't reach the next hotel floor.
  - **Skins:** without skin files the creatures look exactly as before. Save any free wolf model as `src/assets/CreatureSkins/wolf.rbxmx`, then check that:
    - wolves wear it
    - bat hits still land
    - the "!" and the red flash show
    - a defeated wolf respawns skinned
  - **Textures:** walk the hotel, the castle and the ground and check the new materials. Add one test `MaterialVariant` named `CastleWall` and check that the castle walls change.
