-- RobloxMock.lua
-- Busted helper: injects Roblox globals so game modules can be required
-- outside Studio. Loaded automatically via .busted before any spec runs.

-- ---------------------------------------------------------------------------
-- package.path — allow require("src.server.modules.Config") from project root
-- ---------------------------------------------------------------------------
package.path = "./?.lua;" .. package.path

-- ---------------------------------------------------------------------------
-- Primitive math types
-- ---------------------------------------------------------------------------

Vector3 = {}
Vector3.__index = Vector3

function Vector3.new(x, y, z)
    return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3)
end

function Vector3:__add(o)
    return Vector3.new(self.X + o.X, self.Y + o.Y, self.Z + o.Z)
end

function Vector3:__sub(o)
    return Vector3.new(self.X - o.X, self.Y - o.Y, self.Z - o.Z)
end

function Vector3:__mul(s)
    if type(s) == "number" then
        return Vector3.new(self.X * s, self.Y * s, self.Z * s)
    end
    return Vector3.new(self.X * s.X, self.Y * s.Y, self.Z * s.Z)
end

function Vector3:__tostring()
    return ("Vector3(%g, %g, %g)"):format(self.X, self.Y, self.Z)
end

function Vector3:Cross(o)
    return Vector3.new(self.Y * o.Z - self.Z * o.Y, self.Z * o.X - self.X * o.Z, self.X * o.Y - self.Y * o.X)
end

function Vector3:Dot(o)
    return self.X * o.X + self.Y * o.Y + self.Z * o.Z
end

function Vector3:magnitude()
    return math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2)
end

-- Allow (Vector3 - Vector3).Magnitude and .Unit style access
Vector3.__index = function(t, k)
    if k == "Magnitude" then
        return math.sqrt(t.X ^ 2 + t.Y ^ 2 + t.Z ^ 2)
    end
    if k == "Unit" then
        local mag = math.sqrt(t.X ^ 2 + t.Y ^ 2 + t.Z ^ 2)
        if mag == 0 then return Vector3.new(0, 0, 0) end
        return Vector3.new(t.X / mag, t.Y / mag, t.Z / mag)
    end
    return Vector3[k]
end

-- ---------------------------------------------------------------------------

BrickColor = {}
BrickColor.__index = BrickColor

function BrickColor.new(name)
    return setmetatable({ Name = name or "Medium stone grey" }, BrickColor)
end

function BrickColor:__tostring()
    return "BrickColor(" .. self.Name .. ")"
end

-- ---------------------------------------------------------------------------

Color3 = {}
Color3.__index = Color3

function Color3.new(r, g, b)
    return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3)
end

function Color3.fromRGB(r, g, b)
    return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end

-- ---------------------------------------------------------------------------

CFrame = {}
CFrame.__index = CFrame

-- A mock CFrame keeps its Position and its axes (identity unless a spec sets
-- RightVector / UpVector / LookVector); rotation maths is not modelled.
local function makeCFrame(position)
    return setmetatable({
        Position = position or Vector3.new(0, 0, 0),
        RightVector = Vector3.new(1, 0, 0),
        UpVector = Vector3.new(0, 1, 0),
        LookVector = Vector3.new(0, 0, -1),
    }, CFrame)
end

function CFrame.new(x, y, z)
    if type(x) == "table" then
        return makeCFrame(x)
    elseif type(x) == "number" then
        return makeCFrame(Vector3.new(x, y, z))
    end
    return makeCFrame()
end

function CFrame.Angles(...)
    return makeCFrame()
end

function CFrame.lookAt(at)
    return makeCFrame(type(at) == "table" and at or nil)
end

function CFrame:Inverse()
    return makeCFrame()
end

-- Composition is not modelled: the result keeps the left operand's Position
CFrame.__mul = function(a, _b)
    return a
end

-- CFrame + Vector3 moves it
CFrame.__add = function(cf, v)
    return makeCFrame(cf.Position + v)
end

