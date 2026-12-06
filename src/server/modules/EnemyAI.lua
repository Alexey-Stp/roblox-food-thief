-- EnemyAI.lua
-- Three creature types patrol and chase food-carrying players.
-- Floor 1: Wolves  |  Floor 2: Bears  |  Floor 3: Occultists

local Players = game:GetService("Players")

local ToolUtil = require(script.Parent.ToolUtil)
local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))
local LocaleStamp = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LocaleStamp"))
local NpcUtil = require(script.Parent.NpcUtil)
local SkinUtil = require(script.Parent.SkinUtil)

local EnemyAI = {}

local RemoteEvents = nil
local GameSystems = nil

function EnemyAI.init(remoteEvents, gameSystems)
	RemoteEvents = remoteEvents
	GameSystems = gameSystems
end

-- -------------------------------------------------------------------------
-- Shared weld helper
-- -------------------------------------------------------------------------
local function weld(p0, p1)
	local w = Instance.new("WeldConstraint")
	w.Part0 = p0
	w.Part1 = p1
	w.Parent = p0
end

-- -------------------------------------------------------------------------
-- Wolf (Floor 1) — low quadruped, grey-brown, red eyes
-- -------------------------------------------------------------------------
local function buildWolf(name, startPos)
	local model = Instance.new("Model")
	model.Name = name

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(4, 1.5, 6)
	torso.Position = startPos + Vector3.new(0, -0.5, 0)
	torso.BrickColor = BrickColor.new("Dark orange")
	torso.Material = Enum.Material.Fabric
	torso.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(2.5, 2, 3)
	head.Position = startPos + Vector3.new(0, 0.8, -3.5)
	head.BrickColor = BrickColor.new("Dark orange")
	head.Material = Enum.Material.SmoothPlastic
	head.Parent = model

	local function makeEye(offset)
		local eye = Instance.new("Part")
		eye.Size = Vector3.new(0.4, 0.5, 0.1)
		eye.Position = head.Position + offset
		eye.BrickColor = BrickColor.new("Really red")
		eye.Material = Enum.Material.Neon
		eye.Anchored = false
		eye.Parent = model
		return eye
	end
	local le = makeEye(Vector3.new(-0.5, 0.2, -1.5))
	le.Name = "LeftEye"
	local re = makeEye(Vector3.new(0.5, 0.2, -1.5))
	re.Name = "RightEye"

	-- Tail (WedgePart angled up)
	local tail = Instance.new("WedgePart")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.6, 0.6, 4)
	tail.CFrame = CFrame.new(startPos + Vector3.new(0, 0.5, 3.5)) * CFrame.Angles(math.rad(-30), 0, 0)
	tail.BrickColor = BrickColor.new("Dark orange")
	tail.Material = Enum.Material.Fabric
	tail.Parent = model

	-- Four legs
	local legOffsets = {
		Vector3.new(-1.5, -1.5, -1.5),
		Vector3.new(1.5, -1.5, -1.5),
		Vector3.new(-1.5, -1.5, 1.5),
		Vector3.new(1.5, -1.5, 1.5),
	}
	for i, off in ipairs(legOffsets) do
		local leg = Instance.new("Part")
		leg.Name = "Leg" .. i
		leg.Size = Vector3.new(0.8, 2, 0.8)
		leg.Position = startPos + off
		leg.BrickColor = BrickColor.new("Brown")
		leg.Material = Enum.Material.Fabric
		leg.Parent = model
		weld(torso, leg)
	end

	local eyeLight = Instance.new("PointLight")
	eyeLight.Name = "EyeGlow"
	eyeLight.Color = Color3.new(1, 0, 0)
	eyeLight.Brightness = 2
	eyeLight.Range = 8
	eyeLight.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	weld(torso, head)
	weld(head, le)
	weld(head, re)
	weld(torso, tail)

	model.PrimaryPart = torso
	model.Parent = workspace

	return model, torso, head, humanoid, eyeLight
end

-- -------------------------------------------------------------------------
-- Bear (Floor 2) — large upright, reddish-brown, amber eyes
-- -------------------------------------------------------------------------
local function buildBear(name, startPos)
	local model = Instance.new("Model")
	model.Name = name

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(5, 5, 4)
	torso.Position = startPos
	torso.BrickColor = BrickColor.new("Reddish brown")
	torso.Material = Enum.Material.SmoothPlastic
	torso.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(5, 5, 5)
	head.Position = startPos + Vector3.new(0, 5, 0)
	head.BrickColor = BrickColor.new("Reddish brown")
	head.Material = Enum.Material.SmoothPlastic
	head.Parent = model

	-- Ears
	local function makeEar(offset)
		local ear = Instance.new("Part")
		ear.Shape = Enum.PartType.Cylinder
		ear.Size = Vector3.new(1.5, 2, 1.5)
		ear.Position = head.Position + offset
		ear.BrickColor = BrickColor.new("Reddish brown")
		ear.Material = Enum.Material.SmoothPlastic
		ear.Parent = model
		return ear
	end
	local le = makeEar(Vector3.new(-1.5, 2.5, 0))
	le.Name = "LeftEar"
	local re = makeEar(Vector3.new(1.5, 2.5, 0))
	re.Name = "RightEar"

	local function makeEye(offset)
		local eye = Instance.new("Part")
		eye.Size = Vector3.new(0.6, 0.8, 0.1)
		eye.Position = head.Position + offset
		eye.BrickColor = BrickColor.new("Bright orange")
		eye.Material = Enum.Material.Neon
		eye.Anchored = false
		eye.Parent = model
		return eye
	end
	local le2 = makeEye(Vector3.new(-1, 0.3, -2.5))
	le2.Name = "LeftEye"
	local re2 = makeEye(Vector3.new(1, 0.3, -2.5))
	re2.Name = "RightEye"

	-- Arms and legs
	local function makeLimb(lname, size, offset)
		local limb = Instance.new("Part")
		limb.Name = lname
		limb.Size = size
		limb.Position = startPos + offset
		limb.BrickColor = BrickColor.new("Reddish brown")
		limb.Material = Enum.Material.SmoothPlastic
		limb.Parent = model
		return limb
	end
	local la = makeLimb("LeftArm", Vector3.new(2.5, 5, 2.5), Vector3.new(-3.5, 0, 0))
	local ra = makeLimb("RightArm", Vector3.new(2.5, 5, 2.5), Vector3.new(3.5, 0, 0))
	local ll = makeLimb("LeftLeg", Vector3.new(2.5, 6, 2.5), Vector3.new(-1.5, -5, 0))
	local rl = makeLimb("RightLeg", Vector3.new(2.5, 6, 2.5), Vector3.new(1.5, -5, 0))

	local eyeLight = Instance.new("PointLight")
	eyeLight.Name = "EyeGlow"
	eyeLight.Color = Color3.new(1, 0.5, 0)
	eyeLight.Brightness = 3
	eyeLight.Range = 15
	eyeLight.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	weld(torso, head)
	weld(head, le)
	weld(head, re)
	weld(head, le2)
	weld(head, re2)
	weld(torso, la)
	weld(torso, ra)
	weld(torso, ll)
	weld(torso, rl)

	model.PrimaryPart = torso
	model.Parent = workspace

	return model, torso, head, humanoid, eyeLight
