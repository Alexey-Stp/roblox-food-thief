-- AmbientCreatures_spec.lua
-- The dogs and cats that wander the map.

describe("AmbientCreatures", function()
    it("tags every animal's name for translation; English shows the model's own name", function()
        resetWorkspace()
        package.loaded["src.server.modules.AmbientCreatures"] = nil
        local AmbientCreatures = require("src.server.modules.AmbientCreatures")
        AmbientCreatures.init()
        AmbientCreatures.spawnAll()

        local count = 0
        for _, model in ipairs(workspace:GetChildren()) do
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            if humanoid then
                count = count + 1
                assert.equals("", humanoid.DisplayName, model.Name)
                assert.is_string(humanoid:GetAttribute("NameKey"), model.Name)
            end
        end
        assert.is_true(count >= 2, "spawned the animals")
    end)
end)
