-- FlyingCarpet_spec.lua
-- Tests for FlyingCarpet.lua carpet granting and night-carpet ownership.

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function loadFlyingCarpet()
	resetServices()
	resetWorkspace()
	_G._mockSharedFolder._children = {}
	package.loaded["src.shared.RemoteEvents"] = nil
	package.loaded["src.server.modules.FlyingCarpet"] = nil
	local RemoteEvents = require("src.shared.RemoteEvents")
	local FlyingCarpet = require("src.server.modules.FlyingCarpet")
	FlyingCarpet.init(RemoteEvents, loadConfig())
	game:GetService("Lighting").ClockTime = 22 -- night
	return FlyingCarpet
end

local function makePlayer(userId)
	local player = Instance.new("Player")
	player.UserId = userId
	player.Backpack = Instance.new("Backpack")
	player.Character = Instance.new("Model")
	player.Parent = game:GetService("Players")
	return player
end

local function findCarpetTool(container)
	for _, item in ipairs(container:GetChildren()) do
		if item.ClassName == "Tool" and item.Name == "FlyingCarpet" then
			return item
		end
	end
	return nil
end

describe("FlyingCarpet", function()
	it("gives at most one carpet per player", function()
		local FlyingCarpet = loadFlyingCarpet()
		local player = makePlayer(1)
		assert.is_true(FlyingCarpet.giveCarpet(player, false))
		assert.is_false(FlyingCarpet.giveCarpet(player, false))
	end)

	it("only one player can hold the night carpet", function()
		local FlyingCarpet = loadFlyingCarpet()
		assert.is_true(FlyingCarpet.giveCarpet(makePlayer(1), true))
		assert.is_false(FlyingCarpet.giveCarpet(makePlayer(2), true))
	end)

	it("frees the night carpet when its owner's character is removed (death)", function()
		local FlyingCarpet = loadFlyingCarpet()
		local owner = makePlayer(1)
		FlyingCarpet.giveCarpet(owner, true)
		local tool = findCarpetTool(owner.Backpack)
		-- Equipped at death: the tool sits in the old character, which is not
		-- always destroyed, so the tool's Destroying event can't be relied on
		tool.Parent = owner.Character

		owner.CharacterRemoving:_fire(owner.Character)

		assert.is_nil(tool.Parent)
		assert.is_true(FlyingCarpet.giveCarpet(makePlayer(2), true))
	end)
end)
