-- SkyCastle.lua
-- The Sky Castle: a castle on a platform above the clouds, reached by the
-- glass Sky Elevator that rises from the ground behind the hotel.
--
--   • Curtain wall with a gate (and a banner with the child's name), corner
--     towers with lifts up to beacon decks, a storeroom whose doorway is
--     blocked by breakable crates (the library key is inside)
--   • The keep, three floors:
--       F1 Great Hall: the Castle Keeper, fireplace, long table with healing
--          food, the Magic Carpet Chest
--       F2 Library (secret bookshelf → hidden reading room) and Gallery
--          (block-art pictures)
--       F3 Throne room, balcony, sealed treasure room
--     A glass lift on the keep's front wall serves all three floors
--   • Ground station with the Sky Elevator; the Sky Portal shortcut next to it
--     opens after a player's first ride. A Home portal in the courtyard goes
--     back down.
--
-- The structure lives in the "SkyCastle" model. Only the storeroom crates are
-- in a "Castle" model (named "Wall"), so the bat can break them; they are
-- rebuilt after Config.CASTLE_BARRICADE_RESPAWN.
--
-- Per-player progress: the beacons and the key report quest events
-- (ToolUtil.questEvent); magic doors and the Sky Portal check the triggering
-- player's story flags. Prompt text is the same for everyone.
--
-- build() returns refs that Main hands to QuestSystem (Keeper prompt, letter
-- anchors) and that later phases use (lifts, floors, the throne room).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BuildUtil = require(Shared:WaitForChild("BuildUtil"))
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local ToolUtil = require(script.Parent.ToolUtil)
local LiftUtil = require(script.Parent.LiftUtil)
local NpcUtil = require(script.Parent.NpcUtil)

local SkyCastle = {}

local Config = nil
local GameSystems = nil
local FlyingCarpet = nil
local RemoteEvents = nil
local StoryContent = nil

-- Floor heights above the platform top, and the keep's outline (relative to
-- the platform centre; +Z is the gate side)
SkyCastle.FLOOR_Y = { 0, 20, 36 }
local ROOF_Y = 54
local KEEP = { xMin = -45, xMax = 45, zMin = -60, zMax = 5 }
local KEEP_WALL = 3
local CURTAIN = 68 -- curtain wall centre line (±)
local CURTAIN_H = 20

local STONE = Color3.fromRGB(180, 175, 190)
local DARK_STONE = Color3.fromRGB(110, 105, 120)
local WOOD = Color3.fromRGB(125, 85, 50)
local GOLD = Color3.fromRGB(255, 205, 80)
local ROYAL_RED = Color3.fromRGB(170, 30, 50)
local PURPLE = Color3.fromRGB(110, 70, 170)
local WHITE = Color3.fromRGB(255, 255, 255)

local PAD_COOLDOWN = 2 -- seconds between portal uses per player
local HINT_COOLDOWN = 3 -- seconds between "locked" toasts per player
local CHEST_COOLDOWN_KEY = "carpet_chest" -- GameSystems saved cooldown (never rename)
local STATION_VISIT_COOLDOWN = 5 -- seconds between "found the Sky Elevator" events per player
local padCooldowns = {} -- [UserId] = os.clock()
local hintCooldowns = {} -- [UserId] = os.clock()

-- Door sides: outward direction, the "right" seen from inside, and the face
-- pointing that way
local DIRS = {
	north = { dir = Vector3.new(0, 0, 1), right = Vector3.new(-1, 0, 0) },
	south = { dir = Vector3.new(0, 0, -1), right = Vector3.new(1, 0, 0) },
	east = { dir = Vector3.new(1, 0, 0), right = Vector3.new(0, 0, 1) },
	west = { dir = Vector3.new(-1, 0, 0), right = Vector3.new(0, 0, -1) },
}

local centre = nil -- platform centre (world)
local platformTop = nil -- world Y of the platform's top surface

-- World position from platform-relative coordinates (x, z from the centre, y up from the top)
local function onPlatform(x, y, z)
	return Vector3.new(centre.X + x, platformTop + y, centre.Z + z)
end

local function absVec(v)
	return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

local function faceOf(normal)
	if normal.X > 0.5 then
		return Enum.NormalId.Right
	elseif normal.X < -0.5 then
		return Enum.NormalId.Left
	elseif normal.Z > 0.5 then
		return Enum.NormalId.Back
	end
	return Enum.NormalId.Front
end

local function box(parent, name, size, position, color, material, extra)
	local props = {
		Name = name,
		Size = size,
		Position = position,
		Color = color or STONE,
		Material = material or Enum.Material.Slate,
		Parent = parent,
	}
	for k, v in pairs(extra or {}) do
		props[k] = v
	end
	return BuildUtil.makePart(props)
end

local function decor(parent, name, size, position, color, material, extra)
	extra = extra or {}
	extra.decor = true
	return box(parent, name, size, position, color, material, extra)
end

local function notify(player, key, params)
	ToolUtil.notify(RemoteEvents, player, key, params)
end

-- A "this is locked" toast (a Strings key), at most every HINT_COOLDOWN
-- seconds per player
local function hint(player, key)
	if not ToolUtil.onCooldown(hintCooldowns, player.UserId, HINT_COOLDOWN) then
		notify(player, key)
	end
end

-- -------------------------------------------------------------------------
-- Walls
-- -------------------------------------------------------------------------

-- A wall, in platform-relative studs. wall = {
--   axis = "x" (runs along X, at z = at) or "z" (runs along Z, at x = at),
--   from, to = where it starts and ends along that axis,
--   bottom, top = its height span,
--   openings? = sorted list of { from, to, top, sill } along the wall:
--               doorways (no sill), or windows when sill > 0 (glass pane),
--   thickness? (default KEEP_WALL), name? (default "CastleWall") }
local function buildWall(parent, wall)
	local axis, c, a, b, y0, y1 = wall.axis, wall.at, wall.from, wall.to, wall.bottom, wall.top
	local openings = wall.openings
	local thickness = wall.thickness or KEEP_WALL
	local name = wall.name or "CastleWall"
	local function piece(from, to, bottom, top, color, material, extra)
		if to - from < 0.05 or top - bottom < 0.05 then
			return
		end
		local mid, midY = (from + to) / 2, (bottom + top) / 2
		local size, pos
		if axis == "x" then
			size = Vector3.new(to - from, top - bottom, thickness)
			pos = onPlatform(mid, midY, c)
		else
			size = Vector3.new(thickness, top - bottom, to - from)
			pos = onPlatform(c, midY, mid)
		end
		if extra then
			box(parent, "WindowGlass", size, pos, color, material, extra)
		else
			box(parent, name, size, pos, nil, nil, { surface = Config.SURFACES.castleWall })
		end
	end
	local cursor = a
	for _, o in ipairs(openings or {}) do
		local sill = o[4] or 0
		piece(cursor, o[1], y0, y1)
		piece(o[1], o[2], y0, y0 + sill)
		piece(o[1], o[2], y0 + o[3], y1)
		if sill > 0 then
			piece(o[1], o[2], y0 + sill, y0 + o[3], Color3.fromRGB(170, 210, 255), Enum.Material.Glass, {
				Transparency = 0.55,
				CanQuery = false,
			})
		end
		cursor = o[2]
	end
	piece(cursor, b, y0, y1)
end

-- Battlements: 2-stud merlons every 4 studs along the top of a wall (decor).
-- wall is a buildWall table (axis, at, from, to, top, thickness).
local function merlons(parent, wall)
	local axis, c, y, thickness = wall.axis, wall.at, wall.top, wall.thickness or KEEP_WALL
	local count = math.floor((wall.to - wall.from) / 4)
	for i = 0, count - 1 do
		local m = wall.from + 2 + i * 4
		local size = axis == "x" and Vector3.new(2, 2, thickness) or Vector3.new(thickness, 2, 2)
		local pos = axis == "x" and onPlatform(m, y + 1, c) or onPlatform(c, y + 1, m)
		decor(parent, "Merlon", size, pos, nil, nil, { surface = Config.SURFACES.castleWall })
	end
end

-- Four walls round a rectangle centred on (x, z), their centre lines half
-- studs out: the north/south walls (along X) run the full width, the east/west
-- walls fit between them. ring = { x?, z? (default 0), half, bottom, top,
-- thickness, name, openings? = { north = …, south = …, east = …, west = … }
-- (buildWall openings for that side), battlements? }
local function buildRing(parent, ring)
	local x, z, half, t = ring.x or 0, ring.z or 0, ring.half, ring.thickness
	local openings = ring.openings or {}
	local walls = {
		{ axis = "x", at = z + half, from = x - half - t / 2, to = x + half + t / 2, openings = openings.north },
		{ axis = "x", at = z - half, from = x - half - t / 2, to = x + half + t / 2, openings = openings.south },
		{ axis = "z", at = x + half, from = z - half + t / 2, to = z + half - t / 2, openings = openings.east },
		{ axis = "z", at = x - half, from = z - half + t / 2, to = z + half - t / 2, openings = openings.west },
	}
	for _, wall in ipairs(walls) do
		wall.bottom, wall.top, wall.thickness, wall.name = ring.bottom, ring.top, t, ring.name
		buildWall(parent, wall)
		if ring.battlements then
			merlons(parent, wall)
		end
	end
