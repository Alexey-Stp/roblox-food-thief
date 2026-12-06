-- QuestSystem.lua
-- The Castle Keeper's quest chain and Pip's hidden letters.
--
-- Quest steps and letters are data in StoryContent. A step is done when the
-- player has its id as a story flag (persisted by GameSystems); the current
-- step is the first one that is not done. Progress arrives as events:
--   • FoodStolenServer (FoodSystem)            → ("steal")
--   • QuestEvent bus, via ToolUtil.questEvent  → (kind, id) from any system
--   • the Castle Keeper's Talk prompt (registerKeeper) → ("talk", "keeper")
-- Only the current step counts an event. Rewards are paid exactly once,
-- because completing a step adds its flag first.
--
-- Letters are world parts with a "Read letter" prompt (attachLetter /
-- placeLetter). Reading one records it (first time: small reward), opens the
-- letter on that player's screen (ShowLetter) and reports ("letter", id).
--
-- Clients get their state through QuestUpdate:
--   { step = { id, title, text, index, total, progress, goal } | nil,
--     completed = title of a step just finished | nil, completedId = its id,
--     letters = { found, total, ids = { letterId, … } } }
-- QuestUI shows the step's title and text from StoryContent in the player's
-- language (by id); title / text / completed are the English fallback.
-- Toasts and dialogue are sent already translated (Locale.of(player)).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BuildUtil = require(Shared:WaitForChild("BuildUtil"))
local Locale = require(Shared:WaitForChild("Locale"))
local ToolUtil = require(script.Parent.ToolUtil)
local NpcUtil = require(script.Parent.NpcUtil)

local QuestSystem = {}

QuestSystem.LETTER_TAG = "PipLetter"

local Config = nil
local GameSystems = nil
local RemoteEvents = nil
local StoryContent = nil

local counts = {} -- [UserId] = { [stepId] = events counted this session }
local letterInfo = {} -- [letterId] = { number = n, letter = StoryContent entry }

-- -------------------------------------------------------------------------
-- Helpers
-- -------------------------------------------------------------------------

local function notify(player, key, params)
	ToolUtil.notify(RemoteEvents, player, key, params)
end

-- The story in the player's language
local function storyFor(player)
	return Locale.story(Locale.of(player), StoryContent)
end

-- A record (quest step, letter) as the player reads it: same id, their language
local function translated(player, listName, record)
	for _, other in ipairs(storyFor(player)[listName]) do
		if other.id == record.id then
			return other
		end
	end
	return record
end

-- Whether a quest event (kind, id) counts for a step's trigger
local function matches(trigger, kind, id)
	if trigger.kind ~= kind then
		return false
	end
	return trigger.id == nil or trigger.id == id
end

-- Flag prefix for the saved progress of a unique-counted step
local function uniquePrefix(step)
	return step.id .. ":"
end

