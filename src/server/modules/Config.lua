-- Config.lua
-- Single source of truth for all game constants and data.
-- To add a food type: add an entry to FOOD_TYPES (include sellPrice).
-- To update textures: replace the rbxassetid:// values.
-- To switch the Christmas decorations off: set SEASONAL_THEME = nil.

local Config = {}

-- -------------------------------------------------------------------------
-- World layout
-- -------------------------------------------------------------------------
Config.HOTEL_CENTER = Vector3.new(0, 0.5, 0)
Config.FLOOR_HEIGHT = 25 -- must be declared before HOTEL_SIZE
Config.FLOOR_COUNT = 3
Config.HOTEL_SIZE = Vector3.new(350, Config.FLOOR_HEIGHT * Config.FLOOR_COUNT, 350)
Config.BASE_POSITION = Vector3.new(500, 1, 0)
Config.GROUND_SIZE = Vector3.new(1000, 2, 1000)

-- -------------------------------------------------------------------------
-- Hotel structure
-- -------------------------------------------------------------------------
Config.WALL_THICKNESS = 5

-- Number of food-bearing tables per floor
Config.TABLES_PER_FLOOR = { 8, 6, 4 }

-- -------------------------------------------------------------------------
-- Surfaces: the look of the big world, hotel and castle surfaces, applied by
-- BuildUtil.applySurface. Each slot has a built-in material and colour, and
-- the name of a texture slot (a MaterialVariant). To give a surface a custom
-- texture, add a MaterialVariant with that Name and the same BaseMaterial to
-- src/materials (MaterialService); until then the built-in material shows.
-- -------------------------------------------------------------------------
Config.SURFACES = {
	-- World (RestaurantBuilder; ChristmasDecor swaps ground and hills to snow)
	ground = { material = Enum.Material.LeafyGrass, color = Color3.fromRGB(88, 140, 64), variant = "Ground" },
	path = { material = Enum.Material.Cobblestone, color = Color3.fromRGB(170, 165, 155), variant = "Path" },
	snow = { material = Enum.Material.Snow, color = Color3.fromRGB(240, 245, 252), variant = "Snow" },
	-- Grand Hotel: warm brick outside walls, a floor per level that suits its creatures
	hotelWall = { material = Enum.Material.Brick, color = Color3.fromRGB(196, 150, 112), variant = "HotelWall" },
	hotelFloor1 = { material = Enum.Material.Marble, color = Color3.fromRGB(225, 220, 205), variant = "HotelFloor1" }, -- lobby, wolves
	hotelFloor2 = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(150, 100, 60), variant = "HotelFloor2" }, -- bears
	hotelFloor3 = { material = Enum.Material.Slate, color = Color3.fromRGB(70, 60, 85), variant = "HotelFloor3" }, -- occultists
	hotelShaft = { material = Enum.Material.Concrete, color = Color3.fromRGB(99, 95, 98), variant = "HotelShaft" },
	-- Sky Castle (SkyCastle)
	castleWall = { material = Enum.Material.Cobblestone, color = Color3.fromRGB(180, 175, 190), variant = "CastleWall" },
	castleFloor2 = {
		material = Enum.Material.WoodPlanks,
		color = Color3.fromRGB(125, 85, 50),
		variant = "CastleFloor2",
	},
	castleFloor3 = { material = Enum.Material.Marble, color = Color3.fromRGB(110, 105, 120), variant = "CastleFloor3" },
	castlePlatform = {
		material = Enum.Material.Pebble,
		color = Color3.fromRGB(180, 175, 190),
		variant = "CastlePlatform",
	},
	castleRoof = { material = Enum.Material.Slate, color = Color3.fromRGB(110, 105, 120), variant = "CastleRoof" },
}