end

-- -------------------------------------------------------------------------
-- Platform, curtain wall, gate, bridge
-- -------------------------------------------------------------------------
local function buildPlatform(parent)
	box(
		parent,
		"SkyFloor",
		Vector3.new(160, 4, 160),
		Vector3.new(centre.X, Config.SKY_CASTLE_Y, centre.Z),
		nil,
		nil,
		{ surface = Config.SURFACES.castlePlatform }
	)
	-- Clouds hugging the underside
	for i = 0, 11 do
		local angle = i * math.pi / 6
		BuildUtil.makePart({
			Name = "Cloud",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(36, 36, 36),
			Position = Vector3.new(
				centre.X + math.cos(angle) * 70,
				Config.SKY_CASTLE_Y - 12,
				centre.Z + math.sin(angle) * 70
			),
			Color = Color3.fromRGB(245, 245, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.15,
			decor = true,
			Parent = parent,
		})
	end
	-- Railing round the edge, open where the bridge meets it
	buildRing(parent, {
		half = 79.5,
		bottom = 0,
		top = 3,
		thickness = 1,
		name = "Railing",
		openings = { north = { { -8, 8, 3 } } },
	})
end

local function buildCurtainWall(parent)
	buildRing(parent, {
		half = CURTAIN,
		bottom = 0,
		top = CURTAIN_H,
		thickness = 4,
		name = "CurtainWall",
		openings = { north = { { -8, 8, 14 } } },
		battlements = true,
	})

	-- Gate turrets
	for _, x in ipairs({ -12, 12 }) do
		box(parent, "GateTurret", Vector3.new(8, 28, 8), onPlatform(x, 14, CURTAIN), STONE)
		box(
			parent,
			"GateTurretRoof",
			Vector3.new(9, 1, 9),
			onPlatform(x, 28.5, CURTAIN),
			ROYAL_RED,
			Enum.Material.SmoothPlastic
		)
		decor(
			parent,
			"GateLantern",
			Vector3.new(1, 1, 1),
			onPlatform(x * 0.75, 12, CURTAIN + 2.6),
			GOLD,
			Enum.Material.Neon
		)
	end

	-- The banner over the gate, outside and inside
	local outside = decor(
		parent,
		"GateBanner",
		Vector3.new(22, 5, 0.4),
		onPlatform(0, 17, CURTAIN + 2.3),
		ROYAL_RED,
		Enum.Material.Fabric
	)
	BuildUtil.addLabel(outside, Enum.NormalId.Back, { key = "label.gate_banner" }, GOLD, Enum.Font.FredokaOne)
	local inside = decor(
		parent,
		"GateBannerInside",
		Vector3.new(22, 5, 0.4),
		onPlatform(0, 17, CURTAIN - 2.3),
		ROYAL_RED,
		Enum.Material.Fabric
	)
	BuildUtil.addLabel(inside, Enum.NormalId.Front, { key = "label.gate_welcome" }, GOLD, Enum.Font.FredokaOne)
	for _, y in ipairs({ 14.3, 19.7 }) do
		decor(
			parent,
			"BannerTrim",
			Vector3.new(23, 0.4, 0.5),
			onPlatform(0, y, CURTAIN + 2.3),
			GOLD,
			Enum.Material.Neon
		)
	end
end

-- From the platform edge out to the Sky Elevator's top stop
local function buildBridge(parent)
	local elevator = Config.SKY_ELEVATOR_POS
	local fromZ = centre.Z + 80
	local toZ = elevator.Z - 6.5 -- just short of the elevator cab
	if toZ <= fromZ then
		return
	end
	local midZ = (fromZ + toZ) / 2
	local length = toZ - fromZ
	box(
		parent,
		"SkyBridge",
		Vector3.new(16, 2, length),
		Vector3.new(elevator.X, platformTop - 1, midZ),
		WOOD,
		Enum.Material.WoodPlanks
	)
	for _, side in ipairs({ -8.5, 8.5 }) do
		box(
			parent,
			"BridgeRail",
			Vector3.new(1, 3.5, length),
			Vector3.new(elevator.X + side, platformTop + 1.75, midZ),
			WOOD,
			Enum.Material.Wood
		)
	end
end

-- -------------------------------------------------------------------------
-- Keep shell: walls, floors, roof
-- -------------------------------------------------------------------------
local function buildKeepShell(parent)
	local north, south = KEEP.zMax - KEEP_WALL / 2, KEEP.zMin + KEEP_WALL / 2
	local east, west = KEEP.xMax - KEEP_WALL / 2, KEEP.xMin + KEEP_WALL / 2
	local f2, f3 = SkyCastle.FLOOR_Y[2], SkyCastle.FLOOR_Y[3]
	local lift = { 19, 29, 9 } -- the castle lift's doorway, every floor

	-- North (front) wall
	buildWall(parent, {
		axis = "x",
		at = north,
		from = KEEP.xMin,
		to = KEEP.xMax,
		bottom = 0,
		top = f2,
		openings = {
			{ -32, -24, 15, 6 },
			{ -7, 7, 14 },
			{ 19, 29, 10 },
		},
	})
	buildWall(parent, {
		axis = "x",
		at = north,
		from = KEEP.xMin,
		to = KEEP.xMax,
		bottom = f2,
		top = f3,
		openings = {
			{ -30, -22, 12, 4 },
			{ -8, 0, 12, 4 },
			lift,
		},
	})
	buildWall(parent, {
		axis = "x",
		at = north,
		from = KEEP.xMin,
		to = KEEP.xMax,
		bottom = f3,
		top = ROOF_Y,
		openings = {
			{ -22, -14, 10 },
			{ -4, 4, 14, 4 },
			lift,
		},
	})
	-- South wall
	buildWall(parent, {
		axis = "x",
		at = south,
		from = KEEP.xMin,
		to = KEEP.xMax,
		bottom = 0,
		top = f2,
		openings = { { 20, 28, 15, 6 } },
	})
	buildWall(parent, {
		axis = "x",
		at = south,
		from = KEEP.xMin,
		to = KEEP.xMax,
		bottom = f2,
		top = f3,
		openings = { { -34, -26, 12, 4 }, { 30, 38, 12, 4 } },
	})
	buildWall(parent, {
		axis = "x",
		at = south,
		from = KEEP.xMin,
		to = KEEP.xMax,
		bottom = f3,
		top = ROOF_Y,
		openings = { { -34, -26, 14, 4 }, { 26, 34, 14, 4 } },
	})
	-- East and west walls (the gallery's east wall has pictures, no windows)
	local sideWindows = { { -45, -37, 15, 6 }, { -20, -12, 15, 6 } }
	local upperWindows = { { -45, -37, 14, 4 }, { -20, -12, 14, 4 } }
	local inner = { KEEP.zMin + KEEP_WALL, KEEP.zMax - KEEP_WALL }
	buildWall(
		parent,
		{ axis = "z", at = east, from = inner[1], to = inner[2], bottom = 0, top = f2, openings = sideWindows }
	)
	buildWall(parent, { axis = "z", at = east, from = inner[1], to = inner[2], bottom = f2, top = f3 })
	buildWall(
		parent,
		{ axis = "z", at = east, from = inner[1], to = inner[2], bottom = f3, top = ROOF_Y, openings = upperWindows }
	)
	buildWall(
		parent,
		{ axis = "z", at = west, from = inner[1], to = inner[2], bottom = 0, top = f2, openings = sideWindows }
	)
	buildWall(parent, {
		axis = "z",
		at = west,
		from = inner[1],
		to = inner[2],
		bottom = f2,
		top = f3,
		openings = { { -50, -44, 12, 4 }, { -8, -2, 12, 4 } },
	})
	buildWall(
		parent,
		{ axis = "z", at = west, from = inner[1], to = inner[2], bottom = f3, top = ROOF_Y, openings = upperWindows }
	)

	-- Floors and roof
	local innerSize = Vector3.new(KEEP.xMax - KEEP.xMin - 2 * KEEP_WALL, 2, KEEP.zMax - KEEP.zMin - 2 * KEEP_WALL)
	local midZ = (KEEP.zMin + KEEP.zMax) / 2
	local S = Config.SURFACES
	box(parent, "KeepFloor_F2", innerSize, onPlatform(0, f2 - 1, midZ), nil, nil, { surface = S.castleFloor2 })
	box(parent, "KeepFloor_F3", innerSize, onPlatform(0, f3 - 1, midZ), nil, nil, { surface = S.castleFloor3 })
	box(
		parent,
		"KeepRoof",
		Vector3.new(KEEP.xMax - KEEP.xMin, 2, KEEP.zMax - KEEP.zMin),
		onPlatform(0, ROOF_Y - 1, midZ),
		nil,
		nil,
		{ surface = S.castleRoof }
	)
	merlons(parent, { axis = "x", at = north, from = KEEP.xMin, to = KEEP.xMax, top = ROOF_Y, thickness = KEEP_WALL })
	merlons(parent, { axis = "x", at = south, from = KEEP.xMin, to = KEEP.xMax, top = ROOF_Y, thickness = KEEP_WALL })
	merlons(parent, { axis = "z", at = east, from = KEEP.zMin, to = KEEP.zMax, top = ROOF_Y, thickness = KEEP_WALL })
	merlons(parent, { axis = "z", at = west, from = KEEP.zMin, to = KEEP.zMax, top = ROOF_Y, thickness = KEEP_WALL })
	-- A flag on the roof
	box(parent, "FlagPole", Vector3.new(0.6, 14, 0.6), onPlatform(0, ROOF_Y + 7, midZ), WOOD, Enum.Material.Wood)
	decor(parent, "Flag", Vector3.new(6, 4, 0.2), onPlatform(3.3, ROOF_Y + 12, midZ), ROYAL_RED, Enum.Material.Fabric)

	-- F2: library | gallery divider, with a doorway
	buildWall(parent, {
		axis = "z",
		at = 0,
		from = inner[1],
		to = inner[2],
		bottom = f2,
		top = f3,
		openings = { { -32, -22, 10 } },
		thickness = 2,
	})
end

-- -------------------------------------------------------------------------
-- Great Hall (F1)
-- -------------------------------------------------------------------------
local function buildHealingFood(parent, def)
	local pedestal =
		box(parent, "FoodPlate", Vector3.new(2, 0.3, 2), def.pos - Vector3.new(0, 1.05, 0), GOLD, Enum.Material.Metal)
	pedestal.CanCollide = false
	local foodPart = BuildUtil.makePart({
		Name = "HealingFood_" .. def.name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.8, 1.8, 1.8),
		Position = def.pos,
		Color = def.color,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.25,
		CastShadow = false,
		CanCollide = false,
		Parent = parent,
	})
	local glow = decor(
		parent,
		"FoodGlow",
		Vector3.new(0.5, 0.5, 0.5),
		def.pos + Vector3.new(0, 1.5, 0),
		Color3.fromRGB(90, 255, 120),
		Enum.Material.Neon
	)

	local pp = BuildUtil.makePrompt(foodPart, {
		Name = "EatPrompt",
		actionKey = "prompt.eat",
		objectKey = "prompt.healing_food",
		params = { food = Locale.ref("food." .. def.name), hp = def.heal },
		MaxActivationDistance = 7,
	})

	-- Two players can trigger in the same frame: only the first one eats
	local eaten = false
	pp.Triggered:Connect(function(player)
		if eaten then
			return
		end
		eaten = true
		pp.Enabled = false
		foodPart.Transparency = 0.9
		glow.Transparency = 0.9

		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = math.min(humanoid.Health + def.heal, humanoid.MaxHealth)
		end

		task.delay(Config.SKY_CASTLE_FOOD_RESPAWN, function()
			if foodPart.Parent then
				foodPart.Transparency = 0
				glow.Transparency = 0
				pp.Enabled = true
				eaten = false
			end
		end)
	end)
end

-- Awards bonus Money and a (daytime) Flying Carpet, per-player cooldown
local function buildChest(parent, position)
	local body = box(
		parent,
		"MagicCarpetChest",
		Vector3.new(3, 2.5, 2),
		position,
		Color3.fromRGB(110, 70, 40),
		Enum.Material.Wood
	)
	local lid =
		box(parent, "ChestLid", Vector3.new(3.1, 0.5, 2.1), position + Vector3.new(0, 1.5, 0), GOLD, Enum.Material.Wood)
	lid.CanCollide = false

	local pp = BuildUtil.makePrompt(body, {
		Name = "ChestPrompt",
		actionKey = "prompt.open",
		objectKey = "prompt.carpet_chest",
		MaxActivationDistance = 8,
	})
	pp.Triggered:Connect(function(player)
		-- A reward cooldown is saved with the player, so rejoining doesn't reset it
		if not GameSystems.isDataReady(player) then
			notify(player, "notify.loading")
			return
		end
		local ready, left = GameSystems.tryStartCooldown(player, CHEST_COOLDOWN_KEY, Config.SKY_CASTLE_CHEST_COOLDOWN)
		if not ready then
			notify(player, "notify.chest_wait", { s = math.ceil(left) })
			return
		end

		GameSystems.addMoney(player, Config.SKY_CASTLE_CHEST_REWARD)
		-- Independent of the night carpet; works during daytime. One per player.
		local gotCarpet = FlyingCarpet.giveCarpet(player, false)
		notify(
			player,
			gotCarpet and "notify.chest_reward_carpet" or "notify.chest_reward",
			{ money = Config.SKY_CASTLE_CHEST_REWARD }
		)

		local flash = Instance.new("PointLight")
		flash.Color = Color3.fromRGB(255, 220, 50)
		flash.Brightness = 6
		flash.Range = 18
		flash.Parent = body
		task.delay(1.5, function()
			if flash.Parent then
				flash:Destroy()
			end
		end)
	end)
end

-- The Castle Keeper: built from plain parts (no Humanoid, so nothing can
-- damage him). Faces +Z, towards the hall's door.
local function buildKeeper(parent, feet)
	local model = Instance.new("Model")
	model.Name = "CastleKeeper"
	model.Parent = parent
	local function p(name, size, offset, color, material, extra)
		return box(model, name, size, feet + offset, color, material or Enum.Material.SmoothPlastic, extra)
	end
	p("Robe", Vector3.new(3, 4.6, 2), Vector3.new(0, 2.3, 0), PURPLE, Enum.Material.Fabric)
	p("Belt", Vector3.new(3.1, 0.4, 2.1), Vector3.new(0, 3, 0), GOLD)
	p("ArmLeft", Vector3.new(1, 3, 1), Vector3.new(-2, 3, 0), PURPLE, Enum.Material.Fabric)
	p("ArmRight", Vector3.new(1, 3, 1), Vector3.new(2, 3, 0), PURPLE, Enum.Material.Fabric)
	local head = p("Head", Vector3.new(2, 2, 2), Vector3.new(0, 5.6, 0), Color3.fromRGB(255, 210, 175))
	p("Beard", Vector3.new(1.8, 2.2, 0.6), Vector3.new(0, 4.6, 1.1), WHITE)
	for _, x in ipairs({ -0.45, 0.45 }) do
		p("Eye", Vector3.new(0.3, 0.3, 0.1), Vector3.new(x, 6, 1.02), Color3.fromRGB(30, 30, 50), nil, { decor = true })
	end
	p("HatBrim", Vector3.new(3, 0.3, 3), Vector3.new(0, 6.75, 0), PURPLE)
	p("HatMiddle", Vector3.new(2, 1.2, 2), Vector3.new(0, 7.5, 0), PURPLE)
	p("HatTop", Vector3.new(1.1, 1.2, 1.1), Vector3.new(0, 8.7, 0), PURPLE)
	p("HatStar", Vector3.new(0.6, 0.6, 0.6), Vector3.new(0, 9.5, 0), GOLD, Enum.Material.Neon, { decor = true })
	p("Staff", Vector3.new(0.4, 7.4, 0.4), Vector3.new(2.8, 3.7, 0.4), WOOD, Enum.Material.Wood)
	p(
		"StaffGem",
		Vector3.new(0.9, 0.9, 0.9),
		Vector3.new(2.8, 7.7, 0.4),
		Color3.fromRGB(120, 220, 255),
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Ball, decor = true }
	)

	local tag = Instance.new("BillboardGui")
	tag.Name = "NameTag"
	tag.Size = UDim2.new(0, 170, 0, 30)
	tag.StudsOffset = Vector3.new(0, 4.4, 0)
	tag.MaxDistance = 60
	tag.Parent = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = GOLD
	label.TextStrokeTransparency = 0.3
	LocaleStamp.stamp(label, "label.keeper")
	label.Parent = tag

	local talk = BuildUtil.makePrompt(head, {
		Name = "TalkPrompt",
		actionKey = "prompt.talk",
		objectKey = "prompt.keeper",
		MaxActivationDistance = 10,
	})
	return model, talk
