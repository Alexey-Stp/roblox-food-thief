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

-- Shooter holding (equipped) a gun with WeaponId weaponId, tagged IsWeapon
-- when tagged. Its Name is weaponId unless name is given (a client shows a
-- translated name)
local function makeShooter(weaponId, tagged, position, name)
	local player = Instance.new("Player")
	player.UserId = 7
	local character = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Position = position or Vector3.new(0, 5, 0)
	hrp.Parent = character
	local tool = Instance.new("Tool")
	tool.Name = name or weaponId
	tool:SetAttribute("WeaponId", weaponId)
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

-- Another player in the line of fire at position; returns their Humanoid
local function playerInLineOfFire(position)
	local victim = Instance.new("Player")
	victim.UserId = 8
	local character = Instance.new("Model")
	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = character
	local body = Instance.new("Part")
	body.Name = "HumanoidRootPart" -- real characters always have one; pvpAllowed checks it
	body.Position = position
	body.Parent = character
	character.Parent = workspace
	victim.Character = character
	game:GetService("Players"):_registerCharacter(victim, character)
	workspace._raycastResult = { Instance = body, Position = position }
	return humanoid
end

local function shoot(RemoteEvents, player, toolName)
	local ev = RemoteEvents.ShootWeapon.OnServerEvent
	ev._fire(ev, player, toolName, Vector3.new(0, 0, -1))
end

-- A creature in the line of fire; returns its model and Humanoid
local function creatureInLineOfFire()
	local model = Instance.new("Model")
	model.Name = "Growler"
	model:SetAttribute("IsCreature", true)
	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = model
	local body = Instance.new("Part")
	body.Parent = model
	model.Parent = workspace
	workspace._raycastResult = { Instance = body }
	return model, humanoid
end

describe("ChestSystem weapon shots", function()
	it("a gun hit on a creature counts but never staggers", function()
		local RemoteEvents = loadChestSystem()
		local shooter = makeShooter("Pistol", true)
		local model, humanoid = creatureInLineOfFire()
		shoot(RemoteEvents, shooter, "Pistol")
		assert.is_true(humanoid.Health < 100)
		assert.equals(shooter, model:FindFirstChild("Hitter").Value)
		assert.is_nil(model:GetAttribute("StaggerAt"))
	end)

	it("a tagged Pistol damages a guard in the line of fire", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = guardInLineOfFire()
		shoot(RemoteEvents, makeShooter("Pistol", true), "Pistol")
		assert.equals(85, humanoid.Health)
	end)

	it("identifies the gun by WeaponId, whatever its name", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = guardInLineOfFire()
		shoot(RemoteEvents, makeShooter("Pistol", true, nil, "Пистолет"), "Pistol")
		assert.equals(85, humanoid.Health)
	end)

	it("ignores a shot whose id is not the equipped gun's WeaponId", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = guardInLineOfFire()
		shoot(RemoteEvents, makeShooter("Pistol", true, nil, "Rifle"), "Rifle")
		assert.equals(100, humanoid.Health)
	end)

	it("ignores a tool named Pistol that is not tagged IsWeapon", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = guardInLineOfFire()
		shoot(RemoteEvents, makeShooter("Pistol", false), "Pistol")
		assert.equals(100, humanoid.Health)
	end)

	it("hits another player on the ground", function()
		local RemoteEvents = loadChestSystem()
		local humanoid = playerInLineOfFire(Vector3.new(0, 5, -20))
		shoot(RemoteEvents, makeShooter("Pistol", true), "Pistol")
		assert.equals(85, humanoid.Health)
	end)

	it("never hurts a player in the Sky Castle", function()
		local RemoteEvents = loadChestSystem()
		local inside = playerInLineOfFire(Vector3.new(0, 305, 200))
		shoot(RemoteEvents, makeShooter("Pistol", true), "Pistol")
		assert.equals(100, inside.Health)
	end)

	it("never lets a player in the Sky Castle shoot another player", function()
		local RemoteEvents = loadChestSystem()
		local below = playerInLineOfFire(Vector3.new(0, 250, 200))
		shoot(RemoteEvents, makeShooter("Pistol", true, Vector3.new(0, 305, 200)), "Pistol")
		assert.equals(100, below.Health)
	end)
end)

describe("ChestSystem loot", function()
	-- Opens the first chest with math.random() returning roll (0..1 of the
	-- loot weights: HealingFood 50, Pistol 25, Rifle 20, MagicCarpet 5)
	local function openChestWithRoll(roll)
		loadChestSystem()
		package.loaded["src.server.modules.ChestSystem"].spawnAll()
		local prompt
		for _, child in ipairs(workspace:GetChildren()) do
			if child.Name == "LootChest" and not prompt then
				for _, d in ipairs(child:GetDescendants()) do
					if d.ClassName == "ProximityPrompt" then
						prompt = d
					end
				end
			end
		end
		assert.is_not_nil(prompt, "a chest prompt")

		local player = Instance.new("Player")
		player.UserId = 7
		player.Backpack = Instance.new("Backpack")
		local character = Instance.new("Model")
		local humanoid = Instance.new("Humanoid")
		humanoid.Parent = character
		player.Character = character

		local realRandom = math.random
		math.random = function(...)
			if select("#", ...) == 0 then
				return roll
			end
			return realRandom(...)
		end
		local ok, err = pcall(function()
			prompt.Triggered:_fire(player)
		end)
		math.random = realRandom
		assert(ok, err)
		return player.Backpack:GetChildren()[1]
	end

	it("a chest's pistol and rifle show their pictures", function()
		local icons = loadConfig().TOOL_ICONS
		local pistol = openChestWithRoll(0.6)
		assert.equals("Pistol", pistol:GetAttribute("WeaponId"))
		assert.equals(icons.Pistol, pistol.TextureId)
		local rifle = openChestWithRoll(0.85)
		assert.equals("Rifle", rifle:GetAttribute("WeaponId"))
		assert.equals(icons.Rifle, rifle.TextureId)
	end)
end)
