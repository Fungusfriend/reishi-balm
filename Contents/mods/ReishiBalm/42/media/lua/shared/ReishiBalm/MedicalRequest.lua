-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), medical request: the player who asks another one for a medical check is told when the
-- request has arrived, and when it's refused. This file has the switch, the message names, and the server's part;
-- client/ReishiBalm/MedicalRequestClient.lua has the players' part.
--
-- The bug (multiplayer, build 27379912): Medical Check on another player sends a request through the server, and the
-- other player gets a window to accept or refuse it. The player who asked sees nothing until it's accepted, so it
-- looks like the click did nothing. The server drops a request without telling anyone if the two are too far apart
-- (RequestMedicalCheckPacket.processServer), and doesn't pass a refusal on (RejectMedicalCheckPacket.processServer).
--
-- The fix: the asked player's game reports back, with a client command, when the request arrives and when it's refused.
-- The server passes that on to the player who asked, and only to them.

require "ReishiBalm/Options"

ReishiBalm = ReishiBalm or {}
ReishiBalm.MedicalRequest = ReishiBalm.MedicalRequest or {}
local MedicalRequest = ReishiBalm.MedicalRequest

-- Set to false from another mod to turn the fix off (checked on every call). The sandbox option
-- ReishiBalm.MedicalRequest turns it off too.
if MedicalRequest.enabled == nil then
    MedicalRequest.enabled = true
end

MedicalRequest.MODULE = "ReishiBalm"
MedicalRequest.ARRIVED = "MedicalRequestArrived"
MedicalRequest.REFUSED = "MedicalRequestRefused"

function MedicalRequest.isOn()
    return MedicalRequest.enabled and ReishiBalm.optionOn("MedicalRequest")
end

-- OnClientCommand, on the server. player is the one the command came from, as the server knows it from the connection,
-- so the target passed on is never taken from the message: nobody can answer for someone else. Whether the
-- requester asked that player at all is checked by the requester's own game.
function MedicalRequest.onClientCommand(module, command, player, args)
    if module ~= MedicalRequest.MODULE then return end
    if command ~= MedicalRequest.ARRIVED and command ~= MedicalRequest.REFUSED then return end
    if not MedicalRequest.isOn() then return end
    if not player or type(args) ~= "table" or type(args.requester) ~= "number" then return end
    local requester = getPlayerByOnlineID(args.requester)
    if not requester or requester == player then return end
    sendServerCommand(requester, MedicalRequest.MODULE, command,
        { requester = requester:getOnlineID(), target = player:getOnlineID() })
end

Events.OnClientCommand.Add(MedicalRequest.onClientCommand)

return MedicalRequest
