-- CreatureSkins_spec.lua
-- The skin files shipped in src/assets/CreatureSkins (SkinUtil dresses each
-- creature of that kind in a copy). WorldModels_spec checks they hold no
-- scripts; this checks what they are.

local SKIN_DIR = "src/assets/CreatureSkins/"

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then
        return nil
    end
    local text = f:read("*a")
    f:close()
    return text
end

local function loadConfig()
    package.loaded["src.server.modules.Config"] = nil
    return require("src.server.modules.Config")
end

-- The Properties block of the first part with this Name
local function partProps(text, name)
    for props in text:gmatch('<Item class="[%a]*Part" referent="[^"]+">%s*<Properties>(.-)</Properties>') do
        if props:match('<string name="Name">([^<]*)</string>') == name then
            return props
        end
    end
end

describe("creature skins", function()
    describe("occultist (the Ram Monster)", function()
        local text = readFile(SKIN_DIR .. "occultist.rbxmx")

        it("ships as a model named after the kind", function()
            assert.is_not_nil(text, "missing " .. SKIN_DIR .. "occultist.rbxmx")
            local rootClass, rootProps = text:match('<Item class="(%a+)" referent="[^"]+">%s*<Properties>(.-)</Properties>')
            assert.equals("Model", rootClass)
            assert.equals("occultist", rootProps:match('<string name="Name">([^<]*)</string>'))
        end)

        it("is the detailed, textured model", function()
            local textured = 0
            for props in text:gmatch('<Item class="MeshPart" referent="[^"]+">%s*<Properties>(.-)</Properties>') do
                local texture = props:match('<Content name="TextureID"><url>([^<]+)</url>')
                if texture and texture ~= "" then
                    textured = textured + 1
                end
            end
            assert.is_true(textured >= 10, "only " .. textured .. " textured mesh parts")
        end)

        it("carries no sounds (every occultist would get a copy)", function()
            assert.is_nil(text:find('<Item class="Sound"', 1, true))
        end)

        it("faces the way creatures face (-Z) after its Config yaw", function()
            local props = assert(partProps(text, "HumanoidRootPart"), "no HumanoidRootPart")
            local cf = props:match('<CoordinateFrame name="CFrame">(.-)</CoordinateFrame>')
            local function n(tag)
                return tonumber(cf:match("<" .. tag .. ">([^<]*)</" .. tag .. ">"))
            end
            local lookX, lookZ = -n("R02"), -n("R22")
            local yaw = math.rad(loadConfig().CREATURE_SKINS.occultist.yaw or 0)
            -- CFrame.Angles(0, yaw, 0) applied to the look vector
            local turnedZ = -lookX * math.sin(yaw) + lookZ * math.cos(yaw)
            assert.is_true(turnedZ < -0.99, "the skin faces Z = " .. turnedZ)
        end)
    end)
end)
