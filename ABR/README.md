# ABR | Core UI

A configurable UI for WoW Forever (interface 16001): unit frames, party frames and active action
bars, plus a set of small quality-of-life tools. Version 1.1.0-alpha.176 (alpha: expect rough edges).

## Install
Copy the `ABR` folder into `Interface/AddOns`, start the game, and type `/abr edit` to arrange your
frames. Click the small toolbox button on screen (or type `/abr help`) for every command.

## Highlights
- **Layout editor** (`/abr edit`): drag and size unit frames, party frames and bars.
- **Party frames** with class colors, leader crown, role icons, debuff tint and a glowing gold
  outline on the member you have targeted.
- **Selective nameplates** (`/abr nameplates`): enemy health bars hidden, enemy names above heads
  (V toggles them), your target's name breathing in color.
- **Action bars** with paging (`/abr paging on`): Shift+mouse wheel (or your own keys, `/abr pagekeys`) swaps weapon sets (`/abr equip`),
  or, per character, steps through three pages of your own (`/abr ranks on`).
- **Murphy's Campsite** (`/abr camp`): a campfire utility belt with Scrolls and Elixirs roll-outs,
  potions, Munchies (food) and Sippies (drink) that pick the best item in your bags.
- **Flight master map** opens full size with clickable flight points.
- **Murphy's Chat Log** (`/abr chat`): native folder tabs, flush panel, reserved composer strip, compact native controls menu. Known player levels appear beside names (including whispers); /abr chat levels on/off. A tilde marks a level last observed over 15 minutes ago.
- **Toolbox**: buttons for every command and a slider for the size of combat numbers.

## Commands
`/abr edit | text | lock | action | action settings | equip | paging | paging on/off | ranks |
actiontest on/off | native | wownatives | collapse | markerprobe | auraprobe | dispelprobe |
aurapreview | minimap | chat | flightmap | camp | nameplates | nameplates bar [on/off] |
nameplates probe | reset | help`

## Notes
- Health, auras and some unit details are partly hidden from addons in combat on this client;
  ABR hands such values straight to the game to draw.
- Full change log: `DEVELOPMENT-HISTORY.txt`.
- License: MIT (`LICENSE-ABR.txt`). Parts adapted from Grid2 and YUI, see their license files.
