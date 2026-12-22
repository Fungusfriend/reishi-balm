-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the evolved recipe menu fix and tweaks: LuaJIT with stubs for the game API. Run
-- tests/run-tests.ps1.
local root = arg[1]
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
package.preload["ISUI/ISInventoryPaneContextMenu"] = function() return true end
instanceof = function(o, cls) return cls == "Food" and o.food == true end

-- Minimal ISContextMenu: the fields and methods addOption / removeOptionByName use.
local Menu = {}
Menu.__index = Menu
local function newMenu() return setmetatable({ options = {}, numOptions = 1, optionPool = {} }, Menu) end
function Menu:addOption(name, target, onSelect, p1, p2, p3)
    local o = { id = self.numOptions, name = name, target = target, onSelect = onSelect, param1 = p1, param2 = p2, param3 = p3 }
    self.options[self.numOptions] = o
    self.numOptions = self.numOptions + 1
    return o
end
function Menu:calcHeight() end
function Menu:calcWidth() return 100 end
function Menu:setWidth() end

-- Items. Stage names as Food.getName gives them; offAge 1e9 = no decay.
local Item = {}
Item.__index = Item
local function food(t, opts)
    opts = opts or {}
    return setmetatable({ food = true, type = t, age = opts.age or 0, offAge = opts.offAge or 1000000000,
        offAgeMax = opts.offAgeMax or 1000000000, uses = opts.uses or 1, frozen = opts.frozen or false,
        spice = opts.spice ~= false, cookable = opts.cookable or false, cooked = opts.cooked or false,
        burnt = opts.burnt or false, poison = opts.poison or false, use = opts.use }, Item)
end

-- The player: knows an item is poisonous only if it is and knowsPoison is set (IsoGameCharacter.isKnownPoison).
local knowsPoison = true
local thePlayer = { isKnownPoison = function(_, item) return knowsPoison and item.poison == true end,
    getPerkLevel = function(_, perk) return 0 end }
local playerExists = true
getSpecificPlayer = function(n) assert(n == 0); return playerExists and thePlayer or nil end
function Item:getFullType() return "Base." .. self.type end
function Item:getType() return self.type end
function Item:isFresh() return self.age < self.offAge end
function Item:isRotten() return self.age >= self.offAgeMax end
function Item:getAge() return self.age end
function Item:getOffAge() return self.offAge end
function Item:getOffAgeMax() return self.offAgeMax end
function Item:getCurrentUsesFloat() return self.uses end
function Item:isFrozen() return self.frozen end
function Item:isSpice() return self.spice end
function Item:isCooked() return self.cooked end
function Item:isBurnt() return self.burnt end
function Item:getDisplayName() return self.type end
-- Labels in Food.getName's order: Burnt instead of the freshness label, then Cooked or Uncooked, then Frozen.
function Item:getName()
    local tags = {}
    if self.burnt then table.insert(tags, "Burnt")
    elseif self.offAge < 1000000000 and self:isFresh() then table.insert(tags, "Fresh")
    elseif self.offAgeMax < 1000000000 and self:isRotten() then table.insert(tags, "Rotten")
    elseif self.offAgeMax < 1000000000 then table.insert(tags, "Stale") end
    if self.cooked and not self.burnt then table.insert(tags, "Cooked")
    elseif self.cookable and not self.burnt then table.insert(tags, "Uncooked") end
    if self.frozen then table.insert(tags, "Frozen") end
    if #tags == 0 then return self.type end
    return self.type .. " (" .. table.concat(tags, ", ") .. ")"
end

-- Vanilla's menu, reduced to what matters here: a submenu per recipe, the item list passed to getEvoItemCategories,
-- "add random" options first, then one addItemInEvoRecipe per item. Spices are never deduplicated; with plain = true
-- (as vanilla always does), non-spice food is listed once per type and amount (getRealEvolvedItemUse), the first copy
-- kept. A string in the item list stands for another mod's option added between items.
local function recipe(name, items, allowFrozen, plain)
    return { name = name, items = items, allowFrozen = allowFrozen, plain = plain }