end

-- -------------------------------------------------------------------------
-- Occultist (Floor 3) — robed humanoid, dark purple, glowing eyes, staff
-- -------------------------------------------------------------------------
local function buildOccultist(name, startPos)
	local model = Instance.new("Model")
	model.Name = name

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2.5, 4, 1.5)
	torso.Position = startPos
	torso.BrickColor = BrickColor.new("Eggplant")
	torso.Material = Enum.Material.Fabric
	torso.Parent = model

	-- Robe (larger Part below torso, semi-transparent)
	local robe = Instance.new("Part")
	robe.Name = "Robe"
	robe.Size = Vector3.new(4, 6, 3)
	robe.Position = startPos + Vector3.new(0, -4, 0)
	robe.BrickColor = BrickColor.new("Dark indigo")
	robe.Material = Enum.Material.Fabric
	robe.Transparency = 0.3
	robe.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(2.5, 2.5, 2.5)
	head.Position = startPos + Vector3.new(0, 3.5, 0)
	head.BrickColor = BrickColor.new("Eggplant")
	head.Material = Enum.Material.Neon
	head.Parent = model

	-- Hood
	local hood = Instance.new("Part")
	hood.Name = "Hood"
	hood.Size = Vector3.new(3, 2, 3)
	hood.Position = head.Position + Vector3.new(0, 1, 0)
	hood.BrickColor = BrickColor.new("Dark indigo")
	hood.Material = Enum.Material.Fabric
	hood.Parent = model

	local function makeEye(offset)
		local eye = Instance.new("Part")
		eye.Size = Vector3.new(0.5, 0.6, 0.1)
		eye.Position = head.Position + offset
		eye.BrickColor = BrickColor.new("Bright yellow")
		eye.Material = Enum.Material.Neon
		eye.Anchored = false
		eye.Parent = model
		return eye
	end
	local le = makeEye(Vector3.new(-0.7, 0.2, -1.3))
	le.Name = "LeftEye"
	local re = makeEye(Vector3.new(0.7, 0.2, -1.3))
	re.Name = "RightEye"

	local leftArm = Instance.new("Part")
	leftArm.Name = "LeftArm"
	leftArm.Size = Vector3.new(1, 4, 1)
	leftArm.Position = startPos + Vector3.new(-2, 0.5, 0)
	leftArm.BrickColor = BrickColor.new("Eggplant")
	leftArm.Material = Enum.Material.Fabric
	leftArm.Parent = model

	local rightArm = Instance.new("Part")
	rightArm.Name = "RightArm"
	rightArm.Size = Vector3.new(1, 4, 1)
	rightArm.Position = startPos + Vector3.new(2, 0.5, 0)
	rightArm.BrickColor = BrickColor.new("Eggplant")
	rightArm.Material = Enum.Material.Fabric
	rightArm.Parent = model

	-- Staff attached to right arm
	local staff = Instance.new("Part")
	staff.Name = "Staff"
	staff.Size = Vector3.new(0.5, 8, 0.5)
	staff.Position = startPos + Vector3.new(2.5, 2, 0)
	staff.BrickColor = BrickColor.new("Black")
	staff.Material = Enum.Material.SmoothPlastic
	staff.Parent = model

	-- Staff crystal tip
	local crystal = Instance.new("Part")
	crystal.Name = "StaffCrystal"
	crystal.Shape = Enum.PartType.Ball
	crystal.Size = Vector3.new(1.5, 1.5, 1.5)
	crystal.Position = startPos + Vector3.new(2.5, 6.5, 0)
	crystal.BrickColor = BrickColor.new("Bright violet")
	crystal.Material = Enum.Material.Neon
	crystal.Parent = model

	local eyeLight = Instance.new("PointLight")
	eyeLight.Name = "EyeGlow"
	eyeLight.Color = Color3.new(0.6, 0, 1)
	eyeLight.Brightness = 4
	eyeLight.Range = 22
	eyeLight.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	weld(torso, head)
	weld(torso, robe)
	weld(head, hood)
	weld(head, le)
	weld(head, re)
	weld(torso, leftArm)
	weld(torso, rightArm)
	weld(rightArm, staff)
	weld(staff, crystal)

	model.PrimaryPart = torso
	model.Parent = workspace

	return model, torso, head, humanoid, eyeLight
