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
-- Quest chain, given by the Castle Keeper. Steps run in order; a step is done
-- when the player has its id as a story flag (saved by GameSystems), so ids
-- must never change once released. New steps can be added anywhere.
--
-- trigger = { kind, id?, count?, unique? }
--   kind   : what happened (see TRIGGER_KINDS)
--   id     : only this specific thing counts (e.g. visit "sky_castle")
--   count  : how many times (default 1)
--   unique : count different ids only (e.g. 3 different beacons); progress
--            is saved, so it survives leaving the game
-- reward = { money, score }
-- veteranSkip : players who already stole food before quests existed skip it
-- completeDialogue : DIALOGUE key shown when the step is done
-- -------------------------------------------------------------------------
StoryContent.TRIGGER_KINDS = {
	steal = true, -- stole food from a hotel table (FoodSystem)
	sell = true, -- sold food at the market stall (BaseBuilder)
	visit = true, -- reached a place (id = place)
	ride = true, -- rode an elevator to the top (id = lift)
	talk = true, -- talked to someone (id = who)
	beacon = true, -- lit a tower beacon (id = beacon)
	item = true, -- picked up a quest item (id = item)
	letter = true, -- read one of Pip's letters (id = letter)
	defeated = true, -- defeated a creature (id = creature kind)
	boss = true, -- defeated the boss (id = boss)
	treasure = true, -- opened the treasure (id = treasure)
}

StoryContent.QUESTS = {
	{
		id = "first_steal",
		title = "Become a Food Thief",
		text = "Sneak into the Grand Hotel and grab food from a table (press E). Watch out for the wolves!",
		trigger = { kind = "steal" },
		reward = { money = 20, score = 20 },
		veteranSkip = true,
	},
	{
		id = "first_sell",
		title = "Cash In",
		text = "Run back to your base and sell your food at the yellow Market Stall.",
		trigger = { kind = "sell" },
		reward = { money = 30, score = 30 },
		veteranSkip = true,
	},
	{
		id = "visit_sky_castle",
		title = "Castle in the Clouds",
		text = "Find the purple Sky pad behind the hotel and visit the castle above the clouds.",
		trigger = { kind = "visit", id = "sky_castle" },
		reward = { money = 50, score = 50 },
		completeDialogue = "castle_arrival",
	},
}

-- -------------------------------------------------------------------------
-- Dialogue: { speaker, lines = { … } } shown in the dialogue panel
-- -------------------------------------------------------------------------
StoryContent.DIALOGUE = {
	welcome = {
		speaker = "Castle Keeper",
		lines = {
			"Ahem! Can you hear me? Good! I'm the Keeper of the Sky Castle, speaking through this magic mirror.",
			"The Grand Hotel down there is full of delicious food, guarded by wolves, bears and spooky occultists.",
			"Grab some food, sell it at your base, and then come and visit my castle above the clouds. I have a job for you!",
		},
	},
	welcome_back = {
		speaker = "Castle Keeper",
		lines = {
			"Welcome back, master thief! Big news: the Sky Castle has opened its doors.",
			"Come up and see me. And keep your eyes open: a little someone has been hiding glowing letters around the world...",
		},
	},
	castle_arrival = {
		speaker = "Castle Keeper",
		lines = {
			"You made it! Welcome to the Sky Castle.",
			"My castle is still being repaired, so explore carefully. More adventures are coming very soon!",
		},
	},
}

-- -------------------------------------------------------------------------
-- Pip's letters, numbered in order. anchor = where the letter lies in the
-- world (placed by the module that builds that spot). Each letter's riddle
-- points to the next one.
-- -------------------------------------------------------------------------
StoryContent.LETTER_REWARD = { money = 15, score = 25 }
StoryContent.LETTER_SIGNATURE = "Your friend, " .. StoryContent.PIP_NAME .. " the cloud dragon"