-- ---------------------------------------------------------------------------
-- Enum — generate stub namespaces on-demand
-- ---------------------------------------------------------------------------

Enum = setmetatable({}, {
    __index = function(_t, ns)
        return setmetatable({}, {
            __index = function(_t2, key)
                return ns .. "." .. key
            end,
        })
    end,
})

-- ---------------------------------------------------------------------------
-- Signals
-- ---------------------------------------------------------------------------

-- Generic RBXScriptSignal stand-in. Tests fire it with signal:_fire(...).
local function makeSignal()
    local handlers = {}
    local signal = {}
    function signal:Connect(fn)
        table.insert(handlers, fn)
        local conn = {}
        function conn:Disconnect()
            for i, h in ipairs(handlers) do
                if h == fn then table.remove(handlers, i); break end
            end
        end
        return conn
    end
    function signal:Wait() end
    function signal:_fire(...)
        local copy = {}
        for i, h in ipairs(handlers) do copy[i] = h end
        for _, h in ipairs(copy) do h(...) end
    end
    return signal
end
_G.makeSignal = makeSignal

-- ---------------------------------------------------------------------------
-- Instance factory
-- ---------------------------------------------------------------------------

-- The abstract classes IsA knows, so code can test for a family of classes
-- (IsA("BasePart"), IsA("LuaSourceContainer"), …) as it would in Roblox.
local CLASS_ANCESTORS = {}
local function addFamily(ancestors, classes)
    for _, cls in ipairs(classes) do
        CLASS_ANCESTORS[cls] = CLASS_ANCESTORS[cls] or {}
        for _, ancestor in ipairs(ancestors) do
            CLASS_ANCESTORS[cls][ancestor] = true
        end
    end
end
addFamily({ "BasePart" }, { "Part", "WedgePart", "MeshPart", "UnionOperation", "TrussPart", "Seat" })
addFamily({ "BaseScript", "LuaSourceContainer" }, { "Script", "LocalScript" })
addFamily({ "LuaSourceContainer" }, { "ModuleScript" })
addFamily({ "JointInstance" }, { "Weld", "Motor6D", "ManualWeld", "Snap", "Glue" })
addFamily({ "Constraint" }, {
    "AlignPosition", "AlignOrientation", "HingeConstraint", "RopeConstraint",
    "BallSocketConstraint", "PrismaticConstraint", "SpringConstraint", "RodConstraint",
})
addFamily({ "BodyMover" }, { "BodyVelocity", "BodyPosition", "BodyGyro", "BodyForce", "BodyAngularVelocity" })

local function isA(className, cls)
    if className == cls then
        return true
    end
    local ancestors = CLASS_ANCESTORS[className]
    return ancestors ~= nil and ancestors[cls] == true
end

