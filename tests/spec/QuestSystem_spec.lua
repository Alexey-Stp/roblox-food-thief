-- QuestSystem_spec.lua
-- Tests for the quest chain and Pip's letters, wired to the real GameSystems
-- (in-memory DataStore) so progress persistence is covered end to end.

local function fresh(name)
    package.loaded[name] = nil
    return require(name)
end

-- Builds a fresh server: GameSystems + QuestSystem with real RemoteEvents.
-- quests (optional) replaces StoryContent.QUESTS for the test.
local function setup(quests)
    resetServices()
    resetWorkspace()
    _G._mockSharedFolder._children = {}
    local Config = fresh("src.server.modules.Config")
    fresh("src.server.modules.ToolUtil")
    fresh("src.shared.BuildUtil")
    local StoryContent = fresh("src.shared.StoryContent")
    if quests then
        -- Test chains keep each reward next to its step; the game keeps them in Config
        StoryContent.QUESTS = quests
        Config.QUEST_REWARDS = {}
        for _, step in ipairs(quests) do
            Config.QUEST_REWARDS[step.id] = step.reward
        end
    end
    local RemoteEvents = fresh("src.shared.RemoteEvents")
    local GameSystems = fresh("src.server.modules.GameSystems")
    local QuestSystem = fresh("src.server.modules.QuestSystem")

    local env = {
        ToolUtil = require("src.server.modules.ToolUtil"),
        Config = Config,
        StoryContent = StoryContent,
        RemoteEvents = RemoteEvents,
        GameSystems = GameSystems,
        QuestSystem = QuestSystem,
        updates = {},
        dialogues = {},
        letters = {},
        notes = {},
    }
    RemoteEvents.QuestUpdate.FireClient = function(_self, _player, payload)
        table.insert(env.updates, payload)
    end
    RemoteEvents.ShowDialogue.FireClient = function(_self, _player, payload)
        table.insert(env.dialogues, payload)
    end
    RemoteEvents.ShowLetter.FireClient = function(_self, _player, letterId)
        table.insert(env.letters, letterId)
    end
    RemoteEvents.Notify.FireClient = function(_self, _player, text)
        table.insert(env.notes, text)
    end

    GameSystems.init(Config)
    QuestSystem.init(RemoteEvents, Config, GameSystems, StoryContent)
    return env
end

local function store()
    return game:GetService("DataStoreService")._stores["PlayerData_v3"]
end

local function makePlayer(userId)
    local player = Instance.new("Player")
    player.Name = "Quester" .. userId
    player.UserId = userId
    player.Backpack = Instance.new("Backpack")
    player.Parent = game:GetService("Players")
    return player
end

-- Joins a player (optionally with a saved record) and returns it.
local function join(userId, savedData)
    if savedData then
        store()._data[tostring(userId)] = savedData
    end
    local player = makePlayer(userId)
    game:GetService("Players")._onPlayerAdded(player)
    return player
end

local function leave(player)
    game:GetService("Players")._onPlayerRemoving(player)
end

local function stat(player, name)
    return player:FindFirstChild("leaderstats"):FindFirstChild(name).Value
end