-- -------------------------------------------------------------------------
-- Enemy behaviour — per level [1]=wolves [2]=bears [3]=occultists
-- -------------------------------------------------------------------------
Config.LEVEL_SPEEDS = {
	{ chase = 16, wander = 9 }, -- Floor 1: Wolves
	{ chase = 24, wander = 15 }, -- Floor 2: Bears
	{ chase = 36, wander = 22 }, -- Floor 3: Occultists
}
Config.CREATURES_PER_LEVEL = 3
Config.DETECTION_RANGE = 80 -- studs; food-carrier detection radius
Config.HIT_DEBOUNCE = 0.5 -- seconds between damage ticks per player
Config.HIT_DAMAGE = 15 -- HP removed per hit

-- Per-floor creature name pools
Config.CREATURE_NAMES_WOLF = { "Growler", "Fang", "Shadow", "Hunter", "Snarl", "Howl" }
Config.CREATURE_NAMES_BEAR = { "Crusher", "Grizzly", "Mauler", "Titan", "Ruin", "Rend" }
Config.CREATURE_NAMES_OCCULTIST = { "Void", "Specter", "Wraith", "Cursed", "Dread", "Ritual" }

-- -------------------------------------------------------------------------
-- Food mechanics
-- -------------------------------------------------------------------------
Config.FOOD_RESPAWN_TIME = 5 -- seconds before a stolen food reappears
Config.MAX_FOOD_CARRIED = 25 -- food tools a player may hold (backpack + equipped)
Config.MULTIPLIER_TIME = 60 -- seconds to process food in the multiplier
Config.MULTIPLIER_FACTOR = 2 -- duplication factor

-- -------------------------------------------------------------------------
-- Door / lift interaction
-- -------------------------------------------------------------------------
Config.DOOR_DEBOUNCE = 0.5 -- seconds cooldown between door toggles
Config.LIFT_DEBOUNCE = 3.0 -- seconds cooldown between lift rides

-- -------------------------------------------------------------------------
-- Fridge storage (player base) — level-up system
-- -------------------------------------------------------------------------
Config.FRIDGE_COUNT = 2 -- fixed number of fridges at base
Config.FRIDGE_MAX_LEVEL = 10 -- maximum upgrade level
Config.FRIDGE_UPGRADE_BASE_COST = 100 -- money cost; formula: floor(base * level^1.5)
Config.FRIDGE_BONUS_PER_LEVEL = 0.3 -- finalPrice = floor(basePrice * (1 + bonus * fridgeLevel))
-- Fridge levels are per player and persisted by GameSystems.

-- -------------------------------------------------------------------------
-- Money & shop
-- -------------------------------------------------------------------------
Config.SHOP_SPEED_COST = 100 -- money to buy one speed boost
Config.SHOP_JUMP_COST = 150 -- money to buy one jump boost
Config.SPEED_BOOST = 2 -- WalkSpeed added per purchase (8 purchases to the cap)
Config.JUMP_BOOST = 5 -- JumpPower added per purchase (6 purchases to the cap)

-- Default starting movement values (applied on every spawn)
Config.DEFAULT_WALK_SPEED = 16
Config.DEFAULT_JUMP_POWER = 50
-- Upper limits reachable through shop purchases. Twice the default speed
-- outruns wolves (16) and bears (24) but not occultists (36). A jump at the
-- cap reaches about 16 studs (JumpPower^2 / 392.4), below FLOOR_HEIGHT, so
-- floors still need the stairs or lifts.
Config.MAX_WALK_SPEED = 32 -- hard cap on WalkSpeed
Config.MAX_JUMP_POWER = 80 -- hard cap on JumpPower

-- -------------------------------------------------------------------------
-- Prize box
-- -------------------------------------------------------------------------
Config.PRIZE_BOX_COOLDOWN = 30 -- seconds between opens per player
Config.PRIZE_BOX_MIN = 5 -- minimum money reward
Config.PRIZE_BOX_MAX = 50 -- maximum money reward

-- -------------------------------------------------------------------------
-- Day / Night cycle
-- -------------------------------------------------------------------------
Config.DAY_LENGTH = 240 -- seconds for a full day/night cycle

