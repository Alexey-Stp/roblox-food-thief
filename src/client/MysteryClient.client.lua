-- MysteryClient.client.lua  (LocalScript in StarterPlayerScripts)
-- The Christmas Mystery's world effects, on this player's screen only:
--   • Envelopes: messengers whose clue this player already has show a faded
--     envelope with no glow. Other players still see their own state
--   • Idle motion: the messengers bob gently and turn toward this player when
--     they come close. Moved locally, so each player sees them turn to them
--   • PlayFinale: Pip flies down over the Mystery Present, bursts into
--     sparkles, bobs for a while and fades away; for the child, fireworks go
--     up around the present and snow falls over it. Built locally, so only
--     the player who opened the present sees it
--   • Gold star: the child gets a ⭐ over her shoulder after the finale. Only
--     this client creates it, so nobody else sees it
-- State comes from MysteryUpdate (through EventState, as LetterUI needs it
-- too); nothing is sent back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryContent = require(Shared:WaitForChild("StoryContent"))
local BuildUtil = require(Shared:WaitForChild("BuildUtil"))
local eventsFolder = Shared:WaitForChild("Events")
local EventState = require(script.Parent:WaitForChild("EventState")) -- owns MysteryUpdate
local PlayFinale = eventsFolder:WaitForChild("PlayFinale")

local MESSENGER_TAG = "MysteryMessenger" -- matches MysteryModels.MESSENGER_TAG
local STAR_NAME = "MysteryGoldStar"
local GOLD = Color3.fromRGB(255, 210, 80)
local PINK = Color3.fromRGB(255, 120, 170)

local PIP_PIXEL = 0.8 -- studs per block of PIXEL_ART.pip
local FLY_FROM = Vector3.new(0, 40, 0) -- above the present
local FLY_TO = Vector3.new(0, 6, 0)
local FLY_TIME = 4
local BOB_TIME = 20
local FADE_TIME = 2
-- The child's finale snow: a cloud over the present that snows while Pip is
-- there, then stops and is removed once the last flakes have landed
local FINALE_SNOW_HEIGHT = 30 -- studs above the present
local FINALE_SNOW_AREA = 50
local FINALE_SNOW_RATE = 400 -- flakes a second
local FINALE_SNOW_LINGER = 12 -- seconds: the snowfall emitter's longest flake lifetime

local found = {} -- [clueId] = true
local showStar = false
local playing = false

-- -------------------------------------------------------------------------
-- Envelopes
-- -------------------------------------------------------------------------
local function dimEnvelope(model)
	if not found[model:GetAttribute("MessengerId")] then
		return
	end
	local envelope = model:FindFirstChild("Envelope")
	if not envelope then
		return
	end
	envelope.Transparency = 0.6
	local glow = envelope:FindFirstChild("EnvelopeGlow")
	if glow then
		glow.Enabled = false
	end
end

local function dimAllEnvelopes()
	for _, model in ipairs(CollectionService:GetTagged(MESSENGER_TAG)) do
		dimEnvelope(model)
	end
end

-- -------------------------------------------------------------------------
-- Idle motion
-- -------------------------------------------------------------------------
local IDLE_TURN_RANGE = 15 -- studs: closer than this, the animal turns to you
local IDLE_MAX_TURN = math.rad(70)
local IDLE_TURN_RATE = 4 -- how quickly it turns
local IDLE_BOB = 0.15 -- studs up and down
local IDLE_ACTIVE_RANGE = 150 -- animals farther from the camera stay still

local idlers = {} -- [model] = { rest = CFrame, yaw, phase, parts = { [part] = offset from rest } }

