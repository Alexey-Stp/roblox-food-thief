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
-- Nothing is built when Config.SEASONAL_THEME ~= "christmas", but players
-- who found clues still get a read-only MysteryUpdate after the season.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MysteryRules = require(Shared:WaitForChild("MysteryRules"))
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
local friendCache = {} -- ["<UserId>:<child UserId>"] = boolean
local refs = nil

-- -------------------------------------------------------------------------
-- Helpers
-- -------------------------------------------------------------------------

local function themeOn()
	return Config.SEASONAL_THEME == "christmas"
end

local function notify(player, text)
	ToolUtil.notify(RemoteEvents, player, text)
end

local function fireClient(eventName, player, payload)
	local event = RemoteEvents and RemoteEvents[eventName]
	if event then
		event:FireClient(player, payload)
	end
end

local function payReward(player, reward)
	if reward.money and reward.money > 0 then
		GameSystems.addMoney(player, reward.money)
	end
	if reward.score and reward.score > 0 then
		GameSystems.addScore(player, reward.score)
	end
end

local function append(list, items)
	for _, item in ipairs(items) do
		table.insert(list, item)
	end
end

-- Nil-safe per-player debounce: true when the player must wait
local function onCooldown(stamps, player)
	local now = os.clock()
	local last = stamps[player.UserId]
	if last and now - last < Config.MYSTERY_TALK_COOLDOWN then
		return true
	end
	stamps[player.UserId] = now
	return false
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
	fireClient("MysteryUpdate", player, {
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

local function sleepsLeft()
	return MysteryRules.sleepsUntil(os.time(), Config.MYSTERY_FINALE_AT, Config.MYSTERY_UTC_OFFSET_HOURS)
end

-- Where to go next: the next missing clue's pointer, or (every clue found)
-- the way to the Christmas Eve finale.
local function reminder(found, index)
	local nextClue = MysteryRules.nextMissing(MYSTERY.clues, found, index)
	if nextClue then
		return nextClue.pointer
	end
	if os.time() < Config.MYSTERY_FINALE_AT then
		return string.format(MYSTERY.allFoundEarly, MysteryRules.sleepsText(sleepsLeft()))
	end
	return MYSTERY.allFoundOpen
end

-- The Castle Keeper's tip for the player's current quest step, if any
local function keeperTip(player)
	local step = QuestSystem and QuestSystem.currentStep and QuestSystem.currentStep(player)
	if step and type(step.tip) == "string" and step.tip ~= "" then
		return MYSTERY.tipLead .. step.tip
	end
	return nil
end

function ChristmasMystery.talk(player, clueId)
	local index = clueIndex[clueId]
	if not index then
		return
	end
	local clue = MYSTERY.clues[index]
	if not GameSystems.isDataReady(player) then
		notify(player, MYSTERY.loading)
		return
	end
	if onCooldown(lastTalk, player) then
		return
	end

	local kind = ChristmasMystery.playerKind(player)
	local found = foundSet(player)
	local tip = keeperTip(player)
	local lines = {}

	if GameSystems.hasStoryFlag(player, MysteryRules.FINALE_FLAG) then
		append(lines, MYSTERY.afterFinale)
		if tip then
			table.insert(lines, tip)
		end
	elseif found[clueId] then
		table.insert(lines, kind == "child" and MYSTERY.greetings.againChild or MYSTERY.greetings.again)
		table.insert(lines, reminder(found, index))
		if tip then
			table.insert(lines, tip)
		end
	else
		append(lines, MYSTERY.greetings[kind])
		if kind == "child" then
			table.insert(lines, clue.childLine)
		end
		append(lines, clue.lines)
		-- The flag goes in before the reward, so a clue never pays twice
		if GameSystems.addStoryFlag(player, MysteryRules.clueFlag(clueId)) then
			payReward(player, Config.MYSTERY_CLUE_REWARD)
		end
		found[clueId] = true
		table.insert(lines, reminder(found, index))
		if MysteryRules.foundCount(MYSTERY.clues, found) == 1 then
			notify(player, MYSTERY.firstClueToast)
		end
		ChristmasMystery.sendUpdate(player)
	end

	fireClient("ShowDialogue", player, { speaker = clue.messenger, icon = clue.icon, lines = lines })
end

-- -------------------------------------------------------------------------
-- Lifecycle
-- -------------------------------------------------------------------------

local function hasMysteryProgress(player)
	return GameSystems.hasStoryFlag(player, MysteryRules.FINALE_FLAG) or next(foundSet(player)) ~= nil
end

local function onDataReady(player)
	if themeOn() or hasMysteryProgress(player) then
		ChristmasMystery.sendUpdate(player)
	end
end

function ChristmasMystery.init(config, gameSystems, remoteEvents, storyContent, questSystem)
	Config = config
	GameSystems = gameSystems
	RemoteEvents = remoteEvents
	StoryContent = storyContent
	QuestSystem = questSystem
	MYSTERY = StoryContent.MYSTERY
	lastTalk = {}
	friendCache = {}
	refs = nil

	clueIndex = {}
	for index, clue in ipairs(MYSTERY.clues) do
		clueIndex[clue.id] = index
	end

	GameSystems.onDataReady(onDataReady)
	-- Players whose load finished before this module started
	for _, player in ipairs(Players:GetPlayers()) do
		if GameSystems.isDataReady(player) then
			onDataReady(player)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		lastTalk[player.UserId] = nil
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

	local presentPart, presentPrompt = MysteryModels.buildPresent(model, Config.MYSTERY_SPOTS.present, MYSTERY)
	local _, signLabel = MysteryModels.buildSign(model, Config.MYSTERY_SPOTS.sign)

	refs = {
		model = model,
		prompts = prompts,
		presentPart = presentPart,
		presentPrompt = presentPrompt,
		signLabel = signLabel,
	}
	return refs
end

return ChristmasMystery
