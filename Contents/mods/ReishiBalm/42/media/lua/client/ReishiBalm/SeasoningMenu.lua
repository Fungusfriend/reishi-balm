-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), seasoning menu: one entry per seasoning in the stew / soup / salad submenus (a bug
-- fix), listed after the other ingredients (a gameplay tweak). Each has its own sandbox option.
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
-- The kept option still holds its own item; the others are removed.
--
-- The tweak: vanilla lists entries in the order the items are found, so seasonings and food are mixed. After the
-- fix, the recorded options are reordered: non-spice ingredients first, then spices, each in vanilla's order.
-- Options it didn't record (the "Add random ..." entries, other mods' options) keep their places; the recorded ones
-- are shuffled only among their own slots.

require "ISUI/ISInventoryPaneContextMenu"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.SeasoningMenu = ReishiBalm.SeasoningMenu or {}
local SeasoningMenu = ReishiBalm.SeasoningMenu

-- Set to false from another mod to turn off both the fix and the seasonings-last tweak.
if SeasoningMenu.enabled == nil then
    SeasoningMenu.enabled = true
end
-- Set to false from another mod to keep vanilla's order (duplicates are still collapsed).
if SeasoningMenu.spicesLast == nil then
    SeasoningMenu.spicesLast = true
end

-- Collapse duplicates: the fix. Sandbox option ReishiBalm.SeasoningDuplicates.
function SeasoningMenu.dedupeOn()
    return SeasoningMenu.enabled and ReishiBalm.optionOn("SeasoningDuplicates")
end

-- Seasonings after the other ingredients: a gameplay tweak, not a bug fix. Sandbox option ReishiBalm.SeasoningsLast.
-- Works with or without the fix.
function SeasoningMenu.spicesLastOn()
    return SeasoningMenu.enabled and SeasoningMenu.spicesLast and ReishiBalm.optionOn("SeasoningsLast")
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

-- Same test as doEvorecipeMenu uses for the "(Spice)" label: Food:isSpice, else the script item's Spice flag.
function SeasoningMenu.isSpice(item)
    if instanceof(item, "Food") then return item:isSpice() == true end
    local script = item:getScriptItem()
    return script ~= nil and script:isSpice() == true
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

-- Pure: the new option list for one menu. options = the menu's options in order; records as for pickDuplicates, each
-- with spice = true/false; remove = pickDuplicates' result. Options in remove are dropped. With spicesLast, the
-- slots held by recorded options are refilled with the kept recorded options, non-spices first, then spices (each
-- in their recorded order); every other option stays in its slot. A recorded option no longer in options (removed by
-- another mod) is left out.
function SeasoningMenu.arrange(options, records, remove, spicesLast)
    local present = {}
    for _, opt in ipairs(options) do present[opt] = true end
    local recorded = {}
    local food, spices = {}, {}
    for _, r in ipairs(records) do
        if present[r.option] then
            recorded[r.option] = true
            if not remove[r.option] then table.insert(r.spice and spices or food, r.option) end
        end
    end
    local queue = food
    for _, opt in ipairs(spices) do table.insert(queue, opt) end
    local result = {}
    local nextQueued = 1
    for _, opt in ipairs(options) do
        if not remove[opt] then
            if spicesLast and recorded[opt] then
                table.insert(result, queue[nextQueued])
                nextQueued = nextQueued + 1
            else
                table.insert(result, opt)
            end
        end
    end
    return result
end

-- Replaces a context menu's options with list (a reordering of them, minus the ones in remove, which go back to the
-- menu's option pool as ISContextMenu:removeOptionByName does).
local function setOptions(menu, list, remove)
    for i = 1, menu.numOptions - 1 do
        local opt = menu.options[i]
        if opt and remove[opt] then table.insert(menu.optionPool, opt) end
        menu.options[i] = nil
    end
    for i, opt in ipairs(list) do
        opt.id = i
        menu.options[i] = opt
    end
    menu.numOptions = #list + 1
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
            table.insert(list, { option = opt, item = evoItem, spice = SeasoningMenu.isSpice(evoItem) })
        end
    end
    return result
end

ISInventoryPaneContextMenu.doEvorecipeMenu = function(...)
    local dedupe, spicesLast = SeasoningMenu.dedupeOn(), SeasoningMenu.spicesLastOn()
    if not (dedupe or spicesLast) or recording then
        return vanillaMenu(...)
    end
    recording = { byMenu = {}, menus = {} }
    local ok, err = pcall(vanillaMenu, ...)
    local rec = recording
    recording = nil
    if not ok then error(err) end

    local removed, moved = 0, 0
    for _, menu in ipairs(rec.menus) do
        local records = rec.byMenu[menu]
        local remove = dedupe and SeasoningMenu.pickDuplicates(records) or {}
        local n = 0
        for _ in pairs(remove) do n = n + 1 end
        local options = {}
        for i = 1, menu.numOptions - 1 do
            if menu.options[i] then table.insert(options, menu.options[i]) end
        end
        local list = SeasoningMenu.arrange(options, records, remove, spicesLast)
        local reordered = false
        local k = 1
        for _, opt in ipairs(options) do
            if not remove[opt] then
                if list[k] ~= opt then reordered = true end
                k = k + 1
            end
        end
        if n > 0 or reordered then
            setOptions(menu, list, remove)
            removed = removed + n
            if reordered then moved = moved + 1 end
        end
    end
    if removed > 0 then
        SeasoningMenu.log("collapsed %d duplicate option(s)", removed)
    end
    if moved > 0 then
        SeasoningMenu.log("listed seasonings last in %d submenu(s)", moved)
    end
end

return SeasoningMenu
