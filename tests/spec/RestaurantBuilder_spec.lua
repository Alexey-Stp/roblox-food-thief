-- RestaurantBuilder_spec.lua
-- Tests for RestaurantBuilder.lua: stair geometry, floor-slab openings,
-- elevator call buttons, restaurant interior elements, and build() structure.

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function loadConfig()
	package.loaded["src.server.modules.Config"] = nil
	return require("src.server.modules.Config")
end

local function loadBuilder()
	resetServices()
	resetWorkspace()
	package.loaded["src.server.modules.RestaurantBuilder"] = nil
	return require("src.server.modules.RestaurantBuilder")
end

-- Collect all instances parented anywhere under workspace that match a predicate.
local function findAll(predicate)
	local results = {}
	local function recurse(obj)
		for _, c in ipairs(obj._children) do
			if predicate(c) then
				table.insert(results, c)
			end
			if c._children then
				recurse(c)
			end
		end
	end
	recurse(workspace)
	return results
end

-- Collect all instances with a given Name prefix.
local function findByNamePrefix(prefix)
	return findAll(function(c) return string.sub(c.Name, 1, #prefix) == prefix end)
end

-- Return the first instance matching a name exactly.
local function findFirst(name)
	local all = findAll(function(c) return c.Name == name end)
	return all[1]
end

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------

describe("RestaurantBuilder", function()

	-- -----------------------------------------------------------------------
	-- Staircase geometry
	-- -----------------------------------------------------------------------
	describe("staircase geometry", function()

		it("each staircase uses exactly 12 steps", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			-- Steps are named e.g. "Stairs_F1_F2_Step1" ... "Stairs_F1_F2_Step12"
			local f1Steps = findByNamePrefix("Stairs_F1_F2_Step")
			assert.equals(12, #f1Steps, "F1→F2 staircase should have exactly 12 steps")

			local f2Steps = findByNamePrefix("Stairs_F2_F3_Step")
			assert.equals(12, #f2Steps, "F2→F3 staircase should have exactly 12 steps")
		end)

		it("step height × step count does not exceed FLOOR_HEIGHT", function()
			local Config = loadConfig()
			-- STAIR constants: 12 steps × 2 studs each = 24 studs
			local STEP_COUNT = 12
			local STEP_HEIGHT = 2
			assert.is_true(
				STEP_COUNT * STEP_HEIGHT <= Config.FLOOR_HEIGHT,
				("steps climb %d studs but FLOOR_HEIGHT is only %d"):format(
					STEP_COUNT * STEP_HEIGHT,
					Config.FLOOR_HEIGHT
				)
			)
		end)

		it("F1→F2 staircase has a landing Part", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local landing = findFirst("Stairs_F1_F2_Landing")
			assert.not_nil(landing, "F1→F2 staircase should have a landing Part")
			assert.is_true(landing.Anchored, "landing should be anchored")
		end)

		it("F2→F3 staircase has a landing Part", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local landing = findFirst("Stairs_F2_F3_Landing")
			assert.not_nil(landing, "F2→F3 staircase should have a landing Part")
		end)

		it("stair steps are placed at increasing Y positions", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			-- Collect F1→F2 steps and verify ascending Y
			local steps = {}
			for i = 1, 12 do
				local s = findFirst("Stairs_F1_F2_Step" .. i)
				assert.not_nil(s, "missing step " .. i)
				table.insert(steps, s)
			end

			for i = 2, #steps do
				assert.is_true(
					steps[i].Position.Y > steps[i - 1].Position.Y,
					("step %d Y (%g) should be greater than step %d Y (%g)"):format(
						i,
						steps[i].Position.Y,
						i - 1,
						steps[i - 1].Position.Y
					)
				)
			end
		end)

		it("top of last F1→F2 step does not exceed F2 slab Y", function()
			local Config = loadConfig()
			-- STAIR_STEP_COUNT=12, STAIR_STEP_HEIGHT=2, startY = cy + 0.5
			-- Zero-indexed loop: last step is i=11 (STEP_COUNT-1).
			-- Its top face = startY + (STEP_COUNT-1)*STEP_HEIGHT + STEP_HEIGHT
			--              = startY + STEP_COUNT * STEP_HEIGHT  (simplified)
			local GEOMETRY_TOLERANCE = 0.01 -- floating-point tolerance for geometry comparisons (studs)
			local cy = Config.HOTEL_CENTER.Y
			local fh = Config.FLOOR_HEIGHT
			local startY = cy + 0.5
			local STEP_COUNT = 12
			local STEP_HEIGHT = 2
			-- Top face of the last step (step i = STEP_COUNT-1 in the 0-based loop):
			--   centre Y = startY + (STEP_COUNT-1)*STEP_HEIGHT + STEP_HEIGHT/2
			--   top face = centre Y + STEP_HEIGHT/2 = startY + STEP_COUNT * STEP_HEIGHT
			local lastStepTopY = startY + STEP_COUNT * STEP_HEIGHT
			-- F2 slab bottom face (slab centred at cy+fh, height 1 → bottom at cy+fh-0.5)
			local slabBottomY = cy + fh - 0.5
			assert.is_true(
				lastStepTopY <= slabBottomY + GEOMETRY_TOLERANCE,
				("last step top Y (%g) must be at or below slab bottom Y (%g)"):format(
					lastStepTopY,
					slabBottomY
				)
			)
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Floor-slab openings (buildSlabWithOpenings)
	-- -----------------------------------------------------------------------
	describe("floor slabs", function()

		it("floor slab parts exist after build()", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local slabs = findByNamePrefix("Slab")
			assert.is_true(#slabs > 0, "expected floor slab parts to be created")
		end)

		it("each slab Part is anchored and is the floor surface of the level above", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local slabs = findByNamePrefix("Slab")
			for _, s in ipairs(slabs) do
				assert.is_true(s.Anchored, "slab " .. s.Name .. " should be anchored")
				-- Slab1 is floor 2's floor, Slab2 floor 3's
				local level = tonumber(string.sub(s.Name, 5)) + 1
				local surface = Config.SURFACES["hotelFloor" .. level]
				assert.equals(surface.material, s.Material, "slab " .. s.Name .. " material")
				assert.equals(surface.variant, s.MaterialVariant, "slab " .. s.Name .. " texture slot")
			end
		end)

		it("no slab part occupies the lift shaft centre position", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local cx = Config.HOTEL_CENTER.X
			local cz = Config.HOTEL_CENTER.Z
			local hw = Config.HOTEL_SIZE.X / 2
			local liftEX = cx + hw - 25
			local tolerance = 8 -- half of shaft opening

			local slabs = findByNamePrefix("Slab1") -- F1→F2 slab
			for _, s in ipairs(slabs) do
				local sx = s.Position.X
				local sz = s.Position.Z
				local inShaftX = sx > liftEX - tolerance and sx < liftEX + tolerance
				local inShaftZ = sz > cz - tolerance and sz < cz + tolerance
				assert.is_false(
					inShaftX and inShaftZ,
					"slab part at (" .. sx .. "," .. sz .. ") overlaps with east lift shaft centre"
				)
			end
		end)

		it("no slab part occupies the F1→F2 staircase opening centre", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local cx = Config.HOTEL_CENTER.X
			local cz = Config.HOTEL_CENTER.Z
			-- Stair centre: X ≈ cx-50+12, Z = cz+130
			local stairCX = cx - 50 + 12
			local stairCZ = cz + 130
			local tol = 8

			local slabs = findByNamePrefix("Slab1")
			for _, s in ipairs(slabs) do
				local sx = s.Position.X
				local sz = s.Position.Z
				local inStairX = sx > stairCX - tol and sx < stairCX + tol
				local inStairZ = sz > stairCZ - tol and sz < stairCZ + tol
				assert.is_false(
					inStairX and inStairZ,
					"slab part at (" .. sx .. "," .. sz .. ") overlaps with F1→F2 stair opening"
				)
			end
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Elevator call buttons
	-- -----------------------------------------------------------------------
	describe("elevator call buttons", function()

		it("east lift has two call button Parts (one per served floor)", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local btns = findByNamePrefix("LiftCallBtn_east")
			assert.equals(2, #btns, "east lift should have exactly 2 call buttons")
		end)

		it("west lift has two call button Parts", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local btns = findByNamePrefix("LiftCallBtn_west")
			assert.equals(2, #btns, "west lift should have exactly 2 call buttons")
		end)

		it("each call button has a ProximityPrompt child", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local btns = findByNamePrefix("LiftCallBtn_")
			assert.is_true(#btns > 0, "expected call buttons to exist")
			for _, btn in ipairs(btns) do
				local prompt = nil
				for _, child in ipairs(btn._children) do
					if child.ClassName == "ProximityPrompt" then
						prompt = child
					end
				end
				assert.not_nil(prompt, "call button " .. btn.Name .. " should have a ProximityPrompt")
				assert.equals("Call Lift", prompt.ActionText)
			end
		end)

		it("call buttons are not collidable (CanCollide = false)", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local btns = findByNamePrefix("LiftCallBtn_")
			for _, btn in ipairs(btns) do
				assert.is_false(btn.CanCollide, btn.Name .. " should have CanCollide = false")
			end
		end)

		it("triggering a call button does not error when lift is not moving", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local btns = findByNamePrefix("LiftCallBtn_east")
			assert.is_true(#btns > 0, "expected at least one east call button")

			local btn = btns[1]
			local prompt = nil
			for _, child in ipairs(btn._children) do
				if child.ClassName == "ProximityPrompt" then
					prompt = child
				end
			end
			assert.not_nil(prompt)

			-- Firing should complete without error (task.spawn is a no-op in tests)
			assert.has_no.errors(function()
				prompt.Triggered._fire(prompt.Triggered, { Name = "TestPlayer" })
			end)
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Restaurant interior elements
	-- -----------------------------------------------------------------------
	describe("restaurant interior", function()

		it("build() creates dining chairs for each floor", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			-- There should be chairs on every floor
			for f = 1, Config.FLOOR_COUNT do
				local chairs = findAll(function(c)
					return string.sub(c.Name, 1, #("Chair_F" .. f)) == "Chair_F" .. f
				end)
				assert.is_true(
					#chairs > 0,
					"floor " .. f .. " should have at least one chair"
				)
			end
		end)

		it("each floor has a bar counter", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			for f = 1, Config.FLOOR_COUNT do
				local bar = findFirst("BarCounter_F" .. f)
				assert.not_nil(bar, "floor " .. f .. " should have a BarCounter Part")
				assert.is_true(bar.Anchored)
			end
		end)

		it("each floor has wall paintings", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			for f = 1, Config.FLOOR_COUNT do
				local paintings = findAll(function(c)
					return string.sub(c.Name, 1, #("Painting_F" .. f)) == "Painting_F" .. f
				end)
				assert.is_true(
					#paintings > 0,
					"floor " .. f .. " should have at least one wall painting"
				)
			end
		end)

		it("tables have a food position entry for each table", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local _, positions = RB.build(Config)

			for f = 1, Config.FLOOR_COUNT do
				assert.not_nil(positions[f], "floor " .. f .. " food positions should not be nil")
				assert.equals(
					Config.TABLES_PER_FLOOR[f],
					#positions[f],
					("floor %d should have %d food positions"):format(f, Config.TABLES_PER_FLOOR[f])
				)
			end
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Exterior environment
	-- -----------------------------------------------------------------------
	describe("indoor lighting", function()

		-- The ceiling grid used Brightness 12 / Range 90 under a 25-stud
		-- ceiling: every light reached the floor near full strength and the
		-- middle of each floor washed out to white
		it("ceiling lights are soft: brightness at most 2, range at most 60", function()
			local RB = loadBuilder()
			RB.build(loadConfig())
			local anchors = findByNamePrefix("CeilingLight_F")
			assert.equals(9 * 3, #anchors, "a 3×3 grid per floor")
			for _, anchor in ipairs(anchors) do
				local light = anchor:FindFirstChildOfClass("PointLight")
				assert.is_not_nil(light, anchor.Name)
				assert.is_true(light.Brightness <= 2, anchor.Name .. " brightness " .. tostring(light.Brightness))
				assert.is_true(light.Range <= 60, anchor.Name .. " range " .. tostring(light.Range))
			end
		end)
	end)

	describe("exterior environment", function()

		-- The old outdoor staircase on the east wall climbed away from the
		-- hotel into mid-air and ended against floor 2's wall, which has no
		-- door; the indoor stairs and lifts connect the floors
		it("build() makes no outdoor staircase", function()
			local RB = loadBuilder()
			RB.build(loadConfig())
			for _, prefix in ipairs({ "ExtStep_", "ExtStairLanding", "ExtRail" }) do
				assert.equals(0, #findByNamePrefix(prefix), prefix)
			end
		end)

		it("build() creates an entrance path", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local pathParts = findByNamePrefix("EntrancePath_")
			assert.is_true(#pathParts > 0, "expected entrance path segments to be created")
		end)

		it("entrance path parts use the path surface", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local pathParts = findByNamePrefix("EntrancePath_")
			for _, p in ipairs(pathParts) do
				assert.equals(Config.SURFACES.path.material, p.Material, p.Name .. " should use the path material")
				assert.equals(Config.SURFACES.path.variant, p.MaterialVariant, p.Name .. " should use the Path slot")
			end
		end)

		it("build() creates a river Part", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local river = findFirst("River")
			assert.not_nil(river, "expected a River Part to be created")
			assert.is_true(river.Transparency > 0, "river should be semi-transparent")
			assert.is_false(river.CanCollide, "river should not be collidable")
		end)

		it("the ground, hills, hotel walls, ground floor and lift shafts use their surfaces", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local expected = {
				{ findFirst("Ground"), "ground" },
				{ findFirst("Hill"), "ground" },
				{ findFirst("NorthWall"), "hotelWall" },
				{ findFirst("WestWallS"), "hotelWall" },
				{ findFirst("GroundFloor"), "hotelFloor1" },
				{ findByNamePrefix("LiftShaft_")[1], "hotelShaft" },
			}
			for _, pair in ipairs(expected) do
				local part, slot = pair[1], pair[2]
				assert.not_nil(part, "missing part for " .. slot)
				assert.equals(Config.SURFACES[slot].material, part.Material, part.Name .. " material")
				assert.equals(Config.SURFACES[slot].variant, part.MaterialVariant, part.Name .. " texture slot")
			end
		end)

		it("build() creates hill Parts", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local hills = findAll(function(c) return c.Name == "Hill" end)
			assert.is_true(#hills > 0, "expected at least one Hill Part to be created")
		end)

		it("build() bridges the river with a walkable deck and ramps", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			RB.build(Config)

			local river = findFirst("River")
			local bridge = findFirst("RiverBridge")
			assert.not_nil(bridge, "expected a RiverBridge")
			assert.is_true(bridge.CanCollide, "the deck must be walkable")
			-- The deck reaches both banks...
			local deckMin = bridge.Position.Z - bridge.Size.Z / 2
			local deckMax = bridge.Position.Z + bridge.Size.Z / 2
			assert.is_true(deckMin <= river.Position.Z - river.Size.Z / 2, "the deck must reach the south bank")
			assert.is_true(deckMax >= river.Position.Z + river.Size.Z / 2, "the deck must reach the north bank")
			-- ...and a solid ramp, in line with it, meets each end
			local ramps = findAll(function(c) return c.Name == "RiverBridgeRamp" end)
			assert.equals(2, #ramps)
			for _, deckEnd in ipairs({ deckMin, deckMax }) do
				local met = false
				for _, ramp in ipairs(ramps) do
					local touches = math.abs(ramp.Position.Z - ramp.Size.Z / 2 - deckEnd) < 0.01
						or math.abs(ramp.Position.Z + ramp.Size.Z / 2 - deckEnd) < 0.01
					if touches and ramp.CanCollide and math.abs(ramp.Position.X - bridge.Position.X) < 0.01 then
						met = true
					end
				end
				assert.is_true(met, "no ramp meets the deck end at Z " .. deckEnd)
			end
		end)
	end)

	-- -----------------------------------------------------------------------
	-- build() return value contract
	-- -----------------------------------------------------------------------
	describe("build() contract", function()

		it("returns a hotel Model and floor food positions table", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local hotel, positions = RB.build(Config)

			assert.not_nil(hotel, "build() should return the hotel model")
			assert.equals("Model", hotel.ClassName)
			assert.not_nil(positions, "build() should return floorFoodPositions")
		end)

		it("returns letter spots for the hotel painting and the river bridge", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local _, _, anchors = RB.build(Config)

			assert.equals("Vector3", typeof(anchors.hotel_painting_f2))
			assert.equals("Vector3", typeof(anchors.river_bridge))
			local f2Floor = Config.FLOOR_HEIGHT + 0.5
			assert.is_true(anchors.hotel_painting_f2.Y > f2Floor, "on floor 2")
			assert.is_true(anchors.hotel_painting_f2.Y < f2Floor + Config.FLOOR_HEIGHT, "below floor 3")
			local deck = findFirst("RiverBridge")
			local spot = anchors.river_bridge
			assert.is_true(math.abs(spot.X - deck.Position.X) <= deck.Size.X / 2, "under the deck (X)")
			assert.is_true(math.abs(spot.Z - deck.Position.Z) <= deck.Size.Z / 2, "under the deck (Z)")
			assert.is_true(spot.Y < deck.Position.Y - deck.Size.Y / 2, "below the deck")
		end)

		it("hotel is parented to workspace", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local hotel = RB.build(Config)

			local found = workspace:FindFirstChild("GrandHotel")
			assert.not_nil(found, "GrandHotel model should be in workspace")
		end)

		it("floorFoodPositions has one sub-table per floor", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local _, positions = RB.build(Config)

			assert.equals(Config.FLOOR_COUNT, #positions)
		end)

		it("each floorFoodPositions entry has the expected count", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local _, positions = RB.build(Config)

			for f = 1, Config.FLOOR_COUNT do
				assert.equals(
					Config.TABLES_PER_FLOOR[f],
					#positions[f],
					("floor %d should have %d entries"):format(f, Config.TABLES_PER_FLOOR[f])
				)
			end
		end)

		it("each food position entry has a position and foodType", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local _, positions = RB.build(Config)

			for f = 1, Config.FLOOR_COUNT do
				for _, entry in ipairs(positions[f]) do
					assert.not_nil(entry.position, "food position entry must have a position")
					assert.not_nil(entry.foodType, "food position entry must have a foodType")
					assert.not_nil(entry.foodType.name)
					assert.not_nil(entry.foodType.sellPrice)
				end
			end
		end)

		it("never puts gift-only Christmas treats on tables", function()
			local RB = loadBuilder()
			local Config = loadConfig()
			local _, positions = RB.build(Config)

			for f = 1, Config.FLOOR_COUNT do
				for _, entry in ipairs(positions[f]) do
					assert.is_falsy(entry.foodType.giftOnly, entry.foodType.name .. " is gift-only")
				end
			end
		end)
	end)

	-- -----------------------------------------------------------------------
	-- Interaction debounces (os.clock starts near 0 on a fresh server)
	-- -----------------------------------------------------------------------
	describe("debounces", function()
		local realClock = os.clock
		local fakeTime = 0

		before_each(function()
			fakeTime = 0
			os.clock = function()
				return fakeTime
			end
		end)

		after_each(function()
			os.clock = realClock
		end)

		local function findPrompt(objectText)
			return findAll(function(c)
				return c.ClassName == "ProximityPrompt" and c.ObjectText == objectText
			end)[1]
		end

		local function press(prompt)
			prompt.Triggered._fire(prompt.Triggered, nil)
		end

		it("a door opens on the first press at clock 0 and ignores presses within DOOR_DEBOUNCE", function()
			local Config = loadConfig()
			local RB = loadBuilder()
			RB.build(Config)
			local prompt = findPrompt("Hotel Door")
			local door = prompt.Parent

			press(prompt)
			assert.is_false(door.CanCollide)
			press(prompt)
			assert.is_false(door.CanCollide)

			fakeTime = Config.DOOR_DEBOUNCE + 0.1
			press(prompt)
			assert.is_true(door.CanCollide)
		end)

		it("the lift moves on the first press at clock 0 and ignores presses within LIFT_DEBOUNCE", function()
			local Config = loadConfig()
			local RB = loadBuilder()
			RB.build(Config)
			local prompt = findPrompt("Hotel Lift")
			local servo = prompt.Parent:FindFirstChild("LiftServo")

			press(prompt)
			local up = servo.TargetPosition
			assert.is_true(up > 0)
			press(prompt)
			assert.equals(up, servo.TargetPosition)

			fakeTime = Config.LIFT_DEBOUNCE + 0.1
			press(prompt)
			assert.equals(0, servo.TargetPosition)
		end)
	end)

end)
