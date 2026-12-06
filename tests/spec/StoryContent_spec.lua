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

        it("pays non-negative rewards", function()
            for _, step in ipairs(load().QUESTS) do
                local reward = step.reward or {}
                assert.is_true((reward.money or 0) >= 0, step.id)
                assert.is_true((reward.score or 0) >= 0, step.id)
            end
        end)
    end)

    describe("dialogue", function()
        it("has the greetings QuestSystem shows on join", function()
            local S = load()
            assert.not_nil(S.DIALOGUE.welcome)
            assert.not_nil(S.DIALOGUE.welcome_back)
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

        it("pays a small reward for each letter", function()
            local reward = load().LETTER_REWARD
            assert.is_true(reward.money > 0)
            assert.is_true(reward.score > 0)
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
