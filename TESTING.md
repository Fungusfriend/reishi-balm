# Testing Reishi Balm (Vanilla Fixes)

## Offline tests

```powershell
.\tests\run-tests.ps1
```

Runs every `tests\test_*.lua`. They model vanilla (the aim toggle from the build 42 bytecode, a reduced
evolved-recipe menu) and check each fix against it; the reload speed tests load the game's own
`ISReloadWeaponAction.lua` from the install. They don't prove the game calls work: that's what the in-game cases are
for.

## Setup

- Deploy: `..\pz-tools\scripts\Deploy-PzMods.ps1 reishi-balm`, then restart the game.
- Single player covers most cases. The reload speed fix also runs on the server, so it has its own multiplayer case
  (R8).
- Start the game with `-debug` to see the `[ReishiBalm] ...` lines in `console.txt` each time a fix acts.

## Aim toggle

- Options > Controls: **Toggle Left Control key to Aim** on. Aim binding at its default (Left Ctrl, alt right mouse).
- Equip a firearm or melee weapon, so aiming is visible.

"Long" means hold for about a second; "short" means a quick tap (under 0.4 s).

| # | Case | Last run |
|---|---|---|
| A1 | **Repro without the fix.** Mod off. Long right-click: the player keeps aiming after release. Long right-click again: aiming stops. | |
| A2 | **Long right-click.** Mod on. The player aims while held and stops on release. `AimToggle: undid force-aim toggle` logged. | |
| A3 | **Short right-click.** Aims while held, stops on release. No log line. | |
| A4 | **Ctrl toggles.** Tap Left Ctrl: aiming stays on. Tap again: off. No log line. | |
| A5 | **Right-click while toggled on.** Tap Ctrl (aiming on), long right-click and release: still aiming. Tap Ctrl: off. | |
| A6 | **Ctrl held.** Hold Left Ctrl for a second: aims while held, stops on release (vanilla hold behaviour). | |
| A7 | **Right-click over inventory.** Long right-click on an item in an inventory window: context menu, no aim afterwards. | |
| A8 | **Option off.** Turn the option off: right-click and Ctrl both aim only while held. No log lines. | |
| A9 | **Rebound.** Aim alt key set to a keyboard key (e.g. C): tapping it toggles. Restore the default after. | |
| A10 | **Multiplayer.** Join a server that has the mod in its mod list: cases A2 and A4 behave the same. | |

## Seasoning menu

- A pot of water (for stew or soup) and a bowl (for salad), plus a few vegetables, in the main inventory.
- Seasonings, spawned with the debug item list: 5 Salt, 3 Pepper, 4 Basil, 2 Butter.
- Poisoned items: use items the game can poison: mushrooms (foraged, or spawned with the debug item list) or food from
  an opened dented can, such as Canned Corn. To poison one, set Poison Power above 0 in the debug item editor. The
  character knows an item is poisoned only if its inventory tooltip says "Poisonous": mushrooms need the Herbalist
  recipe (the Herbalist trait gives it), canned food a Cooking level at or above the item's poison detection level
  (raise it with the debug skills panel). For "can't tell", use a character whose tooltip doesn't show it. Vanilla
  can't poison seasonings; cases marked "mods only" cover mods that can, with Poison Power set on a seasoning.
- To age items, use the debug item editor (right-click the item > Edit Item) and set Age. Basil is fresh below age 6,
  stale from 6 and rotten from 10 (DaysFresh 6, DaysTotallyRotten 10 in build 42 scripts).

