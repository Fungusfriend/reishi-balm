-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the death effects fix: LuaJIT with stubs for the game API, and a model of vanilla's hit and death
-- code (IsoGameCharacter.Hit / hitConsequences / Kill / die, ZombieOnGroundState, builds 26486631 and 27379912).
-- Run tests/run-tests.ps1.
local root = arg[1]
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
local client = true
isClient = function() return client end
local handlers = {}
local function event(name)
    return { Add = function(f) handlers[name] = handlers[name] or {}; table.insert(handlers[name], f) end }
end
Events = { OnTick = event("OnTick"), OnWeaponHitCharacter = event("OnWeaponHitCharacter") }
local function trigger(name, ...)
    for _, f in ipairs(handlers[name] or {}) do f(...) end
end

local tick = 0
local Zombie = {}
Zombie.__index = Zombie
local function newZombie(health, remote)
    return setmetatable({ health = health, remote = remote, onKillDone = false, effects = 0, effectsTick = nil,
        killArgs = nil, isZombie = true }, Zombie)
end
function Zombie:isDead() return self.health <= 0 end
function Zombie:isOnKillDone() return self.onKillDone end
function Zombie:getOnlineID() return 1 end
-- Kill: setHealth(0), then onKilled (OnZombieDead, DoDeath -> doDeathSplatterAndSounds) once.
function Zombie:Kill(a, b)
    self.health = 0
    if self.onKillDone then return end
    self.killArgs = { a, b }
    self.effects = self.effects + 1
    self.effectsTick = tick
    self.onKillDone = true
end
instanceof = function(o, cls)
    if cls == "IsoZombie" then return type(o) == "table" and o.isZombie == true end
    return false
end

-- Vanilla model ---------------------------------------------------------------
-- IsoGameCharacter.Hit: the Lua event, then the damage (skipped for a remote zombie on a client), then
-- hitConsequences: a dead zombie is killed at once in single player, not on a multiplayer client.
local function vanillaHit(wielder, zombie, weapon, damage)
    trigger("OnWeaponHitCharacter", wielder, zombie, weapon, damage)
    if not (client and zombie.remote) then
        zombie.health = math.max(0, zombie.health - damage)
    end
    zombie.attackedBy = wielder
    if zombie:isDead() and not zombie.onKillDone and not client then
        zombie:Kill(weapon, wielder)
    end
end
-- ZombieOnGroundState: once on the floor (ragdoll settled), a dead zombie dies: Kill(attackedBy) unless done.
local function vanillaLand(zombie)
    if zombie:isDead() and not zombie.onKillDone then zombie:Kill(zombie.attackedBy) end
end
local function frame(n)
    for _ = 1, (n or 1) do
        tick = tick + 1
        trigger("OnTick")
    end
end

require "ReishiBalm/DeathEffects"
local DeathEffects = ReishiBalm.DeathEffects

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end

local player, axe = { name = "player" }, { name = "axe" }

-- Repro: the vanilla model without the fix plays the effects on landing.
DeathEffects.enabled = false
local z = newZombie(1)
vanillaHit(player, z, axe, 2); frame(5)
check("vanilla client: no effects before landing", z.effects == 0)
vanillaLand(z)
check("vanilla client: effects on landing", z.effects == 1 and z.effectsTick == tick)
DeathEffects.enabled = true

-- Lethal hit on a client: effects on the next tick, with the hit's weapon and wielder, once.
z = newZombie(1)
vanillaHit(player, z, axe, 2)
check("not killed during the event", z.effects == 0)
local hitTick = tick
frame()
check("killed on the next tick", z.effects == 1 and z.effectsTick == hitTick + 1)
check("Kill(weapon, wielder)", z.killArgs[1] == axe and z.killArgs[2] == player)
frame(5); vanillaLand(z)
check("landing doesn't repeat the effects", z.effects == 1)
vanillaHit(player, z, axe, 2); frame()
check("hitting the dead body doesn't repeat them", z.effects == 1)