end

-- -------------------------------------------------------------------------
-- Knight (Sky Castle) — armoured, slow, sword and shield, glowing visor
-- -------------------------------------------------------------------------
local function buildKnight(name, startPos)
	local model = Instance.new("Model")
	model.Name = name

	local function armour(pname, size, offset, color, material)
		local part = Instance.new("Part")
		part.Name = pname
		part.Size = size
		part.Position = startPos + offset
		part.BrickColor = BrickColor.new(color or "Medium stone grey")
		part.Material = material or Enum.Material.Metal
		part.Parent = model
		return part
	end

	local torso = armour("Torso", Vector3.new(3.5, 3.5, 2), Vector3.new(0, 0, 0))
	local head = armour("Head", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 2.85, 0))
	local plume = armour("Plume", Vector3.new(0.5, 1.2, 1.8), Vector3.new(0, 4.5, 0.3), "Crimson", Enum.Material.Fabric)

	-- Visor slit: a thin neon bar across the front of the helmet
	local visor = armour("Visor", Vector3.new(1.6, 0.3, 0.1), Vector3.new(0, 3, -1.15), "Cyan", Enum.Material.Neon)

	local leftArm = armour("LeftArm", Vector3.new(1.2, 3.5, 1.2), Vector3.new(-2.35, 0, 0))
	local rightArm = armour("RightArm", Vector3.new(1.2, 3.5, 1.2), Vector3.new(2.35, 0, 0))
	local leftLeg = armour("LeftLeg", Vector3.new(1.4, 3.5, 1.4), Vector3.new(-0.9, -3.5, 0))
	local rightLeg = armour("RightLeg", Vector3.new(1.4, 3.5, 1.4), Vector3.new(0.9, -3.5, 0))
	local sword = armour("Sword", Vector3.new(0.3, 5, 0.6), Vector3.new(2.35, 0.5, -1.2), "Light stone grey")
	local shield =
		armour("Shield", Vector3.new(0.4, 3, 2.4), Vector3.new(-3.1, 0, -0.4), "Navy blue", Enum.Material.Wood)

	local eyeLight = Instance.new("PointLight")
	eyeLight.Name = "EyeGlow"
	eyeLight.Color = Color3.new(0.3, 0.9, 1)
	eyeLight.Brightness = 2
	eyeLight.Range = 10
	eyeLight.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	weld(torso, head)
	weld(head, plume)
	weld(head, visor)
	weld(torso, leftArm)
	weld(torso, rightArm)
	weld(torso, leftLeg)
	weld(torso, rightLeg)
	weld(rightArm, sword)
	weld(leftArm, shield)

	model.PrimaryPart = torso
	model.Parent = workspace

	return model, torso, head, humanoid, eyeLight
end

-- -------------------------------------------------------------------------
-- Fliers: every part is a direct child of the model and none collides (they
-- never pathfind, and a solid body hovering at head height would shove
-- players). Limbs are massless, so the AlignPosition only carries the torso.
-- -------------------------------------------------------------------------
local FLY_RESPONSIVENESS = 30
local FLY_MAX_FORCE = 20000

local function flierPart(model, startPos, pname, size, offset, color, material, transparency)
	local part = Instance.new("Part")
	part.Name = pname
	part.Size = size
	part.Position = startPos + offset
	part.BrickColor = BrickColor.new(color)
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.CanCollide = false
	part.Massless = pname ~= "Torso"
	part.Parent = model
	return part
end

-- Ghost (Sky Castle library) — pale, see-through, drifts through walls
local function buildGhost(name, startPos)
	local model = Instance.new("Model")
	model.Name = name
	local function part(...)
		return flierPart(model, startPos, ...)
	end

	local torso = part("Torso", Vector3.new(2.5, 3, 2), Vector3.new(0, 0, 0), "Institutional white", nil, 0.4)
	local head = part("Head", Vector3.new(2.4, 2.4, 2.4), Vector3.new(0, 2.6, 0), "Institutional white", nil, 0.4)
	head.Shape = Enum.PartType.Ball
	local tail = part("Tail", Vector3.new(1.6, 1.6, 1.4), Vector3.new(0, -2.3, 0.3), "Institutional white", nil, 0.6)
	local leftArm =
		part("LeftArm", Vector3.new(0.8, 2, 0.8), Vector3.new(-1.7, 0.3, -0.3), "Institutional white", nil, 0.5)
	local rightArm =
		part("RightArm", Vector3.new(0.8, 2, 0.8), Vector3.new(1.7, 0.3, -0.3), "Institutional white", nil, 0.5)
	local leftEye = part("LeftEye", Vector3.new(0.5, 0.7, 0.1), Vector3.new(-0.5, 2.8, -1.15), "Really black")
	local rightEye = part("RightEye", Vector3.new(0.5, 0.7, 0.1), Vector3.new(0.5, 2.8, -1.15), "Really black")
	local mouth = part("Mouth", Vector3.new(0.6, 0.5, 0.1), Vector3.new(0, 2.05, -1.15), "Really black")

	local eyeLight = Instance.new("PointLight")
	eyeLight.Name = "EyeGlow"
	eyeLight.Color = Color3.new(0.7, 0.85, 1)
	eyeLight.Brightness = 2
	eyeLight.Range = 10
	eyeLight.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	weld(torso, head)
	weld(torso, tail)
	weld(torso, leftArm)
	weld(torso, rightArm)
	weld(head, leftEye)
	weld(head, rightEye)
	weld(head, mouth)

	model.PrimaryPart = torso
	model.Parent = workspace

	return model, torso, head, humanoid, eyeLight
