-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), mod option tooltips: sliders and combo boxes in Options > Mods show the tooltip their
-- mod gave them.
--
-- The bug (42.23, PZAPI/ModOptions.lua and MainOptions:addModOptionsPanel): Options:addSlider and
-- Options:addComboBox take a tooltip and keep it in option.tooltip, but the page builder passes it on only for the
-- other controls (tick boxes, text entries, color pickers, buttons, key binds). The combo box can draw tooltips and
-- never gets one. The slider can only draw its own hint ("Hold Shift key to increase step size"), over its arrows.
--
-- The fix: once vanilla has built the page, each slider and combo box whose option has a tooltip gets it, on that
-- one control (option.element), never on the ISSliderPanel or ISComboBox class.
--   Combo box: its getOptionTooltip returns the mod's text when it has none of its own; vanilla draws it.
--   Slider: after vanilla's render, a tooltip is shown while the mouse is over it, except over the arrows, where
--     vanilla's hint shows, or while that hint is up.
-- A control that vanilla or another mod gave a tooltip is left alone, checked each time, so it doesn't matter
-- which mod gets to the page first. Vanilla's own option pages aren't touched.
--
-- Vanilla hides these tooltips from the control's own drawing code, which the game skips once the control is
-- scrolled out of the page (UIElement.render). So the tooltip also checks for itself that the mouse is still over
-- its control; a closed page or screen is covered by ISToolTip:prerender.
--
-- Each control reads the sandbox option when it would show the tooltip, not when the page is built. The page is built
-- for the main menu and again when a game starts, each time with new controls.

require "PZAPI/ModOptions"
require "ISUI/ISToolTip"
require "OptionScreens/MainOptions"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.ModOptionTooltips = ReishiBalm.ModOptionTooltips or {}
local ModOptionTooltips = ReishiBalm.ModOptionTooltips

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.ModOptionTooltips turns it off too.
if ModOptionTooltips.enabled == nil then
    ModOptionTooltips.enabled = true
end

function ModOptionTooltips.isOn()
    return ModOptionTooltips.enabled and ReishiBalm.optionOn("ModOptionTooltips")
end

function ModOptionTooltips.print(fmt, ...)
    print("[ReishiBalm] ModOptionTooltips: " .. string.format(fmt, ...))
end

-- The text of an option's tooltip (a translation key or plain text, as for vanilla's other controls), or nil.
function ModOptionTooltips.textOf(option)
    if not option.tooltip then return nil end
    local text = getText(option.tooltip)
    if type(text) ~= "string" or text == "" then return nil end
    return text
end

function ModOptionTooltips.hide(tip)
    if tip:getIsVisible() then
        tip:setVisible(false)
        tip:removeFromUIManager()
    end
end

-- A hidden tooltip for a control, set up as vanilla's controls set up theirs. It takes itself down when the mouse
-- isn't over the control anymore, for when the control isn't drawn and can't do it.
function ModOptionTooltips.newTooltip(control)
    local tip = ISToolTip:new()
    tip:setOwner(control)
    tip:setVisible(false)
    tip:setAlwaysOnTop(true)
    local prerender = tip.prerender
    tip.prerender = function(self)
        if control:isMouseOver() then
            prerender(self)
        else
            ModOptionTooltips.hide(self)
        end
    end
    return tip
end

-- True if the combo box has tooltips of its own: a tooltip map (setToolTipMap) or one on any of its options.
function ModOptionTooltips.comboHasTooltip(combo)
    if combo.tooltip ~= nil then
        if type(combo.tooltip) ~= "table" then return true end
        for _ in pairs(combo.tooltip) do return true end -- clear() leaves an empty map
    end
    for _, option in ipairs(combo.options) do
        if type(option) == "table" and option.tooltip then return true end
    end
    return false
end

