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

describe("HunterAI", function()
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
