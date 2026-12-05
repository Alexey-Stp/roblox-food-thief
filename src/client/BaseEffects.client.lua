-- BaseEffects.client.lua  (LocalScript in StarterPlayerScripts)
-- Cosmetic effects at the Safe Base, animated locally on each client:
--   • The Food Multiplier status light (tagged "MultiplierLight") pulses
--     while its "Busy" attribute is true. BaseBuilder only sets the
--     attribute, so the server runs no cosmetic loop and nothing replicates
--     per frame.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local LIGHT_TAG = "MultiplierLight"
local PULSE_SPEED = 3 -- radians per second
local PULSE_DEPTH = 0.5 -- max Transparency at the bottom of a pulse

local lights = {}

local function track(light)
	lights[light] = true
end

local function untrack(light)
	lights[light] = nil
end

for _, light in ipairs(CollectionService:GetTagged(LIGHT_TAG)) do
	track(light)
end
CollectionService:GetInstanceAddedSignal(LIGHT_TAG):Connect(track)
CollectionService:GetInstanceRemovedSignal(LIGHT_TAG):Connect(untrack)

RunService.RenderStepped:Connect(function()
	local pulse = math.abs(math.sin(os.clock() * PULSE_SPEED)) * PULSE_DEPTH
	for light in pairs(lights) do
		light.Transparency = light:GetAttribute("Busy") and pulse or 0
	end
end)
