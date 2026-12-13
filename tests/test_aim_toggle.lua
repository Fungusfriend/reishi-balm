-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the aim toggle fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
local root = arg[1]
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
local onTick
Events = { OnTick = { Add = function(f) onTick = f end } }

local keys = {}            -- key code -> down
isKeyDown = function(k) return keys[k] == true end
local toggleOption = true
local aimKey, aimAlt = 29, 10001
getCore = function()
    return {
        isToggleToAim = function() return toggleOption end,
        getKey = function(_, n) assert(n == "Aim"); return aimKey end,
        getAltKey = function(_, n) assert(n == "Aim"); return aimAlt end,
    }
end
local player = { forceAim = false, joypad = -1 }
function player:isForceAim() return self.forceAim end
function player:setForceAim(b) self.forceAim = b end
function player:isDead() return false end
function player:getJoypadBind() return self.joypad end
getSpecificPlayer = function(i) return player end

require "ReishiBalm/AimToggle"
local AimToggle = ReishiBalm.AimToggle

-- Vanilla's toggle, as in CharacterInputComponent.updateToggleToAim + TimedInputHandler.
local vanilla = { downMs = 0, wasMouse = false }
local nowMs = 0
local function vanillaStep()
    if not toggleOption then return end
    local which = 0
    if keys[aimKey] then which = aimKey elseif keys[aimAlt] then which = aimAlt end
    local down = which ~= 0
    local pressed = down and vanilla.downMs == 0
    local released = not down and vanilla.downMs ~= 0
    local clicked = released and (nowMs - vanilla.downMs) < 400
    if pressed then vanilla.wasMouse = which >= 10000; vanilla.downMs = nowMs
    elseif released then vanilla.downMs = 0 end
    if released and vanilla.wasMouse ~= clicked then player.forceAim = not player.forceAim end
end

-- One game frame of ~16 ms. javaFirst: whether the Java toggle runs before OnTick in that frame.
local javaFirst = true
local function frame(n)
    for _ = 1, (n or 1) do
        nowMs = nowMs + 16
        if javaFirst then vanillaStep(); onTick() else onTick(); vanillaStep() end
    end
end
local function hold(key, ms) keys[key] = true; frame(math.ceil(ms / 16)); keys[key] = nil; frame(2) end

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end

for _, order in ipairs({ true, false }) do
    javaFirst = order
    local tag = order and " (java first)" or " (lua first)"
    player.forceAim = false
    frame(3)

    hold(aimAlt, 800)
    check("long right-click doesn't leave aim on" .. tag, player.forceAim == false)
    hold(aimAlt, 100)
    check("short right-click doesn't toggle" .. tag, player.forceAim == false)

    hold(aimKey, 100)
    check("ctrl tap toggles on" .. tag, player.forceAim == true)
    hold(aimAlt, 800)
    check("long right-click doesn't toggle off" .. tag, player.forceAim == true)
    hold(aimKey, 100)
    check("ctrl tap toggles off" .. tag, player.forceAim == false)

    hold(aimKey, 800)
    check("ctrl hold doesn't toggle (vanilla hold-to-aim)" .. tag, player.forceAim == false)

    -- Ctrl pressed during a right-click hold: vanilla keeps the press as mouse.
    keys[aimAlt] = true; frame(5); keys[aimKey] = true; frame(30); keys[aimAlt] = nil; keys[aimKey] = nil; frame(2)
    check("mixed hold started by mouse doesn't toggle" .. tag, player.forceAim == false)

    -- Another mod sets force-aim well after a mouse release: left alone.
    hold(aimAlt, 800); frame(10)
    player.forceAim = true; frame(2)
    check("unrelated change kept" .. tag, player.forceAim == true)
    player.forceAim = false; frame(2)
end

-- Rebound: mouse primary, keyboard alt.
aimKey, aimAlt = 10002, 46
javaFirst = true
player.forceAim = false; frame(2)
hold(aimKey, 800)
check("mouse primary hold doesn't toggle", player.forceAim == false)
hold(aimAlt, 100)
check("keyboard alt tap toggles", player.forceAim == true)
hold(aimAlt, 100)
aimKey, aimAlt = 29, 10001

-- Option off: never touches force-aim.
toggleOption = false
player.forceAim = false; frame(2)
player.forceAim = true; keys[aimAlt] = true; frame(30); keys[aimAlt] = nil; frame(2)
check("option off: no changes", player.forceAim == true)

-- Disabled flag.
toggleOption = true
AimToggle.enabled = false
player.forceAim = false; frame(2)
hold(aimAlt, 800)
check("disabled: vanilla behaviour", player.forceAim == true)
AimToggle.enabled = true

-- Sandbox option off: vanilla behaviour; back on: fixed again.
SandboxVars = { ReishiBalm = { AimToggle = false } }
player.forceAim = false; frame(2)
hold(aimAlt, 800)
check("sandbox off: vanilla behaviour", player.forceAim == true)
SandboxVars = { ReishiBalm = { AimToggle = true } }
player.forceAim = false; frame(2)
hold(aimAlt, 800)
check("sandbox on: fixed", player.forceAim == false)
SandboxVars = nil

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