end

local function buildGreatHall(parent)
	-- Red carpet from the door to the table
	decor(parent, "HallCarpet", Vector3.new(6, 0.1, 50), onPlatform(0, 0.05, -24), ROYAL_RED, Enum.Material.Fabric)
	-- Long table and benches
	box(parent, "LongTable", Vector3.new(34, 0.6, 6), onPlatform(-3, 3, -28), WOOD, Enum.Material.Wood)
	for _, x in ipairs({ -18, 12 }) do
		for _, z in ipairs({ -30.5, -25.5 }) do
			box(parent, "TableLeg", Vector3.new(0.8, 2.7, 0.8), onPlatform(x, 1.35, z), WOOD, Enum.Material.Wood)
		end
	end
	for _, z in ipairs({ -32.5, -23.5 }) do
		box(parent, "Bench", Vector3.new(30, 1, 2), onPlatform(-3, 1.5, z), WOOD, Enum.Material.Wood)
	end
	local heal = Config.SKY_CASTLE_FOOD_HEAL
	local foods = {
		{ name = "Sky Apple", color = Color3.fromRGB(230, 40, 50), heal = heal[1], x = -14 },
		{ name = "Star Berry", color = Color3.fromRGB(160, 70, 230), heal = heal[2], x = -3 },
		{ name = "Cloud Cake", color = WHITE, heal = heal[3], x = 8 },
	}
	for _, food in ipairs(foods) do
		food.pos = onPlatform(food.x, 4.4, -28)
		buildHealingFood(parent, food)
	end

	-- Fireplace on the south wall
	local fz = KEEP.zMin + KEEP_WALL -- inner face of the south wall
	box(parent, "Hearth", Vector3.new(14, 1, 5), onPlatform(-20, 0.5, fz + 2.5), DARK_STONE, Enum.Material.Brick)
	box(
		parent,
		"Firebox",
		Vector3.new(10, 9, 1),
		onPlatform(-20, 5.5, fz + 0.5),
		Color3.fromRGB(30, 25, 25),
		Enum.Material.Slate
	)
	for _, x in ipairs({ -26, -14 }) do
		box(parent, "FireplaceColumn", Vector3.new(2, 10, 3), onPlatform(x, 5, fz + 1.5), STONE, Enum.Material.Brick)
	end
	box(parent, "Mantel", Vector3.new(16, 1, 4), onPlatform(-20, 10.5, fz + 2), WOOD, Enum.Material.Wood)
	box(parent, "Chimney", Vector3.new(12, 9, 2), onPlatform(-20, 15.5, fz + 1), STONE, Enum.Material.Brick)
	local logs = decor(
		parent,
		"Hearthfire",
		Vector3.new(6, 1, 2),
		onPlatform(-20, 1.5, fz + 2),
		Color3.fromRGB(255, 120, 30),
		Enum.Material.Neon
	)
	local fire = Instance.new("Fire")
	fire.Heat = 6
	fire.Size = 6
	fire.Parent = logs
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 160, 80)
	glow.Brightness = 2
	glow.Range = 24
	glow.Parent = logs

	-- Banners along the side walls
	for _, x in ipairs({ KEEP.xMin + KEEP_WALL + 0.2, KEEP.xMax - KEEP_WALL - 0.2 }) do
		for _, z in ipairs({ -50, -28 }) do
			decor(parent, "HallBanner", Vector3.new(0.2, 9, 4), onPlatform(x, 11, z), ROYAL_RED, Enum.Material.Fabric)
			decor(
				parent,
				"HallBannerTrim",
				Vector3.new(0.3, 0.5, 4.2),
				onPlatform(x, 15.2, z),
				GOLD,
				Enum.Material.Neon
			)
		end
	end

	buildChest(parent, onPlatform(-36, 1.25, -50))
	local _, talk = buildKeeper(parent, onPlatform(-10, 0, -8))

	return {
		keeperPrompt = talk,
		fireplace = onPlatform(-24, 11.6, fz + 2), -- on the mantel
	}
