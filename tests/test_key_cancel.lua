-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the key cancel fix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- They need the game's media/lua path as arg[2] and are skipped without it: the Key Bindings and Mods pages, the key
-- dialogs, Back, No, Apply, loading, and saving are the game's own MainOptions, GameOption, ModOptions,
-- ISSetKeybindDialog, and ISDuplicateKeybindDialog (from the install, not from this repo). The files are lists of
-- lines here, the key bindings are a short list of the test's own, and nothing is drawn.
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

local debugOn = false
isDebugEnabled = function() return debugOn end
isTable = function(t) return type(t) == "table" end
getISUIStackTrace = function() return "" end
getSoundManager = stub
getJoypadAimingAxisX = function() return 0 end
updateJoypadFocus = function() end
DebugType = setmetatable({}, { __index = stub })
Events = setmetatable({}, { __index = stub })
LogSeverity = {}
JoypadState = {}
GameKeyboard = { setDoLuaKeyPressed = function() end }
Keyboard = { initKeyNames = function() end }
Mouse = { BTN_OFFSET = 10000 }
UIFont = { Small = "Small", Medium = "Medium", Large = "Large", NewSmall = "NewSmall" }
---@diagnostic disable-next-line: duplicate-set-field
string.contains = function(s, part) return s:find(part, 1, true) ~= nil end
string.trim = function(s) return s:match("^%s*(.-)%s*$") end
string.split = function(s, sep)
    local parts = {}
    for part in (s .. sep):gmatch("(.-)" .. sep) do table.insert(parts, part) end
    return parts
end
local texture = { getWidth = function() return 10 end, getHeight = function() return 10 end,
    getWidthOrig = function() return 10 end, getHeightOrig = function() return 10 end }
getTexture = function() return texture end
local color = { getR = function() return 1 end, getG = function() return 1 end, getB = function() return 1 end }
-- A KeybindId's id is its own name here, but for the three the options screen also writes as text.
KeybindId = setmetatable({}, { __index = function(ids, name)
    local id = ({ RUN = "Run", SPRINT = "Sprint", AIM = "Aim" })[name] or name
    ids[name] = { getId = function() return id end }
    return ids[name]
end })
local function idOf(name) return type(name) == "table" and name:getId() or name end
local coreKeys = {} -- the keys the game acts on: name -> { key, shift, ctrl, alt }
local core = setmetatable({
    addKeyBinding = function(_, name, key, _, shift, ctrl, alt)
        coreKeys[idOf(name)] = { key = key, shift = shift, ctrl = ctrl, alt = alt }
    end,
    getKey = function(_, name) return coreKeys[idOf(name)] and coreKeys[idOf(name)].key or 0 end,
    reinitKeyMaps = function() coreKeys = {} end,
    getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end,
    getOptionFontSizeReal = function() return 1 end, getOptionTooltipFont = function() return "Small" end,
    getGoodHighlitedColor = function() return color end, getBadHighlitedColor = function() return color end,
}, { __index = function() return function() end end })
getCore = function() return core end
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
getText = function(key) return key end
getKeyName = function(code)
    if type(code) ~= "number" then error("getKeyName: not a number") end
    return code == 0 and "NONE" or "key " .. code
end
UIManager = stub()
UIElement = { new = function()
    return setmetatable({}, { __index = function(_, name)
        if name:find("^[gG]et") then return function() return 0 end end
        return function() end
    end })
end }

-- Files, as lists of lines.
local function file()
    local f = { content = {} }
    function f:writer()
        f.content = {}
        return { write = function(_, s) table.insert(f.content, (s:gsub("\r\n$", ""))) end, close = function() end }
    end
    function f:lines() return f.content end
    function f:exists() return #f.content > 0 end
    return f
end
GameFile = { MOD_OPTIONS = file(), KEYS_B42 = file(), KEYS = file() }
iter = function(list) return ipairs(list) end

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
ISRichTextPanel = ISPanel:derive("ISRichTextPanel")
require "ISUI/ISToolTip"
require "ISUI/ISTickBox"
require "ISUI/ISComboBox"
require "ISUI/ISModalDialog"
require "RadioCom/ISUIRadio/ISSliderPanel"
require "ISUI/ISSetKeybindDialog"
require "ISUI/ISDuplicateKeybindDialog"
require "PZAPI/ModOptions"
require "OptionScreens/MainOptions"
MainScreen = { instance = { bottomPanel = stub() } }

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end
local printed = {}
local realPrint = print
local function capture(fn, ...)
    printed = {}
    print = function(s) table.insert(printed, s) end
    local ok, err = pcall(fn, ...)
    print = realPrint
    return ok, err
