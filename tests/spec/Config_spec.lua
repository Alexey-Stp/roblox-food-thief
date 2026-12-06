-- Config_spec.lua
-- Pure unit tests for Config.lua.
-- RobloxMock.lua (loaded as busted helper) provides Vector3 and BrickColor
-- so Config can be required without Roblox Studio.

local Config = require("src.server.modules.Config")

describe("Config", function()

    -- -----------------------------------------------------------------------
    -- World constants
    -- -----------------------------------------------------------------------
    describe("world constants", function()
        it("FLOOR_HEIGHT is 25", function()
            assert.equals(25, Config.FLOOR_HEIGHT)
        end)

        it("FLOOR_COUNT is 3", function()
            assert.equals(3, Config.FLOOR_COUNT)
        end)

        it("HOTEL_SIZE Y equals FLOOR_HEIGHT * FLOOR_COUNT", function()
            assert.equals(Config.FLOOR_HEIGHT * Config.FLOOR_COUNT, Config.HOTEL_SIZE.Y)
        end)

        it("WALL_THICKNESS is positive", function()
            assert.is_true(Config.WALL_THICKNESS > 0)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Enemy behaviour
    -- -----------------------------------------------------------------------
    describe("enemy behaviour", function()
        it("DETECTION_RANGE is 80", function()
            assert.equals(80, Config.DETECTION_RANGE)
        end)

        it("HIT_DAMAGE is 15", function()
            assert.equals(15, Config.HIT_DAMAGE)
        end)

        it("HIT_DEBOUNCE is positive", function()
            assert.is_true(Config.HIT_DEBOUNCE > 0)
        end)

        it("has the creature and reading-grace tuning values", function()
            assert.equals(12, Config.CREATURE_HEARING_RANGE)
            assert.equals(12, Config.CREATURE_SAFE_RADIUS)
            assert.equals(0.4, Config.CREATURE_STAGGER)
            assert.equals(10, Config.CREATURE_HELPER_WINDOW)
            assert.equals(4, Config.CREATURE_SEARCH_TIME)
            assert.equals(2.5, Config.READING_GRACE_PER_LINE)
            assert.equals(4, Config.READING_GRACE_MIN)
            assert.equals(12, Config.READING_GRACE_MAX)
            assert.equals(20, Config.READING_GRACE_COOLDOWN)
            assert.equals(60, Config.DROPPED_FOOD_LIFETIME)
        end)

        it("CREATURES_PER_LEVEL is 3", function()
            assert.equals(3, Config.CREATURES_PER_LEVEL)
        end)

        it("each LEVEL_SPEEDS entry has chase > wander", function()
            for i, speeds in ipairs(Config.LEVEL_SPEEDS) do
                assert.is_true(
                    speeds.chase > speeds.wander,
                    ("LEVEL_SPEEDS[%d]: chase (%d) must be > wander (%d)"):format(
                        i, speeds.chase, speeds.wander
                    )
                )
            end
        end)

        it("LEVEL_SPEEDS has exactly 3 entries (one per floor)", function()
            assert.equals(3, #Config.LEVEL_SPEEDS)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Food mechanics
    -- -----------------------------------------------------------------------
    describe("food mechanics", function()
        it("FOOD_RESPAWN_TIME is positive", function()
            assert.is_true(Config.FOOD_RESPAWN_TIME > 0)
        end)

        it("MULTIPLIER_TIME is 60", function()
            assert.equals(60, Config.MULTIPLIER_TIME)
        end)

        it("MULTIPLIER_FACTOR is 2", function()
            assert.equals(2, Config.MULTIPLIER_FACTOR)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Score values
    -- -----------------------------------------------------------------------
    describe("score values", function()
        it("SCORE_STEAL is 10", function()
            assert.equals(10, Config.SCORE_STEAL)
        end)

        it("SCORE_STORE is 25", function()
            assert.equals(25, Config.SCORE_STORE)
        end)

        it("SCORE_COLLECT is 50", function()
            assert.equals(50, Config.SCORE_COLLECT)
        end)

        it("all score values are positive", function()
            assert.is_true(Config.SCORE_STEAL   > 0)
            assert.is_true(Config.SCORE_STORE   > 0)
            assert.is_true(Config.SCORE_COLLECT > 0)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Fridge / shop
    -- -----------------------------------------------------------------------
    describe("fridge and shop", function()
        it("FRIDGE_UPGRADE_BASE_COST is positive", function()
            assert.is_true(Config.FRIDGE_UPGRADE_BASE_COST > 0)
        end)

        it("FRIDGE_COUNT is positive", function()
            assert.is_true(Config.FRIDGE_COUNT > 0)
        end)

        it("FRIDGE_BONUS_PER_LEVEL is positive", function()
            assert.is_true(Config.FRIDGE_BONUS_PER_LEVEL > 0)
        end)

        it("default movement values are within the shop caps", function()
            assert.is_true(Config.DEFAULT_WALK_SPEED <= Config.MAX_WALK_SPEED)
            assert.is_true(Config.DEFAULT_JUMP_POWER <= Config.MAX_JUMP_POWER)
        end)

        it("MAX_FOOD_CARRIED is positive", function()
            assert.is_true(Config.MAX_FOOD_CARRIED > 0)
        end)

        it("SHOP_SPEED_COST is positive", function()
            assert.is_true(Config.SHOP_SPEED_COST > 0)
        end)

        it("SHOP_JUMP_COST is positive", function()
            assert.is_true(Config.SHOP_JUMP_COST > 0)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- FOOD_TYPES
    -- -----------------------------------------------------------------------
    describe("FOOD_TYPES", function()
        it("has 7 table foods and 2 gift-only Christmas treats", function()
            local tableFoods, gifts = 0, 0
            for _, ft in ipairs(Config.FOOD_TYPES) do
                if ft.giftOnly then gifts = gifts + 1 else tableFoods = tableFoods + 1 end
            end
            assert.equals(7, tableFoods)
            assert.equals(2, gifts)
        end)

        it("every entry has a non-empty name", function()
            for i, ft in ipairs(Config.FOOD_TYPES) do
                assert.is_string(ft.name, ("FOOD_TYPES[%d].name should be a string"):format(i))
                assert.is_true(#ft.name > 0, ("FOOD_TYPES[%d].name must not be empty"):format(i))
            end
        end)

        it("every entry has a color (BrickColor)", function()
            for i, ft in ipairs(Config.FOOD_TYPES) do
                assert.not_nil(ft.color, ("FOOD_TYPES[%d].color must not be nil"):format(i))
            end
        end)

        it("every entry has a size (Vector3)", function()
            for i, ft in ipairs(Config.FOOD_TYPES) do
                assert.not_nil(ft.size, ("FOOD_TYPES[%d].size must not be nil"):format(i))
                assert.is_true(
                    ft.size.X > 0 and ft.size.Y > 0 and ft.size.Z > 0,
                    ("FOOD_TYPES[%d].size components must be positive"):format(i)
                )
            end
        end)

        it("every table food has a non-empty texture string", function()
            for i, ft in ipairs(Config.FOOD_TYPES) do
                if not ft.giftOnly then
                assert.is_string(ft.texture, ("FOOD_TYPES[%d].texture should be a string"):format(i))
                assert.is_true(#ft.texture > 0, ("FOOD_TYPES[%d].texture must not be empty"):format(i))
                end
            end
        end)

        it("every entry has a valid rarity", function()
            local valid = { Common = true, Rare = true, Epic = true }
            for i, ft in ipairs(Config.FOOD_TYPES) do
                assert.is_true(valid[ft.rarity] == true, ("FOOD_TYPES[%d].rarity is invalid"):format(i))
            end
        end)

        it("every entry has a positive sellPrice", function()
            for i, ft in ipairs(Config.FOOD_TYPES) do
                assert.is_number(ft.sellPrice, ("FOOD_TYPES[%d].sellPrice should be a number"):format(i))
                assert.is_true(
                    ft.sellPrice > 0,
                    ("FOOD_TYPES[%d].sellPrice must be positive"):format(i)
                )
            end
        end)

        it("all food names are unique", function()
            local seen = {}
            for _, ft in ipairs(Config.FOOD_TYPES) do
                assert.is_nil(seen[ft.name], "Duplicate food name: " .. ft.name)
                seen[ft.name] = true
            end
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Door / lift debounce
    -- -----------------------------------------------------------------------
    -- -----------------------------------------------------------------------
    -- Christmas Mystery
    -- -----------------------------------------------------------------------
    describe("christmas mystery", function()
        local SPOTS = { "dog", "snowman", "cat", "bunny", "owl", "reindeer", "present", "sign" }

        it("opens the finale at midnight Central European time on Christmas Eve", function()
            assert.equals(1798066800, Config.MYSTERY_FINALE_AT)
            assert.equals(1, Config.MYSTERY_UTC_OFFSET_HOURS)
            assert.equals(0, (Config.MYSTERY_FINALE_AT + 3600) % 86400)
        end)

        it("has a spot for every clue, the present and the sign", function()
            for _, id in ipairs(SPOTS) do
                local spot = Config.MYSTERY_SPOTS[id]
                assert.not_nil(spot, id)
                assert.not_nil(spot.pos.X, id)
                assert.equals(0, spot.face.Y, id)
                assert.is_true(math.abs(spot.face.Magnitude - 1) < 0.01, id)
            end
        end)

        it("puts the cat on the hotel's ground floor and the other ground spots outside it", function()
            local c, half = Config.HOTEL_CENTER, Config.HOTEL_SIZE.X / 2
            local cat = Config.MYSTERY_SPOTS.cat.pos
            assert.is_true(math.abs(cat.X - c.X) < half and math.abs(cat.Z - c.Z) < half)
            assert.is_true(cat.Y < Config.FLOOR_HEIGHT)
            for _, id in ipairs({ "dog", "snowman", "bunny", "owl", "present", "sign" }) do
                local p = Config.MYSTERY_SPOTS[id].pos
                assert.is_true(math.max(math.abs(p.X - c.X), math.abs(p.Z - c.Z)) > half + 5, id)
            end
        end)

        it("puts the reindeer inside the Sky Castle", function()
            local p, box = Config.MYSTERY_SPOTS.reindeer.pos, Config.SKY_CASTLE_BOUNDS
            assert.is_true(p.X > box.min.X and p.X < box.max.X)
            assert.is_true(p.Y > box.min.Y and p.Y < box.max.Y)
            assert.is_true(p.Z > box.min.Z and p.Z < box.max.Z)
        end)

        it("keeps spots at least 8 studs apart", function()
            for i = 1, #SPOTS do
                for j = i + 1, #SPOTS do
                    local a, b = Config.MYSTERY_SPOTS[SPOTS[i]].pos, Config.MYSTERY_SPOTS[SPOTS[j]].pos
                    assert.is_true((a - b).Magnitude >= 8, SPOTS[i] .. " / " .. SPOTS[j])
                end
            end
        end)

        it("starts with no child UserIds, and pays the child more", function()
            assert.equals(0, #Config.MYSTERY_CHILD_USER_IDS)
            assert.same({ money = 20, score = 25 }, Config.MYSTERY_CLUE_REWARD)
            assert.is_true(Config.MYSTERY_FINALE_REWARD.money > 0)
            assert.is_true(Config.MYSTERY_CHILD_REWARD.money > Config.MYSTERY_FINALE_REWARD.money)
            assert.is_true(Config.MYSTERY_TALK_COOLDOWN > 0)
        end)
    end)

    describe("debounce times", function()
        it("DOOR_DEBOUNCE is positive", function()
            assert.is_true(Config.DOOR_DEBOUNCE > 0)
        end)

        it("LIFT_DEBOUNCE is positive", function()
            assert.is_true(Config.LIFT_DEBOUNCE > 0)
        end)

        it("LIFT_DEBOUNCE is longer than DOOR_DEBOUNCE", function()
            assert.is_true(Config.LIFT_DEBOUNCE > Config.DOOR_DEBOUNCE)
        end)
    end)

end)
