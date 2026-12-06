-- Main.server.lua
-- Entry point for all server-side game logic.
-- Requires and wires up all modules in the correct order.

local modules = script.Parent.modules

local function safeRequire(mod, name)
	local ok, result = pcall(require, mod)
	if not ok then
		error("[Main] Failed to require " .. name .. ": " .. tostring(result), 2)
	end
	return result
end

local Shared = game:GetService("ReplicatedStorage").Shared

local Config = safeRequire(modules.Config, "Config")
local GameSystems = safeRequire(modules.GameSystems, "GameSystems")
local RemoteEvents = safeRequire(Shared.RemoteEvents, "RemoteEvents")
local StoryContent = safeRequire(Shared.StoryContent, "StoryContent")
local RestaurantBuilder = safeRequire(modules.RestaurantBuilder, "RestaurantBuilder")
local FoodSystem = safeRequire(modules.FoodSystem, "FoodSystem")
local EnemyAI = safeRequire(modules.EnemyAI, "EnemyAI")
local BaseBuilder = safeRequire(modules.BaseBuilder, "BaseBuilder")
local DayNight = safeRequire(modules.DayNight, "DayNight")
-- New modules
local BatCombat = safeRequire(modules.BatCombat, "BatCombat")
local FoodInventory = safeRequire(modules.FoodInventory, "FoodInventory")
local RefrigeratorSystem = safeRequire(modules.RefrigeratorSystem, "RefrigeratorSystem")
local FlyingCarpet = safeRequire(modules.FlyingCarpet, "FlyingCarpet")
local AirplaneSystem = safeRequire(modules.AirplaneSystem, "AirplaneSystem")
local HunterAI = safeRequire(modules.HunterAI, "HunterAI")
local SkyCastle = safeRequire(modules.SkyCastle, "SkyCastle")
local AmbientCreatures = safeRequire(modules.AmbientCreatures, "AmbientCreatures")
local ChestSystem = safeRequire(modules.ChestSystem, "ChestSystem")
local WorldPopulation = safeRequire(modules.WorldPopulation, "WorldPopulation")
local ChristmasDecor = safeRequire(modules.ChristmasDecor, "ChristmasDecor")
local QuestSystem = safeRequire(modules.QuestSystem, "QuestSystem")
local ChristmasMystery = safeRequire(modules.ChristmasMystery, "ChristmasMystery")
local LanguageSystem = safeRequire(modules.LanguageSystem, "LanguageSystem")

-- 1. Init scoring and DataStore first (players may have already joined)
GameSystems.init(Config)

-- 2. Wire RemoteEvents and dependencies into subsystems
-- The Settings language buttons; GameSystems applies and saves the choice
LanguageSystem.init(RemoteEvents, GameSystems)
FoodSystem.init(RemoteEvents, GameSystems, Config)
EnemyAI.init(RemoteEvents, GameSystems)
BaseBuilder.init(GameSystems, Config, RemoteEvents)
BatCombat.init(RemoteEvents, Config)
FoodInventory.init(RemoteEvents, Config)
RefrigeratorSystem.init(RemoteEvents, Config, GameSystems)
FlyingCarpet.init(RemoteEvents, Config)
AirplaneSystem.init(Config, RemoteEvents)
HunterAI.init(RemoteEvents, Config, GameSystems)
-- FlyingCarpet is the only module that creates carpet tools
SkyCastle.init(Config, GameSystems, FlyingCarpet, RemoteEvents, StoryContent)
AmbientCreatures.init()
ChestSystem.init(RemoteEvents, Config, FlyingCarpet)
WorldPopulation.init(Config, EnemyAI)
ChristmasDecor.init(Config, GameSystems, RemoteEvents, StoryContent)
-- After GameSystems: hooks the "data ready" callback and the quest event bus
QuestSystem.init(RemoteEvents, Config, GameSystems, StoryContent)
-- After QuestSystem: the mystery's animals pass on the Keeper's tip for each player's quest step
ChristmasMystery.init(Config, GameSystems, RemoteEvents, StoryContent, QuestSystem)

-- 3. Build the world
print("[Main] Building Grand Hotel...")
local _, floorFoodPositions, hotelLetterAnchors = RestaurantBuilder.build(Config)

print("[Main] Building player safe base...")
BaseBuilder.build()
-- Fridges exist now; attach prompts + billboards (explicit, not timing-based)
RefrigeratorSystem.registerFridges()

print("[Main] Building Sky Castle...")
local castle = SkyCastle.build()

-- Seasonal decorations go last: they dress up the ground, hotel and castle
-- built above (does nothing when Config.SEASONAL_THEME is nil)
local christmasModel = ChristmasDecor.build()
-- The Christmas Mystery's animals, present and sign (around the tree and the map; nothing off-season)
ChristmasMystery.build()

-- Pip's letters: attach each one to the spot built for it above.
-- Letter 1 is the Christmas card, or a scroll at the base out of season.
local christmasCard = christmasModel and christmasModel:FindFirstChild("ChristmasCard")
local letterAnchors = { xmas_card = christmasCard or Config.LETTER_1_FALLBACK_POS }
for _, anchors in ipairs({ hotelLetterAnchors or {}, castle.letterAnchors }) do
	for anchor, spot in pairs(anchors) do
		letterAnchors[anchor] = spot
	end
end
QuestSystem.registerLetters(letterAnchors)
QuestSystem.registerKeeper(castle.keeperPrompt)

print("[Main] Spawning food on tables...")
task.wait(0.5)
FoodSystem.spawnAll(floorFoodPositions)

print("[Main] Spawning guards...")
HunterAI.spawnAll()

-- 4. Spawn per-floor creature types
print("[Main] Spawning creatures...")
task.wait(1)
local namePools = {
	Config.CREATURE_NAMES_WOLF,
	Config.CREATURE_NAMES_BEAR,
	Config.CREATURE_NAMES_OCCULTIST,
}
for level = 1, Config.FLOOR_COUNT do
	local floorY = Config.HOTEL_CENTER.Y + (level - 1) * Config.FLOOR_HEIGHT + 2
	local pool = namePools[level]
	for i = 1, Config.CREATURES_PER_LEVEL do
		local name = pool[((i - 1) % #pool) + 1]
		local angle = (math.pi * 2 / Config.CREATURES_PER_LEVEL) * i
		local spawnPos = Vector3.new(
			Config.HOTEL_CENTER.X + math.cos(angle) * 60,
			floorY,
			Config.HOTEL_CENTER.Z + math.sin(angle) * 60
		)
		EnemyAI.spawn(name, spawnPos, Config, level)
	end
end

-- Sky Castle creatures: knights, library ghosts and tower bats, each kept to
-- its own castle area; their defeats count for the Clear the Castle step
print("[Main] Spawning castle creatures...")
for _, spot in ipairs(castle.creatureSpots) do
	EnemyAI.spawn(spot.name, spot.position, Config, spot.kind, {
		mode = "castle",
		bounds = spot.bounds,
		avoid = spot.avoid,
		questId = spot.questId,
	})
end

print("[Main] Spawning ambient creatures...")
AmbientCreatures.spawnAll()

print("[Main] Spawning loot chests...")
ChestSystem.spawnAll()

print("[Main] Populating world buildings and open map...")
task.spawn(WorldPopulation.populate)

print("[Main] Game ready!")

-- 5. Start day/night cycle
print("[Main] Starting day/night cycle...")
DayNight.start(Config.DAY_LENGTH)

-- 6. Start event-driven systems
AirplaneSystem.start()
FlyingCarpet.start()
