-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the fluid transfer fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- With the game's media/lua path as arg[2], they load the game's own ISFluidTransferUI.lua and
-- ISFluidTransferAction.lua (from the install, not from this repo) and run the fix through them. Without it, a model
-- of the rounding in validatePanel and of the action's last step stands in for vanilla.
---@type string, string?
local root, gameLua = arg[1], arg[2]
if gameLua == "" then gameLua = nil end
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

local ffi = require "ffi"
-- Java floats: fluid amounts are floats in the game, and Kahlua converts Lua numbers to float for float parameters.
local function f(x) return tonumber(ffi.new("float", x)) end

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
isClient = function() return false end
getText = function(key) return key end
UIFont = { Small = 1, Medium = 2 }
getTextManager = function() return { getFontHeight = function() return 10 end } end
local base = {}
function base:derive(name) return setmetatable({ Type = name }, { __index = self }) end
ISPanelJoypad = base
ISBaseTimedAction = base
package.preload["ISUI/ISPanelJoypad"] = function() return ISPanelJoypad end
---@diagnostic disable-next-line: duplicate-set-field
package.preload["TimedActions/ISBaseTimedAction"] = function() return ISBaseTimedAction end
ISFluidUtil = { validateContainer = function(c) return c ~= nil end }
ISTimedActionQueue = { hasAction = function() return false end }
PZMath = { min = function(a, b) return f(math.min(f(a), f(b))) end }

local FluidUtilReal = {
    roundTransfer = function(amount) return f(math.floor(f(amount) * 100 + 0.5) / 100) end,
    getAmountFormatted = function(amount) return string.format("%d ml", math.floor(f(amount) * 1000 + 0.5)) end,
}
FluidUtil = FluidUtilReal

-- A fluid container: amount and capacity in liters, as floats.
local Container = {}
Container.__index = Container
local function container(amount, capacity)
    return setmetatable({ amount = f(amount), capacity = f(capacity) }, Container)
end
function Container:getAmount() return self.amount end
function Container:getCapacity() return self.capacity end
function Container:isEmpty() return self.amount == 0 end
function Container:isFull() return math.abs(self.amount - self.capacity) <= 0.0001 end
function Container:getPrimaryFluid() return self.amount > 0 and "Water" or nil end
function Container:getUiName() return "Water" end
function Container:copyFluidsFrom(other) self.amount, self.capacity = other.amount, other.capacity end

-- FluidContainer.Transfer: never more than the source has or the target can take; a fluid within 0.0001 L of 0 is
-- removed (removeFluidInstanceIfEmpty).
FluidContainer = {}
function FluidContainer.CanTransfer(from, to)
    return from ~= nil and to ~= nil and from ~= to and not from:isEmpty() and not to:isFull()
end
function FluidContainer.GetTransferReason() return "Fluid_Reason" end
function FluidContainer.Transfer(from, to, amount, keepSource)
    if not FluidContainer.CanTransfer(from, to) then return end
    local t = f(math.min(f(amount), from.amount))
    t = f(math.min(t, f(to.capacity - to.amount)))
    to.amount = f(to.amount + t)
    if not keepSource then
        from.amount = f(from.amount - t)
        if math.abs(from.amount) <= 0.0001 then from.amount = 0 end
    end
end

if gameLua then
    package.path = gameLua .. "/client/?.lua;" .. gameLua .. "/shared/?.lua;" .. package.path
