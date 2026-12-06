-- ChristmasMystery.lua
-- The Christmas Mystery, "Who leaves the presents?": six messenger animals
-- in red scarves each tell one clue, in any order, and point to the next
-- missing one. Text lives in StoryContent.MYSTERY, spots and tuning in
-- Config.MYSTERY_*, the pure rules in Shared/MysteryRules.
--
-- Who is talking decides the greeting (playerKind):
--   • "child"  — the name contains StoryContent.CHILD_NAME, or the UserId is
--                in Config.MYSTERY_CHILD_USER_IDS: "Hi Agata! Is it you?"
--   • "friend" — a Roblox friend of a child in the server (or of a listed id)
--   • "other"  — "Do you know Agata? I have a message for her!"
-- Everything said goes to the speaking player's screen only (ShowDialogue,
-- Notify); prompt text is the same for everyone and never names the child.
--
-- Progress is saved as GameSystems story flags: "clue:<id>" per clue. A clue
-- is flagged before its reward is paid, so nothing pays twice. Clients get
-- their state through MysteryUpdate.
--
-- From Config.MYSTERY_FINALE_AT (Christmas Eve), a player with every clue can
-- open the Mystery Present under the big tree: Pip's reveal plays on their
-- screen only (PlayFinale + ShowDialogue). The first time it pays once, and
-- saves "mystery:finale" and the keepsake "keepsake:star": a sparkle on the
-- character, added on every spawn and kept after the season. The countdown
-- sign by the tree shows the sleeps left.
--
-- Nothing is built when Config.SEASONAL_THEME ~= "christmas", but players
-- who found clues still get a read-only MysteryUpdate after the season.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MysteryRules = require(Shared:WaitForChild("MysteryRules"))
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local ToolUtil = require(script.Parent.ToolUtil)
local MysteryModels = require(script.Parent.MysteryModels)

local ChristmasMystery = {}

local Config = nil
local GameSystems = nil
local RemoteEvents = nil
local StoryContent = nil
local QuestSystem = nil
local MYSTERY = nil

local clueIndex = {} -- [clueId] = position in MYSTERY.clues
local lastTalk = {} -- [UserId] = os.clock() of the last talk
local lastOpen = {} -- [UserId] = os.clock() of the last Mystery Present open
local friendCache = {} -- ["<UserId>:<child UserId>"] = boolean
local refs = nil

-- -------------------------------------------------------------------------
-- Helpers
-- -------------------------------------------------------------------------

local function themeOn()
	return Config.SEASONAL_THEME == "christmas"
end

local function notify(player, key, params)
	ToolUtil.notify(RemoteEvents, player, key, params)
end

-- The mystery's text in the player's language (ids and order as in MYSTERY)
local function mysteryFor(lang)
	return Locale.story(lang, StoryContent).MYSTERY
end

-- Params for a template with {sleeps}: "18 sleeps" / "18 ночей"
local function sleepsParams()
	return {
		sleeps = Locale.ref("mystery.sleeps"),
		n = MysteryRules.sleepsUntil(os.time(), Config.MYSTERY_FINALE_AT, Config.MYSTERY_UTC_OFFSET_HOURS),
	}
end

local function append(list, items)
	for _, item in ipairs(items) do
		table.insert(list, item)
	end
end

-- { [clueId] = true } for every clue the player has found
local function foundSet(player)
	local found = {}
	for _, clue in ipairs(MYSTERY.clues) do
		if GameSystems.hasStoryFlag(player, MysteryRules.clueFlag(clue.id)) then
			found[clue.id] = true
		end
	end
	return found
end

local function isChildPlayer(player)
	return MysteryRules.isChild(
		player.Name,
		player.DisplayName,
		player.UserId,
		StoryContent.CHILD_NAME,
		Config.MYSTERY_CHILD_USER_IDS
	)
end

-- -------------------------------------------------------------------------
-- Who is talking
-- -------------------------------------------------------------------------

-- UserIds this player could be a friend of: children in the server, then
-- the configured ids.
local function childTargets(player)
	local targets, seen = {}, { [player.UserId] = true }
	for _, other in ipairs(Players:GetPlayers()) do
		if not seen[other.UserId] and isChildPlayer(other) then
			seen[other.UserId] = true
			table.insert(targets, other.UserId)
		end
	end
	for _, id in ipairs(Config.MYSTERY_CHILD_USER_IDS) do
		if not seen[id] then
			seen[id] = true
			table.insert(targets, id)
		end
	end
	return targets
