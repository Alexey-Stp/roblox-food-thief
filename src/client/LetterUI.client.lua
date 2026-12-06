-- LetterUI.client.lua  (LocalScript in StarterPlayerScripts)
-- Pip's letters on this player's screen:
--   • "✉ Pip's letters n/8" button (left, under the clock) and the L key open
--     the list of letters found so far; found ones can be read again
--   • ShowLetter opens one letter as a parchment popup. The text comes from
--     StoryContent (shared), so the server only sends the letter id
--   • Letters this player has already read get a "read ✓" prompt and a softer
--     glow, changed locally so other players still see them as new
--   • While the Christmas Mystery is on (or this player has clues), the window
--     gets "✉ Letters | 🎄 Mystery" tabs; the Mystery tab is MysteryPage.
--     L and the button reopen whichever tab was shown last
-- Found letters arrive in QuestUpdate (letters.ids), the mystery in
-- MysteryUpdate; both through EventState, as other scripts need them too.
-- Text is stamped with Strings keys and story paths (LocaleStamp.show), so the
-- Localizer keeps it in the player's language, even while it is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryContent = require(Shared:WaitForChild("StoryContent"))
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local eventsFolder = Shared:WaitForChild("Events")
local EventState = require(script.Parent:WaitForChild("EventState")) -- owns QuestUpdate and MysteryUpdate
local ShowLetter = eventsFolder:WaitForChild("ShowLetter")
local MysteryPage = require(script.Parent:WaitForChild("MysteryPage"))

local LETTER_TAG = "PipLetter" -- matches QuestSystem.LETTER_TAG

local PARCHMENT = Color3.fromRGB(250, 238, 205)
local INK = Color3.fromRGB(70, 45, 25)
local BERRY = Color3.fromRGB(190, 40, 80)
local WHITE = Color3.fromRGB(255, 255, 255)
local TAB_ON = BERRY
local TAB_OFF = Color3.fromRGB(205, 175, 135)
local TOTAL_LETTERS = #StoryContent.LETTERS

local letterNumber = {} -- [letterId] = n
for n, letter in ipairs(StoryContent.LETTERS) do
	letterNumber[letter.id] = n
end

local found = {} -- [letterId] = true
local foundCount = 0