else
    -- Model of vanilla (42.22): validatePanel rounds the most it can transfer and the slider's amount to 0.01 L, and
    -- the action's last step moves what's left of the amount it was given.
    package.preload["Fluids/ISFluidTransferUI"] = function()
        ISFluidTransferUI = ISPanelJoypad:derive("ISFluidTransferUI")
        function ISFluidTransferUI:validatePanel()
            local from, to = self.panelLeft:getContainer(), self.panelRight:getContainer()
            local max, transferring = 0, 0
            self.disableTransfer = false
            if from and to and FluidContainer.CanTransfer(from, to) then
                max = FluidUtil.roundTransfer(PZMath.min(from:getAmount(), to:getCapacity() - to:getAmount()))
                if max <= 0 then
                    self.disableTransfer = true
                else
                    transferring = FluidUtil.roundTransfer(max * self.slider:getCurrentValue())
                    if transferring <= 0 then transferring = 0; self.disableTransfer = true end
                end
            else
                self.disableTransfer = true
            end
            self.info.maxTransfer, self.info.transferring = max, transferring
            self.btnTransfer:setEnable(not self.disableTransfer)
        end
        return ISFluidTransferUI
    end
    package.preload["Fluids/ISFluidTransferAction"] = function()
        ISFluidTransferAction = ISBaseTimedAction:derive("ISFluidTransferAction")
        function ISFluidTransferAction:complete()
            local target = self.sourceStartAmount - self.amount
            FluidContainer.Transfer(self.source:getFluidContainer(), self.target:getFluidContainer(),
                math.max(0, self.source:getFluidContainer():getAmount() - target))
            return true
        end
        return ISFluidTransferAction
    end
end
require "Fluids/ISFluidTransferUI"
require "Fluids/ISFluidTransferAction"

-- A Transfer Fluids window with from on the left, to on the right and the slider at slider (0 to 1).
local function stub() return setmetatable({}, { __index = function() return function() end end }) end
local function window(from, to, slider)
    local function panel(c)
        local p = stub()
        p.container = c
        p.fluidBar = stub()
        p.containerCopy = container(0, 1)
        function p:getContainer() return c end
        function p:getContainerOwnerObject() return c end
        return p
    end
    local w = setmetatable({}, { __index = ISFluidTransferUI })
    w.panelLeft, w.panelRight = panel(from), panel(to)
    w.slider = { getCurrentValue = function() return slider or 1.0 end }
    w.info = { maxTransfer = 0, transferring = 0 }
    w.errorLabel, w.fluidTitleLabel, w.maxTransferLabel, w.transferringLabel, w.btnSwap = stub(), stub(), stub(),
        stub(), stub()
    w.btnTransfer = { setEnable = function(_, on) w.enabled = on end }
    return w
end
-- The window's numbers: most, transferring, Transfer button enabled.
local function show(from, to, slider)
    local w = window(from, to, slider)
    w:validatePanel(true)
    return w.info.maxTransfer, w.info.transferring, w.enabled
end
-- Press Transfer and let the timed action finish (its last step moves whatever is left of the amount).
local function transfer(from, to, slider)
    local _, amount, enabled = show(from, to, slider)
    if not enabled then return false end
    local action = setmetatable({}, { __index = ISFluidTransferAction })
    action.source = { getFluidContainer = function() return from end, sync = function() end }
    action.target = { getFluidContainer = function() return to end, sync = function() end }
    action.sourceStartAmount = from:getAmount()
    action.amount = amount
    action.complete(action)
    return true
end

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

-- The bug is there before the fix loads.
local from, to = container(0.333, 1.0), container(0, 1.0)
check("vanilla: transferring all of 333 ml moves 330 ml", select(2, show(from, to)) == f(0.33))
transfer(from, to)
check("vanilla: 3 ml left behind", near(from:getAmount(), 0.003) and not from:isEmpty())
local max, amount, enabled = show(from, container(0, 1.0))
check("vanilla: 3 ml can't be transferred", max == 0 and not enabled)

require "ReishiBalm/FluidTransfer"
local FluidTransfer = ReishiBalm.FluidTransfer
check("validatePanel wrapped", ISFluidTransferUI.validatePanel ~= FluidTransfer.vanillaValidatePanel)

-- Transferring all empties the source.
from, to = container(0.333, 1.0), container(0, 1.0)
max, amount, enabled = show(from, to)
check("fixed: most is 333 ml", max == from:getAmount() and enabled)
check("fixed: transferring 333 ml", amount == from:getAmount())
transfer(from, to)
check("fixed: source empty", from:isEmpty())
check("fixed: target has 333 ml", near(to:getAmount(), 0.333))
check("FluidUtil restored", FluidUtil == FluidUtilReal)

-- A rounding up (336 ml to 340 ml) is exact too, and empties the source as in vanilla.
from, to = container(0.336, 1.0), container(0, 1.0)
check("fixed: 336 ml transfers 336 ml", select(2, show(from, to)) == from:getAmount())
transfer(from, to)
check("fixed: 336 ml source empty", from:isEmpty())

