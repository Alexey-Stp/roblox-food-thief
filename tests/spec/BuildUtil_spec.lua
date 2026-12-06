-- BuildUtil_spec.lua
-- Tests for the shared world-building helpers.

local function loadBuildUtil()
	package.loaded["src.shared.BuildUtil"] = nil
	return require("src.shared.BuildUtil")
end

describe("BuildUtil", function()
	before_each(function()
		resetWorkspace()
	end)

	describe("makePart", function()
		it("creates an anchored part with the given properties and parent", function()
			local BuildUtil = loadBuildUtil()
			local part = BuildUtil.makePart({
				Name = "Block",
				Size = Vector3.new(2, 3, 4),
				Position = Vector3.new(1, 2, 3),
				Parent = workspace,
			})
			assert.equals("Block", part.Name)
			assert.is_true(part.Anchored)
			assert.equals(3, part.Size.Y)
			assert.equals(3, part.Position.Z)
			assert.equals(workspace, part.Parent)
		end)

		it("decor parts don't collide, query or touch", function()
			local BuildUtil = loadBuildUtil()
			local part = BuildUtil.makePart({ Name = "Deco", decor = true, Parent = workspace })
			assert.is_false(part.CanCollide)
			assert.is_false(part.CanQuery)
			assert.is_false(part.CanTouch)
			assert.is_nil(rawget(part, "decor"))
		end)
	end)

	describe("applySurface", function()
		it("sets the slot's material, colour and texture variant", function()
			local BuildUtil = loadBuildUtil()
			local part = Instance.new("Part")
			local colour = Color3.fromRGB(1, 2, 3)
			local result = BuildUtil.applySurface(
				part,
				{ material = Enum.Material.Brick, color = colour, variant = "HotelWall" }
			)
			assert.equals(part, result)
			assert.equals(Enum.Material.Brick, part.Material)
			assert.equals(colour, part.Color)
			assert.equals("HotelWall", part.MaterialVariant)
		end)

		it("clears an old variant when the slot has none", function()
			local BuildUtil = loadBuildUtil()
			local part = Instance.new("Part")
			part.MaterialVariant = "Ground"
			BuildUtil.applySurface(part, { material = Enum.Material.Snow, color = Color3.new(1, 1, 1) })
			assert.equals("", part.MaterialVariant)
		end)

		it("makePart takes a surface in place of Material and Color", function()
			local BuildUtil = loadBuildUtil()
			local colour = Color3.fromRGB(9, 9, 9)
			local part = BuildUtil.makePart({
				Name = "Wall",
				surface = { material = Enum.Material.Cobblestone, color = colour, variant = "CastleWall" },
			})
			assert.equals(Enum.Material.Cobblestone, part.Material)
			assert.equals(colour, part.Color)
			assert.equals("CastleWall", part.MaterialVariant)
			assert.is_nil(rawget(part, "surface"))
		end)
	end)

	describe("makePrompt", function()
		it("makes an E prompt that works without line of sight, then applies the props", function()
			local BuildUtil = loadBuildUtil()
			local part = Instance.new("Part")
			local prompt = BuildUtil.makePrompt(part, {
				Name = "TalkPrompt",
				ActionText = "Talk",
				ObjectText = "Keeper",
				MaxActivationDistance = 12,
			})
			assert.equals("ProximityPrompt", prompt.ClassName)
			assert.equals(part, prompt.Parent)
			assert.equals("TalkPrompt", prompt.Name)
			assert.equals("Talk", prompt.ActionText)
			assert.equals("Keeper", prompt.ObjectText)
			assert.equals(Enum.KeyCode.E, prompt.KeyboardKeyCode)
			assert.is_false(prompt.RequiresLineOfSight)
			assert.equals(12, prompt.MaxActivationDistance)
		end)

		it("lets the props override the defaults", function()
			local BuildUtil = loadBuildUtil()
			local prompt = BuildUtil.makePrompt(Instance.new("Part"), { RequiresLineOfSight = true })
			assert.is_true(prompt.RequiresLineOfSight)
		end)

		it("stamps text given as keys and params", function()
			local BuildUtil = loadBuildUtil()
			local prompt = BuildUtil.makePrompt(Instance.new("Part"), {
				actionKey = "prompt.ride_up",
				objectKey = "prompt.hotel_lift",
				params = { n = 2 },
			})
			assert.equals("prompt.ride_up", prompt:GetAttribute("ActionKey"))
			assert.equals(2, prompt:GetAttribute("Arg_n"))
			assert.is_nil(rawget(prompt, "params"))
		end)
	end)

	describe("addLabel", function()
		it("stamps a { key, params } spec", function()
			local BuildUtil = loadBuildUtil()
			local part = Instance.new("Part")
			local label = BuildUtil.addLabel(part, Enum.NormalId.Front, { key = "mystery.sleeps", params = { n = 2 } })
			assert.equals("2 sleeps", label.Text)
			assert.equals(2, label:GetAttribute("Arg_n"))
		end)
	end)

	describe("makeSnowCloud", function()
		it("makes an invisible decor cloud with a downward snowfall emitter", function()
			local BuildUtil = loadBuildUtil()
			local cloud = BuildUtil.makeSnowCloud({
				name = "FinaleSnow",
				area = 50,
				position = Vector3.new(0, 30, 0),
				rate = 400,
				parent = workspace,
			})
			assert.equals("FinaleSnow", cloud.Name)
			assert.equals(workspace, cloud.Parent)
			assert.equals(1, cloud.Transparency)
			assert.is_true(cloud.Anchored)
			assert.is_false(cloud.CanCollide)
			assert.is_false(cloud.CanQuery)
			assert.is_false(cloud.CanTouch)
			assert.equals(50, cloud.Size.X)
			assert.equals(50, cloud.Size.Z)
			assert.equals(30, cloud.Position.Y)

			local snow = cloud:FindFirstChild("Snowfall")
			assert.equals("ParticleEmitter", snow.ClassName)
			assert.equals(400, snow.Rate)
			assert.equals(Enum.NormalId.Bottom, snow.EmissionDirection)
		end)
	end)

	describe("buildPixelArt", function()
		local RED = Color3.new(1, 0, 0)
		local BLUE = Color3.new(0, 0, 1)

		it("merges runs of the same colour into one part", function()
			local BuildUtil = loadBuildUtil()
			local parts = BuildUtil.buildPixelArt({
				rows = { "RRR.B" },
				palette = { R = RED, B = BLUE },
				origin = Vector3.new(0, 10, 0),
				pixelSize = 2,
				parent = workspace,
			})
			assert.equals(2, #parts)
			assert.equals(6, parts[1].Size.X) -- 3 pixels × 2 studs
			assert.equals(2, parts[1].Position.X) -- centre of pixels 1..3
			assert.equals(8, parts[2].Position.X) -- 5th pixel
			assert.equals(BLUE, parts[2].Color)
		end)

		it("skips characters missing from the palette", function()
			local BuildUtil = loadBuildUtil()
			local parts = BuildUtil.buildPixelArt({
				rows = { "...", ". ." },
				palette = { R = RED },
				origin = Vector3.new(0, 0, 0),
				parent = workspace,
			})
			assert.equals(0, #parts)
		end)

		it("lays rows downward along -up and pixels along right", function()
			local BuildUtil = loadBuildUtil()
			local parts = BuildUtil.buildPixelArt({
				rows = { "R", "R" },
				palette = { R = RED },
				origin = Vector3.new(0, 10, 0),
				pixelSize = 1,
				right = Vector3.new(0, 0, -1),
				up = Vector3.new(0, 1, 0),
				parent = workspace,
			})
			assert.equals(10, parts[1].Position.Y)
			assert.equals(9, parts[2].Position.Y)
			-- art facing +X: thickness runs along X
			assert.equals(0.5, parts[1].Size.X)
			assert.equals(1, parts[1].Size.Z)
		end)

		it("makes pixel parts decorative by default", function()
			local BuildUtil = loadBuildUtil()
			local parts = BuildUtil.buildPixelArt({
				rows = { "R" },
				palette = { R = { color = RED, material = "Neon" } },
				origin = Vector3.new(0, 0, 0),
				parent = workspace,
			})
			assert.is_false(parts[1].CanQuery)
			assert.equals("Neon", parts[1].Material)
		end)
	end)
end)
