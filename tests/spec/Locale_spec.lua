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

    -- -----------------------------------------------------------------------
    -- Stamps: shared world text that each client translates
    -- -----------------------------------------------------------------------
    describe("stamp", function()
        it("sets the English text, the key, the args and the tag on a label", function()
            local label = Instance.new("TextLabel")
            Locale.stamp(label, "food.Pizza")
            assert.equals("Pizza", label.Text)
            assert.equals("food.Pizza", label:GetAttribute("TextKey"))
            local found = false
            for _, inst in ipairs(game:GetService("CollectionService"):GetTagged(Locale.TAG)) do
                found = found or inst == label
            end
            assert.is_true(found)
        end)

        it("stores params as Arg_ attributes and clears stale ones", function()
            local label = Instance.new("TextLabel")
            Locale.stamp(label, "mystery.sleeps", { n = 3, extra = "x" })
            assert.equals("3 sleeps", label.Text)
            assert.equals(3, label:GetAttribute("Arg_n"))
            assert.equals("x", label:GetAttribute("Arg_extra"))
            Locale.stamp(label, "mystery.sleeps", { n = 1 })
            assert.equals("1 sleep", label.Text)
            assert.is_nil(label:GetAttribute("Arg_extra"))
            assert.same({ n = 1 }, Locale.argsOf(label))
        end)

        it("stamps a prompt's action and object text", function()
            local prompt = Instance.new("ProximityPrompt")
            Locale.stampPrompt(prompt, "prompt.pick_up", "food.Pizza")
            assert.equals("Pick Up", prompt.ActionText)
            assert.equals("Pizza", prompt.ObjectText)
            assert.equals("prompt.pick_up", prompt:GetAttribute("ActionKey"))
            assert.equals("food.Pizza", prompt:GetAttribute("ObjectKey"))
        end)

        it("leaves a prompt's object text alone when no key is given", function()
            local prompt = Instance.new("ProximityPrompt")
            prompt.ObjectText = "keep"
            Locale.stampPrompt(prompt, "prompt.pick_up", nil)
            assert.equals("keep", prompt.ObjectText)
            assert.is_nil(prompt:GetAttribute("ObjectKey"))
        end)

        it("stamps a tool's name and tooltip", function()
            local tool = Instance.new("Tool")
            Locale.stampKeys(tool, { TextKey = "food.Pizza" })
            assert.equals("Pizza", tool.Name)
        end)

        it("stamps a Humanoid's display name", function()
            local humanoid = Instance.new("Humanoid")
            Locale.stamp(humanoid, "food.Pizza")
            assert.equals("Pizza", humanoid.DisplayName)
        end)

        it("ignores an instance with no matching property", function()
            local part = Instance.new("Part")
            assert.has_no.errors(function()
                Locale.stamp(part, "food.Pizza")
            end)
        end)

        local function tagged(instance)
            for _, inst in ipairs(game:GetService("CollectionService"):GetTagged(Locale.TAG)) do
                if inst == instance then
                    return true
                end
            end
            return false
        end

        it("unstamps: keys, args and tag go, the text stays", function()
            local label = Instance.new("TextLabel")
            Locale.stamp(label, "mystery.sleeps", { n = 3 })
            Locale.unstamp(label)
            assert.equals("3 sleeps", label.Text)
            assert.is_nil(label:GetAttribute("TextKey"))
            assert.is_nil(label:GetAttribute("Arg_n"))
            assert.is_false(tagged(label))
            Locale.render(label, "ru")
            assert.equals("3 sleeps", label.Text)
        end)

        it("shows a key spec stamped and plain text unstamped", function()
            local label = Instance.new("TextLabel")
            Locale.show(label, { key = "mystery.sleeps", args = { n = 2 } })
            assert.equals("2 sleeps", label.Text)
            assert.is_true(tagged(label))
            Locale.show(label, "plain")
            assert.equals("plain", label.Text)
            assert.is_nil(label:GetAttribute("TextKey"))
            assert.is_false(tagged(label))
        end)
    end)

    describe("render", function()
        it("rewrites stamped text in the given language", function()
            local prompt = Instance.new("ProximityPrompt")
            Locale.stampPrompt(prompt, "prompt.pick_up", "food.Pizza")
            Locale.render(prompt, "ru")
            assert.equals("Пицца", prompt.ObjectText)
            assert.is_not.equals("Pick Up", prompt.ActionText)
            Locale.render(prompt, "en")
            assert.equals("Pick Up", prompt.ActionText)
        end)

        it("follows a key changed later (a local relabel)", function()
            local label = Instance.new("TextLabel")
            Locale.stamp(label, "food.Pizza")
            label:SetAttribute("TextKey", "food.Cake")
            Locale.render(label, "en")
            assert.equals("Cake", label.Text)
        end)

        it("does nothing for an instance without keys", function()
            local label = Instance.new("TextLabel")
            label.Text = "raw"
            Locale.render(label, "ru")
            assert.equals("raw", label.Text)
        end)
    end)

    describe("font", function()
        it("swaps fonts without Cyrillic letters in Russian only", function()
            assert.equals(Enum.Font.GothamBlack, Locale.font("ru", Enum.Font.FredokaOne))
            assert.equals(Enum.Font.Gotham, Locale.font("ru", Enum.Font.Kalam))
            assert.equals(Enum.Font.GothamBold, Locale.font("ru", Enum.Font.GothamBold))
            assert.equals(Enum.Font.FredokaOne, Locale.font("en", Enum.Font.FredokaOne))
        end)
    end)
end)