-- Deep copy, like Roblox's Clone: properties, attributes and children (the
-- copy is unparented). Signals and methods are the copy's own. A property that
-- points inside the copied tree (PrimaryPart, a weld's Part0) is remapped to
-- the matching copy.
local function copyTree(node, map)
    local copy = Instance.new(rawget(node, "ClassName"))
    map[node] = copy
    for key, value in pairs(node) do
        local isSignal = type(value) == "table" and (value.Connect ~= nil or value._fire ~= nil)
        if key ~= "_parent" and key ~= "_children" and type(value) ~= "function" and not isSignal then
            rawset(copy, key, value)
        end
    end
    for key, value in pairs(node:GetAttributes()) do
        copy:SetAttribute(key, value)
    end
    for _, child in ipairs(node._children) do
        if child.GetAttributes then
            copyTree(child, map).Parent = copy
        end
    end
    return copy
end

local function cloneInstance(original)
    local map = {}
    local root = copyTree(original, map)
    for _, copy in pairs(map) do
        for key, value in pairs(copy) do
            if key ~= "_parent" and type(value) == "table" and map[value] then
                rawset(copy, key, map[value])
            end
        end
    end
    return root
end

-- Builds a fresh mock Instance table for the given className.
Instance = {}
function Instance.new(className)
    local inst = {
        ClassName        = className,
        Name             = className,
        _parent          = nil,
        _children        = {},
        -- common properties (modules set these directly)
        Anchored         = false,
        CanCollide       = true,
        Transparency     = 0,
        Material         = "SmoothPlastic",
        Size             = Vector3.new(1, 1, 1),
        Position         = Vector3.new(0, 0, 0),
        AssemblyLinearVelocity = Vector3.new(0, 0, 0),
        RequiresHandle   = false,
    }

    -- Attribute storage
    local _attributes = {}
    function inst:SetAttribute(key, value)
        _attributes[key] = value
    end
    function inst:GetAttribute(key)
        return _attributes[key]
    end
    function inst:GetAttributes()
        local copy = {}
        for k, v in pairs(_attributes) do copy[k] = v end
        return copy
    end

    -- -----------------------------------------------------------------------
    -- Child management
    -- -----------------------------------------------------------------------
    function inst:FindFirstChild(name)
        for _, c in ipairs(self._children) do
            if c.Name == name then return c end
        end
        return nil
    end

    function inst:FindFirstChildOfClass(cls)
        for _, c in ipairs(self._children) do
            if c.ClassName == cls then return c end
        end
        return nil
    end

    -- FindFirstChildWhichIsA: equivalent to FindFirstChildOfClass for the mock
    -- (no inheritance hierarchy — ClassName equality is sufficient for tests)
    function inst:FindFirstChildWhichIsA(cls)
        for _, c in ipairs(self._children) do
            if c.ClassName == cls then return c end
        end
        return nil
    end

    function inst:GetChildren()
        local copy = {}
        for i, c in ipairs(self._children) do copy[i] = c end
        return copy
    end

    function inst:GetDescendants()
        local result = {}
        local function collect(obj)
            for _, c in ipairs(obj._children) do
                table.insert(result, c)
                collect(c)
            end
        end
        collect(self)
        return result
    end

    function inst:IsA(cls)
        return isA(self.ClassName, cls)
    end

    function inst:Clone()
        return cloneInstance(self)
    end

    function inst:FindFirstAncestorOfClass(cls)
        local node = rawget(self, "_parent")
        while node do
            if node.ClassName == cls then return node end
            node = rawget(node, "_parent")
        end
        return nil
    end

    -- Like Roblox: Destroying fires on the instance and every descendant,
    -- and the whole subtree is unparented.
    function inst:Destroy()
        self.Destroying:_fire()
        for _, child in ipairs(self:GetChildren()) do
            if child.Destroy then child:Destroy() end
        end
        if self._parent then
            local siblings = self._parent._children
            for i, s in ipairs(siblings) do
                if s == self then
                    table.remove(siblings, i)
                    break
                end
            end
        end
        self._parent = nil
        self._children = {}
    end

    -- -----------------------------------------------------------------------
    -- Parent property — automatically registers child
    -- -----------------------------------------------------------------------
    local mt = {
        __newindex = function(t, k, v)
            if k == "Parent" then
                -- Remove from old parent
                if t._parent and t._parent._children then
                    local old = t._parent._children
                    for i, s in ipairs(old) do
                        if s == t then table.remove(old, i); break end
                    end
                end
                rawset(t, "_parent", v)
                if v and v._children then
                    table.insert(v._children, t)
                    local added = rawget(v, "ChildAdded")
                    if added then added:_fire(t) end
                end
            else
                rawset(t, k, v)
            end
        end,
        __index = function(t, k)
            if k == "Parent" then return rawget(t, "_parent") end
            -- A part whose CFrame was never set sits unrotated at its Position.
            -- Specs that check whether code wrote a CFrame use rawget(part, "CFrame").
            if k == "CFrame" and rawget(t, "CFrame") == nil then
                return CFrame.new(rawget(t, "Position"))
            end
            return rawget(t, k)
        end,
    }
    setmetatable(inst, mt)

    -- -----------------------------------------------------------------------
    -- Class-specific properties / signals
    -- -----------------------------------------------------------------------
    if className == "RemoteEvent" then
        local handlers = {}
        inst.OnServerEvent = {
            Connect = function(_self, fn)
                table.insert(handlers, fn)
                return { Disconnect = function() end }
            end,
            _fire = function(_self, ...)
                for _, fn in ipairs(handlers) do fn(...) end
            end,
        }
        inst.FireClient = function(_self, _player, ...) end
        inst.FireAllClients = function(_self, ...) end

    elseif className == "IntValue" then
        rawset(inst, "Value", 0)

    elseif className == "BoolValue" then
        rawset(inst, "Value", false)

    elseif className == "StringValue" then
        rawset(inst, "Value", "")

    elseif className == "Humanoid" then
        rawset(inst, "Health", 100)
        rawset(inst, "MaxHealth", 100)
        rawset(inst, "WalkSpeed", 16)
        rawset(inst, "JumpPower", 50)
        inst.HealthChanged = makeSignal()
        inst.TakeDamage = function(self, amount)
            rawset(self, "Health", math.max(0, rawget(self, "Health") - amount))
            self.HealthChanged:_fire(rawget(self, "Health"))
        end
        inst.MoveTo = function(_self, _) end
        inst.Died = makeSignal()

    elseif className == "Player" then
        inst.CharacterAdded = makeSignal()
        inst.CharacterRemoving = makeSignal()
        rawset(inst, "DisplayName", "")
        -- Roblox account language; specs set "ru-ru" to test the Russian default
        rawset(inst, "LocaleId", "en-us")
        -- Roblox friends check (a web call). Specs set player._friends =
        -- { [userId] = true } or player._friendsError = true; _friendChecks
        -- counts the calls.
        inst.IsFriendsWith = function(self, userId)
            rawset(self, "_friendChecks", (rawget(self, "_friendChecks") or 0) + 1)
            if rawget(self, "_friendsError") then
                error("friends service unavailable")
            end
            local friends = rawget(self, "_friends")
            return friends ~= nil and friends[userId] == true
        end

    elseif className == "ProximityPrompt" then
        local triggerHandlers = {}
        inst.Triggered = {
            Connect = function(_self, fn)
                table.insert(triggerHandlers, fn)
                return { Disconnect = function() end }
            end,
            _fire = function(_self, player)
                for _, fn in ipairs(triggerHandlers) do fn(player) end
            end,
        }

    elseif className == "BindableEvent" then
        local handlers = {}
        inst.Event = {
            Connect = function(_self, fn)
                table.insert(handlers, fn)
                return { Disconnect = function() end }
            end,
        }
        inst.Fire = function(_self, ...)
            for _, fn in ipairs(handlers) do fn(...) end
        end

    elseif className == "BindableFunction" then
        -- Invoke calls the OnInvoke callback the code assigned and returns its results
        inst.Invoke = function(self, ...)
            local callback = rawget(self, "OnInvoke")
            assert(callback, "BindableFunction:Invoke with no OnInvoke")
            return callback(...)
        end

    elseif className == "SelectionBox" then
        rawset(inst, "Color3", Color3.new(0, 1, 0))
        rawset(inst, "LineThickness", 0.05)

    elseif className == "Sound" then
        inst.Play = function(_self) end

    elseif className == "PointLight" then
        rawset(inst, "Brightness", 1)
        rawset(inst, "Range", 10)

    elseif className == "Decal" then
        rawset(inst, "Texture", "")

    elseif className == "WeldConstraint" then
        rawset(inst, "Part0", nil)
        rawset(inst, "Part1", nil)

    elseif className == "Tool" then
        rawset(inst, "RequiresHandle", false)
    end

    -- Touched signal — available on all Part-like instances
    if className == "Part" or className == "WedgePart" or className == "BasePart" then
        local touchHandlers = {}
        inst.Touched = {
            Connect = function(_self, fn)
                table.insert(touchHandlers, fn)
                return { Disconnect = function() end }
            end,
            _fire = function(_self, hitPart)
                for _, fn in ipairs(touchHandlers) do fn(hitPart) end
            end,
        }
        inst.IsA = function(self, cls)
            return cls == "BasePart" or isA(self.ClassName, cls)
        end
    end

    -- Destroying / AncestryChanged signals — available on all instances
    inst.Destroying = makeSignal()
    inst.AncestryChanged = makeSignal()
    inst.ChildAdded = makeSignal() -- fired when a child is parented here

    -- Model: PrimaryPart property, plus size, pivot and scale. Bounds are the
    -- axis-aligned box round the descendant parts (Position ± Size / 2);
    -- rotation is ignored. An empty model measures (0, 0, 0).
    if className == "Model" then
        rawset(inst, "PrimaryPart", nil)

        local function bounds(model)
            local lo, hi
            for _, d in ipairs(model:GetDescendants()) do
                if d:IsA("BasePart") then
                    local half = d.Size * 0.5
                    local a, b = d.Position - half, d.Position + half
                    if lo then
                        lo = Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z))
                        hi = Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z))
                    else
                        lo, hi = a, b
                    end
                end
            end
            if not lo then
                return Vector3.new(0, 0, 0), Vector3.new(0, 0, 0)
            end
            return (lo + hi) * 0.5, hi - lo
        end

        function inst:GetBoundingBox()
            local centre, size = bounds(self)
            return CFrame.new(centre), size
        end

        function inst:GetExtentsSize()
            local _, size = bounds(self)
            return size
        end

        -- The pivot: set by PivotTo, else the PrimaryPart's position, else the
        -- centre of the bounds
        function inst:GetPivot()
            local pivot = rawget(self, "_pivot")
            if pivot then
                return pivot
            end
            local primary = rawget(self, "PrimaryPart")
            if primary then
                return CFrame.new(primary.Position)
            end
            return CFrame.new((bounds(self)))
        end

        -- Moves every part by the pivot's change in position
        function inst:PivotTo(cf)
            local delta = cf.Position - self:GetPivot().Position
            for _, d in ipairs(self:GetDescendants()) do
                if d:IsA("BasePart") then
                    d.Position = d.Position + delta
                end
            end
            rawset(self, "_pivot", cf)
        end

        function inst:GetScale()
            return rawget(self, "_scale") or 1
        end

        -- Scales part sizes and their offsets from the pivot, like Roblox
        function inst:ScaleTo(scale)
            local ratio = scale / self:GetScale()
            local pivot = self:GetPivot().Position
            for _, d in ipairs(self:GetDescendants()) do
                if d:IsA("BasePart") then
                    d.Size = d.Size * ratio
                    d.Position = pivot + (d.Position - pivot) * ratio
                end
            end
            rawset(self, "_scale", scale)
        end
    end

    return inst
