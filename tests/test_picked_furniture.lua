-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the picked furniture fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- They need the game's media/lua path as arg[2], and run the fix through the game's own ISMoveableCursor.lua,
-- ISMoveablesAction.lua, and ISMoveableSpriteProps.lua (from the install, not from this repo). Without it they're
-- skipped. What reads sprites or changes the world is a model: ISMoveableSpriteProps.new, canPlaceMoveable,
-- placeMoveableInternal, and pickUpMoveableInternal.
---@type string, string?
local root, gameLua = arg[1], arg[2]
if not gameLua or gameLua == "" then
    print("skipped: needs the game's Lua")
    os.exit(0)
end
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. root .. "/server/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
getDebug = function() return false end
getText = function(key, ...) return key end
isClient = function() return false end
isServer = function() return false end
showDebugInfoInChat = function(message) end
sendRemoveItemFromContainer = function(container, item) end
getPlayerRadialMenu = function(player) return nil end
buildUtil = { setHaveConstruction = function(square, value) end }
KeybindId = { ROTATE_BUILDING = "Rotate" }
ISMoveableDefinitions = { cheat = false }
IsoFlagType = { WindowN = "WindowN", WindowW = "WindowW" }
IsoGridSquare = { ignoreBlockingSprites = { add = function(self, name) end } }
UIFont = { Small = "Small", Medium = "Medium" }
getCore = function()
    return {
        getGoodHighlitedColor = function() return {} end,
        getBadHighlitedColor = function() return {} end,
        isKey = function(_, id, key) return key == id end,
    }
end
local function event() return { Add = function(f) end } end
Events = setmetatable({}, { __index = event })
instanceof = function(object, class)
    return type(object) == "table" and object.classes ~= nil and object.classes[class] == true
end

local function derive(self, name)
    local o = setmetatable({}, { __index = self })
    o.Type = name
    return o
end
ISBaseTimedAction = {
    derive = derive,
    new = function(class, character) return setmetatable({ character = character }, { __index = class }) end,
}
ISBuildingObject = { derive = derive, init = function(self) end }
package.preload["TimedActions/ISBaseTimedAction"] = function() return ISBaseTimedAction end
package.preload["BuildingObjects/ISBuildingObject"] = function() return ISBuildingObject end

-- Sprites: "big_..." ones are part of a grid of several tiles; the first is its anchor.
local sprites = {}
local grid = {}
getSprite = function(name)
    if not sprites[name] then
        sprites[name] = {
            getName = function() return name end,
            getSpriteGrid = function() return name:find("^big_") and grid or nil end,
            getProperties = function() return { has = function(_, flag) return false end } end,
        }
    end
    return sprites[name]
end
grid.getAnchorSprite = function() return getSprite("big_0") end
grid.getSprite = function(_, x, y) return getSprite("big_0") end

package.preload["Moveables/ISMoveableSpriteProps"] = function()
    dofile(gameLua .. "/shared/Moveables/ISMoveableSpriteProps.lua")
end
package.preload["Moveables/ISMoveablesAction"] = function()
    dofile(gameLua .. "/shared/Moveables/ISMoveablesAction.lua")
end
package.preload["BuildingObjects/ISMoveableCursor"] = function()
    dofile(gameLua .. "/server/BuildingObjects/ISMoveableCursor.lua")
end
require "Moveables/ISMoveableSpriteProps"
require "Moveables/ISMoveablesAction"
require "BuildingObjects/ISMoveableCursor"

