# Christmas Mystery Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the "Who leaves the presents?" Christmas mystery. It has six messenger animals that greet Agata by name, clues that are saved, a 🎄 Mystery tab in the letters book, a countdown, and a Christmas Eve present where Pip reveals himself.

**Architecture:**
- **Shared rules.** The pure rules live in a shared `MysteryRules` module, used by both server and client: name matching, counting sleeps, the next missing clue, and the suspects board.
- **Server.** A `ChristmasMystery` server module holds the logic: talk, present, keepsake and sign. A stateless `MysteryModels` helper builds the parts.
- **Data.** Story text goes in `StoryContent.MYSTERY`. Positions and tuning go in `Config.MYSTERY_*`.
- **Events.** There are two new server → client events. Speech reuses `ShowDialogue`, which gains an `icon`.
- **Client.** The client work goes in `QuestUI` (the icon), `LetterUI` plus a `MysteryPage` ModuleScript (the tab), and a new `MysteryClient` (envelope glows, the finale scene, the gold star).

**Tech Stack:** Luau with Rojo 7.4.4. busted on LuaJIT with `tests/mock/RobloxMock.lua`. selene 0.27.1. StyLua 0.20.0.

**Spec:** [docs/superpowers/specs/2026-12-06-christmas-mystery-design.md](../specs/2026-12-06-christmas-mystery-design.md)

## Global Constraints

- **Git**
  - Work on the local branch `feature/christmas-mystery`. Commit once per task.
  - Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
  - Never commit `stylua.exe` or `stylua.zip`.
  - **Never push or open a PR.** The user decides when to release.
- **CLAUDE.md rules**
  - Dependencies come in through `init(deps)`, and no system requires another. `QuestSystem` is passed in; `MysteryModels`, `ToolUtil`, `BuildUtil` and `MysteryRules` are stateless helpers.
  - Every event goes in `RemoteEvents.lua` with its direction and a sender → handler comment.
  - Only `GameSystems` touches the DataStore.
  - Prompts are handled on the server, and their text is the same for everyone.
  - Text for one player goes through `ToolUtil.notify` or a per-player event.
  - `os.clock` debounces are nil-safe (`if last and now - last < cd`).
  - Use only `task.*`.
- **LuaJIT-safe code.** Everything under `src/server/modules` and `src/shared` is loaded by specs. Don't use `+=`, `continue`, type annotations, backtick strings, `math.clamp`, `table.find` or `string.split`. If a Roblox API is missing from the mock, extend `RobloxMock.lua` and leave the module as it is.
- **Saved flags.** Use exactly these:
  - `clue:<id>`, where the ids are `dog`, `snowman`, `cat`, `bunny`, `owl` and `reindeer`
  - `mystery:finale`
  - `keepsake:star`

  They are saved through `GameSystems.addStoryFlag`. There is no change to the save shape and no key bump.
- **Agata**
  - Her name comes only from `StoryContent.CHILD_NAME`. Never insert a player's `Name` or `DisplayName` into any text.
  - Nothing that singles her out reaches other players.
  - No line before the finale may contain `PIP_NAME` or "dragon".
- **Theme.** The world objects are built only when `Config.SEASONAL_THEME == "christmas"`.
- **Config values**
  - `MYSTERY_FINALE_AT = 1798066800`, which is 24 Dec 2026 00:00 CET.
  - `MYSTERY_UTC_OFFSET_HOURS = 1`
  - `MYSTERY_CHILD_USER_IDS = {}`
  - `MYSTERY_CLUE_REWARD = { money = 20, score = 25 }`
  - `MYSTERY_FINALE_REWARD = { money = 500, score = 500 }`, paid to everyone. There is no child reward: leaderstats are public, so a bigger payout would single the child out. Her special present is the finale on her own screen. (Changed after review.)
  - `MYSTERY_TALK_COOLDOWN = 2`
- **Fixed copy**
  - `"Do you know " .. CHILD_NAME .. "? I have a message for her!"`
  - `"Hi " .. CHILD_NAME .. "! Is it you?"`
  - `"🎄 New: The Christmas Mystery! Press L to read your clues."`
- **Running tests.** From the repo root: `busted <spec>` for one spec, `busted` for the suite, `selene src/` for the lint and `./stylua.exe --check <changed files>` for the format (the CI commands; see CLAUDE.md). On Windows, run busted and selene in WSL or a Linux container.
- **Formatting.** Format only the files you changed: `./stylua.exe <files>`. Never run `./stylua.exe src/`, which rewrites line endings across the whole tree. `src/` uses tabs and the specs use spaces.

## Review Focus

1. **Leave and rejoin between clues.** The clues found earlier come back from the save. Test: Task 3, "keeps found clues across a rejoin".
2. **Opening the present at exactly `MYSTERY_FINALE_AT`, and one second before.** It opens at the unlock moment and refuses before it. Test: Task 4, "opens at exactly the unlock moment, not a second before".
3. **Hands full at the finale.** The Gingerbread becomes its sell price in money. Test: Task 4, "turns the Gingerbread into money when hands are full".
4. **Finale or join while the character has no HumanoidRootPart.** No error, and the sparkle appears on the next spawn. Test: Task 4, "survives a finale with no character".
5. **`IsFriendsWith` throws an error.** The player is treated as a stranger, the talk still works, and the check is cached rather than repeated on every talk. Test: Task 3, "treats a failing friend check as a stranger and asks only once".

---

### Task 1: MysteryRules, the shared pure rules

