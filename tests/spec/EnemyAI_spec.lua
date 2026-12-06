-- EnemyAI_spec.lua
-- Mock tests for EnemyAI.lua: creature kinds, areas and health bars, noticing
-- (sight, hearing, safe spots, reading grace), search, wandering, defeat and
-- the outdoor guard area.

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function loadConfig()
    package.loaded["src.server.modules.Config"] = nil
    return require("src.server.modules.Config")
end

local function loadEnemyAI()
    resetServices()
    package.loaded["src.server.modules.EnemyAI"] = nil
    resetWorkspace()
    return require("src.server.modules.EnemyAI")
end

-- Build a minimal mock player with a Character, Backpack, and Humanoid
local function makePlayer(name, position)
    position = position or Vector3.new(0, 0, 0)

    local humanoid = Instance.new("Humanoid")

    local hrp = Instance.new("Part")
    hrp.Name     = "HumanoidRootPart"
    hrp.Position = position

    local character = {
        Name      = (name or "Player") .. "Character",
        _children = { humanoid, hrp },
        Humanoid  = humanoid,
        HumanoidRootPart = hrp,
    }
    function character:FindFirstChild(n)
        for _, c in ipairs(self._children) do
            if c.Name == n then return c end
        end
        return nil
    end
    function character:FindFirstChildOfClass(cls)
        for _, c in ipairs(self._children) do
            if c.ClassName == cls then return c end
        end
        return nil
    end
    function character:GetChildren() return self._children end

    local backpack = {
        _children = {},
    }
    function backpack:GetChildren()
        local copy = {}
        for i, c in ipairs(self._children) do copy[i] = c end
        return copy
    end

    -- A real mock Player, so the code can read and set its attributes
    local player = Instance.new("Player")
    player.Name      = name or "TestPlayer"
    player.UserId    = math.random(1000, 9999)
    player.Character = character
    player.Backpack  = backpack

    return player, character, humanoid, backpack, hrp
end

-- Build a Tool with a Handle carrying the given attribute (e.g. IsFood, IsBat)
local function makeTaggedTool(name, attribute)
    local tool = Instance.new("Tool")
    tool.Name = name
    local handle = Instance.new("Part")
    handle.Name = "Handle"
    if attribute then
        handle:SetAttribute(attribute, true)
    end
    handle.Parent = tool
    return tool
end

-- Add a food Tool (IsFood-tagged, as built by ToolUtil.makeFoodTool) to a Backpack
local function addFoodToBackpack(backpack, foodName)
    local tool = makeTaggedTool(foodName or "Pizza", "IsFood")
    tool.Parent = backpack
    return tool
end

-- The mock's task.spawn is a no-op, so capture the creature's AI loop
-- while it spawns; runTicks then runs passes of it.
local function spawnWithLoop(EnemyAI, Config, name, position, levelOrKind, opts)
    local loop
    local realSpawn = task.spawn
    task.spawn = function(fn) loop = fn end
    local model = EnemyAI.spawn(name, position, Config, levelOrKind, opts)
    task.spawn = realSpawn
    return model, loop
end

-- Fake clock: before_each points os.clock at clock.now; runTicks advances it
local clock = { now = 0 }

-- Runs the AI loop for n ticks. Each task.wait advances the fake clock by its
-- argument (default 0.25); the wait after tick n stops the loop. between(i)
-- runs before tick i + 1, so a test can move things between ticks. Any other
-- error in the loop fails the test. allowReturn lets the loop end by itself.
local STOP_AFTER_TICKS = {}
local function runTicks(loop, n, between, allowReturn)
    local realWait = task.wait
    local calls = 0
    task.wait = function(seconds)
        calls = calls + 1
        if calls > n then error(STOP_AFTER_TICKS) end
        clock.now = clock.now + (seconds or 0.25)
        if calls > 1 and between then between(calls - 1) end
    end
    local ok, err = pcall(loop)
    task.wait = realWait
    if ok then
        assert.is_true(allowReturn == true, "the AI loop returned instead of waiting for its next tick")
        return
    end
    if err ~= STOP_AFTER_TICKS then error(err, 0) end
end

-- Records every MoveTo goal of a humanoid
local function recordMoves(humanoid)
    local moves = {}
    humanoid.MoveTo = function(_self, pos) table.insert(moves, pos) end
    return moves
end

local function movedTo(moves, position)
    for _, pos in ipairs(moves) do
        if pos == position then return true end
    end
    return false
end

-- Something between the creature and everyone (NpcUtil.hasLineOfSight fails)
local function putWall()
    workspace._raycastResult = { Instance = Instance.new("Part"), Position = Vector3.new(0, 0, 0) }
end

-- A CreatureSafe spot; call after loadEnemyAI (it resets CollectionService)
local function addSafeSpot(position, radius)
    local part = Instance.new("Part")
    part.Name = "SafeSpot"
    part.Position = position
    if radius then part:SetAttribute("SafeRadius", radius) end
    part.Parent = workspace
    game:GetService("CollectionService"):AddTag(part, "CreatureSafe")
    return part
end

local OUTDOOR_SPAWN = Vector3.new(400, 5, 400) -- outside the hotel footprint

-- An outdoor bear at OUTDOOR_SPAWN and a food carrier at OUTDOOR_SPAWN + offset
local function bearAndThief(offset)
    local EnemyAI = loadEnemyAI()
    local Config  = loadConfig()
    local Players = game:GetService("Players")
    local model, loop = spawnWithLoop(EnemyAI, Config, "Prowler", OUTDOOR_SPAWN, 2)
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    local player, _, _, backpack, hrp = makePlayer("Thief", OUTDOOR_SPAWN + offset)
    addFoodToBackpack(backpack)
    table.insert(Players._playerList, player)
    return {
        Config = Config, model = model, loop = loop, humanoid = humanoid,
        moves = recordMoves(humanoid), player = player, hrp = hrp,
        torso = model:FindFirstChild("Torso"),
    }
end

-- Spawn a creature, return the model and the torso Part
local function spawnCreature(EnemyAI, Config, level)
    level = level or 1
    local startPos = Vector3.new(0, 5, 0)
    local model = EnemyAI.spawn("TestCreature", startPos, Config, level)

    -- Find the torso Part in workspace
    local torso
    for _, c in ipairs(workspace._children) do
        if c.ClassName == "Model" and c.Name == "TestCreature" then
            for _, child in ipairs(c._children) do
                if child.Name == "Torso" then torso = child end
            end
        end
    end
    return model, torso
end

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------

