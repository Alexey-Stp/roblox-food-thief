-- MysteryPage.lua  (ModuleScript in GameClient, required by LetterUI)
-- The "🎄 Mystery" tab of the letters window, on this player's screen only:
-- the countdown to Christmas Eve, the suspects board, the six clues (found
-- ones open again as a parchment) and, after the finale, Pip's letter.
-- Everything is drawn from the last MysteryUpdate payload and
-- StoryContent.MYSTERY; the rules (sleeps, suspects) are the shared MysteryRules.
-- Labels are stamped with keys (LocaleStamp.show), so the Localizer keeps them in
-- the player's language; the suspects board is drawn again when it changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryContent = require(Shared:WaitForChild("StoryContent"))
local MysteryRules = require(Shared:WaitForChild("MysteryRules"))
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))

local MYSTERY = StoryContent.MYSTERY
local COUNTDOWN_REFRESH = 60 -- seconds between countdown updates while the page is open
local TAB_HEIGHT = 30
local CLOSE_HEIGHT = 34
local GAP = 6

local BROWN = Color3.fromRGB(150, 105, 60)
local MUTED = Color3.fromRGB(120, 90, 60)
local FOUND_ROW = Color3.fromRGB(255, 235, 190)
local MISSING_ROW = Color3.fromRGB(215, 205, 185)
local MISSING_TEXT = Color3.fromRGB(130, 120, 105)

local MysteryPage = {}

-- RichText needs &, < and > escaped in plain text
local function escape(text)
	return (tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function textLabel(parent, order, font, size, color)
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function padding(parent, left, right, top, bottom)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, left)
	pad.PaddingRight = UDim.new(0, right)
	pad.PaddingTop = UDim.new(0, top)
	pad.PaddingBottom = UDim.new(0, bottom)
	pad.Parent = parent
end

local function listLayout(parent)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, GAP)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = parent
end

