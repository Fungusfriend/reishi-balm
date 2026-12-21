-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), eat cancel: canceling an eat partway through eats only part of what's left of a partly
-- eaten item, not all of it.
--
-- The bug (build 42, checked against build 27379912): ISEatFoodAction's percentage is a fraction of the whole item
-- (its base hunger), not of what's left. Eat > All passes 1 whatever is left. On cancel, serverStop calls
-- self:eat(item, progress), which passes self.percentage * progress (progress over 0.95 counts as 1) to
-- IsoGameCharacter.Eat. Eat turns that into a fraction of what's left (baseHunger * percentage / hungChange, clamped to
-- 0..1), and eats it all if under 1 hunger point would be left. So on a can with 25 of its 50 hunger left, Eat All
-- canceled halfway eats 0.5 * 50 = 25: everything. On a full item the two fractions are the same, so it works there.
-- Any caller whose percentage is more than what's left gets the same, not only vanilla's All.
--
-- The fix: while vanilla's serverStop runs, self.percentage is lowered to the fraction of the whole item that's left
-- (hungChange / baseHunger), when it's more than that, and put back afterwards, even if vanilla errors. So canceling at
-- half eats half of what's left. The 0.95 rule, the cigarette and 1-hunger checks, and Eat itself are vanilla's. The
-- eating time and a completed eat are unchanged: complete() calls Eat with the full percentage, which eats all that's
-- left, as intended. Items whose base hunger or hunger left is 0 are left alone, as Eat doesn't convert those.
--
-- Shared, not client: serverStop runs on the server in multiplayer (in single player, stop() calls it). Subclasses of
-- ISEatFoodAction that don't replace serverStop get the fix too, since they look the method up in this table.

require "TimedActions/ISEatFoodAction"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.EatCancel = ReishiBalm.EatCancel or {}
local EatCancel = ReishiBalm.EatCancel

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option ReishiBalm.EatCancel
-- turns it off too.
if EatCancel.enabled == nil then
    EatCancel.enabled = true
end

function EatCancel.isOn()
    return EatCancel.enabled and ReishiBalm.optionOn("EatCancel")
end

function EatCancel.log(fmt, ...)
    if isDebugEnabled() then
        print("[ReishiBalm] EatCancel: " .. string.format(fmt, ...))
    end
end

-- The percentage of the whole item an eat can take, given the percentage asked for and the item's base hunger and
-- hunger left (both negative for food). Returns the percentage asked for unless it's more than what's left. Pure.
function EatCancel.clamp(percentage, baseHunger, hungChange)
    if type(percentage) ~= "number" or type(baseHunger) ~= "number" or type(hungChange) ~= "number" then
        return percentage
    end
    if baseHunger == 0 or hungChange == 0 then return percentage end
    local left = hungChange / baseHunger
    if left <= 0 or left >= percentage then return percentage end
    return left
end

-- The percentage serverStop should use for this action.
function EatCancel.percentageFor(action)
    local item = action.item
    return EatCancel.clamp(action.percentage, item:getBaseHunger(), item:getHungChange())
end

local vanilla = ISEatFoodAction.serverStop
EatCancel.vanillaServerStop = vanilla

---@diagnostic disable-next-line: duplicate-set-field
function ISEatFoodAction:serverStop()
    if not EatCancel.isOn() or not self.item then
        return vanilla(self)
    end
    local ok, percentage = pcall(EatCancel.percentageFor, self)
    local asked = self.percentage
    if not ok or percentage == asked then
        return vanilla(self)
    end
    EatCancel.log("canceled: percentage %.3f lowered to %.3f, what's left of %s", asked, percentage,
        tostring(self.item:getFullType()))
    self.percentage = percentage
    local done, err = pcall(vanilla, self)
    self.percentage = asked
    if not done then error(err, 0) end
end

return EatCancel