end
-- A Java ArrayList, as getItemsCanBeUse returns.
local function jlist(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local menus
ISInventoryPaneContextMenu = {}
ISInventoryPaneContextMenu.addItemInEvoRecipe = function(sub, baseItem, evoItem, extraInfo, evorecipe2, player)
    if foreignAdd then sub:addOption("Other mod", nil, nil, nil, "not the item"); return end
    local opt = sub:addOption(evoItem:getName() .. " " .. extraInfo, evorecipe2, "onAdd", baseItem, evoItem, player)
    -- As vanilla: a tooltip only for an unavailable option.
    if evoItem.frozen and not evorecipe2.allowFrozen then
        opt.notAvailable = true
        opt.toolTip = { description = "frozen" }
    end
end
-- Vanilla's tooltip pool and the game's "Poisonous" text.
local tooltipsMade = 0
ISInventoryPaneContextMenu.addToolTip = function() tooltipsMade = tooltipsMade + 1; return { description = "" } end
getText = function(key) assert(key == "Tooltip_food_Poisonous"); return "Poisonous" end
Perks = { Cooking = "Cooking" }
getTimestampMs = function() return 0 end
-- useCalls counts calls; with failUseAfter set, calls after that many fail.
local useCalls, failUseAfter = 0, nil
ISInventoryPaneContextMenu.getRealEvolvedItemUse = function(evoItem, evorecipe2, cookingLvl)
    useCalls = useCalls + 1
    if failUseAfter and useCalls > failUseAfter then error("use broke") end
    return evoItem.use or 1
end
ISInventoryPaneContextMenu.getEvoItemCategories = function(items, evorecipe) return {} end
local failNext = false
foreignAdd = false
ISInventoryPaneContextMenu.doEvorecipeMenu = function(context, items, player, recipes, baseItem)
    if failNext then failNext = false; error("vanilla broke") end
    menus = {}
    for _, r in ipairs(recipes) do
        local sub = newMenu()
        table.insert(menus, sub)
        local list = {}
        for _, it in ipairs(r.items) do if type(it) ~= "string" then table.insert(list, it) end end
        if not r.noCategories then ISInventoryPaneContextMenu.getEvoItemCategories(jlist(list), r) end
        sub:addOption("Add random Vegetable", r, "onAdd")
        local listOfAddedItems = {}
        for _, it in ipairs(r.items) do
            if type(it) == "string" then
                sub:addOption(it, nil, nil, nil, "not an item")
            else
                local extraInfo = it.spice and "(Spice)" or "(1)"
                local evoItem = it
                if r.plain and not it.spice then
                    local use = ISInventoryPaneContextMenu.getRealEvolvedItemUse(it, r, 0)
                    extraInfo = use and ("(" .. use .. ")") or ""
                    if listOfAddedItems[it:getType()] and listOfAddedItems[it:getType()] == use then
                        evoItem = nil
                    else
                        listOfAddedItems[it:getType()] = use
                    end
                end
                if evoItem and evoItem ~= baseItem then
                    if baseItem:getFullType() == "Base.Chum" then extraInfo = "" end
                    ISInventoryPaneContextMenu.addItemInEvoRecipe(sub, baseItem, evoItem, extraInfo, r, player)
                end
            end
        end
    end
end

require "ReishiBalm/EvolvedRecipeMenu"
local EvolvedRecipeMenu = ReishiBalm.EvolvedRecipeMenu
-- These cases check vanilla's order within each group; alphabetical order has its own section below.
EvolvedRecipeMenu.alphabetical = false

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end
local function names(menu)
    local t = {}
    for i = 1, menu.numOptions - 1 do t[i] = menu.options[i].name end
    return table.concat(t, " | ")
end
local function idsOk(menu)
    for i = 1, menu.numOptions - 1 do
        if not menu.options[i] or menu.options[i].id ~= i then return false end
    end
    return menu.options[menu.numOptions] == nil
end
local function build(recipes) ISInventoryPaneContextMenu.doEvorecipeMenu({}, {}, 0, recipes, food("Pot")); return menus end

-- Non-decaying duplicates: one entry, the one with the least left.
local salts = { food("Salt", { uses = 0.8 }), food("Salt", { uses = 0.3 }), food("Salt", { uses = 0.5 }) }
local m = build({ recipe("Stew", salts) })[1]
check("salt collapsed", names(m) == "Add random Vegetable | Salt (Spice)")
check("salt keeps least left", m.options[2].param2 == salts[2])
check("salt ids and count", idsOk(m) and m.numOptions == 3)
check("removed options pooled", #m.optionPool == 2)

-- Fresh duplicates: the one nearest to going stale. Stale: nearest to rotting. Fresh and stale stay apart.
local basil = {
    food("Basil", { age = 1, offAge = 4, offAgeMax = 8 }),
    food("Basil", { age = 3, offAge = 4, offAgeMax = 8 }),   -- fresh, 1 day to stale
    food("Basil", { age = 2, offAge = 4, offAgeMax = 8 }),
    food("Basil", { age = 5, offAge = 4, offAgeMax = 8 }),
    food("Basil", { age = 7, offAge = 4, offAgeMax = 8 }),   -- stale, 1 day to rotten
}
m = build({ recipe("Soup", basil) })[1]
check("fresh and stale kept apart", names(m) == "Add random Vegetable | Basil (Fresh) (Spice) | Basil (Stale) (Spice)")
check("fresh keeps nearest to stale", m.options[2].param2 == basil[2])
check("stale keeps nearest to rotten", m.options[3].param2 == basil[5])
check("kept option stays where it was (after the first fresh one is removed)", idsOk(m))

-- Decay beats amount left: a full jar about to go stale wins over a nearly empty fresher one.
local mayo = { food("Mayo", { age = 1, offAge = 10, offAgeMax = 13, uses = 0.1 }),
    food("Mayo", { age = 9, offAge = 10, offAgeMax = 13, uses = 1 }) }
m = build({ recipe("Salad", mayo) })[1]
check("decay first, then amount", m.options[2].param2 == mayo[2])

-- Rotten: no next stage, so the least left wins; equal in every way: the first stays.
local rotten = { food("Chives", { age = 9, offAge = 2, offAgeMax = 4, uses = 1 }),
    food("Chives", { age = 20, offAge = 2, offAgeMax = 4, uses = 0.5 }) }
m = build({ recipe("Salad", rotten) })[1]
check("rotten keeps least left", m.numOptions == 3 and m.options[2].param2 == rotten[2])
local same = { food("Pepper"), food("Pepper") }
m = build({ recipe("Salad", same) })[1]
check("full tie keeps the first", m.options[2].param2 == same[1])

-- Frozen (unavailable) and thawed stay apart; with frozen allowed, frozen ones still differ by name.
local mixed = { food("Butter"), food("Butter", { frozen = true }), food("Butter"), food("Butter", { frozen = true }) }
m = build({ recipe("Stew", mixed) })[1]
check("frozen kept apart", names(m) == "Add random Vegetable | Butter (Spice) | Butter (Frozen) (Spice)")
check("frozen option still unavailable", m.options[3].notAvailable == true)

-- Different types with no duplicates are left as they are, in order.
local varied = { food("Salt"), food("Pepper"), food("Salt"), food("Oregano") }
m = build({ recipe("Stew", varied) })[1]
check("order kept", names(m) == "Add random Vegetable | Salt (Spice) | Pepper (Spice) | Oregano (Spice)")

-- Each recipe submenu is handled on its own.
local ms = build({ recipe("Stew", { food("Salt"), food("Salt") }), recipe("Soup", { food("Salt") }) })
check("two submenus", ms[1].numOptions == 3 and ms[2].numOptions == 3)

-- addItemInEvoRecipe outside the menu build: passed through, nothing recorded or removed.
local loose = newMenu()
ISInventoryPaneContextMenu.addItemInEvoRecipe(loose, nil, food("Salt"), "(Spice)", recipe("Stew", {}), 0)
ISInventoryPaneContextMenu.addItemInEvoRecipe(loose, nil, food("Salt"), "(Spice)", recipe("Stew", {}), 0)
check("outside the build: untouched", loose.numOptions == 3)

-- An option that isn't the item's (param2 mismatch, e.g. a changed vanilla) is never recorded or removed.
foreignAdd = true
m = build({ recipe("Stew", { food("Salt"), food("Salt") }) })[1]
foreignAdd = false
check("foreign options untouched", m.numOptions == 4 and m.options[3].name == "Other mod")

-- A vanilla error is passed on, and the next build works.
failNext = true
local ok, err = pcall(build, { recipe("Stew", {}) })
check("error passed on", not ok and tostring(err):find("vanilla broke") ~= nil)
m = build({ recipe("Stew", { food("Salt"), food("Salt") }) })[1]
check("works after an error", m.numOptions == 3)

-- Turned off: vanilla's list.
EvolvedRecipeMenu.enabled = false
m = build({ recipe("Stew", { food("Salt"), food("Salt") }) })[1]
check("disabled: duplicates stay", m.numOptions == 4)
EvolvedRecipeMenu.enabled = true

-- Seasonings after the other ingredients, each group in vanilla's order, "Add random ..." still first.
local carrot, potato = food("Carrot", { spice = false }), food("Potato", { spice = false })
local mix = { food("Salt"), carrot, food("Pepper"), potato, food("Salt") }
m = build({ recipe("Stew", mix) })[1]
check("spices last", names(m) == "Add random Vegetable | Carrot (1) | Potato (1) | Salt (Spice) | Pepper (Spice)")
check("spices last: items kept", m.options[2].param2 == carrot and m.options[3].param2 == potato)
check("spices last: ids and count", idsOk(m) and m.numOptions == 6)
check("spices last: only the duplicate pooled", #m.optionPool == 1)

-- No duplicates, only the order to fix.
m = build({ recipe("Stew", { food("Salt"), carrot }) })[1]
check("reordered without duplicates", names(m) == "Add random Vegetable | Carrot (1) | Salt (Spice)" and idsOk(m))

-- Already in order, or food only: untouched.
m = build({ recipe("Stew", { carrot, potato, food("Salt") }) })[1]
check("already in order", names(m) == "Add random Vegetable | Carrot (1) | Potato (1) | Salt (Spice)")
m = build({ recipe("Stew", { potato, carrot }) })[1]
check("food only: vanilla order", names(m) == "Add random Vegetable | Potato (1) | Carrot (1)")

-- Another mod's options keep their slots; recorded options move only among their own.
m = build({ recipe("Stew", { food("Salt"), "Other A", carrot, "Other B", potato }) })[1]
check("foreign slots kept",
    names(m) == "Add random Vegetable | Carrot (1) | Other A | Potato (1) | Other B | Salt (Spice)" and idsOk(m))

-- spicesLast off: duplicates collapsed, vanilla's order kept.
EvolvedRecipeMenu.spicesLast = false
m = build({ recipe("Stew", mix) })[1]
check("spicesLast off", names(m) == "Add random Vegetable | Salt (Spice) | Carrot (1) | Pepper (Spice) | Potato (1)")
EvolvedRecipeMenu.spicesLast = true

-- Sandbox options. Duplicates off: every seasoning entry stays, still listed last.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false } }
m = build({ recipe("Stew", mix) })[1]
check("sandbox: duplicates off, still sorted", names(m)
    == "Add random Vegetable | Carrot (1) | Potato (1) | Salt (Spice) | Pepper (Spice) | Salt (Spice)" and idsOk(m))
-- Seasonings last off: collapsed, vanilla's order.
SandboxVars = { ReishiBalm = { SeasoningsLast = false } }
m = build({ recipe("Stew", mix) })[1]
check("sandbox: last off", names(m) == "Add random Vegetable | Salt (Spice) | Carrot (1) | Pepper (Spice) | Potato (1)")
-- Both off: vanilla's menu, untouched.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false, SeasoningsLast = false } }
m = build({ recipe("Stew", mix) })[1]
check("sandbox: both off", names(m)
    == "Add random Vegetable | Salt (Spice) | Carrot (1) | Pepper (Spice) | Potato (1) | Salt (Spice)")
-- enabled = false turns off both, whatever the sandbox says.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = true, SeasoningsLast = true } }
EvolvedRecipeMenu.enabled = false
m = build({ recipe("Stew", mix) })[1]
check("enabled flag beats sandbox", m.numOptions == 7 and m.options[2].name == "Salt (Spice)")
EvolvedRecipeMenu.enabled = true
SandboxVars = nil

