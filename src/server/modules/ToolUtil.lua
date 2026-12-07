-- ToolUtil.lua
-- Shared helpers for tool classification, food-tool construction, world
-- food pickups, per-player toasts and server-initiated teleports.
-- Stateless — safe to require from any module.
--
-- Every tool is identified POSITIVELY by a handle attribute:
-- IsFood, IsBat, IsCarpet or IsWeapon. Never classify a tool by its name or
-- by "is not a bat / carpet" — weapons and future tools would be misread.

local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))
local LocaleStamp = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LocaleStamp"))

local ToolUtil = {}

-- -------------------------------------------------------------------------
-- Classification
-- -------------------------------------------------------------------------

local function handleAttr(item, attr)
	if not item or type(item) ~= "table" and typeof(item) ~= "Instance" then
		return nil
	end
	if not item:IsA("Tool") then
		return nil
	end
	local h = item:FindFirstChild("Handle")
	return h and h:GetAttribute(attr)
end

function ToolUtil.isFood(item)
	return handleAttr(item, "IsFood") == true
end

function ToolUtil.isCarpet(item)
	return handleAttr(item, "IsCarpet") == true
end

function ToolUtil.isBat(item)
	return handleAttr(item, "IsBat") == true
end

function ToolUtil.isWeapon(item)
	return handleAttr(item, "IsWeapon") == true
end

-- Every food tool the player holds: equipped first, then backpack.
function ToolUtil.getFoodTools(player)
	local result = {}
	local char = player.Character
	if char then
		for _, item in ipairs(char:GetChildren()) do
			if ToolUtil.isFood(item) then
				table.insert(result, item)
			end
		end
	end
	local backpack = player.Backpack
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if ToolUtil.isFood(item) then
				table.insert(result, item)
			end
		end
	end
	return result
end

-- First food tool matching an optional predicate (equipped tool preferred).
function ToolUtil.findFoodTool(player, predicate)
	for _, tool in ipairs(ToolUtil.getFoodTools(player)) do
		if not predicate or predicate(tool) then
			return tool
		end
	end
	return nil
end

function ToolUtil.hasFood(player)
	return ToolUtil.findFoodTool(player) ~= nil
end

function ToolUtil.countFood(player)
	return #ToolUtil.getFoodTools(player)
end

-- How many more food tools the player may pick up under maxCarried
-- (Config.MAX_FOOD_CARRIED). Bats, carpets and weapons don't count.
function ToolUtil.freeFoodSlots(player, maxCarried)
	return math.max(0, maxCarried - ToolUtil.countFood(player))
end

function ToolUtil.hasRoomForFood(player, maxCarried)
	return ToolUtil.freeFoodSlots(player, maxCarried) > 0
end

-- Destroys every food tool the player holds; bats, carpets and weapons are kept.
function ToolUtil.confiscateFood(player)
	local tools = ToolUtil.getFoodTools(player)
	for _, tool in ipairs(tools) do
		tool:Destroy()
	end
	return #tools
end

function ToolUtil.hasCarpet(player)
	-- Explicit list: { nil, backpack } would stop ipairs before the backpack
	-- while the player has no character (between death and respawn)
	for _, container in ipairs({ player.Backpack or false, player.Character or false }) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if ToolUtil.isCarpet(item) then
					return true
				end
			end
		end
	end
	return false
end

-- -------------------------------------------------------------------------
-- Food tool construction
-- -------------------------------------------------------------------------

function ToolUtil.findFoodType(foodTypes, name)
	for _, ft in ipairs(foodTypes or {}) do
		if ft.name == name then
			return ft
		end
	end
	return nil
end

-- Food types that may appear on tables and in air drops. Gift-only types
-- (Christmas presents) are excluded but stay in Config.FOOD_TYPES so saved
-- inventories still load after the season.
function ToolUtil.spawnableFoodTypes(foodTypes)
	local result = {}
	for _, ft in ipairs(foodTypes or {}) do
		if not ft.giftOnly then
			table.insert(result, ft)
		end
	end
	return result
end

