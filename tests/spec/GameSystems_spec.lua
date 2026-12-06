-- GameSystems_spec.lua
-- Tests for score/stat logic and DataStore error handling in GameSystems.lua.
-- Each test re-requires and re-inits the module with a fresh service state.

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

-- Build a mock player with a leaderstats folder containing IntValue stats.
local function makePlayer(name)
    local player = {
        Name      = name or "TestPlayer",
        UserId    = 12345,
        Backpack  = { _children = {}, GetChildren = function(self) return self._children end },
        Character = nil,
        _children = {},
    }

    function player:FindFirstChild(n)
        for _, c in ipairs(self._children) do
            if c.Name == n then return c end
        end
        return nil
    end

    -- leaderstats folder
    local ls = Instance.new("Folder")
    ls.Name = "leaderstats"
    ls._parent = player
    table.insert(player._children, ls)

    local function addStat(statName)
        local v = Instance.new("IntValue")
        v.Name = statName
        v._parent = ls
        table.insert(ls._children, v)
        return v
    end

    addStat("Food Stolen")
    addStat("Score")
    addStat("Money")

    return player
end

local function loadConfig()
    package.loaded["src.server.modules.Config"] = nil
    return require("src.server.modules.Config")
end

-- Re-require and init GameSystems with a clean service environment.
local function loadGameSystems(config)
    resetServices()
    package.loaded["src.server.modules.GameSystems"] = nil
    local GS = require("src.server.modules.GameSystems")
    GS.init(config or loadConfig())
    return GS
end

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------

