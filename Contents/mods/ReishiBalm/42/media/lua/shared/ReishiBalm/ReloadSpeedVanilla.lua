-- NOT licensed under the GPL, unlike the rest of this mod. This file ports Lua code from Project Zomboid
-- (ISReloadWeaponAction.setReloadSpeed in media/lua/shared/TimedActions/ISReloadWeaponAction.lua, build 42.22.2),
-- which is Copyright (C) The Indie Stone. Changes: 2026 Fungusfriend.
--
-- Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by
-- combining it with this file (or a modified version of it), containing parts covered by the terms of Project
-- Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.

-- Vanilla's setReloadSpeed, with one change: the two ammo strap name checks test that a strap is worn first
-- (marked "FIX" below). Everything else is as vanilla has it. ReloadSpeed.lua decides whether to use it.

ReishiBalm = ReishiBalm or {}
ReishiBalm.ReloadSpeed = ReishiBalm.ReloadSpeed or {}

function ReishiBalm.ReloadSpeed.fixedSetReloadSpeed(character, rack)
	local baseReloadSpeed = 0.8;
	if rack then
		-- reloading skill has less impact on racking, panic does nothing
		baseReloadSpeed = baseReloadSpeed + (character:getPerkLevel(Perks.Reloading) * 0.04);
	else
		baseReloadSpeed = baseReloadSpeed + (character:getPerkLevel(Perks.Reloading) * 0.10);
		baseReloadSpeed = baseReloadSpeed - (character:getMoodles():getMoodleLevel(MoodleType.PANIC) * 0.05);
	end

	-- check for ammo straps
	local gun = character:getPrimaryHandItem();
	local strap = character:getWornItem(ItemBodyLocation.AMMO_STRAP);
	local reloadFast = character:hasEquippedTag(ItemTag.RELOAD_FAST_SHELLS) or character:hasEquippedTag(ItemTag.RELOAD_FAST_BULLETS) or character:hasEquippedTag(ItemTag.RELOAD_FAST_MAGAZINES)
	local strapFound = false;
	if gun and (reloadFast or character:hasWornTag(ItemTag.RELOAD_FAST_MAGAZINES) or (strap and strap:getClothingItem())) then
		local shell = false;
		local magazine = false;
		if gun:getAmmoType() == AmmoType.SHOTGUN_SHELLS then
			shell = true;
		elseif gun:getMagazineType() then
			magazine = true;
		end
		if magazine and (character:hasEquippedTag(ItemTag.RELOAD_FAST_MAGAZINES) or character:hasWornTag(ItemTag.RELOAD_FAST_MAGAZINES)) then
			strapFound = true;
		-- FIX: "strap and" added; vanilla indexes a nil strap here when no ammo strap is worn.
		elseif shell and (character:hasEquippedTag(ItemTag.RELOAD_FAST_SHELLS) or character:hasWornTag(ItemTag.RELOAD_FAST_SHELLS) or (strap and strap:getClothingItemName() == "AmmoStrap_Shells")) then
			strapFound = true;
		-- FIX: "strap and" added, as above.
		elseif not shell and not magazine and (character:hasEquippedTag(ItemTag.RELOAD_FAST_BULLETS) or character:hasWornTag(ItemTag.RELOAD_FAST_BULLETS) or (strap and strap:getClothingItemName() == "AmmoStrap_Bullets")) then
			strapFound = true;
		end
	end
	if strapFound then
		baseReloadSpeed = baseReloadSpeed * 1.15;
	end
	-- vehicles driver take bit longer to reload their weapon
	if character:getVehicle() and character:getVehicle():getDriver() == character then
		baseReloadSpeed = baseReloadSpeed * 0.8;
	end
	character:setVariable("ReloadSpeed", baseReloadSpeed);
end
