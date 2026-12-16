-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), fluid transfer: the Transfer Liquid window moves the exact amount, so transferring
-- all of a container's fluid empties it, and a few milliliters left in a container can be transferred.
--
-- The bug (42.22 and 42.23, ISFluidTransferUI:validatePanel): the window rounds the most it can transfer, and the amount
-- the slider picks, to 0.01 L with FluidUtil.roundTransfer. Transferring all of 333 ml moves 330 ml and leaves 3 ml.
-- That 3 ml rounds to 0, so the window shows "Max Pour: 0 ml" and disables the Pour button, while the
-- container isn't empty (FluidContainer.isEmpty is amount == 0): it can't take a fluid that doesn't mix with the one
-- left, and isn't an empty container to anything that checks.
--
-- The fix: while vanilla's validatePanel runs, the global FluidUtil is a stand-in whose roundTransfer returns the
-- exact most that can be transferred (the source's amount or the target's free space, as vanilla works it out)
-- whenever vanilla's value is that most or would round to it or past it. Smaller amounts round as in vanilla. The
-- rest of FluidUtil, and the rest of validatePanel, are vanilla's. Client only: the timed action takes the amount
-- from the window, and FluidContainer.Transfer never moves more than the source has or the target can take.

require "Fluids/ISFluidTransferUI"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.FluidTransfer = ReishiBalm.FluidTransfer or {}
local FluidTransfer = ReishiBalm.FluidTransfer

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.FluidTransfer turns it off too.
if FluidTransfer.enabled == nil then
    FluidTransfer.enabled = true
end

-- Vanilla's amounts are Java floats and this file's are Lua doubles, so "the most" matches within a microlitre.
FluidTransfer.EPSILON = 0.000001

function FluidTransfer.isOn()
    return FluidTransfer.enabled and ReishiBalm.optionOn("FluidTransfer")
end

-- The most that can go from the window's left container to its right one, worked out as vanilla does, or nil when
-- either side is empty.
function FluidTransfer.exactMax(window)
    local from = window.panelLeft and window.panelLeft:getContainer()
    local to = window.panelRight and window.panelRight:getContainer()
    if not from or not to then return nil end
    return math.min(from:getAmount(), to:getCapacity() - to:getAmount())
end

-- What roundTransfer returns during validatePanel: amount is vanilla's argument, rounded vanilla's result, exact the
-- most that can be transferred (or nil). Pure.
function FluidTransfer.round(amount, rounded, exact)
    if exact and exact > 0 and (amount >= exact - FluidTransfer.EPSILON or rounded >= exact) then
        return exact
    end
    return rounded
end

-- The stand-in for FluidUtil: roundTransfer goes through FluidTransfer.round, anything else to the real FluidUtil.
-- Outside a call (if something kept a reference to it) it acts as the FluidUtil there was at load.
local real, exact
local atLoad = FluidUtil
local standIn = setmetatable({}, { __index = function(_, key) return (real or atLoad)[key] end })
function standIn.roundTransfer(amount)
    return FluidTransfer.round(amount, (real or atLoad).roundTransfer(amount), exact)
end

local vanilla = ISFluidTransferUI.validatePanel
FluidTransfer.vanillaValidatePanel = vanilla

---@diagnostic disable-next-line: duplicate-set-field
function ISFluidTransferUI:validatePanel(forceUpdate)
    if not FluidTransfer.isOn() or real then
        return vanilla(self, forceUpdate)
    end
    local ok, max = pcall(FluidTransfer.exactMax, self)
    if not ok or not max then
        return vanilla(self, forceUpdate)
    end
    real, exact = FluidUtil, max
    FluidUtil = standIn
    local done, err = pcall(vanilla, self, forceUpdate)
    FluidUtil = real
    real, exact = nil, nil
    if not done then error(err, 0) end
end

return FluidTransfer
