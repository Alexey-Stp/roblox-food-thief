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

return RobloxLanguage
