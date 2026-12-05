-- ChestSystem_spec.lua
-- Tests for ChestSystem.lua server-validated weapon shots.

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function loadChestSystem()
	resetServices()
	resetWorkspace()
	_G._mockSharedFolder._children = {}
	package.loaded["src.shared.RemoteEvents"] = nil
	package.loaded["src.server.modules.ChestSystem"] = nil
	local RemoteEvents = require("src.shared.RemoteEvents")
	local ChestSystem = require("src.server.modules.ChestSystem")
	ChestSystem.init(RemoteEvents, loadConfig(), {})
	return RemoteEvents
end

-- Shooter holding (equipped) a tool named toolName, tagged IsWeapon when tagged
local function makeShooter(toolName, tagged)
	local player = Instance.new("Player")
	player.UserId = 7
	local character = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Parent = character
	local tool = Instance.new("Tool")
	tool.Name = toolName
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	if tagged then
		handle:SetAttribute("IsWeapon", true)
	end
	handle.Parent = tool
	tool.Parent = character
	player.Character = character
	return player
end

-- A guard in the line of fire; returns its Humanoid
local function guardInLineOfFire()
	local guard = Instance.new("Model")
	guard.Name = "Guard_Test"
	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = guard
	local body = Instance.new("Part")
	body.Parent = guard
	guard.Parent = workspace
	workspace._raycastResult = { Instance = body }
	return humanoid
end

local function shoot(RemoteEvents, player, toolName)
	local ev = RemoteEvents.ShootWeapon.OnServerEvent
	ev._fire(ev, player, toolName, Vector3.new(0, 0, -1))
end

describe("ChestSystem weapon shots", function()
	it("a tagged Pistol damages a guard in the line of fire", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = guardInLineOfFire()
		shoot(RemoteEvents, makeShooter("Pistol", true), "Pistol")
		assert.equals(85, humanoid.Health)
	end)

	it("ignores a tool named Pistol that is not tagged IsWeapon", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = guardInLineOfFire()
		shoot(RemoteEvents, makeShooter("Pistol", false), "Pistol")
		assert.equals(100, humanoid.Health)
	end)
end)
