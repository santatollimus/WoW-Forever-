# ABR | Core UI

**Current build:** 1.1.0-alpha.91 · **WoW Forever interface:** 16001

ABR is a customizable interface addon for WoW Forever, designed to keep the game world visible while making combat information and everyday utilities easy to access.

## Features

- Configurable player, target, focus, party and raid frames with native health/resource rendering, aura displays and layout editing.
- Secure unit interactions and mouseover macro support, including middle-click and mouse buttons 4 and 5.
- Selective enemy nameplates, optional selected-target health bar, reaction colors and selected-name breathing effects.
- Configurable action bars, equipment loadouts, paging, native frame visibility and minimap behavior.
- Flight-map overlays and quest destination information.
- Experience meter and movable ABR Toolbox.
- Murphy's Campsite: expandable utility belt with six assignable spell/item slots and smart health potion, mana potion, Munchies (food) and Sippies (drink) buttons.
- Combat details within the Combat Log, using the game's native damage-meter API.

## Installation

1. Close the game and extract the `ABR/` folder to your WoW Forever `Interface/AddOns/` directory.
2. If updating from an older release, replace the old addon folder. **Keep your SavedVariables** (ABRDB and ABRPagingDB).
3. Start the game and open the layout editor with `/abr edit` or use the movable ABR Toolbox.

The package includes both `ABR.toc` and `ABR_Camelot.toc` for interface 16001. No external addon is required by the TOC; Details is listed as an optional dependency. The Combat Log meter itself reads native C_DamageMeter data.

## Commands

| Command | Function |
| --- | --- |
| `/abr edit` | Edit the layout |
| `/abr lock` | Exit layout editing |
| `/abr text` | Unit-text settings |
| `/abr mana` | Mana alert settings |
| `/abr wownatives` | Native UI visibility |
| `/abr action settings` | Action-bar settings |
| `/abr equip` | Equipment loadouts |
| `/abr nameplates` | Selective nameplate settings |
| `/abr nameplates bar on/off` | Selected enemy health bar |
| `/abr minimap` | Minimap settings |
| `/abr flightmap` | Flight-map controls |
| `/abr camp` | Campsite settings |
| `/abr camp toggle` | Expand or collapse the utility belt |
| `/abrmunchies` | Report detected food, drinks and potions |
| `/abrcombat` | Open Combat Log details |
| `/abrclicks` | Report mouse-button pass-through status |
| `/abr help` | Additional commands |

### Murphy's Campsite

Click the campfire to expand the belt. Ctrl-drag moves the campfire; assign spells or items to the ordinary slots and Shift-drag to remove them. Smart consumable buttons select usable supplies from your bags. The buttons only consume an item when clicked; protected item selection updates are deferred during combat. Health and mana potion buttons can use their assigned potions in combat.

## Compatibility and testing

This is an alpha build. WoW Forever can restrict unit data and protected frame changes in combat. Some overlays and diagnostics depend on information the client makes available. Test your layout, bindings and other UI addons after updating, and report reproducible errors.

The included factory-layout JSON files are design/source data, not separately loaded Lua modules.

## Development history and licenses

- [Development history](DEVELOPMENT-HISTORY.txt)
- [Historical Alpha 14 diagnostic](docs/history/alpha14-diagnostic.txt) (archival only)
- [ABR license](LICENSE-ABR.txt) — MIT, copyright santatollimus.
- [Grid2 license](LICENSE-Grid2.txt) — adapted portions.
- [YUI license](LICENSE-YUI.txt) — adapted portions.

