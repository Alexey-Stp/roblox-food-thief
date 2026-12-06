-- BuildUtil.lua
-- Stateless world-building helpers shared by server builders (ChristmasDecor,
-- SkyCastle, …) and client scripts that build cosmetic models locally.
-- Lives in ReplicatedStorage/Shared. Server modules require it with
--   require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BuildUtil"))

local BuildUtil = {}

-- Properties applied before the rest: Shape resets Size, and CFrame must win
-- over Position when both are given.
local ORDERED_KEYS = { "Shape", "Size", "Position", "CFrame" }
local SKIP_KEYS = { Shape = true, Size = true, Position = true, CFrame = true, Parent = true, decor = true }

-- Creates an anchored Part from a property table and parents it last.
-- props.decor = true marks a purely decorative part: no collision, not hit
-- by spatial queries (bat swings, raycasts) and no Touched events.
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

-- Full-face text label on one face of a part.
-- Adds a ProximityPrompt to parent: key E and no line-of-sight check by
-- default, then props (Name, ActionText, ObjectText, MaxActivationDistance, …)
-- applied on top. Returns the prompt.
function BuildUtil.makePrompt(parent, props)
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	for key, value in pairs(props or {}) do
		prompt[key] = value
	end
	prompt.Parent = parent
	return prompt
end

function BuildUtil.addLabel(part, face, text, textColor, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.Text = text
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
