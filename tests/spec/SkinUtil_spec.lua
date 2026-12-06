-- SkinUtil_spec.lua
-- Mock tests for SkinUtil.lua: a creature wears the model named after its
-- kind in ServerStorage.CreatureSkins, cleaned of code and joints, fitted to
-- the block model, welded on and never in the way of hits.

local function loadConfig()
    package.loaded["src.server.modules.Config"] = nil
    return require("src.server.modules.Config")
end

local function loadSkinUtil()
    package.loaded["src.server.modules.SkinUtil"] = nil
    return require("src.server.modules.SkinUtil")
end

local function makePart(name, size, position, parent)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Position = position
    part.Parent = parent
    return part
end

-- A block creature like EnemyAI's: Torso and Head, 4 studs tall (y 0..4)
local function makeCreature()
    local model = Instance.new("Model")
    model.Name = "Growler"
    local torso = makePart("Torso", Vector3.new(4, 2, 6), Vector3.new(0, 1, 0), model)
    makePart("Head", Vector3.new(2, 2, 2), Vector3.new(0, 3, -3), model)
    model.PrimaryPart = torso
    model.Parent = workspace
    return model, torso
end

-- A skin template 2 studs tall (y 10..12) with the junk free models carry
local function makeSkin(name)
    local skin = Instance.new("Model")
    skin.Name = name
    local body = makePart("Body", Vector3.new(2, 1, 3), Vector3.new(0, 10.5, 0), skin)
    body.Anchored = true
    makePart("Ears", Vector3.new(1, 1, 1), Vector3.new(0, 11.5, -1), skin)
    local script = Instance.new("Script")
    script.Name = "Loader"
    script.Parent = body
    local humanoid = Instance.new("Humanoid")
    humanoid.Parent = skin
    local weld = Instance.new("Weld")
    weld.Parent = body
    return skin
end

-- Puts models into ServerStorage.CreatureSkins
local function storeSkins(...)
    local folder = Instance.new("Folder")
    folder.Name = "CreatureSkins"
    folder.Parent = game:GetService("ServerStorage")
    for _, skin in ipairs({ ... }) do
        skin.Parent = folder
    end
    return folder
end

local function blockParts(model)
    local parts = {}
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BasePart") then
            table.insert(parts, child)
        end
    end
    return parts
end

local function countClass(root, className)
    local n = 0
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA(className) then
            n = n + 1
        end
    end
    return n
end

