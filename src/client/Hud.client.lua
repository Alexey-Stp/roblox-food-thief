-- Hud.client.lua  (LocalScript in StarterPlayerScripts)
-- Displays a compact heads-up overlay.
-- • Money indicator — bottom-right corner (small, unobtrusive)
-- • Speed / Jump panel — top-right corner (compact stats strip)
-- • Toasts — short server messages (Notify RemoteEvent), stacked top-centre

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer

-- Toasts come from the server already in the player's language; the stat rows
-- are written here every half second, so they follow a language change too
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))

-- -------------------------------------------------------------------------
-- Build the ScreenGui
-- -------------------------------------------------------------------------
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PlayerHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 5
screenGui.Parent = localPlayer.PlayerGui

-- ── Money panel — bottom-right ───────────────────────────────────────────
local moneyPanel = Instance.new("Frame")
moneyPanel.Name = "MoneyPanel"
moneyPanel.Size = UDim2.new(0, 160, 0, 30)
moneyPanel.Position = UDim2.new(1, -170, 1, -100)
moneyPanel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
moneyPanel.BackgroundTransparency = 0.45
moneyPanel.BorderSizePixel = 0
moneyPanel.Parent = screenGui

local moneyCorner = Instance.new("UICorner")
moneyCorner.CornerRadius = UDim.new(0, 6)
moneyCorner.Parent = moneyPanel

local moneyLabel = Instance.new("TextLabel")
moneyLabel.Name = "MoneyLabel"
moneyLabel.Size = UDim2.new(1, -8, 1, 0)
moneyLabel.Position = UDim2.new(0, 8, 0, 0)
moneyLabel.BackgroundTransparency = 1
moneyLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
moneyLabel.TextScaled = true
moneyLabel.TextXAlignment = Enum.TextXAlignment.Left
moneyLabel.Font = Enum.Font.GothamBold
moneyLabel.Text = "💰 $0"
moneyLabel.Parent = moneyPanel

-- ── Stats panel — top-right (speed & jump) ──────────────────────────────
local statsPanel = Instance.new("Frame")
statsPanel.Name = "StatsPanel"
statsPanel.Size = UDim2.new(0, 150, 0, 52)
statsPanel.Position = UDim2.new(1, -160, 0, 10)
statsPanel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
statsPanel.BackgroundTransparency = 0.5
statsPanel.BorderSizePixel = 0
statsPanel.Parent = screenGui

local statsCorner = Instance.new("UICorner")
statsCorner.CornerRadius = UDim.new(0, 6)
statsCorner.Parent = statsPanel

local statsPadding = Instance.new("UIPadding")
statsPadding.PaddingLeft = UDim.new(0, 6)
statsPadding.PaddingRight = UDim.new(0, 6)
statsPadding.PaddingTop = UDim.new(0, 4)
statsPadding.PaddingBottom = UDim.new(0, 4)
statsPadding.Parent = statsPanel

local statsLayout = Instance.new("UIListLayout")
statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
statsLayout.Padding = UDim.new(0, 2)
statsLayout.Parent = statsPanel

local function makeStatRow(order, icon, color)
	local lbl = Instance.new("TextLabel")
	lbl.LayoutOrder = order
	lbl.Size = UDim2.new(1, 0, 0, 20)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = color
	lbl.TextScaled = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = icon .. "  ..."
	lbl.Parent = statsPanel
	return lbl
end

local speedLabel = makeStatRow(1, "⚡ Speed:", Color3.fromRGB(100, 220, 255))
local jumpLabel = makeStatRow(2, "🦘 Jump:", Color3.fromRGB(180, 255, 130))

-- -------------------------------------------------------------------------
-- Update loop (every 0.5 s, and at once on a language change)
-- -------------------------------------------------------------------------
local function refresh()
	local ls = localPlayer:FindFirstChild("leaderstats")
	local money = ls and ls:FindFirstChild("Money")
	moneyLabel.Text = "💰  $" .. (money and money.Value or 0)

	local char = localPlayer.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local lang = Locale.of(localPlayer)
	local speed = humanoid and math.floor(humanoid.WalkSpeed) or "—"
	local jump = humanoid and math.floor(humanoid.JumpPower) or "—"
	speedLabel.Text = Locale.t(lang, "hud.speed", { v = speed })
	jumpLabel.Text = Locale.t(lang, "hud.jump", { v = jump })
end

-- Redraw at once when the player switches language, not on the next tick
Locale.onChange(localPlayer, refresh)

task.spawn(function()
	while true do
		refresh()
		task.wait(0.5)
	end
end)

-- -------------------------------------------------------------------------
-- Toasts (Notify RemoteEvent)
-- -------------------------------------------------------------------------
local TOAST_LIFETIME = 3
local UNSAVED_LIFETIME = 12 -- the "nothing will be saved" warning stays longer
local MAX_TOASTS = 4

local toastList = Instance.new("Frame")
toastList.Name = "Toasts"
toastList.Size = UDim2.new(0, 420, 0, 200)
toastList.Position = UDim2.new(0.5, -210, 0, 70)
toastList.BackgroundTransparency = 1
toastList.Parent = screenGui

local toastLayout = Instance.new("UIListLayout")
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 4)
toastLayout.Parent = toastList

local toastCounter = 0

local function showToast(text, lifetime)
	if type(text) ~= "string" then
		return
	end
	-- Drop the oldest toast when the stack is full
	local existing = {}
	for _, child in ipairs(toastList:GetChildren()) do
		if child:IsA("TextLabel") then
			table.insert(existing, child)
		end
	end
	if #existing >= MAX_TOASTS then
		table.sort(existing, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		existing[1]:Destroy()
	end

	toastCounter = toastCounter + 1
	local toast = Instance.new("TextLabel")
	toast.LayoutOrder = toastCounter
	toast.Size = UDim2.new(1, 0, 0, 30)
	toast.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	toast.BackgroundTransparency = 0.35
	toast.TextColor3 = Color3.fromRGB(255, 255, 255)
	toast.TextScaled = true
	toast.Font = Enum.Font.GothamBold
	toast.Text = text
	toast.Parent = toastList

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = toast

	task.delay(lifetime or TOAST_LIFETIME, function()
		if not toast.Parent then
			return
		end
		local fade =
			TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		toast:Destroy()
	end)
end

local Notify = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Events"):WaitForChild("Notify")
Notify.OnClientEvent:Connect(function(text)
	showToast(text)
end)

-- GameSystems couldn't load this player's save, so it won't save this visit
-- either (that protects the real record): tell them once
local warnedUnsaved = false
local function warnIfUnsaved()
	if localPlayer:GetAttribute("SessionUnsaved") and not warnedUnsaved then
		warnedUnsaved = true
		showToast(Locale.t(Locale.of(localPlayer), "hud.unsaved"), UNSAVED_LIFETIME)
	end
end
localPlayer:GetAttributeChangedSignal("SessionUnsaved"):Connect(warnIfUnsaved)
warnIfUnsaved()
