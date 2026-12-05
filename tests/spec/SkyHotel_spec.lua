-- SkyHotel_spec.lua
-- Tests for SkyHotel.lua healing food prompts.

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function buildSkyHotel()
	resetServices()
	resetWorkspace()
	_G._mockSharedFolder._children = {}
	package.loaded["src.shared.RemoteEvents"] = nil
	package.loaded["src.server.modules.SkyHotel"] = nil
	local RemoteEvents = require("src.shared.RemoteEvents")
	local Config = loadConfig()
	local SkyHotel = require("src.server.modules.SkyHotel")
	SkyHotel.init(Config, {}, {}, RemoteEvents)
	SkyHotel.build()
	return Config
end

local function findHealingPrompt()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d.ClassName == "Part" and string.sub(d.Name, 1, 12) == "HealingFood_" then
			return d:FindFirstChildOfClass("ProximityPrompt")
		end
	end
	return nil
end

local function makeHurtPlayer(health)
	local player = Instance.new("Player")
	local character = Instance.new("Model")
	local humanoid = Instance.new("Humanoid")
	humanoid.Health = health
	humanoid.Parent = character
	player.Character = character
	return player, humanoid
end

describe("SkyHotel healing food", function()
	it("heals only once when two players eat it in the same frame", function()
		local Config = buildSkyHotel()
		local prompt = findHealingPrompt()
		assert.not_nil(prompt)
		local a, humA = makeHurtPlayer(10)
		local b, humB = makeHurtPlayer(10)

		-- Hold the respawn timer (the mock runs task.delay immediately)
		local realDelay = task.delay
		task.delay = function() end
		prompt.Triggered._fire(prompt.Triggered, a)
		prompt.Triggered._fire(prompt.Triggered, b)
		task.delay = realDelay

		local healed = (humA.Health - 10) + (humB.Health - 10)
		assert.is_true(healed > 0)
		assert.is_true(healed <= Config.SKY_HOTEL_FOOD_HEAL[#Config.SKY_HOTEL_FOOD_HEAL])
		assert.equals(10, humB.Health)
	end)
end)
