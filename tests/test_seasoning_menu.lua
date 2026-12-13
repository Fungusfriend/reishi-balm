-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the seasoning menu fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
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
        burnt = opts.burnt or false, poison = opts.poison or false }, Item)
end

-- The player: knows an item is poisonous only if it is and knowsPoison is set (IsoGameCharacter.isKnownPoison).
local knowsPoison = true
local thePlayer = { isKnownPoison = function(_, item) return knowsPoison and item.poison == true end }
local playerExists = true
getSpecificPlayer = function(n) assert(n == 0); return playerExists and thePlayer or nil end
function Item:getFullType() return "Base." .. self.type end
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

-- Vanilla's menu, reduced to what matters here: a submenu per recipe, "add random" options first, then one
-- addItemInEvoRecipe per item (spices aren't deduplicated). A string in the item list stands for another mod's
-- option added between items.
local function recipe(name, items, allowFrozen) return { name = name, items = items, allowFrozen = allowFrozen } end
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
local failNext = false
foreignAdd = false
ISInventoryPaneContextMenu.doEvorecipeMenu = function(context, items, player, recipes, baseItem)
    if failNext then failNext = false; error("vanilla broke") end
    menus = {}
    for _, r in ipairs(recipes) do
        local sub = newMenu()
        table.insert(menus, sub)
        sub:addOption("Add random Vegetable", r, "onAdd")
        for _, it in ipairs(r.items) do
            if type(it) == "string" then
                sub:addOption(it, nil, nil, nil, "not an item")
            else
                ISInventoryPaneContextMenu.addItemInEvoRecipe(sub, baseItem, it, it.spice and "(Spice)" or "(1)", r, player)
            end
        end
    end
end

require "ReishiBalm/SeasoningMenu"
local SeasoningMenu = ReishiBalm.SeasoningMenu
-- These cases check vanilla's order within each group; alphabetical order has its own section below.
SeasoningMenu.alphabetical = false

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
SeasoningMenu.enabled = false
m = build({ recipe("Stew", { food("Salt"), food("Salt") }) })[1]
check("disabled: duplicates stay", m.numOptions == 4)
SeasoningMenu.enabled = true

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
SeasoningMenu.spicesLast = false
m = build({ recipe("Stew", mix) })[1]
check("spicesLast off", names(m) == "Add random Vegetable | Salt (Spice) | Carrot (1) | Pepper (Spice) | Potato (1)")
SeasoningMenu.spicesLast = true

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
SeasoningMenu.enabled = false
m = build({ recipe("Stew", mix) })[1]
check("enabled flag beats sandbox", m.numOptions == 7 and m.options[2].name == "Salt (Spice)")
SeasoningMenu.enabled = true
SandboxVars = nil

-- Alphabetical order (on by default): within each group, by item name, ignoring case.
SeasoningMenu.alphabetical = true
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
local function meat(o) o.offAge = 2; o.offAgeMax = 4; o.spice = false; return food("Beef", o) end
local beef = { meat({ age = 1, uses = 0.1, poison = true }), meat({ age = 5 }), meat({ age = 1, burnt = true }),
    meat({ age = 1, uses = 0.9 }), meat({ age = 3, poison = true }) }
m = build({ recipe("Stew", beef) })[1]
check("known poison last", m.options[2].param2 == beef[4] and m.options[3].param2 == beef[2]
    and m.options[4].param2 == beef[3] and m.options[5].param2 == beef[1] and m.options[6].param2 == beef[5])
-- Poison the player doesn't know about doesn't count: the order gives nothing away.
knowsPoison = false
m = build({ recipe("Stew", beef) })[1]
check("unknown poison ignored", m.options[2].param2 == beef[1] and m.options[3].param2 == beef[4]
    and m.options[4].param2 == beef[5] and m.options[5].param2 == beef[2] and m.options[6].param2 == beef[3])
knowsPoison = true
SandboxVars = nil

-- Poison warning (on by default): a copy the player knows is poisoned says so in its tooltip and gets its own entry.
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
m = build({ recipe("Stew", { meat({ age = 1, poison = true }) }) })[1]
check("warning: ingredient marked", tip(m.options[2]) == WARNING)
-- The warning alone: marks, nothing else changes.
SandboxVars = { ReishiBalm = { SeasoningDuplicates = false, SeasoningsLast = false, IngredientsAlphabetical = false } }
m = build({ recipe("Stew", { food("Salt", { poison = true }), carrot, food("Salt") }) })[1]
check("warning alone", names(m) == "Add random Vegetable | Salt (Spice) | Carrot (1) | Salt (Spice)"
    and tip(m.options[2]) == WARNING and tip(m.options[4]) == "")
-- Off: no mark.
SandboxVars = { ReishiBalm = { PoisonWarning = false } }
m = build({ recipe("Stew", { meat({ age = 1, poison = true }) }) })[1]
check("warning off", tip(m.options[2]) == "")
SeasoningMenu.markPoison = false
SandboxVars = nil
m = build({ recipe("Stew", { meat({ age = 1, poison = true }) }) })[1]
check("warning: Lua flag off", tip(m.options[2]) == "")
SeasoningMenu.markPoison = true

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
check("poison: known", SeasoningMenu.isKnownPoison(0, food("Salt", { poison = true })) == true)
check("poison: clean", SeasoningMenu.isKnownPoison(0, food("Salt")) == false)
check("poison: no player number", SeasoningMenu.isKnownPoison(nil, food("Salt", { poison = true })) == false)
playerExists = false
check("poison: no player", SeasoningMenu.isKnownPoison(0, food("Salt", { poison = true })) == false)
playerExists = true
local realKnown = thePlayer.isKnownPoison
thePlayer.isKnownPoison = function() error("no such method") end
check("poison: method fails", SeasoningMenu.isKnownPoison(0, food("Salt", { poison = true })) == false)
thePlayer.isKnownPoison = nil
check("poison: method missing", SeasoningMenu.isKnownPoison(0, food("Salt", { poison = true })) == false)
thePlayer.isKnownPoison = realKnown
check("amountLeft", SeasoningMenu.amountLeft(food("Salt", { uses = 0.25 })) == 0.25)
check("amountLeft: no method", SeasoningMenu.amountLeft({}) == 0)

-- stateRank on its own.
local rank = SeasoningMenu.stateRank
check("rank: fresh < stale < rotten", rank(chicken({ age = 1 })) < rank(chicken({ age = 3 }))
    and rank(chicken({ age = 3 })) < rank(chicken({ age = 5 })))
check("rank: uncooked < cooked", rank(chicken({ age = 1 })) < rank(chicken({ age = 1, cooked = true })))
check("rank: thawed < frozen", rank(chicken({ age = 1 })) < rank(chicken({ age = 1, frozen = true })))
check("rank: freshness before cooking", rank(chicken({ age = 1, cooked = true })) < rank(chicken({ age = 3 })))
check("rank: burnt last", rank(chicken({ age = 5, cooked = true, frozen = true })) < rank(chicken({ burnt = true })))
check("rank: no decay = fresh", rank(food("Salt")) == rank(chicken({ age = 1, cookable = false })))
check("rank: non-food", rank({ food = false }) == 0)

-- Without seasonings last: one alphabetical list.
SeasoningMenu.spicesLast = false
m = build({ recipe("Stew", abc) })[1]
check("alphabetical, one group", names(m) == "Add random Vegetable | Apple (1) | Basil (Spice) | Carrot (1)"
    .. " | onion (1) | Pepper (Spice) | Salt (Spice)")
SeasoningMenu.spicesLast = true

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
SeasoningMenu.alphabetical = false
m = build({ recipe("Stew", { onion, apple }) })[1]
check("alphabetical flag off", names(m) == "Add random Vegetable | onion (1) | Apple (1)")
SeasoningMenu.alphabetical = true

-- arrange: a recorded option missing from the menu (removed by another mod) is left out, nothing else is lost.
local oSalt, oCarrot, oGone = { name = "Salt" }, { name = "Carrot" }, { name = "Gone" }
local list = SeasoningMenu.arrange({ oSalt, oCarrot }, {
    { option = oSalt, spice = true }, { option = oGone, spice = false }, { option = oCarrot, spice = false } }, {}, true)
check("arrange: missing option skipped", #list == 2 and list[1] == oCarrot and list[2] == oSalt)

-- isSpice: Food asks the item; other items ask their script item.
check("isSpice: food spice", SeasoningMenu.isSpice(food("Salt")) == true)
check("isSpice: food", SeasoningMenu.isSpice(carrot) == false)
local function scripted(spice)
    return { food = false, getScriptItem = function() return { isSpice = function() return spice end } end }
end
check("isSpice: script spice", SeasoningMenu.isSpice(scripted(true)) == true)
check("isSpice: script not spice", SeasoningMenu.isSpice(scripted(false)) == false)
check("isSpice: no script item",
    SeasoningMenu.isSpice({ food = false, getScriptItem = function() return nil end }) == false)

-- timeToNextStage
check("no decay: never", SeasoningMenu.timeToNextStage(food("Salt")) == SeasoningMenu.NEVER)
check("non-food: never", SeasoningMenu.timeToNextStage({ food = false }) == SeasoningMenu.NEVER)
check("fresh: to offAge", SeasoningMenu.timeToNextStage(food("Basil", { age = 1, offAge = 4, offAgeMax = 8 })) == 3)
check("stale: to offAgeMax", SeasoningMenu.timeToNextStage(food("Basil", { age = 5, offAge = 4, offAgeMax = 8 })) == 3)
check("stale, never rots: never", SeasoningMenu.timeToNextStage(food("X", { age = 5, offAge = 4 })) == SeasoningMenu.NEVER)

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