| # | Case | Last run |
|---|---|---|
| S1 | **Repro without the fix.** Mod off. Right-click the pot > Stew (or Create Stew from ...): one "Salt (Spice)" entry per salt shaker. | |
| S2 | **Collapsed.** Mod on. Same menu: one entry each for Salt, Pepper, Basil, Butter. `SeasoningMenu: collapsed N duplicate option(s)` logged. | |
| S3 | **Nearest to stale.** Basil at ages 1, 2, 4, 5 (all fresh). Add Basil from the menu: the one at age 5 is used (the others keep their age). | |
| S4 | **Stages kept apart.** Set one Basil to age 7 (stale): two entries, "Basil (Fresh)" and "Basil (Stale)". Each adds a basil of that stage. | |
| S5 | **Least left on a tie.** Use some of one salt shaker (add it to a stew once). Next time, Salt adds from the partly used shaker. | |
| S6 | **Frozen.** One Butter in a freezer until frozen, one thawed, both in reach: two entries; the frozen one greyed out with vanilla's tooltip. | |
| S7 | **Containers.** Spread the salt across the main inventory, a bag and a nearby counter: still one entry; selecting it walks to / takes from the right container. | |
| S8 | **Salad and soup.** Cases S2 and S4 in the bowl's Salad menu and the pot's Soup menu. | |
| S9 | **Ingredients unchanged.** Non-seasoning food (several carrots) and the "Add random ..." entries show the same entries as with the mod off. | |
| S10 | **Multiplayer.** On a server that has the mod in its mod list, S2, S3 and S11 behave the same, and the ingredient is added. | |
| S11 | **Seasonings last.** Vegetables and seasonings in reach. Mod off: the menu mixes them. Mod on: the "Add random ..." entries first, then every vegetable entry, then every seasoning entry, each group in alphabetical order. `SeasoningMenu: reordered N submenu(s)` logged. | |
| S12 | **Seasonings last, adding works.** In S11's menu, pick a vegetable, then a seasoning: each adds the item named in its entry. | |
| S13 | **Alphabetical details.** Basil at age 7 (stale) and age 1 (fresh), with "Basil (Stale)" found first in the mod-off menu: with the mod on, "Basil (Fresh)" comes before "Basil (Stale)". Names that start with a lowercase letter (if any) sort among the others, not after them. | |
| S14 | **Same item by state.** Raw chicken (or another cookable meat), in reach: one fresh, one fresh and frozen, one cooked, one stale (debug Age past its DaysFresh), one burnt. With a stew pot: the chicken entries read Fresh Uncooked, Fresh Uncooked Frozen (greyed out), Fresh Cooked, Stale Uncooked, Burnt, in that order, whatever order they're in with the mod off. | |
| S15 | **Least left first.** Set "list each seasoning once" off. Three salt shakers: use some of two, one more than the other (add them to stews). The Salt entries are ordered least left to most left; adding from the first entry uses the emptiest shaker. | |
| S16 | **Known poison last.** Herbalist character. Two mushrooms of the same kind; eat half of one, then poison that one, so vanilla lists both (different amounts). Stew menu: the whole clean mushroom first, then the half poisoned one, marked "Poisonous". With a character without Herbalist: no mark, and the two keep vanilla's order. | |
| S17 | **Clean copy kept, warning off (mods only).** "List each seasoning once" on, "mark known poison" off. Two of the same seasoning; poison the one with less left, with Cooking high enough that its tooltip says "Poisonous". One entry, no mark; adding from it uses the clean one. With Cooking too low to tell, it uses the one with less left. | |
| S18 | **Poison warning.** Defaults, Herbalist character. Two mushrooms of the same kind and amount, one poisoned: two entries, the clean one first; the other's tooltip says "Poisonous" in the game's warning color (red by default). Freeze a poisoned mushroom: its entry is unavailable, and the tooltip shows vanilla's frozen line, then "Poisonous". A character without Herbalist: one Mushroom entry, no mark, as in vanilla. Mods only: a poisoned seasoning gets its own marked entry instead of being merged. | |
| S19 | **Skipped copies.** Defaults. Two mushrooms of the same kind and amount (or two opened cans of Canned Corn), one poisoned so the character knows; also try the poisoned one first in the inventory, then the clean one first. Either way: two entries, the clean one first, the other marked "Poisonous"; each adds its own item. Vanilla (or this tweak off) shows one. A second poisoned copy adds no third entry. | |
| S20 | **Build time.** Debug mode. Stand by a full fridge or crate (100+ ingredients) and open a soup pot's menu. The console has `[ReishiBalm] SeasoningMenu: menu built in N ms: vanilla N ms, mod N ms (...); a re-fetch would take N ms`. Note the numbers in Results; the menu should open without a noticeable pause. | |

## Reload speed