-- ui = { button, round, stroke, PARCHMENT, INK, BERRY, openParchment }
-- Returns { frame, tabSlot, render(payload) }. tabSlot is an empty strip at the
-- top of the window for LetterUI's "✉ Letters | 🎄 Mystery" tabs.
function MysteryPage.mount(parent, ui)
	local frame = Instance.new("Frame")
	frame.Name = "MysteryPage"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.Size = UDim2.new(0, 340, 0.85, 0) -- as wide as the letters list
	frame.BackgroundColor3 = ui.PARCHMENT
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent
	ui.round(frame, 12)
	ui.stroke(frame, BROWN, 4)
	padding(frame, 14, 14, 12, 12)
	listLayout(frame)

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(340, 600)
	sizeLimit.Parent = frame

	local tabSlot = Instance.new("Frame")
	tabSlot.Name = "TabSlot"
	tabSlot.LayoutOrder = 0
	tabSlot.Size = UDim2.new(1, 0, 0, TAB_HEIGHT)
	tabSlot.BackgroundTransparency = 1
	tabSlot.Parent = frame

	-- Everything between the tabs and the Close button scrolls
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.LayoutOrder = 1
	scroll.Size = UDim2.new(1, 0, 1, -(TAB_HEIGHT + CLOSE_HEIGHT + 2 * GAP))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = BROWN
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = frame
	padding(scroll, 0, 10, 0, 4)
	listLayout(scroll)

	local close = ui.button(frame, { key = "ui.close" }, BROWN)
	close.LayoutOrder = 2
	close.Size = UDim2.new(0, 140, 0, CLOSE_HEIGHT)
	close.Activated:Connect(function()
		frame.Visible = false
	end)

	local title = textLabel(scroll, 1, Enum.Font.FredokaOne, 26, ui.BERRY)
	title.TextXAlignment = Enum.TextXAlignment.Center
	LocaleStamp.show(title, { key = "mystery.page_title" })

	local countdown = textLabel(scroll, 2, Enum.Font.GothamBold, 15, ui.INK)
	countdown.TextXAlignment = Enum.TextXAlignment.Center

	local intro = textLabel(scroll, 3, Enum.Font.Gotham, 14, MUTED)
	LocaleStamp.show(intro, { key = "story.MYSTERY.intro" })

	local suspectsHeader = textLabel(scroll, 4, Enum.Font.GothamBold, 16, ui.BERRY)
	LocaleStamp.show(suspectsHeader, { key = "mystery.question" })

	local board = textLabel(scroll, 5, Enum.Font.Gotham, 15, ui.INK)
	board.RichText = true
	board.LineHeight = 1.15

	local cluesHeader = textLabel(scroll, 6, Enum.Font.GothamBold, 16, ui.BERRY)

	local state = nil -- the last MysteryUpdate payload
	local found = {} -- [clueId] = true

	local clueRows = {}
	for n, clue in ipairs(MYSTERY.clues) do
		local row = ui.button(scroll, "", MISSING_ROW)
		row.Name = "Clue_" .. n
		row.LayoutOrder = 10 + n
		row.Size = UDim2.new(1, 0, 0, 32)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.TextSize = 15
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		padding(row, 10, 8, 6, 6)
		row.Activated:Connect(function()
			if found[clue.id] then
				local path = "story.MYSTERY.clues." .. clue.id
				ui.openParchment(
					{ key = "mystery.clue_header", params = { n = n, total = #MYSTERY.clues } },
					{ key = path .. ".messenger" },
					{ key = path .. ".lines" }
				)
			end
		end)
		clueRows[n] = row
	end

	-- After the finale: Pip's letter (the child) or thank-you note (everyone else)
	local finaleRow = ui.button(scroll, "", ui.BERRY)
	finaleRow.Name = "FinaleLetter"
	finaleRow.LayoutOrder = 50
	finaleRow.Size = UDim2.new(1, 0, 0, 36)
	finaleRow.TextSize = 16
	finaleRow.Visible = false
	finaleRow.Activated:Connect(function()
		if state and state.finaleDone then
			local note = "story.MYSTERY." .. (state.isChild and "childLetter" or "thankYouNote")
			ui.openParchment({ key = "mystery.page_title" }, { key = note .. ".title" }, { key = note .. ".body" })
		end
	end)

	-- A key spec for the countdown line, or nil when there is none
	local function countdownSpec()
		if not state then
			return nil
		end
		if state.finaleDone then
			return { key = "mystery.solved" }
		end
		local unlockAt = tonumber(state.unlockAt)
		if not state.active or not unlockAt then
			return nil
		end
		local sleeps =
			MysteryRules.sleepsUntil(workspace:GetServerTimeNow(), unlockAt, tonumber(state.utcOffsetHours) or 0)
		if sleeps <= 0 then
			return { key = "mystery.christmas_eve" }
		end
		return { key = "mystery.countdown", params = { sleeps = Locale.ref("mystery.sleeps"), n = sleeps } }
	end

	local function refreshCountdown()
		local spec = countdownSpec()
		LocaleStamp.show(countdown, spec or "")
		countdown.Visible = spec ~= nil
	end

	-- RichText, so drawn here in the player's language (and again when it changes)
	local function boardText()
		local mystery = Locale.story(Locale.of(Players.LocalPlayer)).MYSTERY
		local result = MysteryRules.board(mystery, found)
		local lines = {}
		for _, suspect in ipairs(result.suspects) do
			local text = escape(suspect.icon .. " " .. suspect.name)
			if suspect.ruledOut then
				text = '<font color="#968c7d"><s>' .. text .. "</s></font>"
			end
			table.insert(lines, text)
		end
		local unknown = mystery.unknownSuspect
		table.insert(lines, "<b>" .. escape(unknown.icon .. " " .. unknown.name) .. "</b>")
		for _, evidence in ipairs(result.evidence) do
			table.insert(lines, "      • " .. escape(evidence))
		end
		return table.concat(lines, "\n")
	end

	local function render(payload)
		if type(payload) ~= "table" then
			return
		end
		state = payload
		found = {}
		if type(payload.found) == "table" then
			for _, clueId in ipairs(payload.found) do
				found[clueId] = true
			end
		end
		local count = MysteryRules.foundCount(MYSTERY.clues, found)

		refreshCountdown()
		intro.Visible = count == 0
		board.Text = boardText()
		LocaleStamp.show(
			cluesHeader,
			{ key = "mystery.clues_header", params = { found = count, total = #MYSTERY.clues } }
		)
		for n, clue in ipairs(MYSTERY.clues) do
			local row = clueRows[n]
			local path = "story.MYSTERY.clues." .. clue.id
			if found[clue.id] then
				LocaleStamp.show(row, {
					key = "mystery.row_found",
					params = { n = n, icon = clue.icon, name = Locale.ref(path .. ".messenger") },
				})
				row.BackgroundColor3 = FOUND_ROW
				row.TextColor3 = ui.INK
				row.AutoButtonColor = true
			else
				LocaleStamp.show(
					row,
					{ key = "mystery.row_missing", params = { n = n, hint = Locale.ref(path .. ".hint") } }
				)
				row.BackgroundColor3 = MISSING_ROW
				row.TextColor3 = MISSING_TEXT
				row.AutoButtonColor = false
			end
		end

		finaleRow.Visible = payload.finaleDone == true
		if payload.finaleDone then
			local note = payload.isChild and "childLetter" or "thankYouNote"
			LocaleStamp.show(
				finaleRow,
				{ key = "mystery.finale_row", params = { title = Locale.ref("story.MYSTERY." .. note .. ".title") } }
			)
		end
	end

	Locale.onChange(Players.LocalPlayer, function()
		if state then
			board.Text = boardText()
		end
	end)

	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			refreshCountdown()
		end
	end)

	task.spawn(function()
		while frame.Parent do
			task.wait(COUNTDOWN_REFRESH)
			if frame.Visible then
				refreshCountdown()
			end
		end
	end)

	return { frame = frame, tabSlot = tabSlot, render = render }
end

return MysteryPage
