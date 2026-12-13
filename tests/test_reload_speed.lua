-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the reload speed fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- With the game's media/lua path as arg[2], they load the game's own ISReloadWeaponAction.lua (from the install,
-- not from this repo) and compare the fix with it. Without it, a model of the bug stands in for vanilla.
local root, gameLua = arg[1], arg[2]
if gameLua == "" then gameLua = nil end
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
local printed = {}
local realPrint = print
print = function(s) table.insert(printed, s) end
ItemTag = { RELOAD_FAST_SHELLS = "ReloadFastShells", RELOAD_FAST_BULLETS = "ReloadFastBullets",
    RELOAD_FAST_MAGAZINES = "ReloadFastMagazines" }
AmmoType = { SHOTGUN_SHELLS = "ShotgunShells", BULLETS_38 = "Bullets38", BULLETS_9MM = "Bullets9mm" }
ItemBodyLocation = { AMMO_STRAP = "AmmoStrap" }
Perks = { Reloading = "Reloading" }
MoodleType = { PANIC = "Panic" }
local noop = { Add = function() end }
Events = setmetatable({}, { __index = function() return noop end })
Hook = { Attack = noop }
ISBaseTimedAction = { derive = function(self, name) return { Type = name } end }
package.preload["TimedActions/ISBaseTimedAction"] = function() return ISBaseTimedAction end

if gameLua then
    package.path = gameLua .. "/shared/?.lua;" .. package.path
else
    -- Model of the 42.22 bug: the strap name is read for revolvers and shotguns whether or not a strap is worn.
    package.preload["TimedActions/ISReloadWeaponAction"] = function()
        ISReloadWeaponAction = {}
        function ISReloadWeaponAction.setReloadSpeed(character, rack)
            local speed = 0.8 + character:getPerkLevel(Perks.Reloading) * (rack and 0.04 or 0.10)
            if not rack then speed = speed - character:getMoodles():getMoodleLevel(MoodleType.PANIC) * 0.05 end
            local gun = character:getPrimaryHandItem()
            local strap = character:getWornItem(ItemBodyLocation.AMMO_STRAP)
            local fast = false
            if gun and character:hasWornTag(ItemTag.RELOAD_FAST_MAGAZINES) and not gun:getMagazineType() then
                fast = strap:getClothingItemName() == "AmmoStrap_Bullets"
            end
            if fast then speed = speed * 1.15 end
            character:setVariable("ReloadSpeed", speed)
        end
        return ISReloadWeaponAction
    end
end
require "TimedActions/ISReloadWeaponAction"
local vanilla = ISReloadWeaponAction.setReloadSpeed

-- A character. o: perk, panic, gun ("revolver", "shotgun", "pistol" or nil), strap (clothing item name or nil),
-- equipped / worn (tag lists), driver (bool).
local guns = {
    revolver = { ammo = AmmoType.BULLETS_38 },
    shotgun = { ammo = AmmoType.SHOTGUN_SHELLS },
    pistol = { ammo = AmmoType.BULLETS_9MM, mag = "Base.9mmClip" },
}
local function makeChar(o)
    local c = { o = o }
    local gun = o.gun and {
        getAmmoType = function() return guns[o.gun].ammo end,
        getMagazineType = function() return guns[o.gun].mag end,
    }
    local strap = o.strap and {
        getClothingItem = function() return {} end,
        getClothingItemName = function() return o.strap end,
    }
    local function has(list, tag)
        for _, t in ipairs(list or {}) do if t == tag then return true end end
        return false
    end
    local vehicle = o.driver ~= nil and { getDriver = function() return o.driver and c or {} end }
    function c:getPerkLevel() return o.perk or 0 end
    function c:getMoodles() return { getMoodleLevel = function() return o.panic or 0 end } end
    function c:getPrimaryHandItem() return gun end
    function c:getWornItem(loc) assert(loc == ItemBodyLocation.AMMO_STRAP); return strap end
    function c:hasEquippedTag(tag) return has(o.equipped, tag) end
    function c:hasWornTag(tag) return has(o.worn, tag) end
    function c:getVehicle() return vehicle end
    function c:setVariable(name, v) assert(name == "ReloadSpeed"); self.speed = v end
    return c
end
local function speedWith(fn, o, rack)
    local c = makeChar(o)
    local ok, err = pcall(fn, c, rack)
    return ok and c.speed or nil, err
end

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; realPrint("FAIL: " .. name) end
end

