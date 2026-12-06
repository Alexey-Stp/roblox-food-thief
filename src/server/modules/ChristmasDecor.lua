-- ChristmasDecor.lua
-- Seasonal Christmas decorations, built once after the world exists
-- (Main calls build() after RestaurantBuilder, BaseBuilder and SkyCastle).
-- Everything is skipped unless Config.SEASONAL_THEME == "christmas".
--
--   • Snow on the ground and the hills
--   • A big Christmas tree between the hotel and the base: tiers, ornaments,
--     a spiral of light bulbs and a glowing star; small trees in the hotel
--     lobby and the Sky Castle
--   • Presents under the big tree: one gift per player every
--     Config.XMAS_GIFT_COOLDOWN seconds (money or a gift-only treat)
--   • A Christmas card for Agata from Pip (StoryContent.CHRISTMAS_CARD)
--   • Snowmen, wreaths over the hotel doors, roofline lights, candy canes
--
-- Light bulbs are tagged "XmasLight"; ChristmasClient twinkles them and adds
-- the falling snow locally. The server only publishes the theme through the
-- workspace attribute "SeasonalTheme" (Config is not replicated).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BuildUtil = require(Shared:WaitForChild("BuildUtil"))
local Locale = require(Shared:WaitForChild("Locale"))
local LocaleStamp = require(Shared:WaitForChild("LocaleStamp"))
local ToolUtil = require(script.Parent.ToolUtil)

local ChristmasDecor = {}

ChristmasDecor.THEME = "christmas"
ChristmasDecor.LIGHT_TAG = "XmasLight"
ChristmasDecor.STAR_TAG = "XmasStar"

local Config = nil
local GameSystems = nil
local RemoteEvents = nil
local StoryContent = nil

local GIFT_COOLDOWN_KEY = "xmas_gift" -- GameSystems cooldown key (saved, so a rejoin can't skip it)

local LIGHT_COLORS = {
	Color3.fromRGB(255, 60, 60),
	Color3.fromRGB(60, 220, 90),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(80, 150, 255),
	Color3.fromRGB(255, 120, 220),
}
local ORNAMENT_COLORS = {
	Color3.fromRGB(200, 20, 40),
	Color3.fromRGB(240, 190, 40),
	Color3.fromRGB(40, 90, 220),
	Color3.fromRGB(220, 220, 235),
	Color3.fromRGB(150, 60, 200),
}
local TREE_GREENS = { Color3.fromRGB(30, 110, 50), Color3.fromRGB(20, 90, 40) }
local SNOW_WHITE = Color3.fromRGB(240, 245, 252)
local UP = Vector3.new(0, 1, 0)

local function isEnabled()
	return Config ~= nil and Config.SEASONAL_THEME == ChristmasDecor.THEME
end

local function ball(props)
	props.Shape = Enum.PartType.Ball
	return BuildUtil.makePart(props)
end

-- Roblox cylinders run along their X axis: turn it upright.
local function verticalDisc(props)
	props.Shape = Enum.PartType.Cylinder
	props.CFrame = CFrame.new(props.Position) * CFrame.Angles(0, 0, math.rad(90))
	return BuildUtil.makePart(props)
end

-- Size of a box that is `along` studs long on a horizontal axis-aligned
-- direction and `thick` studs on the other two axes.
local function stickSize(dir, along, thick)
	if dir.X ~= 0 then
		return Vector3.new(along, thick, thick)
	end
	return Vector3.new(thick, thick, along)
end

local function addBulb(parent, position, index, size)
	local bulb = ball({
		Name = "XmasBulb",
		Size = Vector3.new(size, size, size),
		Position = position,
		Color = LIGHT_COLORS[(index - 1) % #LIGHT_COLORS + 1],
		Material = Enum.Material.Neon,
		decor = true,
		Parent = parent,
	})
	bulb:SetAttribute("LightIndex", index)
	CollectionService:AddTag(bulb, ChristmasDecor.LIGHT_TAG)
	return bulb
end

-- -------------------------------------------------------------------------
-- Christmas tree: trunk, 7 shrinking tiers with ornaments, a spiral of
-- light bulbs and a star. scale = 1 is about 40 studs tall.
-- -------------------------------------------------------------------------
local TIERS = 7
local TIER_STEP = 4
local TIER_HEIGHT = 5
local BOTTOM_DIAMETER = 26
local TOP_DIAMETER = 4

local function tierDiameter(fraction, scale)
	return (BOTTOM_DIAMETER - (BOTTOM_DIAMETER - TOP_DIAMETER) * fraction) * scale
end

local function buildStar(parent, center, scale)
	local core = ball({
		Name = "StarCore",
		Size = Vector3.new(2.4, 2.4, 2.4) * scale,
		Position = center,
		Color = Color3.fromRGB(255, 220, 80),
		Material = Enum.Material.Neon,
		decor = true,
		Parent = parent,
	})
	CollectionService:AddTag(core, ChristmasDecor.STAR_TAG)

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 140)
	glow.Brightness = 3
	glow.Range = 30 * scale
	glow.Parent = core

	-- Eight star points: straight and diagonal arms, seen from both axes
	for _, yaw in ipairs({ 0, 90 }) do
		for _, roll in ipairs({ 0, 45, 90, 135 }) do
			local long = (roll % 90 == 0) and 6 or 4
			BuildUtil.makePart({
				Name = "StarArm",
				Size = Vector3.new(long, 0.9, 0.5) * scale,
				Position = center,
				CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(yaw), math.rad(roll)),
				Color = Color3.fromRGB(255, 200, 40),
				Material = Enum.Material.Neon,
				decor = true,
				Parent = parent,
			})
		end
	end
	return core
