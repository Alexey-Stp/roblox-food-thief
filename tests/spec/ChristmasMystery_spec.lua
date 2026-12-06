-- ChristmasMystery_spec.lua
-- Tests for the Christmas Mystery: the six messenger animals, who they think
-- is talking (Agata, her friend or anyone else), saved clues and rewards,
-- the Christmas Eve present, Pip's finale and the star keepsake.
-- Wired to the real GameSystems (in-memory DataStore) so saving is covered.

local function fresh(name)
    package.loaded[name] = nil
    return require(name)
end

local AT = 1798066800 -- 24 Dec 2026 00:00 CET
local DAY = 86400
local CLUE_IDS = { "dog", "snowman", "cat", "bunny", "owl", "reindeer" }

local realClock, realTime = os.clock, os.time
local fakeClock, fakeNow = 1000, AT - 18 * DAY

local function Players()
    return game:GetService("Players")
end

-- Builds a fresh server. opts.themeOff = no seasonal theme;
-- opts.decor = build ChristmasDecor first (the tree, presents and card).
-- Starts recording: every FireClient in env.sent[name] as { player, payload },
-- every FireAllClients in env.broadcasts (the mystery must never broadcast)
local function recordSends(env)
    env.sent = { ShowDialogue = {}, MysteryUpdate = {}, PlayFinale = {}, Notify = {} }
    env.broadcasts = {}
    for name in pairs(env.sent) do
        env.RemoteEvents[name].FireClient = function(_self, player, payload)
            table.insert(env.sent[name], { player = player, payload = payload })
        end
        env.RemoteEvents[name].FireAllClients = function(_self, payload)
            table.insert(env.broadcasts, { name = name, payload = payload })
        end
    end
end

-- Every recorded targeted send went to player; returns how many there were
local function allSentTo(env, player)
    local count = 0
    for name, list in pairs(env.sent) do
        for _, entry in ipairs(list) do
            count = count + 1
            assert.equals(player, entry.player, name .. " went to someone else")
        end
    end
    assert.same({}, env.broadcasts, "nothing is broadcast")
    return count
end

local function setup(opts)
    opts = opts or {}
    resetServices()
    resetWorkspace()
    _G._mockSharedFolder._children = {}
    local Config = fresh("src.server.modules.Config")
    if opts.themeOff then
        Config.SEASONAL_THEME = nil
    end
    fresh("src.server.modules.ToolUtil")
    fresh("src.shared.BuildUtil")
    fresh("src.shared.MysteryRules")
    local StoryContent = fresh("src.shared.StoryContent")
    local RemoteEvents = fresh("src.shared.RemoteEvents")
    local GameSystems = fresh("src.server.modules.GameSystems")
    fresh("src.server.modules.MysteryModels")
    local ChristmasMystery = fresh("src.server.modules.ChristmasMystery")

    local env = {
        Config = Config,
        StoryContent = StoryContent,
        M = StoryContent.MYSTERY,
        RemoteEvents = RemoteEvents,
        GameSystems = GameSystems,
        ChristmasMystery = ChristmasMystery,
    }
    recordSends(env)

    GameSystems.init(Config)
    env.quest = {
        currentStep = function()
            return { tip = "Ride the Sky Elevator." }
        end,
    }
    ChristmasMystery.init(Config, GameSystems, RemoteEvents, StoryContent, env.quest)
    if opts.base then
        local BaseBuilder = fresh("src.server.modules.BaseBuilder")
        BaseBuilder.init(GameSystems, Config, RemoteEvents)
        BaseBuilder.build()
    end
    if opts.decor then
        local ChristmasDecor = fresh("src.server.modules.ChristmasDecor")
        ChristmasDecor.init(Config, GameSystems, RemoteEvents, StoryContent)
        ChristmasDecor.build()
    end
    env.refs = ChristmasMystery.build()
    return env
end

local function store()
    return game:GetService("DataStoreService")._stores["PlayerData_v3"]
end

local function join(userId, name, savedData)
    if savedData then
        store()._data[tostring(userId)] = savedData
    end
    local player = Instance.new("Player")
    player.Name = name or ("Player" .. userId)
    player.UserId = userId
    player.Backpack = Instance.new("Backpack")
    player.Parent = Players()
    table.insert(Players()._playerList, player)
    Players()._onPlayerAdded(player)
    return player
end

