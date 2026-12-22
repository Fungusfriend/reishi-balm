-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the mod option tooltips fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- They need the game's media/lua path as arg[2] and are skipped without it: the page is built and drawn by the
-- game's own MainOptions, ModOptions, ISSliderPanel, ISComboBox, ISTickBox, and ISToolTip (from the install, not from
-- this repo). The Java side (UIElement, UIManager) is a model of the parts that matter here, from the bytecode of
-- build 27379912: which elements are drawn, which get mouse events, and what counts as under the mouse.
---@type string, string?
local root, gameLua = arg[1], arg[2]
if gameLua == "" then gameLua = nil end
if not gameLua then
    print("skipped: needs the game's Lua")
    os.exit(0)
end
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. gameLua .. "/client/?.lua;" .. gameLua
    .. "/shared/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
-- An object whose every method does nothing.
local function stub() return setmetatable({}, { __index = function() return function() end end }) end

local mouse = { x = -1, y = -1 }
getMouseX = function() return mouse.x end
getMouseY = function() return mouse.y end
isDebugEnabled = function() return false end
getISUIStackTrace = function() return "" end
isShiftKeyDown = function() return false end
isTable = function(t) return type(t) == "table" end
iter = function() return function() return nil end end -- no saved mod options
GameFile = { MOD_OPTIONS = { lines = function() return {} end } }
---@diagnostic disable-next-line: duplicate-set-field
string.contains = function(s, part) return s:find(part, 1, true) ~= nil end
getSoundManager = stub
getJoypadAimingAxisX = function() return 0 end
DebugType = setmetatable({}, { __index = stub })
Events = setmetatable({}, { __index = stub })
LogSeverity = {}
JoypadState = {}
UIFont = { Small = "Small", Medium = "Medium", Large = "Large", NewSmall = "NewSmall" }
local texture = { getWidth = function() return 10 end, getHeight = function() return 10 end,
    getWidthOrig = function() return 10 end, getHeightOrig = function() return 10 end }
getTexture = function() return texture end
local color = { getR = function() return 1 end, getG = function() return 1 end, getB = function() return 1 end }
getCore = function()
    return {
        getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end,
        getOptionFontSizeReal = function() return 1 end, getOptionTooltipFont = function() return "Small" end,
        getGoodHighlitedColor = function() return color end,
    }
end
getTextManager = function()
    return {
        getFontHeight = function() return 15 end,
        getFontFromEnum = function() return { getLineHeight = function() return 15 end } end,
        MeasureStringX = function(_, _, s) return #tostring(s) * 6 end,
        MeasureStringY = function() return 15 end,
        MeasureFont = function() return 15 end,
    }
end
UITransition = { new = function()
    return { setFadeIn = function() end, update = function() end, fraction = function() return 0 end }
end }
local HINT = 'Hold "Shift" key to increase step size.'
local translations = { UI_Radio_IncreaseStepSize = HINT, UI_Test_Slider_tooltip = "Slider help",
    UI_Test_Combo_tooltip = "Combo help", UI_Test_Tick_tooltip = "Tick help" }
getText = function(key)
    if type(key) ~= "string" then error("getText: not a string") end
    return translations[key] or key
end

-- Java's UIElement and UIManager.
local roots, luaErrors = {}, {}
local function call(element, name, ...)
    local fn = element.table[name]
    if not fn then return end
    local ok, err = pcall(fn, element.table, ...)
    if not ok then table.insert(luaErrors, name .. ": " .. tostring(err)) end
end
local function indexOf(list, value)
    for i, v in ipairs(list) do if v == value then return i end end
    return nil
end
UIManager = {}
function UIManager.AddUI(e)
    if not indexOf(roots, e) then table.insert(roots, e) end
end
function UIManager.RemoveElement(e)
    local i = indexOf(roots, e)
    if i then table.remove(roots, i) end
end
function UIManager.getSecondsSinceLastUpdate() return 0.016 end

local Element = {}
-- Any other method does nothing; these fields are nil until they're set.
local FIELDS = { parent = true, alwaysOnTop = true }
Element.__index = function(_, key)
    if FIELDS[key] then return nil end
    return Element[key] or function() end
