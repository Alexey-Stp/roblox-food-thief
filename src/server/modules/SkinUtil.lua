-- SkinUtil.lua
-- Dresses an EnemyAI creature in a skin: a model named after its kind in
-- ServerStorage.CreatureSkins (src/assets/CreatureSkins/<kind>.rbxmx). The
-- block model stays underneath, hidden, as the hitbox, the Head anchor for
-- CreatureFX and the flier's physics root; without a skin it shows as before.
-- Stateless — safe to require from any module.

local SkinUtil = {}

SkinUtil.FOLDER = "CreatureSkins" -- in ServerStorage
SkinUtil.SKIN_NAME = "Skin" -- the clone's name inside the creature model

-- Removed from every clone before it reaches Workspace: code (free models
-- often hide loaders), a second Humanoid (lookups take the first one),
-- interactions, and joints and movers (the skin is welded to the torso).
local STRIP_CLASSES = {
	"LuaSourceContainer",
	"Humanoid",
	"AnimationController",
	"ProximityPrompt",
	"ClickDetector",
	"JointInstance",
	"WeldConstraint",
	"NoCollisionConstraint",
	"Constraint",
	"BodyMover",
}

local function strip(root)
	for _, d in ipairs(root:GetDescendants()) do
		for _, className in ipairs(STRIP_CLASSES) do
			if d:IsA(className) then
				d:Destroy()
				break
			end
		end
	end
end

local function partsOf(root)
	local parts = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end

-- The world-axis box round the parts (lowest and highest corner), measured
-- along world X/Y/Z whichever way the model's pivot or its parts are turned.
-- A model's own bounding box follows its pivot, so a free model saved tilted
-- would report the wrong height and the wrong feet.
local function worldBounds(parts)
	local lo, hi
	for _, part in ipairs(parts) do
		local cf, half = part.CFrame, part.Size * 0.5
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local reach = Vector3.new(
			math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
			math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
			math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
		)
		local a, b = part.Position - reach, part.Position + reach
		if lo then
			lo = Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z))
			hi = Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z))
		else
			lo, hi = a, b
		end
	end
	return lo, hi
end

-- Centre of the bottom face of a worldBounds box: where the feet go
local function bottomOf(lo, hi)
	return Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
end

-- Sizes the skin to the blocks' height (times tweak.scale), stands it on the
-- blocks' bottom centre (raised by tweak.lift) and turns it tweak.yaw degrees
-- about that point. False when the skin has no height to fit.
local function fit(skin, skinParts, blocksLo, blocksHi, tweak)
	local lo, hi = worldBounds(skinParts)
	local skinHeight = hi.Y - lo.Y
	if not (skinHeight > 0) then
		return false
	end
	local factor = (blocksHi.Y - blocksLo.Y) / skinHeight * (tweak.scale or 1)
	if not (factor > 0 and factor < math.huge) then
		return false
	end
	skin:ScaleTo(skin:GetScale() * factor)

	local target = bottomOf(blocksLo, blocksHi) + Vector3.new(0, tweak.lift or 0, 0)
	skin:PivotTo(skin:GetPivot() + (target - bottomOf(worldBounds(skinParts))))

	local yaw = tweak.yaw or 0
	if yaw ~= 0 then
		local about = CFrame.new(target)
		skin:PivotTo(about * CFrame.Angles(0, math.rad(yaw), 0) * about:Inverse() * skin:GetPivot())
	end
	return true
end

-- Dresses the creature `model` (built around `torso`) in the skin for
-- kindName, tuned by Config.CREATURE_SKINS[kindName] = { scale, yaw, lift }.
-- Returns true when it wears one; false leaves the block look untouched.
function SkinUtil.apply(Config, model, torso, kindName)
	-- Looked up per call: specs reset services while this helper stays loaded
	local folder = game:GetService("ServerStorage"):FindFirstChild(SkinUtil.FOLDER)
	local template = folder and folder:FindFirstChild(kindName)
	if not (template and template:IsA("Model")) then
		return false
	end

	local skin = template:Clone()
	if not skin then
		return false -- Archivable = false: Roblox won't copy it
	end
	strip(skin)
	local skinParts = partsOf(skin)
	local blocks = partsOf(model)
	local tweak = Config.CREATURE_SKINS and Config.CREATURE_SKINS[kindName] or {}
	local blocksLo, blocksHi = worldBounds(blocks)
	if #skinParts == 0 or not blocksLo or not fit(skin, skinParts, blocksLo, blocksHi, tweak) then
		skin:Destroy()
		return false
	end

	for _, part in ipairs(skinParts) do
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false -- never blocks sight lines or soaks up a hit
		part.CanTouch = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = part
		weld.Parent = part
	end
	-- Hidden, not removed: these stay the hitboxes and the Head anchor
	for _, part in ipairs(blocks) do
		part.Transparency = 1
	end

	skin.Name = SkinUtil.SKIN_NAME
	skin.Parent = model
	return true
end

return SkinUtil