end

-- Bat (Sky Castle towers) — small, black, fast, red eyes
local function buildBat(name, startPos)
	local model = Instance.new("Model")
	model.Name = name
	local function part(...)
		return flierPart(model, startPos, ...)
	end

	local torso = part("Torso", Vector3.new(1.4, 1.2, 1.6), Vector3.new(0, 0, 0), "Black")
	local head = part("Head", Vector3.new(1.2, 1.1, 1.1), Vector3.new(0, 1.1, -0.6), "Black")
	local leftWing = part("LeftWing", Vector3.new(2.6, 0.2, 1.4), Vector3.new(-2, 0.3, 0), "Really black")
	local rightWing = part("RightWing", Vector3.new(2.6, 0.2, 1.4), Vector3.new(2, 0.3, 0), "Really black")
	local leftEar = part("LeftEar", Vector3.new(0.3, 0.6, 0.3), Vector3.new(-0.35, 1.9, -0.6), "Black")
	local rightEar = part("RightEar", Vector3.new(0.3, 0.6, 0.3), Vector3.new(0.35, 1.9, -0.6), "Black")
	local leftEye =
		part("LeftEye", Vector3.new(0.25, 0.25, 0.1), Vector3.new(-0.3, 1.2, -1.2), "Really red", Enum.Material.Neon)
	local rightEye =
		part("RightEye", Vector3.new(0.25, 0.25, 0.1), Vector3.new(0.3, 1.2, -1.2), "Really red", Enum.Material.Neon)

	local eyeLight = Instance.new("PointLight")
	eyeLight.Name = "EyeGlow"
	eyeLight.Color = Color3.new(1, 0.1, 0.1)
	eyeLight.Brightness = 2
	eyeLight.Range = 10
	eyeLight.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model

	weld(torso, head)
	weld(torso, leftWing)
	weld(torso, rightWing)
	weld(head, leftEar)
	weld(head, rightEar)
	weld(head, leftEye)
	weld(head, rightEye)

	model.PrimaryPart = torso
	model.Parent = workspace

	return model, torso, head, humanoid, eyeLight
end

-- A flier hovers on an AlignPosition and stays upright on an AlignOrientation;
-- its Humanoid only holds health (no walking, no falling states)
local function rigFlier(torso, humanoid, startPosition, speed)
	local attachment = Instance.new("Attachment")
	attachment.Name = "FlyAttachment"
	attachment.Parent = torso

	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.Position = startPosition
	align.MaxVelocity = speed
	align.MaxForce = FLY_MAX_FORCE
	align.Responsiveness = FLY_RESPONSIVENESS
	align.Parent = torso

	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = attachment
	orient.CFrame = CFrame.new()
	orient.MaxTorque = FLY_MAX_FORCE
	orient.Responsiveness = FLY_RESPONSIVENESS
	orient.Parent = torso

	humanoid.EvaluateStateMachine = false
	return align, orient
end

-- -------------------------------------------------------------------------
-- Spawn: picks the builder by creature kind
-- -------------------------------------------------------------------------
local BUILDERS = {
	wolf = buildWolf,
	bear = buildBear,
	occultist = buildOccultist,
	knight = buildKnight,
	ghost = buildGhost,
	bat = buildBat,
}

