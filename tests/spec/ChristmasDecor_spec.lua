-- ChristmasDecor_spec.lua
-- Tests for the seasonal Christmas decorations: theme switch, tree lights,
-- presents (per-player cooldown, gift food, money) and Agata's card.
-- The present cooldown is the real GameSystems one (saved, wall-clock), so
-- players join through the mock DataStore and os.time is faked.

local realTime = os.time
local fakeTime = 0

local function loadModules()
	resetServices()
	resetWorkspace()
	_G._mockSharedFolder._children = {}
	package.loaded["src.server.modules.Config"] = nil
	package.loaded["src.server.modules.ToolUtil"] = nil
	package.loaded["src.server.modules.ChristmasDecor"] = nil
	package.loaded["src.shared.BuildUtil"] = nil
	package.loaded["src.shared.StoryContent"] = nil
	package.loaded["src.server.modules.GameSystems"] = nil
	local Config = require("src.server.modules.Config")
	local ChristmasDecor = require("src.server.modules.ChristmasDecor")
	local StoryContent = require("src.shared.StoryContent")
	local ToolUtil = require("src.server.modules.ToolUtil")
	return Config, ChristmasDecor, StoryContent, ToolUtil
end

-- Records money per player; the cooldown is the real GameSystems one
local function makeGameSystems(Config)
	local real = require("src.server.modules.GameSystems")
	real.init(Config)
	local gs = { money = {}, real = real }
	function gs.addMoney(player, amount)
		gs.money[player] = (gs.money[player] or 0) + amount
	end
	function gs.tryStartCooldown(...)
		return real.tryStartCooldown(...)
	end
	function gs.isDataReady(...)
		return real.isDataReady(...)
	end
	return gs
end

local function makeRemoteEvents()
	local re = { notes = {}, sparkles = 0 }
	re.Notify = {
		FireClient = function(_self, _player, text)
			table.insert(re.notes, text)
		end,
	}
	re.FoodStolen = {
		FireClient = function()
			re.sparkles = re.sparkles + 1
		end,
	}
	return re
end

-- Joins a player (GameSystems loads their saved data); userId to rejoin
local nextUserId = 500
local function makePlayer(userId)
	if not userId then
		nextUserId = nextUserId + 1
		userId = nextUserId
	end
	local player = Instance.new("Player")
	player.UserId = userId
	player.Backpack = Instance.new("Backpack")
	player.Parent = game:GetService("Players")
	game:GetService("Players")._onPlayerAdded(player)
	return player
end

local function build(themeOverride)
	local Config, ChristmasDecor, StoryContent, ToolUtil = loadModules()
	if themeOverride ~= nil then
		Config.SEASONAL_THEME = themeOverride ~= false and themeOverride or nil
	end
	local gs, re = makeGameSystems(Config), makeRemoteEvents()
	ChristmasDecor.init(Config, gs, re, StoryContent)
	local model = ChristmasDecor.build()
	return {
		Config = Config,
		ChristmasDecor = ChristmasDecor,
		StoryContent = StoryContent,
		ToolUtil = ToolUtil,
		gs = gs,
		re = re,
		model = model,
	}
end

local function presentPrompt(index)
	for _, d in ipairs(workspace:GetDescendants()) do
		if d.Name == "Present_" .. (index or 1) then
			return d:FindFirstChildOfClass("ProximityPrompt")
		end
	end
	return nil
end

local function open(prompt, player)
	prompt.Triggered:_fire(player)
end

local function countFood(ToolUtil, player)
	return #ToolUtil.getFoodTools(player)
end

