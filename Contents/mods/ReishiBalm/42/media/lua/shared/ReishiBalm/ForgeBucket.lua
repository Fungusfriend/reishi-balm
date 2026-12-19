-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), forge bucket: a gameplay tweak, not a bug fix. The bucket square of the Advanced Forge
-- can be walked through.
--
-- Vanilla (build 42, checked against build 27379912): the Advanced Forge (entity Advanced_Forge,
-- entity_forge_iii.txt) is built from tile sprites, and every one of them has the solidtrans flag in
-- newtiledefinitions.tiles, which blocks movement. The bucket is crafted_01_39 on the E-facing forge and
-- crafted_01_55 on the S-facing one (GroupName Quench). No other script or Lua uses those two sprites. Their
-- IsWaterCollector / waterMaxAmount properties are read only by the moveables Lua, and the forge has no FluidContainer
-- component, so they do nothing for the forge.
--
-- The tweak: on OnLoadedTileDefinitions, which IsoWorld.init fires on every world load after the tile definitions
-- load and before any chunk loads, it removes solidtrans from those two sprites. Squares cache their objects' flags
-- when a chunk loads, so changing the flag then reaches every forge, old ones included, with nothing saved. A tile
-- definition patch (.patch.tiles) can't do this: for an existing sprite it only adds properties.
--
-- The flag belongs to the sprite, which every square with that sprite shares, so it's set once per world load and the
-- sandbox option is read there: SandboxVars is filled before IsoWorld.init (SandboxOptions.load in single player and
-- on a server, from the server in ConnectToServerState on a client). Changing the option takes effect at the next
-- world load. IsoWorld.init disposes the sprite manager and LoadTileDefinitions builds new sprites, so each load
-- starts from vanilla's flags; in case a build keeps them, the option off also puts back a flag this file removed.
--
-- Shared, not client: the server runs its own collision and pathfinding for zombies, so it needs the same flags.
-- solidtrans isn't per character, so zombies can walk through the bucket too.

require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.ForgeBucket = ReishiBalm.ForgeBucket or {}
local ForgeBucket = ReishiBalm.ForgeBucket

-- Set to false from another mod to turn the tweak off. The sandbox option ReishiBalm.ForgeBucket turns it off too.
-- Both are read when a world loads.
if ForgeBucket.enabled == nil then
    ForgeBucket.enabled = true
end

-- The bucket sprites, and the GroupName they must have: a guard against a game update reusing a sprite name.
ForgeBucket.SPRITES = { "crafted_01_39", "crafted_01_55" }
ForgeBucket.GROUP = "Quench"

function ForgeBucket.isOn()
    return ForgeBucket.enabled and ReishiBalm.optionOn("ForgeBucket")
end

function ForgeBucket.info(fmt, ...)
    print("[ReishiBalm] ForgeBucket: " .. string.format(fmt, ...))
end

function ForgeBucket.log(fmt, ...)
    if isDebugEnabled() then
        ForgeBucket.info(fmt, ...)
    end
end

-- Sprite names whose solidtrans this file removed since the Lua was loaded.
local removed = {}

-- Removes (tweak on) or restores (tweak off) solidtrans on each bucket sprite. Returns the number of sprites changed.
-- getSprite(name) adds an empty sprite when the name is unknown; one without the expected GroupName is left alone.
function ForgeBucket.apply(manager)
    local on = ForgeBucket.isOn()
    local changed = 0
    for _, name in ipairs(ForgeBucket.SPRITES) do
        local sprite = manager and manager:getSprite(name)
        local props = sprite and sprite:getProperties()
        if not props or props:get("GroupName") ~= ForgeBucket.GROUP then
            ForgeBucket.info("sprite %s isn't the forge bucket in this build; left alone", name)
        elseif on then
            if props:has(IsoFlagType.solidtrans) then
                props:unset(IsoFlagType.solidtrans)
                removed[name] = true
                changed = changed + 1
            end
        elseif removed[name] then
            props:set(IsoFlagType.solidtrans)
            removed[name] = nil
            changed = changed + 1
        end
    end
    ForgeBucket.log("%s: changed %d sprite(s)", on and "walkable" or "solid", changed)
    return changed
end

function ForgeBucket.onLoadedTileDefinitions(manager)
    local ok, result = pcall(ForgeBucket.apply, manager)
    if not ok then
        ForgeBucket.info("couldn't change the bucket sprites; it stays solid. %s", tostring(result))
    end
end

Events.OnLoadedTileDefinitions.Add(ForgeBucket.onLoadedTileDefinitions)

return ForgeBucket