end

-- The options screen ---------------------------------------------------------
-- MainOptions:create with only the Key Bindings and Mods pages. Back reads the keys file again (loadKeys).
-- TOGGLE_HEALTH_PANEL and VEHICLE_HORN are there because loadKeys gives the horn another key if theirs are the same.
keyBinding = {}
for _, bind in ipairs({ { "[Player Control]" }, { "Run", 100 }, { "Sprint", 101 }, { "Aim", 102 }, { "SHOUT", 103 },
        { "Crouch", 104 }, { "Unset", 0 }, { "[UI]" }, { "TOGGLE_HEALTH_PANEL", 105 }, { "VEHICLE_HORN", 106 } }) do
    table.insert(keyBinding, { value = bind[1], key = bind[2] })
end
local screen
local function build()
    MainOptions.keyText = {}
    screen = MainOptions:new(0, 0, 1200, 600)
    screen:initialise()
    screen.backButton, screen.acceptButton, screen.saveButton = stub(), stub(), stub()
    rawset(screen.backButton, "internal", "BACK")
    screen.tabs = ISPanel:new(0, 0, 1200, 500)
    screen.tabs:initialise()
    screen.tabs.tabHeight = 20
    function screen.tabs:addView() end
    MainOptions.loadKeys()
    screen:addKeybindingPanel()
    if #PZAPI.ModOptions.Data ~= 0 then screen:addModOptionsPanel() end
end
local function open() screen:toUI() end -- as MainScreen does
-- Back, and the answer to "Options were changed. Apply the changes?" if it's asked. Returns whether it was.
local function back(answer)
    screen:onOptionMouseDown(screen.backButton, 0, 0)
    if not screen.modal then return false end
    screen:onConfirmModalClick({ internal = answer })
    return true
end
local function no() return back("NO") end
local function apply() screen:apply(false) end

local function openDialog(option)
    MainOptions.onKeyBindingBtnPress(screen, option.element.btn, 0, 0)
    return MainOptions.setKeybindDialog
end
local function press(option, key, shift, ctrl, alt)
    openDialog(option)
    MainOptions.keyPressHandler(key, shift or false, ctrl or false, alt or false)
end
local function pageIs(option, key, title)
    return option.element.keyCode == key and option.element.btn:getTitle() == (title or getKeyName(key))
end
local function fileHas(line)
    for _, l in ipairs(GameFile.MOD_OPTIONS.content) do if l == line then return true end end
    return false
end
-- One of the game's keys, in the shape the functions above take.
local function game(name)
    for _, element in ipairs(MainOptions.keyText) do
        if not element.value and not element.isModBind and element.txt:getName() == name then
            return { element = element }
        end
    end
end
local function keysFileHas(line)
    for _, l in ipairs(GameFile.KEYS_B42.content) do if l == line then return true end end
    return false
end

local options = PZAPI.ModOptions:create("Test", "Test options")
local first = options:addKeyBind("First", "First key", 20)
local second = options:addKeyBind("Second", "Second key", 21)
local unbound = options:addKeyBind("Unbound", "Unbound key", 0)
local tick = options:addTickBox("Tick", "Tick", true)
local slider = options:addSlider("Slider", "Slider", 0, 100, 1, 50, "Slider help")
local other = PZAPI.ModOptions:create("Other", "Another mod")
local otherKey = other:addKeyBind("Key", "Other mod's key", 30)
local function resetSaved()
    GameFile.MOD_OPTIONS.content, GameFile.KEYS_B42.content = {}, {}
    first.key, second.key, unbound.key, otherKey.key, tick.value = 20, 21, 0, 30, true
end

-- The bug is there before the fix loads -------------------------------------
build()
open()
press(first, 40)
check("vanilla: the key press reaches the page", pageIs(first, 40) and first.key == 20)
check("vanilla: Back asks", no())
open()
check("vanilla: after No, the changed key is still on the page", pageIs(first, 40))
apply()
check("vanilla: the next Apply saves it", first.key == 40 and fileHas("keybind|Test|First|40"))
press(game("Crouch"), 60)
check("vanilla, Key Bindings: after No, the changed key is still on the page, and isn't the game's",
    no() and pageIs(game("Crouch"), 60) and core:getKey("Crouch") == 104)
