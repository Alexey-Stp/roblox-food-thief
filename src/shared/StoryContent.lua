-- StoryContent.lua
-- All story text and block-art for the game in one place: Pip's letters to
-- Agata, the Castle Keeper's quest chain, and the pixel-art pictures.
-- Edit this file to change what the letters say; no other code changes needed.
--
-- Lives in ReplicatedStorage/Shared so client scripts can read it too.
-- Pure data — no Roblox API calls except Color3.

local StoryContent = {}

-- The player the surprises are for. Every letter and sign reads this name,
-- so changing it here changes it everywhere.
StoryContent.CHILD_NAME = "Agata"

-- The castle character who writes the letters
StoryContent.PIP_NAME = "Pip"
StoryContent.PIP_TITLE = "Pip, the little cloud dragon"

-- -------------------------------------------------------------------------
-- Christmas card (leans against the big Christmas tree)
-- -------------------------------------------------------------------------
StoryContent.CHRISTMAS_CARD = {
	title = "Merry Christmas, " .. StoryContent.CHILD_NAME .. "!",
	body = "I hid a secret for you in the castle above the clouds.\n"
		.. "Look for my glowing letters, and follow the hints!",
	signature = "— " .. StoryContent.PIP_TITLE,
}

-- -------------------------------------------------------------------------
-- Block-art pictures. One character = one block; "." is empty.
-- -------------------------------------------------------------------------
local RED = Color3.fromRGB(230, 40, 60)
local PINK = Color3.fromRGB(255, 120, 170)
local WHITE = Color3.fromRGB(255, 255, 255)

StoryContent.PIXEL_ART = {
	heart = {
		rows = {
			".RR...RR.",
			"RPPR.RRRR",
			"RPRRRRRRR",
			"RRRRRRRRR",
			".RRRRRRR.",
			"..RRRRR..",
			"...RRR...",
			"....R....",
		},
		palette = { R = RED, P = PINK, W = WHITE },
	},
}

return StoryContent
