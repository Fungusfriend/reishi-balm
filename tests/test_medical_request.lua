-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the medical request fix: LuaJIT, with a model of the server and two clients from the bytecode
-- (RequestMedicalCheckPacket, AcceptMedicalCheckPacket, RejectMedicalCheckPacket, MedicalRequests, build 27379912).
-- Run tests/run-tests.ps1. With the game's media/lua path as arg[2], the menu and the window to accept run the game's
-- own handlers (read from the install, not from this repo); without it, a model of them.
---@type string, string?
local root, gameLua = arg[1], arg[2]
if gameLua == "" then gameLua = nil end
package.path = root .. "/client/?.lua;" .. root .. "/shared/?.lua;" .. package.path

local fails, count = 0, 0
local function check(name, cond)
    count = count + 1
    if not cond then fails = fails + 1; print("FAIL: " .. name) end
end
local function read(path)
    local f = assert(io.open(path, "rb"), "can't read " .. path)
    local s = f:read("*a")
    f:close()
    return (s:gsub("\r\n", "\n"))
end

-- Model -----------------------------------------------------------------------
-- One Lua state stands in for all machines; `here` is the one whose code is running, which decides who is remote.
local here = "A"
local function on(machine, fn, ...)
    local before = here
    here = machine
    fn(...)
    here = before
end

local handlers = {}
Events = setmetatable({}, { __index = function(_, name)
    return { Add = function(fn) handlers[name] = handlers[name] or {}; table.insert(handlers[name], fn) end }
end })
local function trigger(name, ...)
    for _, fn in ipairs(handlers[name] or {}) do fn(...) end
end

local players = {}
local function player(name, home, id, x, y, z)
    local p = { name = name, home = home, x = x or 10, y = y or 10, z = z or 0 }
    function p:getOnlineID() return id end
    function p:isRemote() return here ~= home end
    function p:getDisplayName() return name end
    function p:getDisguisedDisplayName()
        assert(not self.stale, "stale player")
        return "disguised " .. name
    end
    players[id] = p
    return p
end
---@return any
getPlayerByOnlineID = function(id) return players[id] end

local texts, dialogs, accepted, commands = {}, {}, {}, {}
getText = function(key, ...) return key .. ":" .. table.concat({ ... }, ",") end
HaloTextHelper = {
    addText = function(p, text) table.insert(texts, { here = here, player = p, text = text }) end,
    addBadText = function(p, text) table.insert(texts, { here = here, player = p, text = text, bad = true }) end,
}

-- The server: which requests are open (MedicalRequests), and the distance limit.
local open = {}
local function forbidden(a, b)
    return math.abs(a.x - b.x) > 2 or math.abs(a.y - b.y) > 2 or math.abs(a.z - b.z) >= 1
end
local function answer(target, requester)
    local id = requester.name .. ":" .. target.name
    local was = open[id]
    open[id] = nil
    return was
end
requestMedicalCheck = function(target, requester)
    if not target:isRemote() and not requester:isRemote() then
        trigger("RequestMedicalCheck", target, requester)
    elseif not forbidden(requester, target) then
        open[requester.name .. ":" .. target.name] = true
        on(target.home, trigger, "RequestMedicalCheck", target, requester)
    end
end
acceptMedicalCheck = function(target, requester)
    if not forbidden(target, requester) and answer(target, requester) then
        on(requester.home, trigger, "AcceptedMedicalCheck", target, requester)
    end
end
rejectMedicalCheck = function(target, requester) answer(target, requester) end

local function copy(t)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    return c
end
sendClientCommand = function(p, module, command, args)
    assert(p.home == here, "only a local player can send a client command")
    table.insert(commands, command)
    on("server", trigger, "OnClientCommand", module, command, p, copy(args))
end
sendServerCommand = function(p, module, command, args)
    assert(here == "server", "server commands come from the server")
    on(p.home, trigger, "OnServerCommand", module, command, copy(args))
end

-- Vanilla's menu handler and window ---------------------------------------------
ISWorldObjectContextMenu = {}
ISHealthPanel = { canPerformMedicalCheck = function(target, requester) return true end }
getCore = function()
    return { getScreenWidth = function() return 800 end, getScreenHeight = function() return 600 end }
