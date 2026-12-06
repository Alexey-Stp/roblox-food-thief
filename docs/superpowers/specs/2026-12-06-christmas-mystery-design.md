# Christmas Mystery: "Who leaves the presents?"

Design, 2026-12-06. Branch `feature/christmas-mystery`, on top of `feature/sky-castle`. Built before Phase 3 (creatures) of the main plan.

Marked **(my call)**: decisions the designer made after the user handed over the how ("yes, do your proposal"). Everything else the user asked for or chose.

## Intent

The game is a gift for Agata, aged 8 to 11. Pip's letters (Phase 2) already leave notes for her around the world. The user wants a second thread that feels alive:

- Animals and friendly creatures stop her and ask, "Do you know Agata? I have a message for her!"
- When the player *is* Agata (a username such as AgataPlay45), they recognise her: "Hi Agata! Is it you?"
- Each animal tells one part of a Christmas mystery and points to the next animal.
- She learns the story piece by piece. The ending is a surprise on Christmas Eve that's meant for her.

The user's words: "she can get this story by parts and to know final at the end", "using best gameplay practice polish these ideas".

The user chose:
- A **separate Christmas mystery**, not part of the Castle Keeper's quest chain, whose ending reveals Pip.
- **Mixed timing**: clues can be found any time, and the finale opens on **Christmas Eve**.

It should ship before 24 December 2026.

## Goals

- Agata can find all six story parts herself, in any order, without getting stuck.
- Every part ends with a clear pointer to the next animal.
- Being recognised by name feels personal ("Hi Agata! Is it you?").
- The final reveal waits until Christmas Eve, and a countdown makes the wait part of the fun.
- The finale gives her a surprise that is clearly hers: a personal letter from Pip, a gift and a keepsake that lasts.
- Any other player can also solve the mystery and gets a smaller thank-you gift, so nobody is left out.
- Story parts, once found, can be read again at any time.

## Non-goals

- Not part of the Keeper's quest chain. It doesn't block quests or depend on them, although messengers do pass on Keeper tips (see Scenarios).
- Not the Phase 5 pet system. The messengers can't be fed or adopted.
- No new uploaded assets: block-art and parts only, like Phases 0 to 2.
- No yearly replay. A second mystery next Christmas would be new content.

## Anti-goals: failures even if it works

- **Agata named in public.** Everything that singles her out appears on her own screen only: dialogue, the finale, the special gift and her gold star. What other players can see (the keepsake sparkle) is the same for every finisher. Nothing appears in chat bubbles, server-wide toasts or shared prompt text. No surname, school, town or any other identifying detail anywhere.
- **Echoing a username.** No player's username or DisplayName is ever inserted into text. "Agata" in the lines always comes from `StoryContent.CHILD_NAME`, which is developer text, so nothing needs chat filtering.
- **Agata stuck.** She can't miss a clue for good, can't be locked out by the main quests (except that the castle animal needs the Sky Elevator, which the first quests teach), and always knows where the next missing part is.
- **The ending spoiled.** Pip's reveal plays only for the player who earned it. Nobody else sees Pip land.
- **Everyone else feeling shut out.** The whole mystery and a reward are open to every player. Only the greeting lines and the special present differ.

## Constraints

- **Project rules.** Follow CLAUDE.md:
  - `init(deps)` injection; no system requires another (`QuestSystem` is passed in through `init`).
  - Every event is listed in `RemoteEvents.lua` with its direction and sender → handler.
  - Only `GameSystems` touches the DataStore.
  - Prompts are handled on the server, and prompt text is the same for everyone.
  - Per-player feedback goes through `ToolUtil.notify` or a per-player event.
  - Cosmetic work runs on the client.
  - `os.clock` debounces are nil-safe.
  - One-shot prompts are guarded.
- **Tests.** Code that specs load must run under LuaJIT with `tests/mock/RobloxMock.lua`: no Luau-only syntax, `math.clamp`, `table.find` or `string.split`. Extend the mock where it is missing an API, and leave the module unchanged.
- **Saving.** Progress is saved as story flags in the existing `story` set (`GameSystems.addStoryFlag` / `hasStoryFlag`). There's no save-shape change and no DataStore key bump. Flag ids stay short, well under 64 characters.
- **Text and pictures.** Story text and pictures are data in `StoryContent`. Positions and tuning go in `Config`. The client reads text from `StoryContent`, and the server sends ids only, as letters do.
- **Theme switch.** The mystery exists only while `Config.SEASONAL_THEME == "christmas"`.
- **Public name.** The place is published publicly, and `CHILD_NAME` is already public (the card and the castle banner), so a public "Agata" written in the world is acceptable. Public behaviour that picks out *the player* who is Agata is not.

