-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), picked furniture, the cursor's half: the furniture cursor stays on the picked item.
-- See PickedFurniture.lua, in the shared folder, for the rest.
--
-- The bug (build 42, checked against build 27379912): in place mode, ISMoveableCursor lists the furniture in the
-- inventory, and R goes to the next one. It makes the list again each time the mouse gets to another square, then goes
-- to the last item with the same world sprite. The item the cursor was opened with (right-click, or dragged out of the
-- inventory) is looked up by its sprite as well, so the cursor goes to the first one that looks the same.
--
-- The fix: the cursor remembers the item it shows (self.reishiBalmPicked), and goes back to it in each new list. R
-- still goes to the next one. create(), which makes the action, gets that item (PickedFurniture.with).
--
-- In the server folder because vanilla's cursor is: the game loads that folder on clients too, after the shared and
-- client ones.

require "BuildingObjects/ISMoveableCursor"
require "ReishiBalm/PickedFurniture"

local PickedFurniture = ReishiBalm.PickedFurniture

local function isPlacing(cursor)
    return ISMoveableCursor.mode[cursor.player] == "place" and PickedFurniture.isOn()
end

local vanillaList = ISMoveableCursor.getInventoryObjectList
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableCursor:getInventoryObjectList()
    local initial = self.tryInitialInvItem -- vanilla clears it
    local objects = vanillaList(self)
    if not PickedFurniture.isOn() then return objects end
    if initial then self.reishiBalmPicked = PickedFurniture.isOneTile(initial) and initial or nil end
    local picked = self.reishiBalmPicked
    if picked then
        for index, entry in ipairs(objects) do
            if entry.object:getID() == picked:getID() then
                self.objectIndex = index
                self.cacheInvObjectSprite = picked:getWorldSprite()
                break
            end
        end
    end
    return objects
end

local vanillaIsValid = ISMoveableCursor.isValid
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableCursor:isValid(...)
    local valid = vanillaIsValid(self, ...)
    -- Without a list, the mouse isn't over a square: the picked item stays.
    if isPlacing(self) and self.objectListCache then
        local entry = self.objectListCache[self.objectIndex]
        local item = entry and entry.object
        self.reishiBalmPicked = PickedFurniture.isOneTile(item) and item or nil
    end
    return valid
end

local vanillaRotateKey = ISMoveableCursor.rotateKey
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableCursor:rotateKey(...)
    local index = self.objectIndex
    vanillaRotateKey(self, ...)
    -- R: isValid remembers the next one once it shows.
    if self.objectIndex ~= index and isPlacing(self) then self.reishiBalmPicked = nil end
end

local vanillaCreate = ISMoveableCursor.create
---@diagnostic disable-next-line: duplicate-set-field
function ISMoveableCursor:create(...)
    local picked = self.reishiBalmPicked
    if not picked or not isPlacing(self) then return vanillaCreate(self, ...) end
    if not PickedFurniture.inInventory(self.character, picked) then
        -- Taken away, or in a hand, since the list was made. Vanilla's action errors without an item.
        self:clearCache()
        return
    end
    return PickedFurniture.with(picked, vanillaCreate, self, ...)
end