describe("SkinUtil.apply", function()
    before_each(function()
        resetServices()
        resetWorkspace()
    end)

    it("keeps the block look when there is no CreatureSkins folder", function()
        local SkinUtil = loadSkinUtil()
        local model, torso = makeCreature()

        assert.is_false(SkinUtil.apply(loadConfig(), model, torso, "wolf"))
        assert.is_nil(model:FindFirstChild("Skin"))
        assert.equals(0, torso.Transparency)
    end)

    it("keeps the block look when no skin is named after the kind", function()
        local SkinUtil = loadSkinUtil()
        storeSkins(makeSkin("bear"))
        local model, torso = makeCreature()

        assert.is_false(SkinUtil.apply(loadConfig(), model, torso, "wolf"))
        assert.is_nil(model:FindFirstChild("Skin"))
    end)

    it("dresses the creature in a clean copy of its skin", function()
        local SkinUtil = loadSkinUtil()
        local template = makeSkin("wolf")
        storeSkins(template)
        local model, torso = makeCreature()

        assert.is_true(SkinUtil.apply(loadConfig(), model, torso, "wolf"))

        local skin = model:FindFirstChild("Skin")
        assert.not_nil(skin)
        assert.equals(0, countClass(skin, "LuaSourceContainer"), "no code may reach Workspace")
        assert.equals(0, countClass(skin, "Humanoid"), "a second Humanoid would confuse every lookup")
        assert.equals(0, countClass(skin, "JointInstance"), "the skin's own joints are replaced by welds")
        assert.equals(1, countClass(template, "LuaSourceContainer"), "the template itself is left as it was")
    end)

    it("welds every skin part to the torso, weightless and out of the way", function()
        local SkinUtil = loadSkinUtil()
        storeSkins(makeSkin("wolf"))
        local model, torso = makeCreature()
        SkinUtil.apply(loadConfig(), model, torso, "wolf")

        local skinParts = 0
        for _, part in ipairs(model:FindFirstChild("Skin"):GetDescendants()) do
            if part:IsA("BasePart") then
                skinParts = skinParts + 1
                assert.is_false(part.Anchored)
                assert.is_false(part.CanCollide)
                assert.is_false(part.CanQuery, "skins must not block line of sight or soak up hits")
                assert.is_false(part.CanTouch)
                assert.is_true(part.Massless)
                local weld = part:FindFirstChildOfClass("WeldConstraint")
                assert.not_nil(weld, part.Name .. " is not welded")
                assert.equals(torso, weld.Part0)
                assert.equals(part, weld.Part1)
            end
        end
        assert.equals(2, skinParts)
    end)

    it("hides the block parts but keeps them as hitboxes", function()
        local SkinUtil = loadSkinUtil()
        storeSkins(makeSkin("wolf"))
        local model, torso = makeCreature()
        SkinUtil.apply(loadConfig(), model, torso, "wolf")

        for _, part in ipairs(blockParts(model)) do
            assert.equals(1, part.Transparency, part.Name .. " should be hidden")
            assert.is_not_false(part.CanQuery, part.Name .. " must still be hit by the bat and guns")
        end
    end)

    it("sizes the skin to the block model's height", function()
        local SkinUtil = loadSkinUtil()
        storeSkins(makeSkin("wolf"))
        local model, torso = makeCreature()
        SkinUtil.apply(loadConfig(), model, torso, "wolf")

        -- blocks are 4 studs tall, the skin 2
        local skin = model:FindFirstChild("Skin")
        assert.equals(2, skin:GetScale())
        assert.equals(4, skin:GetExtentsSize().Y)
    end)

    it("stands the skin on the block model's feet, raised by its lift", function()
        local SkinUtil = loadSkinUtil()
        local Config = loadConfig()
        storeSkins(makeSkin("wolf"))
        local model, torso = makeCreature()
        Config.CREATURE_SKINS = { wolf = { lift = 0.5 } }
        SkinUtil.apply(Config, model, torso, "wolf")

        -- the blocks' bottom centre is (0, 0, -0.5): the head sticks out in front
        local centre, size = model:FindFirstChild("Skin"):GetBoundingBox()
        local bottom = centre.Position - Vector3.new(0, size.Y / 2, 0)
        assert.near(0, bottom.X, 1e-6)
        assert.near(0.5, bottom.Y, 1e-6)
        assert.near(-0.5, bottom.Z, 1e-6)
    end)

    it("measures a tilted skin along world Y, not along its pivot", function()
        local SkinUtil = loadSkinUtil()
        -- A 2 x 6 x 1 board lying on its back: its long side runs along world
        -- Z, so it stands 1 stud tall although its own Y size is 6
        local skin = Instance.new("Model")
        skin.Name = "wolf"
        local board = makePart("Board", Vector3.new(2, 6, 1), Vector3.new(0, 10, 0), skin)
        local lying = CFrame.new(board.Position)
        lying.UpVector = Vector3.new(0, 0, 1)
        lying.LookVector = Vector3.new(0, 1, 0)
        board.CFrame = lying
        storeSkins(skin)
        local model, torso = makeCreature()

        assert.is_true(SkinUtil.apply(loadConfig(), model, torso, "wolf"))

        local worn = model:FindFirstChild("Skin")
        assert.equals(4, worn:GetScale(), "1 stud tall, fitted to the 4-stud blocks")
        -- now 4 studs tall (half height 2), so its centre sits 2 above the feet
        assert.near(2, worn:FindFirstChild("Board").Position.Y, 1e-6)
    end)

    it("multiplies the fit by the kind's scale tweak", function()
        local SkinUtil = loadSkinUtil()
        local Config = loadConfig()
        storeSkins(makeSkin("wolf"))
        local model, torso = makeCreature()
        Config.CREATURE_SKINS = { wolf = { scale = 1.5 } }
        SkinUtil.apply(Config, model, torso, "wolf")

        assert.equals(3, model:FindFirstChild("Skin"):GetScale())
    end)

    it("refuses a skin with no parts and keeps the block look", function()
        local SkinUtil = loadSkinUtil()
        local empty = Instance.new("Model")
        empty.Name = "wolf"
        local script = Instance.new("Script")
        script.Parent = empty
        storeSkins(empty)
        local model, torso = makeCreature()

        assert.is_false(SkinUtil.apply(loadConfig(), model, torso, "wolf"))
        assert.is_nil(model:FindFirstChild("Skin"))
        assert.equals(0, torso.Transparency)
    end)

    it("ignores something named after the kind that is not a Model", function()
        local SkinUtil = loadSkinUtil()
        local folder = storeSkins()
        makePart("wolf", Vector3.new(1, 1, 1), Vector3.new(0, 0, 0), folder)
        local model, torso = makeCreature()

        assert.is_false(SkinUtil.apply(loadConfig(), model, torso, "wolf"))
        assert.is_nil(model:FindFirstChild("Skin"))
    end)
end)
