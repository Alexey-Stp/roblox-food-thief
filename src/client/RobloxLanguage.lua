-- RobloxLanguage.lua  (ModuleScript in StarterPlayerScripts/GameClient)
-- Follows the language a player picks in Roblox's own menu (Esc → Settings).
-- That menu lists the languages turned on in Creator Hub → Localization, and
-- a pick changes the LocaleId of the player's Translator. Each pick is sent
-- as the player's language choice, the same as a click in the ⚙ panel (the
-- server validates, debounces and saves it). The language at join is left to
-- the server's guess, so a choice saved from the ⚙ panel still wins.

local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))

local RobloxLanguage = {}

-- translator: LocalizationService:GetTranslatorForPlayerAsync(player)
-- choose(lang): sends the choice ("en" / "ru")
function RobloxLanguage.follow(translator, choose)
	return translator:GetPropertyChangedSignal("LocaleId"):Connect(function()
		choose(Locale.guess(translator.LocaleId))
	end)
end

-- Seconds to wait before each retry of a failed Translator request
RobloxLanguage.RETRY_DELAYS = { 2, 4, 8, 16, 32 }

-- Gets the Translator (getTranslator may error: the request can fail) and
-- follows it, retrying after each of RETRY_DELAYS. Returns the connection,
-- or nil after the last try fails; then only the ⚙ panel switches language.
-- wait(seconds) defaults to task.wait. Call it from its own thread: it yields.
function RobloxLanguage.start(getTranslator, choose, wait)
	wait = wait or task.wait
	for attempt = 1, #RobloxLanguage.RETRY_DELAYS + 1 do
		local ok, translator = pcall(getTranslator)
		if ok and translator then
			return RobloxLanguage.follow(translator, choose)
		end
		local delay = RobloxLanguage.RETRY_DELAYS[attempt]
		if delay then
			wait(delay)
		end
	end
	return nil
end

return RobloxLanguage