end

-- ---------------------------------------------------------------------------
-- game / services
-- ---------------------------------------------------------------------------

local _services = {}

local function makeService(name)
    local svc = { _name = name, ClassName = name, _children = {} }

    function svc:FindFirstChild(n)
        for _, c in ipairs(self._children) do
            if c.Name == n then return c end
        end
        return nil
    end

    function svc:GetChildren()
        local copy = {}
        for i, c in ipairs(self._children) do copy[i] = c end
        return copy
    end

    if name == "Players" then
        svc._playerList = {}
        svc._onPlayerAdded = nil
        svc._onPlayerRemoving = nil
        svc._charMap = {}   -- character model -> player mapping

        function svc:GetPlayers() return self._playerList end

        function svc:GetPlayerFromCharacter(character)
            return self._charMap[character]
        end

        -- Helper used in tests: register a character -> player mapping
        function svc:_registerCharacter(player, character)
            self._charMap[character] = player
        end

        -- Every connected handler runs (like Roblox). Specs fire the signals
        -- with Players._onPlayerAdded(player) / Players._onPlayerRemoving(player).
        local addedHandlers, removingHandlers = {}, {}
        local function dispatch(handlers)
            return function(player)
                for _, fn in ipairs(handlers) do fn(player) end
            end
        end
        svc._onPlayerAdded = dispatch(addedHandlers)
        svc._onPlayerRemoving = dispatch(removingHandlers)
        svc.PlayerAdded = {
            Connect = function(_self, fn)
                table.insert(addedHandlers, fn)
                return { Disconnect = function() end }
            end,
        }
        svc.PlayerRemoving = {
            Connect = function(_self, fn)
                table.insert(removingHandlers, fn)
                return { Disconnect = function() end }
            end,
        }

        function svc:GetPlayerByUserId(userId)
            for _, p in ipairs(self._playerList) do
                if p.UserId == userId then return p end
            end
            return nil
        end

    elseif name == "DataStoreService" then
        local stores = {}
        function svc:GetDataStore(key)
            if not stores[key] then
                local data = {}
                stores[key] = {
                    GetAsync = function(_self, k) return data[k] end,
                    SetAsync = function(_self, k, v) data[k] = v end,
                    UpdateAsync = function(_self, k, fn) data[k] = fn(data[k]) end,
                    _data = data,
                }
            end
            return stores[key]
        end
        svc._stores = stores

    elseif name == "TweenService" then
        local mockTween = { Play = function() end, Completed = { Wait = function() end } }
        function svc:Create(_inst, _info, _props)
            return mockTween
        end

    elseif name == "CollectionService" then
        local tagged = {}   -- tag -> { instance, ... }
        local added = {}    -- tag -> { handler, ... }
        function svc:HasTag(inst, tag)
            for _, other in ipairs(tagged[tag] or {}) do
                if other == inst then return true end
            end
            return false
        end
        -- Like Roblox, tagging twice is a no-op
        function svc:AddTag(inst, tag)
            if svc:HasTag(inst, tag) then return end
            tagged[tag] = tagged[tag] or {}
            table.insert(tagged[tag], inst)
            for _, fn in ipairs(added[tag] or {}) do fn(inst) end
        end
        function svc:RemoveTag(inst, tag)
            for i, other in ipairs(tagged[tag] or {}) do
                if other == inst then
                    table.remove(tagged[tag], i)
                    return
                end
            end
        end
        function svc:GetTagged(tag)
            local copy = {}
            for i, inst in ipairs(tagged[tag] or {}) do copy[i] = inst end
            return copy
        end
        function svc:GetInstanceAddedSignal(tag)
            return {
                Connect = function(_self, fn)
                    added[tag] = added[tag] or {}
                    table.insert(added[tag], fn)
                    return { Disconnect = function() end }
                end,
            }
        end

    elseif name == "PathfindingService" then
        -- Specs choose the outcome: svc._status (default NoPath) and
        -- svc._waypoints (list of { Position = Vector3, Action = … }).
        svc._computeCount = 0
        function svc:CreatePath(params)
            local path = { _params = params, Status = Enum.PathStatus.NoPath, _waypoints = {} }
            function path:ComputeAsync(_from, _to)
                svc._computeCount = svc._computeCount + 1
                self.Status = svc._status or Enum.PathStatus.NoPath
                self._waypoints = svc._waypoints or {}
            end
            function path:GetWaypoints()
                return self._waypoints
            end
            path.Blocked = makeSignal()
            return path
        end

    elseif name == "ReplicatedStorage" then
        -- ReplicatedStorage.Shared is the mock shared folder, so server modules can
        -- require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BuildUtil"))
        function svc:FindFirstChild(n)
            if n == "Shared" then return _G._mockSharedFolder end
            return nil
        end
        function svc:WaitForChild(n)
            return self:FindFirstChild(n)
        end

    elseif name == "Debris" then
        function svc:AddItem(_inst, _lifetime) end

    elseif name == "RunService" then
        svc.Heartbeat = {
            Connect = function(_self, _fn)
                return { Disconnect = function() end }
            end,
        }
    end

    return svc
