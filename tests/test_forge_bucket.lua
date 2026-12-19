-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the forge bucket tweak: LuaJIT with stubs for the sprite manager and PropertyContainer. They
-- check what the tweak does to the sprites' flags, not that the game's collision follows them: that's TESTING.md.
-- Run tests/run-tests.ps1.
local root = arg[1]
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
local handlers = {}
Events = { OnLoadedTileDefinitions = { Add = function(f) table.insert(handlers, f) end } }
IsoFlagType = { solidtrans = "solidtrans" }

local Props = {}
Props.__index = Props
local function newProps(pairs, flags)
    local p = setmetatable({ pairs = pairs or {}, flags = {} }, Props)
    for _, f in ipairs(flags or {}) do p.flags[f] = true end
    return p
end
function Props:get(name) return self.pairs[name] end
function Props:has(flag) return self.flags[flag] == true end
function Props:set(flag) self.flags[flag] = true end
function Props:unset(flag) self.flags[flag] = nil end

-- A sprite manager like the game's: getSprite adds an empty sprite for an unknown name.
local function newManager(defs)
    local m = { sprites = {}, added = {} }
    for name, props in pairs(defs) do m.sprites[name] = { getProperties = function() return props end } end
    function m:getSprite(name)
        if not self.sprites[name] then
            local props = newProps()
            self.sprites[name] = { getProperties = function() return props end }
            table.insert(self.added, name)
        end
        return self.sprites[name]
    end
    return m
end
local function vanillaManager()
    return newManager({
        crafted_01_39 = newProps({ GroupName = "Quench" }, { "solidtrans" }),
        crafted_01_55 = newProps({ GroupName = "Quench" }, { "solidtrans" }),
        crafted_01_18 = newProps({ GroupName = "Blacksmith" }, { "solidtrans" }),
    })
end
local function solid(m, name) return m:getSprite(name):getProperties():has("solidtrans") end

local printed = {}
local realPrint = print
print = function(s) table.insert(printed, s) end

require "ReishiBalm/ForgeBucket"
local ForgeBucket = ReishiBalm.ForgeBucket

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; realPrint("FAIL: " .. name) end
end
local function load(m)
    for _, f in ipairs(handlers) do f(m) end
end

check("handler registered on OnLoadedTileDefinitions", #handlers == 1)
check("enabled by default", ForgeBucket.enabled == true)

-- On (default): both bucket sprites lose solidtrans, the anvil keeps it.
SandboxVars = { ReishiBalm = {} }
local m = vanillaManager()
load(m)
check("E bucket walkable", not solid(m, "crafted_01_39"))
check("S bucket walkable", not solid(m, "crafted_01_55"))
check("anvil still solid", solid(m, "crafted_01_18"))
check("other properties kept", m:getSprite("crafted_01_39"):getProperties():get("GroupName") == "Quench")

-- A second world load in the same process: tile definitions loaded again with the flag (fresh), or the same sprites
-- kept (already removed). Either way, walkable, and nothing goes wrong.
load(m)
check("reload, same sprites: walkable", not solid(m, "crafted_01_39") and not solid(m, "crafted_01_55"))
local fresh = vanillaManager()
load(fresh)
check("reload, fresh sprites: walkable", not solid(fresh, "crafted_01_39") and not solid(fresh, "crafted_01_55"))

-- Option off at the next world load: the flags this file removed are put back.
SandboxVars = { ReishiBalm = { ForgeBucket = false } }
check("off: restores both", ForgeBucket.apply(fresh) == 2)
check("off: E bucket solid", solid(fresh, "crafted_01_39"))
check("off: S bucket solid", solid(fresh, "crafted_01_55"))
check("off again: nothing to restore", ForgeBucket.apply(fresh) == 0)

-- Off from the start: vanilla's flags untouched, and nothing added that wasn't there.
local untouched = vanillaManager()
check("off from the start: no change", ForgeBucket.apply(untouched) == 0)
check("off from the start: still solid", solid(untouched, "crafted_01_39") and solid(untouched, "crafted_01_55"))

-- Off, then a sprite vanilla didn't make solid: not made solid.
local open = newManager({
    crafted_01_39 = newProps({ GroupName = "Quench" }),
    crafted_01_55 = newProps({ GroupName = "Quench" }),
})
check("off: a sprite never removed isn't made solid", ForgeBucket.apply(open) == 0 and not solid(open, "crafted_01_39"))

-- Lua flag off: same as the option off.
SandboxVars = { ReishiBalm = {} }
ForgeBucket.enabled = false
local flagOff = vanillaManager()
check("enabled = false: no change", ForgeBucket.apply(flagOff) == 0 and solid(flagOff, "crafted_01_39"))
ForgeBucket.enabled = true

-- A sprite that isn't the bucket (a game update reused the name, or it's gone): left alone, logged.
printed = {}
local other = newManager({
    crafted_01_39 = newProps({ GroupName = "Something" }, { "solidtrans" }),
})
check("not the bucket: only the real one changed", ForgeBucket.apply(other) == 0)
check("not the bucket: still solid", solid(other, "crafted_01_39"))
check("missing sprite: added empty by getSprite, not made solid", not solid(other, "crafted_01_55"))
check("not the bucket: logged", #printed == 2 and printed[1]:find("crafted_01_39", 1, true) ~= nil)

-- An error from the game API is caught and logged, not thrown into the game's load.
printed = {}
local broken = { getSprite = function() error("boom") end }
local ok = pcall(handlers[1], broken)
check("API error caught", ok)
check("API error logged", #printed == 1 and printed[1]:find("stays solid", 1, true) ~= nil)
check("no manager: no error", pcall(handlers[1], nil))

print = realPrint
print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