describe("ChristmasDecor", function()
	before_each(function()
		fakeTime = 1000000
		os.time = function()
			return fakeTime
		end
	end)

	after_each(function()
		os.time = realTime
	end)

	describe("theme switch", function()
		it("builds nothing when the seasonal theme is off", function()
			local env = build(false)
			assert.is_nil(env.model)
			assert.is_nil(workspace:FindFirstChild("ChristmasDecor"))
			assert.is_nil(workspace:GetAttribute("SeasonalTheme"))
			assert.equals(0, #game:GetService("CollectionService"):GetTagged("XmasLight"))
		end)

		it("publishes the theme to clients through a workspace attribute", function()
			build()
			assert.equals("christmas", workspace:GetAttribute("SeasonalTheme"))
		end)
	end)

	describe("decorations", function()
		it("builds the big tree with a star and many tagged light bulbs", function()
			local env = build()
			local tree = env.model:FindFirstChild("BigChristmasTree")
			assert.not_nil(tree)
			assert.not_nil(tree:FindFirstChild("Trunk"))
			assert.not_nil(tree:FindFirstChild("Tier1"))
			assert.not_nil(tree:FindFirstChild("StarCore"))
			local cs = game:GetService("CollectionService")
			assert.is_true(#cs:GetTagged("XmasLight") >= 100, "tree + roofline should have plenty of bulbs")
			assert.equals(1 + #env.Config.XMAS_SMALL_TREE_POSITIONS, #cs:GetTagged("XmasStar"))
		end)

		it("keeps only the tree trunk and each snowman's bottom ball solid", function()
			local env = build()
			local solid = {}
			for _, d in ipairs(env.model:GetDescendants()) do
				if (d.ClassName == "Part" or d.ClassName == "WedgePart") and d.CanCollide ~= false then
					solid[d.Name] = true
				end
			end
			assert.is_true(solid.Trunk)
			assert.is_true(solid.SnowBall, "a snowman's bottom ball")
			for _, name in ipairs({ "Tier1", "Head", "Stripe", "Ornament" }) do
				assert.is_nil(solid[name], name .. " should be decor")
			end
		end)

		it("gives the decor snowmen green scarves: the red scarf marks the mystery's messenger", function()
			local env = build()
			local scarves = 0
			for _, d in ipairs(env.model:GetDescendants()) do
				if d.Name == "Scarf" then
					scarves = scarves + 1
					assert.is_true(d.Color.G > d.Color.R, "decor scarf should be green, not red")
				end
			end
			assert.is_true(scarves >= 4, "every decor snowman wears a scarf")
		end)

		it("makes light bulbs and ornaments purely decorative", function()
			build()
			for _, bulb in ipairs(game:GetService("CollectionService"):GetTagged("XmasLight")) do
				assert.is_false(bulb.CanCollide)
				assert.is_false(bulb.CanQuery)
				assert.is_false(bulb.CanTouch)
				assert.is_number(bulb:GetAttribute("LightIndex"))
			end
		end)

		it("builds a small tree at every configured position", function()
			local env = build()
			for i = 1, #env.Config.XMAS_SMALL_TREE_POSITIONS do
				assert.not_nil(env.model:FindFirstChild("SmallChristmasTree_" .. i))
			end
		end)

		it("turns the ground to snow", function()
			local Config, ChristmasDecor, StoryContent = loadModules()
			local ground = Instance.new("Part")
			ground.Name = "Ground"
			ground.Material = "Enum.Material.Grass"
			ground.Parent = workspace
			ground.MaterialVariant = Config.SURFACES.ground.variant
			ChristmasDecor.init(Config, makeGameSystems(Config), makeRemoteEvents(), StoryContent)
			ChristmasDecor.build()
			assert.equals(Enum.Material.Snow, ground.Material)
			-- the grass texture slot gives way to the snow one
			assert.equals(Config.SURFACES.snow.variant, ground.MaterialVariant)
		end)

		it("puts a card for the child, signed by Pip, next to the tree", function()
			local env = build()
			local card = env.model:FindFirstChild("ChristmasCard")
			assert.not_nil(card)
			local texts = {}
			for _, d in ipairs(card:GetDescendants()) do
				if d.ClassName == "TextLabel" then
					table.insert(texts, d.Text)
				end
			end
			local all = table.concat(texts, "\n")
			assert.is_truthy(string.find(all, env.StoryContent.CHILD_NAME, 1, true))
			assert.is_truthy(string.find(all, env.StoryContent.PIP_NAME, 1, true))
			assert.not_nil(env.model:FindFirstChild("CardHeart_1_2"), "block-art heart above the card")
		end)

		it("hangs wreaths with berries facing away from the hotel walls", function()
			local env = build()
			local c = env.Config.HOTEL_CENTER
			local wreaths = {}
			for _, d in ipairs(env.model:GetChildren()) do
				if d.Name == "Wreath" then
					table.insert(wreaths, d)
				end
			end
			assert.equals(3, #wreaths)
			for _, wreath in ipairs(wreaths) do
				local berry = wreath:FindFirstChild("Berry")
				local leaves = wreath:FindFirstChild("Leaves")
				-- distance from the hotel centre: berries stick out further than the ring
				local function flatDist(p)
					return math.max(math.abs(p.X - c.X), math.abs(p.Z - c.Z))
				end
				assert.is_true(flatDist(berry.Position) > flatDist(leaves.Position) - 0.01)
			end
		end)

		it("keeps decorations out of the breakable Castle model", function()
			local env = build()
			assert.not_equals("Castle", env.model.Name)
			for _, d in ipairs(env.model:GetDescendants()) do
				assert.not_equals("Castle", d.Name)
			end
		end)
	end)

	describe("presents", function()
		it("builds five presents with an Open prompt", function()
			build()
			for i = 1, 5 do
				local prompt = presentPrompt(i)
				assert.not_nil(prompt, "present " .. i .. " should have a prompt")
				assert.equals("Open present", prompt.ActionText)
			end
		end)

		it("the first present is never blocked by the cooldown", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local player = makePlayer()
			open(presentPrompt(1), player)
			assert.is_true((env.gs.money[player] or 0) > 0)
		end)

		it("gives money within the configured range", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local player = makePlayer()
			open(presentPrompt(1), player)
			local got = env.gs.money[player]
			assert.is_true(got >= env.Config.XMAS_GIFT_MONEY[1] and got <= env.Config.XMAS_GIFT_MONEY[2])
			assert.equals(1, env.re.sparkles)
		end)

		it("can give a gift-only treat tagged as food", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 1
			local player = makePlayer()
			open(presentPrompt(2), player)
			local foods = env.ToolUtil.getFoodTools(player)
			assert.equals(1, #foods)
			local data = env.ToolUtil.readFoodData(foods[1])
			local ft = env.ToolUtil.findFoodType(env.Config.FOOD_TYPES, data.id)
			assert.is_true(ft.giftOnly == true)
			assert.is_nil(env.gs.money[player])
		end)

		it("gives money instead of food when the player's hands are full", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 1
			local player = makePlayer()
			for _ = 1, env.Config.MAX_FOOD_CARRIED do
				env.ToolUtil.makeFoodTool(env.Config.FOOD_TYPES[1]).Parent = player.Backpack
			end
			open(presentPrompt(1), player)
			assert.equals(env.Config.MAX_FOOD_CARRIED, countFood(env.ToolUtil, player))
			assert.is_true(env.gs.money[player] > 0)
		end)

		it("shares one cooldown across all presents for the same player", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local player = makePlayer()
			open(presentPrompt(1), player)
			local first = env.gs.money[player]
			fakeTime = fakeTime + 5
			open(presentPrompt(2), player)
			assert.equals(first, env.gs.money[player])
			assert.is_truthy(string.find(env.re.notes[#env.re.notes], "Back in", 1, true))
		end)

		it("does not block other players", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local alice, bob = makePlayer(), makePlayer()
			open(presentPrompt(1), alice)
			open(presentPrompt(1), bob)
			assert.is_true(env.gs.money[alice] > 0)
			assert.is_true(env.gs.money[bob] > 0)
		end)

		it("keeps the cooldown when the player rejoins", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local player = makePlayer()
			open(presentPrompt(1), player)
			game:GetService("Players")._onPlayerRemoving(player)

			fakeTime = fakeTime + 30
			local again = makePlayer(player.UserId)
			open(presentPrompt(1), again)
			assert.is_nil(env.gs.money[again], "rejoining skipped the cooldown")
			assert.is_truthy(string.find(env.re.notes[#env.re.notes], "Back in 9m 30s", 1, true))
		end)

		it("waits for the player's saved data before opening a present", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local player = makePlayer()
			open(presentPrompt(1), player)
			game:GetService("Players")._onPlayerRemoving(player)

			fakeTime = fakeTime + 30
			local store = game:GetService("DataStoreService"):GetDataStore("PlayerData_v3")
			local realGet = store.GetAsync
			local again = Instance.new("Player")
			again.UserId = player.UserId
			again.Backpack = Instance.new("Backpack")
			again.Parent = game:GetService("Players")
			store.GetAsync = function(self, key)
				open(presentPrompt(1), again) -- the saved cooldown hasn't loaded yet
				return realGet(self, key)
			end
			game:GetService("Players")._onPlayerAdded(again)
			store.GetAsync = realGet

			assert.is_nil(env.gs.money[again], "opened before the saved cooldown loaded")
			assert.is_truthy(string.find(env.re.notes[#env.re.notes], "One moment", 1, true))
		end)

		it("opens again after the cooldown", function()
			local env = build()
			env.Config.XMAS_GIFT_FOOD_CHANCE = 0
			local player = makePlayer()
			open(presentPrompt(1), player)
			local first = env.gs.money[player]
			fakeTime = fakeTime + env.Config.XMAS_GIFT_COOLDOWN + 1
			open(presentPrompt(1), player)
			assert.is_true(env.gs.money[player] > first)
		end)
	end)
end)