end
UIElement = { new = function(t)
    return setmetatable({ table = t, x = 0, y = 0, width = 0, height = 0, xScroll = 0, yScroll = 0, visible = true,
        consume = true, controls = {}, scrollHeight = 0 }, Element)
end }
for _, name in ipairs({ "x", "y", "width", "height", "xScroll", "yScroll", "scrollHeight" }) do
    local method = name:sub(1, 1):upper() .. name:sub(2)
    if name:find("Scroll") then method = name:sub(1, 1):upper() .. "Scroll" end
    if name == "scrollHeight" then method = "ScrollHeight" end
    Element["get" .. method] = function(self) return self[name] end
    Element["set" .. method] = function(self, value) self[name] = value end
end
function Element:setVisible(v) self.visible = v end
function Element:isVisible() return self.visible end
function Element:isCapture() return false end
function Element:clampToParentX(x) return x end
function Element:clampToParentY(y) return y end
function Element:setConsumeMouseEvents(v) self.consume = v end
function Element:setAlwaysOnTop(v) self.alwaysOnTop = v end
function Element:getScrollWithParent() return true end
function Element:AddChild(e) e.parent = self; table.insert(self.controls, e) end
function Element:getAbsoluteX()
    return self.x + (self.parent and self.parent:getAbsoluteX() + self.parent.xScroll or 0)
end
function Element:getAbsoluteY()
    return self.y + (self.parent and self.parent:getAbsoluteY() + self.parent.yScroll or 0)
end
function Element:contains(x, y)
    local ax, ay = self:getAbsoluteX(), self:getAbsoluteY()
    return x >= ax and y >= ay and x < ax + self.width and y < ay + self.height
end
-- In its bounds, nothing on top of it, and in its parents' bounds.
function Element:isPointOver(x, y)
    if not self.visible or not self:contains(x, y) then return false end
    local siblings = self.parent and self.parent.controls or roots
    for i = #siblings, 1, -1 do
        local other = siblings[i]
        if other == self then break end
        if self.parent then
            if other.visible and other.consume and other:contains(x, y) then return false end
        elseif other:isPointOver(x, y) then
            return false
        end
    end
    if self.parent then return self.parent:isPointOver(x, y) end
    return true
end
function Element:isMouseOver() return self:isPointOver(mouse.x, mouse.y) end
function Element:isReallyVisible()
    if not self.visible then return false end
    if self.parent then return self.parent:isReallyVisible() end
    return indexOf(roots, self) ~= nil
end
-- An element out of its parent's height isn't drawn at all: neither prerender nor render is called.
function Element:draw()
    if not self.visible then return end
    if self.parent then
        local y = self:getAbsoluteY() - self.parent:getAbsoluteY()
        if y + self.height < 0 or y > self.parent.height then return end
    end
    call(self, "prerender")
    for _, child in ipairs(self.controls) do child:draw() end
    call(self, "render")
end
function Element:mouseMoveOutside()
    call(self, "onMouseMoveOutside", 1, 1)
    for i = #self.controls, 1, -1 do
        if self.controls[i].visible then self.controls[i]:mouseMoveOutside() end
    end
end
function Element:mouseMove()
    call(self, "onMouseMove", 1, 1)
    local consumed = false
    for i = #self.controls, 1, -1 do
        local child = self.controls[i]
        if child.visible then
            if not child:contains(mouse.x, mouse.y) then
                child:mouseMoveOutside()
            elseif not consumed then
                consumed = child:mouseMove()
            end
        end
    end
    return consumed or self.consume
end

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end

local function draw()
    local now = {}
    for i, e in ipairs(roots) do now[i] = e end
    for _, e in ipairs(now) do e:draw() end
end
-- One frame without moving the mouse, and one more so that what the first added or removed is settled.
local function frames() draw(); draw() end
local function moveTo(x, y)
    mouse.x, mouse.y = x, y
    for i = #roots, 1, -1 do
        if roots[i]:contains(x, y) then roots[i]:mouseMove() else roots[i]:mouseMoveOutside() end
    end
    frames()