describe("GameSystems", function()

    -- -----------------------------------------------------------------------
    -- onFoodStolen
    -- -----------------------------------------------------------------------
    describe("onFoodStolen", function()
        it("increments Food Stolen by 1", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodStolen(player)
            local fs = player:FindFirstChild("leaderstats"):FindFirstChild("Food Stolen")
            assert.equals(1, fs.Value)
        end)

        it("increments Score by 10", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodStolen(player)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(10, score.Value)
        end)

        it("accumulates correctly after multiple calls", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodStolen(player)
            GS.onFoodStolen(player)
            GS.onFoodStolen(player)
            local fs    = player:FindFirstChild("leaderstats"):FindFirstChild("Food Stolen")
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(3,  fs.Value)
            assert.equals(30, score.Value)
        end)

        it("is safe when player has no leaderstats (no crash)", function()
            local GS = loadGameSystems()
            local bare = { Name = "Bare", _children = {} }
            function bare:FindFirstChild(_n) return nil end
            assert.has_no.errors(function()
                GS.onFoodStolen(bare)
            end)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- onFoodStored
    -- -----------------------------------------------------------------------
    describe("onFoodStored", function()
        it("increments Score by 25", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodStored(player)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(25, score.Value)
        end)

        it("does not change Food Stolen", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodStored(player)
            local fs = player:FindFirstChild("leaderstats"):FindFirstChild("Food Stolen")
            assert.equals(0, fs.Value)
        end)

        it("accumulates across calls", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodStored(player)
            GS.onFoodStored(player)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(50, score.Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- onFoodCollected
    -- -----------------------------------------------------------------------
    describe("onFoodCollected", function()
        it("increments Score by 50 per item (single item)", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodCollected(player, 1)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(50, score.Value)
        end)

        it("increments Score by 50 * count (multiple items)", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodCollected(player, 4)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(200, score.Value)
        end)

        it("count=0 adds no score", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.onFoodCollected(player, 0)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(0, score.Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Score values come from Config
    -- -----------------------------------------------------------------------
    describe("score values", function()
        it("uses Config.SCORE_STEAL / SCORE_STORE / SCORE_COLLECT", function()
            local config = loadConfig()
            config.SCORE_STEAL = 7
            config.SCORE_STORE = 11
            config.SCORE_COLLECT = 13
            local GS = loadGameSystems(config)
            local player = makePlayer()
            GS.onFoodStolen(player)
            GS.onFoodStored(player)
            GS.onFoodCollected(player, 2)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(7 + 11 + 26, score.Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- addMoney
    -- -----------------------------------------------------------------------
    describe("addMoney", function()
        it("adds the given amount to Money", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.addMoney(player, 75)
            local money = player:FindFirstChild("leaderstats"):FindFirstChild("Money")
            assert.equals(75, money.Value)
        end)

        it("accumulates across calls", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.addMoney(player, 20)
            GS.addMoney(player, 30)
            local money = player:FindFirstChild("leaderstats"):FindFirstChild("Money")
            assert.equals(50, money.Value)
        end)

        it("does not affect Score", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.addMoney(player, 100)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(0, score.Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Mixed stat interactions
    -- -----------------------------------------------------------------------
    describe("mixed stat accumulation", function()
        it("all stat functions accumulate independently", function()
            local GS = loadGameSystems()
            local player = makePlayer()

            GS.onFoodStolen(player)      -- +1 FS, +10 Score
            GS.onFoodStored(player)      -- +25 Score
            GS.onFoodCollected(player, 2) -- +100 Score
            GS.addMoney(player, 50)      -- +50 Money

            local ls    = player:FindFirstChild("leaderstats")
            assert.equals(1,   ls:FindFirstChild("Food Stolen").Value)
            assert.equals(135, ls:FindFirstChild("Score").Value)
            assert.equals(50,  ls:FindFirstChild("Money").Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- DataStore resilience
    -- -----------------------------------------------------------------------
    describe("DataStore resilience", function()
        -- Makes DataStoreService:GetDataStore raise, like Studio without API access
        local function breakDataStoreService()
            resetServices()
            game:GetService("DataStoreService").GetDataStore = function(_self, _key)
                error("DataStore unavailable in test")
            end
        end

        it("requiring the module does not open the DataStore (no top-level side effects)", function()
            resetServices()
            local dss = game:GetService("DataStoreService")
            local realGet = dss.GetDataStore
            local opened = 0
            dss.GetDataStore = function(self, key)
                opened = opened + 1
                return realGet(self, key)
            end
            package.loaded["src.server.modules.GameSystems"] = nil
            local GS = require("src.server.modules.GameSystems")
            assert.equals(0, opened)

            GS.init(loadConfig())
            assert.equals(1, opened)
        end)

        it("init does not crash when GetDataStore raises an error", function()
            breakDataStoreService()
            package.loaded["src.server.modules.GameSystems"] = nil
            local GS = require("src.server.modules.GameSystems")
            assert.has_no.errors(function()
                GS.init(loadConfig())
            end)
        end)

        it("stat functions still work when DataStore is unavailable", function()
            breakDataStoreService()
            package.loaded["src.server.modules.GameSystems"] = nil
            local GS = require("src.server.modules.GameSystems")
            GS.init(loadConfig())
            local player = makePlayer()
            assert.has_no.errors(function()
                GS.onFoodStolen(player)
                GS.onFoodStored(player)
                GS.onFoodCollected(player, 1)
                GS.addMoney(player, 10)
            end)
            local score = player:FindFirstChild("leaderstats"):FindFirstChild("Score")
            assert.equals(85, score.Value)  -- 10 + 25 + 50
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Load / save lifecycle (data-loss protection)
    -- -----------------------------------------------------------------------
    describe("load / save lifecycle", function()
        -- A player Instance parented under Players (so it counts as "still in game")
        local function makeLivePlayer(userId)
            local Players = game:GetService("Players")
            local player = Instance.new("Player")
            player.Name = "Live" .. userId
            player.UserId = userId
            player.Backpack = Instance.new("Backpack")
            player.CharacterAdded = {
                Connect = function() return { Disconnect = function() end } end,
                Wait = function() end,
            }
            player.Parent = Players
            return player
        end

        local function storeData()
            return game:GetService("DataStoreService")._stores["PlayerData_v3"]._data
        end

        describe("getFoodStolen", function()
            it("reports the saved count, follows new steals, and is 0 for an unknown player", function()
                local GS = loadGameSystems(loadConfig())
                game:GetService("DataStoreService")._stores["PlayerData_v3"]._data["907"] = { foodStolen = 12 }
                local player = makeLivePlayer(907)
                game:GetService("Players")._onPlayerAdded(player)
                assert.equals(12, GS.getFoodStolen(player))
                GS.onFoodStolen(player)
                assert.equals(13, GS.getFoodStolen(player))
                assert.equals(0, GS.getFoodStolen(Instance.new("Player")))
            end)
        end)

        describe("payReward", function()
            local function value(player, name)
                return player:FindFirstChild("leaderstats"):FindFirstChild(name).Value
            end

            it("adds a reward's money and score", function()
                local GS = loadGameSystems(loadConfig())
                local player = makeLivePlayer(905)
                game:GetService("Players")._onPlayerAdded(player)
                local money, score = value(player, "Money"), value(player, "Score")
                GS.payReward(player, { money = 30, score = 20 })
                assert.equals(money + 30, value(player, "Money"))
                assert.equals(score + 20, value(player, "Score"))
            end)

            it("accepts a missing reward or missing parts of one", function()
                local GS = loadGameSystems(loadConfig())
                local player = makeLivePlayer(906)
                game:GetService("Players")._onPlayerAdded(player)
                local money, score = value(player, "Money"), value(player, "Score")
                GS.payReward(player, nil)
                GS.payReward(player, { score = 5 })
                assert.equals(money, value(player, "Money"))
                assert.equals(score + 5, value(player, "Score"))
            end)
        end)

        describe("cooldowns", function()
            local realTime = os.time
            local now
            before_each(function()
                now = 1000000
                os.time = function() return now end
            end)
            after_each(function()
                os.time = realTime
            end)

            it("refuses a running cooldown, reports the seconds left, and ends on wall-clock time", function()
                local GS = loadGameSystems(loadConfig())
                local player = makeLivePlayer(901)
                game:GetService("Players")._onPlayerAdded(player)

                assert.is_true(GS.tryStartCooldown(player, "xmas_gift", 600))
                now = now + 100
                local ok, left = GS.tryStartCooldown(player, "xmas_gift", 600)
                assert.is_false(ok)
                assert.equals(500, left)
                assert.is_true(GS.tryStartCooldown(player, "other", 600), "each key has its own cooldown")
                now = now + 500
                assert.is_true(GS.tryStartCooldown(player, "xmas_gift", 600))
            end)

            it("keeps a running cooldown across a rejoin", function()
                local GS = loadGameSystems(loadConfig())
                local Players = game:GetService("Players")
                local player = makeLivePlayer(902)
                Players._onPlayerAdded(player)
                assert.is_true(GS.tryStartCooldown(player, "xmas_gift", 600))
                Players._onPlayerRemoving(player)

                now = now + 60
                local again = makeLivePlayer(902)
                Players._onPlayerAdded(again)
                local ok, left = GS.tryStartCooldown(again, "xmas_gift", 600)
                assert.is_false(ok, "rejoining skipped the cooldown")
                assert.equals(540, left)
            end)

            it("saves only running cooldowns and loads only sane ones", function()
                local GS = loadGameSystems(loadConfig())
                local Players = game:GetService("Players")
                local longKey = string.rep("k", 65)
                storeData()["903"] = {
                    cooldowns = {
                        xmas_gift = now + 300,
                        expired = now - 5,
                        bad = "soon",
                        far = now + 10 * 86400,
                        [longKey] = now + 300,
                    },
                }
                local player = makeLivePlayer(903)
                Players._onPlayerAdded(player)

                local ok, left = GS.tryStartCooldown(player, "xmas_gift", 10)
                assert.is_false(ok)
                assert.equals(300, left)
                assert.is_true(GS.tryStartCooldown(player, "bad", 10), "a malformed saved value is ignored")
                assert.is_true(GS.tryStartCooldown(player, longKey, 10), "an over-long saved key is ignored")
                ok, left = GS.tryStartCooldown(player, "far", 10)
                assert.is_false(ok)
                assert.equals(86400, left, "a far-future value is capped at one day")

                Players._onPlayerRemoving(player)
                local saved = storeData()["903"].cooldowns
                assert.equals(now + 300, saved.xmas_gift)
                assert.equals(now + 10, saved.bad)
                assert.is_nil(saved.expired, "an expired cooldown is dropped from the save")
            end)
        end)

        it("never overwrites saved data when the load failed", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            local store = game:GetService("DataStoreService")._stores["PlayerData_v3"]
            store._data["555"] = { money = 9000, score = 1234 }
            store.GetAsync = function() error("DataStore throttled") end

            local player = makeLivePlayer(555)
            Players._onPlayerAdded(player)
            GS.addMoney(player, 5)
            Players._onPlayerRemoving(player)

            assert.equals(9000, storeData()["555"].money)
            assert.equals(1234, storeData()["555"].score)
        end)

        it("loads stats and clamps out-of-range WalkSpeed / JumpPower saves to the cap", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            storeData()["777"] = {
                money = 300,
                score = 50,
                walkSpeed = Config.MAX_WALK_SPEED + 1,
                jumpPower = Config.MAX_JUMP_POWER + 1,
                fridgeLevel = 4,
            }

            local player = makeLivePlayer(777)
            Players._onPlayerAdded(player)

            local ls = player:FindFirstChild("leaderstats")
            assert.equals(300, ls:FindFirstChild("Money").Value)
            local walk, jump = GS.getSettings(player)
            assert.equals(Config.MAX_WALK_SPEED, walk)
            assert.equals(Config.MAX_JUMP_POWER, jump)
            assert.equals(4, GS.getFridgeLevel(player))
            assert.equals(4, player:GetAttribute("FridgeLevel"))
        end)

        it("keeps a player who bought up to the old 500 cap at the new cap", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            storeData()["778"] = { walkSpeed = 500, jumpPower = 500 }

            local player = makeLivePlayer(778)
            Players._onPlayerAdded(player)

            local walk, jump = GS.getSettings(player)
            assert.equals(32, walk)
            assert.equals(80, jump)
        end)

        it("loads broken WalkSpeed / JumpPower saves as the defaults", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            storeData()["779"] = { walkSpeed = 0 / 0, jumpPower = "fast" }

            local player = makeLivePlayer(779)
            Players._onPlayerAdded(player)

            local walk, jump = GS.getSettings(player)
            assert.equals(Config.DEFAULT_WALK_SPEED, walk)
            assert.equals(Config.DEFAULT_JUMP_POWER, jump)
        end)

        it("applies settings in JumpPower mode, so jump upgrades take effect", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            storeData()["780"] = { walkSpeed = 20, jumpPower = 60 }

            local player = makeLivePlayer(780)
            Players._onPlayerAdded(player)
            local character = Instance.new("Model")
            local humanoid = Instance.new("Humanoid")
            humanoid.UseJumpPower = false
            humanoid.Parent = character
            player.Character = character
            GS.applySettings(player)

            assert.is_true(humanoid.UseJumpPower)
            assert.equals(20, humanoid.WalkSpeed)
            assert.equals(60, humanoid.JumpPower)
        end)

        it("keeps legitimately purchased movement upgrades", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            local bought = Config.DEFAULT_WALK_SPEED + Config.SPEED_BOOST
            storeData()["999"] = { walkSpeed = bought, jumpPower = Config.MAX_JUMP_POWER }

            local player = makeLivePlayer(999)
            Players._onPlayerAdded(player)

            local walk, jump = GS.getSettings(player)
            assert.equals(bought, walk)
            assert.equals(Config.MAX_JUMP_POWER, jump)
        end)

        it("saves cached settings and money after a successful load", function()
            local Config = loadConfig()
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            storeData()["888"] = { money = 10 }

            local player = makeLivePlayer(888)
            Players._onPlayerAdded(player)
            GS.addMoney(player, 90)
            GS.updateSettings(player, Config.DEFAULT_WALK_SPEED + 8, nil)
            GS.setFridgeLevel(player, 2)
            Players._onPlayerRemoving(player)

            local saved = storeData()["888"]
            assert.equals(100, saved.money)
            assert.equals(Config.DEFAULT_WALK_SPEED + 8, saved.walkSpeed)
            assert.equals(2, saved.fridgeLevel)
        end)

        it("writes a save requested while another save is in flight, with the newer data", function()
            local GS = loadGameSystems()
            local Players = game:GetService("Players")
            local store = game:GetService("DataStoreService")._stores["PlayerData_v3"]
            store._data["444"] = { money = 10 }

            local player = makeLivePlayer(444)
            Players._onPlayerAdded(player)

            -- While the first save is still writing, the player earns money and
            -- another save is requested for them
            local realUpdate = store.UpdateAsync
            local nested = false
            store.UpdateAsync = function(self, key, fn)
                if not nested then
                    nested = true
                    GS.addMoney(player, 90)
                    Players._onPlayerRemoving(player)
                end
                return realUpdate(self, key, fn)
            end
            Players._onPlayerRemoving(player)

            assert.equals(100, storeData()["444"].money)
        end)

        it("keeps the saved inventory when the player leaves before it was restored", function()
            local GS = loadGameSystems()
            local Players = game:GetService("Players")
            storeData()["333"] = {
                inventory = { { id = "Pizza", price = 26, stored = 1, multiplied = false }, "Burger" },
            }

            -- The restore waits for the character; the mock's task.spawn never runs it
            local player = makeLivePlayer(333)
            Players._onPlayerAdded(player)
            Players._onPlayerRemoving(player)

            local saved = storeData()["333"].inventory
            assert.equals(2, #saved)
            assert.equals("Pizza", saved[1].id)
            assert.equals(26, saved[1].price)
            assert.equals("Burger", saved[2])
            assert.not_nil(GS)
        end)

        it("does not save restored food twice", function()
            local GS = loadGameSystems()
            local Players = game:GetService("Players")
            storeData()["222"] = { inventory = { { id = "Pizza", price = 26, stored = 1 } } }

            local restore
            local realSpawn = task.spawn
            task.spawn = function(fn) restore = fn end
            local player = makeLivePlayer(222)
            Players._onPlayerAdded(player)
            task.spawn = realSpawn
            restore()

            Players._onPlayerRemoving(player)

            local saved = storeData()["222"].inventory
            assert.equals(1, #saved)
            assert.equals(26, saved[1].price)
            assert.not_nil(GS)
        end)

        it("keeps saved food that did not fit in the hands in later saves", function()
            local Config = loadConfig()
            Config.MAX_FOOD_CARRIED = 1 -- e.g. the cap was lowered since the save
            local GS = loadGameSystems(Config)
            local Players = game:GetService("Players")
            storeData()["111"] = { inventory = { { id = "Pizza", price = 26, stored = 1 }, "Burger" } }

            local restore
            local realSpawn = task.spawn
            task.spawn = function(fn) restore = fn end
            local player = makeLivePlayer(111)
            Players._onPlayerAdded(player)
            task.spawn = realSpawn
            restore()

            assert.equals(1, #player.Backpack:GetChildren())
            Players._onPlayerRemoving(player)

            local saved = storeData()["111"].inventory
            assert.equals(2, #saved)
            local ids = {}
            for _, entry in ipairs(saved) do
                ids[type(entry) == "table" and entry.id or entry] = true
            end
            assert.is_true(ids.Pizza)
            assert.is_true(ids.Burger)
            assert.not_nil(GS)
        end)

        it("trySpend refuses when money is insufficient", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.addMoney(player, 50)
            assert.is_false(GS.trySpend(player, 60))
            assert.is_true(GS.trySpend(player, 50))
            assert.equals(0, player:FindFirstChild("leaderstats"):FindFirstChild("Money").Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Story progress: quest flags, letters, pets (additive save fields)
    -- -----------------------------------------------------------------------
    describe("story progress", function()
        local function makeLivePlayer(userId)
            local Players = game:GetService("Players")
            local player = Instance.new("Player")
            player.Name = "Story" .. userId
            player.UserId = userId
            player.Backpack = Instance.new("Backpack")
            player.CharacterAdded = {
                Connect = function() return { Disconnect = function() end } end,
                Wait = function() end,
            }
            player.Parent = Players
            return player
        end

        local function store()
            return game:GetService("DataStoreService")._stores["PlayerData_v3"]
        end

        it("loads an older save without story fields as empty progress", function()
            local GS = loadGameSystems()
            store()._data["1001"] = { money = 5 }
            local player = makeLivePlayer(1001)
            game:GetService("Players")._onPlayerAdded(player)

            assert.same({}, GS.getStoryFlags(player))
            assert.same({}, GS.getLetters(player))
            assert.same({}, GS.getPets(player))
            assert.is_nil(GS.getActivePet(player))
        end)

        it("round-trips flags, letters, pets and the active pet", function()
            local GS = loadGameSystems()
            local Players = game:GetService("Players")
            store()._data["1002"] = {}
            local player = makeLivePlayer(1002)
            Players._onPlayerAdded(player)

            assert.is_true(GS.addStoryFlag(player, "first_steal"))
            assert.is_false(GS.addStoryFlag(player, "first_steal"), "second add reports no change")
            assert.is_true(GS.recordLetterFound(player, "letter_1"))
            assert.is_true(GS.unlockPet(player, "dog"))
            assert.is_true(GS.setActivePet(player, "dog"))
            Players._onPlayerRemoving(player)

            local saved = store()._data["1002"]
            assert.same({ "first_steal" }, saved.story)
            assert.same({ "letter_1" }, saved.letters)
            assert.same({ "dog" }, saved.pets)
            assert.equals("dog", saved.activePet)

            -- Next session
            local GS2 = loadGameSystems()
            store()._data["1002"] = saved
            local again = makeLivePlayer(1002)
            game:GetService("Players")._onPlayerAdded(again)
            assert.is_true(GS2.hasStoryFlag(again, "first_steal"))
            assert.is_true(GS2.hasLetter(again, "letter_1"))
            assert.equals("dog", GS2.getActivePet(again))
            assert.equals("dog", again:GetAttribute("Pet"))
        end)

        it("ignores malformed story fields", function()
            local GS = loadGameSystems()
            store()._data["1003"] = {
                story = "not a list",
                letters = { 42, "", "letter_2", string.rep("x", 200) },
                pets = { "cat" },
                activePet = "dragon", -- not unlocked
            }
            local player = makeLivePlayer(1003)
            game:GetService("Players")._onPlayerAdded(player)

            assert.same({}, GS.getStoryFlags(player))
            assert.same({ letter_2 = true }, GS.getLetters(player))
            assert.same({ cat = true }, GS.getPets(player))
            assert.is_nil(GS.getActivePet(player))
        end)

        it("keeps progress earned while the data was loading", function()
            local GS = loadGameSystems()
            local Players = game:GetService("Players")
            store()._data["1004"] = { story = { "first_sell" } }
            local player = makeLivePlayer(1004)
            local realGet = store().GetAsync
            store().GetAsync = function(self, key)
                GS.addStoryFlag(player, "first_steal") -- earned during the load window
                return realGet(self, key)
            end
            Players._onPlayerAdded(player)

            assert.is_true(GS.hasStoryFlag(player, "first_steal"))
            assert.is_true(GS.hasStoryFlag(player, "first_sell"))
        end)

        it("keeps a pet hidden during the load window hidden", function()
            local GS = loadGameSystems()
            store()._data["1091"] = { pets = { "dog" }, activePet = "dog" }
            local player = makeLivePlayer(1091)
            local realGet = store().GetAsync
            store().GetAsync = function(self, key)
                assert.is_true(GS.setActivePet(player, nil)) -- hidden while loading
                return realGet(self, key)
            end
            game:GetService("Players")._onPlayerAdded(player)

            assert.is_nil(GS.getActivePet(player))
            assert.is_nil(player:GetAttribute("Pet"))
            assert.is_true(GS.getPets(player).dog, "the saved pet stays unlocked")
        end)

        it("refuses to activate a pet that is not unlocked", function()
            local GS = loadGameSystems()
            store()._data["1005"] = {}
            local player = makeLivePlayer(1005)
            game:GetService("Players")._onPlayerAdded(player)
            assert.is_false(GS.setActivePet(player, "dragon"))
            assert.is_nil(player:GetAttribute("Pet"))
            assert.is_true(GS.setActivePet(player, nil), "nil hides the pet")
        end)

        it("runs onDataReady callbacks and sets DataLoaded after a successful load", function()
            local GS = loadGameSystems()
            store()._data["1006"] = {}
            local seen = {}
            GS.onDataReady(function(p) table.insert(seen, p) end)
            local player = makeLivePlayer(1006)
            game:GetService("Players")._onPlayerAdded(player)

            assert.equals(1, #seen)
            assert.equals(player, seen[1])
            assert.is_true(player:GetAttribute("DataLoaded"))
            assert.is_true(GS.isDataReady(player))
            assert.is_nil(player:GetAttribute("SessionUnsaved"))
        end)

        it("is still ready (but never saves) when every load attempt failed", function()
            local GS = loadGameSystems()
            local Players = game:GetService("Players")
            store()._data["1007"] = { story = { "first_steal" } }
            store().GetAsync = function() error("throttled") end
            local ready = 0
            GS.onDataReady(function() ready = ready + 1 end)
            local player = makeLivePlayer(1007)
            Players._onPlayerAdded(player)
            GS.addStoryFlag(player, "first_sell")
            Players._onPlayerRemoving(player)

            assert.equals(1, ready)
            assert.same({ "first_steal" }, store()._data["1007"].story, "saved record untouched")
            assert.is_true(player:GetAttribute("SessionUnsaved"), "the client warns the player")
        end)

        it("addScore adds to Score only", function()
            local GS = loadGameSystems()
            local player = makePlayer()
            GS.addScore(player, 40)
            local ls = player:FindFirstChild("leaderstats")
            assert.equals(40, ls:FindFirstChild("Score").Value)
            assert.equals(0, ls:FindFirstChild("Money").Value)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Language: a guess from the Roblox locale, overridden by a saved choice
    -- -----------------------------------------------------------------------
    describe("language", function()
        local Players = game:GetService("Players")

        local function store()
            return game:GetService("DataStoreService")._stores["PlayerData_v3"]
        end

        local function makeLivePlayer(userId, localeId)
            local player = Instance.new("Player")
            player.Name = "Lang" .. userId
            player.UserId = userId
            player.LocaleId = localeId or "en-us"
            player.Backpack = Instance.new("Backpack")
            player.CharacterAdded = {
                Connect = function() return { Disconnect = function() end } end,
                Wait = function() end,
            }
            player.Parent = game:GetService("Players")
            return player
        end

        it("publishes a guess from the Roblox locale and saves nothing for it", function()
            local GS = loadGameSystems()
            store()._data["2001"] = {}
            local player = makeLivePlayer(2001, "ru-ru")
            game:GetService("Players")._onPlayerAdded(player)

            assert.equals("ru", player:GetAttribute("Language"))
            assert.is_nil(GS.getLanguage(player))
            game:GetService("Players")._onPlayerRemoving(player)
            assert.is_nil(store()._data["2001"].language)
        end)

        it("starts in English for other locales", function()
            loadGameSystems()
            store()._data["2002"] = {}
            local player = makeLivePlayer(2002, "de-de")
            game:GetService("Players")._onPlayerAdded(player)
            assert.equals("en", player:GetAttribute("Language"))
        end)

        it("restores a saved choice over the locale guess", function()
            local GS = loadGameSystems()
            store()._data["2003"] = { language = "en" }
            local player = makeLivePlayer(2003, "ru-ru")
            game:GetService("Players")._onPlayerAdded(player)

            assert.equals("en", player:GetAttribute("Language"))
            assert.equals("en", GS.getLanguage(player))
        end)

        it("saves an explicit choice", function()
            local GS = loadGameSystems()
            store()._data["2004"] = {}
            local player = makeLivePlayer(2004)
            game:GetService("Players")._onPlayerAdded(player)

            assert.is_true(GS.setLanguage(player, "ru"))
            assert.equals("ru", player:GetAttribute("Language"))
            game:GetService("Players")._onPlayerRemoving(player)
            assert.equals("ru", store()._data["2004"].language)
        end)

        it("keeps a choice made during the load window", function()
            local GS = loadGameSystems()
            store()._data["2005"] = { language = "en" }
            local player = makeLivePlayer(2005)
            local realGet = store().GetAsync
            store().GetAsync = function(self, key)
                assert.is_true(GS.setLanguage(player, "ru")) -- chosen while loading
                return realGet(self, key)
            end
            game:GetService("Players")._onPlayerAdded(player)

            assert.equals("ru", player:GetAttribute("Language"))
            assert.equals("ru", GS.getLanguage(player))
        end)

        it("ignores a malformed saved language", function()
            local GS = loadGameSystems()
            store()._data["2006"] = { language = "xx" }
            store()._data["2007"] = { language = 5 }
            local a = makeLivePlayer(2006, "ru-ru")
            local b = makeLivePlayer(2007)
            game:GetService("Players")._onPlayerAdded(a)
            game:GetService("Players")._onPlayerAdded(b)

            assert.equals("ru", a:GetAttribute("Language"))
            assert.is_nil(GS.getLanguage(a))
            assert.equals("en", b:GetAttribute("Language"))
        end)

        it("refuses unsupported languages", function()
            local GS = loadGameSystems()
            store()._data["2008"] = {}
            local player = makeLivePlayer(2008)
            game:GetService("Players")._onPlayerAdded(player)

            assert.is_false(GS.setLanguage(player, "fr"))
            assert.is_false(GS.setLanguage(player, nil))
            assert.equals("en", player:GetAttribute("Language"))
        end)

        describe("SetLanguage remote", function()
            local realClock
            local now

            before_each(function()
                realClock = os.clock
                now = 1000
                os.clock = function() return now end
            end)

            after_each(function()
                os.clock = realClock
            end)

            local function setup(userId)
                resetServices()
                package.loaded["src.server.modules.GameSystems"] = nil
                local GS = require("src.server.modules.GameSystems")
                local RemoteEvents = require("src.shared.RemoteEvents")
                GS.init(loadConfig(), RemoteEvents)
                store()._data[tostring(userId)] = {}
                local player = makeLivePlayer(userId)
                game:GetService("Players")._onPlayerAdded(player)
                return GS, RemoteEvents.SetLanguage, player
            end

            it("applies a valid choice", function()
                local GS, remote, player = setup(2101)
                remote.OnServerEvent:_fire(player, "ru")
                assert.equals("ru", player:GetAttribute("Language"))
                assert.equals("ru", GS.getLanguage(player))
            end)

            it("ignores anything but a supported language string", function()
                local _, remote, player = setup(2102)
                remote.OnServerEvent:_fire(player, "xx")
                remote.OnServerEvent:_fire(player, { "ru" })
                remote.OnServerEvent:_fire(player, nil)
                assert.equals("en", player:GetAttribute("Language"))
            end)

            it("is debounced", function()
                local _, remote, player = setup(2103)
                remote.OnServerEvent:_fire(player, "ru")
                remote.OnServerEvent:_fire(player, "en")
                assert.equals("ru", player:GetAttribute("Language"), "too soon")
                now = now + 2
                remote.OnServerEvent:_fire(player, "en")
                assert.equals("en", player:GetAttribute("Language"))
            end)
        end)
    end)

end)
