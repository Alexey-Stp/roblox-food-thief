-- StringsRu.lua
-- Every UI and message string in Russian: the same keys as StringsEn.lua, in
-- the same order (Localization_spec checks). Read through Locale.t; a key
-- missing here shows the English text.
--
-- Rules:
--   • Same {params} as the English entry.
--   • Counts use the 3-form plural syntax: {n|one|few|many}
--     (1 ночь · 2 ночи · 5 ночей).
--   • Insert nouns as "label: value" ("Подарок: Пицца!") so case and gender
--     never have to agree, and avoid gendered verbs about the player.

return {
	-- ---------------------------------------------------------------------
	-- Food names (key = Config.FOOD_TYPES name, which is also the saved id)
	-- ---------------------------------------------------------------------
	["food.Pizza"] = "Пицца",
	["food.Burger"] = "Бургер",
	["food.Cake"] = "Торт",
	["food.Bread"] = "Хлеб",
	["food.Apple"] = "Яблоко",
	["food.Donut"] = "Пончик",
	["food.Sushi"] = "Суши",
	["food.Gingerbread"] = "Имбирный пряник",
	["food.Candy Cane"] = "Карамельная трость",

	-- ---------------------------------------------------------------------
	-- The Christmas Mystery
	-- ---------------------------------------------------------------------
	["mystery.sleeps"] = "{n} {n|ночь|ночи|ночей}",
	["prompt.talk"] = "Поговорить",
	["label.present_tag"] = "🏷 {@story.MYSTERY.present.tag}",

	-- ---------------------------------------------------------------------
	-- ProximityPrompts
	-- ---------------------------------------------------------------------
	["prompt.pick_up"] = "Подобрать",

	-- ---------------------------------------------------------------------
	-- Toasts (ToolUtil.notify): food and the safe base
	-- ---------------------------------------------------------------------
	["notify.hands_full"] = "Руки заняты!",
	["notify.no_food_to_sell"] = "Продавать нечего: еды нет",
	["notify.sold"] = "Продано еды: {n} — ${money}",
	["notify.max_reached"] = "Уже максимум!",
	["notify.need_money"] = "Нужно ${cost}",
	["notify.bought_speed"] = "Ускорение куплено!",
	["notify.bought_jump"] = "Прыжок выше куплен!",
	["notify.prize_box_wait"] = "Коробка с призом откроется через {seconds} с",
	["notify.prize_box_reward"] = "Коробка с призом: +${money}!",
	["notify.multiplier_collected"] = "Забрано из умножителя: {n} шт.",
	["notify.multiplier_waiting"] = "Руки заняты! В умножителе ещё ждёт еда: {n} шт.",
	["notify.multiplier_processing"] = "Еда умножается: осталось {seconds} с",
	["notify.multiplier_insert"] = "Положи украденную еду (умноженную еду нельзя умножить снова)",
	["notify.multiplier_inserted"] = "Загружено: {food}. Возвращайся через {seconds} с",

	-- ---------------------------------------------------------------------
	-- Signs at the safe base (stamped labels)
	-- ---------------------------------------------------------------------
	["label.fridge"] = "Холодильник {n}",
	["label.sell_stand"] = "ПРОДАЖА ЕДЫ\n[Нажми E]",
	["label.shop"] = "МАГАЗИН",
	["label.speed_boost"] = "Ускорение\n{cost}$",
	["label.jump_boost"] = "Прыжок выше\n{cost}$",
	["label.top_players"] = "ЛУЧШИЕ ИГРОКИ",
	["label.richest"] = "   САМЫЕ БОГАТЫЕ ВОРИШКИ   {rows}",
	["label.prize_box"] = "КОРОБКА С ПРИЗОМ!",
	["label.safe_base"] = "ТВОЯ БЕЗОПАСНАЯ БАЗА\nХрани и продавай еду!",
	["label.multiplier"] = "УМНОЖИТЕЛЬ ЕДЫ",
	["label.multiplier_busy"] = "УМНОЖИТЕЛЬ ЕДЫ (ЗАНЯТ)",

	-- ---------------------------------------------------------------------
	-- Prompts at the safe base and on food
	-- ---------------------------------------------------------------------
	["prompt.collect"] = "Забрать",
	["prompt.air_drop"] = "{food} (груз с самолёта!)",
	["prompt.sell_all"] = "Продать всю еду",
	["prompt.market_stall"] = "Рыночный прилавок",
	["prompt.buy_speed"] = "Купить ускорение",
	["prompt.buy_jump"] = "Купить прыжок выше",
	["prompt.open_prize_box"] = "Открыть коробку",
	["prompt.prize_box"] = "Коробка удачи",
	["prompt.use_multiplier"] = "Включить умножитель",
	["prompt.multiplier"] = "Умножитель еды",

	-- ---------------------------------------------------------------------
	-- Fridges (RefrigeratorSystem toasts; FridgeClient prompts and popup)
	-- ---------------------------------------------------------------------
	["notify.fridge_nothing"] = "Нечего класть: вся еда уже охлаждена на ур. {level}",
	["notify.score_plus"] = "+{score} {score|очко|очка|очков}",
	["notify.fridge_max"] = "Холодильник уже на максимальном уровне",
	["notify.fridge_need_money"] = "Для улучшения холодильника нужно ${cost}",
	["notify.fridge_upgraded"] = "Холодильник улучшен до ур. {level}!",
	["fridge.items"] = "{n} {n|предмет|предмета|предметов}",
	["fridge.info_default"] = "Холодильник — [E] положить еду · удерживай [R] — улучшить",
	["prompt.store_food"] = "Положить еду",
	["prompt.upgrade_fridge"] = "Улучшить холодильник",
	["prompt.your_fridge"] = "Твой холодильник",

	-- ---------------------------------------------------------------------
	-- Toasts: chests, carpets, giving food, creatures
	-- ---------------------------------------------------------------------
	["notify.hands_full_sell"] = "Руки заняты! Сначала продай еду или положи её в холодильник.",
	["notify.found_carpet"] = "Найден ковёр-самолёт!",
	["notify.healing_food"] = "Целебная еда: +50 HP",
	["notify.carpet_already"] = "Ковёр-самолёт у тебя уже есть",
	["notify.their_hands_full"] = "У игрока {name} заняты руки!",
	["notify.gift_received"] = "{name} передаёт тебе: {food}",
	["notify.creature_defeated"] = "Победа: {creature}! +{money} {money|монета|монеты|монет}",

	-- ---------------------------------------------------------------------
	-- Prompts: chests, carpets, food on tables
	-- ---------------------------------------------------------------------
	["prompt.open"] = "Открыть",
	["prompt.loot_chest"] = "Сундук с добычей",
	["prompt.grab_carpet"] = "Взять ковёр",
	["prompt.flying_carpet"] = "Ковёр-самолёт",
	["prompt.take_food"] = "Взять еду",

	-- ---------------------------------------------------------------------
	-- Quests and Pip's letters (QuestSystem toasts, letter prompts, LetterUI)
	-- ---------------------------------------------------------------------
	["notify.quest_complete"] = "✅ Задание выполнено: {title}",
	["notify.quest_complete_money"] = "✅ Задание выполнено: {title} (+${money})",
	["notify.quest_new"] = "📜 Новое задание: {title}",
	["notify.quest_progress"] = "📜 {title}: {progress}/{goal}",
	["notify.letter_loading"] = "✉ Минутку… попробуй ещё раз через секунду!",
	["notify.letter_sealed"] = "✉ {text}",
	["notify.letter_still_sealed"] = "Это письмо пока запечатано.",
	["notify.letter_found"] = "✉ Найдено письмо Пипа №{n}! ({found}/{total})",
	["prompt.read_letter"] = "Прочитать письмо",
	["prompt.letter_for"] = "Письмо №{n} для {@story.CHILD_FORMS.gen}",
	["prompt.read_again"] = "Прочитать снова",
	["prompt.letter_read"] = "Письмо №{n} (прочитано ✓)",

	-- ---------------------------------------------------------------------
	-- Christmas presents under the tree and the Christmas card
	-- ---------------------------------------------------------------------
	["notify.gift_loading"] = "🎁 Минутку… попробуй ещё раз через секунду!",
	["notify.gift_wait"] = "🎁 Эльфы упаковывают следующий подарок! Загляни через {min} мин {sec} с",
	["notify.gift_food"] = "🎁 В подарке: {food}! Это можно продать на рыночном прилавке.",
	["notify.gift_money"] = "🎁 В подарке: ${money}! С Рождеством!",
	["prompt.open_present"] = "Открыть подарок",
	["prompt.christmas_present"] = "Рождественский подарок",

	-- ---------------------------------------------------------------------
	-- The Sky Castle (SkyCastle toasts, prompts and signs)
	-- ---------------------------------------------------------------------
	["notify.loading"] = "Минутку… попробуй ещё раз через секунду!",
	["notify.chest_wait"] = "Сундук откроется через {s} с",
	["notify.chest_reward"] = "+${money}",
	["notify.chest_reward_carpet"] = "+${money} и ковёр-самолёт!",
	["notify.key_found"] = "🗝 Найден ключ от библиотеки! Библиотека — на втором этаже замка.",
	["notify.key_already"] = "Ключ от библиотеки у тебя уже есть.",
	["notify.bookshelf_locked"] = "🔒 В этом шкафу крошечная золотая замочная скважина... Нужен ключ от библиотеки!",
	["notify.treasure_locked"] = "🔒 Запечатано тёмной магией... Открыть дверь поможет только победа над Теневым рыцарем, а он ещё не появился!",
	["notify.portal_locked"] = "✨ Небесный портал проснётся после первой поездки на Небесном лифте!",
	["prompt.eat"] = "Съесть",
	["prompt.healing_food"] = "{food} (+{hp} HP)",
	["food.Sky Apple"] = "Небесное яблоко",
	["food.Star Berry"] = "Звёздная ягода",
	["food.Cloud Cake"] = "Облачный торт",
	["prompt.carpet_chest"] = "Сундук с ковром-самолётом",
	["prompt.keeper"] = "Хранитель замка",
	["prompt.use_library_key"] = "Открыть ключом от библиотеки",
	["prompt.strange_bookshelf"] = "Странный книжный шкаф",
	["prompt.go_back"] = "Вернуться",
	["prompt.library"] = "Библиотека",
	["prompt.throne_room"] = "Тронный зал",
	["prompt.open_treasure_door"] = "Открыть дверь сокровищницы",
	["prompt.treasure_room"] = "Сокровищница",
	["prompt.light_beacon"] = "Зажечь маяк",
	["prompt.beacon_west_tower"] = "Маяк западной башни",
	["prompt.beacon_east_tower"] = "Маяк восточной башни",
	["prompt.beacon_south_tower"] = "Маяк южной башни",
	["prompt.take_key"] = "Взять ключ",
	["prompt.library_key"] = "Ключ от библиотеки",
	["label.keeper"] = "🏰 Хранитель замка",
	["label.gate_banner"] = "✨ {@story.CHILD_FORMS.caps} ✨",
	["label.gate_welcome"] = "Добро пожаловать, {@story.CHILD_FORMS.nom}!",
	["label.heart_for"] = "Сердечко для {@story.CHILD_FORMS.gen}",
	["label.rainbow"] = "Радуга над замком",
	["label.castle_cat"] = "Варежка, кошка замка",
	["label.sky_elevator"] = "☁ НЕБЕСНЫЙ ЛИФТ ☁",
	["label.sky_portal"] = "✨ НЕБЕСНЫЙ ПОРТАЛ",
	["label.home"] = "⬇ ДОМОЙ",

	-- ---------------------------------------------------------------------
	-- The Grand Hotel (RestaurantBuilder signs and prompts)
	-- ---------------------------------------------------------------------
	["label.hotel_sign"] = "ГРАНД-ОТЕЛЬ\nУкради еду!",
	["label.floor_1"] = "ЭТАЖ 1 — ЛЕГКО",
	["label.floor_2"] = "ЭТАЖ 2 — СРЕДНЕ",
	["label.floor_3"] = "ЭТАЖ 3 — СЛОЖНО",
	["label.jump"] = "⬆ ПРЫЖОК",
	["label.lift"] = "ЛИФТ",
	["label.hotel_lift"] = "ЛИФТ Э{a} ↔ Э{b}",
	["label.call_up"] = "ВЫЗОВ ↑ Э{n}",
	["label.call_down"] = "ВЫЗОВ ↓ Э{n}",
	["label.bar"] = "БАР",
	["label.reception"] = "РЕГИСТРАЦИЯ",
	["prompt.lights_off"] = "Выключить свет",
	["prompt.lights_on"] = "Включить свет",
	["prompt.light_switch"] = "Выключатель",
	["prompt.open_door"] = "Открыть дверь",
	["prompt.close_door"] = "Закрыть дверь",
	["prompt.hotel_door"] = "Дверь отеля",
	["prompt.open_lift_door"] = "Открыть дверь лифта",
	["prompt.close_lift_door"] = "Закрыть дверь лифта",
	["prompt.ride_up"] = "Ехать на этаж {n} ↑",
	["prompt.ride_down"] = "Ехать на этаж {n} ↓",
	["prompt.hotel_lift"] = "Лифт отеля",
	["prompt.call_lift"] = "Вызвать лифт",
	["prompt.elevator"] = "Лифт",

	-- ---------------------------------------------------------------------
	-- Lifts (LiftUtil: title and stop labels are keys)
	-- ---------------------------------------------------------------------
	["lift.go_to"] = "Ехать: {stop}",
	["lift.call"] = "Вызвать: {title}",
	["lift.sky_elevator"] = "Небесный лифт",
	["lift.castle"] = "Лифт замка",
	["lift.west_tower"] = "Лифт западной башни",
	["lift.east_tower"] = "Лифт восточной башни",
	["lift.south_tower"] = "Лифт южной башни",
	["lift.stop.ground"] = "Внизу",
	["lift.stop.beacon"] = "Маяк",
	["lift.stop.sky_castle"] = "Небесный замок",
	["lift.stop.great_hall"] = "Большой зал",
	["lift.stop.library"] = "Библиотека",
	["lift.stop.throne_room"] = "Тронный зал",

	-- ---------------------------------------------------------------------
	-- Client UI: shared buttons and the ⚙ Settings panel
	-- ---------------------------------------------------------------------
	["ui.close"] = "Закрыть",
	["ui.next"] = "Далее ▶",
	["ui.ok"] = "ОК ✓",
	["ui.tab_letters"] = "✉ Письма",
	["ui.tab_mystery"] = "🎄 Тайна",
	["settings.title"] = "⚙ Настройки",
	["settings.music"] = "Музыка",
	["settings.on"] = "Вкл.",
	["settings.off"] = "Выкл.",

	-- ---------------------------------------------------------------------
	-- Client UI: HUD, clock, carpet banners
	-- ---------------------------------------------------------------------
	["hud.speed"] = "⚡ Скор.:  {v}",
	["hud.jump"] = "🦘 Прыж.:  {v}",
	["hud.unsaved"] = "⚠ Сохранённый прогресс не загрузился, поэтому эта игра не сохранится. Попробуй зайти позже!",
	["clock.loading"] = "🕐 Загрузка...",
	["clock.night"] = "🌙 Ночь",
	["clock.evening"] = "🌆 Вечер",
	["clock.dawn"] = "🌅 Рассвет",
	["clock.day"] = "☀ День",
	["clock.dawn_in"] = "До рассвета: {time}",
	["clock.night_in"] = "До ночи: {time}",
	["clock.evening_in"] = "До вечера: {time}",
	["clock.under_a_second"] = "< 1 с",
	["clock.min_sec"] = "{m} мин {s} с",
	["clock.sec"] = "{s} с",
	["carpet.revoked"] = "На рассвете ковёр-самолёт исчез!",
	["carpet.spawned"] = "У ресторана появился ковёр-самолёт!",

	-- ---------------------------------------------------------------------
	-- Client UI: fridge popup and per-player fridge text (FridgeClient)
	-- ---------------------------------------------------------------------
	["fridge.stored"] = "В холодильнике: {food}",
	["fridge.base_price"] = "Базовая цена:    ${money}",
	["fridge.bonus"] = "Бонус холодильника:  +${money}",
	["fridge.final"] = "Итоговая цена:   ${money}",
	["fridge.info"] = "Твой холодильник: ур. {level} / {max}  ·  +{pct}%  ·  дальше ${cost}",
	["fridge.info_max"] = "Твой холодильник: ур. {level} / {max}  ·  +{pct}%  ·  МАКС.",
	["prompt.your_fridge_level"] = "Твой холодильник (ур. {level})",
	["prompt.store_food_bonus"] = "Положить еду (+{pct}%)",
	["prompt.upgrade_fridge_to"] = "Улучшить до ур. {next} (${cost})",

	-- ---------------------------------------------------------------------
	-- Client UI: quest tracker and banner (QuestUI)
	-- ---------------------------------------------------------------------
	["quest.header"] = "📜 ЗАДАНИЕ {n}/{total}",
	["quest.header_plain"] = "📜 ЗАДАНИЕ",
	["quest.all_done_header"] = "🏆 ВСЁ ГОТОВО",
	["quest.all_done_title"] = "Все задания выполнены!",
	["quest.all_done_body"] = "Скоро у Хранителя замка будут новые поручения. А пока ищи письма Пипа!",
	["quest.complete_banner"] = "⭐ ЗАДАНИЕ ВЫПОЛНЕНО! ⭐",

	-- ---------------------------------------------------------------------
	-- Client UI: the letters window and the Mystery tab (LetterUI, MysteryPage)
	-- ---------------------------------------------------------------------
	["letters.button"] = "✉ Письма Пипа  {found}/{total}",
	["letters.list_title"] = "✉ Письма Пипа  {found}/{total}",
	["letters.row_found"] = "✉  №{n}   {title}",
	["letters.row_locked"] = "🔒  №{n}   ? ? ?",
	["letters.hint"] = "Пип спрятал светящиеся письма по всему миру. В каждом — загадка, которая ведёт к следующему!",
	["letters.header"] = "✉ Письмо {n} из {total}",
	["letters.signature"] = "🐉 {@story.LETTER_SIGNATURE}",
	["mystery.page_title"] = "🎄 {@story.MYSTERY.title}",
	["mystery.question"] = "🔎 {@story.MYSTERY.question}",
	["mystery.clues_header"] = "✉ Улики  {found}/{total}",
	["mystery.row_found"] = "№{n}   {icon}  {name}",
	["mystery.row_missing"] = "№{n}   ???   {hint}",
	["mystery.clue_header"] = "🎄 Улика {n} из {total}",
	["mystery.finale_row"] = "💌 {title}",
	["mystery.solved"] = "🎉 Тайна разгадана!",
	["mystery.christmas_eve"] = "🎄 Наступил Сочельник!",
	["mystery.countdown"] = "🌙 До Сочельника: {@mystery.sleeps}",

	-- ---------------------------------------------------------------------
	-- Tool names and tooltips (the hotbar)
	-- ---------------------------------------------------------------------
	["tool.bat"] = "Бита",
	["tool.bat_tip"] = "Бита защитника замка",
	["tool.pistol"] = "Пистолет",
	["tool.pistol_tip"] = "Пистолет — урон 15, дальность 60",
	["tool.rifle"] = "Винтовка",
	["tool.rifle_tip"] = "Винтовка — урон 30, дальность 120",
	["tool.carpet"] = "Ковёр-самолёт",
	["tool.carpet_tip"] = "Волшебный ковёр-самолёт!",
	["tool.carpet_night_tip"] = "Волшебный ковёр-самолёт! Исчезнет на рассвете.",

	-- ---------------------------------------------------------------------
	-- Creature kinds (key = Config.CREATURE_KINDS name), as in "wolf defeated"
	-- ---------------------------------------------------------------------
	["creature.wolf"] = "волк",
	["creature.bear"] = "медведь",
	["creature.occultist"] = "оккультист",
	["creature.knight"] = "рыцарь",
	["creature.ghost"] = "призрак",
	["creature.bat"] = "летучая мышь",

	-- ---------------------------------------------------------------------
	-- NPC name tags (key = the NPC's name without a trailing number)
	-- ---------------------------------------------------------------------
	-- Hotel creatures (Config.CREATURE_NAMES_*)
	["npc.Growler"] = "Рычун",
	["npc.Fang"] = "Клык",
	["npc.Shadow"] = "Тень",
	["npc.Hunter"] = "Охотник",
	["npc.Snarl"] = "Оскал",
	["npc.Howl"] = "Вой",
	["npc.Crusher"] = "Крушила",
	["npc.Grizzly"] = "Гризли",
	["npc.Mauler"] = "Громила",
	["npc.Titan"] = "Титан",
	["npc.Ruin"] = "Погром",
	["npc.Rend"] = "Рвач",
	["npc.Void"] = "Пустота",
	["npc.Specter"] = "Привидение",
	["npc.Wraith"] = "Морок",
	["npc.Cursed"] = "Проклятый",
	["npc.Dread"] = "Жуть",
	["npc.Ritual"] = "Ритуал",
	-- Sky Castle creatures
	["npc.Castle Knight"] = "Рыцарь замка",
	["npc.Library Ghost"] = "Библиотечный призрак",
	["npc.Gallery Knight"] = "Рыцарь галереи",
	["npc.Tower Bat"] = "Башенная летучая мышь",
	-- Creatures around the map (WorldPopulation)
	["npc.McGuard"] = "Мак-Охранник",
	["npc.McHunter"] = "Мак-Охотник",
	["npc.PizzaWolf"] = "Пицца-волк",
	["npc.PizzaBear"] = "Пицца-медведь",
	["npc.CastleGuard"] = "Страж замка",
	["npc.CastleOccultist"] = "Оккультист замка",
	["npc.CastleWraith"] = "Призрак замка",
	["npc.ZombiePatrol"] = "Зомби-патруль",
	["npc.RamStalker"] = "Баран-преследователь",
	["npc.Drifter"] = "Бродяга",
	["npc.Stalker"] = "Преследователь",
	["npc.Phantom"] = "Фантом",
	-- Hotel guards (HunterAI)
	["npc.Officer Rex"] = "Офицер Рекс",
	["npc.Deputy Mal"] = "Помощник Мэл",
	["npc.Constable Vex"] = "Констебль Векс",
	-- Ambient animals
	["npc.Dog"] = "Пёс",
	["npc.Cat"] = "Кошка",
}
