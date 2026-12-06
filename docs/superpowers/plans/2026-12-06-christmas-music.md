# Christmas Music Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Quiet, cosy Christmas music for every player while the Christmas theme is on, with an On / Off switch in the ⚙ panel.

**Architecture:** Pure data in Shared (`MusicTracks`), a testable client ModuleScript (`MusicPlayer`) whose Roblox dependencies (Sound, delay, tween, random) are injected, a LocalScript (`Music.client`) that wires it to a client-created Sound and the `SeasonalTheme` workspace attribute, and a row in `SettingsUI` that flips a client-only Player attribute.

**Tech Stack:** Luau, Rojo, busted + RobloxMock.

**Spec:** [docs/superpowers/specs/2026-12-06-christmas-music-design.md](../specs/2026-12-06-christmas-music-design.md)

## Global Constraints

- Track IDs, exactly: 1836605962, 1836606175, 1844376185, 1844376070, 1836605892, 1846763619, 1836394584, 1846044369 (all APMOfficial).
- Volume 0.3. Plays only while `workspace:GetAttribute("SeasonalTheme") == "christmas"`.
- The On / Off choice lasts for the visit (not saved).
- Every word a player reads comes from StringsEn / StringsRu (same keys, same order), stamped through `LocaleStamp`.
- `task.*` only; tabs in `src/`; client cosmetics only.

## Review Focus

1. **A track that never loads** (removed or blocked asset): the playlist moves on after a timeout instead of going silent. → Task 2 test "skips a track that hasn't loaded".
2. **Every track fails** (no network, all blocked): no endless skip loop. → Task 2 test "gives up after a whole round fails".
3. **Late callbacks from an old track** (a load timeout or a fade-out firing after the next track started, or after the theme went off): they do nothing. → Task 2 test "ignores a stale timer".
4. **Muted before the theme starts / theme toggled while muted**: no sound until unmuted. → Task 2 test "stays silent while disabled".
5. **A reshuffle repeating the track that just ended**: the new round never starts with it. → Task 2 test "never repeats a track back to back across rounds".

---

### Task 1: The playlist data

**Files:**
- Create: `src/shared/MusicTracks.lua`
- Test: `tests/spec/MusicTracks_spec.lua`

**Interfaces:**
- Produces: `MusicTracks.CHRISTMAS: { { id: number, title: string } }`, `MusicTracks.VOLUME = 0.3`, `MusicTracks.FADE: number` (seconds, 2), `MusicTracks.LOAD_TIMEOUT: number` (seconds, 10), `MusicTracks.THEME = "christmas"`, `MusicTracks.MUTE_ATTRIBUTE = "MusicMuted"`.

