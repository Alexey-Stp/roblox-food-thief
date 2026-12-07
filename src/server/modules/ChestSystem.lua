-- ChestSystem.lua
-- Spawns loot chests around the map.  Each chest has a ProximityPrompt (E key).
-- When opened, a weighted-random item is given to the player:
--   HealingFood (50%) — restores 50 HP immediately (no tool)
--   Pistol       (25%) — hitscan ranged weapon, 15 dmg, 60-stud range
--   Rifle        (20%) — hitscan ranged weapon, 30 dmg, 120-stud range
--   MagicCarpet   (5%) — rare; grants a carpet via FlyingCarpet.giveCarpet
--                         (falls back to HealingFood if the player has one)
-- Chests respawn CHEST_RESPAWN_TIME seconds after being opened.  Server validates all weapon shots
-- via the ShootWeapon RemoteEvent (fired by WeaponClient.client.lua).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ToolUtil = require(script.Parent.ToolUtil)
local LocaleStamp = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LocaleStamp"))
local NpcUtil = require(script.Parent.NpcUtil)

local ChestSystem = {}

local Config = nil
local RemoteEvents = nil
local FlyingCarpet = nil

-- Weighted loot table
local LOOT_TABLE = {
	{ name = "HealingFood", weight = 50 },
	{ name = "Pistol", weight = 25 },
	{ name = "Rifle", weight = 20 },
	{ name = "MagicCarpet", weight = 5 },
}

-- Pre-compute total weight
local TOTAL_WEIGHT = 0
for _, entry in ipairs(LOOT_TABLE) do
	TOTAL_WEIGHT = TOTAL_WEIGHT + entry.weight
end

-- Per-player weapon shot cooldowns  [UserId] = { Pistol = os.clock(), Rifle = os.clock() }
local weaponCooldowns = {}

local WEAPON_COOLDOWN = { Pistol = 1, Rifle = 2 }
local WEAPON_DAMAGE = { Pistol = 15, Rifle = 30 }
local WEAPON_RANGE = { Pistol = 60, Rifle = 120 }

-- -------------------------------------------------------------------------
-- Weighted random roll
-- -------------------------------------------------------------------------
local function rollLoot()
	local roll = math.random() * TOTAL_WEIGHT
	local cumulative = 0
	for _, entry in ipairs(LOOT_TABLE) do
		cumulative = cumulative + entry.weight
		if roll <= cumulative then
			return entry.name
		end
	end
	return LOOT_TABLE[1].name -- fallback
end

-- -------------------------------------------------------------------------
-- Tool builders
-- -------------------------------------------------------------------------
local function buildPistol()
	local tool = Instance.new("Tool")
	tool.RequiresHandle = true
	-- The id the client sends when firing: the Name is translated on each client
	tool:SetAttribute("WeaponId", "Pistol")
	tool.TextureId = Config.TOOL_ICONS.Pistol -- the hotbar icon
	LocaleStamp.stampKeys(tool, { TextKey = "tool.pistol", TipKey = "tool.pistol_tip" })

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 1, 0.8)
	handle.BrickColor = BrickColor.new("Dark stone grey")
	handle.Material = Enum.Material.Metal
	handle:SetAttribute("IsWeapon", true)
	handle.Parent = tool

	local barrel = Instance.new("Part")
	barrel.Name = "Barrel"
	barrel.Size = Vector3.new(0.2, 0.2, 1.2)
	barrel.BrickColor = BrickColor.new("Black")
	barrel.Material = Enum.Material.Metal
	barrel.CanCollide = false
	barrel.Position = handle.Position + Vector3.new(0, 0.2, -0.9)
	barrel.Parent = tool
	local bw = Instance.new("WeldConstraint")
	bw.Part0 = handle
	bw.Part1 = barrel
	bw.Parent = handle

	return tool
end

