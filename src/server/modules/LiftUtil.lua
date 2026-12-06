-- LiftUtil.lua
-- Stateless builder for multi-stop glass elevators (Sky Elevator, castle and
-- tower lifts). Each lift keeps its own state in closures; the module has none.
--
-- The cab follows the hotel-lift pattern: an unanchored platform driven by a
-- servo PrismaticConstraint, so physics carries the riders (no CFrame writes
-- on client-owned characters). The cab walls, roof and buttons are welded to
-- the platform. The door side is open at a stop and becomes a solid glass
-- door while moving.
--
--   local lift = LiftUtil.build(parent, {
--     name = "SkyElevator", title = "lift.sky_elevator",
--     position = Vector3.new(0, 0, 285),      -- cab centre (X/Z; heights come from stops)
--     stops = { { y = 0.5, label = "lift.stop.ground" }, { y = 300, label = "lift.stop.sky_castle" } },
--     doorSide = "south",                     -- north/south/east/west (+Z/-Z/+X/-X)
--     size = 12, height = 10, speed = 25,     -- speed is capped at MAX_SPEED
--     shaft = true,                           -- false: no glass shaft (e.g. inside a tower)
--     callOffset = 8.5,                       -- call buttons: distance out of the door side
--     onArrive = function(stopIndex, riders) end, -- riders who reached the stop
--     onDepart = function(fromIndex, toIndex, riders) end,
--   })
--   lift.moveTo(2); lift.call(2); lift.currentStop(); lift.isMoving(); lift.riders()
--   (call = a call button: goes now, or remembers the stop until the cab is free)
--
-- title and the stop labels are Strings keys, so each client shows its own
-- language (text that is no key shows as it is).
-- Stops must be listed bottom to top; the cab is built at stop 1.
-- Riders (players whose HumanoidRootPart is inside the cab when it leaves) get
-- the Player attribute RidingLift = true until it arrives, so FlyingCarpet's
-- speed check leaves them alone. A rider who slipped through the floor on the
-- way is teleported onto the destination stop.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BuildUtil = require(Shared:WaitForChild("BuildUtil"))
local Locale = require(Shared:WaitForChild("Locale"))
local ToolUtil = require(script.Parent.ToolUtil)

local LiftUtil = {}

LiftUtil.MAX_SPEED = 25 -- studs/s: faster rides throw riders around
LiftUtil.RIDING_ATTRIBUTE = "RidingLift"

local DEFAULT_SIZE = 12
local DEFAULT_HEIGHT = 10
local DEFAULT_SPEED = 20
local DEFAULT_COOLDOWN = 1.5 -- seconds at a stop before it can leave again (time to step out)
local ARRIVAL_SLACK = 0.4 -- extra seconds for the servo to settle

local WALL = 0.5
local GLASS_COLOR = Color3.fromRGB(170, 220, 255)
local FRAME_COLOR = Color3.fromRGB(230, 200, 120)

-- Destination prompts that are shown together get different keys.
local PROMPT_KEYS = { Enum.KeyCode.E, Enum.KeyCode.R, Enum.KeyCode.T, Enum.KeyCode.Y }
local GAMEPAD_KEYS = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonR1 }

-- dir: the door side's outward direction; right: along the wall, seen from inside;
-- face: the NormalId that points along dir (axis-aligned parts)
local SIDES = {
	north = { dir = Vector3.new(0, 0, 1), right = Vector3.new(-1, 0, 0), face = Enum.NormalId.Back },
	south = { dir = Vector3.new(0, 0, -1), right = Vector3.new(1, 0, 0), face = Enum.NormalId.Front },
	east = { dir = Vector3.new(1, 0, 0), right = Vector3.new(0, 0, 1), face = Enum.NormalId.Right },
	west = { dir = Vector3.new(-1, 0, 0), right = Vector3.new(0, 0, -1), face = Enum.NormalId.Left },
}
local OPPOSITE = { north = "south", south = "north", east = "west", west = "east" }

local function absVec(v)
	return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

-- Size of a wall slab lying across dir: thin along dir, wide along the side
local function wallSize(dir, width, height)
	local across = absVec(Vector3.new(dir.Z, 0, dir.X)) -- perpendicular, horizontal
	return across * width + Vector3.new(0, height, 0) + absVec(dir) * WALL
end

