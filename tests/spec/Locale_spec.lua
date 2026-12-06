-- Locale_spec.lua
-- The shared language helper: which language a player sees, the string
-- formatter (params, @ references, plurals), story overlays and the stamps
-- that let each client translate shared world text.

local function freshLocale()
    package.loaded["src.shared.Locale"] = nil
    return require("src.shared.Locale")
end

describe("Locale", function()
    local Locale

    it("is pure text: no Roblox service, instance or enum (stamps live in LocaleStamp)", function()
        local file = assert(io.open("src/shared/Locale.lua", "rb"))
        local source = file:read("*a"):gsub("%-%-[^\n]*", "") -- code only
        file:close()
        for _, api in ipairs({ "GetService", "CollectionService", "Instance", "Enum%." }) do
            assert.is_nil(source:find(api), "Locale.lua uses " .. api)
        end
    end)

    before_each(function()
        resetWorkspace()
        Locale = freshLocale()
    end)

    -- -----------------------------------------------------------------------
    -- Which language a player sees
    -- -----------------------------------------------------------------------
    describe("guess", function()
        it("is Russian for any ru locale", function()
            assert.equals("ru", Locale.guess("ru-ru"))
            assert.equals("ru", Locale.guess("RU-RU"))
            assert.equals("ru", Locale.guess("ru"))
        end)

        it("is English for everything else", function()
            assert.equals("en", Locale.guess("en-us"))
            assert.equals("en", Locale.guess("uk-ua"))
            assert.equals("en", Locale.guess(""))
            assert.equals("en", Locale.guess(nil))
            assert.equals("en", Locale.guess(42))
        end)
    end)

    describe("of", function()
        it("prefers the Language attribute", function()
            local player = Instance.new("Player")
            player.LocaleId = "en-us"
            player:SetAttribute("Language", "ru")
            assert.equals("ru", Locale.of(player))
        end)

        it("ignores an unsupported attribute and falls back to the locale", function()
            local player = Instance.new("Player")
            player.LocaleId = "ru-ru"
            player:SetAttribute("Language", "xx")
            assert.equals("ru", Locale.of(player))
        end)

        it("is English for a player with nothing set", function()
            assert.equals("en", Locale.of(Instance.new("Player")))
        end)

        it("is nil-safe for plain-table players and nil", function()
            assert.equals("en", Locale.of({ UserId = 1 }))
            assert.equals("en", Locale.of(nil))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Plurals
    -- -----------------------------------------------------------------------
    describe("pluralIndex", function()
        it("has two English forms", function()
            assert.equals(1, Locale.pluralIndex("en", 1))
            assert.equals(2, Locale.pluralIndex("en", 0))
            assert.equals(2, Locale.pluralIndex("en", 2))
            assert.equals(2, Locale.pluralIndex("en", 11))
        end)

        it("has three Russian forms (one / few / many)", function()
            local cases = {
                [1] = 1, [21] = 1, [101] = 1,
                [2] = 2, [3] = 2, [4] = 2, [22] = 2, [34] = 2,
                [0] = 3, [5] = 3, [11] = 3, [12] = 3, [14] = 3, [19] = 3, [25] = 3, [111] = 3, [112] = 3,
            }
            for n, expected in pairs(cases) do
                assert.equals(expected, Locale.pluralIndex("ru", n), "n = " .. n)
            end
        end)
    end)

    -- -----------------------------------------------------------------------
    -- The formatter
    -- -----------------------------------------------------------------------
    describe("format", function()
        it("inserts named params", function()
            assert.equals("Sold 3 food for $40", Locale.format("Sold {n} food for ${money}", "en", { n = 3, money = 40 }))
        end)

        it("leaves a placeholder with no param untouched", function()
            assert.equals("Hi {who}", Locale.format("Hi {who}", "en", {}))
            assert.equals("Hi {who}", Locale.format("Hi {who}", "en", nil))
        end)

        it("picks plural forms by language", function()
            local en = "{n} {n|sleep|sleeps}"
            assert.equals("1 sleep", Locale.format(en, "en", { n = 1 }))
            assert.equals("18 sleeps", Locale.format(en, "en", { n = 18 }))
            local ru = "{n} {n|ночь|ночи|ночей}"
            assert.equals("1 ночь", Locale.format(ru, "ru", { n = 1 }))
            assert.equals("3 ночи", Locale.format(ru, "ru", { n = 3 }))
            assert.equals("11 ночей", Locale.format(ru, "ru", { n = 11 }))
            assert.equals("21 ночь", Locale.format(ru, "ru", { n = 21 }))
        end)

        it("resolves a param that is an @ reference in the same language", function()
            assert.equals("Gift: Пицца", Locale.format("Gift: {food}", "ru", { food = "@food.Pizza" }))
            assert.equals("Gift: Pizza", Locale.format("Gift: {food}", "en", { food = "@food.Pizza" }))
        end)

        it("formats a referenced template with the same params", function()
            assert.equals(
                "5 sleeps to go",
                Locale.format("{sleeps} to go", "en", { sleeps = "@mystery.sleeps", n = 5 })
            )
            assert.equals("2 ночи", Locale.format("{sleeps}", "ru", { sleeps = "@mystery.sleeps", n = 2 }))
        end)

        it("resolves inline {@key} references", function()
            assert.equals("Letter for Agata", Locale.format("Letter for {@story.CHILD_NAME}", "en", nil))
            assert.equals("Письмо для Агаты", Locale.format("Письмо для {@story.CHILD_FORMS.gen}", "ru", nil))
        end)

        it("stops a reference loop instead of hanging", function()
            local text = Locale.format("{x}", "en", { x = "@story.MISSING" })
            assert.is_string(text)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Lookups
    -- -----------------------------------------------------------------------
    describe("record", function()
        it("finds a record's translation by id", function()
            local S = require("src.shared.StoryContent")
            local step = S.QUESTS[1]
            local ru = Locale.record("ru", S, "QUESTS", step)
            assert.equals(step.id, ru.id)
            assert.equals(Locale.story("ru", S).QUESTS[1].title, ru.title)
            assert.is_not.equals(step.title, ru.title)
        end)

        it("gives back the record itself when the list has no such id", function()
            local S = require("src.shared.StoryContent")
            local fake = { id = "nope", title = "Fake" }
            assert.equals(fake, Locale.record("ru", S, "QUESTS", fake))
        end)
    end)

    describe("npcKey", function()
        it("is npc.<name> without a trailing number", function()
            assert.equals("npc.Growler", Locale.npcKey("Growler12"))
            assert.equals("npc.Officer Rex", Locale.npcKey("Officer Rex"))
        end)
    end)

    describe("ref", function()
        it("makes a param value that reads a key in the reader's language", function()
            assert.equals("В подарке: Пицца", Locale.format("В подарке: {food}", "ru", { food = Locale.ref("food.Pizza") }))
        end)
    end)

    describe("t", function()
        it("returns the string for the language", function()
            assert.equals("Pizza", Locale.t("en", "food.Pizza"))
            assert.equals("Пицца", Locale.t("ru", "food.Pizza"))
        end)

        it("treats an unknown language as English", function()
            assert.equals("Pizza", Locale.t("de", "food.Pizza"))
            assert.equals("Pizza", Locale.t(nil, "food.Pizza"))
        end)

        it("falls back to English when a translation is missing", function()
            local Strings = require("src.shared.Strings")
            Strings["test.only_en"] = { en = "Only English" }
            assert.equals("Only English", Locale.t("ru", "test.only_en"))
            Strings["test.only_en"] = nil
        end)

        it("counts sleeps with two English and three Russian forms", function()
            assert.equals("1 sleep", Locale.t("en", "mystery.sleeps", { n = 1 }))
            assert.equals("18 sleeps", Locale.t("en", "mystery.sleeps", { n = 18 }))
            assert.equals("1 ночь", Locale.t("ru", "mystery.sleeps", { n = 1 }))
            assert.equals("3 ночи", Locale.t("ru", "mystery.sleeps", { n = 3 }))
            assert.equals("18 ночей", Locale.t("ru", "mystery.sleeps", { n = 18 }))
            assert.equals("21 ночь", Locale.t("ru", "mystery.sleeps", { n = 21 }))
        end)

        it("returns an unknown key itself", function()
            assert.equals("no.such.key", Locale.t("ru", "no.such.key"))
        end)

        it("shows a key built from an id that has no string as the key itself", function()
            assert.equals("food.Mystery Meat", Locale.t("ru", "food.Mystery Meat"))
            assert.equals("npc.Zed", Locale.t("ru", "npc.Zed"))
            assert.equals("creature.dragon", Locale.t("en", "creature.dragon"))
        end)

        it("knows which keys have their own text", function()
            assert.is_true(Locale.has("food.Pizza"))
            assert.is_false(Locale.has("food.Mystery Meat"))
            assert.is_false(Locale.has("no.such.key"))
            assert.is_true(Locale.has("story.QUESTS.first_steal.title"))
            assert.is_false(Locale.has("story.QUESTS.nope.title"))
        end)

        it("reads story paths, by id or index", function()
            assert.equals("Become a Food Thief", Locale.t("en", "story.QUESTS.first_steal.title"))
            assert.equals("Become a Food Thief", Locale.t("en", "story.QUESTS.1.title"))
            assert.equals("Mystery Present", Locale.t("en", "story.MYSTERY.present.objectText"))
            assert.is_not.equals("Become a Food Thief", Locale.t("ru", "story.QUESTS.first_steal.title"))
        end)

        it("formats story templates", function()
            assert.equals(
                "🎁 The tag says: Solve the mystery first! (2/6 clues)",
                Locale.t("en", "story.MYSTERY.present.notYet", { found = 2, total = 6 })
            )
        end)

        it("does not read a story path that ends on a table of records", function()
            assert.equals("story.QUESTS", Locale.t("en", "story.QUESTS"))
        end)

        it("reads a list of lines as one text, a blank line between them", function()
            local StoryContent = require("src.shared.StoryContent")
            local lines = StoryContent.MYSTERY.clues[1].lines
            assert.equals(table.concat(lines, "\n\n"), Locale.t("en", "story.MYSTERY.clues.dog.lines"))
            assert.is_true(Locale.has("story.MYSTERY.clues.dog.lines"))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Story overlays
    -- -----------------------------------------------------------------------
    describe("story", function()
        it("is the base itself in English", function()
            local StoryContent = require("src.shared.StoryContent")
            assert.equals(StoryContent, Locale.story("en"))
        end)

        it("keeps ids and structure in Russian and is cached", function()
            local StoryContent = require("src.shared.StoryContent")
            local ru = Locale.story("ru")
            assert.equals(#StoryContent.QUESTS, #ru.QUESTS)
            for i, step in ipairs(StoryContent.QUESTS) do
                assert.equals(step.id, ru.QUESTS[i].id)
                assert.equals(step.trigger, ru.QUESTS[i].trigger)
            end
            assert.equals(StoryContent.CHILD_NAME, ru.CHILD_NAME)
            assert.equals(ru, Locale.story("ru"))
        end)

        it("merges records by id, lines as whole arrays and leaves missing text in English", function()
            local base = {
                LIST = { { id = "a", title = "A", kind = "x" }, { id = "b", title = "B" } },
                LINES = { "one", "two" },
                MAP = { hello = "Hello", bye = "Bye" },
            }
            local merged = Locale._merge(base, {
                LIST = { b = { title = "Б" } },
                LINES = { "раз" },
                MAP = { hello = "Привет" },
            })
            assert.equals("A", merged.LIST[1].title)
            assert.equals("x", merged.LIST[1].kind)
            assert.equals("Б", merged.LIST[2].title)
            assert.equals("b", merged.LIST[2].id)
            assert.same({ "раз" }, merged.LINES)
            assert.equals("Привет", merged.MAP.hello)
            assert.equals("Bye", merged.MAP.bye)
            assert.equals("B", base.LIST[2].title) -- the base is never changed
        end)

        it("gives a fake base back in English when nothing matches", function()
            local fake = { QUESTS = { { id = "zzz", title = "Z" } } }
            assert.equals("Z", Locale.story("ru", fake).QUESTS[1].title)
        end)
    end)
end)
