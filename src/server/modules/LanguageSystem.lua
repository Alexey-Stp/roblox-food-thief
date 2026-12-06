-- LanguageSystem.lua
-- The Settings language buttons (SettingsUI.client → SetLanguage). Only a
-- supported language string counts, and changes are debounced; GameSystems
-- applies the choice (the Language Player attribute) and saves it.

local Players = game:GetService("Players")

local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))
local ToolUtil = require(script.Parent.ToolUtil)

local LanguageSystem = {}

local COOLDOWN = 1 -- seconds between language changes

function LanguageSystem.init(RemoteEvents, GameSystems)
	local stamps = {} -- [UserId] = os.clock() of the last change

	RemoteEvents.SetLanguage.OnServerEvent:Connect(function(player, lang)
		if type(lang) ~= "string" or not Locale.isSupported(lang) then
			return
		end
		if ToolUtil.onCooldown(stamps, player.UserId, COOLDOWN) then
			return
		end
		GameSystems.setLanguage(player, lang)
	end)

	Players.PlayerRemoving:Connect(function(player)
		stamps[player.UserId] = nil
	end)
end

return LanguageSystem
