-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), picked furniture: of several pieces of furniture that look the same, the one that was
-- picked is the one that's placed, and rotating one doesn't swap it for another.
--
-- The bug (build 42, checked against build 27379912): to place a one-tile piece of furniture,
-- ISMoveableSpriteProps:placeMoveable takes the first item in the inventory with the same world sprite
-- (findInInventory), whichever one was picked. So a radio, TV, lamp, or mannequin may be placed with another one's
-- channel, bulb, or clothes. rotateMoveable picks the furniture up and places it again the same way, so it can swap in
-- one that the character carries. The furniture cursor loses the picked one too: see PickedFurnitureCursor.lua, in the
-- server folder.
--
-- The fix: findInInventory returns the picked item while it's being placed.
--   Placing: ISMoveablesAction already carries an item, which its complete() ignores. The cursor's create() asks
--     findInInventory for it, so the cursor half of the fix makes it the item that the cursor shows.
--   Rotating: the item that pickUpMoveableInternal just made.
-- If the picked item is gone by then, nothing is placed. Furniture of several tiles is found by name, by other vanilla
-- code, and is left alone.
--
-- Shared, not client: in multiplayer the server runs complete(). The item reaches it by its ID.

require "Moveables/ISMoveableSpriteProps"
require "Moveables/ISMoveablesAction"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.PickedFurniture = ReishiBalm.PickedFurniture or {}
local PickedFurniture = ReishiBalm.PickedFurniture

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.PickedFurniture turns it off too.
if PickedFurniture.enabled == nil then
    PickedFurniture.enabled = true
end

function PickedFurniture.isOn()
    return PickedFurniture.enabled and ReishiBalm.optionOn("PickedFurniture")
end

function PickedFurniture.log(fmt, ...)
    if isDebugEnabled() then
        print("[ReishiBalm] PickedFurniture: " .. string.format(fmt, ...))
    end
end

-- True for an item that's placed as one-tile furniture: its world sprite isn't part of a grid of several.
function PickedFurniture.isOneTile(item)
    if not item or not instanceof(item, "Moveable") or not item:getWorldSprite() then return false end
    local sprite = getSprite(item:getWorldSprite())
    return sprite ~= nil and sprite:getSpriteGrid() == nil
end

-- The item with this one's ID in the character's main inventory. Nil if it's not there, or is held in a hand:
-- vanilla doesn't place held items either.
function PickedFurniture.inInventory(character, item)
    local found = character:getInventory():getItemById(item:getID())
    if not found or found:getContainer() ~= character:getInventory() then return nil end
    if found == character:getPrimaryHandItem() or found == character:getSecondaryHandItem() then return nil end
    return found
end

local picked           -- the item findInInventory returns, or nil to leave it to vanilla
local rotating = false -- rotateMoveable is running

-- Calls f(...) with `item` as the picked one, and returns what it returns. An error in f goes on once the picked item
-- is cleared.
function PickedFurniture.with(item, f, ...)
    local before = picked
    picked = PickedFurniture.isOneTile(item) and item or nil
    local ok, result = pcall(f, ...)
    picked = before
    if not ok then error(result, 0) end
    return result
end

local vanillaFindInInventory = ISMoveableSpriteProps.findInInventory
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableSpriteProps:findInInventory(character, spriteName)
    if picked and character and picked:getWorldSprite() == spriteName then
        local item = PickedFurniture.inInventory(character, picked)
        if not item then PickedFurniture.log("%s is gone, nothing placed", tostring(picked:getFullType())) end
        return item
    end
    return vanillaFindInInventory(self, character, spriteName)
end

local vanillaPickUpInternal = ISMoveableSpriteProps.pickUpMoveableInternal
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableSpriteProps:pickUpMoveableInternal(...)
    local item = vanillaPickUpInternal(self, ...)
    if rotating and PickedFurniture.isOneTile(item) then picked = item end
    return item
end

local vanillaRotate = ISMoveableSpriteProps.rotateMoveable
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableSpriteProps:rotateMoveable(...)
    if not PickedFurniture.isOn() then return vanillaRotate(self, ...) end
    rotating = true
    local ok, err = pcall(PickedFurniture.with, nil, vanillaRotate, self, ...)
    rotating = false
    if not ok then error(err, 0) end
end

local vanillaComplete = ISMoveablesAction.complete
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveablesAction:complete()
    if self.mode ~= "place" or not PickedFurniture.isOn() then return vanillaComplete(self) end
    return PickedFurniture.with(self.item, vanillaComplete, self)
end

return PickedFurniture