local function addIdler(model)
	if idlers[model] then
		return
	end
	local body = model:FindFirstChild("Body") or model:WaitForChild("Body", 5)
	local face = model:GetAttribute("Face") -- set by MysteryModels
	if not body or not model.Parent or typeof(face) ~= "Vector3" or face.Magnitude < 0.5 then
		return
	end
	local rest = CFrame.lookAt(body.Position, body.Position + face)
	local idler = { rest = rest, yaw = 0, phase = math.random() * 2 * math.pi, parts = {} }
	-- Each part keeps its offset from the rest pose. Parts that replicate
	-- later arrive in the rest pose, so their offset is right too
	local function track(part)
		if part:IsA("BasePart") then
			idler.parts[part] = rest:ToObjectSpace(part.CFrame)
		end
	end
	for _, part in ipairs(model:GetDescendants()) do
		track(part)
	end
	model.DescendantAdded:Connect(track)
	idlers[model] = idler
end

local function idleStep(dt)
	local camera = workspace.CurrentCamera
	if not camera or next(idlers) == nil then
		return
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local now = os.clock()
	for _, idler in pairs(idlers) do
		local restPos = idler.rest.Position
		if (camera.CFrame.Position - restPos).Magnitude <= IDLE_ACTIVE_RANGE then
			local targetYaw = 0
			local toPlayer = root and (root.Position - restPos) * Vector3.new(1, 0, 1)
			if toPlayer and toPlayer.Magnitude > 0.5 and toPlayer.Magnitude <= IDLE_TURN_RANGE then
				local look = idler.rest.LookVector
				local dir = toPlayer.Unit
				-- Signed angle from the rest facing to the player, around the vertical
				targetYaw = math.clamp(math.atan2(look:Cross(dir).Y, look:Dot(dir)), -IDLE_MAX_TURN, IDLE_MAX_TURN)
			end
			idler.yaw = idler.yaw + (targetYaw - idler.yaw) * math.min(1, dt * IDLE_TURN_RATE)
			local bob = math.sin(now * 2 + idler.phase) * IDLE_BOB
			local pose = idler.rest * CFrame.new(0, bob, 0) * CFrame.Angles(0, idler.yaw, 0)
			for part, offset in pairs(idler.parts) do
				if part.Parent then
					part.CFrame = pose * offset
				else
					idler.parts[part] = nil
				end
			end
		end
	end
end

RunService.Heartbeat:Connect(idleStep)

CollectionService:GetInstanceRemovedSignal(MESSENGER_TAG):Connect(function(model)
	idlers[model] = nil
end)

CollectionService:GetInstanceAddedSignal(MESSENGER_TAG):Connect(function(model)
	-- The envelope can replicate just after the tagged model
	task.spawn(function()
		local envelope = model:WaitForChild("Envelope", 5)
		if envelope then
			envelope:WaitForChild("EnvelopeGlow", 5)
		end
		dimEnvelope(model)
		addIdler(model)
	end)
end)

for _, model in ipairs(CollectionService:GetTagged(MESSENGER_TAG)) do
	task.spawn(addIdler, model)
end

-- -------------------------------------------------------------------------
-- Gold star over the child's shoulder
-- -------------------------------------------------------------------------
local function addStar(character)
	if not showStar or not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 10)
	if not root or root:FindFirstChild(STAR_NAME) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = STAR_NAME
	gui.Size = UDim2.new(1.2, 0, 1.2, 0)
	gui.StudsOffset = Vector3.new(1.5, 2.5, 0)
	gui.LightInfluence = 0
	gui.Adornee = root

	local star = Instance.new("TextLabel")
	star.Size = UDim2.new(1, 0, 1, 0)
	star.BackgroundTransparency = 1
	star.Font = Enum.Font.GothamBold
	star.Text = "⭐"
	star.TextScaled = true
	star.TextColor3 = GOLD
	star.Parent = gui

	gui.Parent = root
end

localPlayer.CharacterAdded:Connect(addStar)

-- -------------------------------------------------------------------------
-- Pip's finale scene
-- -------------------------------------------------------------------------

-- The direction from point to the camera, snapped to the nearest horizontal
-- axis: buildPixelArt lays blocks along world axes only.
local function facingCamera(point)
	local camera = workspace.CurrentCamera
	local offset = camera and (camera.CFrame.Position - point) or Vector3.new(0, 0, 1)
	if math.abs(offset.X) > math.abs(offset.Z) then
		return Vector3.new(offset.X >= 0 and 1 or -1, 0, 0)
	end
	return Vector3.new(0, 0, offset.Z >= 0 and 1 or -1)
