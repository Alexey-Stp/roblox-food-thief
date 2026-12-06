-- MusicPlayer: plays the Christmas playlist on one Sound, shuffled, with
-- fades; skips tracks that won't load; mutes and resumes; stops with the
-- theme. Its Roblox pieces (Sound, delay, tween, random) are fakes here.

local function load()
    package.loaded["src.client.MusicPlayer"] = nil
    return require("src.client.MusicPlayer")
end

local function fakeSound()
    local sound = { SoundId = "", Volume = 1, IsLoaded = false, calls = {}, Ended = makeSignal() }
    for _, method in ipairs({ "Play", "Pause", "Resume", "Stop" }) do
        sound[method] = function(self)
            table.insert(self.calls, method)
            if method == "Play" then
                self.volumeAtPlay = self.Volume
            end
        end
    end
    return sound
end

local THREE = { { id = 1, title = "A" }, { id = 2, title = "B" }, { id = 3, title = "C" } }

-- randoms: values random(n) hands out in order; once used up, random(n) = n
-- (no swap), so the order is the list's own order
local function setup(randoms)
    local timers, tweens = {}, {}
    local sound = fakeSound()
    local player = load().new({
        tracks = THREE,
        volume = 0.3,
        fade = 2,
        loadTimeout = 10,
        retryAfter = 60,
        sound = sound,
        delay = function(seconds, fn)
            table.insert(timers, { seconds = seconds, fn = fn })
        end,
        tween = function(target, volume, seconds)
            table.insert(tweens, { volume = volume, seconds = seconds })
            target.Volume = volume
        end,
        random = function(n)
            if randoms and #randoms > 0 then
                return table.remove(randoms, 1)
            end
            return n
        end,
    })
    return player, sound, timers, tweens
end

-- Runs the timers held right now (ones they schedule wait for the next call)
local function runTimers(timers)
    local held = {}
    for i, timer in ipairs(timers) do
        held[i] = timer
        timers[i] = nil
    end
    for _, timer in ipairs(held) do
        timer.fn()
    end
end

local function playing(sound)
    return tonumber(sound.SoundId:match("^rbxassetid://(%d+)$"))
end

local function count(list, value)
    local n = 0
    for _, v in ipairs(list) do
        if v == value then
            n = n + 1
        end
    end
    return n
end

describe("MusicPlayer", function()
    it("starts a track silent and fades it in", function()
        local player, sound, _, tweens = setup()
        player:start()
        assert.equals(1, playing(sound))
        assert.equals(0, sound.volumeAtPlay)
        assert.same({ volume = 0.3, seconds = 2 }, tweens[1])
        assert.equals(1, player:current().id)
    end)

    it("moves to the next track when one ends", function()
        local player, sound = setup()
        player:start()
        sound.Ended:_fire()
        assert.equals(2, playing(sound))
    end)

    it("plays every track once per round", function()
        local player, sound = setup()
        player:start()
        local ids = { playing(sound) }
        for _ = 1, 2 do
            sound.Ended:_fire()
            table.insert(ids, playing(sound))
        end
        assert.same({ 1, 2, 3 }, ids)
    end)

    it("never repeats a track back to back across rounds", function()
        -- Round 1 keeps the list order (1, 2, 3); round 2's shuffle would put
        -- 3, the track that just ended, first
        local player, sound = setup({ 3, 2, 1, 2 })
        player:start()
        sound.Ended:_fire()
        sound.Ended:_fire()
        assert.equals(3, playing(sound))
        local round = {}
        for _ = 1, 3 do
            sound.Ended:_fire()
            table.insert(round, playing(sound))
        end
        assert.not_equals(3, round[1])
        table.sort(round)
        assert.same({ 1, 2, 3 }, round)
    end)

    it("skips a track that hasn't loaded", function()
        local player, sound, timers = setup()
        player:start()
        assert.equals(10, timers[1].seconds)
        runTimers(timers)
        assert.equals(2, playing(sound))
    end)

    it("keeps a loaded track", function()
        local player, sound, timers = setup()
        player:start()
        sound.IsLoaded = true
        runTimers(timers)
        assert.equals(1, playing(sound))
    end)

    it("gives up after a whole round fails", function()
        local player, sound, timers = setup()
        player:start()
        for _ = 1, 3 do
            runTimers(timers)
        end
        assert.equals(3, count(sound.calls, "Play"), "each track tried once")
        assert.is_nil(player:current())
        assert.equals(1, #timers, "only the slow retry is left")
        assert.equals(60, timers[1].seconds)
    end)

    it("tries the playlist again a minute after giving up", function()
        -- a slow connection looks like a dead playlist; it may load later
        local player, sound, timers = setup()
        player:start()
        for _ = 1, 3 do
            runTimers(timers)
        end
        runTimers(timers) -- the retry
        assert.equals(4, count(sound.calls, "Play"))
        assert.is_not_nil(player:current())
    end)

    it("doesn't retry after the player turned the music off", function()
        local player, sound, timers = setup()
        player:start()
        for _ = 1, 3 do
            runTimers(timers)
        end
        player:setEnabled(false)
        runTimers(timers) -- the retry and the fade-out's pause
        assert.equals(3, count(sound.calls, "Play"))
    end)

    it("fades out and pauses when disabled, resumes when enabled", function()
        local player, sound, timers, tweens = setup()
        player:start()
        sound.IsLoaded = true
        player:setEnabled(false)
        assert.same({ volume = 0, seconds = 2 }, tweens[#tweens])
        runTimers(timers)
        assert.equals("Pause", sound.calls[#sound.calls])
        player:setEnabled(true)
        assert.equals("Resume", sound.calls[#sound.calls])
        assert.same({ volume = 0.3, seconds = 2 }, tweens[#tweens])
        assert.equals(1, playing(sound))
    end)

    it("stays silent while disabled", function()
        local player, sound = setup()
        player:setEnabled(false)
        player:start()
        assert.equals(0, count(sound.calls, "Play"))
        player:stop()
        player:start() -- the theme goes off and on again while muted
        assert.equals(0, count(sound.calls, "Play"))
        player:setEnabled(true)
        assert.equals(1, count(sound.calls, "Play"))
    end)

    it("fades out and stops when the theme goes off", function()
        local player, sound, timers, tweens = setup()
        player:start()
        sound.IsLoaded = true
        player:stop()
        assert.same({ volume = 0, seconds = 2 }, tweens[#tweens])
        assert.is_nil(player:current())
        runTimers(timers)
        assert.equals("Stop", sound.calls[#sound.calls])
        sound.Ended:_fire()
        assert.equals(1, count(sound.calls, "Play"), "nothing new starts after the theme ends")
    end)

    it("ignores a stale timer", function()
        local player, sound, timers = setup()
        player:start() -- track 1 schedules its load check
        sound.Ended:_fire() -- track 2 starts before that check runs
        local firstCheck = table.remove(timers, 1)
        firstCheck.fn()
        assert.equals(2, playing(sound), "track 1's check doesn't skip track 2")

        sound.IsLoaded = true
        player:setEnabled(false)
        player:setEnabled(true) -- back on before the fade-out's pause
        runTimers(timers)
        assert.equals(0, count(sound.calls, "Pause"))
    end)
end)
