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
            assert.equals(8, Config.CREATURE_SEARCH_WALK)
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

        it("maps the three hotel levels to wolf, bear and occultist", function()
            assert.are.same({ "wolf", "bear", "occultist" }, Config.CREATURE_LEVEL_KINDS)
        end)

        it("gives every kind the fields EnemyAI reads", function()
            assert.not_nil(Config.CREATURE_KINDS)
            for name, k in pairs(Config.CREATURE_KINDS) do
                for _, f in ipairs({ "hp", "damage", "windup", "attackRange", "recover", "speeds",
                                     "targets", "foodKnock", "knockback", "reward", "agent" }) do
                    assert.not_nil(k[f], name .. "." .. f)
                end
                assert.is_true(k.targets == "food" or k.targets == "any", name)
                assert.is_true(k.speeds.chase > k.speeds.wander, name)
                assert.equals(Config.SCORE_DEFEAT[name], k.reward.score)
                assert.is_number(k.knockback.horizontal, name)
                assert.is_number(k.knockback.up, name)
                assert.is_number(k.agent.radius, name)
                assert.is_number(k.agent.height, name)
            end
        end)

        it("has the castle kinds: knight, ghost and bat", function()
            local k = Config.CREATURE_KINDS
            local expected = {
                knight = { hp = 200, damage = 20, windup = 1.0, attackRange = 7, chase = 12, wander = 6,
                           targets = "any", foodKnock = 1, money = 40, score = 20, radius = 2.5, height = 7, flies = false },
                ghost = { hp = 60, damage = 5, windup = 0.7, attackRange = 6, chase = 18, wander = 8,
                          targets = "food", foodKnock = 0, money = 25, score = 10, radius = 2, height = 5, flies = true },
                bat = { hp = 30, damage = 5, windup = 0.5, attackRange = 5, chase = 22, wander = 12,
                        targets = "any", foodKnock = 0, money = 5, score = 3, radius = 1, height = 2, flies = true },
            }
            for name, e in pairs(expected) do
                local kind = k[name]
                assert.not_nil(kind, name)
                assert.are.same(
                    { e.hp, e.damage, e.windup, e.attackRange, 1.0, e.chase, e.wander, e.targets, e.foodKnock,
                      e.money, e.score, e.radius, e.height, e.flies },
                    { kind.hp, kind.damage, kind.windup, kind.attackRange, kind.recover, kind.speeds.chase,
                      kind.speeds.wander, kind.targets, kind.foodKnock, kind.reward.money, kind.reward.score,
                      kind.agent.radius, kind.agent.height, kind.flies },
                    name
                )
            end
            assert.are.same({ 20, 10, 3 }, { Config.SCORE_DEFEAT.knight, Config.SCORE_DEFEAT.ghost, Config.SCORE_DEFEAT.bat })
            assert.are.same({ horizontal = 50, up = 20 }, k.knight.knockback)
            assert.equals(0, k.bat.knockback.horizontal)
            assert.equals(0, k.bat.knockback.up)
        end)

        it("uses the user's damage and money: 10/15/20 and 10/20/35", function()
            local k = Config.CREATURE_KINDS
            assert.are.same({ 10, 15, 20 }, { k.wolf.damage, k.bear.damage, k.occultist.damage })
            assert.are.same({ 10, 20, 35 }, { k.wolf.reward.money, k.bear.reward.money, k.occultist.reward.money })
            assert.are.same({ 80, 120, 100 }, { k.wolf.hp, k.bear.hp, k.occultist.hp })
            assert.are.same({ 5, 10, 15 }, { Config.SCORE_DEFEAT.wolf, Config.SCORE_DEFEAT.bear, Config.SCORE_DEFEAT.occultist })
            assert.equals(0.7, k.wolf.windup)
        end)

        it("skin tweaks name real creature kinds and hold sane numbers", function()
            for kind, tweak in pairs(Config.CREATURE_SKINS) do
                assert.not_nil(Config.CREATURE_KINDS[kind], "CREATURE_SKINS." .. kind .. " is not a creature kind")
                assert.is_true(tweak.scale == nil or tweak.scale > 0, kind .. ".scale must be positive")
                assert.is_true(tweak.yaw == nil or type(tweak.yaw) == "number", kind .. ".yaw must be degrees")
                assert.is_true(tweak.lift == nil or type(tweak.lift) == "number", kind .. ".lift must be studs")
            end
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

        it("the highest jump stays under one hotel floor, so floors still need the stairs", function()
            -- Jump height in studs = JumpPower^2 / (2 * gravity), Roblox gravity 196.2
            local height = Config.MAX_JUMP_POWER ^ 2 / (2 * 196.2)
            assert.is_true(height < Config.FLOOR_HEIGHT, "max jump reaches " .. height .. " studs")
        end)

        it("shop steps divide the movement range evenly", function()
            assert.equals(0, (Config.MAX_WALK_SPEED - Config.DEFAULT_WALK_SPEED) % Config.SPEED_BOOST)
            assert.equals(0, (Config.MAX_JUMP_POWER - Config.DEFAULT_JUMP_POWER) % Config.JUMP_BOOST)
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
    -- Surfaces (BuildUtil.applySurface)
    -- -----------------------------------------------------------------------
    describe("SURFACES", function()
        local SLOTS = {
            "ground", "path", "snow", "hotelWall", "hotelFloor1", "hotelFloor2", "hotelFloor3",
            "hotelShaft", "castleWall", "castleFloor2", "castleFloor3", "castlePlatform", "castleRoof",
        }

        it("defines every slot the builders use", function()
            for _, slot in ipairs(SLOTS) do
                assert.not_nil(Config.SURFACES[slot], "missing surface slot " .. slot)
            end
        end)

        it("every surface has a material, a colour and a unique texture variant name", function()
            local seen = {}
            for slot, surface in pairs(Config.SURFACES) do
                assert.not_nil(surface.material, slot .. " has no material")
                assert.not_nil(surface.color, slot .. " has no color")
                assert.equals("string", type(surface.variant), slot .. " has no variant name")
                assert.is_nil(seen[surface.variant], slot .. " reuses the variant " .. surface.variant)
                seen[surface.variant] = true
            end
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
                -- Facing straight along X or Z: MysteryModels sizes parts for a cardinal face
                local x, z = math.abs(spot.face.X), math.abs(spot.face.Z)
                assert.equals(0, spot.face.Y, id)
                assert.is_true((x == 1 and z == 0) or (x == 0 and z == 1), id .. " faces a diagonal")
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

        it("lists child UserIds as positive whole numbers and pays one public finale reward", function()
            for _, userId in ipairs(Config.MYSTERY_CHILD_USER_IDS) do
                assert.is_true(type(userId) == "number" and userId > 0 and userId % 1 == 0, tostring(userId))
            end
            assert.same({ money = 20, score = 25 }, Config.MYSTERY_CLUE_REWARD)
            assert.is_true(Config.MYSTERY_FINALE_REWARD.money > 0)
            assert.is_nil(Config.MYSTERY_CHILD_REWARD, "one public reward for everyone")
            assert.is_true(Config.MYSTERY_TALK_COOLDOWN > 0)
        end)
    end)

    describe("story rewards", function()
        local StoryContent = require("src.shared.StoryContent")

        it("pays every quest step, and only quest steps", function()
            local ids = {}
            for _, step in ipairs(StoryContent.QUESTS) do
                ids[step.id] = true
                local reward = Config.QUEST_REWARDS[step.id]
                assert.is_table(reward, step.id)
                assert.is_true(reward.money > 0, step.id)
                assert.is_true(reward.score > 0, step.id)
            end
            for id in pairs(Config.QUEST_REWARDS) do
                assert.is_true(ids[id] == true, "no quest step called " .. id)
            end
        end)

        it("pays a small reward for each of Pip's letters", function()
            assert.is_true(Config.LETTER_REWARD.money > 0)
            assert.is_true(Config.LETTER_REWARD.score > 0)
        end)

        it("gives a gift-only treat at the mystery finale", function()
            local found
            for _, ft in ipairs(Config.FOOD_TYPES) do
                if ft.name == Config.MYSTERY_GIFT_FOOD then
                    found = ft
                end
            end
            assert.is_table(found, "no food type called " .. tostring(Config.MYSTERY_GIFT_FOOD))
            assert.is_true(found.giftOnly)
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

    -- -----------------------------------------------------------------------
    -- Names players see have a Strings entry (both languages)
    -- -----------------------------------------------------------------------
    describe("localization", function()
        local Strings = require("src.shared.Strings")

        -- english: the English text the entry must have (nil: any)
        local function assertTranslated(key, english)
            local entry = Strings[key]
            assert.is_table(entry, key .. " is missing from Strings.lua")
            assert.is_true(type(entry.en) == "string" and #entry.en > 0, key .. " has no English text")
            if english then
                assert.equals(english, entry.en, key .. ": the English text must be the name itself")
            end
            assert.is_string(entry.ru, key .. " has no Russian text")
            assert.is_true(#entry.ru > 0, key .. " has empty Russian text")
        end

        it("names every food type", function()
            for _, ft in ipairs(Config.FOOD_TYPES) do
                assertTranslated("food." .. ft.name, ft.name)
            end
        end)

        it("names every creature kind", function()
            for kind in pairs(Config.CREATURE_KINDS) do
                assertTranslated("creature." .. kind)
            end
        end)

        it("names every hotel creature", function()
            for _, list in ipairs({
                Config.CREATURE_NAMES_WOLF,
                Config.CREATURE_NAMES_BEAR,
                Config.CREATURE_NAMES_OCCULTIST,
            }) do
                for _, name in ipairs(list) do
                    assertTranslated(require("src.shared.Locale").npcKey(name))
                end
            end
        end)
    end)

end)
