-- MysteryModels.lua
-- Builds the Christmas Mystery's world objects: the six messenger animals,
-- the Mystery Present and the countdown sign. Stateless; ChristmasMystery
-- wires their prompts.
--
-- Messengers are anchored block models with no Humanoid, no IsCreature
-- attribute and no Guard_ name, so no weapon or AI ever targets them. Only
-- their "Body" part collides; everything else is decor. Each one wears a red
-- "Scarf" with a glowing "Envelope" (PointLight "EnvelopeGlow"), which the
-- client dims locally once that player has heard the clue.

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BuildUtil = require(Shared:WaitForChild("BuildUtil"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local NpcUtil = require(script.Parent.NpcUtil)

local MysteryModels = {}

MysteryModels.MESSENGER_TAG = "MysteryMessenger"

local UP = Vector3.new(0, 1, 0)

local SCARF_RED = Color3.fromRGB(200, 30, 45)
local ENVELOPE = Color3.fromRGB(255, 240, 200)
local GOLD = Color3.fromRGB(255, 205, 80)
local BLACK = Color3.fromRGB(25, 25, 30)

local function absVec(v)
	return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

-- A frame for building in the model's own axes: x = right, y = up,
-- z = forward (the way it faces). Faces are axis-aligned, so sizes map to
-- world axes by absolute value.
local function frame(base, face)
	local right = UP:Cross(face)
	local function toWorld(x, y, z)
		return base + right * x + UP * y + face * z
	end
	local function size(x, y, z)
		return absVec(right * x + UP * y + face * z)
	end
	return toWorld, size
end

-- Adds a block to the model. opts: solid (collides; default decor), shape,
-- material.
local function block(model, f, name, sx, sy, sz, ox, oy, oz, color, opts)
	opts = opts or {}
	return BuildUtil.makePart({
		Name = name,
		Shape = opts.shape,
		Size = f.size(sx, sy, sz),
		Position = f.toWorld(ox, oy, oz),
		Color = color,
		Material = opts.material or Enum.Material.SmoothPlastic,
		decor = not opts.solid,
		Parent = model,
	})
end

local function eyes(model, f, spread, y, z, size)
	for _, s in ipairs({ -1, 1 }) do
		block(model, f, "Eye", size, size, 0.2, s * spread, y, z, BLACK)
	end
end

-- The red scarf around the neck and the envelope hanging in front of it
local function scarfAndEnvelope(model, f, width, y, z)
	block(model, f, "Scarf", width, 0.5, 0.9, 0, y, z, SCARF_RED, { material = Enum.Material.Fabric })
	block(model, f, "ScarfTail", 0.5, 1.2, 0.2, width * 0.3, y - 0.7, z + 0.5, SCARF_RED, {
		material = Enum.Material.Fabric,
	})
	local envelope = block(model, f, "Envelope", 1.1, 0.75, 0.15, -width * 0.15, y - 0.75, z + 0.55, ENVELOPE, {
		material = Enum.Material.Neon,
	})
	local glow = Instance.new("PointLight")
	glow.Name = "EnvelopeGlow"
	glow.Color = GOLD
	glow.Brightness = 1.5
	glow.Range = 8
	glow.Parent = envelope
end

local function legs(model, f, color, w, h, dx, dz)
	for _, x in ipairs({ -dx, dx }) do
		for _, z in ipairs({ -dz, dz }) do
			block(model, f, "Leg", w, h, w, x, h / 2, z, color)
		end
	end
end

-- -------------------------------------------------------------------------
-- The six animals. Each returns its Body part.
-- -------------------------------------------------------------------------
local SHAPES = {}

function SHAPES.dog(model, f)
	local fur = Color3.fromRGB(196, 140, 80)
	local body = block(model, f, "Body", 2, 2, 3.4, 0, 2.2, 0, fur, { solid = true })
	legs(model, f, fur, 0.6, 1.2, 0.6, 1.1)
	block(model, f, "Head", 1.8, 1.8, 1.8, 0, 3.6, 2.1, fur)
	block(model, f, "Snout", 1, 0.8, 0.9, 0, 3.2, 3.3, Color3.fromRGB(230, 200, 160))
	block(model, f, "Nose", 0.4, 0.3, 0.2, 0, 3.5, 3.8, BLACK)
	for _, s in ipairs({ -1, 1 }) do
		block(model, f, "Ear", 0.4, 1, 0.6, s * 1, 3.9, 2, Color3.fromRGB(120, 80, 45))
	end
	eyes(model, f, 0.45, 4, 3.05, 0.3)
	block(model, f, "Tail", 0.35, 0.35, 1.2, 0, 3, -2.1, fur)
	scarfAndEnvelope(model, f, 2.1, 3.1, 1.3)
	return body
end

function SHAPES.cat(model, f)
	local fur = Color3.fromRGB(110, 110, 120)
	local body = block(model, f, "Body", 1.4, 1.4, 2.6, 0, 1.5, 0, fur, { solid = true })
	legs(model, f, fur, 0.4, 0.8, 0.4, 0.9)
	block(model, f, "Head", 1.4, 1.3, 1.3, 0, 2.6, 1.5, fur)
	for _, s in ipairs({ -1, 1 }) do
		block(model, f, "Ear", 0.35, 0.5, 0.25, s * 0.45, 3.45, 1.4, fur)
	end
	eyes(model, f, 0.32, 2.75, 2.17, 0.25)
	block(model, f, "Nose", 0.2, 0.15, 0.1, 0, 2.45, 2.18, Color3.fromRGB(255, 140, 170))
	block(model, f, "Tail", 0.25, 1.8, 0.25, 0, 2.6, -1.3, fur)
	scarfAndEnvelope(model, f, 1.5, 2.15, 0.95)
	return body
end

function SHAPES.bunny(model, f)
	local fur = Color3.fromRGB(245, 245, 250)
	local body = block(model, f, "Body", 1.6, 1.6, 1.8, 0, 1.0, 0, fur, { solid = true })
	block(model, f, "Head", 1.3, 1.3, 1.2, 0, 2.3, 0.8, fur)
	for _, s in ipairs({ -1, 1 }) do
		block(model, f, "Ear", 0.35, 1.6, 0.3, s * 0.35, 3.75, 0.6, fur)
		block(model, f, "EarInside", 0.2, 1.2, 0.05, s * 0.35, 3.75, 0.77, Color3.fromRGB(255, 180, 200))
	end
	eyes(model, f, 0.3, 2.45, 1.42, 0.22)
	block(model, f, "Nose", 0.2, 0.15, 0.1, 0, 2.2, 1.44, Color3.fromRGB(255, 140, 170))
	block(model, f, "Tail", 0.6, 0.6, 0.6, 0, 1.2, -1.05, Color3.fromRGB(255, 255, 255))
	scarfAndEnvelope(model, f, 1.4, 1.7, 0.6)
	return body
end

function SHAPES.owl(model, f)
	local wood = Color3.fromRGB(110, 75, 45)
	local feathers = Color3.fromRGB(150, 110, 70)
	-- The owl perches on a post, so the post is its solid Body
	local body = block(model, f, "Body", 0.9, 3, 0.9, 0, 1.5, 0, wood, { solid = true, material = Enum.Material.Wood })
	block(model, f, "Bird", 1.8, 2.2, 1.6, 0, 4.1, 0, feathers)
	block(model, f, "Belly", 1.2, 1.4, 0.1, 0, 3.9, 0.82, Color3.fromRGB(235, 215, 180))
	for _, s in ipairs({ -1, 1 }) do
		block(model, f, "EyeRing", 0.65, 0.65, 0.1, s * 0.42, 4.75, 0.83, Color3.fromRGB(255, 255, 255))
		block(model, f, "Eye", 0.35, 0.35, 0.1, s * 0.42, 4.75, 0.9, Color3.fromRGB(255, 190, 40))
		block(model, f, "EarTuft", 0.3, 0.5, 0.3, s * 0.6, 5.45, 0, feathers)
		block(model, f, "Wing", 0.25, 1.6, 1.2, s * 1.0, 3.9, 0, Color3.fromRGB(120, 85, 55))
	end
	block(model, f, "Beak", 0.25, 0.35, 0.3, 0, 4.4, 0.95, Color3.fromRGB(240, 170, 40))
	scarfAndEnvelope(model, f, 1.9, 3.55, 0.35)
	return body
end

function SHAPES.reindeer(model, f)
	local fur = Color3.fromRGB(140, 95, 60)
	local antler = Color3.fromRGB(225, 205, 170)
	local body = block(model, f, "Body", 2.4, 2.4, 4.4, 0, 4, 0, fur, { solid = true })
	legs(model, f, Color3.fromRGB(110, 75, 45), 0.6, 2.8, 0.8, 1.6)
	block(model, f, "Neck", 1.2, 2.2, 1.2, 0, 5.6, 2, fur)
	block(model, f, "Head", 1.5, 1.4, 2, 0, 6.8, 2.6, fur)
	block(model, f, "Nose", 0.5, 0.4, 0.2, 0, 6.7, 3.65, BLACK)
	eyes(model, f, 0.45, 7.1, 3.1, 0.25)
	for _, s in ipairs({ -1, 1 }) do
		block(model, f, "Antler", 0.25, 1.6, 0.25, s * 0.5, 8.2, 2.3, antler)
		block(model, f, "AntlerTine", 0.9, 0.25, 0.25, s * 0.9, 8.6, 2.3, antler)
		block(model, f, "Ear", 0.6, 0.3, 0.3, s * 0.95, 7.3, 2.2, fur)
	end
	block(model, f, "Tail", 0.6, 0.6, 0.4, 0, 4.8, -2.3, Color3.fromRGB(245, 240, 230))
	scarfAndEnvelope(model, f, 1.5, 5.6, 2)
	return body
end

function SHAPES.snowman(model, f)
	local snow = Color3.fromRGB(245, 248, 255)
	local body = block(model, f, "Body", 5, 5, 5, 0, 2.5, 0, snow, {
		solid = true,
		shape = Enum.PartType.Ball,
		material = Enum.Material.Snow,
	})
	block(
		model,
		f,
		"Middle",
		3.8,
		3.8,
		3.8,
		0,
		6.3,
		0,
		snow,
		{ shape = Enum.PartType.Ball, material = Enum.Material.Snow }
	)
	block(
		model,
		f,
		"Head",
		2.8,
		2.8,
		2.8,
		0,
		9.3,
		0,
		snow,
		{ shape = Enum.PartType.Ball, material = Enum.Material.Snow }
	)
	eyes(model, f, 0.45, 9.7, 1.35, 0.35)
	block(model, f, "Carrot", 0.3, 0.3, 1.2, 0, 9.3, 1.8, Color3.fromRGB(255, 130, 30))
	block(model, f, "HatBrim", 2.6, 0.2, 2.6, 0, 10.65, 0, BLACK)
	block(model, f, "HatTop", 1.8, 1.4, 1.8, 0, 11.45, 0, BLACK)
	for i = 1, 3 do
		block(model, f, "Button", 0.35, 0.35, 0.2, 0, 7.4 - i * 0.7, 1.85, BLACK)
	end
	scarfAndEnvelope(model, f, 3, 7.9, 0.95)
	return body
end

-- -------------------------------------------------------------------------
-- Public builders
-- -------------------------------------------------------------------------

local function makeFrame(spot)
	local toWorld, size = frame(spot.pos, spot.face)
	return { toWorld = toWorld, size = size }
end

-- Prompt text is given as Strings / story keys (each client shows its language)
local function addPrompt(parent, name, actionKey, objectKey)
	return BuildUtil.makePrompt(parent, {
		Name = name,
		actionKey = actionKey,
		objectKey = objectKey,
		HoldDuration = 0,
		MaxActivationDistance = 10,
	})
end

-- Builds one messenger animal (clue.shape) at spot = { pos, face }.
-- Returns the model and its "Talk" prompt.
function MysteryModels.buildMessenger(parent, clue, spot)
	local model = Instance.new("Model")
	model.Name = "Messenger_" .. clue.id
	model:SetAttribute("MessengerId", clue.id) -- the clue this messenger tells
	model:SetAttribute("Face", spot.face) -- the way it faces at rest (MysteryClient's idle turn)
	model.Parent = parent

	local build = SHAPES[clue.shape] or SHAPES.dog
	local body = build(model, makeFrame(spot))
	local prompt = addPrompt(body, "MysteryTalk", "prompt.talk", "story.MYSTERY.clues." .. clue.id .. ".messenger")
	CollectionService:AddTag(model, MysteryModels.MESSENGER_TAG)
	-- No creature attacks near a messenger (NpcUtil safe spot)
	CollectionService:AddTag(body, NpcUtil.SAFE_TAG)
	return model, prompt
end

-- The glowing Mystery Present with its name tag. Returns the box part and
-- its "Open" prompt. Its text comes from StoryContent.MYSTERY.present.
function MysteryModels.buildPresent(parent, spot)
	local f = makeFrame(spot)
	local box = block(parent, f, "MysteryPresent", 3.4, 3, 3.4, 0, 1.5, 0, Color3.fromRGB(40, 60, 170), {
		solid = true,
	})
	block(parent, f, "PresentRibbon", 0.6, 3.05, 3.45, 0, 1.5, 0, GOLD, { material = Enum.Material.Neon })
	block(parent, f, "PresentRibbon", 3.45, 3.05, 0.6, 0, 1.5, 0, GOLD, { material = Enum.Material.Neon })
	block(parent, f, "PresentBow", 1.4, 0.8, 1.4, 0, 3.4, 0, GOLD, { material = Enum.Material.Neon })
	local glow = Instance.new("PointLight")
	glow.Name = "PresentGlow"
	glow.Color = GOLD
	glow.Brightness = 2
	glow.Range = 12
	glow.Parent = box

	local tag = Instance.new("BillboardGui")
	tag.Name = "PresentTag"
	tag.Size = UDim2.new(0, 220, 0, 40)
	tag.StudsOffset = Vector3.new(0, 3.2, 0)
	tag.MaxDistance = 40
	tag.Parent = box
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	LocaleStamp.stamp(label, "label.present_tag")
	label.TextColor3 = Color3.fromRGB(255, 245, 220)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = tag

	local prompt = addPrompt(box, "MysteryOpen", "prompt.open", "story.MYSTERY.present.objectText")
	return box, prompt
end

local NORMAL_FOR = {
	["1,0,0"] = Enum.NormalId.Right,
	["-1,0,0"] = Enum.NormalId.Left,
	["0,0,1"] = Enum.NormalId.Back,
	["0,0,-1"] = Enum.NormalId.Front,
}

-- The countdown sign on a post. Returns the board part and its text label
-- (ChristmasMystery sets the text).
function MysteryModels.buildSign(parent, spot)
	local f = makeFrame(spot)
	local wood = Color3.fromRGB(110, 75, 45)
	block(parent, f, "SignPost", 0.6, 4, 0.6, 0, 2, -0.4, wood, { solid = true, material = Enum.Material.Wood })
	local board = block(parent, f, "MysteryCountdownSign", 9, 4, 0.4, 0, 5.5, 0, Color3.fromRGB(40, 110, 60), {
		material = Enum.Material.Wood,
	})
	local key = ("%d,%d,%d"):format(spot.face.X, spot.face.Y, spot.face.Z)
	local label = BuildUtil.addLabel(board, NORMAL_FOR[key] or Enum.NormalId.Front, "", Color3.fromRGB(255, 250, 235))
	return board, label
end

return MysteryModels