-- -------------------------------------------------------------------------
-- UI helpers
-- -------------------------------------------------------------------------
local function round(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

-- text: a Strings key spec { key, params } or plain text (LocaleStamp.show)
local function button(parent, text, color)
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.TextColor3 = WHITE
	b.Parent = parent
	LocaleStamp.show(b, text)
	round(b, 8)
	return b
end

local function popIn(scale)
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "LetterHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 10 -- above every other HUD
screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

-- -------------------------------------------------------------------------
-- Side button: "✉ Pip's letters n/8"
-- -------------------------------------------------------------------------
local lettersButton = button(screenGui, "", Color3.fromRGB(190, 60, 110))
lettersButton.Name = "LettersButton"
lettersButton.Size = UDim2.new(0, 170, 0, 28)
lettersButton.Position = UDim2.new(0, 8, 0, 88) -- under the clock panel (8..80)
lettersButton.TextSize = 15
lettersButton.Visible = false

local function refreshButton()
	LocaleStamp.show(lettersButton, { key = "letters.button", params = { found = foundCount, total = TOTAL_LETTERS } })
end

-- -------------------------------------------------------------------------
-- Parchment popup (a letter, a clue or Pip's finale letter)
-- -------------------------------------------------------------------------
local letterFrame = Instance.new("Frame")
letterFrame.Name = "Letter"
letterFrame.AnchorPoint = Vector2.new(0.5, 0.5)
letterFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
letterFrame.Size = UDim2.new(0.9, 0, 0.8, 0)
letterFrame.BackgroundColor3 = PARCHMENT
letterFrame.BorderSizePixel = 0
letterFrame.Visible = false
letterFrame.Parent = screenGui
round(letterFrame, 12)
stroke(letterFrame, Color3.fromRGB(150, 105, 60), 4)

local letterSize = Instance.new("UISizeConstraint")
letterSize.MaxSize = Vector2.new(480, 540)
letterSize.Parent = letterFrame

local letterScale = Instance.new("UIScale")
letterScale.Parent = letterFrame

local letterHeader = Instance.new("TextLabel")
letterHeader.Size = UDim2.new(1, -32, 0, 20)
letterHeader.Position = UDim2.new(0, 16, 0, 12)
letterHeader.BackgroundTransparency = 1
letterHeader.Font = Enum.Font.GothamBold
letterHeader.TextSize = 14
letterHeader.TextColor3 = Color3.fromRGB(150, 105, 60)
letterHeader.TextXAlignment = Enum.TextXAlignment.Left
letterHeader.Parent = letterFrame

local letterTitle = Instance.new("TextLabel")
letterTitle.Size = UDim2.new(1, -32, 0, 36)
letterTitle.Position = UDim2.new(0, 16, 0, 32)
letterTitle.BackgroundTransparency = 1
letterTitle.Font = Enum.Font.FredokaOne
letterTitle.TextSize = 30
letterTitle.TextColor3 = BERRY
letterTitle.TextXAlignment = Enum.TextXAlignment.Left
letterTitle.TextScaled = false
letterTitle.TextTruncate = Enum.TextTruncate.AtEnd
letterTitle.Parent = letterFrame

-- Body scrolls when the letter is longer than the popup
local letterScroll = Instance.new("ScrollingFrame")
letterScroll.Size = UDim2.new(1, -32, 1, -150)
letterScroll.Position = UDim2.new(0, 16, 0, 74)
letterScroll.BackgroundTransparency = 1
letterScroll.BorderSizePixel = 0
letterScroll.ScrollBarThickness = 6
letterScroll.ScrollBarImageColor3 = Color3.fromRGB(150, 105, 60)
letterScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
letterScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
letterScroll.Parent = letterFrame

local letterBody = Instance.new("TextLabel")
letterBody.Size = UDim2.new(1, -10, 0, 0)
letterBody.AutomaticSize = Enum.AutomaticSize.Y
letterBody.BackgroundTransparency = 1
letterBody.Font = Enum.Font.Kalam
letterBody.TextSize = 21
letterBody.TextColor3 = INK
letterBody.TextWrapped = true
letterBody.TextXAlignment = Enum.TextXAlignment.Left
letterBody.TextYAlignment = Enum.TextYAlignment.Top
letterBody.Parent = letterScroll

local letterSignature = Instance.new("TextLabel")
letterSignature.Size = UDim2.new(1, -32, 0, 26)
letterSignature.Position = UDim2.new(0, 16, 1, -72)
letterSignature.BackgroundTransparency = 1
letterSignature.Font = Enum.Font.Kalam
letterSignature.TextSize = 20
letterSignature.TextColor3 = BERRY
letterSignature.TextXAlignment = Enum.TextXAlignment.Right
letterSignature.Parent = letterFrame

local closeLetter = button(letterFrame, { key = "ui.close" }, Color3.fromRGB(150, 105, 60))
closeLetter.AnchorPoint = Vector2.new(0.5, 1)
closeLetter.Position = UDim2.new(0.5, 0, 1, -10)
closeLetter.Size = UDim2.new(0, 140, 0, 34)

-- -------------------------------------------------------------------------
-- Letters list
-- -------------------------------------------------------------------------
local listFrame = Instance.new("Frame")
listFrame.Name = "LetterList"
listFrame.AnchorPoint = Vector2.new(0.5, 0.5)
listFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
listFrame.Size = UDim2.new(0, 340, 0, 0)
listFrame.AutomaticSize = Enum.AutomaticSize.Y
listFrame.BackgroundColor3 = PARCHMENT
listFrame.BorderSizePixel = 0
listFrame.Visible = false
listFrame.Parent = screenGui
round(listFrame, 12)
stroke(listFrame, Color3.fromRGB(150, 105, 60), 4)

local listScale = Instance.new("UIScale")
listScale.Parent = listFrame

local listPadding = Instance.new("UIPadding")
listPadding.PaddingLeft = UDim.new(0, 14)
listPadding.PaddingRight = UDim.new(0, 14)
listPadding.PaddingTop = UDim.new(0, 12)
listPadding.PaddingBottom = UDim.new(0, 12)
listPadding.Parent = listFrame

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 6)
listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
listLayout.Parent = listFrame

local listTitle = Instance.new("TextLabel")
listTitle.LayoutOrder = 0
listTitle.Size = UDim2.new(1, 0, 0, 34)
listTitle.BackgroundTransparency = 1
listTitle.Font = Enum.Font.FredokaOne
listTitle.TextSize = 26
listTitle.TextColor3 = BERRY
listTitle.Parent = listFrame

-- The rows scroll, so the tabs, hint and Close button fit on short screens
local ROW_HEIGHT = 32
local ROW_GAP = 6
local ROWS_HEIGHT = TOTAL_LETTERS * (ROW_HEIGHT + ROW_GAP) - ROW_GAP
local FIXED_HEIGHT = 250 -- tabs, title, hint, Close, padding and the top bar inset

local rowList = Instance.new("ScrollingFrame")
rowList.Name = "Rows"
rowList.LayoutOrder = 1
rowList.Size = UDim2.new(1, 0, 0, ROWS_HEIGHT)
rowList.CanvasSize = UDim2.new(0, 0, 0, 0)
rowList.AutomaticCanvasSize = Enum.AutomaticSize.Y
rowList.ScrollBarThickness = 6
rowList.ScrollBarImageColor3 = Color3.fromRGB(150, 105, 60)
rowList.BackgroundTransparency = 1
rowList.BorderSizePixel = 0
rowList.Parent = listFrame

local rowLayout = Instance.new("UIListLayout")
rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowLayout.Padding = UDim.new(0, ROW_GAP)
rowLayout.Parent = rowList

local function fitRows()
	local camera = workspace.CurrentCamera
	local screenHeight = camera and camera.ViewportSize.Y or 0
	rowList.Size = UDim2.new(1, 0, 0, math.clamp(screenHeight - FIXED_HEIGHT, ROW_HEIGHT * 2, ROWS_HEIGHT))
end

local rows = {} -- [n] = TextButton

local openLetter -- forward declaration (rows open letters)

for n, letter in ipairs(StoryContent.LETTERS) do
	local row = button(rowList, "", Color3.fromRGB(235, 220, 185))
	row.Name = "Letter_" .. n
	row.LayoutOrder = n
	row.Size = UDim2.new(1, -8, 0, ROW_HEIGHT) -- room for the scroll bar
	row.TextSize = 16
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = INK
	local rowPadding = Instance.new("UIPadding")
	rowPadding.PaddingLeft = UDim.new(0, 10)
	rowPadding.Parent = row
	row.Activated:Connect(function()
		if found[letter.id] then
			openLetter(letter.id)
		end
	end)
	rows[n] = row
end

local listHint = Instance.new("TextLabel")
listHint.LayoutOrder = 100
listHint.Size = UDim2.new(1, 0, 0, 0)
listHint.AutomaticSize = Enum.AutomaticSize.Y
listHint.BackgroundTransparency = 1
listHint.Font = Enum.Font.Gotham
listHint.TextSize = 14
listHint.TextWrapped = true
listHint.TextColor3 = Color3.fromRGB(120, 90, 60)
listHint.Parent = listFrame
LocaleStamp.show(listHint, { key = "letters.hint" })

local closeList = button(listFrame, { key = "ui.close" }, Color3.fromRGB(150, 105, 60))
closeList.LayoutOrder = 101
closeList.Size = UDim2.new(0, 140, 0, 34)

local function refreshList()
	LocaleStamp.show(listTitle, { key = "letters.list_title", params = { found = foundCount, total = TOTAL_LETTERS } })
	for n, letter in ipairs(StoryContent.LETTERS) do
		local row = rows[n]
		if found[letter.id] then
			LocaleStamp.show(row, {
				key = "letters.row_found",
				params = { n = n, title = Locale.ref("story.LETTERS." .. letter.id .. ".title") },
			})
			row.BackgroundColor3 = Color3.fromRGB(255, 235, 190)
			row.TextColor3 = INK
			row.AutoButtonColor = true
		else
			LocaleStamp.show(row, { key = "letters.row_locked", params = { n = n } })
			row.BackgroundColor3 = Color3.fromRGB(215, 205, 185)
			row.TextColor3 = Color3.fromRGB(150, 140, 125)
			row.AutoButtonColor = false
		end
	end
end

-- -------------------------------------------------------------------------
-- Opening and closing
-- -------------------------------------------------------------------------
local mysteryPage -- the 🎄 Mystery window, mounted below
local returnTo = nil -- "letters" | "mystery": the tab the open parchment came from

local function openTab()
	if listFrame.Visible then
		return "letters"
	elseif mysteryPage.frame.Visible then
		return "mystery"
	end
	return nil
end

local function hideWindows()
	listFrame.Visible = false
	mysteryPage.frame.Visible = false
end

-- Each part is a key spec { key, params } or plain text (LocaleStamp.show).
-- signature is optional: only Pip's letters are signed under the text
local function openParchment(header, title, body, signature)
	returnTo = openTab()
	hideWindows()
	LocaleStamp.show(letterHeader, header)
	LocaleStamp.show(letterTitle, title)
	LocaleStamp.show(letterBody, body)
	LocaleStamp.show(letterSignature, signature or "")
	letterScroll.CanvasPosition = Vector2.new(0, 0)
	letterFrame.Visible = true
	popIn(letterScale)
end

openLetter = function(letterId)
	local n = letterNumber[letterId]
	local letter = n and StoryContent.LETTERS[n]
	if not letter then
		return
	end
	local path = "story.LETTERS." .. letter.id
	openParchment(
		{ key = "letters.header", params = { n = n, total = TOTAL_LETTERS } },
		{ key = path .. ".title" },
		{ key = path .. ".body" },
		{ key = "letters.signature" }
	)
end

mysteryPage = MysteryPage.mount(screenGui, {
	button = button,
	round = round,
	stroke = stroke,
	PARCHMENT = PARCHMENT,
	INK = INK,
	BERRY = BERRY,
	openParchment = openParchment,
})

local mysteryScale = Instance.new("UIScale")
mysteryScale.Parent = mysteryPage.frame

-- -------------------------------------------------------------------------
-- Tabs: "✉ Letters | 🎄 Mystery" on top of both windows
-- -------------------------------------------------------------------------
local mysteryAvailable = false -- the mystery is on, or this player has clues
local lastTab = "letters" -- L and the letters button reopen this tab
local tabStrips = {}
local showTab -- forward declaration (the tab buttons switch tabs)

local function tabStrip(parent, current)
	local strip = Instance.new("Frame")
	strip.Name = "Tabs"
	strip.Size = UDim2.new(1, 0, 0, 30)
	strip.BackgroundTransparency = 1
	strip.Visible = false
	strip.Parent = parent
	local lettersTab = button(strip, { key = "ui.tab_letters" }, current == "letters" and TAB_ON or TAB_OFF)
	lettersTab.Size = UDim2.new(0.5, -3, 1, 0)
	lettersTab.TextSize = 15
	local mysteryTab = button(strip, { key = "ui.tab_mystery" }, current == "mystery" and TAB_ON or TAB_OFF)
	mysteryTab.Position = UDim2.new(0.5, 3, 0, 0)
	mysteryTab.Size = UDim2.new(0.5, -3, 1, 0)
	mysteryTab.TextSize = 15
	lettersTab.Activated:Connect(function()
		showTab("letters")
	end)
	mysteryTab.Activated:Connect(function()
		showTab("mystery")
	end)
	table.insert(tabStrips, strip)
	return strip
end

tabStrip(listFrame, "letters").LayoutOrder = -1 -- above the list title
tabStrip(mysteryPage.tabSlot, "mystery").Size = UDim2.new(1, 0, 1, 0)

showTab = function(tab)
	if tab == "mystery" and not mysteryAvailable then
		tab = "letters"
	end
	local wasOpen = openTab() ~= nil
	lastTab = tab
	returnTo = nil
	letterFrame.Visible = false
	if tab == "mystery" then
		listFrame.Visible = false
		mysteryPage.frame.Visible = true
		if not wasOpen then
			popIn(mysteryScale)
		end
	else
		mysteryPage.frame.Visible = false
		refreshList()
		fitRows()
		listFrame.Visible = true
		if not wasOpen then
			popIn(listScale)
		end
	end
end

local function toggleWindows()
	if openTab() then
		hideWindows()
	else
		showTab(lastTab)
	end
end

closeLetter.Activated:Connect(function()
	letterFrame.Visible = false
	if returnTo then
		local tab = returnTo
		returnTo = nil
		showTab(tab) -- back to the tab it was opened from
	end
end)

closeList.Activated:Connect(hideWindows)

lettersButton.Activated:Connect(toggleWindows)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.L then
		return
	end
	toggleWindows()
end)