-- -------------------------------------------------------------------------
-- Food type definitions
-- texture    : the food's picture: its hotbar icon (Tool.TextureId) and the
--              decal on the Top face of food in the world. Must be a Roblox
--              Image asset id (a Decal's id shows nothing); each food needs
--              its own (ToolIcons_spec)
-- sideTexture: decal shown on Front and Back faces (optional): a picture of
--              its own, never the texture squashed onto a side face
-- sellPrice  : money awarded when player sells this food at the sell stand
-- giftOnly   : true = never spawns on tables or in air drops (Christmas
--              presents only). Gift foods stay listed after the season so
--              saved inventories still load.
-- -------------------------------------------------------------------------
Config.FOOD_TYPES = {
	{
		name = "Pizza",
		color = BrickColor.new("Bright yellow"),
		size = Vector3.new(3, 0.5, 3),
		texture = "rbxassetid://106703465051539",
		sellPrice = 20,
		rarity = "Common",
	},
	{
		name = "Burger",
		color = BrickColor.new("CGA brown"),
		size = Vector3.new(2, 1.5, 2),
		texture = "rbxassetid://17342021333",
		sellPrice = 15,
		rarity = "Common",
	},
	{
		name = "Cake",
		color = BrickColor.new("Pink"),
		size = Vector3.new(2.5, 2, 2.5),
		texture = "rbxassetid://76008770537472",
		sellPrice = 30,
		rarity = "Rare",
	},
	{
		name = "Bread",
		color = BrickColor.new("Nougat"),
		size = Vector3.new(2, 1, 1.5),
		texture = "rbxassetid://18379435844",
		sellPrice = 10,
		rarity = "Common",
	},
	{
		name = "Apple",
		color = BrickColor.new("Bright red"),
		size = Vector3.new(1, 1, 1),
		texture = "rbxassetid://77922396709535",
		sellPrice = 8,
		rarity = "Common",
	},
	{
		name = "Donut",
		color = BrickColor.new("Bright orange"),
		size = Vector3.new(1.5, 0.5, 1.5),
		texture = "rbxassetid://17714361801",
		sellPrice = 12,
		rarity = "Common",
	},
	{
		name = "Sushi",
		color = BrickColor.new("White"),
		size = Vector3.new(1.5, 0.5, 2),
		texture = "rbxassetid://125600473647639",
		sellPrice = 25,
		rarity = "Rare",
	},
	{
		name = "Gingerbread",
		color = BrickColor.new("Brown"),
		size = Vector3.new(1.6, 2.2, 0.4),
		texture = "rbxassetid://8146437704",
		sellPrice = 22,
		rarity = "Rare",
		giftOnly = true,
	},
	{
		name = "Candy Cane",
		color = BrickColor.new("Really red"),
		size = Vector3.new(0.4, 2.6, 0.4),
		texture = "rbxassetid://85590212785498",
		sellPrice = 14,
		rarity = "Common",
		giftOnly = true,
	},
}

-- The other tools' hotbar icons (Tool.TextureId): Roblox Image asset ids,
-- like a food's texture. Every Tool the game makes needs one (ToolIcons_spec)
Config.TOOL_ICONS = {
	Bat = "rbxassetid://7309607594",
	Pistol = "rbxassetid://6235381685",
	Rifle = "rbxassetid://11927170177",
	Carpet = "rbxassetid://86904114053986", -- the night carpet too
}

-- -------------------------------------------------------------------------
-- Score values per action
-- -------------------------------------------------------------------------
Config.SCORE_STEAL = 10
Config.SCORE_STORE = 25
Config.SCORE_COLLECT = 50
Config.SCORE_DEFEAT = { wolf = 5, bear = 10, occultist = 15, knight = 20, ghost = 10, bat = 3 } -- per creature kind

-- -------------------------------------------------------------------------
-- Bat combat (PvP)
-- -------------------------------------------------------------------------
Config.BAT_COOLDOWN = 0.8 -- seconds between swings (server-side)
Config.BAT_DAMAGE = 20 -- HP removed per hit
Config.BAT_RANGE = 10 -- studs; server spatial scan radius
Config.PVP_ENABLED = true -- false = Bat and guns only damage NPCs and castle parts

-- -------------------------------------------------------------------------
-- Castle destructible parts (Doors / Walls inside a "Castle" model)
-- -------------------------------------------------------------------------
Config.CASTLE_PART_HEALTH = 100 -- default HP for Door / Wall parts
Config.CASTLE_PART_DESTROY_DELAY = 2 -- seconds before a destroyed part is removed

-- -------------------------------------------------------------------------
-- Loot chests
-- -------------------------------------------------------------------------
Config.CHEST_RESPAWN_TIME = 60 -- seconds before an opened chest reappears

-- -------------------------------------------------------------------------
-- Guard (hunter) NPCs — Floor 1 only
-- -------------------------------------------------------------------------
Config.GUARD_ALERT_RANGE = 60 -- studs: react to theft within this radius
Config.GUARD_CATCH_RANGE = 9 -- studs: triggers catch sequence
Config.GUARD_CHASE_SPEED = 20 -- WalkSpeed while chasing
Config.GUARD_PATROL_SPEED = 8 -- WalkSpeed while patrolling
Config.GUARD_CHASE_TIMEOUT = 20 -- seconds before guard abandons chase
Config.GUARD_LOSE_RANGE = 120 -- studs: target this far away is abandoned
Config.GUARD_COUNT = 3 -- number of guards spawned on floor 1
Config.GUARD_RESPAWN_TIME = 30 -- seconds before a defeated guard returns
Config.GUARD_STUN_TIME = 3 -- seconds a caught player is frozen

-- -------------------------------------------------------------------------
-- Floor creatures
-- -------------------------------------------------------------------------
Config.CREATURE_RESPAWN_TIME = 20 -- seconds before a defeated creature returns
Config.CREATURE_WANDER_TIMEOUT = 6 -- seconds before picking a new wander goal
-- Outdoor creatures only chase food carriers within this many studs of their
-- spawn point, so they give up instead of following a thief across the map
Config.CREATURE_GUARD_RADIUS = 60
-- Fair fights (EnemyAI, NpcUtil)
Config.CREATURE_HEARING_RANGE = 12 -- studs: a creature notices you this close even without sight
Config.CREATURE_SAFE_RADIUS = 12 -- studs: default radius of a CreatureSafe spot
Config.CREATURE_STAGGER = 0.4 -- seconds a bat hit stuns a creature (cancels its wind-up)
Config.CREATURE_HELPER_WINDOW = 10 -- seconds: everyone who hit a creature this recently is paid
Config.CREATURE_SEARCH_TIME = 4 -- seconds a creature looks around where it last saw you
Config.CREATURE_SEARCH_WALK = 8 -- seconds it may spend walking there before it looks around anyway
-- Reading grace: creatures and guards leave a player alone while a dialogue
-- or letter is open (ToolUtil.startReadingGrace)
Config.READING_GRACE_PER_LINE = 2.5 -- seconds per dialogue line
Config.READING_GRACE_MIN = 4
Config.READING_GRACE_MAX = 12 -- also the grace for a letter
Config.READING_GRACE_COOLDOWN = 20 -- seconds before the same player gets another grace
-- Seconds dropped or knocked-out food stays on the ground
Config.DROPPED_FOOD_LIFETIME = 60

-- Creature kinds (EnemyAI.spawn). Hotel levels 1-3 map to CREATURE_LEVEL_KINDS.
--   hp, damage      health and HP removed per landed attack
--   windup          seconds a creature telegraphs before it strikes (dodge window)
--   attackRange     studs: the target must still be this close when it strikes
--   recover         seconds of pause after an attack
--   targets         "food" chases only food carriers; "any" chases every player
--   foodKnock       food items a landed attack knocks out of the target's hands
--   knockback       launch speed of a landed attack
--   reward          paid to the killer and everyone who helped (CREATURE_HELPER_WINDOW)
--   agent           pathfinding agent size
--   flies           hovers instead of walking
--   steals          (optional) a landed hit takes one food item; it flees
--                   and drops it when defeated
Config.CREATURE_LEVEL_KINDS = { "wolf", "bear", "occultist" }
Config.CREATURE_KINDS = {
	wolf = {
		hp = 80,
		damage = 10,
		windup = 0.7,
		attackRange = 6,
		recover = 1.0,
		speeds = Config.LEVEL_SPEEDS[1],
		targets = "food",
		foodKnock = 1,
		knockback = { horizontal = 50, up = 20 },
		reward = { money = 10, score = Config.SCORE_DEFEAT.wolf },
		agent = { radius = 2, height = 3 },
		flies = false,
	},
	bear = {
		hp = 120,
		damage = Config.HIT_DAMAGE,
		windup = 0.7,
		attackRange = 6,
		recover = 1.0,
		speeds = Config.LEVEL_SPEEDS[2],
		targets = "food",
		foodKnock = 1,
		knockback = { horizontal = 50, up = 20 },
		reward = { money = 20, score = Config.SCORE_DEFEAT.bear },
		agent = { radius = 3, height = 5 },
		flies = false,
	},
	occultist = {
		hp = 100,
		damage = 20,
		windup = 0.7,
		attackRange = 6,
		recover = 1.0,
		speeds = Config.LEVEL_SPEEDS[3],
		targets = "food",
		foodKnock = 1,
		knockback = { horizontal = 50, up = 20 },
		reward = { money = 35, score = Config.SCORE_DEFEAT.occultist },
		agent = { radius = 2, height = 6 },
		flies = false,
	},
	-- Sky Castle kinds (SkyCastle creatureSpots, castle mode)
	knight = { -- slow and tough; goes for anyone
		hp = 200,
		damage = 20,
		windup = 1.0,
		attackRange = 7,
		recover = 1.0,
		speeds = { chase = 12, wander = 6 },
		targets = "any",
		foodKnock = 1,
		knockback = { horizontal = 50, up = 20 },
		reward = { money = 40, score = Config.SCORE_DEFEAT.knight },
		agent = { radius = 2.5, height = 7 },
		flies = false,
	},
	ghost = { -- hovers; steals one food item instead of knocking it out
		hp = 60,
		damage = 5,
		windup = 0.7,
		attackRange = 6,
		recover = 1.0,
		speeds = { chase = 18, wander = 8 },
		targets = "food",
		foodKnock = 0,
		knockback = { horizontal = 50, up = 20 },
		reward = { money = 25, score = Config.SCORE_DEFEAT.ghost },
		agent = { radius = 2, height = 5 },
		flies = true,
		steals = true,
	},
	bat = { -- small and fast, circles the towers; no knockback
		hp = 30,
		damage = 5,
		windup = 0.5,
		attackRange = 5,
		recover = 1.0,
		speeds = { chase = 22, wander = 12 },
		targets = "any",
		foodKnock = 0,
		knockback = { horizontal = 0, up = 0 },
		reward = { money = 5, score = Config.SCORE_DEFEAT.bat },
		agent = { radius = 1, height = 2 },
		flies = true,
	},
}

-- Creature skins (SkinUtil). A model named after the kind, saved as
-- src/assets/CreatureSkins/<kind>.rbxmx, replaces that kind's block look; the
-- blocks stay underneath as hitboxes. Without the file the blocks show.
--   scale  multiplies the automatic fit (the skin is sized to the blocks' height)
--   yaw    degrees to turn the skin if it faces the wrong way (creatures face -Z)
--   lift   studs to raise the skin (negative sinks it into the floor)
Config.CREATURE_SKINS = {
	wolf = { scale = 1, yaw = 0, lift = 0 },
	bear = { scale = 1, yaw = 0, lift = 0 },
	occultist = { scale = 1, yaw = 0, lift = 0 },
	knight = { scale = 1, yaw = 0, lift = 0 },
	ghost = { scale = 1, yaw = 0, lift = 0 },
	bat = { scale = 1, yaw = 0, lift = 0 },
}

-- -------------------------------------------------------------------------
-- Flying carpet (night reward)
-- -------------------------------------------------------------------------
Config.CARPET_SPAWN_POS = Vector3.new(-160, 3, 0) -- near restaurant entrance
Config.CARPET_MAX_HEIGHT = 150 -- maximum flight altitude (Y studs)
Config.CARPET_FLIGHT_SPEED = 60 -- horizontal studs/sec
Config.CARPET_ASCENT_SPEED = 15 -- vertical studs/sec
Config.CARPET_MAX_SPEED_VALIDATE = 80 -- server anti-exploit horizontal speed cap
Config.CARPET_VALIDATE_INTERVAL = 0.2 -- seconds between server position samples

-- -------------------------------------------------------------------------
-- Airplanes dropping food
-- -------------------------------------------------------------------------
Config.AIRPLANE_SPAWN_X = -800 -- west map edge spawn X
Config.AIRPLANE_END_X = 800 -- east map edge destination X
Config.AIRPLANE_ALTITUDE = 200 -- Y position during flight
Config.AIRPLANE_SPEED = 100 -- studs/sec
Config.AIRPLANE_INTERVAL_MIN = 90 -- min seconds between airplane events
Config.AIRPLANE_INTERVAL_MAX = 180 -- max seconds between airplane events
Config.AIRPLANE_DROP_INTERVAL = 8 -- seconds between food drops during flight
Config.AIRPLANE_FOOD_DESPAWN = 30 -- seconds before dropped food disappears

-- -------------------------------------------------------------------------
-- Sky Castle (SkyCastle.lua): a 3-floor castle on a platform above the
-- clouds, reached by the glass Sky Elevator behind the hotel
-- -------------------------------------------------------------------------
Config.SKY_CASTLE_Y = 300 -- altitude of the platform (its top surface is 2 studs higher)
Config.SKY_CASTLE_CENTER = Vector3.new(0, 300, 200) -- world centre of the platform
Config.SKY_CASTLE_FOOD_HEAL = { 20, 35, 50 } -- HP restored by the three Great Hall foods
Config.SKY_CASTLE_FOOD_RESPAWN = 15 -- seconds before an eaten food reappears
Config.SKY_CASTLE_CHEST_COOLDOWN = 30 -- seconds between chest opens per player
Config.SKY_CASTLE_CHEST_REWARD = 50 -- money awarded when opening the chest
-- No PvP inside this box: the castle, its bridge and the top of the Sky Elevator
Config.SKY_CASTLE_BOUNDS = { min = Vector3.new(-90, 280, 110), max = Vector3.new(90, 420, 330) }
Config.SKY_ELEVATOR_POS = Vector3.new(0, 0, 310) -- elevator centre (X/Z), behind the hotel
Config.SKY_ELEVATOR_SPEED = 25 -- studs/s: about a 12-second ride
Config.SKY_PORTAL_POS = Vector3.new(-20, 0.5, 300) -- portal shortcut up (opens after the first ride)
Config.CASTLE_BARRICADE_RESPAWN = 60 -- seconds before broken crates are rebuilt
Config.CASTLE_BEACON_BURN = 20 -- seconds a lit tower beacon burns

-- -------------------------------------------------------------------------
-- Seasonal theme (ChristmasDecor + ChristmasClient)
-- "christmas" = snow, trees with twinkling lights, presents, snowmen.
-- nil = no seasonal decorations (gift foods stay in FOOD_TYPES).
-- -------------------------------------------------------------------------
Config.SEASONAL_THEME = "christmas"
Config.XMAS_TREE_POS = Vector3.new(440, 0, 0) -- big tree, between the hotel and the base
Config.XMAS_SMALL_TREE_POSITIONS = {
	Vector3.new(0, 1, -40), -- hotel lobby (floor 1)
	Vector3.new(-36, 302, 194), -- Sky Castle Great Hall
}
Config.XMAS_GIFT_COOLDOWN = 600 -- seconds between presents per player
Config.XMAS_GIFT_MONEY = { 20, 60 } -- money range when a present holds cash
Config.XMAS_GIFT_FOOD_CHANCE = 0.5 -- chance a present holds a gift food instead

-- -------------------------------------------------------------------------
-- The Christmas Mystery (ChristmasMystery; text in StoryContent.MYSTERY)
-- -------------------------------------------------------------------------
-- The finale opens at the start of Christmas Eve in Agata's time zone
-- (Central European Time): 24 Dec 2026 00:00 CET = 23 Dec 23:00 UTC.
Config.MYSTERY_FINALE_AT = 1798066800 -- Unix time (UTC)
Config.MYSTERY_UTC_OFFSET_HOURS = 1 -- "sleeps" are counted at her midnight
Config.MYSTERY_CHILD_USER_IDS = {} -- safety net: her username already contains CHILD_NAME
Config.MYSTERY_CLUE_REWARD = { money = 20, score = 25 } -- each clue, once
-- Everyone who solves it, the child included (plus MYSTERY_GIFT_FOOD). One value
-- for all: leaderstats are public, so a bigger reward would single her out.
Config.MYSTERY_FINALE_REWARD = { money = 500, score = 500 }
Config.MYSTERY_GIFT_FOOD = "Gingerbread" -- a giftOnly FOOD_TYPES name; money instead when hands are full
Config.MYSTERY_TALK_COOLDOWN = 2 -- seconds between talks (and present opens) per player
-- Where the animals, the Mystery Present and the countdown sign stand.
-- pos = base of the model, face = the way it looks (horizontal unit vector).
Config.MYSTERY_SPOTS = {
	dog = { pos = Config.BASE_POSITION + Vector3.new(-8, 1, 17), face = Vector3.new(0, 0, -1) }, -- on the base platform, facing the spawn, clear of the Food Multiplier
	snowman = { pos = Vector3.new(-24, 0, -200), face = Vector3.new(1, 0, 0) }, -- beside the entrance path
	cat = { pos = Vector3.new(7, 1, -46), face = Vector3.new(0, 0, -1) }, -- hotel lobby, by the small tree
	bunny = { pos = Vector3.new(36, 0, -303), face = Vector3.new(-1, 0, 0) }, -- river's north bank, east of the bridge
	owl = { pos = Config.SKY_ELEVATOR_POS + Vector3.new(20, 0, -14), face = Vector3.new(-1, 0, 0) }, -- by the elevator plaza
	reindeer = { pos = Config.SKY_CASTLE_CENTER + Vector3.new(24, 2, 36), face = Vector3.new(0, 0, 1) }, -- castle courtyard
	present = { pos = Config.XMAS_TREE_POS + Vector3.new(-16, 0, -4), face = Vector3.new(-1, 0, 0) },
	sign = { pos = Config.XMAS_TREE_POS + Vector3.new(-20, 0, 10), face = Vector3.new(-1, 0, 0) },
}

-- -------------------------------------------------------------------------
-- Quests and Pip's letters (text in StoryContent; QuestSystem pays and places)
-- -------------------------------------------------------------------------
-- Reward for finishing each step, by StoryContent.QUESTS step id
Config.QUEST_REWARDS = {
	first_steal = { money = 20, score = 20 },
	first_sell = { money = 30, score = 30 },
	find_elevator = { money = 15, score = 15 },
	ride_elevator = { money = 50, score = 50 },
	meet_keeper = { money = 25, score = 25 },
	light_beacons = { money = 75, score = 75 },
	find_key = { money = 60, score = 60 },
	clear_castle = { money = 100, score = 100 },
}
Config.LETTER_REWARD = { money = 15, score = 25 } -- the first time each letter is read
-- Letter 1 hangs on the Christmas card; without the theme it floats here, at the base
Config.LETTER_1_FALLBACK_POS = Vector3.new(474, 4, 20)

return Config