local function buildRifle()
	local tool = Instance.new("Tool")
	tool.RequiresHandle = true
	tool:SetAttribute("WeaponId", "Rifle")
	tool.TextureId = Config.TOOL_ICONS.Rifle -- the hotbar icon
	LocaleStamp.stampKeys(tool, { TextKey = "tool.rifle", TipKey = "tool.rifle_tip" })

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 1, 2.2)
	handle.BrickColor = BrickColor.new("Reddish brown")
	handle.Material = Enum.Material.Wood
	handle:SetAttribute("IsWeapon", true)
	handle.Parent = tool

	local barrel = Instance.new("Part")
	barrel.Name = "Barrel"
	barrel.Size = Vector3.new(0.2, 0.2, 1.8)
	barrel.BrickColor = BrickColor.new("Black")
	barrel.Material = Enum.Material.Metal
	barrel.CanCollide = false
	barrel.Position = handle.Position + Vector3.new(0, 0.3, -1.8)
	barrel.Parent = tool
	local bw = Instance.new("WeldConstraint")
	bw.Part0 = handle
	bw.Part1 = barrel
	bw.Parent = handle

	return tool
end

-- -------------------------------------------------------------------------
-- Give loot to player
-- -------------------------------------------------------------------------
local function giveLoot(player, lootName)
	local char = player.Character
	if not char then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")

	-- Carpet is rare and limited to one per player; otherwise heal instead
	if lootName == "MagicCarpet" then
		if FlyingCarpet.giveCarpet(player, false) then
			ToolUtil.notify(RemoteEvents, player, "notify.found_carpet")
			return
		end
		lootName = "HealingFood"
	end

	if lootName == "HealingFood" then
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = math.min(humanoid.Health + 50, humanoid.MaxHealth)
		end
		ToolUtil.notify(RemoteEvents, player, "notify.healing_food")
	elseif lootName == "Pistol" then
		local tool = buildPistol()
		tool.Parent = player.Backpack
	elseif lootName == "Rifle" then
		local tool = buildRifle()
		tool.Parent = player.Backpack
	end
end

-- -------------------------------------------------------------------------
-- Chest model
-- -------------------------------------------------------------------------
local function buildChest(pos)
	local model = Instance.new("Model")
	model.Name = "LootChest"
	model.Parent = workspace

	-- Base
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(3, 2, 2.5)
	body.Position = pos
	body.Anchored = true
	body.BrickColor = BrickColor.new("CGA brown")
	body.Material = Enum.Material.Wood
	body.Parent = model
	model.PrimaryPart = body

	-- Metal banding
	for _, yOff in ipairs({ 0.6, -0.6 }) do
		local band = Instance.new("Part")
		band.Size = Vector3.new(3.1, 0.2, 2.6)
		band.Position = pos + Vector3.new(0, yOff, 0)
		band.Anchored = true
		band.BrickColor = BrickColor.new("Dark stone grey")
		band.Material = Enum.Material.Metal
		band.CanCollide = false
		band.Parent = model
		local bw = Instance.new("WeldConstraint")
		bw.Part0 = body
		bw.Part1 = band
		bw.Parent = body
	end

	-- Lid
	local lid = Instance.new("Part")
	lid.Name = "Lid"
	lid.Size = Vector3.new(3, 0.4, 2.5)
	lid.Position = pos + Vector3.new(0, 1.2, 0)
	lid.Anchored = true
	lid.BrickColor = BrickColor.new("Bright yellow")
	lid.Material = Enum.Material.Wood
	lid.CanCollide = false
	lid.Parent = model
	local lw = Instance.new("WeldConstraint")
	lw.Part0 = body
	lw.Part1 = lid
	lw.Parent = body

	-- Glow
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 60)
	light.Range = 12
	light.Brightness = 1.5
	light.Parent = body

	-- ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	LocaleStamp.stampPrompt(pp, "prompt.open", "prompt.loot_chest")
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = 8
	pp.Parent = body

	return model, body, lid, pp
end