-- Alphabetical order (on by default): within each group, by item name, ignoring case.
EvolvedRecipeMenu.alphabetical = true
local onion, apple = food("onion", { spice = false }), food("Apple", { spice = false })
local abc = { food("Salt"), carrot, food("Pepper"), onion, apple, food("Basil"), food("Salt") }
m = build({ recipe("Stew", abc) })[1]
check("alphabetical in groups", names(m) == "Add random Vegetable | Apple (1) | Carrot (1) | onion (1)"
    .. " | Basil (Spice) | Pepper (Spice) | Salt (Spice)" and idsOk(m))
check("alphabetical: items kept", m.options[2].param2 == apple and m.options[4].param2 == onion)

-- Sorted by the item's name, stage included: fresh before stale. Equal names keep vanilla's order (duplicates
-- fix off, so both potatoes stay).
local stages = { food("Basil", { age = 7, offAge = 4, offAgeMax = 8 }), food("Basil", { age = 1, offAge = 4,
    offAgeMax = 8 }) }
m = build({ recipe("Stew", stages) })[1]
check("alphabetical: stages", names(m) == "Add random Vegetable | Basil (Fresh) (Spice) | Basil (Stale) (Spice)")
local potato2 = food("Potato", { spice = false })
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false } }
m = build({ recipe("Stew", { potato2, apple, potato }) })[1]
SandboxVars = nil
check("alphabetical: equal names stable", m.options[3].param2 == potato2 and m.options[4].param2 == potato)

