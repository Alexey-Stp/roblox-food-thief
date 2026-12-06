-- Locale.lua
-- The one place that knows which language a player sees and how to turn a
-- string key into text. Stateless; lives in ReplicatedStorage/Shared so the
-- server and every client script use the same rules. Server modules require it
-- like BuildUtil:
--   require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale"))
--
-- Text lives in two tables:
--   • Strings          : UI and message strings, one entry per key with every
--                        language side by side ({ en = "…", ru = "…" })
--   • StoryContent(+Ru): the story; a key starting with "story." is a path into
--                        it (a segment is a field, a list index or a record id),
--                        e.g. "story.QUESTS.first_steal.title"
--
-- Templates use one syntax everywhere:
--   {name}            a param; a param value "@key" is that key's text in the
--                     same language, formatted with the same params
--   {n|one|other}     a plural form chosen by param n (English: 2 forms,
--                     Russian: 3 forms, one / few / many)
--   {@key}            an inline reference (lets a translation pick a grammatical
--                     case, e.g. {@story.CHILD_FORMS.gen})
--
-- A player's language is the "Language" Player attribute (published by
-- GameSystems), else a guess from their Roblox locale, else English.
--
-- Shared world text (prompt text, signs, tool names, NPC name tags) is the same
-- for everyone on the server, so it is stamped instead of translated: stamp()
-- writes the English text plus the key attributes, one Arg_<name> attribute per
-- param and the "Localized" tag, and Localizer.client re-renders it locally in
-- the player's language.

local CollectionService = game:GetService("CollectionService")

local Strings = require(script.Parent.Strings)
local StoryContent = require(script.Parent.StoryContent)
local StoryContentRu = require(script.Parent.StoryContentRu)

local Locale = {}

Locale.LANGUAGES = { "en", "ru" }
Locale.DEFAULT = "en"
-- Player attribute holding the player's language ("en" / "ru")
Locale.ATTRIBUTE = "Language"
-- CollectionService tag on every instance whose text Localizer.client renders
Locale.TAG = "Localized"
-- Attribute name prefix for a stamped param
Locale.ARG_PREFIX = "Arg_"

-- Which property each key attribute drives, by class
Locale.TEXT_ATTRIBUTES = {
	TextKey = { TextLabel = "Text", TextButton = "Text", Tool = "Name", Humanoid = "DisplayName" },
	TipKey = { Tool = "ToolTip" },
	ActionKey = { ProximityPrompt = "ActionText" },
	ObjectKey = { ProximityPrompt = "ObjectText" },
}

local SUPPORTED = { en = true, ru = true }
local OVERLAYS = { ru = StoryContentRu }
local MAX_DEPTH = 4 -- nested @ references

-- -------------------------------------------------------------------------
-- Which language
-- -------------------------------------------------------------------------

function Locale.isSupported(lang)
	return SUPPORTED[lang] == true
end

local function normalize(lang)
	return SUPPORTED[lang] and lang or Locale.DEFAULT
end

-- The language for a Roblox locale id such as "ru-ru" or "en-us"
function Locale.guess(localeId)
	if type(localeId) == "string" and string.lower(string.sub(localeId, 1, 2)) == "ru" then
		return "ru"
	end
	return Locale.DEFAULT
end

-- The language a player sees. Nil-safe, and safe for the plain-table players
-- some specs use.
function Locale.of(player)
	if player == nil then
		return Locale.DEFAULT
	end
	local lang = player.GetAttribute and player:GetAttribute(Locale.ATTRIBUTE)
	if SUPPORTED[lang] then
		return lang
	end
	return Locale.guess(player.LocaleId)
end

-- Client helper: fn() runs whenever the player's language changes
function Locale.onChange(player, fn)
	return player:GetAttributeChangedSignal(Locale.ATTRIBUTE):Connect(fn)
end

-- -------------------------------------------------------------------------
-- Plurals
-- -------------------------------------------------------------------------

-- 1-based plural form for n: English one / other, Russian one / few / many
function Locale.pluralIndex(lang, n)
	n = math.abs(math.floor(tonumber(n) or 0))
	if lang == "ru" then
		local mod10, mod100 = n % 10, n % 100
		if mod10 == 1 and mod100 ~= 11 then
			return 1
		end
		if mod10 >= 2 and mod10 <= 4 and (mod100 < 12 or mod100 > 14) then
			return 2
		end
		return 3
	end
	return n == 1 and 1 or 2
end

-- -------------------------------------------------------------------------
-- Story overlays
-- -------------------------------------------------------------------------

-- A list of records that have ids (QUESTS, LETTERS, clues, suspects)
local function isRecordList(t)
	return type(t[1]) == "table" and t[1].id ~= nil
end

