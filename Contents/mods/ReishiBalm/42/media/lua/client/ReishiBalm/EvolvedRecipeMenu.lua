-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), evolved recipe menu: one entry per seasoning in the stew / soup / salad submenus (a
-- bug fix), listed after the other ingredients (a gameplay tweak), in alphabetical order (another tweak), with poison
-- the player knows about marked (another tweak). Each has its own sandbox option, and each works without the others.
--
-- The bug (build 42, ISInventoryPaneContextMenu.doEvorecipeMenu): the submenu for adding ingredients to an evolved
-- recipe lists one entry per item. Non-spice food is deduplicated (by type and amount used), but spices
-- (Food:isSpice, or a script item with Spice = true) skip that check, so ten salt shakers give ten identical
-- "Salt (Spice)" entries.
--
-- The fix: every option is added as vanilla adds it (so other mods' wrappers of addItemInEvoRecipe still run), and
-- each one addItemInEvoRecipe adds is recorded. When doEvorecipeMenu returns, options that look the same (same item
-- type, label, availability, and tooltip) are collapsed to one: a copy the player doesn't know is poisoned over one
-- they do; then the one whose item is nearest to its next freshness stage (fresh -> stale -> rotten). On a tie (no
-- decay, or rotten), the one with the least left; then the first.
-- The kept option still holds its own item; the others are removed.
--
-- The tweaks: vanilla lists entries in the order the items are found, so seasonings and food are mixed. After the
-- fix, the recorded options are reordered: non-spice ingredients first, then spices (seasonings last), and within
-- each group alphabetically by item name, the same item by state, then by amount left (alphabetical), otherwise in
-- vanilla's order.
-- Alphabetical without seasonings last sorts all the recorded options as one group. Options it didn't record (the
-- "Add random ..." entries, other mods' options) keep their places; the recorded ones are shuffled only among their
-- own slots.
--
-- Poison warning: an option whose item the player knows is poisonous (IsoGameCharacter.isKnownPoison) gets vanilla's
-- "Poisonous" text, in the bad-highlight color, in its tooltip. It's added as the option is recorded, before the
-- fix compares tooltips, so a marked copy is never collapsed with clean ones. Vanilla lists non-spice food once per
-- type and amount, keeping the first copy it finds, so a poisoned and a clean copy of the same food would share one
-- entry. With the warning on, after vanilla's loop the mod goes through the same item list vanilla used (captured
-- from getEvoItemCategories, so the containers aren't searched again) and adds, through addItemInEvoRecipe, one copy
-- for each type, amount, and known-poison combination vanilla skipped. The "(amount)" text comes from
-- EvolvedRecipeMenuVanilla.lua, a copy of vanilla's.

require "ISUI/ISInventoryPaneContextMenu"
require "ReishiBalm/Options"
require "ReishiBalm/EvolvedRecipeMenuVanilla"

ReishiBalm = ReishiBalm or {}
ReishiBalm.EvolvedRecipeMenu = ReishiBalm.EvolvedRecipeMenu or {}
local EvolvedRecipeMenu = ReishiBalm.EvolvedRecipeMenu

-- Set to false from another mod to turn off the fix and all three tweaks.
if EvolvedRecipeMenu.enabled == nil then
    EvolvedRecipeMenu.enabled = true
end
-- Set to false from another mod to keep vanilla's order (duplicates are still collapsed).
if EvolvedRecipeMenu.spicesLast == nil then
    EvolvedRecipeMenu.spicesLast = true
end
-- Set to false from another mod to keep vanilla's order within each group.
if EvolvedRecipeMenu.alphabetical == nil then
    EvolvedRecipeMenu.alphabetical = true
end
-- Set to false from another mod to leave known poison unmarked.
if EvolvedRecipeMenu.markPoison == nil then
    EvolvedRecipeMenu.markPoison = true
end

-- Collapse duplicates: the fix. Sandbox option ReishiBalm.SeasoningDuplicates.
function EvolvedRecipeMenu.dedupeOn()
    return EvolvedRecipeMenu.enabled and ReishiBalm.optionOn("SeasoningDuplicates")
end

-- Seasonings after the other ingredients: a gameplay tweak, not a bug fix. Sandbox option ReishiBalm.SeasoningsLast.
-- Works with or without the fix.
function EvolvedRecipeMenu.spicesLastOn()
    return EvolvedRecipeMenu.enabled and EvolvedRecipeMenu.spicesLast and ReishiBalm.optionOn("SeasoningsLast")
end

-- Ingredients in alphabetical order (within each group, with seasonings last): a gameplay tweak, not a bug fix.
-- Sandbox option ReishiBalm.IngredientsAlphabetical. Works with or without the fix and seasonings last.
function EvolvedRecipeMenu.alphabeticalOn()
    return EvolvedRecipeMenu.enabled and EvolvedRecipeMenu.alphabetical
        and ReishiBalm.optionOn("IngredientsAlphabetical")
end

-- Known poison marked in the tooltip: a gameplay tweak, not a bug fix. Sandbox option ReishiBalm.PoisonWarning.
function EvolvedRecipeMenu.markPoisonOn()
    return EvolvedRecipeMenu.enabled and EvolvedRecipeMenu.markPoison and ReishiBalm.optionOn("PoisonWarning")
end

-- "Never" for timeToNextStage: above any real age (math.huge may not exist in Kahlua).
EvolvedRecipeMenu.NEVER = 1e30
local NEVER = EvolvedRecipeMenu.NEVER
-- Food.getName treats an offAge / offAgeMax at or above this as "never goes off".
local NO_DECAY = 1000000000

function EvolvedRecipeMenu.log(fmt, ...)
    if isDebugEnabled() then
        print("[ReishiBalm] EvolvedRecipeMenu: " .. string.format(fmt, ...))
    end
end

-- Days of age left before the item reaches its next stage, or NEVER if it doesn't decay or is already rotten.
-- Same thresholds as Food.isFresh / isRotten: fresh while age < offAge, rotten once age >= offAgeMax.
function EvolvedRecipeMenu.timeToNextStage(item)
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

-- Sort rank of a food's state, for the same item: lower first. Follows the labels Food.getName adds: not burnt
-- before Burnt; then Fresh (or no decay, or fertilized) before Stale before Rotten; then Uncooked (or not cookable)
-- before Cooked / Grilled / Toasted; then thawed before Frozen. Burnt hides the freshness label, so burnt copies
-- come after all the others. Non-food items: 0.
function EvolvedRecipeMenu.stateRank(item)
    if not instanceof(item, "Food") then return 0 end
    local burnt = item:isBurnt() and 1 or 0
    local fresh = 1
    if item:isRotten() then
        fresh = 2
    elseif item:isFresh() then
        fresh = 0
    end
    local cooked = (item:isCooked() and burnt == 0) and 1 or 0
    local frozen = item:isFrozen() and 1 or 0
    return burnt * 1000 + fresh * 100 + cooked * 10 + frozen
end

-- Rank added to stateRank for poison the player can see: after every copy without it. Only what the game shows the
-- player counts (IsoGameCharacter.isKnownPoison: item tags, cooking skill against the item's detection level, the
-- Herbalist recipe for berries and mushrooms, or having added the poison), so the order never gives away hidden
-- poison.
EvolvedRecipeMenu.KNOWN_POISON = 10000

-- True if the given player (number) knows the item is poisonous. False if that can't be asked.
function EvolvedRecipeMenu.isKnownPoison(playerNum, item)
    local player = playerNum ~= nil and getSpecificPlayer(playerNum) or nil
    if not player then return false end
    local ok, known = pcall(player.isKnownPoison, player, item)
    return ok and known == true
end

-- Adds vanilla's "Poisonous" text to a context menu option's tooltip, in the bad-highlight color (follows the
-- colorblind setting), after anything vanilla already put there (frozen, needs cooking).
function EvolvedRecipeMenu.addPoisonWarning(option)
    local tip = option.toolTip
    if not tip then
        tip = ISInventoryPaneContextMenu.addToolTip()
        option.toolTip = tip
    end
    local line = " <BHC> " .. getText("Tooltip_food_Poisonous")
    if tip.description ~= nil and tip.description ~= "" then
        tip.description = tip.description .. " <BR> " .. line
    else
        tip.description = line
    end
end

-- Amount left, for sorting copies in the same state: Food's hunger left, a drainable's fraction of uses left.
function EvolvedRecipeMenu.amountLeft(item)
    local ok, amount = pcall(item.getCurrentUsesFloat, item)
    if ok and type(amount) == "number" then return amount end
    return 0
end

-- Same test as doEvorecipeMenu uses for the "(Spice)" label: Food:isSpice, else the script item's Spice flag.
function EvolvedRecipeMenu.isSpice(item)
    if instanceof(item, "Food") then return item:isSpice() == true end
    local script = item:getScriptItem()
    return script ~= nil and script:isSpice() == true
end

-- True if item a should be kept over item b (both the same type, in the same stage).
function EvolvedRecipeMenu.isBetter(a, b)
    local ta, tb = EvolvedRecipeMenu.timeToNextStage(a), EvolvedRecipeMenu.timeToNextStage(b)
    if ta ~= tb then return ta < tb end
    -- Food: |hunger| left; drainables: fraction of uses left. Either way, finish the open one first.
    return a:getCurrentUsesFloat() < b:getCurrentUsesFloat()
end

-- Two options are duplicates when the player can't tell them apart.
function EvolvedRecipeMenu.groupKey(option, evoItem)
    local tip = option.toolTip and option.toolTip.description or ""
    return evoItem:getFullType() .. "\n" .. tostring(option.name) .. "\n" .. tostring(option.notAvailable == true)
        .. "\n" .. tip
end

-- True if record a should be kept over record b (duplicates): a copy without known poison first (the label is the
-- same, so the player couldn't pick the clean one), then isBetter. Only matters with the poison warning off: with
-- it on, a marked copy's tooltip differs, so it's never a duplicate of a clean one.
function EvolvedRecipeMenu.isBetterRecord(a, b)
    if (a.poison == true) ~= (b.poison == true) then return b.poison == true end
    return EvolvedRecipeMenu.isBetter(a.item, b.item)
end

-- Pure: collapse the recorded options of one menu. records = { {option=, item=, poison=}, ... } in the order added
-- (poison = the player knows the item is poisonous). Returns a set (option -> true) of the options to remove.
function EvolvedRecipeMenu.pickDuplicates(records)
    local best = {}      -- key -> record kept so far
    local order = {}     -- keys, first seen first
    local groups = {}    -- key -> list of records
    for _, r in ipairs(records) do
        local key = EvolvedRecipeMenu.groupKey(r.option, r.item)
        if not groups[key] then
            groups[key] = {}
            table.insert(order, key)
            best[key] = r
        elseif EvolvedRecipeMenu.isBetterRecord(r, best[key]) then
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

-- Sorts entries {option=, key=, state=, amount=, index=} by key, then state, then amount (least first), then index
-- (table.sort isn't stable).
local function sortEntries(entries)
    table.sort(entries, function(a, b)
        if a.key ~= b.key then return a.key < b.key end
        if a.state ~= b.state then return a.state < b.state end
        if a.amount ~= b.amount then return a.amount < b.amount end
        return a.index < b.index
    end)
end

-- Pure: the new option list for one menu. options = the menu's options in order; records as for pickDuplicates, each
-- with spice = true/false, name = the item's name without state labels (getDisplayName), state = stateRank (plus
-- KNOWN_POISON if the player knows it's poisonous), and amount = amountLeft; remove = pickDuplicates' result. Options
-- in remove are dropped. With spicesLast or alphabetical, the slots held by recorded options are refilled with the
-- kept recorded options: with spicesLast, non-spices first, then spices; with alphabetical, each group sorted by item
-- name (ignoring case), then by state, then by amount left (least first), then in recorded order; else in recorded
-- order. Every other option stays in its slot. A recorded option no longer in options (removed by another mod) is
-- left out.
function EvolvedRecipeMenu.arrange(options, records, remove, spicesLast, alphabetical)
    local present = {}
    for _, opt in ipairs(options) do present[opt] = true end
    local recorded = {}
    local food, spices = {}, {}
    for i, r in ipairs(records) do
        if present[r.option] then
            recorded[r.option] = true
            if not remove[r.option] then
                local entry = { option = r.option, key = string.lower(tostring(r.name or r.option.name)),
                    state = r.state or 0, amount = r.amount or 0, index = i }
                table.insert((spicesLast and r.spice) and spices or food, entry)
            end
        end
    end
    if alphabetical then
        sortEntries(food)
        sortEntries(spices)
    end
    local queue = {}
    for _, e in ipairs(food) do table.insert(queue, e.option) end
    for _, e in ipairs(spices) do table.insert(queue, e.option) end
    local reorder = spicesLast or alphabetical
    local result = {}
    local nextQueued = 1
    for _, opt in ipairs(options) do
        if not remove[opt] then
            if reorder and recorded[opt] then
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

-- True for food vanilla deduplicates by type and amount: Food that isn't a spice.
local function isPlainFood(item)
    return instanceof(item, "Food") and not item:isSpice()
end

-- Pure: the items vanilla skipped that should get an entry after all. items: vanilla's list for one recipe (a Java
-- list: size() / get(i)); recorded: item -> true for items that have an entry; keyOf(item): the item's type, amount,
-- and known poison as one string, or nil to leave it alone. Returns the first unrecorded item of each key that no
-- recorded item has, in vanilla's order. Spices and the base item are never added (vanilla lists every spice).
function EvolvedRecipeMenu.skippedVersions(items, recorded, baseItem, keyOf)
    local present, keys = {}, {}
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        if it ~= baseItem and isPlainFood(it) then
            keys[i] = keyOf(it)
            if recorded[it] and keys[i] then present[keys[i]] = true end
        end
    end
    local add = {}
    for i = 0, items:size() - 1 do
        local it, k = items:get(i), keys[i]
        if k and not recorded[it] and not present[k] then
            present[k] = true
            table.insert(add, it)
        end
    end
    return add
end

-- Debug mode only: how long the menu took, vanilla's part and the mod's, and what fetching every recipe's item list
-- again would cost (the mod doesn't: it uses the lists vanilla fetched). The extra fetch runs only here, after the
-- menu is built, so it doesn't change the menu. Times are whole milliseconds.
function EvolvedRecipeMenu.logTimes(rec, t0, t1, context, items, player, evorecipe, baseItem, containerList)
    local t2 = getTimestampMs()
    local count = 0
    for _, list in pairs(rec.itemsByRecipe) do count = count + list:size() end
    local refetch = "n/a"
    local character = getSpecificPlayer(player)
    if character and containerList then
        local ok = pcall(function()
            for _, evorecipe2 in ipairs(rec.recipes) do
                evorecipe2:getItemsCanBeUse(character, baseItem, containerList)
            end
        end)
        if ok then refetch = tostring(getTimestampMs() - t2) .. " ms" end
    end
    EvolvedRecipeMenu.log("menu built in %d ms: vanilla %d ms, mod %d ms (%d recipe(s), %d item(s)); "
        .. "a re-fetch would take %s", t2 - t0, t1 - t0, t2 - t1, #rec.recipes, count, refetch)
end

-- While doEvorecipeMenu runs: menu -> list of {option, item}, the menus in the order first seen, and per recipe its
-- submenu, its item list, and the items that got an entry in it (vanilla deduplicates each recipe on its own).
local recording = nil

local vanillaAdd = ISInventoryPaneContextMenu.addItemInEvoRecipe
local vanillaMenu = ISInventoryPaneContextMenu.doEvorecipeMenu
local vanillaCategories = ISInventoryPaneContextMenu.getEvoItemCategories

-- Vanilla calls this once per recipe with the list it just fetched: keep that list, so the mod needn't fetch it again.
---@diagnostic disable-next-line: duplicate-set-field
ISInventoryPaneContextMenu.getEvoItemCategories = function(items, evorecipe, ...)
    if recording and items and evorecipe and not recording.itemsByRecipe[evorecipe] then
        recording.itemsByRecipe[evorecipe] = items
        table.insert(recording.recipes, evorecipe)
    end
    return vanillaCategories(items, evorecipe, ...)
end

-- After vanilla's loop: add the copies vanilla's deduplication skipped that differ in known poison (see the header).
local function addSkippedVersions(rec, player, baseItem)
    local character = getSpecificPlayer(player)
    if not character or not baseItem then return 0 end
    local cookingLvl = character:getPerkLevel(Perks.Cooking)
    local added = 0
    for _, evorecipe2 in ipairs(rec.recipes) do
        local menu, items = rec.menuByRecipe[evorecipe2], rec.itemsByRecipe[evorecipe2]
        local recorded = rec.recordedByRecipe[evorecipe2]
        if menu and items and recorded then
            local function keyOf(it)
                local _, use = ReishiBalm.EvolvedRecipeMenuVanilla.foodExtraInfo(it, evorecipe2, baseItem, cookingLvl)
                if use == nil then return nil end   -- vanilla never deduplicates these
                return it:getType() .. "\n" .. tostring(use) .. "\n"
                    .. tostring(EvolvedRecipeMenu.isKnownPoison(player, it))
            end
            for _, it in ipairs(EvolvedRecipeMenu.skippedVersions(items, recorded, baseItem, keyOf)) do
                local extraInfo =
                    ReishiBalm.EvolvedRecipeMenuVanilla.foodExtraInfo(it, evorecipe2, baseItem, cookingLvl)
                -- The global, so other mods' wrappers see this item too (vanilla never passed it to them).
                ISInventoryPaneContextMenu.addItemInEvoRecipe(menu, baseItem, it, extraInfo, evorecipe2, player)
                added = added + 1
            end
        end
    end
    return added
end

---@diagnostic disable-next-line: duplicate-set-field
ISInventoryPaneContextMenu.addItemInEvoRecipe = function(subMenuRecipe, baseItem, evoItem, extraInfo, evorecipe2, player, ...)
    local result = vanillaAdd(subMenuRecipe, baseItem, evoItem, extraInfo, evorecipe2, player, ...)
    if recording and subMenuRecipe and subMenuRecipe.options then
        -- The option vanilla just added. Record it only if it is what we expect (evoItem is param2), so a changed
        -- vanilla or another mod's menu can't make us remove the wrong option.
        local opt = subMenuRecipe.options[subMenuRecipe.numOptions - 1]
        if opt and opt.param2 == evoItem then
            if evorecipe2 then
                if not recording.menuByRecipe[evorecipe2] then
                    recording.menuByRecipe[evorecipe2] = subMenuRecipe
                    recording.recordedByRecipe[evorecipe2] = {}
                end
                recording.recordedByRecipe[evorecipe2][evoItem] = true
            end
            local list = recording.byMenu[subMenuRecipe]
            if not list then
                list = {}
                recording.byMenu[subMenuRecipe] = list
                table.insert(recording.menus, subMenuRecipe)
            end
            local poison = EvolvedRecipeMenu.isKnownPoison(player, evoItem)
            if poison and recording.markPoison then EvolvedRecipeMenu.addPoisonWarning(opt) end
            table.insert(list, { option = opt, item = evoItem, spice = EvolvedRecipeMenu.isSpice(evoItem),
                name = evoItem:getDisplayName(), amount = EvolvedRecipeMenu.amountLeft(evoItem), poison = poison,
                state = EvolvedRecipeMenu.stateRank(evoItem) + (poison and EvolvedRecipeMenu.KNOWN_POISON or 0) })
        end
    end
    return result
end

---@diagnostic disable-next-line: duplicate-set-field
ISInventoryPaneContextMenu.doEvorecipeMenu = function(...)
    local dedupe, spicesLast = EvolvedRecipeMenu.dedupeOn(), EvolvedRecipeMenu.spicesLastOn()
    local alphabetical, markPoison = EvolvedRecipeMenu.alphabeticalOn(), EvolvedRecipeMenu.markPoisonOn()
    if not (dedupe or spicesLast or alphabetical or markPoison) or recording then
        return vanillaMenu(...)
    end
    local timed = isDebugEnabled()
    local t0 = timed and getTimestampMs() or 0
    recording = { byMenu = {}, menus = {}, markPoison = markPoison, itemsByRecipe = {}, recipes = {},
        menuByRecipe = {}, recordedByRecipe = {} }
    local ok, err = pcall(vanillaMenu, ...)
    local t1 = timed and getTimestampMs() or 0
    local added = 0
    if ok and markPoison then
        local player, baseItem = select(3, ...), select(5, ...)
        local okAdd, result = pcall(addSkippedVersions, recording, player, baseItem)
        if okAdd then
            added = result
        else
            EvolvedRecipeMenu.log("couldn't add poisoned / clean copies: %s", tostring(result))
        end
    end
    local rec = recording
    recording = nil
    if not ok then error(err) end

    local removed, moved = 0, 0
    for _, menu in ipairs(rec.menus) do
        local records = rec.byMenu[menu]
        local remove = dedupe and EvolvedRecipeMenu.pickDuplicates(records) or {}
        local n = 0
        for _ in pairs(remove) do n = n + 1 end
        local options = {}
        for i = 1, menu.numOptions - 1 do
            if menu.options[i] then table.insert(options, menu.options[i]) end
        end
        local list = EvolvedRecipeMenu.arrange(options, records, remove, spicesLast, alphabetical)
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
        EvolvedRecipeMenu.log("collapsed %d duplicate option(s)", removed)
    end
    if moved > 0 then
        EvolvedRecipeMenu.log("reordered %d submenu(s)", moved)
    end
    if added > 0 then
        EvolvedRecipeMenu.log("added %d copy(ies) vanilla skipped that differ in known poison", added)
    end
    if timed then EvolvedRecipeMenu.logTimes(rec, t0, t1, ...) end
end

return EvolvedRecipeMenu