-- Vanilla calls getOptionTooltip while the mouse is over the closed combo box, and draws what it returns in
-- combo.tooltipUI, which it makes itself if there isn't one.
function ModOptionTooltips.attachToCombo(combo, text)
    local getOptionTooltip = combo.getOptionTooltip
    local failed = false
    local function tooltipFor(self)
        if not ModOptionTooltips.isOn() or ModOptionTooltips.comboHasTooltip(self) then return nil end
        self.tooltipUI = self.tooltipUI or ModOptionTooltips.newTooltip(self)
        return text
    end
    combo.getOptionTooltip = function(self, index)
        local own = getOptionTooltip(self, index)
        if own or failed then return own end
        local ok, result = pcall(tooltipFor, self)
        if ok then return result end
        failed = true
        ModOptionTooltips.print("combo box tooltip turned off: %s", tostring(result))
        return nil
    end
end

-- True if the mouse is over an arrow button of the slider and vanilla shows its hint there.
function ModOptionTooltips.overHint(slider)
    if not slider.doButtons or not slider.doToolTip or slider.stepValue == slider.shiftValue then return false end
    local x = slider:getMouseX()
    return x <= slider.btnLeftDim.x + slider.btnLeftDim.w or x >= slider.btnRightDim.x
end

-- True if the slider should show its mod's tooltip now. hint is the text of vanilla's hint: any other text on the
-- slider was put there by a mod.
function ModOptionTooltips.sliderWants(slider, hint)
    return slider:isMouseOver() and ModOptionTooltips.isOn()
        and slider.toolTip == nil -- vanilla's hint is up
        and slider.toolTipText == hint and slider.tooltip == nil
        and not ModOptionTooltips.overHint(slider)
end

function ModOptionTooltips.attachToSlider(slider, text)
    local render = slider.render
    local hint = getText("UI_Radio_IncreaseStepSize")
    local tip = nil
    local failed = false
    local function update(self)
        if not ModOptionTooltips.sliderWants(self, hint) then
            if tip then ModOptionTooltips.hide(tip) end
            return
        end
        tip = tip or ModOptionTooltips.newTooltip(self)
        if not tip:getIsVisible() then
            tip.description = text
            -- As vanilla's controls do: text with its own line breaks isn't wrapped.
            tip.maxLineWidth = text:find("\n", 1, true) and 1000 or 300
            tip:addToUIManager()
            tip:setVisible(true)
        end
    end
    slider.render = function(self)
        render(self)
        if failed then return end
        local ok, err = pcall(update, self)
        if ok then return end
        failed = true
        ModOptionTooltips.print("slider tooltip turned off: %s", tostring(err))
        if tip then pcall(ModOptionTooltips.hide, tip) end
    end
end

-- Gives an option's control its tooltip, if it's a slider or combo box with one. Returns true if it did.
function ModOptionTooltips.attach(option)
    local attachTo = nil
    if option.type == "slider" then
        attachTo = ModOptionTooltips.attachToSlider
    elseif option.type == "combobox" then
        attachTo = ModOptionTooltips.attachToCombo
    end
    local control = option.element
    if not attachTo or not control or control.reishiBalmTooltip then return false end
    local text = ModOptionTooltips.textOf(option)
    if not text then return false end
    attachTo(control, text)
    control.reishiBalmTooltip = true -- once per control, also if this file is reloaded
    return true
end

-- Goes through the page vanilla has just built. An option that fails is logged and skipped.
function ModOptionTooltips.attachAll()
    local count = 0
    for _, options in ipairs(PZAPI.ModOptions.Data) do
        for _, option in ipairs(options.data) do
            local ok, result = pcall(ModOptionTooltips.attach, option)
            if not ok then
                ModOptionTooltips.print("option %s.%s skipped: %s", tostring(options.modOptionsID),
                    tostring(option.id), tostring(result))
            elseif result then
                count = count + 1
            end
        end
    end
    if isDebugEnabled() then
        ModOptionTooltips.print("%d slider(s) and combo box(es) given their tooltip", count)
    end
end

local vanilla = MainOptions.addModOptionsPanel
ModOptionTooltips.vanillaAddModOptionsPanel = vanilla

---@diagnostic disable-next-line: duplicate-set-field
function MainOptions:addModOptionsPanel()
    vanilla(self)
    local ok, err = pcall(ModOptionTooltips.attachAll)
    if not ok then
        ModOptionTooltips.print("tooltips not added: %s", tostring(err))
    end
end

return ModOptionTooltips
