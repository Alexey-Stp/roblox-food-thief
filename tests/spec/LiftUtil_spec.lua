-- LiftUtil_spec.lua
-- Tests for the multi-stop glass lift builder: servo setup, destination and
-- call buttons, trip state, riders (RidingLift) and the fall-through rescue.
-- task.delay runs at once in the mock, so a trip arrives inside moveTo.

local realClock = os.clock
local fakeTime = 0

local LIFT_POS = Vector3.new(0, 0, 285)
local TWO_STOPS = {
    { y = 0.5, label = "Ground" },
    { y = 300.5, label = "Castle Gate" },
}
local THREE_STOPS = {
    { y = 300, label = "Great Hall" },
    { y = 320, label = "Library" },
    { y = 340, label = "Throne Room" },
}

local function loadLiftUtil()
    resetServices()
    resetWorkspace()
    package.loaded["src.server.modules.ToolUtil"] = nil
    package.loaded["src.shared.BuildUtil"] = nil
    package.loaded["src.server.modules.LiftUtil"] = nil
    return require("src.server.modules.LiftUtil")
end

local function build(opts)
    local LiftUtil = loadLiftUtil()
    opts = opts or {}
    opts.position = opts.position or LIFT_POS
    opts.stops = opts.stops or TWO_STOPS
    return LiftUtil.build(workspace, opts), LiftUtil
end

-- A player in the server with a HumanoidRootPart at pos
local nextUserId = 900
local function addPlayer(pos)
    nextUserId = nextUserId + 1
    local player = Instance.new("Player")
    player.UserId = nextUserId
    local character = Instance.new("Model")
    local hrp = Instance.new("Part")
    hrp.Name = "HumanoidRootPart"
    hrp.Position = pos
    hrp.Parent = character
    player.Character = character
    table.insert(game:GetService("Players")._playerList, player)
    return player, hrp
end

local function find(model, name)
    local found = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d.Name == name then
            table.insert(found, d)
        end
    end
    return found
end