local function uniqueProgress(player, step)
	local prefix = uniquePrefix(step)
	local n = 0
	for flag in pairs(GameSystems.getStoryFlags(player)) do
		if string.sub(flag, 1, #prefix) == prefix then
			n = n + 1
		end
	end
	return n
end

local function progressOf(player, step)
	if step.trigger.unique then
		return uniqueProgress(player, step)
	end
	local playerCounts = counts[player.UserId]
	return playerCounts and playerCounts[step.id] or 0
end

local function lettersPayload(player)
	local found = GameSystems.getLetters(player)
	local ids = {}
	for _, letter in ipairs(StoryContent.LETTERS) do
		if found[letter.id] then
			table.insert(ids, letter.id)
		end
	end
	return { found = #ids, total = #StoryContent.LETTERS, ids = ids }
end

-- -------------------------------------------------------------------------
-- Quest chain
-- -------------------------------------------------------------------------

-- The first step the player has not done yet (nil when the chain is finished).
function QuestSystem.currentStep(player)
	for index, step in ipairs(StoryContent.QUESTS) do
		if not GameSystems.hasStoryFlag(player, step.id) then
			return step, index
		end
	end
	return nil
end

-- Sends the player's quest + letter state to their client.
-- completedStep: the step just finished (shown in a banner), or nil
function QuestSystem.sendUpdate(player, completedStep)
	local payload = {
		letters = lettersPayload(player),
		completed = completedStep and completedStep.title,
		completedId = completedStep and completedStep.id,
	}
	local step, index = QuestSystem.currentStep(player)
	if step then
		payload.step = {
			id = step.id,
			title = step.title,
			text = step.text,
			index = index,
			total = #StoryContent.QUESTS,
			progress = progressOf(player, step),
			goal = step.trigger.count or 1,
		}
	end
	ToolUtil.fireClient(Config, RemoteEvents, "QuestUpdate", player, payload)
end

-- Shows a StoryContent.DIALOGUE entry on one player's screen.
-- oneOff: a dialogue the player can't trigger again (a step finishing) gets
-- its reading grace even inside the grace cooldown
function QuestSystem.showDialogue(player, key, oneOff)
	local dialogue = storyFor(player).DIALOGUE[key]
	if dialogue then
		if oneOff then
			-- ToolUtil.fireClient's own grace request is then refused by the fresh cooldown
			ToolUtil.startReadingGrace(Config, player, #dialogue.lines, true)
		end
		ToolUtil.fireClient(
			Config,
			RemoteEvents,
			"ShowDialogue",
			player,
			{ speaker = dialogue.speaker, lines = dialogue.lines }
		)
	end
end

-- A step the player already proved before it came up is done the moment it
-- becomes current: its doneIfFlag is set (the key was picked up early), or a
-- unique step already has all its saved progress (every beacon lit early).
local function alreadyDone(player, step)
	if step.doneIfFlag ~= nil and GameSystems.hasStoryFlag(player, step.doneIfFlag) then
		return true
	end
	return step.trigger.unique == true and uniqueProgress(player, step) >= (step.trigger.count or 1)
end

-- Unique progress is saved for later steps too, so a beacon lit before
-- "Light the Beacons" comes up still counts once it does.
local function recordLaterUniqueProgress(player, current, kind, id)
	if id == nil then
		return
	end
	for _, step in ipairs(StoryContent.QUESTS) do
		if
			step ~= current
			and step.trigger.unique
			and matches(step.trigger, kind, id)
			and not GameSystems.hasStoryFlag(player, step.id)
		then
			GameSystems.addStoryFlag(player, uniquePrefix(step) .. tostring(id))
		end
	end
end

local function completeStep(player, step)
	-- The flag goes first: a second event for the same step can't pay twice
	if not GameSystems.addStoryFlag(player, step.id) then
		return
	end
	local reward = Config.QUEST_REWARDS[step.id]
	GameSystems.payReward(player, reward)
	local money = reward and reward.money
	local title = translated(player, "QUESTS", step).title
	if money then
		notify(player, "notify.quest_complete_money", { title = title, money = money })
	else
		notify(player, "notify.quest_complete", { title = title })
	end
	if step.completeDialogue then
		QuestSystem.showDialogue(player, step.completeDialogue, true)
	end

	local nextStep = QuestSystem.currentStep(player)
	if nextStep and alreadyDone(player, nextStep) then
		completeStep(player, nextStep)
		return
	end
	if nextStep then
		notify(player, "notify.quest_new", { title = translated(player, "QUESTS", nextStep).title })
	end
	QuestSystem.sendUpdate(player, step)
end

-- Counts one quest event for the player's current step.
function QuestSystem.handleEvent(player, kind, id)
	-- Progress isn't known until the saved flags are in
	if not GameSystems.isDataReady(player) then
		return
	end
	local step = QuestSystem.currentStep(player)
	recordLaterUniqueProgress(player, step, kind, id)
	if not step or not matches(step.trigger, kind, id) then
		return
	end

	local goal = step.trigger.count or 1
	local progress
	if step.trigger.unique then
		if id == nil or not GameSystems.addStoryFlag(player, uniquePrefix(step) .. tostring(id)) then
			return -- the same thing twice doesn't count
		end
		progress = uniqueProgress(player, step)
	else
		local playerCounts = counts[player.UserId] or {}
		counts[player.UserId] = playerCounts
		playerCounts[step.id] = (playerCounts[step.id] or 0) + 1
		progress = playerCounts[step.id]
	end

	if progress >= goal then
		completeStep(player, step)
	else
		notify(
			player,
			"notify.quest_progress",
			{ title = translated(player, "QUESTS", step).title, progress = progress, goal = goal }
		)
		QuestSystem.sendUpdate(player)
	end
end

-- The Castle Keeper: talking completes a "talk keeper" step, otherwise he
-- gives a hint for the current step (DIALOGUE hint_<step id>).
function QuestSystem.talkToKeeper(player)
	if not GameSystems.isDataReady(player) then
		return
	end
	local step = QuestSystem.currentStep(player)
	if step and matches(step.trigger, "talk", "keeper") then
		QuestSystem.handleEvent(player, "talk", "keeper")
		return
	end
	local key = "keeper_done"
	if step then
		key = StoryContent.DIALOGUE["hint_" .. step.id] and ("hint_" .. step.id) or "keeper_idle"
	end
	QuestSystem.showDialogue(player, key)
end

-- Main calls this with the Keeper's "Talk" prompt once the castle is built.
function QuestSystem.registerKeeper(prompt)
	if prompt then
		prompt.Triggered:Connect(QuestSystem.talkToKeeper)
	end
end

-- -------------------------------------------------------------------------
-- Pip's letters
-- -------------------------------------------------------------------------

function QuestSystem.getLetter(letterId)
	local info = letterInfo[letterId]
	return info and info.letter, info and info.number
end

-- Records and opens a letter for one player.
function QuestSystem.readLetter(player, letterId, position)
	local info = letterInfo[letterId]
	if not info then
		return
	end
	-- Letters found in earlier sessions aren't known until the data has loaded
	if not GameSystems.isDataReady(player) then
		notify(player, "notify.letter_loading")
		return
	end
	local letter = info.letter
	if letter.requiresFlag and not GameSystems.hasStoryFlag(player, letter.requiresFlag) then
		local sealedText = translated(player, "LETTERS", letter).sealedText
		notify(player, "notify.letter_sealed", { text = sealedText or "@notify.letter_still_sealed" })
		return
	end
	if GameSystems.recordLetterFound(player, letterId) then
		GameSystems.payReward(player, Config.LETTER_REWARD)
		local letters = lettersPayload(player)
		notify(player, "notify.letter_found", { n = info.number, found = letters.found, total = letters.total })
		if position then
			ToolUtil.fireClient(Config, RemoteEvents, "FoodStolen", player, position) -- sparkle burst
		end
		QuestSystem.handleEvent(player, "letter", letterId)
	end
	ToolUtil.fireClient(Config, RemoteEvents, "ShowLetter", player, letterId)
	QuestSystem.sendUpdate(player)
end

-- Turns an existing part into letter letterId: tags it and adds the prompt.
function QuestSystem.attachLetter(letterId, part)
	local info = letterInfo[letterId]
	if not info then
		warn("[QuestSystem] Unknown letter id: " .. tostring(letterId))
		return nil
	end
	part:SetAttribute("LetterId", letterId)
	part:SetAttribute("LetterNumber", info.number)
	CollectionService:AddTag(part, QuestSystem.LETTER_TAG)
	-- Nobody is attacked while reading a letter
	CollectionService:AddTag(part, NpcUtil.SAFE_TAG)

	local prompt = BuildUtil.makePrompt(part, {
		Name = "LetterPrompt",
		actionKey = "prompt.read_letter",
		objectKey = "prompt.letter_for",
		params = { n = info.number },
		HoldDuration = 0.3,
		MaxActivationDistance = 10,
	})
	prompt.Triggered:Connect(function(player)
		QuestSystem.readLetter(player, letterId, part.Position)
	end)
	return prompt
end

-- Builds a glowing rolled-up letter at position and makes it readable.
function QuestSystem.placeLetter(letterId, position, parent)
	local model = Instance.new("Model")
	model.Name = "PipLetter_" .. letterId
	model.Parent = parent or workspace

	local scroll = BuildUtil.makePart({
		Name = "Scroll",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.2, 0.9, 0.9),
		Position = position,
		Color = Color3.fromRGB(255, 240, 200),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = model,
	})
	BuildUtil.makePart({
		Name = "Ribbon",
		Size = Vector3.new(0.35, 1, 1),
		Position = position,
		Color = Color3.fromRGB(220, 40, 90),
		Material = Enum.Material.Neon,
		decor = true,
		Parent = model,
	})
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 150)
	glow.Brightness = 1.5
	glow.Range = 10
	glow.Parent = scroll

	QuestSystem.attachLetter(letterId, scroll)
	return scroll
end

-- -------------------------------------------------------------------------
-- Lifecycle
-- -------------------------------------------------------------------------

local function isVeteran(player)
	return GameSystems.getFoodStolen(player) > 0
end

-- Runs once the player's saved progress is loaded (or the load gave up).
local function onDataReady(player)
	local fresh = next(GameSystems.getStoryFlags(player)) == nil
	-- Only players from before quests existed: a beginner who stole once and
	-- rejoined still has their next step (and its reward) ahead of them
	local veteran = fresh and isVeteran(player)
	if veteran then
		for _, step in ipairs(StoryContent.QUESTS) do
			if step.veteranSkip then
				GameSystems.addStoryFlag(player, step.id)
			end
		end
	end
	if fresh then
		QuestSystem.showDialogue(player, veteran and "welcome_back" or "welcome")
	end
	local step = QuestSystem.currentStep(player)
	if step and alreadyDone(player, step) then
		completeStep(player, step) -- sends the update itself
	else
		QuestSystem.sendUpdate(player)
	end
end

function QuestSystem.init(remoteEvents, config, gameSystems, storyContent)
	RemoteEvents = remoteEvents
	Config = config
	GameSystems = gameSystems
	StoryContent = storyContent
	counts = {}

	letterInfo = {}
	for number, letter in ipairs(StoryContent.LETTERS) do
		letterInfo[letter.id] = { number = number, letter = letter }
	end

	if RemoteEvents.FoodStolenServer then
		RemoteEvents.FoodStolenServer.Event:Connect(function(player)
			QuestSystem.handleEvent(player, "steal")
		end)
	end
	if RemoteEvents.QuestEvent then
		RemoteEvents.QuestEvent.Event:Connect(function(player, kind, id)
			QuestSystem.handleEvent(player, kind, id)
		end)
	end

	GameSystems.onDataReady(onDataReady)
	-- Players whose load finished before this module started
	for _, player in ipairs(Players:GetPlayers()) do
		if GameSystems.isDataReady(player) then
			onDataReady(player)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		counts[player.UserId] = nil
	end)
end

-- Main calls this after the world is built: places the letters whose spot
-- already exists. anchors = { [anchorName] = Part to attach to | Vector3 to
-- place a scroll at }. Unknown anchors are skipped (built by a later phase).
function QuestSystem.registerLetters(anchors, parent)
	local placed = 0
	for _, letter in ipairs(StoryContent.LETTERS) do
		local anchor = anchors[letter.anchor]
		if typeof(anchor) == "Vector3" then
			QuestSystem.placeLetter(letter.id, anchor, parent)
			placed = placed + 1
		elseif anchor then
			QuestSystem.attachLetter(letter.id, anchor)
			placed = placed + 1
		end
	end
	return placed
end

return QuestSystem
