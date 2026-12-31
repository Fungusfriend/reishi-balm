-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), medical request, the players' part. See shared/ReishiBalm/MedicalRequest.lua for the bug.
--
-- The asked player's game reports that the request arrived (event RequestMedicalCheck) and that it was refused (the
-- global rejectMedicalCheck, which the window's No button calls). The asking player's game remembers whom it asked (the
-- global requestMedicalCheck), and shows a text above the character for each report it was waiting for. Reports about
-- anyone it didn't ask are ignored, so a modified client can't put texts on other players' screens.
-- In split screen on one PC, nothing goes through the server, and the window opens right away: no texts.

require "ReishiBalm/MedicalRequest"

local MedicalRequest = ReishiBalm.MedicalRequest

local failed = false

-- Runs one of this file's parts. An error is logged once and turns the fix off on this client; vanilla's part of the
-- request isn't affected.
local function guarded(fn, ...)
    if failed or not MedicalRequest.isOn() then return end
    local ok, err = pcall(fn, ...)
    if not ok then
        failed = true
        print("[ReishiBalm] MedicalRequest: fix disabled. " .. tostring(err))
    end
end

-- The asking player's side ------------------------------------------------------

-- Requests that aren't answered yet: "<requester's online ID>:<target's>" -> { requester, name, arrived }. The key has
-- the requester because split screen can have several players on one client.
local pending = {}

local function key(requesterID, targetID)
    return tostring(requesterID) .. ":" .. tostring(targetID)
end

local function remember(target, requester)
    if not target:isRemote() or requester:isRemote() then return end
    -- The disguised name, as in the health window: the text mustn't give away who's behind a mask. Kept from when the
    -- request was made: by the time of the answer, this client may have lost sight of the target.
    pending[key(requester:getOnlineID(), target:getOnlineID())] =
        { requester = requester, name = target:getDisguisedDisplayName(), arrived = false }
end

local function forget(target, requester)
    if not target or not requester then return end
    pending[key(requester:getOnlineID(), target:getOnlineID())] = nil
end

local function report(command, args)
    local id = key(args.requester, args.target)
    local request = pending[id]
    if not request then return end
    if command == MedicalRequest.ARRIVED and not request.arrived then
        request.arrived = true
        HaloTextHelper.addText(request.requester, getText("IGUI_ReishiBalm_MedicalRequestSent", request.name))
    elseif command == MedicalRequest.REFUSED then
        pending[id] = nil
        HaloTextHelper.addBadText(request.requester, getText("IGUI_ReishiBalm_MedicalRequestRefused", request.name))
    end
end

local vanillaRequest = requestMedicalCheck
MedicalRequest.vanillaRequest = vanillaRequest

---@diagnostic disable-next-line: lowercase-global
function requestMedicalCheck(target, requester)
    guarded(remember, target, requester)
    vanillaRequest(target, requester)
end

function MedicalRequest.onAccepted(target, requester)
    guarded(forget, target, requester)
end

function MedicalRequest.onServerCommand(module, command, args)
    if module ~= MedicalRequest.MODULE or type(args) ~= "table" then return end
    guarded(report, command, args)
end

-- The asked player's side -------------------------------------------------------

local function tell(command, target, requester)
    if not target or not requester then return end
    if target:isRemote() or not requester:isRemote() then return end
    sendClientCommand(target, MedicalRequest.MODULE, command, { requester = requester:getOnlineID() })
end

local vanillaReject = rejectMedicalCheck
MedicalRequest.vanillaReject = vanillaReject

---@diagnostic disable-next-line: lowercase-global
function rejectMedicalCheck(target, requester)
    vanillaReject(target, requester)
    guarded(tell, MedicalRequest.REFUSED, target, requester)
end

function MedicalRequest.onRequest(target, requester)
    guarded(tell, MedicalRequest.ARRIVED, target, requester)
end

Events.RequestMedicalCheck.Add(MedicalRequest.onRequest)
Events.AcceptedMedicalCheck.Add(MedicalRequest.onAccepted)
Events.OnServerCommand.Add(MedicalRequest.onServerCommand)

return MedicalRequest