end
-- Moves the mouse to a point of a control: fractions of its width and height.
local function hover(control, fx, fy)
    local e = control.javaObject
    moveTo(e:getAbsoluteX() + e.width * fx, e:getAbsoluteY() + e.height * (fy or 0.5))
end

-- The game's files -----------------------------------------------------------
-- Files the page doesn't need are stubbed out.
for _, name in ipairs({ "ISUI/Gamepad/ISControllerTestPanel", "ISUI/Gamepad/ISControllerBindingsEditorPanel",
        "ISUI/ISVolumeControl", "gamepadBinding", "defines", "ISUI/ISTextEntryBox",
        "TimedActions/ISTimedActionQueue", "TimedActions/ISEatFoodAction" }) do
    package.preload[name] = function() return true end
end
require "ISUI/ISPanel"
require "ISUI/ISPanelJoypad"
ISTextEntryBox = ISPanel
require "ISUI/ISScrollBar"
require "ISUI/ISLabel"
require "ISUI/ISButton"
-- Rich text: only what ISToolTip and addDescription use.
ISRichTextPanel = ISPanel:derive("ISRichTextPanel")
function ISRichTextPanel:setText(text) self.text = text end
function ISRichTextPanel:paginate() self.lines, self.lineX = { self.text or "" }, { 0 } end
require "ISUI/ISToolTip"
require "ISUI/ISTickBox"
require "ISUI/ISComboBox"
require "RadioCom/ISUIRadio/ISSliderPanel"
require "PZAPI/ModOptions"
require "OptionScreens/MainOptions"

-- The tooltips on screen: the ISToolTip elements the UI manager would draw.
local function tips()
    local list = {}
    for _, e in ipairs(roots) do
        if e.table.Type == "ISToolTip" and e.visible then table.insert(list, e.table) end
    end
    return list
end
local function shows(text)
    local list = tips()
    if text == nil then return #list == 0 end
    return #list == 1 and list[1].description == text
end

-- Closes the options screen there is, if any, and builds a new one with vanilla's addModOptionsPanel, as MainScreen
-- does on OnMainMenuEnter and OnGameStart.
local screen
local function build()
    if screen then UIManager.RemoveElement(screen.javaObject) end
    screen = MainOptions:new(0, 0, 1200, 600)
    screen:initialise()
    screen:addToUIManager()
    screen.keyButtonWidth = 100
    screen.saveButton = stub()
    screen.doLayout = function() end -- places the buttons and the other pages
    screen.tabs = ISPanel:new(0, 0, 1200, 500)
    screen.tabs:initialise()
    screen.tabs.tabHeight = 20
    function screen.tabs:addView(_, view)
        view:setY(self.tabHeight)
        self:addChild(view)
    end
    screen:addChild(screen.tabs)
    screen:addModOptionsPanel()
    moveTo(1, 590) -- not over any control
end

local options = PZAPI.ModOptions:create("Test", "Test options")
local tick = options:addTickBox("Tick", "Tick", true, "UI_Test_Tick_tooltip")
local slider = options:addSlider("Slider", "Slider", 0, 100, 1, 50, "UI_Test_Slider_tooltip")
local plainSlider = options:addSlider("PlainSlider", "Slider without", 0, 100, 1, 50)
local combo = options:addComboBox("Combo", "Combo", "UI_Test_Combo_tooltip")
combo:addItem("One", true)
combo:addItem("Two")
local plainCombo = options:addComboBox("PlainCombo", "Combo without")
plainCombo:addItem("One", true)
local lines = options:addSlider("Lines", "Slider with line breaks", 0, 100, 1, 50, "First\nSecond")
local empty = options:addSlider("Empty", "Slider with an empty tooltip", 0, 100, 1, 50, "")
local other = PZAPI.ModOptions:create("Other", "Another mod")
local otherSlider = other:addSlider("Slider", "Slider", 0, 1, 0.1, 0.5, "Plain text")
for i = 1, 40 do other:addTickBox("Tick" .. i, "Filler", true) end -- a page long enough to scroll

local BAR, LEFT, RIGHT = 0.5, 0.01, 0.99 -- across a slider: its bar and its two arrows

