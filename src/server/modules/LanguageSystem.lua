-- LanguageSystem.lua
-- The Settings language buttons and Roblox's own language menu
-- (SettingsUI.client → SetLanguage). Only a supported language string counts.
-- Changes are debounced: a pick made during the cooldown waits for it to end,
-- and only the last pick of a burst is applied, so a quick change of mind
-- still lands. GameSystems applies the choice (the Language Player attribute)
-- and saves it.

local Players = game:GetService("Players")

local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))
local ToolUtil = require(script.Parent.ToolUtil)

local LanguageSystem = {}

local COOLDOWN = 1 -- seconds between language changes

function LanguageSystem.init(RemoteEvents, GameSystems)
	local stamps = {} -- [UserId] = os.clock() of the last change
	local pending = {} -- [Player] = the last pick made during the cooldown

	local function request(player, lang)
		local cooling, remaining = ToolUtil.onCooldown(stamps, player.UserId, COOLDOWN)
		if not cooling then
			GameSystems.setLanguage(player, lang)
			return
		end
		local waiting = pending[player] ~= nil
		pending[player] = lang
		if not waiting then
			task.delay(remaining, function()
				local latest = pending[player]
				pending[player] = nil
				if latest then -- nil when the player left meanwhile
					request(player, latest)
				end
			end)
		end
	end

	RemoteEvents.SetLanguage.OnServerEvent:Connect(function(player, lang)
		if type(lang) ~= "string" or not Locale.isSupported(lang) then
			return
		end
		request(player, lang)
	end)

	Players.PlayerRemoving:Connect(function(player)
		stamps[player.UserId] = nil
		pending[player] = nil
	end)
end

return LanguageSystem