open()
check("vanilla, Key Bindings: also when it opens again", pageIs(game("Crouch"), 60))
apply()
check("vanilla, Key Bindings: the next Apply saves it", core:getKey("Crouch") == 60 and keysFileHas("Crouch=key:60"))

-- With the fix ----------------------------------------------------------------
local vanillaPanel, vanillaKeyBindings = MainOptions.addModOptionsPanel, MainOptions.addKeybindingPanel
require "ReishiBalm/KeyCancel"
local Fix = ReishiBalm.KeyCancel
check("addModOptionsPanel wrapped", MainOptions.addModOptionsPanel ~= vanillaPanel
    and Fix.vanillaAddModOptionsPanel == vanillaPanel)
check("addKeybindingPanel wrapped", MainOptions.addKeybindingPanel ~= vanillaKeyBindings
    and Fix.vanillaAddKeybindingPanel == vanillaKeyBindings)
local function fresh()
    resetSaved()
    build()
    open()
end

local function checkPage(name)
    -- No to applying
    press(first, 40)
    check(name .. "a key press still changes the page, and turns Apply on",
        pageIs(first, 40) and screen.gameOptions.changed)
    press(otherKey, 41)
    press(unbound, 42)
    check(name .. "Back asks", no())
    check(name .. "No: every mod's key is back at once", pageIs(first, 20) and pageIs(otherKey, 30)
        and pageIs(second, 21))
    check(name .. "No: a key bind without a key has none again", pageIs(unbound, 0, "NONE"))
    open()
    check(name .. "reopened: the saved keys", pageIs(first, 20) and pageIs(otherKey, 30) and pageIs(unbound, 0))
    check(name .. "reopened: nothing to apply, Back doesn't ask", not screen.gameOptions.changed and not no())
    -- A later Apply, for another change
    open()
    tick.element:setSelected(1, false)
    apply()
    check(name .. "later Apply: saves the other change only", tick.value == false and first.key == 20
        and otherKey.key == 30 and unbound.key == 0 and fileHas("tickbox|Test|Tick|false")
        and fileHas("keybind|Test|First|20") and fileHas("keybind|Other|Key|30")
        and fileHas("keybind|Test|Unbound|0"))
    -- Apply, and Yes
    press(first, 40)
    press(unbound, 42)
    apply()
    check(name .. "Apply: changed keys saved, and on the page", first.key == 40 and unbound.key == 42
        and pageIs(first, 40) and pageIs(unbound, 42) and fileHas("keybind|Test|First|40")
        and fileHas("keybind|Test|Unbound|42"))
    press(first, 50)
    check(name .. "No after an Apply", no() and pageIs(first, 40) and first.key == 40)
    open()
    press(first, 51)
    check(name .. "Yes: saved", back("YES") and first.key == 51 and pageIs(first, 51)
        and fileHas("keybind|Test|First|51"))
end
fresh()
checkPage("")
local oldElement = first.element
fresh() -- a game starts: new controls, new gameOptions
check("second page: new controls", first.element ~= oldElement)
checkPage("second page: ")
-- The saved keys are read from the file when the page is built.
build()
check("built again: the saved key", pageIs(first, 51))
press(first, 60)
check("built again: No puts the saved key back", no() and pageIs(first, 51))

