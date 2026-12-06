-- GameSystems.lua
-- Manages per-player leaderboard stats and DataStore persistence.
-- Saves: Score, Food Stolen, Money, food inventory (with price metadata),
--        WalkSpeed, JumpPower, fridge level, the persistent collectedFood set,
--        story progress (quest step flags, letters found, pets unlocked and
--        the active pet), the language the player chose, and running
--        cooldowns (wall-clock end times, so a rejoin can't skip one).
--
-- Data-safety rules:
--   • Every DataStore call is wrapped in pcall (with retries for load/save).
--   • A player's data is only saved after it was loaded successfully.
--     If every load attempt fails, the session runs unsaved so the real
--     record is never overwritten with defaults.
--   • Saved food that has not been handed back yet (the restore waits for the
--     character) is saved as-is, so leaving early never drops it.
--   • A save requested while another save for the same player is writing is
--     queued, and its newer snapshot is written as soon as that one finishes.
--   • Movement settings are saved from the cached settings, never from the
--     live Humanoid (which may be temporarily changed, e.g. by a guard stun).
--   • Story sets (story flags, letters, pets) are merged on load: anything
--     earned during the load window is kept, and saves without these fields
--     (older data) simply start empty. Only string ids are accepted.
--   • Cooldowns are os.time() end times (comparable across servers). Loading
--     keeps the later of a saved and an in-session end time, ignores malformed
--     entries and caps any end time at MAX_COOLDOWN from now.
--   • The language is saved only once the player picked one in Settings;
--     until then it follows their Roblox locale. A pick made during the load
--     window wins over the saved one.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local ToolUtil = require(script.Parent.ToolUtil)
local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))

local GameSystems = {}

-- Config injected via init() — score values, movement caps, FOOD_TYPES
local Config = nil

-- DataStore versioned key. v3 shape is backward compatible: inventory entries
-- may be plain food names (old saves) or tables { id, price, stored, multiplied }.
local DATA_STORE_KEY = "PlayerData_v3"
local playerStore = nil -- opened in init(); nil = session runs unsaved

-- Per-player runtime settings keyed by UserId:
-- { walkSpeed, jumpPower, fridgeLevel, collectedFood = {}, loaded = bool,
--   story = {}, letters = {}, pets = {}, activePet = string|nil,
--   language = "en"|"ru"|nil (nil until the player picks one),
--   ready = bool (load finished: loaded, failed or unsaved),
--   pendingInventory = saved entries not handed back yet (or nil),
--   cooldowns = { [key] = os.time() when it ends } }
local playerSettings = {}

-- Callbacks run once per player when their load finishes (see onDataReady)
local readyCallbacks = {}

-- Longest id accepted from saved story sets (guards against corrupt data)
local MAX_ID_LENGTH = 64

-- Saves currently in flight (UserId → true); BindToClose waits for these.
local savesInFlight = {}
-- Newest snapshot requested while a save was in flight (UserId → data)
local queuedSaves = {}

local HUMANOID_INIT_DELAY = 0.2
local AUTO_SAVE_INTERVAL = 300
local LOAD_ATTEMPTS = 3
local SAVE_ATTEMPTS = 3
local MAX_COOLDOWN = 86400 -- seconds: no saved cooldown runs longer than a day
local MAX_COOLDOWN_KEY = 64 -- characters
local LANGUAGE_COOLDOWN = 1 -- seconds between language changes (SetLanguage remote)

-- SetLanguage debounce stamps (UserId → os.clock)
local languageStamps = {}

-- -------------------------------------------------------------------------
-- Internal helpers
-- -------------------------------------------------------------------------

local function getStat(player, statName)
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild(statName)
end

local function addToStat(player, statName, amount)
	local stat = getStat(player, statName)
	if stat then
		stat.Value = stat.Value + amount
	end
end

local function clamp(value, minValue, maxValue)
	return math.max(minValue, math.min(value, maxValue))
end

-- Runs fn with retries and exponential backoff. Returns ok, result.
local function withRetries(attempts, fn)
	local lastErr
	for attempt = 1, attempts do
		local success, result = pcall(fn)
		if success then
			return true, result
		end
		lastErr = result
		if attempt < attempts then
			task.wait(2 ^ attempt)
		end
	end
	return false, lastErr