**Files:**
- Create: `src/shared/MysteryRules.lua`
- Test: `tests/spec/MysteryRules_spec.lua`

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `MysteryRules.FINALE_FLAG = "mystery:finale"`
  - `MysteryRules.KEEPSAKE_FLAG = "keepsake:star"`
  - `MysteryRules.FLAG_PREFIXES = { "clue", "mystery", "keepsake" }`
  - `MysteryRules.clueFlag(clueId: string) -> string` returns `"clue:" .. clueId`.
  - `MysteryRules.isChild(name: string?, displayName: string?, userId: number, childName: string, childUserIds: {number}) -> boolean`. True when `childName` is a plain, case-insensitive substring of `name` or `displayName` (use `string.find(..., 1, true)` on lowered strings), or when `userId` is in the list.
  - `MysteryRules.sleepsUntil(now: number, unlockAt: number, utcOffsetHours: number) -> number`. Returns 0 when `now >= unlockAt`. Otherwise returns `floor((unlockAt + off) / 86400) - floor((now + off) / 86400)`, with `off = utcOffsetHours * 3600`.
  - `MysteryRules.sleepsText(n: number) -> string` returns `"1 sleep"` or `"<n> sleeps"`.
  - `MysteryRules.foundCount(clues, found) -> number`, where `found` is a set `{ [clueId] = true }`.
  - `MysteryRules.nextMissing(clues, found, fromIndex: number?) -> (clue, index) | nil`. Scans `fromIndex + 1 .. #clues`, then `1 .. fromIndex`. A nil `fromIndex` scans from 1.
  - `MysteryRules.board(mystery, found) -> { suspects = { { id, name, icon, ruledOut } }, evidence = { string } }`. A suspect is ruled out when a found clue's `rulesOut` equals its id. `evidence` holds the found clues' `evidence`, in story order.

- [ ] **Step 1: Write the failing spec** `tests/spec/MysteryRules_spec.lua` (load it with `require("src.shared.MysteryRules")`):

```lua
local AT, OFF = 1798066800, 1 -- 24 Dec 2026 00:00 CET
describe("isChild", function()
    it("matches the child's name inside a username or display name, any case", function()
        assert.is_true(R.isChild("AgataPlay45", nil, 1, "Agata", {}))
        assert.is_true(R.isChild("xx", "agata_xo", 1, "Agata", {}))
        assert.is_true(R.isChild("MAGATAX", "", 1, "Agata", {}))
    end)
    it("does not match Agatha", function()
        assert.is_false(R.isChild("Agatha77", "Agatha", 1, "Agata", {}))
    end)
    it("matches a listed UserId whatever the name", function()
        assert.is_true(R.isChild("Bob", "Bob", 42, "Agata", { 42 }))
        assert.is_false(R.isChild("Bob", "Bob", 43, "Agata", { 42 }))
    end)
    it("reads the child's name literally, not as a pattern", function()
        assert.is_false(R.isChild("Agata", nil, 1, "Ag.ta", {}))
    end)
end)
describe("sleepsUntil", function()
    it("counts 18 sleeps on 6 December", function()
        assert.equals(18, R.sleepsUntil(1796515200 + 12 * 3600, AT, OFF))
    end)
    it("drops by one at Central European midnight, not UTC midnight", function()
        assert.equals(2, R.sleepsUntil(AT - 86400 - 1, AT, OFF))
        assert.equals(1, R.sleepsUntil(AT - 86400, AT, OFF))
    end)
    it("is 0 from the unlock moment on", function()
        assert.equals(1, R.sleepsUntil(AT - 1, AT, OFF))
        assert.equals(0, R.sleepsUntil(AT, AT, OFF))
        assert.equals(0, R.sleepsUntil(AT + 10 * 86400, AT, OFF))
    end)
end)
-- sleepsText: "1 sleep", "18 sleeps"
-- flags: clueFlag("dog") == "clue:dog"; FINALE_FLAG == "mystery:finale"; KEEPSAKE_FLAG == "keepsake:star"
-- nextMissing with clues = { {id="a"}, {id="b"}, {id="c"} }:
--   ({b=true}, 1) -> clue c, index 3;  ({a=true, c=true}, 3) -> b (wraps);
--   ({}, nil) -> a;  all found -> nil
-- board with suspects elf, ghost and clues { {id="a", evidence="small", rulesOut="elf"}, {id="b", evidence="wings"} }:
--   ({a=true}) -> elf.ruledOut true, ghost.ruledOut false, evidence {"small"}
--   ({b=true, a=true}).evidence == {"small", "wings"}  (story order)
```

- [ ] **Step 2: Run it and check it fails.** Run `busted tests/spec/MysteryRules_spec.lua`. Expected: FAIL, because module `src.shared.MysteryRules` is not found.
- [ ] **Step 3: Implement `src/shared/MysteryRules.lua`** with the interface above. Use pure Lua, and start it with a header comment saying that the server and the client both use it.
- [ ] **Step 4: Run it and check it passes.** Same command. Expected: every test passes, and selene reports 0 errors.
- [ ] **Step 5: Format and commit.**

```bash
./stylua.exe src/shared/MysteryRules.lua
git add src/shared/MysteryRules.lua tests/spec/MysteryRules_spec.lua
git commit -m "feat(mystery): shared rules for names, sleeps, clues and suspects"
```

---

### Task 2: Story data, quest tips and Config

**Files:**
- Modify: `src/shared/StoryContent.lua`. Add a `tip` to every `QUESTS` step, and add `StoryContent.MYSTERY` after `LETTERS`.
- Modify: `src/server/modules/Config.lua`. Add the `MYSTERY_*` values after the `XMAS_*` block.
- Test: `tests/spec/StoryContent_spec.lua`, `tests/spec/Config_spec.lua`

**Interfaces:**
- Consumes: `MysteryRules.FLAG_PREFIXES` from Task 1.
- Produces: `QUESTS[i].tip: string`, a one-line hint for the step, in the Keeper's voice. It also produces the following data shape, which Tasks 3 to 5 read. Every text value below that is in quotes is fixed copy. Write the rest from the beats in the spec's story table: short, warm, and at most 3 lines per dialogue.