- [ ] **Step 1: Write the failing test:** the 8 ids above in that order; each a positive integer, no duplicates, non-empty title; `0 < VOLUME <= 0.5`; `FADE > 0`; `LOAD_TIMEOUT > 0`; `THEME == ChristmasDecor.THEME`.
- [ ] **Step 2: Run** `busted tests/spec/MusicTracks_spec.lua`. Expected: FAIL, module not found.
- [ ] **Step 3: Write `src/shared/MusicTracks.lua`** with a header naming the source (APM via Roblox's licensed catalog, checked 2026-12-06) and how to swap a track.
- [ ] **Step 4: Run** the spec. Expected: PASS.
- [ ] **Step 5: Commit** `feat: Christmas music playlist data`.

### Task 2: MusicPlayer

**Files:**
- Create: `src/client/MusicPlayer.lua`
- Test: `tests/spec/MusicPlayer_spec.lua`

**Interfaces:**
- Consumes: the track list shape from Task 1.
- Produces: `MusicPlayer.new(deps) -> player` with `deps = { tracks, volume, fade, loadTimeout, sound, delay(seconds, fn), tween(sound, volume, seconds), random(n) -> 1..n }`; `player:start()` (theme on), `player:stop()` (theme off), `player:setEnabled(on: boolean)`, `player:current() -> track | nil`. `sound` is Sound-shaped: `SoundId`, `Volume`, `IsLoaded`, `Ended` (signal), `:Play()`, `:Pause()`, `:Resume()`, `:Stop()`.

Rules the tests pin:
- Order: Fisher-Yates over a copy of `tracks` with `deps.random` (`for i = n, 2, -1 do j = random(i); swap(i, j)`). If a new round's first track is the one that just played, swap it with the second.
- A track starts at `Volume = 0`, `SoundId = "rbxassetid://<id>"`, `:Play()`, then `tween(sound, volume, fade)`. `sound.Ended` → next track.
- After `loadTimeout`, a track that is still current and `not sound.IsLoaded` is skipped. After `#tracks` skips in a row with no track loading, the player stops trying until the next `start()`.
- `setEnabled(false)`: `tween(sound, 0, fade)`, then `:Pause()` after `fade`. `setEnabled(true)` while running: `:Resume()` (or start a track if none), then `tween` back up. `start()` while disabled plays nothing.
- `stop()`: `tween(sound, 0, fade)`, then `:Stop()` after `fade`; `current()` becomes nil.
- Each started track bumps a generation number; every delayed callback checks it, so a stale timer does nothing.

- [ ] **Step 1: Write the failing tests** (fake sound with recorded calls, held timers, a tween that records and sets `Volume`, scripted `random`): "starts a track silent and fades it in"; "plays every track once per round"; "never repeats a track back to back across rounds"; "moves to the next track when one ends"; "skips a track that hasn't loaded"; "keeps a loaded track"; "gives up after a whole round fails"; "fades out and pauses when disabled, resumes when enabled"; "stays silent while disabled"; "fades out and stops when the theme goes off"; "ignores a stale timer".
- [ ] **Step 2: Run** `busted tests/spec/MusicPlayer_spec.lua`. Expected: FAIL, module not found.
- [ ] **Step 3: Implement** `src/client/MusicPlayer.lua` to those rules.
- [ ] **Step 4: Run** the spec. Expected: PASS.
- [ ] **Step 5: Commit** `feat: MusicPlayer plays a shuffled playlist with fades`.

### Task 3: Wire it into the game

**Files:**
- Create: `src/client/Music.client.lua`
- Modify: `src/client/SettingsUI.client.lua` (panel height 196 → 246; a "Music" label and an On / Off button at y 128)
- Modify: `src/shared/StringsEn.lua`, `src/shared/StringsRu.lua` (after `settings.title`: `settings.music` = "Music" / "Музыка", `settings.on` = "On" / "Вкл.", `settings.off` = "Off" / "Выкл.")
- Modify: `README.md` (Seasonal Theme: the music, how to change tracks), `CLAUDE.md` (Seasonal theme bullet; Cosmetic work list)

**Interfaces:**
- Consumes: Task 1 constants; Task 2 `MusicPlayer.new` / `start` / `stop` / `setEnabled`.
- `Music.client`: one `Sound` named `ChristmasMusic` in SoundService, created on the client; `start()` / `stop()` follow `SeasonalTheme`; `setEnabled(not muted)` follows the local Player attribute `MusicMuted`.
- `SettingsUI`: the button flips `localPlayer:SetAttribute(MusicTracks.MUTE_ATTRIBUTE, true | nil)` and shows `settings.on` / `settings.off` with `LocaleStamp.stamp`.

- [ ] **Step 1: Add the three keys** to both Strings files in the same place.
- [ ] **Step 2: Write `Music.client.lua` and the SettingsUI row.**
- [ ] **Step 3: Run** `busted`, `selene src/`, stylua on every `src` file, `rojo build`. Expected: all pass (Localization_spec covers the new keys).
- [ ] **Step 4: Update README and CLAUDE.md.**
- [ ] **Step 5: Commit** `feat: Christmas music in game, with a Music On / Off switch in ⚙`.