local NAME = StoryContent.CHILD_NAME
StoryContent.LETTERS = {
	{
		id = "letter_1",
		anchor = "xmas_card",
		title = "Merry Christmas!",
		body = "Dear "
			.. NAME
			.. ",\n\nMerry Christmas! My name is Pip. I'm a very small cloud dragon (about as big as a teapot), "
			.. "and I live in the castle above the clouds.\n\n"
			.. "I've hidden seven more letters for you, all over the world. Each one tells you where to find the next.\n\n"
			.. 'Here is your first riddle:\n"I go up without stairs and come down without falling. '
			.. 'Find me where the clouds touch the ground."',
	},
	{
		id = "letter_2",
		anchor = "elevator_station",
		title = "Going Up!",
		body = "You found the Sky Elevator, "
			.. NAME
			.. "! Isn't the view amazing? Wave to the birds for me.\n\n"
			.. "When you reach the castle, look for the warmest spot in the Great Hall. "
			.. "That's where the Castle Keeper toasts marshmallows.\n\n"
			.. 'Riddle:\n"I eat wood and breathe smoke, but I keep you cosy."',
	},
	{
		id = "letter_3",
		anchor = "great_hall_fireplace",
		title = "Toasty Warm",
		body = "You're getting really good at this!\n\n"
			.. "Once I flew down to the Grand Hotel to borrow a cookie (only one, I promise). "
			.. "A bear on the second floor chased me, so I hid behind a painting.\n\n"
			.. "Riddle:\n\"On the second floor I hang on the wall. Look behind me: I'm a picture, that's all.\"",
	},
	{
		id = "letter_4",
		anchor = "hotel_painting_f2",
		title = "Behind the Painting",
		body = "Phew! The bears didn't see you, did they?\n\n"
			.. "My castle has three towers with beacons on top. When they burn, the whole sky can see them. "
			.. "My favourite spot is right next to a beacon fire.\n\n"
			.. 'Riddle:\n"I\'m tall and made of stone, and at my top a fire has grown."',
	},
	{
		id = "letter_5",
		anchor = "tower_top",
		title = "Top of the Tower",
		body = "Look, "
			.. NAME
			.. ", you can see the whole world from up here! The hotel looks like a toy box.\n\n"
			.. "The Castle Keeper has a secret room in the library, but it's locked. "
			.. "Find the key and you'll find my next letter.\n\n"
			.. "Riddle:\n\"I have many pages but I'm not a tree. Find my key and you'll find me.\"",
	},
	{
		id = "letter_6",
		anchor = "library_secret",
		title = "The Secret Library",
		body = "You found my secret reading room! This is where I read stories about a brave girl named "
			.. NAME
			.. ". (Okay, I wrote some of them myself.)\n\n"
			.. "Now go all the way back down to the ground and follow the water.\n\n"
			.. 'Riddle:\n"I run but never walk, I have a bed but never sleep. Under my bridge a secret I keep."',
	},
	{
		id = "letter_7",
		anchor = "river_bridge",
		title = "Under the Bridge",
		body = "Almost there, "
			.. NAME
			.. "! Just one letter left, and it's in the castle's treasure room.\n\n"
			.. "But the Shadow Knight guards the throne room. He's grumpy because nobody ever invites him to parties. "
			.. "Be brave, bring friends, and remember: when the floor glows red, jump away!\n\n"
			.. 'Riddle:\n"Beat the knight, then open the door: the treasure room has one letter more."',
	},
	{
		id = "letter_8",
		anchor = "treasure_room",
		title = "You Found Them All!",
		body = "You did it, "
			.. NAME
			.. "! You found every single letter!\n\n"
			.. "I have a secret: I've been following you the whole time. Did you hear little flapping wings?\n\n"
			.. "From now on, if you like, I'll fly with you everywhere you go. Just press P.\n\n"
			.. "Merry Christmas, and thank you for being my friend.",
	},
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