end

local function publishFridgeAttributes(player, level)
	player:SetAttribute("FridgeLevel", level)
end

-- Sorted list of a set's keys (stable save data)
local function setToList(set)
	local list = {}
	for key in pairs(set) do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

-- Adds every valid string id of a saved list to a set
local function mergeIdList(set, list)
	if type(list) ~= "table" then
		return
	end
	for _, id in ipairs(list) do
		if type(id) == "string" and #id > 0 and #id <= MAX_ID_LENGTH then
			set[id] = true
		end
	end
end

local function publishPet(player, petId)
	if player.SetAttribute then
		player:SetAttribute("Pet", petId)
	end
end

-- The "Language" Player attribute every client and server module reads
-- through Locale.of
local function publishLanguage(player, lang)
	if player.SetAttribute then
		player:SetAttribute(Locale.ATTRIBUTE, lang)
	end
end

-- Marks the load as finished (success, failure or unsaved session): clients
-- see the "DataLoaded" attribute and server modules get their callbacks.
-- An unsaved session also sets "SessionUnsaved", so the Hud warns the player.
local function markReady(player, settings)
	settings.ready = true
	player:SetAttribute("DataLoaded", true)
	for _, callback in ipairs(readyCallbacks) do
		local ok, err = pcall(callback, player)
		if not ok then
			warn("[GameSystems] onDataReady callback failed: " .. tostring(err))
		end
	end
end

local function buildSaveData(player)
	local ls = player:FindFirstChild("leaderstats")
	local settings = playerSettings[player.UserId]
	if not ls or not settings then
		return nil
	end

	local inventory = {}
	-- Saved food not handed back yet is still the player's
	for _, entry in ipairs(settings.pendingInventory or {}) do
		table.insert(inventory, entry)
	end
	for _, tool in ipairs(ToolUtil.getFoodTools(player)) do
		local data = ToolUtil.readFoodData(tool)
		if data then
			table.insert(inventory, data)
		end
	end

	local collectedList = {}
	for foodName in pairs(settings.collectedFood) do
		table.insert(collectedList, foodName)
	end

	-- Only cooldowns still running are worth keeping
	local cooldowns = {}
	local now = os.time()
	for key, endsAt in pairs(settings.cooldowns) do
		if endsAt > now then
			cooldowns[key] = endsAt
		end
	end

	return {
		foodStolen = (ls:FindFirstChild("Food Stolen") or {}).Value or 0,
		score = (ls:FindFirstChild("Score") or {}).Value or 0,
		money = (ls:FindFirstChild("Money") or {}).Value or 0,
		inventory = inventory,
		walkSpeed = settings.walkSpeed,
		jumpPower = settings.jumpPower,
		fridgeLevel = settings.fridgeLevel,
		collectedFood = collectedList,
		story = setToList(settings.story),
		letters = setToList(settings.letters),
		pets = setToList(settings.pets),
		activePet = settings.activePet,
		language = settings.language,
		cooldowns = cooldowns,
	}
end

local function savePlayer(player)
	if not playerStore then
		return
	end
	local settings = playerSettings[player.UserId]
	-- Never save a player whose data did not load — that would wipe their record.
	if not settings or not settings.loaded then
		return
	end

	-- Snapshot now: the player may be gone by the time a queued save is written
	local data = buildSaveData(player)
	if not data then
		return
	end

	local userId = player.UserId
	if savesInFlight[userId] then
		-- Written right after the save in flight; a newer request replaces it
		queuedSaves[userId] = data
		return
	end

	savesInFlight[userId] = true
	while data do
		local snapshot = data
		local success, err = withRetries(SAVE_ATTEMPTS, function()
			playerStore:UpdateAsync(tostring(userId), function()
				return snapshot
			end)
		end)
		if not success then
			warn("[GameSystems] Failed to save data for " .. player.Name .. ": " .. tostring(err))
		end
		data = queuedSaves[userId]
		queuedSaves[userId] = nil
	end
	savesInFlight[userId] = nil