-- The same item by state: fresh, stale, rotten; uncooked before cooked; thawed before frozen; burnt last. Sorting by
-- the full name would put "Cooked" before "Uncooked" and "Burnt" first.
local function chicken(o)
    o.spice = false; o.cookable = true; o.offAge = o.offAge or 2; o.offAgeMax = o.offAgeMax or 4
    return food("Chicken", o)
end
local chickens = {
    chicken({ age = 5, cooked = true }),                 -- Rotten, Cooked
    chicken({ age = 1, burnt = true }),                  -- Burnt
    chicken({ age = 1, frozen = true }),                 -- Fresh, Uncooked, Frozen
    chicken({ age = 3 }),                                -- Stale, Uncooked
    chicken({ age = 1, cooked = true }),                 -- Fresh, Cooked
    food("Apple", { spice = false }),
    chicken({ age = 1 }),                                -- Fresh, Uncooked
    chicken({ age = 3, cooked = true, frozen = true }),  -- Stale, Cooked, Frozen
}
m = build({ recipe("Stew", chickens) })[1]
check("by state", names(m) == "Add random Vegetable | Apple (1) | Chicken (Fresh, Uncooked) (1)"
    .. " | Chicken (Fresh, Uncooked, Frozen) (1) | Chicken (Fresh, Cooked) (1) | Chicken (Stale, Uncooked) (1)"
    .. " | Chicken (Stale, Cooked, Frozen) (1) | Chicken (Rotten, Cooked) (1) | Chicken (Burnt) (1)")
check("by state: items kept", m.options[3].param2 == chickens[7] and m.options[9].param2 == chickens[2])

-- Then by amount left, least first (duplicates fix off, so every copy stays).
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false } }
local salts3 = { food("Salt", { uses = 0.8 }), food("Salt", { uses = 0.2 }), food("Salt", { uses = 0.5 }) }
m = build({ recipe("Stew", salts3) })[1]
check("amount: least first", m.options[2].param2 == salts3[2] and m.options[3].param2 == salts3[3]
    and m.options[4].param2 == salts3[1])
-- State comes before amount: a nearly empty stale jar after a full fresh one.
local mayo2 = { food("Mayo", { age = 11, offAge = 10, offAgeMax = 13, uses = 0.1 }),
    food("Mayo", { age = 1, offAge = 10, offAgeMax = 13, uses = 1 }) }