-- A list of plain values (dialogue lines, greetings)
local function isValueList(t)
	return #t > 0 and type(t[1]) ~= "table"
end

-- Merges a translation overlay onto a base table without changing either.
-- Records are matched by id, value lists are replaced whole, maps merge key by
-- key; anything the overlay doesn't mention is the base's own value.
local function merge(base, over)
	if over == nil then
		return base
	end
	if type(base) ~= "table" then
		return type(over) == type(base) and over or base
	end
	if type(over) ~= "table" then
		return base
	end
	if isRecordList(base) then
		local out = {}
		for i, record in ipairs(base) do
			out[i] = merge(record, record.id ~= nil and over[record.id] or nil)
		end
		return out
	end
	if isValueList(base) then
		return #over > 0 and over or base
	end
	local out = {}
	for key, value in pairs(base) do
		out[key] = merge(value, over[key])
	end
	return out
end
Locale._merge = merge

local storyCache = setmetatable({}, { __mode = "k" }) -- [base] = { [lang] = merged }

-- The story in a language: base itself in English (default base: StoryContent),
-- otherwise a merged copy, cached. A base the overlay doesn't know (a spec's
-- fake) comes back with its own English text.
function Locale.story(lang, base)
	base = base or StoryContent
	lang = normalize(lang)
	local overlay = OVERLAYS[lang]
	if not overlay then
		return base
	end
	local byLang = storyCache[base]
	if not byLang then
		byLang = {}
		storyCache[base] = byLang
	end
	if not byLang[lang] then
		byLang[lang] = merge(base, overlay)
	end
	return byLang[lang]
end

-- Walks a dotted path; a segment is a field, a list index or a record id
local function walk(root, path)
	local node = root
	for segment in string.gmatch(path, "[^%.]+") do
		if type(node) ~= "table" then
			return nil
		end
		local nextNode = node[segment]
		if nextNode == nil and tonumber(segment) then
			nextNode = node[tonumber(segment)]
		end
		if nextNode == nil then
			for _, record in ipairs(node) do
				if type(record) == "table" and record.id == segment then
					nextNode = record
					break
				end
			end
		end
		node = nextNode
	end
	return node
end

-- -------------------------------------------------------------------------
-- Lookup and formatting
-- -------------------------------------------------------------------------

-- Keys built from ids fall back to the id itself when no string exists yet
-- (a new food type shows its English name instead of "food.Pizza")
local ID_KEY_PREFIXES = { "food", "npc", "creature" }

local function idFallback(key)
	for _, prefix in ipairs(ID_KEY_PREFIXES) do
		local id = string.match(key, "^" .. prefix .. "%.(.+)$")
		if id then
			return id
		end
	end
	return nil
end

-- The raw template for a key (nil when unknown); missing translations fall
-- back to English
function Locale.lookup(lang, key)
	if type(key) ~= "string" then
		return nil
	end
	lang = normalize(lang)
	if string.sub(key, 1, 6) == "story." then
		local value = walk(Locale.story(lang), string.sub(key, 7))
		if type(value) == "table" and #value > 0 and type(value[1]) == "string" then
			return table.concat(value, "\n\n") -- a list of lines reads as one text
		end
		return type(value) == "string" and value or nil
	end
	local entry = Strings[key]
	if type(entry) ~= "table" then
		return idFallback(key)
	end
	return entry[lang] or entry.en
end

local format -- forward declaration (t and format call each other)

-- The text for key in lang, formatted with params. An unknown key comes back
-- as itself, so a missing string shows up in game instead of erroring.
local function translate(lang, key, params, depth)
	local template = Locale.lookup(lang, key)
	if template == nil then
		return key
	end
	return format(template, lang, params, depth)
end

