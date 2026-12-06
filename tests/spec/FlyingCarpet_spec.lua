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
		local handle = item.ClassName == "Tool" and item:FindFirstChild("Handle")
		if handle and handle:GetAttribute("IsCarpet") then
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

	describe("flight validation", function()
		-- A player holding a carpet, with a HumanoidRootPart at pos
		local function carpetRider(FlyingCarpet, userId, pos)
			local player = makePlayer(userId)
			FlyingCarpet.giveCarpet(player, false)
			findCarpetTool(player.Backpack).Parent = player.Character
			local hrp = Instance.new("Part")
			hrp.Name = "HumanoidRootPart"
			hrp.Position = pos
			hrp.Parent = player.Character
			return player, hrp
		end

		it("pulls a carpet rider back when they climb past the height cap", function()
			local FlyingCarpet = loadFlyingCarpet()
			local player, hrp = carpetRider(FlyingCarpet, 1, Vector3.new(0, 100, 0))
			FlyingCarpet.validatePlayer(player, 10)
			hrp.Position = Vector3.new(0, 300, 0)
			FlyingCarpet.validatePlayer(player, 11)

			assert.not_nil(rawget(hrp, "CFrame"), "snapped back down")
		end)

		it("leaves a carpet holder riding a lift alone", function()
			local FlyingCarpet = loadFlyingCarpet()
			local player, hrp = carpetRider(FlyingCarpet, 1, Vector3.new(0, 1, 330))
			player:SetAttribute("RidingLift", true)
			FlyingCarpet.validatePlayer(player, 10)
			hrp.Position = Vector3.new(0, 302, 330)
			FlyingCarpet.validatePlayer(player, 11)

			assert.is_nil(rawget(hrp, "CFrame"), "never moved")
		end)

		it("starts a new baseline when the lift trip ends at the top", function()
			local FlyingCarpet = loadFlyingCarpet()
			local player, hrp = carpetRider(FlyingCarpet, 1, Vector3.new(0, 1, 330))
			FlyingCarpet.validatePlayer(player, 10) -- sampled on the ground
			player:SetAttribute("RidingLift", true)
			hrp.Position = Vector3.new(0, 150, 330)
			FlyingCarpet.validatePlayer(player, 11)
			hrp.Position = Vector3.new(0, 302, 330)
			player:SetAttribute("RidingLift", nil)
			FlyingCarpet.validatePlayer(player, 12)
			FlyingCarpet.validatePlayer(player, 13)

			assert.is_nil(rawget(hrp, "CFrame"), "the ride up is not a climb")
		end)
	end)

	it("the carpet and the night carpet show the carpet's picture", function()
		local FlyingCarpet = loadFlyingCarpet()
		local icon = loadConfig().TOOL_ICONS.Carpet
		local day, night = makePlayer(1), makePlayer(2)
		FlyingCarpet.giveCarpet(day, false)
		FlyingCarpet.giveCarpet(night, true)
		assert.equals(icon, findCarpetTool(day.Backpack).TextureId)
		assert.equals(icon, findCarpetTool(night.Backpack).TextureId)
	end)
end)
