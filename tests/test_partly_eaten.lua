-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the partly eaten fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- With the game's media/lua path as arg[2], they load the game's own ISEatFoodAction.lua (from the install, not from
-- this repo) and run the fix through it. Without it, a model of vanilla's new, getDuration, serverStop, eat, and
-- complete stands in.
-- Either way, IsoGameCharacter.Eat is a model of the Java (build 27379912): what each case eats is worked out the
-- way the game does, not that the game does it, which is TESTING.md's job.
---@type string, string?
local root, gameLua = arg[1], arg[2]
if gameLua == "" then gameLua = nil end
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

local ffi = require "ffi"
-- Java floats: food values are floats in the game, and Kahlua converts Lua numbers to float for float parameters.
local function f(x) return tonumber(ffi.new("float", x)) end

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
local client, server = false, false
isClient = function() return client end
isServer = function() return server end
getText = function(key) return key end
ItemTag = { SMOKABLE = "Smokable", SPOON = "Spoon", FORK = "Fork" }
CharacterActionAnims = { Eat = "Eat", Drink = "Drink" }
MoodleType = { FOOD_EATEN = "FoodEaten" }
local function clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
PZMath = { clamp_01 = function(x) return clamp(x, 0, 1) end }
ISInventoryPaneContextMenu = { hasOpenFlame = function() return false end }

ISBaseTimedAction = { Type = "ISBaseTimedAction" }
ISBaseTimedAction.__index = ISBaseTimedAction
---@return table
function ISBaseTimedAction:derive(name)
    local o = setmetatable({}, self)
    self.__index = self
    o.Type = name
    return o
end
function ISBaseTimedAction.new(self, character)
    local o = setmetatable({}, self)
    self.__index = self
    o.character = character
    return o
end
function ISBaseTimedAction:stop() end
function ISBaseTimedAction:getJobDelta() return self.jobDelta or 0 end
---@diagnostic disable-next-line: duplicate-set-field
package.preload["TimedActions/ISBaseTimedAction"] = function() return ISBaseTimedAction end

-- Food: hunger values are negative fractions (-0.5 = 50 hunger). hungChange is what's left.
local Food = {}
Food.__index = Food
local function food(baseHunger, hungChange, opts)
    opts = opts or {}
    return setmetatable({
        base = f(baseHunger), hung = f(hungChange), thirst = f(opts.thirst or 0),
        fullType = opts.fullType or "Base.CannedChili_Open", gone = false,
    }, Food)
end
function Food:getBaseHunger() return self.base end
function Food:getHungChange() return self.hung end
function Food:getHungerChange() return self.hung end
function Food:getThirstChange() return self.thirst end
function Food:setHungChange(v) self.hung = f(v) end
function Food:multiplyFoodValues(m) self.hung = f(self.hung * f(m)); self.thirst = f(self.thirst * f(m)) end
function Food:getFullType() return self.fullType end
function Food:getContainer() return nil end
function Food:hasTag() return false end
function Food:getEatType() return "Can" end
function Food:getCustomEatSound() return nil end
function Food:getCustomMenuOption() return nil end
function Food:getEatTime() return 0 end
function Food:getRequireInHandOrInventory() return nil end
function Food:setJobDelta() end
function Food:getID() return 1 end