```lua
StoryContent.MYSTERY = {
    title = "The Christmas Mystery",
    question = "Who leaves the presents?",
    intro = "Who leaves the presents? Talk to the animals wearing red scarves!",
    firstClueToast = "🎄 New: The Christmas Mystery! Press L to read your clues.",
    loading = "🎄 One moment… try again in a second!",
    suspects = { -- exactly these ids
        { id = "elf", name = "Santa's Elf", icon = "🧝" }, { id = "santa", name = "Santa", icon = "🎅" },
        { id = "ghost", name = "the Snow Ghost", icon = "👻" }, { id = "keeper", name = "the Castle Keeper", icon = "🏰" },
    },
    unknownSuspect = { name = "???", icon = "❓" },
    greetings = {
        child = { "Hi " .. CHILD_NAME .. "! Is it you?" },
        friend = { "You're " .. CHILD_NAME .. "'s friend, aren't you? Then you can hear it too…" },
        other = { "Do you know " .. CHILD_NAME .. "? I have a message for her!", "Well… I'll tell you too. Can you keep a secret?" },
        again = "Hello again!",
        againChild = "Hi again, " .. CHILD_NAME .. "!",
    },
    tipLead = "By the way, the Castle Keeper says: ",
    allFoundEarly = "You found every clue! Come back to the big tree on Christmas Eve, something special is waiting. %s to go!",
    allFoundOpen = "Hurry to the big tree, someone's waiting for you!",
    afterFinale = { "Merry Christmas! " .. PIP_NAME .. " says thank you!" },
    clues = { -- story order: dog, snowman, cat, bunny, owl, reindeer
        -- { id, messenger, icon, shape = id, childLine, lines = {…}, evidence, rulesOut = suspect id | nil,
        --   hint (cryptic, for the tab), pointer (names this messenger and place, spoken by others), night = optional }
    },
    present = { objectText = "Mystery Present", tag = "To whoever solves the mystery",
        notYet = "🎁 The tag says: Solve the mystery first! (%d/%d clues)",
        tooEarly = "🎁 The tag says: Do not open until Christmas Eve! %s to go." },
    sign = { counting = "🎄 Who leaves the presents? Ask the animals!\n%s until Christmas Eve",
        open = "🎄 It's Christmas Eve! Has anyone solved the mystery?" },
    finale = { speaker = PIP_TITLE, icon = "☁️", pip = {…}, lettersLine = "…", child = {…}, other = {…} },
    childLetter = { title = "…", body = "…" }, -- Pip's Christmas letter (Agata)
    thankYouNote = { title = "…", body = "…" },
}
```

`rulesOut` per clue: `snowman` → `elf`, `cat` → `santa`, `bunny` → `ghost`, `reindeer` → `keeper`. `dog` and `owl` rule nothing out.

Add the Config values as listed in Global Constraints. Add the spots too, each as `{ pos = Vector3, face = unit horizontal Vector3 }`:

| Spot | `pos` | `face` |
|---|---|---|
| `dog` | `BASE_POSITION + (-16, 1, 10)` | `(1,0,0)` |
| `snowman` | `(-24, 0, -200)` | `(1,0,0)` |
| `cat` | `(7, 1, -46)` | `(0,0,-1)` |
| `bunny` | `(36, 0, -303)` | `(-1,0,0)` |
| `owl` | `SKY_ELEVATOR_POS + (20, 0, -14)` | `(-1,0,0)` |
| `reindeer` | `SKY_CASTLE_CENTER + (24, 2, 36)` | `(0,0,1)` |
| `present` | `XMAS_TREE_POS + (-16, 0, -4)` | `(-1,0,0)` |
| `sign` | `XMAS_TREE_POS + (-20, 0, 10)` | `(-1,0,0)` |

Where each spot sits:
- **snowman:** beside the entrance path, beyond the candy canes.
- **cat:** in the lobby, by the small tree.
- **bunny:** on the river's north bank, east of the bridge.
- **owl:** just off the elevator plaza.
- **reindeer:** in the courtyard, inside the gate.
- **present** and **sign:** on the hotel side of the big tree, clear of the gift presents, the card and the snowman.

- [ ] **Step 1: Write the failing specs.** Add them to `StoryContent_spec` under `describe("mystery")`, plus two tests in `describe("quests")`:
  - "has six clues in story order with unique short ids": the ids equal `{ "dog","snowman","cat","bunny","owl","reindeer" }`, and each id is at most 20 characters.
  - "gives every clue a messenger, icon, lines, evidence, hint and pointer": every one of those is a non-empty string, `#lines >= 1`, and `childLine` is a non-empty string.
  - "rules out each suspect exactly once": every `rulesOut` names a suspect id, and every suspect id is ruled out by exactly one clue.
  - "keeps Pip a secret before the finale": walk every string in `MYSTERY` except the keys `finale`, `childLetter`, `thankYouNote` and `afterFinale`. None, lowercased, contains `PIP_NAME:lower()` or `"dragon"`.
  - "greets the child and strangers in the user's words": `greetings.child[1] == "Hi " .. CHILD_NAME .. "! Is it you?"`, and `greetings.other[1] == "Do you know " .. CHILD_NAME .. "? I have a message for her!"`.
  - "keeps the child's name out of public text": `present.objectText`, `present.tag`, `sign.counting`, `sign.open` and every `clue.messenger` don't contain `CHILD_NAME`.
  - "has the format slots the server fills": `string.format(present.notYet, 5, 6)`, `string.format(present.tooEarly, "3 sleeps")`, `string.format(allFoundEarly, "3 sleeps")` and `string.format(sign.counting, "3 sleeps")` all succeed and contain the argument.
  - quests: "gives every step a short tip": `tip` is a non-empty string.
  - quests: "never uses a mystery flag prefix as a step id": no step id is in `MysteryRules.FLAG_PREFIXES`.

  Add these to `Config_spec` under `describe("christmas mystery")`:
  - "opens the finale at midnight Central European time on Christmas Eve": `MYSTERY_FINALE_AT == 1798066800`, `MYSTERY_UTC_OFFSET_HOURS == 1`, and `(MYSTERY_FINALE_AT + 3600) % 86400 == 0`.
  - "has a spot for every clue, the present and the sign": each `pos` is a Vector3, and each `face` has `Y == 0` and a magnitude within 0.01 of 1.
  - "puts the cat on the hotel's ground floor and the other ground spots outside it": for the cat, `|x - c.X| < HOTEL_SIZE.X/2`, `|z - c.Z| < HOTEL_SIZE.Z/2` and `pos.Y < FLOOR_HEIGHT`. For `dog`, `snowman`, `bunny`, `owl`, `present` and `sign`, `max(|x|,|z|)` relative to `HOTEL_CENTER` is greater than `HOTEL_SIZE.X/2 + 5`.
  - "puts the reindeer inside the Sky Castle": it lies inside `SKY_CASTLE_BOUNDS`.
  - "keeps spots at least 8 studs apart": check every pair.
  - "starts with no child UserIds, and pays the child more": `#MYSTERY_CHILD_USER_IDS == 0`, `MYSTERY_CLUE_REWARD` is `{20, 25}`, and child money is greater than finale money, which is greater than 0.