end

function ChristmasDecor.buildTree(parent, basePos, scale, name)
	scale = scale or 1
	local tree = Instance.new("Model")
	tree.Name = name or "ChristmasTree"
	tree.Parent = parent

	local trunkH = 6 * scale
	BuildUtil.makePart({
		Name = "Trunk",
		Size = Vector3.new(3 * scale, trunkH, 3 * scale),
		Position = basePos + Vector3.new(0, trunkH / 2, 0),
		Color = Color3.fromRGB(100, 60, 30),
		Material = Enum.Material.Wood,
		Parent = tree,
	})

	local tierH = TIER_HEIGHT * scale
	local ornamentIndex = 0
	for i = 1, TIERS do
		local fraction = (i - 1) / (TIERS - 1)
		local d = tierDiameter(fraction, scale)
		local center = basePos + Vector3.new(0, trunkH + (i - 1) * TIER_STEP * scale + tierH / 2, 0)
		verticalDisc({
			Name = "Tier" .. i,
			Size = Vector3.new(tierH, d, d),
			Position = center,
			Color = TREE_GREENS[i % 2 + 1],
			Material = Enum.Material.Grass,
			decor = true, -- only the trunk is solid
			Parent = tree,
		})

		-- Ornaments hang around the lower rim of each tier
		local count = math.max(4, math.floor(d / (3 * scale)))
		for k = 1, count do
			ornamentIndex = ornamentIndex + 1
			local angle = (k / count) * math.pi * 2 + i * 0.4
			local size = 1.3 * scale
			ball({
				Name = "Ornament",
				Size = Vector3.new(size, size, size),
				Position = center + Vector3.new(math.cos(angle) * d / 2, -tierH / 2 + size, math.sin(angle) * d / 2),
				Color = ORNAMENT_COLORS[ornamentIndex % #ORNAMENT_COLORS + 1],
				Material = Enum.Material.SmoothPlastic,
				Reflectance = 0.35,
				decor = true,
				Parent = tree,
			})
		end
	end

	-- Light bulbs spiralling around the tree, bottom to top
	local foliageH = (TIERS - 1) * TIER_STEP * scale
	local bulbCount = math.max(16, math.floor(70 * scale))
	local turns = 6
	for j = 1, bulbCount do
		local f = j / bulbCount
		local radius = tierDiameter(f, scale) / 2 + 0.4 * scale
		local angle = f * turns * math.pi * 2
		local pos = basePos
			+ Vector3.new(math.cos(angle) * radius, trunkH + f * foliageH + tierH * 0.3, math.sin(angle) * radius)
		addBulb(tree, pos, j, math.max(0.5, 0.8 * scale))
	end

	local starCenter = basePos + Vector3.new(0, trunkH + foliageH + tierH + 1.5 * scale, 0)
	buildStar(tree, starCenter, scale)
	return tree
end

-- -------------------------------------------------------------------------
-- Presents under the big tree
-- -------------------------------------------------------------------------
local PRESENT_DEFS = {
	{ size = Vector3.new(3, 2.5, 3), color = Color3.fromRGB(200, 30, 40), ribbon = Color3.fromRGB(255, 215, 60) },
	{ size = Vector3.new(2.5, 3, 2.5), color = Color3.fromRGB(40, 110, 220), ribbon = Color3.fromRGB(255, 255, 255) },
	{ size = Vector3.new(4, 2, 3), color = Color3.fromRGB(40, 160, 70), ribbon = Color3.fromRGB(220, 30, 40) },
	{ size = Vector3.new(2, 2, 2), color = Color3.fromRGB(150, 60, 200), ribbon = Color3.fromRGB(255, 215, 60) },
	{ size = Vector3.new(3, 3, 3), color = Color3.fromRGB(255, 190, 40), ribbon = Color3.fromRGB(200, 30, 40) },
}

local function openPresent(player, position)
	-- The saved cooldown isn't known until the player's data has loaded
	if not GameSystems.isDataReady(player) then
		ToolUtil.notify(RemoteEvents, player, "notify.gift_loading")
		return
	end
	local ready, left = GameSystems.tryStartCooldown(player, GIFT_COOLDOWN_KEY, Config.XMAS_GIFT_COOLDOWN)
	if not ready then
		ToolUtil.notify(RemoteEvents, player, "notify.gift_wait", {
			min = math.floor(left / 60),
			sec = string.format("%02d", math.floor(left % 60)),
		})
		return
	end

	local gifts = ToolUtil.giftFoodTypes(Config.FOOD_TYPES)
	local wantsFood = #gifts > 0 and math.random() < Config.XMAS_GIFT_FOOD_CHANCE
	if wantsFood and player.Backpack and ToolUtil.hasRoomForFood(player, Config.MAX_FOOD_CARRIED) then
		local ft = gifts[math.random(1, #gifts)]
		ToolUtil.makeFoodTool(ft).Parent = player.Backpack
		ToolUtil.notify(RemoteEvents, player, "notify.gift_food", { food = Locale.ref("food." .. ft.name) })
	else
		local range = Config.XMAS_GIFT_MONEY
		local amount = math.random(range[1], range[2])
		GameSystems.addMoney(player, amount)
		ToolUtil.notify(RemoteEvents, player, "notify.gift_money", { money = amount })
	end

	-- Sparkle burst for the player who opened it
	local sparkle = RemoteEvents and RemoteEvents.FoodStolen
	if sparkle then
		sparkle:FireClient(player, position)
	end
end

local function buildPresent(parent, position, def, index)
	local center = position + Vector3.new(0, def.size.Y / 2, 0)
	local box = BuildUtil.makePart({
		Name = "Present_" .. index,
		Size = def.size,
		Position = center,
		Color = def.color,
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})
	BuildUtil.makePart({
		Name = "Ribbon",
		Size = Vector3.new(def.size.X + 0.1, def.size.Y + 0.1, 0.5),
		Position = center,
		Color = def.ribbon,
		decor = true,
		Parent = parent,
	})
	BuildUtil.makePart({
		Name = "Ribbon",
		Size = Vector3.new(0.5, def.size.Y + 0.1, def.size.Z + 0.1),
		Position = center,
		Color = def.ribbon,
		decor = true,
		Parent = parent,
	})
	ball({
		Name = "Bow",
		Size = Vector3.new(1, 1, 1),
		Position = center + Vector3.new(0, def.size.Y / 2 + 0.4, 0),
		Color = def.ribbon,
		decor = true,
		Parent = parent,
	})

	local prompt = BuildUtil.makePrompt(box, {
		actionKey = "prompt.open_present",
		objectKey = "prompt.christmas_present",
		HoldDuration = 0.5,
		MaxActivationDistance = 8,
	})
	prompt.Triggered:Connect(function(player)
		openPresent(player, center)
	end)
	return box
end

local function buildPresents(parent, treePos)
	for i, def in ipairs(PRESENT_DEFS) do
		local angle = (i / #PRESENT_DEFS) * math.pi * 2 + 0.3
		local pos = treePos + Vector3.new(math.cos(angle) * 11, 0, math.sin(angle) * 11)
		buildPresent(parent, pos, def, i)
	end
end

-- -------------------------------------------------------------------------
-- Christmas card for Agata (faces +X, toward the base spawn)
-- -------------------------------------------------------------------------
-- key: a story path such as "story.CHRISTMAS_CARD.title" (each client shows its language)
local function cardLabel(gui, key, y, height, color, font)
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.new(0.05, 0, y, 0)
	lbl.Size = UDim2.new(0.9, 0, height, 0)
	LocaleStamp.stamp(lbl, key)
	lbl.TextColor3 = color
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.Font = font
	lbl.Parent = gui
	return lbl
end

local function buildCard(parent, treePos)
	local cardSize = Vector3.new(10, 7, 0.4)
	local center = treePos + Vector3.new(15, 4.1, 9)

	-- Standing base, then the card itself turned so its front faces +X
	BuildUtil.makePart({
		Name = "CardStand",
		Size = Vector3.new(2, 0.6, 10.5),
		Position = Vector3.new(center.X, treePos.Y + 0.3, center.Z),
		Color = Color3.fromRGB(120, 70, 35),
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	local part = BuildUtil.makePart({
		Name = "ChristmasCard",
		Size = cardSize,
		Position = center,
		CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(-90), 0),
		Color = Color3.fromRGB(255, 250, 235),
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	cardLabel(gui, "story.CHRISTMAS_CARD.title", 0.05, 0.28, Color3.fromRGB(200, 20, 40), Enum.Font.FredokaOne)
	cardLabel(gui, "story.CHRISTMAS_CARD.body", 0.36, 0.38, Color3.fromRGB(20, 90, 40), Enum.Font.GothamMedium)
	cardLabel(gui, "story.CHRISTMAS_CARD.signature", 0.78, 0.17, Color3.fromRGB(120, 60, 200), Enum.Font.Cartoon)

	-- Block-art heart floating above the card
	local art = StoryContent.PIXEL_ART.heart
	local px = 0.8
	local width = #art.rows[1]
	BuildUtil.buildPixelArt({
		rows = art.rows,
		palette = art.palette,
		origin = Vector3.new(
			center.X + 0.1,
			center.Y + cardSize.Y / 2 + 0.8 + (#art.rows - 1) * px,
			center.Z + (width - 1) / 2 * px
		),
		pixelSize = px,
		depth = 0.4,
		right = Vector3.new(0, 0, -1),
		up = UP,
		material = Enum.Material.Neon,
		name = "CardHeart",
		parent = parent,
	})
	return part
end

-- -------------------------------------------------------------------------
-- Snowman looking toward `face` (a horizontal axis-aligned unit vector)
-- -------------------------------------------------------------------------
local function buildSnowman(parent, base, face)
	local model = Instance.new("Model")
	model.Name = "Snowman"
	model.Parent = parent
	local side = UP:Cross(face)

	local bodies = { { d = 6, y = 3 }, { d = 4.4, y = 7.6 }, { d = 3.2, y = 11.2 } }
	for i, b in ipairs(bodies) do
		ball({
			Name = i == 3 and "Head" or "SnowBall",
			Size = Vector3.new(b.d, b.d, b.d),
			Position = base + Vector3.new(0, b.y, 0),
			Color = SNOW_WHITE,
			Material = Enum.Material.Snow,
			decor = i > 1, -- the bottom ball alone blocks players
			Parent = model,
		})
	end
	local head = base + Vector3.new(0, 11.2, 0)
	local middle = base + Vector3.new(0, 7.6, 0)
	local black = Color3.fromRGB(25, 25, 30)

	for _, s in ipairs({ -1, 1 }) do
		ball({
			Name = "Eye",
			Size = Vector3.new(0.45, 0.45, 0.45),
			Position = head + face * 1.45 + UP * 0.35 + side * (0.55 * s),
			Color = black,
			decor = true,
			Parent = model,
		})
		BuildUtil.makePart({
			Name = "Arm",
			Size = stickSize(side, 3, 0.25),
			Position = middle + side * (3.2 * s) + UP * 0.6,
			Color = Color3.fromRGB(90, 55, 30),
			Material = Enum.Material.Wood,
			decor = true,
			Parent = model,
		})
	end
	for _, dy in ipairs({ 0.9, 0, -0.9 }) do
		ball({
			Name = "Button",
			Size = Vector3.new(0.5, 0.5, 0.5),
			Position = middle + face * 2.15 + UP * dy,
			Color = black,
			decor = true,
			Parent = model,
		})
	end
	BuildUtil.makePart({
		Name = "Nose",
		Size = stickSize(face, 1.4, 0.35),
		Position = head + face * 2.1,
		Color = Color3.fromRGB(255, 130, 20),
		decor = true,
		Parent = model,
	})
	BuildUtil.makePart({
		Name = "HatBrim",
		Size = Vector3.new(3.4, 0.3, 3.4),
		Position = head + UP * 1.55,
		Color = black,
		decor = true,
		Parent = model,
	})
	BuildUtil.makePart({
		Name = "HatTop",
		Size = Vector3.new(2.2, 2, 2.2),
		Position = head + UP * 2.7,
		Color = black,
		decor = true,
		Parent = model,
	})
	BuildUtil.makePart({
		Name = "Scarf",
		Size = Vector3.new(3.4, 0.6, 3.4),
		Position = head - UP * 1.45,
		Color = Color3.fromRGB(40, 140, 60), -- green: the red scarf marks the mystery's messenger
		Material = Enum.Material.Fabric,
		decor = true,
		Parent = model,
	})
	return model
end

-- -------------------------------------------------------------------------
-- Wreath on a wall: ring of greenery in the plane spanned by right and up.
-- Berries and bow sit on the outward side, cross(right, up): pass the
-- "right" that makes it point away from the wall.
-- -------------------------------------------------------------------------
local function buildWreath(parent, center, right)
	local model = Instance.new("Model")
	model.Name = "Wreath"
	model.Parent = parent
	local outward = right:Cross(UP)
	local count = 12
	for k = 1, count do
		local angle = (k / count) * math.pi * 2
		local pos = center + right * (math.cos(angle) * 2.2) + UP * (math.sin(angle) * 2.2)
		ball({
			Name = "Leaves",
			Size = Vector3.new(1.4, 1.4, 1.4),
			Position = pos,
			Color = TREE_GREENS[k % 2 + 1],
			Material = Enum.Material.Grass,
			decor = true,
			Parent = model,
		})
		if k % 3 == 0 then
			ball({
				Name = "Berry",
				Size = Vector3.new(0.5, 0.5, 0.5),
				Position = pos + outward * 0.6,
				Color = Color3.fromRGB(220, 20, 30),
				Material = Enum.Material.Neon,
				decor = true,
				Parent = model,
			})
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		ball({
			Name = "Bow",
			Size = Vector3.new(0.9, 0.9, 0.9),
			Position = center - UP * 2.3 + right * (0.5 * s) + outward * 0.4,
			Color = Color3.fromRGB(210, 20, 40),
			decor = true,
			Parent = model,
		})
	end
	return model
end

-- -------------------------------------------------------------------------
-- Candy-cane post; the hook points along hookDir (±X)
-- -------------------------------------------------------------------------
local function buildCandyCane(parent, base, hookDir)
	local model = Instance.new("Model")
	model.Name = "CandyCane"
	model.Parent = parent
	local red = Color3.fromRGB(220, 20, 40)
	for s = 0, 6 do
		BuildUtil.makePart({
			Name = "Stripe",
			Size = Vector3.new(0.8, 1, 0.8),
			Position = base + Vector3.new(0, 0.5 + s, 0),
			Color = (s % 2 == 0) and red or SNOW_WHITE,
			decor = true, -- canes line the path: walk through, don't snag
			Parent = model,
		})
	end
	BuildUtil.makePart({
		Name = "Hook",
		Size = stickSize(hookDir, 2, 0.8),
		Position = base + Vector3.new(0, 7.4, 0) + hookDir * 0.6,
		Color = SNOW_WHITE,
		decor = true,
		Parent = model,
	})
	BuildUtil.makePart({
		Name = "HookTip",
		Size = Vector3.new(0.8, 1.2, 0.8),
		Position = base + Vector3.new(0, 6.6, 0) + hookDir * 1.4,
		Color = red,
		decor = true,
		Parent = model,
	})
	return model
end

-- -------------------------------------------------------------------------
-- Hotel decorations: wreaths over the three entry doors, roofline bulbs,
-- candy canes and snowmen along the entrance path
-- -------------------------------------------------------------------------
local function decorateHotel(parent)
	local c = Config.HOTEL_CENTER
	local half = Config.HOTEL_SIZE.X / 2
	local outer = half + Config.WALL_THICKNESS / 2 + 0.6
	local wreathY = c.Y + 26

	buildWreath(parent, Vector3.new(c.X, wreathY, c.Z - outer), Vector3.new(-1, 0, 0))
	buildWreath(parent, Vector3.new(c.X + outer, wreathY, c.Z), Vector3.new(0, 0, -1))
	buildWreath(parent, Vector3.new(c.X - outer, wreathY, c.Z), Vector3.new(0, 0, 1))

	-- Roofline: one bulb every 7 studs around the top edge
	local roofY = c.Y + Config.HOTEL_SIZE.Y + 0.6
	local index = 0
	for offset = -half, half, 7 do
		for _, pos in ipairs({
			Vector3.new(c.X + offset, roofY, c.Z - outer),
			Vector3.new(c.X + offset, roofY, c.Z + outer),
			Vector3.new(c.X + outer, roofY, c.Z + offset),
			Vector3.new(c.X - outer, roofY, c.Z + offset),
		}) do
			index = index + 1
			addBulb(parent, pos, index, 1.1)
		end
	end

	-- Candy canes along both sides of the entrance path (runs south from the main door)
	local pathStart = c.Z - half - 5
	for i = 0, 3 do
		local z = pathStart - 10 - i * 20
		buildCandyCane(parent, Vector3.new(c.X - 11.5, 0, z), Vector3.new(1, 0, 0))
		buildCandyCane(parent, Vector3.new(c.X + 11.5, 0, z), Vector3.new(-1, 0, 0))
	end

	-- Snowmen greeting players at the hotel entrance
	buildSnowman(parent, Vector3.new(c.X - 18, 0, pathStart - 6), Vector3.new(0, 0, -1))
	buildSnowman(parent, Vector3.new(c.X + 18, 0, pathStart - 6), Vector3.new(0, 0, -1))
end

-- Snow on the ground and on the hills around the hotel. The snow surface
-- also swaps the grass texture slot for the snow one.
local function addSnow()
	local ground = workspace:FindFirstChild("Ground")
	if ground then
		BuildUtil.applySurface(ground, Config.SURFACES.snow)
	end
	local hotel = workspace:FindFirstChild("GrandHotel")
	if hotel then
		for _, d in ipairs(hotel:GetDescendants()) do
			if d.Name == "Hill" then
				BuildUtil.applySurface(d, Config.SURFACES.snow)
			end
		end
	end
end

-- -------------------------------------------------------------------------
-- Public API
-- -------------------------------------------------------------------------

function ChristmasDecor.init(config, gameSystems, remoteEvents, storyContent)
	Config = config
	GameSystems = gameSystems
	RemoteEvents = remoteEvents
	StoryContent = storyContent
end

-- Builds every decoration. Returns the "ChristmasDecor" model, or nil when
-- the seasonal theme is off.
function ChristmasDecor.build()
	if not isEnabled() then
		return nil
	end
	workspace:SetAttribute("SeasonalTheme", Config.SEASONAL_THEME)

	local model = Instance.new("Model")
	model.Name = "ChristmasDecor"
	model.Parent = workspace

	addSnow()

	local treePos = Config.XMAS_TREE_POS
	ChristmasDecor.buildTree(model, treePos, 1, "BigChristmasTree")
	buildPresents(model, treePos)
	buildCard(model, treePos)
	buildSnowman(model, treePos + Vector3.new(16, 0, -14), Vector3.new(1, 0, 0))

	-- A snowman at the edge of the player base
	buildSnowman(model, Config.BASE_POSITION + Vector3.new(-36, -1, -22), Vector3.new(1, 0, 0))

	decorateHotel(model)

	for i, pos in ipairs(Config.XMAS_SMALL_TREE_POSITIONS or {}) do
		ChristmasDecor.buildTree(model, pos, 0.4, "SmallChristmasTree_" .. i)
	end

	print("[ChristmasDecor] Merry Christmas! Decorations built")
	return model
end

return ChristmasDecor
