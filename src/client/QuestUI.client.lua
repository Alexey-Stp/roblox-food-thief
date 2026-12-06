-- QuestUI.client.lua  (LocalScript in StarterPlayerScripts)
-- The Castle Keeper's quests on this player's screen:
--   • Quest tracker (left, under the clock and the letters button): the
--     current step, what to do, and a progress bar for counted steps
--   • Dialogue panel (bottom-centre): icon + speaker + lines typed out one by one;
--     the Next button (or Enter) pages through them
--   • "Quest complete!" banner when a step is finished
-- Everything comes from the server (QuestUpdate, ShowDialogue); nothing is sent back.
-- Dialogue arrives in the player's language. The tracker and banner are
-- stamped with keys (step titles by step id), so the Localizer keeps them in
-- the player's language.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local eventsFolder = Shared:WaitForChild("Events")
local EventState = require(script.Parent:WaitForChild("EventState")) -- owns QuestUpdate (LetterUI needs it too)
local ShowDialogue = eventsFolder:WaitForChild("ShowDialogue")

local GOLD = Color3.fromRGB(255, 215, 90)
local PANEL = Color3.fromRGB(45, 30, 80)
local WHITE = Color3.fromRGB(255, 255, 255)

-- -------------------------------------------------------------------------
-- UI helpers
-- -------------------------------------------------------------------------
local function round(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function pad(parent, px)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, px)
	padding.PaddingRight = UDim.new(0, px)
	padding.PaddingTop = UDim.new(0, px)
	padding.PaddingBottom = UDim.new(0, px)
	padding.Parent = parent
end

local function list(parent, gap)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
	return layout
end

-- A wrapped label that grows to fit its text
local function textLabel(parent, order, text, size, color, font)
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
	label.Font = font or Enum.Font.Gotham
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "QuestHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 7 -- above the clock (6) and the PlayerHUD (5)
screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

-- -------------------------------------------------------------------------
-- Quest tracker
-- -------------------------------------------------------------------------
local tracker = Instance.new("Frame")
tracker.Name = "QuestTracker"
tracker.Size = UDim2.new(0, 230, 0, 0)
tracker.AutomaticSize = Enum.AutomaticSize.Y
tracker.Position = UDim2.new(0, 8, 0, 122) -- under the clock (8..80) and the letters button (88..116)
tracker.BackgroundColor3 = PANEL
tracker.BackgroundTransparency = 0.2
tracker.BorderSizePixel = 0
tracker.Visible = false
tracker.Parent = screenGui
round(tracker, 8)
pad(tracker, 8)
list(tracker, 4)

local header = Instance.new("Frame")
header.LayoutOrder = 1
header.Size = UDim2.new(1, 0, 0, 18)
header.BackgroundTransparency = 1
header.Parent = tracker

local headerLabel = Instance.new("TextLabel")
headerLabel.Size = UDim2.new(1, -26, 1, 0)
headerLabel.BackgroundTransparency = 1
headerLabel.Font = Enum.Font.GothamBold
headerLabel.TextSize = 13
headerLabel.TextColor3 = Color3.fromRGB(200, 185, 255)
headerLabel.TextXAlignment = Enum.TextXAlignment.Left
headerLabel.Parent = header
LocaleStamp.show(headerLabel, { key = "quest.header_plain" })

-- Collapses the tracker to its title (small screens)
local collapseButton = Instance.new("TextButton")
collapseButton.Name = "Collapse"
collapseButton.Size = UDim2.new(0, 22, 0, 18)
collapseButton.Position = UDim2.new(1, -22, 0, 0)
collapseButton.BackgroundColor3 = Color3.fromRGB(90, 70, 140)
collapseButton.Font = Enum.Font.GothamBold
collapseButton.TextSize = 14
collapseButton.TextColor3 = WHITE
collapseButton.Text = "–"
collapseButton.Parent = header
round(collapseButton, 4)

local titleLabel = textLabel(tracker, 2, "", 17, GOLD, Enum.Font.GothamBold)
local bodyLabel = textLabel(tracker, 3, "", 14, WHITE)

local progressRow = Instance.new("Frame")
progressRow.LayoutOrder = 4
progressRow.Size = UDim2.new(1, 0, 0, 16)
progressRow.BackgroundTransparency = 1
progressRow.Visible = false
progressRow.Parent = tracker

local progressBack = Instance.new("Frame")
progressBack.Size = UDim2.new(1, -50, 0, 10)
progressBack.Position = UDim2.new(0, 0, 0.5, -5)
progressBack.BackgroundColor3 = Color3.fromRGB(25, 15, 45)
progressBack.BorderSizePixel = 0
progressBack.Parent = progressRow
round(progressBack, 5)

local progressFill = Instance.new("Frame")
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.BackgroundColor3 = Color3.fromRGB(120, 230, 120)
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBack
round(progressFill, 5)

