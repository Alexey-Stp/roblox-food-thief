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

		it("is false above the hotel, e.g. in the Sky Castle", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			assert.is_false(NpcUtil.insideHotelFootprint(Config, Vector3.new(0, 302, 150)))
		end)
	end)

	describe("inSafeSpot", function()
		local function safePart(pos, radius)
			local p = Instance.new("Part")
			p.Position = pos
			p.Parent = workspace
			if radius then
				p:SetAttribute("SafeRadius", radius)
			end
			game:GetService("CollectionService"):AddTag(p, "CreatureSafe")
			return p
		end
		before_each(function()
			resetServices()
			resetWorkspace()
		end)

		it("is true within CREATURE_SAFE_RADIUS (12) of a tagged part", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			safePart(Vector3.new(100, 0, 0))
			assert.equals("CreatureSafe", NpcUtil.SAFE_TAG)
			assert.is_true(NpcUtil.inSafeSpot(Config, Vector3.new(111, 0, 0)))
			assert.is_false(NpcUtil.inSafeSpot(Config, Vector3.new(113, 0, 0)))
		end)

		it("uses the part's SafeRadius attribute when set", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			safePart(Vector3.new(0, 0, 0), 20)
			assert.is_true(NpcUtil.inSafeSpot(Config, Vector3.new(19, 0, 0)))
		end)

		it("ignores a tagged part that was removed from the world", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			safePart(Vector3.new(0, 0, 0)):Destroy()
			assert.is_false(NpcUtil.inSafeSpot(Config, Vector3.new(1, 0, 0)))
		end)
	end)

	describe("hasLineOfSight", function()
		before_each(function()
			resetWorkspace()
		end)

		it("is clear when the ray hits nothing", function()
			local target = Instance.new("Part")
			target.Position = Vector3.new(10, 0, 0)
			assert.is_true(loadNpcUtil().hasLineOfSight(Vector3.new(0, 0, 0), target, {}))
		end)

		it("is blocked when the ray hits a wall", function()
			local target = Instance.new("Part")
			target.Position = Vector3.new(10, 0, 0)
			workspace._raycastResult = { Instance = Instance.new("Part"), Position = Vector3.new(5, 0, 0) }
			assert.is_false(loadNpcUtil().hasLineOfSight(Vector3.new(0, 0, 0), target, {}))
		end)
	end)

	describe("canBeAttacked", function()
		before_each(function()
			resetServices()
			resetWorkspace()
		end)

		it("is false inside a safe spot and during a reading grace", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local ToolUtil = require("src.server.modules.ToolUtil")
			local player = Instance.new("Player")
			local spot = Instance.new("Part")
			spot.Position = Vector3.new(0, 0, 0)
			spot.Parent = workspace
			game:GetService("CollectionService"):AddTag(spot, NpcUtil.SAFE_TAG)

			assert.is_true(NpcUtil.canBeAttacked(Config, player, Vector3.new(50, 0, 0)))
			assert.is_false(NpcUtil.canBeAttacked(Config, player, Vector3.new(5, 0, 0)))
			ToolUtil.startReadingGrace(Config, player, 2)
			assert.is_false(NpcUtil.canBeAttacked(Config, player, Vector3.new(50, 0, 0)))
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