- [ ] **Step 2: Run them and check they fail.** Run `busted tests/spec/StoryContent_spec.lua` and `busted tests/spec/Config_spec.lua`. Expected: the new tests fail because `MYSTERY` / `MYSTERY_*` is nil.
- [ ] **Step 3: Add the data and Config values** as specified. Each Config line gets a short comment.
- [ ] **Step 4: Run them and check they pass.** Same commands. Expected: everything passes, old tests included.
- [ ] **Step 5: Format and commit.**

```bash
./stylua.exe src/shared/StoryContent.lua src/server/modules/Config.lua
git add src/shared/StoryContent.lua src/server/modules/Config.lua tests/spec/StoryContent_spec.lua tests/spec/Config_spec.lua
git commit -m "feat(mystery): story text, Keeper tips and messenger spots"
```

---

### Task 3: ChristmasMystery, covering messengers, talking and saving

**Files:**
- Create: `src/server/modules/MysteryModels.lua` (a stateless builder)
- Create: `src/server/modules/ChristmasMystery.lua`
- Modify: `src/shared/RemoteEvents.lua`
  - Add `MysteryUpdate` and `PlayFinale` (RemoteEvents in the `Events` folder).
  - Change the `ShowDialogue` comment to `{ speaker, lines, icon? }` and `(QuestSystem, ChristmasMystery → QuestUI.client)`.
- Modify: `tests/mock/RobloxMock.lua`. On Player, add `DisplayName = ""` and `IsFriendsWith`, as below.
- Modify: `src/server/Main.server.lua`
- Modify: `CLAUDE.md`
- Test: `tests/spec/ChristmasMystery_spec.lua` (new), `tests/spec/RemoteEvents_spec.lua`

**Interfaces:**
- **Consumes:**
  - from Task 1: all of `MysteryRules`
  - from Task 2: `StoryContent.MYSTERY` and `Config.MYSTERY_*`
  - from `GameSystems`: `hasStoryFlag`, `addStoryFlag` (true the first time), `getStoryFlags`, `getLetters`, `addMoney`, `addScore`, `isDataReady`, `onDataReady`
  - `QuestSystem.currentStep(player) -> step | nil`, using `step.tip`
  - `ToolUtil.notify`
  - `BuildUtil.makePart`, where `decor = true` makes a part non-colliding, non-query and non-touch
- **Produces:**
  - `MysteryModels.MESSENGER_TAG = "MysteryMessenger"`
  - `MysteryModels.buildMessenger(parent, clue, spot) -> (model, prompt)`. Builds an anchored block animal shaped by `clue.shape`, facing `spot.face`, at `spot.pos`.
    - The model is named `Messenger_<id>`, carries the attribute `ClueId`, and is tagged with `MESSENGER_TAG`.
    - Parts:
      - `Body` is the only collidable part.
      - `Scarf` is red decor.
      - `Envelope` is Neon decor with a `PointLight` named `EnvelopeGlow`.
      - Every other part is decor.
    - It has no Humanoid and no `IsCreature`, and its name never starts with `Guard_`.
    - The prompt `MysteryTalk` sits on `Body`: `ActionText = "Talk"`, `ObjectText = clue.messenger`, key E, `RequiresLineOfSight = false`, `MaxActivationDistance = 10`.
  - `MysteryModels.buildPresent(parent, spot, mystery) -> (part, prompt)`. The part `MysteryPresent` is a glowing wrapped box with a tag label showing `mystery.present.tag`. The prompt `MysteryOpen` has `ActionText = "Open"` and `ObjectText = mystery.present.objectText`.
  - `MysteryModels.buildSign(parent, spot) -> (part, label)`. The part is `MysteryCountdownSign`; the label is a SurfaceGui TextLabel.
  - `ChristmasMystery.init(config, gameSystems, remoteEvents, storyContent, questSystem)`
  - `ChristmasMystery.build() -> refs | nil`. `refs = { model, prompts = { [clueId] = prompt }, presentPart, presentPrompt, signLabel }`. Everything goes under a `ChristmasMystery` Model in `workspace`. It returns nil and builds nothing when the theme is off.
  - `ChristmasMystery.playerKind(player) -> "child" | "friend" | "other"`
  - `ChristmasMystery.talk(player, clueId)`
  - `ChristmasMystery.sendUpdate(player)` fires `MysteryUpdate` with `{ active = themeOn, found = { clueId… } in story order, total = 6, finaleDone, unlockAt = MYSTERY_FINALE_AT, utcOffsetHours, isChild }`.

**Mock addition** (Player branch of `Instance.new`):