-- The bug is there before the fix loads.
local aliceRevolver = { gun = "revolver", worn = { ItemTag.RELOAD_FAST_MAGAZINES }, perk = 3 }
local aliceShotgun = { gun = "shotgun", worn = { ItemTag.RELOAD_FAST_MAGAZINES }, perk = 3 }
check("vanilla: revolver with ALICE belt errors", speedWith(vanilla, aliceRevolver, false) == nil)
if gameLua then
    check("vanilla: shotgun with ALICE belt errors", speedWith(vanilla, aliceShotgun, false) == nil)
end

require "ReishiBalm/ReloadSpeed"
local ReloadSpeed = ReishiBalm.ReloadSpeed
local fixed = ISReloadWeaponAction.setReloadSpeed

check("probe finds the bug", ReloadSpeed.state == "buggy")
check("vanilla replaced", fixed ~= vanilla)
check("no output when the bug is found (debug off)", #printed == 0)

-- The reported cases: no error, plain speed (0.8 + 3 * 0.10).
local s = speedWith(fixed, aliceRevolver, false)
check("revolver with ALICE belt: no error", s ~= nil)
check("revolver with ALICE belt: normal speed", s and math.abs(s - 1.1) < 1e-9)
if gameLua then
    s = speedWith(fixed, aliceShotgun, false)
    check("shotgun with ALICE belt: no error, normal speed", s and math.abs(s - 1.1) < 1e-9)
    check("racking with ALICE belt: no error", speedWith(fixed, aliceRevolver, true) ~= nil)
end

-- Against the game's code: the same speed as vanilla in every state vanilla handles, and in the states it errors
-- on, the speed vanilla gives when a strap of another kind is worn (the strap doesn't count, as with none).
if gameLua then
    local tagSets = { {}, { ItemTag.RELOAD_FAST_SHELLS }, { ItemTag.RELOAD_FAST_BULLETS },
        { ItemTag.RELOAD_FAST_MAGAZINES } }
    local same, total, errored = true, 0, 0
    for _, gun in ipairs({ "revolver", "shotgun", "pistol", false }) do
    for _, strap in ipairs({ false, "AmmoStrap_Bullets", "AmmoStrap_Shells" }) do
    for _, equipped in ipairs(tagSets) do
    for _, worn in ipairs(tagSets) do
    for _, rack in ipairs({ false, true }) do
    for _, driver in ipairs({ "none", true, false }) do
        local o = { gun = gun or nil, strap = strap or nil, equipped = equipped, worn = worn, perk = 4, panic = 2 }
        if driver ~= "none" then o.driver = driver end
        local want = speedWith(vanilla, o, rack)
        if want == nil then
            errored = errored + 1
            local other = {}
            for k, v in pairs(o) do other[k] = v end
            other.strap = "AmmoStrap_Other"
            want = speedWith(vanilla, other, rack)
        end
        local got = speedWith(fixed, o, rack)
        total = total + 1
        if got == nil or got ~= want then
            same = false
            realPrint(string.format("  differs: gun=%s strap=%s eq=%s worn=%s rack=%s driver=%s want=%s got=%s",
                tostring(o.gun), tostring(o.strap), tostring(equipped[1]), tostring(worn[1]), tostring(rack),
                tostring(driver), tostring(want), tostring(got)))
        end
    end end end end end end
    check(string.format("matches vanilla in all %d states (%d of them vanilla errors on)", total, errored), same)
    check("some states error in vanilla", errored > 0)
end

-- Turned off: vanilla's behaviour, error included.
ReloadSpeed.enabled = false
check("disabled: vanilla runs", speedWith(fixed, aliceRevolver, false) == nil)
ReloadSpeed.enabled = true
check("re-enabled", speedWith(fixed, aliceRevolver, false) ~= nil)
SandboxVars = { ReishiBalm = { ReloadSpeed = false } }
check("sandbox off: vanilla runs", speedWith(fixed, aliceRevolver, false) == nil)
SandboxVars = { ReishiBalm = { ReloadSpeed = true } }
check("sandbox on: fixed", speedWith(fixed, aliceRevolver, false) ~= nil)
SandboxVars = nil

-- probe on its own
check("probe: fixed function", ReloadSpeed.probe(ReloadSpeed.fixedSetReloadSpeed) == "fixed")
local st, err = ReloadSpeed.probe(function(c) c:someNewMethod() end)
check("probe: changed function", st == "unknown" and err ~= nil)
check("probe: Kahlua's message", ReloadSpeed.probe(function()
    error("attempted index: getClothingItemName of non-table: null") end) == "buggy")

realPrint(string.format("%d/%d passed%s", count - fails, count, gameLua and "" or " (game's Lua not checked)"))
os.exit(fails == 0 and 0 or 1)