local progressText = Instance.new("TextLabel")
progressText.Size = UDim2.new(0, 44, 1, 0)
progressText.Position = UDim2.new(1, -44, 0, 0)
progressText.BackgroundTransparency = 1
progressText.Font = Enum.Font.GothamBold
progressText.TextSize = 13
progressText.TextColor3 = WHITE
progressText.TextXAlignment = Enum.TextXAlignment.Right
progressText.Parent = progressRow

local collapsed = false
local hasGoal = false

local function applyCollapsed()
	bodyLabel.Visible = not collapsed
	progressRow.Visible = hasGoal and not collapsed
	collapseButton.Text = collapsed and "+" or "–"
end

collapseButton.Activated:Connect(function()
	collapsed = not collapsed
	applyCollapsed()
end)

local shownStepId = nil

-- A short glow so the eye notices a new step
local function flashTracker()
	tracker.BackgroundColor3 = Color3.fromRGB(150, 110, 230)
	TweenService:Create(tracker, TweenInfo.new(1.2), { BackgroundColor3 = PANEL }):Play()
end

-- A step's story text by its id (so it follows the player's language), or the
-- server's text for a step this client doesn't know
local function stepText(step, field)
	local key = "story.QUESTS." .. tostring(step.id) .. "." .. field
	if step.id ~= nil and Locale.has(key) then
		return { key = key }
	end
	return tostring(step[field] or "")
end

local function renderStep(step)
	tracker.Visible = true
	if type(step) ~= "table" then
		LocaleStamp.show(headerLabel, { key = "quest.all_done_header" })
		LocaleStamp.show(titleLabel, { key = "quest.all_done_title" })
		LocaleStamp.show(bodyLabel, { key = "quest.all_done_body" })
		hasGoal = false
		applyCollapsed()
		if shownStepId ~= "done" then
			shownStepId = "done"
			flashTracker()
		end
		return
	end

	LocaleStamp.show(headerLabel, { key = "quest.header", params = { n = step.index or 1, total = step.total or 1 } })
	LocaleStamp.show(titleLabel, stepText(step, "title"))
	LocaleStamp.show(bodyLabel, stepText(step, "text"))

	local goal = tonumber(step.goal) or 1
	local progress = math.min(tonumber(step.progress) or 0, goal)
	hasGoal = goal > 1
	if hasGoal then
		progressText.Text = progress .. "/" .. goal
		TweenService:Create(progressFill, TweenInfo.new(0.3), { Size = UDim2.new(progress / goal, 0, 1, 0) }):Play()
	end
	applyCollapsed()

	if step.id ~= shownStepId then
		shownStepId = step.id
		progressFill.Size = UDim2.new(progress / goal, 0, 1, 0)
		flashTracker()
	end
end

-- -------------------------------------------------------------------------
-- "Quest complete!" banner
-- -------------------------------------------------------------------------
local banner = Instance.new("Frame")
banner.Name = "QuestCompleteBanner"
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.new(0.5, 0, 0.3, 0)
banner.Size = UDim2.new(0, 400, 0, 86)
banner.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = screenGui
round(banner, 14)

local bannerStroke = Instance.new("UIStroke")
bannerStroke.Color = Color3.fromRGB(150, 90, 0)
bannerStroke.Thickness = 3
bannerStroke.Parent = banner

local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner

local bannerTop = Instance.new("TextLabel")
bannerTop.Size = UDim2.new(1, 0, 0, 40)
bannerTop.Position = UDim2.new(0, 0, 0, 6)
bannerTop.BackgroundTransparency = 1
bannerTop.Font = Enum.Font.FredokaOne
bannerTop.TextSize = 32
bannerTop.TextColor3 = Color3.fromRGB(90, 40, 0)
bannerTop.Parent = banner
LocaleStamp.show(bannerTop, { key = "quest.complete_banner" })

local bannerTitle = Instance.new("TextLabel")
bannerTitle.Size = UDim2.new(1, -16, 0, 28)
bannerTitle.Position = UDim2.new(0, 8, 0, 48)
bannerTitle.BackgroundTransparency = 1
bannerTitle.Font = Enum.Font.GothamBold
bannerTitle.TextSize = 20
bannerTitle.TextColor3 = Color3.fromRGB(60, 30, 0)
bannerTitle.TextTruncate = Enum.TextTruncate.AtEnd
bannerTitle.Parent = banner

local bannerToken = 0