-- A leftover can be transferred, also under 0.5 ml (shown as 0 ml).
for _, left in ipairs({ 0.003, 0.0004 }) do
    from, to = container(left, 1.0), container(0.5, 1.0)
    max, amount, enabled = show(from, to)
    check(left .. " L: can be transferred", enabled and max == from:getAmount() and amount == from:getAmount())
    transfer(from, to)
    check(left .. " L: source empty", from:isEmpty())
end

-- The target's free space limits it: filled exactly, the rest stays.
from, to = container(2.0, 2.0), container(0.667, 1.0)
max, amount = show(from, to)
check("target-limited: most is the free space", near(max, 1.0 - to:getAmount()) and amount == max)
transfer(from, to)
check("target-limited: target full", to:isFull())
check("target-limited: rest stays in the source", near(from:getAmount(), 2.0 - (1.0 - f(0.667))))

-- Part of it: rounded as in vanilla.
from, to = container(1.0, 1.0), container(0, 1.0)
check("half of 1 L: 0.5 L", select(2, show(from, to, 0.5)) == f(0.5))
from = container(0.333, 1.0)
check("half of 333 ml: 170 ml, as vanilla", select(2, show(from, to, 0.5)) == f(0.17))
from = container(0.003, 1.0)
max, amount, enabled = show(from, to, 0.5)
check("half of 3 ml: rounds to 0, disabled", max == from:getAmount() and amount == 0 and not enabled)
from = container(0.333, 1.0)
check("99% of 333 ml rounds to 330 ml, as vanilla", select(2, show(from, to, 0.99)) == f(0.33))
from = container(0.3396, 1.0)
check("99% of 339.6 ml rounds to 340 ml, past it: all of it", select(2, show(from, to, 0.99)) == from:getAmount())

-- Nothing to transfer, or no target: vanilla.
max, amount, enabled = show(container(0, 1.0), container(0, 1.0))
check("empty source: disabled", max == 0 and amount == 0 and not enabled)
max, amount, enabled = show(container(0.5, 1.0), nil)
check("no target: disabled", max == 0 and not enabled)
max, amount, enabled = show(container(0.5, 1.0), container(1.0, 1.0))
check("full target: disabled", max == 0 and not enabled)

-- Turned off: vanilla's rounding.
FluidTransfer.enabled = false
check("disabled: vanilla", select(2, show(container(0.333, 1.0), container(0, 1.0))) == f(0.33))
FluidTransfer.enabled = true
SandboxVars = { ReishiBalm = { FluidTransfer = false } }
check("sandbox off: vanilla", select(2, show(container(0.333, 1.0), container(0, 1.0))) == f(0.33))
SandboxVars = nil
check("sandbox unset: fixed", select(2, show(container(0.333, 1.0), container(0, 1.0))) == f(0.333))

-- An error in vanilla's code still restores FluidUtil and reaches the caller.
local w = window(container(0.333, 1.0), container(0, 1.0))
w.slider = { getCurrentValue = function() error("boom") end }
local ok, err = pcall(w.validatePanel, w)
check("error passed on", not ok and tostring(err):find("boom", 1, true) ~= nil)
check("error: FluidUtil restored", FluidUtil == FluidUtilReal)
check("after an error: fixed again", select(2, show(container(0.333, 1.0), container(0, 1.0))) == f(0.333))

-- round on its own
check("round: no exact", FluidTransfer.round(0.333, 0.33, nil) == 0.33)
check("round: exact 0", FluidTransfer.round(0, 0, 0) == 0)
check("round: the most", FluidTransfer.round(0.333, 0.33, 0.333) == 0.333)
check("round: the most within a microlitre", FluidTransfer.round(0.3329995, 0.33, 0.333) == 0.333)
check("round: past the most", FluidTransfer.round(0.3355, 0.34, 0.336) == 0.336)
check("round: below the most", FluidTransfer.round(0.17, 0.17, 0.336) == 0.17)

print(string.format("%d/%d passed%s", count - fails, count, gameLua and "" or " (game's Lua not checked)"))
os.exit(fails == 0 and 0 or 1)
