-- Reference labels only, never observations or kills. Initial catalog: approved draft plus Razorfen Kraul.
-- Entrance approach coordinates: https://www.almostgaming.com/forever/dungeon-entrance-locations/
-- Dalaran zone corrected using https://worldofwarcraft.blizzard.com/en-us/news/24301455
-- RFK: https://endgametools.com/en/wow-forever/dungeons/razorfen-kraul
local catalog={
 ["Gnomeregan"]={mapID=1426,altMapID=27,x=0.244,y=0.39799999999999996,mapName="Dun Morogh",note="Above-ground gate; portal is farther inside.",bosses={"Grubbis","Mekgineer Thermaplugg","Crowd Pummeler 9-60","Electrocutioner 6000","Viscous Fallout"},rares={"Dark Iron Ambassador"}},
 ["City of Dalaran"]={mapID=1416,altMapID=25,x=0.08,y=0.612,mapName="Alterac Mountains",note="Lakeside sewer approach; key may be required.",bosses={"Shade of the Archmage","Atrexis the Grave Knight","Arcane Anomaly","Fel Ancient","Mana Devourer","Arcanic Enigma","Unstable Sentinel","Mana Wraith"},rares={"Lyn the Ignored"}},
 ["Shadowfang Keep"]={mapID=1421,altMapID=21,x=0.366,y=0.6559999999999999,mapName="Silverpine Forest",note="Entrance approach.",bosses={"Rethilgore","Razorclaw the Butcher","Baron Silverlaine","Commander Springvale","Odo the Blindwatcher","Fenrus the Devourer","Wolf Master Nandos","Archmage Arugal"},rares={"Deathsworn Captain"}},
 ["Deadmines"]={mapID=1436,altMapID=52,x=0.42200000000000004,y=0.826,mapName="Westfall",note="Entrance through Moonbrook.",bosses={"Rhahk'Zor","Sneed's Shredder","Sneed","Gilnid","Mr. Smite","Cookie","Captain Greenskin","Edwin VanCleef"},rares={"Miner Johnson"}},
 ["Stormwind Stockade"]={mapID=1453,altMapID=84,x=0.516,y=0.6940000000000001,mapName="Stormwind City",note="Entrance approach.",bosses={"Targorr the Dread","Kam Deepfury","Hamhock","Bazil Thredd","Dextren Ward"},rares={"Bruegal Ironknuckle"}},
 ["The Hall of Thanes"]={mapID=1455,altMapID=87,x=0.42,y=0.55,mapName="Ironforge",note="High Seat approach; portal is beneath Ironforge.",bosses={"Faldrim Anvilmar","Magmatus","Plunder","Durgen Dirgehammer"},rares={}},
 ["Excavation Site: Wetlands"]={mapID=1437,altMapID=56,x=0.478,y=0.563,mapName="Wetlands",note="Highland approach.",bosses={"Saltspine","Shadetooth","Highland Horror","Relic Guardian"},rares={}},
 ["Razorfen Kraul"]={mapID=1413,altMapID=10,x=0.423,y=0.899,mapName="The Barrens",note="Approximate portal approach in southern Barrens.",bosses={"Roogug","Aggem Thorncurse","Death Speaker Jargba","Overlord Ramtusk","Agathelos the Raging","Charlga Razorflank"},rares={"Blind Hunter","Earthcaller Halmgar"}},
}
local aliases={["The Deadmines"]="Deadmines",["The Stockade"]="Stormwind Stockade",["Stockade"]="Stormwind Stockade",["Hall of Thanes"]="The Hall of Thanes",["Excavation Site"]="Excavation Site: Wetlands"}
local npcReference={
 [255072]={name="Dark Caster",class="Trash"},
 [247016]={name="Suffused Treant",class="Trash"},
 [247003]={name="Seeking Remnant",class="Trash"},
 [246664]={name="Fragmented Sentry",class="Trash"},
 [246683]={name="Mana Phantom",class="Trash"},
 [246020]={name="Shade of the Archmage",class="Boss"},
 [246990]={name="Phantasm",class="Trash"},
 [246993]={name="Mana Stalker",class="Trash"},
 [255069]={name="Fallen Warrior",class="Trash"},
 [3862]={name="Slavering Worg",class="Trash"},
 [3853]={name="Shadowfang Moonwalker",class="Trash"},
 [3855]={name="Shadowfang Darksoul",class="Trash"},
 [3863]={name="Lupine Horror",class="Trash"},
 [255066]={name="Fallen Mage",class="Trash"},
 [246992]={name="Arcane Echo",class="Trash"},
 [6224]={name="Leprous Machinesmith",class="Trash"},
 [7361]={name="Grubbis",class="Boss"},
 [6219]={name="Corrosive Lurker",class="Trash"},
 [6206]={name="Caverndeep Burrower",class="Trash"},
 [7800]={name="Mekgineer Thermaplugg",class="Boss"},
 [6207]={name="Caverndeep Ambusher",class="Trash"},
 [6329]={name="Irradiated Pillager",class="Trash"},
 [6215]={name="Chomper",class="Trash"},
 [6232]={name="Arcane Nullifier X-21",class="Trash"},
 [6234]={name="Mechanized Guardian",class="Trash"},
 [6226]={name="Mechano-Flamewalker",class="Trash"},
 [7603]={name="Leprous Assistant",class="Trash"},
 [6227]={name="Mechano-Frostwalker",class="Trash"},
 [6233]={name="Mechanized Sentry",class="Trash"},
 [6229]={name="Crowd Pummeler 9-60",class="Boss"},
 [6212]={name="Dark Iron Agent",class="Trash"},
 [6235]={name="Electrocutioner 6000",class="Boss"},
 [7079]={name="Viscous Fallout",class="Boss"},
 [6222]={name="Leprous Technician",class="Trash"},
 [6211]={name="Caverndeep Reaver",class="Trash"},
}
-- Common classic boss/rare NPC IDs for roster entries, independent of loot observations.
local classicBossNPCs={
 [644]="Rhahk'Zor",[642]="Sneed's Shredder",[643]="Sneed",[1763]="Gilnid",[646]="Mr. Smite",[645]="Cookie",[647]="Captain Greenskin",[639]="Edwin VanCleef",
 [3914]="Rethilgore",[3886]="Razorclaw the Butcher",[3887]="Baron Silverlaine",[4278]="Commander Springvale",[4279]="Odo the Blindwatcher",[4274]="Fenrus the Devourer",[3927]="Wolf Master Nandos",[4275]="Archmage Arugal",
 [1696]="Targorr the Dread",[1666]="Kam Deepfury",[1717]="Hamhock",[1716]="Bazil Thredd",[1663]="Dextren Ward",
 [6168]="Roogug",[4424]="Aggem Thorncurse",[4428]="Death Speaker Jargba",[4420]="Overlord Ramtusk",[4422]="Agathelos the Raging",[4421]="Charlga Razorflank",
}
local classicRareNPCs={[3586]="Miner Johnson",[1720]="Bruegal Ironknuckle",[6228]="Dark Iron Ambassador",[4425]="Blind Hunter",[4842]="Earthcaller Halmgar"}
for id,name in pairs(classicBossNPCs) do if not npcReference[id] then npcReference[id]={name=name,class="Boss"} end end
for id,name in pairs(classicRareNPCs) do if not npcReference[id] then npcReference[id]={name=name,class="Rare"} end end
local nameAliases={ ["Magmatus"]="Magmatus",["Infurnus"]="Magmatus",["Crowd Pummeler 9-60"]="Crowd Pummeler 9-60",["Crowd Pummeler 9-60 (Boss)"]="Crowd Pummeler 9-60" }
function MurphysDungeonCanonicalZone(zone) return aliases[zone] or zone end
function MurphysDungeonReference(zone) return catalog[MurphysDungeonCanonicalZone(zone)] end
function MurphysDungeonReferenceNames() local t={} for z in pairs(catalog) do t[z]=true end return t end
function MurphysDungeonReferenceNPC(id) return npcReference[id] end
function MurphysDungeonReferenceName(name) return nameAliases[name] or name end
function MurphysDungeonReferenceClass(zone,name,npc)
 name=MurphysDungeonReferenceName(name)
 local r=MurphysDungeonReference(zone)
 if r then
  for _,n in ipairs(r.bosses) do if name==n then return 'Boss' end end
  for _,n in ipairs(r.rares) do if name==n then return 'Rare' end end
 end
 local ref=npcReference[npc]
 if ref then return ref.class end
end