## Approaches considered

| Option | Verdict |
|---|---|
| **1. A new `ChristmasMystery` server module (picked).** It reuses story flags for saving, the private dialogue panel (`ShowDialogue`) for speech, and the letters book for re-reading (a new "🎄 Mystery" tab). | Picked. It keeps seasonal content apart from the year-round quest chain, allows clues in any order and a date gate, and reuses what Phase 1 built. Cost: one new module, two new events and a UI tab. |
| 2. A second chain inside `QuestSystem`. | Rejected. `QuestSystem`'s current step is linear (the first unfinished step), which doesn't fit clues found in any order or a date-gated finale. It would also tangle seasonal content into the main chain. |
| 3. Clues as extra Pip letters. | Rejected. Letters are written in Pip's voice, which would give the reveal away. It would also change the "✉ n/8" count and the letter hint chain. |

## The story (beats; final wording goes in `StoryContent`) (my call)

**Hook.** Every night, new presents appear under the big Christmas tree. Nobody has ever seen who brings them. The existing presents' toast already blames "the elves", which works as a red herring.

**Suspects.** The Mystery tab shows a board: 🧝 Santa's Elf, 🎅 Santa, 👻 the Snow Ghost, 🏰 the Castle Keeper, and **❓ ???**. Clues rule suspects out one by one, and evidence about ??? builds up. The board never names Pip. A child who has read Pip's letters can guess, and the finale confirms it.

**The six messengers and their parts.** The animals all wear a red scarf with a glowing envelope. Hints form a tour, but any order works.

| # | Messenger | Where | What they saw (evidence / rules out) | Points to |
|---|---|---|---|---|
| 1 | Biscuit the dog | Safe Base (near `BASE_POSITION`) | At night the tree smells of rain and peppermint, then new presents appear | the snowman by the hotel door |
| 2 | Snowball, a living snowman | Hotel entrance path (south door) | Little three-toed footprints in the snow. **Rules out Santa's Elf** (elves wear boots) | the cat in the lobby |
| 3 | Whiskers the cat | Hotel lobby, by the small tree | At midnight a tiny cloud with wings floated down to the tree and giggled. **Rules out Santa** (far too small for a sleigh) | the bunny by the river |
| 4 | Clover the snow bunny | River bank, away from letter 7's bridge | Found a tiny scale that glows like a star and feels soft as a cloud. **Rules out the Snow Ghost** (ghosts don't have scales) | the owl at the Sky Elevator |
| 5 | Hoot the owl | Sky Elevator ground station | Every night a sparkle trail goes up the elevator shaft to the Sky Castle | the reindeer in the castle |
| 6 | Juniper the reindeer | Sky Castle courtyard | The Keeper snores all night. **Rules out the Castle Keeper**. The little flier left the castle with a sack of presents tied with a cloud ribbon | the mystery present under the big tree, on Christmas Eve |

After six clues, ??? reads: smells of rain and peppermint, three toes, small, has wings, glowing scales, lives in the Sky Castle.

**Finale (Christmas Eve, at the big tree).** The player opens the Mystery Present, and Pip flies down and lands by the tree, on that player's screen only.
- Pip: "It was me! I leave presents for everyone, because Christmas is better when nobody is left out."
- If the player has found any of Pip's letters, he adds a line about the letters.
- **Agata** hears personal lines: she solved his mystery, she was the reason he started, and "Merry Christmas, Agata!" Then she gets the special present (see Rewards).
- **Everyone else**: "Thank you for helping solve my secret — can you keep it?" Then a thank-you gift.

## Scenarios: what a messenger says

Speech appears in the existing dialogue panel, on the speaking player's screen only, with the messenger's name and an animal icon in place of 🏰. The first matching rule wins.