end
ISModalDialog = {}
function ISModalDialog:new(x, y, width, height, text, yesno, target, onclick, player, param1, param2)
    local o = { onclick = onclick, initialise = function() end, bringToTop = function() end }
    function o:addToUIManager() table.insert(dialogs, self) end
    return o
end
if gameLua then
    local menu = read(gameLua .. "/client/ISUI/ISWorldObjectContextMenu.lua")
    local panel = read(gameLua .. "/client/XpSystem/ISUI/ISHealthPanel.lua")
    for _, source in ipairs({
        menu:match("\n(ISWorldObjectContextMenu%.onMedicalCheck = function.-\nend)\n") or false,
        panel:match("\n(ISHealthPanel%.ReceiveMedicalCheckRequest = function.-\nend)\n") or false,
        panel:match("\n(function ISHealthPanel:onAnswerMedicalCheckRequest.-\nend)\n") or false,
    }) do
        check("vanilla's function found", source ~= false)
        assert(loadstring(source or ""))()
    end
else
    ISWorldObjectContextMenu.onMedicalCheck = function(worldobjects, requester, target)
        if ISHealthPanel.canPerformMedicalCheck(target, requester) then requestMedicalCheck(target, requester) end
    end
    function ISHealthPanel:onAnswerMedicalCheckRequest(button)
        local answerWith = button.internal == "YES" and acceptMedicalCheck or rejectMedicalCheck
        answerWith(button.parent.target, button.parent.requester)
    end
    ISHealthPanel.ReceiveMedicalCheckRequest = function(target, requester)
        local modal = ISModalDialog:new(0, 0, 0, 0, "", true, nil, ISHealthPanel.onAnswerMedicalCheckRequest)
        modal.target, modal.requester = target, requester
        modal:addToUIManager()
    end
end
Events.RequestMedicalCheck.Add(ISHealthPanel.ReceiveMedicalCheckRequest)
Events.AcceptedMedicalCheck.Add(function(target, requester) table.insert(accepted, { target, requester }) end)

local me, bob = player("Me", "A", 1), player("Bob", "B", 2, 11, 10)
local function reset() texts, dialogs, accepted, commands, open = {}, {}, {}, {}, {} end
local function ask(target, requester)
    requester = requester or me
    on(requester.home, ISWorldObjectContextMenu.onMedicalCheck, {}, requester, target)
end
-- Click a button of the oldest open window, on its player's machine.
local function click(internal)
    local dialog = table.remove(dialogs, 1)
    on(dialog.target.home, dialog.onclick, nil, { internal = internal, parent = dialog })
end
local SENT, REFUSED = "IGUI_ReishiBalm_MedicalRequestSent:", "IGUI_ReishiBalm_MedicalRequestRefused:"

