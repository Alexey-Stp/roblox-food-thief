-- NpcUtil_spec.lua
-- Tests for NpcUtil.lua: the hotel footprint check and the defeat/respawn
-- sequence shared by creatures (EnemyAI) and guards (HunterAI).

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function loadNpcUtil()
	package.loaded["src.server.modules.NpcUtil"] = nil
	return require("src.server.modules.NpcUtil")
end

describe("NpcUtil", function()
	describe("insideHotelFootprint", function()
		it("is true inside the hotel's X/Z footprint at any height", function()
			local Config = loadConfig()
			local NpcUtil = loadNpcUtil()
			local c = Config.HOTEL_CENTER
			assert.is_true(NpcUtil.insideHotelFootprint(Config, c))
			assert.is_true(NpcUtil.insideHotelFootprint(Config, c + Vector3.new(10, 60, -10)))
		end)

		it("is false outside the footprint", function()
			local Config = loadConfig()
			local NpcUtil = loadNpcUtil()
			local outside = Config.HOTEL_CENTER + Vector3.new(Config.HOTEL_SIZE.X / 2 + 1, 0, 0)
			assert.is_false(NpcUtil.insideHotelFootprint(Config, outside))
		end)
	end)

	describe("respawnOnDeath", function()
		it("stops the NPC, removes its body and respawns it once", function()
			local NpcUtil = loadNpcUtil()
			resetWorkspace()
			local model = Instance.new("Model")
			model.Parent = workspace
			local humanoid = Instance.new("Humanoid")
			humanoid.Parent = model

			local stops, respawns = 0, 0
			NpcUtil.respawnOnDeath(model, humanoid, 20, function()
				stops = stops + 1
			end, function()
				respawns = respawns + 1
			end)

			humanoid.Died:_fire()
			humanoid.Died:_fire()

			assert.equals(1, stops)
			assert.equals(1, respawns)
			assert.is_nil(model.Parent)
		end)
	end)
end)