| Who / when | Lines |
|---|---|
| **Data not loaded yet** | Toast only: "One moment…". Nothing recorded. |
| **Agata, new clue** | "Hi Agata! Is it you?" → a personal line ("I knew it! A little friend told me you'd come…") → the clue → the pointer to the next animal |
| **Agata's friend, new clue** | "You're Agata's friend, aren't you? Then you can hear it too…" → clue → pointer |
| **Anyone else, new clue** | "Do you know Agata? I have a message for her!" → "Well… I'll tell you too. Can you keep a secret?" → clue → pointer |
| **This clue already heard** | "Hello again!" (or "Hi again, Agata!") → where the *next missing* clue is (the messenger names it) → a Keeper tip for the player's current quest step, if there is one |
| **The clue that completes the set, before Christmas Eve** | The clue → "You found every clue! Come back to the big tree on Christmas Eve, something special is waiting. N sleeps to go!" |
| **The clue that completes the set, on or after Christmas Eve** | The clue → "Hurry to the big tree, someone's waiting for you!" |
| **After the player's finale** | "Merry Christmas! Pip says thank you!", plus the Keeper tip |
| **At night** (`Lighting.ClockTime` ≥ 20 or < 6) (my call, optional per messenger) | A flavour line first, for example the dog yawns and the owl is wide awake |

**No spoilers.** No line before the finale names Pip (`PIP_NAME`) or calls the gift-giver a dragon, including Agata's personal lines. A spec enforces this. **(my call)**

**Pointers.** The "next missing clue" pointer walks the story order from this messenger onwards and wraps around, so it always names a clue the player doesn't have yet. **(my call)**

**Keeper tips.** Each `QUESTS` step gains a one-line `tip`. The messenger reads it through `QuestSystem.currentStep(player)`; nothing new is saved. **(my call)**

## Who counts as Agata (my call)

- A player counts as the child when either is true:
  - their `Name` or `DisplayName` contains `CHILD_NAME`, case-insensitive, as a plain substring ("AgataPlay45", "agata_xo");
  - their `UserId` is in `Config.MYSTERY_CHILD_USER_IDS`, a safety net that is empty by default.
- The user confirmed that her username contains "Agata", so the name match is what recognises her. The list stays empty.
- A player counts as **Agata's friend** when, via `Player:IsFriendsWith` in `pcall`, they are a Roblox friend of a child player in the server or of a listed UserId. The result is cached per pair for the session. A failed call counts as "not a friend".
- Anyone can set a DisplayName containing "Agata" and get her lines and present. That's accepted: nothing valuable is at stake.
- A name match never changes anything other players see.

## Clues, saving and rewards

- **Saving.** Finding a clue saves the story flag `clue:<messenger id>` (for example `clue:dog`). The finale saves `mystery:finale`, and the keepsake saves `keepsake:star`. All of these are short ids in the `kind:id` shape of `StoryContent.FLAGS`. **(my call)** "clue", "mystery" and "keepsake" must never be quest step ids, which the spec enforces.
- **Pay once.** The flag is added *before* the reward is paid, so nothing pays twice. A double trigger by the same player in one frame is safe: check and set happen synchronously. Re-talking is limited by a nil-safe per-player `os.clock` debounce.
- **Clue reward.** Small, like a letter: `Config.MYSTERY_CLUE_REWARD`, default `{ money = 20, score = 25 }`. **(my call)**
- **Finale reward, everyone.**
  - `Config.MYSTERY_FINALE_REWARD` (money and score).
  - A Gingerbread gift-food (`ToolUtil.makeFoodTool`, respecting `hasRoomForFood`; otherwise money instead).
  - Pip's thank-you note, readable in the Mystery tab.
  - The **Star Sparkle** keepsake: a soft sparkle on the character. **(my call)**
- **Finale reward, Agata (the special present).**
  - The same public `Config.MYSTERY_FINALE_REWARD` as everyone: leaderstats are public, so a larger payout would single her out. (Changed after review: the design first had a larger `MYSTERY_CHILD_REWARD`.)
  - **Pip's Christmas letter**, a personal letter saved in the Mystery tab.
  - The same Star Sparkle keepsake, which her own screen draws as **Pip's Star**, a gold star over her shoulder.
  - Local fireworks and snow during the scene. **(my call)**
- **Keepsakes.** **(my call)**
  - Every finisher gets the same Star Sparkle. The server adds it to the character on every spawn while `keepsake:star` is set, so other players see an ordinary sparkle on any finisher, Agata included.
  - Pip's gold star is drawn by Agata's own client only (from `isChild` in `MysteryUpdate`), so nothing visible to others singles her out.
- **Re-opening.** Re-opening the Mystery Present after your finale replays the scene with no reward.

## The Mystery tab (in the letters book)

