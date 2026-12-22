-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), key cancel: a key changed in the options, the game's own (Key Bindings page) or a mod's
-- (Mods page), goes back to its saved key when the player leaves without applying.
--
-- The bug (42.23, MainOptions.lua and PZAPI/ModOptions.lua): each other control that holds a value has a GameOption in
-- the screen's gameOptions, which puts the saved value back when the screen opens (toUI). Key binds have none. So
-- after Back and No, the changed key stays on the page, in its MainOptions.keyText entry and on its button, and the
-- next Apply or Accept saves it (MainOptions.saveKeys, PZAPI.ModOptions:save).
--
-- The fix: once vanilla has built each of the two pages, its key binds are added to one more GameOption, which puts
-- the saved keys back when the player answers No (restoreOriginalValue) and when the screen opens (toUI). Saving stays
-- vanilla's.
--   A mod's saved key is option.key.
--   The game's keys, and the Shift, Ctrl, and Alt pressed with any key, are remembered: as the page was built, then as
--     they were at each Apply. getCore():getKey isn't used for them: the tutorial and some mods change it for a while.
--
-- The screen is built for the main menu and again when a game starts, each time with new controls and a new
-- gameOptions. The sandbox option is read when a key would be put back, not when the page is built.

require "PZAPI/ModOptions"
require "OptionScreens/GameOption"
require "OptionScreens/MainOptions"
require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.KeyCancel = ReishiBalm.KeyCancel or {}
local KeyCancel = ReishiBalm.KeyCancel

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.KeyCancel turns it off too.
if KeyCancel.enabled == nil then
    KeyCancel.enabled = true
end

KeyCancel.ENTRY = "ReishiBalm.KeyCancel" -- the name of the screen's GameOption

function KeyCancel.isOn()
    return KeyCancel.enabled and ReishiBalm.optionOn("KeyCancel")
end

function KeyCancel.print(fmt, ...)
    print("[ReishiBalm] KeyCancel: " .. string.format(fmt, ...))
end

-- Remembers the key, Shift, Ctrl, and Alt a key bind has on the page now.
function KeyCancel.remember(bind)
    local element = bind.element
    bind.key, bind.shift, bind.ctrl, bind.alt = element.keyCode, element.shift, element.ctrl, element.alt
end

-- Puts a key bind's saved key back on the page, if the page has another.
function KeyCancel.restore(bind)
    local element, key = bind.element, bind.key
    if bind.option then
        key = tonumber(bind.option.key) or 0 -- as vanilla reads it when it builds the page; 0 is no key
    end
    if element.keyCode == key and element.shift == bind.shift and element.ctrl == bind.ctrl
            and element.alt == bind.alt then
        return
    end
    if isDebugEnabled() then
        KeyCancel.print("%s: key %s put back to %s", bind.name, tostring(element.keyCode), tostring(key))
    end
    element.keyCode = key
    element.shift, element.ctrl, element.alt = bind.shift, bind.ctrl, bind.alt
    element.btn:setTitle(MainOptions.getKeyPrefix(element) .. getKeyName(key))
end

-- Calls fn for each key bind. One that fails is logged and skipped.
function KeyCancel.each(binds, fn)
    for _, bind in ipairs(binds) do
        local ok, err = pcall(fn, bind)
        if not ok then
            KeyCancel.print("key bind %s skipped: %s", bind.name, tostring(err))
        end
    end
end

-- The key binds on the Key Bindings page vanilla has just built: the game's, and any that mods add to it.
function KeyCancel.collectKeyBindings()
    local binds = {}
    for _, element in ipairs(MainOptions.keyText) do
        if not element.value and not element.isModBind then -- value: a heading
            table.insert(binds, { element = element, name = tostring(element.txt:getName()) })
        end
    end
    return binds
end

-- The key binds on the Mods page vanilla has just built.
function KeyCancel.collectMods()
    local binds = {}
    for _, options in ipairs(PZAPI.ModOptions.Data) do
        for _, option in ipairs(options.data) do
            if option.type == "keybind" and option.element then
                table.insert(binds, { option = option, element = option.element,
                    name = tostring(options.modOptionsID) .. "." .. tostring(option.id) })
            end
        end
    end
    return binds
end

-- The screen's entry, added to its gameOptions the first time. entry.pages has the key binds of each page.
function KeyCancel.entryFor(gameOptions)
    local entry = gameOptions:get(KeyCancel.ENTRY)
    if entry then return entry end
    entry = GameOption:new(KeyCancel.ENTRY, {}) -- no control of its own
    entry.pages = {}
    local function eachPage(fn)
        for _, binds in pairs(entry.pages) do KeyCancel.each(binds, fn) end
    end
    local function restoreAll()
        if KeyCancel.isOn() then eachPage(KeyCancel.restore) end
    end
    entry.restoreOriginalValue = restoreAll -- No to applying the changes
    entry.toUI = restoreAll -- the screen opens, or its changes were just saved
    entry.apply = function() eachPage(KeyCancel.remember) end -- vanilla saves the keys
    gameOptions:add(entry)
    return entry
end

-- Starts watching a page's key binds.
function KeyCancel.watch(gameOptions, page, binds)
    if #binds == 0 then return end
    KeyCancel.each(binds, KeyCancel.remember)
    KeyCancel.entryFor(gameOptions).pages[page] = binds
    if isDebugEnabled() then
        KeyCancel.print("watching %d key bind(s) on %s", #binds, page)
    end
end

-- After vanilla has built a page. The page works as in vanilla if this fails.
function KeyCancel.pageBuilt(screen, page, collect)
    local ok, err = pcall(function() KeyCancel.watch(screen.gameOptions, page, collect()) end)
    if not ok then
        KeyCancel.print("not added to %s: %s", page, tostring(err))
    end
end

local vanillaKeyBindings = MainOptions.addKeybindingPanel
local vanillaMods = MainOptions.addModOptionsPanel
KeyCancel.vanillaAddKeybindingPanel = vanillaKeyBindings
KeyCancel.vanillaAddModOptionsPanel = vanillaMods

---@diagnostic disable-next-line: duplicate-set-field
function MainOptions:addKeybindingPanel()
    vanillaKeyBindings(self)
    KeyCancel.pageBuilt(self, "Key Bindings", KeyCancel.collectKeyBindings)
end

---@diagnostic disable-next-line: duplicate-set-field
function MainOptions:addModOptionsPanel()
    vanillaMods(self)
    KeyCancel.pageBuilt(self, "Mods", KeyCancel.collectMods)
end

return KeyCancel
