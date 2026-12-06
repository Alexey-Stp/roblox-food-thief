-- SettingsUI.client.lua  (LocalScript in StarterPlayerScripts)
-- The ⚙ button right of the clock opens a small Settings panel with the
-- language choice. Clicking English / Русский fires SetLanguage; the server
-- saves the choice and sets the player's Language attribute, and every script
-- follows that attribute (the Localizer re-renders stamped text). The panel
-- marks the language the attribute says, so it shows what the server applied.
--
-- The language buttons always show their own names, and the "Язык / Language"
-- line is in both languages, so a player can find their way back from either.
-- The ⚙ itself shows the current language (⚙ EN / ⚙ RU) so it is easy to spot.
--
-- Roblox's own menu (Esc → Settings) switches the language too, once Russian
-- is turned on in Creator Hub → Localization: RobloxLanguage sends each pick
-- there through the same SetLanguage remote.
--
-- Music On / Off sets the client-only Player attribute MusicMuted, which
-- Music.client follows. It lasts for the visit: never sent, never saved.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local SetLanguage = Shared:WaitForChild("Events"):WaitForChild("SetLanguage")
local MusicTracks = require(Shared:WaitForChild("MusicTracks"))
local RobloxLanguage = require(script.Parent:WaitForChild("RobloxLanguage"))

local PARCHMENT = Color3.fromRGB(250, 238, 205)
local BROWN = Color3.fromRGB(150, 105, 60)
local BERRY = Color3.fromRGB(190, 40, 80)
local OFF = Color3.fromRGB(205, 175, 135)
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(70, 45, 25)

local LANGUAGE_NAMES = { en = "English", ru = "Русский" }

local function round(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function button(parent, color)
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.TextColor3 = WHITE
	b.Parent = parent
	round(b, 8)
	return b
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "SettingsHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 11 -- above the letters window (10)
screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

-- ⚙ and the current language, next to the clock panel (8..178)
local gear = button(screenGui, Color3.fromRGB(30, 80, 160))
gear.Name = "SettingsButton"
gear.Size = UDim2.new(0, 64, 0, 32)
gear.Position = UDim2.new(0, 186, 0, 8)
gear.BackgroundTransparency = 0.3
gear.TextSize = 20
gear.Text = "⚙"

local panel = Instance.new("Frame")
panel.Name = "SettingsPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.new(0.5, 0, 0.5, 0)
panel.Size = UDim2.new(0, 300, 0, 246)
panel.BackgroundColor3 = PARCHMENT
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = screenGui
round(panel, 12)

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = BROWN
panelStroke.Thickness = 4
panelStroke.Parent = panel

local panelScale = Instance.new("UIScale")
panelScale.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -24, 0, 34)
title.Position = UDim2.new(0, 12, 0, 10)
title.BackgroundTransparency = 1
title.Font = Enum.Font.FredokaOne
title.TextSize = 26
title.TextColor3 = BERRY
title.Parent = panel
LocaleStamp.stamp(title, "settings.title")

local languageLabel = Instance.new("TextLabel")
languageLabel.Size = UDim2.new(1, -24, 0, 20)
languageLabel.Position = UDim2.new(0, 12, 0, 50)
languageLabel.BackgroundTransparency = 1
languageLabel.Font = Enum.Font.GothamBold
languageLabel.TextSize = 15
languageLabel.TextColor3 = INK
languageLabel.TextXAlignment = Enum.TextXAlignment.Left
languageLabel.Text = "Язык / Language"
languageLabel.Parent = panel

local languageButtons = {} -- [lang] = TextButton
for index, lang in ipairs(Locale.LANGUAGES) do
	local b = button(panel, OFF)
	b.Name = "Language_" .. lang
	b.Size = UDim2.new(0.5, -18, 0, 40)
	b.Position = UDim2.new((index - 1) * 0.5, index == 1 and 12 or 6, 0, 78)
	b.Text = LANGUAGE_NAMES[lang] or lang
	-- Sent even for the language already shown: that may only be the guess
	-- from the Roblox locale, and the click makes it a saved choice
	b.Activated:Connect(function()
		SetLanguage:FireServer(lang)
	end)
	languageButtons[lang] = b
end

-- Music On / Off, under the language buttons
local musicLabel = Instance.new("TextLabel")
musicLabel.Size = UDim2.new(0.5, -18, 0, 36)
musicLabel.Position = UDim2.new(0, 12, 0, 128)
musicLabel.BackgroundTransparency = 1
musicLabel.Font = Enum.Font.GothamBold
musicLabel.TextSize = 16
musicLabel.TextColor3 = INK
musicLabel.TextXAlignment = Enum.TextXAlignment.Left
musicLabel.Parent = panel
LocaleStamp.stamp(musicLabel, "settings.music")

local musicButton = button(panel, BERRY)
musicButton.Name = "MusicToggle"
musicButton.Size = UDim2.new(0.5, -18, 0, 36)
musicButton.Position = UDim2.new(0.5, 6, 0, 128)

local function musicOn()
	return localPlayer:GetAttribute(MusicTracks.MUTE_ATTRIBUTE) ~= true
end

local function refreshMusic()
	local on = musicOn()
	musicButton.BackgroundColor3 = on and BERRY or OFF
	musicButton.TextColor3 = on and WHITE or INK
	LocaleStamp.stamp(musicButton, on and "settings.on" or "settings.off")
end

musicButton.Activated:Connect(function()
	-- true mutes; nil clears the attribute
	localPlayer:SetAttribute(MusicTracks.MUTE_ATTRIBUTE, musicOn() or nil)
end)
localPlayer:GetAttributeChangedSignal(MusicTracks.MUTE_ATTRIBUTE):Connect(refreshMusic)
refreshMusic()

local close = button(panel, BROWN)
close.AnchorPoint = Vector2.new(0.5, 1)
close.Position = UDim2.new(0.5, 0, 1, -12)
close.Size = UDim2.new(0, 140, 0, 34)
LocaleStamp.stamp(close, "ui.close")

local function refreshLanguage()
	local current = Locale.of(localPlayer)
	gear.Text = "⚙ " .. string.upper(current)
	for lang, b in pairs(languageButtons) do
		local selected = lang == current
		b.BackgroundColor3 = selected and BERRY or OFF
		b.TextColor3 = selected and WHITE or INK
		b.Text = (selected and "■ " or "") .. (LANGUAGE_NAMES[lang] or lang)
	end
end

gear.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		refreshLanguage()
		panelScale.Scale = 0.6
		TweenService:Create(panelScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
end)

close.Activated:Connect(function()
	panel.Visible = false
end)

Locale.onChange(localPlayer, refreshLanguage)
refreshLanguage()

-- Roblox's own language menu switches the game too. Getting the Translator
-- yields and can fail (RobloxLanguage retries), so the panel above is built
-- first.
task.spawn(function()
	RobloxLanguage.start(function()
		return LocalizationService:GetTranslatorForPlayerAsync(localPlayer)
	end, function(lang)
		SetLanguage:FireServer(lang)
	end)
end)