end

-- IsFriendsWith is a web call: an error counts as "not a friend", and the
-- answer is kept for the session either way.
local function isFriendOf(player, target)
	local key = player.UserId .. ":" .. target
	local cached = friendCache[key]
	if cached == nil then
		local ok, result = pcall(player.IsFriendsWith, player, target)
		cached = ok and result == true
		friendCache[key] = cached
	end
	return cached
end

function ChristmasMystery.playerKind(player)
	if isChildPlayer(player) then
		return "child"
	end
	for _, target in ipairs(childTargets(player)) do
		if isFriendOf(player, target) then
			return "friend"
		end
	end
	return "other"
end

-- -------------------------------------------------------------------------
-- Client state
-- -------------------------------------------------------------------------

function ChristmasMystery.sendUpdate(player)
	local found = foundSet(player)
	local ids = {}
	for _, clue in ipairs(MYSTERY.clues) do
		if found[clue.id] then
			table.insert(ids, clue.id)
		end
	end
	ToolUtil.fireClient(Config, RemoteEvents, "MysteryUpdate", player, {
		active = themeOn(),
		found = ids,
		total = #MYSTERY.clues,
		finaleDone = GameSystems.hasStoryFlag(player, MysteryRules.FINALE_FLAG),
		unlockAt = Config.MYSTERY_FINALE_AT,
		utcOffsetHours = Config.MYSTERY_UTC_OFFSET_HOURS,
		isChild = isChildPlayer(player),
	})
end

-- -------------------------------------------------------------------------
-- Talking to a messenger
-- -------------------------------------------------------------------------

-- Where to go next: the next missing clue's pointer, or (every clue found)
-- the way to the Christmas Eve finale. M is the mystery in language lang.
local function reminder(M, lang, found, index)
	local nextClue = MysteryRules.nextMissing(M.clues, found, index)
	if nextClue then
		return nextClue.pointer
	end
	if os.time() < Config.MYSTERY_FINALE_AT then
		return Locale.format(M.allFoundEarly, lang, sleepsParams())
	end
	return M.allFoundOpen
end

-- The Castle Keeper's tip for the player's current quest step, if any
local function keeperTip(player, M, lang)
	local step = QuestSystem and QuestSystem.currentStep and QuestSystem.currentStep(player)
	if not step or type(step.tip) ~= "string" or step.tip == "" then
		return nil
	end
	local tip = step.tip
	for _, localized in ipairs(Locale.story(lang, StoryContent).QUESTS) do
		if localized.id == step.id and type(localized.tip) == "string" then
			tip = localized.tip
		end
	end
	return M.tipLead .. tip
end

-- Night is ClockTime >= 20 or < 6, polled from Lighting (as everywhere else)
local function isNight()
	local clock = game:GetService("Lighting").ClockTime
	return type(clock) == "number" and (clock >= 20 or clock < 6)
end

function ChristmasMystery.talk(player, clueId)
	local index = clueIndex[clueId]
	if not index then
		return
	end
	local clue = MYSTERY.clues[index]
	if not GameSystems.isDataReady(player) then
		notify(player, "story.MYSTERY.loading")
		return
	end
	if ToolUtil.onCooldown(lastTalk, player.UserId, Config.MYSTERY_TALK_COOLDOWN) then
		return
	end

	local kind = ChristmasMystery.playerKind(player)
	if player.Parent ~= Players then
		return -- left while the friend check yielded: their rejoined session must not get this
	end
	local lang = Locale.of(player)
	local M = mysteryFor(lang)
	local text = M.clues[index] -- this clue in the player's language
	local found = foundSet(player)
	local tip = keeperTip(player, M, lang)
	local lines = {}

	if GameSystems.hasStoryFlag(player, MysteryRules.FINALE_FLAG) then
		append(lines, M.afterFinale)
		if tip then
			table.insert(lines, tip)
		end
	elseif found[clueId] then
		table.insert(lines, kind == "child" and M.greetings.againChild or M.greetings.again)
		table.insert(lines, reminder(M, lang, found, index))
		if tip then
			table.insert(lines, tip)
		end
	else
		append(lines, M.greetings[kind])
		if kind == "child" then
			table.insert(lines, text.childLine)
		end
		append(lines, text.lines)
		-- The flag goes in before the reward, so a clue never pays twice
		if GameSystems.addStoryFlag(player, MysteryRules.clueFlag(clueId)) then
			GameSystems.payReward(player, Config.MYSTERY_CLUE_REWARD)
		end
		found[clueId] = true
		table.insert(lines, reminder(M, lang, found, index))
		if MysteryRules.foundCount(MYSTERY.clues, found) == 1 then
			notify(player, "story.MYSTERY.firstClueToast")
		end
		ChristmasMystery.sendUpdate(player)
	end

	if text.night and isNight() then
		table.insert(lines, 1, text.night)
	end
	ToolUtil.fireClient(
		Config,
		RemoteEvents,
		"ShowDialogue",
		player,
		{ speaker = text.messenger, icon = clue.icon, lines = lines }
	)