-- The game's own keys, on the Key Bindings page
local function checkGameKeys(name)
    local crouch, unset = game("Crouch"), game("Unset")
    press(crouch, 60)
    press(unset, 61, true)
    check(name .. "a key press changes the page, and turns Apply on", pageIs(crouch, 60)
        and pageIs(unset, 61, "SHIFT + key 61") and screen.gameOptions.changed)
    check(name .. "No: back at once", no() and pageIs(crouch, 104) and pageIs(unset, 0, "NONE"))
    check(name .. "No: Shift gone too", not unset.element.shift)
    open()
    check(name .. "reopened: the saved keys, nothing to apply", pageIs(crouch, 104) and pageIs(unset, 0, "NONE")
        and not screen.gameOptions.changed and not no())
    open()
    tick.element:setSelected(1, false)
    apply()
    check(name .. "later Apply: the keys as they were", core:getKey("Crouch") == 104 and keysFileHas("Crouch=key:104")
        and keysFileHas("Unset=key:0") and keysFileHas("[Player Control]") and tick.value == false)
    press(crouch, 60, false, true)
    apply()
    check(name .. "Apply: saved, and on the page", core:getKey("Crouch") == 60 and coreKeys.Crouch.ctrl
        and keysFileHas("Crouch=key:60;ctrl:true") and pageIs(crouch, 60, "CTRL + key 60"))
    press(crouch, 62)
    check(name .. "No after an Apply: the applied key, with Ctrl", no() and pageIs(crouch, 60, "CTRL + key 60")
        and core:getKey("Crouch") == 60)
    open()
    press(crouch, 63)
    check(name .. "Yes: saved", back("YES") and core:getKey("Crouch") == 63 and pageIs(crouch, 63))
    open()
    openDialog(crouch):onClear()
    check(name .. "Clear, then No", pageIs(crouch, 0, "NONE") and no() and pageIs(crouch, 63))
    open()
    openDialog(crouch):onDefault()
    check(name .. "Default, then No", pageIs(crouch, 104) and no() and pageIs(crouch, 63))
end
fresh()
checkGameKeys("Key Bindings: ")
build() -- a game starts: the keys come from the file
open()
check("Key Bindings, built again: the saved key", pageIs(game("Crouch"), 63))
press(game("Crouch"), 64)
check("Key Bindings, built again: No puts it back", no() and pageIs(game("Crouch"), 63))
fresh()
checkGameKeys("Key Bindings, second screen: ")

-- The tick boxes next to Aim, Run, and Sprint name the key.
local plainText = getText
getText = function(key, arg) return arg and key .. " " .. tostring(arg) or key end
fresh()
local function label(name) return screen.gameOptions:get(name).control.options[1] end
local boxes, labels = { "toggleToAim", "toggleToRun", "dblTapRunToSprint", "toggleToSprint" }, {}
for _, name in ipairs(boxes) do labels[name] = label(name) end
press(game("Aim"), 60)
press(game("Run"), 61)
press(game("Sprint"), 62)
check("tick box texts: the changed keys", label("toggleToAim"):find("key 60", 1, true)
    and label("toggleToRun"):find("key 61", 1, true) and label("toggleToSprint"):find("key 62", 1, true))
no()
open()
check("tick box texts: Aim's names a key", labels.toggleToAim:find("key 102", 1, true) ~= nil)
for _, name in ipairs(boxes) do
    check("tick box texts: " .. name .. " after No and reopening", label(name) == labels[name])
end
getText = plainText

-- A key that's taken by one of the game's keys, through the game's own dialog: No puts both back.
fresh()
local dialog
local newDialog = ISDuplicateKeybindDialog.new
ISDuplicateKeybindDialog.new = function(...) dialog = newDialog(...); return dialog end
press(first, 104)
check("mod's key takes the game's: the dialog asks", dialog ~= nil and pageIs(first, 20))
dialog:onClear()
check("mod's key takes the game's: Clear", pageIs(first, 104) and pageIs(game("Crouch"), 0, "NONE"))
check("mod's key takes the game's, then No: both back", no() and pageIs(first, 20) and pageIs(game("Crouch"), 104))
open()
press(game("Crouch"), 100)
dialog:onClear()
check("game's key takes another of the game's: Clear", pageIs(game("Crouch"), 100) and pageIs(game("Run"), 0, "NONE"))
check("game's key takes another of the game's, then No: both back", no() and pageIs(game("Crouch"), 104)
    and pageIs(game("Run"), 100))
ISDuplicateKeybindDialog.new = newDialog

-- Something else changes the game's live key for a while (the tutorial, some mods): the page keeps the saved one.
fresh()
core:addKeyBinding("Crouch", 0, 0, false, false, false)
open()
check("live key changed elsewhere: the page keeps the saved key", pageIs(game("Crouch"), 104))
press(game("Crouch"), 60)
core:addKeyBinding("Crouch", 7, 0, false, false, false)
check("live key changed elsewhere: No puts back the saved key", no() and pageIs(game("Crouch"), 104))

