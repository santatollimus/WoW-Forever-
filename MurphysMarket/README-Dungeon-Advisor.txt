MURPHY'S MARKET 0.1.76 - DUNGEON ADVISOR
Advisor 0.0.31 | Dungeon 0.0.4 | Map 0.0.21 | Interface 16001

INSTALL
Exit WoW, back up Interface/AddOns/MurphysMarket and your existing
WTF SavedVariables, then replace only the MurphysMarket addon folder.
Do not delete or replace the existing MurphysMarket.lua SavedVariables.
The ZIP contains code and assets only, not the operator's database.

DUNGEONS
- Monster drops, Creature roster, By item, My loot and Group rolls.
- Dungeon, boss/trash/rare/unclassified, item-type and text filters.
- Market/unit = saved auction median; Vendor/unit = independent client
  vendor price, saved cache, snapshot metadata or bank metadata.
  No substitution between the two. Auction prices are not sale proceeds;
  binding can prevent an item from being sold.
- Seen = quantity observed, including previously recorded explicit
  dungeon sources. It is not the number killed or items won.
- Kills = successful encounter count when present, otherwise distinct
  readable creature death events. These streams are never summed.
  Blank/-- = unavailable, not zero. Earlier kill counts cannot be
  reconstructed from loot. Kill tracking starts on installation.
- [B] boss, [T] trash, [R] rare, [?] unclassified. * = reference only.
  Reference creatures are not personal observations. Unlisted named
  creatures in a reference dungeon are provisionally treated as trash;
  later encounter evidence can update the classification.
- Click creature/dungeon name to open the world map with an approximate
  entrance/approach marker. Click an item to find its observed sources.
  Map clicks are disabled in combat. The marker is not a persistent
  waypoint or a claim about monster spawn coordinates.
- Initial reference catalog: the seven dungeons in the approved draft
  plus Razorfen Kraul. Other instances still collect observations;
  an unsupported entrance reports that its reference is unavailable.
- Dalaran entrance uses Alterac Mountains (corrected from HTML draft).
  The Hall of Thanes and Wetlands approach coordinates are approximate.
- Outdoor Monsters, Herbs, Mining, Trade Goods, Bags, Bank, Loot and
  auction functions retain their existing behavior. This update does
  not change the taint logging configuration.

DIAGNOSTICS
/mdungeon status
Reports registered kill events, readable deaths, successful encounters,
duplicates, unreadable events and capture errors. Forever restrictions
can prevent some events or identities from being exposed. No combat-log
access or attempt to bypass protected/secret values is used.

VALIDATION
10 Lua files compiled with Lua 5.4; 51 simulated client checks passed.
Tested with a read-only copy of the supplied SavedVariables: 72 existing
source-item records, 35 observed creatures and all five main Gnomeregan
bosses retained. Original DB and ZIP unchanged. The simulation tested
price independence, filters, search, kill/loot deduplication, map pins,
and original Monsters columns. Actual Forever client testing is still
required (including native rendering, taint behavior and event coverage).

REFERENCES
https://worldofwarcraft.blizzard.com/en-us/news/24301455
https://www.almostgaming.com/forever/dungeon-entrance-locations/
https://endgametools.com/en/wow-forever/dungeons/razorfen-kraul
https://warcraft.wiki.gg/wiki/ENCOUNTER_END
https://wowlua.dev/api/C_EncounterInfo
