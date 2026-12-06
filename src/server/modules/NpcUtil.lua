-- NpcUtil.lua
-- Shared helpers for NPC controllers (EnemyAI creatures, HunterAI guards).
-- Stateless — safe to require from any module.

local ToolUtil = require(script.Parent.ToolUtil)

local NpcUtil = {}

-- Parts tagged with this are safe spots: no creature attacks near them. The
-- radius is the part's SafeRadius attribute, else Config.CREATURE_SAFE_RADIUS.
NpcUtil.SAFE_TAG = "CreatureSafe"

-- Seconds a defeated NPC's body stays before it is removed
local BODY_REMOVE_DELAY = 3

-- True when the position is inside the hotel: its X/Z footprint, from just
-- below the ground floor to just above the roof (so not the Sky Castle).
function NpcUtil.insideHotelFootprint(config, position)
	local center = config.HOTEL_CENTER
	return math.abs(position.X - center.X) < config.HOTEL_SIZE.X / 2
		and math.abs(position.Z - center.Z) < config.HOTEL_SIZE.Z / 2
		and position.Y >= center.Y - 5
		and position.Y <= center.Y + config.HOTEL_SIZE.Y + 15
end

-- True when the position is within a safe spot (see SAFE_TAG).
function NpcUtil.inSafeSpot(config, position)
	-- Looked up per call: specs reset services between tests while this
	-- stateless helper stays loaded
	local tagged = game:GetService("CollectionService"):GetTagged(NpcUtil.SAFE_TAG)
	for _, part in ipairs(tagged) do
		if part.Parent then
			local radius = part:GetAttribute("SafeRadius") or config.CREATURE_SAFE_RADIUS
			if (part.Position - position).Magnitude <= radius then
				return true
			end
		end
	end
	return false
end

-- True when creatures may notice, target or hit this player here: not in a
-- safe spot and not reading (ToolUtil reading grace).
function NpcUtil.canBeAttacked(config, player, position)
	return not NpcUtil.inSafeSpot(config, position) and not ToolUtil.inReadingGrace(player)
end

-- True when nothing blocks the straight line from fromPos to toPart.
-- ignoreList: instances the ray passes through (the looker, the target's character).
function NpcUtil.hasLineOfSight(fromPos, toPart, ignoreList)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignoreList or {}
	params.FilterType = Enum.RaycastFilterType.Exclude
	return workspace:Raycast(fromPos, toPart.Position - fromPos, params) == nil
end

-- Standard defeat sequence: on the first Died event stop() ends the NPC's
-- controller loop, the body is removed after BODY_REMOVE_DELAY seconds and
-- respawn() runs after respawnTime seconds.
function NpcUtil.respawnOnDeath(model, humanoid, respawnTime, stop, respawn)
	local defeated = false
	humanoid.Died:Connect(function()
		if defeated then
			return
		end
		defeated = true
		stop()
		task.delay(BODY_REMOVE_DELAY, function()
			if model.Parent then
				model:Destroy()
			end
		end)
		task.delay(respawnTime, respawn)
	end)
end

return NpcUtil