local function lastUpdate(env)
    return env.updates[#env.updates]
end

local function hasNote(env, pattern)
    for _, text in ipairs(env.notes) do
        if string.find(text, pattern, 1, true) then
            return true
        end
    end
    return false
end

local function steal(env, player)
    env.RemoteEvents.FoodStolenServer:Fire(player, Vector3.new(0, 0, 0))
end

local function event(env, player, kind, id)
    env.RemoteEvents.QuestEvent:Fire(player, kind, id)
end

local SNACK_RUN = {
    {
        id = "snack_run",
        title = "Snack Run",
        text = "Steal three snacks.",
        trigger = { kind = "steal", count = 3 },
        reward = { money = 10, score = 5 },
    },
}

local LAST_STEP = {
    id = "last_step",
    title = "The End",
    text = "Go to the end.",
    trigger = { kind = "visit", id = "the_end" },
    reward = { money = 1 },
}

-- The key can be found before its step comes up (doneIfFlag)
local KEY_HUNT = {
    {
        id = "light",
        title = "Light",
        text = "Light a beacon.",
        trigger = { kind = "beacon" },
        reward = { money = 10 },
    },
    {
        id = "find_key",
        title = "Find the Key",
        text = "Find the key.",
        trigger = { kind = "item", id = "library_key" },
        doneIfFlag = "key:library",
        reward = { money = 60 },
    },
}

-- A unique step that comes up after another one
local EARLY_BEACONS = {
    {
        id = "warm_up",
        title = "Warm Up",
        text = "Steal once.",
        trigger = { kind = "steal" },
        reward = { money = 5 },
    },
    {
        id = "light_beacons",
        title = "Light the Beacons",
        text = "Light two beacons.",
        trigger = { kind = "beacon", count = 2, unique = true },
        reward = { money = 40 },
    },
}

local BEACONS = {
    {
        id = "light_beacons",
        title = "Light the Beacons",
        text = "Light all three beacons.",
        trigger = { kind = "beacon", count = 3, unique = true },
        reward = { money = 40 },
    },
}

describe("QuestSystem", function()
    -- -----------------------------------------------------------------------
    -- Joining
    -- -----------------------------------------------------------------------
    describe("joining", function()
        it("greets a new player and starts the first quest", function()
            local env = setup()
            join(101)

            assert.equals(1, #env.dialogues)
            assert.same(env.StoryContent.DIALOGUE.welcome.lines, env.dialogues[1].lines)
            local update = lastUpdate(env)
            assert.equals("first_steal", update.step.id)
            assert.equals(1, update.step.index)
            assert.equals(#env.StoryContent.QUESTS, update.step.total)
            assert.equals(0, update.step.progress)
            assert.equals(1, update.step.goal)
            assert.equals(0, update.letters.found)
            assert.equals(#env.StoryContent.LETTERS, update.letters.total)
        end)

        it("lets veterans skip the tutorial steps and welcomes them back", function()
            local env = setup()
            local player = join(102, { foodStolen = 12 })

            assert.same(env.StoryContent.DIALOGUE.welcome_back.lines, env.dialogues[1].lines)
            assert.is_true(env.GameSystems.hasStoryFlag(player, "first_steal"))
            assert.is_true(env.GameSystems.hasStoryFlag(player, "first_sell"))
            assert.equals("find_elevator", lastUpdate(env).step.id)
            assert.equals(0, stat(player, "Money"), "skipped steps pay nothing")
        end)

        it("does not greet a player who already has story progress", function()
            local env = setup()
            join(103, { story = { "first_steal" } })

            assert.equals(0, #env.dialogues)
            assert.equals("first_sell", lastUpdate(env).step.id)
        end)

        it("sends a new seller to find the Sky Elevator, then to ride it", function()
            local env = setup()
            local player = join(105, { story = { "first_steal", "first_sell" } })
            assert.equals("find_elevator", lastUpdate(env).step.id)
            event(env, player, "visit", "sky_elevator")
            assert.is_true(env.GameSystems.hasStoryFlag(player, "find_elevator"))
            assert.equals(env.Config.QUEST_REWARDS.find_elevator.money, stat(player, "Money"))
            assert.equals("ride_elevator", lastUpdate(env).step.id)
        end)

        it("still pays a returning beginner for the steps they haven't done", function()
            local env = setup()
            local player = join(104, { foodStolen = 1, story = { "first_steal" } })

            assert.is_false(env.GameSystems.hasStoryFlag(player, "first_sell"))
            assert.equals("first_sell", lastUpdate(env).step.id)
            event(env, player, "sell")
            assert.is_true(env.GameSystems.hasStoryFlag(player, "first_sell"))
            assert.is_true(stat(player, "Money") > 0, "first_sell paid its reward")
        end)
    end)

    -- -----------------------------------------------------------------------
    -- The chain
    -- -----------------------------------------------------------------------
    describe("quest chain", function()
        it("completes the first step on a steal and pays its reward", function()
            local env = setup()
            local player = join(201)
            steal(env, player)

            assert.equals(20, stat(player, "Money"))
            assert.equals(20, stat(player, "Score"))
            assert.is_true(hasNote(env, "Quest complete: Become a Food Thief (+$20)"))
            assert.is_true(hasNote(env, "New quest: Cash In"))
            local update = lastUpdate(env)
            assert.equals("Become a Food Thief", update.completed)
            assert.equals("first_sell", update.step.id)
            assert.equals(2, update.step.index)
        end)

        it("ignores events for a step that is not current", function()
            local env = setup()
            local player = join(202)
            event(env, player, "sell")

            assert.equals(0, stat(player, "Money"))
            assert.is_false(env.GameSystems.hasStoryFlag(player, "first_sell"))
        end)

        it("never pays a step twice", function()
            local env = setup()
            local player = join(203)
            steal(env, player)
            steal(env, player)
            steal(env, player)

            assert.equals(20, stat(player, "Money"))
        end)

        it("only counts the trigger's own id", function()
            local env = setup()
            local player = join(204, { story = { "first_steal", "first_sell", "find_elevator" } })
            event(env, player, "ride", "hotel_lift")
            assert.equals(0, stat(player, "Money"))

            event(env, player, "ride", "sky_elevator")
            assert.equals(50, stat(player, "Money"))
            local arrival = env.dialogues[#env.dialogues]
            assert.same(env.StoryContent.DIALOGUE.castle_arrival.lines, arrival.lines)
        end)

        it("reports no step once the chain is finished", function()
            local env = setup({ LAST_STEP })
            local player = join(205)
            event(env, player, "visit", "the_end")

            local update = lastUpdate(env)
            assert.is_nil(update.step)
            assert.equals("The End", update.completed)
        end)

        it("ignores events until the player's saved progress has loaded", function()
            local env = setup()
            local player = makePlayer(206)
            store()._data["206"] = { story = { "first_steal" } }
            local realGet = store().GetAsync
            store().GetAsync = function(self, key)
                steal(env, player) -- arrives during the load window
                return realGet(self, key)
            end
            game:GetService("Players")._onPlayerAdded(player)

            assert.equals(0, stat(player, "Money"))
            assert.equals("first_sell", lastUpdate(env).step.id)
        end)

        it("keeps finished steps across a rejoin", function()
            local env = setup()
            local player = join(207)
            steal(env, player)
            leave(player)
            local saved = store()._data["207"]

            local env2 = setup()
            local again = join(207, saved)
            assert.equals("first_sell", lastUpdate(env2).step.id)
            assert.equals(0, #env2.dialogues, "a returning player isn't greeted again")
            assert.equals(20, stat(again, "Money"))
            assert.is_not_nil(env) -- first server's state is independent
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Counted and unique steps
    -- -----------------------------------------------------------------------
    describe("counted steps", function()
        it("shows progress and completes at the goal", function()
            local env = setup(SNACK_RUN)
            local player = join(301)
            steal(env, player)
            steal(env, player)

            assert.is_true(hasNote(env, "Snack Run: 2/3"))
            assert.equals(2, lastUpdate(env).step.progress)
            assert.equals(3, lastUpdate(env).step.goal)
            assert.equals(0, stat(player, "Money"))

            steal(env, player)
            assert.equals(10, stat(player, "Money"))
            assert.equals(5, stat(player, "Score"))
        end)

        it("counts per session: progress starts over after leaving", function()
            local env = setup(SNACK_RUN)
            local player = join(302)
            steal(env, player)
            steal(env, player)
            leave(player)

            join(302)
            assert.equals(0, lastUpdate(env).step.progress)
        end)

        it("counts each player separately", function()
            local env = setup(SNACK_RUN)
            local a = join(303)
            local b = join(304)
            steal(env, a)
            steal(env, a)
            steal(env, b)
            steal(env, a)

            assert.equals(10, stat(a, "Money"))
            assert.equals(0, stat(b, "Money"))
        end)
    end)

    describe("unique steps", function()
        it("counts different ids only and ignores a missing id", function()
            local env = setup(BEACONS)
            local player = join(401)
            event(env, player, "beacon", "north")
            event(env, player, "beacon", "north")
            event(env, player, "beacon", nil)

            assert.equals(1, lastUpdate(env).step.progress)
            event(env, player, "beacon", "east")
            event(env, player, "beacon", "west")
            assert.equals(40, stat(player, "Money"))
        end)

        it("saves unique progress, so it survives leaving the game", function()
            local env = setup(BEACONS)
            local player = join(402)
            event(env, player, "beacon", "north")
            event(env, player, "beacon", "east")
            leave(player)

            local again = join(402)
            assert.equals(2, lastUpdate(env).step.progress)
            event(env, again, "beacon", "east")
            assert.equals(0, stat(again, "Money"), "a beacon lit last session doesn't count twice")
            event(env, again, "beacon", "west")
            assert.equals(40, stat(again, "Money"))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Steps already proven (doneIfFlag)
    -- -----------------------------------------------------------------------
    describe("steps the player already did", function()
        it("remembers a beacon lit before its step comes up", function()
            local env = setup(EARLY_BEACONS)
            local player = join(611)
            event(env, player, "beacon", "west_tower")
            assert.equals(0, stat(player, "Money"))

            steal(env, player)
            local update = lastUpdate(env)
            assert.equals("light_beacons", update.step.id)
            assert.equals(1, update.step.progress)

            event(env, player, "beacon", "east_tower")
            assert.equals(45, stat(player, "Money"))
        end)

        it("completes a unique step at once when all of it was done early", function()
            local env = setup(EARLY_BEACONS)
            local player = join(612)
            event(env, player, "beacon", "west_tower")
            event(env, player, "beacon", "east_tower")
            steal(env, player)

            assert.is_true(env.GameSystems.hasStoryFlag(player, "light_beacons"))
            assert.equals(45, stat(player, "Money"))
            assert.is_nil(lastUpdate(env).step)
        end)

        it("counts a Sky Elevator ride taken before the ride quest", function()
            local env = setup()
            local rode = env.StoryContent.FLAGS.RODE_SKY_ELEVATOR
            local player = join(613, { story = { "first_steal", rode } })
            event(env, player, "sell")

            assert.is_true(env.GameSystems.hasStoryFlag(player, "find_elevator"), "riding it is finding it")
            assert.is_true(env.GameSystems.hasStoryFlag(player, "ride_elevator"))
            assert.equals(30 + 15 + 50, stat(player, "Money"))
            assert.equals("meet_keeper", lastUpdate(env).step.id)
        end)

        it("completes the next step at once when its flag is already earned", function()
            local env = setup(KEY_HUNT)
            local player = join(601, { story = { "key:library" } })
            event(env, player, "beacon", "west_tower")

            assert.is_true(env.GameSystems.hasStoryFlag(player, "find_key"))
            assert.equals(70, stat(player, "Money"))
            assert.is_nil(lastUpdate(env).step)
            assert.is_false(hasNote(env, "New quest: Find the Key"))
        end)

        it("completes it on join when the flag was saved earlier", function()
            local env = setup(KEY_HUNT)
            local player = join(602, { story = { "light", "key:library" } })

            assert.is_true(env.GameSystems.hasStoryFlag(player, "find_key"))
            assert.equals(60, stat(player, "Money"))
            assert.equals(1, #env.updates, "one update after the catch-up")
        end)

        it("waits for the real event without the flag", function()
            local env = setup(KEY_HUNT)
            local player = join(603)
            event(env, player, "beacon", "west_tower")

            assert.equals("find_key", lastUpdate(env).step.id)
            event(env, player, "item", "library_key")
            assert.equals(70, stat(player, "Money"))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- The Castle Keeper
    -- -----------------------------------------------------------------------
    describe("clear_castle", function()
        -- A player whose current step is clear_castle: every earlier step done
        local function atClearCastle(env, userId)
            local story = {}
            for _, step in ipairs(env.StoryContent.QUESTS) do
                if step.id == "clear_castle" then
                    break
                end
                table.insert(story, step.id)
            end
            local player = join(userId, { story = story })
            assert.equals("clear_castle", lastUpdate(env).step.id)
            return player
        end

        it("clear_castle counts defeated:castle events, from any helper, up to 5", function()
            local env = setup()
            local player = atClearCastle(env, 901)
            local money, score = stat(player, "Money"), stat(player, "Score")
            for _ = 1, 4 do
                event(env, player, "defeated", "castle")
            end
            assert.is_false(env.GameSystems.hasStoryFlag(player, "clear_castle"))
            assert.equals(4, lastUpdate(env).step.progress)
            assert.equals(5, lastUpdate(env).step.goal)

            event(env, player, "defeated", "castle")
            assert.is_true(env.GameSystems.hasStoryFlag(player, "clear_castle"))
            assert.equals(money + 100, stat(player, "Money"))
            assert.equals(score + 100, stat(player, "Score"))
        end)

        it("clear_castle ignores defeated:wolf", function()
            local env = setup()
            local player = atClearCastle(env, 902)
            for _ = 1, 5 do
                event(env, player, "defeated", "wolf")
            end
            assert.is_false(env.GameSystems.hasStoryFlag(player, "clear_castle"))
            assert.equals(0, lastUpdate(env).step.progress)
        end)
    end)

    describe("Castle Keeper", function()
        local function lastDialogue(env)
            return env.dialogues[#env.dialogues]
        end

        it("gives a quest-complete dialogue its reading grace even right after another dialogue", function()
            local env = setup()
            local player = join(703, { story = { "first_steal", "first_sell", "find_elevator" } })
            local realClock = os.clock
            finally(function() os.clock = realClock end)
            local now = 500
            os.clock = function() return now end

            env.QuestSystem.showDialogue(player, "keeper_idle") -- a grace starts the cooldown
            now = 510
            event(env, player, "ride", "sky_elevator") -- completes with the castle_arrival dialogue
            local lines = #env.StoryContent.DIALOGUE.castle_arrival.lines
            local seconds = math.max(env.Config.READING_GRACE_MIN,
                math.min(env.Config.READING_GRACE_MAX, lines * env.Config.READING_GRACE_PER_LINE))
            assert.equals(510 + seconds, player:GetAttribute("ReadingUntil"))
        end)

        it("gives the player a reading grace while the Keeper speaks", function()
            local env = setup()
            local player = join(702, { story = { "first_steal", "first_sell", "find_elevator", "ride_elevator" } })
            assert.is_false(env.ToolUtil.inReadingGrace(player))
            env.QuestSystem.talkToKeeper(player)
            assert.is_true(env.ToolUtil.inReadingGrace(player))
        end)

        it("completes the talk step and sends the player to the beacons", function()
            local env = setup()
            local player = join(701, { story = { "first_steal", "first_sell", "find_elevator", "ride_elevator" } })
            env.QuestSystem.talkToKeeper(player)

            assert.is_true(env.GameSystems.hasStoryFlag(player, "meet_keeper"))
            assert.equals(25, stat(player, "Money"))
            assert.same(env.StoryContent.DIALOGUE.keeper_beacons.lines, lastDialogue(env).lines)
            assert.equals("light_beacons", lastUpdate(env).step.id)
        end)

        it("gives a hint for the current step and pays nothing", function()
            local env = setup()
            local player = join(702, { story = { "first_steal" } })
            env.QuestSystem.talkToKeeper(player)

            assert.same(env.StoryContent.DIALOGUE.hint_first_sell.lines, lastDialogue(env).lines)
            assert.equals(0, stat(player, "Money"))
        end)

        it("chats when a step has no hint, and thanks players who finished", function()
            local env = setup({ LAST_STEP })
            local player = join(703)
            env.QuestSystem.talkToKeeper(player)
            assert.same(env.StoryContent.DIALOGUE.keeper_idle.lines, lastDialogue(env).lines)

            event(env, player, "visit", "the_end")
            env.QuestSystem.talkToKeeper(player)
            assert.same(env.StoryContent.DIALOGUE.keeper_done.lines, lastDialogue(env).lines)
        end)

        it("answers the Talk prompt", function()
            local env = setup()
            local player = join(704, { story = { "first_steal", "first_sell", "find_elevator", "ride_elevator" } })
            local prompt = Instance.new("ProximityPrompt")
            env.QuestSystem.registerKeeper(prompt)
            prompt.Triggered:_fire(player)

            assert.is_true(env.GameSystems.hasStoryFlag(player, "meet_keeper"))
        end)

        it("says nothing before the player's progress has loaded", function()
            local env = setup()
            local player = makePlayer(705)
            env.QuestSystem.talkToKeeper(player)
            assert.equals(0, #env.dialogues)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Pip's letters
    -- -----------------------------------------------------------------------
    describe("letters", function()
        local function cardPart()
            local part = Instance.new("Part")
            part.Name = "ChristmasCard"
            part.Position = Vector3.new(440, 3, 10)
            part.Parent = workspace
            return part
        end

        it("attaches letter 1 to a Part anchor", function()
            local env = setup()
            local part = cardPart()
            local placed = env.QuestSystem.registerLetters({ xmas_card = part })

            assert.equals(1, placed)
            assert.equals("letter_1", part:GetAttribute("LetterId"))
            assert.equals(1, part:GetAttribute("LetterNumber"))
            local prompt = part:FindFirstChild("LetterPrompt")
            assert.not_nil(prompt)
            assert.equals("Read letter", prompt.ActionText)
            assert.truthy(string.find(prompt.ObjectText, env.StoryContent.CHILD_NAME, 1, true))
            local tagged = game:GetService("CollectionService"):GetTagged(env.QuestSystem.LETTER_TAG)
            assert.equals(part, tagged[1])
        end)

        it("places a glowing scroll at a Vector3 anchor", function()
            local env = setup()
            local placed = env.QuestSystem.registerLetters({ elevator_station = Vector3.new(5, 4, 285) })

            assert.equals(1, placed)
            local model = workspace:FindFirstChild("PipLetter_letter_2")
            assert.not_nil(model)
            local scroll = model:FindFirstChild("Scroll")
            assert.not_nil(scroll)
            assert.equals("letter_2", scroll:GetAttribute("LetterId"))
            assert.not_nil(scroll:FindFirstChild("LetterPrompt"))
        end)

        it("makes every letter a safe spot", function()
            local env = setup()
            local part = cardPart()
            env.QuestSystem.registerLetters({ xmas_card = part, elevator_station = Vector3.new(5, 4, 285) })
            local safe = game:GetService("CollectionService"):GetTagged("CreatureSafe")
            assert.equals(2, #safe)
            assert.is_true(safe[1] == part or safe[2] == part)
        end)

        it("gives the reader the longest reading grace when a letter opens", function()
            local env = setup()
            local part = cardPart()
            env.QuestSystem.registerLetters({ xmas_card = part })
            local player = join(503, { story = { "first_steal", "first_sell" } })
            local realClock = os.clock
            os.clock = function()
                return 500
            end
            part:FindFirstChild("LetterPrompt").Triggered:_fire(player)
            os.clock = realClock
            assert.equals(500 + env.Config.READING_GRACE_MAX, player:GetAttribute("ReadingUntil"))
        end)

        it("skips anchors that are not built yet", function()
            local env = setup()
            assert.equals(0, env.QuestSystem.registerLetters({ some_future_room = Vector3.new(0, 0, 0) }))
            assert.equals(0, env.QuestSystem.registerLetters({}))
        end)

        it("pays the letter reward once and opens the letter every time", function()
            local env = setup()
            local part = cardPart()
            env.QuestSystem.registerLetters({ xmas_card = part })
            local player = join(501, { story = { "first_steal", "first_sell" } })
            local prompt = part:FindFirstChild("LetterPrompt")

            prompt.Triggered:_fire(player)
            assert.equals(env.Config.LETTER_REWARD.money, stat(player, "Money"))
            assert.equals(env.Config.LETTER_REWARD.score, stat(player, "Score"))
            assert.is_true(hasNote(env, "letter #1"))
            assert.same({ "letter_1" }, env.letters)
            local update = lastUpdate(env)
            assert.equals(1, update.letters.found)
            assert.same({ "letter_1" }, update.letters.ids)

            prompt.Triggered:_fire(player)
            assert.equals(env.Config.LETTER_REWARD.money, stat(player, "Money"), "no second reward")
            assert.same({ "letter_1", "letter_1" }, env.letters, "re-reading opens it again")
        end)

        it("does not open or pay a letter before the player's progress has loaded", function()
            local env = setup()
            assert.is_true(env.Config.LETTER_REWARD.money > 0)
            store()._data["712"] = { letters = { "letter_1" } }
            local player = makePlayer(712)
            local realGet = store().GetAsync
            store().GetAsync = function(self, key)
                env.QuestSystem.readLetter(player, "letter_1") -- found last session; not loaded yet
                return realGet(self, key)
            end
            game:GetService("Players")._onPlayerAdded(player)
            store().GetAsync = realGet

            assert.equals(0, stat(player, "Money"), "an already-found letter paid again")
            assert.equals(0, #env.letters)
            assert.is_true(hasNote(env, "One moment"))
        end)

        it("keeps letter 8 sealed until the player has helped beat the Shadow Knight", function()
            local env = setup()
            local scroll = Instance.new("Part")
            scroll.Position = Vector3.new(0, 330, 150)
            scroll.Parent = workspace
            env.QuestSystem.registerLetters({ treasure_room = scroll })
            local player = join(520)
            scroll:FindFirstChild("LetterPrompt").Triggered:_fire(player)

            assert.equals(0, #env.letters, "read through the treasure room wall")
            assert.equals(0, stat(player, "Money"))
            assert.is_false(env.GameSystems.hasLetter(player, "letter_8"))
            assert.is_true(hasNote(env, "sealed"))

            env.GameSystems.addStoryFlag(player, env.StoryContent.FLAGS.BOSS_DEFEATED)
            scroll:FindFirstChild("LetterPrompt").Triggered:_fire(player)
            assert.same({ "letter_8" }, env.letters)
            assert.is_true(env.GameSystems.hasLetter(player, "letter_8"))
        end)

        it("tracks letters per player", function()
            local env = setup()
            local part = cardPart()
            env.QuestSystem.registerLetters({ xmas_card = part })
            local a = join(502)
            local b = join(503)
            part:FindFirstChild("LetterPrompt").Triggered:_fire(a)

            assert.is_true(env.GameSystems.hasLetter(a, "letter_1"))
            assert.is_false(env.GameSystems.hasLetter(b, "letter_1"))
            assert.equals(0, stat(b, "Money"))
        end)

        it("counts a read letter as a quest event", function()
            local env = setup({
                {
                    id = "read_pip",
                    title = "A Letter from Pip",
                    text = "Read Pip's first letter.",
                    trigger = { kind = "letter", id = "letter_1" },
                    reward = { money = 5 },
                },
            })
            local part = cardPart()
            env.QuestSystem.registerLetters({ xmas_card = part })
            local player = join(504)
            part:FindFirstChild("LetterPrompt").Triggered:_fire(player)

            assert.is_true(env.GameSystems.hasStoryFlag(player, "read_pip"))
            assert.equals(env.Config.LETTER_REWARD.money + 5, stat(player, "Money"))
        end)

        it("returns nil for an unknown letter id", function()
            local env = setup()
            assert.is_nil(env.QuestSystem.attachLetter("letter_99", cardPart()))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- A player whose Roblox language is Russian
    -- -----------------------------------------------------------------------
    describe("in Russian", function()
        local Locale = require("src.shared.Locale")
        local LocaleStamp = require("src.shared.LocaleStamp")

        local function joinRussian(userId)
            local player = makePlayer(userId)
            player.LocaleId = "ru-ru"
            game:GetService("Players")._onPlayerAdded(player)
            return player
        end

        local function record(list, id)
            for _, entry in ipairs(list) do
                if entry.id == id then
                    return entry
                end
            end
            return nil
        end

        it("greets them and reports quests in Russian", function()
            local env = setup()
            local RU = Locale.story("ru", env.StoryContent)
            local player = joinRussian(901)
            assert.same(RU.DIALOGUE.welcome.lines, env.dialogues[1].lines)

            steal(env, player)
            assert.is_true(hasNote(env, "Задание выполнено: " .. record(RU.QUESTS, "first_steal").title))
            assert.is_true(hasNote(env, "Новое задание: " .. record(RU.QUESTS, "first_sell").title))
            assert.is_false(hasNote(env, "Quest complete"))
            local update = lastUpdate(env)
            assert.equals("first_steal", update.completedId)
            assert.equals("first_sell", update.step.id)
        end)

        it("tells them about letters in Russian", function()
            local env = setup()
            local RU = Locale.story("ru", env.StoryContent)
            local scroll = Instance.new("Part")
            scroll.Position = Vector3.new(0, 330, 150)
            scroll.Parent = workspace
            env.QuestSystem.registerLetters({ treasure_room = scroll })
            local player = joinRussian(902)
            scroll:FindFirstChild("LetterPrompt").Triggered:_fire(player)
            assert.equals("✉ " .. record(RU.LETTERS, "letter_8").sealedText, env.notes[#env.notes])

            env.GameSystems.addStoryFlag(player, env.StoryContent.FLAGS.BOSS_DEFEATED)
            scroll:FindFirstChild("LetterPrompt").Triggered:_fire(player)
            assert.is_true(hasNote(env, "Найдено письмо Пипа №8!"))
        end)

        it("stamps the letter prompt for each client's language", function()
            local env = setup()
            local part = Instance.new("Part")
            part.Parent = workspace
            env.QuestSystem.registerLetters({ xmas_card = part })
            local prompt = part:FindFirstChild("LetterPrompt")
            LocaleStamp.render(prompt, "ru")
            assert.equals("Прочитать письмо", prompt.ActionText)
            assert.equals("Письмо №1 для Агаты", prompt.ObjectText)
        end)
    end)
end)
