-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), death effects: in multiplayer, a zombie killed by a hit gets its death sound and
-- blood splatter on contact, as in single player, instead of once its body lands.
--
-- The bug (build 42, checked against builds 26486631 and 27379912): IsoGameCharacter.hitConsequences applies the
-- damage and, if the zombie is now dead, calls Kill(weapon, wielder) in single player. Kill -> IsoZombie.onKilled ->
-- DoDeath -> doDeathSplatterAndSounds plays HeadSmash / HeadSlice / HeadStab and splats the blood. On a multiplayer
-- client that branch skips Kill, so the zombie has no health but isn't killed yet. ZombieOnGroundState then calls
-- die(), which calls Kill, once the zombie is on the floor and its ragdoll has stopped. So the sound and blood wait
-- for the body to land.
--
-- The fix: OnWeaponHitCharacter fires just before the hit's damage is applied, so note the zombie there, and on the
-- next OnTick, if the hit left it dead and not yet killed, call Kill(weapon, wielder) as single player does. Vanilla's
-- die() and the server's death message skip Kill once it's done (isOnKillDone), so nothing plays twice.
--
-- Only zombies whose damage this client applies are covered: for a zombie another player's game controls, the
-- client ignores the damage (IsoZombie.hitConsequences, isRemoteZombie) and only learns of the death from the
-- server, so those keep vanilla's timing.

require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.DeathEffects = ReishiBalm.DeathEffects or {}
local DeathEffects = ReishiBalm.DeathEffects

-- Set to false from another mod to turn the fix off. The sandbox option ReishiBalm.DeathEffects turns it off too.
if DeathEffects.enabled == nil then
    DeathEffects.enabled = true
end

function DeathEffects.isOn()
    return DeathEffects.enabled and ReishiBalm.optionOn("DeathEffects")
end

function DeathEffects.info(fmt, ...)
    print("[ReishiBalm] DeathEffects: " .. string.format(fmt, ...))
end

function DeathEffects.log(fmt, ...)
    if isDebugEnabled() then
        DeathEffects.info(fmt, ...)
    end
end

-- Hits seen since the last tick: zombie -> { weapon = ..., wielder = ... }. The last hit on a zombie wins, as the
-- last hit is the one that kills it.
local pending = {}
local havePending = false
local apiMissing = false

-- OnWeaponHitCharacter(wielder, character, handWeapon, damage), from IsoGameCharacter.Hit before the damage.
function DeathEffects.onHit(wielder, target, weapon, damage)
    if apiMissing or not isClient() then return end
    if not target or not instanceof(target, "IsoZombie") then return end
    if not DeathEffects.isOn() then return end
    pending[target] = { weapon = weapon, wielder = wielder }
    havePending = true
end

local function killNow(zombie, hit)
    if zombie:isOnKillDone() or not zombie:isDead() then return false end
    if hit.weapon then
        zombie:Kill(hit.weapon, hit.wielder)
    else
        zombie:Kill(hit.wielder)
    end
    return true
end

function DeathEffects.onTick()
    if not havePending then return end
    local hits = pending
    pending = {}
    havePending = false
    if apiMissing or not DeathEffects.isOn() then return end
    for zombie, hit in pairs(hits) do
        local ok, result = pcall(killNow, zombie, hit)
        if not ok then
            apiMissing = true
            DeathEffects.info("couldn't kill a dead zombie early; fix disabled. %s", tostring(result))
            return
        end
        if result then
            DeathEffects.log("played death effects on hit for zombie %s", tostring(zombie:getOnlineID()))
        end
    end
end

Events.OnWeaponHitCharacter.Add(DeathEffects.onHit)
Events.OnTick.Add(DeathEffects.onTick)

return DeathEffects
