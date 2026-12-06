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

	describe("damageNpc", function()
		local realClock = os.clock
		local clock = { now = 0 }
		local nextUserId = 900
		before_each(function()
			resetServices()
			resetWorkspace()
			os.clock = function()
				return clock.now
			end
		end)
		after_each(function()
			os.clock = realClock
		end)

		-- An NPC model with a Humanoid (100 HP); its area box when given
		local function npcAt(areaMin, areaMax)
			local model = Instance.new("Model")
			local humanoid = Instance.new("Humanoid")
			humanoid.Parent = model
			model.Parent = workspace
			if areaMin then
				model:SetAttribute("AreaMin", areaMin)
				model:SetAttribute("AreaMax", areaMax)
			end
			return model, humanoid
		end

		-- A player in the game whose character stands at pos
		local function attackerAt(pos)
			nextUserId = nextUserId + 1
			local player = Instance.new("Player")
			player.UserId = nextUserId
			local character = Instance.new("Model")
			local hrp = Instance.new("Part")
			hrp.Name = "HumanoidRootPart"
			hrp.Position = pos
			hrp.Parent = character
			player.Character = character
			table.insert(game:GetService("Players")._playerList, player)
			return player
		end

		local AREA_MIN, AREA_MAX = Vector3.new(-10, -10, -10), Vector3.new(10, 10, 10)

		it("credits a counted hit before its damage lands (Died may fire at once)", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc, humanoid = npcAt(AREA_MIN, AREA_MAX)
			local p = attackerAt(Vector3.new(5, 0, 0))
			local creditedWhenDamaged = nil
			humanoid.TakeDamage = function()
				creditedWhenDamaged = #NpcUtil.recentHitters(npc, 10)
			end
			NpcUtil.damageNpc(Config, npc, p, 100, false)
			assert.equals(1, creditedWhenDamaged)
		end)

		it("counts a hit only where the NPC's own InArea check agrees, even inside its box", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc = npcAt(AREA_MIN, AREA_MAX)
			local check = Instance.new("BindableFunction")
			check.Name = "InArea"
			check.OnInvoke = function(position)
				return position.X < 3
			end
			check.Parent = npc
			assert.is_false(NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(5, 0, 0)), 20, false))
			assert.is_nil(npc:FindFirstChild("Hitter"))
			assert.is_true(NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(1, 0, 0)), 20, false))
		end)

		it("always deals the damage, whether or not the hit counts", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc, humanoid = npcAt(AREA_MIN, AREA_MAX)
			NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(500, 0, 0)), 20, false)
			assert.equals(80, humanoid.Health)
		end)

		it("counts a hit from inside the area: tags the hitter and stamps LastHit*", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			clock.now = 50
			local p = attackerAt(Vector3.new(5, 0, 0))
			local npc = npcAt(AREA_MIN, AREA_MAX)
			assert.is_true(NpcUtil.damageNpc(Config, npc, p, 20, true))
			local tag = npc:FindFirstChild("Hitter")
			assert.equals("ObjectValue", tag.ClassName)
			assert.equals(p, tag.Value)
			assert.equals(50, tag:GetAttribute("At"))
			assert.equals(p.UserId, npc:GetAttribute("LastHitBy"))
			assert.equals(50, npc:GetAttribute("LastHitAt"))
			assert.equals(50, npc:GetAttribute("StaggerAt"))
			assert.equals(p.UserId, npc:GetAttribute("StaggerBy"))
		end)

		it("keeps a pending bat stagger when a hit without stagger follows", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local batter = attackerAt(Vector3.new(5, 0, 0))
			local shooter = attackerAt(Vector3.new(-5, 0, 0))
			local npc = npcAt(AREA_MIN, AREA_MAX)
			clock.now = 1
			NpcUtil.damageNpc(Config, npc, batter, 20, true)
			clock.now = 2
			NpcUtil.damageNpc(Config, npc, shooter, 10, false)
			assert.equals(shooter.UserId, npc:GetAttribute("LastHitBy"))
			assert.equals(2, npc:GetAttribute("LastHitAt"))
			assert.equals(1, npc:GetAttribute("StaggerAt"))
			assert.equals(batter.UserId, npc:GetAttribute("StaggerBy"))
		end)

		it("refreshes one tag when the same player hits again", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local p = attackerAt(Vector3.new(5, 0, 0))
			local npc = npcAt(AREA_MIN, AREA_MAX)
			clock.now = 1
			NpcUtil.damageNpc(Config, npc, p, 20, false)
			clock.now = 3
			NpcUtil.damageNpc(Config, npc, p, 20, false)
			local tags = 0
			for _, c in ipairs(npc:GetChildren()) do
				if c.Name == "Hitter" then
					tags = tags + 1
					assert.equals(3, c:GetAttribute("At"))
				end
			end
			assert.equals(1, tags)
			assert.is_nil(npc:GetAttribute("StaggerAt"))
		end)

		it("does not count a hit from outside AreaMin/AreaMax", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc = npcAt(AREA_MIN, AREA_MAX)
			assert.is_false(NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(50, 0, 0)), 20, true))
			assert.is_nil(npc:FindFirstChild("Hitter"))
			assert.is_nil(npc:GetAttribute("LastHitBy"))
			assert.is_nil(npc:GetAttribute("StaggerAt"))
		end)

		it("does not count a hit from inside a safe spot", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local spot = Instance.new("Part")
			spot.Position = Vector3.new(5, 0, 0)
			spot.Parent = workspace
			game:GetService("CollectionService"):AddTag(spot, NpcUtil.SAFE_TAG)
			local npc = npcAt(AREA_MIN, AREA_MAX)
			assert.is_false(NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(5, 0, 0)), 20, true))
			assert.is_nil(npc:FindFirstChild("Hitter"))
		end)

		it("counts every hit on a model without area attributes (a guard)", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc = npcAt()
			assert.is_true(NpcUtil.damageNpc(Config, npc, attackerAt(Vector3.new(500, 0, 0)), 20, false))
		end)

		it("ends the attacker's reading grace on a counted hit", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local ToolUtil = require("src.server.modules.ToolUtil")
			local p = attackerAt(Vector3.new(5, 0, 0))
			ToolUtil.startReadingGrace(Config, p, 2)
			NpcUtil.damageNpc(Config, npcAt(AREA_MIN, AREA_MAX), p, 20, false)
			assert.is_false(ToolUtil.inReadingGrace(p))
		end)

		it("recentHitters lists only hitters within the window", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc = npcAt(AREA_MIN, AREA_MAX)
			local old, recent = attackerAt(Vector3.new(1, 0, 0)), attackerAt(Vector3.new(2, 0, 0))
			clock.now = 0
			NpcUtil.damageNpc(Config, npc, old, 10, false)
			clock.now = 8
			NpcUtil.damageNpc(Config, npc, recent, 10, false)
			clock.now = 12
			assert.same({ recent }, NpcUtil.recentHitters(npc, 10))
		end)

		it("recentHitters skips a hitter who left the game", function()
			local Config, NpcUtil = loadConfig(), loadNpcUtil()
			local npc = npcAt(AREA_MIN, AREA_MAX)
			local stays, leaves = attackerAt(Vector3.new(1, 0, 0)), attackerAt(Vector3.new(2, 0, 0))
			NpcUtil.damageNpc(Config, npc, stays, 10, false)
			NpcUtil.damageNpc(Config, npc, leaves, 10, false)
			local list = game:GetService("Players")._playerList
			for i, p in ipairs(list) do
				if p == leaves then
					table.remove(list, i)
				end
			end
			assert.same({ stays }, NpcUtil.recentHitters(npc, 10))
		end)
	end)

	describe("followPath", function()
		before_each(function()
			resetServices()
			resetWorkspace()
		end)

		local function mover()
			local humanoid = Instance.new("Humanoid")
			local moves = {}
			humanoid.MoveTo = function(_self, pos)
				table.insert(moves, pos)
			end
			local root = Instance.new("Part")
			root.Position = Vector3.new(0, 0, 0)
			return humanoid, root, moves
		end

		it("falls back to a direct MoveTo when no path is found", function()
			local NpcUtil = loadNpcUtil()
			local humanoid, root, moves = mover()
			local target = Vector3.new(20, 0, 0)
			NpcUtil.followPath({}, humanoid, root, target, nil)
			assert.equals(target, moves[#moves])
		end)

		it("walks to waypoint 2 of a found path, with the agent's size", function()
			local NpcUtil = loadNpcUtil()
			local pfs = game:GetService("PathfindingService")
			local params
			local realCreate = pfs.CreatePath
			pfs.CreatePath = function(self, p)
				params = p
				return realCreate(self, p)
			end
			local a, b, c = Vector3.new(0, 0, 0), Vector3.new(10, 0, 0), Vector3.new(20, 0, 0)
			pfs._status = Enum.PathStatus.Success
			pfs._waypoints = { { Position = a }, { Position = b }, { Position = c } }
			local humanoid, root, moves = mover()
			NpcUtil.followPath({}, humanoid, root, c, { radius = 3, height = 5 })
			assert.equals(b, moves[#moves])
			assert.equals(3, params.AgentRadius)
			assert.equals(5, params.AgentHeight)
		end)

		-- Counts CreatePath calls; drives a fake os.clock through `times`
		local function countComputes(times, pathFound, targetAt)
			local NpcUtil = loadNpcUtil()
			local pfs = game:GetService("PathfindingService")
			local computes = 0
			local realCreate = pfs.CreatePath
			pfs.CreatePath = function(self, p)
				computes = computes + 1
				return realCreate(self, p)
			end
			if pathFound then
				pfs._status = Enum.PathStatus.Success
				pfs._waypoints = { { Position = Vector3.new(0, 0, 0) }, { Position = Vector3.new(10, 0, 0) } }
			end
			local realClock = os.clock
			finally(function()
				os.clock = realClock
			end)
			local humanoid, root, moves = mover()
			local state = {}
			for i, t in ipairs(times) do
				os.clock = function()
					return t
				end
				NpcUtil.followPath(state, humanoid, root, targetAt(i), nil)
			end
			os.clock = realClock
			return computes, moves
		end

		it("computes at most one path per 1.5 s when none is found", function()
			local target = Vector3.new(20, 0, 0)
			local computes, moves = countComputes({ 0, 0.25, 0.5, 1.0, 1.25, 1.5 }, false, function()
				return target
			end)
			assert.equals(2, computes) -- at 0 and at 1.5
			assert.equals(6, #moves)
			assert.equals(target, moves[#moves])
		end)

		it("keeps following the current path when the target moves, until 1.5 s have passed", function()
			local computes = countComputes({ 0, 0.25, 0.5 }, true, function(i)
				return Vector3.new(20 + i * 10, 0, 0) -- drifts 10 studs per call
			end)
			assert.equals(1, computes)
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

		it("defeats the NPC when its health reaches 0, even if Died never fires", function()
			-- A flier's Humanoid runs without its state machine (EvaluateStateMachine = false)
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

			humanoid:TakeDamage(40)
			assert.equals(0, stops, "a hit that leaves health above 0 is not a defeat")
			humanoid:TakeDamage(100)
			assert.equals(1, stops, "health 0 without Died is not a defeat")
			assert.equals(1, respawns)
			assert.is_nil(model.Parent)

			humanoid.Died:_fire() -- if the engine fires it too, still one defeat
			assert.equals(1, stops)
			assert.equals(1, respawns)
		end)
	end)
end)
