-- CreatureFX.client.lua  (LocalScript in StarterPlayerScripts)
-- Local telegraph for creature attacks, so every player sees a wind-up coming
-- and can dodge it. EnemyAI only sets the model attribute AttackState
-- ("windup", then "strike" or "miss", then nil); this script draws:
--   • windup: a red "!" over the Head, brighter eyes and a low growl
--   • strike: a brief red Highlight
--   • strike / miss: the "!" goes away
--   • nil: everything removed and the eyes restored
--   • a small white spark whenever a creature's health drops (it was hit)
-- By kind (the CreatureKind attribute): a ghost's "!" fades in, and a bat
-- squeaks instead of growling. While a ghost carries stolen food (the
-- CarryingFood attribute) a food icon bobs over its head.
-- It never changes server state.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GROWL_SOUND = "rbxassetid://5943191636" -- the game's hit sound: pitched down to growl, up to squeak
local GROWL_SPEED = 0.5
local SQUEAK_SPEED = 2.4
local WINDUP_EYE_BRIGHTNESS = 8
local STRIKE_FLASH = 0.15 -- seconds the strike Highlight shows
local MARK_NAME = "AttackMark"
local GHOST_FADE_IN = 0.35 -- seconds a ghost's "!" takes to appear
local CARRY_NAME = "CarryMark"
local CARRY_HEIGHT = 3.5 -- studs above the Head
local BOB_HEIGHT = 0.3
local BOB_SPEED = 4 -- radians per second

local savedBrightness = {} -- creature model -> eye brightness before the wind-up
local tracked = {} -- creature model -> true
local carrying = {} -- ghost model -> its bobbing food BillboardGui

local function eyeLight(model)
	local head = model:FindFirstChild("Head")
	return head and head:FindFirstChild("EyeGlow")
end

local function clearMark(model)
	local head = model:FindFirstChild("Head")
	local mark = head and head:FindFirstChild(MARK_NAME)
	if mark then
		mark:Destroy()
	end
end

local function showMark(head, fadeIn)
	if head:FindFirstChild(MARK_NAME) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = MARK_NAME
	gui.Size = UDim2.new(2, 0, 2, 0)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = "!"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 40, 40)
	label.TextStrokeTransparency = 0
	label.Parent = gui
	gui.Parent = head
	if fadeIn then
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		TweenService:Create(label, TweenInfo.new(GHOST_FADE_IN), { TextTransparency = 0, TextStrokeTransparency = 0 })
			:Play()
	end
end

local function windup(model)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local kind = model:GetAttribute("CreatureKind")
	showMark(head, kind == "ghost")

	local light = eyeLight(model)
	if light and savedBrightness[model] == nil then
		savedBrightness[model] = light.Brightness
		light.Brightness = WINDUP_EYE_BRIGHTNESS
	end

	local growl = Instance.new("Sound")
	growl.SoundId = GROWL_SOUND
	growl.PlaybackSpeed = kind == "bat" and SQUEAK_SPEED or GROWL_SPEED
	growl.Volume = kind == "bat" and 0.5 or 0.8
	growl.Parent = head
	growl:Play()
	Debris:AddItem(growl, 3)
end

local function flash(model)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(255, 0, 0)
	highlight.OutlineColor = Color3.fromRGB(255, 0, 0)
	highlight.FillTransparency = 0.5
	highlight.Parent = model
	Debris:AddItem(highlight, STRIKE_FLASH)
end

local function restore(model)
	clearMark(model)
	local light = eyeLight(model)
	if light and savedBrightness[model] ~= nil then
		light.Brightness = savedBrightness[model]
	end
	savedBrightness[model] = nil
end

local function onAttackState(model)
	local state = model:GetAttribute("AttackState")
	if state == "windup" then
		windup(model)
	elseif state == "strike" then
		clearMark(model)
		flash(model)
	elseif state == "miss" then
		clearMark(model)
	else
		restore(model)
	end
end

-- A small burst of white sparks on the creature's body
local function spark(model)
	local body = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not body then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = body
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.3, 0)
	emitter.Lifetime = NumberRange.new(0.2, 0.4)
	emitter.Speed = NumberRange.new(8, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(8)
	Debris:AddItem(attachment, 1)
end

-- A food icon over a ghost while it carries stolen food; RenderStepped bobs it
local function onCarrying(model)
	local food = model:GetAttribute("CarryingFood")
	local gui = carrying[model]
	if food and not gui then
		local head = model:FindFirstChild("Head")
		if not head then
			return
		end
		gui = Instance.new("BillboardGui")
		gui.Name = CARRY_NAME
		gui.Size = UDim2.new(1.6, 0, 1.6, 0)
		gui.StudsOffset = Vector3.new(0, CARRY_HEIGHT, 0)
		gui.AlwaysOnTop = true
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = "🍕"
		label.TextScaled = true
		label.Parent = gui
		gui.Parent = head
		carrying[model] = gui
	elseif not food and gui then
		gui:Destroy()
		carrying[model] = nil
	end
end

RunService.RenderStepped:Connect(function()
	if next(carrying) == nil then
		return
	end
	local offset = Vector3.new(0, CARRY_HEIGHT + math.sin(os.clock() * BOB_SPEED) * BOB_HEIGHT, 0)
	for _, gui in pairs(carrying) do
		gui.StudsOffset = offset
	end
end)

local function track(model)
	if tracked[model] then
		return
	end
	tracked[model] = true

	model:GetAttributeChangedSignal("AttackState"):Connect(function()
		onAttackState(model)
	end)
	onAttackState(model)
	model:GetAttributeChangedSignal("CarryingFood"):Connect(function()
		onCarrying(model)
	end)
	onCarrying(model)

	-- Parts can replicate after the model's attributes. Once the Head arrives,
	-- show the state as it is then (a wind-up that already ended shows nothing)
	if not model:FindFirstChild("Head") then
		local waiting
		waiting = model.ChildAdded:Connect(function(child)
			if child.Name == "Head" then
				waiting:Disconnect()
				onAttackState(model)
				onCarrying(model)
			end
		end)
	end

	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", 10)
		if not humanoid then
			return
		end
		local last = humanoid.Health
		humanoid.HealthChanged:Connect(function(health)
			if health < last then
				spark(model)
			end
			last = health
		end)
	end)

	model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			tracked[model] = nil
			savedBrightness[model] = nil
			carrying[model] = nil
		end
	end)
end

local function consider(instance)
	if instance:IsA("Model") and instance:GetAttribute("IsCreature") then
		track(instance)
	end
end

for _, instance in ipairs(workspace:GetDescendants()) do
	consider(instance)
end
workspace.DescendantAdded:Connect(consider)