m = build({ recipe("Stew", mayo2) })[1]
check("amount after state", m.options[2].param2 == mayo2[2] and m.options[3].param2 == mayo2[1])

-- Known poison: after every copy without it, even a rotten or burnt one; then by state and amount as usual.
local function shroom(o) o.offAge = 2; o.offAgeMax = 4; o.spice = false; return food("Mushroom", o) end
local shrooms = { shroom({ age = 1, uses = 0.1, poison = true }), shroom({ age = 5 }), shroom({ age = 1, burnt = true }),
    shroom({ age = 1, uses = 0.9 }), shroom({ age = 3, poison = true }) }
m = build({ recipe("Stew", shrooms) })[1]
check("known poison last", m.options[2].param2 == shrooms[4] and m.options[3].param2 == shrooms[2]
    and m.options[4].param2 == shrooms[3] and m.options[5].param2 == shrooms[1] and m.options[6].param2 == shrooms[5])
-- Poison the player doesn't know about doesn't count: the order gives nothing away.
knowsPoison = false
m = build({ recipe("Stew", shrooms) })[1]
check("unknown poison ignored", m.options[2].param2 == shrooms[1] and m.options[3].param2 == shrooms[4]
    and m.options[4].param2 == shrooms[5] and m.options[5].param2 == shrooms[2] and m.options[6].param2 == shrooms[3])
knowsPoison = true
SandboxVars = nil

-- Poison warning (on by default): a copy the player knows is poisoned says so in its tooltip and gets its own entry.
-- Vanilla can't poison seasonings: the poisoned Salt cases below cover mods that can.
local WARNING = " <BHC> Poisonous"
local function tip(o) return o.toolTip and o.toolTip.description or "" end
local saltyW = { food("Salt", { uses = 0.1, poison = true }), food("Salt", { uses = 0.9 }), food("Salt", { uses = 0.5 }),
    food("Salt", { uses = 0.05, poison = true }) }
local made = tooltipsMade
m = build({ recipe("Stew", saltyW) })[1]
check("warning: own entry", m.numOptions == 4)
check("warning: clean first, least left", m.options[2].param2 == saltyW[3] and tip(m.options[2]) == "")
check("warning: marked copy, least left", m.options[3].param2 == saltyW[4] and tip(m.options[3]) == WARNING)
check("warning: tooltip from vanilla's pool", tooltipsMade == made + 2)
-- After vanilla's own tooltip text (frozen and not allowed).
m = build({ recipe("Stew", { food("Butter", { frozen = true, poison = true }) }) })[1]
check("warning: after vanilla's text", tip(m.options[2]) == "frozen <BR> " .. WARNING and m.options[2].notAvailable)
-- Poison the player can't see: no mark, one entry.
knowsPoison = false
m = build({ recipe("Stew", saltyW) })[1]
check("warning: hidden poison unmarked", m.numOptions == 3 and tip(m.options[2]) == "")
knowsPoison = true
-- Non-seasonings are marked too (vanilla already lists them once per type and amount).
m = build({ recipe("Stew", { shroom({ age = 1, poison = true }) }) })[1]
check("warning: ingredient marked", tip(m.options[2]) == WARNING)
-- The warning alone: marks, nothing else changes.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false, SeasoningsLast = false, IngredientsAlphabetical = false } }
m = build({ recipe("Stew", { food("Salt", { poison = true }), carrot, food("Salt") }) })[1]
check("warning alone", names(m) == "Add random Vegetable | Salt (Spice) | Carrot (1) | Salt (Spice)"
    and tip(m.options[2]) == WARNING and tip(m.options[4]) == "")
-- Off: no mark.
SandboxVars = { ReishiBalm = { PoisonWarning = false } }
m = build({ recipe("Stew", { shroom({ age = 1, poison = true }) }) })[1]
check("warning off", tip(m.options[2]) == "")
EvolvedRecipeMenu.markPoison = false
SandboxVars = nil
m = build({ recipe("Stew", { shroom({ age = 1, poison = true }) }) })[1]
check("warning: Lua flag off", tip(m.options[2]) == "")
EvolvedRecipeMenu.markPoison = true

-- Vanilla lists non-spice food once per type and amount, keeping the first copy. With the warning on, the mod adds
-- the copy vanilla skipped when it differs in known poison: the poisoned one, or the clean one if vanilla kept a
-- poisoned copy. Either way: one clean entry, one marked entry.
local function veg(o) o.spice = false; return food("Mushroom", o) end
local cleanFirst = { veg({ use = 2 }), veg({ use = 2, poison = true }) }
m = build({ recipe("Stew", cleanFirst, nil, true) })[1]
check("skipped: poisoned added", m.numOptions == 4 and m.options[2].param2 == cleanFirst[1]
    and m.options[3].param2 == cleanFirst[2] and tip(m.options[3]) == WARNING)