end

-- Pip's block art centred on centre, facing toward facing. The invisible
-- Core part is the PrimaryPart that PivotTo moves.
local function buildPip(centre, facing)
	local art = StoryContent.PIXEL_ART.pip
	local cols, rows = #art.rows[1], #art.rows
	local up = Vector3.new(0, 1, 0)
	local right = up:Cross(facing)

	local model = Instance.new("Model")
	model.Name = "PipFinale"
	local core = BuildUtil.makePart({
		Name = "Core",
		Size = Vector3.new(1, 1, 1),
		Position = centre,
		Transparency = 1,
		decor = true,
		Parent = model,
	})
	model.PrimaryPart = core
	BuildUtil.buildPixelArt({
		rows = art.rows,
		palette = art.palette,
		origin = centre - right * ((cols - 1) * PIP_PIXEL / 2) + up * ((rows - 1) * PIP_PIXEL / 2),
		pixelSize = PIP_PIXEL,
		right = right,
		up = up,
		name = "Pip",
		parent = model,
		decor = true,
	})
	model.Parent = workspace
	return model, core
end

local function sparkleEmitter(parent)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "PipSparkles"
	sparkles.Color = ColorSequence.new(GOLD, PINK)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.5, 0)
	sparkles.Lifetime = NumberRange.new(1, 2)
	sparkles.Speed = NumberRange.new(4, 10)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Rate = 6
	sparkles.Parent = parent

	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Brightness = 2
	light.Range = 16
	light.Parent = parent
	return sparkles, light
end

-- -------------------------------------------------------------------------
-- Fireworks (the child's finale only): neon balls rise from around the
-- present and burst into sparks. Plain parts, no assets
-- -------------------------------------------------------------------------
local FIREWORK_COLORS = {
	GOLD,
	PINK,
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(140, 255, 150),
	Color3.fromRGB(255, 255, 255),
}
local FIREWORK_COUNT = 8
local FIREWORK_GAP = 0.6 -- seconds between launches
local FIREWORK_RISE = 1 -- seconds from launch to burst
local FIREWORK_BURST = 1.5 -- seconds the sparks fly and fade
local FIREWORK_SPARKS = 14
local FIREWORK_SPREAD = 9 -- studs the sparks fly out

local function neonBall(parent, position, size, color)
	return BuildUtil.makePart({
		Name = "Spark",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		Position = position,
		Color = color,
		Material = Enum.Material.Neon,
		decor = true,
		Parent = parent,
	})
end

-- One rocket at t seconds after its launch. Returns true once it is gone.
local function stepRocket(rocket, t, rng, parent)
	if t < FIREWORK_RISE then
		rocket.ball = rocket.ball or neonBall(parent, rocket.from, 0.8, rocket.color)
		rocket.ball.Position = rocket.from:Lerp(rocket.peak, t / FIREWORK_RISE)
		return false
	end
	if rocket.ball then
		rocket.ball:Destroy()
		rocket.ball = nil
	end
	if t >= FIREWORK_RISE + FIREWORK_BURST then
		for _, spark in ipairs(rocket.sparks or {}) do
			spark.part:Destroy()
		end
		return true
	end
	if not rocket.sparks then
		rocket.sparks = {}
		for _ = 1, FIREWORK_SPARKS do
			local part = neonBall(parent, rocket.peak, 0.5, rocket.color)
			table.insert(rocket.sparks, { part = part, dir = rng:NextUnitVector() })
		end
		rocket.light = Instance.new("PointLight")
		rocket.light.Color = rocket.color
		rocket.light.Range = 20
		rocket.light.Parent = rocket.sparks[1].part
	end
	local a = (t - FIREWORK_RISE) / FIREWORK_BURST
	local out = 1 - (1 - a) * (1 - a) -- fast at first, then slowing
	for _, spark in ipairs(rocket.sparks) do
		spark.part.Position = rocket.peak + spark.dir * (FIREWORK_SPREAD * out) - Vector3.new(0, 2 * a * a, 0)
		spark.part.Transparency = a
	end
	rocket.light.Brightness = 3 * (1 - a)
	return false
end

local function launchFireworks(centre)
	local rng = Random.new()
	local model = Instance.new("Model")
	model.Name = "MysteryFireworks"
	model.Parent = workspace

	local rockets = {}
	for i = 1, FIREWORK_COUNT do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local radius = rng:NextNumber(6, 12)
		local from = centre + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		table.insert(rockets, {
			launchAt = (i - 1) * FIREWORK_GAP,
			from = from,
			peak = from + Vector3.new(0, rng:NextNumber(22, 32), 0),
			color = FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)],
		})
	end

	local startedAt = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local now = os.clock() - startedAt
		local running = false
		for _, rocket in ipairs(rockets) do
			if not rocket.done then
				running = true
				local t = now - rocket.launchAt
				if t >= 0 then
					rocket.done = stepRocket(rocket, t, rng, model)
				end
			end
		end
		if not running then
			connection:Disconnect()
			model:Destroy()
		end
	end)
