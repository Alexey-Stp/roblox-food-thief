-- ToolUtil_spec.lua
-- Tests for ToolUtil.lua: positive food tagging, food-tool construction,
-- and confiscation that spares bats / carpets / weapons.

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function loadToolUtil()
	package.loaded["src.server.modules.ToolUtil"] = nil
	return require("src.server.modules.ToolUtil")
end

-- Tool with a Handle carrying one attribute (IsBat, IsCarpet, IsWeapon, …)
local function makeTaggedTool(name, attribute)
	local tool = Instance.new("Tool")
	tool.Name = name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	if attribute then
		handle:SetAttribute(attribute, true)
	end
	handle.Parent = tool
	return tool
end

local function makePlayer()
	local player = Instance.new("Player")
	player.UserId = 1
	player.Backpack = Instance.new("Backpack")
	player.Character = Instance.new("Model")
	return player
end

describe("ToolUtil", function()
	describe("makeFoodTool", function()
		it("tags the handle with IsFood and all price metadata", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local ft = Config.FOOD_TYPES[1]

			local tool = ToolUtil.makeFoodTool(ft)
			local handle = tool:FindFirstChild("Handle")

			assert.equals(ft.name, tool.Name)
			assert.is_true(handle:GetAttribute("IsFood"))
			assert.equals(ft.name, handle:GetAttribute("FoodId"))
			assert.equals(ft.sellPrice, handle:GetAttribute("BaseSellPrice"))
			assert.equals(ft.sellPrice, handle:GetAttribute("CurrentSellPrice"))
			assert.equals(0, handle:GetAttribute("StoredAtLevel"))
			assert.is_false(handle:GetAttribute("Multiplied"))
		end)

		it("applies overrides for price, stored level and multiplied flag", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local tool = ToolUtil.makeFoodTool(Config.FOOD_TYPES[1], {
				currentPrice = 99,
				storedAtLevel = 4,
				multiplied = true,
			})
			local handle = tool:FindFirstChild("Handle")
			assert.equals(99, handle:GetAttribute("CurrentSellPrice"))
			assert.equals(4, handle:GetAttribute("StoredAtLevel"))
			assert.is_true(handle:GetAttribute("Multiplied"))
		end)

		it("round-trips through readFoodData", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local tool = ToolUtil.makeFoodTool(Config.FOOD_TYPES[2], { currentPrice = 33, storedAtLevel = 2 })
			local data = ToolUtil.readFoodData(tool)
			assert.equals(Config.FOOD_TYPES[2].name, data.id)
			assert.equals(33, data.price)
			assert.equals(2, data.stored)
			assert.is_false(data.multiplied)
		end)
	end)

	describe("isFood", function()
		it("is true only for IsFood-tagged tools", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			assert.is_true(ToolUtil.isFood(ToolUtil.makeFoodTool(Config.FOOD_TYPES[1])))
			assert.is_false(ToolUtil.isFood(makeTaggedTool("Pizza", nil)))
			assert.is_false(ToolUtil.isFood(makeTaggedTool("Bat", "IsBat")))
			assert.is_false(ToolUtil.isFood(makeTaggedTool("Pistol", "IsWeapon")))
			assert.is_false(ToolUtil.isFood(makeTaggedTool("FlyingCarpet", "IsCarpet")))
		end)
	end)

	describe("player inventory helpers", function()
		it("getFoodTools finds food in both the character and the backpack", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local player = makePlayer()
			ToolUtil.makeFoodTool(Config.FOOD_TYPES[1]).Parent = player.Character
			ToolUtil.makeFoodTool(Config.FOOD_TYPES[2]).Parent = player.Backpack
			makeTaggedTool("Bat", "IsBat").Parent = player.Backpack

			assert.equals(2, #ToolUtil.getFoodTools(player))
			assert.equals(2, ToolUtil.countFood(player))
			assert.is_true(ToolUtil.hasFood(player))
		end)

		it("confiscateFood removes food and keeps bat, carpet and weapons", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local player = makePlayer()
			ToolUtil.makeFoodTool(Config.FOOD_TYPES[1]).Parent = player.Backpack
			ToolUtil.makeFoodTool(Config.FOOD_TYPES[2]).Parent = player.Character
			makeTaggedTool("Bat", "IsBat").Parent = player.Backpack
			makeTaggedTool("FlyingCarpet", "IsCarpet").Parent = player.Backpack
			makeTaggedTool("Rifle", "IsWeapon").Parent = player.Backpack

			assert.equals(2, ToolUtil.confiscateFood(player))
			assert.equals(3, #player.Backpack._children)
			assert.is_false(ToolUtil.hasFood(player))
		end)

		it("hasCarpet detects a carpet in the backpack", function()
			local ToolUtil = loadToolUtil()
			local player = makePlayer()
			assert.is_false(ToolUtil.hasCarpet(player))
			makeTaggedTool("FlyingCarpet", "IsCarpet").Parent = player.Backpack
			assert.is_true(ToolUtil.hasCarpet(player))
		end)

		it("hasCarpet still checks the backpack while the player has no character", function()
			local ToolUtil = loadToolUtil()
			local player = makePlayer()
			player.Character = nil
			makeTaggedTool("FlyingCarpet", "IsCarpet").Parent = player.Backpack
			assert.is_true(ToolUtil.hasCarpet(player))
		end)
	end)

	describe("tool classification by tag", function()
		it("isBat and isWeapon read the handle tag, not the tool name", function()
			local ToolUtil = loadToolUtil()
			assert.is_true(ToolUtil.isBat(makeTaggedTool("Stick", "IsBat")))
			assert.is_false(ToolUtil.isBat(makeTaggedTool("Bat", nil)))
			assert.is_true(ToolUtil.isWeapon(makeTaggedTool("Blaster", "IsWeapon")))
			assert.is_false(ToolUtil.isWeapon(makeTaggedTool("Pistol", nil)))
		end)
	end)

	describe("carry limit", function()
		it("freeFoodSlots and hasRoomForFood count only food against the limit", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local player = makePlayer()
			makeTaggedTool("Bat", "IsBat").Parent = player.Backpack
			ToolUtil.makeFoodTool(Config.FOOD_TYPES[1]).Parent = player.Backpack

			assert.equals(1, ToolUtil.freeFoodSlots(player, 2))
			assert.is_true(ToolUtil.hasRoomForFood(player, 2))

			ToolUtil.makeFoodTool(Config.FOOD_TYPES[2]).Parent = player.Character
			assert.equals(0, ToolUtil.freeFoodSlots(player, 2))
			assert.is_false(ToolUtil.hasRoomForFood(player, 2))
		end)
	end)

	describe("fridgePrice", function()
		it("applies the per-level bonus to the base price and rounds down", function()
			local ToolUtil = loadToolUtil()
			assert.equals(13, ToolUtil.fridgePrice(10, 1, 0.3))
			assert.equals(22, ToolUtil.fridgePrice(10, 4, 0.3))
			assert.equals(10, ToolUtil.fridgePrice(10, 0, 0.3))
		end)
	end)

	describe("spawnableFoodTypes / giftFoodTypes", function()
		it("splits table foods from gift-only Christmas treats", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local spawnable = ToolUtil.spawnableFoodTypes(Config.FOOD_TYPES)
			local gifts = ToolUtil.giftFoodTypes(Config.FOOD_TYPES)
			assert.equals(#Config.FOOD_TYPES, #spawnable + #gifts)
			assert.is_true(#gifts > 0)
			for _, ft in ipairs(spawnable) do
				assert.is_falsy(ft.giftOnly)
			end
			for _, ft in ipairs(gifts) do
				assert.is_true(ft.giftOnly)
			end
		end)

		it("gift foods still build valid food tools without a texture", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local gift = ToolUtil.giftFoodTypes(Config.FOOD_TYPES)[1]
			local tool = ToolUtil.makeFoodTool(gift)
			assert.is_true(ToolUtil.isFood(tool))
			assert.is_nil(tool:FindFirstChild("Handle"):FindFirstChildOfClass("Decal"))
		end)
	end)

	describe("readFoodData", function()
		it("includes the base price", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local ft = Config.FOOD_TYPES[1]
			local data = ToolUtil.readFoodData(ToolUtil.makeFoodTool(ft, { currentPrice = 99 }))
			assert.equals(ft.sellPrice, data.basePrice)
			assert.equals(99, data.price)
		end)
	end)

	describe("reading grace", function()
		local realClock = os.clock
		local clock = { now = 0 }
		before_each(function()
			os.clock = function()
				return clock.now
			end
		end)
		after_each(function()
			os.clock = realClock
		end)

		it("gives a one-off dialogue its grace even inside the cooldown", function()
			local Config, ToolUtil = loadConfig(), loadToolUtil()
			local p = makePlayer()
			clock.now = 300
			assert.is_true(ToolUtil.startReadingGrace(Config, p, 2))
			clock.now = 310
			assert.is_false(ToolUtil.startReadingGrace(Config, p, 2))
			assert.is_true(ToolUtil.startReadingGrace(Config, p, 2, true))
			assert.equals(315, p:GetAttribute("ReadingUntil"))
		end)

		it("lasts 2.5 s per line, at least 4 and at most 12", function()
			local Config, ToolUtil = loadConfig(), loadToolUtil()
			clock.now = 100
			local p = Instance.new("Player")
			assert.is_true(ToolUtil.startReadingGrace(Config, p, 1)) -- 4 s (min)
			assert.equals(104, p:GetAttribute("ReadingUntil"))
			local q = Instance.new("Player")
			ToolUtil.startReadingGrace(Config, q, 3) -- 7.5 s
			assert.equals(107.5, q:GetAttribute("ReadingUntil"))
			local r = Instance.new("Player")
			ToolUtil.startReadingGrace(Config, r, nil) -- a letter: the maximum
			assert.equals(112, r:GetAttribute("ReadingUntil"))
		end)

		it("refuses a second grace within READING_GRACE_COOLDOWN (20 s) and allows it after", function()
			local Config, ToolUtil = loadConfig(), loadToolUtil()
			local p = Instance.new("Player")
			clock.now = 0.5 -- os.clock starts near 0: the first grace must still be granted
			assert.is_true(ToolUtil.startReadingGrace(Config, p, 2))
			clock.now = 10
			assert.is_false(ToolUtil.startReadingGrace(Config, p, 2))
			clock.now = 21
			assert.is_true(ToolUtil.startReadingGrace(Config, p, 2))
		end)

		it("is in force until ReadingUntil, and ends early with endReadingGrace", function()
			local Config, ToolUtil = loadConfig(), loadToolUtil()
			local p = Instance.new("Player")
			assert.is_false(ToolUtil.inReadingGrace(p))
			clock.now = 0
			ToolUtil.startReadingGrace(Config, p, 2)
			clock.now = 4.9
			assert.is_true(ToolUtil.inReadingGrace(p))
			clock.now = 5.1
			assert.is_false(ToolUtil.inReadingGrace(p))
			clock.now = 30
			ToolUtil.startReadingGrace(Config, p, 2)
			ToolUtil.endReadingGrace(p)
			assert.is_false(ToolUtil.inReadingGrace(p))
		end)
	end)

	describe("notify", function()
		it("sends the text to that one player through the Notify event", function()
			local ToolUtil = loadToolUtil()
			local sent = {}
			local re = {
				Notify = {
					FireClient = function(_self, player, text)
						table.insert(sent, { player = player, text = text })
					end,
				},
			}
			local player = makePlayer()
			ToolUtil.notify(re, player, "hello")
			assert.equals(1, #sent)
			assert.equals(player, sent[1].player)
			assert.equals("hello", sent[1].text)
		end)

		it("does nothing when no RemoteEvents table was injected", function()
			local ToolUtil = loadToolUtil()
			assert.has_no.errors(function()
				ToolUtil.notify(nil, makePlayer(), "hello")
			end)
		end)
	end)

	describe("dropFoodTool", function()
		-- The mock runs task.delay immediately; hold the despawn timer
		local function drop(ToolUtil, Config, tool, position)
			local realDelay = task.delay
			task.delay = function() end
			local ran, ok = pcall(ToolUtil.dropFoodTool, Config, nil, tool, position)
			task.delay = realDelay
			assert(ran, ok)
			return ok
		end

		it("keeps the price data and removes the tool", function()
			resetWorkspace()
			local Config, ToolUtil = loadConfig(), loadToolUtil()
			local foodType = Config.FOOD_TYPES[1]
			local owner = makePlayer()
			local tool = ToolUtil.makeFoodTool(foodType, { currentPrice = 99, storedAtLevel = 2, multiplied = true })
			tool.Parent = owner.Backpack

			assert.is_true(drop(ToolUtil, Config, tool, Vector3.new(1, 2, 3)))
			assert.is_nil(tool.Parent)
			local dropped = workspace:FindFirstChild(foodType.name .. "_Dropped")
			assert.not_nil(dropped)

			local picker = makePlayer()
			dropped:FindFirstChildOfClass("ProximityPrompt").Triggered:_fire(picker)
			local handle = picker.Backpack:GetChildren()[1]:FindFirstChild("Handle")
			assert.equals(99, handle:GetAttribute("CurrentSellPrice"))
			assert.equals(2, handle:GetAttribute("StoredAtLevel"))
			assert.is_true(handle:GetAttribute("Multiplied"))
		end)

		it("refuses a tool of an unknown food type and keeps it", function()
			resetWorkspace()
			local Config, ToolUtil = loadConfig(), loadToolUtil()
			local owner = makePlayer()
			local tool = makeTaggedTool("Mystery Meat", "IsFood")
			tool.Parent = owner.Backpack
			assert.is_false(drop(ToolUtil, Config, tool, Vector3.new(0, 0, 0)))
			assert.equals(owner.Backpack, tool.Parent)
		end)
	end)

	describe("spawnFoodPickup", function()
		local function findPrompt(part)
			for _, c in ipairs(part._children) do
				if c.ClassName == "ProximityPrompt" then
					return c
				end
			end
			return nil
		end

		local function spawnPickup(ToolUtil, Config, overrides)
			resetWorkspace()
			local opts = {
				foodType = Config.FOOD_TYPES[1],
				position = Vector3.new(0, 5, 0),
				name = "Pizza_Dropped",
				actionText = "Pick Up",
				objectText = "Pizza",
				toolOpts = { currentPrice = 77, storedAtLevel = 3, multiplied = true },
				lifetime = 60,
				maxCarried = 2,
			}
			for k, v in pairs(overrides or {}) do
				opts[k] = v
			end
			-- The mock runs task.delay immediately; hold the despawn timer instead
			local realDelay = task.delay
			task.delay = function() end
			local part = ToolUtil.spawnFoodPickup(opts)
			task.delay = realDelay
			return part
		end

		it("gives the first player a food tool that keeps the price metadata", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local part = spawnPickup(ToolUtil, Config)
			assert.equals(workspace, part.Parent)
			assert.is_false(part.Anchored)

			local player = makePlayer()
			local prompt = findPrompt(part)
			prompt.Triggered._fire(prompt.Triggered, player)

			local tools = ToolUtil.getFoodTools(player)
			assert.equals(1, #tools)
			local data = ToolUtil.readFoodData(tools[1])
			assert.equals(77, data.price)
			assert.equals(3, data.stored)
			assert.is_true(data.multiplied)
			assert.is_nil(part.Parent)
		end)

		it("pays out only once when two players trigger it", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local part = spawnPickup(ToolUtil, Config)
			local prompt = findPrompt(part)
			local a, b = makePlayer(), makePlayer()
			prompt.Triggered._fire(prompt.Triggered, a)
			prompt.Triggered._fire(prompt.Triggered, b)
			assert.equals(1, ToolUtil.countFood(a))
			assert.equals(0, ToolUtil.countFood(b))
		end)

		it("refuses a player at the carry limit, tells them, and stays on the ground", function()
			local Config = loadConfig()
			local ToolUtil = loadToolUtil()
			local notes = {}
			local re = {
				Notify = {
					FireClient = function(_self, _player, text)
						table.insert(notes, text)
					end,
				},
			}
			local part = spawnPickup(ToolUtil, Config, { maxCarried = 1, remoteEvents = re })
			local player = makePlayer()
			ToolUtil.makeFoodTool(Config.FOOD_TYPES[2]).Parent = player.Backpack

			local prompt = findPrompt(part)
			prompt.Triggered._fire(prompt.Triggered, player)

			assert.equals(1, ToolUtil.countFood(player))
			assert.equals(workspace, part.Parent)
			assert.equals(1, #notes)
		end)
	end)
end)