-- -------------------------------------------------------------------------
-- Letter scrolls in the world: mark the ones this player has read
-- -------------------------------------------------------------------------
local waitingForPrompt = {} -- [part] = true while a listener waits for its prompt

local function markLetterPart(part)
	local letterId = part:GetAttribute("LetterId")
	if not found[letterId] then
		return
	end
	local prompt = part:FindFirstChild("LetterPrompt")
	if not prompt then
		-- The prompt can replicate after the tagged part: mark it when it arrives
		if not waitingForPrompt[part] then
			waitingForPrompt[part] = true
			local connection
			connection = part.ChildAdded:Connect(function(child)
				if child.Name == "LetterPrompt" then
					connection:Disconnect()
					waitingForPrompt[part] = nil
					markLetterPart(part)
				end
			end)
		end
	elseif prompt:IsA("ProximityPrompt") then
		-- Local keys: the Localizer shows them, and other players still see a new letter
		LocaleStamp.stampKeys(
			prompt,
			{ ActionKey = "prompt.read_again", ObjectKey = "prompt.letter_read" },
			{ n = part:GetAttribute("LetterNumber") or 0 }
		)
	end
	local glow = part:FindFirstChildOfClass("PointLight")
	if glow then
		glow.Brightness = 0.4
	end
end