end

-- -------------------------------------------------------------------------
-- Magic doors and portals
-- -------------------------------------------------------------------------

-- A door that teleports players who have opts.flag (any player when nil);
-- everyone else gets the toast opts.lockedKey. Prompt text: opts.actionKey /
-- opts.objectKey (Strings keys).
local function buildMagicDoor(parent, opts)
	local door =
		box(parent, opts.name, opts.size, opts.position, opts.color or WOOD, opts.material or Enum.Material.Wood)
	local pp = BuildUtil.makePrompt(door, {
		Name = "DoorPrompt",
		actionKey = opts.actionKey,
		objectKey = opts.objectKey,
		HoldDuration = 0.3,
		MaxActivationDistance = 8,
	})
	pp.Triggered:Connect(function(player)
		if opts.flag and not GameSystems.hasStoryFlag(player, opts.flag) then
			hint(player, opts.lockedKey)
			return
		end
		if ToolUtil.teleport(player, CFrame.new(opts.destination)) and opts.visitId then
			ToolUtil.questEvent(RemoteEvents, player, "visit", opts.visitId)
		end
	end)
	return pp
end

-- A portal pad: stepping on it teleports to opts.destination. opts = { name,
-- position, labelKey, destination, gateFlag?, lockedKey? }: with gateFlag,
-- only players who have that story flag go through; the rest get lockedKey.
local function buildPortal(parent, opts)
	local gateFlag, lockedKey, destination = opts.gateFlag, opts.lockedKey, opts.destination
	local pad =
		box(parent, opts.name, Vector3.new(8, 1, 8), opts.position, Color3.fromRGB(170, 90, 255), Enum.Material.Neon)
	BuildUtil.addLabel(pad, Enum.NormalId.Top, { key = opts.labelKey }, WHITE)
	pad.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		if gateFlag and not GameSystems.hasStoryFlag(player, gateFlag) then
			hint(player, lockedKey)
			return
		end
		if ToolUtil.onCooldown(padCooldowns, player.UserId, PAD_COOLDOWN) then
			return
		end
		ToolUtil.teleport(player, CFrame.new(destination))
	end)
	return pad
end

-- -------------------------------------------------------------------------
-- Library, secret reading room and gallery (F2)
-- -------------------------------------------------------------------------
local BOOK_COLORS = {
	Color3.fromRGB(170, 40, 50),
	Color3.fromRGB(40, 90, 170),
	Color3.fromRGB(50, 140, 70),
	Color3.fromRGB(200, 150, 40),
	Color3.fromRGB(110, 60, 140),
}

