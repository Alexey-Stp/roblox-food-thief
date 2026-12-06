-- LocaleStamp.lua
-- Stamps: shared world text (prompt text, signs, tool names, NPC name tags) is
-- one instance seen by every player on the server, so it is stamped instead of
-- translated. stamp() writes the English text plus the key attributes, one
-- Arg_<name> attribute per param and the "Localized" tag; Localizer.client
-- re-renders every stamped instance in the reader's language (render). The
-- text rules themselves live in Locale.
--
-- Server modules require it like BuildUtil:
--   require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LocaleStamp"))

local CollectionService = game:GetService("CollectionService")

local Locale = require(script.Parent.Locale)

local LocaleStamp = {}

-- CollectionService tag on every instance whose text Localizer.client renders
LocaleStamp.TAG = "Localized"
-- Attribute name prefix for a stamped param
LocaleStamp.ARG_PREFIX = "Arg_"

-- Which property each key attribute drives, by class
LocaleStamp.TEXT_ATTRIBUTES = {
	TextKey = { TextLabel = "Text", TextButton = "Text", Tool = "Name" },
	TipKey = { Tool = "ToolTip" },
	ActionKey = { ProximityPrompt = "ActionText" },
	ObjectKey = { ProximityPrompt = "ObjectText" },
	NameKey = { Humanoid = "DisplayName" },
}

-- An NPC's name tag: in English the DisplayName stays empty, so Roblox shows
-- the model's own name as it always has; other languages write a translation
local ENGLISH_SHOWS_MODEL_NAME = { NameKey = true }

local function textFor(attribute, lang, key, params)
	if ENGLISH_SHOWS_MODEL_NAME[attribute] and lang == Locale.DEFAULT then
		return ""
	end
	return Locale.t(lang, key, params)
end

local function isParam(attributeName)
	return string.sub(attributeName, 1, #LocaleStamp.ARG_PREFIX) == LocaleStamp.ARG_PREFIX
end

-- The params stored on an instance as Arg_<name> attributes
function LocaleStamp.paramsOf(instance)
	local params = {}
	for name, value in pairs(instance:GetAttributes()) do
		if isParam(name) then
			params[string.sub(name, #LocaleStamp.ARG_PREFIX + 1)] = value
		end
	end
	return params
end

local function setParams(instance, params)
	for name in pairs(instance:GetAttributes()) do
		if isParam(name) then
			instance:SetAttribute(name, nil)
		end
	end
	for name, value in pairs(params or {}) do
		instance:SetAttribute(LocaleStamp.ARG_PREFIX .. name, value)
	end
end

-- keys = { TextKey = "…", TipKey = "…", ActionKey = "…", ObjectKey = "…" }
-- (any subset). Writes each key's English text into the property it drives,
-- stores the keys and params, and tags the instance. Returns the instance.
function LocaleStamp.stampKeys(instance, keys, params)
	setParams(instance, params)
	for attribute, key in pairs(keys) do
		local byClass = LocaleStamp.TEXT_ATTRIBUTES[attribute]
		local property = byClass and byClass[instance.ClassName]
		if property then
			instance:SetAttribute(attribute, key)
			instance[property] = textFor(attribute, Locale.DEFAULT, key, params)
		end
	end
	if not CollectionService:HasTag(instance, LocaleStamp.TAG) then
		CollectionService:AddTag(instance, LocaleStamp.TAG)
	end
	return instance
end

-- A label's Text or a tool's Name
function LocaleStamp.stamp(instance, key, params)
	return LocaleStamp.stampKeys(instance, { TextKey = key }, params)
end

-- A ProximityPrompt's ActionText and (when objectKey is given) ObjectText.
-- Both texts share the one params table.
function LocaleStamp.stampPrompt(prompt, actionKey, objectKey, params)
	return LocaleStamp.stampKeys(prompt, { ActionKey = actionKey, ObjectKey = objectKey }, params)
end

-- An NPC's name tag on its Humanoid, keyed Locale.npcKey(name). English keeps
-- showing the model's own name. Returns false (and stamps nothing) when the
-- name has no string.
function LocaleStamp.stampName(humanoid, name)
	local key = Locale.npcKey(name)
	if not Locale.has(key) then
		return false
	end
	LocaleStamp.stampKeys(humanoid, { NameKey = key })
	return true
end

-- Takes the keys, params and tag off an instance; its text stays as it is
function LocaleStamp.unstamp(instance)
	setParams(instance, nil)
	for attribute in pairs(LocaleStamp.TEXT_ATTRIBUTES) do
		if instance:GetAttribute(attribute) ~= nil then
			instance:SetAttribute(attribute, nil)
		end
	end
	if CollectionService:HasTag(instance, LocaleStamp.TAG) then
		CollectionService:RemoveTag(instance, LocaleStamp.TAG)
	end
	return instance
end

-- For client UI: a text spec { key = "…", params = {…} } stamps the label (the
-- Localizer keeps it in the player's language); a plain string is shown as
-- it is, with any earlier stamp removed.
function LocaleStamp.show(instance, spec)
	if type(spec) == "table" then
		return LocaleStamp.stamp(instance, spec.key, spec.params)
	end
	LocaleStamp.unstamp(instance)
	instance.Text = spec or ""
	return instance
end

-- Rewrites every stamped property of an instance in lang. Writes only when the
-- text differs, so a property-changed listener doesn't loop.
function LocaleStamp.render(instance, lang)
	local params = nil
	for attribute, byClass in pairs(LocaleStamp.TEXT_ATTRIBUTES) do
		local property = byClass[instance.ClassName]
		local key = property and instance:GetAttribute(attribute)
		if key then
			params = params or LocaleStamp.paramsOf(instance)
			local text = textFor(attribute, lang, key, params)
			if instance[property] ~= text then
				instance[property] = text
			end
		end
	end
end

-- FredokaOne and Kalam have no Cyrillic letters: swap them in Russian
function LocaleStamp.font(lang, font)
	if lang == "ru" then
		if font == Enum.Font.FredokaOne then
			return Enum.Font.GothamBlack
		elseif font == Enum.Font.Kalam then
			return Enum.Font.Gotham
		end
	end
	return font
end

return LocaleStamp