check("skipped: vanilla's amount text", names(m) == "Add random Vegetable | Mushroom (2) | Mushroom (2)")
local poisonFirst = { veg({ use = 2, poison = true }), veg({ use = 2 }) }
m = build({ recipe("Stew", poisonFirst, nil, true) })[1]
check("skipped: clean added, listed first", m.numOptions == 4 and m.options[2].param2 == poisonFirst[2]
    and tip(m.options[2]) == "" and m.options[3].param2 == poisonFirst[1] and tip(m.options[3]) == WARNING)
-- Many copies: one entry per type, amount, and known poison, the first of each in vanilla's order (then sorted).
local many = { veg({ use = 2 }), veg({ use = 2, poison = true }), veg({ use = 2 }), veg({ use = 2, poison = true }),
    veg({ use = 3, poison = true }), veg({ use = 3 }) }
m = build({ recipe("Stew", many, nil, true) })[1]
check("skipped: one per key", m.numOptions == 6 and m.options[2].param2 == many[1] and m.options[3].param2 == many[6]
    and m.options[4].param2 == many[5] and m.options[5].param2 == many[2])
-- Poison the player can't see: vanilla's single entry, nothing added.
knowsPoison = false
m = build({ recipe("Stew", poisonFirst, nil, true) })[1]
check("skipped: hidden poison, vanilla's entry", m.numOptions == 3 and m.options[2].param2 == poisonFirst[1])
knowsPoison = true
-- Warning off: nothing added.
SandboxVars = { ReishiBalm = { PoisonWarning = false } }
m = build({ recipe("Stew", cleanFirst, nil, true) })[1]
check("skipped: warning off", m.numOptions == 3)
SandboxVars = nil
-- Chum: vanilla shows no amount; the added copy doesn't either.
local chum = food("Chum", { spice = false })
ISInventoryPaneContextMenu.doEvorecipeMenu({}, {}, 0, { recipe("Bait", cleanFirst, nil, true) }, chum)
check("skipped: chum text", names(menus[1]) == "Add random Vegetable | Mushroom  | Mushroom ")
-- The base item itself is never added.
local pot = veg({ use = 2, poison = true })
ISInventoryPaneContextMenu.doEvorecipeMenu({}, {}, 0, { recipe("Stew", { veg({ use = 2 }), pot }, nil, true) }, pot)
check("skipped: base item left out", menus[1].numOptions == 3)
-- No list captured (another mod replaced vanilla's loop): nothing added, no error.
local r = recipe("Stew", cleanFirst, nil, true); r.noCategories = true
m = build({ r })[1]
check("skipped: no list, nothing added", m.numOptions == 3)
-- An error while adding is caught: the menu is still built.
useCalls, failUseAfter = 0, 2   -- vanilla's two calls work, the mod's fail
local okBuild = pcall(build, { recipe("Stew", cleanFirst, nil, true) })
failUseAfter = nil
check("skipped: error caught", okBuild and menus[1].numOptions == 3)
-- Another mod wrapping addItemInEvoRecipe sees each item once.
local seen, wrapped = {}, ISInventoryPaneContextMenu.addItemInEvoRecipe
ISInventoryPaneContextMenu.addItemInEvoRecipe = function(sub, b, it, ...)
    seen[it] = (seen[it] or 0) + 1
    return wrapped(sub, b, it, ...)
end
m = build({ recipe("Stew", many, nil, true) })[1]
ISInventoryPaneContextMenu.addItemInEvoRecipe = wrapped
local once = true
for _, n in pairs(seen) do if n ~= 1 then once = false end end
check("skipped: other mods see each item once", once and seen[many[2]] == 1 and seen[many[3]] == nil)
-- Vanilla deduplicates each recipe on its own: an item listed in one recipe still counts as skipped in another.
local both = { veg({ use = 2 }), veg({ use = 2, poison = true }) }
local ms = build({ recipe("Stew", both, nil, true), recipe("Soup", both, nil, true) })
check("skipped: each recipe on its own", ms[1].numOptions == 4 and ms[2].numOptions == 4
    and ms[2].options[3].param2 == both[2])
-- Cost: the mod never fetches the item list again (outside debug mode), and asks each item's amount once more than
-- vanilla does, plus once per added copy.
local fetched = 0
local function fetching(r) r.getItemsCanBeUse = function() fetched = fetched + 1 end; return r end
local big = {}
for i = 1, 500 do big[i] = food("Veg" .. (i % 50), { spice = false, use = 1 + i % 3, poison = i % 7 == 0 }) end
useCalls = 0
ms = build({ fetching(recipe("Stew", big, nil, true)), fetching(recipe("Soup", big, nil, true)) })
local added = (ms[1].numOptions - 2) + (ms[2].numOptions - 2)   -- entries besides "add random", an upper bound
check("cost: no re-fetch", fetched == 0)
check("cost: amount asked about twice per item", useCalls <= 2 * 1000 + 2 * added)
-- Debug mode: logs the times and measures one re-fetch per recipe, after the menu is built.
local logged
local realPrint = print
print = function(msg) logged = msg end
isDebugEnabled = function() return true end
ISInventoryPaneContextMenu.doEvorecipeMenu({}, {}, 0,
    { fetching(recipe("Stew", big, nil, true)), fetching(recipe("Soup", big, nil, true)) }, food("Pot"), {})
isDebugEnabled = function() return false end
print = realPrint
check("debug: re-fetch measured once per recipe", fetched == 2)
check("debug: times logged", logged ~= nil and logged:find("menu built in 0 ms", 1, true) ~= nil
    and logged:find("(2 recipe(s), 1000 item(s))", 1, true) ~= nil and logged:find("re-fetch would take 0 ms", 1, true))

-- With the warning off, the duplicates fix keeps a clean copy over one the player knows is poisoned, even if the
-- poisoned one is closer to going off or has less left. Poison the player can't see doesn't count. All
-- known-poisoned: the usual rules.
SandboxVars = { ReishiBalm = { PoisonWarning = false } }
local salty = { food("Salt", { uses = 0.1, poison = true }), food("Salt", { uses = 0.9 }), food("Salt", { uses = 0.5 }) }
m = build({ recipe("Stew", salty) })[1]
check("dedupe: clean over known poison", m.numOptions == 3 and m.options[2].param2 == salty[3])
local basilP = { food("Basil", { age = 3, offAge = 4, offAgeMax = 8, poison = true }),
    food("Basil", { age = 1, offAge = 4, offAgeMax = 8 }) }
m = build({ recipe("Stew", basilP) })[1]
check("dedupe: clean over nearer to stale", m.numOptions == 3 and m.options[2].param2 == basilP[2])
knowsPoison = false
m = build({ recipe("Stew", salty) })[1]
check("dedupe: unknown poison ignored", m.options[2].param2 == salty[1])
knowsPoison = true
local allP = { food("Salt", { uses = 0.6, poison = true }), food("Salt", { uses = 0.2, poison = true }) }
m = build({ recipe("Stew", allP) })[1]
check("dedupe: all poisoned, least left", m.numOptions == 3 and m.options[2].param2 == allP[2])
SandboxVars = nil

-- isKnownPoison and amountLeft on their own.
check("poison: known", EvolvedRecipeMenu.isKnownPoison(0, food("Salt", { poison = true })) == true)
check("poison: clean", EvolvedRecipeMenu.isKnownPoison(0, food("Salt")) == false)
check("poison: no player number", EvolvedRecipeMenu.isKnownPoison(nil, food("Salt", { poison = true })) == false)
playerExists = false
check("poison: no player", EvolvedRecipeMenu.isKnownPoison(0, food("Salt", { poison = true })) == false)
playerExists = true
local realKnown = thePlayer.isKnownPoison
thePlayer.isKnownPoison = function() error("no such method") end
check("poison: method fails", EvolvedRecipeMenu.isKnownPoison(0, food("Salt", { poison = true })) == false)
thePlayer.isKnownPoison = nil
check("poison: method missing", EvolvedRecipeMenu.isKnownPoison(0, food("Salt", { poison = true })) == false)
thePlayer.isKnownPoison = realKnown
check("amountLeft", EvolvedRecipeMenu.amountLeft(food("Salt", { uses = 0.25 })) == 0.25)
check("amountLeft: no method", EvolvedRecipeMenu.amountLeft({}) == 0)

-- stateRank on its own.
local rank = EvolvedRecipeMenu.stateRank
check("rank: fresh < stale < rotten", rank(chicken({ age = 1 })) < rank(chicken({ age = 3 }))
    and rank(chicken({ age = 3 })) < rank(chicken({ age = 5 })))
check("rank: uncooked < cooked", rank(chicken({ age = 1 })) < rank(chicken({ age = 1, cooked = true })))
check("rank: thawed < frozen", rank(chicken({ age = 1 })) < rank(chicken({ age = 1, frozen = true })))
check("rank: freshness before cooking", rank(chicken({ age = 1, cooked = true })) < rank(chicken({ age = 3 })))
check("rank: burnt last", rank(chicken({ age = 5, cooked = true, frozen = true })) < rank(chicken({ burnt = true })))
check("rank: no decay = fresh", rank(food("Salt")) == rank(chicken({ age = 1, cookable = false })))
check("rank: non-food", rank({ food = false }) == 0)

-- Without seasonings last: one alphabetical list.
EvolvedRecipeMenu.spicesLast = false
m = build({ recipe("Stew", abc) })[1]
check("alphabetical, one group", names(m) == "Add random Vegetable | Apple (1) | Basil (Spice) | Carrot (1)"
    .. " | onion (1) | Pepper (Spice) | Salt (Spice)")
EvolvedRecipeMenu.spicesLast = true

-- Without the duplicates fix: duplicates end up next to each other.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false } }
m = build({ recipe("Stew", abc) })[1]
check("alphabetical groups duplicates", names(m) == "Add random Vegetable | Apple (1) | Carrot (1) | onion (1)"
    .. " | Basil (Spice) | Pepper (Spice) | Salt (Spice) | Salt (Spice)")

