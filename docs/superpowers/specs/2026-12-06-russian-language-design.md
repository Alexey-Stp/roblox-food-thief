# Russian language support

## Context

The user asked: "all messages should be in Russian if it is selected in settings". Before this change the game had no localization at all: about 47 server toasts built as finished English strings, about 25 ProximityPrompt sites and 30 in-world labels written in English on the server (shared by every player), about 55 English strings in the client UI, and a story (`StoryContent`) of about 2,500 English words. There was no Settings screen and no client → server "save my choice" remote.

**Decided with the user:**
- **Which language:** the player's Roblox language decides at first (`Player.LocaleId` starting with `ru` → Russian). An in-game **⚙ Settings button** with English / Русский overrides it, and the choice is saved with the player.
- **Audience:** Russian players in general, so UI wording matters as much as the story.

**My calls (approved with the plan):**
- I wrote all the Russian text (story and UI) for review in the PR.
- "Agata" is "Агата", declined by grammatical case.
- Shared world text (prompts, signs, hotbar tool names, NPC name tags) is translated per player too, not only toasts and HUD.

## Approaches

1. **Roblox LocalizationTables + automatic translation.** Rejected: AutoLocalize follows the Roblox account language only, so it can't honour an in-game toggle; the Translator API can't run under busted, so none of it could be tested; machine translation of a children's story reads badly.
2. **Translate everything on the server and send finished text.** Works for toasts and dialogue, but prompts, signs and tool names are single instances shared by every player, so the server can't show them in two languages at once.
3. **Chosen: our own Lua string tables in `Shared` plus one `Locale` helper.** Per-player messages are translated on the server (it knows each player's language from an attribute). Shared world text is *stamped* with keys on the server and rendered by each client in its own language.

## Design

### Text sources ([src/shared/](../../../src/shared/))

- **[Strings.lua](../../../src/shared/Strings.lua):** one entry per key, both languages side by side (`["notify.sold"] = { en = "Sold {n} food for ${money}", ru = "Продано еды: {n} — ${money}" }`). Every `en` value is byte-for-byte the English the game showed before, so existing specs kept passing. Namespaces: `notify`, `prompt`, `label`, `hud`, `quest`, `letters`, `mystery`, `clock`, `fridge`, `carpet`, `settings`, `tool`, `ui`, `lift`, `food.<FoodId>`, `creature.<kind>`, `npc.<name>`.
- **[StoryContentRu.lua](../../../src/shared/StoryContentRu.lua):** a Russian overlay with only the text fields of `StoryContent`. Record lists are keyed by `id`; maps and line arrays mirror the English shape. Ids, triggers, flags, icons and pixel art live only in `StoryContent`.
- **`StoryContent.CHILD_FORMS`** (`nom, gen, dat, acc, ins, pre, caps`) gives the child's name per case; the overlay has "Агата / Агаты / Агате / Агату / Агатой / Агате / АГАТА". `CHILD_NAME` stays Latin "Agata", because it is also the account matcher in `MysteryRules.isChild`.
- The mystery templates use named placeholders (`{sleeps}`, `{found}`, `{total}`) instead of `%s` / `%d`, so one formatter serves every template.

### [Locale.lua](../../../src/shared/Locale.lua)

Stateless; free of Roblox services apart from CollectionService, so it runs under busted.
- **`Locale.of(player)`:** the `Language` attribute when supported, else `Locale.guess(player.LocaleId)`, else `"en"`. The client uses it too, so the first frame is right before the attribute replicates.
- **`Locale.t(lang, key, params)` / `Locale.format(template, lang, params)`.** A `story.` key is a path into the localized story (a segment is a field, a list index or a record id; a list of lines reads as one text with blank lines between). Placeholders: `{name}`; a param value `"@key"` resolves that key in the same language with the same params; `{n|one|other}` plurals (Russian one / few / many: 1 ночь · 2 ночи · 5 ночей · 11 ночей · 21 ночь); `{@key}` inline references, which pick a case (`"Письмо №{n} для {@story.CHILD_FORMS.gen}"`). Missing Russian falls back to English; an unknown key returns itself; `food.` / `npc.` / `creature.` keys fall back to the id.
- **`Locale.story(lang, base)`:** a merged copy of the story (cached per base and language, weak keys); English returns the base itself.
- **Stamps:** `stamp` / `stampPrompt` / `stampKeys` write the English text into the property, the key attributes, one `Arg_<name>` per param (stale ones cleared) and the `Localized` tag. `unstamp` removes them; `show(label, spec)` stamps a `{ key, args }` spec or shows plain text unstamped. `render(instance, lang)` rewrites stamped properties, writing only when the text differs.

  | Attribute | Class | Property |
  |---|---|---|
  | `TextKey` | TextLabel / TextButton | `Text` |
  | `TextKey` | Tool | `Name` |
  | `TextKey` | Humanoid | `DisplayName` |
  | `TipKey` | Tool | `ToolTip` |
  | `ActionKey` | ProximityPrompt | `ActionText` |
  | `ObjectKey` | ProximityPrompt | `ObjectText` |

- **`Locale.font(lang, font)`** swaps fonts with no Cyrillic letters (FredokaOne → GothamBlack, Kalam → Gotham) in Russian.

### Language state and the Settings button

- **GameSystems** (following the `activePet` pattern): `loadPlayer` publishes the `Language` attribute from the LocaleId guess at once. A saved `language` is applied on load unless the player chose during the load window. `buildSaveData` writes `language` only after an explicit choice, so a player who never chose keeps following their Roblox setting. `setLanguage` / `getLanguage`; `GameSystems.init(config, remoteEvents)` connects `SetLanguage`, which accepts only supported strings and is debounced with `ToolUtil.onCooldown`. The DataStore key stays `PlayerData_v3` (an added field).
- **[SettingsUI.client.lua](../../../src/client/SettingsUI.client.lua):** a 32×32 "⚙" at `(0,186,0,8)` beside the clock opens a parchment panel. The language buttons always show their own names and the "Язык / Language" line is bilingual, so a player can find the way back from either language. Clicking fires `SetLanguage`; the panel marks what the attribute says.

### Text for one player (server)

- `ToolUtil.notify(remoteEvents, player, key, params)` translates with `Locale.t(Locale.of(player), key, params)`. All toast sites send keys, including the local `notify` / `hint` wrappers in QuestSystem, ChristmasMystery and SkyCastle.
- QuestSystem and ChristmasMystery build dialogue from `Locale.story(Locale.of(player), StoryContent)`. ChristmasMystery's Keeper tip is the current step's tip looked up by step id in the localized story. The ShowDialogue payload is unchanged, so the reading grace is too.
- `QuestUpdate` adds `completedId`; QuestUI shows step titles and text by id, so a language switch re-renders at once.
- `FridgeStoredFeedback` sends the item count already in the player's language.

### Shared world text (stamped on the server, rendered per client)

- **[Localizer.client.lua](../../../src/client/Localizer.client.lua)** watches every `Localized` instance (CollectionService also reports tags added locally) and renders it on arrival, on `AttributeChanged`, on a change to a stamped property (the server re-stamped it) and on the local player's `Language` change. It sets `AutoLocalize = false` and swaps fonts, remembering each label's original font across unstamp / restamp.
- Server sites: `BuildUtil.makePrompt` takes `actionKey` / `objectKey` / `args`; `BuildUtil.addLabel` takes `{ key, args }`; direct prompt and label sites in BaseBuilder, RestaurantBuilder, RefrigeratorSystem, ChestSystem, FlyingCarpet, FoodSystem, ChristmasDecor, MysteryModels and SkyCastle stamp. Runtime toggles (lights, doors, hotel lift direction, the multiplier sign, the leaderboard rows via `Arg_rows`, the mystery sign) re-stamp keys.
- **LiftUtil** takes Strings keys for `title` and stop labels and stamps `lift.go_to` / `lift.call` with `@` refs to them. Text that is no key shows as it is, so LiftUtil_spec's plain labels still read "Go to Library".
- **Tools:** `makeFoodTool` stamps `food.<id>`; bat, carpet, pistol and rifle get `TextKey` + `TipKey`. The server still sees English names; WeaponClient sends the `WeaponId` attribute, never the (translated) tool name.
- **NPC tags:** EnemyAI, HunterAI and AmbientCreatures stamp the Humanoid with `npc.<name without trailing digits>` when that key exists.
- **Local relabels change keys, never text:** LetterUI marks read letters with `prompt.read_again` / `prompt.letter_read`; FridgeClient stamps the per-player fridge prompts and billboard. The fridge upgrade action uses `{next}` because a prompt's action and object text share one arg table.

### Client UI

QuestUI, LetterUI and MysteryPage stamp their labels with keys and story paths (`Locale.show`), so text already open follows a language switch; MysteryPage redraws its RichText suspects board on change. Hud, DayNightUI (24-hour clock in Russian), FridgeClient's popup and FlyingCarpetClient's banners format text with `Locale.t` each time they draw.

### Russian writing rules

- Insert nouns with "label: value" phrasing ("В подарке: {food}") to avoid case and gender agreement.
- Use the plural syntax for every count.
- No gendered verbs about the player ("Найдено письмо…", not "Ты нашёл").
- Lua string functions count bytes (a Cyrillic letter is 2) and `string.upper` leaves Cyrillic unchanged.

### Guard rails

- **Locale_spec:** formatting, plurals, fallbacks, `of` precedence, story merge, stamps, render, unstamp / show, fonts.
- **StoryContent_spec:** every English text field has an overlay entry and no unknown keys; placeholders match; the Pip secret and child's-name rules hold in Russian.
- **Localization_spec:** every literal key in `src/` resolves; every Strings entry has both languages, the same `{params}`, 2 / 3 plural forms, references that resolve, and formats with no placeholder left.
- **Config_spec:** every food, creature kind and hotel creature name has a Strings entry.
- **GameSystems_spec, QuestSystem_spec, ChristmasMystery_spec, MysteryRules_spec:** the language state, and Russian toasts / dialogue / stamps.

## Out of scope

- Leaderstats column names ("Money", "Score", "Food Stolen"): public, shared, and used as ids in code.
- Decorative text inside imported `src/world/*.rbxmx` models.
- Languages beyond en / ru (the design allows more).
- A dialogue already on screen stays in the old language until it closes (stamped letters and windows do switch).

## Verification

- **Automated:** `busted`, `selene src/`, `./stylua.exe --check src/`, `./rojo.exe build default.project.json -o game.rbxl`.
- **Studio play-test** (`./rojo.exe serve`, Test with 2 players):
  1. ⚙ → Русский: HUD, quest tracker, clock, letters and mystery tabs switch at once.
  2. Toasts in Russian: sell food, buy a boost, try a sealed letter, try the present before Christmas Eve.
  3. Prompts, signs, the Keeper billboard, the Christmas card, hotbar food names and NPC tags are Russian for player 1 and English for player 2 at the same time.
  4. Doors, lights and lift prompts stay Russian after toggling.
  5. Pistol and rifle still fire with Russian tool names.
  6. Rejoin: Russian is remembered.
  7. Studio test locale ru-RU with no saved choice starts in Russian (note it if `Player.LocaleId` isn't readable on the server; the button still works).
  8. Titles and letters render Cyrillic cleanly; adjust the `Locale.font` map if not.
- **Manual:** in Creator Hub → Localization, keep Automatic Translation off for this experience.
