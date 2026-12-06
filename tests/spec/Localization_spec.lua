-- Localization_spec.lua
-- Guard rails for the English / Russian text:
--   • every literal Strings key or story path used in src/ exists, so no
--     player ever sees a raw key such as "notify.sold"
--   • StringsEn and StringsRu have the same keys in the same order, the same
--     {param} names, the right number of plural forms, and {@key} references
--     that resolve

local StringsEn = require("src.shared.StringsEn")
local StringsRu = require("src.shared.StringsRu")
local Locale = require("src.shared.Locale")

-- The string table of each language
local TEXT = { en = StringsEn, ru = StringsRu }

-- Key namespaces (the part before the first dot)
local NAMESPACES = {
    notify = true, prompt = true, label = true, hud = true, quest = true, letters = true,
    mystery = true, clock = true, fridge = true, carpet = true, settings = true, tool = true,
    food = true, creature = true, npc = true, ui = true, lift = true, story = true,
}

-- Files whose string literals are text, not keys
local SKIP = {
    ["src/shared/StringsEn.lua"] = true,
    ["src/shared/StringsRu.lua"] = true,
    ["src/shared/StoryContent.lua"] = true,
    ["src/shared/StoryContentRu.lua"] = true,
}

local function sourceFiles()
    local files = {}
    local pipe = assert(io.popen('find src -name "*.lua"'))
    for path in pipe:lines() do
        path = path:gsub("\\", "/")
        if not SKIP[path] then
            table.insert(files, path)
        end
    end
    pipe:close()
    assert.is_true(#files > 20, "found the source files")
    return files
end

local function readFile(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

-- Every "namespace.something" literal; one ending in "." or "_" is the start
-- of a key built from an id ("food." .. name) and is skipped
local function keyLiterals(text)
    local keys = {}
    for literal in text:gmatch('"(@?[%a_]+%.[^"\n]*)"') do
        local key = literal:gsub("^@", "")
        local namespace = key:match("^([%a_]+)%.")
        local last = key:sub(-1)
        if NAMESPACES[namespace] and last ~= "." and last ~= "_" and not key:find("..", 1, true) then
            table.insert(keys, key)
        end
    end
    return keys
end

-- {name} and {name|…} params of a template (not {@key} references)
local function params(template)
    local names = {}
    for inner in template:gmatch("{([^{}]*)}") do
        local name = inner:match("^([%w_]+)$") or inner:match("^([%w_]+)|")
        if name then
            names[name] = true
        end
    end
    return names
end

local function references(template)
    local refs = {}
    for key in template:gmatch("{@([^{}]*)}") do
        table.insert(refs, key)
    end
    return refs
end

local PLURAL_FORMS = { en = 2, ru = 3 }

describe("Localization", function()
    describe("keys used in src/", function()
        it("all exist in the string tables or the story", function()
            local missing = {}
            local checked = 0
            for _, path in ipairs(sourceFiles()) do
                for _, key in ipairs(keyLiterals(readFile(path))) do
                    checked = checked + 1
                    if not Locale.has(key) then
                        table.insert(missing, path .. ": " .. key)
                    end
                end
            end
            assert.is_true(checked > 100, "scanned the key literals (" .. checked .. ")")
            assert.same({}, missing)
        end)

        -- "@" .. key and = "@key" outside Locale.lua, which defines ref
        it("builds @ references with Locale.ref, never by hand", function()
            local found = {}
            for _, path in ipairs(sourceFiles()) do
                if path ~= "src/shared/Locale.lua" then
                    local text = readFile(path)
                    for _, pattern in ipairs({ '("@[^"\n]*"%s*%.%.)', '(=%s*"@[^"\n]*")' }) do
                        for site in text:gmatch(pattern) do
                            table.insert(found, path .. ": " .. site)
                        end
                    end
                end
            end
            assert.same({}, found)
        end)

        it("finds a missing key (the scan itself works)", function()
            local keys = keyLiterals('notify(player, "notify.no_such_key") x("food.") y("story.MYSTERY.clues.")')
            assert.same({ "notify.no_such_key" }, keys)
            assert.is_false(Locale.has(keys[1]))
        end)
    end)

    describe("StringsEn.lua and StringsRu.lua", function()
        -- The ["key"] entries of a string file, in file order
        local function keysInOrder(path)
            local keys = {}
            for key in readFile(path):gmatch('\n\t%["([^"]+)"%] =') do
                table.insert(keys, key)
            end
            return keys
        end

        it("give every key non-empty text in both languages", function()
            local count = 0
            for key, en in pairs(StringsEn) do
                count = count + 1
                assert.is_true(type(en) == "string" and #en > 0, key .. " has no English text")
                local ru = StringsRu[key]
                assert.is_true(type(ru) == "string" and #ru > 0, key .. " is missing from StringsRu.lua")
            end
            assert.is_true(count > 100, "read the English strings (" .. count .. ")")
        end)

        it("have no Russian key that English lacks", function()
            for key in pairs(StringsRu) do
                assert.is_string(StringsEn[key], key .. " is in StringsRu.lua but not StringsEn.lua")
            end
        end)

        it("list the keys in the same order, so the files read side by side", function()
            local en = keysInOrder("src/shared/StringsEn.lua")
            assert.is_true(#en > 100, "found the English keys")
            assert.same(en, keysInOrder("src/shared/StringsRu.lua"))
        end)

        it("use the same {params} in both languages", function()
            for key, en in pairs(StringsEn) do
                assert.same(params(en), params(StringsRu[key] or ""), key)
            end
        end)

        it("give English 2 plural forms and Russian 3", function()
            for lang, count in pairs(PLURAL_FORMS) do
                for key, text in pairs(TEXT[lang]) do
                    for forms in text:gmatch("{[%w_]+|([^{}]*)}") do
                        local n = select(2, forms:gsub("|", "|")) + 1
                        assert.equals(count, n, ("%s (%s): %s"):format(key, lang, forms))
                    end
                end
            end
        end)

        it("only reference keys that exist", function()
            for lang, strings in pairs(TEXT) do
                for key, text in pairs(strings) do
                    for _, ref in ipairs(references(text)) do
                        assert.is_true(Locale.has(ref), ("%s (%s) references %s"):format(key, lang, ref))
                    end
                end
            end
        end)

        -- The params of a template and of every template it references
        local function allParams(template, into, depth)
            into = into or {}
            for name in pairs(params(template)) do
                into[name] = true
            end
            for _, ref in ipairs(references(template)) do
                local text = Locale.lookup("en", ref)
                if text and (depth or 0) < 4 then
                    allParams(text, into, (depth or 0) + 1)
                end
            end
            return into
        end

        it("format every template without leaving a placeholder", function()
            for key, en in pairs(StringsEn) do
                local sample = {}
                for name in pairs(allParams(en)) do
                    sample[name] = 3
                end
                for _, lang in ipairs(Locale.LANGUAGES) do
                    local text = Locale.t(lang, key, sample)
                    assert.is_nil(text:find("{", 1, true), ("%s (%s): %s"):format(key, lang, text))
                end
            end
        end)
    end)
end)
