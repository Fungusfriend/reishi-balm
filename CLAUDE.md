# Reishi Balm (Vanilla Fixes)

## Scope
- A bundle of small fixes for vanilla bugs, plus small gameplay tweaks (changes to vanilla behavior that isn't a
  bug). Docs and the Workshop page call each one a bug fix or a gameplay tweak. Repo `reishi-balm`, mod ID and Lua
  namespace `ReishiBalm`. One file per fix in `Contents\mods\ReishiBalm\42\media\lua\<client|shared>\ReishiBalm\`,
  each under `ReishiBalm.<Fix>` with its own `enabled` flag, its own README section and its own `TESTING.md` cases. A
  tweak tied to a fix can share its file (seasonings last and alphabetical order in `SeasoningMenu.lua`). Client-only
  fixes go in `client`; a fix for code the server also runs goes in `shared`.
- Each fix and tweak has a boolean sandbox option, default on (`media\sandbox-options.txt`, English text in
  `Translate\EN\Sandbox.json`, names prefixed `Fix:` or `Tweak:`), read through `ReishiBalm.optionOn(<name>)` on every
  call, never cached at load. `tests\test_options.lua` checks the three agree. No mod options (Options > Mods).
- Each fix's cause and approach: `README.md` and the file's header. After a game update, diff the vanilla code each
  fix depends on (listed below); if vanilla fixed a bug, remove that fix, don't keep it.
- Prefer wrapping or post-processing vanilla over copying it. When a fix can only be a corrected copy of vanilla code,
  the copy goes in its own not-GPL file with the TIS header and the README License note (PZ-NOTES.md, house rules),
  holds only the function it fixes, and marks each change with `FIX`.

### Aim toggle (`client\AimToggle.lua`)
- Depends on `CharacterInputComponent.updateToggleToAim`, `TimedInputHandler` and `GameKeyboard.whichKeyDown`.
- `IsoPlayer:isForceAim` / `setForceAim` are default methods on `CharacterInputComponentEntity`. If Lua can't reach
  them the fix logs once and turns itself off.

### Seasoning menu (`client\SeasoningMenu.lua`, `client\SeasoningMenuVanilla.lua`)
- Depends on `ISInventoryPaneContextMenu.doEvorecipeMenu` / `addItemInEvoRecipe` / `getEvoItemCategories` /
  `getRealEvolvedItemUse` (the option is the last one added, with the item as `param2`) and `ISContextMenu`'s
  `options` / `numOptions` / `optionPool` fields.
- Poison warning (`markPoison`): adds vanilla's `Tooltip_food_Poisonous` with `<BHC>` to the tooltip of options the
  player knows are poisonous, while recording, before duplicates are compared, so marked copies get their own entry.
  Uses `ISInventoryPaneContextMenu.addToolTip` when vanilla set no tooltip.
- Skipped copies (poison warning on): vanilla's loop lists non-spice food once per type and `getRealEvolvedItemUse`
  amount, per recipe. The mod keeps each recipe's item list from `getEvoItemCategories` (vanilla passes it the list
  from `getItemsCanBeUse`; never fetch it again outside the debug timing), then calls the global
  `addItemInEvoRecipe` once for each type, amount and known poison vanilla skipped (`skippedVersions`, pure).
  `SeasoningMenuVanilla.lua` is vanilla's "(amount)" / Chum text (42.22.2): The Indie Stone's code, not GPL; after a
  game update, diff it against `doEvorecipeMenu`. Errors there are caught and logged; the menu still builds.
- Duplicates keep a copy without known poison first (`isBetterRecord`), then `isBetter` (nearest to the next stage,
  then least left).
- Stage thresholds follow `Food.isFresh` / `isRotten` / `getName` (offAge, offAgeMax, 1000000000 = no decay).
- Never replays `addItemInEvoRecipe`: other mods' wrappers must run once per item. Only options it recorded are
  removed or moved; seasonings last (`spicesLast`) and alphabetical order (`alphabetical`) reorder recorded options
  only among their own slots. Alphabetical sorts by `getDisplayName` (no state labels), lowercased; then by state:
  poison the player knows about (`IsoGameCharacter:isKnownPoison`, never hidden poison) last, then `stateRank`
  (follows the labels `Food.getName` adds: Burnt, Fresh / Stale / Rotten, Cooked / Uncooked, Frozen); then
  `getCurrentUsesFloat`, least first; then recorded order.
  Seasoning test: same as vanilla's "(Spice)" label (`Food:isSpice`, else the script item's `isSpice`).

### Reload speed (`shared\ReloadSpeed.lua`, `shared\ReloadSpeedVanilla.lua`)
- `ReloadSpeedVanilla.lua` is vanilla's `ISReloadWeaponAction.setReloadSpeed` (42.22.2) with two nil checks: The
  Indie Stone's code, not GPL. Keep it identical to vanilla apart from the `FIX` lines; after a game update, diff it
  against the new vanilla function.
- `ReloadSpeed.lua` probes vanilla at load with a stand-in character and replaces it only if the probe fails on the
  ammo strap. A vanilla fix or change leaves vanilla in place and logs why. Callers (reload, rack, insert / eject
  magazine, load / unload bullets) all look the function up on `ISReloadWeaponAction` at call time.
- `tests/test_reload_speed.lua` reads the game's own `ISReloadWeaponAction.lua` from the install (never copy it into
  the repo) and checks the fix against it in every state of the inputs.

## Testing
- `tests/run-tests.ps1` runs every `tests/test_*.lua` (LuaJIT with stubs). It finds the game through pz-tools'
  `PzPaths.ps1` (or `-GameDir`) for tests that load the game's Lua.
- In-game checks are in `TESTING.md`.
