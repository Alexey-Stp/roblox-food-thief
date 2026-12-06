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

- **[StringsEn.lua](../../../src/shared/StringsEn.lua) and [StringsRu.lua](../../../src/shared/StringsRu.lua)** (together "Strings"): one file per language, `[key] = "text"`, with the same keys in the same order so they read side by side (`["notify.sold"] = "Sold {n} food for ${money}"` / `"Продано еды: {n} — ${money}"`). A key missing from StringsRu shows the English. Every English value is byte-for-byte the English the game showed before, so existing specs kept passing. Namespaces: `notify`, `prompt`, `label`, `hud`, `quest`, `letters`, `mystery`, `clock`, `fridge`, `carpet`, `settings`, `tool`, `ui`, `lift`, `food.<FoodId>`, `creature.<kind>`, `npc.<name>`.
- **[StoryContentRu.lua](../../../src/shared/StoryContentRu.lua):** a Russian overlay with only the text fields of `StoryContent`. Record lists are keyed by `id`; maps and line arrays mirror the English shape. Ids, triggers, flags, icons and pixel art live only in `StoryContent`.
- **`StoryContent.CHILD_FORMS`** (`nom, gen, dat, acc, ins, pre, caps`) gives the child's name per case. The overlay looks its forms up by `CHILD_NAME` ("Agata" → "Агата / Агаты / Агате / Агату / Агатой / Агате / АГАТА"); a name with no row shows in Latin, and a spec fails until the row is added. `CHILD_NAME` stays Latin "Agata", because it is also the account matcher in `MysteryRules.isChild`.
- The mystery templates use named params (`{found}`, `{total}`) instead of `%s` / `%d`, and inline the count of sleeps as `{@mystery.sleeps}`, so callers pass only `n` and one formatter serves every template.

### [Locale.lua](../../../src/shared/Locale.lua): the text rules

Stateless and pure: no Roblox service, instance or enum (a spec checks), so it runs under busted.
- **`Locale.of(player)`:** the `Language` attribute when supported, else `Locale.guess(player.LocaleId)`, else `"en"`. The client uses it too, so the first frame is right before the attribute replicates. `Locale.onChange(player, fn)` runs `fn` on a change.
- **`Locale.t(lang, key, params)` / `Locale.format(template, lang, params)`.** A `story.` key is a path into the localized story (a segment is a field, a list index or a record id; a list of lines reads as one text with blank lines between). Placeholders: `{name}`; a param made with `Locale.ref(key)` resolves that key in the same language with the same params; `{n|one|other}` plurals (Russian one / few / many: 1 ночь · 2 ночи · 5 ночей · 11 ночей · 21 ночь); `{@key}` inline references, which pick a case (`"Письмо №{n} для {@story.CHILD_FORMS.gen}"`) or a fixed phrase (`{@mystery.sleeps}`). Missing Russian falls back to English; an unknown key returns itself.
- **`Locale.story(lang, base)`:** a merged copy of the story (cached per base and language, weak keys); English returns the base itself. **`Locale.record(lang, base, listName, record)`:** one record (a step, a letter) in a language, found by id, or the record itself.
- **`Locale.npcKey(name)`:** `npc.<name without its trailing number>`.

### [LocaleStamp.lua](../../../src/shared/LocaleStamp.lua): text on instances

- **Stamps:** `stamp` / `stampPrompt` / `stampKeys` write the English text into the property, the key attributes, one `Arg_<name>` per param (stale ones cleared) and the `Localized` tag. `unstamp` removes them; `show(label, spec)` stamps a `{ key, params }` spec or shows plain text unstamped; `paramsOf` reads the stored params. `render(instance, lang)` rewrites stamped properties, writing only when the text differs.

  | Attribute | Class | Property |
  |---|---|---|
  | `TextKey` | TextLabel / TextButton | `Text` |
  | `TextKey` | Tool | `Name` |
  | `TipKey` | Tool | `ToolTip` |
  | `ActionKey` | ProximityPrompt | `ActionText` |
  | `ObjectKey` | ProximityPrompt | `ObjectText` |
  | `NameKey` | Humanoid | `DisplayName` (empty in English) |

- **`stampName(humanoid, name)`** sets `NameKey = Locale.npcKey(name)` when that key exists. English leaves `DisplayName` empty, so the tag is the model's own name exactly as before ("Guard_Officer Rex", "AmbientDog"); other languages show the translation.
- **`LocaleStamp.font(lang, font)`** swaps fonts with no Cyrillic letters (FredokaOne → GothamBlack, Kalam → Gotham) in Russian.