- Spawn: ALICE Belt and Suspenders, Chest Rig, Holster - Shoulder, Bullets Bandolier, Shells Bandolier, SN38 Revolver,
  JS-2000 Shotgun, M9 Pistol with a magazine, and .38 Special Rounds, 12g Rounds and 9mm rounds.
- "Errors" means the error counter in the corner of the screen (debug mode) and `ERROR` lines in `console.txt`.
- With `-debug`, startup logs `ReloadSpeed: vanilla setReloadSpeed has the ammo strap bug; using the fixed copy`.

| # | Case | Last run |
|---|---|---|
| R1 | **Repro without the fix.** Mod off. Wear the ALICE Belt and Suspenders, no bandolier. Reload the SN38 Revolver with R: an error at the start, then the counter climbs until the reload ends. | |
| R2 | **Revolver.** Mod on, same setup: the revolver reloads, no errors. Startup log line shown. | |
| R3 | **Shotgun.** Same with the JS-2000 Shotgun and 12g Rounds: reloads, no errors. | |
| R4 | **Other holders.** R2 and R3 with the Chest Rig, then the Holster - Shoulder, in place of the ALICE belt. | |
| R5 | **Bandolier still counts.** ALICE belt plus Bullets Bandolier: the revolver reloads visibly faster than in R2. Shells Bandolier: the shotgun does. | |
| R6 | **Magazines unchanged.** ALICE belt, M9 Pistol: swapping magazines is faster than without the belt, as in vanilla. No errors. | |
| R7 | **Rack and unload.** ALICE belt, no bandolier, revolver in hand: unload it (context menu) and rack it. No errors. | |
| R8 | **Multiplayer.** On a dedicated server with the mod in its mod list: R2 and R3, and the rounds end up in the gun (check the ammo count after reloading and after relogging). No errors in the client's `console.txt` or the server's `server-console.txt`. | |

## Sandbox options

- Each case changes one option and restarts: "Apply Changes" in the debug menu doesn't reliably apply sandbox changes
  (pz-tools' PZ-NOTES.md, gotchas). Single player: set them when creating the game, or edit the save's sandbox
  settings and reload. Multiplayer: the `ReishiBalm` block of `servertest_SandboxVars.lua`, server restarted.

| # | Case | Last run |
|---|---|---|
| O1 | **Page.** New game > Sandbox: a "Reishi Balm" page with six options, all ticked: "Fix: right-click aiming with Toggle to Aim", "Fix: list each seasoning once", "Tweak: list seasonings after other ingredients", "Tweak: list ingredients alphabetically", "Tweak: mark known poison in the recipe menu", "Fix: revolver and shotgun reload error". Each shows its tooltip on hover. | |
| O2 | **Aim toggle off.** Untick the aim toggle option: right-click held for 1 s and released leaves the character aiming (vanilla, as in A1). | |
| O3 | **Seasoning fix off.** Untick "list each seasoning once": one "Salt (Spice)" entry per shaker, next to each other, and all seasoning entries still come after the vegetables. | |
| O4 | **Seasonings last off.** Untick that tweak only: one entry per seasoning, in one alphabetical list with the vegetables. | |
| O8 | **Alphabetical off.** Untick that tweak only: vegetables first, then seasonings, each group in the same order as with the mod off. Then untick seasonings last too: the same order as with the mod off, but each seasoning listed once. | |
| O9 | **Poison warning off.** Untick "mark known poison" only: S18's mushrooms show one entry with no mark, as in vanilla. | |
| O5 | **Reload fix off.** Untick the reload option: R1's errors come back with the mod on. | |
| O6 | **Existing save.** A save made without the mod: add the mod, load it. Every fix and tweak acts (A2, S2, S11, R2), and the save's sandbox settings show the page with all six ticked. | |
| O7 | **Multiplayer.** `SeasoningsLast = false` in the server's `servertest_SandboxVars.lua`: a client sees each seasoning once, mixed with the vegetables. Set it back to `true`: seasonings last again. | |

## All

| # | Case | Last run |
|---|---|---|
| B1 | **No errors.** Search `console.txt` for `ReishiBalm`, `ERROR` and `tried to call nil`. No `isn't available in this build`, `fix not applied` or `has changed` line. | |

## Results

| Build | Date | Pass / fail | Notes |
|---|---|---|---|
| | | | |
