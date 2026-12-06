-- MusicTracks.lua
-- The Christmas background music: quiet, played on each client by
-- MusicPlayer (Music.client) while workspace.SeasonalTheme is "christmas".
-- Shared, because Config is not replicated to clients.
--
-- Roblox plays only music licensed in the Creator Store or uploaded by the
-- game's owner. These are APM Music tracks (Roblox licenses APM's catalog for
-- every game); each id was checked on 2026-12-06 against Roblox's asset
-- records: an audio asset by APMOfficial. To swap a track, find another in
-- Studio (Toolbox → Audio → Music, or the Creator Store), copy its asset id
-- and replace a row; MusicTracks_spec lists the ids, so update it too.

local MusicTracks = {}

MusicTracks.CHRISTMAS = {
	{ id = 1836605962, title = "Silent Night" },
	{ id = 1836606175, title = "The Holly and the Ivy" },
	{ id = 1844376185, title = "O Tannenbaum" },
	{ id = 1844376070, title = "We Wish You a Merry Christmas" },
	{ id = 1836605892, title = "Jingle Bells" },
	{ id = 1846763619, title = "Oh Holy Night (guitar)" },
	{ id = 1836394584, title = "Festive Medley" },
	{ id = 1846044369, title = "Christmas Medley" },
}

MusicTracks.VOLUME = 0.3 -- under the sound effects
MusicTracks.FADE = 2 -- seconds to fade a track in, or out when muted or stopped
MusicTracks.LOAD_TIMEOUT = 10 -- seconds before a track that hasn't loaded is skipped
MusicTracks.RETRY_AFTER = 60 -- seconds of quiet before a fresh round, after a whole round failed
MusicTracks.THEME = "christmas" -- plays while workspace.SeasonalTheme is this
-- Player attribute the ⚙ panel sets on the client (never replicated): true
-- means the player turned the music off for this visit
MusicTracks.MUTE_ATTRIBUTE = "MusicMuted"

return MusicTracks
