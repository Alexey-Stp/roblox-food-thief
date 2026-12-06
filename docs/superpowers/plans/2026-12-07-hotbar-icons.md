# Hotbar Icons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every tool in the hotbar shows a picture (`Tool.TextureId`), and food in the world shows the same picture.

**Architecture:**
- **Where the ids live:** in Config. A food's `texture` is its single picture. The bat, guns and carpet use `Config.TOOL_ICONS`.
- **Who applies them:** `makeFoodTool` and the three gear builders set `TextureId`.
- **Guard:** a source-scan spec keeps every future `Tool` honest.

**Tech Stack:** Luau and Rojo; busted under LuaJIT with `tests/mock/RobloxMock.lua`.

**Spec:** docs/superpowers/specs/2026-12-07-hotbar-icons-design.md

## Global Constraints

- Every icon is the string `"rbxassetid://<image id>"`. It uses the Image asset id, never the decal id.
- The ids are exactly the 13 in the spec's Icons table:

  | Item | Image id |
  |---|---|
  | Pizza | 106703465051539 |
  | Burger | 17342021333 |
  | Cake | 76008770537472 |
  | Bread | 128224518628303 |
  | Apple | 77922396709535 |
  | Donut | 17714361801 |
  | Sushi | 125600473647639 |
  | Gingerbread | 8146437704 |
  | Candy Cane | 85590212785498 |
  | Bat | 7309607594 |
  | Pistol | 6235381685 |
  | Rifle | 11927170177 |
  | Carpet | 86904114053986 |

- StyLua formats `src/` with tabs. Specs keep their file's own indentation.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Never commit `stylua.exe` or `stylua.zip`.
- Test command: `MSYS_NO_PATHCONV=1 docker run --rm -v "$(pwd -W):/repo" -w /repo food-thief-ci:latest busted`

## Review Focus

1. **Gift-only foods** (Gingerbread, Candy Cane) come from presents and the mystery, never from tables. They must still get an icon. → Task 1 checks every `FOOD_TYPES` entry.
2. **Food rebuilt from saves, drops, the multiplier or presents** must get an icon. All of these go through `makeFoodTool`. → Task 1's per-food test covers them; no other code path builds food.
3. **The night carpet** must get an icon, not only the normal carpet. → Task 2 test.
4. **A new tool added later without an icon.** → Task 2's source scan.
5. **Two items sharing one picture**, as Donut/Burger and Sushi/Pizza used to. → Task 1's distinctness test.

---

### Task 1: Pictures in Config, on food tools and on world food

**Files:**
- Modify: `src/server/modules/Config.lua`:
  - the `FOOD_TYPES` comment block and entries (around lines 130–220)
  - add `Config.TOOL_ICONS` after `FOOD_TYPES`
- Modify: `src/server/modules/ToolUtil.lua`, in `makeFoodTool` (around line 179)
- Modify: `tests/spec/Config_spec.lua`, the test "every table food has a non-empty texture string" (around line 296)
- Create: `tests/spec/ToolIcons_spec.lua`

**Interfaces:**
- Produces:
  - `Config.FOOD_TYPES[i].texture : string`, set for every entry, gift foods included. No entry has `sideTexture`.
  - `Config.TOOL_ICONS : { Bat: string, Pistol: string, Rifle: string, Carpet: string }`
  - `ToolUtil.makeFoodTool(ft).TextureId == ft.texture`

- [ ] **Step 1: Write the failing tests** in `tests/spec/ToolIcons_spec.lua`. Load Config and ToolUtil fresh, the same way ToolUtil_spec does.
  - `it("every food has a picture of its own")`: every `FOOD_TYPES` entry has a `texture` matching `^rbxassetid://%d+$`, and has no `sideTexture`.
  - `it("the bat, guns and carpet have pictures")`: `TOOL_ICONS.Bat`, `.Pistol`, `.Rifle` and `.Carpet` each match the same pattern.
  - `it("no two items share a picture")`: the 9 food textures and 4 tool icons give 13 distinct strings.
  - `it("a food tool shows its food's picture")`: for every `FOOD_TYPES` entry, `ToolUtil.makeFoodTool(ft).TextureId == ft.texture`.
