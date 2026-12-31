-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the sandbox options: ReishiBalm.optionOn, and that sandbox-options.txt, its English text, and the
-- fixes' optionOn calls agree. LuaJIT. Run tests/run-tests.ps1.
local root = arg[1]
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

require "ReishiBalm/Options"

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end
local function read(path)
    local f = assert(io.open(path, "rb"), "can't read " .. path)
    local s = f:read("*a")
    f:close()
    return s
end

-- optionOn: on unless the value is false.
SandboxVars = nil
check("no SandboxVars: on", ReishiBalm.optionOn("AimToggle") == true)
SandboxVars = {}
check("no ReishiBalm table: on", ReishiBalm.optionOn("AimToggle") == true)
SandboxVars = { ReishiBalm = "junk" }
check("ReishiBalm not a table: on", ReishiBalm.optionOn("AimToggle") == true)
SandboxVars = { ReishiBalm = {} }
check("value missing: on", ReishiBalm.optionOn("AimToggle") == true)
SandboxVars = { ReishiBalm = { AimToggle = true } }
check("true: on", ReishiBalm.optionOn("AimToggle") == true)
SandboxVars = { ReishiBalm = { AimToggle = false } }
check("false: off", ReishiBalm.optionOn("AimToggle") == false)
check("other options unaffected", ReishiBalm.optionOn("SeasoningsLast") == true)
SandboxVars = nil

-- Every option: boolean, default true, on the ReishiBalm page, with a name and a tooltip.
local options = {}
local optionText = read(root .. "/../sandbox-options.txt")
for name, body in optionText:gmatch("option%s+ReishiBalm%.(%w+)%s*(%b{})") do
    table.insert(options, name)
    options[name] = true
    check(name .. ": boolean", body:find("type%s*=%s*boolean") ~= nil)
    check(name .. ": default true", body:find("default%s*=%s*true") ~= nil)
    check(name .. ": page", body:find("page%s*=%s*ReishiBalm%s*,") ~= nil)
    check(name .. ": translation key", body:find("translation%s*=%s*ReishiBalm_" .. name .. "%s*,") ~= nil)
end
check("thirteen options", #options == 13)

local json = read(root .. "/shared/Translate/EN/Sandbox.json")
check("page name", json:find('"Sandbox_ReishiBalm"%s*:') ~= nil)
for _, name in ipairs(options) do
    check(name .. ": English name", json:find('"Sandbox_ReishiBalm_' .. name .. '"%s*:') ~= nil)
    check(name .. ": English tooltip", json:find('"Sandbox_ReishiBalm_' .. name .. '_tooltip"%s*:') ~= nil)
end

-- Each option is read by a fix, and each name a fix reads is an option.
local used = {}
for _, file in ipairs({ "client/ReishiBalm/AimToggle.lua", "client/ReishiBalm/EvolvedRecipeMenu.lua",
        "client/ReishiBalm/DeathEffects.lua", "client/ReishiBalm/FluidTransfer.lua",
        "client/ReishiBalm/ModOptionTooltips.lua", "client/ReishiBalm/KeyCancel.lua",
        "shared/ReishiBalm/ForgeBucket.lua", "shared/ReishiBalm/MedicalRequest.lua",
        "shared/ReishiBalm/PartlyEaten.lua",
        "shared/ReishiBalm/PickedFurniture.lua" }) do
    for name in read(root .. "/" .. file):gmatch('optionOn%("(%w+)"%)') do
        used[name] = true
        check(file .. " reads a defined option: " .. name, options[name] == true)
    end
end
for _, name in ipairs(options) do check(name .. " is read by a fix", used[name] == true) end

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