local function weld(part, to)
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = part
	w.Parent = part
end

local function hrpOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

function LiftUtil.build(parent, opts)
	local stops = opts.stops
	assert(type(stops) == "table" and #stops >= 2, "LiftUtil.build needs at least two stops")
	local sideName = opts.doorSide or "south"
	local side = SIDES[sideName]
	local back = SIDES[OPPOSITE[sideName]]
	local size = opts.size or DEFAULT_SIZE
	local height = opts.height or DEFAULT_HEIGHT
	local speed = math.min(opts.speed or DEFAULT_SPEED, LiftUtil.MAX_SPEED)
	local cooldown = opts.cooldown or DEFAULT_COOLDOWN
	local title = opts.title or "Elevator"
	local half = size / 2
	local callOffset = opts.callOffset or (half + 2.5)

	local x, z = opts.position.X, opts.position.Z
	local baseY = stops[1].y
	local function stopPosition(index)
		return Vector3.new(x, stops[index].y, z)
	end

	local model = Instance.new("Model")
	model.Name = opts.name or "Lift"
	model.Parent = parent

	-- -----------------------------------------------------------------------
	-- Cab (built at stop 1; everything welded to the platform)
	-- -----------------------------------------------------------------------
	local floorCentre = Vector3.new(x, baseY - 0.5, z)
	local platform = BuildUtil.makePart({
		Name = "LiftPlatform",
		Size = Vector3.new(size, 1, size),
		Position = floorCentre,
		Color = FRAME_COLOR,
		Material = Enum.Material.Metal,
		Anchored = false,
		Parent = model,
	})

	local function cabPart(props)
		props.Anchored = false
		props.Massless = true
		props.Parent = model
		local part = BuildUtil.makePart(props)
		weld(part, platform)
		return part
	end

	local wallY = baseY + height / 2
	for name, s in pairs(SIDES) do
		if name ~= sideName then
			cabPart({
				Name = "CabWall",
				Size = wallSize(s.dir, size, height),
				Position = Vector3.new(x, wallY, z) + s.dir * (half - WALL / 2),
				Color = GLASS_COLOR,
				Material = Enum.Material.Glass,
				Transparency = 0.6,
			})
		end
	end

	-- Open at a stop, solid while moving
	local door = cabPart({
		Name = "CabDoor",
		Size = wallSize(side.dir, size, height),
		Position = Vector3.new(x, wallY, z) + side.dir * (half - WALL / 2),
		Color = GLASS_COLOR,
		Material = Enum.Material.Glass,
		Transparency = 1,
		CanCollide = false,
	})

	local roof = cabPart({
		Name = "CabRoof",
		Size = Vector3.new(size, 0.6, size),
		Position = Vector3.new(x, baseY + height + 0.3, z),
		Color = FRAME_COLOR,
		Material = Enum.Material.Metal,
	})
	local lamp = Instance.new("PointLight")
	lamp.Brightness = 1.2
	lamp.Range = size
	lamp.Color = Color3.fromRGB(255, 240, 210)
	lamp.Parent = roof

	-- Invisible anchored base the platform slides along
	local liftBase = BuildUtil.makePart({
		Name = "LiftBase",
		Size = Vector3.new(1, 1, 1),
		Position = floorCentre,
		Transparency = 1,
		decor = true,
		Parent = model,
	})
	local baseAttachment = Instance.new("Attachment")
	baseAttachment.Axis = Vector3.new(0, 1, 0)
	baseAttachment.SecondaryAxis = Vector3.new(1, 0, 0)
	baseAttachment.Parent = liftBase
	local platformAttachment = Instance.new("Attachment")
	platformAttachment.Axis = Vector3.new(0, 1, 0)
	platformAttachment.SecondaryAxis = Vector3.new(1, 0, 0)
	platformAttachment.Parent = platform

	local travel = stops[#stops].y - baseY
	local servo = Instance.new("PrismaticConstraint")
	servo.Name = "LiftServo"
	servo.Attachment0 = baseAttachment
	servo.Attachment1 = platformAttachment
	servo.ActuatorType = Enum.ActuatorType.Servo
	servo.ServoMaxForce = math.huge
	servo.Speed = speed
	servo.LimitsEnabled = true
	servo.LowerLimit = 0
	servo.UpperLimit = travel
	servo.TargetPosition = 0
	servo.Parent = platform

	-- Server simulates the lift so no client can own (and teleport) it
	ToolUtil.claimNetworkOwnership(platform)

	-- -----------------------------------------------------------------------
	-- Glass shaft (decor: the cab walls keep riders in)
	-- -----------------------------------------------------------------------
	if opts.shaft ~= false then
		local shaftHeight = travel + height + 2
		local shaftY = baseY + shaftHeight / 2
		local postOffset = half + 1
		for _, corner in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
			BuildUtil.makePart({
				Name = "ShaftPost",
				Size = Vector3.new(1, shaftHeight, 1),
				Position = Vector3.new(x + corner[1] * postOffset, shaftY, z + corner[2] * postOffset),
				Color = FRAME_COLOR,
				Material = Enum.Material.Metal,
				Parent = model,
			})
		end
		for name, s in pairs(SIDES) do
			if name ~= sideName then
				BuildUtil.makePart({
					Name = "ShaftGlass",
					Size = wallSize(s.dir, size + 1, shaftHeight),
					Position = Vector3.new(x, shaftY, z) + s.dir * (half + 1),
					Color = GLASS_COLOR,
					Material = Enum.Material.Glass,
					Transparency = 0.8,
					decor = true,
					Parent = model,
				})
			end
		end
	end

	-- -----------------------------------------------------------------------
	-- State
	-- -----------------------------------------------------------------------
	local current = 1 -- stop index, nil while moving
	local moving = false
	local lastArrival = nil -- os.clock() of the last arrival (nil = never moved)
	local pendingStop = nil -- a stop that called while the cab was busy
	local destinationPrompts = {}
	local callPrompts = {}

	local lift = {
		model = model,
		platform = platform,
		servo = servo,
		door = door,
		stops = stops,
		destinationPrompts = destinationPrompts,
		callPrompts = callPrompts,
	}

	-- True when the player's HumanoidRootPart is inside the cab right now
	local function inCab(player)
		local hrp = hrpOf(player)
		if not hrp then
			return false
		end
		local p = hrp.Position
		local floorTop = platform.Position.Y + 0.5
		return math.abs(p.X - platform.Position.X) <= half
			and math.abs(p.Z - platform.Position.Z) <= half
			and p.Y >= floorTop - 1
			and p.Y <= floorTop + height
	end

	-- Players whose HumanoidRootPart is inside the cab right now
	function lift.riders()
		local found = {}
		for _, player in ipairs(Players:GetPlayers()) do
			if inCab(player) then
				table.insert(found, player)
			end
		end
		return found
	end

	function lift.currentStop()
		return current
	end

	function lift.isMoving()
		return moving
	end

	-- Shows "Go to …" for every stop except the current one (none while
	-- moving), and "Call" everywhere except where the cab is parked
	local function refreshButtons()
		for index, prompt in pairs(callPrompts) do
			prompt.Enabled = index ~= current
		end
		local slot = 0
		for index, prompt in ipairs(destinationPrompts) do
			local enabled = not moving and index ~= current
			prompt.Enabled = enabled
			if enabled then
				slot = slot + 1
				prompt.KeyboardKeyCode = PROMPT_KEYS[slot] or Enum.KeyCode.E
				prompt.GamepadKeyCode = GAMEPAD_KEYS[slot] or Enum.KeyCode.ButtonX
			end
		end
	end

	local function setDoorClosed(closed)
		door.CanCollide = closed
		door.Transparency = closed and 0.6 or 1
	end

	local function arrive(index, riders)
		moving = false
		current = index
		lastArrival = os.clock()
		setDoorClosed(false)

		-- The riders who reached the stop: still in the cab, or slipped through
		-- the floor on the way and put onto the stop. Not those who died and
		-- respawned elsewhere, jumped out or left the game
		local stopPos = stopPosition(index)
		local arrived = {}
		for _, player in ipairs(riders) do
			player:SetAttribute(LiftUtil.RIDING_ATTRIBUTE, nil)
			local hrp = hrpOf(player)
			if hrp then
				local p = hrp.Position
				local underCab = math.abs(p.X - x) <= half + 2 and math.abs(p.Z - z) <= half + 2
				if underCab and p.Y < stopPos.Y - 4 then
					ToolUtil.teleport(player, CFrame.new(stopPos + Vector3.new(0, 3, 0)))
					table.insert(arrived, player)
				elseif inCab(player) then
					table.insert(arrived, player)
				end
			end
		end

		refreshButtons()
		if opts.onArrive then
			opts.onArrive(index, arrived)
		end
		if pendingStop then
			task.delay(cooldown + 0.1, lift.servePending)
		end
	end

	-- Sends the cab to a stop. Returns true when the trip started.
	function lift.moveTo(index)
		if moving or not stops[index] or index == current then
			return false
		end
		local now = os.clock()
		if lastArrival and now - lastArrival < cooldown then
			return false
		end

		local from = current
		local riders = lift.riders()
		for _, player in ipairs(riders) do
			player:SetAttribute(LiftUtil.RIDING_ATTRIBUTE, true)
		end
		moving = true
		current = nil
		setDoorClosed(true)
		refreshButtons()

		servo.TargetPosition = stops[index].y - baseY
		local duration = math.abs(stops[index].y - stops[from].y) / speed + ARRIVAL_SLACK
		if opts.onDepart then
			opts.onDepart(from, index, riders)
		end
		task.delay(duration, function()
			arrive(index, riders)
		end)
		return true
	end

	-- Goes to the stop that called while the cab was busy, if any. A call the
	-- cab can't take yet is kept: arrive() serves it after a trip that started
	-- first, and a parked cab still in its wait tries again
	function lift.servePending()
		local target = pendingStop
		if target == nil then
			return
		end
		if target == current or lift.moveTo(target) then
			pendingStop = nil
		elseif not moving then
			task.delay(cooldown + 0.1, lift.servePending)
		end
	end

	-- A call button: come now, or as soon as the cab is free
	function lift.call(index)
		if not stops[index] or index == current or lift.moveTo(index) then
			return
		end
		local waiting = pendingStop ~= nil
		pendingStop = index
		if not moving and not waiting then
			task.delay(cooldown + 0.1, lift.servePending) -- parked, waiting for riders to step out
		end
	end

	-- -----------------------------------------------------------------------
	-- Destination buttons (back wall, inside the cab)
	-- -----------------------------------------------------------------------
	local backWallInner = Vector3.new(x, baseY + 4, z) + back.dir * (half - WALL - 0.2)
	for index, stop in ipairs(stops) do
		local offset = (index - (#stops + 1) / 2) * 3
		local buttonPart = cabPart({
			Name = "LiftButton_" .. index,
			Size = wallSize(back.dir, 2.4, 1.6) - absVec(back.dir) * 0.2,
			Position = backWallInner + back.right * offset,
			Color = Color3.fromRGB(255, 210, 80),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		BuildUtil.addLabel(buttonPart, side.face, { key = stop.label }, Color3.fromRGB(60, 30, 0))

		local prompt = BuildUtil.makePrompt(buttonPart, {
			Name = "GoPrompt",
			actionKey = "lift.go_to",
			objectKey = title,
			params = { stop = Locale.ref(stop.label) },
			Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow,
			MaxActivationDistance = size,
			HoldDuration = 0,
		})
		-- The prompt reaches past the open door: only a rider can send the cab
		prompt.Triggered:Connect(function(player)
			if player and inCab(player) then
				lift.moveTo(index)
			end
		end)
		destinationPrompts[index] = prompt
	end

	-- -----------------------------------------------------------------------
	-- Call buttons (beside the doorway at every stop)
	-- -----------------------------------------------------------------------
	for index, stop in ipairs(stops) do
		local callPart = BuildUtil.makePart({
			Name = "LiftCall_" .. index,
			Size = Vector3.new(1.2, 4, 1.2),
			Position = stopPosition(index) + side.dir * callOffset + side.right * (half + 1) + Vector3.new(0, 2, 0),
			Color = Color3.fromRGB(255, 210, 80),
			Material = Enum.Material.Neon,
			Parent = model,
		})
		local prompt = BuildUtil.makePrompt(callPart, {
			Name = "CallPrompt",
			actionKey = "lift.call",
			objectKey = stop.label,
			params = { title = Locale.ref(title) },
			MaxActivationDistance = 10,
		})
		prompt.Triggered:Connect(function()
			lift.call(index)
		end)
		callPrompts[index] = prompt
	end

	refreshButtons()
	return lift
end

return LiftUtil