-- Other mods' options keep their slots.
m = build({ recipe("Stew", { food("Salt"), "Other A", onion, carrot }) })[1]
check("alphabetical: foreign slots kept", names(m) == "Add random Vegetable | Carrot (1) | Other A | onion (1)"
    .. " | Salt (Spice)")

-- Sandbox option off: vanilla's order within each group.
SandboxVars = { ReishiBalm = { IngredientsAlphabetical = false } }
m = build({ recipe("Stew", abc) })[1]
check("sandbox: alphabetical off", names(m) == "Add random Vegetable | Carrot (1) | onion (1) | Apple (1)"
    .. " | Salt (Spice) | Pepper (Spice) | Basil (Spice)")

-- Alphabetical alone (fix and seasonings last off): sorted, duplicates kept, one group.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false, SeasoningsLast = false } }
m = build({ recipe("Stew", abc) })[1]
check("sandbox: alphabetical alone", names(m) == "Add random Vegetable | Apple (1) | Basil (Spice) | Carrot (1)"
    .. " | onion (1) | Pepper (Spice) | Salt (Spice) | Salt (Spice)")

-- All three off: vanilla's menu.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false, SeasoningsLast = false, IngredientsAlphabetical = false } }
m = build({ recipe("Stew", abc) })[1]
check("sandbox: all off", names(m) == "Add random Vegetable | Salt (Spice) | Carrot (1) | Pepper (Spice)"
    .. " | onion (1) | Apple (1) | Basil (Spice) | Salt (Spice)")
