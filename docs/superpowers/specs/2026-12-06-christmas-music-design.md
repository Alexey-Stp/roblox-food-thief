# Christmas music: design

## Intent

The user asked to "add music in game". The game has no music today, only a few sound effects (the airplane, bat hits, creature growls). The user chose **one cosy Christmas mood across the whole game**, explicitly the small version, and asked for existing tracks rather than picking them.

## Goals, non-goals

- Goal: quiet, cosy Christmas music plays for every player while the Christmas theme is on.
- Goal: a player can turn it off in the ⚙ panel.
- Non-goal: music that changes per area (base, hotel, castle) or with day and night. The user rejected it as a bigger job.
- Non-goal: saving the on/off choice. *My call:* it lasts for the visit; Roblox's own volume slider, which Roblox remembers, covers players who want it off for good.
- Anti-goal: music loud enough to bury the sound effects, or any track a Roblox game isn't allowed to play.

## Approaches

1. **Each client plays it locally (picked).** A client script loops a playlist on a client-created Sound. The game already does cosmetic work on the client (snow, twinkling bulbs, birds), and one player can mute without touching anyone else.
2. **The server plays one shared Sound.** Rejected: everyone hears the same track at the same moment, which this doesn't need, and muting would still need client code.

## Tracks

Roblox plays only licensed Creator Store music or audio uploaded by the game's owner. These are APM Music tracks (Roblox licenses APM's catalog for every game). Each ID was checked against Roblox's asset records on 2026-12-06: audio (type 3), creator **APMOfficial**. Found via robloxden.com's APM Christmas Classics Ensemble and APM Holiday Ensemble lists.

| Track | ID |
|---|---|
| Silent Night | 1836605962 |
| The Holly and the Ivy | 1836606175 |
| O Tannenbaum | 1844376185 |
| We Wish You a Merry Christmas | 1844376070 |
| Jingle Bells | 1836605892 |
| Oh Holy Night (guitar) | 1846763619 |
| Festive Medley | 1836394584 |
| Christmas Medley | 1846044369 |

Nobody has listened to them yet: the mood is checked by title only. A track that doesn't fit is one line to delete.

## Design

- **`src/shared/MusicTracks.lua`** (data): the playlist above, the volume (0.3) and the fade time. It lives in Shared because Config isn't replicated to clients.
- **`src/client/MusicPlayer.lua`** (client ModuleScript, the testable part, built like `EventState`/`RobloxLanguage` with injected dependencies): plays the playlist in a shuffled order that never repeats the last track across a reshuffle; fades in and out; skips a track that won't load, and after a whole round fails waits a minute (`RETRY_AFTER`) and tries a fresh round, since a slow connection looks the same as a dead playlist; `setEnabled(on)` mutes and resumes.
- **`src/client/Music.client.lua`**: starts the player on a Sound in SoundService while `workspace:GetAttribute("SeasonalTheme") == "christmas"` (the attribute ChristmasDecor already publishes) and stops it when the theme goes off.
- **⚙ panel** (`SettingsUI`): a "Music: On / Off" row under the language buttons; the panel grows to fit. Its text is stamped with keys in StringsEn / StringsRu (`settings.music`, `settings.on`, `settings.off`), so the Localizer shows it in the player's language.
- This branch was built on PR #25 (`fix/playtest-issues`), which also changes the ⚙ panel. #25 is now merged into main.

## Tests

busted covers MusicPlayer (order, no back-to-back repeat, skip on a failed load, enable/disable, fades scheduled) and MusicTracks (well-formed IDs, volume in range). Localization_spec covers the new keys. The playback itself and how the tracks sound need a Studio play-test.

## Left to the builder

Exact fade time, the shuffle method, the panel's new height and the row layout.
