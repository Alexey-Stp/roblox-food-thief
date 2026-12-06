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

    describe("start", function()
        -- getTranslator fails `failures` times, then hands out the translator
        local function flaky(failures, translator)
            local calls = 0
            return function()
                calls = calls + 1
                if calls <= failures then
                    error("translator not ready")
                end
                return translator
            end, function()
                return calls
            end
        end

        it("retries a failed Translator request with growing waits, then follows it once", function()
            local translator = fakeTranslator("en-us")
            local getTranslator, calls = flaky(2, translator)
            local waits, chosen = {}, {}
            load().start(getTranslator, function(lang)
                table.insert(chosen, lang)
            end, function(seconds)
                table.insert(waits, seconds)
            end)
            assert.equals(3, calls())
            assert.is_true(waits[1] > 0 and waits[2] > waits[1], "waits grow")
            assert.equals(2, #waits)
            translator:_pick("ru-ru")
            assert.same({ "ru" }, chosen, "one listener")
        end)

        it("gives up after a few tries without erroring", function()
            local getTranslator, calls = flaky(math.huge, nil)
            local waits = {}
            local RobloxLanguage = load()
            assert.is_nil(RobloxLanguage.start(getTranslator, function() end, function(seconds)
                table.insert(waits, seconds)
            end))
            assert.equals(#RobloxLanguage.RETRY_DELAYS + 1, calls())
            assert.same(RobloxLanguage.RETRY_DELAYS, waits)
        end)

        it("sends nothing at start: the language at join stays a guess", function()
            local chosen = {}
            load().start(function()
                return fakeTranslator("ru-ru")
            end, function(lang)
                table.insert(chosen, lang)
            end, function() end)
            assert.same({}, chosen)
        end)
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