-- The bug is there before the fix loads -------------------------------------
build()
hover(tick.element, 0.5)
check("vanilla: tick box shows its tooltip", shows("Tick help"))
local tickTip = tips()[1]
hover(slider.element, BAR)
check("vanilla: slider shows nothing", shows(nil))
hover(slider.element, LEFT)
check("vanilla: slider shows the hint over an arrow", shows(HINT))
hover(combo.element, 0.5)
check("vanilla: combo box shows nothing", shows(nil))

local classRender, classTooltip = ISSliderPanel.render, ISComboBox.getOptionTooltip
local vanillaPanel = MainOptions.addModOptionsPanel
require "ReishiBalm/ModOptionTooltips"
local Fix = ReishiBalm.ModOptionTooltips
check("addModOptionsPanel wrapped", MainOptions.addModOptionsPanel ~= vanillaPanel
    and Fix.vanillaAddModOptionsPanel == vanillaPanel)

-- What a page should do with the fix on.
local function checkPage(name)
    hover(slider.element, BAR)
    check(name .. "slider: tooltip over the bar", shows("Slider help"))
    hover(slider.element, 0.8, 0.1)
    check(name .. "slider: tooltip follows along the slider", shows("Slider help"))
    hover(slider.element, LEFT)
    check(name .. "slider: only the hint over the left arrow", shows(HINT))
    hover(slider.element, BAR)
    check(name .. "slider: back over the bar", shows("Slider help"))
    hover(slider.element, RIGHT)
    check(name .. "slider: only the hint over the right arrow", shows(HINT))
    moveTo(1, 590)
    check(name .. "slider: nothing once the mouse leaves", shows(nil))
    hover(combo.element, 0.5)
    check(name .. "combo box: tooltip", shows("Combo help"))
    moveTo(1, 590)
    check(name .. "combo box: nothing once the mouse leaves", shows(nil))
    hover(plainSlider.element, BAR)
    check(name .. "slider without one: nothing", shows(nil))
    hover(plainSlider.element, LEFT)
    check(name .. "slider without one: the hint", shows(HINT))
    hover(plainCombo.element, 0.5)
    check(name .. "combo box without one: nothing", shows(nil))
    hover(otherSlider.element, BAR)
    check(name .. "another mod's slider: plain text", shows("Plain text"))
    hover(tick.element, 0.5)
    check(name .. "tick box: as before", shows("Tick help"))
    moveTo(1, 590)
end

build()
checkPage("")
check("ISSliderPanel unchanged", ISSliderPanel.render == classRender)
check("ISComboBox unchanged", ISComboBox.getOptionTooltip == classTooltip)
check("slider without a tooltip left alone", rawget(plainSlider.element, "render") == nil)
check("slider with an empty tooltip left alone", rawget(empty.element, "render") == nil)
check("combo box without a tooltip left alone", rawget(plainCombo.element, "getOptionTooltip") == nil)

-- Same look and place as a tick box's.
hover(slider.element, BAR)
local tip = tips()[1]
check("slider: same width limit as a tick box", tip.maxLineWidth == 300 and tickTip.maxLineWidth == 300)
check("slider: follows the mouse, as a tick box's does", tip.followMouse and tickTip.followMouse)
check("slider: placed by the mouse", tip.x == mouse.x + 32 and tip.y == mouse.y + 10)
check("slider: on top", tip.javaObject.alwaysOnTop == true and tickTip.javaObject.alwaysOnTop == true)
check("slider: doesn't take mouse events", tip.javaObject.consume == false)
hover(lines.element, BAR)
check("line breaks: not wrapped, as a tick box", shows("First\nSecond") and tips()[1].maxLineWidth == 1000)

-- The controls still work.
hover(slider.element, BAR)
slider.element:onMouseDown(slider.element.btnRightDim.x + 5, 5)
slider.element:onMouseUp(0, 0)
check("slider: arrow still changes the value", slider.element:getCurrentValue() == 51)
hover(combo.element, 0.5)
combo.element.expanded = true
frames()
check("combo box: nothing while open", shows(nil))
combo.element.expanded = false
combo.element.selected = 2
frames()
check("combo box: shows for any selected entry", shows("Combo help"))
combo.element.disabled = true
slider.element.disabled = true
frames()
check("combo box: shows while disabled", shows("Combo help"))
hover(slider.element, BAR)
check("slider: shows while disabled", shows("Slider help"))

