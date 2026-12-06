-- LocaleStamp_spec.lua
-- Stamps: shared world text (prompts, labels, tools, NPC name tags) that the
-- server writes in English with its Strings keys, and that each client
-- re-renders in its own language.

local function freshLocaleStamp()
    package.loaded["src.shared.Locale"] = nil
    package.loaded["src.shared.LocaleStamp"] = nil
    return require("src.shared.LocaleStamp")
end

describe("LocaleStamp", function()
    local LocaleStamp

    before_each(function()
        resetWorkspace()
        LocaleStamp = freshLocaleStamp()
    end)

    -- -----------------------------------------------------------------------
    -- Stamps: shared world text that each client translates
    -- -----------------------------------------------------------------------
    describe("stamp", function()
        it("sets the English text, the key and the tag on a label", function()
            local label = Instance.new("TextLabel")
            LocaleStamp.stamp(label, "food.Pizza")
            assert.equals("Pizza", label.Text)
            assert.equals("food.Pizza", label:GetAttribute("TextKey"))
            local found = false
            for _, inst in ipairs(game:GetService("CollectionService"):GetTagged(LocaleStamp.TAG)) do
                found = found or inst == label
            end
            assert.is_true(found)
        end)

        it("stores params as Arg_ attributes and clears stale ones", function()
            local label = Instance.new("TextLabel")
            LocaleStamp.stamp(label, "mystery.sleeps", { n = 3, extra = "x" })
            assert.equals("3 sleeps", label.Text)
            assert.equals(3, label:GetAttribute("Arg_n"))
            assert.equals("x", label:GetAttribute("Arg_extra"))
            LocaleStamp.stamp(label, "mystery.sleeps", { n = 1 })
            assert.equals("1 sleep", label.Text)
            assert.is_nil(label:GetAttribute("Arg_extra"))
            assert.same({ n = 1 }, LocaleStamp.paramsOf(label))
        end)

        it("stamps a prompt's action and object text", function()
            local prompt = Instance.new("ProximityPrompt")
            LocaleStamp.stampPrompt(prompt, "prompt.pick_up", "food.Pizza")
            assert.equals("Pick Up", prompt.ActionText)
            assert.equals("Pizza", prompt.ObjectText)
            assert.equals("prompt.pick_up", prompt:GetAttribute("ActionKey"))
            assert.equals("food.Pizza", prompt:GetAttribute("ObjectKey"))
        end)

        it("leaves a prompt's object text alone when no key is given", function()
            local prompt = Instance.new("ProximityPrompt")
            prompt.ObjectText = "keep"
            LocaleStamp.stampPrompt(prompt, "prompt.pick_up", nil)
            assert.equals("keep", prompt.ObjectText)
            assert.is_nil(prompt:GetAttribute("ObjectKey"))
        end)

        it("stamps a tool's name and tooltip", function()
            local tool = Instance.new("Tool")
            LocaleStamp.stampKeys(tool, { TextKey = "food.Pizza" })
            assert.equals("Pizza", tool.Name)
        end)

        it("stamps an NPC name tag that English leaves to the model's own name", function()
            local humanoid = Instance.new("Humanoid")
            assert.is_true(LocaleStamp.stampName(humanoid, "Officer Rex"))
            assert.equals("npc.Officer Rex", humanoid:GetAttribute("NameKey"))
            assert.equals("", humanoid.DisplayName)
            LocaleStamp.render(humanoid, "ru")
            assert.equals("Офицер Рекс", humanoid.DisplayName)
            LocaleStamp.render(humanoid, "en")
            assert.equals("", humanoid.DisplayName)
        end)

        it("keys a numbered NPC by its name without the number", function()
            local humanoid = Instance.new("Humanoid")
            LocaleStamp.stampName(humanoid, "Growler3")
            assert.equals("npc.Growler", humanoid:GetAttribute("NameKey"))
        end)

        it("leaves an NPC whose name has no string unstamped", function()
            local humanoid = Instance.new("Humanoid")
            assert.is_false(LocaleStamp.stampName(humanoid, "Nobody"))
            assert.is_nil(humanoid:GetAttribute("NameKey"))
        end)

        it("ignores an instance with no matching property", function()
            local part = Instance.new("Part")
            assert.has_no.errors(function()
                LocaleStamp.stamp(part, "food.Pizza")
            end)
        end)

        local function tagged(instance)
            for _, inst in ipairs(game:GetService("CollectionService"):GetTagged(LocaleStamp.TAG)) do
                if inst == instance then
                    return true
                end
            end
            return false
        end

        it("unstamps: keys, params and tag go, the text stays", function()
            local label = Instance.new("TextLabel")
            LocaleStamp.stamp(label, "mystery.sleeps", { n = 3 })
            LocaleStamp.unstamp(label)
            assert.equals("3 sleeps", label.Text)
            assert.is_nil(label:GetAttribute("TextKey"))
            assert.is_nil(label:GetAttribute("Arg_n"))
            assert.is_false(tagged(label))
            LocaleStamp.render(label, "ru")
            assert.equals("3 sleeps", label.Text)
        end)

        it("shows a key spec stamped and plain text unstamped", function()
            local label = Instance.new("TextLabel")
            LocaleStamp.show(label, { key = "mystery.sleeps", params = { n = 2 } })
            assert.equals("2 sleeps", label.Text)
            assert.is_true(tagged(label))
            LocaleStamp.show(label, "plain")
            assert.equals("plain", label.Text)
            assert.is_nil(label:GetAttribute("TextKey"))
            assert.is_false(tagged(label))
        end)
    end)

    describe("render", function()
        it("rewrites stamped text in the given language", function()
            local prompt = Instance.new("ProximityPrompt")
            LocaleStamp.stampPrompt(prompt, "prompt.pick_up", "food.Pizza")
            LocaleStamp.render(prompt, "ru")
            assert.equals("Пицца", prompt.ObjectText)
            assert.is_not.equals("Pick Up", prompt.ActionText)
            LocaleStamp.render(prompt, "en")
            assert.equals("Pick Up", prompt.ActionText)
        end)

        it("follows a key changed later (a local relabel)", function()
            local label = Instance.new("TextLabel")
            LocaleStamp.stamp(label, "food.Pizza")
            label:SetAttribute("TextKey", "food.Cake")
            LocaleStamp.render(label, "en")
            assert.equals("Cake", label.Text)
        end)

        it("does nothing for an instance without keys", function()
            local label = Instance.new("TextLabel")
            label.Text = "raw"
            LocaleStamp.render(label, "ru")
            assert.equals("raw", label.Text)
        end)
    end)

    describe("font", function()
        it("swaps fonts without Cyrillic letters in Russian only", function()
            assert.equals(Enum.Font.GothamBlack, LocaleStamp.font("ru", Enum.Font.FredokaOne))
            assert.equals(Enum.Font.Gotham, LocaleStamp.font("ru", Enum.Font.Kalam))
            assert.equals(Enum.Font.GothamBold, LocaleStamp.font("ru", Enum.Font.GothamBold))
            assert.equals(Enum.Font.FredokaOne, LocaleStamp.font("en", Enum.Font.FredokaOne))
        end)
    end)
end)
