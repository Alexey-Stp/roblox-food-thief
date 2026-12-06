-- MysteryState: the one MysteryUpdate listener on a client, which replays
-- the latest state to scripts that subscribe after it arrived.

local function load()
    package.loaded["src.client.MysteryState"] = nil
    return require("src.client.MysteryState")
end

local function fakeEvent()
    return { OnClientEvent = makeSignal() }
end

describe("MysteryState", function()
    it("hands the latest update to a subscriber that comes late", function()
        local event = fakeEvent()
        local state = load().new(event)
        event.OnClientEvent:_fire({ found = { "dog" } })
        event.OnClientEvent:_fire({ found = { "dog", "cat" } })

        local got = {}
        state.subscribe(function(payload)
            table.insert(got, payload)
        end)
        assert.equals(1, #got)
        assert.same({ "dog", "cat" }, got[1].found)
    end)

    it("passes every later update to every subscriber", function()
        local event = fakeEvent()
        local state = load().new(event)
        local a, b = {}, {}
        state.subscribe(function(payload)
            table.insert(a, payload)
        end)
        state.subscribe(function(payload)
            table.insert(b, payload)
        end)
        assert.equals(0, #a, "nothing to replay yet")

        event.OnClientEvent:_fire({ found = {} })
        event.OnClientEvent:_fire({ found = { "owl" } })
        assert.equals(2, #a)
        assert.equals(2, #b)
        assert.same({ "owl" }, b[2].found)
    end)

    it("ignores payloads that are not tables", function()
        local event = fakeEvent()
        local state = load().new(event)
        event.OnClientEvent:_fire("oops")
        local calls = 0
        state.subscribe(function()
            calls = calls + 1
        end)
        assert.equals(0, calls)
    end)
end)