local function markAllLetterParts()
	for _, part in ipairs(CollectionService:GetTagged(LETTER_TAG)) do
		markLetterPart(part)
	end
end

CollectionService:GetInstanceAddedSignal(LETTER_TAG):Connect(markLetterPart)

-- -------------------------------------------------------------------------
-- Server events
-- -------------------------------------------------------------------------
EventState.get("QuestUpdate").subscribe(function(payload)
	local letters = payload.letters
	if type(letters) ~= "table" or type(letters.ids) ~= "table" then
		return
	end
	found = {}
	foundCount = 0
	for _, letterId in ipairs(letters.ids) do
		if letterNumber[letterId] then
			found[letterId] = true
			foundCount = foundCount + 1
		end
	end
	refreshButton()
	lettersButton.Visible = true
	if listFrame.Visible then
		refreshList()
	end
	markAllLetterParts()
end)

ShowLetter.OnClientEvent:Connect(function(letterId)
	openLetter(letterId)
end)

local lastClueCount = nil
local lastFinaleDone = nil

EventState.get("MysteryUpdate").subscribe(function(payload)
	local clueCount = type(payload.found) == "table" and #payload.found or 0
	mysteryAvailable = payload.active == true or clueCount > 0
	for _, strip in ipairs(tabStrips) do
		strip.Visible = mysteryAvailable
	end
	-- A newly found clue makes L open the Mystery tab next ("Press L to read your clues")
	if lastClueCount and clueCount > lastClueCount then
		lastTab = "mystery"
	end
	-- ...and so does the finale, which leaves a letter there
	if lastFinaleDone == false and payload.finaleDone == true then
		lastTab = "mystery"
	end
	lastClueCount = clueCount
	lastFinaleDone = payload.finaleDone == true
	mysteryPage.render(payload)
	if mysteryAvailable then
		refreshButton()
		lettersButton.Visible = true
	elseif mysteryPage.frame.Visible then
		showTab("letters")
	end
end)