### Language state and the Settings button

- **GameSystems** (following the `activePet` pattern): `loadPlayer` publishes the `Language` attribute from the LocaleId guess at once. A saved `language` is applied on load unless the player chose during the load window. `buildSaveData` writes `language` only after an explicit choice, so a player who never chose keeps following their Roblox setting. `GameSystems.setLanguage` applies and saves a choice.
- **[LanguageSystem](../../../src/server/modules/LanguageSystem.lua)** connects `SetLanguage`: it accepts only supported strings, debounces with `ToolUtil.onCooldown`, clears the stamp when the player leaves, and calls `GameSystems.setLanguage`. The DataStore key stays `PlayerData_v3` (an added field).
- **[SettingsUI.client.lua](../../../src/client/SettingsUI.client.lua):** a 32×32 "⚙" at `(0,186,0,8)` beside the clock opens a parchment panel. The language buttons always show their own names and the "Язык / Language" line is bilingual, so a player can find the way back from either language. Clicking fires `SetLanguage`; the panel marks what the attribute says.

### Text for one player (server)

- `ToolUtil.notify(remoteEvents, player, key, params)` translates with `Locale.t(Locale.of(player), key, params)`. All toast sites send keys, including the local `notify` / `hint` wrappers in QuestSystem, ChristmasMystery and SkyCastle.
- QuestSystem and ChristmasMystery build dialogue from `Locale.story(Locale.of(player), StoryContent)`. ChristmasMystery's Keeper tip is the current step's tip looked up by step id in the localized story. The ShowDialogue payload is unchanged, so the reading grace is too.
- `QuestUpdate` adds `completedId`; QuestUI shows step titles and text by id, so a language switch re-renders at once.
- `FridgeStoredFeedback` sends the item count already in the player's language.

### Shared world text (stamped on the server, rendered per client)

- **[Localizer.client.lua](../../../src/client/Localizer.client.lua)** watches every `Localized` instance (CollectionService also reports tags added locally) and renders it on arrival, on `AttributeChanged`, on a change to a stamped property (the server re-stamped it) and on the local player's `Language` change. It sets `AutoLocalize = false` and swaps fonts, remembering each label's original font across unstamp / restamp.
- Server sites: `BuildUtil.makePrompt` takes `actionKey` / `objectKey` / `params`; `BuildUtil.addLabel` takes a `{ key, params }` spec; direct prompt and label sites in BaseBuilder, RestaurantBuilder, RefrigeratorSystem, ChestSystem, FlyingCarpet, FoodSystem, ChristmasDecor, MysteryModels and SkyCastle stamp. Runtime toggles (lights, doors, hotel lift direction, the multiplier sign, the leaderboard rows via `Arg_rows`, the mystery sign) re-stamp keys.
- **LiftUtil** takes Strings keys for `title` and stop labels and stamps `lift.go_to` / `lift.call` with `Locale.ref`s to them. Text that is no key shows as it is, so LiftUtil_spec's plain labels still read "Go to Library".
- **Tools:** `makeFoodTool` stamps `food.<id>`; bat, carpet, pistol and rifle get `TextKey` + `TipKey`. The server sees the English names but never identifies a tool by name: WeaponClient sends the `WeaponId` attribute and ChestSystem checks the equipped gun's `WeaponId`.
- **NPC tags:** EnemyAI, HunterAI and AmbientCreatures call `LocaleStamp.stampName`.
- **Local relabels change keys, never text:** LetterUI marks read letters with `prompt.read_again` / `prompt.letter_read`; FridgeClient stamps the per-player fridge prompts and billboard. The fridge upgrade action uses `{next}` because a prompt's action and object text share one arg table.

### Client UI

QuestUI, LetterUI and MysteryPage stamp their labels with keys and story paths (`LocaleStamp.show`), so text already open follows a language switch; MysteryPage redraws its RichText suspects board on change. Hud, DayNightUI (24-hour clock in Russian), FridgeClient's popup and FlyingCarpetClient's banners format text with `Locale.t` each time they draw; Hud and DayNightUI also redraw at once on a language change.

### Russian writing rules