-- Repro: vanilla shows nothing for the request or the refusal.
ask(bob); check("vanilla: the window opens", #dialogs == 1)
click("NO"); check("vanilla: no texts", #texts == 0)

require "ReishiBalm/MedicalRequestClient"
local MedicalRequest = ReishiBalm.MedicalRequest

-- Arrives.
reset(); ask(bob)
check("the window still opens", #dialogs == 1 and dialogs[1].target == bob and dialogs[1].requester == me)
check("one text, on the requester's screen", #texts == 1 and texts[1].here == "A" and texts[1].player == me)
check("sent, with the disguised name", texts[1] and texts[1].text == SENT .. "disguised Bob" and not texts[1].bad)

-- Refused.
click("NO")
check("refusal: second text, in the bad color", #texts == 2 and texts[2].text == REFUSED .. "disguised Bob"
    and texts[2].bad and texts[2].here == "A" and texts[2].player == me)
check("refusal: vanilla's part done", next(open) == nil and #accepted == 0)

-- Accepted: the check goes on as in vanilla, no more texts.
reset(); ask(bob); click("YES")
check("accepted: vanilla goes on", #accepted == 1 and accepted[1][1] == bob and accepted[1][2] == me)
check("accepted: only the sent text", #texts == 1)

-- Reports nobody waits for are ignored: after an answer, never asked, or repeated.
local function fake(command, from, args)
    on(from.home, sendClientCommand, from, MedicalRequest.MODULE, command, args)
end
fake(MedicalRequest.REFUSED, bob, { requester = 1 })
check("refusal after accepting: ignored", #texts == 1)
local eve = player("Eve", "C", 3)
reset(); ask(bob)
fake(MedicalRequest.REFUSED, eve, { requester = 1 })
fake(MedicalRequest.REFUSED, eve, { requester = 1, target = 2 })
check("someone else can't refuse for Bob", #texts == 1)
fake(MedicalRequest.ARRIVED, bob, { requester = 1 })
check("a repeated arrival shows once", #texts == 1)
click("NO")
check("Bob's own refusal still shows", #texts == 2)

-- Junk commands on the server.
reset()
on("server", trigger, "OnClientCommand", MedicalRequest.MODULE, MedicalRequest.REFUSED, bob, nil)
fake(MedicalRequest.REFUSED, bob, {})
fake(MedicalRequest.REFUSED, bob, { requester = "1" })
fake(MedicalRequest.REFUSED, bob, { requester = 99 })
fake(MedicalRequest.REFUSED, bob, { requester = 2 })
fake("Other", bob, { requester = 1 })
on("server", trigger, "OnClientCommand", "OtherMod", MedicalRequest.REFUSED, bob, { requester = 1 })
check("junk ignored", #texts == 0)

-- Asked twice: a text each time it arrives. The server counts one answer, and so does the fix.
reset(); ask(bob); ask(bob)
check("asked twice: two arrivals", #texts == 2 and #dialogs == 2)
click("NO"); click("NO")
check("refused twice: one text", #texts == 3)

-- Dropped by the server (too far apart): nothing arrives, no text.
reset(); ask(player("Far", "B", 4, 13, 10))
check("too far: no window, no text", #dialogs == 0 and #texts == 0)

-- The target is out of the requester's sight by the time of the refusal.
reset(); ask(bob)
bob.stale = true
click("NO")
check("refusal shows without the player object", #texts == 2)
bob.stale = false

-- Split screen: two players on one PC, nothing goes through the server.
local guest = player("Guest", "A", 5)
reset(); ask(guest)
check("split screen: window, no text", #dialogs == 1 and #texts == 0)
click("NO")
check("split screen: no command, no text", #commands == 0 and #texts == 0)
-- Two players on one PC ask the same one: the text goes to the one who asked.
reset(); ask(bob, guest)
check("split screen requester: text on the guest", #texts == 1 and texts[1].player == guest)
click("NO")
check("split screen requester: refusal on the guest", #texts == 2 and texts[2].player == guest)

-- Turned off: vanilla.
MedicalRequest.enabled = false
reset(); ask(bob); click("NO")
check("flag off: vanilla", #texts == 0 and #commands == 0)
MedicalRequest.enabled = true
SandboxVars = { ReishiBalm = { MedicalRequest = false } }
reset(); ask(bob); click("NO")
check("option off: vanilla", #texts == 0 and #commands == 0)
fake(MedicalRequest.REFUSED, bob, { requester = 1 })
check("option off: the server passes nothing on", #texts == 0)
SandboxVars = nil

-- The texts' translations.
local json = read(root .. "/shared/Translate/EN/IG_UI.json")
for _, name in ipairs({ "Sent", "Refused" }) do
    check("English text with the name: " .. name,
        json:find('"IGUI_ReishiBalm_MedicalRequest' .. name .. '"%s*:%s*"[^"]*%%1[^"]*"') ~= nil)
end

-- An error in the fix (API changed): vanilla's request still works, logged once, then off.
local printed = {}
local realPrint = print
print = function(s) table.insert(printed, s) end
HaloTextHelper = {}
reset()
local ok = pcall(ask, bob)
local opened = #dialogs == 1
pcall(click, "YES")
ask(bob)
print = realPrint
check("error: request and answer still work", ok and opened and #accepted == 1 and #dialogs == 1)
check("error: logged once", #printed == 1 and printed[1]:find("fix disabled", 1, true) ~= nil)

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
