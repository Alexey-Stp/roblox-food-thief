-- SkyCastle_spec.lua
-- Tests for the Sky Castle: healing food, the Keeper, breakable crates only,
-- the Sky Elevator and portals, magic doors, the key, beacons and letter spots.

local function fresh(name)
	package.loaded[name] = nil
	return require(name)
end

-- Builds the castle with a fake GameSystems that keeps story flags in env.flags.
local function build()
	resetServices()
	resetWorkspace()
	_G._mockSharedFolder._children = {}
	local RemoteEvents = fresh("src.shared.RemoteEvents")
	local Config = fresh("src.server.modules.Config")
	fresh("src.server.modules.ToolUtil")
	fresh("src.shared.BuildUtil")
	fresh("src.server.modules.LiftUtil")
	local StoryContent = fresh("src.shared.StoryContent")
	local SkyCastle = fresh("src.server.modules.SkyCastle")

	local env = { Config = Config, StoryContent = StoryContent, quests = {}, notes = {}, flags = {}, money = {} }
	local gs = {}
	function gs.hasStoryFlag(player, id)
		return env.flags[player] ~= nil and env.flags[player][id] == true
	end
	function gs.addStoryFlag(player, id)
		env.flags[player] = env.flags[player] or {}
		if env.flags[player][id] then
			return false
		end
		env.flags[player][id] = true
		return true
	end
	function gs.addMoney(player, amount)
		env.money[player] = (env.money[player] or 0) + amount
	end
	-- Saved cooldowns: GameSystems_spec covers the saving; here we see the key and length
	env.cooldowns, env.notReady = {}, {}
	function gs.tryStartCooldown(player, key, seconds)
		env.cooldowns[player] = env.cooldowns[player] or {}
		if env.cooldowns[player][key] then
			return false, seconds
		end
		env.cooldowns[player][key] = seconds
		return true
	end
	function gs.isDataReady(player)
		return not env.notReady[player]
	end
	RemoteEvents.QuestEvent.Fire = function(_self, player, kind, id)
		table.insert(env.quests, { player = player, kind = kind, id = id })
	end
	RemoteEvents.Notify.FireClient = function(_self, _player, text)
		table.insert(env.notes, text)
	end
	SkyCastle.init(Config, gs, { giveCarpet = function()
		return false
	end }, RemoteEvents, StoryContent)
	env.refs = SkyCastle.build()
	env.model = env.refs.model
	return env
end

local nextUserId = 500
local function makePlayer(position)
	nextUserId = nextUserId + 1
	local Players = game:GetService("Players")
	local player = Instance.new("Player")
	player.UserId = nextUserId
	local character = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Position = position or Vector3.new(0, 310, 200)
	hrp.Parent = character
	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = character
	player.Character = character
	Players:_registerCharacter(player, character)
	table.insert(Players._playerList, player)
	return player, hrp, humanoid
end

local function teleported(player)
	return player:GetAttribute("LastServerTeleport") ~= nil
end

local function hasNote(env, pattern)
	for _, text in ipairs(env.notes) do
		if string.find(text, pattern, 1, true) then
			return true
		end
	end
	return false
end

local function questEvents(env, kind)
	local found = {}
	for _, q in ipairs(env.quests) do
		if q.kind == kind then
			table.insert(found, q)
		end
	end
	return found
end

local function descendantsNamed(root, name)
	local found = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d.Name == name then
			table.insert(found, d)
		end
	end
	return found
end

local function hasLabel(root, text)
	for _, d in ipairs(root:GetDescendants()) do
		if d.ClassName == "TextLabel" and type(d.Text) == "string" and string.find(d.Text, text, 1, true) then
			return true
		end
	end
	return false
end

