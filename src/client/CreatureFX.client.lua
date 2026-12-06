-- CreatureFX.client.lua  (LocalScript in StarterPlayerScripts)
-- Local telegraph for creature attacks, so every player sees a wind-up coming
-- and can dodge it. EnemyAI only sets the model attribute AttackState
-- ("windup", then "strike" or "miss", then nil); this script draws:
--   • windup: a red "!" over the Head, brighter eyes and a low growl
--   • strike: a brief red Highlight
--   • strike / miss: the "!" goes away
--   • nil: everything removed and the eyes restored
--   • a small white spark whenever a creature's health drops (it was hit)
-- It never changes server state.

local Debris = game:GetService("Debris")

local GROWL_SOUND = "rbxassetid://5943191636" -- the game's hit sound, pitched down
local WINDUP_EYE_BRIGHTNESS = 8
local STRIKE_FLASH = 0.15 -- seconds the strike Highlight shows
local MARK_NAME = "AttackMark"

local savedBrightness = {} -- creature model -> eye brightness before the wind-up
local tracked = {} -- creature model -> true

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

local function showMark(head)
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
end

local function windup(model)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	showMark(head)

	local light = eyeLight(model)
	if light and savedBrightness[model] == nil then
		savedBrightness[model] = light.Brightness
		light.Brightness = WINDUP_EYE_BRIGHTNESS
	end

	local growl = Instance.new("Sound")
	growl.SoundId = GROWL_SOUND
	growl.PlaybackSpeed = 0.5
	growl.Volume = 0.8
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

local function track(model)
	if tracked[model] then
		return
	end
	tracked[model] = true

	model:GetAttributeChangedSignal("AttackState"):Connect(function()
		onAttackState(model)
	end)
	onAttackState(model)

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
