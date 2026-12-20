# Murphy's Market

**Version:** 0.1.76 · **WoW Forever interface:** 16001

A personal Auction House snapshot, inventory and adventuring toolkit. Market prices reflect saved listing medians, not guaranteed sale proceeds; vendor prices remain separate.

## Features

- Auction House snapshots and personal price history.
- Bags and bank views, protected items and cached inventory.
- Vendor settings and full-inventory loot advisor.
- Observed loot and gathering locations on the world map.
- Dungeon loot, creature roster, encounters and observed drops.
- Murphy's Advisor, faction themes, and gold/XP meter.

## Install or update

Close WoW, replace the `MurphysMarket/` folder in your WoW Forever `Interface/AddOns/` directory, and restart. Keep your existing SavedVariables: MurphysMarketDB, MurphysMapDB, MurphysBagsDB and MurphysDungeonDB. This archive contains no personal database. QuestieDB is optional.

## Commands

| Command | Function |
| --- | --- |
| `/mmarket` | Market panel (at the Auction House) |
| `/mmhelp`, `/mmversion` | Help and versions |
| `/mbags`, `/mbagsnative` | Custom or native bags |
| `/mbank`, `/mbanknative` | Custom or native bank |
| `/mvendor` | Vendor settings |
| `/mmap` | Map and recorded observations |
| `/madvisor` | Advisor |
| `/magold` | Gold/XP meter |
| `/mloot` | Loot advisor settings |
| `/mdungeon status` | Dungeon capture diagnostics |

See [Dungeon Advisor documentation](README-Dungeon-Advisor.txt) for details, references and the original validation notes. Dungeon capture and native UI behavior depend on what the WoW Forever client exposes.

Module versions: Map 0.0.21 · Bags 0.0.54 · Advisor 0.0.31 · Bank 0.0.13 · Loot 0.0.8 · Dungeon 0.0.4.