-- Scrolling, without moving the mouse: a little, so another place is under the mouse, and so far that the control isn't
-- drawn anymore and can't hide its tooltip itself.
for _, case in ipairs({ { "slider", slider, "Slider help", BAR }, { "combo box", combo, "Combo help", 0.5 } }) do
    for _, by in ipairs({ -40, -400 }) do
        build()
        hover(case[2].element, case[4])
        check(case[1] .. ": tooltip before scrolling", shows(case[3]))
        screen.mainPanel:setYScroll(by)
        frames()
        check(case[1] .. ": scrolled by " .. by, screen.mainPanel:getYScroll() == by)
        local still = false
        for _, t in ipairs(tips()) do still = still or t.description == case[3] end
        check(case[1] .. ": gone after scrolling by " .. by, not still)
        screen.mainPanel:setYScroll(0)
        frames()
        check(case[1] .. ": back after scrolling back from " .. by, shows(case[3]))
    end
end

-- Closing the screen, or another tab's page in front, with the mouse still in place.
for _, case in ipairs({ { "slider", slider, "Slider help", BAR }, { "combo box", combo, "Combo help", 0.5 } }) do
    build()
    hover(case[2].element, case[4])
    check(case[1] .. ": tooltip before closing", shows(case[3]))
    screen:setVisible(false)
    frames()
    check(case[1] .. ": gone when the screen closes", shows(nil))
    screen:setVisible(true)
    frames()
    check(case[1] .. ": back when it opens", shows(case[3]))
    screen.mainPanel:setVisible(false)
    frames()
    check(case[1] .. ": gone when another tab is opened", shows(nil))
end

-- Built twice (main menu, then a game), here with a tooltip up on the old page.
build()
hover(slider.element, BAR)
local oldSlider = slider.element
build()
check("second page: new controls", slider.element ~= oldSlider)
frames()
check("second page: the first page's tooltip is gone", shows(nil))
checkPage("second page: ")

-- The same page gone through twice (e.g. the file reloaded): each control gets it once.
local render = slider.element.render
Fix.attachAll()
check("second pass: control not wrapped again", slider.element.render == render)

-- A tooltip that's already there is left alone, whichever comes first.
local function setBefore(option, set) -- as a mod that wrapped the page builder before this one
    local vanillaAttach = Fix.attach
    Fix.attach = function(o)
        if o == option then set(o.element) end
        return vanillaAttach(o)
    end
    build()
    Fix.attach = vanillaAttach
end
local function setMap(c) c:setToolTipMap({ defaultTooltip = "Theirs" }) end
local function setHint(s) s.toolTipText = "Theirs" end
setBefore(combo, setMap)
hover(combo.element, 0.5)
check("combo box with a map: theirs only", shows("Theirs"))
build()
setMap(combo.element)
hover(combo.element, 0.5)
check("combo box with a map set later: theirs only", shows("Theirs"))
build()
combo.element:setToolTipMap({ Two = "Theirs" })
hover(combo.element, 0.5)
check("combo box with a map for another entry: left alone", shows(nil))
build()
combo.element:clear()
combo.element:addOptionWithData("One", 1, "Theirs")
combo.element:addOptionWithData("Two", 2)
combo.element.selected = 1
hover(combo.element, 0.5)
check("combo box with a tooltip on an entry: theirs only", shows("Theirs"))
combo.element:clear()
combo.element:addOption("One")
combo.element.selected = 1
frames()
check("combo box refilled by its mod (clear): still shows", shows("Combo help"))
setBefore(slider, setHint)
hover(slider.element, BAR)
check("slider with its own text: nothing over the bar", shows(nil))
hover(slider.element, LEFT)
check("slider with its own text: theirs over the arrow", shows("Theirs"))
build()
setHint(slider.element)
hover(slider.element, BAR)
check("slider with its own text set later: nothing over the bar", shows(nil))
build()
slider.element.tooltip = "Theirs"
hover(slider.element, BAR)
check("slider with a tooltip field: left alone", shows(nil))