-- The dialog's other buttons
fresh()
openDialog(first):onClear()
check("Clear: no key on the page", pageIs(first, 0, "NONE"))
check("Clear, then No: the saved key", no() and pageIs(first, 20))
open()
openDialog(first):onClear()
apply()
check("Clear, then Apply: saved", first.key == 0 and pageIs(first, 0, "NONE"))
press(first, 40)
apply()
openDialog(first):onDefault()
check("Default: the default key on the page", pageIs(first, 20))
check("Default, then No: the saved key", no() and pageIs(first, 40))

-- Shift, Ctrl, and Alt go back with the key.
fresh()
press(first, 40, true)
check("Shift: on the page", pageIs(first, 40, "SHIFT + key 40"))
check("Shift, then No: gone", no() and pageIs(first, 20) and not first.element.shift)
open()
press(first, 20, false, true)
check("same key with Ctrl, then No: Ctrl gone", pageIs(first, 20, "CTRL + key 20") and no() and pageIs(first, 20)
    and not first.element.ctrl)
open()
press(first, 40, false, false, true)
apply()
check("Alt, then Apply: stays, as in vanilla", pageIs(first, 40, "ALT + key 40") and first.element.alt)
press(first, 41)
check("then No: back to the applied key, Alt too", no() and pageIs(first, 40, "ALT + key 40") and first.element.alt)

-- A key that's taken: "Clear" gives it to one key bind and clears the other's. No puts both back.
fresh()
press(first, 40)
press(second, 41)
apply()
ISDuplicateKeybindDialog:new(41, "First key", "Second key", false, false, false):assignKey(first.element,
    "First key", 41)
ISDuplicateKeybindDialog:new(41, "First key", "Second key", false, false, false):assignKey(second.element,
    "Second key", 0)
check("key taken from another key bind, then No: both back", pageIs(first, 41) and pageIs(second, 0, "NONE")
    and no() and pageIs(first, 40) and pageIs(second, 41))

-- Closed without Back: the in-game menu key hides the menu, and opening it again calls toUI.
fresh()
press(first, 40)
open()
check("reopened without Back: the saved key", pageIs(first, 20))

-- A key the mod sets itself is the saved key.
first:setValue(45)
open()
check("setValue: kept, and on the button", pageIs(first, 45))
first.key = "46"
open()
check("saved key as text: read as a number", pageIs(first, 46))
first.key = nil
open()
check("no saved key: none", pageIs(first, 0, "NONE"))

-- Nothing is touched when nothing changed.
fresh()
local titles = 0
local setTitle = first.element.btn.setTitle
---@diagnostic disable-next-line: duplicate-set-field
first.element.btn.setTitle = function(...) titles = titles + 1; return setTitle(...) end
screen.gameOptions:toUI()
screen.gameOptions:restoreOriginalValues()
check("unchanged key: left alone", titles == 0)