```lua
rawset(inst, "DisplayName", "")
inst.IsFriendsWith = function(self, userId)
    rawset(self, "_friendChecks", (rawget(self, "_friendChecks") or 0) + 1)
    if rawget(self, "_friendsError") then error("friends service unavailable") end
    local friends = rawget(self, "_friends")
    return friends ~= nil and friends[userId] == true
end
```

**`playerKind` decides:**
1. **Child:** `MysteryRules.isChild(player.Name, player.DisplayName, player.UserId, CHILD_NAME, MYSTERY_CHILD_USER_IDS)`.
2. **Friend:** for each target (the UserIds of other in-server players who are the child, then the listed ids), call `pcall(player.IsFriendsWith, player, target)`. Cache the result per `UserId .. ":" .. target`; an error counts as false. Clear the cache on `PlayerRemoving`.
3. **Other:** anyone else.

**`talk` decides.** Rules are checked in order, and the first one that matches wins:

```text
talk(player, clueId)
  clue, index = clue with this id            -- unknown id: return
  not isDataReady        -> notify(loading); return
  debounce per UserId with MYSTERY_TALK_COOLDOWN (nil-safe os.clock)
  kind, found = playerKind(player), the set of clue ids whose flag is set
  if FINALE_FLAG set     -> lines = afterFinale + tip
  elseif found[clueId]   -> lines = { kind == "child" and againChild or again } + reminder + tip
  else                   -> lines = greetings[kind] + (child: clue.childLine) + clue.lines
                            addStoryFlag(clueFlag(clueId)), then pay MYSTERY_CLUE_REWARD
                            lines += reminder (computed after adding the clue)
                            first clue found -> notify(firstClueToast)
                            sendUpdate(player)
  ShowDialogue:FireClient(player, { speaker = clue.messenger, icon = clue.icon, lines = lines })
reminder = nextMissing(clues, found, index).pointer,
           or (all found) format(allFoundEarly, sleepsText(sleepsUntil(os.time(), AT, OFF))) before AT, else allFoundOpen
tip      = tipLead .. step.tip, only when questSystem.currentStep(player) has a tip
```

**`init`:**
- hooks `GameSystems.onDataReady`, and also covers players already ready;
- on data ready, sends `sendUpdate` when the theme is on or the player has any `clue:` or `mystery:finale` flag;
- connects `Players.PlayerRemoving` to clear the debounce and the friend cache.

**`build`:**
- places each clue's messenger at `Config.MYSTERY_SPOTS[clue.id]`, and wires `prompt.Triggered` to `talk`;
- builds the present and the sign. Their handlers arrive in Task 4; until then the present prompt is not connected.

- [ ] **Step 1: Write the failing spec** `tests/spec/ChristmasMystery_spec.lua`.
  - **Setup.** Copy `setup` / `join` / `leave` from `QuestSystem_spec`: real `GameSystems` with the in-memory DataStore and fresh modules. Capture `ShowDialogue`, `MysteryUpdate`, `PlayFinale` and `Notify` as `{ player, payload }`. Use a stub `questSystem = { currentStep = function() return { tip = "Ride the Sky Elevator." } end }`.
  - **Fake clocks.** Fake `os.clock` and `os.time`, and restore both in `after_each`.
  - **Firing prompts.** Fire talks with `refs.prompts[id].Triggered:_fire(player)`.
  - **Building:**
    - "builds six messengers at their spots, plus the present and the sign": 6 prompts, and each `Body` is less than 6 studs from its spot `pos`.
    - "makes messengers untargetable": no `Humanoid` in any descendant, no `IsCreature` attribute, no `Guard_` name, and no ancestor named `Castle`.
    - "uses the same prompt text for everyone, without the child's name": `ActionText == "Talk"`, `ObjectText == clue.messenger`, and no prompt text contains `CHILD_NAME`.
    - "builds nothing when the theme is off": `build()` returns nil and `workspace:FindFirstChild("ChristmasMystery")` is nil.
    - "keeps the present clear of the tree's presents, card and snowman": build `ChristmasDecor` first. The horizontal distance from `MysteryPresent` to each `Present_i`, to `ChristmasCard` and to every `SnowBall` is at least 5.
  - **Talking:**
    - "greets a stranger with the message for Agata": for `Bob`, `lines[1] == greetings.other[1]`, `speaker == clue.messenger` and `icon == clue.icon`. The lines contain every `clue.lines` entry and not `clue.childLine`.
    - "recognises Agata by her username": for `AgataPlay45`, `lines[1] == greetings.child[1]` and the lines contain `clue.childLine`.
    - "recognises Agata's friend in the same server": the child is UserId 10 and in the server, and `Bob._friends = { [10] = true }`. Bob gets `lines[1] == greetings.friend[1]`.
    - "treats a failing friend check as a stranger and asks only once": the child is in the server and `Bob._friendsError = true`. Bob talks twice, with the clock moved past the cooldown in between. Both talks greet him as other, and `Bob._friendChecks == 1`.
    - "saves the clue and pays once": the flag `clue:dog` is set, Money goes up by 20 and Score by 25. A second talk after the cooldown pays nothing, and `lines[1] == greetings.again`.
    - "pays once on a same-frame double trigger": two `_fire` calls at the same fake time give one dialogue and +20 money.
    - "ignores talks before the player's data is ready": the player is not ready. Result: a `loading` toast and no flag.
    - "points at the next missing clue, wrapping around": `snowman`, `cat`, `bunny` and `owl` are already flagged. Talking to `reindeer` ends with the `dog` clue's `pointer`.
    - "repeat visit reminds where to go and adds the Keeper tip": with `dog` found, talking to `dog` again gives the lines `{ again, snowman.pointer, tipLead .. "Ride the Sky Elevator." }`.
    - "tells early finishers to come back on Christmas Eve": `os.time` is `AT - 3*86400` and five clues are flagged. Talking to the sixth ends with `format(allFoundEarly, "3 sleeps")`.
    - "sends finishers on Christmas Eve to the tree": with `os.time = AT`, the last line is `allFoundOpen`.
    - "thanks players after the finale": with `mystery:finale` flagged, `lines[1] == afterFinale[1]`.
    - "toasts the first clue once": the first new clue sends `firstClueToast`, and the second new clue doesn't send it again.
    - "sends the found clues to the player": the last `MysteryUpdate` payload has `found == {"dog"}`, `total == 6`, `isChild == false`, `unlockAt == 1798066800` and `active == true`.
    - "keeps found clues across a rejoin": mirror `QuestSystem_spec`'s "keeps finished steps across a rejoin". Talk to `dog`, call `leave(player)`, and read `saved = store()._data[tostring(id)]`. Then a fresh `setup()` and `join(id, saved)`: the `MysteryUpdate` has `found == {"dog"}`.
    - "keeps Agata's lines on her screen": the child talks while Bob is in the server. Every captured `ShowDialogue`, `MysteryUpdate` and `Notify` is addressed to the child.
    - "sends clues read-only after the season": with the theme off, a player saved with `clue:dog` gets `MysteryUpdate` with `active == false` and `found == {"dog"}`. A player with no flags gets none.
  - **`RemoteEvents_spec`:** add `MysteryUpdate` and `PlayFinale` to the list of quest RemoteEvents checked to be inside the Events folder.
