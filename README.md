# AutoVendor

A small World of Warcraft addon (WoW Forever client).

- **Sells gray items** (and everything on your blacklist) automatically whenever you open a vendor, then **repairs** your gear with your own gold.
- **One-time marks (Alt+click in your bags):** Alt+left-click = sell this stack at the next vendor (gold dotted outline + coin); Alt+right-click = protect this stack (red dotted outline). Again to unmark. Only the stack you clicked is marked: other stacks of the same item are left alone (8 arrows in your bag can be sold while the full quiver stays). The mark follows the stack if you move it, and AutoVendor won't merge a marked stack or move it into a special bag. Once the stack is sold, deleted or gone, the mark is gone too. A one-time mark beats the permanent lists, so you can set a general rule and make exceptions: blacklist an item, then Alt+right-click one stack of it to keep that stack while every other one (and any you loot later) still sells.
- **Permanent lists (Ctrl+Alt+click in your bags):** Ctrl+Alt+left-click = **blacklist** (always sold, whatever its quality); Ctrl+Alt+right-click = **whitelist** (never sold or suggested for deletion) - every time the item is in your bags. Again to take it off. Saved by item type, for all your characters.
- **Bank (Shift+Alt+click in your bags):** Shift+Alt+left-click = **bank list** (every copy, always); Shift+Alt+right-click = bank **this stack** once. When you open your bank, AutoVendor puts them all in (and tells you if some didn't fit). Bank-marked items are never sold or suggested for deletion. Again to unmark.
  - Both lists are also in the settings window (`/av`): see everything on them, remove items with the X, and add items you aren't carrying by typing an item ID or name, Shift+clicking an item link, or dropping an item on the list. (`/av sell [item]` and `/av protect [item]` also add/remove.)
- **Markers:** protect once = red dotted outline + X; whitelist = red solid outline + X; sell once = gold dotted outline + coin; blacklist = gold solid outline + coin; bank once = blue dotted outline + bank icon; bank list = blue solid outline + bank icon; delete suggestion = hot pink dotted outline. The tooltip says which, too.
- **Colours:** every outline colour (whitelist, blacklist, bank list, protect once, sell once, bank once, delete suggestion) can be changed on its own in /av: click a swatch to pick a colour, right-click it to put it back. "Reset colours" restores them all.
- **Marker look:** /av > "Customise markers..." opens a window with a section for each mark: permanent protect, vendor and bank on top, one-time protect, vendor and bank below. Each section has its own colour, style (Solid, Dotted, Brackets, Slits or Squares), glow on/off and size (line thickness 1-4 px, or square size 1-6 px with Squares), a sample slot that changes as you do, and a Reset button. Permanent marks default to a solid outline, one-time marks to a dotted one. The corner icons (X, coin, bank) are always shown. The delete suggestion keeps its own look; only its colour can change.
  - Sell one to a vendor by hand anyway and it's bought straight back; put one in a trade window and it's taken straight back out - with a raid-warning-style popup and sound (only you see it). (The game doesn't let addons block a sale or trade, so this is an instant undo.)
- Both work in the default bags and in [Baganator](https://www.curseforge.com/wow/addons/baganator); with any other bag addon type `/av sell` or `/av protect` and Shift+click the item. Marks are per item type and shared by all your characters.
- **Combine stacks:** when your normal bags fill up (or are as full as the slider says, see below), partial stacks of the same item are merged first (including into a partial stack in your quiver or a profession bag), if that frees a slot.
- **Special bags:** when your normal bags fill up (or are as full as the slider says), items that belong in a special bag (ammo in a quiver or ammo pouch, leather in a leatherworking bag, herbs in an herb bag...) are moved there automatically if it has a free slot.
- **Bags full?** AutoVendor tells you the least valuable item to delete. Only your normal bags count - special bags are ignored:
  - always the cheapest whole stack (vendor price x count). Items marked to sell (blacklist or sell once) go to the vendor anyway, so they come last: mark the pink item to sell and the next one lights up. They're only suggested once your bags are completely full and nothing else is left
  - "Always suggest grey and white items before gear" in /av (off by default): every grey and white item (weapons and armour included) comes before any green or better item, whatever their prices
  - never suggests protected items, profession/gathering tools (skinning knife, mining pick, fishing poles...), quest items, keys, or items with no vendor price
  - food, drink, potions, reagents and ammo are only suggested as a last resort
  - if two partial stacks can be merged, it tells you that first
  - open your bags while they're full and the cheapest item gets a hot pink outline (default bags and Baganator) and a tooltip line; delete it and the next cheapest lights up, and so on while your bags stay as full as the slider says
  - **When to start:** the "Suggest deletes and tidy stacks from" slider in /av sets how full your normal bags must be first: all the way left = always, all the way right = only when full (the default), in 10% steps. Combining stacks and moving into special bags follow the same slider. Early tidying waits until your bags have been still for 2 seconds, never runs while you hold an item, in combat, or with a vendor, bank, trade or mail window open, and never touches an item you split by hand in the last 2 minutes.
  - a **Delete** button sits beside your open bags while something is outlined: each click deletes the pink item, then the next one lights up, so keep clicking until you have room. One item per click; rare or better asks first. With a vendor open it becomes a **Sell** button that sells the pink item instead. Turn it off in /av
  - it never deletes anything itself

## Settings

Type `/av` (or open AutoVendor in the game's AddOns options) for on/off switches:
sell gray items, repair gear, bags-full delete suggestions, and - if you also run
Huntard - buying ammo at vendors.

## Commands

- `/av space` (or `/autovendor space`) - show the full delete order and what's being skipped, in a copyable window.
- `/av sell [item]` - mark or unmark an item to sell (type `/av sell`, then Shift+click the item).
- `/av protect [item]` - protect or unprotect an item (type `/av protect`, then Shift+click the item).

## Install

Download the zip from [Releases](../../releases) and extract the `AutoVendor` folder into your `Interface/AddOns` folder.

Inspired by [BetterVendorPrice](https://github.com/mooreatv/BetterVendorPrice)'s bags-full helper.