-- A character: Eat is a model of IsoGameCharacter.Eat(InventoryItem, float, boolean), build 27379912, lines 5788-5890
-- (the parts that decide how much is eaten and what's left).
local function character()
    local c = { hungerEaten = 0, eats = 0 }
    local inv = {}
    function inv:contains(item) return not item.gone end
    function inv:containsID() return true end
    function inv:getFirstTagEvalRecurse() return nil end
    function inv:getFirstTypeEvalRecurse() return nil end
    function c:getInventory() return inv end
    function c:getVehicle() return nil end
    function c:isTimedActionInstant() return false end
    function c:getEmitter() return { isPlaying = function() return false end } end
    function c:stopOrTriggerSound() end
    function c:Eat(item, percentage)
        self.eats = self.eats + 1
        percentage = clamp(f(percentage), 0, 1)
        if item.base ~= 0 and item.hung ~= 0 then
            percentage = clamp(f(f(item.base * percentage) / item.hung), 0, 1)
        end
        if item.hung < 0 and f(item.hung * f(1 - percentage)) > f(-0.01) then percentage = 1 end
        if item.hung == 0 and item.thirst < 0 and f(item.thirst * f(1 - percentage)) > f(-0.01) then percentage = 1 end
        self.hungerEaten = self.hungerEaten + f(item.hung * percentage)
        if percentage == 1 then
            item:setHungChange(0)
            item.gone = true
        else
            item:multiplyFoodValues(1 - percentage)
        end
        return true
    end
    return c
end

if gameLua then
    package.path = gameLua .. "/client/?.lua;" .. gameLua .. "/shared/?.lua;" .. package.path
else
    -- Model of vanilla (build 27379912): serverStop eats percentage * progress (over 0.95 counts as 1), unless the
    -- item has 1 hunger or less; complete eats percentage.
    package.preload["TimedActions/ISEatFoodAction"] = function()
        ISEatFoodAction = ISBaseTimedAction:derive("ISEatFoodAction")
        -- 232 ticks per eating loop: 1 loop under 30 hunger, 2 under 80, 3 from 80 (no utensil, not a drink).
        function ISEatFoodAction:getDuration()
            local hunger = math.abs(self.item:getBaseHunger() * self.percentage * 100)
            local loops = hunger >= 80 and 3 or hunger >= 30 and 2 or 1
            return 232 * loops
        end
        function ISEatFoodAction:new(character, item, percentage)
            local o = ISBaseTimedAction.new(self, character)
            o.item, o.percentage = item, percentage or 1
            o.maxTime = ISEatFoodAction.getDuration(o)
            return o
        end
        function ISEatFoodAction:stop()
            if not isClient() and not isServer() then self:serverStop() end
        end
        function ISEatFoodAction:serverStop()
            if math.abs(self.item:getHungerChange() * 100) <= 1 then return end
            if self.character:getInventory():contains(self.item) then
                self:eat(self.item, self.netAction and self.netAction:getProgress() or self:getJobDelta())
            end
        end
        function ISEatFoodAction:eat(_, percentage)
            if percentage > 0.95 then percentage = 1.0 end
            self.character:Eat(self.item, self.percentage * percentage, self.useUtensil)
        end
        function ISEatFoodAction:complete()
            self.character:Eat(self.item, self.percentage, self.useUtensil)
            return true
        end
        return ISEatFoodAction
    end
end

local printed = {}
local realPrint = print
print = function(s) table.insert(printed, s) end

require "ReishiBalm/PartlyEaten"
local PartlyEaten = ReishiBalm.PartlyEaten

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; realPrint("FAIL: " .. name) end
end
local function near(a, b) return math.abs(a - b) < 0.0001 end

-- Cancels an eat of `item` with `percentage` at `progress`, as single player does (stop() calls serverStop), and
-- returns the character.
local function cancel(item, percentage, progress, class)
    local chr = character()
    local action = (class or ISEatFoodAction):new(chr, item, percentage)
    action.jobDelta = progress
    action:stop()
    return chr, action
end

SandboxVars = { ReishiBalm = {} }

-- clamp (pure).
check("clamp: full item, all", PartlyEaten.clamp(1, -0.5, -0.5) == 1)
check("clamp: half left, all", near(PartlyEaten.clamp(1, -0.5, -0.25), 0.5))
check("clamp: half left, a quarter", PartlyEaten.clamp(0.25, -0.5, -0.25) == 0.25)
check("clamp: half left, exactly half", PartlyEaten.clamp(0.5, -0.5, -0.25) == 0.5)
check("clamp: more than 1 on a full item", PartlyEaten.clamp(2, -0.5, -0.5) == 1)
check("clamp: no base hunger", PartlyEaten.clamp(1, 0, -0.25) == 1)
check("clamp: nothing left", PartlyEaten.clamp(1, -0.5, 0) == 1)
check("clamp: signs differ", PartlyEaten.clamp(1, -0.5, 0.25) == 1)
check("clamp: not numbers", PartlyEaten.clamp(nil, -0.5, -0.25) == nil and PartlyEaten.clamp(1, nil, -0.25) == 1)

-- The bug, fix off: half a can (25 of 50 hunger), Eat All takes as long as a full can, and canceled at 50% eats it all.
SandboxVars = { ReishiBalm = { PartlyEaten = false } }
local can = food(-0.5, -0.25)
local chr, action = cancel(can, 1, 0.5)
check("off: half can, All keeps percentage 1", action.percentage == 1)
check("off: half can, All takes a full can's time (2 loops)", action.maxTime == 464)
check("off: half can, All canceled at 50% eats it all (the bug)", can.gone and near(chr.hungerEaten, -0.25))

-- Fix on: the eat counts only what's left.
SandboxVars = { ReishiBalm = {} }
can = food(-0.5, -0.25)
chr, action = cancel(can, 1, 0.5)
check("on: half can, All lowered to what's left", near(action.percentage, 0.5))
check("on: half can, All takes half a can's time (1 loop)", action.maxTime == 232)
check("on: half can, All canceled at 50%: one Eat", chr.eats == 1)
check("on: eats half of what's left", near(chr.hungerEaten, -0.125))
check("on: half of what's left stays", not can.gone and near(can.hung, -0.125))

-- No percentage: vanilla's default of 1, lowered too; on a full item vanilla's nil is passed on.
can = food(-0.5, -0.25)
action = ISEatFoodAction:new(character(), can)
check("no percentage, half can: lowered to what's left", near(action.percentage, 0.5))
can = food(-0.5, -0.5)
action = ISEatFoodAction:new(character(), can)
check("no percentage, full can: vanilla's 1", action.percentage == 1 and action.maxTime == 464)

-- Full can: unchanged, time included.
can = food(-0.5, -0.5)
action = ISEatFoodAction:new(character(), can, 1)
check("full can, All: percentage and time unchanged", action.percentage == 1 and action.maxTime == 464)

-- The parameter names of new are vanilla's: multiplayer sends the action's fields named after them.
local names = {}
for i = 1, 4 do
    ---@diagnostic disable-next-line: param-type-mismatch -- LuaJIT's getlocal also takes a function
    names[i] = debug.getlocal(ISEatFoodAction.new, i)
end
check("new's parameters: self, character, item, percentage",
    names[1] == "self" and names[2] == "character" and names[3] == "item" and names[4] == "percentage")

-- Queued behind another eat of the same item: created when it was full, half left when canceled. serverStop lowers
-- it again; the time stays what it was when queued.
can = food(-0.5, -0.5)
chr = character()
action = ISEatFoodAction:new(chr, can, 1)
can.hung = f(-0.25)
action.jobDelta = 0.5
action:stop()
check("queued: created at 1 with a full can's time", action.maxTime == 464)
check("queued: canceled at 50% eats half of what's left", not can.gone and near(can.hung, -0.125))
check("queued: percentage put back after", action.percentage == 1)

-- Full item: the same as vanilla.
can = food(-0.5, -0.5)
chr = cancel(can, 1, 0.75)
check("full can, canceled at 75%: a quarter left", not can.gone and near(can.hung, -0.125))

-- Over 0.95 counts as done, as in vanilla: what's left is eaten.
can = food(-0.5, -0.25)
chr = cancel(can, 1, 0.96)
check("half can, canceled at 96%: all eaten", can.gone and near(chr.hungerEaten, -0.25))

-- A percentage smaller than what's left (a Snack-sized portion): unchanged.
can = food(-0.5, -0.25)
chr = cancel(can, 0.2, 0.5)
check("portion under what's left: vanilla's amount", near(chr.hungerEaten, -0.05) and near(can.hung, -0.2))

-- What's left is small: Eat's under-1-hunger rule still eats it all, as for any eat.
can = food(-0.5, -0.03)
chr = cancel(can, 1, 0.5)
check("3 hunger left, canceled at 50%: 1.5 eaten", not can.gone and near(chr.hungerEaten, -0.015))
can = food(-0.5, -0.015)
chr = cancel(can, 1, 0.5)
check("1.5 hunger left, canceled at 50%: all eaten (Eat's rule)", can.gone)

-- 1 hunger or less: vanilla's serverStop eats nothing on cancel; the fix doesn't change that.
can = food(-0.5, -0.01)
chr = cancel(can, 1, 0.5)
check("1 hunger left: nothing eaten on cancel", chr.eats == 0 and not can.gone)

-- A drink with no hunger counts as 1 hunger or less: nothing eaten on cancel, as in vanilla.
local drink = food(0, 0, { thirst = -0.2, fullType = "Base.PopBottle" })
chr = cancel(drink, 1, 0.5)
check("no hunger: nothing drunk on cancel", chr.eats == 0 and near(drink.thirst, -0.2))

-- No base hunger but hunger left (a mod's item): Eat takes the percentage as a share of what's left; unchanged.
local odd = food(0, -0.2)
chr = cancel(odd, 1, 0.5)
check("no base hunger: vanilla's amount", not odd.gone and near(odd.hung, -0.1))

-- Completing still eats all that's left.
can = food(-0.5, -0.25)
chr = character()
action = ISEatFoodAction:new(chr, can, 1)
action:complete()
check("complete: all eaten", can.gone and near(chr.hungerEaten, -0.25))
can = food(-0.5, -0.255)
chr = character()
action = ISEatFoodAction:new(chr, can, 1)
action:complete()
check("complete, uneven amount left: all eaten", can.gone)

-- Multiplayer: the server rebuilds the action with new (lowered against its own item) and calls serverStop with the
-- netAction's progress.
server = true
can = food(-0.5, -0.25)
chr = character()
action = ISEatFoodAction:new(chr, can, 1)
action.netAction = { getProgress = function() return 0.5 end }
action:serverStop()
check("server: half of what's left", not can.gone and near(can.hung, -0.125))
server = false

-- A multiplayer client doesn't call serverStop from stop(): nothing eaten there.
client = true
can = food(-0.5, -0.25)
chr = cancel(can, 1, 0.5)
check("client: stop eats nothing", chr.eats == 0)
client = false

-- A subclass that inherits new and only changes the duration gets the fix.
local Sub = ISEatFoodAction:derive("SubEat")
function Sub:getDuration() return 50 end
can = food(-0.5, -0.25)
chr, action = cancel(can, 1, 0.5, Sub)
check("subclass: half of what's left", not can.gone and near(can.hung, -0.125))
check("subclass: percentage lowered at creation", near(action.percentage, 0.5))

-- A subclass with its own new that calls ISEatFoodAction.new and sets its own time (like Snack, Dine, Gorge's taste
-- action): lowered, its own time kept.
local Own = ISEatFoodAction:derive("OwnEat")
function Own:getDuration() return 696 end
function Own:new(character, item, percentage)
    local o = ISEatFoodAction.new(self, character, item, percentage)
    o.maxTime = o:getDuration()
    return o
end
can = food(-0.5, -0.25)
action = Own:new(character(), can, 1)
check("own new: lowered", near(action.percentage, 0.5))
check("own new: its own time", action.maxTime == 696)
check("own new: still its class", getmetatable(action) == Own)

-- Lua flag off: vanilla.
PartlyEaten.enabled = false
can = food(-0.5, -0.25)
chr, action = cancel(can, 1, 0.5)
check("enabled = false: vanilla's percentage and time", action.percentage == 1 and action.maxTime == 464)
check("enabled = false: vanilla eats it all", can.gone)
PartlyEaten.enabled = true

-- An item whose getters fail: vanilla runs as is.
local broken = food(-0.5, -0.25)
---@diagnostic disable-next-line: duplicate-set-field
broken.getHungChange = function() error("no such method") end
chr = character()
local okNew
okNew, action = pcall(ISEatFoodAction.new, ISEatFoodAction, chr, broken, 1)
check("getter fails: vanilla's new still runs", okNew and action.percentage == 1)
local ok = pcall(action.serverStop, action)
check("getter fails: vanilla's serverStop still runs", ok and chr.eats == 1)

-- Vanilla errors: the percentage is put back and the error goes on.
local realStop = PartlyEaten.vanillaServerStop
can = food(-0.5, -0.5)
chr = character()
action = ISEatFoodAction:new(chr, can, 1)
can.hung = f(-0.25)
action.eat = function() error("boom") end
local okErr, err = pcall(action.serverStop, action)
check("vanilla errors: rethrown", not okErr and tostring(err):find("boom") ~= nil)
check("vanilla errors: percentage put back", action.percentage == 1)
check("vanilla kept", realStop ~= nil)

print = realPrint
print(string.format("%d/%d passed%s", count - fails, count, gameLua and "" or " (game's Lua not checked)"))
os.exit(fails == 0 and 0 or 1)