end

-- Apply the cached WalkSpeed / JumpPower to a player's humanoid.
local function applySettings(player)
	local settings = playerSettings[player.UserId]
	if not settings then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.WalkSpeed = settings.walkSpeed
	-- JumpPower only counts in JumpPower mode; a place whose StarterPlayer uses
	-- JumpHeight would ignore the upgrades (and a stun's JumpPower = 0)
	humanoid.UseJumpPower = true
	humanoid.JumpPower = settings.jumpPower
end

-- Saved WalkSpeed / JumpPower. Values above the shop cap were bought under
-- an older, higher cap (500 until December 2026), so they clamp to the
-- current cap: those players keep the best upgrade there is. Anything that
-- isn't a number (or is NaN) loads as the default.
local function loadMovementValue(saved, default, max)
	if type(saved) ~= "number" or saved ~= saved then
		return default
	end
	return clamp(saved, default, max)
end

-- Hands saved food back once the character exists. Until then the entries
-- stay in settings.pendingInventory so a save in the meantime keeps them.
-- Entries that don't fit under the carry limit stay pending and are saved
-- again, so they come back next session.
local function restoreInventory(player, settings, inventory)
	if type(inventory) ~= "table" or #inventory == 0 then
		return
	end
	settings.pendingInventory = inventory
	task.spawn(function()
		if not player.Character then
			player.CharacterAdded:Wait()
		end
		task.wait(1) -- let character fully initialise
		if not player.Parent then
			return
		end
		local room = ToolUtil.freeFoodSlots(player, Config.MAX_FOOD_CARRIED)
		local leftover = {}
		for _, entry in ipairs(inventory) do
			-- Old saves stored plain names; new saves store metadata tables
			local id = type(entry) == "table" and entry.id or entry
			local ft = ToolUtil.findFoodType(Config.FOOD_TYPES, id)
			if ft and room <= 0 then
				table.insert(leftover, entry)
			elseif ft then
				local opts = {}
				if type(entry) == "table" then
					local maxPrice =
						ToolUtil.fridgePrice(ft.sellPrice, Config.FRIDGE_MAX_LEVEL, Config.FRIDGE_BONUS_PER_LEVEL)
					opts.currentPrice = type(entry.price) == "number" and clamp(entry.price, 0, maxPrice) or nil
					opts.storedAtLevel = type(entry.stored) == "number" and entry.stored or 0
					opts.multiplied = entry.multiplied == true
				end
				ToolUtil.makeFoodTool(ft, opts).Parent = player.Backpack
				room = room - 1
			end
		end
		settings.pendingInventory = #leftover > 0 and leftover or nil
	end)
end

local function loadPlayer(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local foodStolen = Instance.new("IntValue")
	foodStolen.Name = "Food Stolen"
	foodStolen.Parent = ls

	local score = Instance.new("IntValue")
	score.Name = "Score"
	score.Parent = ls

	local money = Instance.new("IntValue")
	money.Name = "Money"
	money.Parent = ls

	local settings = {
		walkSpeed = Config.DEFAULT_WALK_SPEED,
		jumpPower = Config.DEFAULT_JUMP_POWER,
		fridgeLevel = 1,
		collectedFood = {},
		story = {},
		letters = {},
		pets = {},
		activePet = nil,
		activePetChosen = false, -- setActivePet ran this session (even to hide the pet)
		language = nil, -- the player's pick; nil follows their Roblox locale
		languageChosen = false, -- setLanguage ran this session
		cooldowns = {},
		loaded = false,
		ready = false,
	}
	playerSettings[player.UserId] = settings
	publishFridgeAttributes(player, settings.fridgeLevel)
	-- Right away, so the first messages already come in the right language
	publishLanguage(player, Locale.guess(player.LocaleId))

	-- Re-apply WalkSpeed / JumpPower whenever this player's character (re)spawns
	player.CharacterAdded:Connect(function()
		task.wait(HUMANOID_INIT_DELAY)
		applySettings(player)
	end)

	if not playerStore then
		-- Studio without API access: run the session unsaved
		player:SetAttribute("SessionUnsaved", true)
		markReady(player, settings)
		return
	end

	local success, data = withRetries(LOAD_ATTEMPTS, function()
		return playerStore:GetAsync(tostring(player.UserId))
	end)

	-- Player may have left while we were loading
	if not player.Parent or playerSettings[player.UserId] ~= settings then
		return
	end

	if not success then
		warn(
			"[GameSystems] Could not load data for "
				.. player.Name
				.. " — session will NOT be saved to protect existing data: "
				.. tostring(data)
		)
		player:SetAttribute("SessionUnsaved", true)
		markReady(player, settings)
		return
	end

	if type(data) == "table" then
		-- Additive: anything earned during the load window is kept
		foodStolen.Value = foodStolen.Value + (data.foodStolen or 0)
		score.Value = score.Value + (data.score or 0)
		money.Value = money.Value + (data.money or 0)

		settings.walkSpeed = loadMovementValue(data.walkSpeed, Config.DEFAULT_WALK_SPEED, Config.MAX_WALK_SPEED)
		settings.jumpPower = loadMovementValue(data.jumpPower, Config.DEFAULT_JUMP_POWER, Config.MAX_JUMP_POWER)
		settings.fridgeLevel = clamp(math.floor(tonumber(data.fridgeLevel) or 1), 1, Config.FRIDGE_MAX_LEVEL)
		publishFridgeAttributes(player, settings.fridgeLevel)

		if type(data.collectedFood) == "table" then
			for _, foodName in ipairs(data.collectedFood) do
				settings.collectedFood[foodName] = true
			end
		end

		mergeIdList(settings.story, data.story)
		mergeIdList(settings.letters, data.letters)
		mergeIdList(settings.pets, data.pets)
		-- A choice made during the load window wins, hiding the pet included;
		-- otherwise restore the saved one
		if not settings.activePetChosen and type(data.activePet) == "string" and settings.pets[data.activePet] then
			settings.activePet = data.activePet
			publishPet(player, settings.activePet)
		end
		-- Same for the language: a pick made while loading wins
		if not settings.languageChosen and Locale.isSupported(data.language) then
			settings.language = data.language
			publishLanguage(player, settings.language)
		end

		if type(data.cooldowns) == "table" then
			local cap = os.time() + MAX_COOLDOWN
			for key, endsAt in pairs(data.cooldowns) do
				if type(key) == "string" and #key <= MAX_COOLDOWN_KEY and type(endsAt) == "number" then
					-- A cooldown started during the load window may end later
					settings.cooldowns[key] = math.max(settings.cooldowns[key] or 0, math.min(endsAt, cap))
				end
			end
		end

		restoreInventory(player, settings, data.inventory)
	end

	settings.loaded = true
	applySettings(player)
	markReady(player, settings)
end

-- -------------------------------------------------------------------------
-- Public API — stats
-- -------------------------------------------------------------------------

function GameSystems.onFoodStolen(player)
	addToStat(player, "Food Stolen", 1)
	addToStat(player, "Score", Config.SCORE_STEAL)
end

function GameSystems.onFoodStored(player)
	addToStat(player, "Score", Config.SCORE_STORE)
end

function GameSystems.onFoodCollected(player, count)
	addToStat(player, "Score", count * Config.SCORE_COLLECT)
end

function GameSystems.addMoney(player, amount)
	addToStat(player, "Money", amount)
end

-- Quest and creature rewards (Score only)
function GameSystems.addScore(player, amount)
	addToStat(player, "Score", amount)
end

-- How many foods the player has ever stolen (their "Food Stolen" stat; 0 when unknown)
function GameSystems.getFoodStolen(player)
	local stat = getStat(player, "Food Stolen")
	return stat and stat.Value or 0
end

-- Pays a { money?, score? } reward (quests, letters, mystery). nil is a no-op.
function GameSystems.payReward(player, reward)
	if not reward then
		return
	end
	if reward.money and reward.money > 0 then
		GameSystems.addMoney(player, reward.money)
	end
	if reward.score and reward.score > 0 then
		GameSystems.addScore(player, reward.score)
	end
end

-- Atomically checks and deducts Money. Returns true when the purchase succeeded.
function GameSystems.trySpend(player, amount)
	local m = getStat(player, "Money")
	if not m or m.Value < amount then
		return false
	end
	m.Value = m.Value - amount
	return true
end

-- -------------------------------------------------------------------------
-- Public API — cooldowns
-- -------------------------------------------------------------------------

-- Starts the player's `key` cooldown for `seconds` and returns true, unless it
-- is still running: then returns false and the whole seconds left. Saved with
-- the player, so leaving and rejoining (on any server) doesn't reset it.
function GameSystems.tryStartCooldown(player, key, seconds)
	local settings = playerSettings[player.UserId]
	if not settings then
		return false, seconds -- not (or no longer) a tracked player
	end
	local now = os.time()
	local endsAt = settings.cooldowns[key]
	if endsAt and now < endsAt then
		return false, math.ceil(endsAt - now)
	end
	settings.cooldowns[key] = now + seconds
	return true
end

-- -------------------------------------------------------------------------
-- Public API — collected food
-- -------------------------------------------------------------------------

-- Returns true the first time a food name is recorded for this player.
function GameSystems.recordFoodCollected(player, foodName)
	local settings = playerSettings[player.UserId]
	if not settings or settings.collectedFood[foodName] then
		return false
	end
	settings.collectedFood[foodName] = true
	return true
end

function GameSystems.getCollectedFood(player)
	local settings = playerSettings[player.UserId]
	if not settings then
		return {}
	end
	return table.clone(settings.collectedFood)
end

-- -------------------------------------------------------------------------
-- Public API — story progress (quest flags, letters, pets)
-- -------------------------------------------------------------------------

-- Adds id to one of the player's story sets. True the first time.
local function addToSet(player, setName, id)
	local settings = playerSettings[player.UserId]
	if not settings or type(id) ~= "string" or settings[setName][id] then
		return false
	end
	settings[setName][id] = true
	return true
end

local function hasInSet(player, setName, id)
	local settings = playerSettings[player.UserId]
	return settings ~= nil and settings[setName][id] == true
end

local function cloneSet(player, setName)
	local settings = playerSettings[player.UserId]
	return settings and table.clone(settings[setName]) or {}
end

-- Quest step flags (StoryContent step ids)
function GameSystems.hasStoryFlag(player, id)
	return hasInSet(player, "story", id)
end
function GameSystems.addStoryFlag(player, id)
	return addToSet(player, "story", id)
end
function GameSystems.getStoryFlags(player)
	return cloneSet(player, "story")
end

-- Pip's letters the player has read (StoryContent letter ids)
function GameSystems.recordLetterFound(player, id)
	return addToSet(player, "letters", id)
end
function GameSystems.hasLetter(player, id)
	return hasInSet(player, "letters", id)
end
function GameSystems.getLetters(player)
	return cloneSet(player, "letters")
end

-- Pets the player has unlocked, and the one following them (Player attribute "Pet")
function GameSystems.unlockPet(player, petId)
	return addToSet(player, "pets", petId)
end
function GameSystems.getPets(player)
	return cloneSet(player, "pets")
end
function GameSystems.getActivePet(player)
	local settings = playerSettings[player.UserId]
	return settings and settings.activePet
end
-- petId must be unlocked; nil hides the pet. Returns true when applied.
function GameSystems.setActivePet(player, petId)
	local settings = playerSettings[player.UserId]
	if not settings or (petId ~= nil and not settings.pets[petId]) then
		return false
	end
	settings.activePet = petId
	settings.activePetChosen = true
	publishPet(player, petId)
	return true
end

-- -------------------------------------------------------------------------
-- Public API — language
-- -------------------------------------------------------------------------

-- The language the player picked in Settings, or nil while they follow their
-- Roblox locale (read the language to use with Locale.of(player))
function GameSystems.getLanguage(player)
	local settings = playerSettings[player.UserId]
	return settings and settings.language
end

-- Applies and saves a language pick ("en" / "ru"). Returns true when applied.
function GameSystems.setLanguage(player, lang)
	local settings = playerSettings[player.UserId]
	if not settings or not Locale.isSupported(lang) then
		return false
	end
	settings.language = lang
	settings.languageChosen = true
	publishLanguage(player, lang)
	return true
end

-- -------------------------------------------------------------------------
-- Public API — load lifecycle
-- -------------------------------------------------------------------------

-- Registers fn(player), run once for every player whose load finishes after
-- this call (players already ready: use isDataReady). The load may have failed
-- (session unsaved); the story sets are usable either way.
function GameSystems.onDataReady(fn)
	table.insert(readyCallbacks, fn)
end

function GameSystems.isDataReady(player)
	local settings = playerSettings[player.UserId]
	return settings ~= nil and settings.ready == true
end

-- -------------------------------------------------------------------------
-- Public API — movement settings
-- -------------------------------------------------------------------------

-- Returns walkSpeed, jumpPower from the cache (nil when the player is unknown).
function GameSystems.getSettings(player)
	local settings = playerSettings[player.UserId]
	if not settings then
		return nil, nil
	end
	return settings.walkSpeed, settings.jumpPower
end

-- Updates cached WalkSpeed / JumpPower (clamped to Config limits) so they are
-- saved and re-applied on respawn.
function GameSystems.updateSettings(player, walkSpeed, jumpPower)
	local settings = playerSettings[player.UserId]
	if not settings then
		return
	end
	if walkSpeed then
		settings.walkSpeed = clamp(walkSpeed, Config.DEFAULT_WALK_SPEED, Config.MAX_WALK_SPEED)
	end
	if jumpPower then
		settings.jumpPower = clamp(jumpPower, Config.DEFAULT_JUMP_POWER, Config.MAX_JUMP_POWER)
	end
end

-- Re-applies cached movement settings to the live Humanoid (e.g. after a stun).
GameSystems.applySettings = applySettings

-- -------------------------------------------------------------------------
-- Public API — fridge level (per player, persisted)
-- -------------------------------------------------------------------------

function GameSystems.getFridgeLevel(player)
	local settings = playerSettings[player.UserId]
	return settings and settings.fridgeLevel or 1
end

function GameSystems.setFridgeLevel(player, level)
	local settings = playerSettings[player.UserId]
	if not settings then
		return
	end
	settings.fridgeLevel = level
	publishFridgeAttributes(player, level)
end

-- -------------------------------------------------------------------------
-- Lifecycle
-- -------------------------------------------------------------------------

-- remoteEvents is optional (specs that only test stats leave it out)
function GameSystems.init(config, remoteEvents)
	Config = config

	-- Settings → language buttons. Only a supported language string counts.
	local setLanguage = remoteEvents and remoteEvents.SetLanguage
	if setLanguage then
		setLanguage.OnServerEvent:Connect(function(player, lang)
			if type(lang) ~= "string" or not Locale.isSupported(lang) then
				return
			end
			if ToolUtil.onCooldown(languageStamps, player.UserId, LANGUAGE_COOLDOWN) then
				return
			end
			GameSystems.setLanguage(player, lang)
		end)
	end

	local opened, store = pcall(function()
		return DataStoreService:GetDataStore(DATA_STORE_KEY)
	end)
	if opened then
		playerStore = store
	else
		playerStore = nil
		warn("[GameSystems] DataStore unavailable — progress will not persist: " .. tostring(store))
	end

	Players.PlayerAdded:Connect(loadPlayer)

	Players.PlayerRemoving:Connect(function(player)
		savePlayer(player)
		playerSettings[player.UserId] = nil
		languageStamps[player.UserId] = nil
	end)

	game:BindToClose(function()
		-- Save everyone in parallel, then wait (bounded) for all writes to finish
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(savePlayer, player)
		end
		local deadline = os.clock() + 25
		while next(savesInFlight) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	-- Handle players already in the server before this module loaded
	for _, player in ipairs(Players:GetPlayers()) do
		if not player:FindFirstChild("leaderstats") then
			task.spawn(loadPlayer, player)
		end
	end

	-- Periodic auto-save to reduce data loss on crash
	task.spawn(function()
		while true do
			task.wait(AUTO_SAVE_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(savePlayer, player)
			end
		end
	end)
end

return GameSystems