end

local function playFinale(payload)
	if playing then
		return -- one scene at a time
	end
	local position = type(payload) == "table" and payload.position
	if typeof(position) ~= "Vector3" then
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		position = root.Position
	end
	local forChild = type(payload) == "table" and payload.variant == "child"
	local burstSize = forChild and 90 or 45
	playing = true

	local start = position + FLY_FROM
	local target = position + FLY_TO
	local model, core = buildPip(start, facingCamera(target))
	local pixels = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part ~= core then
			table.insert(pixels, part)
		end
	end
	local sparkles, light = sparkleEmitter(core)

	local startedAt = os.clock()
	local burst = false
	local snow = nil
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - startedAt
		if t < FLY_TIME then
			local a = t / FLY_TIME
			a = 1 - (1 - a) * (1 - a) -- ease out: slows down as Pip arrives
			model:PivotTo(CFrame.new(start:Lerp(target, a)))
		elseif t < FLY_TIME + BOB_TIME then
			if not burst then
				burst = true
				sparkles:Emit(burstSize)
				if forChild then
					launchFireworks(position)
					snow = BuildUtil.makeSnowCloud({
						name = "FinaleSnow",
						area = FINALE_SNOW_AREA,
						position = position + Vector3.new(0, FINALE_SNOW_HEIGHT, 0),
						rate = FINALE_SNOW_RATE,
						parent = workspace,
					})
				end
			end
			local bob = math.sin((t - FLY_TIME) * 2) * 0.6
			model:PivotTo(CFrame.new(target + Vector3.new(0, bob, 0)))
		elseif t < FLY_TIME + BOB_TIME + FADE_TIME then
			local alpha = (t - FLY_TIME - BOB_TIME) / FADE_TIME
			sparkles.Enabled = false
			light.Brightness = 2 * (1 - alpha)
			for _, part in ipairs(pixels) do
				part.Transparency = alpha
			end
		else
			connection:Disconnect()
			model:Destroy()
			if snow then
				snow:FindFirstChild("Snowfall").Enabled = false
				task.delay(FINALE_SNOW_LINGER, function()
					snow:Destroy()
				end)
			end
			playing = false
		end
	end)
end

PlayFinale.OnClientEvent:Connect(playFinale)

-- -------------------------------------------------------------------------
-- Server state
-- -------------------------------------------------------------------------
EventState.get("MysteryUpdate").subscribe(function(payload)
	found = {}
	if type(payload.found) == "table" then
		for _, clueId in ipairs(payload.found) do
			found[clueId] = true
		end
	end
	dimAllEnvelopes()
	showStar = payload.isChild == true and payload.finaleDone == true
	task.spawn(addStar, localPlayer.Character) -- it may wait for the root; subscribers must not yield
end)
