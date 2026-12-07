-- ToolIcons_spec.lua
-- Every tool in the hotbar shows a picture (Tool.TextureId): food uses its
-- Config texture, which is also the decal on top of food in the world; the
-- bat, guns and carpet use Config.TOOL_ICONS. The ids are Roblox Image
-- assets checked on 2026-12-07 (see the hotbar-icons design doc).

local function loadConfig()
    package.loaded["src.server.modules.Config"] = nil
    return require("src.server.modules.Config")
end

local function loadToolUtil()
    package.loaded["src.server.modules.ToolUtil"] = nil
    return require("src.server.modules.ToolUtil")
end

local ICON = "^rbxassetid://%d+$"

local function countPlain(source, text)
    local n, at = 0, 1
    while true do
        local s, e = source:find(text, at, true)
        if not s then
            return n
        end
        n, at = n + 1, e + 1
    end
end

-- True when a source file gives a picture to every Tool it makes: at least
-- one `.TextureId =` per `Instance.new("Tool")`. It can't see a Tool cloned
-- from a template or one inside an .rbxmx model; neither exists today
local function picturesEveryTool(source)
    return countPlain(source, ".TextureId =") >= countPlain(source, 'Instance.new("Tool")')
end
-- sideTexture is optional; when present it must be a picture of its own
local function sidePictureOk(ft)
    local side = ft.sideTexture
    return side == nil or (side:match(ICON) ~= nil and side ~= ft.texture)
end
local GEAR = { "Bat", "Pistol", "Rifle", "Carpet" }

describe("Tool icons", function()
    it("every food has a picture of its own", function()
        for _, ft in ipairs(loadConfig().FOOD_TYPES) do
            assert.is_string(ft.texture, ft.name)
            assert.is_truthy(ft.texture:match(ICON), ft.name .. ": " .. ft.texture)
            assert.is_true(sidePictureOk(ft), ft.name .. " squashes its picture onto a side face")
        end
    end)

    it("a food may have a side picture of its own, but not its icon squashed onto the sides", function()
        local icon = "rbxassetid://1"
        assert.is_true(sidePictureOk({ texture = icon }))
        assert.is_true(sidePictureOk({ texture = icon, sideTexture = "rbxassetid://2" }))
        assert.is_false(sidePictureOk({ texture = icon, sideTexture = icon }))
        assert.is_false(sidePictureOk({ texture = icon, sideTexture = "not an id" }))
    end)

    it("the bat, guns and carpet have pictures", function()
        local icons = loadConfig().TOOL_ICONS
        assert.is_table(icons)
        for _, name in ipairs(GEAR) do
            assert.is_string(icons[name], name)
            assert.is_truthy(icons[name]:match(ICON), name .. ": " .. icons[name])
        end
    end)

    it("no two items share a picture", function()
        local Config = loadConfig()
        local seen, count = {}, 0
        local function add(who, id)
            assert.is_nil(seen[id], who .. " shares " .. tostring(id) .. " with " .. tostring(seen[id]))
            seen[id] = who
            count = count + 1
        end
        for _, ft in ipairs(Config.FOOD_TYPES) do
            add(ft.name, ft.texture)
        end
        for _, name in ipairs(GEAR) do
            add(name, Config.TOOL_ICONS[name])
        end
        assert.equals(#Config.FOOD_TYPES + #GEAR, count)
    end)

    -- Every food tool (table pickups, drops, presents, the multiplier and
    -- saved inventory) is built by makeFoodTool
    it("a food tool shows its food's picture", function()
        local Config = loadConfig()
        local ToolUtil = loadToolUtil()
        for _, ft in ipairs(Config.FOOD_TYPES) do
            assert.equals(ft.texture, ToolUtil.makeFoodTool(ft).TextureId, ft.name)
        end
    end)

    -- A slot with a picture hides the tool's name, so hovering shows the
    -- ToolTip instead, in the reader's language (TipKey)
    it("a food tool names its food when hovered", function()
        local Config = loadConfig()
        local ToolUtil = loadToolUtil()
        for _, ft in ipairs(Config.FOOD_TYPES) do
            local tool = ToolUtil.makeFoodTool(ft)
            assert.equals("food." .. ft.name, tool:GetAttribute("TipKey"), ft.name)
            assert.equals(tool.Name, tool.ToolTip, ft.name)
        end
    end)

    -- A tool added later must come with a picture too
    it("every file that makes a Tool gives it a picture", function()
        local pipe = assert(io.popen('find src -name "*.lua"'))
        local makers, missing = 0, {}
        for path in pipe:lines() do
            local file = assert(io.open(path, "rb"))
            local source = file:read("*a")
            file:close()
            if source:find('Instance.new("Tool")', 1, true) then
                makers = makers + 1
                if not picturesEveryTool(source) then
                    table.insert(missing, path)
                end
            end
        end
        pipe:close()
        assert.is_true(makers >= 4, "found only " .. makers .. " files that make tools")
        assert.same({}, missing)
    end)

    -- ChestSystem already makes two guns: a third one without a picture
    -- must not hide behind the other two
    it("counts the tools in a file, so a second tool without a picture is caught", function()
        local two = table.concat({
            'local a = Instance.new("Tool")',
            'a.TextureId = "rbxassetid://1"',
            'local b = Instance.new("Tool")',
        }, "\n")
        assert.is_false(picturesEveryTool(two))
        local both = two .. '\nb.TextureId = "rbxassetid://2"'
        assert.is_true(picturesEveryTool(both))
    end)
end)
