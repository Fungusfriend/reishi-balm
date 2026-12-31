# Reishi Balm (Vanilla Fixes)

> [!CAUTION]
> Work in progress: this mod has not been fully tested yet. Expect bugs.

Project Zomboid (Build 42) mod: small fixes for vanilla bugs, plus a few small gameplay tweaks. A bug fix changes
only the buggy behavior; a tweak changes something that isn't a bug, because it plays better.

Bug fixes:

- [Aim toggle](#aim-toggle): with **Options > Controls > "Toggle Left Control key to Aim"** on, right-click no longer
  toggles aiming.
- [Seasoning menu](#seasoning-menu): when adding to a stew, soup, salad, or other evolved recipe, each seasoning is
  listed once instead of once per item, and the one picked is the one closest to going off.
- [Death effects](#death-effects): in multiplayer, a zombie killed by a hit makes its death sound and blood splatter
  when the hit lands, as in single player, not once its body lands.
- [Fluid transfer](#fluid-transfer): pouring all of a container's fluid into another empties it, and a few milliliters
  left in a container can be poured out.
- [Partly eaten](#partly-eaten): **Eat > All** on a partly eaten item takes as long as eating what's left, and
  stopping it partway eats part of what's left, not all of it.
- [Mod option tooltips](#mod-option-tooltips): sliders and combo boxes in **Options > Mods** show the tooltips their
  mods gave them.
- [Key cancel](#key-cancel): a key changed in the options, the game's own or a mod's, goes back to the saved one when
  you leave without applying, instead of being saved the next time you apply something.
- [Picked furniture](#picked-furniture): of several radios, lamps, or other one-tile furniture that look the same, the
  one you picked is the one that's placed, and rotating one doesn't swap it for one you carry.
- [Medical request](#medical-request): in multiplayer, asking another player for a medical check says when the request
  was sent, and when it's refused.

Gameplay tweaks:

- [Seasonings last](#seasonings-last): in the same evolved recipe menu, seasonings are listed after the other
  ingredients.
- [Alphabetical order](#alphabetical-order): in the same menu, ingredients are listed alphabetically, within each
  group when seasonings are listed last.
- [Poison warning](#poison-warning): in the same menu, an ingredient the character knows is poisonous says so in its
  tooltip.
- [Forge bucket](#forge-bucket): the bucket at the end of the Advanced Forge can be walked through.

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
| Fix: zombie death splat on hit in multiplayer | `DeathEffects` | [Death effects](#death-effects) |
| Fix: fluid left over after transferring | `FluidTransfer` | [Fluid transfer](#fluid-transfer) |
| Tweak: walk through the Advanced Forge's bucket | `ForgeBucket` | [Forge bucket](#forge-bucket) |
| Fix: eating all of a partly eaten item | `PartlyEaten` | [Partly eaten](#partly-eaten) |
| Fix: missing tooltips in Options > Mods | `ModOptionTooltips` | [Mod option tooltips](#mod-option-tooltips) |
| Fix: canceled key changes in Options | `KeyCancel` | [Key cancel](#key-cancel) |
| Fix: placing the picked furniture | `PickedFurniture` | [Picked furniture](#picked-furniture) |
| Fix: no sign that a medical check request was sent | `MedicalRequest` | [Medical request](#medical-request) |

Another mod can also turn them off in Lua, whatever the sandbox options say:

```lua
ReishiBalm.AimToggle.enabled = false
ReishiBalm.EvolvedRecipeMenu.enabled = false       -- seasoning menu fix and the three tweaks in that menu
ReishiBalm.EvolvedRecipeMenu.spicesLast = false    -- seasonings last only
ReishiBalm.EvolvedRecipeMenu.alphabetical = false  -- alphabetical order only
ReishiBalm.EvolvedRecipeMenu.markPoison = false    -- poison warning only
ReishiBalm.DeathEffects.enabled = false
ReishiBalm.FluidTransfer.enabled = false
ReishiBalm.ForgeBucket.enabled = false             -- read when a world loads
ReishiBalm.PartlyEaten.enabled = false
ReishiBalm.ModOptionTooltips.enabled = false
ReishiBalm.KeyCancel.enabled = false
ReishiBalm.PickedFurniture.enabled = false
ReishiBalm.MedicalRequest.enabled = false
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

Right-clicking a pot of stew, soup, a salad bowl, or another evolved recipe (or an ingredient for one) gives a submenu
with one entry per usable item. `ISInventoryPaneContextMenu.doEvorecipeMenu` deduplicates non-seasoning food by type
and amount used, but seasonings (items with `Spice = true`: salt, pepper, herbs, butter, mayonnaise, vinegar, and so
on) skip that check. Ten salt shakers in reach give ten identical "Salt (Spice)" entries.

### The fix

`EvolvedRecipeMenu.lua` lets vanilla build the submenu as usual, then collapses entries that look the same (same item
type, same label, same availability, and tooltip) to one. Labels include the freshness stage, so "Basil (Fresh)" and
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

A gameplay tweak, not a bug fix, in the same file as the seasoning menu fix (`EvolvedRecipeMenu.lua`).

Vanilla lists the evolved recipe submenu's entries in the order it finds the items, so seasonings and other
ingredients are mixed. This tweak reorders the entries after the menu is built (and after the seasoning menu fix, if
that's on): other ingredients first, then seasonings, each in vanilla's order unless
[alphabetical order](#alphabetical-order) is on. An item counts as a seasoning by the same test vanilla uses for the
"(Spice)" label. The "Add random ..." entries stay at the top, and entries other mods add keep their places: only
entries `addItemInEvoRecipe` added are moved, and only among their own places.

It works with or without the seasoning menu fix.

## Alphabetical order

A gameplay tweak, not a bug fix, in `EvolvedRecipeMenu.lua` too.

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

A gameplay tweak, not a bug fix, in `EvolvedRecipeMenu.lua` too.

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
has built the menu, the mod goes through the same item list vanilla used and adds one entry for each type, amount, and
known poison that vanilla skipped: a clean mushroom and a poisoned mushroom of the same kind and amount get one entry
each. It adds
them through vanilla's `addItemInEvoRecipe`, so other mods that wrap it see them like any other entry, and works out
the "(amount)" text with a copy of vanilla's code (`EvolvedRecipeMenuVanilla.lua`, see [License](#license)). It doesn't
search containers again: it keeps the list vanilla fetched (vanilla passes it to `getEvoItemCategories`). In debug
mode, the console shows how long each menu took to build, vanilla's part and the mod's, and how long fetching the
lists again would have taken.

What can be poisoned in vanilla (build 26486631): foraged berries and mushrooms (a chance per find), food from an
opened dented can, some insects (only used as fishing chum), and maggots from rotting corpses. Bleach and other
poisons added to a stew or salad poison the dish, not its ingredients. No seasoning starts poisoned or can be poisoned
directly, so in vanilla the mark matters for ingredients like canned food and mushrooms; for seasonings it only
matters with mods or the debug item editor.

## Death effects

### The bug

In single player, a zombie killed by a hit makes its death sound (`HeadSmash`, `HeadSlice` or `HeadStab`) and splats
its blood the moment the weapon connects. In multiplayer both wait until the zombie's body has fallen and landed.

The sound and blood come from `IsoGameCharacter.doDeathSplatterAndSounds`, reached only through `Kill` →
`IsoZombie.onKilled` → `DoDeath`. When a hit leaves a zombie with no health, `IsoGameCharacter.hitConsequences`
calls `Kill(weapon, wielder)` right away in single player, but a multiplayer client skips it. The zombie is then dead
but not killed, and `ZombieOnGroundState` calls `die()`, which calls `Kill`, only once the zombie is on the floor
and its ragdoll has stopped (checked against builds 26486631 and 27379912).

### The fix

`DeathEffects.lua` notes each zombie hit on `OnWeaponHitCharacter`, which fires just before the hit's damage is
applied. On the next tick, if the hit left that zombie dead and not yet killed (`isOnKillDone`), it calls
`Kill(weapon, wielder)`, as single player does at that point. Vanilla's `die()` and the server's death message skip
`Kill` once it's done, so the sound and blood play once. It does nothing in single player, or on the server.

The death now happens on the client at hit time, as in single player, so `OnZombieDead` also fires then rather than
when the body lands.

It covers zombies whose damage the player's own game applies. For a zombie another player's game controls, the
client ignores the damage (`isRemoteZombie`) and learns of the death only from the server, so it keeps vanilla's
timing.

## Fluid transfer

### The bug

The Transfer Liquid window (right-click a fluid container > Fluid > Transfer Liquid) rounds the most it can pour, and
the amount the slider picks, to 0.01 L (`FluidUtil.roundTransfer`, called from `ISFluidTransferUI:validatePanel`).
Pouring all of 333 ml moves 330 ml and leaves 3 ml behind. The window then rounds that 3 ml to 0: it shows "Max Pour:
0 ml" and disables the Pour button. The container isn't empty, though: `FluidContainer.isEmpty` is true only at
exactly 0, so it can't take a fluid that doesn't mix with what's left, and anything that wants an empty container
doesn't count it. Emptying it on the ground (Fluid > Empty) still works, where the container allows it.
Checked against builds 26486631 (42.22) and 27379912 (42.23.0).

### The fix

`FluidTransfer.lua` wraps `validatePanel`. While vanilla's code runs, the global `FluidUtil` is a stand-in whose
`roundTransfer` returns the exact most that can be poured (the source's amount, or the target's free space if that's
less, as vanilla works it out) whenever vanilla asks to round that amount, or an amount that would round to it or past
it. Smaller amounts round as in vanilla, so the slider still moves in 10 ml steps below the top. Everything else in
`FluidUtil` and in `validatePanel` is vanilla's.

So with the slider at the right end the window pours exactly what's there (or exactly what fits), and the source ends
up empty, or the target full. A leftover already in a container (from vanilla, or from another mod) can be poured out
the same way. A leftover under 0.5 ml is shown as "0 ml", as vanilla rounds the label, but the Pour button works.

It only changes the window, on the player's game: the pour itself is vanilla's timed action, which takes the amount
from the window, and the game never moves more than the source has or the target can take.

## Forge bucket

A gameplay tweak, not a bug fix, in `ForgeBucket.lua`.

The Advanced Forge takes up five squares, each blocking the way, including the bucket at the end of its long side.
With this tweak, characters can walk through the bucket's square. The rest of the forge still blocks the way.

The forge is built from tile sprites, and the game decides what blocks movement from each sprite's flags. The bucket
is `crafted_01_39` on a forge facing east and `crafted_01_55` on one facing south; both have the `solidtrans` flag
(checked against build 27379912). Nothing else in the game uses those two sprites. When a world loads
(`OnLoadedTileDefinitions`), the tweak removes `solidtrans` from both, so every Advanced Forge changes, those already
built too, and nothing is saved: without the mod, the bucket blocks the way again. A sprite that doesn't have the
forge bucket's `GroupName` (`Quench`) is left alone, in case a game update reuses the name.

The bucket's water properties (`IsWaterCollector`) don't do anything for the forge, which has no fluid container,
and the tweak leaves them as they are.

- Zombies can walk through the bucket too: the flag isn't per character.
- The option is read when a world loads, not every time the game checks the square, since the flag belongs to the
  sprite, which every forge shares. Changing it takes effect the next time the game (or server) loads the world.
  Each load starts from the game's own flags, so another save loaded in the same session isn't affected.
- It runs on the server too (`shared`), since the server moves zombies with the same flags.

## Partly eaten

### The bug

How much an eat takes (`ISEatFoodAction`'s `percentage`) is a share of the whole item, not of what's left: **Eat >
All** asks for 1, the whole item, however much is left. Two things then count the whole item instead of what's left
(checked against build 27379912):

- **Time:** `ISEatFoodAction:getDuration` works the eating time out from the item's base hunger times `percentage`, so
  All on half a can takes as long as on a full one.
- **Canceling:** when an eat is canceled (Esc, or anything else that stops it), `ISEatFoodAction:serverStop` eats
  `percentage` times how far the eat got (over 95% counts as done). `IsoGameCharacter.Eat` then turns that share of
  the whole item into a share of what's left, and eats everything if less than 1 hunger point would be left. On a
  full can (50 hunger), All canceled at 75% leaves 12.5 hunger, as expected. On a can with 25 hunger left, All
  canceled at 50% asks for half the whole can, 25 hunger: everything that's left.

Completing the eat works: `Eat` never eats more than what's left. Any eat that asks for more than is left does the
same, not only vanilla's All: a mod's eat option that passes 1 to finish an item, such as Snack, Dine, Gorge's Gorge.
Vanilla's 1/2 and 1/4 only show when at least that much is left, so they aren't affected.

### The fix

`PartlyEaten.lua` wraps `ISEatFoodAction:new`. When an eat asks for more than is left of the item (its hunger left
over its base hunger), the action is made with what's left instead, before vanilla works out its time. So All on half
a can takes as long as eating half a can, and canceled at 50% it eats half of what's left, a quarter of the can.
Completing it still eats all that's left. The rest is vanilla's: how long a given amount takes, the 95% rule,
cigarettes, and items of 1 hunger or less eating nothing on cancel, and what `Eat` does with the share. An item with no
base hunger, or no hunger left, is left alone, as `Eat` doesn't convert those.

An eat queued behind another eat of the same item is made while more is left. So the fix also wraps
`ISEatFoodAction:serverStop`: while vanilla's code runs, the share is lowered to what's left at that point, and put
back afterwards. Such an eat still takes the time worked out when it was queued.

It runs on the server in multiplayer, which makes the action again with `new` and runs `serverStop` (`shared`), and in
single player, where `stop()` calls `serverStop`. The wrapper of `new` keeps vanilla's parameter names: in
multiplayer the game sends the action's fields named after them to the server. Actions derived from
`ISEatFoodAction` (other mods' eat actions) get the fix as long as they call or inherit its `new` and `serverStop`.

## Mod option tooltips

### The bug

Mods add their options to **Options > Mods** through `PZAPI.ModOptions`. `addSlider` and `addComboBox` take a tooltip
and store it, as the other controls do, but `MainOptions:addModOptionsPanel`, which builds the page, never passes it
on for those two. Tick boxes, text entries, color pickers, buttons, and key binds show theirs. A slider only shows
vanilla's own hint, 'Hold "Shift" key to increase step size.', over its arrow buttons (checked against build 27379912).

### The fix

`ModOptionTooltips.lua` wraps `addModOptionsPanel`. Once vanilla has built the page, each slider and combo box whose
option has a tooltip shows it on hover, with the same look as a tick box's. It works for every mod that uses the
vanilla API, with no change to those mods.

- **Combo box:** vanilla's combo box can already draw tooltips, so the fix only gives it the text.
- **Slider:** the tooltip shows over the slider, except over the arrow buttons, where vanilla's hint shows as before.
  The two never show at once.

Only the controls of that page change: sliders and combo boxes elsewhere, and vanilla's own option pages, stay as they
are. Options without a tooltip do too, and so does a control that already has a tooltip from the game or another mod.

The tooltip goes away when the mouse leaves the control, the page scrolls, or the screen closes. The game stops
drawing a control that's scrolled out of the page, so a tooltip hidden only by its control's code could stay up; these
check for themselves. Tick boxes keep vanilla's behavior.

The game builds the page for the main menu and again when a game starts. There are no sandbox settings in the main
menu, so the fix is always on there, as long as the mod is enabled in the player's own mod list. In a game, the sandbox
option decides. If something in the fix fails, the page still opens, without the tooltip in question, and the console
says so.

## Key cancel

### The bug

Change one of the game's keys in **Options > Key Bindings**, or a mod's in **Options > Mods**, click Back, and answer No
to "Options were changed. Apply the changes?". When the screen opens again, every other control is back to its saved
value, but the key bind still shows the changed key, and the next Apply (or Accept, which doesn't need a change) saves
it.

Each other control that holds a value has a `GameOption` in the screen's `gameOptions`, which puts the saved value back
when the screen opens (`toUI`). For key binds, `MainOptions:addKeybindingPanel` and `addModOptionsPanel` add none, and
`MainOptions.saveKeys` and `PZAPI.ModOptions:save` read the keys from the page (checked against build 27379912).

### The fix

`KeyCancel.lua` wraps those two page builders. Once vanilla has built a page, its key binds are added to one more
`GameOption`, which puts the saved keys back on the page, and on their buttons: on No (`restoreOriginalValue`), and when
the screen opens (`toUI`). Saving the keys stays vanilla's.

- **Mods' keys:** it works for every mod that uses the vanilla API (`PZAPI.ModOptions`' `addKeyBind`), with no change to
  those mods, and next to a mod that does the same for its own keys (Item Stats Expanded).
- **The game's keys:** also any key that a mod adds to the Key Bindings page. The saved key is the one the page was
  built with, or had at the last Apply.
- **Shift, Ctrl, and Alt** pressed with a key go back too. Vanilla's mod options save a key without them, but show them
  on the page until it's built again, so for mods' keys the fix puts back what the page showed when it was built or
  last applied.
- If you give a key bind a key that another one uses, and clear the other, No puts both back.
- As with the [tooltips](#mod-option-tooltips), the page is built for the main menu and again when a game starts, and
  the fix is always on in the main menu, as long as the mod is enabled in the player's own mod list. In a game, the
  sandbox option decides. If something in the fix fails, the page still opens, and the console says so.

## Picked furniture

### The bug

Carry several radios that look the same, right-click one, and pick **Install furniture**: another one may be placed.
To place a one-tile piece of furniture, vanilla takes the first item in the inventory with the same world sprite
(`ISMoveableSpriteProps:findInInventory`), whatever its channel, volume, or presets, and whichever one was picked. The
same goes for anything else that keeps something of its own when it's picked up: a TV, a lamp's bulb and battery, a
mannequin's pose and clothes, a broken oven, a renamed or locked crate, or what a mod keeps in the item's mod data.
Checked against build 27379912:

- **Right-click, or dragging out of the inventory:** the furniture cursor looks the item up by its sprite, so it shows
  the first one that looks the same.
- **R (Rotate Building):** it goes through every item, but each time the mouse gets to another square, the cursor makes
  its list again and goes to the last one that looks the same.
- **Placing:** the action carries an item, but searches the inventory again by sprite when it finishes.
- **Rotating:** the furniture is picked up and placed again, which can place one that you carry and keep the other.

### The fix

`PickedFurnitureCursor.lua` keeps the cursor on the picked item: it remembers the one it shows, by ID, and goes back to
it in each new list. R still goes to the next one. `PickedFurniture.lua` makes `findInInventory` return that item while
`ISMoveablesAction` places it, and the item that was just picked up while `rotateMoveable` runs. The rest stays
vanilla's.

- In multiplayer, the server places the furniture, so the fix runs there too. The action already sends its item.
- If the picked item is gone by the time the action finishes, or is in a hand, nothing is placed, rather than another
  one.
- **Several tiles:** left to vanilla, which finds those items by name, with other code.
- The cursor's panel still doesn't say which of the items it shows, other than by its position in R's order.

## Medical request

### The bug

In multiplayer, **Medical Check** on another player sends them a request, and they get a window to accept or refuse it.
The player who asked sees nothing until it's accepted, so it looks like the click did nothing. A refusal isn't passed on
to them either, and a request between players too far apart (more than 2 tiles, or a floor) is dropped by the server
without telling anyone (checked against build 27379912).

### The fix

The asked player's game reports back when the request arrives, and when it's refused, and the server passes that on to
the player who asked. Above their character, and only on their screen, it shows "Medical check request sent to (name)"
once the request has arrived, and "(name) refused the medical check" if it's refused. The name is the one the health
window shows, so it doesn't give away a disguised player. The request, the window, and the check itself stay vanilla's.

`MedicalRequest.lua` (`shared`) has the server's part, and `MedicalRequestClient.lua` the players': it wraps the game's
`requestMedicalCheck` and `rejectMedicalCheck`, and listens for the event that opens the window.

- No text means that the request didn't arrive, usually because the players are too far apart.
- If the other player leaves the window open, or disconnects, nothing more shows.
- With the fix on, the player who asked can tell a refusal from an unanswered request, which vanilla hides.
- The server takes who refused from the connection, not from the message, and a player's game only shows answers from
  someone it asked, so a modified client can't refuse for someone else or put texts on other players' screens.
- In split screen on one PC nothing goes through the server, and the window opens right away, so no text shows.

## Retired fixes

Fixes are removed once the game fixes their bug.

- Reload speed: reloading a revolver or shotgun while wearing an ALICE belt, chest rig, or shoulder holster without an
  ammo strap threw errors for the whole reload (42.22,
  [forum report](https://theindiestone.com/forums/topic/102797-42220-error-when-reloading-a-revolver-while-wearing-alice-belt-and-suspenders/)).
  Fixed in the game in 42.23.0; the fix and its `ReloadSpeed` sandbox option were removed in 0.6.0.

## Versions

The Workshop item changes only when a version is released. Each release is tagged `vX.Y.Z` and listed under
[Releases](https://github.com/Fungusfriend/reishi-balm/releases), with its notes in [CHANGELOG.md](CHANGELOG.md). `main`
can have changes that aren't released yet.

## Testing

See [TESTING.md](TESTING.md). Offline tests: `.\tests\run-tests.ps1` (needs LuaJIT). They model vanilla's aim toggle
and its hit and death code from the bytecode, and a reduced evolved-recipe menu, and check each fix
against them. The fluid transfer tests load the game's own `ISFluidTransferUI.lua` and `ISFluidTransferAction.lua`
from the install (found through pz-tools, or `-GameDir`); without it they use a model of the bug. The forge bucket
tests check the sprite flags against a stub of the game's sprite manager. The partly eaten tests load the game's own
`ISEatFoodAction.lua` (without it, a model of it) with a model of `IsoGameCharacter.Eat` from the
bytecode. The mod option tooltip tests build and draw the page with the game's own `MainOptions.lua`, `ModOptions.lua`,
and controls, on a model of the Java side of the UI; without the install they're skipped. The key cancel tests
change, drop, and apply keys with the game's own options screen and key dialogs; they're skipped without it too, and
so are the picked furniture tests, which use the game's own furniture cursor, placing action, and item search. The
medical request tests run the game's own menu handler and window handlers (without it, models of them) on a model of
the server and two clients.

## Contributing

Bug reports, fixes, and translations are welcome: see the shared
[contributing guide](https://github.com/Fungusfriend/.github/blob/main/CONTRIBUTING.md).

## License

Copyright (C) 2026 Fungusfriend. Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later):
see [LICENSE](LICENSE). A copy ships with the mod in `Contents/mods/ReishiBalm/LICENSE`.

`EvolvedRecipeMenuVanilla.lua` ports Lua code from Project Zomboid (part of
`ISInventoryPaneContextMenu.doEvorecipeMenu`), which belongs to The Indie Stone. That file is not licensed under the
GPL; its header says so.

Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by combining it
with `EvolvedRecipeMenuVanilla.lua` (or a modified version of it), containing parts covered by the terms of Project
Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.