describe("EnemyAI", function()
    local realClock = os.clock
    before_each(function()
        clock.now = 0
        os.clock = function() return clock.now end
    end)
    after_each(function()
        os.clock = realClock
    end)

    -- -----------------------------------------------------------------------
    -- Detection range — pure math (no AI loop needed)
    -- -----------------------------------------------------------------------
    describe("detection range", function()
        it("Config.DETECTION_RANGE is 80 studs", function()
            local Config = loadConfig()
            assert.equals(80, Config.DETECTION_RANGE)
        end)

        it("a player 50 studs away is within detection range", function()
            local Config = loadConfig()
            local creaturePos = Vector3.new(0, 0, 0)
            local playerPos   = Vector3.new(50, 0, 0)
            local dist = (playerPos - creaturePos).Magnitude
            assert.is_true(dist < Config.DETECTION_RANGE)
        end)

        it("a player 90 studs away is outside detection range", function()
            local Config = loadConfig()
            local creaturePos = Vector3.new(0, 0, 0)
            local playerPos   = Vector3.new(90, 0, 0)
            local dist = (playerPos - creaturePos).Magnitude
            assert.is_false(dist < Config.DETECTION_RANGE)
        end)

        it("a player exactly at DETECTION_RANGE is NOT within range (strict <)", function()
            local Config = loadConfig()
            local dist = Config.DETECTION_RANGE  -- exactly 80
            assert.is_false(dist < Config.DETECTION_RANGE)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Creature spawning
    -- -----------------------------------------------------------------------
    describe("spawn", function()
        it("returns a Model placed in workspace", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model   = EnemyAI.spawn("Growler", Vector3.new(0, 5, 0), Config, 1)

            assert.not_nil(model)
            -- Model should be parented to workspace
            local found = workspace:FindFirstChild("Growler")
            assert.not_nil(found)
        end)

        it("tags its name for translation; English shows the model's own name", function()
            local EnemyAI = loadEnemyAI()
            local model = EnemyAI.spawn("Growler2", Vector3.new(0, 5, 0), loadConfig(), 1)
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            assert.equals("", humanoid.DisplayName)
            assert.equals("npc.Growler", humanoid:GetAttribute("NameKey"))
        end)

        it("wears the skin stored for its kind, and keeps the blocks without one", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local folder = Instance.new("Folder")
            folder.Name = "CreatureSkins"
            folder.Parent = game:GetService("ServerStorage")
            local skin = Instance.new("Model")
            skin.Name = "wolf"
            local body = Instance.new("Part")
            body.Size = Vector3.new(2, 2, 4)
            body.Parent = skin
            skin.Parent = folder

            local wolf = EnemyAI.spawn("Growler", Vector3.new(0, 5, 0), Config, 1)
            local bear = EnemyAI.spawn("Crusher", Vector3.new(40, 5, 0), Config, 2)

            assert.not_nil(wolf:FindFirstChild("Skin"))
            assert.equals(1, wolf:FindFirstChild("Torso").Transparency)
            assert.is_nil(bear:FindFirstChild("Skin"))
            assert.equals(0, bear:FindFirstChild("Torso").Transparency)
        end)

        it("spawned model has a Humanoid child", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.spawn("Growler", Vector3.new(0, 5, 0), Config, 1)

            local model = workspace:FindFirstChild("Growler")
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            assert.not_nil(humanoid)
        end)

        it("spawned model has a Torso Part", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.spawn("Growler", Vector3.new(0, 5, 0), Config, 1)

            local model = workspace:FindFirstChild("Growler")
            local torso = model:FindFirstChild("Torso")
            assert.not_nil(torso)
        end)

        it("level 2 spawns a Bear model (has RightArm)", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.spawn("Crusher", Vector3.new(10, 5, 0), Config, 2)

            local model = workspace:FindFirstChild("Crusher")
            local arm   = model:FindFirstChild("RightArm")
            assert.not_nil(arm, "Bear should have a RightArm part")
        end)

        it("level 3 spawns an Occultist model (has Staff)", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.spawn("Void", Vector3.new(20, 5, 0), Config, 3)

            local model = workspace:FindFirstChild("Void")
            local staff = model:FindFirstChild("Staff")
            assert.not_nil(staff, "Occultist should have a Staff part")
        end)

        it("tags the creature model with IsCreature so weapons can damage it", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model = spawnCreature(EnemyAI, Config, 1)
            assert.is_true(model:GetAttribute("IsCreature"))
        end)

        it("sets the kind's health and an always-on health bar", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model = EnemyAI.spawn("Growler", Vector3.new(0, 5, 0), Config, 1)
            local h = model:FindFirstChildOfClass("Humanoid")
            assert.equals(80, h.MaxHealth)
            assert.equals(80, h.Health)
            assert.equals(Enum.HumanoidHealthDisplayType.AlwaysOn, h.HealthDisplayType)
            assert.equals(60, h.HealthDisplayDistance)
            assert.equals("wolf", model:GetAttribute("CreatureKind"))
            assert.not_nil(model:FindFirstChild("Head"), "the health bar shows over a part named Head")
        end)

        it("accepts a kind name instead of a level", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model = EnemyAI.spawn("Crusher", Vector3.new(10, 5, 0), Config, "bear")
            assert.equals("bear", model:GetAttribute("CreatureKind"))
            assert.not_nil(model:FindFirstChild("RightArm"))
            assert.equals(120, model:FindFirstChildOfClass("Humanoid").MaxHealth)
        end)

        it("publishes its area as AreaMin/AreaMax", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model = EnemyAI.spawn("Prowler", OUTDOOR_SPAWN, Config, 2)
            local areaMin, areaMax = model:GetAttribute("AreaMin"), model:GetAttribute("AreaMax")
            assert.equals(340, areaMin.X)
            assert.equals(460, areaMax.X)
            assert.equals(340, areaMin.Z)
            assert.equals(460, areaMax.Z)
            assert.equals(OUTDOOR_SPAWN.Y - Config.FLOOR_HEIGHT * 0.6, areaMin.Y)
            assert.equals(OUTDOOR_SPAWN.Y + Config.FLOOR_HEIGHT * 0.6, areaMax.Y)
        end)

        it("takes a hotel creature's floor from its spawn height, whatever its kind", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local center = Config.HOTEL_CENTER
            -- A wolf (level 1) spawned on the second floor guards the second floor
            local model = EnemyAI.spawn("Growler", Vector3.new(0, center.Y + Config.FLOOR_HEIGHT + 2, 0), Config, 1)
            local floorY = center.Y + Config.FLOOR_HEIGHT + 1
            local areaMin, areaMax = model:GetAttribute("AreaMin"), model:GetAttribute("AreaMax")
            assert.equals(floorY - Config.FLOOR_HEIGHT * 0.6, areaMin.Y)
            assert.equals(floorY + Config.FLOOR_HEIGHT * 0.6, areaMax.Y)
            assert.equals(center.X - Config.HOTEL_SIZE.X / 2, areaMin.X)
            assert.equals(center.Z + Config.HOTEL_SIZE.Z / 2, areaMax.Z)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Noticing: sight, hearing, safe spots, reading grace; then search
    -- -----------------------------------------------------------------------
    describe("noticing", function()
        it("ignores a food carrier behind a wall beyond hearing range", function()
            local t = bearAndThief(Vector3.new(40, 0, 0))
            putWall()
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.wander, t.humanoid.WalkSpeed)
            assert.is_false(movedTo(t.moves, t.hrp.Position))
        end)

        it("hears a food carrier within 12 studs through a wall", function()
            local t = bearAndThief(Vector3.new(10, 0, 0))
            putWall()
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.chase, t.humanoid.WalkSpeed)
            -- No path in the mock (NoPath): followPath walks straight at the target
            assert.is_true(movedTo(t.moves, t.hrp.Position))
        end)

        it("ignores a food carrier standing in a safe spot", function()
            local t = bearAndThief(Vector3.new(20, 0, 0))
            addSafeSpot(t.hrp.Position)
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.wander, t.humanoid.WalkSpeed)
            assert.is_false(movedTo(t.moves, t.hrp.Position))
        end)

        it("ignores a food carrier during a reading grace", function()
            local t = bearAndThief(Vector3.new(20, 0, 0))
            t.player:SetAttribute("ReadingUntil", clock.now + 10)
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.wander, t.humanoid.WalkSpeed)
            assert.is_false(movedTo(t.moves, t.hrp.Position))
        end)

        it("searches the last-seen spot after losing sight, then wanders", function()
            local t = bearAndThief(Vector3.new(30, 0, 0))
            local speeds = t.Config.CREATURE_KINDS.bear.speeds
            local seenAt = t.hrp.Position
            local searchTicks = t.Config.CREATURE_SEARCH_TIME / 0.25
            -- tick 1 sees the thief; tick 2 walks to where it was; tick 3 arrives
            -- and looks around until CREATURE_SEARCH_TIME has passed
            runTicks(t.loop, 3 + searchTicks, function(i)
                if i == 1 then
                    assert.equals(speeds.chase, t.humanoid.WalkSpeed)
                    putWall()
                    t.hrp.Position = OUTDOOR_SPAWN + Vector3.new(-40, 0, 0)
                elseif i == 2 then
                    assert.equals(seenAt, t.moves[#t.moves])
                    t.torso.Position = seenAt
                elseif i == 2 + searchTicks then
                    assert.equals(speeds.chase, t.humanoid.WalkSpeed, "still searching")
                end
            end)
            assert.equals(speeds.wander, t.humanoid.WalkSpeed)
        end)

        it("stops walking to a last-seen spot it can't reach, looks around, then wanders", function()
            local t = bearAndThief(Vector3.new(30, 0, 0))
            local speeds = t.Config.CREATURE_KINDS.bear.speeds
            -- tick 2 starts the search; the torso never moves (the spot is unreachable)
            local giveUpTicks = (t.Config.CREATURE_SEARCH_WALK + t.Config.CREATURE_SEARCH_TIME) / 0.25
            runTicks(t.loop, 2 + giveUpTicks, function(i)
                if i == 1 then
                    putWall()
                    t.hrp.Position = OUTDOOR_SPAWN + Vector3.new(-40, 0, 0)
                elseif i == 1 + giveUpTicks then
                    assert.equals(speeds.chase, t.humanoid.WalkSpeed, "still searching")
                end
            end)
            assert.equals(speeds.wander, t.humanoid.WalkSpeed)
        end)

        it("gives up at once on a target who leaves its area", function()
            local t = bearAndThief(Vector3.new(30, 0, 0))
            local radius = t.Config.CREATURE_GUARD_RADIUS
            runTicks(t.loop, 2, function()
                t.hrp.Position = OUTDOOR_SPAWN + Vector3.new(radius + 10, 0, 0)
            end)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.wander, t.humanoid.WalkSpeed)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Wandering
    -- -----------------------------------------------------------------------
    describe("wandering", function()
        it("never picks a wander goal inside a safe spot, and gives up after bounded tries", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model, loop = spawnWithLoop(EnemyAI, Config, "Prowler", OUTDOOR_SPAWN, 2)
            local moves = recordMoves(model:FindFirstChildOfClass("Humanoid"))
            addSafeSpot(OUTDOOR_SPAWN, 500) -- covers the whole area

            -- Count goal checks: each one looks up the safe spots
            local CollectionService = game:GetService("CollectionService")
            local realGetTagged = CollectionService.GetTagged
            local checks = 0
            CollectionService.GetTagged = function(self, tag)
                checks = checks + 1
                return realGetTagged(self, tag)
            end

            runTicks(loop, 3)
            assert.equals(0, #moves)
            assert.is_true(checks > 0)
            assert.is_true(checks <= 3 * 8, ("%d goal checks in 3 ticks"):format(checks))
        end)

        it("walks to a wander goal outside a small safe spot", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model, loop = spawnWithLoop(EnemyAI, Config, "Prowler", OUTDOOR_SPAWN, 2)
            local moves = recordMoves(model:FindFirstChildOfClass("Humanoid"))
            addSafeSpot(OUTDOOR_SPAWN, 20)
            -- Goals at 10 and 12 studs fall inside the spot; the third, at 30, doesn't
            local radii, tries = { 10, 12, 30 }, 0
            local realRandom = math.random
            finally(function() math.random = realRandom end)
            math.random = function(low)
                if low == nil then return 0 end -- the angle
                tries = tries + 1
                return radii[tries] or 30
            end
            runTicks(loop, 1)
            math.random = realRandom
            assert.equals(1, #moves)
            assert.equals(3, tries)
            assert.equals(30, (moves[1] - OUTDOOR_SPAWN).Magnitude)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Castle mode: a bounds box minus avoid boxes
    -- -----------------------------------------------------------------------
    describe("castle mode", function()
        local BOUNDS = { min = Vector3.new(0, 300, 0), max = Vector3.new(60, 320, 60) }
        local KNIGHT_AT = Vector3.new(45, 303, 45)

        local function insideBox(p, box)
            return p.X >= box.min.X and p.X <= box.max.X and p.Y >= box.min.Y and p.Y <= box.max.Y
                and p.Z >= box.min.Z and p.Z <= box.max.Z
        end

        local function castleKnight(avoid)
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model, loop = spawnWithLoop(EnemyAI, Config, "Castle Knight", KNIGHT_AT, "knight",
                { mode = "castle", bounds = BOUNDS, avoid = avoid or {} })
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            return { Config = Config, model = model, loop = loop, humanoid = humanoid,
                     torso = model:FindFirstChild("Torso"), moves = recordMoves(humanoid) }
        end

        it("spawns a knight by kind name with 200 HP and a Head", function()
            local t = castleKnight()
            assert.equals("knight", t.model:GetAttribute("CreatureKind"))
            assert.equals(200, t.humanoid.MaxHealth)
            assert.equals(200, t.humanoid.Health)
            assert.not_nil(t.model:FindFirstChild("Head"))
            assert.not_nil(t.model:FindFirstChild("Head"):FindFirstChild("EyeGlow"))
            assert.equals(BOUNDS.min, t.model:GetAttribute("AreaMin"))
            assert.equals(BOUNDS.max, t.model:GetAttribute("AreaMax"))
        end)

        it("keeps castle wander goals inside its bounds and out of its avoid boxes", function()
            local avoid = { min = Vector3.new(0, 300, 0), max = Vector3.new(30, 320, 30) }
            local t = castleKnight({ avoid })
            -- Arrive at every goal at once, so each tick picks a new one
            runTicks(t.loop, 50, function()
                if #t.moves > 0 then t.torso.Position = t.moves[#t.moves] end
            end)
            assert.is_true(#t.moves >= 40, ("only %d goals"):format(#t.moves))
            for _, goal in ipairs(t.moves) do
                assert.is_true(insideBox(goal, BOUNDS), "goal outside the bounds")
                assert.is_false(insideBox(goal, avoid), "goal inside an avoid box")
            end
        end)

        it("notices a player only inside its castle area", function()
            -- A knight (targets "any") chases a player without food in its area...
            local t = castleKnight()
            local player = makePlayer("Visitor", KNIGHT_AT + Vector3.new(-10, 0, 0))
            table.insert(game:GetService("Players")._playerList, player)
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.knight.speeds.chase, t.humanoid.WalkSpeed)

            -- ...but not one standing in an avoid box, even within hearing range
            local u = castleKnight({ { min = Vector3.new(30, 300, 40), max = Vector3.new(40, 320, 50) } })
            local inside = makePlayer("Visitor", KNIGHT_AT + Vector3.new(-10, 0, 0))
            table.insert(game:GetService("Players")._playerList, inside)
            runTicks(u.loop, 1)
            assert.equals(u.Config.CREATURE_KINDS.knight.speeds.wander, u.humanoid.WalkSpeed)
        end)

        it("gives up on wander goals when avoid boxes cover the whole castle area", function()
            local t = castleKnight({ BOUNDS })
            local realRandom = math.random
            local draws = 0
            finally(function() math.random = realRandom end)
            math.random = function(...)
                draws = draws + 1
                return realRandom(...)
            end
            runTicks(t.loop, 3)
            math.random = realRandom
            assert.equals(0, #t.moves)
            assert.is_true(draws > 0)
            assert.is_true(draws <= 3 * 8 * 3, ("%d random draws in 3 ticks"):format(draws))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Fliers (ghost, bat): AlignPosition movement, the Humanoid never walks
    -- -----------------------------------------------------------------------
    describe("fliers", function()
        local BOUNDS = { min = Vector3.new(0, 300, 0), max = Vector3.new(60, 320, 60) }
        local FLIER_AT = Vector3.new(30, 308, 30)

        -- A castle flier whose Humanoid:MoveTo raises, so any walking fails the test
        local function castleFlier(kindName)
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.init({ HitFlash = { FireClient = function() end } }, nil)
            local model, loop = spawnWithLoop(EnemyAI, Config, "Castle " .. kindName, FLIER_AT, kindName,
                { mode = "castle", bounds = BOUNDS })
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            humanoid.MoveTo = function() error("a flier called Humanoid:MoveTo") end
            local torso = model:FindFirstChild("Torso")
            return { Config = Config, model = model, loop = loop, humanoid = humanoid, torso = torso,
                     align = torso:FindFirstChildOfClass("AlignPosition") }
        end

        local function visitor(position)
            local player, _, playerHumanoid, _, hrp = makePlayer("Visitor", position)
            table.insert(game:GetService("Players")._playerList, player)
            return player, playerHumanoid, hrp
        end

        it("moves a flier with AlignPosition and never calls MoveTo", function()
            local t = castleFlier("bat")
            assert.not_nil(t.align, "no AlignPosition on the Torso")
            assert.not_nil(t.torso:FindFirstChildOfClass("AlignOrientation"))
            assert.not_nil(t.torso:FindFirstChildOfClass("Attachment"))
            assert.is_false(t.humanoid.EvaluateStateMachine)
            assert.equals(30, t.align.Responsiveness)
            -- Out of reach (bats target anyone): the bat flies to just above them
            local _, _, hrp = visitor(t.torso.Position + Vector3.new(15, -3, 0))
            runTicks(t.loop, 3)
            local goal = t.align.Position
            assert.equals(hrp.Position.X, goal.X)
            assert.equals(hrp.Position.Y + 2, goal.Y)
            assert.equals(hrp.Position.Z, goal.Z)
            assert.equals(t.Config.CREATURE_KINDS.bat.speeds.chase, t.align.MaxVelocity)
        end)

        it("wanders a few studs above its area's floor, never up at the ceiling", function()
            local t = castleFlier("bat")
            local goals = {}
            runTicks(t.loop, 40, function()
                local goal = t.align.Position
                table.insert(goals, goal)
                t.torso.Position = goal -- arrive at once, so each tick picks a new goal
            end)
            assert.is_true(#goals >= 30)
            for _, goal in ipairs(goals) do
                assert.is_true(goal.Y >= BOUNDS.min.Y + 3 and goal.Y <= BOUNDS.min.Y + 8,
                    ("hover height %.1f above the floor"):format(goal.Y - BOUNDS.min.Y))
            end
        end)

        it("keeps its chase goal inside its area when the target stands near the ceiling", function()
            local t = castleFlier("bat")
            local _, _, hrp = visitor(Vector3.new(45, BOUNDS.max.Y - 1, 30))
            runTicks(t.loop, 3)
            local goal = t.align.Position
            assert.equals(hrp.Position.X, goal.X)
            assert.is_true(goal.Y <= BOUNDS.max.Y, ("chase goal %.1f studs above the area"):format(goal.Y - BOUNDS.max.Y))
        end)

        it("holds its position during a wind-up", function()
            local t = castleFlier("bat")
            local _, _, hrp = visitor(t.torso.Position + Vector3.new(15, 0, 0))
            runTicks(t.loop, 2, function()
                hrp.Position = t.torso.Position + Vector3.new(3, 0, 0)
            end)
            assert.equals("windup", t.model:GetAttribute("AttackState"))
            assert.equals(t.torso.Position, t.align.Position)
        end)

        it("builds the ghost with non-colliding parts", function()
            local t = castleFlier("ghost")
            assert.equals("ghost", t.model:GetAttribute("CreatureKind"))
            assert.not_nil(t.model:FindFirstChild("Head"))
            local parts = 0
            for _, child in ipairs(t.model:GetChildren()) do
                if child.ClassName == "Part" then
                    parts = parts + 1
                    assert.is_false(child.CanCollide, child.Name .. " collides")
                end
            end
            assert.is_true(parts >= 3, "the ghost's body parts are direct children of the model")
        end)

        it("a bat's landed hit causes no knockback", function()
            local t = castleFlier("bat")
            local _, playerHumanoid, hrp = visitor(t.torso.Position + Vector3.new(3, 0, 0))
            local running = Vector3.new(16, 0, 0)
            hrp.AssemblyLinearVelocity = running
            runTicks(t.loop, 1 + math.ceil(t.Config.CREATURE_KINDS.bat.windup / 0.25))
            assert.equals("strike", t.model:GetAttribute("AttackState"))
            assert.equals(95, playerHumanoid.Health)
            assert.equals(running, hrp.AssemblyLinearVelocity) -- untouched, not zeroed
        end)
    end)

    -- -----------------------------------------------------------------------
    -- The ghost steals one food item, flees, and drops it when defeated
    -- -----------------------------------------------------------------------
    describe("ghost theft", function()
        local ToolUtil = require("src.server.modules.ToolUtil")
        local BOUNDS = { min = Vector3.new(0, 300, 0), max = Vector3.new(60, 320, 60) }
        local GHOST_AT = Vector3.new(10, 308, 30) -- near the -X edge

        -- A castle ghost and a thief 3 studs on its +X side carrying two food
        -- items (the first priced 77); n = ticks until the wind-up lands
        local function ghostAndThief()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.init({ HitFlash = { FireClient = function() end } }, nil)
            local model, loop = spawnWithLoop(EnemyAI, Config, "Library Ghost", GHOST_AT, "ghost",
                { mode = "castle", bounds = BOUNDS })
            local torso = model:FindFirstChild("Torso")
            local player, _, playerHumanoid, backpack, hrp =
                makePlayer("Thief", torso.Position + Vector3.new(3, 0, 0))
            table.insert(game:GetService("Players")._playerList, player)
            local foodType = Config.FOOD_TYPES[1]
            local priced = ToolUtil.makeFoodTool(foodType, { currentPrice = 77 })
            priced.Parent = backpack
            ToolUtil.makeFoodTool(foodType).Parent = backpack
            return {
                Config = Config, model = model, loop = loop, torso = torso, foodType = foodType,
                humanoid = model:FindFirstChildOfClass("Humanoid"), playerHumanoid = playerHumanoid,
                backpack = backpack, hrp = hrp, priced = priced,
                align = torso:FindFirstChildOfClass("AlignPosition"),
                n = 1 + math.ceil(Config.CREATURE_KINDS.ghost.windup / 0.25),
            }
        end

        local function flat(a, b)
            return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
        end

        -- The mock runs task.delay at once: hold the dropped food's despawn timer
        local function holdDelays()
            local realDelay = task.delay
            finally(function() task.delay = realDelay end)
            task.delay = function() end
        end

        it("a ghost's hit steals one food item and it flees", function()
            local t = ghostAndThief()
            runTicks(t.loop, t.n + 1)
            assert.equals(95, t.playerHumanoid.Health)
            assert.equals(1, #t.backpack:GetChildren())
            assert.is_nil(t.priced.Parent) -- taken, not dropped
            assert.is_nil(workspace:FindFirstChild(t.foodType.name .. "_Dropped"))
            assert.equals(t.foodType.name, t.model:GetAttribute("CarryingFood"))
            -- It flies away from the thief, and stays inside its bounds
            local goal = t.align.Position
            assert.is_true(flat(goal, t.hrp.Position) > flat(t.torso.Position, t.hrp.Position) + 5,
                "the ghost isn't fleeing")
            assert.is_true(goal.X >= BOUNDS.min.X and goal.X <= BOUNDS.max.X, "flee goal outside the bounds")
            assert.is_true(goal.Z >= BOUNDS.min.Z and goal.Z <= BOUNDS.max.Z, "flee goal outside the bounds")
        end)

        it("a ghost carrying food ignores food carriers", function()
            local t = ghostAndThief()
            local secondHumanoid
            local windups = 0
            -- Past the 6 s flee, with two food carriers in reach the whole time
            runTicks(t.loop, t.n + 40, function(i)
                if i == t.n + 1 then
                    local second, _, h, backpack = makePlayer("Second", t.torso.Position + Vector3.new(0, 0, 3))
                    ToolUtil.makeFoodTool(t.foodType).Parent = backpack
                    table.insert(game:GetService("Players")._playerList, second)
                    secondHumanoid = h
                elseif i > t.n + 1 and t.model:GetAttribute("AttackState") == "windup" then
                    windups = windups + 1
                end
            end)
            assert.equals(0, windups)
            assert.equals(95, t.playerHumanoid.Health)
            assert.equals(100, secondHumanoid.Health)
            assert.equals(t.Config.CREATURE_KINDS.ghost.speeds.wander, t.humanoid.WalkSpeed)
        end)

        it("defeating the ghost drops the stolen food with its price data", function()
            local t = ghostAndThief()
            runTicks(t.loop, t.n + 1)
            holdDelays()
            t.humanoid.Died:_fire()
            local dropped = workspace:FindFirstChild(t.foodType.name .. "_Dropped")
            assert.not_nil(dropped, "the stolen food wasn't dropped")
            local picker = makePlayer("Picker")
            dropped:FindFirstChildOfClass("ProximityPrompt").Triggered:_fire(picker)
            local handle = picker.Backpack:GetChildren()[1]:FindFirstChild("Handle")
            assert.equals(77, handle:GetAttribute("CurrentSellPrice"))
        end)

        it("a ghost brought to 0 HP drops the stolen food even if Died never fires", function()
            local t = ghostAndThief()
            runTicks(t.loop, t.n + 1)
            holdDelays()
            t.humanoid:TakeDamage(t.Config.CREATURE_KINDS.ghost.hp)
            assert.not_nil(workspace:FindFirstChild(t.foodType.name .. "_Dropped"), "the stolen food wasn't dropped")
        end)

        it("a ghost removed without being defeated takes the stolen food with it", function()
            local t = ghostAndThief()
            runTicks(t.loop, t.n + 1)
            holdDelays()
            t.model:Destroy()
            assert.is_nil(t.priced:FindFirstChild("Handle"), "the stolen tool wasn't destroyed")
            assert.is_nil(workspace:FindFirstChild(t.foodType.name .. "_Dropped"))
        end)
    end)

    -- -----------------------------------------------------------------------
    -- The telegraphed attack: wind-up, strike or miss, stagger, aggro
    -- -----------------------------------------------------------------------
    describe("attack", function()
        local ToolUtil = require("src.server.modules.ToolUtil")
        local NpcUtil = require("src.server.modules.NpcUtil")

        -- An outdoor creature and a player 4 studs from its torso, carrying one
        -- food item unless noFood. HitFlash calls are recorded in t.flashes.
        local function creatureAndTarget(levelOrKind, noFood)
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local Players = game:GetService("Players")
            local flashes = {}
            EnemyAI.init({ HitFlash = { FireClient = function(_, p) table.insert(flashes, p) end } }, nil)
            local model, loop = spawnWithLoop(EnemyAI, Config, "Prowler", OUTDOOR_SPAWN, levelOrKind)
            local torso = model:FindFirstChild("Torso")
            local player, _, playerHumanoid, backpack, hrp =
                makePlayer("Thief", torso.Position + Vector3.new(4, 0, 0))
            if not noFood then
                ToolUtil.makeFoodTool(Config.FOOD_TYPES[1]).Parent = backpack
            end
            table.insert(Players._playerList, player)
            return {
                Config = Config, model = model, loop = loop, torso = torso,
                humanoid = model:FindFirstChildOfClass("Humanoid"), player = player,
                playerHumanoid = playerHumanoid, backpack = backpack, hrp = hrp, flashes = flashes,
            }
        end

        -- Ticks until a wind-up that starts on tick 1 resolves
        local function strikeTicks(t, kindName)
            return 1 + math.ceil(t.Config.CREATURE_KINDS[kindName].windup / 0.25)
        end

        it("winds up before it strikes: AttackState is 'windup' and no damage yet", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, 1)
            assert.equals("windup", t.model:GetAttribute("AttackState"))
            assert.equals(100, t.playerHumanoid.Health)
        end)

        it("deals the kind's damage after the wind-up", function()
            for level, health in ipairs({ 90, 85, 80 }) do
                local t = creatureAndTarget(level)
                local kindName = t.Config.CREATURE_LEVEL_KINDS[level]
                local n = strikeTicks(t, kindName)
                runTicks(t.loop, n, function(i)
                    if i == n - 1 then
                        assert.equals(100, t.playerHumanoid.Health, kindName .. " struck before its wind-up ended")
                    end
                end)
                assert.equals(health, t.playerHumanoid.Health, kindName)
                assert.equals("strike", t.model:GetAttribute("AttackState"), kindName)
                assert.equals(1, #t.flashes)
                assert.equals(t.player, t.flashes[1])
            end
        end)

        it("reaches a player standing below its torso: reach is measured across the floor", function()
            local t = creatureAndTarget(2)
            -- A bear's torso sits high: 5 studs out and 5 studs down is within its 6-stud reach
            t.hrp.Position = t.torso.Position + Vector3.new(5, -5, 0)
            runTicks(t.loop, strikeTicks(t, "bear"))
            assert.equals(85, t.playerHumanoid.Health)
            assert.equals("strike", t.model:GetAttribute("AttackState"))
        end)

        it("misses when the target steps out of range during the wind-up", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then t.hrp.Position = t.torso.Position + Vector3.new(15, 0, 0) end
            end)
            assert.equals(100, t.playerHumanoid.Health)
            assert.equals("miss", t.model:GetAttribute("AttackState"))
        end)

        it("misses when a wall comes between them", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then putWall() end
            end)
            assert.equals(100, t.playerHumanoid.Health)
            assert.equals("miss", t.model:GetAttribute("AttackState"))
        end)

        it("misses when the target steps into a safe spot", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then addSafeSpot(t.hrp.Position) end
            end)
            assert.equals(100, t.playerHumanoid.Health)
            assert.equals("miss", t.model:GetAttribute("AttackState"))
        end)

        it("knocks one food item out, keeping its price data, and the rest stays", function()
            local t = creatureAndTarget(2, true)
            local foodType = t.Config.FOOD_TYPES[1]
            ToolUtil.makeFoodTool(foodType, { currentPrice = 77 }).Parent = t.backpack
            ToolUtil.makeFoodTool(foodType).Parent = t.backpack
            local realDelay = task.delay
            finally(function() task.delay = realDelay end)
            task.delay = function() end -- keep the dropped food on the ground

            runTicks(t.loop, strikeTicks(t, "bear"))
            task.delay = realDelay

            assert.equals(1, #t.backpack:GetChildren())
            local dropped = workspace:FindFirstChild(foodType.name .. "_Dropped")
            assert.not_nil(dropped)
            -- 4 studs behind the player, on the side away from the creature
            assert.equals(t.hrp.Position.X + 4, dropped.Position.X)
            local picker = makePlayer("Picker")
            dropped:FindFirstChildOfClass("ProximityPrompt").Triggered:_fire(picker)
            local handle = picker.Backpack:GetChildren()[1]:FindFirstChild("Handle")
            assert.equals(77, handle:GetAttribute("CurrentSellPrice"))
        end)

        it("a player without food loses nothing but HP", function()
            local t = creatureAndTarget(2, true)
            local bat = makeTaggedTool("Bat", "IsBat")
            bat.Parent = t.backpack
            -- They hit it first, so it turns on them without food
            NpcUtil.damageNpc(t.Config, t.model, t.player, 1, false)
            runTicks(t.loop, strikeTicks(t, "bear"))
            assert.equals(85, t.playerHumanoid.Health)
            assert.equals(1, #t.backpack:GetChildren())
            assert.equals(bat, t.backpack:GetChildren()[1])
        end)

        it("pushes the target away by the kind's knockback", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"))
            local v = t.hrp.AssemblyLinearVelocity
            assert.equals(50, v.X) -- away from the creature, which stands at -X
            assert.equals(20, v.Y)
        end)

        it("a bat hit during the wind-up cancels the attack (stagger)", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then NpcUtil.damageNpc(t.Config, t.model, t.player, 20, true) end
            end)
            assert.equals(100, t.playerHumanoid.Health)
            assert.is_nil(t.model:GetAttribute("AttackState"))
            -- Pushed away from the attacker, who stands at +X
            assert.equals(-20, t.torso.AssemblyLinearVelocity.X)
        end)

        it("a gun hit from someone else during the wind-up doesn't redirect the strike", function()
            local t = creatureAndTarget(2)
            local shooter = makePlayer("Shooter", t.torso.Position + Vector3.new(-20, 0, 0))
            table.insert(game:GetService("Players")._playerList, shooter)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then
                    assert.is_true(NpcUtil.damageNpc(t.Config, t.model, shooter, 10, false))
                end
            end)
            assert.equals(85, t.playerHumanoid.Health)
            assert.equals("strike", t.model:GetAttribute("AttackState"))
        end)

        it("keeps a bat's stagger when a gun hit lands in the same tick", function()
            local t = creatureAndTarget(2)
            local shooter = makePlayer("Shooter", t.torso.Position + Vector3.new(-20, 0, 0))
            table.insert(game:GetService("Players")._playerList, shooter)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then
                    assert.is_true(NpcUtil.damageNpc(t.Config, t.model, t.player, 20, true))
                    assert.is_true(NpcUtil.damageNpc(t.Config, t.model, shooter, 10, false))
                end
            end)
            assert.equals(100, t.playerHumanoid.Health)
            assert.is_nil(t.model:GetAttribute("AttackState"))
        end)

        it("honours a counted bat hit even if the batter leaves its area before the next tick", function()
            local t = creatureAndTarget(2)
            local batter, _, _, _, batterHrp = makePlayer("Batter", t.torso.Position + Vector3.new(-4, 0, 0))
            table.insert(game:GetService("Players")._playerList, batter)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then
                    assert.is_true(NpcUtil.damageNpc(t.Config, t.model, batter, 20, true))
                    batterHrp.Position = OUTDOOR_SPAWN + Vector3.new(500, 0, 0)
                end
            end)
            assert.equals(100, t.playerHumanoid.Health)
            assert.is_nil(t.model:GetAttribute("AttackState"))
        end)

        it("misses a player who respawned during the wind-up, even in reach", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then
                    local _, fresh = makePlayer("Thief", t.hrp.Position) -- a new character, same spot
                    t.player.Character = fresh
                end
            end)
            assert.equals("miss", t.model:GetAttribute("AttackState"))
            assert.equals(100, t.player.Character:FindFirstChildOfClass("Humanoid").Health)
        end)

        it("misses when the target leaves its area during the wind-up, even in reach", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            EnemyAI.init({ HitFlash = { FireClient = function() end } }, nil)
            local bounds = { min = Vector3.new(0, 300, 0), max = Vector3.new(60, 320, 60) }
            local model, loop = spawnWithLoop(EnemyAI, Config, "Gallery Knight", Vector3.new(57, 305, 30), "knight",
                { mode = "castle", bounds = bounds })
            local torso = model:FindFirstChild("Torso")
            local player, _, playerHumanoid, _, hrp = makePlayer("Visitor", torso.Position + Vector3.new(2, 0, 0))
            table.insert(game:GetService("Players")._playerList, player)
            runTicks(loop, 1 + math.ceil(Config.CREATURE_KINDS.knight.windup / 0.25), function(i)
                -- Through the doorway: x = 62 is past the area's edge but within the knight's 7-stud reach
                if i == 1 then hrp.Position = torso.Position + Vector3.new(5, 0, 0) end
            end)
            assert.equals(100, playerHumanoid.Health)
            assert.equals("miss", model:GetAttribute("AttackState"))
        end)

        it("turns on an attacker without food", function()
            local t = creatureAndTarget(2, true)
            t.hrp.Position = t.torso.Position + Vector3.new(20, 0, 0)
            NpcUtil.damageNpc(t.Config, t.model, t.player, 10, false)
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.chase, t.humanoid.WalkSpeed)
        end)

        it("does not count, chase or stagger for an attacker outside its area", function()
            local t = creatureAndTarget(2, true)
            -- Inside the AreaMin/AreaMax box but beyond the round guard radius,
            -- where it would never come after them
            t.hrp.Position = OUTDOOR_SPAWN + Vector3.new(55, 0, 55)
            assert.is_false(NpcUtil.damageNpc(t.Config, t.model, t.player, 10, true))
            assert.is_nil(t.model:FindFirstChild("Hitter"))
            assert.is_nil(t.model:GetAttribute("LastHitAt"))
            runTicks(t.loop, 1)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.wander, t.humanoid.WalkSpeed)
        end)

        it("misses without error when the target's character is gone mid-wind-up", function()
            local t = creatureAndTarget(2)
            local n = strikeTicks(t, "bear")
            local recoverTicks = math.ceil(t.Config.CREATURE_KINDS.bear.recover / 0.25)
            runTicks(t.loop, n + recoverTicks, function(i)
                if i == 1 then
                    t.player.Character = nil
                elseif i == n then
                    assert.equals("miss", t.model:GetAttribute("AttackState"))
                end
            end)
            assert.equals(t.Config.CREATURE_KINDS.bear.speeds.wander, t.humanoid.WalkSpeed)
            assert.is_nil(t.model:GetAttribute("AttackState"))
        end)

        it("stops when destroyed mid-wind-up and never strikes", function()
            local t = creatureAndTarget(2)
            runTicks(t.loop, strikeTicks(t, "bear"), function(i)
                if i == 1 then t.model:Destroy() end
            end, true)
            assert.equals(100, t.playerHumanoid.Health)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Defeat and respawn
    -- -----------------------------------------------------------------------
    describe("defeat", function()
        it("removes the body and respawns a fresh creature", function()
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local model = spawnCreature(EnemyAI, Config, 1)
            local humanoid = model:FindFirstChildOfClass("Humanoid")

            humanoid.Died:_fire()

            assert.is_nil(model.Parent)
            local respawned = workspace:FindFirstChild("TestCreature")
            assert.not_nil(respawned)
            assert.are_not.equals(model, respawned)
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Defeat rewards: everyone who helped recently is paid, once
    -- -----------------------------------------------------------------------
    describe("defeat rewards", function()
        local NpcUtil = require("src.server.modules.NpcUtil")

        -- An outdoor wolf with `count` players standing next to it, and a
        -- GameSystems / RemoteEvents pair that records payments, toasts and
        -- quest events. hit(player, at) lands a counted hit at clock time at.
        local function wolfWithHelpers(count, opts)
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local Players = game:GetService("Players")
            local t = { money = {}, score = {}, toasts = {}, quests = {}, helpers = {}, Config = Config }
            EnemyAI.init({
                HitFlash = { FireClient = function() end },
                Notify = { FireClient = function(_, p, text) table.insert(t.toasts, { p, text }) end },
                QuestEvent = { Fire = function(_, p, kind, id) table.insert(t.quests, { p, kind, id }) end },
            }, {
                addMoney = function(p, amount) t.money[p] = (t.money[p] or 0) + amount end,
                addScore = function(p, amount) t.score[p] = (t.score[p] or 0) + amount end,
            })
            t.model = EnemyAI.spawn("Growler", OUTDOOR_SPAWN, Config, 1, opts)
            local torso = t.model:FindFirstChild("Torso")
            for i = 1, count do
                local player = makePlayer("Helper" .. i, torso.Position + Vector3.new(5, 0, i))
                player.UserId = 100 + i
                player.Parent = Players
                table.insert(Players._playerList, player)
                t.helpers[i] = player
            end
            function t.hit(player, at)
                clock.now = at
                assert.is_true(NpcUtil.damageNpc(Config, t.model, player, 1, false), "the test needs a counted hit")
            end
            function t.die(at)
                clock.now = at
                t.model:FindFirstChildOfClass("Humanoid").Died:_fire()
            end
            return t
        end

        it("pays every helper who hit within 10 s the full reward", function()
            local t = wolfWithHelpers(3)
            local a, b, c = t.helpers[1], t.helpers[2], t.helpers[3]
            t.hit(c, -20) -- stale by the time it dies
            t.hit(a, 0)
            t.hit(b, 5)
            t.die(8)
            assert.equals(10, t.money[a])
            assert.equals(10, t.money[b])
            assert.is_nil(t.money[c])
            assert.equals(5, t.score[a])
            assert.equals(5, t.score[b])
            assert.is_nil(t.score[c])
        end)

        it("pays once even if Died fires twice", function()
            local t = wolfWithHelpers(1)
            local realDelay = task.delay
            finally(function() task.delay = realDelay end)
            task.delay = function() end -- keep the body around for the second Died
            t.hit(t.helpers[1], 0)
            t.die(1)
            t.die(1.5)
            task.delay = realDelay
            assert.equals(10, t.money[t.helpers[1]])
            assert.equals(5, t.score[t.helpers[1]])
        end)

        it("skips a helper who left the game", function()
            local t = wolfWithHelpers(2)
            local stays, leaves = t.helpers[1], t.helpers[2]
            t.hit(stays, 0)
            t.hit(leaves, 1)
            local Players = game:GetService("Players")
            table.remove(Players._playerList, 2)
            leaves.Parent = nil
            t.die(2)
            assert.equals(10, t.money[stays])
            assert.is_nil(t.money[leaves])
        end)

        it("toasts each helper and fires a defeated quest event with the kind", function()
            local t = wolfWithHelpers(1)
            local a = t.helpers[1]
            t.hit(a, 0)
            t.die(1)
            assert.equals(1, #t.toasts)
            assert.equals(a, t.toasts[1][1])
            assert.equals("+10 coins — wolf defeated!", t.toasts[1][2])
            assert.equals(1, #t.quests)
            assert.equals(a, t.quests[1][1])
            assert.equals("defeated", t.quests[1][2])
            assert.equals("wolf", t.quests[1][3])
        end)

        it("uses opts.questId for the quest event when given", function()
            local t = wolfWithHelpers(1, { questId = "castle" })
            t.hit(t.helpers[1], 0)
            t.die(1)
            assert.equals("castle", t.quests[1][3])
        end)
    end)

    -- -----------------------------------------------------------------------
    -- Outdoor creatures guard the area around their spawn point
    -- -----------------------------------------------------------------------
    describe("outdoor guard area", function()
        local SPAWN = Vector3.new(400, 5, 400) -- outside the hotel footprint

        -- Spawns an outdoor bear, puts a food carrier at SPAWN + playerOffset
        -- (and the bear at SPAWN + creatureOffset) and runs one AI tick.
        local function tickWithThief(playerOffset, creatureOffset)
            local EnemyAI = loadEnemyAI()
            local Config  = loadConfig()
            local Players = game:GetService("Players")
            local model, loop = spawnWithLoop(EnemyAI, Config, "Prowler", SPAWN, 2)
            if creatureOffset then
                model:FindFirstChild("Torso").Position = SPAWN + creatureOffset
            end
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            local moves = {}
            humanoid.MoveTo = function(_self, pos) table.insert(moves, pos) end

            local player, _, _, backpack, hrp = makePlayer("Thief", SPAWN + playerOffset)
            addFoodToBackpack(backpack)
            table.insert(Players._playerList, player)

            runTicks(loop, 1)
            return humanoid, moves, hrp, Config
        end

        local function chasedTo(moves, position)
            for _, pos in ipairs(moves) do
                if pos == position then return true end
            end
            return false
        end

        it("chases a food carrier inside its guard radius", function()
            local radius = loadConfig().CREATURE_GUARD_RADIUS
            local humanoid, moves, hrp, Config = tickWithThief(Vector3.new(radius - 10, 0, 0))
            assert.equals(Config.LEVEL_SPEEDS[2].chase, humanoid.WalkSpeed)
            assert.is_true(chasedTo(moves, hrp.Position))
        end)

        it("ignores a food carrier in detection range but outside its guard radius", function()
            local Config = loadConfig()
            local offset = Config.CREATURE_GUARD_RADIUS + 10
            assert.is_true(offset < Config.DETECTION_RANGE, "test needs the thief inside detection range")
            local humanoid, moves, hrp = tickWithThief(Vector3.new(offset, 0, 0))
            assert.equals(Config.LEVEL_SPEEDS[2].wander, humanoid.WalkSpeed)
            assert.is_false(chasedTo(moves, hrp.Position))
        end)

        it("measures the guard area from the spawn point, not from where the creature is", function()
            local radius = loadConfig().CREATURE_GUARD_RADIUS
            -- Creature has followed someone to the edge; the thief is close to it
            -- but outside the area around the spawn point
            local humanoid, moves, hrp, Config =
                tickWithThief(Vector3.new(radius + 10, 0, 0), Vector3.new(radius - 5, 0, 0))
            assert.equals(Config.LEVEL_SPEEDS[2].wander, humanoid.WalkSpeed)
            assert.is_false(chasedTo(moves, hrp.Position))
        end)
    end)


end)
