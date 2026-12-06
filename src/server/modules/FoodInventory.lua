-- FoodInventory.lua
-- Handles two food-management actions initiated by the client:
--   GiveFood  — transfer equipped food to a nearby player (12-stud range)
--   DropFood  — drop equipped food as a world Part with a ProximityPrompt pickup
--
-- The server owns all validation; the client only fires the event and reads
-- nearby players from its own character context (target passed as argument).
-- Only tools tagged IsFood can be given or dropped.

local ToolUtil = require(script.Parent.ToolUtil)
local Locale = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))

local FoodInventory = {}

local Config = nil
local RemoteEvents = nil

local GIVE_RANGE = 12

-- -------------------------------------------------------------------------
-- Public API
-- -------------------------------------------------------------------------

function FoodInventory.init(remoteEvents, config)
	Config = config
	RemoteEvents = remoteEvents

	-- GiveFood — sender passes the target Player instance as argument.
	remoteEvents.GiveFood.OnServerEvent:Connect(function(sender, targetPlayer)
		-- Type-check the argument (clients can send anything)
		if typeof(targetPlayer) ~= "Instance" or not targetPlayer:IsA("Player") then
			return
		end
		if targetPlayer == sender then
			return
		end

		local senderChar = sender.Character
		local targetChar = targetPlayer.Character
		local sHRP = senderChar and senderChar:FindFirstChild("HumanoidRootPart")
		local tHRP = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
		if not sHRP or not tHRP then
			return
		end
		if (sHRP.Position - tHRP.Position).Magnitude > GIVE_RANGE then
			return
		end

		local foodTool = ToolUtil.findFoodTool(sender)
		if not foodTool then
			return
		end
		if not ToolUtil.hasRoomForFood(targetPlayer, Config.MAX_FOOD_CARRIED) then
			ToolUtil.notify(RemoteEvents, sender, "notify.their_hands_full", { name = targetPlayer.Name })
			return
		end

		foodTool.Parent = targetPlayer.Backpack
		local data = ToolUtil.readFoodData(foodTool)
		ToolUtil.notify(
			RemoteEvents,
			targetPlayer,
			"notify.gift_received",
			{ name = sender.Name, food = Locale.ref("food." .. (data and data.id or foodTool.Name)) }
		)
	end)

	-- DropFood — no argument needed; server drops whatever food the player holds.
	remoteEvents.DropFood.OnServerEvent:Connect(function(player)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end

		local foodTool = ToolUtil.findFoodTool(player)
		if not foodTool then
			return
		end

		ToolUtil.dropFoodTool(Config, RemoteEvents, foodTool, hrp.Position + Vector3.new(0, -2, 0))
	end)
end

return FoodInventory
