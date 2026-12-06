-- LanguageSystem_spec.lua
-- The Settings language buttons: the SetLanguage remote accepts only a
-- supported language string, is debounced, and hands the choice to
-- GameSystems, which applies and saves it.

local function loadConfig()
    package.loaded["src.server.modules.Config"] = nil
    return require("src.server.modules.Config")
end

local function store()
    return game:GetService("DataStoreService")._stores["PlayerData_v3"]
end

local function makeLivePlayer(userId, localeId)
    local player = Instance.new("Player")
    player.Name = "Lang" .. userId
    player.UserId = userId
    player.LocaleId = localeId or "en-us"
    player.Backpack = Instance.new("Backpack")
    player.CharacterAdded = {
        Connect = function() return { Disconnect = function() end } end,
        Wait = function() end,
    }
    player.Parent = game:GetService("Players")
    return player
end

describe("LanguageSystem", function()
    local realClock, realDelay
    local now
    local timers -- task.delay calls held until a spec runs them

    before_each(function()
        realClock = os.clock
        now = 1000
        os.clock = function() return now end
        realDelay = task.delay
        timers = {}
        task.delay = function(seconds, fn, ...)
            table.insert(timers, { seconds = seconds, fn = fn, args = { ... } })
        end
    end)

    after_each(function()
        os.clock = realClock
        task.delay = realDelay
    end)

    -- Moves the clock past each held timer and runs it
    local function runTimers()
        local held = timers
        timers = {}
        for _, timer in ipairs(held) do
            now = now + timer.seconds
            timer.fn(unpack(timer.args))
        end
    end

    -- A loaded player and the SetLanguage remote, with GameSystems and
    -- LanguageSystem freshly initialised
    local function setup(userId, localeId)
        resetServices()
        _G._mockSharedFolder._children = {}
        package.loaded["src.shared.RemoteEvents"] = nil
        package.loaded["src.server.modules.GameSystems"] = nil
        package.loaded["src.server.modules.LanguageSystem"] = nil
        local RemoteEvents = require("src.shared.RemoteEvents")
        local GameSystems = require("src.server.modules.GameSystems")
        local LanguageSystem = require("src.server.modules.LanguageSystem")
        GameSystems.init(loadConfig())
        LanguageSystem.init(RemoteEvents, GameSystems)
        store()._data[tostring(userId)] = {}
        local player = makeLivePlayer(userId, localeId)
        game:GetService("Players")._onPlayerAdded(player)
        return RemoteEvents.SetLanguage, player
    end

    it("applies and saves a valid choice", function()
        local remote, player = setup(2101)
        remote.OnServerEvent:_fire(player, "ru")
        assert.equals("ru", player:GetAttribute("Language"))
        game:GetService("Players")._onPlayerRemoving(player)
        assert.equals("ru", store()._data["2101"].language)
    end)

    -- SettingsUI sends a click on the language already shown, so a guess from
    -- the Roblox locale becomes a saved choice
    it("saves a choice of the language the player already has", function()
        local remote, player = setup(2105, "ru-ru")
        assert.equals("ru", player:GetAttribute("Language"), "guessed from the locale")
        game:GetService("Players")._onPlayerRemoving(player)
        assert.is_nil(store()._data["2105"].language, "a guess is not saved")

        remote, player = setup(2106, "ru-ru")
        remote.OnServerEvent:_fire(player, "ru")
        game:GetService("Players")._onPlayerRemoving(player)
        assert.equals("ru", store()._data["2106"].language)
    end)

    it("ignores anything but a supported language string", function()
        local remote, player = setup(2102)
        remote.OnServerEvent:_fire(player, "xx")
        remote.OnServerEvent:_fire(player, { "ru" })
        remote.OnServerEvent:_fire(player, nil)
        assert.equals("en", player:GetAttribute("Language"))
    end)

    it("is debounced", function()
        local remote, player = setup(2103)
        remote.OnServerEvent:_fire(player, "ru")
        remote.OnServerEvent:_fire(player, "en")
        assert.equals("ru", player:GetAttribute("Language"), "too soon")
        now = now + 2
        remote.OnServerEvent:_fire(player, "en")
        assert.equals("en", player:GetAttribute("Language"))
    end)

    -- A quick change of mind (Русский, then English) must not end on the
    -- first pick: the last pick of a burst lands when the cooldown ends
    it("applies the last pick of a burst once the cooldown ends", function()
        local remote, player = setup(2107)
        remote.OnServerEvent:_fire(player, "ru")
        now = now + 0.2
        remote.OnServerEvent:_fire(player, "en")
        remote.OnServerEvent:_fire(player, "ru")
        remote.OnServerEvent:_fire(player, "en")
        assert.equals("ru", player:GetAttribute("Language"), "still cooling down")
        assert.equals(1, #timers, "one deferred change for the whole burst")
        assert.is_true(math.abs(timers[1].seconds - 0.8) < 1e-6, "waits out the rest of the cooldown")

        runTimers()
        assert.equals("en", player:GetAttribute("Language"))
        game:GetService("Players")._onPlayerRemoving(player)
        assert.equals("en", store()._data["2107"].language)
    end)

    it("drops a deferred pick when the player leaves first", function()
        local remote, player = setup(2108)
        remote.OnServerEvent:_fire(player, "ru")
        remote.OnServerEvent:_fire(player, "en")
        game:GetService("Players")._onPlayerRemoving(player)
        runTimers()
        assert.equals("ru", store()._data["2108"].language)
    end)

    it("forgets the debounce when the player leaves", function()
        local remote, player = setup(2104)
        remote.OnServerEvent:_fire(player, "ru")
        game:GetService("Players")._onPlayerRemoving(player)

        local rejoined = makeLivePlayer(2104)
        game:GetService("Players")._onPlayerAdded(rejoined)
        remote.OnServerEvent:_fire(rejoined, "en")
        assert.equals("en", rejoined:GetAttribute("Language"))
    end)
end)