-- Non-lethal hit: nothing, and the kill later plays on its own hit.
z = newZombie(5)
vanillaHit(player, z, axe, 2); frame()
check("non-lethal hit: no kill", z.effects == 0 and not z.onKillDone)
vanillaHit(player, z, axe, 4); frame()
check("second, lethal hit: killed", z.effects == 1)

-- Two hits on one zombie in one frame: the last one's weapon is used, Kill once.
z = newZombie(1)
local knife = { name = "knife" }
vanillaHit(player, z, axe, 0)
vanillaHit(player, z, knife, 2)
frame()
check("two hits in a frame: once", z.effects == 1)
check("two hits in a frame: last weapon", z.killArgs[1] == knife)

-- Several zombies in one swing.
local z1, z2, z3 = newZombie(1), newZombie(1), newZombie(9)
vanillaHit(player, z1, axe, 2); vanillaHit(player, z2, axe, 2); vanillaHit(player, z3, axe, 2)
frame()
check("multi-hit: both dead ones killed", z1.effects == 1 and z2.effects == 1)
check("multi-hit: live one left", z3.effects == 0)

-- No weapon: Kill(wielder).
z = newZombie(1)
vanillaHit(player, z, nil, 2); frame()
check("no weapon: Kill(wielder)", z.effects == 1 and z.killArgs[1] == player and z.killArgs[2] == nil)

-- Remote zombie: the client applies no damage, so it's left to the server's death message.
z = newZombie(1, true)
vanillaHit(player, z, axe, 2); frame()
check("remote zombie: untouched", z.effects == 0 and not z.onKillDone)

-- Already killed by something else before the tick.
z = newZombie(1)
vanillaHit(player, z, axe, 2)
z:Kill(player)
frame()
check("already killed: not again", z.effects == 1)

-- A pending hit doesn't linger: a zombie that dies later isn't killed by this fix.
z = newZombie(5)
vanillaHit(player, z, axe, 2); frame()
z.health = 0; frame()
check("death without a hit this tick: left to vanilla", z.effects == 0)

-- Not a zombie (a player or animal hit): ignored.
local other = { isZombie = false, health = 0 }
vanillaHit(player, newZombie(9), axe, 0)
trigger("OnWeaponHitCharacter", player, other, axe, 5)
frame()
check("non-zombie ignored", other.killArgs == nil)

-- Single player: vanilla already kills on contact; the fix records nothing.
client = false
z = newZombie(1)
vanillaHit(player, z, axe, 2)
check("single player: vanilla kills on contact", z.effects == 1 and z.effectsTick == tick)
frame()
check("single player: once", z.effects == 1)
client = true

-- Disabled flag, and option turned off between the hit and the tick.
DeathEffects.enabled = false
z = newZombie(1)
vanillaHit(player, z, axe, 2); frame()
check("disabled: vanilla timing", z.effects == 0)
DeathEffects.enabled = true
z = newZombie(1)
vanillaHit(player, z, axe, 2)
SandboxVars = { ReishiBalm = { DeathEffects = false } }
frame()
check("option off before the tick: nothing", z.effects == 0)

-- Sandbox option off: vanilla; back on: fixed.
z = newZombie(1)
vanillaHit(player, z, axe, 2); frame()
check("sandbox off: vanilla timing", z.effects == 0)
SandboxVars = { ReishiBalm = { DeathEffects = true } }
z = newZombie(1)
vanillaHit(player, z, axe, 2); frame()
check("sandbox on: fixed", z.effects == 1)
SandboxVars = nil

-- Kill throwing (API changed): logged once, fix off, nothing else breaks.
local printed = {}
local realPrint = print
print = function(s) table.insert(printed, s) end
z = newZombie(1)
---@diagnostic disable-next-line: duplicate-set-field
z.Kill = function() error("no such method") end
vanillaHit(player, z, axe, 2)
local ok = pcall(frame)
print = realPrint
check("Kill error: tick doesn't throw", ok)
check("Kill error: logged once", #printed == 1 and printed[1]:find("fix disabled", 1, true) ~= nil)
z = newZombie(1)
vanillaHit(player, z, axe, 2); frame()
check("Kill error: fix stays off", z.effects == 0)

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
