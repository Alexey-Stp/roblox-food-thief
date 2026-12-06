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

	describe("cross", function()
		it("computes the right-handed cross product", function()
			local BuildUtil = loadBuildUtil()
			local c = BuildUtil.cross(Vector3.new(1, 0, 0), Vector3.new(0, 1, 0))
			assert.equals(0, c.X)
			assert.equals(0, c.Y)
			assert.equals(1, c.Z)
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