local function leave(player)
    local list = Players()._playerList
    for i, p in ipairs(list) do
        if p == player then
            table.remove(list, i)
            break
        end
    end
    Players()._onPlayerRemoving(player)
end

local function stat(player, name)
    return player:FindFirstChild("leaderstats"):FindFirstChild(name).Value
end

local function flag(env, player, ...)
    for _, id in ipairs({ ... }) do
        env.GameSystems.addStoryFlag(player, "clue:" .. id)
    end
end

-- Talks to a messenger, after the per-player cooldown has passed
local function talk(env, player, id)
    fakeClock = fakeClock + 10
    env.refs.prompts[id].Triggered:_fire(player)
end

local function last(env, name)
    local list = env.sent[name]
    local entry = list[#list]
    return entry and entry.payload
end

local function contains(list, value)
    for _, v in ipairs(list) do
        if v == value then
            return true
        end
    end
    return false
end

local function clueById(env, id)
    for _, clue in ipairs(env.M.clues) do
        if clue.id == id then
            return clue
        end
    end
    return nil
end

-- A template with its {name} placeholders filled in plainly
-- Fills {name} params and {@key} inline references from values
-- (fill(t, { found = 5, ["@mystery.sleeps"] = "3 sleeps" }))
local function fill(template, values)
    local text = template:gsub("{([^{}|]+)}", function(name)
        return values[name] ~= nil and tostring(values[name]) or nil
    end)
    return text
end

local function flat(position)
    return Vector3.new(position.X, 0, position.Z)
end

describe("ChristmasMystery", function()
    before_each(function()
        fakeClock, fakeNow = 1000, AT - 18 * DAY
        os.clock = function()
            return fakeClock
        end
        os.time = function()
            return fakeNow
        end
    end)

    after_each(function()
        os.clock = realClock
        os.time = realTime
    end)

    -- ---------------------------------------------------------------------
    -- Building
    -- ---------------------------------------------------------------------
    describe("build", function()
        it("records which way each messenger faces, for the client's idle motion", function()
            local env = setup()
            for _, id in ipairs(CLUE_IDS) do
                local model = env.refs.prompts[id].Parent.Parent
                assert.equals(id, model:GetAttribute("MessengerId"))
                assert.equals(env.Config.MYSTERY_SPOTS[id].face, model:GetAttribute("Face"), id)
            end
        end)

        it("builds six messengers at their spots, plus the present and the sign", function()
            local env = setup()
            for _, id in ipairs(CLUE_IDS) do
                local prompt = env.refs.prompts[id]
                assert.not_nil(prompt, id)
                local body = prompt.Parent
                assert.equals("Body", body.Name)
                assert.is_true((body.Position - env.Config.MYSTERY_SPOTS[id].pos).Magnitude < 6, id)
            end
            assert.equals("MysteryPresent", env.refs.presentPart.Name)
            assert.not_nil(env.refs.presentPrompt)
            assert.not_nil(env.refs.signLabel)
            assert.equals(workspace, env.refs.model.Parent)
            assert.equals("ChristmasMystery", env.refs.model.Name)
        end)

        it("makes each messenger's body a safe spot", function()
            local env = setup()
            local safe = game:GetService("CollectionService"):GetTagged("CreatureSafe")
            assert.equals(#CLUE_IDS, #safe)
            for _, id in ipairs(CLUE_IDS) do
                local body = env.refs.prompts[id].Parent
                assert.equals("Body", body.Name)
                assert.is_true(contains(safe, body), id)
            end
        end)

        it("makes messengers untargetable", function()
            local env = setup()
            for _, id in ipairs(CLUE_IDS) do
                local model = env.refs.prompts[id].Parent.Parent
                assert.equals("Messenger_" .. id, model.Name)
                assert.equals(id, model:GetAttribute("MessengerId"))
                assert.is_nil(model:GetAttribute("IsCreature"))
                for _, d in ipairs(model:GetDescendants()) do
                    assert.not_equals("Humanoid", d.ClassName, id)
                end
                local node = model
                while node do
                    local name = node.Name or ""
                    assert.not_equals("Castle", name)
                    assert.is_nil(string.find(name, "^Guard_"))
                    node = node.Parent
                end
            end
            local tagged = game:GetService("CollectionService"):GetTagged("MysteryMessenger")
            assert.equals(6, #tagged)
        end)

        it("gives each messenger one solid body, a red scarf and a glowing envelope", function()
            local env = setup()
            for _, id in ipairs(CLUE_IDS) do
                local model = env.refs.prompts[id].Parent.Parent
                local solid = {}
                for _, d in ipairs(model:GetDescendants()) do
                    if d.ClassName == "Part" and d.CanCollide ~= false then
                        table.insert(solid, d.Name)
                    end
                end
                assert.same({ "Body" }, solid, id)
                assert.not_nil(model:FindFirstChild("Scarf"), id)
                local envelope = model:FindFirstChild("Envelope")
                assert.not_nil(envelope, id)
                assert.not_nil(envelope:FindFirstChild("EnvelopeGlow"), id)
            end
        end)

        it("uses the same prompt text for everyone, without the child's name", function()
            local env = setup()
            for _, id in ipairs(CLUE_IDS) do
                local prompt = env.refs.prompts[id]
                assert.equals("Talk", prompt.ActionText)
                assert.equals(clueById(env, id).messenger, prompt.ObjectText)
            end
            assert.equals("Open", env.refs.presentPrompt.ActionText)
            for _, d in ipairs(env.refs.model:GetDescendants()) do
                if d.ClassName == "ProximityPrompt" then
                    for _, text in ipairs({ d.ActionText, d.ObjectText }) do
                        assert.is_nil(string.find(text, env.StoryContent.CHILD_NAME, 1, true))
                    end
                end
            end
        end)

        it("stands Biscuit clear of the base's buildings and their prompts", function()
            local env = setup({ base = true })
            local base = workspace:FindFirstChild("PlayerBase")
            assert.not_nil(base)
            local body = env.refs.prompts.dog.Parent
            local floorTop = env.Config.MYSTERY_SPOTS.dog.pos.Y + 0.05
            local function isPart(d) -- GUI objects have UDim2 sizes and positions
                return d.Position and d.Size and type(d.Position.Y) == "number" and type(d.Size.Y) == "number"
            end
            local function overlaps(a, b)
                for _, axis in ipairs({ "X", "Y", "Z" }) do
                    if math.abs(a.Position[axis] - b.Position[axis]) >= (a.Size[axis] + b.Size[axis]) / 2 then
                        return false
                    end
                end
                return true
            end
            local prompts = 0
            for _, d in ipairs(base:GetDescendants()) do
                if isPart(d) and d.Position.Y + d.Size.Y / 2 > floorTop then
                    for _, part in ipairs(body.Parent:GetChildren()) do
                        if isPart(part) then
                            assert.is_false(overlaps(part, d), part.Name .. " is inside " .. d.Name)
                        end
                    end
                end
                if d.ClassName == "ProximityPrompt" then
                    prompts = prompts + 1
                    local gap = (flat(d.Parent.Position) - flat(body.Position)).Magnitude
                    assert.is_true(gap >= 12, d.Parent.Name .. "'s prompt is only " .. gap .. " studs from the dog")
                end
            end
            assert.is_true(prompts > 0, "the base has prompts to compare with")
        end)

        it("builds nothing when the theme is off", function()
            local env = setup({ themeOff = true })
            assert.is_nil(env.refs)
            assert.is_nil(workspace:FindFirstChild("ChristmasMystery"))
        end)

        it("keeps the present clear of the tree's presents, card and snowman", function()
            local env = setup({ decor = true })
            local present = flat(env.refs.presentPart.Position)
            local checked = 0
            for _, d in ipairs(workspace:GetDescendants()) do
                local near = d.Name == "ChristmasCard" or d.Name == "SnowBall" or string.find(d.Name, "^Present_")
                if near and d.Position then
                    checked = checked + 1
                    assert.is_true((flat(d.Position) - present).Magnitude >= 5, d.Name)
                end
            end
            assert.is_true(checked >= 7, "found the tree's presents, card and snowman")
        end)
    end)

    -- ---------------------------------------------------------------------
    -- Talking to the messengers
    -- ---------------------------------------------------------------------
    describe("talk", function()
        it("greets a stranger with the message for Agata", function()
            local env = setup()
            local bob = join(201, "Bob")
            talk(env, bob, "dog")
            local d = last(env, "ShowDialogue")
            local dog = clueById(env, "dog")
            assert.equals(env.M.greetings.other[1], d.lines[1])
            assert.equals(dog.messenger, d.speaker)
            assert.equals(dog.icon, d.icon)
            for _, line in ipairs(dog.lines) do
                assert.is_true(contains(d.lines, line), line)
            end
            assert.is_false(contains(d.lines, dog.childLine))
        end)

        it("recognises Agata by her username", function()
            local env = setup()
            local agata = join(202, "AgataPlay45")
            talk(env, agata, "dog")
            local d = last(env, "ShowDialogue")
            assert.equals(env.M.greetings.child[1], d.lines[1])
            assert.is_true(contains(d.lines, clueById(env, "dog").childLine))
        end)

        it("recognises Agata's friend in the same server", function()
            local env = setup()
            join(10, "AgataPlay45")
            local bob = join(203, "Bob")
            bob._friends = { [10] = true }
            talk(env, bob, "cat")
            assert.equals(env.M.greetings.friend[1], last(env, "ShowDialogue").lines[1])
        end)

        it("records no clue for a player who left during the friend check", function()
            local env = setup()
            join(10, "AgataPlay45") -- a child in the server, so the friend check runs
            local bob = join(319, "Bob")
            local rejoined
            bob.IsFriendsWith = function()
                leave(bob)
                bob.Parent = nil
                rejoined = join(319, "Bob")
                return false
            end
            talk(env, bob, "dog")

            assert.is_false(env.GameSystems.hasStoryFlag(rejoined, "clue:dog"))
            assert.equals(0, stat(rejoined, "Money"))
        end)

        it("treats a failing friend check as a stranger and asks only once", function()
            local env = setup()
            join(10, "AgataPlay45")
            local bob = join(204, "Bob")
            bob._friendsError = true
            talk(env, bob, "cat")
            assert.equals(env.M.greetings.other[1], last(env, "ShowDialogue").lines[1])
            talk(env, bob, "owl")
            assert.equals(env.M.greetings.other[1], last(env, "ShowDialogue").lines[1])
            assert.equals(1, bob._friendChecks)
        end)

        it("gives the listener a reading grace while a messenger speaks", function()
            local env = setup()
            local bob = join(209, "Bob")
            talk(env, bob, "dog")
            local lines = #last(env, "ShowDialogue").lines
            local expected = math.max(env.Config.READING_GRACE_MIN, math.min(env.Config.READING_GRACE_MAX, lines * 2.5))
            assert.equals(fakeClock + expected, bob:GetAttribute("ReadingUntil"))
        end)

        it("saves the clue and pays once", function()
            local env = setup()
            local bob = join(205, "Bob")
            local money, score = stat(bob, "Money"), stat(bob, "Score")
            talk(env, bob, "dog")
            assert.is_true(env.GameSystems.hasStoryFlag(bob, "clue:dog"))
            assert.equals(money + 20, stat(bob, "Money"))
            assert.equals(score + 25, stat(bob, "Score"))
            talk(env, bob, "dog")
            assert.equals(money + 20, stat(bob, "Money"))
            assert.equals(env.M.greetings.again, last(env, "ShowDialogue").lines[1])
        end)

        it("pays once on a same-frame double trigger", function()
            local env = setup()
            local bob = join(206, "Bob")
            local money = stat(bob, "Money")
            env.refs.prompts.dog.Triggered:_fire(bob)
            env.refs.prompts.dog.Triggered:_fire(bob)
            assert.equals(1, #env.sent.ShowDialogue)
            assert.equals(money + 20, stat(bob, "Money"))
        end)

        it("ignores talks before the player's data is ready", function()
            local env = setup()
            local bob = Instance.new("Player")
            bob.Name = "Bob"
            bob.UserId = 207
            talk(env, bob, "dog")
            assert.equals(0, #env.sent.ShowDialogue)
            assert.equals(env.M.loading, last(env, "Notify"))
            assert.is_false(env.GameSystems.hasStoryFlag(bob, "clue:dog"))
        end)

        it("points at the next missing clue, wrapping around", function()
            local env = setup()
            local bob = join(208, "Bob")
            flag(env, bob, "snowman", "cat", "bunny", "owl")
            talk(env, bob, "reindeer")
            local lines = last(env, "ShowDialogue").lines
            assert.equals(clueById(env, "dog").pointer, lines[#lines])
        end)

        it("repeat visit reminds where to go and adds the Keeper tip", function()
            local env = setup()
            local bob = join(209, "Bob")
            talk(env, bob, "dog")
            talk(env, bob, "dog")
            assert.same({
                env.M.greetings.again,
                clueById(env, "snowman").pointer,
                env.M.tipLead .. "Ride the Sky Elevator.",
            }, last(env, "ShowDialogue").lines)
        end)

        it("greets Agata again by name", function()
            local env = setup()
            local agata = join(210, "AgataPlay45")
            talk(env, agata, "dog")
            talk(env, agata, "dog")
            assert.equals(env.M.greetings.againChild, last(env, "ShowDialogue").lines[1])
        end)

        it("tells early finishers to come back on Christmas Eve", function()
            local env = setup()
            fakeNow = AT - 3 * DAY
            local bob = join(211, "Bob")
            flag(env, bob, "dog", "snowman", "cat", "bunny", "owl")
            talk(env, bob, "reindeer")
            local lines = last(env, "ShowDialogue").lines
            assert.equals(fill(env.M.allFoundEarly, { ["@mystery.sleeps"] = "3 sleeps" }), lines[#lines])
        end)

        it("sends finishers on Christmas Eve to the tree", function()
            local env = setup()
            fakeNow = AT
            local bob = join(212, "Bob")
            flag(env, bob, "dog", "snowman", "cat", "bunny", "owl")
            talk(env, bob, "reindeer")
            local lines = last(env, "ShowDialogue").lines
            assert.equals(env.M.allFoundOpen, lines[#lines])
        end)

        it("thanks players after the finale", function()
            local env = setup()
            local bob = join(213, "Bob")
            env.GameSystems.addStoryFlag(bob, "mystery:finale")
            talk(env, bob, "owl")
            assert.equals(env.M.afterFinale[1], last(env, "ShowDialogue").lines[1])
        end)

        it("toasts the first clue once", function()
            local env = setup()
            local bob = join(214, "Bob")
            talk(env, bob, "dog")
            talk(env, bob, "cat")
            local toasts = 0
            for _, entry in ipairs(env.sent.Notify) do
                if entry.payload == env.M.firstClueToast then
                    toasts = toasts + 1
                end
            end
            assert.equals(1, toasts)
        end)

        it("sends the found clues to the player", function()
            local env = setup()
            local bob = join(215, "Bob")
            talk(env, bob, "dog")
            local update = last(env, "MysteryUpdate")
            assert.same({ "dog" }, update.found)
            assert.equals(6, update.total)
            assert.is_false(update.isChild)
            assert.is_false(update.finaleDone)
            assert.equals(AT, update.unlockAt)
            assert.equals(1, update.utcOffsetHours)
            assert.is_true(update.active)
        end)

        it("keeps found clues across a rejoin", function()
            local env = setup()
            local bob = join(216, "Bob")
            talk(env, bob, "dog")
            leave(bob)
            local saved = store()._data["216"]

            local env2 = setup()
            join(216, "Bob", saved)
            assert.same({ "dog" }, last(env2, "MysteryUpdate").found)
            assert.is_not_nil(env)
        end)

        it("keeps Agata's lines on her screen", function()
            local env = setup()
            local agata = join(217, "AgataPlay45")
            join(218, "Bob")

            recordSends(env)
            talk(env, agata, "dog") -- first visit: the clue
            assert.is_true(allSentTo(env, agata) >= 3)
            assert.equals(1, #env.sent.ShowDialogue)

            recordSends(env)
            talk(env, agata, "dog") -- repeat visit: greeted again by name
            allSentTo(env, agata)
            assert.equals(1, #env.sent.ShowDialogue)
            assert.equals(env.M.greetings.againChild, last(env, "ShowDialogue").lines[1])
        end)

        it("sends clues read-only after the season", function()
            local env = setup()
            local bob = join(219, "Bob")
            talk(env, bob, "dog")
            leave(bob)
            local saved = store()._data["219"]

            local env2 = setup({ themeOff = true })
            join(219, "Bob", saved)
            local update = last(env2, "MysteryUpdate")
            assert.is_false(update.active)
            assert.same({ "dog" }, update.found)
            join(220, "Carol")
            assert.equals(1, #env2.sent.MysteryUpdate, "a player with no clues gets nothing")
            assert.is_not_nil(env)
        end)

        it("adds the night line only at night", function()
            local env = setup()
            local bob = join(221, "Bob")
            local dog = clueById(env, "dog")
            for _, clue in ipairs(env.M.clues) do
                assert.is_string(clue.night, clue.id .. " needs a night line")
            end
            local lighting = game:GetService("Lighting")

            lighting.ClockTime = 22
            talk(env, bob, "dog")
            assert.equals(dog.night, last(env, "ShowDialogue").lines[1])

            lighting.ClockTime = 12
            talk(env, bob, "dog")
            assert.is_false(contains(last(env, "ShowDialogue").lines, dog.night))

            lighting.ClockTime = 5.5 -- before dawn still counts as night
            talk(env, bob, "dog")
            assert.equals(dog.night, last(env, "ShowDialogue").lines[1])
        end)
    end)

    -- ---------------------------------------------------------------------
    -- The Christmas Eve present, Pip's finale and the keepsake
    -- ---------------------------------------------------------------------
    describe("finale", function()
        local function giveCharacter(player)
            local character = Instance.new("Model")
            character.Name = player.Name
            local root = Instance.new("Part")
            root.Name = "HumanoidRootPart"
            root.Parent = character
            player.Character = character
            return character, root
        end

        local function open(env, player)
            fakeClock = fakeClock + 10
            env.refs.presentPrompt.Triggered:_fire(player)
        end

        local function sparkles(root)
            local n = 0
            for _, child in ipairs(root:GetChildren()) do
                if child.Name == "MysteryStarSparkle" then
                    n = n + 1
                end
            end
            return n
        end

        local function foods(player)
            return require("src.server.modules.ToolUtil").getFoodTools(player)
        end

        local function allClues(env, player)
            flag(env, player, "dog", "snowman", "cat", "bunny", "owl", "reindeer")
        end

        it("refuses before all clues are found", function()
            local env = setup()
            fakeNow = AT + 1
            local bob = join(301, "Bob")
            flag(env, bob, "dog", "snowman", "cat", "bunny", "owl")
            open(env, bob)
            assert.equals(fill(env.M.present.notYet, { found = 5, total = 6 }), last(env, "Notify"))
            assert.equals(0, #env.sent.PlayFinale)
        end)

        it("opens at exactly the unlock moment, not a second before", function()
            local env = setup()
            local bob = join(302, "Bob")
            allClues(env, bob)
            fakeNow = AT - 1
            open(env, bob)
            assert.equals(fill(env.M.present.tooEarly, { ["@mystery.sleeps"] = "1 sleep" }), last(env, "Notify"))
            assert.equals(0, #env.sent.PlayFinale)
            fakeNow = AT
            open(env, bob)
            assert.equals(1, #env.sent.PlayFinale)
            assert.equals(env.refs.presentPart.Position, last(env, "PlayFinale").position)
        end)

        it("ends the finale by pointing to Pip's letter", function()
            local env = setup()
            fakeNow = AT
            assert.is_string(env.M.finale.letterLine)
            local bob = join(330, "Bob")
            local agata = join(331, "AgataPlay45")
            for _, player in ipairs({ bob, agata }) do
                giveCharacter(player)
                allClues(env, player)
                open(env, player)
                local d = last(env, "ShowDialogue")
                assert.equals(env.M.finale.letterLine, d.lines[#d.lines])
            end
        end)

        it("pays a stranger once, with a Gingerbread", function()
            local env = setup()
            fakeNow = AT
            local bob = join(303, "Bob")
            giveCharacter(bob)
            allClues(env, bob)
            local money, score = stat(bob, "Money"), stat(bob, "Score")
            open(env, bob)
            assert.equals(money + 500, stat(bob, "Money"))
            assert.equals(score + 500, stat(bob, "Score"))
            local tools = foods(bob)
            assert.equals(1, #tools)
            assert.equals("Gingerbread", tools[1]:FindFirstChild("Handle"):GetAttribute("FoodId"))
            assert.is_true(env.GameSystems.hasStoryFlag(bob, "mystery:finale"))
            assert.is_true(env.GameSystems.hasStoryFlag(bob, "keepsake:star"))
            assert.equals("other", last(env, "PlayFinale").variant)

            open(env, bob)
            assert.equals(2, #env.sent.PlayFinale, "the scene replays")
            assert.equals(money + 500, stat(bob, "Money"))
            assert.equals(1, #foods(bob))
        end)

        it("turns the Gingerbread into money when hands are full", function()
            local env = setup()
            fakeNow = AT
            local ToolUtil = require("src.server.modules.ToolUtil")
            local bob = join(304, "Bob")
            allClues(env, bob)
            for _ = 1, env.Config.MAX_FOOD_CARRIED do
                ToolUtil.makeFoodTool(env.Config.FOOD_TYPES[1]).Parent = bob.Backpack
            end
            local gingerbread = ToolUtil.findFoodType(env.Config.FOOD_TYPES, "Gingerbread")
            local money = stat(bob, "Money")
            open(env, bob)
            assert.equals(money + 500 + gingerbread.sellPrice, stat(bob, "Money"))
            assert.equals(env.Config.MAX_FOOD_CARRIED, #foods(bob))
        end)

        it("gives Agata her own finale, with the same public reward as everyone", function()
            local env = setup()
            fakeNow = AT
            local agata = join(305, "AgataPlay45")
            allClues(env, agata)
            local money, score = stat(agata, "Money"), stat(agata, "Score")
            open(env, agata)
            -- leaderstats are public: her reward must not stand out
            assert.equals(money + 500, stat(agata, "Money"))
            assert.equals(score + 500, stat(agata, "Score"))
            assert.equals(1, #foods(agata))
            assert.equals("child", last(env, "PlayFinale").variant)
            local d = last(env, "ShowDialogue")
            assert.equals(env.M.finale.speaker, d.speaker)
            assert.equals(env.M.finale.icon, d.icon)
            assert.equals(env.M.finale.pip[1], d.lines[1])
            for _, line in ipairs(env.M.finale.child) do
                assert.is_true(contains(d.lines, line), line)
            end
            for _, line in ipairs(env.M.finale.other) do
                assert.is_false(contains(d.lines, line), line)
            end
            assert.is_true(last(env, "MysteryUpdate").finaleDone)
            assert.is_true(last(env, "MysteryUpdate").isChild)
        end)

        it("mentions Pip's letters only to players who found one", function()
            local env = setup()
            fakeNow = AT
            local reader = join(306, "Reader")
            local other = join(307, "Other")
            env.GameSystems.recordLetterFound(reader, "letter_1")
            allClues(env, reader)
            allClues(env, other)
            open(env, reader)
            assert.is_true(contains(last(env, "ShowDialogue").lines, env.M.finale.lettersLine))
            open(env, other)
            assert.is_false(contains(last(env, "ShowDialogue").lines, env.M.finale.lettersLine))
        end)

        it("adds the keepsake sparkle now and on every spawn", function()
            local env = setup()
            fakeNow = AT
            local bob = join(308, "Bob")
            local _, root = giveCharacter(bob)
            allClues(env, bob)
            open(env, bob)
            assert.equals(1, sparkles(root))

            local newCharacter, newRoot = giveCharacter(bob)
            bob.CharacterAdded:_fire(newCharacter)
            assert.equals(1, sparkles(newRoot))
            env.ChristmasMystery.applyKeepsake(bob)
            assert.equals(1, sparkles(newRoot), "never a second sparkle")
        end)

        it("survives a finale with no character", function()
            local env = setup()
            fakeNow = AT
            local bob = join(309, "Bob")
            allClues(env, bob)
            bob.Character = nil
            open(env, bob)
            assert.is_true(env.GameSystems.hasStoryFlag(bob, "keepsake:star"))
            local character, root = giveCharacter(bob)
            bob.CharacterAdded:_fire(character)
            assert.equals(1, sparkles(root))
        end)

        it("gives no sparkle before the finale", function()
            local env = setup()
            local bob = join(310, "Bob")
            local character, root = giveCharacter(bob)
            bob.CharacterAdded:_fire(character)
            assert.equals(0, sparkles(root))
            assert.is_false(env.ChristmasMystery.applyKeepsake(bob))
        end)

        it("adds the keepsake sparkle when the root part arrives late", function()
            setup({ themeOff = true })
            local bob = join(316, "Bob", { story = { "keepsake:star", "mystery:finale" } })
            local character = Instance.new("Model")
            bob.Character = character
            bob.CharacterAdded:_fire(character)
            local root = Instance.new("Part")
            root.Name = "HumanoidRootPart"
            root.Parent = character
            assert.equals(1, sparkles(root))
        end)

        it("stops waiting for a late root part once the character is removed", function()
            setup({ themeOff = true })
            local bob = join(317, "Bob", { story = { "keepsake:star", "mystery:finale" } })
            local character = Instance.new("Model")
            bob.Character = character
            bob.CharacterAdded:_fire(character)
            character.AncestryChanged:_fire(character, nil)
            local root = Instance.new("Part")
            root.Name = "HumanoidRootPart"
            root.Parent = character
            assert.equals(0, sparkles(root))
        end)

        it("pays nothing to a player who left during the friend check", function()
            local env = setup()
            fakeNow = AT
            join(10, "AgataPlay45") -- a child in the server, so the friend check runs
            local bob = join(318, "Bob")
            allClues(env, bob)
            local rejoined
            bob.IsFriendsWith = function()
                -- The web call yields: meanwhile Bob leaves and joins again
                leave(bob)
                bob.Parent = nil
                rejoined = join(318, "Bob")
                return false
            end
            open(env, bob)

            assert.is_false(env.GameSystems.hasStoryFlag(rejoined, "mystery:finale"))
            assert.equals(0, stat(rejoined, "Money"))
        end)

        it("keeps the sparkle after the season", function()
            local env = setup({ themeOff = true })
            local bob = join(311, "Bob", { story = { "keepsake:star", "mystery:finale" } })
            local character, root = giveCharacter(bob)
            bob.CharacterAdded:_fire(character)
            assert.equals(1, sparkles(root))
            assert.is_nil(env.refs)
        end)

        it("counts down on the sign", function()
            local env = setup()
            assert.is_truthy(string.find(env.refs.signLabel.Text, "18 sleeps", 1, true))
            fakeNow = AT - 2 * DAY
            assert.is_truthy(string.find(env.ChristmasMystery.refreshSign(), "2 sleeps", 1, true))
            fakeNow = AT
            assert.equals(env.M.sign.open, env.ChristmasMystery.refreshSign())
            assert.equals(env.M.sign.open, env.refs.signLabel.Text)
        end)

        it("keeps the finale private", function()
            local env = setup()
            fakeNow = AT
            local agata = join(312, "AgataPlay45")
            join(313, "Bob")
            allClues(env, agata)
            recordSends(env)
            open(env, agata)
            assert.is_true(allSentTo(env, agata) >= 3)
        end)
    end)

    -- ---------------------------------------------------------------------
    -- A player who picked Russian
    -- ---------------------------------------------------------------------
    describe("in Russian", function()
        local Locale = require("src.shared.Locale")
        local LocaleStamp = require("src.shared.LocaleStamp")

        local function russian(env, userId, name)
            local player = join(userId, name)
            assert.is_true(env.GameSystems.setLanguage(player, "ru"))
            return player
        end

        local function ru(env)
            return Locale.story("ru", env.StoryContent).MYSTERY
        end

        it("hears the messenger in Russian", function()
            local env = setup()
            local bob = russian(env, 401, "Bob")
            talk(env, bob, "dog")
            local d = last(env, "ShowDialogue")
            local dog = ru(env).clues[1]
            assert.equals("dog", dog.id)
            assert.equals(dog.messenger, d.speaker)
            assert.equals(ru(env).greetings.other[1], d.lines[1])
            for _, line in ipairs(dog.lines) do
                assert.is_true(contains(d.lines, line), line)
            end
            assert.equals(ru(env).firstClueToast, last(env, "Notify"))
        end)

        it("keeps English for the player next to them", function()
            local env = setup()
            russian(env, 402, "Ivan")
            local bob = join(403, "Bob")
            talk(env, bob, "dog")
            assert.equals(env.M.greetings.other[1], last(env, "ShowDialogue").lines[1])
        end)

        it("reads the present's tag in Russian, with Russian plurals", function()
            local env = setup()
            local bob = russian(env, 404, "Bob")
            flag(env, bob, "dog", "snowman", "cat", "bunny", "owl")
            fakeClock = fakeClock + 10
            env.refs.presentPrompt.Triggered:_fire(bob)
            assert.equals(fill(ru(env).present.notYet, { found = 5, total = 6 }), last(env, "Notify"))

            flag(env, bob, "reindeer")
            fakeNow = AT - DAY
            fakeClock = fakeClock + 10
            env.refs.presentPrompt.Triggered:_fire(bob)
            assert.equals(fill(ru(env).present.tooEarly, { ["@mystery.sleeps"] = "1 ночь" }), last(env, "Notify"))
        end)

        it("stamps the countdown sign so each client shows its language", function()
            local env = setup()
            local label = env.refs.signLabel
            assert.equals("story.MYSTERY.sign.counting", label:GetAttribute("TextKey"))
            assert.equals(18, label:GetAttribute("Arg_n"))
            LocaleStamp.render(label, "ru")
            assert.equals(fill(ru(env).sign.counting, { ["@mystery.sleeps"] = "18 ночей" }), label.Text)
        end)
    end)
end)
