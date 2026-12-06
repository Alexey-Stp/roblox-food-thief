-- AirplaneSystem.lua
-- Periodically (every AIRPLANE_INTERVAL_MIN–MAX s) an airplane flies across the
-- map at high altitude and drops food items that can be collected.
--
-- Split of responsibilities:
--   • Server: schedules flights, computes the plane's position from elapsed
--     time, and spawns the food drops (gameplay-relevant).
--   • Clients (AirplaneClient.client.lua): build and animate the airplane
--     model locally from the AirplaneFlight event — no per-frame replication.

local Workspace = game:GetService("Workspace")

local ToolUtil = require(script.Parent.ToolUtil)
local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))

local AirplaneSystem = {}

local Config = nil
local RemoteEvents = nil

local inFlight = false

-- -------------------------------------------------------------------------
-- Drop one food item below the airplane
-- -------------------------------------------------------------------------
local function dropFood(planePos)
	local foods = ToolUtil.spawnableFoodTypes(Config.FOOD_TYPES)
	local ft = foods[math.random(1, #foods)]

	-- Air-drop food gives no stealth Score (it's freely available)
	-- but can be sold / stored like any other food.
	ToolUtil.spawnFoodPickup({
		foodType = ft,
		-- Horizontal scatter so drops feel natural
		position = planePos + Vector3.new(math.random(-6, 6), -8, math.random(-6, 6)),
		name = ft.name .. "_AirDrop",
		actionKey = "prompt.collect",
		objectKey = "prompt.air_drop",
		params = { food = Locale.ref("food." .. ft.name) },
		lifetime = Config.AIRPLANE_FOOD_DESPAWN,
		maxCarried = Config.MAX_FOOD_CARRIED,
		remoteEvents = RemoteEvents,
	})
end

-- -------------------------------------------------------------------------
-- Single flight
-- -------------------------------------------------------------------------
local function runFlight()
	if inFlight then
		return
	end
	inFlight = true

	-- Random Z lane outside the hotel footprint (biased toward map edges),
	-- clear of the Sky Elevator's glass shaft
	local zOptions = {}
	local shaft = Config.SKY_ELEVATOR_POS
	local function addLane(z)
		if not shaft or math.abs(z - shaft.Z) >= 40 then
			table.insert(zOptions, z)
		end
	end
	for z = -480, -200, 30 do
		addLane(z)
	end
	for z = 200, 480, 30 do
		addLane(z)
	end
	local zPos = zOptions[math.random(1, #zOptions)]

	local startPos = Vector3.new(Config.AIRPLANE_SPAWN_X, Config.AIRPLANE_ALTITUDE, zPos)
	local endPos = Vector3.new(Config.AIRPLANE_END_X, Config.AIRPLANE_ALTITUDE, zPos)
	local duration = (endPos - startPos).Magnitude / Config.AIRPLANE_SPEED

	-- Clients animate using the shared server clock
	RemoteEvents.AirplaneFlight:FireAllClients(startPos, endPos, Workspace:GetServerTimeNow(), duration)

	-- Drops happen at fixed points in time along the route (wall-clock based,
	-- so server lag does not slow the plane down)
	local startClock = os.clock()
	local nextDrop = Config.AIRPLANE_DROP_INTERVAL
	while nextDrop < duration do
		local waitFor = nextDrop - (os.clock() - startClock)
		if waitFor > 0 then
			task.wait(waitFor)
		end
		dropFood(startPos:Lerp(endPos, nextDrop / duration))
		nextDrop = nextDrop + Config.AIRPLANE_DROP_INTERVAL
	end

	local remaining = duration - (os.clock() - startClock)
	if remaining > 0 then
		task.wait(remaining)
	end
	inFlight = false
end

-- -------------------------------------------------------------------------
-- Scheduler loop
-- -------------------------------------------------------------------------
local function schedulerLoop()
	while true do
		task.wait(math.random(Config.AIRPLANE_INTERVAL_MIN, Config.AIRPLANE_INTERVAL_MAX))
		runFlight()
	end
end

-- -------------------------------------------------------------------------
-- Public API
-- -------------------------------------------------------------------------

function AirplaneSystem.init(config, remoteEvents)
	Config = config
	RemoteEvents = remoteEvents
end

function AirplaneSystem.start()
	task.spawn(schedulerLoop)
end

return AirplaneSystem