-- The gift-only food types (handed out by Christmas presents).
function ToolUtil.giftFoodTypes(foodTypes)
	local result = {}
	for _, ft in ipairs(foodTypes or {}) do
		if ft.giftOnly then
			table.insert(result, ft)
		end
	end
	return result
end

function ToolUtil.addFoodDecals(part, foodType)
	if foodType.texture then
		local d = Instance.new("Decal")
		d.Texture = foodType.texture
		d.Face = Enum.NormalId.Top
		d.Parent = part
	end
	if foodType.sideTexture then
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local d = Instance.new("Decal")
			d.Texture = foodType.sideTexture
			d.Face = face
			d.Parent = part
		end
	end
end

-- Builds a food Tool with all metadata attributes on its Handle.
-- opts (all optional):
--   currentPrice  — CurrentSellPrice (defaults to foodType.sellPrice)
--   storedAtLevel — fridge level the item was last stored at (default 0)
--   multiplied    — true for Food Multiplier output (cannot be re-multiplied)
function ToolUtil.makeFoodTool(foodType, opts)
	opts = opts or {}

	local tool = Instance.new("Tool")
	tool.RequiresHandle = true
	tool.TextureId = foodType.texture or "" -- the hotbar icon
	-- The English name on the server; each client shows it in its own language.
	-- Code identifies food by the handle's FoodId, never by this name. A slot
	-- with an icon hides the name, so the tip (shown on hover) names it too
	local nameKey = "food." .. foodType.name
	LocaleStamp.stampKeys(tool, { TextKey = nameKey, TipKey = nameKey })

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = foodType.size * 0.7
	handle.BrickColor = foodType.color
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	ToolUtil.addFoodDecals(handle, foodType)

	handle:SetAttribute("IsFood", true)
	handle:SetAttribute("FoodId", foodType.name)
	handle:SetAttribute("BaseSellPrice", foodType.sellPrice)
	handle:SetAttribute("CurrentSellPrice", opts.currentPrice or foodType.sellPrice)
	handle:SetAttribute("Rarity", foodType.rarity or "Common")
	handle:SetAttribute("StoredAtLevel", opts.storedAtLevel or 0)
	handle:SetAttribute("Multiplied", opts.multiplied == true)

	handle.Parent = tool
	return tool
end

-- Reads a food tool's metadata into a plain table (for selling / saving / dropping).
function ToolUtil.readFoodData(tool)
	local h = tool:FindFirstChild("Handle")
	if not h then
		return nil
	end
	return {
		id = h:GetAttribute("FoodId") or tool.Name,
		basePrice = h:GetAttribute("BaseSellPrice"),
		price = h:GetAttribute("CurrentSellPrice"),
		stored = h:GetAttribute("StoredAtLevel") or 0,
		multiplied = h:GetAttribute("Multiplied") == true,
	}
end

-- Fridge pricing: always computed from the base price, so bonuses never compound.
--   floor(basePrice × (1 + bonusPerLevel × level))
function ToolUtil.fridgePrice(basePrice, level, bonusPerLevel)
	return math.floor(basePrice * (1 + bonusPerLevel * level))
end

-- -------------------------------------------------------------------------
-- World food pickups (dropped food, air drops)
-- -------------------------------------------------------------------------

-- Spawns an unanchored, server-owned food Part with a pickup prompt. The first
-- player with room receives ToolUtil.makeFoodTool(foodType, toolOpts); a
-- player at the carry limit is told so and the food stays.
-- opts: foodType, position, name, actionKey, objectKey, params (the prompt's
--       Strings keys and params, see LocaleStamp.stampPrompt), lifetime (seconds),
--       maxCarried, size (default foodType.size), toolOpts, remoteEvents
function ToolUtil.spawnFoodPickup(opts)
	local foodType = opts.foodType

	local part = Instance.new("Part")
	part.Name = opts.name
	part.Size = opts.size or foodType.size
	part.BrickColor = foodType.color
	part.Material = Enum.Material.SmoothPlastic
	part.Position = opts.position
	part.Anchored = false
	part.CanCollide = true
	ToolUtil.addFoodDecals(part, foodType)
	part.Parent = workspace
	ToolUtil.claimNetworkOwnership(part)

	local pp = Instance.new("ProximityPrompt")
	LocaleStamp.stampPrompt(pp, opts.actionKey, opts.objectKey, opts.params)
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = 8
	pp.Parent = part

	-- Two players can trigger in the same frame: only the first one gets it
	local taken = false
	pp.Triggered:Connect(function(player)
		if taken or not part.Parent then
			return
		end
		if not ToolUtil.hasRoomForFood(player, opts.maxCarried) then
			ToolUtil.notify(opts.remoteEvents, player, "notify.hands_full")
			return
		end
		taken = true

		ToolUtil.makeFoodTool(foodType, opts.toolOpts).Parent = player.Backpack
		part:Destroy()
	end)

	-- Safety despawn so food doesn't litter the map forever
	task.delay(opts.lifetime, function()
		if part.Parent then
			part:Destroy()
		end
	end)
	return part
