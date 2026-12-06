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

local function bottomCentre(model)
	local box, size = model:GetBoundingBox()
	return box.Position - Vector3.new(0, size.Y / 2, 0), size
end

-- Sizes the skin to the block model's height (times tweak.scale), stands it
-- on the blocks' bottom centre (raised by tweak.lift) and turns it tweak.yaw
-- degrees about that point. False when the skin has no height to fit.
local function fit(skin, blocksBottom, blocksSize, tweak)
	local skinHeight = skin:GetExtentsSize().Y
	if not (skinHeight > 0) then
		return false
	end
	local factor = blocksSize.Y / skinHeight * (tweak.scale or 1)
	if not (factor > 0 and factor < math.huge) then
		return false
	end
	skin:ScaleTo(skin:GetScale() * factor)

	local target = blocksBottom + Vector3.new(0, tweak.lift or 0, 0)
	local skinBottom = bottomCentre(skin)
	skin:PivotTo(skin:GetPivot() + (target - skinBottom))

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
	local blocksBottom, blocksSize = bottomCentre(model)
	local tweak = Config.CREATURE_SKINS and Config.CREATURE_SKINS[kindName] or {}
	if #skinParts == 0 or not fit(skin, blocksBottom, blocksSize, tweak) then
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
