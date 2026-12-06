-- HunterAI_spec.lua
-- Tests for HunterAI.lua guard lifecycle.

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function loadHunterAI()
	resetServices()
	resetWorkspace()
	_G._mockSharedFolder._children = {}
	package.loaded["src.shared.RemoteEvents"] = nil
	package.loaded["src.server.modules.HunterAI"] = nil
	local RemoteEvents = require("src.shared.RemoteEvents")
	local Config = loadConfig()
	local HunterAI = require("src.server.modules.HunterAI")
	HunterAI.init(RemoteEvents, Config, nil)
	return HunterAI, Config
end

local function guardsInWorkspace()
	local guards = {}
	for _, c in ipairs(workspace._children) do
		if c.ClassName == "Model" and string.sub(c.Name, 1, 6) == "Guard_" then
			table.insert(guards, c)
		end
	end
	return guards
end

-- task.spawn is a no-op in the mock: capture each guard's controller loop
local function spawnGuardsWithLoops(HunterAI)
	local loops = {}
	local realSpawn = task.spawn
	task.spawn = function(fn)
		table.insert(loops, fn)
	end
	HunterAI.spawnAll()
	task.spawn = realSpawn
	return loops
end

-- Runs one pass of a guard loop (stops at its second task.wait)
local STOP = {}
local function tickGuard(loop)
	local realWait = task.wait
	local calls = 0
	task.wait = function()
		calls = calls + 1
		if calls > 1 then
			error(STOP)
		end
	end
	local ok, err = pcall(loop)
	task.wait = realWait
	assert.is_false(ok)
	assert.equals(STOP, err)
end

-- A thief carrying one food item, standing at position
local function makeThief(position)
	local player = Instance.new("Player")
	player.UserId = 42
	player.Backpack = Instance.new("Backpack")
	local character = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Position = position
	hrp.Parent = character
	Instance.new("Humanoid").Parent = character
	player.Character = character
	local food = Instance.new("Tool")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle:SetAttribute("IsFood", true)
	handle.Parent = food
	food.Parent = player.Backpack
	local Players = game:GetService("Players")
	player.Parent = Players
	table.insert(Players._playerList, player)
	Players:_registerCharacter(player, character)
	return player, food
end

-- Guards 1 and 2 (of 3) chase a thief standing next to guard 1
local function twoGuardsChasing()
	local HunterAI, Config = loadHunterAI()
	local loops = spawnGuardsWithLoops(HunterAI)
	local guards = guardsInWorkspace()
	local first = guards[1].PrimaryPart.Position
	local thief, food = makeThief(first + Vector3.new(3, 0, 0))
	local RemoteEvents = require("src.shared.RemoteEvents")
	RemoteEvents.FoodStolenServer:Fire(thief, Vector3.new(-30, first.Y, 0))
	return Config, loops, guards, thief, food
end

describe("HunterAI", function()
	describe("catching", function()
		it("a catch ends the chase of every guard chasing that player", function()
			local Config, loops, guards, _, food = twoGuardsChasing()
			tickGuard(loops[1])
			assert.is_nil(food.Parent, "guard 1 caught the thief")
			tickGuard(loops[2])
			assert.equals(Config.GUARD_PATROL_SPEED, guards[2]:FindFirstChildOfClass("Humanoid").WalkSpeed)
		end)

		it("does not catch through a wall", function()
			local _, loops, _, _, food = twoGuardsChasing()
			workspace._raycastResult = { Instance = Instance.new("Part") }
			tickGuard(loops[1])
			assert.not_nil(food.Parent)
		end)

		it("does not catch a player who is reading", function()
			local Config, loops, _, thief, food = twoGuardsChasing()
			require("src.server.modules.ToolUtil").startReadingGrace(Config, thief, 2)
			tickGuard(loops[1])
			assert.not_nil(food.Parent)
		end)
	end)

	it("names every guard in Strings; English shows the model's own name", function()
		local Locale = require("src.shared.Locale")
		local HunterAI = loadHunterAI()
		assert.is_true(#HunterAI.GUARD_NAMES > 0)
		for _, name in ipairs(HunterAI.GUARD_NAMES) do
			assert.is_true(Locale.has(Locale.npcKey(name)), name)
		end
		HunterAI.spawnAll()
		for _, guard in ipairs(guardsInWorkspace()) do
			local humanoid = guard:FindFirstChildOfClass("Humanoid")
			assert.equals("", humanoid.DisplayName, guard.Name)
			assert.is_string(humanoid:GetAttribute("NameKey"), guard.Name)
		end
	end)

	it("spawns GUARD_COUNT guards", function()
		local HunterAI, Config = loadHunterAI()
		HunterAI.spawnAll()
		assert.equals(Config.GUARD_COUNT, #guardsInWorkspace())
	end)

	it("removes a defeated guard's body and respawns a new guard", function()
		local HunterAI, Config = loadHunterAI()
		HunterAI.spawnAll()
		local guard = guardsInWorkspace()[1]

		guard:FindFirstChildOfClass("Humanoid").Died:_fire()

		assert.is_nil(guard.Parent)
		local guards = guardsInWorkspace()
		assert.equals(Config.GUARD_COUNT, #guards)
		for _, g in ipairs(guards) do
			assert.are_not.equals(guard, g)
		end
	end)
end)
