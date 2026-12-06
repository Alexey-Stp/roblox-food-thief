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
local CHILD = StoryContent.CHILD_NAME

-- The name in each grammatical case, for translations that decline it
-- (StoryContentRu: "Агата", "Агаты", …). English never changes it. CHILD_NAME
-- itself stays as is: it is also how the mystery recognises her account.
-- caps is the name in capitals (string.upper doesn't change Cyrillic).
StoryContent.CHILD_FORMS = {
	nom = CHILD,
	gen = CHILD,
	dat = CHILD,
	acc = CHILD,
	ins = CHILD,
	pre = CHILD,
	caps = string.upper(CHILD),
}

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
-- (rewards are tuning: Config.QUEST_REWARDS[id])
-- tip    : one line in the Keeper's voice; the mystery's animals pass it on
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

-- Every Sky Castle creature reports its defeat with this id ("defeated castle"),
-- which the Clear the Castle step counts. Saved in quest progress: never rename.
StoryContent.CASTLE_QUEST_ID = "castle"

StoryContent.QUESTS = {
	{
		id = "first_steal",
		title = "Become a Food Thief",
		text = "Sneak into the Grand Hotel and grab food from a table (press E). Watch out for the wolves!",
		tip = "Sneak into the Grand Hotel and grab food from a table!",
		trigger = { kind = "steal" },
		veteranSkip = true,
	},
	{
		id = "first_sell",
		title = "Cash In",
		text = "Run back to your base and sell your food at the yellow Market Stall.",
		tip = "Sell your food at the yellow Market Stall at your base.",
		trigger = { kind = "sell" },
		veteranSkip = true,
	},
	{
		id = "find_elevator",
		title = "Where the Clouds Touch the Ground",
		text = "Look behind the hotel for a glass tower that reaches the clouds, and step into its station.",
		tip = "Behind the hotel, a glass tower reaches up to my castle. Find it!",
		trigger = { kind = "visit", id = "sky_elevator" },
		doneIfFlag = FLAGS.RODE_SKY_ELEVATOR, -- already rode it, so already found it
	},
	{
		id = "ride_elevator",
		title = "Up, Up and Away!",
		text = "Step into the glass Sky Elevator and ride it all the way up to the castle in the clouds.",
		tip = "Ride the glass Sky Elevator behind the hotel up to my castle.",
		trigger = { kind = "ride", id = "sky_elevator" },
		doneIfFlag = FLAGS.RODE_SKY_ELEVATOR, -- rode up before this step came up
		completeDialogue = "castle_arrival",
	},
	{
		id = "meet_keeper",
		title = "Meet the Castle Keeper",
		text = "Walk through the castle gate and find the Castle Keeper in the Great Hall. Say hello (press E)!",
		tip = "Come and say hello to me in the castle's Great Hall.",
		trigger = { kind = "talk", id = "keeper" },
		completeDialogue = "keeper_beacons",
	},
	{
		id = "light_beacons",
		title = "Light the Beacons",
		text = "Ride the lifts to the top of the castle's three towers and light every beacon.",
		tip = "Light the beacons on top of the castle's three towers.",
		trigger = { kind = "beacon", count = 3, unique = true },
		completeDialogue = "keeper_key",
	},
	{
		id = "find_key",
		title = "The Lost Library Key",
		text = "The Keeper lost his library key in the castle yard. Look inside the old storeroom: you may need your bat to move the crates!",
		tip = "My library key is in the old storeroom. Your bat can move the crates!",
		trigger = { kind = "item", id = "library_key" },
		doneIfFlag = FLAGS.LIBRARY_KEY, -- picked up earlier: done as soon as the step comes up
		completeDialogue = "keeper_library",
	},
	{
		id = "clear_castle",
		title = "Clear the Castle",
		text = "Knights, ghosts and bats have moved into the Sky Castle. Defeat 5 of them in the courtyard, the library, the gallery or around the towers.",
		tip = "Knights, ghosts and bats are making a mess of my castle. Chase five of them out!",
		trigger = { kind = "defeated", id = StoryContent.CASTLE_QUEST_ID, count = 5 },
		completeDialogue = "keeper_castle_clear",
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
	hint_find_elevator = {
		speaker = KEEPER,
		lines = { "Behind the hotel, a glass tower reaches all the way up to my castle. Step into its station!" },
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
	hint_clear_castle = {
		speaker = KEEPER,
		lines = {
			"Knights in the courtyard, ghosts in the library, bats round the towers... my poor castle!",
			'Watch for the red "!" and step aside before they swing. Defeat five of them and the castle is ours again.',
		},
	},
	keeper_castle_clear = {
		speaker = KEEPER,
		lines = {
			"Five! I watched from the window, it was very exciting. The castle feels so much calmer.",
			"Here, a little something for your trouble. Mind the bats, though: they always come back.",
		},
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
			.. "But the treasure room is sealed, and only beating the Shadow Knight can open it. "
			.. "He hasn't come to the castle yet. He's grumpy because nobody ever invites him to parties, "
			.. "so he's taking his time. When he arrives, be brave, bring friends, and remember: "
			.. "when the floor glows red, jump away!\n\n"
			.. 'Riddle:\n"When the knight comes, beat him, then open the door: the treasure room has one letter more."',
	},
	{
		id = "letter_8",
		anchor = "treasure_room",
		-- The prompt reaches through the treasure room wall: read only after the knight
		requiresFlag = FLAGS.BOSS_DEFEATED,
		sealedText = "This letter is still sealed. It opens once the Shadow Knight is beaten!",
		title = "You Found Them All!",
		body = "You did it, "
			.. NAME
			.. "! You found every single letter!\n\n"
			.. "I have a secret: I've been following you the whole time. Did you hear little flapping wings?\n\n"
			.. "And one day soon, if you like, I'll fly right beside you wherever you go.\n\n"
			.. "Merry Christmas, and thank you for being my friend.",
	},
}

-- -------------------------------------------------------------------------
-- The Christmas Mystery: "Who leaves the presents?" (ChristmasMystery)
-- Six animals in red scarves each tell one clue. Clues may be found in any
-- order; each animal points to the next missing one. On Christmas Eve the
-- Mystery Present under the big tree reveals the gift-giver: Pip.
--
-- Rules for this text:
--   • Nothing before the finale names Pip or says "dragon" (a spec checks).
--   • Only the child's own lines use her name; prompts, the sign and the
--     present's tag are public and never do.
--   • clue.pointer is what another animal says to send a player to this
--     clue; clue.hint is the riddle the Mystery tab shows while it's missing.
--   • Clue ids are saved ("clue:<id>"): never rename one.
--   • {found} and {total} are Locale params; {@mystery.sleeps} is the
--     count of sleeps ("18 sleeps"), filled from the param n.
-- -------------------------------------------------------------------------
StoryContent.MYSTERY = {
	title = "The Christmas Mystery",
	question = "Who leaves the presents?",
	intro = "Who leaves the presents? Talk to the animals wearing red scarves!",
	firstClueToast = "🎄 New: The Christmas Mystery! Press L to read your clues.",
	loading = "🎄 One moment… try again in a second!",

	suspects = {
		{ id = "elf", name = "Santa's Elf", icon = "🧝" },
		{ id = "santa", name = "Santa", icon = "🎅" },
		{ id = "ghost", name = "the Snow Ghost", icon = "👻" },
		{ id = "keeper", name = "the Castle Keeper", icon = "🏰" },
	},
	unknownSuspect = { name = "???", icon = "❓" },

	greetings = {
		child = { "Hi " .. CHILD .. "! Is it you?" },
		friend = { "You're " .. CHILD .. "'s friend, aren't you? Then you can hear it too…" },
		other = {
			"Do you know " .. CHILD .. "? I have a message for her!",
			"Well… I'll tell you too. Can you keep a secret?",
		},
		again = "Hello again!",
		againChild = "Hi again, " .. CHILD .. "!",
	},
	tipLead = "By the way, the Castle Keeper says: ",
	allFoundEarly = "You found every clue! Come back to the big tree on Christmas Eve, something special is waiting. {@mystery.sleeps} to go!",
	allFoundOpen = "Hurry to the big tree, someone's waiting for you!",
	afterFinale = { "Merry Christmas! " .. StoryContent.PIP_NAME .. " says thank you!" },

	clues = {
		{
			id = "dog",
			messenger = "Biscuit the dog",
			icon = "🐶",
			shape = "dog",
			night = "Yawn… oh, hello! I'm on night watch. Good dogs stay awake when the stars come out!", -- said first, at night
			childLine = "Woof! I knew it! A little friend told me you'd come!",
			lines = {
				"Every night, new presents appear under the big Christmas tree. Nobody ever sees who brings them!",
				"Last night I sniffed all around the tree. It smelled like rain and peppermint! Who smells like that?",
			},
			evidence = "Smells like rain and peppermint",
			hint = "Someone with a waggy tail guards the Safe Base.",
			pointer = "Biscuit the dog at the Safe Base has a nose for secrets. Go and ask him!",
		},
		{
			id = "snowman",
			messenger = "Snowball the snowman",
			icon = "⛄",
			shape = "snowman",
			night = "Look at all the stars! Night is the best time for a snowman. Nothing melts in the moonlight.", -- said first, at night
			childLine = "Brrr-illiant! You're the one everybody's whispering about!",
			lines = {
				"I stand here all night long, so I watch the snow by the tree.",
				"This morning there were tiny footprints in it, with three toes, like a bird's! Elves wear boots, so it wasn't Santa's Elf.",
			},
			evidence = "Has three toes",
			rulesOut = "elf",
			hint = "A snowman in a red scarf stands by the hotel door.",
			pointer = "Snowball, the snowman in the red scarf by the hotel door, hears all the whispers. Go and ask him!",
		},
		{
			id = "cat",
			messenger = "Whiskers the cat",
			icon = "🐱",
			shape = "cat",
			night = "Purrr… night time is cat time. My eyes can see everything in the dark!", -- said first, at night
			childLine = "Purrr… I've been waiting for you!",
			lines = {
				"At midnight I looked out of the lobby window…",
				"A tiny cloud with little wings floated down to the tree, and it giggled! Much too small for Santa and his big sleigh.",
			},
			evidence = "Small, with little wings",
			rulesOut = "santa",
			hint = "Someone with whiskers stays up late in the hotel lobby.",
			pointer = "Whiskers the cat in the hotel lobby stays up all night. She saw something!",
		},
		{
			id = "bunny",
			messenger = "Clover the snow bunny",
			icon = "🐰",
			shape = "bunny",
			night = "Shh… the moon is so bright tonight that the snow sparkles like sugar!", -- said first, at night
			childLine = "Oh! Oh! It's really you! Hop hop hooray!",
			lines = {
				"Look what I found in the snow by the river: a tiny scale that glows like a star!",
				"It feels as soft as a cloud. Ghosts don't have scales, so it wasn't the Snow Ghost.",
			},
			evidence = "Has scales that glow like stars",
			rulesOut = "ghost",
			hint = "Someone with long ears hops along the river.",
			pointer = "Clover the snow bunny by the river found something shiny. Hop over there!",
		},
		{
			id = "owl",
			messenger = "Hoot the owl",
			icon = "🦉",
			shape = "owl",
			night = "Hoo-hoo! Night is my favourite time of all. I'm wide awake!", -- said first, at night
			childLine = "Hoo-hoo! I spotted you from far away!",
			lines = {
				"Every night a sparkly trail goes up and down the Sky Elevator…",
				"…all the way up to the Sky Castle! Whoever brings the presents must live up there.",
			},
			evidence = "Lives up in the Sky Castle",
			hint = "Someone with big eyes watches over the Sky Elevator.",
			pointer = "Hoot the owl at the Sky Elevator sees everything. Go and ask him!",
		},
		{
			id = "reindeer",
			messenger = "Juniper the reindeer",
			icon = "🦌",
			shape = "reindeer",
			night = "Brr, it's chilly up here at night! I'm stamping my hooves to keep warm.", -- said first, at night
			childLine = "There you are! The whole castle hoped you'd come.",
			lines = {
				"It isn't the Castle Keeper. He snores so loudly every night that I can hear him from here!",
				"But last night I saw a little flier leave the castle with a sack of presents, tied with a ribbon made of cloud.",
			},
			evidence = "Ties presents with cloud ribbon",
			rulesOut = "keeper",
			hint = "Someone with antlers waits in the Sky Castle courtyard.",
			pointer = "Juniper the reindeer in the Sky Castle courtyard knows the sky roads. Ride up and ask her!",
		},
	},

	present = {
		objectText = "Mystery Present",
		tag = "To whoever solves the mystery",
		notYet = "🎁 The tag says: Solve the mystery first! ({found}/{total} clues)",
		tooEarly = "🎁 The tag says: Do not open until Christmas Eve! {@mystery.sleeps} to go.",
	},
	sign = {
		counting = "🎄 Who leaves the presents? Ask the animals!\n{@mystery.sleeps} until Christmas Eve",
		open = "🎄 It's Christmas Eve! Has anyone solved the mystery?",
	},

	-- Everything below is the reveal: it may name Pip.
	finale = {
		speaker = StoryContent.PIP_TITLE,
		icon = "☁️",
		pip = {
			"Surprise! It was me all along: " .. StoryContent.PIP_TITLE .. "!",
			"Every night I fly down from the Sky Castle with my sack and leave presents under the tree.",
			"Christmas is better when nobody is left out, so there's a present for everyone.",
		},
		lettersLine = "And yes, I'm the one who writes the glowing letters, too!",
		child = {
			"And you, " .. CHILD .. ", solved my mystery! I'm so proud of you.",
			"You're the reason I started all this. I wanted to be your friend.",
			"Merry Christmas, "
				.. CHILD
				.. "! Your present is open, and look over your shoulder: that star is from me!",
		},
		other = {
			"Thank you for helping solve my secret! Can you keep it?",
			"Merry Christmas! Here's a little present for you.",
		},
		-- Always the last line, so nobody misses the letter in the Mystery tab
		letterLine = "💌 I left you a letter, too. Press L and open the 🎄 Mystery tab to read it!",
	},
	childLetter = {
		title = "Pip's Christmas Letter",
		body = "Dear "
			.. CHILD
			.. ",\n\n"
			.. "You followed every clue, from the dog at the Safe Base all the way up to the Sky Castle. "
			.. "Not even the Castle Keeper could do that!\n\n"
			.. "I'm only a little cloud dragon, and I was too shy to say hello, so I left presents instead. "
			.. "Now you know my secret, and I'm so glad it was you who found it.\n\n"
			.. "The star over your shoulder is from me. Whenever you see it, remember that up above the "
			.. "clouds there's a friend who thinks you're wonderful.\n\n"
			.. "Merry Christmas, "
			.. CHILD
			.. "!\n\n"
			.. StoryContent.LETTER_SIGNATURE,
	},
	thankYouNote = {
		title = "Pip's Thank-You Note",
		body = "Thank you for solving my Christmas mystery!\n\n"
			.. "It was me who left the presents under the big tree. Christmas is better when nobody is "
			.. "left out, so I made sure there was one for everyone.\n\n"
			.. "Can you keep my secret? The sparkles around you are my thank-you.\n\n"
			.. StoryContent.LETTER_SIGNATURE,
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