-- -------------------------------------------------------------------------
-- Spawn one chest with respawn logic
-- -------------------------------------------------------------------------
local function spawnChest(pos)
	local model, body, lid, pp = buildChest(pos)

	local opened = false
	pp.Triggered:Connect(function(player)
		-- Two players can trigger in the same frame: only the first one wins
		if opened then
			return
		end
		opened = true
		pp.Enabled = false

		-- Animate lid open
		TweenService:Create(lid, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = body.Position + Vector3.new(0, 2.2, -0.8),
		}):Play()

		-- Roll and give loot
		local lootName = rollLoot()
		giveLoot(player, lootName)

		-- Destroy after short delay, respawn after CHEST_RESPAWN_TIME
		task.delay(1.5, function()
			if model and model.Parent then
				model:Destroy()
			end
		end)
		task.delay(Config.CHEST_RESPAWN_TIME, function()
			spawnChest(pos)
		end)
	end)
end

-- -------------------------------------------------------------------------
-- Server-validated weapon shots
-- -------------------------------------------------------------------------
local function handleShot(player, weaponId, aimDir)
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end

	-- Confirm the player has that weapon equipped. The IsWeapon tag decides
	-- it is a weapon; its WeaponId selects the stats (WEAPON_DAMAGE, …). The
	-- tool's Name is translated on each client, so it never identifies a gun
	local equipped = char:FindFirstChildOfClass("Tool")
	if not ToolUtil.isWeapon(equipped) or equipped:GetAttribute("WeaponId") ~= weaponId then
		return
	end

	-- Cooldown check
	local now = os.clock()
	if not weaponCooldowns[player.UserId] then
		weaponCooldowns[player.UserId] = {}
	end
	local cd = WEAPON_COOLDOWN[weaponId] or 1
	local last = weaponCooldowns[player.UserId][weaponId]
	if last and now - last < cd then
		return
	end
	weaponCooldowns[player.UserId][weaponId] = now

	-- Validate aim direction (must be a unit-ish vector)
	if typeof(aimDir) ~= "Vector3" or aimDir.Magnitude < 0.1 then
		return
	end
	aimDir = aimDir.Unit

	local range = WEAPON_RANGE[weaponId] or 60
	local damage = WEAPON_DAMAGE[weaponId] or 15

	-- Raycast from HRP
	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = { char }
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local result = workspace:Raycast(hrp.Position, aimDir * range, rayParams)
	if not result then
		return
	end

	-- Accessories / tool parts are nested; resolve to the owning Model
	local hitChar = result.Instance:FindFirstAncestorOfClass("Model")
	if not hitChar then
		return
	end

	-- Try to damage a player
	local targetPlayer = Players:GetPlayerFromCharacter(hitChar)
	if targetPlayer then
		if targetPlayer ~= player and ToolUtil.pvpAllowed(Config, hrp, hitChar, result.Position) then
			local humanoid = hitChar:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				humanoid:TakeDamage(damage)
				RemoteEvents.HitFlash:FireClient(targetPlayer)
			end
		end
		return
	end

	-- Try to damage a Guard NPC or floor creature
	if hitChar.Name:sub(1, 6) == "Guard_" or hitChar:GetAttribute("IsCreature") == true then
		local humanoid = hitChar:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			-- Guns never stagger: ranged play can't lock a creature in place
			NpcUtil.damageNpc(Config, hitChar, player, damage, false)
		end
	end
end

-- -------------------------------------------------------------------------
-- Public API
-- -------------------------------------------------------------------------

function ChestSystem.init(remoteEvents, config, flyingCarpet)
	RemoteEvents = remoteEvents
	Config = config
	FlyingCarpet = flyingCarpet

	RemoteEvents.ShootWeapon.OnServerEvent:Connect(function(player, weaponId, aimDir)
		if weaponId == "Pistol" or weaponId == "Rifle" then
			handleShot(player, weaponId, aimDir)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		weaponCooldowns[player.UserId] = nil
	end)
end

function ChestSystem.spawnAll()
	-- 8 chest positions spread around the map exterior and base perimeter
	local positions = {
		Vector3.new(-230, 2, 0),
		Vector3.new(0, 2, -230),
		Vector3.new(230, 2, 0),
		Vector3.new(0, 2, 230),
		Vector3.new(-160, 2, -160),
		Vector3.new(160, 2, -160),
		Vector3.new(-160, 2, 160),
		Vector3.new(470, 2, 40), -- near safe base
	}
	for _, pos in ipairs(positions) do
		spawnChest(pos)
	end
end

return ChestSystem
