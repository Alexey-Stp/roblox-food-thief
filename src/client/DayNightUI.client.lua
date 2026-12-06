-- DayNightUI.client.lua  (LocalScript in StarterPlayerScripts)
-- Shows a day/night clock panel with current in-game time, current phase,
-- and a countdown to the next phase (evening → night → dawn).
-- The panel background colour shifts with the time of day.
-- Text is written every second in the player's language (a 24-hour clock in
-- Russian), so a language change shows at the next tick.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))

local localPlayer = Players.LocalPlayer

-- -------------------------------------------------------------------------
-- Day-cycle constants
-- The server publishes Config.DAY_LENGTH as the Lighting attribute "DayLength"
-- (DayNight.lua), so countdowns stay accurate if it changes.
-- -------------------------------------------------------------------------
local DEFAULT_DAY_CYCLE_SECONDS = 240

local function dayCycleSeconds()
	return Lighting:GetAttribute("DayLength") or DEFAULT_DAY_CYCLE_SECONDS
end

-- Phase thresholds (in-game hours)
local HOUR_DAWN = 6
local HOUR_EVENING = 17
local HOUR_NIGHT = 20

-- -------------------------------------------------------------------------
-- Build the ScreenGui
-- -------------------------------------------------------------------------
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DayNightHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 6 -- above the PlayerHUD (DisplayOrder 5)
screenGui.Parent = localPlayer.PlayerGui

-- Main panel — top-left of the screen (compact)
local panel = Instance.new("Frame")
panel.Name = "ClockPanel"
panel.Size = UDim2.new(0, 170, 0, 72)
panel.Position = UDim2.new(0, 8, 0, 8)
panel.BackgroundColor3 = Color3.fromRGB(30, 80, 160)
panel.BackgroundTransparency = 0.3
panel.BorderSizePixel = 0
panel.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 8)
padding.PaddingRight = UDim.new(0, 8)
padding.PaddingTop = UDim.new(0, 4)
padding.PaddingBottom = UDim.new(0, 4)
padding.Parent = panel

local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout.Parent = panel

-- Row 1: current time  (e.g. "🕐 3:45 PM")
local timeLabel = Instance.new("TextLabel")
timeLabel.Name = "TimeLabel"
timeLabel.LayoutOrder = 1
timeLabel.Size = UDim2.new(1, 0, 0, 22)
timeLabel.BackgroundTransparency = 1
timeLabel.TextColor3 = Color3.fromRGB(255, 255, 220)
timeLabel.TextScaled = true
timeLabel.TextXAlignment = Enum.TextXAlignment.Left
timeLabel.Font = Enum.Font.GothamBold
timeLabel.Text = Locale.t(Locale.of(localPlayer), "clock.loading")
timeLabel.Parent = panel

-- Row 2: phase name  (e.g. "☀ Daytime")
local phaseLabel = Instance.new("TextLabel")
phaseLabel.Name = "PhaseLabel"
phaseLabel.LayoutOrder = 2
phaseLabel.Size = UDim2.new(1, 0, 0, 18)
phaseLabel.BackgroundTransparency = 1
phaseLabel.TextColor3 = Color3.fromRGB(200, 230, 255)
phaseLabel.TextScaled = true
phaseLabel.TextXAlignment = Enum.TextXAlignment.Left
phaseLabel.Font = Enum.Font.Gotham
phaseLabel.Text = ""
phaseLabel.Parent = panel

-- Row 3: countdown  (e.g. "Evening in: 4m 30s")
local countdownLabel = Instance.new("TextLabel")
countdownLabel.Name = "CountdownLabel"
countdownLabel.LayoutOrder = 3
countdownLabel.Size = UDim2.new(1, 0, 0, 16)
countdownLabel.BackgroundTransparency = 1
countdownLabel.TextColor3 = Color3.fromRGB(255, 220, 130)
countdownLabel.TextScaled = true
countdownLabel.TextXAlignment = Enum.TextXAlignment.Left
countdownLabel.Font = Enum.Font.Gotham
countdownLabel.Text = ""
countdownLabel.Parent = panel