end

game = setmetatable({}, {
    __index = function(_t, k)
        if k == "GetService" then
            return function(_self, name)
                if not _services[name] then
                    _services[name] = makeService(name)
                end
                return _services[name]
            end
        end
        if k == "BindToClose" then
            return function(_self, _fn) end
        end
        return nil
    end,
})

-- Helper: reset all service singletons between tests
function _G.resetServices()
    _services = {}
end

-- ---------------------------------------------------------------------------
-- workspace
-- ---------------------------------------------------------------------------

workspace = {
    ClassName = "Workspace",
    _children = {},
}

function workspace:FindFirstChild(name)
    for _, c in ipairs(self._children) do
        if c.Name == name then return c end
    end
    return nil
end

function workspace:FindFirstChildOfClass(cls)
    for _, c in ipairs(self._children) do
        if c.ClassName == cls then return c end
    end
    return nil
end

function workspace:GetChildren()
    local copy = {}
    for i, c in ipairs(self._children) do copy[i] = c end
    return copy
end

function workspace:GetDescendants()
    local result = {}
    local function collect(obj)
        for _, c in ipairs(obj._children) do
            table.insert(result, c)
            if c._children then collect(c) end
        end
    end
    collect(self)
    return result
end

-- GetPartBoundsInRadius — returns all Part/WedgePart descendants within radius studs.
-- Filter params are intentionally ignored; tests control workspace content directly.
function workspace:GetPartBoundsInRadius(center, radius, _params)
    local result = {}
    local function collect(obj)
        if not obj._children then
            return
        end
        for _, c in ipairs(obj._children) do
            if (c.ClassName == "Part" or c.ClassName == "WedgePart") and c.Position then
                local dx = c.Position.X - center.X
                local dy = c.Position.Y - center.Y
                local dz = c.Position.Z - center.Z
                if dx * dx + dy * dy + dz * dz <= radius * radius then
                    table.insert(result, c)
                end
            end
            collect(c)
        end
    end
    collect(self)
    return result