describe("SkyCastle", function()
	-- -----------------------------------------------------------------------
	-- Great Hall
	-- -----------------------------------------------------------------------
	describe("Great Hall", function()
		it("heals only once when two players eat the same food in the same frame", function()
			local env = build()
			local prompt
			for _, d in ipairs(env.model:GetDescendants()) do
				if string.sub(d.Name, 1, 12) == "HealingFood_" then
					prompt = d:FindFirstChildOfClass("ProximityPrompt")
					break
				end
			end
			assert.not_nil(prompt)
			local a, _, humA = makePlayer()
			local b, _, humB = makePlayer()
			humA.Health, humB.Health = 10, 10

			-- Hold the respawn timer (the mock runs task.delay immediately)
			local realDelay = task.delay
			task.delay = function() end
			prompt.Triggered:_fire(a)
			prompt.Triggered:_fire(b)
			task.delay = realDelay

			assert.is_true(humA.Health > 10)
			assert.equals(10, humB.Health)
		end)

		it("has a Keeper nobody can hurt, with a Talk prompt", function()
			local env = build()
			local keeper = env.model:FindFirstChild("CastleKeeper")
			assert.not_nil(keeper)
			assert.is_nil(keeper:FindFirstChildOfClass("Humanoid"))
			assert.is_nil(keeper:GetAttribute("IsCreature"))
			assert.not_equals("Guard_", string.sub(keeper.Name, 1, 6))
			assert.equals("Talk", env.refs.keeperPrompt.ActionText)
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Structure
	-- -----------------------------------------------------------------------
	describe("Magic Carpet Chest", function()
		local function chestPrompt(env)
			return descendantsNamed(env.model, "ChestPrompt")[1]
		end

		it("pays once, then keeps a saved per-player cooldown", function()
			local env = build()
			local player = makePlayer()
			chestPrompt(env).Triggered:_fire(player)
			assert.equals(env.Config.SKY_CASTLE_CHEST_REWARD, env.money[player])
			local saved = env.cooldowns[player]
			assert.is_table(saved, "the cooldown goes through GameSystems.tryStartCooldown")
			local key, seconds = next(saved)
			assert.is_string(key)
			assert.equals(env.Config.SKY_CASTLE_CHEST_COOLDOWN, seconds)

			chestPrompt(env).Triggered:_fire(player)
			assert.equals(env.Config.SKY_CASTLE_CHEST_REWARD, env.money[player], "paid twice")
			assert.is_true(hasNote(env, "Chest ready in"))
		end)

		it("waits for the player's saved data before paying", function()
			local env = build()
			local player = makePlayer()
			env.notReady[player] = true
			chestPrompt(env).Triggered:_fire(player)
			assert.is_nil(env.money[player])
			assert.is_nil(env.cooldowns[player])
			assert.is_true(hasNote(env, "One moment"))
		end)
	end)

	describe("structure", function()
		it("lets the bat break only the storeroom crates", function()
			local env = build()
			for _, d in ipairs(env.model:GetDescendants()) do
				if d.Name == "Wall" or d.Name == "Door" then
					assert.equals(env.refs.barricade, d.Parent, "breakable part outside the crate barricade")
				end
			end
			assert.equals("Castle", env.refs.barricade.Name)
			assert.equals(4, #env.refs.barricade:GetChildren())
			for _, crate in ipairs(env.refs.barricade:GetChildren()) do
				assert.equals("Wall", crate.Name)
				assert.equals(env.Config.CASTLE_PART_HEALTH, crate:GetAttribute("Health"))
			end
		end)

		it("dresses walls, floors, the platform and the roof in their surfaces", function()
			local env = build()
			local S = env.Config.SURFACES
			local function first(name)
				for _, d in ipairs(env.model:GetDescendants()) do
					if d.Name == name then
						return d
					end
				end
				return nil
			end
			local expected = {
				{ "CastleWall", S.castleWall },
				{ "CurtainWall", S.castleWall },
				{ "Merlon", S.castleWall },
				{ "SkyFloor", S.castlePlatform },
				{ "KeepFloor_F2", S.castleFloor2 },
				{ "KeepFloor_F3", S.castleFloor3 },
				{ "KeepRoof", S.castleRoof },
				{ "TowerDeck", S.castleRoof },
			}
			for _, pair in ipairs(expected) do
				local part, surface = first(pair[1]), pair[2]
				assert.not_nil(part, "no " .. pair[1])
				assert.equals(surface.material, part.Material, pair[1] .. " material")
				assert.equals(surface.variant, part.MaterialVariant, pair[1] .. " texture slot")
			end
			-- Window panes in those walls stay glass
			assert.equals(Enum.Material.Glass, first("WindowGlass").Material)
		end)

		it("rebuilds a broken crate", function()
			local env = build()
			env.refs.barricade:GetChildren()[1]:Destroy() -- the mock runs the respawn delay at once
			assert.equals(4, #env.refs.barricade:GetChildren())
		end)

		it("hangs the gallery pictures as decor and names the child on the gate", function()
			local env = build()
			local pixels = 0
			for _, d in ipairs(env.model:GetDescendants()) do
				if string.sub(d.Name, 1, 8) == "Picture_" then
					pixels = pixels + 1
					assert.is_false(d.CanCollide)
					assert.is_false(d.CanQuery)
				end
			end
			assert.is_true(pixels > 20)
			local name = env.StoryContent.CHILD_NAME
			assert.is_true(hasLabel(env.model, string.upper(name)), "gate banner")
			assert.is_true(hasLabel(env.model, "A heart for " .. name), "gallery plaque")
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Sky Elevator and portals
	-- -----------------------------------------------------------------------
	describe("Sky Elevator", function()
		it("rises from outside the hotel and its tree ring", function()
			local env = build()
			local Config = env.Config
			local pos = Config.SKY_ELEVATOR_POS
			local ringZ = Config.HOTEL_CENTER.Z + Config.HOTEL_SIZE.Z / 2 + 30
			assert.is_true(pos.Z - 8 > ringZ)
		end)

		it("stops at the ground and at the castle floor", function()
			local env = build()
			local stops = env.refs.elevator.stops
			assert.is_true(stops[1].y < 3)
			assert.equals(env.Config.SKY_CASTLE_Y + 2, stops[2].y)
		end)

		it("serves every keep floor with the castle lift", function()
			local env = build()
			local stops = env.refs.castleLift.stops
			assert.equals(3, #stops)
			assert.equals(env.refs.floors[2], stops[2].y)
			assert.equals(env.refs.floors[3], stops[3].y)
		end)

		it("returns walkable bounds for each keep floor and the yard", function()
			local env = build()
			local refs = env.refs
			assert.equals(3, #refs.floorBounds)
			for i, box in ipairs(refs.floorBounds) do
				assert.equals(refs.floors[i], box.min.Y, "floor " .. i)
				assert.is_true(box.max.X > box.min.X and box.max.Y > box.min.Y and box.max.Z > box.min.Z)
			end
			local function inside(box, pos)
				return pos.X >= box.min.X and pos.X <= box.max.X and pos.Z >= box.min.Z and pos.Z <= box.max.Z
			end
			local keeper = env.model:FindFirstChild("CastleKeeper"):FindFirstChild("Robe").Position
			assert.is_true(inside(refs.floorBounds[1], keeper), "the Keeper stands in the Great Hall")
			assert.is_true(inside(refs.courtyard, refs.gate - Vector3.new(0, 0, 4)), "just inside the gate")
			assert.is_false(inside(refs.floorBounds[1], refs.gate))
		end)

		it("reports a ride to the top for every rider", function()
			local env = build()
			local e = env.Config.SKY_ELEVATOR_POS
			local rider = makePlayer(Vector3.new(e.X, 3, e.Z))
			local waiting = makePlayer(Vector3.new(e.X + 40, 3, e.Z))
			env.refs.elevator.moveTo(2)

			local rode = env.StoryContent.FLAGS.RODE_SKY_ELEVATOR
			assert.is_true(env.flags[rider][rode], "remembered for the Sky Portal")
			assert.is_nil(env.flags[waiting])

			local rides = questEvents(env, "ride")
			assert.equals(1, #rides)
			assert.equals(rider, rides[1].player)
			assert.equals("sky_elevator", rides[1].id)
		end)

		it("counts walking into the ground station as finding the Sky Elevator", function()
			local env = build()
			local zone = descendantsNamed(env.model, "ElevatorStationZone")[1]
			assert.not_nil(zone, "station zone")
			assert.is_true(zone.CanTouch)
			assert.is_false(zone.CanCollide)
			assert.is_false(zone.CanQuery)
			assert.equals(1, zone.Transparency)
			local e = env.Config.SKY_ELEVATOR_POS
			assert.is_true(math.abs(zone.Position.X - e.X) < 20 and math.abs(zone.Position.Z - e.Z) < 25)
			assert.is_true(zone.Position.Y < 10, "on the ground")

			local player, hrp = makePlayer(Vector3.new(e.X, 3, e.Z - 14))
			zone.Touched:_fire(hrp)
			zone.Touched:_fire(hrp) -- one event per visit, not one per touching part
			local visits = questEvents(env, "visit")
			assert.equals(1, #visits)
			assert.equals(player, visits[1].player)
			assert.equals("sky_elevator", visits[1].id)
		end)

		it("counts a ride up as finding the Sky Elevator too", function()
			local env = build()
			local e = env.Config.SKY_ELEVATOR_POS
			local rider = makePlayer(Vector3.new(e.X, 3, e.Z))
			env.refs.elevator.moveTo(2)
			local visits = questEvents(env, "visit")
			assert.equals(1, #visits)
			assert.equals(rider, visits[1].player)
			assert.equals("sky_elevator", visits[1].id)
		end)

		it("opens the Sky Portal only after a player's first ride", function()
			local env = build()
			local player, hrp = makePlayer(env.Config.SKY_PORTAL_POS)
			local pad = env.refs.portals.sky
			pad.Touched:_fire(hrp)
			assert.is_false(teleported(player))
			assert.is_true(hasNote(env, "Sky Portal"))

			env.flags[player] = { [env.StoryContent.FLAGS.RODE_SKY_ELEVATOR] = true }
			pad.Touched:_fire(hrp)
			assert.is_true(teleported(player))
		end)

		it("takes anyone home from the courtyard", function()
			local env = build()
			local player, hrp = makePlayer()
			env.refs.portals.home.Touched:_fire(hrp)
			assert.is_true(teleported(player))
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Doors, key and beacons
	-- -----------------------------------------------------------------------
	describe("quests in the castle", function()
		it("opens the secret bookshelf only with the library key", function()
			local env = build()
			local player = makePlayer()
			env.refs.doors.library.Triggered:_fire(player)
			assert.is_false(teleported(player))
			assert.is_true(hasNote(env, "library key"))

			env.flags[player] = { [env.StoryContent.FLAGS.LIBRARY_KEY] = true }
			env.refs.doors.library.Triggered:_fire(player)
			assert.is_true(teleported(player))
			assert.equals("library_secret", questEvents(env, "visit")[1].id)
		end)

		it("keeps the treasure room sealed until the Shadow Knight is beaten", function()
			local env = build()
			local player = makePlayer()
			env.refs.doors.treasure.Triggered:_fire(player)
			assert.is_false(teleported(player))

			env.flags[player] = { [env.StoryContent.FLAGS.BOSS_DEFEATED] = true }
			env.refs.doors.treasure.Triggered:_fire(player)
			assert.is_true(teleported(player))
		end)

		it("always lets players out of the secret rooms", function()
			local env = build()
			local a, b = makePlayer(), makePlayer()
			env.refs.doors.libraryExit.Triggered:_fire(a)
			env.refs.doors.treasureExit.Triggered:_fire(b)
			assert.is_true(teleported(a))
			assert.is_true(teleported(b))
		end)

		it("gives the library key once and reports it every time", function()
			local env = build()
			local player = makePlayer()
			env.refs.keyPrompt.Triggered:_fire(player)
			env.refs.keyPrompt.Triggered:_fire(player)

			assert.is_true(env.flags[player][env.StoryContent.FLAGS.LIBRARY_KEY])
			assert.is_true(hasNote(env, "found the library key"))
			assert.is_true(hasNote(env, "already have"))
			local items = questEvents(env, "item")
			assert.equals(2, #items)
			assert.equals("library_key", items[1].id)
		end)

		it("hides the key behind the crates (line of sight, short reach)", function()
			local env = build()
			assert.is_true(env.refs.keyPrompt.RequiresLineOfSight)
			assert.is_true(env.refs.keyPrompt.MaxActivationDistance <= 6)
		end)

		it("has three beacons that report their own tower and catch fire", function()
			local env = build()
			local player = makePlayer()
			local ids = {}
			for id, prompt in pairs(env.refs.beacons) do
				prompt.Triggered:_fire(player)
				ids[id] = true
			end
			local beacons = questEvents(env, "beacon")
			assert.equals(3, #beacons)
			for _, q in ipairs(beacons) do
				assert.is_true(ids[q.id])
			end
			for _, coals in ipairs(descendantsNamed(env.model, "BeaconCoals")) do
				assert.is_true(coals:FindFirstChildOfClass("Fire").Enabled)
			end
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Letters and safety
	-- -----------------------------------------------------------------------
	describe("letters", function()
		it("builds a spot for every letter that lives in the castle", function()
			local env = build()
			for _, anchor in ipairs({ "elevator_station", "great_hall_fireplace", "tower_top", "library_secret", "treasure_room" }) do
				assert.equals("Vector3", typeof(env.refs.letterAnchors[anchor]), anchor)
			end
		end)

		it("leaves no StoryContent letter without a home", function()
			local env = build()
			-- Built elsewhere: the Christmas card (Main), the hotel painting and the bridge (RestaurantBuilder)
			local elsewhere = { xmas_card = true, hotel_painting_f2 = true, river_bridge = true }
			for _, letter in ipairs(env.StoryContent.LETTERS) do
				local anchor = letter.anchor
				assert.is_true(elsewhere[anchor] or env.refs.letterAnchors[anchor] ~= nil, anchor)
			end
		end)
	end)

	describe("castle creatures", function()
		local function inside(p, box)
			return p.X >= box.min.X and p.X <= box.max.X and p.Y >= box.min.Y and p.Y <= box.max.Y
				and p.Z >= box.min.Z and p.Z <= box.max.Z
		end

		it("names every castle creature in Strings", function()
			local Locale = require("src.shared.Locale")
			for _, spot in ipairs(build().refs.creatureSpots) do
				assert.is_true(Locale.has(Locale.npcKey(spot.name)), spot.name)
			end
		end)

		it("lists 11 castle creatures, each inside its bounds and out of its avoid boxes", function()
			local env = build()
			local spots = env.refs.creatureSpots
			assert.equals(11, #spots)
			local keep = env.refs.floorBounds[1]
			local keepMiddle = (keep.min + keep.max) * 0.5
			local counts = {}
			for _, spot in ipairs(spots) do
				counts[spot.kind] = (counts[spot.kind] or 0) + 1
				assert.not_nil(env.Config.CREATURE_KINDS[spot.kind], spot.kind)
				assert.equals("string", type(spot.name))
				assert.is_true(inside(spot.position, spot.bounds), spot.name .. " spawns outside its bounds")
				for _, box in ipairs(spot.avoid or {}) do
					assert.is_false(inside(spot.position, box), spot.name .. " spawns inside an avoid box")
				end
				-- Courtyard roamers stay out of the keep
				if spot.bounds == env.refs.courtyard then
					local keepAvoided = false
					for _, box in ipairs(spot.avoid or {}) do
						keepAvoided = keepAvoided or inside(keepMiddle, box)
					end
					assert.is_true(keepAvoided, spot.name .. " may wander into the keep")
				end
			end
			assert.are.same({ knight = 3, ghost = 2, bat = 6 }, counts)
		end)

		it("puts no creature on the Great Hall floor, the throne floor or a tower deck", function()
			local env = build()
			local floors = env.refs.floors
			local keep = env.refs.floorBounds[1]
			for _, spot in ipairs(env.refs.creatureSpots) do
				local p = spot.position
				local inKeep = p.X >= keep.min.X and p.X <= keep.max.X and p.Z >= keep.min.Z and p.Z <= keep.max.Z
				assert.is_false(inKeep and p.Y < floors[2], spot.name .. " is in the Great Hall")
				assert.is_true(p.Y < floors[3] - 1, spot.name .. " is on the throne floor")
				assert.is_true(p.Y < floors[1] + 40, spot.name .. " is up on a tower deck")
			end
		end)

		-- The top of the floor a spot stands on: the highest castle floor below it
		local function floorUnder(env, position)
			local floor = env.refs.floors[1]
			for _, y in ipairs(env.refs.floors) do
				if y <= position.Y then
					floor = y
				end
			end
			return floor
		end

		it("gives every castle creature the id the Clear the Castle step counts", function()
			local env = build()
			local counted
			for _, step in ipairs(env.StoryContent.QUESTS) do
				if step.id == "clear_castle" then
					counted = step.trigger.id
				end
			end
			assert.is_string(counted)
			for _, spot in ipairs(env.refs.creatureSpots) do
				assert.equals(counted, spot.questId, spot.name)
			end
		end)

		it("reaches every creature's area down to its floor, so it sees players standing there", function()
			local env = build()
			for _, spot in ipairs(env.refs.creatureSpots) do
				local floor = floorUnder(env, spot.position)
				-- A standing player's root part is about 2.5-3 studs up
				assert.is_true(spot.bounds.min.Y <= floor + 1, spot.name .. "'s area starts above its floor")
			end
		end)

		it("stands every knight on its floor, legs above the slab", function()
			local env = build()
			local EnemyAI = require("src.server.modules.EnemyAI")
			local realSpawn = task.spawn
			finally(function() task.spawn = realSpawn end)
			task.spawn = function() end -- no AI loop
			local knights = 0
			for _, spot in ipairs(env.refs.creatureSpots) do
				if spot.kind == "knight" then
					knights = knights + 1
					local model = EnemyAI.spawn(spot.name, spot.position, env.Config, spot.kind,
						{ mode = "castle", bounds = spot.bounds, avoid = spot.avoid })
					local lowest = math.huge
					for _, part in ipairs(model:GetChildren()) do
						if part.ClassName == "Part" then
							lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2)
						end
					end
					local floor = floorUnder(env, spot.position)
					assert.is_true(lowest >= floor - 0.01, ("%s's feet are %.2f studs into the floor"):format(spot.name, floor - lowest))
					assert.is_true(lowest <= floor + 1, spot.name .. " spawns floating")
				end
			end
			assert.equals(3, knights)
		end)

		it("guards every castle arrival with a CreatureSafe part, and no creature spawns inside one", function()
			local env = build()
			local NpcUtil = require("src.server.modules.NpcUtil")
			local safe = game:GetService("CollectionService"):GetTagged(NpcUtil.SAFE_TAG)
			local function guarded(position, radius, label)
				for _, part in ipairs(safe) do
					if (part.Position - position).Magnitude < 0.5 then
						assert.equals(radius, part:GetAttribute("SafeRadius"), label)
						assert.equals(env.model, part.Parent, label)
						assert.is_true(part.Anchored, label)
						assert.equals(1, part.Transparency, label)
						assert.is_false(part.CanCollide, label)
						assert.is_false(part.CanQuery, label)
						assert.is_false(part.CanTouch, label)
						return
					end
				end
				error("no CreatureSafe part at the " .. label)
			end
			local C, G = env.Config.SKY_CASTLE_CENTER, env.refs.floors[1]
			local function rel(x, y, z)
				return Vector3.new(C.X + x, G + y, C.Z + z)
			end
			guarded(env.refs.gate, 20, "gate")
			guarded(rel(-30, 4, 40), 12, "Sky Portal landing")
			guarded(rel(24, 21, 0), 12, "castle lift's Library door")
			guarded(rel(-52, 1, 61), 12, "West Tower door")
			guarded(rel(52, 1, 61), 12, "East Tower door")
			guarded(rel(61, 1, -52), 12, "South Tower door")
			for _, spot in ipairs(env.refs.creatureSpots) do
				assert.is_false(NpcUtil.inSafeSpot(env.Config, spot.position), spot.name .. " spawns in a safe spot")
			end
		end)
	end)

	describe("no PvP", function()
		it("covers the castle, its bridge and the top of the Sky Elevator", function()
			local env = build()
			local ToolUtil = require("src.server.modules.ToolUtil")
			local Config = env.Config
			local e = Config.SKY_ELEVATOR_POS
			assert.is_true(ToolUtil.inSafeZone(Config, Vector3.new(0, 310, 200)))
			assert.is_true(ToolUtil.inSafeZone(Config, Vector3.new(e.X, Config.SKY_CASTLE_Y + 4, e.Z)))
			assert.is_false(ToolUtil.inSafeZone(Config, Vector3.new(0, 5, 0)))
			assert.is_false(ToolUtil.inSafeZone(Config, Vector3.new(e.X, 3, e.Z)), "the ground station is not safe")
		end)
	end)
end)