end

-- Turns a carried food tool into a pickup at position, keeping its price data
-- (DropFood, creature hits). Destroys the tool on success; returns false and
-- leaves the tool alone if it has no Handle or its food type is unknown.
function ToolUtil.dropFoodTool(config, remoteEvents, tool, position)
	local handle = tool:FindFirstChild("Handle")
	local data = ToolUtil.readFoodData(tool)
	local foodType = data and ToolUtil.findFoodType(config.FOOD_TYPES, data.id)
	if not handle or not foodType then
		return false
	end

	ToolUtil.spawnFoodPickup({
		foodType = foodType,
		position = position,
		size = handle.Size,
		name = foodType.name .. "_Dropped",
		actionKey = "prompt.pick_up",
		objectKey = "food." .. foodType.name,
		toolOpts = { currentPrice = data.price, storedAtLevel = data.stored, multiplied = data.multiplied },
		lifetime = config.DROPPED_FOOD_LIFETIME,
		maxCarried = config.MAX_FOOD_CARRIED,
		remoteEvents = remoteEvents,
	})
	tool:Destroy()
	return true
end

-- -------------------------------------------------------------------------
-- Player feedback
-- -------------------------------------------------------------------------

-- Per-player toast (shown by Hud). A ProximityPrompt's text is shared by
-- everyone, so this is the only way to give one player text feedback.
-- key is a Strings key (or a "story." path) and params its template params;
-- the toast is sent already translated into the player's language.
-- remoteEvents may be nil in specs that don't inject it.
function ToolUtil.notify(remoteEvents, player, key, params)
	local event = remoteEvents and remoteEvents.Notify
	if event then
		event:FireClient(player, Locale.t(Locale.of(player), key, params))
	end
end