SandboxVars = nil

-- The Lua flag turns it off whatever the sandbox says.
EvolvedRecipeMenu.alphabetical = false
m = build({ recipe("Stew", { onion, apple }) })[1]
check("alphabetical flag off", names(m) == "Add random Vegetable | onion (1) | Apple (1)")
EvolvedRecipeMenu.alphabetical = true

-- arrange: a recorded option missing from the menu (removed by another mod) is left out, nothing else is lost.
local oSalt, oCarrot, oGone = { name = "Salt" }, { name = "Carrot" }, { name = "Gone" }
local list = EvolvedRecipeMenu.arrange({ oSalt, oCarrot }, {
    { option = oSalt, spice = true }, { option = oGone, spice = false }, { option = oCarrot, spice = false } }, {}, true)
check("arrange: missing option skipped", #list == 2 and list[1] == oCarrot and list[2] == oSalt)

-- isSpice: Food asks the item; other items ask their script item.
check("isSpice: food spice", EvolvedRecipeMenu.isSpice(food("Salt")) == true)
check("isSpice: food", EvolvedRecipeMenu.isSpice(carrot) == false)
local function scripted(spice)
    return { food = false, getScriptItem = function() return { isSpice = function() return spice end } end }
end
check("isSpice: script spice", EvolvedRecipeMenu.isSpice(scripted(true)) == true)
check("isSpice: script not spice", EvolvedRecipeMenu.isSpice(scripted(false)) == false)
check("isSpice: no script item",
    EvolvedRecipeMenu.isSpice({ food = false, getScriptItem = function() return nil end }) == false)

-- timeToNextStage
local toNext, NEVER = EvolvedRecipeMenu.timeToNextStage, EvolvedRecipeMenu.NEVER
check("no decay: never", toNext(food("Salt")) == NEVER)
check("non-food: never", toNext({ food = false }) == NEVER)
check("fresh: to offAge", toNext(food("Basil", { age = 1, offAge = 4, offAgeMax = 8 })) == 3)
check("stale: to offAgeMax", toNext(food("Basil", { age = 5, offAge = 4, offAgeMax = 8 })) == 3)
check("stale, never rots: never", toNext(food("X", { age = 5, offAge = 4 })) == NEVER)

-- EvolvedRecipeMenuVanilla.lua copies part of vanilla's doEvorecipeMenu loop. With the game's media/lua path as
-- arg[2], check the installed game still has those lines (whitespace ignored), so a game update that changes them
-- fails here.
---@type string?
local gameLua = arg[2]
if gameLua == "" then gameLua = nil end
if gameLua then
    local function squash(text) return (text:gsub("%s+", "")) end
    local f = io.open(gameLua .. "/client/ISUI/ISInventoryPaneContextMenu.lua", "r")
    local vanilla = f and squash(f:read("*a")) or ""
    if f then f:close() end
    check("vanilla: file read", vanilla ~= "")
    for _, line in ipairs({
        'local use = ISInventoryPaneContextMenu.getRealEvolvedItemUse(evoItem, evorecipe2, cookingLvl);',
        'if use then extraInfo = "(" .. use .. ")"; end',
        'if listOfAddedItems[evoItem:getType()] and listOfAddedItems[evoItem:getType()] == use then evoItem = nil;',
        'if baseItem:getFullType() == "Base.Chum" then extraInfo = "" end',
        'local catList = ISInventoryPaneContextMenu.getEvoItemCategories(items, evorecipe2);',
        'local items = evorecipe2:getItemsCanBeUse(getSpecificPlayer(player), baseItem, containerList);',
        'if evoItem:isSpice() then',
    }) do
        check("vanilla: " .. line:sub(1, 50), vanilla:find(squash(line), 1, true) ~= nil)
    end
end

print(string.format("%d/%d passed%s", count - fails, count, gameLua and "" or " (game's Lua not checked)"))
os.exit(fails == 0 and 0 or 1)
