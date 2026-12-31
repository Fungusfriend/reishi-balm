# Reishi Balm (Vanilla Fixes)

## Scope
- A bundle of small fixes for vanilla bugs, plus small gameplay tweaks (changes to vanilla behavior that isn't a
  bug). Docs and the Workshop page call each one a bug fix or a gameplay tweak. Repo `reishi-balm`, mod ID and Lua
  namespace `ReishiBalm`. One file per fix in `Contents\mods\ReishiBalm\42\media\lua\<client|shared>\ReishiBalm\`,
  each under `ReishiBalm.<Fix>` with its own `enabled` flag, its own README section, and its own `TESTING.md` cases. A
  tweak tied to a fix can share its file (seasonings last, alphabetical order, and poison warning in
  `EvolvedRecipeMenu.lua`, with the seasoning menu fix). Client-only fixes go in `client`; a fix for code the server
  also runs goes in `shared`; a wrapper of vanilla code from its `server` folder (cursors) goes in `server`.
- Each fix and tweak has a boolean sandbox option, default on (`media\sandbox-options.txt`, English text in
  `Translate\EN\Sandbox.json`, names prefixed `Fix:` or `Tweak:`), read through `ReishiBalm.optionOn(<name>)` on every
  call, never cached at load (except forge bucket, below, which acts only at load). `tests\test_options.lua` checks
  the three agree. No mod options (Options > Mods).
- Each fix's cause and approach: `README.md` and the file's header. After a game update, diff the vanilla code each
  fix depends on (listed below); if vanilla fixed a bug, remove that fix, don't keep it.
- Prefer wrapping or post-processing vanilla over copying it. When a fix can only be a corrected copy of vanilla code,
  the copy goes in its own not-GPL file with the TIS header and the README License note (PZ-NOTES.md, house rules),
  holds only the function it fixes, and marks each change with `FIX`.

### Aim toggle (`client\AimToggle.lua`)
- Depends on `CharacterInputComponent.updateToggleToAim`, `TimedInputHandler`, and `GameKeyboard.whichKeyDown`.
- `IsoPlayer:isForceAim` / `setForceAim` are default methods on `CharacterInputComponentEntity`. If Lua can't reach
  them the fix logs once and turns itself off.

### Evolved recipe menu (`client\EvolvedRecipeMenu.lua`, `client\EvolvedRecipeMenuVanilla.lua`)
- Depends on `ISInventoryPaneContextMenu.doEvorecipeMenu` / `addItemInEvoRecipe` / `getEvoItemCategories` /
  `getRealEvolvedItemUse` (the option is the last one added, with the item as `param2`) and `ISContextMenu`'s
  `options` / `numOptions` / `optionPool` fields.
- Poison warning (`markPoison`): adds vanilla's `Tooltip_food_Poisonous` with `<BHC>` to the tooltip of options the
  player knows are poisonous, while recording, before duplicates are compared, so marked copies get their own entry.
  Uses `ISInventoryPaneContextMenu.addToolTip` when vanilla set no tooltip.
- Skipped copies (poison warning on): vanilla's loop lists non-spice food once per type and `getRealEvolvedItemUse`
  amount, per recipe. The mod keeps each recipe's item list from `getEvoItemCategories` (vanilla passes it the list
  from `getItemsCanBeUse`; never fetch it again outside the debug timing), then calls the global
  `addItemInEvoRecipe` once for each type, amount, and known poison vanilla skipped (`skippedVersions`, pure).
  `EvolvedRecipeMenuVanilla.lua` is vanilla's "(amount)" / Chum text (42.22.2): The Indie Stone's code, not GPL;
  after a game update, diff it against `doEvorecipeMenu`. Errors there are caught and logged; the menu still builds.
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

### Death effects (`client\DeathEffects.lua`)
- Depends on `IsoGameCharacter.Hit` (fires `OnWeaponHitCharacter` before `hitConsequences`), `hitConsequences`
  (single player calls `Kill(weapon, wielder)` on a lethal hit; a client skips it), `Kill` / `isOnKillDone`,
  `IsoZombie.onKilled` → `DoDeath` → `doDeathSplatterAndSounds`, and `ZombieOnGroundState` (`die()` once landed).
  Checked against builds 26486631 and 27379912 (42.23.0). After a game update, check whether a client still skips
  `Kill` in `hitConsequences`; if not, remove the fix.
- Client only (`isClient()`); does nothing in single player. Kills only a zombie that was hit since the last tick
  and is dead without `isOnKillDone`. If `Kill` throws, it logs once and turns itself off.
- Remote zombies (`IsoZombie.hitConsequences` ignores damage when `isRemoteZombie`) keep vanilla's timing: don't
  predict the server's damage.

### Fluid transfer (`client\FluidTransfer.lua`)
- Depends on `ISFluidTransferUI:validatePanel` calling the global `FluidUtil.roundTransfer` on the most it can pour
  (`PZMath.min` of the source's amount and the target's free space) and on that times the slider value, and on
  `ISFluidTransferAction` pouring the amount it's given (`FluidContainer.Transfer` clamps it).
- The wrapper swaps the global `FluidUtil` for a stand-in (`__index` to the real one) only during vanilla's call,
  and restores it even if vanilla errors (`pcall`, then rethrows). Nested calls run vanilla unchanged.
- `tests/test_fluid_transfer.lua` loads the game's `ISFluidTransferUI.lua` and `ISFluidTransferAction.lua` from the
  install, with float rounding (ffi) to match Java's amounts.
- Checked against builds 26486631 and 27379912 (42.23.0): `FluidUtil` unchanged, `ISFluidTransferUI.lua` unchanged.

### Forge bucket (`shared\ForgeBucket.lua`)
- A gameplay tweak. Depends on the Advanced Forge (`entity_forge_iii.txt`) using sprites `crafted_01_39` (face E) and
  `crafted_01_55` (face S) for its bucket, `GroupName = Quench`, with `solidtrans` in `newtiledefinitions.tiles`, and
  on `IsoWorld.init` firing `OnLoadedTileDefinitions` (with the sprite manager) after SandboxVars is filled and
  before chunks load. Checked against build 27379912.
- The one option read at load, not per call: the flag is per sprite, shared by every forge, so it's applied on each
  world load. `IsoWorld.init` disposes the sprite manager and rebuilds the sprites, so each load starts from
  vanilla's flags; as a safeguard, the option off restores only flags the file removed itself. `getSprite` adds an
  empty sprite for an unknown name; the `GroupName` check leaves such a sprite alone.
- Shared, so the server's zombie collision matches. Zombies pass the bucket too.

### Mod option tooltips (`client\ModOptionTooltips.lua`)
- Depends on `MainOptions:addModOptionsPanel` leaving each option's control in `option.element` and passing
  `option.tooltip` on for every type but `slider` and `combobox`; on `PZAPI.ModOptions.Data[i].data` and the options'
  `type` / `tooltip` fields; on `ISComboBox:prerender` calling `self:getOptionTooltip` and drawing it in
  `self.tooltipUI`, made only if nil; and on `ISSliderPanel`'s `render`, `toolTip` (its hint, while up),
  `toolTipText`, `doToolTip`, `stepValue` / `shiftValue`, `doButtons`, `btnLeftDim`, and `btnRightDim`. Checked against
  build 27379912. If vanilla passes either tooltip on, remove that half.
- Changes only the page's own controls (instance fields), never `ISSliderPanel` or `ISComboBox`. A page is built on
  `OnMainMenuEnter` and on `OnGameStart`, with new controls each time; the option is read when a tooltip would show.
- A control with a tooltip of its own (map, entry tooltip, changed `toolTipText`, `tooltip` field) is left alone,
  checked while hovering, not at build: another mod may set it after this file's wrapper has run.
- `UIElement.render` skips a control scrolled out of its parent, so its own code can't hide its tooltip. The
  tooltip's `prerender` checks `control:isMouseOver()` for that. Vanilla's tick boxes don't, and can leave theirs up.
- Errors: caught per option while building (logged, skipped) and per control while drawing (logged once, then off).
- `tests/test_mod_option_tooltips.lua` runs the game's own page and controls on a model of `UIElement` /
  `UIManager`; skipped without the install.

### Key cancel (`client\KeyCancel.lua`)
- Depends on `MainOptions:addKeybindingPanel` and `addModOptionsPanel` adding no `GameOption` for a key bind; on each
  key bind being an entry of `MainOptions.keyText` (`keyCode`, `shift`, `ctrl`, `alt`, `btn`, `txt`; a heading has
  `value` instead, a mod's has `isModBind`), which for a mod's is also `option.element`; on `option.key` being a mod's
  saved key; on `saveKeys` and `PZAPI.ModOptions:save` reading `keyCode`; on `MainOptions:apply` calling
  `gameOptions:apply()` before that second save and `gameOptions:toUI()` after it; and on `GameOptions` calling every
  entry's `toUI` (screen opened), `restoreOriginalValue` (No), and `apply`. Checked against build 27379912. If vanilla
  gives key binds a `GameOption`, remove the fix.
- One entry per screen (`KeyCancel.ENTRY`), with the key binds of both pages. The Key Bindings page has its own
  wrap because the Mods page is only built when a mod has options.
- `apply` remembers what's on the page, also while the fix is off: the game's keys have no other record on the Lua
  side that's up to date (`MainOptions.keys` is only read again on Back), and vanilla doesn't save a mod key's
  modifiers. Don't read the game's keys from `getCore():getKey`: the tutorial (`Steps.lua`) and lockpicking mods
  change them there for a while, and the page would show those and the next Apply save them.
- The tick boxes that name a key (Aim, Run, Sprint) need nothing: their own `toUI` rewrites the text.
- Item Stats Expanded adds an entry of its own for its two keys once its Reset to defaults is pressed. Either can run
  first: each does nothing if the saved key is already back, and this one also puts the modifiers back.
- A key bind whose name is a translation key (`addKeyBind(id, "UI_...")`) can't be rebound in vanilla:
  `keyPressHandler` compares the untranslated name with the label's translated one, finds nothing, and throws. Not
  fixed here; use a mod that passes plain or already translated text for the in-game cases.
- `tests/test_key_cancel.lua` runs the game's own screen, dialogs, key loading and saving, and `ModOptions`; skipped
  without the install.

### Picked furniture (`shared\PickedFurniture.lua`, `server\PickedFurnitureCursor.lua`)
- Depends on `ISMoveableSpriteProps`: `placeMoveable` finding one-tile items with `findInInventory` (first match by
  world sprite), `rotateMoveable` calling `pickUpMoveable`, then `placeMoveable`, and `pickUpMoveableInternal` returning
  the item; on `ISMoveablesAction` keeping `item` (a parameter of `new`, so it reaches the server by container and ID)
  and `complete` ignoring it; and on `ISMoveableCursor`: `create` asking `findInInventory` for the action's item,
  `getInventoryObjectList` (entries with `object`; clears `tryInitialInvItem`), `objectIndex`, `objectListCache`,
  `cacheInvObjectSprite`, and `rotateKey` adding 1 to `objectIndex`. Checked against build 27379912. If `complete`
  places `self.item`, remove the fix.
- The cursor's half is in `server` because vanilla's cursor is: that folder loads after `shared` and `client`, on
  clients too. Requiring the cursor from `client` would load it early.
- One tile means that the world sprite has no sprite grid (`isOneTile`). Items of several tiles go through
  `findInInventoryMultiSprite`, by name. Not covered.
- One click, one action: `walkToAndEquip` clears the queue, so two queued placements never share an item.
- Items are compared by ID: the server's item is another object. `getItemById` also looks in bags, so `inInventory`
  checks the container.
- `TransactionProcessor`'s `placeMoveable` has no picked item set, so it keeps vanilla's pick.
- Item Personalization leaves this bug to this mod (names and markings stay on their own radio either way).
- `tests/test_picked_furniture.lua` runs the game's own cursor, action, and search on models of `new`,
  `placeMoveableInternal`, and `pickUpMoveableInternal`; skipped without the install.

### Medical request (`shared\MedicalRequest.lua`, `client\MedicalRequestClient.lua`)
- Depends on `ISWorldObjectContextMenu.onMedicalCheck` calling the global `requestMedicalCheck(target, requester)`, and
  `ISHealthPanel:onAnswerMedicalCheckRequest` the global `rejectMedicalCheck(target, requester)` (both Java,
  `LuaManager.GlobalObject`; they send a packet if either player `isRemote()`); on the events `RequestMedicalCheck` (on
  the target's client) and `AcceptedMedicalCheck` (on the requester's); and on `HaloTextHelper.addText` / `addBadText`.
  Checked against build 27379912. If vanilla shows that a request was sent, or passes refusals on, remove that half.
- Vanilla's server drops a request silently when `MedicalRequests.isCheckForbidden` (over 2 tiles in x or y, 1 or more
  in z), and `RejectMedicalCheckPacket.processServer` only closes the request. So the "sent" text waits for the target's
  client to report the arrival.
- Messages: client command, then server command, module `ReishiBalm`, `MedicalRequestArrived` / `MedicalRequestRefused`.
  The server takes the target from the command's `player`, never from `args`. The requester's client ignores reports
  without an entry in `pending`, removed on an answer: the server counts one answer per pair of players too.
- `tests/test_medical_request.lua` runs the game's own menu and window handlers (models without the install) on a model
  of the server and two clients.

### Partly eaten (`shared\PartlyEaten.lua`)
- Depends on `ISEatFoodAction:new` setting `maxTime` from `ISEatFoodAction.getDuration` (base hunger × `percentage`),
  on `serverStop` calling `self:eat(item, progress)`, which passes `self.percentage * progress` (over 0.95 counts as 1)
  to `IsoGameCharacter.Eat`, and on `Eat` turning that share of the whole item (`getBaseHunger`) into a share of
  what's left (`getHungChange`), clamped to 0..1, when both are non-zero, and eating it all if under 0.01 hunger would
  be left. Checked against build 27379912 (`Eat(InventoryItem, float, boolean)`).
- The `new` wrapper lowers `percentage` (nil counts as vanilla's 1) to `hungChange / baseHunger` when it's more,
  before vanilla's `new`. Its parameters must stay `character, item, percentage`: `NetTimedAction.set` reads the
  parameter names of the class's `new` (`Prototype.locvars`) and sends the action's fields of those names.
  `tests/test_partly_eaten.lua` checks them.
- `serverStop` lowers it again while vanilla runs (an eat queued while more was left), and puts it back even if
  vanilla errors (`pcall`, then rethrows). The queued eat keeps the time worked out when it was made.
- Shared: the server rebuilds the action with `new` and runs `serverStop` in multiplayer; `stop()` calls it in single
  player. Java's `RecipeCodeOnCreate.openAndEat` calls `ISEatFoodAction.new` from the table too. Snack, Dine, Gorge's
  `SnackDineGorgeTasteAction:new` calls `ISEatFoodAction.new` (taken at its load) and sets its own `maxTime`.
- Snack, Dine, Gorge calls `PartlyEaten.isOn()` and `PartlyEaten.percentageFor(item, percentage)` by name to estimate
  eating times (`estimateEatTicks` in its `SnackDineGorge.lua`). Keep both names and what they return, or change that
  mod too: without them it falls back to vanilla's timing without an error.
- `Eat` reduces a custom-weight item's weight by the share of the whole item, applied to the current weight (vanilla,
  as for any partial eat); the fix doesn't change that.

### Retired fixes
- Reload speed (revolver / shotgun reload error with an ALICE belt, chest rig, or shoulder holster and no ammo strap):
  fixed in vanilla 42.23.0, removed in 0.6.0 with its sandbox option `ReloadSpeed`.

## Testing
- `tests/run-tests.ps1` runs every `tests/test_*.lua` (LuaJIT with stubs). It finds the game through pz-tools'
  `PzPaths.ps1` (or `-GameDir`) for tests that load the game's Lua.
- In-game checks are in `TESTING.md`.