end

-- Raycast — returns whatever the test put in workspace._raycastResult
-- ({ Instance = part, Position = … }) or nil for a miss.
function workspace:Raycast(_origin, _direction, _params)
    return self._raycastResult
end

-- Workspace attributes (e.g. SeasonalTheme, read by client scripts)
workspace._attributes = {}
function workspace:SetAttribute(key, value)
    self._attributes[key] = value
end
function workspace:GetAttribute(key)
    return self._attributes[key]
end

function _G.resetWorkspace()
    workspace._children = {}
    workspace._raycastResult = nil
    workspace._attributes = {}
end

-- ---------------------------------------------------------------------------
-- task — synchronous no-ops for deterministic tests
-- ---------------------------------------------------------------------------

task = {
    wait  = function(_) end,
    -- spawn is a NO-OP: prevents while-alive AI loops from running synchronously
    spawn = function() end,
    delay = function(_, fn, ...) if fn then fn(...) end end,
}

-- tick() — Roblox global for timestamps.
-- Use os.time() (Unix epoch seconds, ~1.7 × 10⁹) rather than os.clock()
-- (CPU seconds, typically < 1).  This matches Roblox's tick() semantics:
-- a large baseline value means "first-ever swing / first-ever hit" cooldown
-- checks always pass when no prior stamp is recorded.
tick = os.time