-- Fires a server → client event at one player. ShowDialogue and ShowLetter
-- start the reading grace first, so creatures and guards leave every reader
-- alone without each sender remembering to. remoteEvents may be nil in specs.
function ToolUtil.fireClient(config, remoteEvents, eventName, player, ...)
	if eventName == "ShowDialogue" then
		local payload = ...
		ToolUtil.startReadingGrace(config, player, #payload.lines)
	elseif eventName == "ShowLetter" then
		ToolUtil.startReadingGrace(config, player, nil)
	end
	local event = remoteEvents and remoteEvents[eventName]
	if event then
		event:FireClient(player, ...)
	end
end

-- Nil-safe os.clock debounce for repeating interactions. stamps is the
-- caller's table and key is usually player.UserId. While the window runs it
-- returns true and the seconds left; otherwise it records now and returns
-- false. The first use is never blocked, even when os.clock is near 0.
function ToolUtil.onCooldown(stamps, key, seconds)
	local now = os.clock()
	local last = stamps[key]
	if last and now - last < seconds then
		return true, seconds - (now - last)
	end
	stamps[key] = now
	return false
end

-- Reports quest progress (QuestSystem listens on the QuestEvent bus).
-- kind / id name what happened, e.g. ("sell"), ("visit", "sky_castle"),
-- ("defeated", "wolf"). remoteEvents may be nil or hand-built in specs.
function ToolUtil.questEvent(remoteEvents, player, kind, id)
	local event = remoteEvents and remoteEvents.QuestEvent
	if event then
		event:Fire(player, kind, id)
	end
end

-- -------------------------------------------------------------------------
-- Reading grace: while a dialogue or letter is open, creatures and guards
-- leave the player alone (NpcUtil.canBeAttacked, HunterAI). The server sets
-- a fixed time, so a client can't keep itself immune.
-- -------------------------------------------------------------------------

-- Starts a grace of READING_GRACE_PER_LINE seconds per line, between
-- READING_GRACE_MIN and READING_GRACE_MAX (lineCount nil = a letter = the
-- maximum). At most one grace per READING_GRACE_COOLDOWN seconds per player,
-- unless oneOff (a dialogue that can't be repeated). Returns true when granted.
function ToolUtil.startReadingGrace(config, player, lineCount, oneOff)
	local now = os.clock()
	local last = player:GetAttribute("ReadingGraceAt")
	-- oneOff: a dialogue that can't be repeated (a quest step finishing) gets
	-- its grace even inside the cooldown, which only stops repeat farming
	if not oneOff and last and now - last < config.READING_GRACE_COOLDOWN then
		return false
	end
	local seconds = config.READING_GRACE_MAX
	if lineCount then
		seconds = math.max(
			config.READING_GRACE_MIN,
			math.min(config.READING_GRACE_MAX, lineCount * config.READING_GRACE_PER_LINE)
		)
	end
	player:SetAttribute("ReadingGraceAt", now)
	player:SetAttribute("ReadingUntil", now + seconds)
	return true
end

function ToolUtil.inReadingGrace(player)
	local untilTime = player:GetAttribute("ReadingUntil")
	return untilTime ~= nil and os.clock() < untilTime
end

-- Ends the grace at once (the player attacked an NPC)
function ToolUtil.endReadingGrace(player)
	player:SetAttribute("ReadingUntil", nil)
end

-- -------------------------------------------------------------------------
-- Server-initiated teleports
-- -------------------------------------------------------------------------

-- Moves a player's character and stamps "LastServerTeleport" so movement
-- validators (FlyingCarpet) reset their baseline instead of rubber-banding.
function ToolUtil.teleport(player, cframe)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	player:SetAttribute("LastServerTeleport", os.clock())
	hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	hrp.CFrame = cframe
	return true
end

-- True when position lies inside the axis-aligned box boxMin..boxMax (faces included)
function ToolUtil.insideBox(position, boxMin, boxMax)
	return position.X >= boxMin.X
		and position.X <= boxMax.X
		and position.Y >= boxMin.Y
		and position.Y <= boxMax.Y
		and position.Z >= boxMin.Z
		and position.Z <= boxMax.Z
end

-- True when position is inside Config.SKY_CASTLE_BOUNDS, where players can't
-- hurt each other (bat and guns still hit NPCs and crates there).
function ToolUtil.inSafeZone(config, position)
	local zone = config and config.SKY_CASTLE_BOUNDS
	if not zone or not position then
		return false
	end
	return ToolUtil.insideBox(position, zone.min, zone.max)
end

-- Whether a player weapon may hurt another player: PvP must be on, and
-- neither player may be in the Sky Castle. The victim's root is checked as
-- well as the point that was hit, because a limb can stick out of the zone;
-- a victim without a root is treated as protected.
function ToolUtil.pvpAllowed(config, attackerRoot, victimCharacter, hitPosition)
	if not config.PVP_ENABLED then
		return false
	end
	local victimRoot = victimCharacter and victimCharacter:FindFirstChild("HumanoidRootPart")
	if not victimRoot then
		return false
	end
	return not (
		ToolUtil.inSafeZone(config, attackerRoot.Position)
		or ToolUtil.inSafeZone(config, victimRoot.Position)
		or ToolUtil.inSafeZone(config, hitPosition)
	)
end

-- Gives server physics ownership of an unanchored assembly so clients
-- cannot move NPCs or loot. Safe to call on anchored parts (no-op).
function ToolUtil.claimNetworkOwnership(part)
	pcall(function()
		part:SetNetworkOwner(nil)
	end)
end

return ToolUtil