describe("LiftUtil", function()
    before_each(function()
        fakeTime = 1000
        os.clock = function()
            return fakeTime
        end
    end)

    after_each(function()
        os.clock = realClock
    end)

    describe("build", function()
        it("drives an unanchored platform with a servo over the full travel", function()
            local lift = build()
            assert.is_false(lift.platform.Anchored)
            assert.equals(0, lift.servo.LowerLimit)
            assert.equals(300, lift.servo.UpperLimit)
            assert.equals(0, lift.servo.TargetPosition)
            assert.equals("LiftPlatform", lift.platform.Name)
        end)

        it("caps the speed", function()
            local lift, LiftUtil = build({ speed = 80 })
            assert.equals(LiftUtil.MAX_SPEED, lift.servo.Speed)
        end)

        it("welds the cab to the platform", function()
            local lift = build()
            local walls = find(lift.model, "CabWall")
            assert.equals(3, #walls, "three walls, the fourth side is the door")
            for _, wall in ipairs(walls) do
                assert.is_false(wall.Anchored)
                local weld = wall:FindFirstChildOfClass("WeldConstraint")
                assert.not_nil(weld)
                assert.equals(lift.platform, weld.Part0)
            end
        end)

        it("builds a decorative glass shaft, or none when asked", function()
            local lift = build()
            local glass = find(lift.model, "ShaftGlass")
            assert.equals(3, #glass)
            for _, panel in ipairs(glass) do
                assert.is_false(panel.CanCollide)
                assert.is_false(panel.CanQuery)
            end
            assert.equals(4, #find(lift.model, "ShaftPost"))

            local bare = build({ shaft = false })
            assert.equals(0, #find(bare.model, "ShaftGlass"))
        end)

        it("rejects a lift with fewer than two stops", function()
            assert.has_error(function()
                build({ stops = { { y = 0, label = "Only" } } })
            end)
        end)
    end)

    describe("buttons", function()
        it("has one destination and one call prompt per stop", function()
            local lift = build({ stops = THREE_STOPS })
            assert.equals(3, #lift.destinationPrompts)
            assert.equals(3, #lift.callPrompts)
            assert.equals("Go to Library", lift.destinationPrompts[2].ActionText)
            assert.equals("Library", lift.callPrompts[2].ObjectText)
        end)

        it("hides the current stop and gives the others different keys", function()
            local lift = build({ stops = THREE_STOPS })
            local prompts = lift.destinationPrompts
            assert.is_false(prompts[1].Enabled)
            assert.is_true(prompts[2].Enabled)
            assert.is_true(prompts[3].Enabled)
            assert.equals(Enum.KeyCode.E, prompts[2].KeyboardKeyCode)
            assert.equals(Enum.KeyCode.R, prompts[3].KeyboardKeyCode)
            assert.equals(Enum.ProximityPromptExclusivity.AlwaysShow, prompts[2].Exclusivity)
        end)

        it("re-keys the buttons after arriving", function()
            local lift = build({ stops = THREE_STOPS })
            local rider = addPlayer(Vector3.new(0, 303, 285)) -- in the cab at the Great Hall
            lift.destinationPrompts[3].Triggered:_fire(rider)

            assert.equals(3, lift.currentStop())
            assert.is_true(lift.destinationPrompts[1].Enabled)
            assert.is_false(lift.destinationPrompts[3].Enabled)
            assert.equals(Enum.KeyCode.E, lift.destinationPrompts[1].KeyboardKeyCode)
            assert.equals(Enum.KeyCode.R, lift.destinationPrompts[2].KeyboardKeyCode)
        end)

        it("comes when called from another stop", function()
            local lift = build()
            lift.callPrompts[2].Triggered:_fire(nil)
            assert.equals(2, lift.currentStop())
        end)

        it("hides the call button where the cab is parked", function()
            local lift = build()
            assert.is_false(lift.callPrompts[1].Enabled)
            assert.is_true(lift.callPrompts[2].Enabled)
            lift.moveTo(2)
            assert.is_true(lift.callPrompts[1].Enabled)
            assert.is_false(lift.callPrompts[2].Enabled)
        end)
    end)

    -- Trips that take time: task.delay callbacks wait in a queue until
    -- runTimers(), which also moves the fake clock past every cooldown.
    describe("calls while the cab is busy", function()
        local realDelay
        local queue

        before_each(function()
            realDelay = task.delay
            queue = {}
            task.delay = function(_seconds, fn)
                table.insert(queue, fn)
            end
        end)

        after_each(function()
            task.delay = realDelay
        end)

        local function runTimers()
            while #queue > 0 do
                fakeTime = fakeTime + 30
                table.remove(queue, 1)()
            end
        end

        it("remembers a call made during a trip and comes after arriving", function()
            local lift = build()
            lift.moveTo(2)
            assert.is_true(lift.isMoving())
            lift.call(1)

            runTimers()
            assert.equals(1, lift.currentStop())
        end)

        it("answers a call made while riders step out, after the wait", function()
            local lift = build()
            lift.moveTo(2)
            runTimers()
            lift.call(1) -- cab only just arrived at 2
            assert.equals(2, lift.currentStop())

            runTimers()
            assert.equals(1, lift.currentStop())
        end)

        it("keeps a call when a rider's trip starts before the call is served", function()
            local lift = build({ stops = THREE_STOPS })
            lift.moveTo(2)
            runTimers() -- parked at 2
            lift.call(1) -- waits while riders step out
            fakeTime = fakeTime + 30 -- the wait is over...
            assert.is_true(lift.moveTo(3)) -- ...but a rider leaves for 3 first
            runTimers()
            assert.equals(1, lift.currentStop())
        end)

        it("does not repeat a trip when the call is for its own destination", function()
            local trips = 0
            local lift = build({
                onDepart = function()
                    trips = trips + 1
                end,
            })
            lift.moveTo(2)
            lift.call(2)
            runTimers()

            assert.equals(1, trips)
            assert.equals(2, lift.currentStop())
        end)
    end)

    describe("trips", function()
        it("sets the servo target and arrives at the stop", function()
            local lift = build({ stops = THREE_STOPS })
            assert.is_true(lift.moveTo(2))
            assert.equals(20, lift.servo.TargetPosition)
            assert.equals(2, lift.currentStop())
            assert.is_false(lift.isMoving())
        end)

        it("closes the door while moving and opens it at the stop", function()
            local seen = {}
            local lift
            lift = build({
                onDepart = function()
                    seen.moving = lift.isMoving()
                    seen.doorSolid = lift.door.CanCollide
                    seen.current = lift.currentStop()
                end,
            })
            lift.moveTo(2)

            assert.is_true(seen.moving)
            assert.is_true(seen.doorSolid)
            assert.is_nil(seen.current)
            assert.is_false(lift.door.CanCollide)
        end)

        it("refuses the current stop and unknown stops", function()
            local lift = build()
            assert.is_false(lift.moveTo(1))
            assert.is_false(lift.moveTo(7))
            assert.equals(0, lift.servo.TargetPosition)
        end)

        it("waits at a stop so riders can step out", function()
            local lift = build()
            assert.is_true(lift.moveTo(2))
            assert.is_false(lift.moveTo(1), "just arrived")
            fakeTime = fakeTime + 5
            assert.is_true(lift.moveTo(1))
            assert.equals(1, lift.currentStop())
        end)

        it("passes stop indexes to the callbacks", function()
            local departed, arrived
            local lift = build({
                onDepart = function(from, to)
                    departed = { from, to }
                end,
                onArrive = function(index)
                    arrived = index
                end,
            })
            lift.moveTo(2)
            assert.same({ 1, 2 }, departed)
            assert.equals(2, arrived)
        end)
    end)

    describe("riders", function()
        it("finds players standing in the cab only", function()
            local lift = build()
            local inside = addPlayer(Vector3.new(2, 3, 287))
            addPlayer(Vector3.new(30, 3, 285)) -- beside the shaft
            addPlayer(Vector3.new(0, 40, 285)) -- above the roof

            local riders = lift.riders()
            assert.equals(1, #riders)
            assert.equals(inside, riders[1])
        end)

        it("marks riders RidingLift for the trip and clears it on arrival", function()
            local rider, during, arrivedRiders
            local lift = build({
                onDepart = function()
                    during = rider:GetAttribute("RidingLift")
                end,
                onArrive = function(_index, riders)
                    arrivedRiders = riders
                end,
            })
            rider = addPlayer(Vector3.new(0, 3, 285))
            lift.moveTo(2)

            assert.is_true(during)
            assert.is_nil(rider:GetAttribute("RidingLift"))
            assert.equals(1, #arrivedRiders)
            assert.equals(rider, arrivedRiders[1])
        end)

        it("passes onArrive only the riders who reached the stop", function()
            local arrivedRiders, leaverHrp
            local lift = build({
                onDepart = function()
                    leaverHrp.Position = Vector3.new(80, 3, 200) -- died on the way and respawned elsewhere
                end,
                onArrive = function(_index, riders)
                    arrivedRiders = riders
                end,
            })
            local stayer = addPlayer(Vector3.new(0, 3, 285))
            local leaver
            leaver, leaverHrp = addPlayer(Vector3.new(2, 3, 285))
            lift.moveTo(2)

            assert.same({ stayer }, arrivedRiders)
            assert.is_nil(leaver:GetAttribute("RidingLift"))
        end)

        it("only goes when the Go button is pressed from inside the cab", function()
            local lift = build()
            local outside = addPlayer(Vector3.new(0, 3, 275)) -- in front of the open door, within reach
            lift.destinationPrompts[2].Triggered:_fire(outside)
            assert.equals(1, lift.currentStop())

            local rider = addPlayer(Vector3.new(0, 3, 285))
            lift.destinationPrompts[2].Triggered:_fire(rider)
            assert.equals(2, lift.currentStop())
        end)

        it("leaves bystanders unmarked", function()
            local lift = build()
            local bystander = addPlayer(Vector3.new(40, 3, 285))
            lift.moveTo(2)
            assert.is_nil(bystander:GetAttribute("RidingLift"))
        end)

        it("puts a rider who slipped through the floor onto the destination stop", function()
            local lift, hrp, rider
            lift = build({
                onDepart = function()
                    hrp.Position = Vector3.new(1, 120, 285) -- fell out of the moving cab
                end,
            })
            rider, hrp = addPlayer(Vector3.new(0, 3, 285))
            lift.moveTo(2)

            assert.not_nil(rider:GetAttribute("LastServerTeleport"))
            assert.not_nil(rawget(hrp, "CFrame"), "moved back onto the cab")
        end)

        it("does not teleport a rider who walked away from the shaft", function()
            local lift, hrp, rider
            lift = build({
                onDepart = function()
                    hrp.Position = Vector3.new(80, 1, 200) -- jumped out at the start
                end,
            })
            rider, hrp = addPlayer(Vector3.new(0, 3, 285))
            lift.moveTo(2)

            assert.is_nil(rider:GetAttribute("LastServerTeleport"))
        end)
    end)
end)