-- ---------------------------------------------------------------------------
-- script — mock for modules that reference script.Parent at load time
-- ---------------------------------------------------------------------------

script = {
    ClassName = "ModuleScript",
    Name      = "MockScript",
    _children = {},
    _parent   = nil,
}

function script:FindFirstChild(name)
    for _, c in ipairs(self._children) do
        if c.Name == name then return c end
    end
    return nil
end

-- Provide a mock Parent for RemoteEvents.lua (needs script.Parent = Shared folder)
local _sharedFolder = {
    ClassName = "Folder",
    Name      = "Shared",
    _children = {},
}

function _sharedFolder:FindFirstChild(name)
    for _, c in ipairs(self._children) do
        if c.Name == name then return c end
    end
    return nil
end

script.Parent = _sharedFolder
_G._mockSharedFolder = _sharedFolder

-- ---------------------------------------------------------------------------
-- Sibling-module requires: `require(script.Parent.ToolUtil)`
-- Indexing an unknown name on the mock script.Parent returns a module
-- reference; the require shim below loads the matching source file.
-- ---------------------------------------------------------------------------

local MODULE_SEARCH_ROOTS = { "src/server/modules/", "src/shared/" }

local function fileExists(path)
    local f = io.open(path, "r")
    if f then f:close() return true end
    return false
