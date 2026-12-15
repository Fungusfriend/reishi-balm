-- NOT licensed under the GPL, unlike the rest of this mod. This file ports Lua code from Project Zomboid
-- (ISInventoryPaneContextMenu.doEvorecipeMenu in media/lua/client/ISUI/ISInventoryPaneContextMenu.lua, build 42.22.2),
-- which is Copyright (C) The Indie Stone. Changes: 2026 Fungusfriend.
--
-- Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by
-- combining it with this file (or a modified version of it), containing parts covered by the terms of Project
-- Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.

-- The part of vanilla's doEvorecipeMenu loop that works out a non-spice food's "(amount)" text and the amount it
-- deduplicates by, unchanged apart from being a function that returns both. EvolvedRecipeMenu.lua uses it to add a
-- known-poisoned or clean copy that vanilla's deduplication skipped, with the same text vanilla would have shown.

ReishiBalm = ReishiBalm or {}
ReishiBalm.EvolvedRecipeMenuVanilla = ReishiBalm.EvolvedRecipeMenuVanilla or {}

-- evoItem: a Food that isn't a spice. Returns extraInfo (the text after the name) and use (vanilla's dedupe amount).
function ReishiBalm.EvolvedRecipeMenuVanilla.foodExtraInfo(evoItem, evorecipe2, baseItem, cookingLvl)
    local extraInfo = "";
    local use = ISInventoryPaneContextMenu.getRealEvolvedItemUse(evoItem, evorecipe2, cookingLvl);
    if use then
        extraInfo = "(" .. use .. ")";
    end
    if baseItem:getFullType() == "Base.Chum" then
        extraInfo = ""
    end
    return extraInfo, use
end

return ReishiBalm.EvolvedRecipeMenuVanilla