end

-- -------------------------------------------------------------------------
-- The Christmas Eve present, Pip's finale and the keepsake
-- -------------------------------------------------------------------------

local SPARKLE_NAME = "MysteryStarSparkle"

-- Makes sure a player who earned the keepsake has exactly one sparkle on
-- the character (default: their current one). False when there is no
-- keepsake or no HumanoidRootPart yet.
function ChristmasMystery.applyKeepsake(player, character)
	if not GameSystems.hasStoryFlag(player, MysteryRules.KEEPSAKE_FLAG) then
		return false
	end
	character = character or player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	if root:FindFirstChild(SPARKLE_NAME) then
		return true
	end
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = SPARKLE_NAME
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 240, 190), Color3.fromRGB(255, 255, 255))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.25, 0)
	sparkle.Transparency = NumberSequence.new(0.2, 1)
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Rate = 4
	sparkle.Speed = NumberRange.new(0.5, 1)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = root
	return true
end

local function giveGiftFood(player)
	local foodType = ToolUtil.findFoodType(Config.FOOD_TYPES, Config.MYSTERY_GIFT_FOOD)
	if not foodType then
		return
	end
	if player.Backpack and ToolUtil.hasRoomForFood(player, Config.MAX_FOOD_CARRIED) then
		ToolUtil.makeFoodTool(foodType).Parent = player.Backpack
	else
		GameSystems.addMoney(player, foodType.sellPrice) -- hands full: its worth in money
	end
end

local function finaleLines(player, kind, finale)
	local lines = {}
	append(lines, finale.pip)
	if next(GameSystems.getLetters(player)) ~= nil then
		table.insert(lines, finale.lettersLine)
	end
	append(lines, kind == "child" and finale.child or finale.other)
	table.insert(lines, finale.letterLine)
	return lines
end

