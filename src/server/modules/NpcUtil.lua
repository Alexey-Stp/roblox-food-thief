-- NpcUtil.lua
-- Shared helpers for NPC controllers (EnemyAI creatures, HunterAI guards).
-- Stateless — safe to require from any module.

local NpcUtil = {}

-- Seconds a defeated NPC's body stays before it is removed
local BODY_REMOVE_DELAY = 3

-- True when the position is inside the hotel's X/Z footprint (any floor).
function NpcUtil.insideHotelFootprint(config, position)
	local center = config.HOTEL_CENTER
	return math.abs(position.X - center.X) < config.HOTEL_SIZE.X / 2
		and math.abs(position.Z - center.Z) < config.HOTEL_SIZE.Z / 2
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
