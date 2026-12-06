-- MysteryRules_spec.lua
-- Tests for the Christmas Mystery's shared pure rules: who counts as the
-- child, counting sleeps to Christmas Eve, the next missing clue and the
-- suspects board.

local function loadRules()
    package.loaded["src.shared.MysteryRules"] = nil
    return require("src.shared.MysteryRules")
end

local AT, OFF = 1798066800, 1 -- 24 Dec 2026 00:00 CET

describe("MysteryRules", function()
    local R
    before_each(function()
        R = loadRules()
    end)

    describe("isChild", function()
        it("matches the child's name inside a username or display name, any case", function()
            assert.is_true(R.isChild("AgataPlay45", nil, 1, "Agata", {}))
            assert.is_true(R.isChild("xx", "agata_xo", 1, "Agata", {}))
            assert.is_true(R.isChild("MAGATAX", "", 1, "Agata", {}))
        end)

        it("does not match Agatha", function()
            assert.is_false(R.isChild("Agatha77", "Agatha", 1, "Agata", {}))
        end)

        it("matches a listed UserId whatever the name", function()
            assert.is_true(R.isChild("Bob", "Bob", 42, "Agata", { 42 }))
            assert.is_false(R.isChild("Bob", "Bob", 43, "Agata", { 42 }))
        end)

        it("reads the child's name literally, not as a pattern", function()
            assert.is_false(R.isChild("Agata", nil, 1, "Ag.ta", {}))
        end)
    end)

    describe("sleepsUntil", function()
        it("counts 18 sleeps on 6 December", function()
            assert.equals(18, R.sleepsUntil(1796515200 + 12 * 3600, AT, OFF))
        end)

        it("drops by one at Central European midnight, not UTC midnight", function()
            assert.equals(2, R.sleepsUntil(AT - 86400 - 1, AT, OFF))
            assert.equals(1, R.sleepsUntil(AT - 86400, AT, OFF))
        end)

        it("is 0 from the unlock moment on", function()
            assert.equals(1, R.sleepsUntil(AT - 1, AT, OFF))
            assert.equals(0, R.sleepsUntil(AT, AT, OFF))
            assert.equals(0, R.sleepsUntil(AT + 10 * 86400, AT, OFF))
        end)
    end)

    describe("sleepsText", function()
        it("says sleep for one and sleeps for more", function()
            assert.equals("1 sleep", R.sleepsText(1))
            assert.equals("18 sleeps", R.sleepsText(18))
        end)

        it("counts nights in Russian with three plural forms", function()
            assert.equals("1 ночь", R.sleepsText(1, "ru"))
            assert.equals("3 ночи", R.sleepsText(3, "ru"))
            assert.equals("18 ночей", R.sleepsText(18, "ru"))
            assert.equals("21 ночь", R.sleepsText(21, "ru"))
        end)
    end)

    describe("flags", function()
        it("names clue, finale and keepsake flags in the kind:id shape", function()
            assert.equals("clue:dog", R.clueFlag("dog"))
            assert.equals("mystery:finale", R.FINALE_FLAG)
            assert.equals("keepsake:star", R.KEEPSAKE_FLAG)
            assert.same({ "clue", "mystery", "keepsake" }, R.FLAG_PREFIXES)
        end)
    end)

    describe("foundCount and nextMissing", function()
        local clues = { { id = "a" }, { id = "b" }, { id = "c" } }

        it("counts only clues in the list", function()
            assert.equals(2, R.foundCount(clues, { a = true, c = true, zzz = true }))
        end)

        it("returns the next clue after this messenger that is still missing", function()
            local clue, index = R.nextMissing(clues, { b = true }, 1)
            assert.equals("c", clue.id)
            assert.equals(3, index)
        end)

        it("wraps around to the start", function()
            local clue, index = R.nextMissing(clues, { a = true, c = true }, 3)
            assert.equals("b", clue.id)
            assert.equals(2, index)
        end)

        it("starts from the first clue without a messenger index", function()
            assert.equals("a", R.nextMissing(clues, {}, nil).id)
        end)

        it("returns nil when every clue is found", function()
            assert.is_nil(R.nextMissing(clues, { a = true, b = true, c = true }, 2))
        end)
    end)

    describe("board", function()
        local mystery = {
            suspects = {
                { id = "elf", name = "Elf", icon = "E" },
                { id = "ghost", name = "Ghost", icon = "G" },
            },
            clues = {
                { id = "a", evidence = "small", rulesOut = "elf" },
                { id = "b", evidence = "wings", rulesOut = "ghost" },
            },
        }

        it("rules out suspects only for found clues", function()
            local board = R.board(mystery, { a = true })
            assert.equals("elf", board.suspects[1].id)
            assert.equals("Elf", board.suspects[1].name)
            assert.is_true(board.suspects[1].ruledOut)
            assert.is_false(board.suspects[2].ruledOut, "b isn't found, so Ghost is still a suspect")
            assert.same({ "small" }, board.evidence)
            assert.is_true(R.board(mystery, { a = true, b = true }).suspects[2].ruledOut)
        end)

        it("lists evidence in story order", function()
            assert.same({ "small", "wings" }, R.board(mystery, { b = true, a = true }).evidence)
        end)
    end)
end)
