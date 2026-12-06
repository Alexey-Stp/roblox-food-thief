-- Music.client.lua  (LocalScript in StarterPlayerScripts)
-- Quiet Christmas music for this player while workspace.SeasonalTheme is
-- "christmas" (ChristmasDecor publishes it). The Sound is created here, on
-- the client, so only this player hears it and muting touches nobody else.
-- MusicPlayer runs the playlist (MusicTracks) and the fades; the ⚙ panel's
-- Music switch sets the client-only MusicMuted Player attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local MusicTracks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MusicTracks"))
local MusicPlayer = require(script.Parent:WaitForChild("MusicPlayer"))

local sound = Instance.new("Sound")
sound.Name = "ChristmasMusic"
sound.Looped = false -- Ended moves the playlist on
sound.Volume = 0
sound.Parent = SoundService

local music = MusicPlayer.new({
	tracks = MusicTracks.CHRISTMAS,
	volume = MusicTracks.VOLUME,
	fade = MusicTracks.FADE,
	loadTimeout = MusicTracks.LOAD_TIMEOUT,
	retryAfter = MusicTracks.RETRY_AFTER,
	sound = sound,
	delay = task.delay,
	tween = function(target, volume, seconds)
		TweenService:Create(target, TweenInfo.new(seconds), { Volume = volume }):Play()
	end,
	random = math.random,
})

local function followMute()
	music:setEnabled(localPlayer:GetAttribute(MusicTracks.MUTE_ATTRIBUTE) ~= true)
end

local function followTheme()
	if workspace:GetAttribute("SeasonalTheme") == MusicTracks.THEME then
		music:start()
	else
		music:stop()
	end
end

localPlayer:GetAttributeChangedSignal(MusicTracks.MUTE_ATTRIBUTE):Connect(followMute)
workspace:GetAttributeChangedSignal("SeasonalTheme"):Connect(followTheme)
followMute()
followTheme()
