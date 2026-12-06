-- MusicTracks_spec.lua
-- The Christmas playlist: APM tracks from Roblox's licensed catalog, checked
-- against Roblox's asset records (audio, creator APMOfficial).

local function load()
    package.loaded["src.shared.MusicTracks"] = nil
    return require("src.shared.MusicTracks")
end

describe("MusicTracks", function()
    it("lists the eight checked APM tracks in order", function()
        local ids = {}
        for _, track in ipairs(load().CHRISTMAS) do
            table.insert(ids, track.id)
        end
        assert.same({
            1836605962, 1836606175, 1844376185, 1844376070,
            1836605892, 1846763619, 1836394584, 1846044369,
        }, ids)
    end)

    it("gives every track a positive whole id, used once, and a title", function()
        local seen = {}
        for _, track in ipairs(load().CHRISTMAS) do
            assert.is_number(track.id)
            assert.is_true(track.id > 0 and track.id == math.floor(track.id), tostring(track.id))
            assert.is_nil(seen[track.id], "used twice: " .. track.id)
            seen[track.id] = true
            assert.is_true(type(track.title) == "string" and #track.title > 0, tostring(track.id))
        end
    end)

    it("plays quietly, fades, and gives up on a track that won't load", function()
        local M = load()
        assert.is_true(M.VOLUME > 0 and M.VOLUME <= 0.5, "volume " .. tostring(M.VOLUME))
        assert.is_true(M.FADE > 0)
        assert.is_true(M.LOAD_TIMEOUT > 0)
        assert.is_true(M.RETRY_AFTER > M.LOAD_TIMEOUT, "retry after " .. tostring(M.RETRY_AFTER))
        assert.equals("MusicMuted", M.MUTE_ATTRIBUTE)
    end)

    it("plays with the Christmas theme the decorations use", function()
        package.loaded["src.server.modules.ChristmasDecor"] = nil
        local ChristmasDecor = require("src.server.modules.ChristmasDecor")
        assert.equals(ChristmasDecor.THEME, load().THEME)
    end)
end)
