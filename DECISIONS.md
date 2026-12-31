# Decisions

Why Reishi Balm (Vanilla Fixes), formerly Fungal Vanilla Fixes and Aim Toggle Fix, is the way it is: the reason, what
was rejected, and who decided. What the mod does is in the README. Decisions that apply to every Fungusfriend mod
(licensing, layout, testing) are in
[pz-tools `DECISIONS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/DECISIONS.md).

One entry per decision. Add new entries at the end. When a decision changes, add a new entry and mark the old one
superseded rather than editing it. "By" is "Fungusfriend" for Fungusfriend's own instructions and "Claude, accepted by
Fungusfriend" when Claude Code proposed it and Fungusfriend agreed. Entries up to 2026-12-08 were backfilled from a
review of the work sessions.

A superseded entry gets a strikethrough on its heading and, as its first line, a **Status:** line saying when and by
what it was superseded, with a link. Don't otherwise change the heading: GitHub builds the anchor from the heading
text, so an emoji or added word would break links to the entry.

---

### Only the Aim key toggles aiming

- **Date:** 2026-12-08
- **Decision:** Only the keyboard Aim key toggles aiming. Right-click no longer does.
- **Reason:** The options menu says specifically the key toggles aiming, not that aiming is toggled in general. Also,
  toggling aiming with a held right-click is cumbersome and odd.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~Local only, not deployed~~

- **Status:** ❌ Superseded 2026-12-10 by [On GitHub, after review](#on-github-after-review).
- **Date:** 2026-12-08
- **Decision:** The repo stays local, with no GitHub remote, and the mod isn't deployed. It may go into a future
  vanilla-fixes mod.
- **Reason:** Too small for a mod of its own.
- **Rejected:** Publishing it as its own mod.
- **By:** Fungusfriend

### ~~Retire if vanilla fixes the bug~~

- **Status:** ❌ Superseded 2026-12-09 by
  [Retire each fix when vanilla fixes its bug](#retire-each-fix-when-vanilla-fixes-its-bug).
- **Date:** 2026-12-08
- **Decision:** Retire the fix if vanilla fixes the bug.
- **Reason:** It would no longer be needed.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~Aim Toggle Fix becomes Fungal Vanilla Fixes~~

- **Status:** ❌ Superseded 2026-12-10 by [Renamed Reishi Balm (Vanilla Fixes)](#renamed-reishi-balm-vanilla-fixes)
  and [Mod ID ReishiBalm, repo reishi-balm](#mod-id-reishibalm-repo-reishi-balm).
- **Date:** 2026-12-08
- **Decision:** The repo is renamed `fungal-vanilla-fixes` (mod "Fungal Vanilla Fixes", ID `FungalVanillaFixes`), a
  bundle of vanilla bug fixes. The aim toggle fix is the first fix in it.
- **Reason:** The aim toggle fix alone was too small for a mod of its own, so I started adding minor fixes into a patch
  mod, and it needed a new name.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Seasoning menu: one entry per seasoning, nearest to decaying

- **Date:** 2026-12-08
- **Decision:** In the stew / soup / salad submenu, duplicate seasoning entries collapse to one, and that entry uses
  the duplicate nearest to decaying to its next stage.
- **Reason:** With many seasonings in reach, vanilla lists each item, duplicates included, so the list gets very long.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~Fix the revolver / shotgun reload error with ALICE belt and suspenders~~

- **Status:** ❌ Superseded 2026-12-14 by [Reload fix retired](#reload-fix-retired).
- **Date:** 2026-12-09
- **Decision:** Add a fix for the error when reloading a revolver or shotgun while wearing an ALICE belt and
  suspenders without a bandolier (forum topic 102797, 42.22.0; also seen on the multiplayer server).
- **Reason:** The bug makes it impossible to reload certain weapons while wearing the item.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~Reload fix: a corrected copy of vanilla's function~~

- **Status:** ❌ Superseded 2026-12-14 by [Reload fix retired](#reload-fix-retired).
- **Date:** 2026-12-09
- **Decision:** The reload fix replaces `ISReloadWeaponAction.setReloadSpeed` with a copy of vanilla's function that
  adds only the missing "bandolier worn?" checks. The copy is The Indie Stone's code, so it sits in its own not-GPL
  file (`ReloadSpeedVanilla.lua`) with each change marked `FIX`.
- **Reason:** Vanilla's function errors partway through, before it sets the speed, so nothing outside it can recover
  the correct speed.
- **Rejected:** A wrapper around vanilla's function (can't recover the speed).
- **By:** Claude, accepted by Fungusfriend

### ~~Reload fix: only while vanilla still has the bug~~

- **Status:** ❌ Superseded 2026-12-14 by [Reload fix retired](#reload-fix-retired).
- **Date:** 2026-12-09
- **Decision:** At load, `ReloadSpeed.lua` runs vanilla's function on a stand-in character in the failing state and
  swaps in the copy only if that fails on the bandolier. If a game update fixes or changes the function, vanilla's
  stays in place and `console.txt` says why.
- **Reason:** A game update that fixes or changes the function shouldn't be overwritten by an old copy.
- **Rejected:** None recorded.
- **By:** Claude, accepted by Fungusfriend

### ~~Reload fix runs on the server too~~

- **Status:** ❌ Superseded 2026-12-14 by [Reload fix retired](#reload-fix-retired).
- **Date:** 2026-12-09
- **Decision:** The reload fix is in `media\lua\shared`, so it runs on the server as well as on players' games.
- **Reason:** In multiplayer the server runs the same reload setup and errors the same way.
- **Rejected:** None recorded.
- **By:** Claude, accepted by Fungusfriend

### Seasoning menu: a duplicate is an entry that looks the same

- **Date:** 2026-12-09
- **Decision:** Entries count as duplicates only when they look the same: same item type, label, availability
  (greyed out or not), and tooltip. The game's labels include the freshness stage, so fresh, stale, rotten, and frozen
  copies of a seasoning keep separate entries.
- **Reason:** Merging them would hide which stage the player is adding.
- **Rejected:** Merging every copy of a seasoning into one entry, whatever its stage.
- **By:** Claude, accepted by Fungusfriend

### Seasoning menu: least left breaks ties

- **Date:** 2026-12-09
- **Decision:** When duplicates are equally close to their next stage (they don't go off, or are already rotten), the
  entry keeps the one with the least left. If they're equal in that too, vanilla's first one is kept.
- **Reason:** Open containers get used up first.
- **Rejected:** None recorded.
- **By:** Claude, accepted by Fungusfriend

### Seasoning menu: "nearest to decaying" goes by age

- **Date:** 2026-12-09
- **Decision:** Closeness to the next stage is measured in item age against the item's fresh and rotten thresholds.
  It doesn't account for a fridge or freezer slowing one copy's decay.
- **Reason:** This is optimal. Accounting for the fridge or freezer effect would be confusing.
- **Rejected:** None recorded.
- **By:** Claude, accepted by Fungusfriend

### Retire each fix when vanilla fixes its bug

- **Date:** 2026-12-09
- **Decision:** Each fix in the bundle is removed once vanilla fixes the bug it works around, not kept. This widens
  "Retire if vanilla fixes the bug", which covered only the aim toggle fix.
- **Reason:** The fix would no longer be needed.
- **Rejected:** None recorded.
- **By:** Claude, accepted by Fungusfriend

### Renamed Reishi Balm (Vanilla Fixes)

- **Date:** 2026-12-10
- **Decision:** The mod is renamed "Reishi Balm (Vanilla Fixes)". It's still a bundle of vanilla bug fixes.
- **Reason:** It's a whimsical name that implies healing and has a fungus theme, and "(Vanilla Fixes)" removes any
  question about what the mod does.
- **Rejected:** Fungal Vanilla Fixes. The names Claude suggested on 2026-12-08 (Fungal Papercut Fixes, Fungal
  Patchwork, Spore Patches, Mycelium Mends, Hyphae Hotfixes, Vanilla Loose Ends, Knox County Tune-Up): none was quite
  satisfying.
- **By:** Fungusfriend

### Mod ID ReishiBalm, repo reishi-balm

- **Date:** 2026-12-10
- **Decision:** The mod ID and the Lua namespace are `ReishiBalm` (`ReishiBalm.AimToggle` and so on, files in
  `media\lua\<client|shared>\ReishiBalm\`). The repo and its folder are `reishi-balm`.
- **Reason:** The mod ID needs to be unique and recognizable. The repo name matches it, for consistency.
- **Rejected:** `vanilla-fixes` as the repo and folder name (chosen first, then changed to match the mod ID).
- **By:** Claude (mod ID and Lua namespace), accepted by Fungusfriend; Fungusfriend (repo name)

### ~~On GitHub, after review~~

- **Status:** ❌ Superseded 2026-12-10 by [Public on GitHub](#public-on-github).
- **Date:** 2026-12-10
- **Decision:** The repo goes on GitHub as `Fungusfriend/reishi-balm`, but only once Fungusfriend has reviewed it and
  confirmed the upload. Visibility (public or private) isn't decided yet. The mod still isn't deployed.
- **Reason:** Repo was previously local only because it was too minor to be a real mod. Now that it has a collection of
  useful fixes, it deserves to be a repo.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Public on GitHub

- **Date:** 2026-12-10
- **Decision:** The repo is public at `Fungusfriend/reishi-balm`, after Fungusfriend reviewed it and a check found
  nothing that shouldn't be public. The mod still isn't deployed or uploaded to the Workshop.
- **Reason:** This was always the goal. A public repo is best for PZ mods.
- **Rejected:** A private repo.
- **By:** Fungusfriend

### Seasonings listed after the other ingredients

- **Date:** 2026-12-13
- **Decision:** The seasoning menu fix also reorders the evolved recipe submenu: non-seasoning ingredients first, then
  seasonings, each group in vanilla's order. "Add random ..." entries and other mods' entries keep their places.
  Another mod can turn the reordering off with `ReishiBalm.SeasoningMenu.spicesLast = false`. Vanilla's mixed order
  isn't a bug, so this goes beyond the mod's bug-fix scope.
- **Reason:** When cooking, the food ingredients are the most important, and when the list suddenly grows after
  seasonings enter it, it can be hard to find the former.
- **Rejected:** None recorded.
- **By:** Fungusfriend (the feature); Claude (keeping other entries in place, the `spicesLast` flag)

### Sandbox options for each fix and tweak; bug fixes and gameplay tweaks named apart

- **Date:** 2026-12-13
- **Decision:** Each fix and tweak gets a boolean sandbox option, default on: `AimToggle`, `SeasoningDuplicates`,
  `SeasoningsLast`, and `ReloadSpeed` on a "Reishi Balm" page, named `Fix: ...` or `Tweak: ...`. The mod's
  descriptions (README, Workshop page, `mod.info`) say it holds small gameplay tweaks as well as bug fixes, and the
  README lists them separately. Seasonings last is a tweak; the other three are bug fixes. The Lua `enabled` flags
  stay, for other mods.
- **Reason:** In case a fix is incompatible with other mods or server admins don't like my solution, they can turn each
  one off independently.
- **Rejected:** None recorded.
- **By:** Fungusfriend (sandbox options, naming tweaks apart); Claude (option names, which items are tweaks, keeping
  the Lua flags)

### Alphabetical order for the evolved recipe menu

- **Date:** 2026-12-13
- **Decision:** A gameplay tweak sorts the evolved recipe submenu's ingredient entries alphabetically, after the
  food / seasoning grouping: with seasonings last on, each group on its own; with it off, as one list. Sandbox option
  `IngredientsAlphabetical` ("Tweak: list ingredients alphabetically"), default on; Lua flag
  `ReishiBalm.SeasoningMenu.alphabetical`. It sorts by the item's display name without state labels, ignoring case;
  copies of the same item by state (fresh, stale, rotten; uncooked before cooked; thawed before frozen), then by
  amount left, least first. Copies the player knows are poisoned go after all others; poison the player can't see
  (per `IsoGameCharacter:isKnownPoison`) doesn't change the order. Remaining ties keep vanilla's order.
- **Reason:** Makes the sorting consistent and specific items easy to find in the list. Most desirable versions of each
  item are sorted toward the top.
- **Rejected:** None recorded.
- **By:** Fungusfriend (the tweak, applied after the grouping; the state order fresh / stale / rotten, uncooked /
  cooked, thawed / frozen; amount left, least first; visible poison after the rest); Claude (poison before every
  other state, only known poison counting, default on, sorting by item name, burnt last, freshness before cooking
  before frozen, the Lua flag), not yet reviewed by Fungusfriend

### Seasoning menu fix keeps a clean copy over known poison

- **Date:** 2026-12-13
- **Decision:** When the seasoning menu fix collapses entries that look the same, it keeps a copy the player doesn't
  know is poisoned over one they do (per `IsoGameCharacter:isKnownPoison`), before comparing freshness and amount
  left. Poison the player can't see isn't taken into account.
- **Reason:** The entries look the same, so the player couldn't choose the clean copy; without this the fix could
  leave only the poisoned one.
- **Rejected:** None recorded.
- **By:** Claude (proposed), accepted by Fungusfriend

### Poison warning in the evolved recipe menu

- **Date:** 2026-12-13
- **Decision:** A gameplay tweak adds the game's "Poisonous" text, in the bad-highlight color, to the tooltip of an
  evolved recipe menu entry whose item the player knows is poisonous (per `IsoGameCharacter:isKnownPoison`). The mark
  makes the entry differ from clean copies, so the seasoning menu fix keeps it as its own entry instead of merging it.
  Sandbox option `PoisonWarning` ("Tweak: mark known poison in the recipe menu"), default on; Lua flag
  `ReishiBalm.SeasoningMenu.markPoison`. With it off, the fix still keeps a clean copy over known poison.
- **Reason:** Vanilla's menu never shows poison, so the player couldn't tell a poisoned entry from a clean one, or
  pick a poisoned copy on purpose while a clean one existed.
- **Rejected:** A label suffix (other mods may read labels; a tooltip line is enough).
- **By:** Claude (proposed: the tooltip mark, its own entry, the sandbox option), accepted by Fungusfriend

### Copies vanilla skipped are added back when they differ in known poison

- **Date:** 2026-12-13
- **Decision:** With the poison warning on, after vanilla builds the evolved recipe menu, the mod adds one entry for
  each type, amount, and known poison that vanilla's per-type deduplication of non-seasonings skipped, through the
  global `addItemInEvoRecipe`. It uses the item list vanilla fetched (kept from `getEvoItemCategories`) instead of
  fetching it again, and a copy of vanilla's amount text code in its own not-GPL file, `SeasoningMenuVanilla.lua`.
  Debug mode logs the build times and what a re-fetch would cost.
- **Reason:** Vanilla keeps whichever copy it finds first, so a poisoned copy could hide a clean one, or the other way
  around, and the player couldn't choose. Adding the skipped copies after vanilla's loop works the same in any item
  order and passes nothing unusual to other mods.
- **Rejected:** Making vanilla's own check let known poison through by returning the amount as a string from a
  wrapped `getRealEvolvedItemUse`: vanilla remembers one amount per type, so the next clean copy would slip through
  too, leaving extra identical entries when "List each seasoning once" is off, and another mod wrapping that function
  would get a string where it expects a number.
- **By:** Claude (proposed both options, recommended this one), chosen by Fungusfriend

### Reload fix retired

- **Date:** 2026-12-14
- **Decision:** Remove the reload speed fix (`ReloadSpeed.lua`, `ReloadSpeedVanilla.lua`, its tests, and in-game
  cases) and its `ReloadSpeed` sandbox option, and bump `modversion=` to 0.6.0 (MINOR).
- **Reason:** Vanilla 42.23.0 fixed the bug: `ISReloadWeaponAction.setReloadSpeed` now checks that an ammo strap is
  worn before reading its name, and the fix's load-time probe already left vanilla in place. CLAUDE.md: when vanilla
  fixes a bug, remove that fix. MINOR rather than MAJOR (the house rule for a removed sandbox option): the mod has
  never been uploaded, so no player's save or server has the option.
- **Rejected:** Keeping the fix with its probe (CLAUDE.md says not to keep fixed fixes).
- **By:** Claude (found the vanilla fix, noted the MAJOR rule), Fungusfriend (retire it, version 0.6.0)

### Death effects fix: multiplayer clients only, killed on the tick after a lethal hit

- **Date:** 2026-12-13
- **Decision:** A bug fix makes a zombie killed by a hit play its death sound and blood splatter on contact in
  multiplayer. On a client only, `DeathEffects.lua` notes each zombie hit on `OnWeaponHitCharacter` and, on the next
  tick, calls `Kill(weapon, wielder)` if the hit left it dead and not yet killed, as single player's
  `hitConsequences` does. Zombies whose damage the client doesn't apply (`isRemoteZombie`) keep vanilla's timing.
  Sandbox option `DeathEffects` ("Fix: zombie death splat on hit in multiplayer"), default on; Lua flag
  `ReishiBalm.DeathEffects.enabled`.
- **Reason:** Single player already plays the effects on contact; a multiplayer client skips `Kill` at the hit and
  kills the zombie only once its body has landed (`ZombieOnGroundState`), so only multiplayer needs the fix.
- **Rejected:** Checking every zombie on `OnZombieUpdate` (Lua for every zombie every frame, costly with hordes);
  predicting the server's damage for remote zombies (guesswork).
- **By:** Fungusfriend (the fix, multiplayer only); Claude (the hit hook and the rejected options), not yet reviewed
  by Fungusfriend

### Fluid transfer fix rounds to the exact most through a stand-in FluidUtil

- **Date:** 2026-12-13
- **Decision:** A bug fix (`client/ReishiBalm/FluidTransfer.lua`) wraps `ISFluidTransferUI:validatePanel`. During
  vanilla's call only, the global `FluidUtil` is a stand-in whose `roundTransfer` returns the exact most that can be
  poured (the source's amount, or the target's free space if less) when asked to round it, or an amount that would
  round to it or past it; smaller amounts round to 0.01 L as in vanilla. `FluidUtil` is restored even if vanilla
  errors. Sandbox option `FluidTransfer` ("Fix: fluid left over after transferring"), default on; Lua flag
  `ReishiBalm.FluidTransfer.enabled`.
- **Reason:** Vanilla's rounding leaves up to 5 ml behind when pouring all, then rounds that leftover to 0, so it
  can't be poured while the container doesn't count as empty. Swapping `FluidUtil` changes only the rounding and
  leaves the rest of vanilla's window code running as is.
- **Rejected:** A corrected copy of `validatePanel` (about 150 lines of The Indie Stone's code); recomputing the
  window's state after vanilla's call (duplicates its logic); clearing tiny leftovers automatically everywhere
  (changes saved fluid amounts and would have to run on the server).
- **By:** Claude (proposed), accepted by Fungusfriend

### Seasoning menu file and namespace renamed to EvolvedRecipeMenu

- **Date:** 2026-12-15
- **Decision:** `SeasoningMenu.lua` is now `EvolvedRecipeMenu.lua` and `SeasoningMenuVanilla.lua` is now
  `EvolvedRecipeMenuVanilla.lua`; the Lua tables are `ReishiBalm.EvolvedRecipeMenu` and
  `ReishiBalm.EvolvedRecipeMenuVanilla`, so other mods turn the fix and tweaks off with
  `ReishiBalm.EvolvedRecipeMenu.enabled` / `spicesLast` / `alphabetical` / `markPoison`, and the console lines start
  `[ReishiBalm] EvolvedRecipeMenu:`. Sandbox options and the bug fix's name ("Seasoning menu") are unchanged. No alias
  is kept for the old table name. Earlier entries use the old names. `modversion=` 0.8.1 (PATCH).
- **Reason:** The file grew from the seasoning fix into tweaks for the whole evolved recipe menu (seasonings last,
  alphabetical order, poison warning). No alias, because the mod has never been uploaded, so no other mod can rely on
  the old name.
- **Rejected:** Not recorded.
- **By:** Fungusfriend (the rename); Claude (no alias, names left unchanged), not yet reviewed by Fungusfriend

### Forge bucket tweak: walk through the Advanced Forge's bucket

- **Date:** 2026-12-18
- **Decision:** A gameplay tweak in this mod (`shared/ReishiBalm/ForgeBucket.lua`) removes the `solidtrans` flag
  from the Advanced Forge's bucket sprites (`crafted_01_39`, `crafted_01_55`) on `OnLoadedTileDefinitions`, so
  characters (and zombies) can walk through that square. Sandbox option `ForgeBucket` ("Tweak: walk through the
  Advanced Forge's bucket"), default on, read at world load rather than per call; Lua flag
  `ReishiBalm.ForgeBucket.enabled`. Shared, so the server matches. `modversion=` 0.9.0 (MINOR).
- **Reason:** The bucket looks like something that can be walked through, and it's jarring when it blocks your
  movement. Collision comes from each sprite's tile flags, not from the forge's entity script, and nothing else
  uses those two sprites. Changing the flag from Lua needs no new tiles and nothing saved, and reaches forges already
  built. The flag is per sprite and squares read it when chunks load, so the option is applied at world load.
- **Rejected:** A mod `.patch.tiles` file (for an existing sprite it only adds properties, so it can't remove
  `solidtrans`); new sprites or a replacement entity (new art, breaks or duplicates existing forges); a player-only
  version (`solidtrans` isn't per character; would mean hooking movement code); a mod of its own (it fits in
  reishi-balm).
- **By:** Fungusfriend (the tweak, in reishi-balm); Claude (the approach and rejected options, accepted by
  Fungusfriend; option read at load)

### ~~Eat cancel fix: a canceled eat takes no more than what's left~~

- **Status:** ❌ Superseded 2026-12-20 by
  [Partly eaten fix: an eat takes no more than what's left](#partly-eaten-fix-an-eat-takes-no-more-than-whats-left).
- **Date:** 2026-12-20
- **Decision:** A bug fix (`shared/ReishiBalm/EatCancel.lua`) wraps `ISEatFoodAction:serverStop`: while vanilla's
  code runs, the action's `percentage` (a share of the whole item) is lowered to what's left of the item
  (`getHungChange() / getBaseHunger()`) when it asks for more, and put back afterwards, even if vanilla errors. So
  canceling Eat > All halfway through half a can eats a quarter of the can, not all of it. Completed eats and eating
  times stay vanilla's. Shared, since the server runs `serverStop` in multiplayer. Sandbox option `EatCancel` ("Fix:
  canceled eating finishes a partly eaten item"), default on; Lua flag `ReishiBalm.EatCancel.enabled`.
  `modversion=` 0.10.0 (MINOR).
- **Reason:** Found testing Snack, Dine, Gorge (case 9, cancel mid-bite): its Gorge option, like vanilla's All,
  passes 1 to finish an item, and on cancel vanilla counts the share against the whole item, which can be all of
  what's left. Fixing it in vanilla's action covers All, Gorge, and any other caller that asks for more than is left,
  and subclasses of `ISEatFoodAction` that don't replace `serverStop`. Scaling only the canceled amount changes only
  the buggy behavior, as Reishi Balm's bug fixes do.
- **Rejected:** Fixing it in Snack, Dine, Gorge (it's vanilla's bug; that mod records it as known vanilla behavior);
  lowering `percentage` when the action is created (also shortens Eat > All on a partly eaten item, which vanilla
  times as a whole one: a gameplay change, so a tweak, not this fix); wrapping `ISEatFoodAction:eat` (a subclass that
  replaces `eat` but not `serverStop` would miss the fix).
- **By:** Fungusfriend (fix it in Reishi Balm, not in Snack, Dine, Gorge); Claude (the approach and rejected options),
  not yet reviewed by Fungusfriend

### Partly eaten fix: an eat takes no more than what's left

- **Date:** 2026-12-20
- **Decision:** The fix lowers the amount an eat asks for, not only the amount a canceled eat takes.
  `shared/ReishiBalm/PartlyEaten.lua` (was `EatCancel.lua`) wraps `ISEatFoodAction:new`: when `percentage` (a share of
  the whole item) is more than what's left (`getHungChange() / getBaseHunger()`), the action is made with what's left,
  before vanilla works out its time. So Eat > All on half a can takes as long as eating half a can, and canceled
  halfway eats a quarter of the can. The wrapper keeps vanilla's parameter names, which multiplayer uses to send the
  action to the server. The `serverStop` wrapper stays, as a safety net for an eat queued while more was left; such
  an eat keeps the time worked out when it was queued. Sandbox option renamed `PartlyEaten` ("Fix: eating all of a
  partly eaten item"), Lua flag `ReishiBalm.PartlyEaten.enabled`. Still `modversion=` 0.10.0: it replaces the
  unmerged eat cancel fix in the same pull request.
- **Reason:** A more complete fix, with more predictable behavior: the time and the amount both follow what's left.
  It also plays better with Snack, Dine, Gorge, which adjusts eating times to be more believable: its Gorge option
  passes 1 to finish an item, so it took a whole item's time on a partly eaten one.
- **Rejected:** Scaling only the canceled amount (the superseded entry), which left the eating time counting the
  whole item; working the time out again when a queued eat starts (subclasses such as Snack, Dine, Gorge's Taste set
  their own time in `new`, which that would overwrite).
- **By:** Fungusfriend (scale the selected amount); Claude (the wrappers, the queued-eat safety net, the rename, and
  the rejected option for queued eats), not yet reviewed by Fungusfriend

### Mod option tooltips fix: sliders and combo boxes in Options > Mods show their tooltips

- **Date:** 2026-12-21
- **Decision:** A bug fix (`client/ReishiBalm/ModOptionTooltips.lua`) wraps `MainOptions:addModOptionsPanel` and works
  on the finished page: each slider and combo box whose option has a tooltip shows it, for every mod that uses
  `PZAPI.ModOptions`. The combo box's `getOptionTooltip` returns the text and vanilla draws it; the slider's `render`
  shows an `ISToolTip` except over the arrows, where vanilla's Shift hint stays. Only the page's own controls change,
  not their classes. A control that has a tooltip from vanilla or another mod is left alone. The tooltips also check
  for themselves that the mouse is over their control. Sandbox option `ModOptionTooltips` ("Fix: missing tooltips in
  Options > Mods"), default on, read when a tooltip would show; Lua flag `ReishiBalm.ModOptionTooltips.enabled`. No
  mod options of its own. `modversion=` 0.11.0 (MINOR).
- **Reason:** Vanilla stores these tooltips and never shows them, so mods' help text is lost. Working on the finished
  page needs no copy of vanilla's code. Reading the sandbox option and the control's own tooltip while hovering, not
  when the page is built, means the load order of mods doesn't matter, nor whether the sandbox settings are there yet.
  The game doesn't draw a control that's scrolled out of the page, so its own code can't hide its tooltip then.
- **Rejected:** A corrected copy of `addModOptionsPanel` (The Indie Stone's code, and other mods wrap it); changing
  `ISSliderPanel` (used all over the game); setting the slider's `toolTipText` (replaces the Shift hint, and still
  shows only over the arrows); `setToolTipMap` on the combo box (fixed when the page is built, so it can't follow the
  sandbox option, and `clear()` drops it).
- **By:** Fungusfriend (the fix, wrapping the page, keeping the hint over the arrows, leaving set tooltips alone);
  Claude (`getOptionTooltip` instead of `setToolTipMap`, reading everything while hovering, the scrolled-out check, the
  option's name), not yet reviewed by Fungusfriend

### Key cancel fix: one entry puts the saved keys back

- **Date:** 2026-12-22
- **Decision:** A bug fix (`client/ReishiBalm/KeyCancel.lua`) for the game's own keys (Options > Key Bindings) and
  every mod's (Options > Mods). It wraps `MainOptions:addKeybindingPanel` and `addModOptionsPanel`, and adds one
  `GameOption` to the screen's `gameOptions`. When changes are dropped (Back, then No) or the screen opens, it puts each key bind's
  saved key back on the page, with its button's text and its Shift, Ctrl, and Alt. A mod's saved key is `option.key`;
  the game's keys, and the modifiers of both, are remembered as the page was built or last applied. Saving stays
  vanilla's. Sandbox option `KeyCancel` ("Fix: canceled key changes in Options"), default on, read when a key would be
  put back; Lua flag `ReishiBalm.KeyCancel.enabled`. `modversion=` 0.12.0 (MINOR).
- **Reason:** Found adding a Reset to defaults button to Item Stats Expanded, which works around the bug for its own
  two keys only. Vanilla adds a `GameOption` for every other control that holds a value, so adding the missing one uses
  the screen's own way of dropping changes and needs no copy of vanilla's code. The game's own keys have the same bug,
  and with mods' keys alone, a game key cleared to give its key to a mod stayed cleared after No.
- **Rejected:** Mods' keys only. One entry per key bind, named like vanilla's other entries (a mod or a later game
  version could add its own under the same name). Reading the game's saved keys from `getCore():getKey` (the tutorial
  and some mods change those for a while).
- **By:** Fungusfriend (the fix, in Reishi Balm, for every mod, and covering the game's keys); Claude (one entry for the
  screen, the modifiers, remembering the game's keys, the option's name), not yet reviewed by Fungusfriend

### Picked furniture fix: the picked one of several that look the same is placed

- **Date:** 2026-12-26
- **Decision:** A bug fix (`shared/ReishiBalm/PickedFurniture.lua` and `server/ReishiBalm/PickedFurnitureCursor.lua`)
  for all one-tile furniture: the item that was right-clicked, dragged out, or chosen with R is the one that's placed,
  and rotating a piece of furniture doesn't swap it for a carried one. The cursor remembers its item by ID, and
  `findInInventory` returns it while it's placed. If it's gone by then, nothing is placed. Furniture of several tiles is
  left to vanilla. Sandbox option `PickedFurniture` ("Fix: placing the picked furniture"), default on; Lua flag
  `ReishiBalm.PickedFurniture.enabled`. `modversion=` 0.13.0 (MINOR).
- **Reason:** Vanilla takes the first item that looks the same, whatever settings it has. Radios that look the same are
  hard to tell apart in the furniture menu, but R goes through all of them, so each one should count as unique. It was
  first built for Item Personalization's radios, but it's a vanilla bug that has nothing to do with that mod.
- **Rejected:** Keeping it in Item Personalization, for radios and TVs only; having that mod require Reishi Balm.
- **By:** Fungusfriend (treating each radio as unique, moving the fix here, covering other one-tile furniture); Claude
  (how it works, placing nothing if the item is gone, leaving out furniture of several tiles, the option's name), not
  yet reviewed by Fungusfriend

### Medical request fix: the player who asks sees that it was sent, and refused

- **Date:** 2026-12-30
- **Decision:** A bug fix (`shared/ReishiBalm/MedicalRequest.lua` and `client/ReishiBalm/MedicalRequestClient.lua`).
  The asked player's game reports when the request arrives and when it's refused, and the server passes that on to the
  player who asked, who sees "Medical check request sent to (name)" and "(name) refused the medical check" above their
  character, as the game's own halo text. The server takes who answered from the connection, and the asking player's
  game ignores answers from anyone it didn't ask. One sandbox option for both, `MedicalRequest` ("Fix: no sign that a
  medical check request was sent"), default on; Lua flag `ReishiBalm.MedicalRequest.enabled`. `modversion=` 0.14.0
  (MINOR).
- **Reason:** Vanilla gives the player who asks no feedback, so it looks like the request didn't work. Everyone on a
  server with the mod has it, so the players' games can report back through the server. Waiting for the report means that
  "sent" is only shown for a request that arrived.
- **Rejected:** Showing "sent" as soon as the request leaves, with a copy of vanilla's distance limits (the server
  doesn't confirm it); leaving refusals out as a known limit; a chat bubble (other players would see it); a message when
  a request isn't answered for a while (the window stays open and can still be accepted).
- **By:** Fungusfriend (the fix, a popup once the request has gone through, relaying refusals, both under one option);
  Claude (halo text, the arrival report, ignoring answers nobody asked for, the wording, and the option's name), not yet
  reviewed by Fungusfriend

### Stay compatible with Unofficial Project Zomboid Patch

- **Date:** 2026-12-31
- **Decision:** If Reishi Balm is released as its own mod, it's kept compatible with
  [Unofficial Project Zomboid Patch](https://github.com/Logovore/Unofficial-Project-Zomboid-Patch) (UPZP), and overlap
  with its fixes is avoided. `TESTING.md` case B2 tests both together.
- **Reason:** The mods don't currently overlap, so they should work alongside each other. Their testing methods, code
  standards, and scope differ, which is enough to keep them separate.
- **Rejected:** Contributing Reishi Balm's fixes to UPZP: it's only a few days old, with many fixes made in a
  short time, so it's too early to rely on it.
- **By:** Fungusfriend