function ChristmasMystery.openPresent(player)
	if not GameSystems.isDataReady(player) then
		notify(player, "story.MYSTERY.loading")
		return
	end
	if ToolUtil.onCooldown(lastOpen, player.UserId, Config.MYSTERY_TALK_COOLDOWN) then
		return
	end
	local found = MysteryRules.foundCount(MYSTERY.clues, foundSet(player))
	if found < #MYSTERY.clues then
		notify(player, "story.MYSTERY.present.notYet", { found = found, total = #MYSTERY.clues })
		return
	end
	if os.time() < Config.MYSTERY_FINALE_AT then
		notify(player, "story.MYSTERY.present.tooEarly", sleepsParams())
		return
	end

	local kind = ChristmasMystery.playerKind(player)
	if player.Parent ~= Players then
		return -- left while the friend check yielded: their rejoined session must not get this
	end
	-- First time only: flags go in before anything is paid
	if GameSystems.addStoryFlag(player, MysteryRules.FINALE_FLAG) then
		GameSystems.addStoryFlag(player, MysteryRules.KEEPSAKE_FLAG)
		-- Leaderstats are public, so the child's reward is the same as everyone's:
		-- her special present is the finale on her own screen
		GameSystems.payReward(player, Config.MYSTERY_FINALE_REWARD)
		giveGiftFood(player)
		ChristmasMystery.applyKeepsake(player)
		ChristmasMystery.sendUpdate(player)
	end

	-- Every time: replaying the reveal is free
	ToolUtil.fireClient(
		Config,
		RemoteEvents,
		"PlayFinale",
		player,
		{ variant = kind, position = refs and refs.presentPart.Position }
	)
	local finale = mysteryFor(Locale.of(player)).finale
	ToolUtil.fireClient(Config, RemoteEvents, "ShowDialogue", player, {
		speaker = finale.speaker,
		icon = MYSTERY.finale.icon,
		lines = finaleLines(player, kind, finale),
	})
end

-- Stamps the countdown sign (each client shows it in its language) and
-- returns its English text
function ChristmasMystery.refreshSign()
	local key, params = "story.MYSTERY.sign.open", nil
	if os.time() < Config.MYSTERY_FINALE_AT then
		key, params = "story.MYSTERY.sign.counting", sleepsParams()
	end
	if refs and refs.signLabel then
		LocaleStamp.stamp(refs.signLabel, key, params)
	end
	return Locale.t(Locale.DEFAULT, key, params)
end

-- -------------------------------------------------------------------------
-- Lifecycle
-- -------------------------------------------------------------------------

-- The keepsake goes on every new character, in season or not: at once, or
-- when its HumanoidRootPart arrives, however late, until the character goes
local function watchCharacters(player)
	player.CharacterAdded:Connect(function(character)
		if not GameSystems.hasStoryFlag(player, MysteryRules.KEEPSAKE_FLAG) then
			return
		end
		if character:FindFirstChild("HumanoidRootPart") then
			ChristmasMystery.applyKeepsake(player, character)
			return
		end
		local waiting, removed
		waiting = character.ChildAdded:Connect(function(child)
			if child.Name == "HumanoidRootPart" then
				waiting:Disconnect()
				removed:Disconnect()
				ChristmasMystery.applyKeepsake(player, character)
			end
		end)
		removed = character.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				waiting:Disconnect()
				removed:Disconnect()
			end
		end)
	end)
end

local function hasMysteryProgress(player)
	return GameSystems.hasStoryFlag(player, MysteryRules.FINALE_FLAG) or next(foundSet(player)) ~= nil
end

local function onDataReady(player)
	if themeOn() or hasMysteryProgress(player) then
		ChristmasMystery.sendUpdate(player)
	end
	ChristmasMystery.applyKeepsake(player) -- saved keepsake, character spawned before the load
end

function ChristmasMystery.init(config, gameSystems, remoteEvents, storyContent, questSystem)
	Config = config
	GameSystems = gameSystems
	RemoteEvents = remoteEvents
	StoryContent = storyContent
	QuestSystem = questSystem
	MYSTERY = StoryContent.MYSTERY
	lastTalk = {}
	lastOpen = {}
	friendCache = {}
	refs = nil

	clueIndex = {}
	for index, clue in ipairs(MYSTERY.clues) do
		clueIndex[clue.id] = index
	end

	GameSystems.onDataReady(onDataReady)
	Players.PlayerAdded:Connect(watchCharacters)
	-- Players already here, and those whose load finished before this module started
	for _, player in ipairs(Players:GetPlayers()) do
		watchCharacters(player)
		if GameSystems.isDataReady(player) then
			onDataReady(player)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		lastTalk[player.UserId] = nil
		lastOpen[player.UserId] = nil
		local prefix = player.UserId .. ":"
		for key in pairs(friendCache) do
			if string.sub(key, 1, #prefix) == prefix then
				friendCache[key] = nil
			end
		end
	end)
end

-- Builds the messengers, the Mystery Present and the countdown sign under a
-- "ChristmasMystery" model. Returns refs, or nil when the theme is off.
function ChristmasMystery.build()
	if not themeOn() then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "ChristmasMystery"
	model.Parent = workspace

	local prompts = {}
	for _, clue in ipairs(MYSTERY.clues) do
		local spot = Config.MYSTERY_SPOTS[clue.id]
		if spot then
			local _, prompt = MysteryModels.buildMessenger(model, clue, spot)
			prompt.Triggered:Connect(function(player)
				ChristmasMystery.talk(player, clue.id)
			end)
			prompts[clue.id] = prompt
		end
	end

	local presentPart, presentPrompt = MysteryModels.buildPresent(model, Config.MYSTERY_SPOTS.present)
	local _, signLabel = MysteryModels.buildSign(model, Config.MYSTERY_SPOTS.sign)

	presentPrompt.Triggered:Connect(ChristmasMystery.openPresent)

	refs = {
		model = model,
		prompts = prompts,
		presentPart = presentPart,
		presentPrompt = presentPrompt,
		signLabel = signLabel,
	}

	-- The countdown changes once a day; a minute is plenty
	ChristmasMystery.refreshSign()
	task.spawn(function()
		while signLabel.Parent do
			task.wait(60)
			ChristmasMystery.refreshSign()
		end
	end)
	return refs
end

return ChristmasMystery
