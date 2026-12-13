-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), aim toggle: with "Toggle <key> key to Aim" on, only a keyboard Aim key toggles aiming.
--
-- The bug (build 42, CharacterInputComponent.updateToggleToAim / TimedInputHandler):
-- the Aim keybind has a primary key (default Left Ctrl) and an alt key (default right mouse, code 10001).
-- When the Aim press is released, vanilla toggles force-aim if
--     wasMouseKey ~= isKeyClicked        (clicked = released within 400 ms)
-- so a keyboard key toggles on a short tap (intended), but a mouse button toggles after a hold of 400 ms or
-- more. Every ordinary right-click aim lasts longer than that, so releasing it leaves the player aiming,
-- and the next long right-click turns it off again.
--
-- The fix: Lua can't change that Java code, so this watches the Aim keys the same way vanilla does (which key
-- started the press: primary first, then alt) and, when force-aim flips right after a press that a mouse
-- button started, puts it back. Holding right-click still aims while held; a keyboard Aim key still toggles.

require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.AimToggle = ReishiBalm.AimToggle or {}
local AimToggle = ReishiBalm.AimToggle

-- Set to false from another mod to turn the fix off. The sandbox option ReishiBalm.AimToggle turns it off too.
if AimToggle.enabled == nil then
    AimToggle.enabled = true
end

function AimToggle.isOn()
    return AimToggle.enabled and ReishiBalm.optionOn("AimToggle")
end

-- Vanilla toggles in the frame the key goes up. OnTick may run just before or after that in the frame, so
-- accept a force-aim flip seen up to this many ticks after the release.
AimToggle.RELEASE_WINDOW_TICKS = 2

-- Key codes of 10000 and up are mouse buttons (Mouse.isButtonKey).
local MOUSE_KEY_BASE = 10000

local function isMouseKey(key)
    return key ~= nil and key >= MOUSE_KEY_BASE
end

local function keyDown(key)
    return key ~= nil and key ~= 0 and isKeyDown(key)
end

function AimToggle.info(fmt, ...)
    print("[ReishiBalm] AimToggle: " .. string.format(fmt, ...))
end

function AimToggle.log(fmt, ...)
    if isDebugEnabled() then
        AimToggle.info(fmt, ...)
    end
end

-- Pure step, for the offline tests. Returns the force-aim value to restore, or nil to leave it alone.
--   st:    state table, kept between calls (empty table to start)
--   tick:  increasing tick count
--   primary, alt: the Aim key codes (0 = unbound)
--   primaryDown, altDown: whether each is held now
--   forceAim: the player's force-aim flag now
function AimToggle.step(st, tick, primary, alt, primaryDown, altDown, forceAim)
    local down = primaryDown or altDown
    if down and not st.down then
        -- Same order as GameKeyboard.whichKeyDown: the primary key wins if both are down.
        if primaryDown then
            st.holdIsMouse = isMouseKey(primary)
        else
            st.holdIsMouse = isMouseKey(alt)
        end
    elseif st.down and not down then
        st.releaseTick = tick
        st.releaseWasMouse = st.holdIsMouse
    end
    st.down = down

    local restore = nil
    if st.forceAim ~= nil and forceAim ~= st.forceAim
            and st.releaseWasMouse and st.releaseTick ~= nil
            and tick - st.releaseTick <= AimToggle.RELEASE_WINDOW_TICKS then
        restore = st.forceAim
        -- One release toggles once; don't let it undo a later change in the window.
        st.releaseWasMouse = false
    else
        st.forceAim = forceAim
    end
    return restore
end

local state = {}
local trackedPlayer = nil
local tick = 0
local apiMissing = false

local function reset()
    state = {}
    trackedPlayer = nil
end

local function onTick()
    tick = tick + 1
    if apiMissing then return end
    if not AimToggle.isOn() then
        if trackedPlayer then reset() end
        return
    end

    local core = getCore()
    if not core:isToggleToAim() then
        -- Vanilla clears force-aim itself when the option is off; just start fresh when it's turned back on.
        if trackedPlayer then reset() end
        return
    end

    -- Only player 1 uses keyboard and mouse (CharacterInputComponent.isParentAllowedKeyboardInput).
    local player = getSpecificPlayer(0)
    if not player or player:isDead() or player:getJoypadBind() ~= -1 then
        if trackedPlayer then reset() end
        return
    end
    if player ~= trackedPlayer then
        state = {}
        trackedPlayer = player
    end

    local ok, forceAim = pcall(player.isForceAim, player)
    if not ok then
        apiMissing = true
        AimToggle.info("IsoPlayer:isForceAim isn't available in this build; fix disabled. %s", tostring(forceAim))
        return
    end

    local primary = core:getKey("Aim")
    local alt = core:getAltKey("Aim")
    local restore = AimToggle.step(state, tick, primary, alt, keyDown(primary), keyDown(alt), forceAim)
    if restore ~= nil then
        player:setForceAim(restore)
        AimToggle.log("undid force-aim toggle from mouse release (kept %s)", tostring(restore))
    end
end

Events.OnTick.Add(onTick)

return AimToggle