-- No hint to keep: the arrows are like the rest.
build()
slider.element.doToolTip = false
hover(slider.element, LEFT)
check("slider without the hint: tooltip over the arrows", shows("Slider help"))
-- An arrow that slid under the mouse, which hasn't moved, so vanilla hasn't put its hint up yet: nothing.
build()
local arrow = slider.element.javaObject
mouse.x, mouse.y = arrow:getAbsoluteX() + 5, arrow:getAbsoluteY() + 5
frames()
check("arrow under a still mouse: nothing yet", slider.element:isMouseOver() and shows(nil))
-- The hint up while the bar slid under the mouse: only the hint.
build()
hover(slider.element, LEFT)
slider.element.btnLeftDim.w = 0
frames()
check("hint still up over the bar: only the hint", shows(HINT))

-- The option: read when the tooltip would show, so a page built with it on follows it.
build()
SandboxVars = { ReishiBalm = { ModOptionTooltips = false } }
hover(slider.element, BAR)
check("sandbox off: slider shows nothing", shows(nil))
hover(slider.element, LEFT)
check("sandbox off: slider shows the hint", shows(HINT))
hover(combo.element, 0.5)
check("sandbox off: combo box shows nothing", shows(nil))
SandboxVars.ReishiBalm.ModOptionTooltips = true
frames()
check("sandbox on again: combo box shows", shows("Combo help"))
SandboxVars.ReishiBalm.ModOptionTooltips = false
frames()
check("sandbox off with the tooltip up: gone", shows(nil))
build() -- built with it off, as when a game with the option off starts
hover(slider.element, BAR)
check("page built with it off: slider shows nothing", shows(nil))
hover(combo.element, 0.5)
check("page built with it off: combo box shows nothing", shows(nil))
SandboxVars = nil -- the main menu
frames()
check("no sandbox settings: on", shows("Combo help"))
Fix.enabled = false
frames()
check("enabled = false: combo box shows nothing", shows(nil))
hover(slider.element, BAR)
check("enabled = false: slider shows nothing", shows(nil))
Fix.enabled = true
frames()
check("enabled again: slider shows", shows("Slider help"))

check("no Lua errors so far", #luaErrors == 0)
for _, err in ipairs(luaErrors) do print("  " .. err) end

-- Errors inside the fix ------------------------------------------------------
local printed = {}
local realPrint = print
local function capture(fn)
    printed = {}
    print = function(s) table.insert(printed, s) end
    local ok = pcall(fn)
    print = realPrint
    return ok
end

-- One option's tooltip is broken: the page is built, and the others get theirs.
slider.tooltip = {}
check("broken option: page still built", capture(build) and otherSlider.element ~= nil)
check("broken option: logged", #printed == 1 and printed[1]:find("Test.Slider skipped", 1, true) ~= nil)
hover(slider.element, BAR)
check("broken option: shows nothing", shows(nil))
hover(combo.element, 0.5)
check("broken option: the others still show", shows("Combo help"))
slider.tooltip = "UI_Test_Slider_tooltip"

-- The whole pass fails.
local attachAll = Fix.attachAll
Fix.attachAll = function() error("boom") end
check("pass fails: page still built", capture(build) and slider.element:isReallyVisible())
check("pass fails: logged", #printed == 1 and printed[1]:find("boom", 1, true) ~= nil)
Fix.attachAll = attachAll

-- Showing it fails: logged once, off for that control, and the control still draws.
build()
local newTooltip = Fix.newTooltip
Fix.newTooltip = function() error("boom") end
check("showing fails: contained", capture(function()
    hover(slider.element, BAR)
    hover(slider.element, 0.6)
    hover(combo.element, 0.5)
    hover(combo.element, 0.6)
end) and #luaErrors == 0)
check("showing fails: logged once per control", #printed == 2)
check("showing fails: nothing shown", shows(nil))
Fix.newTooltip = newTooltip

-- An error in vanilla's builder reaches the caller, as without the fix.
table.insert(other.data, { type = "slider", id = "Bad" })
local built, err = pcall(build)
check("vanilla's own error passed on", not built and err ~= nil)
table.remove(other.data)

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
