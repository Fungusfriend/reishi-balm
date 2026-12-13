-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Reishi Balm (Vanilla Fixes), sandbox options: one per fix or tweak, all on by default (media/sandbox-options.txt).

ReishiBalm = ReishiBalm or {}

-- True unless the sandbox option ReishiBalm.<name> is off. Read on every call, not at load: SandboxVars is filled
-- when a game starts (in multiplayer, from the server), after the mod's files have loaded, and an admin can change
-- it during a game. A missing value (an older save, or no game yet) counts as on, the default.
function ReishiBalm.optionOn(name)
    local vars = SandboxVars and SandboxVars.ReishiBalm
    if type(vars) ~= "table" or vars[name] == nil then return true end
    return vars[name] ~= false
end

return ReishiBalm