-- One entry per screen, also if a page is gone through twice.
local before = #screen.gameOptions.options
Fix.pageBuilt(screen, "Mods", Fix.collectMods)
Fix.pageBuilt(screen, "Key Bindings", Fix.collectKeyBindings)
check("one entry per screen", #screen.gameOptions.options == before and screen.gameOptions:get(Fix.ENTRY) ~= nil)

-- The option: read when a key would be put back.
fresh()
SandboxVars = { ReishiBalm = { KeyCancel = false } }
press(first, 40)
press(game("Crouch"), 60)
check("sandbox off: No leaves the changed keys, as in vanilla", no() and pageIs(first, 40)
    and pageIs(game("Crouch"), 60))
open()
check("sandbox off: opening does too", pageIs(first, 40) and pageIs(game("Crouch"), 60))
apply()
check("sandbox off: Apply saves them", first.key == 40 and core:getKey("Crouch") == 60)
press(first, 41, true)
apply()
press(first, 42)
press(game("Crouch"), 61)
SandboxVars.ReishiBalm.KeyCancel = true
check("on again: No puts back what was applied while off", no() and pageIs(first, 41, "SHIFT + key 41")
    and pageIs(game("Crouch"), 60))
SandboxVars.ReishiBalm.KeyCancel = false
fresh() -- built with it off, as when a game with the option off starts
press(first, 40)
check("page built with it off: vanilla", no() and pageIs(first, 40))
SandboxVars = nil -- the main menu
open()
check("no sandbox settings: on", pageIs(first, 20))
Fix.enabled = false
press(first, 40)
check("enabled = false: vanilla", no() and pageIs(first, 40))
Fix.enabled = true
open()
check("enabled again: put back", pageIs(first, 20))

-- Next to an entry of a mod's own that puts its keys back without Shift, Ctrl, or Alt, added once the player uses it
-- (Item Stats Expanded's Reset to defaults). Whichever runs first.
for _, theirsFirst in ipairs({ false, true }) do
    local name = theirsFirst and "mod's own entry first: " or "mod's own entry last: "
    fresh()
    press(first, 40, false, true)
    apply()
    local theirs = GameOption:new("Test.Keys", {})
    local function put()
        if first.element.keyCode == first.key then return end
        first.element.keyCode, first.element.ctrl = first.key, nil
        first.element.btn:setTitle(getKeyName(first.key))
    end
    theirs.toUI, theirs.restoreOriginalValue, theirs.apply = put, put, function() end
    screen.gameOptions:add(theirs)
    if theirsFirst then
        local list = screen.gameOptions.options
        table.insert(list, 1, table.remove(list))
    end
    press(first, 20)
    check(name .. "No", no() and first.key == 40 and pageIs(first, 40, "CTRL + key 40"))
    open()
    press(first, 20)
    apply()
    check(name .. "Apply", first.key == 20 and pageIs(first, 20))
end

-- Together with the tooltip fix, which wraps the same function.
require "ReishiBalm/ModOptionTooltips"
fresh()
check("with the tooltip fix: both act", slider.element.reishiBalmTooltip == true
    and screen.gameOptions:get(Fix.ENTRY) ~= nil)
press(first, 40)
check("with the tooltip fix: No puts the key back", no() and pageIs(first, 20))

-- Debug lines
debugOn = true
check("debug: page built", capture(fresh))
local watching = {}
for _, line in ipairs(printed) do watching[line] = true end
check("debug: how many key binds", watching["[ReishiBalm] KeyCancel: watching 8 key bind(s) on Key Bindings"]
    and watching["[ReishiBalm] KeyCancel: watching 4 key bind(s) on Mods"])
press(first, 40)
capture(no)
check("debug: the key put back", #printed == 1
    and printed[1] == "[ReishiBalm] KeyCancel: Test.First: key 40 put back to 20")
debugOn = false

-- Errors inside the fix -------------------------------------------------------
-- One key bind can't be put back: logged, and the others are.
fresh()
press(first, 40)
press(otherKey, 41)
---@diagnostic disable-next-line: duplicate-set-field
first.element.btn.setTitle = function() error("boom") end
capture(function() screen.gameOptions:restoreOriginalValues() end)
check("one fails: logged", #printed == 1 and printed[1]:find("Test.First skipped", 1, true) ~= nil
    and printed[1]:find("boom", 1, true) ~= nil)
check("one fails: the others are put back", pageIs(otherKey, 30))

-- The fix can't be added to one page: logged, the page is still built, and the other page has it.
for _, page in ipairs({ "Mods", "Key Bindings" }) do
    local collectName = "collect" .. page:gsub(" ", "")
    local collect = Fix[collectName]
    Fix[collectName] = function() error("boom") end
    check("not added to " .. page .. ": pages still built", capture(fresh) and otherKey.element ~= nil
        and game("Crouch") ~= nil)
    check("not added to " .. page .. ": logged", #printed == 1
        and printed[1]:find("not added to " .. page, 1, true) ~= nil)
    press(first, 40)
    press(game("Crouch"), 60)
    no()
    check("not added to " .. page .. ": the other page has the fix",
        pageIs(first, page == "Mods" and 40 or 20) and pageIs(game("Crouch"), page == "Key Bindings" and 60 or 104))
    Fix[collectName] = collect
end

-- An error in vanilla's builder reaches the caller, as without the fix.
table.insert(other.data, { type = "slider", id = "Bad" })
check("vanilla's own error passed on", not pcall(build))
table.remove(other.data)

-- No mod has options: the Mods page isn't built, and the game's keys still go back.
local data = PZAPI.ModOptions.Data
PZAPI.ModOptions.Data = {}
resetSaved()
build()
open()
press(game("Crouch"), 60)
check("no Mods page: the game's keys go back", no() and pageIs(game("Crouch"), 104))
PZAPI.ModOptions.Data = data

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