- [ ] **Step 2: Run it and check it fails.** Run `busted tests/spec/ChristmasMystery_spec.lua`. Expected: FAIL, because module `ChristmasMystery` is not found.
- [ ] **Step 3: Extend the mock.** Then add the two events, with comments, to `RemoteEvents.lua`:

```lua
-- Server → Client: this player's Christmas Mystery state
-- { active, found, total, finaleDone, unlockAt, utcOffsetHours, isChild } (ChristmasMystery → LetterUI.client, MysteryClient.client)
MysteryUpdate = getOrCreate(eventsFolder, "MysteryUpdate", "RemoteEvent"),
-- Server → Client: play Pip's finale scene by the big tree { variant, position } (ChristmasMystery → MysteryClient.client)
PlayFinale = getOrCreate(eventsFolder, "PlayFinale", "RemoteEvent"),
```

- [ ] **Step 4: Implement `MysteryModels.lua` and `ChristmasMystery.lua`** to the interfaces above. Each file gets a header comment in the style of `QuestSystem.lua`. Keep the six shape builders small; they have the same parts budget as a snowman.
- [ ] **Step 5: Run it and check it passes.** Run `busted tests/spec/ChristmasMystery_spec.lua`, then `busted` for the whole suite and `selene src/`. Expected: all specs pass and selene reports 0 errors.
- [ ] **Step 6: Wire up Main.** Add `local ChristmasMystery = safeRequire(modules.ChristmasMystery, "ChristmasMystery")`. Call `ChristmasMystery.init(Config, GameSystems, RemoteEvents, StoryContent, QuestSystem)` right after `QuestSystem.init`, and `ChristmasMystery.build()` right after `ChristmasDecor.build()`, each with a one-line comment.
- [ ] **Step 7: Update CLAUDE.md.**
  - Add a **Christmas Mystery** paragraph under "Seasonal theme" covering:
    - the module and the helpers (`MysteryModels` for the server only, `MysteryRules` shared);
    - the flags;
    - player kinds;
    - that Agata-specific content is per-player only;
    - that the finale is gated on `MYSTERY_FINALE_AT`.
  - Add the `ChristmasMystery` calls to the boot-order list.
- [ ] **Step 8: Build, format and commit.**

```bash
./rojo.exe build default.project.json -o game.rbxl
./stylua.exe src/server/modules/MysteryModels.lua src/server/modules/ChristmasMystery.lua src/shared/RemoteEvents.lua src/server/Main.server.lua
git add src/server/modules/MysteryModels.lua src/server/modules/ChristmasMystery.lua src/shared/RemoteEvents.lua src/server/Main.server.lua tests/mock/RobloxMock.lua tests/spec/ChristmasMystery_spec.lua tests/spec/RemoteEvents_spec.lua CLAUDE.md
git commit -m "feat(mystery): messenger animals that greet Agata and hand out saved clues"
```

---

### Task 4: The Christmas Eve present, the finale and the keepsake

**Files:**
- Modify: `src/server/modules/ChristmasMystery.lua`
- Modify: `CLAUDE.md` (one sentence on the finale and the keepsake)
- Test: `tests/spec/ChristmasMystery_spec.lua`

**Interfaces:**
- **Consumes:**
  - from Task 3: `refs.presentPart`, `refs.presentPrompt`, `refs.signLabel`, `playerKind` and `sendUpdate`
  - `ToolUtil.findFoodType`, `makeFoodTool` and `hasRoomForFood`
  - `GameSystems.getLetters`
- **Produces:**
  - `ChristmasMystery.openPresent(player)`, connected to `presentPrompt.Triggered` in `build`.
  - `ChristmasMystery.refreshSign() -> string`. Sets and returns the sign text: `sign.open` from `MYSTERY_FINALE_AT` on, otherwise `format(sign.counting, sleepsText(...))`. `build` calls it once, then from a `task.spawn` loop every 60 s while the label is parented.
  - `ChristmasMystery.applyKeepsake(player, character?) -> boolean`, where `character` defaults to `player.Character`. When the player has `keepsake:star` and the character has a `HumanoidRootPart`, it makes sure the HRP holds exactly one `ParticleEmitter` named `MysteryStarSparkle`: soft white-gold, default texture, low rate.
  - The `PlayFinale` payload: `{ variant = playerKind(player), position = refs.presentPart.Position }`.

**`openPresent` decides:**

