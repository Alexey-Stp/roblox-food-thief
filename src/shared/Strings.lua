-- Strings.lua
-- Every UI and message string, keyed, with all languages side by side.
-- Read through Locale.t(lang, key, params); see Locale.lua for the template
-- syntax ({name}, {n|one|other}, {@key}).
--
-- Rules:
--   • en is the original English text, byte for byte (specs check it).
--   • Every entry has en and ru with the same {params} (Localization_spec).
--   • Russian counts use the 3-form plural syntax: {n|one|few|many}.
--   • Insert nouns as "label: value" ("Подарок: Пицца!") so case and gender
--     never have to agree, and avoid gendered verbs about the player.
--   • Story text lives in StoryContent / StoryContentRu ("story." keys).
--   • food.<FoodId>, creature.<kind> and npc.<name> are looked up from ids:
--     adding a food type, creature kind or NPC name needs an entry here.

return {
	-- ---------------------------------------------------------------------
	-- Food names (key = Config.FOOD_TYPES name, which is also the saved id)
	-- ---------------------------------------------------------------------
	["food.Pizza"] = { en = "Pizza", ru = "Пицца" },
	["food.Burger"] = { en = "Burger", ru = "Бургер" },
	["food.Cake"] = { en = "Cake", ru = "Торт" },
	["food.Bread"] = { en = "Bread", ru = "Хлеб" },
	["food.Apple"] = { en = "Apple", ru = "Яблоко" },
	["food.Donut"] = { en = "Donut", ru = "Пончик" },
	["food.Sushi"] = { en = "Sushi", ru = "Суши" },
	["food.Gingerbread"] = { en = "Gingerbread", ru = "Имбирный пряник" },
	["food.Candy Cane"] = { en = "Candy Cane", ru = "Карамельная трость" },

	-- ---------------------------------------------------------------------
	-- The Christmas Mystery
	-- ---------------------------------------------------------------------
	["mystery.sleeps"] = { en = "{n} {n|sleep|sleeps}", ru = "{n} {n|ночь|ночи|ночей}" },
	["prompt.talk"] = { en = "Talk", ru = "Поговорить" },
	["label.present_tag"] = { en = "🏷 {@story.MYSTERY.present.tag}", ru = "🏷 {@story.MYSTERY.present.tag}" },

	-- ---------------------------------------------------------------------
	-- ProximityPrompts
	-- ---------------------------------------------------------------------
	["prompt.pick_up"] = { en = "Pick Up", ru = "Подобрать" },

	-- ---------------------------------------------------------------------
	-- Toasts (ToolUtil.notify): food and the safe base
	-- ---------------------------------------------------------------------
	["notify.hands_full"] = { en = "Your hands are full!", ru = "Руки заняты!" },
	["notify.no_food_to_sell"] = {
		en = "You have no food to sell",
		ru = "Продавать нечего: еды нет",
	},
	["notify.sold"] = { en = "Sold {n} food for ${money}", ru = "Продано еды: {n} — ${money}" },
	["notify.max_reached"] = { en = "Already at the maximum!", ru = "Уже максимум!" },
	["notify.need_money"] = { en = "Need ${cost}", ru = "Нужно ${cost}" },
	["notify.bought_speed"] = { en = "Buy Speed Boost purchased!", ru = "Ускорение куплено!" },
	["notify.bought_jump"] = { en = "Buy Jump Boost purchased!", ru = "Прыжок выше куплен!" },
	["notify.prize_box_wait"] = {
		en = "Prize box ready in {seconds}s",
		ru = "Коробка с призом откроется через {seconds} с",
	},
	["notify.prize_box_reward"] = { en = "Prize box: +${money}!", ru = "Коробка с призом: +${money}!" },
	["notify.multiplier_collected"] = {
		en = "Collected {n} food from the multiplier",
		ru = "Забрано из умножителя: {n} шт.",
	},
	["notify.multiplier_waiting"] = {
		en = "Hands full! {n} food still waiting in the multiplier",
		ru = "Руки заняты! В умножителе ещё ждёт еда: {n} шт.",
	},
	["notify.multiplier_processing"] = {
		en = "Your food is processing: {seconds}s left",
		ru = "Еда умножается: осталось {seconds} с",
	},
	["notify.multiplier_insert"] = {
		en = "Insert stolen food (multiplied food can't be processed again)",
		ru = "Положи украденную еду (умноженную еду нельзя умножить снова)",
	},
	["notify.multiplier_inserted"] = {
		en = "{food} inserted. Come back in {seconds}s",
		ru = "Загружено: {food}. Возвращайся через {seconds} с",
	},

	-- ---------------------------------------------------------------------
	-- Signs at the safe base (stamped labels)
	-- ---------------------------------------------------------------------
	["label.fridge"] = { en = "Fridge {n}", ru = "Холодильник {n}" },
	["label.sell_stand"] = { en = "SELL FOOD HERE\n[Press E]", ru = "ПРОДАЖА ЕДЫ\n[Нажми E]" },
	["label.shop"] = { en = "SHOP", ru = "МАГАЗИН" },
	["label.speed_boost"] = { en = "Speed Boost\n{cost}$", ru = "Ускорение\n{cost}$" },
	["label.jump_boost"] = { en = "Jump Boost\n{cost}$", ru = "Прыжок выше\n{cost}$" },
	["label.top_players"] = { en = "TOP PLAYERS", ru = "ЛУЧШИЕ ИГРОКИ" },
	["label.richest"] = {
		en = "   RICHEST THIEVES   {rows}",
		ru = "   САМЫЕ БОГАТЫЕ ВОРИШКИ   {rows}",
	},
	["label.prize_box"] = { en = "PRIZE BOX!", ru = "КОРОБКА С ПРИЗОМ!" },
	["label.safe_base"] = {
		en = "YOUR SAFE BASE\nStore & Sell Your Food!",
		ru = "ТВОЯ БЕЗОПАСНАЯ БАЗА\nХрани и продавай еду!",
	},
	["label.multiplier"] = { en = "FOOD MULTIPLIER", ru = "УМНОЖИТЕЛЬ ЕДЫ" },
	["label.multiplier_busy"] = { en = "FOOD MULTIPLIER (BUSY)", ru = "УМНОЖИТЕЛЬ ЕДЫ (ЗАНЯТ)" },

	-- ---------------------------------------------------------------------
	-- Prompts at the safe base and on food
	-- ---------------------------------------------------------------------
	["prompt.collect"] = { en = "Collect", ru = "Забрать" },
	["prompt.air_drop"] = { en = "{food} (Air Drop!)", ru = "{food} (груз с самолёта!)" },
	["prompt.sell_all"] = { en = "Sell All Food", ru = "Продать всю еду" },
	["prompt.market_stall"] = { en = "Market Stall", ru = "Рыночный прилавок" },
	["prompt.buy_speed"] = { en = "Buy Speed Boost", ru = "Купить ускорение" },
	["prompt.buy_jump"] = { en = "Buy Jump Boost", ru = "Купить прыжок выше" },
	["prompt.open_prize_box"] = { en = "Open Prize Box", ru = "Открыть коробку" },
	["prompt.prize_box"] = { en = "Lucky Prize Box", ru = "Коробка удачи" },
	["prompt.use_multiplier"] = { en = "Use Food Multiplier", ru = "Включить умножитель" },
	["prompt.multiplier"] = { en = "Food Multiplier", ru = "Умножитель еды" },

	-- ---------------------------------------------------------------------
	-- Fridges (RefrigeratorSystem toasts; FridgeClient prompts and popup)
	-- ---------------------------------------------------------------------
	["notify.fridge_nothing"] = {
		en = "No food to store — everything is already chilled at Lv {level}",
		ru = "Нечего класть: вся еда уже охлаждена на ур. {level}",
	},
	["notify.score_plus"] = { en = "+{score} Score", ru = "+{score} {score|очко|очка|очков}" },
	["notify.fridge_max"] = {
		en = "Your fridge is already at MAX level",
		ru = "Холодильник уже на максимальном уровне",
	},
	["notify.fridge_need_money"] = {
		en = "Need ${cost} to upgrade your fridge",
		ru = "Для улучшения холодильника нужно ${cost}",
	},
	["notify.fridge_upgraded"] = {
		en = "Fridge upgraded to Lv {level}!",
		ru = "Холодильник улучшен до ур. {level}!",
	},
	["fridge.items"] = { en = "{n} {n|item|items}", ru = "{n} {n|предмет|предмета|предметов}" },
	["fridge.info_default"] = {
		en = "Fridge — [E] store food · hold [R] upgrade",
		ru = "Холодильник — [E] положить еду · удерживай [R] — улучшить",
	},
	["prompt.store_food"] = { en = "Store Food", ru = "Положить еду" },
	["prompt.upgrade_fridge"] = { en = "Upgrade Fridge", ru = "Улучшить холодильник" },
	["prompt.your_fridge"] = { en = "Your Fridge", ru = "Твой холодильник" },

	-- ---------------------------------------------------------------------
	-- Toasts: chests, carpets, giving food, creatures
	-- ---------------------------------------------------------------------
	["notify.hands_full_sell"] = {
		en = "Your hands are full! Sell or store food first.",
		ru = "Руки заняты! Сначала продай еду или положи её в холодильник.",
	},
	["notify.found_carpet"] = { en = "You found a Magic Carpet!", ru = "Найден ковёр-самолёт!" },
	["notify.healing_food"] = { en = "Healing food: +50 HP", ru = "Целебная еда: +50 HP" },
	["notify.carpet_already"] = {
		en = "You already have a carpet",
		ru = "Ковёр-самолёт у тебя уже есть",
	},
	["notify.their_hands_full"] = {
		en = "{name}'s hands are full!",
		ru = "У игрока {name} заняты руки!",
	},
	["notify.gift_received"] = { en = "{name} gave you {food}", ru = "{name} передаёт тебе: {food}" },
	["notify.creature_defeated"] = {
		en = "+{money} coins — {creature} defeated!",
		ru = "Победа: {creature}! +{money} {money|монета|монеты|монет}",
	},

	-- ---------------------------------------------------------------------
	-- Prompts: chests, carpets, food on tables
	-- ---------------------------------------------------------------------
	["prompt.open"] = { en = "Open", ru = "Открыть" },
	["prompt.loot_chest"] = { en = "Loot Chest", ru = "Сундук с добычей" },
	["prompt.grab_carpet"] = { en = "Grab Carpet", ru = "Взять ковёр" },
	["prompt.flying_carpet"] = { en = "Flying Carpet", ru = "Ковёр-самолёт" },
	["prompt.take_food"] = { en = "Take Food", ru = "Взять еду" },

	-- ---------------------------------------------------------------------
	-- Quests and Pip's letters (QuestSystem toasts, letter prompts, LetterUI)
	-- ---------------------------------------------------------------------
	["notify.quest_complete"] = {
		en = "✅ Quest complete: {title}",
		ru = "✅ Задание выполнено: {title}",
	},
	["notify.quest_complete_money"] = {
		en = "✅ Quest complete: {title} (+${money})",
		ru = "✅ Задание выполнено: {title} (+${money})",
	},
	["notify.quest_new"] = { en = "📜 New quest: {title}", ru = "📜 Новое задание: {title}" },
	["notify.quest_progress"] = { en = "📜 {title}: {progress}/{goal}", ru = "📜 {title}: {progress}/{goal}" },
	["notify.letter_loading"] = {
		en = "✉ One moment… try again in a second!",
		ru = "✉ Минутку… попробуй ещё раз через секунду!",
	},
	["notify.letter_sealed"] = { en = "✉ {text}", ru = "✉ {text}" },
	["notify.letter_still_sealed"] = {
		en = "This letter is still sealed.",
		ru = "Это письмо пока запечатано.",
	},
	["notify.letter_found"] = {
		en = "✉ You found Pip's letter #{n}! ({found}/{total})",
		ru = "✉ Найдено письмо Пипа №{n}! ({found}/{total})",
	},
	["prompt.read_letter"] = { en = "Read letter", ru = "Прочитать письмо" },
	["prompt.letter_for"] = {
		en = "Letter #{n} for {@story.CHILD_NAME}",
		ru = "Письмо №{n} для {@story.CHILD_FORMS.gen}",
	},
	["prompt.read_again"] = { en = "Read again", ru = "Прочитать снова" },
	["prompt.letter_read"] = { en = "Letter #{n} (read ✓)", ru = "Письмо №{n} (прочитано ✓)" },

	-- ---------------------------------------------------------------------
	-- Christmas presents under the tree and the Christmas card
	-- ---------------------------------------------------------------------
	["notify.gift_loading"] = {
		en = "🎁 One moment… try again in a second!",
		ru = "🎁 Минутку… попробуй ещё раз через секунду!",
	},
	["notify.gift_wait"] = {
		en = "🎁 The elves are wrapping your next present! Back in {min}m {sec}s",
		ru = "🎁 Эльфы упаковывают следующий подарок! Загляни через {min} мин {sec} с",
	},
	["notify.gift_food"] = {
		en = "🎁 You unwrapped a {food}! Sell it at the market stall.",
		ru = "🎁 В подарке: {food}! Это можно продать на рыночном прилавке.",
	},
	["notify.gift_money"] = {
		en = "🎁 You unwrapped ${money}! Merry Christmas!",
		ru = "🎁 В подарке: ${money}! С Рождеством!",
	},
	["prompt.open_present"] = { en = "Open present", ru = "Открыть подарок" },
	["prompt.christmas_present"] = { en = "Christmas Present", ru = "Рождественский подарок" },

	-- ---------------------------------------------------------------------
	-- The Sky Castle (SkyCastle toasts, prompts and signs)
	-- ---------------------------------------------------------------------
	["notify.loading"] = {
		en = "One moment… try again in a second!",
		ru = "Минутку… попробуй ещё раз через секунду!",
	},
	["notify.chest_wait"] = { en = "Chest ready in {s}s", ru = "Сундук откроется через {s} с" },
	["notify.chest_reward"] = { en = "+${money}", ru = "+${money}" },
	["notify.chest_reward_carpet"] = {
		en = "+${money} and a Flying Carpet!",
		ru = "+${money} и ковёр-самолёт!",
	},
	["notify.key_found"] = {
		en = "🗝 You found the library key! The library is on the castle's second floor.",
		ru = "🗝 Найден ключ от библиотеки! Библиотека — на втором этаже замка.",
	},
	["notify.key_already"] = {
		en = "You already have the library key.",
		ru = "Ключ от библиотеки у тебя уже есть.",
	},
	["notify.bookshelf_locked"] = {
		en = "🔒 This bookshelf has a tiny golden keyhole... You need the library key!",
		ru = "🔒 В этом шкафу крошечная золотая замочная скважина... Нужен ключ от библиотеки!",
	},
	["notify.treasure_locked"] = {
		en = "🔒 Sealed by dark magic... Only defeating the Shadow Knight can open it, and he hasn't arrived yet!",
		ru = "🔒 Запечатано тёмной магией... Открыть дверь поможет только победа над Теневым рыцарем, а он ещё не появился!",
	},
	["notify.portal_locked"] = {
		en = "✨ The Sky Portal wakes up after your first ride in the Sky Elevator!",
		ru = "✨ Небесный портал проснётся после первой поездки на Небесном лифте!",
	},
	["prompt.eat"] = { en = "Eat", ru = "Съесть" },
	["prompt.healing_food"] = { en = "{food} (+{hp} HP)", ru = "{food} (+{hp} HP)" },
	["food.Sky Apple"] = { en = "Sky Apple", ru = "Небесное яблоко" },
	["food.Star Berry"] = { en = "Star Berry", ru = "Звёздная ягода" },
	["food.Cloud Cake"] = { en = "Cloud Cake", ru = "Облачный торт" },
	["prompt.carpet_chest"] = { en = "Magic Carpet Chest", ru = "Сундук с ковром-самолётом" },
	["prompt.keeper"] = { en = "Castle Keeper", ru = "Хранитель замка" },
	["prompt.use_library_key"] = {
		en = "Use the library key",
		ru = "Открыть ключом от библиотеки",
	},
	["prompt.strange_bookshelf"] = { en = "Strange Bookshelf", ru = "Странный книжный шкаф" },
	["prompt.go_back"] = { en = "Go back", ru = "Вернуться" },
	["prompt.library"] = { en = "Library", ru = "Библиотека" },
	["prompt.throne_room"] = { en = "Throne Room", ru = "Тронный зал" },
	["prompt.open_treasure_door"] = {
		en = "Open the treasure door",
		ru = "Открыть дверь сокровищницы",
	},
	["prompt.treasure_room"] = { en = "Treasure Room", ru = "Сокровищница" },
	["prompt.light_beacon"] = { en = "Light the beacon", ru = "Зажечь маяк" },
	["prompt.beacon_west_tower"] = { en = "West Tower Beacon", ru = "Маяк западной башни" },
	["prompt.beacon_east_tower"] = { en = "East Tower Beacon", ru = "Маяк восточной башни" },
	["prompt.beacon_south_tower"] = { en = "South Tower Beacon", ru = "Маяк южной башни" },
	["prompt.take_key"] = { en = "Take the key", ru = "Взять ключ" },
	["prompt.library_key"] = { en = "Library Key", ru = "Ключ от библиотеки" },
	["label.keeper"] = { en = "🏰 Castle Keeper", ru = "🏰 Хранитель замка" },
	["label.gate_banner"] = { en = "✨ {@story.CHILD_FORMS.caps} ✨", ru = "✨ {@story.CHILD_FORMS.caps} ✨" },
	["label.gate_welcome"] = {
		en = "Welcome, {@story.CHILD_NAME}!",
		ru = "Добро пожаловать, {@story.CHILD_FORMS.nom}!",
	},
	["label.heart_for"] = {
		en = "A heart for {@story.CHILD_NAME}",
		ru = "Сердечко для {@story.CHILD_FORMS.gen}",
	},
	["label.rainbow"] = { en = "Rainbow over the castle", ru = "Радуга над замком" },
	["label.castle_cat"] = { en = "Mittens, the castle cat", ru = "Варежка, кошка замка" },
	["label.sky_elevator"] = { en = "☁ SKY ELEVATOR ☁", ru = "☁ НЕБЕСНЫЙ ЛИФТ ☁" },
	["label.sky_portal"] = { en = "✨ SKY PORTAL", ru = "✨ НЕБЕСНЫЙ ПОРТАЛ" },
	["label.home"] = { en = "⬇ HOME", ru = "⬇ ДОМОЙ" },

	-- ---------------------------------------------------------------------
	-- The Grand Hotel (RestaurantBuilder signs and prompts)
	-- ---------------------------------------------------------------------
	["label.hotel_sign"] = { en = "GRAND HOTEL\nSteal the Food!", ru = "ГРАНД-ОТЕЛЬ\nУкради еду!" },
	["label.floor_1"] = { en = "FLOOR 1 — EASY", ru = "ЭТАЖ 1 — ЛЕГКО" },
	["label.floor_2"] = { en = "FLOOR 2 — MEDIUM", ru = "ЭТАЖ 2 — СРЕДНЕ" },
	["label.floor_3"] = { en = "FLOOR 3 — HARD", ru = "ЭТАЖ 3 — СЛОЖНО" },
	["label.jump"] = { en = "⬆ JUMP", ru = "⬆ ПРЫЖОК" },
	["label.lift"] = { en = "LIFT", ru = "ЛИФТ" },
	["label.hotel_lift"] = { en = "LIFT F{a} ↔ F{b}", ru = "ЛИФТ Э{a} ↔ Э{b}" },
	["label.call_up"] = { en = "CALL ↑ F{n}", ru = "ВЫЗОВ ↑ Э{n}" },
	["label.call_down"] = { en = "CALL ↓ F{n}", ru = "ВЫЗОВ ↓ Э{n}" },
	["label.bar"] = { en = "BAR", ru = "БАР" },
	["label.reception"] = { en = "RECEPTION", ru = "РЕГИСТРАЦИЯ" },
	["prompt.lights_off"] = { en = "Turn Off Lights", ru = "Выключить свет" },
	["prompt.lights_on"] = { en = "Turn On Lights", ru = "Включить свет" },
	["prompt.light_switch"] = { en = "Light Switch", ru = "Выключатель" },
	["prompt.open_door"] = { en = "Open Door", ru = "Открыть дверь" },
	["prompt.close_door"] = { en = "Close Door", ru = "Закрыть дверь" },
	["prompt.hotel_door"] = { en = "Hotel Door", ru = "Дверь отеля" },
	["prompt.open_lift_door"] = { en = "Open Lift Door", ru = "Открыть дверь лифта" },
	["prompt.close_lift_door"] = { en = "Close Lift Door", ru = "Закрыть дверь лифта" },
	["prompt.ride_up"] = { en = "Ride to Floor {n} ↑", ru = "Ехать на этаж {n} ↑" },
	["prompt.ride_down"] = { en = "Ride to Floor {n} ↓", ru = "Ехать на этаж {n} ↓" },
	["prompt.hotel_lift"] = { en = "Hotel Lift", ru = "Лифт отеля" },
	["prompt.call_lift"] = { en = "Call Lift", ru = "Вызвать лифт" },
	["prompt.elevator"] = { en = "Elevator", ru = "Лифт" },

	-- ---------------------------------------------------------------------
	-- Lifts (LiftUtil: title and stop labels are keys)
	-- ---------------------------------------------------------------------
	["lift.go_to"] = { en = "Go to {stop}", ru = "Ехать: {stop}" },
	["lift.call"] = { en = "Call {title}", ru = "Вызвать: {title}" },
	["lift.sky_elevator"] = { en = "Sky Elevator", ru = "Небесный лифт" },
	["lift.castle"] = { en = "Castle Lift", ru = "Лифт замка" },
	["lift.west_tower"] = { en = "West Tower Lift", ru = "Лифт западной башни" },
	["lift.east_tower"] = { en = "East Tower Lift", ru = "Лифт восточной башни" },
	["lift.south_tower"] = { en = "South Tower Lift", ru = "Лифт южной башни" },
	["lift.stop.ground"] = { en = "Ground", ru = "Внизу" },
	["lift.stop.beacon"] = { en = "Beacon", ru = "Маяк" },
	["lift.stop.sky_castle"] = { en = "Sky Castle", ru = "Небесный замок" },
	["lift.stop.great_hall"] = { en = "Great Hall", ru = "Большой зал" },
	["lift.stop.library"] = { en = "Library", ru = "Библиотека" },
	["lift.stop.throne_room"] = { en = "Throne Room", ru = "Тронный зал" },

	-- ---------------------------------------------------------------------
	-- Client UI: shared buttons and the ⚙ Settings panel
	-- ---------------------------------------------------------------------
	["ui.close"] = { en = "Close", ru = "Закрыть" },
	["ui.next"] = { en = "Next ▶", ru = "Далее ▶" },
	["ui.ok"] = { en = "OK ✓", ru = "ОК ✓" },
	["ui.tab_letters"] = { en = "✉ Letters", ru = "✉ Письма" },
	["ui.tab_mystery"] = { en = "🎄 Mystery", ru = "🎄 Тайна" },
	["settings.title"] = { en = "⚙ Settings", ru = "⚙ Настройки" },

	-- ---------------------------------------------------------------------
	-- Client UI: HUD, clock, carpet banners
	-- ---------------------------------------------------------------------
	["hud.speed"] = { en = "⚡ Spd:  {v}", ru = "⚡ Скор.:  {v}" },
	["hud.jump"] = { en = "🦘 Jmp:  {v}", ru = "🦘 Прыж.:  {v}" },
	["hud.unsaved"] = {
		en = "⚠ Your saved progress couldn't load, so this visit won't be saved. Try rejoining later!",
		ru = "⚠ Сохранённый прогресс не загрузился, поэтому эта игра не сохранится. Попробуй зайти позже!",
	},
	["clock.loading"] = { en = "🕐 Loading...", ru = "🕐 Загрузка..." },
	["clock.night"] = { en = "🌙 Night", ru = "🌙 Ночь" },
	["clock.evening"] = { en = "🌆 Evening", ru = "🌆 Вечер" },
	["clock.dawn"] = { en = "🌅 Dawn", ru = "🌅 Рассвет" },
	["clock.day"] = { en = "☀ Daytime", ru = "☀ День" },
	["clock.dawn_in"] = { en = "Dawn in: {time}", ru = "До рассвета: {time}" },
	["clock.night_in"] = { en = "Night in: {time}", ru = "До ночи: {time}" },
	["clock.evening_in"] = { en = "Evening in: {time}", ru = "До вечера: {time}" },
	["clock.under_a_second"] = { en = "< 1s", ru = "< 1 с" },
	["clock.min_sec"] = { en = "{m}m {s}s", ru = "{m} мин {s} с" },
	["clock.sec"] = { en = "{s}s", ru = "{s} с" },
	["carpet.revoked"] = {
		en = "The flying carpet vanished at dawn!",
		ru = "На рассвете ковёр-самолёт исчез!",
	},
	["carpet.spawned"] = {
		en = "A Flying Carpet appeared near the restaurant!",
		ru = "У ресторана появился ковёр-самолёт!",
	},

	-- ---------------------------------------------------------------------
	-- Client UI: fridge popup and per-player fridge text (FridgeClient)
	-- ---------------------------------------------------------------------
	["fridge.stored"] = { en = "Stored: {food}", ru = "В холодильнике: {food}" },
	["fridge.base_price"] = { en = "Base Price:    ${money}", ru = "Базовая цена:    ${money}" },
	["fridge.bonus"] = { en = "Fridge Bonus:  +${money}", ru = "Бонус холодильника:  +${money}" },
	["fridge.final"] = { en = "Final Value:   ${money}", ru = "Итоговая цена:   ${money}" },
	["fridge.info"] = {
		en = "Your fridge: Lv {level} / {max}  ·  +{pct}%  ·  next ${cost}",
		ru = "Твой холодильник: ур. {level} / {max}  ·  +{pct}%  ·  дальше ${cost}",
	},
	["fridge.info_max"] = {
		en = "Your fridge: Lv {level} / {max}  ·  +{pct}%  ·  MAX",
		ru = "Твой холодильник: ур. {level} / {max}  ·  +{pct}%  ·  МАКС.",
	},
	["prompt.your_fridge_level"] = {
		en = "Your Fridge (Lv {level})",
		ru = "Твой холодильник (ур. {level})",
	},
	["prompt.store_food_bonus"] = { en = "Store Food (+{pct}%)", ru = "Положить еду (+{pct}%)" },
	["prompt.upgrade_fridge_to"] = {
		en = "Upgrade to Lv {next} (${cost})",
		ru = "Улучшить до ур. {next} (${cost})",
	},

	-- ---------------------------------------------------------------------
	-- Client UI: quest tracker and banner (QuestUI)
	-- ---------------------------------------------------------------------
	["quest.header"] = { en = "📜 QUEST {n}/{total}", ru = "📜 ЗАДАНИЕ {n}/{total}" },
	["quest.header_plain"] = { en = "📜 QUEST", ru = "📜 ЗАДАНИЕ" },
	["quest.all_done_header"] = { en = "🏆 ALL DONE", ru = "🏆 ВСЁ ГОТОВО" },
	["quest.all_done_title"] = { en = "All quests complete!", ru = "Все задания выполнены!" },
	["quest.all_done_body"] = {
		en = "The Castle Keeper will have new jobs soon. Keep looking for Pip's letters!",
		ru = "Скоро у Хранителя замка будут новые поручения. А пока ищи письма Пипа!",
	},
	["quest.complete_banner"] = { en = "⭐ QUEST COMPLETE! ⭐", ru = "⭐ ЗАДАНИЕ ВЫПОЛНЕНО! ⭐" },

	-- ---------------------------------------------------------------------
	-- Client UI: the letters window and the Mystery tab (LetterUI, MysteryPage)
	-- ---------------------------------------------------------------------
	["letters.button"] = {
		en = "✉ Pip's letters  {found}/{total}",
		ru = "✉ Письма Пипа  {found}/{total}",
	},
	["letters.list_title"] = {
		en = "✉ Pip's Letters  {found}/{total}",
		ru = "✉ Письма Пипа  {found}/{total}",
	},
	["letters.row_found"] = { en = "✉  #{n}   {title}", ru = "✉  №{n}   {title}" },
	["letters.row_locked"] = { en = "🔒  #{n}   ? ? ?", ru = "🔒  №{n}   ? ? ?" },
	["letters.hint"] = {
		en = "Pip hid glowing letters all around the world. Each one has a riddle that leads to the next!",
		ru = "Пип спрятал светящиеся письма по всему миру. В каждом — загадка, которая ведёт к следующему!",
	},
	["letters.header"] = { en = "✉ Letter {n} of {total}", ru = "✉ Письмо {n} из {total}" },
	["letters.signature"] = { en = "🐉 {@story.LETTER_SIGNATURE}", ru = "🐉 {@story.LETTER_SIGNATURE}" },
	["mystery.page_title"] = { en = "🎄 {@story.MYSTERY.title}", ru = "🎄 {@story.MYSTERY.title}" },
	["mystery.question"] = { en = "🔎 {@story.MYSTERY.question}", ru = "🔎 {@story.MYSTERY.question}" },
	["mystery.clues_header"] = { en = "✉ Clues  {found}/{total}", ru = "✉ Улики  {found}/{total}" },
	["mystery.row_found"] = { en = "#{n}   {icon}  {name}", ru = "№{n}   {icon}  {name}" },
	["mystery.row_missing"] = { en = "#{n}   ???   {hint}", ru = "№{n}   ???   {hint}" },
	["mystery.clue_header"] = { en = "🎄 Clue {n} of {total}", ru = "🎄 Улика {n} из {total}" },
	["mystery.finale_row"] = { en = "💌 {title}", ru = "💌 {title}" },
	["mystery.solved"] = { en = "🎉 Mystery solved!", ru = "🎉 Тайна разгадана!" },
	["mystery.christmas_eve"] = { en = "🎄 It's Christmas Eve!", ru = "🎄 Наступил Сочельник!" },
	["mystery.countdown"] = {
		en = "🌙 {@mystery.sleeps} until Christmas Eve",
		ru = "🌙 До Сочельника: {@mystery.sleeps}",
	},

	-- ---------------------------------------------------------------------
	-- Tool names and tooltips (the hotbar)
	-- ---------------------------------------------------------------------
	["tool.bat"] = { en = "Bat", ru = "Бита" },
	["tool.bat_tip"] = { en = "Castle Defender Bat", ru = "Бита защитника замка" },
	["tool.pistol"] = { en = "Pistol", ru = "Пистолет" },
	["tool.pistol_tip"] = {
		en = "Pistol — 15 dmg, 60 studs",
		ru = "Пистолет — урон 15, дальность 60",
	},
	["tool.rifle"] = { en = "Rifle", ru = "Винтовка" },
	["tool.rifle_tip"] = {
		en = "Rifle — 30 dmg, 120 studs",
		ru = "Винтовка — урон 30, дальность 120",
	},
	["tool.carpet"] = { en = "Flying Carpet", ru = "Ковёр-самолёт" },
	["tool.carpet_tip"] = { en = "A magical flying carpet!", ru = "Волшебный ковёр-самолёт!" },
	["tool.carpet_night_tip"] = {
		en = "A magical flying carpet! Vanishes at dawn.",
		ru = "Волшебный ковёр-самолёт! Исчезнет на рассвете.",
	},

	-- ---------------------------------------------------------------------
	-- Creature kinds (key = Config.CREATURE_KINDS name), as in "wolf defeated"
	-- ---------------------------------------------------------------------
	["creature.wolf"] = { en = "wolf", ru = "волк" },
	["creature.bear"] = { en = "bear", ru = "медведь" },
	["creature.occultist"] = { en = "occultist", ru = "оккультист" },
	["creature.knight"] = { en = "knight", ru = "рыцарь" },
	["creature.ghost"] = { en = "ghost", ru = "призрак" },
	["creature.bat"] = { en = "bat", ru = "летучая мышь" },

	-- ---------------------------------------------------------------------
	-- NPC name tags (key = the NPC's name without a trailing number)
	-- ---------------------------------------------------------------------
	-- Hotel creatures (Config.CREATURE_NAMES_*)
	["npc.Growler"] = { en = "Growler", ru = "Рычун" },
	["npc.Fang"] = { en = "Fang", ru = "Клык" },
	["npc.Shadow"] = { en = "Shadow", ru = "Тень" },
	["npc.Hunter"] = { en = "Hunter", ru = "Охотник" },
	["npc.Snarl"] = { en = "Snarl", ru = "Оскал" },
	["npc.Howl"] = { en = "Howl", ru = "Вой" },
	["npc.Crusher"] = { en = "Crusher", ru = "Крушила" },
	["npc.Grizzly"] = { en = "Grizzly", ru = "Гризли" },
	["npc.Mauler"] = { en = "Mauler", ru = "Громила" },
	["npc.Titan"] = { en = "Titan", ru = "Титан" },
	["npc.Ruin"] = { en = "Ruin", ru = "Погром" },
	["npc.Rend"] = { en = "Rend", ru = "Рвач" },
	["npc.Void"] = { en = "Void", ru = "Пустота" },
	["npc.Specter"] = { en = "Specter", ru = "Привидение" },
	["npc.Wraith"] = { en = "Wraith", ru = "Морок" },
	["npc.Cursed"] = { en = "Cursed", ru = "Проклятый" },
	["npc.Dread"] = { en = "Dread", ru = "Жуть" },
	["npc.Ritual"] = { en = "Ritual", ru = "Ритуал" },
	-- Sky Castle creatures
	["npc.Castle Knight"] = { en = "Castle Knight", ru = "Рыцарь замка" },
	["npc.Library Ghost"] = { en = "Library Ghost", ru = "Библиотечный призрак" },
	["npc.Gallery Knight"] = { en = "Gallery Knight", ru = "Рыцарь галереи" },
	["npc.Tower Bat"] = { en = "Tower Bat", ru = "Башенная летучая мышь" },
	-- Creatures around the map (WorldPopulation)
	["npc.McGuard"] = { en = "McGuard", ru = "Мак-Охранник" },
	["npc.McHunter"] = { en = "McHunter", ru = "Мак-Охотник" },
	["npc.PizzaWolf"] = { en = "PizzaWolf", ru = "Пицца-волк" },
	["npc.PizzaBear"] = { en = "PizzaBear", ru = "Пицца-медведь" },
	["npc.CastleGuard"] = { en = "CastleGuard", ru = "Страж замка" },
	["npc.CastleOccultist"] = { en = "CastleOccultist", ru = "Оккультист замка" },
	["npc.CastleWraith"] = { en = "CastleWraith", ru = "Призрак замка" },
	["npc.ZombiePatrol"] = { en = "ZombiePatrol", ru = "Зомби-патруль" },
	["npc.RamStalker"] = { en = "RamStalker", ru = "Баран-преследователь" },
	["npc.Drifter"] = { en = "Drifter", ru = "Бродяга" },
	["npc.Stalker"] = { en = "Stalker", ru = "Преследователь" },
	["npc.Phantom"] = { en = "Phantom", ru = "Фантом" },
	-- Hotel guards (HunterAI)
	["npc.Officer Rex"] = { en = "Officer Rex", ru = "Офицер Рекс" },
	["npc.Deputy Mal"] = { en = "Deputy Mal", ru = "Помощник Мэл" },
	["npc.Constable Vex"] = { en = "Constable Vex", ru = "Констебль Векс" },
	-- Ambient animals
	["npc.Dog"] = { en = "Dog", ru = "Пёс" },
	["npc.Cat"] = { en = "Cat", ru = "Кошка" },
}