format = function(template, lang, params, depth)
	depth = depth or 0
	if depth > MAX_DEPTH then
		return template
	end
	lang = normalize(lang)
	params = params or {}
	return (
		string.gsub(template, "{([^{}]*)}", function(inner)
			-- {@key}: inline reference
			if string.sub(inner, 1, 1) == "@" then
				return translate(lang, string.sub(inner, 2), params, depth + 1)
			end
			-- {n|one|few|many}: plural form
			local name, forms = string.match(inner, "^([%w_]+)|(.*)$")
			if name then
				local n = tonumber(params[name])
				if n == nil then
					return nil
				end
				local list = {}
				for form in string.gmatch(forms .. "|", "([^|]*)|") do
					table.insert(list, form)
				end
				return list[math.min(Locale.pluralIndex(lang, n), #list)]
			end
			-- {name}: a param, possibly an @ reference
			if string.match(inner, "^[%w_]+$") then
				local value = params[inner]
				if value == nil then
					return nil
				end
				if type(value) == "string" and string.sub(value, 1, 1) == "@" then
					return translate(lang, string.sub(value, 2), params, depth + 1)
				end
				return tostring(value)
			end
			return nil
		end)
	)
end

function Locale.format(template, lang, params)
	return format(template, lang, params, 0)
end

function Locale.t(lang, key, params)
	return translate(lang, key, params, 0)
end

-- Whether a key has its own text (not just the id fallback), e.g. to stamp
-- an npc.<name> tag only when that name is translated
function Locale.has(key)
	if type(key) == "string" and string.sub(key, 1, 6) == "story." then
		return Locale.lookup(Locale.DEFAULT, key) ~= nil
	end
	return type(Strings[key]) == "table"
end

-- Makes a param value that resolves a key in the reader's language
function Locale.ref(key)
	return "@" .. key
end

-- -------------------------------------------------------------------------
-- Stamps: shared world text, translated by each client
-- -------------------------------------------------------------------------

-- The params stored on an instance as Arg_<name> attributes
function Locale.argsOf(instance)
	local args = {}
	local prefixLength = #Locale.ARG_PREFIX
	for name, value in pairs(instance:GetAttributes()) do
		if string.sub(name, 1, prefixLength) == Locale.ARG_PREFIX then
			args[string.sub(name, prefixLength + 1)] = value
		end
	end
	return args
end

local function setArgs(instance, params)
	for name in pairs(instance:GetAttributes()) do
		if string.sub(name, 1, #Locale.ARG_PREFIX) == Locale.ARG_PREFIX then
			instance:SetAttribute(name, nil)
		end
	end
	for name, value in pairs(params or {}) do
		instance:SetAttribute(Locale.ARG_PREFIX .. name, value)
	end
end

-- keys = { TextKey = "…", TipKey = "…", ActionKey = "…", ObjectKey = "…" }
-- (any subset). Writes each key's English text into the property it drives,
-- stores the keys and params, and tags the instance. Returns the instance.
function Locale.stampKeys(instance, keys, params)
	setArgs(instance, params)
	for attribute, key in pairs(keys) do
		local property = Locale.TEXT_ATTRIBUTES[attribute] and Locale.TEXT_ATTRIBUTES[attribute][instance.ClassName]
		if property then
			instance:SetAttribute(attribute, key)
			instance[property] = translate(Locale.DEFAULT, key, params, 0)
		end
	end
	if not CollectionService:HasTag(instance, Locale.TAG) then
		CollectionService:AddTag(instance, Locale.TAG)
	end
	return instance
end

-- A label's Text, a tool's Name or a Humanoid's DisplayName
function Locale.stamp(instance, key, params)
	return Locale.stampKeys(instance, { TextKey = key }, params)
end

-- A ProximityPrompt's ActionText and (when objectKey is given) ObjectText
function Locale.stampPrompt(prompt, actionKey, objectKey, params)
	return Locale.stampKeys(prompt, { ActionKey = actionKey, ObjectKey = objectKey }, params)
end

-- Takes the keys, params and tag off an instance; its text stays as it is
function Locale.unstamp(instance)
	setArgs(instance, nil)
	for attribute in pairs(Locale.TEXT_ATTRIBUTES) do
		if instance:GetAttribute(attribute) ~= nil then
			instance:SetAttribute(attribute, nil)
		end
	end
	if CollectionService:HasTag(instance, Locale.TAG) then
		CollectionService:RemoveTag(instance, Locale.TAG)
	end
	return instance
end

-- For client UI: spec = { key = "…", args = {…} } stamps the label (the
-- Localizer keeps it in the player's language); a plain string is shown as
-- it is, with any earlier stamp removed.
function Locale.show(instance, spec)
	if type(spec) == "table" then
		return Locale.stamp(instance, spec.key, spec.args)
	end
	Locale.unstamp(instance)
	instance.Text = spec or ""
	return instance
end

-- Rewrites every stamped property of an instance in lang. Writes only when the
-- text differs, so a property-changed listener doesn't loop.
function Locale.render(instance, lang)
	local args = nil
	for attribute, byClass in pairs(Locale.TEXT_ATTRIBUTES) do
		local property = byClass[instance.ClassName]
		local key = property and instance:GetAttribute(attribute)
		if key then
			args = args or Locale.argsOf(instance)
			local text = translate(lang, key, args, 0)
			if instance[property] ~= text then
				instance[property] = text
			end
		end
	end
end

-- -------------------------------------------------------------------------
-- Fonts
-- -------------------------------------------------------------------------

-- FredokaOne and Kalam have no Cyrillic letters: swap them in Russian
function Locale.font(lang, font)
	if lang == "ru" then
		if font == Enum.Font.FredokaOne then
			return Enum.Font.GothamBlack
		elseif font == Enum.Font.Kalam then
			return Enum.Font.Gotham
		end
	end
	return font
end

return Locale
