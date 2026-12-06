-- EventState: the one listener per server-to-client state event on a client,
-- which replays the latest payload to scripts that subscribe after it arrived.

local function load()
    package.loaded["src.client.EventState"] = nil
    return require("src.client.EventState")
end

local function fakeEvent()
    return { OnClientEvent = makeSignal() }
end

describe("EventState", function()
    it("hands the latest update to a subscriber that comes late", function()
        local event = fakeEvent()
        local tracker = load().new(event)
        event.OnClientEvent:_fire({ step = { id = "first_steal" } })
        event.OnClientEvent:_fire({ step = { id = "first_sell" } })

        local got = {}
        tracker.subscribe(function(payload)
            table.insert(got, payload)
        end)
        assert.equals(1, #got)
        assert.equals("first_sell", got[1].step.id)
    end)

    it("passes every later update to every subscriber", function()
        local event = fakeEvent()
        local tracker = load().new(event)
        local a, b = {}, {}
        tracker.subscribe(function(payload)
            table.insert(a, payload)
        end)
        tracker.subscribe(function(payload)
            table.insert(b, payload)
        end)
        assert.equals(0, #a, "nothing to replay yet")

        event.OnClientEvent:_fire({ n = 1 })
        event.OnClientEvent:_fire({ n = 2 })
        assert.equals(2, #a)
        assert.equals(2, #b)
        assert.equals(2, b[2].n)
    end)

    it("ignores payloads that are not tables", function()
        local event = fakeEvent()
        local tracker = load().new(event)
        event.OnClientEvent:_fire("oops")
        local calls = 0
        tracker.subscribe(function()
            calls = calls + 1
        end)
        assert.equals(0, calls)
    end)
end)
