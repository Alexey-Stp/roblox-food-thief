-- StringsEn.lua
-- Every UI and message string in English, keyed. Its Russian twin is
-- StringsRu.lua: the same keys in the same order, so the two files read side
-- by side (Localization_spec checks). Read through Locale.t(lang, key, params);
-- see Locale.lua for the template syntax ({name}, {n|one|other}, {@key}).
--
-- Rules:
--   • This is the original English text, byte for byte (specs check it).
--   • A new key goes in both files, at the same place, with the same {params}.
--   • English counts use 2 plural forms: {n|one|other}.
--   • Story text lives in StoryContent / StoryContentRu ("story." keys).
--   • food.<FoodId>, creature.<kind> and npc.<name> are looked up from ids:
--     adding a food type, creature kind or NPC name needs an entry here and in
--     StringsRu.lua.

return {
	-- ---------------------------------------------------------------------
	-- Food names (key = Config.FOOD_TYPES name, which is also the saved id)
	-- ---------------------------------------------------------------------
	["food.Pizza"] = "Pizza",
	["food.Burger"] = "Burger",
	["food.Cake"] = "Cake",
	["food.Bread"] = "Bread",
	["food.Apple"] = "Apple",
	["food.Donut"] = "Donut",
	["food.Sushi"] = "Sushi",
	["food.Gingerbread"] = "Gingerbread",
	["food.Candy Cane"] = "Candy Cane",

	-- ---------------------------------------------------------------------
	-- The Christmas Mystery
	-- ---------------------------------------------------------------------
	["mystery.sleeps"] = "{n} {n|sleep|sleeps}",
	["prompt.talk"] = "Talk",
	["label.present_tag"] = "🏷 {@story.MYSTERY.present.tag}",

	-- ---------------------------------------------------------------------
	-- ProximityPrompts
	-- ---------------------------------------------------------------------
	["prompt.pick_up"] = "Pick Up",

	-- ---------------------------------------------------------------------
	-- Toasts (ToolUtil.notify): food and the safe base
	-- ---------------------------------------------------------------------
	["notify.hands_full"] = "Your hands are full!",
	["notify.no_food_to_sell"] = "You have no food to sell",
	["notify.sold"] = "Sold {n} food for ${money}",
	["notify.max_reached"] = "Already at the maximum!",
	["notify.need_money"] = "Need ${cost}",
	["notify.bought_speed"] = "Buy Speed Boost purchased!",
	["notify.bought_jump"] = "Buy Jump Boost purchased!",
	["notify.prize_box_wait"] = "Prize box ready in {seconds}s",
	["notify.prize_box_reward"] = "Prize box: +${money}!",
	["notify.multiplier_collected"] = "Collected {n} food from the multiplier",
	["notify.multiplier_waiting"] = "Hands full! {n} food still waiting in the multiplier",
	["notify.multiplier_processing"] = "Your food is processing: {seconds}s left",
	["notify.multiplier_insert"] = "Insert stolen food (multiplied food can't be processed again)",
	["notify.multiplier_inserted"] = "{food} inserted. Come back in {seconds}s",

	-- ---------------------------------------------------------------------
	-- Signs at the safe base (stamped labels)
	-- ---------------------------------------------------------------------
	["label.fridge"] = "Fridge {n}",
	["label.sell_stand"] = "SELL FOOD HERE\n[Press E]",
	["label.shop"] = "SHOP",
	["label.speed_boost"] = "Speed Boost\n{cost}$",
	["label.jump_boost"] = "Jump Boost\n{cost}$",
	["label.top_players"] = "TOP PLAYERS",
	["label.richest"] = "   RICHEST THIEVES   {rows}",
	["label.prize_box"] = "PRIZE BOX!",
	["label.safe_base"] = "YOUR SAFE BASE\nStore & Sell Your Food!",
	["label.multiplier"] = "FOOD MULTIPLIER",
	["label.multiplier_busy"] = "FOOD MULTIPLIER (BUSY)",

	-- ---------------------------------------------------------------------
	-- Prompts at the safe base and on food
	-- ---------------------------------------------------------------------
	["prompt.collect"] = "Collect",
	["prompt.air_drop"] = "{food} (Air Drop!)",
	["prompt.sell_all"] = "Sell All Food",
	["prompt.market_stall"] = "Market Stall",
	["prompt.buy_speed"] = "Buy Speed Boost",
	["prompt.buy_jump"] = "Buy Jump Boost",
	["prompt.open_prize_box"] = "Open Prize Box",
	["prompt.prize_box"] = "Lucky Prize Box",
	["prompt.use_multiplier"] = "Use Food Multiplier",
	["prompt.multiplier"] = "Food Multiplier",

	-- ---------------------------------------------------------------------
	-- Fridges (RefrigeratorSystem toasts; FridgeClient prompts and popup)
	-- ---------------------------------------------------------------------
	["notify.fridge_nothing"] = "No food to store — everything is already chilled at Lv {level}",
	["notify.score_plus"] = "+{score} Score",
	["notify.fridge_max"] = "Your fridge is already at MAX level",
	["notify.fridge_need_money"] = "Need ${cost} to upgrade your fridge",
	["notify.fridge_upgraded"] = "Fridge upgraded to Lv {level}!",
	["fridge.items"] = "{n} {n|item|items}",
	["fridge.info_default"] = "Fridge — [E] store food · hold [R] upgrade",
	["prompt.store_food"] = "Store Food",
	["prompt.upgrade_fridge"] = "Upgrade Fridge",
	["prompt.your_fridge"] = "Your Fridge",

	-- ---------------------------------------------------------------------
	-- Toasts: chests, carpets, giving food, creatures
	-- ---------------------------------------------------------------------
	["notify.hands_full_sell"] = "Your hands are full! Sell or store food first.",
	["notify.found_carpet"] = "You found a Magic Carpet!",
	["notify.healing_food"] = "Healing food: +50 HP",
	["notify.carpet_already"] = "You already have a carpet",
	["notify.their_hands_full"] = "{name}'s hands are full!",
	["notify.gift_received"] = "{name} gave you {food}",
	["notify.creature_defeated"] = "+{money} coins — {creature} defeated!",

	-- ---------------------------------------------------------------------
	-- Prompts: chests, carpets, food on tables
	-- ---------------------------------------------------------------------
	["prompt.open"] = "Open",
	["prompt.loot_chest"] = "Loot Chest",
	["prompt.grab_carpet"] = "Grab Carpet",
	["prompt.flying_carpet"] = "Flying Carpet",
	["prompt.take_food"] = "Take Food",

	-- ---------------------------------------------------------------------
	-- Quests and Pip's letters (QuestSystem toasts, letter prompts, LetterUI)
	-- ---------------------------------------------------------------------
	["notify.quest_complete"] = "✅ Quest complete: {title}",
	["notify.quest_complete_money"] = "✅ Quest complete: {title} (+${money})",
	["notify.quest_new"] = "📜 New quest: {title}",
	["notify.quest_progress"] = "📜 {title}: {progress}/{goal}",
	["notify.letter_loading"] = "✉ One moment… try again in a second!",
	["notify.letter_sealed"] = "✉ {text}",
	["notify.letter_still_sealed"] = "This letter is still sealed.",
	["notify.letter_found"] = "✉ You found Pip's letter #{n}! ({found}/{total})",
	["prompt.read_letter"] = "Read letter",
	["prompt.letter_for"] = "Letter #{n} for {@story.CHILD_NAME}",
	["prompt.read_again"] = "Read again",
	["prompt.letter_read"] = "Letter #{n} (read ✓)",

	-- ---------------------------------------------------------------------
	-- Christmas presents under the tree and the Christmas card
	-- ---------------------------------------------------------------------
	["notify.gift_loading"] = "🎁 One moment… try again in a second!",
	["notify.gift_wait"] = "🎁 The elves are wrapping your next present! Back in {min}m {sec}s",
	["notify.gift_food"] = "🎁 You unwrapped a {food}! Sell it at the market stall.",
	["notify.gift_money"] = "🎁 You unwrapped ${money}! Merry Christmas!",
	["prompt.open_present"] = "Open present",
	["prompt.christmas_present"] = "Christmas Present",

	-- ---------------------------------------------------------------------
	-- The Sky Castle (SkyCastle toasts, prompts and signs)
	-- ---------------------------------------------------------------------
	["notify.loading"] = "One moment… try again in a second!",
	["notify.chest_wait"] = "Chest ready in {s}s",
	["notify.chest_reward"] = "+${money}",
	["notify.chest_reward_carpet"] = "+${money} and a Flying Carpet!",
	["notify.key_found"] = "🗝 You found the library key! The library is on the castle's second floor.",
	["notify.key_already"] = "You already have the library key.",
	["notify.bookshelf_locked"] = "🔒 This bookshelf has a tiny golden keyhole... You need the library key!",
	["notify.treasure_locked"] = "🔒 Sealed by dark magic... Only defeating the Shadow Knight can open it, and he hasn't arrived yet!",
	["notify.portal_locked"] = "✨ The Sky Portal wakes up after your first ride in the Sky Elevator!",
	["prompt.eat"] = "Eat",
	["prompt.healing_food"] = "{food} (+{hp} HP)",
	["food.Sky Apple"] = "Sky Apple",
	["food.Star Berry"] = "Star Berry",
	["food.Cloud Cake"] = "Cloud Cake",
	["prompt.carpet_chest"] = "Magic Carpet Chest",
	["prompt.keeper"] = "Castle Keeper",
	["prompt.use_library_key"] = "Use the library key",
	["prompt.strange_bookshelf"] = "Strange Bookshelf",
	["prompt.go_back"] = "Go back",
	["prompt.library"] = "Library",
	["prompt.throne_room"] = "Throne Room",
	["prompt.open_treasure_door"] = "Open the treasure door",
	["prompt.treasure_room"] = "Treasure Room",
	["prompt.light_beacon"] = "Light the beacon",
	["prompt.beacon_west_tower"] = "West Tower Beacon",
	["prompt.beacon_east_tower"] = "East Tower Beacon",
	["prompt.beacon_south_tower"] = "South Tower Beacon",
	["prompt.take_key"] = "Take the key",
	["prompt.library_key"] = "Library Key",
	["label.keeper"] = "🏰 Castle Keeper",
	["label.gate_banner"] = "✨ {@story.CHILD_FORMS.caps} ✨",
	["label.gate_welcome"] = "Welcome, {@story.CHILD_NAME}!",
	["label.heart_for"] = "A heart for {@story.CHILD_NAME}",
	["label.rainbow"] = "Rainbow over the castle",
	["label.castle_cat"] = "Mittens, the castle cat",
	["label.sky_elevator"] = "☁ SKY ELEVATOR ☁",
	["label.sky_portal"] = "✨ SKY PORTAL",
	["label.home"] = "⬇ HOME",

	-- ---------------------------------------------------------------------
	-- The Grand Hotel (RestaurantBuilder signs and prompts)
	-- ---------------------------------------------------------------------
	["label.hotel_sign"] = "GRAND HOTEL\nSteal the Food!",
	["label.floor_1"] = "FLOOR 1 — EASY",
	["label.floor_2"] = "FLOOR 2 — MEDIUM",
	["label.floor_3"] = "FLOOR 3 — HARD",
	["label.jump"] = "⬆ JUMP",
	["label.lift"] = "LIFT",
	["label.hotel_lift"] = "LIFT F{a} ↔ F{b}",
	["label.call_up"] = "CALL ↑ F{n}",
	["label.call_down"] = "CALL ↓ F{n}",
	["label.bar"] = "BAR",
	["label.reception"] = "RECEPTION",
	["prompt.lights_off"] = "Turn Off Lights",
	["prompt.lights_on"] = "Turn On Lights",
	["prompt.light_switch"] = "Light Switch",
	["prompt.open_door"] = "Open Door",
	["prompt.close_door"] = "Close Door",
	["prompt.hotel_door"] = "Hotel Door",
	["prompt.open_lift_door"] = "Open Lift Door",
	["prompt.close_lift_door"] = "Close Lift Door",
	["prompt.ride_up"] = "Ride to Floor {n} ↑",
	["prompt.ride_down"] = "Ride to Floor {n} ↓",
	["prompt.hotel_lift"] = "Hotel Lift",
	["prompt.call_lift"] = "Call Lift",
	["prompt.elevator"] = "Elevator",

	-- ---------------------------------------------------------------------
	-- Lifts (LiftUtil: title and stop labels are keys)
	-- ---------------------------------------------------------------------
	["lift.go_to"] = "Go to {stop}",
	["lift.call"] = "Call {title}",
	["lift.sky_elevator"] = "Sky Elevator",
	["lift.castle"] = "Castle Lift",
	["lift.west_tower"] = "West Tower Lift",
	["lift.east_tower"] = "East Tower Lift",
	["lift.south_tower"] = "South Tower Lift",
	["lift.stop.ground"] = "Ground",
	["lift.stop.beacon"] = "Beacon",
	["lift.stop.sky_castle"] = "Sky Castle",
	["lift.stop.great_hall"] = "Great Hall",
	["lift.stop.library"] = "Library",
	["lift.stop.throne_room"] = "Throne Room",

	-- ---------------------------------------------------------------------
	-- Client UI: shared buttons and the ⚙ Settings panel
	-- ---------------------------------------------------------------------
	["ui.close"] = "Close",
	["ui.next"] = "Next ▶",
	["ui.ok"] = "OK ✓",
	["ui.tab_letters"] = "✉ Letters",
	["ui.tab_mystery"] = "🎄 Mystery",
	["settings.title"] = "⚙ Settings",
	["settings.music"] = "Music",
	["settings.on"] = "On",
	["settings.off"] = "Off",

	-- ---------------------------------------------------------------------
	-- Client UI: HUD, clock, carpet banners
	-- ---------------------------------------------------------------------
	["hud.speed"] = "⚡ Spd:  {v}",
	["hud.jump"] = "🦘 Jmp:  {v}",
	["hud.unsaved"] = "⚠ Your saved progress couldn't load, so this visit won't be saved. Try rejoining later!",
	["clock.loading"] = "🕐 Loading...",
	["clock.night"] = "🌙 Night",
	["clock.evening"] = "🌆 Evening",
	["clock.dawn"] = "🌅 Dawn",
	["clock.day"] = "☀ Daytime",
	["clock.dawn_in"] = "Dawn in: {time}",
	["clock.night_in"] = "Night in: {time}",
	["clock.evening_in"] = "Evening in: {time}",
	["clock.under_a_second"] = "< 1s",
	["clock.min_sec"] = "{m}m {s}s",
	["clock.sec"] = "{s}s",
	["carpet.revoked"] = "The flying carpet vanished at dawn!",
	["carpet.spawned"] = "A Flying Carpet appeared near the restaurant!",

	-- ---------------------------------------------------------------------
	-- Client UI: fridge popup and per-player fridge text (FridgeClient)
	-- ---------------------------------------------------------------------
	["fridge.stored"] = "Stored: {food}",
	["fridge.base_price"] = "Base Price:    ${money}",
	["fridge.bonus"] = "Fridge Bonus:  +${money}",
	["fridge.final"] = "Final Value:   ${money}",
	["fridge.info"] = "Your fridge: Lv {level} / {max}  ·  +{pct}%  ·  next ${cost}",
	["fridge.info_max"] = "Your fridge: Lv {level} / {max}  ·  +{pct}%  ·  MAX",
	["prompt.your_fridge_level"] = "Your Fridge (Lv {level})",
	["prompt.store_food_bonus"] = "Store Food (+{pct}%)",
	["prompt.upgrade_fridge_to"] = "Upgrade to Lv {next} (${cost})",

	-- ---------------------------------------------------------------------
	-- Client UI: quest tracker and banner (QuestUI)
	-- ---------------------------------------------------------------------
	["quest.header"] = "📜 QUEST {n}/{total}",
	["quest.header_plain"] = "📜 QUEST",
	["quest.all_done_header"] = "🏆 ALL DONE",
	["quest.all_done_title"] = "All quests complete!",
	["quest.all_done_body"] = "The Castle Keeper will have new jobs soon. Keep looking for Pip's letters!",
	["quest.complete_banner"] = "⭐ QUEST COMPLETE! ⭐",

	-- ---------------------------------------------------------------------
	-- Client UI: the letters window and the Mystery tab (LetterUI, MysteryPage)
	-- ---------------------------------------------------------------------
	["letters.button"] = "✉ Pip's letters  {found}/{total}",
	["letters.list_title"] = "✉ Pip's Letters  {found}/{total}",
	["letters.row_found"] = "✉  #{n}   {title}",
	["letters.row_locked"] = "🔒  #{n}   ? ? ?",
	["letters.hint"] = "Pip hid glowing letters all around the world. Each one has a riddle that leads to the next!",
	["letters.header"] = "✉ Letter {n} of {total}",
	["letters.signature"] = "🐉 {@story.LETTER_SIGNATURE}",
	["mystery.page_title"] = "🎄 {@story.MYSTERY.title}",
	["mystery.question"] = "🔎 {@story.MYSTERY.question}",
	["mystery.clues_header"] = "✉ Clues  {found}/{total}",
	["mystery.row_found"] = "#{n}   {icon}  {name}",
	["mystery.row_missing"] = "#{n}   ???   {hint}",
	["mystery.clue_header"] = "🎄 Clue {n} of {total}",
	["mystery.finale_row"] = "💌 {title}",
	["mystery.solved"] = "🎉 Mystery solved!",
	["mystery.christmas_eve"] = "🎄 It's Christmas Eve!",
	["mystery.countdown"] = "🌙 {@mystery.sleeps} until Christmas Eve",

	-- ---------------------------------------------------------------------
	-- Tool names and tooltips (the hotbar)
	-- ---------------------------------------------------------------------
	["tool.bat"] = "Bat",
	["tool.bat_tip"] = "Castle Defender Bat",
	["tool.pistol"] = "Pistol",
	["tool.pistol_tip"] = "Pistol — 15 dmg, 60 studs",
	["tool.rifle"] = "Rifle",
	["tool.rifle_tip"] = "Rifle — 30 dmg, 120 studs",
	["tool.carpet"] = "Flying Carpet",
	["tool.carpet_tip"] = "A magical flying carpet!",
	["tool.carpet_night_tip"] = "A magical flying carpet! Vanishes at dawn.",

	-- ---------------------------------------------------------------------
	-- Creature kinds (key = Config.CREATURE_KINDS name), as in "wolf defeated"
	-- ---------------------------------------------------------------------
	["creature.wolf"] = "wolf",
	["creature.bear"] = "bear",
	["creature.occultist"] = "occultist",
	["creature.knight"] = "knight",
	["creature.ghost"] = "ghost",
	["creature.bat"] = "bat",

	-- ---------------------------------------------------------------------
	-- NPC name tags (key = the NPC's name without a trailing number)
	-- ---------------------------------------------------------------------
	-- Hotel creatures (Config.CREATURE_NAMES_*)
	["npc.Growler"] = "Growler",
	["npc.Fang"] = "Fang",
	["npc.Shadow"] = "Shadow",
	["npc.Hunter"] = "Hunter",
	["npc.Snarl"] = "Snarl",
	["npc.Howl"] = "Howl",
	["npc.Crusher"] = "Crusher",
	["npc.Grizzly"] = "Grizzly",
	["npc.Mauler"] = "Mauler",
	["npc.Titan"] = "Titan",
	["npc.Ruin"] = "Ruin",
	["npc.Rend"] = "Rend",
	["npc.Void"] = "Void",
	["npc.Specter"] = "Specter",
	["npc.Wraith"] = "Wraith",
	["npc.Cursed"] = "Cursed",
	["npc.Dread"] = "Dread",
	["npc.Ritual"] = "Ritual",
	-- Sky Castle creatures
	["npc.Castle Knight"] = "Castle Knight",
	["npc.Library Ghost"] = "Library Ghost",
	["npc.Gallery Knight"] = "Gallery Knight",
	["npc.Tower Bat"] = "Tower Bat",
	-- Creatures around the map (WorldPopulation)
	["npc.McGuard"] = "McGuard",
	["npc.McHunter"] = "McHunter",
	["npc.PizzaWolf"] = "PizzaWolf",
	["npc.PizzaBear"] = "PizzaBear",
	["npc.CastleGuard"] = "CastleGuard",
	["npc.CastleOccultist"] = "CastleOccultist",
	["npc.CastleWraith"] = "CastleWraith",
	["npc.ZombiePatrol"] = "ZombiePatrol",
	["npc.RamStalker"] = "RamStalker",
	["npc.Drifter"] = "Drifter",
	["npc.Stalker"] = "Stalker",
	["npc.Phantom"] = "Phantom",
	-- Hotel guards (HunterAI)
	["npc.Officer Rex"] = "Officer Rex",
	["npc.Deputy Mal"] = "Deputy Mal",
	["npc.Constable Vex"] = "Constable Vex",
	-- Ambient animals
	["npc.Dog"] = "Dog",
	["npc.Cat"] = "Cat",
}
