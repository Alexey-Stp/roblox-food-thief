-- MusicPlayer.lua  (ModuleScript in StarterPlayerScripts/GameClient)
-- Plays a playlist on one Sound: a shuffled round of every track, never the
-- same track twice in a row across rounds, each fading in from silence.
-- A track that hasn't loaded after loadTimeout is skipped; after a whole
-- round of tracks fails in a row it goes quiet and tries a fresh round
-- after retryAfter (a slow connection may have caught up by then).
-- start() / stop() follow the seasonal theme; setEnabled() is the player's
-- On / Off switch (fade out and pause, resume and fade in).
--
-- The Roblox pieces are passed in, so specs can drive it:
--   MusicPlayer.new({
--     tracks = { { id, title } }, volume, fade, loadTimeout, retryAfter,
--     sound,                        -- a Sound with Looped = false
--     delay = task.delay,
--     tween = function(sound, volume, seconds) end,
--     random = math.random,
--   })
-- Every started track or fade bumps a generation number; a delayed callback
-- from an older one does nothing.

local MusicPlayer = {}
MusicPlayer.__index = MusicPlayer

function MusicPlayer.new(deps)
	local self = setmetatable({
		deps = deps,
		running = false, -- the theme is on
		enabled = true, -- the player's switch
		queue = {}, -- the rest of this round
		last = nil, -- the track played last, for the next round's first pick
		track = nil, -- the track on the Sound now (nil when stopped or given up)
		generation = 0,
		failures = 0, -- tracks in a row that didn't load
	}, MusicPlayer)
	deps.sound.Ended:Connect(function()
		self:_onEnded()
	end)
	return self
end

function MusicPlayer:_shuffle()
	local order = table.clone(self.deps.tracks)
	for i = #order, 2, -1 do
		local j = self.deps.random(i)
		order[i], order[j] = order[j], order[i]
	end
	if #order > 1 and self.last and order[1].id == self.last.id then
		order[1], order[2] = order[2], order[1]
	end
	return order
end

function MusicPlayer:_bump()
	self.generation = self.generation + 1
	return self.generation
end

function MusicPlayer:_next()
	local deps, sound = self.deps, self.deps.sound
	if #self.queue == 0 then
		self.queue = self:_shuffle()
	end
	local track = table.remove(self.queue, 1)
	if not track then
		return
	end
	self.track, self.last = track, track
	local generation = self:_bump()

	sound.Volume = 0
	sound.SoundId = "rbxassetid://" .. tostring(track.id)
	sound:Play()
	deps.tween(sound, deps.volume, deps.fade)

	deps.delay(deps.loadTimeout, function()
		if generation ~= self.generation then
			return
		end
		if sound.IsLoaded then
			self.failures = 0
			return
		end
		self.failures = self.failures + 1
		if self.failures >= #deps.tracks then
			self.track = nil
			sound:Stop()
			self:_retryLater(generation)
			return
		end
		self:_next()
	end)
end

-- After a whole round failed: a slow connection looks the same as a dead
-- playlist, so try a fresh round after retryAfter, unless anything (mute,
-- the theme going off) happened since
function MusicPlayer:_retryLater(generation)
	self.deps.delay(self.deps.retryAfter, function()
		if generation ~= self.generation or not (self.running and self.enabled) then
			return
		end
		self.failures = 0
		self:_next()
	end)
end

function MusicPlayer:_onEnded()
	if not self.track then
		return
	end
	self.failures = 0
	if self.running and self.enabled then
		self:_next()
	else
		self.track = nil
	end
end

-- Fades the Sound out, then calls method ("Pause" or "Stop") on it
function MusicPlayer:_fadeOut(method)
	local deps, sound = self.deps, self.deps.sound
	local generation = self:_bump()
	deps.tween(sound, 0, deps.fade)
	deps.delay(deps.fade, function()
		if generation == self.generation then
			sound[method](sound)
		end
	end)
end

-- The theme came on
function MusicPlayer:start()
	if self.running then
		return
	end
	self.running = true
	self.failures = 0
	if self.enabled then
		self:_next()
	end
end

-- The theme went off
function MusicPlayer:stop()
	if not self.running then
		return
	end
	self.running = false
	self.track = nil
	self.queue = {}
	self:_fadeOut("Stop")
end

-- The player's On / Off switch
function MusicPlayer:setEnabled(on)
	on = on == true
	if on == self.enabled then
		return
	end
	self.enabled = on
	if not self.running then
		return
	end
	if not on then
		self:_fadeOut("Pause")
		return
	end
	local deps, sound = self.deps, self.deps.sound
	if self.track and sound.IsLoaded then
		self:_bump()
		self.failures = 0
		sound:Resume()
		deps.tween(sound, deps.volume, deps.fade)
	else
		self.failures = 0
		self:_next()
	end
end

-- The track on the Sound now, or nil
function MusicPlayer:current()
	return self.track
end

return MusicPlayer