- [ ] **Step 2:** In Config_spec, rename "every table food has a non-empty texture string" to "every food has a non-empty texture string" and drop the `giftOnly` skip.
- [ ] **Step 3: Run** `busted tests/spec/ToolIcons_spec.lua tests/spec/Config_spec.lua`. Expected: FAIL. `TOOL_ICONS` is nil, the gift foods have no texture, Pizza has a `sideTexture`, and `TextureId` is not set.
- [ ] **Step 4: Change Config.**
  - Set each food's `texture` to its id from the Global Constraints, and delete every `sideTexture` line.
  - Update the comment block: `texture` is the food's picture. It is the hotbar icon and the decal on top of the food, and must be an Image asset id. `sideTexture` stays optional.
  - Add `Config.TOOL_ICONS` with the four gear ids.
- [ ] **Step 5:** In `makeFoodTool`, set `tool.TextureId = foodType.texture or ""` right after the tool is created.
- [ ] **Step 6: Run** the two specs again. Expected: PASS. Then run the full suite. Expected: all green. FoodSystem_spec builds its own fake food types, so it is unaffected.
- [ ] **Step 7: Commit** `feat: food has real pictures, in the hotbar and on the table`.

### Task 2: Gear icons, a guard for new tools, and the docs

**Files:**
- Modify:
  - `src/server/modules/BatCombat.lua`, in `buildBat`
  - `src/server/modules/ChestSystem.lua`, in `buildPistol` and `buildRifle`
  - `src/server/modules/FlyingCarpet.lua`, in `buildCarpetTool`
  - `tests/spec/BatCombat_spec.lua`, `tests/spec/ChestSystem_spec.lua`, `tests/spec/FlyingCarpet_spec.lua`
  - `tests/spec/ToolIcons_spec.lua`
  - `CLAUDE.md`, `README.md`
- **Consumes:** `Config.TOOL_ICONS` from Task 1.

- [ ] **Step 1: Write the failing tests.**
  - BatCombat_spec, `it("the bat shows its picture")`: after `BatCombat.init(remoteEvents, Config)`, the tool in StarterPack whose handle has `IsBat` has `TextureId == Config.TOOL_ICONS.Bat`.
  - ChestSystem_spec, `it("a chest's pistol and rifle show their pictures")`:
    1. After `init` and `spawnAll`, trigger a `LootChest` prompt for a player that has a Character with a Humanoid and a Backpack.
    2. Stub `math.random` so the roll lands on the Pistol: `math.random()` returns 0.6, giving a roll between 50 and 75. For the Rifle, return 0.85. Restore it afterwards.
    3. Check that the new Backpack tool has `TextureId == Config.TOOL_ICONS.Pistol` (then `.Rifle`).
  - FlyingCarpet_spec, `it("the carpet and the night carpet show the carpet's picture")`: the tool from `giveCarpet(p1, false)` and the one from `giveCarpet(p2, true)` both have `TextureId == Config.TOOL_ICONS.Carpet`.
  - ToolIcons_spec, `it("every file that makes a Tool gives it a picture")`: scan every `.lua` file under `src/` the way StoryContent_spec scans for `questEvent`. Each file containing `Instance.new("Tool")` must also contain `.TextureId =`. Also assert at least 4 such files, so the scan can't pass by finding nothing.
- [ ] **Step 2: Run** the four specs. Expected: FAIL. The gear tools have an empty `TextureId`, and the scan names BatCombat, ChestSystem and FlyingCarpet.
- [ ] **Step 3:** Set `tool.TextureId = Config.TOOL_ICONS.<Item>` in `buildBat`, `buildPistol`, `buildRifle` and `buildCarpetTool`.
- [ ] **Step 4: Run** the four specs. Expected: PASS.
- [ ] **Step 5: Update the docs.**
  - CLAUDE.md "Content/tuning": `texture` is the food's picture (hotbar icon and top decal) and must be an Image asset id; `sideTexture` is optional.
  - CLAUDE.md Conventions table: a "Tool icons" row. Every Tool sets `TextureId`: food from its `texture`, gear from `Config.TOOL_ICONS`. `ToolIcons_spec` enforces it.
  - README: one line wherever food types or tools are described.
- [ ] **Step 6: Verify:** full busted, `selene src/`, stylua on each changed file (`tr -d '\r' | ./stylua.exe --check --stdin-filepath f -`) and the rojo build. Expected: all clean.
- [ ] **Step 7: Commit** `feat: the bat, guns and carpet show pictures in the hotbar`.