end

-- Shared:WaitForChild("X") — a created child (e.g. the Events folder) or a
-- sibling-module reference resolved by the __index below
function _sharedFolder:WaitForChild(name)
    return self:FindFirstChild(name) or self[name]
end

setmetatable(_sharedFolder, {
    __index = function(_t, name)
        if type(name) ~= "string" then return nil end
        for _, root in ipairs(MODULE_SEARCH_ROOTS) do
            if fileExists(root .. name .. ".lua") then
                return { _modulePath = (root .. name):gsub("/", ".") }
            end
        end
        return nil
    end,
})

local _luaRequire = require
require = function(target)
    if type(target) == "table" and target._modulePath then
        return _luaRequire(target._modulePath)
    end
    return _luaRequire(target)
end

-- Roblox `typeof` — mock instances are plain tables
typeof = function(v)
    if type(v) == "table" and v.ClassName then return "Instance" end
    if type(v) == "table" and getmetatable(v) == Vector3 then return "Vector3" end
    return type(v)
end

-- ---------------------------------------------------------------------------
-- Roblox globals not yet covered
-- ---------------------------------------------------------------------------

warn = function(...) end   -- suppress Roblox warnings in tests

-- TweenInfo constructor stub
TweenInfo = {}
function TweenInfo.new(...)
    return {}
end

-- UDim2 constructor stub (used by SurfaceGui TextLabel sizes)
UDim2 = {}
function UDim2.new(sx, ox, sy, oy)
    return { X = { Scale = sx or 0, Offset = ox or 0 }, Y = { Scale = sy or 0, Offset = oy or 0 } }
end

-- Particle value types (ParticleEmitter Color / Size / Lifetime): plain tables
ColorSequence = {}
function ColorSequence.new(...)
    return { _args = { ... } }
end
NumberSequence = {}
function NumberSequence.new(...)
    return { _args = { ... } }
end
NumberSequenceKeypoint = {}
function NumberSequenceKeypoint.new(time, value)
    return { Time = time, Value = value }
end
Vector2 = {}
function Vector2.new(x, y)
    return { X = x or 0, Y = y or 0 }
end
NumberRange = {}
function NumberRange.new(min, max)
    return { Min = min, Max = max or min }
end

-- math.huge, math.rad, math.sqrt — already standard Lua
-- os.clock, os.time — already standard Lua
-- ipairs, pairs, type, tostring, table, string — all standard Lua

-- OverlapParams — used by workspace:GetPartBoundsInRadius in production code
OverlapParams = { new = function()
    return { FilterDescendantsInstances = {}, FilterType = "" }
end }

-- RaycastParams — used by server-side weapon raycast in ChestSystem
RaycastParams = { new = function()
    return { FilterDescendantsInstances = {}, FilterType = "" }
end }

-- Random — Roblox seeded RNG class (used by RestaurantBuilder tree scatter)
Random = {}
Random.__index = Random
function Random.new(_seed)
    return setmetatable({}, Random)
end
function Random:NextNumber(min, max)
    return (min or 0) + math.random() * ((max or 1) - (min or 0))
end
function Random:NextInteger(min, max)
    return math.random(min or 0, max or 1)
end

-- table.clone — Roblox extension; polyfill for LuaJIT / Lua 5.1
if not table.clone then
    table.clone = function(t)
        local copy = {}
        for k, v in pairs(t) do copy[k] = v end
        return copy
    end
end