- The book (L, or the on-screen letters button) gains two tabs: "✉ Letters" and "🎄 Mystery". The Mystery tab shows:
  - The title and the countdown: "N sleeps until Christmas Eve", or "It's Christmas Eve!"
  - The suspects board, with ruled-out suspects crossed out and the ??? evidence list.
  - Clues 1 to 6 in story order. A found clue shows its text. A missing clue shows "???" and where to look, for example "Someone with big eyes watches over the Sky Elevator." Nobody can get stuck.
  - After the finale: Pip's Christmas letter (Agata) or Pip's thank-you note (others).
- Before the first clue, the tab says: "Who leaves the presents? Talk to the animals wearing red scarves!"
- The first clue toasts: "🎄 New: The Christmas Mystery! Press L to read your clues."
- **Local marks.** Each messenger's envelope glows until this player has heard that clue. After that, the glow is turned off locally, the same way `LetterUI` dims letters already read.

## Christmas Eve gate and the countdown

- **Unlock moment.** Agata is in Central European time (the user's answer). The finale opens at the start of Christmas Eve, her time: 24 December 2026 00:00 CET, which is 23 December 23:00 UTC. **(my call: midnight rather than evening, so she has all of Christmas Eve to play it)**
  - `Config.MYSTERY_FINALE_AT = 1798066800` is that moment as a UTC Unix time. Moving it to the evening is a change to this one value.
  - `Config.MYSTERY_UTC_OFFSET_HOURS = 1` is the zone used to count sleeps.
- **Counting sleeps.** "N sleeps" counts Central European midnights between now and the unlock day: `floor((unlockAt + offset) / 86400) - floor((now + offset) / 86400)`, with the offset in seconds. On 6 December that is 18.
- **Server.** The server compares `os.time()`, which is UTC on Roblox servers. After that moment the finale is open immediately, including after Christmas.
- **Client countdown.** The client shows the countdown from `workspace:GetServerTimeNow()` and the `unlockAt` value it is sent, so a wrong device clock doesn't matter.
- **Countdown sign.** A sign by the big tree reads: "🎄 Who leaves the presents? Ask the animals! N sleeps until Christmas Eve". From the unlock moment it reads "🎄 It's Christmas Eve! Has anyone solved the mystery?" Its text is the same for everyone; the server refreshes it about once a minute.
- **Mystery Present.** A glowing present under the big tree, placed clear of the five gift presents, the card and the snowman. Its tag reads "To whoever solves the mystery". Its prompt, "Open", is handled on the server:
  - fewer than 6 clues → toast "The tag says: solve the mystery first! (n/6 clues)";
  - all clues but before the unlock moment → toast "The tag says: Do not open until Christmas Eve! N sleeps to go.";
  - unlocked and no finale yet → save the flag, pay, then send `PlayFinale` to that player;
  - finale already done → replay the scene only.

## Theme off and after the season

- **Theme off.** With `SEASONAL_THEME` off, nothing is built: no messengers, present or sign. Players who found clues still get the read-only Mystery tab with their found parts and Pip's letter or note. Players with no clues see no tab.
- **Keepsakes.** Keepsake sparkles keep working after the season, because they are earned items. **(my call)**

## Technical shape

- **Server module.** New `src/server/modules/ChristmasMystery.lua`.
  - `init(Config, GameSystems, RemoteEvents, StoryContent, QuestSystem)`.
  - `build()` builds the six messengers, the Mystery Present and the sign, and returns refs. It does nothing when the theme is off.
  - Main calls `build()` in phase 2, right after `ChristmasDecor.build()`, because it places things around the tree.
  - It hooks `GameSystems.onDataReady` to send each player's state, also covering players who finished loading earlier, as `QuestSystem` does. It adds keepsake effects on `CharacterAdded`.
- **Messenger models.**
  - Anchored block models built with `BuildUtil`: a red scarf, a neon envelope, a `Talk` ProximityPrompt whose `ObjectText` is the messenger's name, and a tag (`MysteryMessenger` with a `MessengerId` attribute) for the client.
  - No Humanoid, no `IsCreature` and no `Guard_` name, so no weapon or AI targets them.
  - They live in their own `ChristmasMystery` model, never inside a `Castle` model.
  - They stand still at fixed spots so she can find them. Any idle motion, such as a bob or turning toward a nearby player, is client-side.
- **Data.** `StoryContent.MYSTERY` holds the title, suspects, the six clues and the finale.
  - Each clue has: `id`, messenger name, icon, all the scenario lines, the clue text, the evidence line, `rulesOut`, the "where to look" hint and the pointer line.
  - The finale has Pip's lines for each variant, Pip's Christmas letter and the thank-you note.
  - Lines use `CHILD_NAME` and `PIP_NAME` concatenation, as the card does.
- **Config.**
  - `MYSTERY_FINALE_AT`, `MYSTERY_UTC_OFFSET_HOURS`, `MYSTERY_CHILD_USER_IDS`, `MYSTERY_CLUE_REWARD`, `MYSTERY_FINALE_REWARD`.
  - `MYSTERY_SPOTS`: messenger positions computed from existing anchors (`BASE_POSITION`, `HOTEL_CENTER`/`HOTEL_SIZE`, the river, `SKY_ELEVATOR_POS`, `SKY_CASTLE_CENTER`, `XMAS_TREE_POS`).
  - Spots must be checked clear of props and of walkways that players use.
- **Events** in `RemoteEvents.lua`, each with its direction and sender → handler comment:
  - `MysteryUpdate`, server → client, `ChristmasMystery` → the book UI: `{ found = {ids}, finaleDone, unlockAt, isChild }`.
  - `PlayFinale`, server → client, `ChristmasMystery` → the finale client: `{ variant = "child" | "friend" | "other" }`.
  - Speech reuses `ShowDialogue`, extended with an optional `icon` field (default 🏰).
- **Client.**
  - The book UI gains the Mystery tab, either inside `LetterUI` or as a new script that mounts into the same book.
  - A new client script plays the finale:
    - builds Pip locally from `StoryContent.PIXEL_ART.pip` with `BuildUtil.buildPixelArt`;
    - flies Pip down to the tree;
    - plays fireworks and snow;
    - shows the lines;
    - removes Pip after the scene.
  - It also turns off envelope glows for clues this player has heard.
- **Part budget.** About 250 server parts. The finale's local Pip is client-only and temporary.

## Release scope (my call)

Ship a **core** release first, so Agata has several days to hunt clues before Christmas Eve:
- the six messengers and their scenario lines
- clue saving and rewards
- the Mystery tab
- the Mystery Present with its gate, and the countdown sign
- the finale scene with Pip
- the keepsake

**Extras** follow only if time allows: night flavour lines, idle motion, fireworks, and moving the `AmbientCreatures` shapes into a shared helper.

Releasing means pushing the stacked branches (Christmas, quests, Sky Castle, this mystery), with `main` merged in for the security fix, and merging them to `main`. That happens only after the user says so.

## Left to the builder

- Final wording of every line within the beats above. Keep it short, warm and readable for 8 to 11-year-olds, at most about 3 lines per dialogue page.
- Exact messenger spots and model shapes. The dog and cat may borrow `AmbientCreatures` shapes by moving its builders into a stateless helper, never by requiring one system from another.
- The exact reward numbers, tuned against the letter reward and the food prices.
- Whether the Mystery tab lives in `LetterUI` or in its own script.
- How the finale scene is staged: camera, timing, fireworks.
- The sparkle effect's look.
- Whether night flavour lines ship.

## Tests (specs to write)

- **Name matching:** `Name` or `DisplayName` match, case-insensitive; "Agatha" doesn't match; a listed UserId matches; the empty list is safe.
- **Clues:** each clue is saved as `clue:<id>` and paid once, including on a same-frame double trigger; re-talk pays nothing; nothing is recorded before data is ready.
- **Choosing lines:** child, friend, other, repeat, completes-set-early, completes-set-on-Eve and post-finale each pick the right lines. A failed or erroring friend check counts as not a friend.
- **Pointer:** it always names a missing clue and wraps around.
- **Sleeps:** the count is right just before and just after a Central European midnight, and is 0 from the unlock moment on.
- **Finale gate:** before Christmas Eve with all clues, after it with 5 of 6, and after it with all 6. It pays once per player; a replay pays nothing; the child gets the child variant and the keepsake flag.
- **Theme off:** nothing is built, and players with clues still get `MysteryUpdate`.
- **Saved flags:** in `kind:id` shape and short; no quest step id equals `clue`, `mystery` or `keepsake`.
- **StoryContent:** every clue has its lines, hint and pointer; every `rulesOut` names a suspect; no Agata-only line is used outside the child variant; no line before the finale contains `PIP_NAME` or "dragon".
- **Privacy:** no `ProximityPrompt` text and no `Notify` sent to *another* player contains `CHILD_NAME` as a result of a child's action.
- **Models:** messengers have no Humanoid and no `IsCreature`, and nothing sits under a `Castle` model.
