-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), reload speed: no error when reloading a revolver or shotgun without an ammo strap.
--
-- The bug (build 42.22, ISReloadWeaponAction.setReloadSpeed): since 42.22.0 the fast-reload check also runs when a
-- worn item has the ReloadFastMagazines tag (ALICE belt and suspenders, chest rigs, shoulder holster). For a gun
-- that doesn't take magazines it then reads the ammo strap slot's item name without checking that a strap is worn:
--     strap:getClothingItemName() == "AmmoStrap_Bullets"     (and "AmmoStrap_Shells" for shotguns)
-- With no strap that errors. setReloadSpeed is called from ISReloadWeaponAction:initVars, so the reload starts
-- without its ammo count and update() errors every frame until it ends. The server runs initVars too.
--
-- The fix: ReloadSpeedVanilla.lua holds vanilla's function with the two nil checks added (it's The Indie Stone's
-- code, so it isn't GPL). At load, this file runs vanilla's setReloadSpeed once on a stand-in character in the
-- failing state. Only if that fails on the ammo strap is vanilla's function replaced, so a game update that fixes
-- the bug, or changes the function, turns this fix off instead of overwriting the new code.

require "TimedActions/ISReloadWeaponAction"
require "ReishiBalm/ReloadSpeedVanilla"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.ReloadSpeed = ReishiBalm.ReloadSpeed or {}
local ReloadSpeed = ReishiBalm.ReloadSpeed

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.ReloadSpeed turns it off too.
if ReloadSpeed.enabled == nil then
    ReloadSpeed.enabled = true
end

function ReloadSpeed.isOn()
    return ReloadSpeed.enabled and ReishiBalm.optionOn("ReloadSpeed")
end

function ReloadSpeed.info(fmt, ...)
    print("[ReishiBalm] ReloadSpeed: " .. string.format(fmt, ...))
end

function ReloadSpeed.log(fmt, ...)
    if isDebugEnabled() then
        ReloadSpeed.info(fmt, ...)
    end
end

-- Runs setReloadSpeed on a stand-in character: no ammo strap worn, a worn ReloadFastMagazines item, and a gun
-- that takes neither magazines nor shells (a revolver). Returns
--   "buggy"    it failed on the missing strap: the bug is there
--   "fixed"    it ran: the bug is gone
--   "unknown"  it failed some other way (the function changed); second value is the error
function ReloadSpeed.probe(setReloadSpeed)
    local gun = {}
    function gun:getAmmoType() return nil end
    function gun:getMagazineType() return nil end
    local moodles = {}
    function moodles:getMoodleLevel() return 0 end
    local chr = {}
    function chr:getPerkLevel() return 0 end
    function chr:getMoodles() return moodles end
    function chr:getPrimaryHandItem() return gun end
    function chr:getWornItem() return nil end
    function chr:hasEquippedTag() return false end
    function chr:hasWornTag(tag) return tag == ItemTag.RELOAD_FAST_MAGAZINES end
    function chr:getVehicle() return nil end
    function chr:setVariable() end

    local ok, err = pcall(setReloadSpeed, chr, false)
    if ok then return "fixed" end
    local msg = tostring(err)
    -- Kahlua: "attempted index: getClothingItemName of non-table: null". LuaJIT (offline tests): "... local 'strap'".
    if string.find(msg, "getClothingItemName", 1, true) or string.find(msg, "'strap'", 1, true) then
        return "buggy"
    end
    return "unknown", msg
end

local vanilla = ISReloadWeaponAction.setReloadSpeed
local state, err = ReloadSpeed.probe(vanilla)
ReloadSpeed.state = state

if state == "buggy" then
    local fixed = ReloadSpeed.fixedSetReloadSpeed
    ISReloadWeaponAction.setReloadSpeed = function(character, rack)
        if ReloadSpeed.isOn() then
            return fixed(character, rack)
        end
        return vanilla(character, rack)
    end
    ReloadSpeed.log("vanilla setReloadSpeed has the ammo strap bug; using the fixed copy")
elseif state == "fixed" then
    ReloadSpeed.info("vanilla setReloadSpeed no longer has the ammo strap bug; fix not applied (it can be removed)")
else
    ReloadSpeed.info("vanilla setReloadSpeed has changed; fix not applied. Probe error: %s", tostring(err))
end

return ReloadSpeed