-- -------------------------------------------------------------------------
-- Helper: format an in-game hour (0-24 float) as "H:MM AM/PM" ("H:MM" in Russian)
-- -------------------------------------------------------------------------
local function formatTime(hour, lang)
	local h = math.floor(hour) % 24
	local min = math.floor((hour - math.floor(hour)) * 60)
	if lang == "ru" then
		return string.format("%d:%02d", h, min)
	end
	local suffix = h >= 12 and "PM" or "AM"
	local h12 = h % 12
	if h12 == 0 then
		h12 = 12
	end
	return string.format("%d:%02d %s", h12, min, suffix)
end

-- -------------------------------------------------------------------------
-- Helper: seconds of real time until a target hour, given current clock
-- -------------------------------------------------------------------------
local function secondsUntil(currentHour, targetHour)
	-- Hours remaining (wraps past 24)
	local hoursRemaining = (targetHour - currentHour) % 24
	-- Convert in-game hours → real seconds
	local realSeconds = hoursRemaining / (24 / dayCycleSeconds())
	return realSeconds
end

-- -------------------------------------------------------------------------
-- Helper: format real seconds as "Xm Ys" (or "< 1s") in the given language
-- -------------------------------------------------------------------------
local function formatCountdown(seconds, lang)
	seconds = math.max(0, math.floor(seconds))
	if seconds == 0 then
		return Locale.t(lang, "clock.under_a_second")
	end
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	if m > 0 then
		return Locale.t(lang, "clock.min_sec", { m = m, s = string.format("%02d", s) })
	else
		return Locale.t(lang, "clock.sec", { s = s })
	end
end

-- -------------------------------------------------------------------------
-- Panel background colours per time-of-day phase
-- -------------------------------------------------------------------------
local PHASE_COLOURS = {
	-- { bgColor, border/accent }
	dawn = Color3.fromRGB(80, 60, 120),
	day = Color3.fromRGB(20, 80, 170),
	evening = Color3.fromRGB(160, 80, 20),
	night = Color3.fromRGB(10, 10, 40),
}

-- -------------------------------------------------------------------------
-- Main update loop (every second, and at once on a language change)
-- -------------------------------------------------------------------------
local function refresh()
	local hour = Lighting.ClockTime -- 0–24
	local lang = Locale.of(localPlayer)

	-- ── current time string ──────────────────────────────────────────
	timeLabel.Text = "🕐 " .. formatTime(hour, lang)

	-- ── determine current phase and next milestone ───────────────────
	local bgColor, phaseKey, countdownKey, secs

	if hour >= HOUR_NIGHT or hour < HOUR_DAWN then
		-- Night / early morning
		bgColor = PHASE_COLOURS.night
		phaseKey, countdownKey = "clock.night", "clock.dawn_in"
		secs = secondsUntil(hour, HOUR_DAWN)
	elseif hour >= HOUR_EVENING then
		-- Evening (17–20)
		bgColor = PHASE_COLOURS.evening
		phaseKey, countdownKey = "clock.evening", "clock.night_in"
		secs = secondsUntil(hour, HOUR_NIGHT)
	elseif hour >= HOUR_DAWN and hour < 8 then
		-- Dawn (6–8)
		bgColor = PHASE_COLOURS.dawn
		phaseKey, countdownKey = "clock.dawn", "clock.evening_in"
		secs = secondsUntil(hour, HOUR_EVENING)
	else
		-- Daytime (8–17)
		bgColor = PHASE_COLOURS.day
		phaseKey, countdownKey = "clock.day", "clock.evening_in"
		secs = secondsUntil(hour, HOUR_EVENING)
	end

	panel.BackgroundColor3 = bgColor
	phaseLabel.Text = Locale.t(lang, phaseKey)
	countdownLabel.Text = Locale.t(lang, countdownKey, { time = formatCountdown(secs, lang) })
end

-- Redraw at once when the player switches language, not on the next tick
Locale.onChange(localPlayer, refresh)

task.spawn(function()
	while true do
		refresh()
		task.wait(1)
	end
end)
