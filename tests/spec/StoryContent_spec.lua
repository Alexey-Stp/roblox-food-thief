-- StoryContent_spec.lua
-- Data checks for the story: ids are unique and saved forever, every trigger
-- kind is handled, every letter has a home, every dialogue key exists.

local function load()
    package.loaded["src.shared.StoryContent"] = nil
    return require("src.shared.StoryContent")
end

describe("StoryContent", function()
    it("names the child and Pip", function()
        local S = load()
        assert.is_string(S.CHILD_NAME)
        assert.is_true(#S.CHILD_NAME > 0)
        assert.is_string(S.PIP_NAME)
    end)

    describe("quests", function()
        it("has unique step ids that fit in a save (<= 64 chars, no ':')", function()
            local seen = {}
            for _, step in ipairs(load().QUESTS) do
                assert.is_string(step.id)
                assert.is_nil(seen[step.id], "duplicate quest id " .. step.id)
                assert.is_true(#step.id <= 64, step.id)
                assert.is_nil(string.find(step.id, ":", 1, true), "':' is reserved for unique progress flags")
                seen[step.id] = true
            end
        end)

        it("keeps world flags in the kind:id shape, apart from step and progress flags", function()
            local S = load()
            for name, flag in pairs(S.FLAGS) do
                local kind = string.match(flag, "^(%a+):[%w_]+$")
                assert.truthy(kind, name .. " should look like kind:id")
                assert.is_true(S.TRIGGER_KINDS[kind], name .. ": unknown kind " .. tostring(kind))
            end
            -- Unique progress is saved as "stepId:id": a step named like a
            -- kind could collide with a world flag
            for _, step in ipairs(S.QUESTS) do
                assert.is_nil(S.TRIGGER_KINDS[step.id], step.id .. " is also a trigger kind")
            end
        end)

        it("gives every step a title, text and a known trigger kind", function()
            local S = load()
            for _, step in ipairs(S.QUESTS) do
                assert.is_string(step.title, step.id)
                assert.is_string(step.text, step.id)
                assert.is_table(step.trigger, step.id)
                assert.is_true(S.TRIGGER_KINDS[step.trigger.kind] == true, step.id .. ": " .. tostring(step.trigger.kind))
                if step.trigger.count ~= nil then
                    assert.is_true(step.trigger.count >= 1, step.id)
                end
            end
        end)

        it("only asks for unique counting with a count", function()
            for _, step in ipairs(load().QUESTS) do
                if step.trigger.unique then
                    assert.is_number(step.trigger.count, step.id)
                end
            end
        end)

        it("points completeDialogue at an existing dialogue", function()
            local S = load()
            for _, step in ipairs(S.QUESTS) do
                if step.completeDialogue then
                    assert.not_nil(S.DIALOGUE[step.completeDialogue], step.id)
                end
            end
        end)

        it("gives every step a short tip for the messengers", function()
            for _, step in ipairs(load().QUESTS) do
                assert.is_string(step.tip, step.id)
                assert.is_true(#step.tip > 0, step.id)
            end
        end)

        it("never uses a mystery flag prefix as a step id", function()
            package.loaded["src.shared.MysteryRules"] = nil
            local MysteryRules = require("src.shared.MysteryRules")
            for _, step in ipairs(load().QUESTS) do
                for _, prefix in ipairs(MysteryRules.FLAG_PREFIXES) do
                    assert.not_equals(prefix, step.id)
                end
            end
        end)

        it("only fires quest events of a kind the quests know", function()
            -- A typo in a call site would silently stop a step from ever completing
            local kinds = load().TRIGGER_KINDS
            -- The kind's position in each call, whatever the arguments are named
            local calls = {
                questEvent = '^%(%s*[^,]+,%s*[^,]+,%s*"([%w_]+)"', -- (remoteEvents, player, "kind", ...)
                handleEvent = '^%(%s*[^,]+,%s*"([%w_]+)"', -- (player, "kind", ...)
            }
            -- QuestSystem relays the QuestEvent bus: those kinds were checked where they were fired
            local RELAY = "QuestSystem.lua: handleEvent(player, kind, id)"
            local seen = 0
            local pipe = assert(io.popen('find src -name "*.lua"'))
            for path in pipe:lines() do
                local file = assert(io.open(path, "rb"))
                local text = file:read("*a")
                file:close()
                for name, kindPattern in pairs(calls) do
                    local start = 1
                    while true do
                        local s, e = text:find(name .. "%b()", start)
                        if not s then break end
                        start = e + 1
                        local lineStart = text:sub(1, s):match(".*\n()") or 1
                        local before = text:sub(lineStart, s - 1)
                        local args = text:sub(s + #name, e)
                        local isDefinition = before:match("function%s+[%w_%.]*$")
                        local isComment = before:match("%-%-")
                        local site = path:match("[^/]+$") .. ": " .. name .. args
                        if not isDefinition and not isComment and site ~= RELAY then
                            seen = seen + 1
                            local kind = args:match(kindPattern)
                            assert.not_nil(kind, site .. " must name its quest event kind as a string literal")
                            assert.is_true(kinds[kind] == true, site .. " fires unknown quest event kind '" .. kind .. "'")
                        end
                    end
                end
            end
            pipe:close()
            assert.is_true(seen >= 11, "found only " .. seen .. " quest event call sites")
        end)

        it("leaves reward tuning to Config.QUEST_REWARDS", function()
            for _, step in ipairs(load().QUESTS) do
                assert.is_nil(step.reward, step.id)
            end
        end)
    end)

    describe("dialogue", function()
        it("has the greetings QuestSystem shows on join", function()
            local S = load()
            assert.not_nil(S.DIALOGUE.welcome)
            assert.not_nil(S.DIALOGUE.welcome_back)
        end)

        it("has a Keeper hint for clear_castle", function()
            local hint = load().DIALOGUE.hint_clear_castle
            assert.not_nil(hint)
            assert.is_true(#hint.lines >= 1)
        end)

        it("gives every entry a speaker and at least one line", function()
            for key, dialogue in pairs(load().DIALOGUE) do
                assert.is_string(dialogue.speaker, key)
                assert.is_true(#dialogue.lines >= 1, key)
                for _, line in ipairs(dialogue.lines) do
                    assert.is_string(line, key)
                end
            end
        end)
    end)

    describe("letters", function()
        it("has eight letters with unique ids and anchors", function()
            local S = load()
            assert.equals(8, #S.LETTERS)
            local ids, anchors = {}, {}
            for _, letter in ipairs(S.LETTERS) do
                assert.is_nil(ids[letter.id], "duplicate letter id " .. tostring(letter.id))
                assert.is_nil(anchors[letter.anchor], "two letters share anchor " .. tostring(letter.anchor))
                assert.is_true(#letter.id <= 64)
                ids[letter.id] = true
                anchors[letter.anchor] = true
            end
        end)

        it("gives every letter a title and a body", function()
            for _, letter in ipairs(load().LETTERS) do
                assert.is_string(letter.title, letter.id)
                assert.is_true(#letter.body > 40, letter.id)
            end
        end)

        it("addresses the first letter to the child by name", function()
            local S = load()
            assert.truthy(string.find(S.LETTERS[1].body, S.CHILD_NAME, 1, true))
        end)

        it("doesn't promise a pet key the game doesn't have yet", function()
            for _, letter in ipairs(load().LETTERS) do
                assert.is_nil(string.find(letter.body, "press P", 1, true), letter.id)
            end
        end)

        it("seals the treasure room letter behind the Shadow Knight", function()
            local S = load()
            local last = S.LETTERS[#S.LETTERS]
            assert.equals("treasure_room", last.anchor)
            assert.equals(S.FLAGS.BOSS_DEFEATED, last.requiresFlag)
        end)

        it("leaves the letter reward to Config.LETTER_REWARD", function()
            assert.is_nil(load().LETTER_REWARD)
        end)
    end)

    describe("mystery", function()
        local CLUE_IDS = { "dog", "snowman", "cat", "bunny", "owl", "reindeer" }

        local function nonEmpty(value, label)
            assert.is_string(value, label)
            assert.is_true(#value > 0, label)
        end

        it("has six clues in story order with unique short ids", function()
            local ids = {}
            for _, clue in ipairs(load().MYSTERY.clues) do
                assert.is_true(#clue.id <= 20, clue.id)
                table.insert(ids, clue.id)
            end
            assert.same(CLUE_IDS, ids)
        end)

        it("tells the mystery's snowman apart from the decor snowmen by his red scarf", function()
            for _, clue in ipairs(load().MYSTERY.clues) do
                if clue.id == "snowman" then
                    assert.truthy(string.find(clue.hint, "red scarf", 1, true), "hint")
                    assert.truthy(string.find(clue.pointer, "red scarf", 1, true), "pointer")
                end
            end
        end)

        it("gives every clue a messenger, icon, lines, evidence, hint and pointer", function()
            for _, clue in ipairs(load().MYSTERY.clues) do
                for _, key in ipairs({ "messenger", "icon", "evidence", "hint", "pointer", "childLine" }) do
                    nonEmpty(clue[key], clue.id .. "." .. key)
                end
                assert.is_true(#clue.lines >= 1, clue.id .. " needs lines")
                for _, line in ipairs(clue.lines) do
                    nonEmpty(line, clue.id .. " line")
                end
            end
        end)

        it("rules out each suspect exactly once", function()
            local M = load().MYSTERY
            local known, times = {}, {}
            for _, suspect in ipairs(M.suspects) do
                assert.is_nil(known[suspect.id], "two suspects share the id " .. tostring(suspect.id))
                known[suspect.id] = true
                times[suspect.id] = 0
            end
            for _, clue in ipairs(M.clues) do
                if clue.rulesOut then
                    assert.is_true(known[clue.rulesOut], clue.id .. " rules out an unknown suspect")
                    times[clue.rulesOut] = times[clue.rulesOut] + 1
                end
            end
            for id, n in pairs(times) do
                assert.equals(1, n, id)
            end
        end)

        it("keeps Pip a secret before the finale", function()
            local S = load()
            local secretKeys = { finale = true, childLetter = true, thankYouNote = true, afterFinale = true }
            local pip = string.lower(S.PIP_NAME)
            local function walk(value, path)
                if type(value) == "string" then
                    local lower = string.lower(value)
                    assert.is_nil(string.find(lower, pip, 1, true), path .. " names Pip")
                    assert.is_nil(string.find(lower, "dragon", 1, true), path .. " mentions a dragon")
                elseif type(value) == "table" then
                    for key, child in pairs(value) do
                        if not secretKeys[key] then
                            walk(child, path .. "." .. tostring(key))
                        end
                    end
                end
            end
            walk(S.MYSTERY, "MYSTERY")
        end)

        it("greets the child and strangers in the user's words", function()
            local S = load()
            assert.equals("Hi " .. S.CHILD_NAME .. "! Is it you?", S.MYSTERY.greetings.child[1])
            assert.equals(
                "Do you know " .. S.CHILD_NAME .. "? I have a message for her!",
                S.MYSTERY.greetings.other[1]
            )
            nonEmpty(S.MYSTERY.greetings.friend[1], "friend greeting")
            nonEmpty(S.MYSTERY.greetings.again, "again")
            nonEmpty(S.MYSTERY.greetings.againChild, "againChild")
        end)

        it("keeps the child's name out of public text", function()
            local S = load()
            local M = S.MYSTERY
            local public = { M.present.objectText, M.present.tag, M.sign.counting, M.sign.open }
            for _, clue in ipairs(M.clues) do
                table.insert(public, clue.messenger)
            end
            for _, text in ipairs(public) do
                assert.is_nil(string.find(text, S.CHILD_NAME, 1, true), text)
            end
        end)

        it("has the placeholders the server fills", function()
            local Locale = require("src.shared.Locale")
            local M = load().MYSTERY
            assert.is_truthy(
                string.find(Locale.format(M.present.notYet, "en", { found = 5, total = 6 }), "5/6", 1, true)
            )
            -- The count is an inline {@mystery.sleeps} reference, filled from n
            for _, template in ipairs({ M.present.tooEarly, M.allFoundEarly, M.sign.counting }) do
                local text = Locale.format(template, "en", { n = 3 })
                assert.is_truthy(string.find(text, "3 sleeps", 1, true), template)
                assert.is_truthy(string.find(Locale.format(template, "ru", { n = 3 }), "3 ночи", 1, true), template)
            end
        end)

        it("has the toast, finale lines and letters the other parts read", function()
            local M = load().MYSTERY
            assert.equals("🎄 New: The Christmas Mystery! Press L to read your clues.", M.firstClueToast)
            for _, key in ipairs({ "title", "question", "intro", "loading", "tipLead", "allFoundOpen" }) do
                nonEmpty(M[key], key)
            end
            for _, key in ipairs({ "pip", "child", "other" }) do
                assert.is_true(#M.finale[key] >= 1, "finale." .. key)
            end
            nonEmpty(M.finale.speaker, "finale.speaker")
            nonEmpty(M.finale.lettersLine, "finale.lettersLine")
            for _, key in ipairs({ "childLetter", "thankYouNote" }) do
                nonEmpty(M[key].title, key .. ".title")
                nonEmpty(M[key].body, key .. ".body")
            end
        end)
    end)

    -- -----------------------------------------------------------------------
    -- The Russian overlay (StoryContentRu), merged by Locale.story("ru")
    -- -----------------------------------------------------------------------
    describe("Russian overlay", function()
        -- Fields that are ids or data, never text
        local NON_TEXT = {
            id = true, anchor = true, requiresFlag = true, icon = true, shape = true, rulesOut = true,
            doneIfFlag = true, completeDialogue = true, trigger = true, veteranSkip = true,
        }
        local NON_TEXT_TOP = {
            CHILD_NAME = true, TRIGGER_KINDS = true, FLAGS = true, CASTLE_QUEST_ID = true, PIXEL_ART = true,
        }

        local function isRecordList(t)
            return type(t[1]) == "table" and t[1].id ~= nil
        end
        local function isValueList(t)
            return #t > 0 and type(t[1]) ~= "table"
        end
        local function placeholders(text)
            local list = {}
            for token in string.gmatch(text, "{[^{}]*}") do
                table.insert(list, token)
            end
            table.sort(list)
            return table.concat(list, " ")
        end

        -- Walks the English story beside the overlay and lists text the
        -- overlay is missing, keys it adds that English doesn't have, and
        -- strings whose placeholders differ
        local function compare(base, over, path, problems, top)
            if type(base) == "string" then
                if type(over) ~= "string" or over == "" then
                    table.insert(problems, "missing " .. path)
                elseif placeholders(base) ~= placeholders(over) then
                    table.insert(problems, "placeholders differ at " .. path)
                end
                return
            end
            if type(base) ~= "table" then
                return
            end
            if type(over) ~= "table" then
                table.insert(problems, "missing " .. path)
                return
            end
            if isRecordList(base) then
                local ids = {}
                for _, record in ipairs(base) do
                    ids[record.id] = true
                    compare(record, over[record.id], path .. "." .. record.id, problems)
                end
                for key in pairs(over) do
                    if not ids[key] then
                        table.insert(problems, "unknown " .. path .. "." .. tostring(key))
                    end
                end
                return
            end
            if isValueList(base) then
                if #over ~= #base then
                    table.insert(problems, path .. " has " .. #over .. " lines, English has " .. #base)
                end
                for i, line in ipairs(base) do
                    compare(line, over[i], path .. "[" .. i .. "]", problems)
                end
                return
            end
            local function skipped(key)
                return NON_TEXT[key] or (top and NON_TEXT_TOP[key])
            end
            for key, value in pairs(base) do
                if not skipped(key) then
                    compare(value, over[key], path .. "." .. tostring(key), problems)
                end
            end
            for key in pairs(over) do
                if base[key] == nil or skipped(key) then
                    table.insert(problems, "unknown " .. path .. "." .. tostring(key))
                end
            end
        end

        local function ru()
            package.loaded["src.shared.StoryContentRu"] = nil
            package.loaded["src.shared.Locale"] = nil
            local Locale = require("src.shared.Locale")
            return Locale.story("ru", load()), Locale
        end

        it("translates every English text field and adds nothing unknown", function()
            package.loaded["src.shared.StoryContentRu"] = nil
            local problems = {}
            compare(load(), require("src.shared.StoryContentRu"), "", problems, true)
            table.sort(problems)
            assert.same({}, problems)
        end)

        it("keeps ids, triggers and the account name in English", function()
            local S = load()
            local R = ru()
            assert.equals(S.CHILD_NAME, R.CHILD_NAME)
            for i, step in ipairs(S.QUESTS) do
                assert.equals(step.id, R.QUESTS[i].id)
            end
            for i, clue in ipairs(S.MYSTERY.clues) do
                assert.equals(clue.id, R.MYSTERY.clues[i].id)
                assert.equals(clue.rulesOut, R.MYSTERY.clues[i].rulesOut)
            end
        end)

        it("keeps Pip a secret before the finale", function()
            local R = ru()
            local secretKeys = { finale = true, childLetter = true, thankYouNote = true, afterFinale = true }
            local banned = { "Пип", "пип", "ПИП", "дракон", "Дракон", "Pip", "dragon" }
            local function walk(value, path)
                if type(value) == "string" then
                    for _, word in ipairs(banned) do
                        assert.is_nil(string.find(value, word, 1, true), path .. " says " .. word)
                    end
                elseif type(value) == "table" then
                    for key, child in pairs(value) do
                        if not secretKeys[key] then
                            walk(child, path .. "." .. tostring(key))
                        end
                    end
                end
            end
            walk(R.MYSTERY, "MYSTERY")
        end)

        it("keeps every form of the child's name out of public text", function()
            local R = ru()
            local M = R.MYSTERY
            local public = { M.present.objectText, M.present.tag, M.sign.counting, M.sign.open }
            for _, clue in ipairs(M.clues) do
                table.insert(public, clue.messenger)
            end
            for _, text in ipairs(public) do
                for _, form in pairs(R.CHILD_FORMS) do
                    assert.is_nil(string.find(text, form, 1, true), text)
                end
                assert.is_nil(string.find(text, R.CHILD_NAME, 1, true), text)
            end
        end)

        it("declines the current CHILD_NAME in Russian", function()
            local S = load()
            local forms = ru().CHILD_FORMS
            assert.is_not.equals(S.CHILD_NAME, forms.nom, "add the Russian forms of " .. S.CHILD_NAME .. " to StoryContentRu")
            for _, case in ipairs({ "nom", "gen", "dat", "acc", "ins", "pre", "caps" }) do
                assert.is_true(type(forms[case]) == "string" and #forms[case] > 0, case)
            end
        end)

        it("follows CHILD_NAME: a name with no Russian forms shows as it is", function()
            local S = load()
            S.CHILD_NAME = "Mia"
            S.CHILD_FORMS = { nom = "Mia", gen = "Mia", dat = "Mia", acc = "Mia", ins = "Mia", pre = "Mia", caps = "MIA" }
            package.loaded["src.shared.StoryContentRu"] = nil
            local Ru = require("src.shared.StoryContentRu")
            package.loaded["src.shared.StoryContent"] = nil
            package.loaded["src.shared.StoryContentRu"] = nil
            assert.equals("Mia", Ru.CHILD_FORMS.nom)
            assert.is_nil(string.find(Ru.LETTERS.letter_2.body, "Агат", 1, true))
        end)

        -- Letters, quests and dialogue are read by every player: past-tense
        -- verbs and adjectives about the reader must not have a gender.
        --   • Feminine, anywhere: a word ending in -ла / -лась (unless listed in
        --     NOT_ABOUT_THE_READER: nouns, or a verb whose subject is not the
        --     reader) and the adjectives in FEMININE_ADJECTIVES.
        --   • Masculine, right after "ты" ("Ты нашёл", "ты уже готов"): a word
        --     ending in -л / -лся and the adjectives in MASCULINE_ADJECTIVES.
        --     Masculine forms elsewhere are Pip and the Keeper speaking of
        --     themselves ("Я спрятал"), which is allowed.
        local NOT_ABOUT_THE_READER = { ["стола"] = true, ["зала"] = true, ["задула"] = true }
        local FEMININE_ADJECTIVES =
            { ["смелой"] = true, ["готова"] = true, ["рада"] = true, ["сама"] = true, ["дорогая"] = true }
        local MASCULINE_ADJECTIVES = { ["готов"] = true, ["рад"] = true, ["сам"] = true }

        -- string.lower leaves Cyrillic as it is
        local CYRILLIC_LOWER = {}
        do
            local letter = "[\208\209][\128-\191]"
            local lowers = {}
            for ch in ("абвгдеёжзийклмнопрстуфхцчшщъыьэюя"):gmatch(letter) do
                table.insert(lowers, ch)
            end
            local i = 0
            for ch in ("АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"):gmatch(letter) do
                i = i + 1
                CYRILLIC_LOWER[ch] = lowers[i]
            end
        end
        local function lower(text)
            return (text:lower():gsub("[\208\209][\128-\191]", CYRILLIC_LOWER))
        end
        local function endsWith(word, suffix)
            return word:sub(-#suffix) == suffix
        end

        local function genderedWords(text)
            local found = {}
            -- The girl in Pip's stories is Agata herself, as in English
            text = lower(text):gsub("о смелой девочке", "")
            local words = {}
            for word in (text .. " "):gmatch("([^%s%p]+)") do
                table.insert(words, word)
            end
            for i, word in ipairs(words) do
                local feminineVerb = (endsWith(word, "ла") or endsWith(word, "лась"))
                    and not NOT_ABOUT_THE_READER[word]
                if feminineVerb or FEMININE_ADJECTIVES[word] then
                    table.insert(found, word)
                end
                if word == "ты" then
                    for j = i + 1, math.min(i + 2, #words) do
                        local next = words[j]
                        if endsWith(next, "л") or endsWith(next, "лся") or MASCULINE_ADJECTIVES[next] then
                            table.insert(found, "ты " .. next)
                        end
                    end
                end
            end
            return found
        end

        it("spots words that give the reader a gender", function()
            for _, text in ipairs({ "Ты нашёл письмо!", "Ты уже нашла его?", "Ты готов?", "Дорогая Агата!" }) do
                assert.is_true(#genderedWords(text) > 0, text)
            end
            local neutral = {
                "Небесный лифт найден!", "Ты меня слышишь?", "Здравствуй, Агата!",
                -- Pip and the Keeper speak of themselves in the masculine
                "Я спрятал письмо.", "Хранитель потерял ключ.",
            }
            for _, text in ipairs(neutral) do
                assert.same({}, genderedWords(text), text)
            end
        end)

        it("never gives the reader a gender in letters, quests and dialogue", function()
            local R = ru()
            local found = {}
            local function scan(node, path)
                if type(node) == "string" then
                    for _, word in ipairs(genderedWords(node)) do
                        table.insert(found, path .. ": " .. word)
                    end
                elseif type(node) == "table" then
                    for key, value in pairs(node) do
                        scan(value, path .. "." .. tostring(type(value) == "table" and value.id or key))
                    end
                end
            end
            scan(R.LETTERS, "LETTERS")
            scan(R.QUESTS, "QUESTS")
            scan(R.DIALOGUE, "DIALOGUE")
            table.sort(found)
            assert.same({}, found)
        end)

        it("addresses the first letter to the child", function()
            local R = ru()
            local named = false
            for _, form in pairs(R.CHILD_FORMS) do
                named = named or string.find(R.LETTERS[1].body, form, 1, true) ~= nil
            end
            assert.is_true(named)
        end)

        it("tells the snowman by his red scarf", function()
            local snowman
            for _, clue in ipairs(ru().MYSTERY.clues) do
                if clue.id == "snowman" then
                    snowman = clue
                end
            end
            assert.truthy(string.find(snowman.hint, "красном шарфе", 1, true), snowman.hint)
            assert.truthy(string.find(snowman.pointer, "красном шарфе", 1, true), snowman.pointer)
        end)

        it("formats the server's templates in Russian", function()
            local R, Locale = ru()
            local M = R.MYSTERY
            local notYet = Locale.format(M.present.notYet, "ru", { found = 5, total = 6 })
            assert.truthy(string.find(notYet, "5", 1, true) and string.find(notYet, "6", 1, true), notYet)
            assert.is_nil(string.find(notYet, "{", 1, true), notYet)
            for _, template in ipairs({ M.present.tooEarly, M.allFoundEarly, M.sign.counting }) do
                local text = Locale.format(template, "ru", { sleeps = "@mystery.sleeps", n = 3 })
                assert.truthy(string.find(text, "3 ночи", 1, true), text)
            end
        end)
    end)

    describe("pixel art", function()
        it("uses rows of equal width and only palette colours", function()
            for name, art in pairs(load().PIXEL_ART) do
                local width = #art.rows[1]
                for _, row in ipairs(art.rows) do
                    assert.equals(width, #row, name)
                    for ch in string.gmatch(row, ".") do
                        assert.is_true(ch == "." or art.palette[ch] ~= nil, name .. ": " .. ch)
                    end
                end
            end
        end)
    end)
end)
