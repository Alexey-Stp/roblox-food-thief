-- WorldModels_spec.lua
-- Guards the imported models in src/world (Rojo syncs them into Workspace,
-- so every Script inside them runs on the live game server).
--
-- Free models often hide a "loader": a script disguised as a weld, texture
-- or lighting helper that require()s a module by an asset id stored in a
-- value object. Whoever owns that asset can then run any code on the game's
-- servers. Three such loaders were removed from these models; these tests
-- keep them, and anything shaped like them, from coming back.

local WORLD_DIR = "src/world"

local function listModels()
    local files = {}
    local pipe = io.popen('ls "' .. WORLD_DIR .. '"/*.rbxmx 2>/dev/null')
    if pipe then
        for path in pipe:lines() do
            table.insert(files, path)
        end
        pipe:close()
    end
    return files
end

local function readFile(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end

local function unescape(s)
    return (s:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&"))
end

-- { name, class, source } for every script in the model file
local function scriptsIn(text)
    local found = {}
    for class, props in text:gmatch('<Item class="(%a*Script)" referent="[^"]+">%s*<Properties>(.-)</Properties>') do
        local name = props:match('<string name="Name">([^<]*)</string>') or "?"
        local source = props:match('<ProtectedString name="Source">(.-)</ProtectedString>') or ""
        source = source:gsub("^<!%[CDATA%[", ""):gsub("%]%]>$", "")
        table.insert(found, { name = name, class = class, source = unescape(source) })
    end
    return found
end

-- Each rule: a Lua pattern and why it has no place in a world model script
local FORBIDDEN = {
    { "require%s*%(%s*%d", "require() of an asset id loads code from outside the game" },
    { "require%s*%([^\n]*%.Value", "require() of a value object's id loads code from outside the game" },
    { "require%s*%(%s*tonumber", "require() of a computed id loads code from outside the game" },
    { "GetProductInfo", "reads asset descriptions, used to hide the id of the loaded code" },
    { "getfenv", "environment tampering" },
    { "setfenv", "environment tampering" },
    { "loadstring", "runs code built from a string" },
    { "ClearOutput", "wipes the output log to hide what ran" },
}

describe("imported world models", function()
    local models = listModels()

    it("are found", function()
        assert.is_true(#models > 0, "no .rbxmx files in " .. WORLD_DIR)
    end)

    it("contain no script that loads or hides outside code", function()
        local problems = {}
        for _, path in ipairs(models) do
            for _, script in ipairs(scriptsIn(readFile(path))) do
                for _, rule in ipairs(FORBIDDEN) do
                    if script.source:find(rule[1]) then
                        table.insert(
                            problems,
                            ("%s: %s %q: %s"):format(path, script.class, script.name, rule[2])
                        )
                    end
                end
            end
        end
        assert.are.same({}, problems)
    end)

    it("contain no script that hurts or kills players", function()
        local problems = {}
        for _, path in ipairs(models) do
            for _, script in ipairs(scriptsIn(readFile(path))) do
                if script.source:find("TakeDamage") or script.source:find("Health%s*=%s*0") then
                    table.insert(problems, ("%s: %s %q"):format(path, script.class, script.name))
                end
            end
        end
        assert.are.same({}, problems)
    end)

    it("hold no NumberPose values (used to hide the id of loaded code)", function()
        local problems = {}
        for _, path in ipairs(models) do
            if readFile(path):find('<Item class="NumberPose"', 1, true) then
                table.insert(problems, path)
            end
        end
        assert.are.same({}, problems)
    end)
end)

-- Creature skins (src/assets → ServerStorage, cloned into Workspace by
-- SkinUtil) and textures (src/materials → MaterialService) are cosmetic:
-- they hold no code at all. SkinUtil strips code from every clone too, but a
-- skin file with a script in it is a free model that wasn't cleaned.
local ASSET_DIRS = { "src/assets", "src/materials" }

local function listAssets()
    local files = {}
    for _, dir in ipairs(ASSET_DIRS) do
        local pipe = io.popen('find "' .. dir .. '" -name "*.rbxmx" 2>/dev/null')
        if pipe then
            for path in pipe:lines() do
                table.insert(files, path)
            end
            pipe:close()
        end
    end
    return files
end

describe("cosmetic asset files", function()
    it("the script finder sees every kind of script", function()
        local sample = '<Item class="ModuleScript" referent="RBX1"><Properties>'
            .. '<string name="Name">Weld</string><ProtectedString name="Source"></ProtectedString>'
            .. "</Properties></Item>"
        assert.equals(1, #scriptsIn(sample))
    end)

    it("contain no scripts at all", function()
        local problems = {}
        for _, path in ipairs(listAssets()) do
            for _, script in ipairs(scriptsIn(readFile(path))) do
                table.insert(problems, ("%s: %s %q (delete it before saving)"):format(path, script.class, script.name))
            end
        end
        assert.are.same({}, problems)
    end)
end)
