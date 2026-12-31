# Testing Reishi Balm (Vanilla Fixes)

## Offline tests

```powershell
.\tests\run-tests.ps1
```

Needs LuaJIT. The tests that load the game's own Lua find the install through pz-tools, or `-GameDir`; without it, they
use a model of the game's code or are skipped.

Runs every `tests\test_*.lua`. They model vanilla (the aim toggle and the hit and death code from the build 42
bytecode, a reduced evolved-recipe menu) and check each fix against it; the fluid transfer tests load the game's own
`ISFluidTransferUI.lua` and `ISFluidTransferAction.lua` from the install; the forge bucket tests check the sprite
flags against a stub sprite manager; the partly eaten tests load the game's own `ISEatFoodAction.lua` with a model of
`IsoGameCharacter.Eat`; the mod option tooltip tests build and draw the game's own Options > Mods page, on a model of
the Java side of the UI; the key cancel tests use the game's own options screen and key dialogs; the picked furniture
tests use the game's own furniture cursor and placing action; the medical request tests use the game's own menu
and window handlers, on a model of the server and two clients. They don't prove
the game calls work: that's what the in-game cases are for.

## Setup

- Deploy: `..\pz-tools\scripts\Deploy-PzMods.ps1 reishi-balm`, then restart the game.
- Single player covers most cases. The death effects and medical request fixes act only in multiplayer, so their cases
  are on a dedicated server (pz-tools' `docs\MP-TEST-SETUP.md`, and `docs\MP-TWO-CLIENTS.md` for D6 and M1 to M9).
- Start the game with `-debug` to see the `[ReishiBalm] ...` lines in `console.txt` each time a fix acts.

## Reproduce the bug first

Every bug fix has a case that shows the bug in vanilla, before the cases that test the fix. Without it, a pass can mean
that the setup never triggered the bug, or that the game has fixed it.

- **Cover each bug.** If a fix covers several bugs, or one that shows in several ways, each gets its own step or case.
- **Write it as the first case of the fix's section,** named "Repro without the fix", with the exact steps and what
  vanilla does wrong. The fix's own case repeats those steps, so that only the fix differs.
- **Turn off only that fix,** with its sandbox option (restart after changing it). Turn the whole mod off if the bug
  shows in the main menu, where sandbox options don't apply, or if another fix or tweak hides it.
- **Run it on the same build and setup as the fix's cases,** before them, and record its result too. For a repro case,
  "pass" means that the bug showed.
- **If the bug doesn't show,** the fix's cases prove nothing. Check the setup first. If vanilla has fixed the bug, the
  fix is retired (`DECISIONS.md`).
- **After a game update,** run the repro cases again first.
- **Offline tests** do the same where they can: show the bug on the game's own code or a model of it, then the fix.

A tweak has no bug to reproduce. Its first case shows what vanilla does instead.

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
| S2 | **Collapsed.** Mod on. Same menu: one entry each for Salt, Pepper, Basil, Butter. `EvolvedRecipeMenu: collapsed N duplicate option(s)` logged. | |
| S3 | **Nearest to stale.** Basil at ages 1, 2, 4, 5 (all fresh). Add Basil from the menu: the one at age 5 is used (the others keep their age). | |
| S4 | **Stages kept apart.** Set one Basil to age 7 (stale): two entries, "Basil (Fresh)" and "Basil (Stale)". Each adds a basil of that stage. | |
| S5 | **Least left on a tie.** Use some of one salt shaker (add it to a stew once). Next time, Salt adds from the partly used shaker. | |
| S6 | **Frozen.** One Butter in a freezer until frozen, one thawed, both in reach: two entries; the frozen one greyed out with vanilla's tooltip. | |
| S7 | **Containers.** Spread the salt across the main inventory, a bag, and a nearby counter: still one entry; selecting it walks to / takes from the right container. | |
| S8 | **Salad and soup.** Cases S2 and S4 in the bowl's Salad menu and the pot's Soup menu. | |
| S9 | **Ingredients unchanged.** Non-seasoning food (several carrots) and the "Add random ..." entries show the same entries as with the mod off. | |
| S10 | **Multiplayer.** On a server that has the mod in its mod list, S2, S3, and S11 behave the same, and the ingredient is added. | |
| S11 | **Seasonings last.** Vegetables and seasonings in reach. Mod off: the menu mixes them. Mod on: the "Add random ..." entries first, then every vegetable entry, then every seasoning entry, each group in alphabetical order. `EvolvedRecipeMenu: reordered N submenu(s)` logged. | |
| S12 | **Seasonings last, adding works.** In S11's menu, pick a vegetable, then a seasoning: each adds the item named in its entry. | |
| S13 | **Alphabetical details.** Basil at age 7 (stale) and age 1 (fresh), with "Basil (Stale)" found first in the mod-off menu: with the mod on, "Basil (Fresh)" comes before "Basil (Stale)". Names that start with a lowercase letter (if any) sort among the others, not after them. | |
| S14 | **Same item by state.** Raw chicken (or another cookable meat), in reach: one fresh, one fresh and frozen, one cooked, one stale (debug Age past its DaysFresh), one burnt. With a stew pot: the chicken entries read Fresh Uncooked, Fresh Uncooked Frozen (greyed out), Fresh Cooked, Stale Uncooked, Burnt, in that order, whatever order they're in with the mod off. | |
| S15 | **Least left first.** Set "list each seasoning once" off. Three salt shakers: use some of two, one more than the other (add them to stews). The Salt entries are ordered least left to most left; adding from the first entry uses the emptiest shaker. | |
| S16 | **Known poison last.** Herbalist character. Two mushrooms of the same kind; eat half of one, then poison that one, so vanilla lists both (different amounts). Stew menu: the whole clean mushroom first, then the half poisoned one, marked "Poisonous". With a character without Herbalist: no mark, and the two keep vanilla's order. | |
| S17 | **Clean copy kept, warning off (mods only).** "List each seasoning once" on, "mark known poison" off. Two of the same seasoning; poison the one with less left, with Cooking high enough that its tooltip says "Poisonous". One entry, no mark; adding from it uses the clean one. With Cooking too low to tell, it uses the one with less left. | |
| S18 | **Poison warning.** Defaults, Herbalist character. Two mushrooms of the same kind and amount, one poisoned: two entries, the clean one first; the other's tooltip says "Poisonous" in the game's warning color (red by default). Freeze a poisoned mushroom: its entry is unavailable, and the tooltip shows vanilla's frozen line, then "Poisonous". A character without Herbalist: one Mushroom entry, no mark, as in vanilla. Mods only: a poisoned seasoning gets its own marked entry instead of being merged. | |
| S19 | **Skipped copies.** Defaults. Two mushrooms of the same kind and amount (or two opened cans of Canned Corn), one poisoned so the character knows; also try the poisoned one first in the inventory, then the clean one first. Either way: two entries, the clean one first, the other marked "Poisonous"; each adds its own item. Vanilla (or this tweak off) shows one. A second poisoned copy adds no third entry. | |
| S20 | **Build time.** Debug mode. Stand by a full fridge or crate (100+ ingredients) and open a soup pot's menu. The console has `[ReishiBalm] EvolvedRecipeMenu: menu built in N ms: vanilla N ms, mod N ms (...); a re-fetch would take N ms`. Note the numbers in Results; the menu should open without a noticeable pause. | |

## Death effects

- A dedicated server with the mod in its mod list, joined by one client (two for D6). To see the `DeathEffects`
  log line, start the client with `-debug` on an admin account: a `-debug` client can't join as an ordinary player
  (pz-tools' PZ-NOTES.md, gotchas).
- God mode (`/godmode -true`) keeps the zombies from interrupting; it only protects the player.
- Sound Volume above 50%, so quiet sounds aren't missed (PZ-NOTES.md, gotchas).
- Weapons: a blunt weapon (Baseball Bat), a blade (Machete), a knife (Hunting Knife), and a firearm with ammo.
- "On contact" means the death sound and the blood on the floor come when the weapon connects; "on landing" means
  they come after the body has fallen and stopped.

| # | Case | Last run |
|---|---|---|
| D1 | **Repro without the fix.** Option off (O10). Kill a zombie with the Baseball Bat: the death sound and blood splatter come on landing. | |
| D2 | **Blunt.** Option on. Kill a zombie with the Baseball Bat: the death sound and blood come on contact, once. The client's `console.txt` has `DeathEffects: played death effects on hit` (debug). | |
| D3 | **Other weapons.** D2 with the Machete, the Hunting Knife, the firearm, and a stomp on a knocked-down zombie: each on contact, with no second death sound or second splat on landing. | |
| D4 | **Not lethal.** Hit a zombie without killing it (shove it, or one light hit): no death sound, no log line; it gets up as usual. Then kill it: D2. | |
| D5 | **Body and loot.** After D2 and D3: each body lies where it fell, can be looted, and has its usual items. The kill counter (character info) goes up by one per zombie. | |
| D6 | **Two players.** Two clients near the same zombies. Each kills a few: no doubled death sound or splatter on either screen, and no errors. A zombie the other client's game controls may keep vanilla's timing (a known limit). | |
| D7 | **Single player unchanged.** Single player, option on: kills play on contact as in vanilla, with no `DeathEffects` log line. | |
| D8 | **Admin-spawned zombies.** Multiplayer, admin, option on. Type `/createhorde 5` in chat (they appear within 10 tiles) and kill them: each as in D2, on contact, once. Then right-click the ground, Tools > Horde Manager: spawn a few with Knocked Down ticked, then a few with Fake Dead ticked, and kill them (hits and stomps): each on contact, once, with no second sound or splat. Then spawn one with Invulnerable ticked and hit it until it would die: it doesn't die, with no death sound, no splat, and no `DeathEffects` log line. Remove Zombies in the Horde Manager: no errors. | |

## Fluid transfer

- Two empty Water Bottles in the main inventory. Fill one with water (or any fluid) and hold it in the primary hand.
- Set the held bottle's amount from the debug Lua console:
  `getPlayer():getPrimaryHandItem():getFluidContainer():adjustAmount(0.333)` (liters; 0.333 = 333 ml). The bottle's
  tooltip shows the amount.
- "The window": right-click the held bottle > Fluid > Transfer Liquid,
  with the held bottle on the left and the empty bottle on the right, slider at the right end (the default).

| # | Case | Last run |
|---|---|---|
| F1 | **Repro without the fix.** Mod off. Bottle at 333 ml: the window says Max Pour: 330 ml. Pour: 3 ml stays in the bottle (tooltip). Open the window again with another empty target: Max Pour: 0 ml, Pour button disabled. | |
| F2 | **Transfer all.** Mod on. Bottle at 333 ml: Max Pour: 333 ml. Pour: the held bottle is empty (no fluid in its tooltip, no Empty option), the other has 333 ml. | |
| F3 | **Leftover.** Mod on. Bottle at 3 ml (`adjustAmount(0.003)`, or the bottle left over from F1): Max Pour: 3 ml, Pour enabled; after it the bottle is empty. | |
| F4 | **Under 0.5 ml.** Mod on. `adjustAmount(0.0004)`: the window shows 0 ml but Pour is enabled; after it the bottle is empty. | |
| F5 | **Target nearly full.** Mod on. Target bottle filled, then emptied a little (drink from it once); source full: Max Pour is the target's free space; after the transfer the target is full and the rest stays in the source. | |
| F6 | **Part of it.** Mod on. Bottle at 333 ml, slider at half: Pouring: 170 ml, as with the mod off. | |
| F7 | **World container.** Mod on. F2 with a rain collector barrel (or another world fluid container) as the target, and again as the source with a bottle as the target. | |
| F8 | **Multiplayer.** On a server with the mod in its mod list: F2 and F3; relog, and the held bottle is still empty. | |

## Forge bucket

- Build two Advanced Forges, one facing east and one facing south (rotate while placing). The debug menu's build
  cheat, or the recipe's materials spawned from the debug item list, saves time. Leave room to walk all around each.
- Turn god mode off for the zombie case (G4); it doesn't matter for the others.

| # | Case | Last run |
|---|---|---|
| G1 | **Repro without the tweak.** Option off. Walk into the bucket square of each forge: blocked, like the rest of the forge. | |
| G2 | **Walk through.** Option on. Walk through the bucket square of each forge, both ways and diagonally past the anvil: the character passes; every other forge square still blocks. With `-debug`, `console.txt` has `ForgeBucket: walkable: changed 2 sprite(s)` once per world load. | |
| G3 | **Click to walk.** Click a spot on the far side of the bucket, so the shortest way is through it: the character walks through the bucket square instead of around the forge. | |
| G4 | **Zombies.** Stand behind the bucket with a zombie on the other side: it walks through the bucket square, as characters do. | |
| G5 | **Existing forge.** A save with a forge built without the mod: add the mod, load: G2 works on that forge. Remove the mod, load: blocked again (G1). | |
| G6 | **Looks.** Walk through slowly from each side: note in Results how the character draws against the bucket (in front, behind, clipping). | |
| G7 | **Forge works.** Use the forge for a recipe (light it, smith something): the same as with the option off. Pick up / disassemble it: no errors, and the bucket comes back as in vanilla. | |
| G8 | **Multiplayer.** On a server with the mod in its mod list: G2 and G4. | |

## Partly eaten

- Jar of Potatoes (Open) (`Base.CannedPotato_Open`, 48 hunger), spawned with the debug item list, a few of them. The
  character must be able to eat (not "Stuffed"). No spoon or fork anywhere in the inventory: a utensil shortens eats
  of 30 hunger or more, which hides the time difference.
- "Half a jar": Eat > 1/2 on a fresh jar, and let it finish. 24 hunger is left.
- Hunger left in a jar, from the debug Lua console:
  `getPlayer():getInventory():getFirstTypeRecurse("Base.CannedPotato_Open"):getHungChange()` (-0.24 = 24 hunger), or
  the jar's tooltip. A jar that's finished turns into an Empty Jar.
- Times: a full jar takes two eating loops, half a jar one (24 hunger is under vanilla's 30-hunger step). Time each
  eat from the click to the end of the bar, or compare the bars side by side; "half as long" means clearly shorter.
- "Cancel at half": press Esc when the progress bar is about halfway. Expect about half of what was left to be eaten;
  anything between a quarter and three quarters of it passes, as long as the jar isn't finished.

| # | Case | Last run |
|---|---|---|
| P1 | **Repro without the fix.** Option off (O13). Eat > All on a full jar, and on half a jar: both take as long. Half a jar, Eat > All, cancel at half: the jar is gone, an Empty Jar in its place. | |
| P2 | **Time.** Option on. Eat > All on half a jar takes about half as long as on a full jar. With `-debug`, `console.txt` has `PartlyEaten: eat of Base.CannedPotato_Open: percentage 1.000 lowered to 0.500, what's left`. | |
| P3 | **Cancel.** Option on. Half a jar, Eat > All, cancel at half: the jar stays, with about 12 hunger left (6 to 18). | |
| P4 | **Full jar unchanged.** Option on. Eat > All on a full jar takes as long as with the option off; cancel it at three quarters: about 12 hunger left. No `PartlyEaten` log line. | |
| P5 | **Finishing.** Option on. Half a jar, Eat > All, let it finish: the jar is finished (Empty Jar). Cancel another one just before the bar fills (over 95%): finished too, as in vanilla. | |
| P6 | **1/4 unchanged.** Option on. Half a jar, Eat > 1/4: as long as with the option off; cancel at half: about 6 hunger eaten (18 left). No log line. | |
| P7 | **Queued.** Option on. A full jar: Eat > 1/2, and while it runs, Eat > All on the same jar, so it's queued. Cancel the All at half: about half of the 24 left is eaten, and the jar stays. `console.txt` has `PartlyEaten: canceled eat of Base.CannedPotato_Open: percentage 1.000 lowered to 0.500`. The All takes a full jar's time (a known limit). | |
| P8 | **Open and eat.** Option on. An unopened Jar of Potatoes, Open and Eat > 1/2. In multiplayer (dedicated server): the jar is opened and half is eaten (24 hunger left). In single player: the jar is opened, but nothing is eaten (48 left), a vanilla bug: `RecipeCodeOnCreate.openAndEat` divides 50 by 100 as whole numbers, which gives 0 (build 27379912). Both are the same with the option off. No `PartlyEaten` log line. With Unofficial Project Zomboid Patch, single player eats half too ([B2](#case-b2-with-unofficial-project-zomboid-patch)). | |
| P9 | **Multiplayer.** Dedicated server with the mod in its mod list. P2, P3, and P4 on a client; then relog: the jar from P3 still has its 12 or so hunger. The server's `console.txt` has the `PartlyEaten` lines (server started with `-Ddebug`). | |
| P10 | **Snack, Dine, Gorge.** Both mods in the mod list, Snack, Dine, Gorge after Reishi Balm or before it. Half a jar, its Gorge option: takes about half as long as Gorge on a full jar; cancel at half: the jar stays, about half of what was left eaten. Taste still takes its long time and a token bite. In multiplayer too. | |

## Mod option tooltips

- Other mods, enabled together with Reishi Balm:
  - Sip, Gulp, Chug: sliders with tooltips.
  - Smarter Storage (Workshop 3290232938), its joypad button option, or P4TidyUpMeister (2769706949), its debug output
    option: a combo box with a tooltip.
  - Snack, Dine, Gorge: sliders without tooltips.
- "The page" is Options > Mods. In the main menu, the mods must be enabled on the Mods screen; in a game, in the
  save's or server's mod list.
- Compare with the tooltip of a tick box on the same page (Smarter Storage has some).

| # | Case | Last run |
|---|---|---|
| T1 | **Repro without the fix.** Reishi Balm off, main menu. On the page, hover a Sip, Gulp, Chug slider's bar and the combo box: no tooltip. Over the slider's arrows: 'Hold "Shift" key to increase step size.' | |
| T2 | **Slider, main menu.** Reishi Balm on. Hover the slider's bar: its mod's tooltip, by the mouse, looking like a tick box's. It follows the mouse along the slider. With `-debug`, `console.txt` has `ModOptionTooltips: N slider(s) and combo box(es) given their tooltip`. | |
| T3 | **Arrows.** Move slowly from the left arrow over the bar to the right arrow and back: vanilla's Shift hint over the arrows, the mod's tooltip over the rest, never both at once. | |
| T4 | **Combo box, main menu.** Hover the closed combo box: its mod's tooltip. Click it: the tooltip goes away while the list is open. Pick another entry: the tooltip shows again. | |
| T5 | **Mouse leaves.** From a slider, then from the combo box, move the mouse off quickly in each direction: the tooltip disappears. | |
| T6 | **Scrolling.** Tooltip up on a slider, then on the combo box: scroll the page with the mouse wheel, without moving the mouse, a step and then far enough that the control leaves the page. The tooltip disappears each time (another control's may show if it's now under the mouse). Also with the control right at the top or bottom edge of the page, scrolled out in one step. | |
| T7 | **Closing.** Tooltip up on a slider, then on the combo box: press Esc to close the screen. The tooltip goes with it. Open the screen again: it works as before. | |
| T8 | **In a game.** Load a game with the same mods: T2 to T7 from the pause menu's options. Quit to the main menu: T2 and T4 again. | |
| T9 | **Controls still work.** Drag a slider, click its arrows (with Shift too), pick a combo box entry, Apply, reopen: the values are kept, as with the mod off. | |
| T10 | **Unchanged.** Snack, Dine, Gorge's sliders show no tooltip over the bar, and the Shift hint over the arrows. Tick boxes and buttons on the page show theirs as before. The other option pages (Display, Audio, and so on) look and behave as with the mod off. | |
| T11 | **Multiplayer.** On a server with the mods in its mod list: T2 and T4 on a client, in the game. | |

## Key cancel

- Other mods, enabled together with Reishi Balm:
  - Clothing Actions (Workshop 2786689104): a key bind, default Z.
  - Hand Crank Flashlights (2897115343): a key bind with no key by default.
  - Item Stats Expanded: two key binds and a Reset to defaults button. Before 0.2.2, use only the button: its keys
    can't be changed by pressing one (a key bind named with a translation key throws an error, see CLAUDE.md).
- "The page" is Options > Mods in K1 to K11, Options > Key Bindings in K12 to K16. "Leave with No" is Back, then No to
  "Options were changed. Apply the changes?".
- With `-debug`, `console.txt` has `KeyCancel: watching N key bind(s) on Key Bindings` and `... on Mods` when the screen
  is built, and `KeyCancel: <name>: key A put back to B` each time a key is put back.

| # | Case | Last run |
|---|---|---|
| K1 | **Repro without the fix.** Reishi Balm off, main menu. Change Clothing Actions' key to K, leave with No, open Options again: the page still shows K. Change another option and Apply, restart the game: K was saved. Set it back to Z and Apply. | |
| K2 | **No, main menu.** Reishi Balm on. Change the key to K, leave with No, open Options again: Z. Change another option and Apply, restart the game: still Z. | |
| K3 | **Apply, Accept, and Yes.** Change the key to K and Apply: K on the page, and after a restart. Then the same with Accept, and with Back and Yes, each with another key. | |
| K4 | **No after Apply.** Change the key to K and Apply, then to J and leave with No: K. | |
| K5 | **No key.** Set a key for Hand Crank Flashlights, leave with No, open Options again: no key. Set one and Apply. Then Assign No Key in the key dialog and leave with No: the applied key. | |
| K6 | **Ctrl.** Change the key to Ctrl+K, leave with No: Z, without Ctrl. | |
| K7 | **In a game.** Load a game with the same mods: K2 to K5 from the pause menu's options, and the key does what the page says in the game. Also change the key, then close the menu with Esc without Back, and open Options again: the saved key. | |
| K8 | **Item Stats Expanded.** With the game closed, save other keys for it: in the profile's `Lua\ModOptions.ini`, set the lines `keybind\|ItemStatsExpanded\|ShowKey\|37` (K) and `keybind\|ItemStatsExpanded\|HideBonusKey\|36` (J). Start the game: the page shows K and J. Press its Reset to defaults, leave with No, open Options again: K and J, and Clothing Actions' saved key. Press it again and Apply: Left Shift and Left Alt. | |
| K9 | **Together with the tooltips.** T2 and T4 still pass on the same page. | |
| K10 | **Unchanged.** The page's other controls behave as with the mod off. | |
| K11 | **Multiplayer.** On a server with the mods in its mod list: K2 and K3 on a client, in the game. | |
| K12 | **Repro without the fix, game's keys.** Reishi Balm off, main menu. Change Sneak to a key nothing uses, leave with No, open Options again: the page still shows the changed key. Change another option and Apply, restart the game: it was saved. Set it back and Apply. | |
| K13 | **No, game's keys.** Reishi Balm on. Change Sneak to a key nothing uses, and Aim to Ctrl and another, leave with No, open Options again: both saved keys, and the text of the tick box under Aim names the saved key. Change another option and Apply, restart the game: still the saved keys. | |
| K14 | **Apply, game's keys.** Change Sneak and Apply: the new key on the page, in the game, and after a restart. Change it again and leave with No: the applied key. Then the same with Accept, and with Back and Yes. Set it back. | |
| K15 | **A key that's taken.** Change Clothing Actions' key to the one Sneak has, and choose Assign No Key in the "already assigned" dialog: Sneak has no key. Leave with No, open Options again: both have their saved keys. In a game, both do what they did before. | |
| K16 | **In a game, game's keys.** K13 and K14 from the pause menu's options. The other controls on the page behave as with the mod off. | |

## Picked furniture

- Three `Base.HamRadio1`, called A, B, and C here: put each on the floor as furniture, set another channel and volume on
  each, and pick them up in the order A, B, C. Check which is which with Device Options.
- "Place" means right-click > Install furniture, then click a square. In place mode, R is the Rotate Building key.
- With `-debug`, `console.txt` has `PickedFurniture: <type> is gone, nothing placed` if a picked item is missing.

| # | Case | Last run |
|---|---|---|
| U1 | **Repro without the fix.** Option off (O16). Place C: A is placed. | |
| U13 | **Repro without the fix, rotating.** Option off (O16). A, B, and C all picked up facing the same way. Install one of them, facing that way too, and note its channel (vanilla places A, whichever one you pick). Rotate it once: it now has the channel of one that you carried, and the one you installed is in the inventory. | |
| U14 | **Repro without the fix, R.** Option off (O16). U4's steps: with no press of R, one press, and two, A is placed each time. In between, pick it up, then drop all three and pick them up in the order A, B, C again: vanilla places the first one in the inventory. The cursor also loses the choice when the mouse gets to another square, but that can't be seen with radios that look the same. | |
| U2 | **Right-click.** Option on. Place B, moving the mouse over several squares first. B is placed: its Device Options show its channel and volume. Pick it up, and do the same with A and C. | |
| U3 | **Drag.** Drag C out of the inventory window onto the ground and click a square: C is placed. | |
| U4 | **R.** Open the furniture menu's place mode with only the three radios. Move over a few squares, click: note which one is placed, and pick it up. Again, but press R once before moving: another one is placed. Press R twice: the third one. | |
| U5 | **Rotating.** B placed as furniture, A and C carried. Rotate B: it still has its own channel and volume, and A and C are still in the inventory. | |
| U6 | **Lamps.** Two of the same table or floor lamp, one with a colored bulb. Place that one: it's the one with the colored bulb. | |
| U7 | **Mannequins.** Two of the same kind in different clothes. Place each one: it wears its own clothes. | |
| U8 | **Next one.** Two of the same chair. Place one, and click another square without leaving place mode: the second one is placed. | |
| U9 | **Gone before it's placed.** Place B on a square some steps away, and drop B from the inventory on the way: the action stops or nothing is placed, and A and C stay in the inventory. No error in `console.txt`. | |
| U10 | **Unchanged.** Furniture of several tiles (a bed or a couch), a crate, a curtain, and a window: placing, rotating, and picking up work as with the mod off. | |
| U11 | **Multiplayer.** Dedicated server with the mod in its mod list. U2, U4, and U5 on a client; then relog: each radio still has its own channel and volume. | |
| U12 | **Item Personalization.** Both mods on. Name the radios `A`, `B`, and `C`, and mark each: U2 and U5, and each radio picked up has its own name and marking. | |

## Medical request

- A dedicated server with the mod in its mod list, joined by two clients, A and B, standing next to each other. Neither
  character is Hemophobic: vanilla gives those no Medical Check option.
- "Ask" means that A right-clicks B and picks Medical Check.
- "Sent" is the text "Medical check request sent to (B's name)" above A's character, and "refused" is "(B's name) refused
  the medical check", in the game's bad-highlight color (red by default).

| # | Case | Last run |
|---|---|---|
| M1 | **Repro without the fix.** Option off (O17). Ask: B gets the window to accept, and A sees nothing. B refuses: A still sees nothing. | |
| M2 | **Sent.** Option on. Ask: B gets the window, and A sees "sent" at about the same time. B sees no text. | |
| M3 | **Refused.** Ask, and B clicks No: A sees "refused". B sees no text. | |
| M4 | **Accepted.** Ask, and B clicks Yes: A does the check and the health window opens, as with the option off, with no "refused". | |
| M5 | **Too far.** A opens the menu on B, B walks several tiles away, and A then picks Medical Check: A may walk to B, but B gets no window, and A sees no text. | |
| M6 | **Late refusal.** Ask, then A walks out of B's sight, and B clicks No: A sees "refused". | |
| M7 | **Asked again.** Ask, B refuses, ask again: "sent" shows again, and B can accept. | |
| M8 | **Vehicle.** Both in the same car: M2 and M3. | |
| M9 | **Disguise.** On a server that hides disguised names, B covers their face: M2 and M3 show the name that the health window's title shows, not B's real one. | |

## Sandbox options

- Each case changes one option and restarts: "Apply Changes" in the debug menu doesn't reliably apply sandbox changes
  (pz-tools' PZ-NOTES.md, gotchas). Single player: set them when creating the game, or edit the save's sandbox
  settings and reload. Multiplayer: the `ReishiBalm` block of `servertest_SandboxVars.lua`, server restarted.

| # | Case | Last run |
|---|---|---|
| O1 | **Page.** New game > Sandbox: a "Reishi Balm" page with thirteen options, all ticked: "Fix: right-click aiming with Toggle to Aim", "Fix: list each seasoning once", "Tweak: list seasonings after other ingredients", "Tweak: list ingredients alphabetically", "Tweak: mark known poison in the recipe menu", "Fix: zombie death splat on hit in multiplayer", "Fix: fluid left over after transferring", "Tweak: walk through the Advanced Forge's bucket", "Fix: eating all of a partly eaten item", "Fix: missing tooltips in Options > Mods", "Fix: canceled key changes in Options", "Fix: placing the picked furniture", "Fix: no sign that a medical check request was sent". Each shows its tooltip on hover. | |
| O2 | **Aim toggle off.** Untick the aim toggle option: right-click held for 1 s and released leaves the character aiming (vanilla, as in A1). | |
| O3 | **Seasoning fix off.** Untick "list each seasoning once": one "Salt (Spice)" entry per shaker, next to each other, and all seasoning entries still come after the vegetables. | |
| O4 | **Seasonings last off.** Untick that tweak only: one entry per seasoning, in one alphabetical list with the vegetables. | |
| O8 | **Alphabetical off.** Untick that tweak only: vegetables first, then seasonings, each group in the same order as with the mod off. Then untick seasonings last too: the same order as with the mod off, but each seasoning listed once. | |
| O9 | **Poison warning off.** Untick "mark known poison" only: S18's mushrooms show one entry with no mark, as in vanilla. | |
| O6 | **Existing save.** A save made without the mod: add the mod, load it. Every fix and tweak acts (A2, S2, S11, F2, G2, P2, T8, K7, K16, U2), and the save's sandbox settings show the page with all thirteen ticked. | |
| O7 | **Multiplayer.** `SeasoningsLast = false` in the server's `servertest_SandboxVars.lua`: a client sees each seasoning once, mixed with the vegetables. Set it back to `true`: seasonings last again. | |
| O10 | **Death effects off.** `DeathEffects = false` in the server's `servertest_SandboxVars.lua`: kills on a client play on landing, as in D1. Set it back to `true`: on contact again (D2). | |
| O11 | **Fluid transfer fix off.** Untick "fluid left over after transferring": F1's 330 ml and 3 ml leftover come back with the mod on. | |
| O12 | **Forge bucket off, then on, one session.** Load a save with the option on (G2), quit to the main menu, load another save with it off without restarting the game: the bucket blocks (G1). Back to the first save: walkable again. | |
| O13 | **Partly eaten fix off.** Untick "eating all of a partly eaten item": P2's eat takes a full jar's time, and P3's eats the whole jar, as in P1. | |
| O14 | **Mod option tooltips off.** Untick "missing tooltips in Options > Mods" and load the save: in the game, the slider and the combo box show no tooltip (T1), and the Shift hint still shows. Quit to the main menu: both show theirs again (T2, T4). | |
| O15 | **Key cancel off.** Untick "canceled key changes in Options" and load the save: in the game, K1's and K12's changed keys stay on the page after No. Quit to the main menu: K2 and K13 pass again. | |
| O16 | **Picked furniture off.** Untick "placing the picked furniture": placing C places A, as in U1. | |
| O17 | **Medical request off.** `MedicalRequest = false` in the server's `servertest_SandboxVars.lua`: asking for a medical check and refusing it show no text, as in M1. Set it back to `true`: M2 and M3. | |

## All

| # | Case | Last run |
|---|---|---|
| B1 | **No errors.** Search `console.txt` for `ReishiBalm`, `ERROR`, and `tried to call nil`. No `isn't available in this build` line. | |
| B2 | [With Unofficial Project Zomboid Patch](#case-b2-with-unofficial-project-zomboid-patch) | |

### Case B2: With Unofficial Project Zomboid Patch

Both mods work together, in either load order. The one game function both change is `ISEatFoodAction:new` (Reishi Balm's
partly eaten fix, and UPZP's Open and Eat fix). They also change different parts of the mod options and the cooking
menus. Compared by reading the code of UPZP 0.3.7: compare again when it updates.

**Setup:**

- [Unofficial Project Zomboid Patch](https://steamcommunity.com/sharedfiles/filedetails/?id=3865878566) (UPZP, mod id
  `UnofficialProjectZomboidPatch`), in a dev profile with a new save. Both mods' sandbox options at their defaults.
- The setups of [Partly eaten](#partly-eaten), [Seasoning menu](#seasoning-menu), and [Key cancel](#key-cancel), plus
  an unopened Jar of Potatoes.
- Single player, started with `-debug`. Load order: UPZP first, then Reishi Balm.

1. Open and Eat > 1/2 on the unopened jar, and let it finish: half is eaten (24 hunger left).
2. Eat > All on that half jar, and cancel at half: the jar stays, with about 12 hunger left (6 to 18), as in P3.
3. Open the pot's Stew menu, and add a vegetable, then a seasoning: one entry per seasoning, seasonings last, and each
   adds the item named in its entry, as in S2 and S12.
4. In Options > Mods, change another mod's slider and Apply. Then change a mod's key and leave with No. Restart the game:
   the slider has its new value, and the key its old one, as in K2.
5. Search `console.txt` for `ERROR` and `tried to call nil`: no errors from either mod.
6. Swap the load order (Reishi Balm first, then UPZP), restart, and repeat steps 1 to 5.
7. On a dedicated server with both mods in its mod list, repeat steps 1, 2, and 5 on a client, in both load orders (the
   order of `Mods=`). Search the server's `console.txt` too.

**Pass:** every step gives the same result in both load orders.

**If it fails:** repeat the step with only one of the mods on, to see which one it comes from.

## Results

| Build | Date | Pass / fail | Notes |
|---|---|---|---|
| | | | |
