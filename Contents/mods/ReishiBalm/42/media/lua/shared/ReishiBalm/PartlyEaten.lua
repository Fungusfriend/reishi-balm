-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), partly eaten: an eat that asks for more than is left of an item, such as Eat > All on
-- a partly eaten one, counts only what's left: it takes as long as eating that much, and canceling it partway eats
-- that share of what's left, not all of it.
--
-- The bug (build 42, checked against build 27379912): ISEatFoodAction's percentage is a share of the whole item (its
-- base hunger), not of what's left. Eat > All passes 1 whatever is left, and so does any mod option that finishes an
-- item. Two things go wrong:
-- - getDuration works the time out from base hunger * percentage, so All on half a can takes as long as on a full one.
-- - On cancel, serverStop calls self:eat(item, progress), which passes self.percentage * progress (progress over 0.95
--   counts as 1) to IsoGameCharacter.Eat. Eat turns that into a share of what's left (baseHunger * percentage /
--   hungChange, clamped to 0..1), and eats it all if under 1 hunger point would be left. So on a can with 25 of its
--   50 hunger left, All canceled halfway eats 0.5 * 50 = 25: everything.
-- On a full item the two shares are the same, so both work there. Vanilla's 1/2 and 1/4 only show when at least that
-- much is left.
--
-- The fix: ISEatFoodAction:new lowers the percentage to the share of the whole item that's left (hungChange /
-- baseHunger) when it asks for more, before vanilla's new works out the time. Completing the eat still eats all
-- that's left (Eat gets about 1 of what's left, and its under-1-hunger rule rounds the rest up). While serverStop runs,
-- the percentage is lowered the same way again, and put back afterwards, even if vanilla errors: an eat queued behind
-- another eat of the same item was created when more was left. Items whose base hunger or hunger left is 0 are left
-- alone, as Eat doesn't convert those.
--
-- Shared, not client: in multiplayer the server rebuilds the action with new and runs serverStop (in single player,
-- stop() calls it). NetTimedAction.set reads the parameter names of the class's new to know which fields to send to
-- the server, so the wrapper keeps vanilla's names (character, item, percentage). Subclasses of ISEatFoodAction get
-- the fix through ISEatFoodAction.new and serverStop as long as they call or inherit them.

require "TimedActions/ISEatFoodAction"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.PartlyEaten = ReishiBalm.PartlyEaten or {}
local PartlyEaten = ReishiBalm.PartlyEaten

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.PartlyEaten turns it off too.
if PartlyEaten.enabled == nil then
    PartlyEaten.enabled = true
end

function PartlyEaten.isOn()
    return PartlyEaten.enabled and ReishiBalm.optionOn("PartlyEaten")
end

function PartlyEaten.log(fmt, ...)
    if isDebugEnabled() then
        print("[ReishiBalm] PartlyEaten: " .. string.format(fmt, ...))
    end
end

-- The percentage of the whole item an eat can take, given the percentage asked for and the item's base hunger and
-- hunger left (both negative for food). Returns the percentage asked for unless it's more than what's left. Pure.
function PartlyEaten.clamp(percentage, baseHunger, hungChange)
    if type(percentage) ~= "number" or type(baseHunger) ~= "number" or type(hungChange) ~= "number" then
        return percentage
    end
    if baseHunger == 0 or hungChange == 0 then return percentage end
    local left = hungChange / baseHunger
    if left <= 0 or left >= percentage then return percentage end
    return left
end

-- The percentage an eat of `item` asking for `percentage` should use.
function PartlyEaten.percentageFor(item, percentage)
    return PartlyEaten.clamp(percentage, item:getBaseHunger(), item:getHungChange())
end

local vanillaNew = ISEatFoodAction.new
PartlyEaten.vanillaNew = vanillaNew

-- Keep the parameter names: multiplayer sends the action's fields named after them (see the header).
---@diagnostic disable-next-line: duplicate-set-field
function ISEatFoodAction:new(character, item, percentage)
    if item and PartlyEaten.isOn() then
        local asked = percentage or 1 -- vanilla's default
        local ok, lowered = pcall(PartlyEaten.percentageFor, item, asked)
        if ok and lowered ~= asked then
            PartlyEaten.log("eat of %s: percentage %.3f lowered to %.3f, what's left", tostring(item:getFullType()),
                asked, lowered)
            percentage = lowered
        end
    end
    return vanillaNew(self, character, item, percentage)
end

local vanillaServerStop = ISEatFoodAction.serverStop
PartlyEaten.vanillaServerStop = vanillaServerStop

---@diagnostic disable-next-line: duplicate-set-field
function ISEatFoodAction:serverStop()
    if not self.item or not PartlyEaten.isOn() then
        return vanillaServerStop(self)
    end
    local asked = self.percentage
    local ok, lowered = pcall(PartlyEaten.percentageFor, self.item, asked)
    if not ok or lowered == asked then
        return vanillaServerStop(self)
    end
    PartlyEaten.log("canceled eat of %s: percentage %.3f lowered to %.3f, what's left",
        tostring(self.item:getFullType()), asked, lowered)
    self.percentage = lowered
    local done, err = pcall(vanillaServerStop, self)
    self.percentage = asked
    if not done then error(err, 0) end
end

return PartlyEaten