```text
not isDataReady -> notify(loading); return;  debounce per UserId (MYSTERY_TALK_COOLDOWN)
n < total       -> notify(format(present.notYet, n, total)); return
os.time() < AT  -> notify(format(present.tooEarly, sleepsText(sleepsUntil(os.time(), AT, OFF)))); return
kind = playerKind(player)
if addStoryFlag(FINALE_FLAG) then             -- first time only
    addStoryFlag(KEEPSAKE_FLAG)
    pay MYSTERY_FINALE_REWARD (everyone, the child too); Gingerbread tool into Backpack when hasRoomForFood, else addMoney(gingerbread.sellPrice)
    applyKeepsake(player); sendUpdate(player)
PlayFinale:FireClient(player, payload)       -- every time: replays are free
ShowDialogue:FireClient(player, { speaker = finale.speaker, icon = finale.icon,
    lines = finale.pip + (any letter found: finale.lettersLine) + (child: finale.child, else finale.other) })
```

**Keepsake hooks in `init`.** These run whatever the theme, because the keepsake outlasts the season:
- for every player, existing ones and those joining through `PlayerAdded`, connect `CharacterAdded`. The handler calls `applyKeepsake(player, character)` once that character's HRP exists, however late: at once if it is there, otherwise when it is added (`ChildAdded`), until the character is removed;
- the data-ready handler also calls `applyKeepsake`.

- [ ] **Step 1: Write the failing tests**, in a new `describe("finale")` block. The character fixture is a Model with a Part named `HumanoidRootPart`; set it on `player.Character`.
  - "refuses before all clues are found": 5 clues and `os.time = AT + 1`. The toast equals `format(present.notYet, 5, 6)`, and there is no `PlayFinale`.
  - "opens at exactly the unlock moment, not a second before": 6 clues. At `AT - 1` the toast equals `format(present.tooEarly, "1 sleep")` and there is no `PlayFinale`. At `AT`, after the cooldown, `PlayFinale` fires once.
  - "pays a stranger once, with a Gingerbread":
    - after the first open: Money +150, Score +150, exactly one food tool with `FoodId == "Gingerbread"`, and both flags set;
    - opening again after the cooldown: `PlayFinale` fires a second time, but Money doesn't change and there's still one Gingerbread.
  - "turns the Gingerbread into money when hands are full": the Backpack holds `MAX_FOOD_CARRIED` food. Money goes up by 150 + 25.
  - "gives Agata her special present": for `AgataPlay45`, Money +500, Score +500, `PlayFinale.variant == "child"`, no food given, and the dialogue contains every `finale.child` line and no `finale.other` line.
  - "mentions Pip's letters only to players who found one": after `GameSystems.recordLetterFound(player, "letter_1")` the lines contain `lettersLine`; without it they don't.
  - "adds the keepsake sparkle now and on every spawn": after the finale, the HRP has `MysteryStarSparkle`. `CharacterAdded:_fire(newCharacter)` gives the new HRP one emitter, and a second `applyKeepsake` doesn't add a duplicate.
  - "survives a finale with no character": with `player.Character = nil`, `openPresent` doesn't error and the flag is set. Setting a character and firing `CharacterAdded` then adds the sparkle.
  - "keeps the sparkle after the season": the theme is off and the player was saved with `keepsake:star`. Join and spawn: the sparkle is there.
  - "counts down on the sign": at `os.time = AT - 18*86400`, `refreshSign()` contains `"18 sleeps"`. At `AT` it equals `sign.open`.
  - "keeps the finale private": the child opens the present while Bob is in the server. Every `PlayFinale`, `ShowDialogue` and `Notify` is addressed to the child.
- [ ] **Step 2: Run them and check they fail.** Run `busted tests/spec/ChristmasMystery_spec.lua`. Expected: the new tests fail because `openPresent` / `refreshSign` / `applyKeepsake` is nil.
- [ ] **Step 3: Implement** `openPresent`, `refreshSign`, `applyKeepsake` and the hooks, as specified above.
- [ ] **Step 4: Run them and check they pass.** Run `busted tests/spec/ChristmasMystery_spec.lua`, then `busted` for the whole suite and `selene src/`. Expected: all pass and selene reports 0 errors.
- [ ] **Step 5: Update CLAUDE.md, format and commit.**

```bash
./stylua.exe src/server/modules/ChristmasMystery.lua
git add src/server/modules/ChristmasMystery.lua tests/spec/ChristmasMystery_spec.lua CLAUDE.md
git commit -m "feat(mystery): Christmas Eve present, Pip's finale and the star keepsake"
```

---

### Task 5: Client, covering the dialogue icon, Mystery tab, envelopes, finale scene and gold star

**Files:**
- Modify: `src/client/QuestUI.client.lua`
- Create: `src/client/MysteryPage.lua`. This is a ModuleScript in the `GameClient` folder, required by `LetterUI`.
- Modify: `src/client/LetterUI.client.lua`
- Create: `src/client/MysteryClient.client.lua`
- Modify: `README.md`
- There are no busted specs here: client scripts don't run under the mock. Their logic comes from `MysteryRules`, which Task 1 tests.

**Interfaces:**
- **Consumes:**
  - `MysteryUpdate` and `PlayFinale` payloads from Task 3 and Task 4
  - `ShowDialogue` with `icon`
  - `StoryContent.MYSTERY` and `PIXEL_ART.pip`
  - `MysteryRules.board`, `nextMissing`, `sleepsUntil` and `sleepsText`
  - `BuildUtil.buildPixelArt` (its options are in `BuildUtil_spec`: `rows`, `palette`, `origin`, `pixelSize`, `right`, `up`, `parent`)
- **Produces:**
  - `MysteryPage.mount(parent: ScreenGui, ui) -> page`, where:
    - `ui = { button, round, stroke, PARCHMENT, INK, BERRY, openParchment }`;
    - `page = { frame: Frame, render(payload) }`;
    - `openParchment(header, title, body)` is LetterUI's popup, refactored out of `openLetter`.