-- title: a key spec or plain text (LocaleStamp.show)
local function showBanner(title)
	bannerToken = bannerToken + 1
	local token = bannerToken
	LocaleStamp.show(bannerTitle, title)
	bannerScale.Scale = 0.4
	banner.Visible = true
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
	task.delay(2.8, function()
		if token ~= bannerToken then
			return -- a newer banner took over
		end
		local shrink = TweenService:Create(bannerScale, TweenInfo.new(0.25), { Scale = 0 })
		shrink:Play()
		shrink.Completed:Wait()
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end

-- -------------------------------------------------------------------------
-- Dialogue panel
-- -------------------------------------------------------------------------
local dialogue = Instance.new("Frame")
dialogue.Name = "Dialogue"
dialogue.AnchorPoint = Vector2.new(0.5, 1)
dialogue.Position = UDim2.new(0.5, 0, 1, -120)
dialogue.Size = UDim2.new(0.9, 0, 0, 0)
dialogue.AutomaticSize = Enum.AutomaticSize.Y
dialogue.BackgroundColor3 = Color3.fromRGB(250, 244, 230)
dialogue.BorderSizePixel = 0
dialogue.Visible = false
dialogue.Parent = screenGui
round(dialogue, 12)
pad(dialogue, 12)
list(dialogue, 6)

local dialogueSize = Instance.new("UISizeConstraint")
dialogueSize.MaxSize = Vector2.new(560, 400)
dialogueSize.Parent = dialogue

local dialogueStroke = Instance.new("UIStroke")
dialogueStroke.Color = Color3.fromRGB(110, 80, 170)
dialogueStroke.Thickness = 3
dialogueStroke.Parent = dialogue

local speakerLabel = textLabel(dialogue, 1, "", 16, Color3.fromRGB(110, 70, 180), Enum.Font.GothamBold)
local lineLabel = textLabel(dialogue, 2, "", 19, Color3.fromRGB(40, 30, 50), Enum.Font.Gotham)
lineLabel.LineHeight = 1.1

local dialogueFooter = Instance.new("Frame")
dialogueFooter.LayoutOrder = 3
dialogueFooter.Size = UDim2.new(1, 0, 0, 36)
dialogueFooter.BackgroundTransparency = 1
dialogueFooter.Parent = dialogue

local pageLabel = Instance.new("TextLabel")
pageLabel.Size = UDim2.new(0, 80, 1, 0)
pageLabel.BackgroundTransparency = 1
pageLabel.Font = Enum.Font.Gotham
pageLabel.TextSize = 14
pageLabel.TextColor3 = Color3.fromRGB(130, 120, 140)
pageLabel.TextXAlignment = Enum.TextXAlignment.Left
pageLabel.Parent = dialogueFooter

local nextButton = Instance.new("TextButton")
nextButton.Name = "Next"
nextButton.AnchorPoint = Vector2.new(1, 0)
nextButton.Position = UDim2.new(1, 0, 0, 0)
nextButton.Size = UDim2.new(0, 120, 1, 0)
nextButton.BackgroundColor3 = Color3.fromRGB(90, 190, 100)
nextButton.Font = Enum.Font.GothamBold
nextButton.TextSize = 18
nextButton.TextColor3 = WHITE
nextButton.Parent = dialogueFooter
LocaleStamp.show(nextButton, { key = "ui.next" })
round(nextButton, 8)

local TYPE_STEP = 2 -- graphemes per tick
local TYPE_TICK = 0.02

local queue = {} -- dialogues waiting their turn: { speaker, lines, icon? }
local current = nil
local lineIndex = 0
local typingToken = 0
local typing = false

local function finishTyping()
	typingToken = typingToken + 1
	typing = false
	lineLabel.MaxVisibleGraphemes = -1
end

local function typeLine(text)
	typingToken = typingToken + 1
	local token = typingToken
	lineLabel.Text = text
	lineLabel.MaxVisibleGraphemes = 0
	typing = true
	task.spawn(function()
		local total = utf8.len(text) or #text
		local shown = 0
		while shown < total and token == typingToken do
			shown = shown + TYPE_STEP
			lineLabel.MaxVisibleGraphemes = shown
			task.wait(TYPE_TICK)
		end
		if token == typingToken then
			finishTyping()
		end
	end)
end

local function showLine()
	local lines = current.lines
	pageLabel.Text = lineIndex .. " / " .. #lines
	LocaleStamp.show(nextButton, { key = (lineIndex < #lines) and "ui.next" or "ui.ok" })
	typeLine(tostring(lines[lineIndex]))
end

local function openNextDialogue()
	current = table.remove(queue, 1)
	if not current then
		dialogue.Visible = false
		return
	end
	speakerLabel.Text = (current.icon or "🏰") .. " " .. tostring(current.speaker or "")
	lineIndex = 1
	dialogue.Visible = true
	showLine()
end

local function advance()
	if not current then
		return
	end
	if typing then
		finishTyping() -- first press shows the whole line
		return
	end
	if lineIndex < #current.lines then
		lineIndex = lineIndex + 1
		showLine()
	else
		openNextDialogue()
	end
end

nextButton.Activated:Connect(advance)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not dialogue.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
		advance()
	end
end)

-- -------------------------------------------------------------------------
-- Server events
-- -------------------------------------------------------------------------
EventState.get("QuestUpdate").subscribe(function(payload)
	renderStep(payload.step)
	if payload.completed then
		local title = payload.completedId and stepText({ id = payload.completedId, title = payload.completed }, "title")
		showBanner(title or tostring(payload.completed))
	end
end)

ShowDialogue.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or type(payload.lines) ~= "table" or #payload.lines == 0 then
		return
	end
	local icon = type(payload.icon) == "string" and payload.icon or nil
	table.insert(queue, { speaker = payload.speaker, lines = payload.lines, icon = icon })
	if not current then
		openNextDialogue()
	end
end)
