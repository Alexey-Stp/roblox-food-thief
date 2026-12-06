-- Localizer.client.lua
-- Shows shared world text in this player's language. The server stamps
-- prompts, labels, tools and NPC name tags with Strings keys (LocaleStamp:
-- TextKey / TipKey / ActionKey / ObjectKey / NameKey attributes, Arg_<name>
-- params and the "Localized" tag) and writes the English text (an NPC's
-- English tag is the model's own name). This script is the only
-- client writer of that text: it rewrites every tagged instance with
-- LocaleStamp.render when the instance appears, when its keys or text change (the
-- server re-stamped it, or a local script changed its keys) and when the
-- player's Language attribute changes.
--
-- Scripts that relabel stamped text locally (LetterUI, FridgeClient) change
-- the keys with LocaleStamp.stampKeys, never the text.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local LocaleStamp = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LocaleStamp"))

local player = Players.LocalPlayer

local watched = {} -- [instance] = { RBXScriptConnection }
-- [text label or button] = the font it was built with. Kept after an unstamp
-- (weak keys), so a label stamped again doesn't take a swapped font as its own
local fonts = setmetatable({}, { __mode = "k" })

local function render(instance)
	local lang = Locale.of(player)
	LocaleStamp.render(instance, lang)
	local font = fonts[instance]
	if font then
		local wanted = LocaleStamp.font(lang, font)
		if instance.Font ~= wanted then
			instance.Font = wanted
		end
	end
end

local function unwatch(instance)
	local connections = watched[instance]
	if connections then
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
	end
	watched[instance] = nil
end

local function watch(instance)
	if watched[instance] then
		return
	end
	local connections = {}
	watched[instance] = connections

	-- Roblox's own machine translation must not translate this text again
	pcall(function()
		instance.AutoLocalize = false
	end)
	if (instance:IsA("TextLabel") or instance:IsA("TextButton")) and not fonts[instance] then
		fonts[instance] = instance.Font
	end

	table.insert(
		connections,
		instance.AttributeChanged:Connect(function()
			render(instance)
		end)
	)
	-- The server re-stamping writes English text: show it in this language again
	for _, byClass in pairs(LocaleStamp.TEXT_ATTRIBUTES) do
		local property = byClass[instance.ClassName]
		if property then
			table.insert(
				connections,
				instance:GetPropertyChangedSignal(property):Connect(function()
					render(instance)
				end)
			)
		end
	end
	table.insert(
		connections,
		instance.Destroying:Connect(function()
			unwatch(instance)
		end)
	)
	render(instance)
end

CollectionService:GetInstanceAddedSignal(LocaleStamp.TAG):Connect(watch)
CollectionService:GetInstanceRemovedSignal(LocaleStamp.TAG):Connect(unwatch)
for _, instance in ipairs(CollectionService:GetTagged(LocaleStamp.TAG)) do
	watch(instance)
end

Locale.onChange(player, function()
	for instance in pairs(watched) do
		render(instance)
	end
end)