- [ ] **Step 1: QuestUI.** Store `icon` in the dialogue queue entry, and set `speakerLabel.Text = (current.icon or "🏰") .. " " .. speaker`.
- [ ] **Step 2: LetterUI.**
  - Refactor the popup into `openParchment(header, title, body)`; `openLetter` calls it.
  - Add a tab strip at the top of the list window: "✉ Letters" | "🎄 Mystery".
  - Mount `MysteryPage` as a sibling window with the same tab strip.
  - Listen to `MysteryUpdate`: keep the last payload, show the 🎄 tab only when `payload.active or #payload.found > 0`, and call `page.render(payload)`.
  - L and the letters button open whichever tab was shown last.
- [ ] **Step 3: `MysteryPage.render(payload)`** shows, top to bottom:
  1. the title;
  2. the countdown: `sleepsText(sleepsUntil(workspace:GetServerTimeNow(), unlockAt, utcOffsetHours)) .. " until Christmas Eve"`, or "It's Christmas Eve!" at 0;
  3. `intro` when no clues have been found;
  4. the suspects from `MysteryRules.board`: RichText `<s>…</s>` for ruled-out suspects, then `❓ ???` with the evidence bullets;
  5. six clue rows:
     - found: `#n icon messenger`, and clicking opens `openParchment("Clue n of 6", messenger, lines joined)`;
     - missing: `#n ???  ` plus `clue.hint`;
  6. after the finale, a row that opens `childLetter` when `isChild`, otherwise `thankYouNote`.

  The countdown refreshes once a minute while the page is open.
- [ ] **Step 4: `MysteryClient.client.lua`.** It uses `MESSENGER_TAG = "MysteryMessenger"`, which must match `MysteryModels.MESSENGER_TAG`.
  - **Envelopes:** on `MysteryUpdate`, and for tagged models added later, each found clue's `Envelope` is set to `Transparency = 0.6` with `EnvelopeGlow.Enabled = false`, locally.
  - **Finale:** on `PlayFinale { variant, position }`:
    - build Pip locally from `PIXEL_ART.pip`, with `pixelSize = 0.8`, facing the camera, inside a local Model `PipFinale` in `workspace`;
    - start it at `position + (0, 40, 0)` and fly it down to `position + (0, 6, 0)` over 4 s, using Heartbeat and `PivotTo`;
    - give a sparkle burst, a gentle bob for 20 s, then a fade and `Destroy`;
    - ignore a new `PlayFinale` while a scene is playing.
  - **Gold star:** when the payload has `isChild` and `finaleDone`, the local character's HRP gets a local BillboardGui "⭐" in gold, offset to above the shoulder (`StudsOffset = (1.5, 2.5, 0)`). Re-add it on `CharacterAdded`. Only this client creates it, so other players never see it.
- [ ] **Step 5: README.md.** Add a "Christmas Mystery" gameplay section:
  - talk (E) to the animals in red scarves;
  - L → 🎄 Mystery shows clues, suspects and the countdown;
  - open the Mystery Present under the big tree on Christmas Eve.

  Don't describe the ending.
- [ ] **Step 6: Run the checks.**
  - `busted` for the whole suite and `selene src/`: all pass, selene 0 errors.
  - `./stylua.exe` on the four Lua files: clean.
  - `./rojo.exe build default.project.json -o …/check.rbxl`: "Built project".
- [ ] **Step 7: Commit.**

```bash
git add src/client/QuestUI.client.lua src/client/MysteryPage.lua src/client/LetterUI.client.lua src/client/MysteryClient.client.lua README.md
git commit -m "feat(mystery): Mystery tab, envelope glows, Pip's finale scene and the gold star"
```

---

### Task 6: Whole-branch verification and the play-test list

**Files:** none changed, unless a check fails.

- [ ] **Step 1: Run the full CI check.**
  - `busted`: all specs pass (the previous count plus the new ones), and selene reports 0 errors.
  - `./stylua.exe --check` on the changed files passes.
  - `rojo build` succeeds.
- [ ] **Step 2: Confirm the guards with a search.**
  - `grep -rn "DisplayName\|\.Name \.\." src/server/modules/ChristmasMystery.lua` shows no player name concatenated into text.
  - `git status` shows no `stylua.exe` / `stylua.zip` staged.
- [ ] **Step 3: Hand the user this Studio play-test list** (`./rojo.exe serve`, Test → 2 players; one player renamed in the test settings or a real account containing "Agata"). Then stop. **Ask before pushing anything.**
  - All six messengers stand at their spots, untouched by the walls, path, plaza, gate or tree presents. Each shows "Talk" and its name.
  - The stranger hears "Do you know Agata? I have a message for her!" and the child hears "Hi Agata! Is it you?". Speech shows only on the speaker's own screen.
  - A clue pays once. L → 🎄 Mystery shows the clue, the crossed-out suspect, the evidence and the hints for missing clues, and an envelope stops glowing for that player only.
  - A rejoin keeps the clues.
  - Find all six clues first: the present checks the clue count before the date. Then the present before Christmas Eve gives the "sleeps to go" toast. To test the finale, temporarily set `MYSTERY_FINALE_AT` to a past time and do not commit it: Pip flies down, the lines play, the reward and the sparkle appear, and the gold star is visible only on the child's own screen.
  - The countdown sign reads correctly.

---

### Task 7 (optional, only if time allows): Extras

These run only after the user confirms there is time before release. Each is its own commit, with a test where it runs on the server.

- [ ] **Night lines.** When `Lighting.ClockTime >= 20 or < 6` and `clue.night` is set, `talk` puts `clue.night` first. Test: "adds the night line only at night", with `game:GetService("Lighting").ClockTime` set to 22, then 12.
- [ ] **Fireworks.** In `MysteryClient`, add fireworks for the `"child"` variant: local neon bursts, with no new assets.
- [ ] **Idle motion.** In `MysteryClient`, messengers make a small local bob and turn toward the local player within 15 studs.
