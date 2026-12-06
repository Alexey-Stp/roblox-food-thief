-- NpcUtil.lua
-- Shared helpers for NPC controllers (EnemyAI creatures, HunterAI guards).
-- Stateless — safe to require from any module.

local ToolUtil = require(script.Parent.ToolUtil)

local NpcUtil = {}

-- Parts tagged with this are safe spots: no creature attacks near them. The
-- radius is the part's SafeRadius attribute, else Config.CREATURE_SAFE_RADIUS.
NpcUtil.SAFE_TAG = "CreatureSafe"
NpcUtil.AREA_CHECK = "InArea" -- BindableFunction(position) -> bool an NPC may publish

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

-- -------------------------------------------------------------------------
-- Path following, shared by guards and creatures. Non-blocking apart from
-- ComputeAsync: called once per controller tick, the path is cached in
-- state.path and recomputed when stale or when the target has moved.
-- -------------------------------------------------------------------------

local PATH_MAX_AGE = 1.5 -- seconds before a path is recomputed
local PATH_TARGET_DRIFT = 8 -- studs the target may move before recomputing
local WAYPOINT_REACHED = 3 -- studs

-- agent: { radius, height } or nil (a guard-sized 1.5 × 5)
local function computePath(fromPos, toPos, agent)
	local waypoints = nil
	pcall(function()
		local path = game:GetService("PathfindingService"):CreatePath({
			AgentRadius = agent and agent.radius or 1.5,
			AgentHeight = agent and agent.height or 5,
			AgentCanJump = false,
			AgentCanClimb = false,
			WaypointSpacing = 2,
		})
		path:ComputeAsync(fromPos, toPos)
		if path.Status == Enum.PathStatus.Success then
			waypoints = path:GetWaypoints()
		end
	end)
	return waypoints
end

-- Moves humanoid one step along a path from root to targetPos. Falls back to
-- a direct MoveTo when no path is found.
function NpcUtil.followPath(state, humanoid, root, targetPos, agent)
	local now = os.clock()
	local p = state.path
	local stale = not p
		or now - p.computedAt > PATH_MAX_AGE
		or (targetPos - p.target).Magnitude > PATH_TARGET_DRIFT
		or p.index > #p.waypoints

	-- At most one compute per PATH_MAX_AGE, found or not: a stuck NPC must not
	-- ask for a path every tick
	local mayCompute = state.pathAt == nil or now - state.pathAt >= PATH_MAX_AGE
	if stale and mayCompute then
		state.pathAt = now
		local waypoints = computePath(root.Position, targetPos, agent)
		if not waypoints or #waypoints < 2 then
			state.path = nil
			humanoid:MoveTo(targetPos)
			return
		end
		-- Waypoint 1 is the NPC's own position
		p = { waypoints = waypoints, index = 2, target = targetPos, computedAt = now }
		state.path = p
	elseif stale and (not p or p.index > #p.waypoints) then
		-- Nothing left to follow until the next compute: walk straight at it
		humanoid:MoveTo(targetPos)
		return
	end

	-- Skip waypoints already reached
	while p.index <= #p.waypoints do
		local wp = p.waypoints[p.index]
		local flat = Vector3.new(wp.Position.X, root.Position.Y, wp.Position.Z)
		if (flat - root.Position).Magnitude > WAYPOINT_REACHED then
			break
		end
		p.index = p.index + 1
	end

	local wp = p.waypoints[p.index]
	if wp then
		humanoid:MoveTo(wp.Position)
	else
		humanoid:MoveTo(targetPos)
	end
end

-- -------------------------------------------------------------------------
-- Damage: every hit on an NPC (bat, guns) goes through damageNpc
-- -------------------------------------------------------------------------

-- True when position lies inside the axis-aligned box boxMin..boxMax
function NpcUtil.insideBox(position, boxMin, boxMax)
	return position.X >= boxMin.X
		and position.X <= boxMax.X
		and position.Y >= boxMin.Y
		and position.Y <= boxMax.Y
		and position.Z >= boxMin.Z
		and position.Z <= boxMax.Z
end

-- A hit counts only when the NPC could fight back: the attacker stands inside
-- its area (the model's AreaMin/AreaMax box and, when present, its InArea
-- check; models without either, like guards, accept every position) and
-- outside every safe spot.
local function hitCounts(config, model, attacker)
	local character = attacker and attacker.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local areaMin, areaMax = model:GetAttribute("AreaMin"), model:GetAttribute("AreaMax")
	if areaMin and areaMax and not NpcUtil.insideBox(root.Position, areaMin, areaMax) then
		return false
	end
	-- The exact area (a circle, hotel and avoid exclusions) when the NPC
	-- publishes it: EnemyAI parents an "InArea" BindableFunction to creatures
	local check = model:FindFirstChild(NpcUtil.AREA_CHECK)
	if check and check:IsA("BindableFunction") and not check:Invoke(root.Position) then
		return false
	end
	return not NpcUtil.inSafeSpot(config, root.Position)
end

-- Deals amount damage to the model's Humanoid. A hit that counts also tags
-- the attacker as a helper (a "Hitter" ObjectValue with an At time, refreshed
-- on repeat hits), tells the NPC's controller who hit it (LastHitBy UserId,
-- LastHitAt, LastHitStagger: true for a bat hit) and ends the attacker's
-- reading grace. Returns true when the hit counted.
function NpcUtil.damageNpc(config, model, attacker, amount, stagger)
	local counted = hitCounts(config, model, attacker)
	if counted then
		-- Credit first: Died may fire inside TakeDamage, and the killing
		-- blow must already be tagged when the defeat pays the helpers
		local now = os.clock()
		local tag = nil
		for _, child in ipairs(model:GetChildren()) do
			if child.Name == "Hitter" and child.Value == attacker then
				tag = child
				break
			end
		end
		if not tag then
			tag = Instance.new("ObjectValue")
			tag.Name = "Hitter"
			tag.Value = attacker
			tag.Parent = model
		end
		tag:SetAttribute("At", now)

		model:SetAttribute("LastHitBy", attacker.UserId)
		model:SetAttribute("LastHitAt", now)
		model:SetAttribute("LastHitStagger", stagger == true)
		ToolUtil.endReadingGrace(attacker)
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:TakeDamage(amount)
	end
	return counted
end

-- Players who landed a counted hit within the last window seconds and are
-- still in the game (the helpers a defeat pays).
function NpcUtil.recentHitters(model, window)
	local Players = game:GetService("Players")
	local now = os.clock()
	local result = {}
	for _, child in ipairs(model:GetChildren()) do
		if child.Name == "Hitter" then
			local player = child.Value
			local at = child:GetAttribute("At")
			if player and at and now - at <= window and Players:GetPlayerByUserId(player.UserId) == player then
				table.insert(result, player)
			end
		end
	end
	return result
end

-- Standard defeat sequence: on the first Died event stop() ends the NPC's
-- controller loop, the body is removed after BODY_REMOVE_DELAY seconds and
-- respawn() runs after respawnTime seconds.
function NpcUtil.respawnOnDeath(model, humanoid, respawnTime, stop, respawn)
	local defeated = false
	local function defeat()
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
	end
	humanoid.Died:Connect(defeat)
	-- A flier's Humanoid runs without its state machine (EvaluateStateMachine
	-- = false), which may never fire Died: health reaching 0 is a defeat too
	humanoid.HealthChanged:Connect(function(health)
		if health <= 0 then
			defeat()
		end
	end)
end

return NpcUtil
