-- WorldPopulation_spec.lua
-- The outdoor enemies WorldPopulation places around the map.

describe("WorldPopulation", function()
    it("names every enemy it spawns in Strings", function()
        resetWorkspace()
        package.loaded["src.server.modules.WorldPopulation"] = nil
        local WorldPopulation = require("src.server.modules.WorldPopulation")
        local Locale = require("src.shared.Locale")

        local names = {}
        WorldPopulation.init({}, {
            spawn = function(name)
                table.insert(names, name)
            end,
        })
        -- task.spawn is a no-op in the mock: run each spawn at once
        local realSpawn = task.spawn
        task.spawn = function(fn)
            fn()
        end
        WorldPopulation.populate()
        task.spawn = realSpawn

        assert.is_true(#names > 10, "spawned the enemies (" .. #names .. ")")
        for _, name in ipairs(names) do
            assert.is_true(Locale.has(Locale.npcKey(name)), name)
        end
    end)
end)