-- The world, and the character ------------------------------------------------
local held = {}      -- the main inventory, in order
local hand           -- the item in the primary hand
local world = {}     -- square -> the item placed there
local pickUpError    -- set to make picking up fail
local inventory = {}
function inventory:getItems()
    return { size = function() return #held end, get = function(_, i) return held[i + 1] end }
end
function inventory:getItemById(id)
    for _, item in ipairs(held) do
        if item.id == id then return item end
        if item.inside and item.inside.id == id then return item.inside end
    end
end
function inventory:Remove(item)
    for i, other in ipairs(held) do
        if other == item then table.remove(held, i) return end
    end
end

local nextId = 0
local function item(name, sprite, class)
    nextId = nextId + 1
    local o = { id = nextId, name = name, sprite = sprite, classes = { [class or "Moveable"] = true } }
    o.getID = function() return o.id end
    o.getWorldSprite = function() return sprite end
    o.getFullType = function() return "Moveables." .. tostring(sprite) end
    o.getContainer = function() return o.container or inventory end
    return o
end

local character = {
    classes = { IsoGameCharacter = true },
    getInventory = function() return inventory end,
    getPrimaryHandItem = function() return hand end,
    getSecondaryHandItem = function() return nil end,
    getPlayerNum = function() return 0 end,
    isTimedActionInstant = function() return true end,
    getCharacterActions = function() return { isEmpty = function() return false end } end,
}
getSpecificPlayer = function(player) return character end

local function square(name)
    return { name = name, classes = { IsoGridSquare = true }, isCouldSee = function(_, player) return true end }
end
local squares = {}
for i = 1, 6 do squares[i] = square("square " .. i) end
getCell = function()
    return {
        getGridSquare = function(_, x, y, z) return squares[x] end,
        getDrag = function(_, player) return nil end,
    }
end

-- Models of what reads sprites or changes the world. "lamp_0" and "lamp_1" are two faces of one lamp.
---@diagnostic disable-next-line: duplicate-set-field
ISMoveableSpriteProps.new = function(_sprite)
    local sprite = type(_sprite) == "string" and getSprite(_sprite) or _sprite
    local o = setmetatable({}, { __index = ISMoveableSpriteProps })
    if not sprite then return o end
    o.sprite, o.spriteName, o.isMoveable = sprite, sprite:getName(), true
    o.spriteProps = sprite:getProperties()
    o.isMultiSprite = sprite:getSpriteGrid() ~= nil
    return o
end
ISMoveableSpriteProps.hasFaces = function(self) return false end
ISMoveableSpriteProps.getFaces = function(self) return {} end
ISMoveableSpriteProps.getFaceDirectionFromSpriteName = function(self, _face) return nil end
ISMoveableSpriteProps.getYOffsetCursor = function(self) return 0 end
ISMoveableSpriteProps.walkToAndEquip = function(self, _character, _square, _mode, _origSpriteName) return true end
ISMoveableSpriteProps.canPlaceMoveable = function(self, _character, _square, _item) return true end
ISMoveableSpriteProps.canPlaceMoveableInternal = function(self, _character, _square, _item, _forceTypeObject)
    return true
end
ISMoveableSpriteProps.placeMoveableInternal = function(self, _character, _square, _item, _spriteName)
    world[_square] = _item
end
ISMoveableSpriteProps.findOnSquare = function(self, _square, _spriteName) return world[_square] end
ISMoveableSpriteProps.pickUpMoveableInternal = function(self, _character, _square, _object, _sprInstance, _spriteName,
                                                        _createItem, _rotating)
    if pickUpError then error("boom") end
    held[#held + 1] = _object
    world[_square] = nil
    return _object
end
ISMoveableCursor.setInfoPanel = function(self, _square, _object, _moveProps, _customTexture) end
ISMoveableCursor.setMoveableMode = function(self, _mode) ISMoveableCursor.mode[self.player] = _mode end
local queued
ISTimedActionQueue = { add = function(action) queued = action end, clear = function(_character) end }

-- Checks --------------------------------------------------------------------
local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end

local function cursor(initial)
    local c = ISMoveableCursor:new(character)
    c:setMoveableMode("place")
    if initial then c:tryInitialItem(initial) end
    return c
end
-- What the cursor shows on a square.
local function shows(c, n)
    if not c:isValid(squares[n]) then return nil end
    return c.objectListCache[c.objectIndex].object
end
-- Clicks a square and lets the action finish. Returns what's placed there.
local function click(c, n)
    queued = nil
    world[squares[n]] = nil
    c:create(n, 0, 0)
    if queued then queued:complete() end
    return world[squares[n]]
end
local function rotate(on, sprite)
    ISMoveableSpriteProps.new(sprite):rotateMoveable(character, on, sprite)
end

local a, b, c = item("A", "radio_0"), item("B", "radio_0"), item("C", "radio_0")
local other = item("Other", "lamp_0")
local apple = item("Apple", nil, "Food")

-- Vanilla, without the fix: the bug is there.
held = { a, other, b, c }
local cur = cursor(b)
check("vanilla: the first one shows, not the picked one", shows(cur, 1) == a)
check("vanilla: another square shows the last one", shows(cur, 2) == c)
check("vanilla: the first one is placed", click(cur, 2) == a)
held, world = { a, c }, { [squares[1]] = b }
rotate(squares[1], "radio_0")
check("vanilla: rotating swaps in a carried one", world[squares[1]] == a)

require "ReishiBalm/PickedFurnitureCursor"
local PickedFurniture = ReishiBalm.PickedFurniture

-- Right-click or drag: the picked one shows on every square, and is placed.
for _, picked in ipairs({ a, b, c }) do
    held, world = { a, other, b, c }, {}
    cur = cursor(picked)
    check(picked.name .. " picked: shows", shows(cur, 1) == picked)
    check(picked.name .. " picked: another square", shows(cur, 2) == picked)
    cur:isValid(nil)
    check(picked.name .. " picked: off the map and back", shows(cur, 3) == picked)
    check(picked.name .. " picked: placed", click(cur, 3) == picked)
    check(picked.name .. " picked: the others stay", #held == 3 and inventory:getItemById(picked.id) == nil)
    local nextOne = shows(cur, 4)
    check(picked.name .. " placed: the next one looks the same", nextOne ~= nil and nextOne.sprite == "radio_0")
    check(picked.name .. " placed: the next one shown is placed", click(cur, 4) == nextOne)
end

-- R goes through all of them, and the cursor stays on each.
held, world = { a, other, b, c }, {}
cur = cursor()
local seen = {}
for i = 1, 5 do
    seen[i] = shows(cur, 1).name
    check("R, press " .. i .. ": stays on another square", shows(cur, 2).name == seen[i])
    check("R, press " .. i .. ": and back", shows(cur, 1).name == seen[i])
    cur:rotateKey("Rotate")
end
check("R goes through every item", table.concat(seen, " ") == "A Other B C A")
cur = cursor(b)
shows(cur, 1)
cur:rotateKey("some other key")
check("another key: same item", shows(cur, 2) == b)
cur:rotateKey("Rotate")
check("R, then another square at once: the next one", shows(cur, 3) == c)
check("R: placed", click(cur, 3) == c)

-- The inventory changes between the click and the end of the action.
held, world = { a, b }, {}
cur = cursor(b)
shows(cur, 1)
cur:create(1, 0, 0)
held = { c, a, b }
queued:complete()
check("inventory changed: the picked one is placed", world[squares[1]] == b)
held, world = { a, b }, {}
cur = cursor(b)
shows(cur, 1)
cur:create(1, 0, 0)
held = { a }
queued:complete()
check("picked one gone: nothing is placed", world[squares[1]] == nil and #held == 1)
held, hand = { a, b }, b
queued:complete()
check("picked one in a hand: nothing is placed", world[squares[1]] == nil and #held == 2)
hand = nil
local bag = item("Bag", nil, "InventoryContainer")
bag.inside, b.container = b, {}
held = { a, bag }
queued:complete()
check("picked one in a bag: nothing is placed", world[squares[1]] == nil and #held == 2)
b.container = nil

-- Into a hand between the last look and the click: no action, and no error.
held, world, queued = { a, b }, {}, nil
cur = cursor(b)
shows(cur, 1)
hand = b
cur:create(1, 0, 0)
check("in a hand before the click: no action", queued == nil)
check("in a hand before the click: the other one shows next", shows(cur, 1) == a)
hand = nil

-- In multiplayer, the server's item is another object with the same ID.
held, world = { a, b }, {}
local sent = item("B", "radio_0")
sent.id = b.id
ISMoveablesAction:new(character, squares[1], "place", "radio_0", nil, nil, sent, nil):complete()
check("server: found by ID", world[squares[1]] == b)

-- Rotating.
held, world = { a, c }, { [squares[1]] = b }
rotate(squares[1], "radio_0")
check("rotated: the same one", world[squares[1]] == b)
check("rotated: the others are still carried", #held == 2 and held[1] == a and held[2] == c)
check("after rotating: vanilla's pick", ISMoveableSpriteProps:findInInventory(character, "radio_0") == a)
pickUpError = true
local ok, err = pcall(rotate, squares[1], "radio_0")
check("vanilla errors: rethrown", not ok and tostring(err):find("boom") ~= nil)
pickUpError = nil
ISMoveableSpriteProps.new("radio_0"):pickUpMoveable(character, squares[1], true, true)
check("after an error: picking up picks nothing", ISMoveableSpriteProps:findInInventory(character, "radio_0") == a)

-- Several tiles: left to vanilla.
local big1, big2 = item("Big 1", "big_0"), item("Big 2", "big_1")
check("one tile", PickedFurniture.isOneTile(a) and PickedFurniture.isOneTile(other))
check("several tiles", not PickedFurniture.isOneTile(big1) and not PickedFurniture.isOneTile(big2))
check("not furniture", not PickedFurniture.isOneTile(apple) and not PickedFurniture.isOneTile(nil))
held = { a, big1, b }
cur = cursor(big1)
check("several tiles: shows as in vanilla", shows(cur, 1) == big1)
check("several tiles: not remembered", cur.reishiBalmPicked == nil)

-- Off: vanilla again, by the sandbox option or the flag.
for _, off in ipairs({ "option", "flag" }) do
    if off == "option" then SandboxVars = { ReishiBalm = { PickedFurniture = false } }
    else SandboxVars, PickedFurniture.enabled = nil, false end
    held, world = { a, other, b, c }, {}
    cur = cursor(b)
    check(off .. " off: the first one shows", shows(cur, 1) == a)
    check(off .. " off: another square shows the last one", shows(cur, 2) == c)
    check(off .. " off: the first one is placed", click(cur, 2) == a)
    held, world = { a, c }, { [squares[1]] = b }
    rotate(squares[1], "radio_0")
    check(off .. " off: rotating swaps", world[squares[1]] == a)
end

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