local TICK = 0.25
local OUTDOOR_ROAM_MIN = 10 -- studs from spawn point (outdoor creatures)
local OUTDOOR_ROAM_MAX = 40
local GOAL_TRIES = 8 -- random wander goals tried per tick before staying put
local REACHED = 4 -- studs: close enough to a wander goal or a last-seen spot
local LOOK_STEP = 1 -- seconds per look-around turn while searching
local LOOK_OFFSETS = { Vector3.new(3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(-3, 0, 0), Vector3.new(0, 0, -3) }
local STAGGER_PUSH = 20 -- studs/s a stagger pushes the creature away from its attacker
local FLY_ABOVE = Vector3.new(0, 2, 0) -- a flier chases to just above its target
local HOVER_LOW = 3.5 -- studs above its area's floor a flier wanders, lowest (tail clear of the floor)
local HOVER_HIGH = 8 -- and highest (head clear of the ceiling)
local FLEE_TIME = 6 -- seconds a thief (ghost) flies off after stealing
local FLEE_DISTANCE = 30 -- studs it flees from the player it robbed
local REACH_HEIGHT = 8 -- studs of height difference an attack still reaches (tall bodies)
local BUSY = { windup = true, recover = true, stagger = true, flee = true } -- states that wait out a timer

local function horizontalDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Unit direction from one position to another, flattened to X/Z
local function flatDirection(from, to)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 0.01 then
		return Vector3.new(0, 0, 1)
	end
	return flat.Unit
end

-- A level number maps through CREATURE_LEVEL_KINDS; a kind name is used as is
local function resolveKind(Config, levelOrKind)
	local kindName = levelOrKind
	if type(levelOrKind) == "number" then
		kindName = Config.CREATURE_LEVEL_KINDS[levelOrKind]
	end
	if not Config.CREATURE_KINDS[kindName] then
		kindName = Config.CREATURE_LEVEL_KINDS[1]
	end
	return kindName, Config.CREATURE_KINDS[kindName]
end

-- The hotel floor a position is on, from its height (1..FLOOR_COUNT)
local function hotelFloorY(Config, position)
	local index = math.floor((position.Y - Config.HOTEL_CENTER.Y) / Config.FLOOR_HEIGHT) + 1
	index = math.max(1, math.min(Config.FLOOR_COUNT, index))
	return Config.HOTEL_CENTER.Y + (index - 1) * Config.FLOOR_HEIGHT + 1
end

-- Three behaviour modes (opts.mode; hotel or outdoor is otherwise chosen
-- from the spawn position):
--   • "hotel": patrols the floor it spawned on and only notices players on
--     that floor inside the hotel.
--   • "outdoor" (WorldPopulation: buildings, open map): guards the area around
--     its spawn point. It only notices players at roughly its height within
--     CREATURE_GUARD_RADIUS of the spawn point, so a thief who leaves the area
--     is dropped and the creature wanders back home.
--   • "castle" (SkyCastle creatureSpots): stays inside opts.bounds and out of
--     every opts.avoid box (the keep, towers and lifts for courtyard knights).
-- The area is also published as the AreaMin/AreaMax box (NpcUtil.damageNpc
-- only counts hits from inside it).
local function makeBehaviour(Config, startPosition, kind, mode, opts)
	local band = Config.FLOOR_HEIGHT * 0.6

	-- Up to GOAL_TRIES random goals that accept() takes (when given) and that
	-- aren't inside a safe spot; nil if all fail
	local function pickFrom(randomGoal, accept)
		for _ = 1, GOAL_TRIES do
			local goal = randomGoal()
			if (not accept or accept(goal)) and not NpcUtil.inSafeSpot(Config, goal) then
				return goal
			end
		end
		return nil
	end

	if mode == "castle" then
		local bounds = assert(opts and opts.bounds, "castle mode needs opts.bounds")
		local avoid = opts.avoid or {}
		local function inAvoid(position)
			for _, box in ipairs(avoid) do
				if ToolUtil.insideBox(position, box.min, box.max) then
					return true
				end
			end
			return false
		end
		local function between(low, high)
			return low + math.random() * (high - low)
		end
		return {
			homeY = startPosition.Y,
			areaMin = bounds.min,
			areaMax = bounds.max,
			inArea = function(position)
				return ToolUtil.insideBox(position, bounds.min, bounds.max) and not inAvoid(position)
			end,
			pickGoal = function()
				return pickFrom(function()
					-- Walkers keep their floor height; fliers hover a few studs above the floor
					local y = startPosition.Y
					if kind.flies then
						local floor = bounds.min.Y
						y = between(floor + HOVER_LOW, math.min(floor + HOVER_HIGH, bounds.max.Y))
					end
					return Vector3.new(between(bounds.min.X, bounds.max.X), y, between(bounds.min.Z, bounds.max.Z))
				end, function(goal)
					return not inAvoid(goal)
				end)
			end,
		}
	end

	if mode == "hotel" then
		local floorY = hotelFloorY(Config, startPosition)
		local center, size = Config.HOTEL_CENTER, Config.HOTEL_SIZE
		return {
			homeY = floorY,
			areaMin = Vector3.new(center.X - size.X / 2, floorY - band, center.Z - size.Z / 2),
			areaMax = Vector3.new(center.X + size.X / 2, floorY + band, center.Z + size.Z / 2),
			inArea = function(position)
				return math.abs(position.Y - floorY) < band and NpcUtil.insideHotelFootprint(Config, position)
			end,
			pickGoal = function()
				return pickFrom(function()
					local angle = math.random() * math.pi * 2
					local radius = math.random(20, 60)
					return Vector3.new(center.X + math.cos(angle) * radius, floorY, center.Z + math.sin(angle) * radius)
				end)
			end,
		}
	end

	local radius = Config.CREATURE_GUARD_RADIUS
	return {
		homeY = startPosition.Y,
		areaMin = startPosition - Vector3.new(radius, band, radius),
		areaMax = startPosition + Vector3.new(radius, band, radius),
		inArea = function(position)
			return math.abs(position.Y - startPosition.Y) < band
				and horizontalDistance(position, startPosition) <= radius
				and not NpcUtil.insideHotelFootprint(Config, position)
		end,
		pickGoal = function()
			return pickFrom(function()
				local angle = math.random() * math.pi * 2
				local distance = math.random(OUTDOOR_ROAM_MIN, OUTDOOR_ROAM_MAX)
				return startPosition + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
			end)
		end,
	}
end

-- On defeat: everyone who landed a counted hit in the last
-- CREATURE_HELPER_WINDOW seconds and is still in the game gets the full reward,
-- a toast and a "defeated" quest event (id opts.questId, or the kind)
local function payHelpers(Config, model, kindName, kind, opts)
	local reward = kind.reward
	for _, player in ipairs(NpcUtil.recentHitters(model, Config.CREATURE_HELPER_WINDOW)) do
		if GameSystems then
			GameSystems.addMoney(player, reward.money)
			GameSystems.addScore(player, reward.score)
		end
		ToolUtil.notify(
			RemoteEvents,
			player,
			"notify.creature_defeated",
			{ money = reward.money, creature = Locale.ref("creature." .. kindName) }
		)
		ToolUtil.questEvent(RemoteEvents, player, "defeated", opts and opts.questId or kindName)
	end
end

-- spawn(name, startPosition, Config, levelOrKind, opts)
--   levelOrKind  hotel level 1-3 (CREATURE_LEVEL_KINDS) or a CREATURE_KINDS name
--   opts         nil, or { mode = "hotel" | "outdoor" | "castle", questId = defeat
--                quest id, bounds = { min, max } and avoid = { { min, max }, ... }
--                for castle mode }
function EnemyAI.spawn(creatureName, startPosition, Config, levelOrKind, opts)
	local kindName, kind = resolveKind(Config, levelOrKind)
	local mode = opts and opts.mode
	if not mode then
		mode = NpcUtil.insideHotelFootprint(Config, startPosition) and "hotel" or "outdoor"
	end
	local behaviour = makeBehaviour(Config, startPosition, kind, mode, opts)

	local build = BUILDERS[kindName] or buildWolf
	local model, torso, _, humanoid, eyeLight = build(creatureName, startPosition)
	-- A skin model from ServerStorage.CreatureSkins, if one is stored for this
	-- kind; the blocks stay underneath as hitboxes
	SkinUtil.apply(Config, model, torso, kindName)
	-- Its name tag in each player's language (npc.<name without its number>)
	local nameKey = "npc." .. string.gsub(creatureName, "%d+$", "")
	if Locale.has(nameKey) then
		LocaleStamp.stamp(humanoid, nameKey)
	end

	-- Health bar over the Head part, for every player within 60 studs
	humanoid.MaxHealth = kind.hp
	humanoid.Health = kind.hp
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.HealthDisplayDistance = 60

	-- Tag so BatCombat / weapons can damage creatures
	model:SetAttribute("IsCreature", true)
	model:SetAttribute("CreatureKind", kindName)
	model:SetAttribute("AreaMin", behaviour.areaMin)
	model:SetAttribute("AreaMax", behaviour.areaMax)
	-- The exact area, so NpcUtil.damageNpc only counts hits from where this
	-- creature would fight back (the box above is only a quick bound)
	local areaCheck = Instance.new("BindableFunction")
	areaCheck.Name = NpcUtil.AREA_CHECK
	areaCheck.OnInvoke = behaviour.inArea
	areaCheck.Parent = model
	-- Server owns NPC physics so clients cannot teleport or fling creatures
	ToolUtil.claimNetworkOwnership(torso)

	local align, orient
	if kind.flies then
		align, orient = rigFlier(torso, humanoid, startPosition, kind.speeds.wander)
	end

	-- Every move goes through here: a walker's Humanoid walks there, a
	-- flier's AlignPosition flies there, facing the way it goes
	local function moveTo(goal)
		if not align then
			humanoid:MoveTo(goal)
			return
		end
		align.Position = goal
		local here = torso.Position
		local level = Vector3.new(goal.X, here.Y, goal.Z)
		if (level - here).Magnitude > 0.5 then
			orient.CFrame = CFrame.lookAt(here, level)
		end
	end

	local function setSpeed(speed)
		humanoid.WalkSpeed = speed
		if align then
			align.MaxVelocity = speed
		end
	end

	local alive = true
	local stolen = nil -- a thief's (ghost's) stolen food tool, parented to nil
	model.Destroying:Connect(function()
		alive = false
		-- Removed without being defeated: the stolen food goes with it
		if stolen then
			stolen:Destroy()
			stolen = nil
		end
	end)

	-- Death → pay the helpers once, remove the body, respawn a fresh creature later
	NpcUtil.respawnOnDeath(model, humanoid, Config.CREATURE_RESPAWN_TIME, function()
		alive = false
		-- Defeated: the stolen food falls where it was, price data intact
		if stolen then
			local tool = stolen
			stolen = nil
			model:SetAttribute("CarryingFood", nil)
			ToolUtil.dropFoodTool(Config, RemoteEvents, tool, torso.Position)
		end
		payHelpers(Config, model, kindName, kind, opts)
	end, function()
		EnemyAI.spawn(creatureName, startPosition, Config, levelOrKind, opts)
	end)

	-- The HRP of a player this creature notices this tick, its distance, and
	-- whether it has a clear line to it; nil if it doesn't notice them
	local function notice(ctrl, player)
		if stolen then
			return nil -- off with the loot: it fights nobody
		end
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return nil
		end
		local position = hrp.Position
		if not behaviour.inArea(position) or not NpcUtil.canBeAttacked(Config, player, position) then
			return nil
		end
		if not (kind.targets == "any" or ctrl.aggro == player or ToolUtil.hasFood(player)) then
			return nil
		end
		local distance = (position - torso.Position).Magnitude
		if distance >= Config.DETECTION_RANGE then
			return nil
		end
		local sight = NpcUtil.hasLineOfSight(torso.Position, hrp, { model, character })
		if sight or distance <= Config.CREATURE_HEARING_RANGE then
			return hrp, distance, sight
		end
		return nil
	end

	-- Within the kind's attackRange across the floor, and not too far above or
	-- below: a tall creature's torso sits well above a player's root part
	local function inReach(position)
		return horizontalDistance(position, torso.Position) <= kind.attackRange
			and math.abs(position.Y - torso.Position.Y) <= REACH_HEIGHT
	end

	-- True when an attack resolving now hits the player: the character it
	-- wound up at (not one they respawned as), still alive, in range, in this
	-- creature's area, in sight and attackable (no safe spot, no reading grace)
	local function landsOn(player, character)
		if not player or not character or player.Character ~= character then
			return false
		end
		local hrp = character:FindFirstChild("HumanoidRootPart")
		local targetHumanoid = character:FindFirstChildOfClass("Humanoid")
		if not hrp or not targetHumanoid or targetHumanoid.Health <= 0 then
			return false
		end
		if not inReach(hrp.Position) or not behaviour.inArea(hrp.Position) then
			return false
		end
		return NpcUtil.canBeAttacked(Config, player, hrp.Position)
			and NpcUtil.hasLineOfSight(torso.Position, hrp, { model, character })
	end

	-- A landed attack: damage, flash, knock food out behind the player, push them
	local function strike(player)
		local character = player.Character
		local hrp = character:FindFirstChild("HumanoidRootPart")
		character:FindFirstChildOfClass("Humanoid"):TakeDamage(kind.damage)
		if RemoteEvents then
			RemoteEvents.HitFlash:FireClient(player)
		end
		local away = flatDirection(torso.Position, hrp.Position)
		for _ = 1, kind.foodKnock do
			-- The equipped food comes first (getFoodTools reads the character first)
			local tool = ToolUtil.getFoodTools(player)[1]
			local dropPos = hrp.Position + away * 4 + Vector3.new(0, -2, 0)
			if not tool or not ToolUtil.dropFoodTool(Config, RemoteEvents, tool, dropPos) then
				break
			end
		end
		-- A kind without knockback (bat) leaves the player's momentum alone
		if kind.knockback.horizontal > 0 or kind.knockback.up > 0 then
			hrp.AssemblyLinearVelocity = away * kind.knockback.horizontal + Vector3.new(0, kind.knockback.up, 0)
		end
	end

	-- A thief kind (ghost) takes the player's first food item (the equipped one
	-- first) after a landed hit; true if it took one
	local function steal(player)
		if not kind.steals or stolen then
			return false
		end
		local tool = ToolUtil.getFoodTools(player)[1]
		local handle = tool and tool:FindFirstChild("Handle")
		if not handle then
			return false
		end
		tool.Parent = nil
		stolen = tool
		model:SetAttribute("CarryingFood", handle:GetAttribute("FoodId") or tool.Name)
		return true
	end

	-- AI loop: the only code that moves this creature. One pass per TICK:
	--   wander → chase (noticed) → windup (in range and sight) → strike or miss
	--   → recover → chase / search / wander
	--   search: a lost target's last-seen spot, then wander
	--   stagger: a bat hit (cancels a wind-up)
	--   flee: a thief (ghost) that stole food flies off, then wanders, noticing
	--   nobody until it is defeated
	-- Timed states compare os.clock() instead of yielding, so a stagger, a
	-- defeat or a destroyed model is seen on the next tick.
	task.spawn(function()
		local ctrl = {
			state = "wander",
			target = nil, -- player being chased
			aggro = nil, -- player who hit it (noticed with or without food)
			lastSeen = nil, -- where the target was last noticed
			path = nil, -- NpcUtil.followPath cache
			stateAt = 0, -- os.clock() when the current state began
			lookingSince = nil, -- os.clock() when a search started looking around
			lookCenter = nil, -- where it looks around
			attackTarget = nil, -- the player the current wind-up is aimed at
			goal = nil, -- current wander goal
			goalAt = 0,
			seenHitAt = nil, -- the LastHitAt this loop has already reacted to
			recoverAfterStagger = false, -- the stagger interrupted an attack
		}

		local function setState(state, now)
			ctrl.state = state
			ctrl.stateAt = now
		end

		local function wander(now)
			setSpeed(kind.speeds.wander)
			eyeLight.Brightness = 2
			eyeLight.Range = 10
			-- Keep the same goal until reached or timed out (no 2 Hz jitter)
			local here = Vector3.new(torso.Position.X, behaviour.homeY, torso.Position.Z)
			local reached = ctrl.goal
				and (here - Vector3.new(ctrl.goal.X, behaviour.homeY, ctrl.goal.Z)).Magnitude < REACHED
			if not ctrl.goal or reached or now - ctrl.goalAt > Config.CREATURE_WANDER_TIMEOUT then
				ctrl.goal = behaviour.pickGoal()
				ctrl.goalAt = now
				if ctrl.goal then
					moveTo(ctrl.goal)
				end
			end
		end

		-- position moved into this creature's area box: a flier's goals go
		-- straight to align.Position, so this keeps it on its own floor
		local function clampToArea(position)
			local low, high = behaviour.areaMin, behaviour.areaMax
			return Vector3.new(
				math.min(math.max(position.X, low.X), high.X),
				math.min(math.max(position.Y, low.Y), high.Y),
				math.min(math.max(position.Z, low.Z), high.Z)
			)
		end

		local function chase(hrp, sight)
			setSpeed(kind.speeds.chase)
			eyeLight.Brightness = 5
			eyeLight.Range = 20
			if align then
				moveTo(clampToArea(hrp.Position + FLY_ABOVE)) -- fliers go straight there
			elseif sight then
				moveTo(hrp.Position)
			else
				NpcUtil.followPath(ctrl, humanoid, torso, hrp.Position, kind.agent)
			end
		end

		-- Walk to the last-seen spot (for at most CREATURE_SEARCH_WALK: it may be
		-- out of reach), then turn about for CREATURE_SEARCH_TIME
		local function search(now)
			setSpeed(kind.speeds.chase)
			if not ctrl.lookingSince then
				local arrived = horizontalDistance(torso.Position, ctrl.lastSeen) < REACHED
				if arrived or now - ctrl.stateAt >= Config.CREATURE_SEARCH_WALK then
					ctrl.lookingSince = now
					ctrl.lookCenter = torso.Position -- look around here, reached or not
				elseif align then
					moveTo(clampToArea(ctrl.lastSeen + FLY_ABOVE))
					return
				else
					NpcUtil.followPath(ctrl, humanoid, torso, ctrl.lastSeen, kind.agent)
					return
				end
			end
			if now - ctrl.lookingSince >= Config.CREATURE_SEARCH_TIME then
				ctrl.target, ctrl.aggro, ctrl.lastSeen, ctrl.lookingSince = nil, nil, nil, nil
				setState("wander", now)
				wander(now)
				return
			end
			local turn = math.floor((now - ctrl.lookingSince) / LOOK_STEP) % #LOOK_OFFSETS
			moveTo(ctrl.lookCenter + LOOK_OFFSETS[turn + 1])
		end

		-- Fly straight away from the robbed player, staying inside the area
		local function flee(now, from)
			local goal = torso.Position + flatDirection(from, torso.Position) * FLEE_DISTANCE
			ctrl.target, ctrl.aggro, ctrl.lastSeen, ctrl.lookingSince, ctrl.goal = nil, nil, nil, nil, nil
			setState("flee", now)
			setSpeed(kind.speeds.chase)
			moveTo(clampToArea(goal))
		end

		-- A target who died, lost their character or left the area isn't searched for
		local function targetGone()
			local character = ctrl.target and ctrl.target.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")
			local targetHumanoid = character and character:FindFirstChildOfClass("Humanoid")
			return not hrp
				or (targetHumanoid ~= nil and targetHumanoid.Health <= 0)
				or not behaviour.inArea(hrp.Position)
		end

		-- The player with this UserId and their HumanoidRootPart, if any
		local function playerRoot(userId)
			local player = userId and Players:GetPlayerByUserId(userId)
			local character = player and player.Character
			return player, character and character:FindFirstChild("HumanoidRootPart")
		end

		-- A counted hit (NpcUtil.damageNpc) makes the attacker the target while
		-- they are still in this creature's area. A counted bat hit staggers it
		-- whatever the batter does next: the hit was checked when it landed
		local function readHits(now)
			local hitAt = model:GetAttribute("LastHitAt")
			if hitAt ~= nil and hitAt ~= ctrl.seenHitAt then
				ctrl.seenHitAt = hitAt
				local attacker, hrp = playerRoot(model:GetAttribute("LastHitBy"))
				if hrp and behaviour.inArea(hrp.Position) then
					ctrl.aggro = attacker
					ctrl.target = attacker
					ctrl.lastSeen = hrp.Position
					ctrl.lookingSince = nil
				end
			end

			local staggerAt = model:GetAttribute("StaggerAt")
			if staggerAt ~= nil and staggerAt ~= ctrl.seenStaggerAt then
				ctrl.seenStaggerAt = staggerAt
				ctrl.recoverAfterStagger = ctrl.state == "windup" or ctrl.state == "recover"
				model:SetAttribute("AttackState", nil)
				setState("stagger", now)
				moveTo(torso.Position)
				local _, batterRoot = playerRoot(model:GetAttribute("StaggerBy"))
				if batterRoot then
					torso.AssemblyLinearVelocity = flatDirection(batterRoot.Position, torso.Position) * STAGGER_PUSH
				end
			end
		end

		-- Not busy: chase or attack the nearest noticed player, search for a
		-- lost one, otherwise wander
		local function decide(now)
			local best, bestHrp, bestSight, bestDistance = nil, nil, false, math.huge
			for _, player in ipairs(Players:GetPlayers()) do
				local hrp, distance, sight = notice(ctrl, player)
				if hrp and distance < bestDistance then
					best, bestHrp, bestSight, bestDistance = player, hrp, sight, distance
				end
			end

			if best then
				ctrl.target = best
				ctrl.lastSeen = bestHrp.Position
				ctrl.lookingSince = nil
				ctrl.goal = nil
				if bestSight and inReach(bestHrp.Position) then
					-- Telegraph: stop and wind up; the hit resolves after kind.windup
					moveTo(torso.Position)
					ctrl.attackTarget = best -- fixed: a hit from someone else doesn't redirect it
					ctrl.attackCharacter = best.Character -- a respawn during the wind-up is a miss
					model:SetAttribute("AttackState", "windup")
					setState("windup", now)
					return
				end
				if ctrl.state ~= "chase" then
					setState("chase", now)
				end
				chase(bestHrp, bestSight)
			elseif ctrl.lastSeen and not targetGone() then
				if ctrl.state ~= "search" then
					setState("search", now)
				end
				search(now)
			else
				ctrl.target, ctrl.aggro, ctrl.lastSeen, ctrl.lookingSince = nil, nil, nil, nil
				if ctrl.state ~= "wander" then
					setState("wander", now)
				end
				wander(now)
			end
		end

		while alive do
			task.wait(TICK)
			if not (alive and model.Parent and humanoid.Health > 0) then
				break
			end
			local now = os.clock()
			readHits(now)

			if ctrl.state == "windup" and now - ctrl.stateAt >= kind.windup then
				local victim = ctrl.attackTarget
				local landed = landsOn(victim, ctrl.attackCharacter)
				if landed then
					strike(victim)
					model:SetAttribute("AttackState", "strike")
				else
					model:SetAttribute("AttackState", "miss")
				end
				if landed and steal(victim) then
					flee(now, victim.Character:FindFirstChild("HumanoidRootPart").Position)
				else
					setState("recover", now)
				end
			elseif ctrl.state == "recover" and now - ctrl.stateAt >= kind.recover then
				model:SetAttribute("AttackState", nil)
				setState("chase", now)
			elseif ctrl.state == "flee" then
				model:SetAttribute("AttackState", nil) -- the strike showed for a tick
				if now - ctrl.stateAt >= FLEE_TIME then
					setState("wander", now)
				end
			elseif ctrl.state == "stagger" and now - ctrl.stateAt >= Config.CREATURE_STAGGER then
				setState(ctrl.recoverAfterStagger and "recover" or "chase", now)
				ctrl.recoverAfterStagger = false
			end

			if not BUSY[ctrl.state] then
				decide(now)
			end
		end
	end)

	return model
end

return EnemyAI