local function buildBookshelf(parent, position, along, width, facing)
	-- along: the shelf's long axis; facing: out of the wall into the room
	local size = absVec(along) * width + Vector3.new(0, 11, 0) + absVec(facing) * 2
	box(parent, "Bookshelf", size, position, WOOD, Enum.Material.Wood)
	for row = 0, 3 do
		local books = absVec(along) * (width - 1) + Vector3.new(0, 1.8, 0) + absVec(facing) * 0.3
		local pos = position + facing * 1.1 + Vector3.new(0, -4 + row * 2.6, 0)
		decor(parent, "Books", books, pos, BOOK_COLORS[(row % #BOOK_COLORS) + 1], Enum.Material.SmoothPlastic)
	end
end

-- Hangs StoryContent.PIXEL_ART[artName] centred at centrePos on a wall.
-- normal points out of the wall into the room; right is the viewer's right.
-- captionKey: a Strings key or story path for the plaque
local function hangPicture(parent, artName, centrePos, normal, right, px, captionKey)
	local art = StoryContent.PIXEL_ART[artName]
	local cols, rows = #art.rows[1], #art.rows
	local w, h = cols * px, rows * px
	decor(
		parent,
		"PictureFrame",
		absVec(right) * (w + 1.2) + Vector3.new(0, h + 1.2, 0) + absVec(normal) * 0.2,
		centrePos + normal * 0.1,
		GOLD,
		Enum.Material.Metal
	)
	BuildUtil.buildPixelArt({
		rows = art.rows,
		palette = art.palette,
		origin = centrePos + normal * 0.35 + right * (-(cols - 1) * px / 2) + Vector3.new(0, (rows - 1) * px / 2, 0),
		pixelSize = px,
		depth = 0.3,
		right = right,
		up = Vector3.new(0, 1, 0),
		name = "Picture_" .. artName,
		parent = parent,
		decor = true,
	})
	local plaque = decor(
		parent,
		"Plaque",
		absVec(right) * math.max(w, 7) + Vector3.new(0, 1.2, 0) + absVec(normal) * 0.2,
		centrePos + normal * 0.1 - Vector3.new(0, h / 2 + 1.6, 0),
		Color3.fromRGB(60, 40, 30),
		Enum.Material.Wood
	)
	BuildUtil.addLabel(plaque, faceOf(normal), { key = captionKey }, GOLD)
end

local function buildLibraryAndGallery(parent)
	local fy = SkyCastle.FLOOR_Y[2]
	local southInner = KEEP.zMin + KEEP_WALL
	local northInner = KEEP.zMax - KEEP_WALL
	local westInner = KEEP.xMin + KEEP_WALL
	local eastInner = KEEP.xMax - KEEP_WALL
	local X = Vector3.new(1, 0, 0)

	-- Library (west half)
	for _, x in ipairs({ -36, -24, -12 }) do
		buildBookshelf(parent, onPlatform(x, fy + 5.5, southInner + 1), X, 10, Vector3.new(0, 0, 1))
	end
	for _, x in ipairs({ -37.5, -15 }) do
		buildBookshelf(parent, onPlatform(x, fy + 5.5, northInner - 1), X, 9, Vector3.new(0, 0, -1))
	end
	box(parent, "ReadingTable", Vector3.new(8, 0.6, 5), onPlatform(-22, fy + 2.8, -27), WOOD, Enum.Material.Wood)
	box(
		parent,
		"ReadingTableBase",
		Vector3.new(1.5, 2.5, 1.5),
		onPlatform(-22, fy + 1.25, -27),
		WOOD,
		Enum.Material.Wood
	)
	decor(
		parent,
		"Rug",
		Vector3.new(16, 0.1, 12),
		onPlatform(-22, fy + 0.05, -27),
		Color3.fromRGB(120, 40, 90),
		Enum.Material.Fabric
	)

	-- The glowing bookshelf on the west wall opens with the library key
	local roomCentre = onPlatform(-52.5, fy, -27)
	local bookshelfDoor = buildMagicDoor(parent, {
		name = "SecretBookshelf",
		size = Vector3.new(2, 11, 10),
		position = onPlatform(westInner + 1, fy + 5.5, -27),
		actionKey = "prompt.use_library_key",
		objectKey = "prompt.strange_bookshelf",
		flag = StoryContent.FLAGS.LIBRARY_KEY,
		lockedKey = "notify.bookshelf_locked",
		destination = roomCentre + Vector3.new(3, 3.5, 0),
		visitId = "library_secret",
	})
	for row = 0, 3 do
		decor(
			parent,
			"MagicBooks",
			Vector3.new(0.3, 1.8, 9),
			onPlatform(westInner + 2.15, fy + 1.5 + row * 2.6, -27),
			Color3.fromRGB(190, 120, 255),
			Enum.Material.Neon
		)
	end

	-- Hidden reading room, an annex outside the west wall
	local ax0, ax1, az0, az1 = -60, KEEP.xMin, -37, -17
	box(
		parent,
		"SecretRoomFloor",
		Vector3.new(ax1 - ax0, 2, az1 - az0),
		onPlatform((ax0 + ax1) / 2, fy - 1, -27),
		WOOD,
		Enum.Material.WoodPlanks
	)
	buildWall(parent, {
		axis = "z",
		at = ax0 + 0.5,
		from = az0,
		to = az1,
		bottom = fy,
		top = fy + 12,
		openings = { { -31, -23, 9, 3 } },
		thickness = 1,
	})
	buildWall(parent, { axis = "x", at = az0 + 0.5, from = ax0, to = ax1, bottom = fy, top = fy + 12, thickness = 1 })
	buildWall(parent, { axis = "x", at = az1 - 0.5, from = ax0, to = ax1, bottom = fy, top = fy + 12, thickness = 1 })
	box(
		parent,
		"SecretRoomRoof",
		Vector3.new(ax1 - ax0 + 1, 1, az1 - az0 + 1),
		onPlatform((ax0 + ax1) / 2, fy + 12.5, -27),
		ROYAL_RED,
		Enum.Material.SmoothPlastic
	)
	for _, z in ipairs({ az0 + 3, az1 - 3 }) do
		box(parent, "AnnexPillar", Vector3.new(2, fy - 2, 2), onPlatform(ax0 + 3, (fy - 2) / 2, z), STONE)
	end
	decor(
		parent,
		"SecretRug",
		Vector3.new(10, 0.1, 14),
		roomCentre + Vector3.new(0, 0.05, 0),
		Color3.fromRGB(200, 150, 60),
		Enum.Material.Fabric
	)
	box(parent, "Armchair", Vector3.new(4, 2, 4), roomCentre + Vector3.new(-3, 1, 5), ROYAL_RED, Enum.Material.Fabric)
	box(
		parent,
		"ArmchairBack",
		Vector3.new(1, 4, 4),
		roomCentre + Vector3.new(-4.5, 3, 5),
		ROYAL_RED,
		Enum.Material.Fabric
	)
	box(parent, "LetterTable", Vector3.new(3, 2.4, 3), roomCentre + Vector3.new(-3, 1.2, 0), WOOD, Enum.Material.Wood)
	local candle = decor(
		parent,
		"Candle",
		Vector3.new(0.4, 1, 0.4),
		roomCentre + Vector3.new(-3, 2.9, 1),
		Color3.fromRGB(255, 240, 200),
		Enum.Material.Neon
	)
	local candleLight = Instance.new("PointLight")
	candleLight.Color = Color3.fromRGB(255, 200, 120)
	candleLight.Range = 14
	candleLight.Parent = candle
	local secretExit = buildMagicDoor(parent, {
		name = "SecretRoomExit",
		size = Vector3.new(0.6, 9, 5),
		position = onPlatform(KEEP.xMin - 0.3, fy + 4.5, -27),
		actionKey = "prompt.go_back",
		objectKey = "prompt.library",
		destination = onPlatform(westInner + 6, fy + 3.5, -27),
	})

	-- Gallery (east half)
	hangPicture(
		parent,
		"pip",
		onPlatform(eastInner, fy + 9, -40),
		Vector3.new(-1, 0, 0),
		Vector3.new(0, 0, 1),
		0.8,
		"story.PIP_TITLE"
	)
	hangPicture(
		parent,
		"heart",
		onPlatform(eastInner, fy + 9, -15),
		Vector3.new(-1, 0, 0),
		Vector3.new(0, 0, 1),
		1,
		"label.heart_for"
	)
	hangPicture(
		parent,
		"rainbow",
		onPlatform(20, fy + 9, southInner),
		Vector3.new(0, 0, 1),
		Vector3.new(1, 0, 0),
		0.8,
		"label.rainbow"
	)
	hangPicture(
		parent,
		"cat",
		onPlatform(1, fy + 8, -46),
		Vector3.new(1, 0, 0),
		Vector3.new(0, 0, -1),
		0.9,
		"label.castle_cat"
	)
	box(parent, "GalleryBench", Vector3.new(10, 1.5, 2.5), onPlatform(26, fy + 0.75, -27), WOOD, Enum.Material.Wood)

	return {
		bookshelfPrompt = bookshelfDoor,
		exitPrompt = secretExit,
		letter = roomCentre + Vector3.new(-3, 3, 0), -- on the little table
	}
end

-- -------------------------------------------------------------------------
-- Throne room, balcony and treasure room (F3)
-- -------------------------------------------------------------------------
local function buildThroneRoom(parent)
	local fy = SkyCastle.FLOOR_Y[3]
	local southInner = KEEP.zMin + KEEP_WALL

	decor(
		parent,
		"ThroneCarpet",
		Vector3.new(5, 0.1, 46),
		onPlatform(0, fy + 0.05, -22),
		ROYAL_RED,
		Enum.Material.Fabric
	)
	box(parent, "Dais", Vector3.new(20, 1, 10), onPlatform(0, fy + 0.5, southInner + 6), GOLD, Enum.Material.Marble)
	box(
		parent,
		"ThroneSeat",
		Vector3.new(4, 2, 3),
		onPlatform(0, fy + 2, southInner + 4),
		ROYAL_RED,
		Enum.Material.Fabric
	)
	box(
		parent,
		"ThroneBack",
		Vector3.new(4.5, 7, 0.8),
		onPlatform(0, fy + 4.5, southInner + 2.2),
		GOLD,
		Enum.Material.Metal
	)
	for _, x in ipairs({ -2.4, 2.4 }) do
		box(
			parent,
			"ThroneArm",
			Vector3.new(0.8, 1.2, 3),
			onPlatform(x, fy + 3.1, southInner + 4),
			GOLD,
			Enum.Material.Metal
		)
	end
	for _, x in ipairs({ -30, -15, 15, 30 }) do
		box(parent, "ThronePillar", Vector3.new(3, 18, 3), onPlatform(x, fy + 9, -30), STONE, Enum.Material.Marble)
	end

	-- Treasure room: annex outside the south wall, sealed until the Shadow Knight falls
	local tx0, tx1, tz0, tz1 = 4, 24, -74, KEEP.zMin
	local treasureCentre = onPlatform((tx0 + tx1) / 2, fy, (tz0 + tz1) / 2)
	box(
		parent,
		"TreasureFloor",
		Vector3.new(tx1 - tx0, 2, tz1 - tz0),
		treasureCentre - Vector3.new(0, 1, 0),
		GOLD,
		Enum.Material.Marble
	)
	buildWall(parent, { axis = "x", at = tz0 + 0.5, from = tx0, to = tx1, bottom = fy, top = fy + 12, thickness = 1 })
	buildWall(
		parent,
		{ axis = "z", at = tx0 + 0.5, from = tz0 + 1, to = tz1, bottom = fy, top = fy + 12, thickness = 1 }
	)
	buildWall(
		parent,
		{ axis = "z", at = tx1 - 0.5, from = tz0 + 1, to = tz1, bottom = fy, top = fy + 12, thickness = 1 }
	)
	box(
		parent,
		"TreasureRoof",
		Vector3.new(tx1 - tx0 + 1, 1, tz1 - tz0 + 1),
		treasureCentre + Vector3.new(0, 12.5, 0),
		ROYAL_RED,
		Enum.Material.SmoothPlastic
	)
	for i, offset in ipairs({
		Vector3.new(-6, 0, -3),
		Vector3.new(6, 0, -3),
		Vector3.new(-6, 0, 3),
		Vector3.new(6, 0, 3),
	}) do
		decor(
			parent,
			"GoldPile",
			Vector3.new(3, 1 + (i % 2), 3),
			treasureCentre + offset + Vector3.new(0, 0.75, 0),
			GOLD,
			Enum.Material.Neon
		)
	end
	box(
		parent,
		"TreasurePedestal",
		Vector3.new(2.5, 2.5, 2.5),
		treasureCentre + Vector3.new(0, 1.25, -3),
		STONE,
		Enum.Material.Marble
	)

	local treasureDoor = buildMagicDoor(parent, {
		name = "TreasureDoor",
		size = Vector3.new(6, 9, 0.6),
		position = onPlatform(14, fy + 4.5, southInner + 0.3),
		color = Color3.fromRGB(70, 40, 25),
		actionKey = "prompt.open_treasure_door",
		objectKey = "prompt.treasure_room",
		flag = StoryContent.FLAGS.BOSS_DEFEATED,
		lockedKey = "notify.treasure_locked",
		destination = treasureCentre + Vector3.new(0, 3.5, 3),
		visitId = "treasure_room",
	})
	decor(
		parent,
		"TreasureDoorTrim",
		Vector3.new(7, 0.5, 0.7),
		onPlatform(14, fy + 9.2, southInner + 0.3),
		GOLD,
		Enum.Material.Neon
	)
	local treasureExit = buildMagicDoor(parent, {
		name = "TreasureExit",
		size = Vector3.new(6, 9, 0.6),
		position = onPlatform(14, fy + 4.5, KEEP.zMin - 0.3),
		actionKey = "prompt.go_back",
		objectKey = "prompt.throne_room",
		destination = onPlatform(14, fy + 3.5, southInner + 6),
	})

	-- Balcony over the courtyard
	local bx0, bx1, bz0, bz1 = -30, -6, KEEP.zMax, KEEP.zMax + 10
	box(
		parent,
		"Balcony",
		Vector3.new(bx1 - bx0, 1, bz1 - bz0),
		onPlatform((bx0 + bx1) / 2, fy - 0.5, (bz0 + bz1) / 2),
		STONE,
		Enum.Material.Marble
	)
	buildWall(parent, {
		axis = "x",
		at = bz1 - 0.5,
		from = bx0,
		to = bx1,
		bottom = fy,
		top = fy + 3.5,
		thickness = 1,
		name = "BalconyRail",
	})
	buildWall(parent, {
		axis = "z",
		at = bx0 + 0.5,
		from = bz0,
		to = bz1 - 1,
		bottom = fy,
		top = fy + 3.5,
		thickness = 1,
		name = "BalconyRail",
	})
	buildWall(parent, {
		axis = "z",
		at = bx1 - 0.5,
		from = bz0,
		to = bz1 - 1,
		bottom = fy,
		top = fy + 3.5,
		thickness = 1,
		name = "BalconyRail",
	})

	return {
		treasurePrompt = treasureDoor,
		treasureExitPrompt = treasureExit,
		letter = treasureCentre + Vector3.new(0, 3.1, -3), -- on the pedestal
		arenaCentre = onPlatform(0, fy, -26),
	}
end

-- -------------------------------------------------------------------------
-- Towers with lifts and beacons
-- -------------------------------------------------------------------------
local TOWERS = {
	{ id = "west_tower", x = -61, z = 61, door = "east" },
	{ id = "east_tower", x = 61, z = 61, door = "west" },
	{ id = "south_tower", x = 61, z = -61, door = "north" },
}
local TOWER_TOP = 44 -- deck height above the platform

local function buildBeacon(parent, tower, position)
	box(parent, "BeaconBase", Vector3.new(3, 1.5, 3), position + Vector3.new(0, 0.75, 0), STONE)
	local bowl = box(
		parent,
		"BeaconBowl",
		Vector3.new(4, 1, 4),
		position + Vector3.new(0, 2, 0),
		DARK_STONE,
		Enum.Material.Metal
	)
	local coals = decor(
		parent,
		"BeaconCoals",
		Vector3.new(3, 0.4, 3),
		position + Vector3.new(0, 2.6, 0),
		Color3.fromRGB(60, 40, 40),
		Enum.Material.Slate
	)
	local fire = Instance.new("Fire")
	fire.Heat = 15
	fire.Size = 10
	fire.Enabled = false
	fire.Parent = coals
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 60)
	light.Brightness = 4
	light.Range = 40
	light.Enabled = false
	light.Parent = coals

	local pp = BuildUtil.makePrompt(bowl, {
		Name = "BeaconPrompt",
		actionKey = "prompt.light_beacon",
		objectKey = "prompt.beacon_" .. tower.id,
		HoldDuration = 0.5,
		MaxActivationDistance = 10,
	})
	local litUntil = 0
	pp.Triggered:Connect(function(player)
		ToolUtil.questEvent(RemoteEvents, player, "beacon", tower.id)
		litUntil = os.clock() + Config.CASTLE_BEACON_BURN
		fire.Enabled = true
		light.Enabled = true
		coals.Color = Color3.fromRGB(255, 120, 30)
		coals.Material = Enum.Material.Neon
		task.delay(Config.CASTLE_BEACON_BURN, function()
			if os.clock() >= litUntil then
				fire.Enabled = false
				light.Enabled = false
				coals.Color = Color3.fromRGB(60, 40, 40)
				coals.Material = Enum.Material.Slate
			end
		end)
	end)
	return pp, fire
end

local function buildTower(parent, tower)
	local x, z = tower.x, tower.z
	local side = DIRS[tower.door]
	local top = TOWER_TOP
	-- Hollow 14×14 tower (walls 2 thick); doorway 8 wide on the door side
	local along = (tower.door == "north" or tower.door == "south") and x or z
	buildRing(parent, {
		x = x,
		z = z,
		half = 6,
		bottom = 0,
		top = top - 1,
		thickness = 2,
		name = "TowerWall",
		openings = { [tower.door] = { { along - 4, along + 4, 10 } } },
	})

	-- Deck round the lift shaft, with a parapet and battlements
	local roof = { surface = Config.SURFACES.castleRoof }
	box(parent, "TowerDeck", Vector3.new(24, 1, 7), onPlatform(x, top - 0.5, z + 8.5), nil, nil, roof)
	box(parent, "TowerDeck", Vector3.new(24, 1, 7), onPlatform(x, top - 0.5, z - 8.5), nil, nil, roof)
	box(parent, "TowerDeck", Vector3.new(7, 1, 10), onPlatform(x + 8.5, top - 0.5, z), nil, nil, roof)
	box(parent, "TowerDeck", Vector3.new(7, 1, 10), onPlatform(x - 8.5, top - 0.5, z), nil, nil, roof)
	buildRing(parent, {
		x = x,
		z = z,
		half = 11.5,
		bottom = top,
		top = top + 2,
		thickness = 1,
		name = "TowerParapet",
		battlements = true,
	})

	-- Lift inside the tower (the tower walls are its shaft)
	local centreAt = onPlatform(x, 0, z)
	box(
		parent,
		"LiftStep",
		absVec(side.right) * 8 + Vector3.new(0, 0.5, 0) + absVec(side.dir) * 2,
		centreAt + side.dir * 6 + Vector3.new(0, 0.25, 0),
		STONE
	)
	local lift = LiftUtil.build(parent, {
		name = tower.id .. "_Lift",
		title = "lift." .. tower.id,
		position = centreAt,
		stops = {
			{ y = platformTop + 1, label = "lift.stop.ground" },
			{ y = platformTop + top, label = "lift.stop.beacon" },
		},
		doorSide = tower.door,
		size = 8,
		height = 8,
		speed = 18,
		shaft = false,
		callOffset = 9,
	})

	local beaconPrompt = buildBeacon(parent, tower, onPlatform(x, top, z) + side.dir * -9)
	return {
		lift = lift,
		beaconPrompt = beaconPrompt,
		deckSpot = onPlatform(x, top + 1.2, z) + side.right * -9, -- a free spot on the deck
	}
end

-- -------------------------------------------------------------------------
-- Storeroom with the library key, behind breakable crates
-- -------------------------------------------------------------------------
local function buildStoreroom(parent)
	local cx, cz = -58, -58
	buildRing(parent, {
		x = cx,
		z = cz,
		half = 5.5,
		bottom = 0,
		top = 9,
		thickness = 1,
		name = "StoreroomWall",
		openings = { north = { { cx - 3, cx + 3, 7 } } },
	})
	box(parent, "StoreroomRoof", Vector3.new(13, 1, 13), onPlatform(cx, 9.5, cz), WOOD, Enum.Material.WoodPlanks)

	-- Crates fill the doorway. They sit in a "Castle" model as "Wall" parts so
	-- the bat can break them, and come back after CASTLE_BARRICADE_RESPAWN.
	local barricade = Instance.new("Model")
	barricade.Name = "Castle"
	barricade.Parent = parent
	local crateSpots = {
		onPlatform(cx - 1.5, 1.75, cz + 5.5),
		onPlatform(cx + 1.5, 1.75, cz + 5.5),
		onPlatform(cx - 1.5, 5.25, cz + 5.5),
		onPlatform(cx + 1.5, 5.25, cz + 5.5),
	}
	local function makeCrate(position)
		local crate = box(
			barricade,
			"Wall",
			Vector3.new(3, 3.5, 1.5),
			position,
			Color3.fromRGB(150, 105, 60),
			Enum.Material.WoodPlanks
		)
		crate:SetAttribute("Health", Config.CASTLE_PART_HEALTH)
		crate.Destroying:Connect(function()
			task.delay(Config.CASTLE_BARRICADE_RESPAWN, function()
				if barricade.Parent then
					makeCrate(position)
				end
			end)
		end)
		return crate
	end
	for _, position in ipairs(crateSpots) do
		makeCrate(position)
	end

	-- The key, deep enough inside that it can't be reached past the crates
	local keySpot = onPlatform(cx, 0, cz - 3)
	local pedestal =
		box(parent, "KeyPedestal", Vector3.new(2, 2, 2), keySpot + Vector3.new(0, 1, 0), WOOD, Enum.Material.Wood)
	decor(parent, "KeyRing", Vector3.new(0.8, 0.8, 0.2), keySpot + Vector3.new(0, 2.6, 0), GOLD, Enum.Material.Neon)
	decor(parent, "KeyShaft", Vector3.new(0.2, 1.2, 0.2), keySpot + Vector3.new(0, 3.4, 0), GOLD, Enum.Material.Neon)
	local keyGlow = Instance.new("PointLight")
	keyGlow.Color = GOLD
	keyGlow.Range = 8
	keyGlow.Parent = pedestal

	local keyPrompt = BuildUtil.makePrompt(pedestal, {
		Name = "KeyPrompt",
		actionKey = "prompt.take_key",
		objectKey = "prompt.library_key",
		RequiresLineOfSight = true,
		MaxActivationDistance = 6,
	})
	keyPrompt.Triggered:Connect(function(player)
		if GameSystems.addStoryFlag(player, StoryContent.FLAGS.LIBRARY_KEY) then
			notify(player, "notify.key_found")
		else
			notify(player, "notify.key_already")
		end
		ToolUtil.questEvent(RemoteEvents, player, "item", "library_key")
	end)
	return keyPrompt, barricade
end

-- -------------------------------------------------------------------------
-- Ground station: the Sky Elevator, its plaza and the Sky Portal
-- -------------------------------------------------------------------------
local function buildSkyElevator(parent)
	local e = Config.SKY_ELEVATOR_POS
	local groundStop = 1.25

	-- Plaza in front of the elevator door (never under the cab)
	box(
		parent,
		"ElevatorPlaza",
		Vector3.new(36, 0.4, 23.5),
		Vector3.new(e.X, 0.2, e.Z - 18.25),
		STONE,
		Enum.Material.Cobblestone
	)
	box(parent, "ElevatorStep", Vector3.new(12, 0.45, 1.5), Vector3.new(e.X, 0.625, e.Z - 7.25), STONE)
	for _, x in ipairs({ -12, 12 }) do
		box(
			parent,
			"StationPillar",
			Vector3.new(2, 12, 2),
			Vector3.new(e.X + x, 6, e.Z - 28),
			STONE,
			Enum.Material.Marble
		)
		decor(
			parent,
			"StationLantern",
			Vector3.new(1.2, 1.2, 1.2),
			Vector3.new(e.X + x, 12.8, e.Z - 28),
			GOLD,
			Enum.Material.Neon
		)
	end
	local sign = box(
		parent,
		"StationSign",
		Vector3.new(26, 2.5, 1),
		Vector3.new(e.X, 13.25, e.Z - 28),
		Color3.fromRGB(70, 120, 200),
		Enum.Material.SmoothPlastic
	)
	BuildUtil.addLabel(sign, Enum.NormalId.Front, { key = "label.sky_elevator" }, WHITE, Enum.Font.FredokaOne)
	BuildUtil.addLabel(sign, Enum.NormalId.Back, { key = "label.sky_elevator" }, WHITE, Enum.Font.FredokaOne)
	box(parent, "Lectern", Vector3.new(2, 2.4, 2), Vector3.new(e.X + 13, 1.6, e.Z - 14), WOOD, Enum.Material.Wood)

	-- Walking into the station (cab and plaza) is "finding" the Sky Elevator
	local zone = BuildUtil.makePart({
		Name = "ElevatorStationZone",
		Size = Vector3.new(30, 8, 36),
		Position = Vector3.new(e.X, 4, e.Z - 12),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = true,
		Parent = parent,
	})
	local stationVisits = {}
	zone.Touched:Connect(function(hit)
		local player = hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		if player and not ToolUtil.onCooldown(stationVisits, player.UserId, STATION_VISIT_COOLDOWN) then
			ToolUtil.questEvent(RemoteEvents, player, "visit", "sky_elevator")
		end
	end)

	local elevator = LiftUtil.build(parent, {
		name = "SkyElevator",
		title = "lift.sky_elevator",
		position = e,
		stops = { { y = groundStop, label = "lift.stop.ground" }, { y = platformTop, label = "lift.stop.sky_castle" } },
		doorSide = "south",
		size = 12,
		height = 10,
		speed = Config.SKY_ELEVATOR_SPEED,
		onArrive = function(stopIndex, riders)
			if stopIndex == 2 then
				for _, player in ipairs(riders) do
					-- Remembered whatever the current quest: it opens the Sky Portal
					GameSystems.addStoryFlag(player, StoryContent.FLAGS.RODE_SKY_ELEVATOR)
					-- A rider has found the elevator too, even if they never touched the station zone
					ToolUtil.questEvent(RemoteEvents, player, "visit", "sky_elevator")
					ToolUtil.questEvent(RemoteEvents, player, "ride", "sky_elevator")
				end
			end
		end,
	})

	local skyPortal = buildPortal(parent, {
		name = "SkyPortal",
		position = Config.SKY_PORTAL_POS,
		labelKey = "label.sky_portal",
		destination = onPlatform(-30, 4, 40),
		gateFlag = StoryContent.FLAGS.RODE_SKY_ELEVATOR,
		lockedKey = "notify.portal_locked",
	})
	return elevator, skyPortal, Vector3.new(e.X + 13, 3.3, e.Z - 14)
end

-- -------------------------------------------------------------------------
-- Public API
-- -------------------------------------------------------------------------

function SkyCastle.init(config, gameSystems, flyingCarpet, remoteEvents, storyContent)
	Config = config
	GameSystems = gameSystems
	FlyingCarpet = flyingCarpet
	RemoteEvents = remoteEvents
	StoryContent = storyContent

	Players.PlayerRemoving:Connect(function(player)
		padCooldowns[player.UserId] = nil
		hintCooldowns[player.UserId] = nil
	end)
end

-- -------------------------------------------------------------------------
-- Castle creatures, and a safe circle at every arrival
-- -------------------------------------------------------------------------
local function boxBetween(x0, y0, z0, x1, y1, z1)
	return { min = onPlatform(x0, y0, z0), max = onPlatform(x1, y1, z1) }
end

-- A tower's footprint, ground to the keep's second floor
local function towerBox(tower)
	return boxBetween(tower.x - 7, 0, tower.z - 7, tower.x + 7, SkyCastle.FLOOR_Y[2], tower.z + 7)
end

-- The part of inner that lies inside outer
local function clipBox(inner, outer)
	local a, b, lo, hi = inner.min, inner.max, outer.min, outer.max
	return {
		min = Vector3.new(math.max(a.X, lo.X), math.max(a.Y, lo.Y), math.max(a.Z, lo.Z)),
		max = Vector3.new(math.min(b.X, hi.X), math.min(b.Y, hi.Y), math.min(b.Z, hi.Z)),
	}
end

-- Where the castle's creatures live; Main spawns each with EnemyAI in
-- "castle" mode. Knights patrol the courtyard (never the keep, lifts, towers
-- or storeroom) and the gallery, ghosts haunt the library, and two bats
-- circle outside each tower.
local function creatureSpots(courtyard, floorBounds)
	local f2 = SkyCastle.FLOOR_Y[2]
	local yardAvoid = {
		boxBetween(KEEP.xMin, 0, KEEP.zMin, KEEP.xMax, f2, KEEP.zMax),
		boxBetween(18, 0, 5, 30, f2, 17), -- the castle lift
		boxBetween(-65, 0, -65, -51, f2, -51), -- the storeroom
	}
	for _, tower in ipairs(TOWERS) do
		table.insert(yardAvoid, towerBox(tower))
	end

	local fb = floorBounds[2]
	local middleX = onPlatform(0, 0, 0).X
	local library = { min = fb.min, max = Vector3.new(middleX, fb.max.Y, fb.max.Z) }
	local gallery = { min = Vector3.new(middleX, fb.min.Y, fb.min.Z), max = fb.max }

	local spots = {
		-- A knight's feet are 5.25 studs below its torso: spawn it standing on the floor
		{
			kind = "knight",
			name = "Castle Knight",
			position = onPlatform(35, 5.5, 35),
			bounds = courtyard,
			avoid = yardAvoid,
		},
		{
			kind = "knight",
			name = "Castle Knight",
			position = onPlatform(55, 5.5, -20),
			bounds = courtyard,
			avoid = yardAvoid,
		},
		{
			kind = "ghost",
			name = "Library Ghost",
			position = onPlatform(-25, f2 + 3, -15),
			bounds = library,
			avoid = {},
		},
		{
			kind = "ghost",
			name = "Library Ghost",
			position = onPlatform(-30, f2 + 3, -40),
			bounds = library,
			avoid = {},
		},
		{
			kind = "knight",
			name = "Gallery Knight",
			position = onPlatform(25, f2 + 5.5, -35),
			bounds = gallery,
			avoid = {},
		},
	}
	for _, tower in ipairs(TOWERS) do
		-- On the courtyard side of the tower, 15 studs in from it
		local sx = tower.x > 0 and 1 or -1
		local sz = tower.z > 0 and 1 or -1
		-- From the floor up, so a bat sees (and is hit by) players standing there
		local area = clipBox(boxBetween(tower.x - 20, 0, tower.z - 20, tower.x + 20, 16, tower.z + 20), courtyard)
		for _, dx in ipairs({ -3, 3 }) do
			table.insert(spots, {
				kind = "bat",
				name = "Tower Bat",
				position = onPlatform(tower.x - sx * 15 + dx, 10, tower.z - sz * 15),
				bounds = area,
				avoid = { towerBox(tower) },
			})
		end
	end
	-- Their defeats count for the Clear the Castle step
	for _, spot in ipairs(spots) do
		spot.questId = StoryContent.CASTLE_QUEST_ID
	end
	return spots
end

-- Invisible CreatureSafe markers (NpcUtil.inSafeSpot): nobody is jumped the
-- moment they arrive by the gate, the Sky Portal, the castle lift or a tower
local function buildSafeSpots(parent, gate)
	local spots = {
		{ position = gate, radius = 20 },
		{ position = onPlatform(-30, 4, 40), radius = 12 }, -- Sky Portal landing
		{ position = onPlatform(24, SkyCastle.FLOOR_Y[2] + 1, KEEP.zMax - KEEP_WALL - 2), radius = 12 }, -- lift, Library
	}
	for _, tower in ipairs(TOWERS) do
		table.insert(spots, { position = onPlatform(tower.x, 1, tower.z) + DIRS[tower.door].dir * 9, radius = 12 })
	end
	for _, spot in ipairs(spots) do
		local part = decor(parent, "CreatureSafe", Vector3.new(1, 1, 1), spot.position, nil, nil, { Transparency = 1 })
		part:SetAttribute("SafeRadius", spot.radius)
		CollectionService:AddTag(part, NpcUtil.SAFE_TAG)
	end
end

-- Builds everything and returns refs for Main / QuestSystem / later phases.
-- One { min, max } box per keep floor, inside the walls, floor to ceiling
local function keepFloorBounds()
	local bounds = {}
	for i, y in ipairs(SkyCastle.FLOOR_Y) do
		local top = SkyCastle.FLOOR_Y[i + 1] or ROOF_Y
		bounds[i] = {
			min = onPlatform(KEEP.xMin + KEEP_WALL, y, KEEP.zMin + KEEP_WALL),
			max = onPlatform(KEEP.xMax - KEEP_WALL, top, KEEP.zMax - KEEP_WALL),
		}
	end
	return bounds
end

function SkyCastle.build()
	centre = Config.SKY_CASTLE_CENTER
	platformTop = Config.SKY_CASTLE_Y + 2

	local castle = Instance.new("Model")
	castle.Name = "SkyCastle"
	castle.Parent = workspace

	buildPlatform(castle)
	buildCurtainWall(castle)
	buildBridge(castle)
	buildKeepShell(castle)
	local hall = buildGreatHall(castle)
	local library = buildLibraryAndGallery(castle)
	local throne = buildThroneRoom(castle)

	-- Glass lift on the keep's front wall, one stop per floor
	box(castle, "LiftStep", Vector3.new(10, 0.5, 3), onPlatform(24, 0.25, KEEP.zMax - KEEP_WALL / 2), STONE)
	local castleLift = LiftUtil.build(castle, {
		name = "CastleLift",
		title = "lift.castle",
		position = onPlatform(24, 0, KEEP.zMax + 6),
		stops = {
			{ y = platformTop + 1, label = "lift.stop.great_hall" },
			{ y = platformTop + SkyCastle.FLOOR_Y[2], label = "lift.stop.library" },
			{ y = platformTop + SkyCastle.FLOOR_Y[3], label = "lift.stop.throne_room" },
		},
		doorSide = "south",
		size = 10,
		height = 9,
		speed = 14,
		callOffset = 10.5, -- inside the keep, past the wall
	})

	local towerLifts, beacons, deckSpot = {}, {}, nil
	for _, tower in ipairs(TOWERS) do
		local built = buildTower(castle, tower)
		towerLifts[tower.id] = built.lift
		beacons[tower.id] = built.beaconPrompt
		if tower.id == "east_tower" then
			deckSpot = built.deckSpot
		end
	end

	local keyPrompt, barricade = buildStoreroom(castle)
	local elevator, skyPortal, stationLetter = buildSkyElevator(castle)
	local homePortal = buildPortal(castle, {
		name = "HomePortal",
		position = onPlatform(-30, 0.5, 50),
		labelKey = "label.home",
		destination = Vector3.new(Config.SKY_ELEVATOR_POS.X - 10, 4, Config.SKY_ELEVATOR_POS.Z - 14),
	})

	local floorBounds = keepFloorBounds()
	local courtyard = {
		min = onPlatform(-CURTAIN + 2, 0, -CURTAIN + 2),
		max = onPlatform(CURTAIN - 2, SkyCastle.FLOOR_Y[2], CURTAIN - 2),
	}
	local gate = onPlatform(0, 0, CURTAIN)
	buildSafeSpots(castle, gate)

	print("[SkyCastle] Sky Castle built at Y=" .. Config.SKY_CASTLE_Y)

	return {
		model = castle,
		keeperPrompt = hall.keeperPrompt,
		elevator = elevator,
		castleLift = castleLift,
		towerLifts = towerLifts,
		beacons = beacons,
		keyPrompt = keyPrompt,
		barricade = barricade,
		doors = {
			library = library.bookshelfPrompt,
			libraryExit = library.exitPrompt,
			treasure = throne.treasurePrompt,
			treasureExit = throne.treasureExitPrompt,
		},
		portals = { sky = skyPortal, home = homePortal },
		floors = { platformTop, platformTop + SkyCastle.FLOOR_Y[2], platformTop + SkyCastle.FLOOR_Y[3] },
		-- Walkable boxes (min/max corners) for things that roam the castle:
		-- each keep floor inside its walls, and the yard inside the curtain wall
		-- (which also holds the keep; test floorBounds first)
		floorBounds = floorBounds,
		courtyard = courtyard,
		gate = gate,
		-- { kind, name, position, bounds, avoid } per castle creature (Main)
		creatureSpots = creatureSpots(courtyard, floorBounds),
		arenaCentre = throne.arenaCentre,
		-- StoryContent letter anchors built here (QuestSystem.registerLetters)
		letterAnchors = {
			elevator_station = stationLetter,
			great_hall_fireplace = hall.fireplace,
			tower_top = deckSpot,
			library_secret = library.letter,
			treasure_room = throne.letter,
		},
	}
end

return SkyCastle
