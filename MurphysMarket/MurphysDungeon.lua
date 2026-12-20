-- Dungeon observations and personal receipts are independent evidence streams.
-- 0.0.4: independent market/vendor prices, creature roster and confirmed kill evidence.
-- 0.0.3: capture readable loot-source IDs while the window is available; never
-- require a unit name, receipt, roll win, coordinates, or a combat-log event.
-- GUIDs are session-local deduplication keys only, never persisted by this recorder.
-- Group rolls have no documented corpse identifier: retain them separately.
local f=CreateFrame('Frame')
local db,active=nil,nil
local seen,sourceSeen,rollSeen,requestedItems={},{},{},{}
local diagnostics={deathEvents=0,deathDuplicates=0,deathUnreadable=0,bossEvents=0,bossDuplicates=0,registration={},windows=0,slots=0,sources=0,unreadable=0,receipts=0,secretChat=0,rolls=0,errors=0}
local function public(v) return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v)) end
local function text(v) return public(v) and type(v)=='string' and v~='' end
local function number(v) return public(v) and type(v)=='number' and v==v and v<math.huge and v>0 end
local function sync()
 if not db then return end
 local name,kind,_,_,_,_,_,id=GetInstanceInfo()
 if not text(name) or not public(kind) then return end
 if kind~='party' then active=nil; return end
 local key=tostring(number(id) and id or name)..':'..name
 if active and active.key==key then return active end
 active={key=key,name=name,started=time(),last=time(),items={}}
 table.insert(db.sessions,active)
 rollSeen={}
 return active
end
local function itemID(link) return text(link) and tonumber(link:match('item:(%d+)')) or nil end
local function linkName(link,id) return text(link) and link:match('|h%[(.-)%]|h') or ('Item '..id) end
local function sourceID(g)
 if not text(g) then return end
 local kind,id=g:match('^([^-]+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-')
 if kind=='Creature' or kind=='Vehicle' then return kind,tonumber(id) end
end
local function liveName(g)
 -- Only accept names bound to the same readable source GUID. Never compare secrets.
 if UnitGUID and UnitName then
  for _,unit in ipairs({'target','mouseover'}) do
   local ok,ug=pcall(UnitGUID,unit)
   if ok and text(ug) and ug==g then
    local good,n=pcall(UnitName,unit); if good and text(n) then return n end
   end
  end
 end
 if UnitNameFromGUID then
  local ok,n=pcall(UnitNameFromGUID,g); if ok and text(n) then return n end
 end
end
local function resolveName(id,kind,known)
 if text(known) and not known:match('^%a+ #%d+$') then return known end
 -- Optional local QuestieDB public API (no bundled database, no dependency).
 if NpcDB and type(NpcDB.Get)=='function' then
  local ok,n=pcall(NpcDB.Get,id,'name'); if ok and text(n) then return n end
 end
 local ref=MurphysDungeonReferenceNPC(id); if ref then return ref.name end
 return (kind or 'Creature')..' #'..id
end
local function notify()
 if MurphysAdvisorDungeonChanged then MurphysAdvisorDungeonChanged() end
end
local function capture()
 local visit=sync(); if not visit then return end
 diagnostics.windows=diagnostics.windows+1
 if not GetNumLootItems or not GetLootSlotInfo or not GetLootSlotLink or not GetLootSourceInfo then return end
 local count=GetNumLootItems(); if not number(count) then return end
 local batch={}
 for i=1,count do
  local link=GetLootSlotLink(i); local id=itemID(link)
  if id then
   diagnostics.slots=diagnostics.slots+1
   local _,name,qty=GetLootSlotInfo(i)
   if not text(name) then name=linkName(link,id) end
   local raw={GetLootSourceInfo(i)}; local found=false
   for j=1,#raw,2 do
    local g,n=raw[j],raw[j+1]; local kind,npc=sourceID(g)
    if npc and number(n) then
     found=true
     local key=visit.key..'\031'..g..'\031'..id
     local v=batch[key]
     if not v then v={npc=npc,kind=kind,name=liveName(g),id=id,item=name,quantity=0}; batch[key]=v end
     v.quantity=v.quantity+n
    end
   end
   if not found then diagnostics.unreadable=diagnostics.unreadable+1 end
  end
 end
 local changed=false
 for key,v in pairs(batch) do
  local prev=sourceSeen[key] or 0
  local k=visit.name..'\031'..v.kind..'\031'..v.npc..'\031'..v.id
  local r=db.drops[k]
  if v.name and r and r.name~=v.name then r.name=v.name; changed=true end
  if v.quantity>prev then
   if not r then r={zone=visit.name,kind=v.kind,npc=v.npc,id=v.id,item=v.item,quantity=0}; db.drops[k]=r end
   if v.name then r.name=v.name end
   r.quantity=r.quantity+v.quantity-prev; r.last=time()
   sourceSeen[key]=v.quantity; diagnostics.sources=diagnostics.sources+1; changed=true
  end
 end
 if changed then visit.last=time(); notify() end