- Insert nouns with "label: value" phrasing ("В подарке: {food}") to avoid case and gender agreement.
- Use the plural syntax for every count.
- No gendered verbs or adjectives about the player ("Найдено письмо…", not "Ты нашёл"). Pip's letters are read by every player, so they follow this too. Only the mystery finale lines that the child alone sees may address her as a girl.
- Lua string functions count bytes (a Cyrillic letter is 2) and `string.upper` leaves Cyrillic unchanged.

### Guard rails

- **Locale_spec:** formatting, plurals, fallbacks, `of` precedence, story merge, `record`, `ref`, `npcKey`, and that Locale stays pure. **LocaleStamp_spec:** stamps, name tags, render, unstamp / show, fonts.
- **StoryContent_spec:** every English text field has an overlay entry and no unknown keys; placeholders match; the Pip secret and child's-name rules hold in Russian; the current `CHILD_NAME` has Russian forms; letters, quests and dialogue never give the reader a gender.
- **Localization_spec:** every literal key in `src/` resolves; no `@` reference is built by hand; both Strings files have the same keys in the same order, the same `{params}`, 2 / 3 plural forms, references that resolve, and formats with no placeholder left.
- **Config_spec, HunterAI_spec, SkyCastle_spec, WorldPopulation_spec, AmbientCreatures_spec:** every food, creature kind and NPC name has a Strings entry; NPC tags keep their English names.
- **GameSystems_spec, LanguageSystem_spec, QuestSystem_spec, ChristmasMystery_spec, ChestSystem_spec:** the language state and the remote, Russian toasts / dialogue / stamps, guns identified by `WeaponId`.

## Out of scope

- Leaderstats column names ("Money", "Score", "Food Stolen"): public, shared, and used as ids in code.
- Decorative text inside imported `src/world/*.rbxmx` models.
- Languages beyond en / ru (the design allows more).
- A dialogue already on screen stays in the old language until it closes (stamped letters and windows do switch).

## Verification

- **Automated:** `busted`, `selene src/`, `./stylua.exe --check src/`, `./rojo.exe build default.project.json -o game.rbxl`.
- **Studio play-test** (`./rojo.exe serve`, Test with 2 players). **Not run yet:** busted can't load client scripts or Roblox rendering, so all of these checks, including 7 (the ru-RU locale guess) and 8 (Cyrillic fonts), are still to do before merging.
  1. ⚙ → Русский: HUD, quest tracker, clock, letters and mystery tabs switch at once.
  2. Toasts in Russian: sell food, buy a boost, try a sealed letter, try the present before Christmas Eve.
  3. Prompts, signs, the Keeper billboard, the Christmas card, hotbar food names and NPC tags are Russian for player 1 and English for player 2 at the same time.
  4. Doors, lights and lift prompts stay Russian after toggling.
  5. Pistol and rifle still fire with Russian tool names.
  6. Rejoin: Russian is remembered.
  7. Studio test locale ru-RU with no saved choice starts in Russian (note it if `Player.LocaleId` isn't readable on the server; the button still works).
  8. Titles and letters render Cyrillic cleanly; adjust the `LocaleStamp.font` map if not.
  9. NPC tags read as before in English ("Guard_Officer Rex", "AmbientDog") and are translated in Russian.
- **Manual:** in Creator Hub → Localization, keep Automatic Translation off for this experience.

## Changes after code review

A two-axis review (standards and spec) found 18 issues; each fix landed as its own commit, test first:
- Guns are identified by `WeaponId`, not the translated tool name; the id fallback is gone (an unknown key shows as itself).
- `LocaleStamp` split from `Locale`; `@` references go through `Locale.ref`; text specs and prompt props use `params`.
- The sleeps count is an inline `{@mystery.sleeps}` reference; `MysteryRules` is pure again; `Locale.record` replaced two copies of the record lookup.
- `LanguageSystem` owns the `SetLanguage` remote; `GameSystems.getLanguage` (unused) is removed.
- NPC tags keep their English names (`NameKey`); every NPC name source is tested; the unused `Config.CREATURE_KINDS[*].label` is removed.
- Pip's letters are gender-neutral in Russian; the child's Russian forms follow `CHILD_NAME`.
- Hud and DayNightUI follow a language change at once.
- At the user's request, the side-by-side `Strings.lua` became one file per language (`StringsEn.lua`, `StringsRu.lua`), generated from it and checked key by key to be identical.

The original three commits were not written test-first and can't be rewritten honestly; the review fixes above were.
