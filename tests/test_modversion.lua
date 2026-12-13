-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the mod's version in mod.info: exactly one modversion= line, starting its line, whose value is
-- MAJOR.MINOR.PATCH (numbers without leading zeros). The game reads any line containing modversion= and shows the
-- value in its Mods screen. Run tests/run-tests.ps1. The versioning rules are in pz-tools' PZ-NOTES.md (house rules).
local repo = (arg[0]:gsub("\\", "/"):match("^(.*)/tests/[^/]+$")) or "."
local path = repo .. "/Contents/mods/ReishiBalm/42/mod.info"

local count, fails = 0, 0
local function check(name, ok)
    count = count + 1
    if ok then print("ok   " .. name) else fails = fails + 1; print("FAIL " .. name) end
end

local function isVersion(v)
    if type(v) ~= "string" then return false end
    local parts = { v:match("^(%d+)%.(%d+)%.(%d+)$") }
    if #parts ~= 3 then return false end
    for _, n in ipairs(parts) do
        if #n > 1 and n:sub(1, 1) == "0" then return false end
    end
    return true
end

-- The format check itself.
for _, v in ipairs({ "0.1.0", "1.0.0", "10.20.30" }) do check("valid: " .. v, isVersion(v)) end
for _, v in ipairs({ "", "1", "1.0", "1.0.0.0", "v1.0.0", "1.0.0-beta", "01.0.0", "1.00.0", "1.0.a", " 1.0.0" }) do
    check("invalid: '" .. v .. "'", not isVersion(v))
end

-- The mod's mod.info.
local f = io.open(path, "rb")
check("mod.info found: " .. path, f ~= nil)
if f then
    local text = f:read("*a")
    f:close()
    local lines = {}
    for line in text:gmatch("[^\r\n]+") do
        if line:find("modversion=", 1, true) then lines[#lines + 1] = line end
    end
    check("one modversion= line (found " .. #lines .. ")", #lines == 1)
    local value = lines[1] and lines[1]:match("^modversion=(.-)%s*$")
    check("modversion= starts its line", value ~= nil)
    check("modversion=" .. tostring(value) .. " is MAJOR.MINOR.PATCH", isVersion(value))
end

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
