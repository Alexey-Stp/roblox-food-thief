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
--            is saved, so it survives leaving the game, and it counts even
--            before the step comes up (a beacon lit early is remembered)
-- reward = { money, score }
-- veteranSkip : players who already stole food before quests existed skip it
-- completeDialogue : DIALOGUE key shown when the step is done
-- doneIfFlag : a story flag that already proves the step (one of FLAGS, set
--              by the world even before the step came up); the step
--              completes as soon as it is current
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

-- Story flags the world sets as things happen, whatever the current quest
-- step. They use the "kind:id" shape of quest events, so they never clash
-- with a step id (step ids have no ':'). Saved ids: never rename one.
local FLAGS = {
	RODE_SKY_ELEVATOR = "ride:sky_elevator", -- reached the castle in the Sky Elevator
	LIBRARY_KEY = "item:library_key", -- picked up the library key
	BOSS_DEFEATED = "boss:shadow_knight", -- helped defeat the Shadow Knight (Phase 4)
}
StoryContent.FLAGS = FLAGS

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
		id = "ride_elevator",
		title = "Up, Up and Away!",
		text = "Find the glass Sky Elevator behind the hotel and ride it all the way up to the castle in the clouds.",
		trigger = { kind = "ride", id = "sky_elevator" },
		doneIfFlag = FLAGS.RODE_SKY_ELEVATOR, -- rode up before this step came up
		reward = { money = 50, score = 50 },
		completeDialogue = "castle_arrival",
	},
	{
		id = "meet_keeper",
		title = "Meet the Castle Keeper",
		text = "Walk through the castle gate and find the Castle Keeper in the Great Hall. Say hello (press E)!",
		trigger = { kind = "talk", id = "keeper" },
		reward = { money = 25, score = 25 },
		completeDialogue = "keeper_beacons",
	},
	{
		id = "light_beacons",
		title = "Light the Beacons",
		text = "Ride the lifts to the top of the castle's three towers and light every beacon.",
		trigger = { kind = "beacon", count = 3, unique = true },
		reward = { money = 75, score = 75 },
		completeDialogue = "keeper_key",
	},
	{
		id = "find_key",
		title = "The Lost Library Key",
		text = "The Keeper lost his library key in the castle yard. Look inside the old storeroom: you may need your bat to move the crates!",
		trigger = { kind = "item", id = "library_key" },
		doneIfFlag = FLAGS.LIBRARY_KEY, -- picked up earlier: done as soon as the step comes up
		reward = { money = 60, score = 60 },
		completeDialogue = "keeper_library",
	},
}

-- -------------------------------------------------------------------------
-- Dialogue: { speaker, lines = { … } } shown in the dialogue panel.
-- When a player talks to the Keeper, he says hint_<current step id> (or
-- keeper_idle when there is no hint, keeper_done when every quest is done).
-- -------------------------------------------------------------------------
local KEEPER = "Castle Keeper"
StoryContent.DIALOGUE = {
	welcome = {
		speaker = KEEPER,
		lines = {
			"Ahem! Can you hear me? Good! I'm the Keeper of the Sky Castle, speaking through this magic mirror.",
			"The Grand Hotel down there is full of delicious food, guarded by wolves, bears and spooky occultists.",
			"Grab some food, sell it at your base, and then ride the Sky Elevator up to my castle. I have a job for you!",
		},
	},
	welcome_back = {
		speaker = KEEPER,
		lines = {
			"Welcome back, master thief! Big news: there's a glass Sky Elevator behind the hotel now.",
			"Ride it up to my castle in the clouds. And keep your eyes open: a little someone has been hiding glowing letters around the world...",
		},
	},
	castle_arrival = {
		speaker = KEEPER,
		lines = {
			"You made it! Welcome to the Sky Castle. Don't look down... actually, do. The view is wonderful!",
			"Come through the gate and find me in the Great Hall. I'm the one with the very long beard.",
		},
	},
	keeper_beacons = {
		speaker = KEEPER,
		lines = {
			"Hello, hello! So you're the famous food thief. You can call me the Keeper.",
			"A storm blew out the beacons on my three towers, and now ships in the sky can't find us!",
			"Each tower has a lift inside. Ride to the top and light every beacon. Off you go!",
		},
	},
	keeper_key = {
		speaker = KEEPER,
		lines = {
			"Look at them burn! The whole sky can see my castle again. Thank you!",
			"Oh dear, now that it's bright I can see my library key is missing. I think I left it in the old storeroom in the corner of the yard.",
			"The crates in front of the door are stuck. A good whack with your bat should move them!",
		},
	},
	keeper_library = {
		speaker = KEEPER,
		lines = {
			"My key! You found it! The library is on the second floor: take the lift outside the hall.",
			"There's a funny glowing bookshelf in there. I wonder what happens if you use the key on it...",
		},
	},
	hint_first_steal = {
		speaker = KEEPER,
		lines = { "Every thief starts somewhere! Grab some food from a table in the Grand Hotel." },
	},
	hint_first_sell = {
		speaker = KEEPER,
		lines = { "Sell your food at the yellow Market Stall in your base, then come back up!" },
	},
	hint_light_beacons = {
		speaker = KEEPER,
		lines = {
			"The beacons are on top of my three towers. Each tower has a lift inside its door.",
			"Light all three and the sky will be bright again!",
		},
	},
	hint_find_key = {
		speaker = KEEPER,
		lines = { "My library key is in the old storeroom in the corner of the yard, behind the stuck crates." },
	},
	keeper_idle = {
		speaker = KEEPER,
		lines = { "Lovely weather up here today. Not a single cloud below... well, lots of clouds below, actually." },
	},
	keeper_done = {
		speaker = KEEPER,
		lines = {
			"You've done everything I asked, and more! The castle has never looked better.",
			"Have you read the little letters someone keeps hiding around? I wonder who writes them...",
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
	-- Pip, the little cloud dragon (gallery portrait)
	pip = {
		rows = {
			"...Y....Y...",
			"...YWWWWY...",
			"..WWWWWWWW..",
			"..WKWWWWKW..",
			"..WWWWWWWW..",
			"..WPWWWWPW..",
			"BB.WWWWWW.BB",
			"BBBWWWWWWBBB",
			".BBWWWWWWBB.",
			"...WWWWWW...",
			"...WW..WWWW.",
		},
		palette = {
			W = Color3.fromRGB(250, 250, 255),
			B = Color3.fromRGB(150, 205, 255),
			K = Color3.fromRGB(40, 40, 60),
			P = PINK,
			Y = Color3.fromRGB(255, 210, 80),
		},
	},
	rainbow = {
		rows = {
			"....RRRRRR....",
			"..RROOOOOORR..",
			".ROOYYYYYYOOR.",
			"ROYYGGGGGGYYOR",
			"OYGGBBBBBBGGYO",
			"YGB........BGY",
			"GB..........BG",
		},
		palette = {
			R = RED,
			O = Color3.fromRGB(255, 150, 40),
			Y = Color3.fromRGB(255, 225, 60),
			G = Color3.fromRGB(80, 200, 90),
			B = Color3.fromRGB(70, 140, 255),
		},
	},
	-- The castle cat
	cat = {
		rows = {
			"O.......O",
			"OO.....OO",
			"OOOOOOOOO",
			"OKOOOOOKO",
			"OOOOPOOOO",
			"WOOWWWOOW",
			".OOOOOOO.",
		},
		palette = {
			O = Color3.fromRGB(240, 150, 60),
			K = Color3.fromRGB(40, 40, 60),
			P = PINK,
			W = WHITE,
		},
	},
}

return StoryContent
