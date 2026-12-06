-- BuildUtil.lua
-- Stateless world-building helpers shared by server builders (ChristmasDecor,
-- SkyCastle, …) and client scripts that build cosmetic models locally.
-- Lives in ReplicatedStorage/Shared. Server modules require it with
--   require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BuildUtil"))

local LocaleStamp = require(script.Parent.LocaleStamp)

local BuildUtil = {}

-- Properties applied before the rest: Shape resets Size, and CFrame must win
-- over Position when both are given.
local ORDERED_KEYS = { "Shape", "Size", "Position", "CFrame" }
local SKIP_KEYS =
	{ Shape = true, Size = true, Position = true, CFrame = true, Parent = true, decor = true, surface = true }

-- Gives a part a surface slot's look (a Config.SURFACES entry: material,
-- color, variant). The variant names a MaterialVariant in MaterialService;
-- when there is none, Roblox shows the built-in material. Returns the part.
function BuildUtil.applySurface(part, surface)
	part.Material = surface.material
	part.Color = surface.color
	part.MaterialVariant = surface.variant or ""
	return part
end

-- Creates an anchored Part from a property table and parents it last.
-- props.decor = true marks a purely decorative part: no collision, not hit
-- by spatial queries (bat swings, raycasts) and no Touched events.
-- props.surface = a Config.SURFACES entry sets Material, Color and
-- MaterialVariant (it wins over Material / Color given alongside it).
function BuildUtil.makePart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for _, key in ipairs(ORDERED_KEYS) do
		if props[key] ~= nil then
			part[key] = props[key]
		end
	end
	for key, value in pairs(props) do
		if not SKIP_KEYS[key] then
			part[key] = value
		end
	end
	if props.surface then
		BuildUtil.applySurface(part, props.surface)
	end
	if props.decor then
		BuildUtil.makeDecor(part)
	end
	part.Parent = props.Parent
	return part
end

-- Decorative parts never collide and are skipped by queries and touches.
function BuildUtil.makeDecor(part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Prompt props that are not properties: the text's Strings keys and params
local PROMPT_TEXT_KEYS = { actionKey = true, objectKey = true, params = true }

-- Adds a ProximityPrompt to parent: key E and no line-of-sight check by
-- default, then props (Name, MaxActivationDistance, HoldDuration, …) applied
-- on top. Text is given as Strings keys, so each client shows it in its own
-- language: props.actionKey, props.objectKey and props.params (see
-- LocaleStamp.stampPrompt). Returns the prompt.
function BuildUtil.makePrompt(parent, props)
	props = props or {}
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	for key, value in pairs(props) do
		if not PROMPT_TEXT_KEYS[key] then
			prompt[key] = value
		end
	end
	if props.actionKey or props.objectKey then
		LocaleStamp.stampPrompt(prompt, props.actionKey, props.objectKey, props.params)
	end
	prompt.Parent = parent
	return prompt
end

-- An invisible square cloud (opts.area studs wide, at opts.position) whose
-- "Snowfall" ParticleEmitter drops opts.rate flakes a second. For client
-- scripts: the falling snow around the camera and the child's finale.
function BuildUtil.makeSnowCloud(opts)
	local cloud = BuildUtil.makePart({
		Name = opts.name,
		Size = Vector3.new(opts.area, 1, opts.area),
		Position = opts.position,
		Transparency = 1,
		decor = true,
	})

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Snowfall"
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Rate = opts.rate
	emitter.Lifetime = NumberRange.new(9, 12)
	emitter.Speed = NumberRange.new(3, 6)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Acceleration = Vector3.new(0, -0.5, 0)
	emitter.Drag = 0.3
	emitter.Size = NumberSequence.new(0.25)
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emitter.LightEmission = 0.4
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.Parent = cloud

	cloud.Parent = opts.parent
	return cloud
end

-- Full-face text label on one face of a part. text is a string, or
-- a text spec { key = Strings key, params = {…} } for text each client shows in its own
-- language (see LocaleStamp.stamp).
function BuildUtil.addLabel(part, face, text, textColor, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	if type(text) == "table" then
		LocaleStamp.stamp(lbl, text.key, text.params)
	else
		lbl.Text = text
	end
	lbl.TextColor3 = textColor or Color3.new(1, 1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.Font = font or Enum.Font.SourceSansBold
	lbl.Parent = gui
	return lbl
end

-- Component-wise absolute value (sizes are always positive).
local function absVec(v)
	return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

-- Builds block-art from text rows. Each character is one "pixel"; runs of the
-- same character in a row are merged into a single part.
-- opts:
--   rows      : { "..RR..", ".RRRR.", … } top row first
--   palette   : { R = Color3 | { color = Color3, material = Enum.Material } }
--               characters missing from the palette (".", " ") are empty
--   origin    : Vector3 world position of the top-left pixel's centre
--   pixelSize : studs per pixel (default 1)
--   depth     : thickness in studs (default pixelSize / 2)
--   right, up : axis-aligned unit Vector3s for the art's x and y directions
--               (default right = +X, up = +Y, i.e. facing -Z)
--   material  : default material (default SmoothPlastic)
--   name      : part name prefix (default "Pixel")
--   parent    : Instance the parts go in
--   decor     : default true (see makePart)
-- Returns the list of created parts.
function BuildUtil.buildPixelArt(opts)
	local rows = opts.rows or {}
	local palette = opts.palette or {}
	local px = opts.pixelSize or 1
	local depth = opts.depth or px / 2
	local right = opts.right or Vector3.new(1, 0, 0)
	local up = opts.up or Vector3.new(0, 1, 0)
	local normal = right:Cross(up)
	local decor = opts.decor ~= false
	local parts = {}

	for rowIndex, row in ipairs(rows) do
		local col = 1
		local len = #row
		while col <= len do
			local ch = string.sub(row, col, col)
			local runEnd = col
			while runEnd + 1 <= len and string.sub(row, runEnd + 1, runEnd + 1) == ch do
				runEnd = runEnd + 1
			end
			local entry = palette[ch]
			if entry then
				local runLen = runEnd - col + 1
				local color = entry
				local material = opts.material or Enum.Material.SmoothPlastic
				if type(entry) == "table" and entry.color then
					color = entry.color
					material = entry.material or material
				end
				-- Centre of the run: (col-1 + runLen/2 - 0.5) pixels right, (row-1) pixels down
				local offsetRight = (col - 1 + (runLen - 1) / 2) * px
				local offsetDown = (rowIndex - 1) * px
				local part = BuildUtil.makePart({
					Name = (opts.name or "Pixel") .. "_" .. rowIndex .. "_" .. col,
					Size = absVec(right) * (runLen * px) + absVec(up) * px + absVec(normal) * depth,
					Position = opts.origin + right * offsetRight - up * offsetDown,
					Color = color,
					Material = material,
					decor = decor,
					Parent = opts.parent,
				})
				table.insert(parts, part)
			end
			col = runEnd + 1
		end
	end
	return parts
end

return BuildUtil
