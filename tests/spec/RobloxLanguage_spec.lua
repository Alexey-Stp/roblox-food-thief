-- RobloxLanguage: a language picked in Roblox's own menu (Esc → Settings)
-- changes the player's Translator LocaleId; the game takes it as the
-- player's language choice.

local function load()
    package.loaded["src.client.RobloxLanguage"] = nil
    return require("src.client.RobloxLanguage")
end

-- A Translator whose LocaleId the "menu" can change
local function fakeTranslator(localeId)
    local signals = {}
    local translator = { LocaleId = localeId }
    function translator:GetPropertyChangedSignal(property)
        signals[property] = signals[property] or makeSignal()
        return signals[property]
    end
    function translator:_pick(newLocaleId)
        self.LocaleId = newLocaleId
        if signals.LocaleId then
            signals.LocaleId:_fire()
        end
    end
    return translator
end

describe("RobloxLanguage", function()
    it("sends Russian when the player picks Русский in Roblox's menu", function()
        local translator = fakeTranslator("en-us")
        local chosen = {}
        load().follow(translator, function(lang)
            table.insert(chosen, lang)
        end)
        translator:_pick("ru-ru")
        assert.same({ "ru" }, chosen)
    end)

    it("sends English for English and for any language the game lacks", function()
        local translator = fakeTranslator("ru-ru")
        local chosen = {}
        load().follow(translator, function(lang)
            table.insert(chosen, lang)
        end)
        translator:_pick("en-us")
        translator:_pick("es-es")
        assert.same({ "en", "en" }, chosen)
    end)

    it("sends nothing until the player picks", function()
        local chosen = {}
        load().follow(fakeTranslator("ru-ru"), function(lang)
            table.insert(chosen, lang)
        end)
        -- The language at join stays a guess, so a saved ⚙ choice still wins
        assert.same({}, chosen)
    end)
end)
