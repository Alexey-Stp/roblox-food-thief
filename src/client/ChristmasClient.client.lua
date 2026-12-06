-- ChristmasClient.client.lua  (LocalScript in StarterPlayerScripts)
-- Local-only Christmas effects, active while workspace.SeasonalTheme is
-- "christmas" (set by the server's ChristmasDecor):
--   • Twinkles every bulb tagged "XmasLight" through a colour chase, and adds
--     a soft PointLight to every 4th bulb (lights stay local to this client)
--   • Pulses the glow of every star tagged "XmasStar"
--   • Falling snow from a local emitter that follows the camera

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local THEME = "christmas"
local LIGHT_TAG = "XmasLight"
local STAR_TAG = "XmasStar"
local TWINKLE_INTERVAL = 0.5 -- seconds between colour steps
local SNOW_HEIGHT = 45 -- studs above the camera
local SNOW_AREA = 160 -- width of the snowing square around the camera

local LIGHT_COLORS = {
	Color3.fromRGB(255, 60, 60),
	Color3.fromRGB(60, 220, 90),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(80, 150, 255),
	Color3.fromRGB(255, 120, 220),
}

local started = false

-- -------------------------------------------------------------------------
-- Twinkling bulbs
-- -------------------------------------------------------------------------
local bulbs = {}

local function addBulb(bulb)
	if not bulb:IsA("BasePart") then
		return
	end
	table.insert(bulbs, bulb)
	local index = bulb:GetAttribute("LightIndex") or #bulbs
	if index % 4 == 0 then
		local light = Instance.new("PointLight")
		light.Name = "TwinkleLight"
		light.Brightness = 1.5
		light.Range = 8
		light.Color = bulb.Color
		light.Parent = bulb
	end
end

local function twinkleLoop()
	local step = 0
	while true do
		step = step + 1
		for i = #bulbs, 1, -1 do
			local bulb = bulbs[i]
			if not bulb.Parent then
				table.remove(bulbs, i)
			else
				local index = bulb:GetAttribute("LightIndex") or i
				local color = LIGHT_COLORS[(index + step) % #LIGHT_COLORS + 1]
				bulb.Color = color
				-- A few random bulbs dim for a moment: the "twinkle"
				bulb.Transparency = (math.random() < 0.12) and 0.6 or 0
				local light = bulb:FindFirstChild("TwinkleLight")
				if light then
					light.Color = color
				end
			end
		end
		task.wait(TWINKLE_INTERVAL)
	end
end

-- -------------------------------------------------------------------------
-- Pulsing stars
-- -------------------------------------------------------------------------
local function starLoop()
	local t = 0
	while true do
		t = t + 0.05
		for _, star in ipairs(CollectionService:GetTagged(STAR_TAG)) do
			local glow = star:FindFirstChildOfClass("PointLight")
			if glow then
				glow.Brightness = 2.5 + math.sin(t * 2) * 1.5
			end
		end
		task.wait(0.05)
	end
end

-- -------------------------------------------------------------------------
-- Falling snow around the camera
-- -------------------------------------------------------------------------
local function startSnow()
	local cloud = Instance.new("Part")
	cloud.Name = "LocalSnowCloud"
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.Transparency = 1
	cloud.Size = Vector3.new(SNOW_AREA, 1, SNOW_AREA)
	cloud.Parent = workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Snowfall"
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Rate = 180
	emitter.Lifetime = NumberRange.new(9, 12)
	emitter.Speed = NumberRange.new(3, 6)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Acceleration = Vector3.new(0, -0.5, 0)
	emitter.Drag = 0.3
	emitter.Size = NumberSequence.new(0.25)
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emitter.LightEmission = 0.4
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.Parent = cloud

	-- Follow the camera; only move the cloud when the camera has travelled a
	-- bit, so the falling flakes don't all jump with it
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local target = camera.CFrame.Position + Vector3.new(0, SNOW_HEIGHT, 0)
		if (cloud.Position - target).Magnitude > 12 then
			cloud.Position = target
		end
	end)
end

-- -------------------------------------------------------------------------
-- Start once the server publishes the Christmas theme
-- -------------------------------------------------------------------------
local function start()
	if started or workspace:GetAttribute("SeasonalTheme") ~= THEME then
		return
	end
	started = true

	for _, bulb in ipairs(CollectionService:GetTagged(LIGHT_TAG)) do
		addBulb(bulb)
	end
	-- Bulbs that stream in later (or are built after this script starts)
	CollectionService:GetInstanceAddedSignal(LIGHT_TAG):Connect(addBulb)

	task.spawn(twinkleLoop)
	task.spawn(starLoop)
	startSnow()
end

workspace:GetAttributeChangedSignal("SeasonalTheme"):Connect(start)
start()
