-- MysteryRules.lua
-- The Christmas Mystery's pure rules, shared by the server (ChristmasMystery)
-- and the client (the Mystery tab): who counts as the child, how many sleeps
-- are left until Christmas Eve, which clue is missing next, and what the
-- suspects board shows. No Roblox API calls; stateless.

local Locale = require(script.Parent.Locale)

local MysteryRules = {}

-- Story flags (GameSystems story set). They use the "kind:id" shape of
-- StoryContent.FLAGS, so no quest step id may equal one of FLAG_PREFIXES.
-- Saved ids: never rename one.
MysteryRules.FINALE_FLAG = "mystery:finale"
MysteryRules.KEEPSAKE_FLAG = "keepsake:star"
MysteryRules.FLAG_PREFIXES = { "clue", "mystery", "keepsake" }

local DAY = 86400

function MysteryRules.clueFlag(clueId)
	return "clue:" .. clueId
end

local function containsName(text, lowerName)
	return type(text) == "string" and string.find(string.lower(text), lowerName, 1, true) ~= nil
end

-- True when childName appears (plain, any case) in the username or display
-- name, or when userId is one of childUserIds.
function MysteryRules.isChild(name, displayName, userId, childName, childUserIds)
	local lowerName = string.lower(childName)
	if containsName(name, lowerName) or containsName(displayName, lowerName) then
		return true
	end
	for _, id in ipairs(childUserIds or {}) do
		if id == userId then
			return true
		end
	end
	return false
end

-- Midnights (in the given time zone) between now and the unlock day; 0 from
-- the unlock moment on. Both times are Unix seconds (UTC).
function MysteryRules.sleepsUntil(now, unlockAt, utcOffsetHours)
	if now >= unlockAt then
		return 0
	end
	local offset = utcOffsetHours * 3600
	return math.floor((unlockAt + offset) / DAY) - math.floor((now + offset) / DAY)
end

-- "18 sleeps" / "18 ночей": the count in the given language (default English)
function MysteryRules.sleepsText(n, lang)
	return Locale.t(lang or Locale.DEFAULT, "mystery.sleeps", { n = n })
end

-- found = { [clueId] = true }
function MysteryRules.foundCount(clues, found)
	local n = 0
	for _, clue in ipairs(clues) do
		if found[clue.id] then
			n = n + 1
		end
	end
	return n
end

-- The first clue not yet found after position fromIndex, wrapping around to
-- the start (fromIndex nil: from the first clue). Returns clue, index or nil.
function MysteryRules.nextMissing(clues, found, fromIndex)
	local count = #clues
	local start = fromIndex or 0
	for step = 1, count do
		local index = (start + step - 1) % count + 1
		local clue = clues[index]
		if not found[clue.id] then
			return clue, index
		end
	end
	return nil
end

-- What the suspects board shows for the clues found so far:
-- { suspects = { { id, name, icon, ruledOut } }, evidence = { found clues' evidence, story order } }
function MysteryRules.board(mystery, found)
	local ruledOut = {}
	local evidence = {}
	for _, clue in ipairs(mystery.clues) do
		if found[clue.id] then
			if clue.rulesOut then
				ruledOut[clue.rulesOut] = true
			end
			if clue.evidence then
				table.insert(evidence, clue.evidence)
			end
		end
	end
	local suspects = {}
	for _, suspect in ipairs(mystery.suspects) do
		table.insert(suspects, {
			id = suspect.id,
			name = suspect.name,
			icon = suspect.icon,
			ruledOut = ruledOut[suspect.id] == true,
		})
	end
	return { suspects = suspects, evidence = evidence }
end

return MysteryRules
