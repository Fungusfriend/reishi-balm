-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), seasoning menu: one entry per seasoning in the stew / soup / salad submenus.
--
-- The bug (build 42, ISInventoryPaneContextMenu.doEvorecipeMenu): the submenu for adding ingredients to an evolved
-- recipe lists one entry per item. Non-spice food is deduplicated (by type and amount used), but spices
-- (Food:isSpice, or a script item with Spice = true) skip that check, so ten salt shakers give ten identical
-- "Salt (Spice)" entries.
--
-- The fix: every option is added as vanilla adds it (so other mods' wrappers of addItemInEvoRecipe still run), and
-- each one addItemInEvoRecipe adds is recorded. When doEvorecipeMenu returns, options that look the same (same item
-- type, label, availability and tooltip) are collapsed to one: the one whose item is nearest to its next freshness
-- stage (fresh -> stale -> rotten). On a tie (no decay, or rotten), the one with the least left; then the first.
-- The kept option stays where it was, still holding its own item; the others are removed.

require "ISUI/ISInventoryPaneContextMenu"

ReishiBalm = ReishiBalm or {}
ReishiBalm.SeasoningMenu = ReishiBalm.SeasoningMenu or {}
local SeasoningMenu = ReishiBalm.SeasoningMenu

-- Set to false from another mod to turn the fix off.
if SeasoningMenu.enabled == nil then
    SeasoningMenu.enabled = true
end

-- "Never" for timeToNextStage: above any real age (math.huge may not exist in Kahlua).
SeasoningMenu.NEVER = 1e30
local NEVER = SeasoningMenu.NEVER
-- Food.getName treats an offAge / offAgeMax at or above this as "never goes off".
local NO_DECAY = 1000000000

function SeasoningMenu.log(fmt, ...)
    if isDebugEnabled() then
        print("[ReishiBalm] SeasoningMenu: " .. string.format(fmt, ...))
    end
end

-- Days of age left before the item reaches its next stage, or NEVER if it doesn't decay or is already rotten.
-- Same thresholds as Food.isFresh / isRotten: fresh while age < offAge, rotten once age >= offAgeMax.
function SeasoningMenu.timeToNextStage(item)
    if not instanceof(item, "Food") or item:isRotten() then return NEVER end
    local limit
    if item:isFresh() then
        limit = item:getOffAge()
    else
        limit = item:getOffAgeMax()
    end
    if limit >= NO_DECAY then return NEVER end
    return limit - item:getAge()
end

-- True if item a should be kept over item b (both the same type, in the same stage).
function SeasoningMenu.isBetter(a, b)
    local ta, tb = SeasoningMenu.timeToNextStage(a), SeasoningMenu.timeToNextStage(b)
    if ta ~= tb then return ta < tb end
    -- Food: |hunger| left; drainables: fraction of uses left. Either way, finish the open one first.
    return a:getCurrentUsesFloat() < b:getCurrentUsesFloat()
end

-- Two options are duplicates when the player can't tell them apart.
function SeasoningMenu.groupKey(option, evoItem)
    local tip = option.toolTip and option.toolTip.description or ""
    return evoItem:getFullType() .. "\n" .. tostring(option.name) .. "\n" .. tostring(option.notAvailable == true)
        .. "\n" .. tip
end

-- Pure: collapse the recorded options of one menu. records = { {option=, item=}, ... } in the order added.
-- Returns a set (option -> true) of the options to remove.
function SeasoningMenu.pickDuplicates(records)
    local best = {}      -- key -> record kept so far
    local order = {}     -- keys, first seen first
    local groups = {}    -- key -> list of records
    for _, r in ipairs(records) do
        local key = SeasoningMenu.groupKey(r.option, r.item)
        if not groups[key] then
            groups[key] = {}
            table.insert(order, key)
            best[key] = r
        elseif SeasoningMenu.isBetter(r.item, best[key].item) then
            best[key] = r
        end
        table.insert(groups[key], r)
    end
    local remove = {}
    for _, key in ipairs(order) do
        for _, r in ipairs(groups[key]) do
            if r ~= best[key] then remove[r.option] = true end
        end
    end
    return remove
end

-- Removes options from a context menu, keeping the rest in order (as ISContextMenu:removeOptionByName does).
local function removeOptions(menu, remove)
    local kept = {}
    for i = 1, menu.numOptions - 1 do
        local opt = menu.options[i]
        if opt and remove[opt] then
            table.insert(menu.optionPool, opt)
        elseif opt then
            table.insert(kept, opt)
        end
    end
    for i = 1, menu.numOptions - 1 do menu.options[i] = nil end
    for i, opt in ipairs(kept) do
        opt.id = i
        menu.options[i] = opt
    end
    menu.numOptions = #kept + 1
    menu:calcHeight()
    menu:setWidth(menu:calcWidth())
end

-- While doEvorecipeMenu runs: menu -> list of {option, item}, and the menus in the order first seen.
local recording = nil

local vanillaAdd = ISInventoryPaneContextMenu.addItemInEvoRecipe
local vanillaMenu = ISInventoryPaneContextMenu.doEvorecipeMenu

ISInventoryPaneContextMenu.addItemInEvoRecipe = function(subMenuRecipe, baseItem, evoItem, extraInfo, evorecipe2, player, ...)
    local result = vanillaAdd(subMenuRecipe, baseItem, evoItem, extraInfo, evorecipe2, player, ...)
    if recording and subMenuRecipe and subMenuRecipe.options then
        -- The option vanilla just added. Record it only if it is what we expect (evoItem is param2), so a changed
        -- vanilla or another mod's menu can't make us remove the wrong option.
        local opt = subMenuRecipe.options[subMenuRecipe.numOptions - 1]
        if opt and opt.param2 == evoItem then
            local list = recording.byMenu[subMenuRecipe]
            if not list then
                list = {}
                recording.byMenu[subMenuRecipe] = list
                table.insert(recording.menus, subMenuRecipe)
            end
            table.insert(list, { option = opt, item = evoItem })
        end
    end
    return result
end

ISInventoryPaneContextMenu.doEvorecipeMenu = function(...)
    if not SeasoningMenu.enabled or recording then
        return vanillaMenu(...)
    end
    recording = { byMenu = {}, menus = {} }
    local ok, err = pcall(vanillaMenu, ...)
    local rec = recording
    recording = nil
    if not ok then error(err) end

    local removed = 0
    for _, menu in ipairs(rec.menus) do
        local remove = SeasoningMenu.pickDuplicates(rec.byMenu[menu])
        local n = 0
        for _ in pairs(remove) do n = n + 1 end
        if n > 0 then
            removeOptions(menu, remove)
            removed = removed + n
        end
    end
    if removed > 0 then
        SeasoningMenu.log("collapsed %d duplicate option(s)", removed)
    end
end

return SeasoningMenu