end
-- Match Blizzard's localized self-receipt formats, including numbered placeholders.
local function formatPattern(fmt)
 if not text(fmt) then return end
 local out={'^'}; local i=1
 while i<=#fmt do
  local ch=fmt:sub(i,i)
  if ch=='%' then
   local token=fmt:sub(i):match('^(%%%d+%$[sd])') or fmt:sub(i):match('^(%%[sd%%])')
   if token then
    local spec=token:sub(-1); out[#out+1]=spec=='s' and '.-' or spec=='d' and '(%d+)' or '%%'; i=i+#token
   else out[#out+1]='%%'; i=i+1 end
  else out[#out+1]=ch:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])','%%%1'); i=i+1 end
 end
 out[#out+1]='$'; return table.concat(out)
end
local function selfReceipt(msg,lootOnly)
 local count=tonumber(msg:match('|h|r%s*[xX]%s*(%d+)') or msg:match('|h%s*[xX]%s*(%d+)'))
 local keys=lootOnly and {'LOOT_ITEM_SELF_MULTIPLE','LOOT_ITEM_SELF'} or {'LOOT_ITEM_SELF_MULTIPLE','LOOT_ITEM_PUSHED_SELF_MULTIPLE','LOOT_ITEM_SELF','LOOT_ITEM_PUSHED_SELF'}
 for _,key in ipairs(keys) do
  local pat=formatPattern(_G[key]); local match=pat and msg:match(pat)
  if match then return true,count or tonumber(match) or 1 end
 end
 if msg:find('^You receive loot:') or (not lootOnly and msg:find('^You receive item:')) then return true,count or 1 end
end
-- Shared with the world-map receipt recorder; do not require a readable sender GUID.
function MurphysParseSelfLootReceipt(msg,lootOnly)
 if not text(msg) then return end
 local own,qty=selfReceipt(msg,lootOnly); if not own or not number(qty) then return end
 local id=itemID(msg); if id then return id,qty,linkName(msg,id) end
end
local function receipt(...)
 local visit=sync(); if not visit then return end
 local msg=...; local line=select(11,...)
 if not text(msg) then diagnostics.secretChat=diagnostics.secretChat+1; return end
 local id,qty=MurphysParseSelfLootReceipt(msg); if not id then return end
 local now=GetTime()
 for k,t in pairs(seen) do if now-t>120 then seen[k]=nil end end
 if number(line) and seen[line] then return end
 if not number(qty) then return end
 if number(line) then seen[line]=now end
 local a=visit.items[id] or {id=id,name=linkName(msg,id),quantity=0}
 a.quantity=a.quantity+qty; visit.items[id]=a; visit.last=time(); diagnostics.receipts=diagnostics.receipts+1
 notify()
end
local function roll(rollID)
 local visit=sync(); if not visit or not number(rollID) or not GetLootRollItemLink then return end
 local link=GetLootRollItemLink(rollID); local id=itemID(link); if not id then return end
 local key=visit.key..'\031'..rollID
 if rollSeen[key] then return end
 rollSeen[key]=true
 local k=visit.name..'\031'..id
 local a=db.rolls[k] or {zone=visit.name,id=id,item=linkName(link,id),quantity=0}
 a.quantity=a.quantity+1; db.rolls[k]=a; diagnostics.rolls=diagnostics.rolls+1; visit.last=time(); notify()
end
local function safe(fn,...)
 local ok,err=pcall(fn,...)
 if not ok then
  diagnostics.errors=diagnostics.errors+1
  if text(err) then diagnostics.lastError=err:sub(1,240) end
 end
end
-- Death evidence uses only documented public events. Never inspect the restricted combat log.
-- GUID deduplication is local to this login, and GUIDs are never saved.
local deathSeen,encounterLast,encounterAttempts={},{},{}
local function zoneName(z) return MurphysDungeonCanonicalZone(z) end
local function publicTable(v) return public(v) and type(v)=='table' and (not canaccesstable or canaccesstable(v)) end
local function deathKey(zone,kind,npc) return zone..'\031'..kind..'\031'..npc end
local function bossKey(zone,name) return zone..'\031'..name end
local function death(g)
 local visit=sync(); if not visit then return end
 if not text(g) then diagnostics.deathUnreadable=diagnostics.deathUnreadable+1; return end
 local kind,npc=sourceID(g); if not npc or not number(npc) then return end
 if deathSeen[g] then diagnostics.deathDuplicates=diagnostics.deathDuplicates+1; return end
 deathSeen[g]=true
 local z=zoneName(visit.name); local key=deathKey(z,kind,npc)
 local r=db.deaths[key] or {zone=z,kind=kind,npc=npc,count=0}
 local name=liveName(g); if name then r.name=name end
 r.count=r.count+1; r.last=time(); db.deaths[key]=r
 diagnostics.deathEvents=diagnostics.deathEvents+1; notify()
end
local function beginEncounter(id)
 local v=sync(); if not v or not number(id) then return end
 encounterAttempts[zoneName(v.name)..'\031'..id]={visit=v,counted=false,started=true}
end
local function endEncounter(id,name,_,_,success,units)
 local v=sync(); if not v then return end
 if not number(id) or not text(name) or not public(success) then return end
 local z=zoneName(v.name); local k=z..'\031'..id
 local attempt=encounterAttempts[k]
 if success~=1 then encounterAttempts[k]=nil; return end
 if attempt and attempt.visit==v and attempt.counted and (attempt.started or GetTime()-(attempt.at or 0)<3) then diagnostics.bossDuplicates=diagnostics.bossDuplicates+1; return end
 local previous=encounterLast[k]
 if not attempt and previous and previous.visit==v and GetTime()-previous.at<3 then diagnostics.bossDuplicates=diagnostics.bossDuplicates+1; return end
 -- Prefer an exact encounter name; a single named boss unit may supply a missing NPC ID.
 -- Do not attribute all units of a multi-boss encounter to one creature.
 local bossName=MurphysDungeonReferenceName(name); local npc
 local exact,only,count=nil,nil,0
 if publicTable(units) then for _,u in ipairs(units) do
  if publicTable(u) and number(u.creatureID) and text(u.creatureName) then
   count=count+1; only=u
   if MurphysDungeonReferenceName(u.creatureName)==bossName then exact=u end
  end
 end end
 if exact then npc=exact.creatureID
 elseif count==1 and only and MurphysDungeonReferenceClass(z,bossName,nil)~='Boss' and MurphysDungeonReferenceClass(z,bossName,nil)~='Rare' then
  bossName=MurphysDungeonReferenceName(only.creatureName); npc=only.creatureID
 end
 local key=bossKey(z,bossName); local r=db.bossKills[key] or {zone=z,name=bossName,count=0,encounterID=id}
 if npc then r.npc=npc; db.bossNPCs[z..'\031'..npc]=bossName end
 r.count=r.count+1; r.last=time(); db.bossKills[key]=r
 encounterAttempts[k]={visit=v,counted=true,started=attempt and attempt.visit==v and attempt.started or false,at=GetTime()}; encounterLast[k]={visit=v,at=GetTime()}
 diagnostics.bossEvents=diagnostics.bossEvents+1; notify()
end
local events={'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','ZONE_CHANGED_NEW_AREA','CHAT_MSG_LOOT','LOOT_READY','LOOT_OPENED','START_LOOT_ROLL','ENCOUNTER_START','ENCOUNTER_END','UNIT_DIED','PARTY_KILL'}
for _,e in ipairs(events) do local ok=pcall(f.RegisterEvent,f,e); diagnostics.registration[e]=ok end
f:SetScript('OnEvent',function(_,e,...)
 if e=='PLAYER_LOGIN' then
  MurphysDungeonDB=MurphysDungeonDB or {}; db=MurphysDungeonDB
  db.sessions=db.sessions or {}; db.drops=db.drops or {}; db.rolls=db.rolls or {}
  db.deaths=db.deaths or {}; db.bossKills=db.bossKills or {}; db.bossNPCs=db.bossNPCs or {}; db.vendorPrices=db.vendorPrices or {}
  db.killTrackingSince=db.killTrackingSince or time(); safe(sync)
 elseif e=='CHAT_MSG_LOOT' then safe(receipt,...)
 elseif e=='LOOT_READY' or e=='LOOT_OPENED' then safe(capture)
 elseif e=='START_LOOT_ROLL' then safe(roll,...)
 elseif e=='ENCOUNTER_START' then safe(beginEncounter,...)
 elseif e=='ENCOUNTER_END' then safe(endEncounter,...)
 elseif e=='UNIT_DIED' then safe(death,...)
 elseif e=='PARTY_KILL' then local _,g=...; safe(death,g)
 else safe(sync) end
end)

-- Valuation streams are deliberately independent. Zero vendor value is valid; nil is unknown.
local function nonnegative(v) return public(v) and type(v)=='number' and v==v and v>=0 and v<math.huge end
local function valuationContext()
 local market=MurphysMarketDB; local key=GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown')
 local snap=market and market.markets and market.markets[key]; local bank={}
 for _,c in pairs(MurphysBagsDB and MurphysBagsDB.bankCache or {}) do
  if type(c)=='table' then for _,r in pairs(c.items or {}) do
   if type(r)=='table' and number(r.id) and nonnegative(r.vendor) then bank[r.id]=r.vendor end
  end end
 end
 return {items=snap and snap.items or {},bank=bank,cache={}}
end
local function valuation(id,ctx)
 if ctx.cache[id] then return ctx.cache[id] end
 local m=ctx.items[id]; local price=m and m.medianBuyout
 local a={market=number(price) and math.max(1,math.floor(price+.5)) or nil,listings=m and m.buyoutListings or nil}
 local fn=(C_Item and C_Item.GetItemInfo) or GetItemInfo
 if fn then
  local ok,name,_,_,_,_,_,_,_,_,_,vendor,_,_,bind=pcall(fn,id)
  if ok and text(name) and nonnegative(vendor) then
   a.vendor=math.floor(vendor+.5); a.vendorSource='Client item metadata'; if db and db.vendorPrices then db.vendorPrices[id]=a.vendor end
  end
  if ok and public(bind) and bind==1 then a.bindOnPickup=true end
 end
 if a.vendor==nil and db and db.vendorPrices and nonnegative(db.vendorPrices[id]) then a.vendor=db.vendorPrices[id]; a.vendorSource='Saved vendor cache' end
 if a.vendor==nil and m and nonnegative(m.vendorPrice) then a.vendor=m.vendorPrice; a.vendorSource='Auction snapshot item metadata' end
 if a.vendor==nil and nonnegative(ctx.bank[id]) then a.vendor=ctx.bank[id]; a.vendorSource='Bank item metadata' end
 if a.vendor==nil and not requestedItems[id] and C_Item and C_Item.RequestLoadItemDataByID then requestedItems[id]=true; pcall(C_Item.RequestLoadItemDataByID,id) end
 ctx.cache[id]=a; return a
end
local function priced(row,ctx)
 local v=valuation(row.id,ctx)
 row.market=v.market; row.vendor=v.vendor; row.vendorSource=v.vendorSource; row.listings=v.listings; row.bindOnPickup=v.bindOnPickup
 return row
end
function MurphysDungeonAdvice()
 local by,ctx={},valuationContext()
 for _,s in ipairs(db and db.sessions or {}) do for id,it in pairs(s.items or {}) do
  local z=zoneName(s.name); local k=z..'\031'..id; local a=by[k]
  if not a then a=priced({id=id,name=it.name,zone=z,source='Personal receipt',qty=0},ctx); by[k]=a end
  a.qty=a.qty+it.quantity
 end end
 local out={}; for _,a in pairs(by) do out[#out+1]=a end; return out
end
local function creatureClass(z,name,npc)
 local learned=db and db.bossNPCs and npc and db.bossNPCs[z..'\031'..npc]
 local canonical=MurphysDungeonReferenceName(learned or name)
 local class=MurphysDungeonReferenceClass(z,canonical,npc)
 if learned then return class=='Rare' and 'Rare' or 'Boss',canonical end
 if db and db.bossKills and db.bossKills[bossKey(z,canonical)] then class=class=='Rare' and 'Rare' or 'Boss' end
 if npc and MurphysMapDB and MurphysMapDB.rareIDs and MurphysMapDB.rareIDs[npc] and class~='Boss' then class='Rare' end
 if not class and npc and MurphysDungeonReference(z) and canonical and not canonical:match('^%a+ #%d+$') then class='Trash' end
 return class or 'Unclassified',canonical
end
-- Roster and loot rows share stable creature identities. A reference entry is never evidence.
function MurphysDungeonCreatureAdvice(includeRefs)
 local by,ctx={},valuationContext()
 local function get(zone,kind,npc,name,observed)
  local z=zoneName(zone)
  if npc then name=resolveName(npc,kind,name) end
  local class,canonical=creatureClass(z,name,npc)
  -- Known boss / rare names also connect roster-only records to matching observed NPCs.
  local key=(class=='Boss' or class=='Rare') and bossKey(z,canonical) or deathKey(z,kind,npc)
  local c=by[key]
  if not c then c={key=key,name=canonical,zone=z,npc=npc,kind=kind,class=class,reference=not observed,drops={},dropCount=0}; by[key]=c end
  if observed then c.reference=false end
  if c.name:match('^%a+ #%d+$') and not canonical:match('^%a+ #%d+$') then c.name=canonical end
  if npc then c.npc=npc end
  return c
 end
 local function add(zone,kind,npc,name,id,item,qty)
  if type(zone)~='string' or not number(npc) or not number(id) or not number(qty) then return end
  local c=get(zone,kind,npc,name,true)
  local a=c.drops[id]
  if not a then a=priced({id=id,source=item or ('Item '..id),qty=0},ctx); c.drops[id]=a; c.dropCount=c.dropCount+1 end
  a.qty=a.qty+qty; c.qty=(c.qty or 0)+qty
 end
 -- Recover only explicitly attributed historical observations. Never infer kill counts from loot.
 for _,r in ipairs(MurphysMapDB and MurphysMapDB.observations or {}) do
  if r.instance and (r.kind=='Creature' or r.kind=='Vehicle') then
   local _,npc=sourceID(r.guid); npc=npc or r.sourceID
   if npc then for _,it in ipairs(r.items or {}) do add(r.instance,r.kind,npc,r.name,it.id,it.name,it.quantity) end end
  end
 end
 for _,r in pairs(db and db.drops or {}) do add(r.zone,r.kind,r.npc,r.name,r.id,r.item,r.quantity) end
 for _,r in pairs(db and db.deaths or {}) do
  local c=get(r.zone,r.kind,r.npc,r.name,true); c.deathCount=(c.deathCount or 0)+r.count
 end
 for _,r in pairs(db and db.bossKills or {}) do
  local c=get(r.zone,'Creature',r.npc,r.name,true); c.encounterCount=r.count
 end
 if includeRefs then for z in pairs(MurphysDungeonReferenceNames()) do
  local ref=MurphysDungeonReference(z)
  for _,n in ipairs(ref.bosses) do get(z,'Creature',nil,n,false) end
  for _,n in ipairs(ref.rares) do get(z,'Creature',nil,n,false) end
 end end
 local out={}
 for _,c in pairs(by) do
  -- Two evidence streams can overlap. Prefer confirmed encounter totals for bosses;
  -- otherwise show distinct readable death events. Never sum the streams.
  c.kills=c.encounterCount or c.deathCount
  c.killSource=c.encounterCount and 'Successful encounters' or c.deathCount and 'Distinct readable death events' or nil
  out[#out+1]=c
 end
 return out
end
function MurphysDungeonMonsterAdvice(includeRefs)
 local out={}
 for _,c in ipairs(MurphysDungeonCreatureAdvice(includeRefs)) do
  local function row(a)
   local v={}; if a then for k,x in pairs(a) do v[k]=x end end
   v.key=c.key; v.name=c.name; v.zone=c.zone; v.npc=c.npc; v.class=c.class; v.reference=c.reference; v.kills=c.kills; v.killSource=c.killSource
   out[#out+1]=v
  end
  for _,a in pairs(c.drops) do row(a) end
  if not next(c.drops) and (includeRefs or not c.reference) then row() end
 end
 return out
end
function MurphysDungeonRollAdvice()
 local out,ctx={},valuationContext()
 for _,r in pairs(db and db.rolls or {}) do out[#out+1]=priced({id=r.id,name=r.item,zone=zoneName(r.zone),source='Source unknown',qty=r.quantity},ctx) end
 return out
end
function MurphysDungeonNames()
 local names=MurphysDungeonReferenceNames()
 for _,s in ipairs(db and db.sessions or {}) do if s.name then names[zoneName(s.name)]=true end end
 for _,r in pairs(db and db.drops or {}) do names[zoneName(r.zone)]=true end
 for _,r in pairs(db and db.rolls or {}) do names[zoneName(r.zone)]=true end
 for _,r in pairs(db and db.deaths or {}) do names[zoneName(r.zone)]=true end
 for _,r in pairs(db and db.bossKills or {}) do names[zoneName(r.zone)]=true end
 for _,r in ipairs(MurphysMapDB and MurphysMapDB.observations or {}) do if r.instance then names[zoneName(r.instance)]=true end end
 return names
end
SLASH_MURPHYDUNGEON1='/mdungeon'
SlashCmdList.MURPHYDUNGEON=function(msg)
 if not db then return end
 if (msg or ''):lower():match('^%s*status%s*$') then
  print("Murphy's Dungeon | "..#db.sessions..' saved visits; '..#MurphysDungeonMonsterAdvice()..' monster/item rows; '..#MurphysDungeonRollAdvice()..' roll rows.')
  print(string.format('This login: %d loot events, %d item slots, %d new source observations, %d slots without readable creature source.',diagnostics.windows,diagnostics.slots,diagnostics.sources,diagnostics.unreadable))
  print(string.format('%d personal receipts, %d unreadable chat events, %d group rolls, %d capture errors.',diagnostics.receipts,diagnostics.secretChat,diagnostics.rolls,diagnostics.errors))
  print(string.format('%d successful encounters; %d readable creature deaths; %d duplicate death events; %d unreadable death events.',diagnostics.bossEvents,diagnostics.deathEvents,diagnostics.deathDuplicates,diagnostics.deathUnreadable))
  local supported={}; for _,event in ipairs({'ENCOUNTER_START','ENCOUNTER_END','UNIT_DIED','PARTY_KILL'}) do supported[#supported+1]=event..'='..(diagnostics.registration[event] and 'registered' or 'unavailable') end; print(table.concat(supported,' | '))
  if diagnostics.lastError then print('Last capture error: '..diagnostics.lastError) end
  return
 end
 sync(); local s=active or db.sessions[#db.sessions]; if not s then print('Murphy: no dungeon observations yet.'); return end
 print(s.name..' - '..(active and 'recording' or 'last visit'))
 local n=0; for _,a in pairs(s.items or {}) do n=n+1; print(a.name..' x'..a.quantity) end
 print(n..' distinct received items; '..#db.sessions..' recorded visits. /mdungeon status for capture diagnostics.')
end
