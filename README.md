# Reishi Balm (Vanilla Fixes)

> [!CAUTION]
> Work in progress: this mod has not been fully tested yet. Expect bugs.

Project Zomboid (Build 42) mod: small fixes for vanilla bugs, plus a few small gameplay tweaks. A bug fix changes
only the buggy behavior; a tweak changes something that isn't a bug, because it plays better.

Bug fixes:

- [Aim toggle](#aim-toggle): with **Options > Controls > "Toggle Left Control key to Aim"** on, right-click no longer
  toggles aiming.
- [Seasoning menu](#seasoning-menu): when adding to a stew, soup, salad or other evolved recipe, each seasoning is
  listed once instead of once per item, and the one picked is the one closest to going off.
- [Reload speed](#reload-speed): no error when reloading a revolver or shotgun while wearing an ALICE belt, chest rig
  or shoulder holster without an ammo strap.

Gameplay tweaks:

- [Seasonings last](#seasonings-last): in the same evolved recipe menu, seasonings are listed after the other
  ingredients.
- [Alphabetical order](#alphabetical-order): in the same menu, ingredients are listed alphabetically, within each
  group when seasonings are listed last.
- [Poison warning](#poison-warning): in the same menu, an ingredient the character knows is poisonous says so in its
  tooltip.

## Options

Each fix and tweak has a sandbox option on the **Reishi Balm** page, all on by default
(`media/sandbox-options.txt`, English text in `media/lua/shared/Translate/EN/Sandbox.json`). In multiplayer the
server's sandbox settings apply to everyone; in single player they're set per save. Each fix reads its option every
time it acts, not once at startup. Changing sandbox options during a game is unreliable in vanilla, though, so restart
the game (or server) after changing one.

| Option | `SandboxVars.ReishiBalm.` | Turns off |
|---|---|---|
| Fix: right-click aiming with Toggle to Aim | `AimToggle` | [Aim toggle](#aim-toggle) |
| Fix: list each seasoning once | `SeasoningDuplicates` | [Seasoning menu](#seasoning-menu) |
| Tweak: list seasonings after other ingredients | `SeasoningsLast` | [Seasonings last](#seasonings-last) |
| Tweak: list ingredients alphabetically | `IngredientsAlphabetical` | [Alphabetical order](#alphabetical-order) |
| Tweak: mark known poison in the recipe menu | `PoisonWarning` | [Poison warning](#poison-warning) |
| Fix: revolver and shotgun reload error | `ReloadSpeed` | [Reload speed](#reload-speed) |

Another mod can also turn them off in Lua, whatever the sandbox options say:

```lua
ReishiBalm.AimToggle.enabled = false
ReishiBalm.SeasoningMenu.enabled = false        -- seasoning menu fix and both tweaks in that menu
ReishiBalm.SeasoningMenu.spicesLast = false     -- seasonings last only
ReishiBalm.SeasoningMenu.alphabetical = false   -- alphabetical order only
ReishiBalm.SeasoningMenu.markPoison = false     -- poison warning only
ReishiBalm.ReloadSpeed.enabled = false
```

## Aim toggle

With the toggle option on, only the keyboard Aim key (Left Ctrl by default) toggles; holding right-click aims while
held, as with the option off.

### The bug

The Aim keybind has a primary key (Left Ctrl, code 29) and an alt key (right mouse, code 10001, saved as
`Aim=key:29;altCode:10001` in `Lua\keysB42.ini`). With the toggle option on, both feed one `TimedInputHandler`
(`CharacterInputComponent.toggleAim`). On release, `CharacterInputComponent.updateToggleToAim` toggles force-aim when

```java
toggleAim.wasMouseKey() != toggleAim.isKeyClicked()   // clicked = released within 400 ms
```

So a keyboard key toggles on a short tap, as intended, but a mouse button toggles after a hold of **400 ms or more**.
Nearly every right-click aim lasts that long, so releasing it leaves the player aiming, and the next long right-click
turns it off. A short right-click (under 400 ms) doesn't toggle.

### The fix

Lua can't change that Java code, so `AimToggle.lua` mirrors the press tracking on `OnTick` for player 1 (the only
player that uses keyboard and mouse): which Aim key started the press (primary first, then alt, as
`GameKeyboard.whichKeyDown` does), and when it was released. If force-aim flips within 2 ticks of releasing a press a
mouse button started, it sets it back. Force-aim changes at any other time (another mod, the debug Firearm panel) are
left alone.

Depending on where `OnTick` falls in the frame, the undo can come one frame after vanilla's toggle, so force-aim may
be on for one frame after the release.

Keys are judged by code, not by slot: if Aim is rebound so a mouse button is primary and a key is alt, the key toggles
and the mouse button doesn't.

## Seasoning menu

### The bug

Right-clicking a pot of stew, soup, a salad bowl or another evolved recipe (or an ingredient for one) gives a submenu
with one entry per usable item. `ISInventoryPaneContextMenu.doEvorecipeMenu` deduplicates non-seasoning food by type
and amount used, but seasonings (items with `Spice = true`: salt, pepper, herbs, butter, mayonnaise, vinegar and so
on) skip that check. Ten salt shakers in reach give ten identical "Salt (Spice)" entries.

### The fix

`SeasoningMenu.lua` lets vanilla build the submenu as usual, then collapses entries that look the same (same item
type, same label, same availability and tooltip) to one. Labels include the freshness stage, so "Basil (Fresh)" and
"Basil (Stale)" stay separate entries, as do frozen and thawed items.

With the [poison warning](#poison-warning) on, a copy the player knows is poisoned has a different tooltip, so it's
never a duplicate of a clean copy: it keeps its own entry. With the warning off, the entry kept is one whose item the
player doesn't know is poisoned, if there is one: the entries look the same, so the player couldn't pick the clean
copy themselves. Known poison is decided as the game decides it for that player
(`IsoGameCharacter:isKnownPoison`; see [Alphabetical order](#alphabetical-order)); poison the player can't see isn't
taken into account. Among those, it's the one whose item is closest to its next stage: a fresh item closest to going
stale, a stale item closest to going rotten. Items that don't go off (salt, dried herbs) or are already rotten have no
next stage; among those, the one with the least left is kept, so open containers get finished first. If they're equal
in that too, vanilla's first is kept.

Time to the next stage is measured in item age, so it doesn't account for a fridge slowing the decay of one copy.

It doesn't deduplicate non-seasoning food, which vanilla already does (keeping the first it finds).

`addItemInEvoRecipe` runs once per item as in vanilla, so mods that wrap it still see every item; only entries it
added for duplicates are removed afterwards.

## Seasonings last

A gameplay tweak, not a bug fix, in the same file as the seasoning menu fix (`SeasoningMenu.lua`).

Vanilla lists the evolved recipe submenu's entries in the order it finds the items, so seasonings and other
ingredients are mixed. This tweak reorders the entries after the menu is built (and after the seasoning menu fix, if
that's on): other ingredients first, then seasonings, each in vanilla's order unless
[alphabetical order](#alphabetical-order) is on. An item counts as a seasoning by the same test vanilla uses for the
"(Spice)" label. The "Add random ..." entries stay at the top, and entries other mods add keep their places: only
entries `addItemInEvoRecipe` added are moved, and only among their own places.

It works with or without the seasoning menu fix.

## Alphabetical order

A gameplay tweak, not a bug fix, in `SeasoningMenu.lua` too.

The same entries [seasonings last](#seasonings-last) moves are sorted by the item's name as the game shows it, in the
player's language, ignoring case and without the state labels the game adds in brackets. With seasonings last on,
the other ingredients and the seasonings are each sorted on their own; with it off, all the entries are sorted as one
list.

Copies of the same item are sorted by state, in this order of importance:

1. Poison the player knows about last. The game decides per character whether a player can tell an item is
   poisonous (`IsoGameCharacter:isKnownPoison`): some items always show it or never do, berries and mushrooms need the
   Herbalist recipe, other food needs a Cooking level at or above the item's poison detection level, and whoever
   added the poison knows. It isn't a sandbox option. Poison the player can't see doesn't change the order, so the
   menu never gives it away.
2. Not burnt before Burnt. The game's "Burnt" label replaces the freshness label, so burnt copies come last.
3. Fresh before Stale before Rotten. Items that don't go off count as fresh, as do fertilized eggs, which the game
   labels Fresh.
4. Uncooked before Cooked (or Grilled, or Toasted).
5. Thawed before Frozen.
6. Least left first, so nearly used-up items get finished: hunger left for food, uses left for drainables.

So "Chicken (Fresh, Uncooked)" comes before "Chicken (Fresh, Cooked)", then "Chicken (Stale, Uncooked)". The state
comes from the item (`isBurnt`, `isFresh`, `isRotten`, `isCooked`, `isFrozen`, `getCurrentUsesFloat`), not from
the translated label. Entries that are still equal keep vanilla's order.

Names are compared character by character, not by the rules of the player's language, so accented letters sort
after the plain alphabet. It works with or without the seasoning menu fix and seasonings last.

## Poison warning

A gameplay tweak, not a bug fix, in `SeasoningMenu.lua` too.

Vanilla's evolved recipe submenu never says an ingredient is poisoned: the entry's label is the food's name, which has
no poison label, and its tooltip only covers frozen food and food that needs cooking. With this tweak, an entry whose
item the player knows is poisonous gets the game's own "Poisonous" text in its tooltip, in the game's bad-highlight
color (`<BHC>`, the color vanilla uses for warnings), after vanilla's lines. Known poison is decided as the game
decides it for that player (`IsoGameCharacter:isKnownPoison`; see [Alphabetical order](#alphabetical-order)): poison
the player can't detect is never marked.

The mark makes a poisoned seasoning look different from a clean copy, so the seasoning menu fix doesn't merge them:
both are listed, and the player can pick either. Vanilla can't poison a seasoning (see below), so this only comes up
with mods that can.

Other ingredients are marked too. Vanilla lists those once per type and amount, keeping the first copy it finds,
poisoned or not, so a poisoned mushroom could hide a clean one (or the other way around). With the tweak on, once vanilla
has built the menu, the mod goes through the same item list vanilla used and adds one entry for each type, amount and
known poison that vanilla skipped: a clean mushroom and a poisoned mushroom of the same kind and amount get one entry
each. It adds
them through vanilla's `addItemInEvoRecipe`, so other mods that wrap it see them like any other entry, and works out
the "(amount)" text with a copy of vanilla's code (`SeasoningMenuVanilla.lua`, see [License](#license)). It doesn't
search containers again: it keeps the list vanilla fetched (vanilla passes it to `getEvoItemCategories`). In debug
mode, the console shows how long each menu took to build, vanilla's part and the mod's, and how long fetching the
lists again would have taken.

What can be poisoned in vanilla (build 26486631): foraged berries and mushrooms (a chance per find), food from an
opened dented can, some insects (only used as fishing chum), and maggots from rotting corpses. Bleach and other
poisons added to a stew or salad poison the dish, not its ingredients. No seasoning starts poisoned or can be poisoned
directly, so in vanilla the mark matters for ingredients like canned food and mushrooms; for seasonings it only
matters with mods or the debug item editor.

## Reload speed

### The bug

Reported on the forums as
[42.22.0 Error when reloading a revolver while wearing ALICE belt and suspenders](https://theindiestone.com/forums/topic/102797-42220-error-when-reloading-a-revolver-while-wearing-alice-belt-and-suspenders/).
Still present in 42.22.2.

`ISReloadWeaponAction.setReloadSpeed` gives a 15% faster reload when the right ammo holder is worn. Since 42.22.0
its check also runs when a worn item has the `ReloadFastMagazines` tag (ALICE belt and suspenders, chest rigs, the
shoulder holster). For a gun that doesn't take magazines it then compares the ammo strap's name without checking
that a strap is worn:

```lua
strap:getClothingItemName() == "AmmoStrap_Bullets"   -- revolvers; "AmmoStrap_Shells" for shotguns
```

With no bandolier, `strap` is nil and that errors: `attempted index: getClothingItemName of non-table: null`. The
reload's `initVars` stops there, so `update()` errors every frame (`__sub not defined`) until the reload ends. The
server runs `initVars` too in multiplayer. Racking, unloading and loading bullets into a magazine call the same
function, so they error the same way while a revolver or shotgun is in hand.

### The fix

`ReloadSpeedVanilla.lua` is a copy of vanilla's `setReloadSpeed` with `strap and` added before the two name checks,
so a missing strap counts as no strap. Nothing else changes: the speed is what vanilla gives whenever it doesn't error
(checked offline against the game's own file in every combination of gun, strap, tags, racking and driving).

`ReloadSpeed.lua` installs it only while vanilla still has the bug: at load it runs vanilla's function on a stand-in
character in the failing state, and replaces it only if that fails on the ammo strap. If a game update fixes or
changes the function, vanilla's is kept and a line in `console.txt` says why. It's in `shared`, so it runs on the
server as well as the client.

## Testing

See [TESTING.md](TESTING.md). Offline tests: `.\tests\run-tests.ps1` (needs LuaJIT). They model vanilla's aim toggle
from the bytecode and a reduced evolved-recipe menu, and check each fix against them. The reload speed tests load the
game's own `ISReloadWeaponAction.lua` from the install (found through pz-tools, or `-GameDir`); without it they use a
model of the bug.

## Contributing

Bug reports, fixes and translations are welcome: see the shared
[contributing guide](https://github.com/Fungusfriend/pz-tools/blob/main/CONTRIBUTING.md) in pz-tools.

## License

Copyright (C) 2026 Fungusfriend. Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later):
see [LICENSE](LICENSE). A copy ships with the mod in `Contents/mods/ReishiBalm/LICENSE`.

`ReloadSpeedVanilla.lua` and `SeasoningMenuVanilla.lua` port Lua code from Project Zomboid
(`ISReloadWeaponAction.setReloadSpeed` and part of `ISInventoryPaneContextMenu.doEvorecipeMenu`), which belongs to The
Indie Stone. Those files are not licensed under the GPL; their headers say so.

Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by combining it
with `ReloadSpeedVanilla.lua` or `SeasoningMenuVanilla.lua` (or a modified version of them), containing parts covered by
the terms of Project Zomboid's licence, the licensors of this mod grant you additional permission to convey the
resulting work.
