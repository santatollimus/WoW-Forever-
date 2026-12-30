local A = {}; ABR = A
A.frames = {}; A.order = {}; A.edit = false
local function copy(t) local r={} for k,v in pairs(t) do r[k]=type(v)=='table' and copy(v) or v end return r end
A.copy=copy
function A.safe(fn,...) if type(fn)~='function' then return end local ok,a,b,c,d,e=pcall(fn,...) if ok then return a,b,c,d,e end end
function A.public(v) return not (issecretvalue and issecretvalue(v)) end
function A.rgb(s) s=(s or '#ffffff'):gsub('#',''); return (tonumber(s:sub(1,2),16) or 255)/255,(tonumber(s:sub(3,4),16) or 255)/255,(tonumber(s:sub(5,6),16) or 255)/255 end
function A.hex(r,g,b) return string.format('#%02X%02X%02X',math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5)) end
function A.say(s) print('|cffb49affABR:|r '..s) end
function A.combat() return InCombatLockdown and InCombatLockdown() end
local defaults={}
local function convert(d)
 d.x=math.floor(d.x*1920/1100+.5);d.w=math.floor(d.w*1920/1100+.5)
 d.y=math.floor(d.y*1080/700+.5);d.h=math.floor(d.h*1080/700+.5)
 d.font=math.floor(d.font*1080/700+.5)
end
local function classify(e)
 if e.group then return e.group end
 if e.text=='Chat Box' then return 'chat' elseif e.text=='ACTION BAR AREA' then return 'actions' elseif e.text=='BUTTONS' then return 'menu' elseif e.text=='SPACE' then return 'space' end
 if e.x>=710 then return 'target' end
 return 'P'..(math.floor((e.x-10)/140)+1+(e.y>=50 and 5 or 0))
end
for _,e in ipairs(ABRLayout.elements) do
 local d=copy(e); d.group=classify(e); d.label=d.group..' / '..e.text; d.opacity=1; d.bgOpacity=0; d.fgOpacity=1; d.textOpacity=1; d.guideOpacity=.6; d.autoPower=true; d.tooltips=true; d.align=(e.text=='HP' or e.text=='MP' or e.text=='BUFFS DEBUFFS') and 'left' or 'center'; d.border='#666b80'; d.thickness=0; d.visible=true; d.font=math.min(e.font,math.max(7,e.h-1)); d.bar='#43885a'
 if e.text=='MP' or e.text=='TARGET MP' then d.bar='#386db8' elseif e.text=='TARGET CASTBAR' then d.bar='#c09a48' end
 convert(d); if e.text=='P10' then d.font=math.min(d.font,13) end; defaults[e.id]=d; A.order[#A.order+1]=e.id
end
-- Add independent nameplates without replacing existing element IDs.
local function add(id,base,group,text,x,y,w,h)
 local d=copy(base);d.id=id;d.group=group;d.text=text;d.label=group..' / '..text;d.x=x;d.y=y;d.w=w;d.h=h;defaults[id]=d;A.order[#A.order+1]=id;return d
end
local hp={};for id,d in pairs(defaults) do if d.text=='HP' or d.text=='TARGET NAME AND HP' then hp[#hp+1]=id end end;table.sort(hp)
for _,id in ipairs(hp) do local d=defaults[id];local g=d.group;local target=g=='target';local offset=target and 48 or 23;local nameH=target and 24 or 20
 for _,e in pairs(defaults) do if e.group==g then e.y=e.y+offset end end
 local n=add('name_'..g,d,g,'NAME',d.x,d.y-nameH-2,d.w,nameH);n.font=target and 18 or 14;n.fill='#25272c';n.color='#dfbd72';n.bgOpacity=.85;n.align='center'
 d.align='center';d.font=target and 18 or 12
end
local focusBase=defaults.e1
for _,id in ipairs({'e3','e1','e2','e46','name_P1'}) do local b=defaults[id];local d=add('focus_'..id,b,'focus',id=='e3' and 'F' or b.text,b.x,b.y+154,b.w,b.h);d.label='focus / '..d.text end
local t=defaults.name_target;local n=add('targettarget_name',t,'targettarget','NAME',t.x,0,t.w,20);n.font=14
-- Personal aura bar: your own buffs and debuffs, movable in /abr edit.
local pa=add('player_auras',defaults.e46,'player','BUFFS DEBUFFS',750,850,413,86);pa.label='player / PERSONAL AURAS'
for _,d in pairs(defaults) do d.depth=65;d.glow=85;d.glowColor='#ffe4a0';d.track='#17191c';d.trackOpacity=.8;if d.text=='MP' or d.text=='TARGET MP' then d.align='center';d.font=12 end end
-- Preserve the Alpha 5 target stack dimensions, but put casting before auras.
local function reorderTarget(elements)
 local aura,cast=elements.e35,elements.e36
 if aura and cast and type(aura.y)=='number' and type(cast.y)=='number' and aura.y<cast.y then
  local gap=math.max(0,cast.y-aura.y-aura.h)
  local y=aura.y;cast.y=y;aura.y=y+cast.h+gap
 end
end
reorderTarget(defaults)
-- Match target HP/power thickness to the normal party layout, not the raid
-- profile. Preserve widths, the nameplate, and the spacing of lower rows.
local function matchTargetBarHeights(elements,party)
 local hp,mp=elements.e17,elements.e16
 local function resize(row,reference,fallback)
  local h=type(reference)=='table' and reference.h or fallback.h
  if type(h)~='number' or h<=0 then h=fallback.h end
  local font=type(reference)=='table' and reference.font or fallback.font
  if type(font)~='number' or font<=0 then font=fallback.font end
  local delta=h-row.h
  row.h=h;row.font=math.min(row.font,font)
  return delta
 end
 local hpDelta=resize(hp,party.e1,defaults.e1)
 mp.y=mp.y+hpDelta
 local mpDelta=resize(mp,party.e2,defaults.e2)
 for _,id in ipairs({'e36','e35'}) do elements[id].y=elements[id].y+hpDelta+mpDelta end
end
matchTargetBarHeights(defaults,defaults)
local function migrateTargetBarHeights(db)
 if db.targetBarHeightVersion==1 then return end
 -- If saved during a raid, recover the stored party dimensions instead.
 local party=db.elements
 if db.raidProfileMode=='raid' then
  local profiles=db.raidProfiles
  party=type(profiles)=='table' and type(profiles.party)=='table' and profiles.party or defaults
 end
 matchTargetBarHeights(db.elements,party)
 db.targetBarHeightVersion=1
end
local md=defaults.name_target
for k,v in pairs({classMarkers=true,questMarkers=true,markerLabels=true,markerTagged=true,markerSize=15,markerGap=3,markerFont=12,markerBorder=1,eliteA='#FF8A00',eliteB='#FFD166',rareA='#C0C0C0',rareB='#F3F4F6',rareEliteA='#AB64E8',rareEliteB='#D7B5FF',questColor='#FFD100',taggedColor='#C0C0C0'}) do md[k]=v end
defaults.e47.label='All primary action bars';defaults.e48.label='Utility / menu action slots';defaults.e47.text='ALL ACTION BARS';defaults.e48.text='UTILITY BAR'
for i=1,3 do local d=add('actionrow'..i,defaults.e47,'actions','Action bar '..i,680,1027-(i-1)*48,561,44);d.label='Action bar '..i end
md.auraBorders=true;md.auraBorderPx=2;md.auraCurse='#A650DB';md.auraDisease='#A67B38';md.auraPoison='#36C74B';md.auraMagic='#3399FF';md.auraOther='#CC3333'
md.taggedBackground='#57585D';md.taggedColor='#D8D8D8'
md.combatHealth=true;md.engagedHealthColor='#B83B36';md.smoothHealthColor=true
A.unitTextDefaults={partyLevels=true,focusLevel=true,targetLevel=true,classColorIndicators=true,classColorNames=true,classColorHealth=true,outOfRangeAlpha=.25,manaAlert=true,manaThreshold=30,manaIntensity=70,damageAlert=true,damageDuration=.3,damageIntensity=85,damageColor="#FF4040",partyManaMode=false}
A.raidDefaults={}
local raidParts={}
for id,d in pairs(defaults) do if d.group:match('^P%d+$') then raidParts[d.group]=raidParts[d.group] or {};raidParts[d.group][d.text]=id end end
for i=11,40 do
 local g='P'..i;raidParts[g]={}
 for _,kind in ipairs({'P1','NAME','HP','MP','BUFFS DEBUFFS'}) do
  local base=defaults[raidParts.P1[kind]];local text=kind=='P1' and g or kind
  local id='raid_'..i..'_'..(kind=='P1' and 'tag' or kind=='BUFFS DEBUFFS' and 'auras' or kind)
  local d=add(id,base,g,text,base.x,base.y,base.w,base.h);raidParts[g][text]=id
 end
end
for i=1,40 do
 local g='P'..i;local col=math.floor((i-1)/5)%4;local row=(i-1)%5+math.floor((i-1)/20)*5
 local x,y=20+col*218,22+row*66
 for kind,id in pairs(raidParts[g]) do
  local d=copy(defaults[id]);d.x=x+30;d.y=y;d.w=180;d.h=18;d.font=12
  if kind==g then d.x=x;d.y=y+18;d.w=28;d.h=20;d.font=12
  elseif kind=='HP' then d.y=y+19;d.h=19
  elseif kind=='MP' then d.y=y+39;d.h=12;d.visible=false
  elseif kind=='BUFFS DEBUFFS' then d.y=y+40;d.h=18 end
  A.raidDefaults[id]=d
  if i>10 then defaults[id]=copy(d) end
 end
end
-- Retired: the unused Chat Box and SPACE placeholders and the P1..P40 tags. They stay in
-- saved settings (nothing else breaks) but are never shown and are left out of the editor.
function A.retired(d)
 return type(d)=='table' and (d.group=='chat' or d.group=='space' or (d.group=='focus' and d.text=='F') or (type(d.group)=='string' and d.group:match('^P%d+$')~=nil and d.text==d.group))
end
do local keep={};for _,id in ipairs(A.order) do if not A.retired(defaults[id]) then keep[#keep+1]=id end end;A.order=keep end
-- Minimal party/raid bars: the name row goes and HP, mana and auras move up into its place.
-- Off in the layout editor, so everything can still be edited.
local focusParts={};for id,d in pairs(defaults) do if d.group=='focus' then focusParts[d.text]=id end end
function A.minimalShift(d)
 if A.edit or not ABRDB or not ABRDB.minimalUnits or type(d.group)~='string' or not (d.group=='focus' or d.group:match('^P%d+$')) then return end
 local parts=d.group=='focus' and focusParts or raidParts[d.group];local n=parts and ABRDB.elements[parts.NAME];local hp=parts and ABRDB.elements[parts.HP]
 if not n or not hp then return end
 if d.text=='NAME' then return 'name' end
 if type(d.y)=='number' and d.y>n.y then return hp.y-n.y end
end
-- Party-only compact layout, including existing saved profiles.
local function compactParty(elements)
 local previousRight
 for i=1,5 do
  local g='P'..i;local parts=raidParts[g]
  local name=elements[parts.NAME]
  if not name then name=copy(defaults[parts.NAME]);elements[parts.NAME]=name end
  local x=previousRight or name.x
  local dx=x-name.x
  for _,id in pairs(parts) do
   local d=elements[id]
   if not d then d=copy(defaults[id]);elements[id]=d end
   d.x=d.x+dx
  end
  -- All three bar edges share the nameplate width and anchor.
  for _,kind in ipairs({'HP','MP'}) do local d=elements[parts[kind]];d.x=x;d.w=name.w end
  elements[parts[g]].visible=false
  previousRight=x+name.w
 end
end
compactParty(defaults)
local function migrateCompactParty(db)
 if db.compactPartyVersion==1 then return end
 db.raidProfiles=db.raidProfiles or {}
 if db.raidProfileMode=='raid' then
  db.raidProfiles.party=db.raidProfiles.party or {}
  compactParty(db.raidProfiles.party)
 else
  compactParty(db.elements)
  if db.raidProfiles.party then compactParty(db.raidProfiles.party) end
 end
 db.compactPartyVersion=1
end
-- Remove the former party-label gutter, preserving every relative offset.
local function alignPartyLeft(elements)
 local name=elements[raidParts.P1.NAME]
 if not name or type(name.x)~='number' then return end
 local dx=-name.x
 for i=1,5 do
  for _,id in pairs(raidParts['P'..i]) do
   local d=elements[id]
   if d and type(d.x)=='number' then d.x=d.x+dx end
  end
 end
end
alignPartyLeft(defaults)
local function migratePartyLeft(db)
 if db.partyLeftVersion==1 then return end
 if db.raidProfileMode~='raid' then alignPartyLeft(db.elements) end
 local profiles=db.raidProfiles
 if profiles and profiles.party then alignPartyLeft(profiles.party) end
 db.partyLeftVersion=1
end
-- Align the party nameplate to the top edge, moving the entire row together.
local function alignPartyTop(elements)
 local name=elements[raidParts.P1.NAME]
 if not name or type(name.y)~='number' then return end
 local dy=-name.y
 for i=1,5 do
  for _,id in pairs(raidParts['P'..i]) do
   local d=elements[id]
   if d and type(d.y)=='number' then d.y=d.y+dy end
  end
 end
end
alignPartyTop(defaults)
local function migratePartyTop(db)
 if db.partyTopVersion==1 then return end
 if db.raidProfileMode~='raid' then alignPartyTop(db.elements) end
 local profiles=db.raidProfiles
 if profiles and profiles.party then alignPartyTop(profiles.party) end
 db.partyTopVersion=1
end
-- Mirror of the party corner: move the whole target block (target + target-of-target)
-- flush into the top-right corner, keeping every piece in place relative to the others.
local function alignTargetRight(elements)
 local right,top=-math.huge,math.huge
 for _,d in pairs(elements) do
  if type(d)=='table' and (d.group=='target' or d.group=='targettarget') and type(d.x)=='number' and type(d.w)=='number' and type(d.y)=='number' then
   right=math.max(right,d.x+d.w);top=math.min(top,d.y)
  end
 end
 if right==-math.huge then return end
 local dx,dy=1920-right,-top
 for _,d in pairs(elements) do
  if type(d)=='table' and (d.group=='target' or d.group=='targettarget') and type(d.x)=='number' and type(d.y)=='number' then d.x=d.x+dx;d.y=d.y+dy end
 end
end
alignTargetRight(defaults)
local function migrateTargetRight(db)
 if db.targetRightVersion==1 then return end
 alignTargetRight(db.elements)
 db.targetRightVersion=1
end
-- Undo alpha.19's saved party inset, once, without touching raid layouts.
local function rollbackPartyInset(db)
 if db.partyInsetVersion~=1 then return end
 if db.raidProfileMode~='raid' then alignPartyLeft(db.elements) end
 local profiles=db.raidProfiles
 if profiles and profiles.party then alignPartyLeft(profiles.party) end
 db.partyInsetVersion=2
end
local function raidMode()
 return IsInRaid() or (A.edit and ABRDB and ABRDB.raidPreview==true)
end
function A.syncRaidProfile()
 local desired=raidMode() and 'raid' or 'party'
 local db=ABRDB;db.raidProfiles=db.raidProfiles or {};local profiles=db.raidProfiles
 if not profiles.party then profiles.party={} end
 if not profiles.raid then profiles.raid=copy(A.raidDefaults) end
 local old=db.raidProfileMode or 'party'
 if old==desired then return end
 for id in pairs(A.raidDefaults) do profiles[old][id]=db.elements[id];db.elements[id]=profiles[desired][id] or copy(desired=='raid' and A.raidDefaults[id] or defaults[id]) end
 db.raidProfileMode=desired
end
A.defaults=defaults
function A.scale() return UIParent:GetWidth()/1920 end
function A.scaleY() return UIParent:GetHeight()/1080 end
local function texture(f,layer) local t=f:CreateTexture(nil,layer); t:SetColorTexture(1,1,1,1); return t end
function A.apply(id)
 if not ABRDB or not ABRDB.elements then return end
 local f=A.frames[id]; local d=ABRDB.elements[id]; if not f or not d then return end
 if A.combat() then A.pending=true; return end
 if A.applyActionGuide then A.applyActionGuide(id) end
 local s,sy=A.scale(),A.scaleY(); f.dynamicX=nil;f.dynamicY=nil;f.dynamicAnchor=nil; f:ClearAllPoints(); local my,mh,mm=d.y,d.h,A.minimalShift(d); if mm=='name' then mh=1 elseif mm then my=d.y-mm end
 f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',d.x*s,-my*sy); f:SetSize(math.max(1,d.w*s),math.max(1,mh*sy)); if A.edit or not A.ready or not d.group:match('^P%d+$') then f:SetAlpha(d.opacity) end; if d.text=='NAME' and (d.group=='focus' or d.group:match('^P%d+$')) then f:SetAlpha(mm=='name' and 0 or (d.opacity or 1)) end; local r,g,b=A.rgb(d.fill); f.bg:SetColorTexture(r,g,b,A.edit and d.guideOpacity or d.bgOpacity)
 f.label:SetFont(STANDARD_TEXT_FONT,math.max(6,d.font*sy),'OUTLINE'); local tr,tg,tb=A.rgb(d.color);f.label:SetTextColor(tr,tg,tb,d.textOpacity); f.label:SetJustifyH(d.align=='left' and 'LEFT' or 'CENTER')
 if f.level then local lw=math.max(34*s,math.min(f:GetWidth()*.24,64*s));f.level:ClearAllPoints();f.level:SetPoint('LEFT',f,'LEFT',6*s,0);f.level:SetSize(lw,f:GetHeight());f.level:SetFont(STANDARD_TEXT_FONT,math.max(6,(d.font-1)*sy),'OUTLINE');f.level:SetJustifyH('LEFT');f.level:SetJustifyV('MIDDLE');f.level:SetTextColor(tr,tg,tb,d.textOpacity) end
 if f.partyCrown then
  local z=math.min(f:GetHeight()-2,12*sy);z=math.max(1,z)
  f.partyCrown:ClearAllPoints();f.partyCrown:SetPoint('LEFT',f,'LEFT',3*s,0);f.partyCrown:SetSize(z,z)
  if f.partyRole then
   -- Minimal hides the name row, so the leader crown (left) and the role icon (right) move onto the HP bar.
   f.roleHome=f.roleHome or f.partyRole:GetParent()
   local parts=raidParts[d.group];local hp=mm=='name' and parts and A.frames[parts.HP];local hd=hp and ABRDB.elements[parts.HP]
   f.partyRole:ClearAllPoints()
   if hp and hd then
    local rz=math.max(1,math.min((hd.h or 12)*sy-2,14*sy))
    f.partyCrown:SetParent((hp.label and hp.label:GetParent()) or hp);f.partyCrown:SetDrawLayer('OVERLAY',7)
    f.partyCrown:ClearAllPoints();f.partyCrown:SetPoint('LEFT',hp,'LEFT',3*s,0);f.partyCrown:SetSize(rz,rz)
    f.partyRole:SetParent((hp.label and hp.label:GetParent()) or hp);f.partyRole:SetDrawLayer('OVERLAY',7)
    f.partyRole:SetPoint('RIGHT',hp,'RIGHT',-3*s,0);f.partyRole:SetSize(rz,rz)
   else
    f.partyCrown:SetParent(f.roleHome)
    f.partyRole:SetParent(f.roleHome);f.partyRole:SetPoint('RIGHT',f,'RIGHT',-3*s,0);f.partyRole:SetSize(z+2*sy,z+2*sy)
   end
  end
 end
 if f.bar then local br,bg,bb=A.rgb(d.bar);local rr,gg,bb2=A.rgb(d.track);f.track:SetColorTexture(rr,gg,bb2,d.trackOpacity);f.bar:SetStatusBarTexture(d.depth>0 and 'Interface\\AddOns\\ABR\\Bar.tga' or 'Interface\\Buttons\\WHITE8X8');f.bar:SetStatusBarColor(br,bg,bb);if d.text=='TARGET NAME AND HP' then f.bar.abrColor={br,bg,bb};f.bar.abrGoal=nil;f.bar:SetScript('OnUpdate',nil) end; local tex=f.bar:GetStatusBarTexture();if tex then tex:SetAlpha(d.fgOpacity) end end
 for k,t in ipairs(f.edges) do t:SetColorTexture(A.rgb(d.border)); local z=d.thickness*s; t:ClearAllPoints(); if k==1 then t:SetPoint('TOPLEFT');t:SetPoint('TOPRIGHT');t:SetHeight(math.max(.01,z)) elseif k==2 then t:SetPoint('BOTTOMLEFT');t:SetPoint('BOTTOMRIGHT');t:SetHeight(math.max(.01,z)) elseif k==3 then t:SetPoint('TOPLEFT');t:SetPoint('BOTTOMLEFT');t:SetWidth(math.max(.01,z)) else t:SetPoint('TOPRIGHT');t:SetPoint('BOTTOMRIGHT');t:SetWidth(math.max(.01,z)) end t:SetShown(z>0) end
 if f.overlay then f.overlay:SetShown(A.edit and not A.retired(d) and (not d.group:match('^P%d+$') or (ABRDB.raidProfileMode=='raid' or tonumber(d.group:sub(2))<=10))); f.overlay:EnableMouse(A.edit and d.group~='actions' and d.group~='menu') end
 if A.retired(d) then f:Hide() elseif d.group=='actions' or d.group=='menu' then f:SetShown(A.edit and A.actionBuilt==true) elseif A.edit or f.unitButton then f:Show() else f:SetShown(d.visible and d.group~='space' and ((d.group~='chat' and d.group~='actions' and d.group~='menu') or ABRDB.native)) end; if f.unitButton then f.unitButton:EnableMouse(not A.edit and d.visible); if RegisterStateDriver then local condition=(A.edit or not d.visible or A.retired(d) or (ABRDB.raidProfileMode~='raid' and d.group:match('^P[1-5]$') and d.text==d.group) or (d.group:match('^P%d+$') and ABRDB.raidProfileMode~='raid' and tonumber(d.group:sub(2))>10) or (d.text=='MP' and d.group:match('^P%d+$') and (ABRDB.raidProfileMode=='raid' or ABRDB.unitText.partyManaMode))) and 'hide' or ('[@'..f.unitButton:GetAttribute('unit')..',exists] show; hide');if f.unitButton.abrVisibility~=condition then local ok=pcall(RegisterStateDriver,f.unitButton,'visibility',condition);if ok then f.unitButton.abrVisibility=condition end end end end
 if f.nativeAura then local ok,err=pcall(A.nativeLayoutFor,f,d);if not ok then f.nativeAuraError=tostring(err) end end
 if f.icons then local size=math.max(1,math.min(d.h*sy,d.w*s/ #f.icons)); for i,ic in ipairs(f.icons) do ic:SetSize(size,size);ic:ClearAllPoints();ic:SetPoint('LEFT',f,'LEFT',(i-1)*size,0) end end
end
local function unit(group)
 if group=='player' then return 'player' end
 if group=='target' or group=='focus' or group=='targettarget' then return group end
 local i=tonumber(group:match('^P(%d+)$')); if not i then return end
 if A.ready and ABRDB and ABRDB.raidProfileMode=='raid' and IsInRaid() then return 'raid'..i end
 if not A.ready and IsInRaid() then return 'raid'..i end
 if i==1 then return 'player' end
 if i<=5 then return 'party'..(i-1) end
 return 'raid'..i
end
-- Resolve actual learned friendly dispels once per UI session. Only the
-- player's spellbook is used; pet spells and offensive purges are excluded.
local dispelFilter='HARMFUL|RAID_PLAYER_DISPELLABLE'
local playerDispelFilter='HARMFUL|RAID'
local removalSpells={
 Magic={988,527,4987},             -- Priest Dispel Magic; Paladin Cleanse
 Curse={475,2782},                -- Mage Remove Lesser Curse; Druid Remove Curse
 Poison={2893,8946,4987,1152,526}, -- Druid Abolish/Cure Poison; Paladin; Shaman
 Disease={552,528,4987,1152,2870}, -- Priest Abolish/Cure Disease; Paladin; Shaman
}
local removalAssets,removalIDs
local function learnedRemovalAssets()
 if removalAssets then return removalAssets end
 local assets,ids={},{}
 local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
 for kind,spells in pairs(removalSpells) do
  for _,spell in ipairs(spells) do
   local known=A.safe(C_SpellBook and C_SpellBook.IsSpellKnown,spell,bank)
   if not A.public(known) or known~=true then known=A.safe(C_SpellBook and C_SpellBook.IsSpellKnownOrInSpellBook,spell,bank,false) end
   if not A.public(known) or known~=true then known=A.safe(IsPlayerSpell,spell) end
   if not A.public(known) or known~=true then known=A.safe(IsSpellKnown,spell) end
   if not A.public(known) or known~=true then
    local slot,foundBank=A.safe(C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell,spell,false,false,false,false)
    if A.public(slot) and A.public(foundBank) and type(slot)=='number' and bank~=nil and foundBank==bank then known=true end
   end
   if A.public(known) and known==true then
    local icon=A.safe(C_Spell and C_Spell.GetSpellTexture,spell)
    if not A.public(icon) or type(icon)~='number' then icon=A.safe(GetSpellTexture,spell) end
    if A.public(icon) and type(icon)=='number' and icon>0 then
     assets[kind]={asset=icon,useAtlasSize=false,texCoords={left=.08,right=.92,top=.08,bottom=.92}}
     ids[kind]=spell;break
    end
   end
  end
 end
 removalAssets,removalIDs=assets,ids
 return assets
end
local function friendlyDispelRow(d)
 return d.group=='player' or d.group:match('^P%d+$')~=nil
end
-- Native CustomAsset selection never reads aura fields. The original icon
-- remains below this separate texture, including when no mapping exists.
local function registerRemovalIcon(b,tex,assets)
 if not tex then return false,'Missing removal texture' end
 tex:Hide()
 if not next(assets) then return true end
 local ok,err=pcall(function()
  local styles=Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
  assert(styles and styles.CustomAsset and b.AddDispelTypeTexture,'Native CustomAsset unavailable')
  local colors={}
  for kind in pairs(assets) do colors[kind]={r=1,g=1,b=1} end
  b:AddDispelTypeTexture(tex,{showWhenHarmful=true,showWhenHelpful=false,showWithoutDispelType=false,style=styles.CustomAsset,customDispelAssetMap=assets,customDispelColorMap=colors})
 end)
 if not ok then tex:Hide() end
 return ok,err
end
local function fallbackRemovalTexture(d,u,filter,a)
 if not friendlyDispelRow(d) or filter~='HARMFUL' or not A.public(a) or type(a)~='table' then return end
 local typ=A.safe(function() return a.dispelName end)
 if not A.public(typ) or type(typ)~='string' then return end
 local asset=learnedRemovalAssets()[typ]
 if not asset then return end
 local instance=A.safe(function() return a.auraInstanceID end)
 if not A.public(instance) or type(instance)~='number' then return end
 local filtered=A.safe(C_UnitAuras and C_UnitAuras.IsAuraFilteredOutByInstanceID,u,instance,playerDispelFilter)
 if A.public(filtered) and filtered==false then return asset.asset end
end
-- Native aura groups render secret auras without exposing their records to ABR.
function A.nativeLayoutFor(f,d)
 local c=f.nativeAura
 local size=((d.group=='target' or d.group=='player') and 32 or math.max(14,math.min(d.h*A.scaleY(),d.w*A.scale()/ #f.icons)))
 local layout={elementWidth=size,elementHeight=size,elementSpacing=3,lineSpacing=14}
 c:SetFlowLayoutMaximumLineSize(math.max(1,d.w*A.scale())+.01)
 local harmful=copy(layout);harmful.elementWidth=size*1.25;harmful.elementHeight=size*1.25
 c:SetAuraGroupLayout('harmful',harmful);c:SetAuraGroupLayout('helpful',layout)
 if f.nativeRemovalGroup then c:SetAuraGroupLayout('removable',harmful) end
end
-- Your own buffs: a green line OWN_BUFF_PIXELS screen pixels thick at half opacity, no glow.
-- The first pixel is the icon's edge; innerEdges draws the others, each just inside the last.
local OWN_BUFF_ALPHA=.5
local OWN_BUFF_PIXELS=3
local function onePixel(e)
 local ok,size=pcall(function() return PixelUtil.GetPixelToUIUnitFactor()/e:GetEffectiveScale() end)
 if not ok or not A.public(size) or type(size)~='number' or size<=0 or size>4 then size=1 end
 return size
end
local function thinEdge(e,side) e[side and 'SetWidth' or 'SetHeight'](e,onePixel(e)) end
local function innerEdges(b)
 local list={}
 for ring=1,OWN_BUFF_PIXELS-1 do
  for k=1,4 do
   local e=b:CreateTexture(nil,'OVERLAY',nil,7);local p=onePixel(e)*ring;local q=onePixel(e)*(ring+1);list[#list+1]=e
   e:SetColorTexture(.2,1,.2,OWN_BUFF_ALPHA)
   if k==1 then e:SetPoint('TOPLEFT',p,-p);e:SetPoint('TOPRIGHT',-p,-p)
   elseif k==2 then e:SetPoint('BOTTOMLEFT',p,p);e:SetPoint('BOTTOMRIGHT',-p,p)
   elseif k==3 then e:SetPoint('TOPLEFT',p,-q);e:SetPoint('BOTTOMLEFT',p,q)
   else e:SetPoint('TOPRIGHT',-p,-q);e:SetPoint('BOTTOMRIGHT',-p,q) end
   thinEdge(e,k>2)
  end
 end
 return list
end
local function initNativeAura(f,d)
 local c
 local ok,err=pcall(function()
  c=CreateFrame('AuraContainer',nil,f,'CustomAuraContainerTemplate')
  c:SetPoint('TOPLEFT',f,'TOPLEFT');c:SetFlowLayoutAnchorPoint('TOPLEFT')
  local flow=AnchorUtil and AnchorUtil.FlowDirection
  assert(flow and flow.Right and flow.Down,'Native aura flow constants unavailable')
  c:SetFlowLayoutGrowthDirection(flow.Right,flow.Down);c:EnableMouse(false)
  local size=((d.group=='target' or d.group=='player') and 32 or math.max(14,math.min(d.h*A.scaleY(),d.w*A.scale()/ #f.icons)))
  c:SetFlowLayoutMaximumLineSize(math.max(1,d.w*A.scale())+.01)
  local assets=friendlyDispelRow(d) and learnedRemovalAssets() or {}
  local function initialize(b,removable)
   f.nativeCreated=(f.nativeCreated or 0)+1
   local ok,err=pcall(function()
   b:SetIcon(b.Icon)
   if removable then
    local registered,why=registerRemovalIcon(b,b.RemovalIcon,assets)
    if not registered then f.nativeIconSetupError=tostring(why) end
   end
   b:SetDurationCooldown(b.Cooldown)
   if b.Cooldown.SetHideCountdownNumbers then b.Cooldown:SetHideCountdownNumbers(true) end
   -- Register native stack text without inspecting restricted aura records.
   local stackOK,stackErr=pcall(function()
    assert(b.ApplicationCount and b.SetApplicationCount,'Native application count unavailable')
    b.ApplicationCount:SetFont(STANDARD_TEXT_FONT,(d.group=='target' or d.group=='player') and 15 or 10,'OUTLINE')
    b.ApplicationCount:SetTextColor(1,1,1,1)
    b.ApplicationCount:SetDrawLayer('OVERLAY',7)
    b:SetApplicationCount(b.ApplicationCount,{})
   end)
   if not stackOK then f.nativeStackError=tostring(stackErr) end
   -- Aura duration: dark swipe grows as the aura expires.
   if b.Cooldown.SetReverse then pcall(b.Cooldown.SetReverse,b.Cooldown,true) end
   if b.Cooldown.SetDrawSwipe then pcall(b.Cooldown.SetDrawSwipe,b.Cooldown,true) end
   if b.Cooldown.SetSwipeColor then pcall(b.Cooldown.SetSwipeColor,b.Cooldown,0,0,0,.65) end
   b:EnableMouse(d.tooltips~=false)
   if b.SetHideTooltipInCombat then pcall(b.SetHideTooltipInCombat,b,false) end
   if b.SetTooltipAnchorPoint then pcall(b.SetTooltipAnchorPoint,b,"ANCHOR_CURSOR",0,0) end
   -- Let the native renderer classify restricted auras; never read its records.
   if ABRDB.elements.name_target.auraBorders~=false and b.DispelBorder then
    local success,why=pcall(function()
     local opts={showWhenHarmful=true,showWhenHelpful=false,showWithoutDispelType=true,style=Enum.CustomAuraButtonDispelTypeTextureStyle.Border}
     if b.AddDispelTypeTexture then b:AddDispelTypeTexture(b.DispelBorder,opts)
     elseif b.SetAuraBorder then b:SetAuraBorder(b.DispelBorder,opts)
     else error('Native dispel border API unavailable') end
    end)
    if not success then f.nativeBorderError=tostring(why) end
    if b.DispelGlow and b.AddDispelTypeTexture then
     local success,why=pcall(function()
      b.DispelGlow:SetTexture('Interface\\AddOns\\ABR\\DebuffGlow.tga')
      b.DispelGlow:SetBlendMode('ADD')
      b:AddDispelTypeTexture(b.DispelGlow,{showWhenHarmful=true,showWhenHelpful=false,showWithoutDispelType=true,style=Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset})
     end)
     if not success then f.nativeGlowError=tostring(why) end
    end
   end

   end)
   if ok then f.nativeInitialized=(f.nativeInitialized or 0)+1 else f.nativeCallbackError=tostring(err) end
  end
  local limit=math.floor(#f.icons/2)
  local function options(harmful,removable) local z=harmful and size*1.25 or size;return {maxFrameCount=limit,templateNames={(d.group=='target' or d.group=='player') and 'ABRNativeTargetAuraTemplate' or 'ABRNativeAuraTemplate'},initializeFrame=function(b) initialize(b,removable) end,layout={elementWidth=z,elementHeight=z,elementSpacing=3,lineSpacing=14}} end
  -- Native complementary filters select only effects the player can dispel.
  -- Keep the original harmful icon underneath and preserve the aura tooltip.
  if next(assets) then
   c:AddAuraGroup('removable',playerDispelFilter,options(true,true));f.nativeRemovalGroup=true
   c:AddAuraGroup('harmful','HARMFUL|!RAID',options(true,false))
  else c:AddAuraGroup('harmful','HARMFUL',options(true,false)) end
  f.nativeHarmful=true
  -- Your own HoTs and buffs first, with a green outline; everyone else's buffs after them.
  local mine=options(false,false);local plain=mine.initializeFrame
  mine.initializeFrame=function(b)
   plain(b)
   if not b.abrMine then
    b.abrMine={}
    for k=1,4 do
     local e=b:CreateTexture(nil,'OVERLAY',nil,7);e:SetColorTexture(.2,1,.2,OWN_BUFF_ALPHA)
     if k==1 then e:SetPoint('TOPLEFT');e:SetPoint('TOPRIGHT');thinEdge(e)
     elseif k==2 then e:SetPoint('BOTTOMLEFT');e:SetPoint('BOTTOMRIGHT');thinEdge(e)
     elseif k==3 then e:SetPoint('TOPLEFT');e:SetPoint('BOTTOMLEFT');thinEdge(e,true)
     else e:SetPoint('TOPRIGHT');e:SetPoint('BOTTOMRIGHT');thinEdge(e,true) end
     b.abrMine[k]=e
    end
    b.abrMineInner=innerEdges(b)
   end
  end
  local split=pcall(c.AddAuraGroup,c,'mine','HELPFUL|PLAYER',mine)
  if split then f.nativeMine=true;split=pcall(c.AddAuraGroup,c,'helpful','HELPFUL|!PLAYER',options(false,false)) end
  if not split then c:AddAuraGroup('helpful','HELPFUL',options(false,false)) end
  f.nativeHelpful=true
  if c.SetAuraGroupMaxFrameCount then c:SetAuraGroupMaxFrameCount('harmful',limit);c:SetAuraGroupMaxFrameCount('helpful',limit);if f.nativeMine then pcall(c.SetAuraGroupMaxFrameCount,c,'mine',limit) end;if f.nativeRemovalGroup then c:SetAuraGroupMaxFrameCount('removable',limit) end end
  c:SetUnit(unit(d.group));f.nativeUnit=unit(d.group)
  c:Show()
 end)
 if ok then f.nativeAura=c else f.nativeAuraError=tostring(err);if c then pcall(c.Hide,c) end end
end
-- The target's aura row can keep icons from other enemies (an AoE debuff such as Thunder
-- Clap or several Moonfires). Have the game redraw it from the current target alone when
-- the target changes and, a few times a second at most, when auras change nearby.
local targetAuraFix=CreateFrame('Frame')
local auraDirty,auraWait=false,0
local function redrawTargetAuras()
 auraDirty=false
 if not A.ready or not ABRDB then return end
 for id,f in pairs(A.frames) do
  local d=ABRDB.elements[id]
  if f.nativeAura and d and d.group=='target' and f.nativeUnit then
   local c=f.nativeAura
   if c.SetEnabled then pcall(c.SetEnabled,c,false);pcall(c.SetEnabled,c,true) end
   if c.UpdateAllAuras then pcall(c.UpdateAllAuras,c) end
  end
 end
end
targetAuraFix:RegisterEvent('PLAYER_TARGET_CHANGED');targetAuraFix:RegisterEvent('UNIT_AURA')
targetAuraFix:SetScript('OnEvent',function(_,event) if event=='PLAYER_TARGET_CHANGED' then redrawTargetAuras() else auraDirty=true end end)
targetAuraFix:SetScript('OnUpdate',function(_,dt) auraWait=auraWait-dt;if auraDirty and auraWait<=0 then auraWait=.25;redrawTargetAuras() end end)
local rangeParents={}
local function make(id)
 local d=defaults[id]; local parent=UIParent
 if d.group:match('^P%d+$') then
  if not rangeParents[d.group] then local outer=CreateFrame('Frame',nil,UIParent);outer:SetAllPoints(UIParent);local inner=CreateFrame('Frame',nil,outer);inner:SetAllPoints(outer);rangeParents[d.group]={outer=outer,inner=inner} end
  parent=rangeParents[d.group].inner
 end
 local f=CreateFrame('Frame',nil,parent); if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(false) end; A.frames[id]=f; f:SetFrameStrata('MEDIUM'); f.bg=texture(f,'BACKGROUND');f.bg:SetAllPoints(); f.edges={};for i=1,4 do f.edges[i]=texture(f,'OVERLAY') end
 local t=d.text; if t=='HP' or t=='MP' or t=='TARGET MP' or t=='TARGET NAME AND HP' or t=='TARGET CASTBAR' then f.bar=CreateFrame('StatusBar',nil,f); f.bar:SetAllPoints();f.bar:SetStatusBarTexture('Interface\\AddOns\\ABR\\Bar.tga');f.bar:SetMinMaxValues(0,1);f.bar:SetValue(0);f.track=texture(f,'BORDER');f.track:SetAllPoints();if t~='TARGET CASTBAR' then f.fuse=f.bar:CreateTexture(nil,'OVERLAY');f.fuse:SetTexture('Interface\\AddOns\\ABR\\Glow.tga');f.fuse:SetBlendMode('ADD');f.fuse:SetPoint('CENTER',f.bar:GetStatusBarTexture(),'RIGHT',0,0);f.fuse:SetAlpha(0) end;if t=='TARGET CASTBAR' then f.spark=f.bar:CreateTexture(nil,'OVERLAY');f.spark:SetTexture('Interface\\AddOns\\ABR\\Glow.tga');f.spark:SetBlendMode('ADD');f.spark:Hide() end end
 f.label=(f.bar or f):CreateFontString(nil,'OVERLAY','GameFontNormalSmall');f.label:SetAllPoints();f.label:SetText(t)
 if t=='NAME' then f.level=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall') end
 if t=='NAME' and d.group:match('^P[1-5]$') then
  f.partyCrown=f:CreateTexture(nil,'OVERLAY');f.partyCrown:SetTexture('Interface\\GroupFrame\\UI-Group-LeaderIcon');f.partyCrown:Hide()
  f.partyRole=f:CreateTexture(nil,'OVERLAY');f.partyRole:Hide()
 end
 if d.group:match('^P[1-5]$') and (t=='NAME' or t=='HP' or t=='MP') then
  local textLayer=CreateFrame('Frame',nil,f.bar or f);textLayer:SetAllPoints();textLayer:SetFrameLevel(40);textLayer:EnableMouse(false)
  f.label:SetParent(textLayer);f.label:ClearAllPoints();f.label:SetAllPoints(textLayer)
  if f.level then f.level:SetParent(textLayer) end
  if f.partyCrown then f.partyCrown:SetParent(textLayer) end
  if f.partyRole then f.partyRole:SetParent(textLayer) end
 end
 if t:match('^P%d+$') then f.leader=f:CreateTexture(nil,'OVERLAY');f.leader:SetTexture('Interface\\GroupFrame\\UI-Group-LeaderIcon');f.leader:SetPoint('BOTTOM',f,'TOP',0,1);f.leader:SetSize(14,14);f.leader:Hide() end
 if id=='name_target' and A.initMarkers then A.initMarkers(f) end
 if t:find('BUFFS',1,true) then f.icons={};for i=1,(d.group=='player' and 20 or d.group=='target' and 12 or 10) do local ic=CreateFrame('Frame',nil,f);ic.tex=texture(ic,'ARTWORK');ic.tex:SetAllPoints();ic.cool=CreateFrame('Cooldown',nil,ic,'CooldownFrameTemplate');ic.cool:SetAllPoints();ic.cool:SetReverse(true);ic.cool:SetDrawSwipe(true);ic.cool:SetDrawEdge(false);ic.cool:SetDrawBling(false);ic.cool:SetSwipeColor(0,0,0,.65);ic.cool:EnableMouse(false);ic.cool:Hide();ic.count=ic:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');ic.count:SetPoint('BOTTOMRIGHT',-1,1);ic:EnableMouse(true);ic:Hide();f.icons[i]=ic;ic:SetScript('OnEnter',function(self) if not A.edit and ABRDB.elements[id].tooltips and self.auraUnit then GameTooltip:SetOwner(self,'ANCHOR_CURSOR'); local ok=false;if GameTooltip.SetUnitAura then ok=pcall(GameTooltip.SetUnitAura,GameTooltip,self.auraUnit,self.auraIndex,self.auraFilter) end;if not ok then local fn=self.auraFilter=='HELPFUL' and GameTooltip.SetUnitBuff or GameTooltip.SetUnitDebuff;if fn then ok=pcall(fn,GameTooltip,self.auraUnit,self.auraIndex,self.auraFilter) end end;if ok then GameTooltip:Show() else GameTooltip:Hide() end end end);ic:SetScript('OnLeave',function() GameTooltip:Hide() end) end end
 if f.icons then initNativeAura(f,ABRDB.elements[id]) end
 if t:match('^P%d+$') or t=='F' or t=='NAME' or t=='TARGET NAME AND HP' or t=='HP' or t=='MP' or t=='TARGET MP' then local b=CreateFrame('Button','ABRUnit_'..id,f,'SecureUnitButtonTemplate');b:SetAllPoints();b:SetFrameLevel((f.bar or f):GetFrameLevel()+3);b:RegisterForClicks('AnyUp');b:SetAttribute('type1','target');b:SetAttribute('type2','togglemenu');b:SetAttribute('unit',unit(d.group));f.unitButton=b end
 if d.group=='actions' or d.group=='menu' or d.group=='chat' then f.label:SetText('') end
 if f.bar or f.unitButton then
  local hit=f.unitButton or f;hit:EnableMouse(true)
  hit:SetScript('OnEnter',function(self)
   if A.edit or not ABRDB.elements[id].tooltips then return end
   local u=f.unitButton and f.unitButton:GetAttribute('unit') or unit(d.group);if not u then return end
   local exists=UnitExists(u);if A.public(exists) and not exists then return end
   GameTooltip:SetOwner(self,'ANCHOR_CURSOR')
   if t=='HP' or t=='TARGET NAME AND HP' or t=='MP' or t=='TARGET MP' then
    local power=t=='MP' or t=='TARGET MP';local cur=A.safe(power and UnitPower or UnitHealth,u);local max=A.safe(power and UnitPowerMax or UnitHealthMax,u)
    local _,token=A.safe(UnitPowerType,u);local title=power and (A.public(token) and token or 'Resource') or 'Health';GameTooltip:SetText(title or 'Resource')
    GameTooltip:AddLine(' ',1,1,1)
    local line=_G['GameTooltipTextLeft'..GameTooltip:NumLines()]
    local ok=line and pcall(line.SetFormattedText,line,'%d / %d',cur,max)
    if not ok then if line then line:SetText('Values unavailable') end end
   elseif t=='TARGET CASTBAR' then GameTooltip:SetText('Target cast');local name=A.safe(UnitCastingInfo,u);if A.public(name) and not name then name=A.safe(UnitChannelInfo,u) end;if A.public(name) and name then GameTooltip:AddLine(name,1,1,1) end
   else A.safe(GameTooltip.SetUnit,GameTooltip,u) end
   GameTooltip:Show()
  end);hit:SetScript('OnLeave',function() GameTooltip:Hide() end)
 end
 if t=='TARGET CASTBAR' then f:SetScript('OnUpdate',function(self) if self.castStart and self.castEnd then local span=self.castEnd-self.castStart;local elapsed=math.max(0,math.min(span,GetTime()*1000-self.castStart));self.bar:SetValue(self.channel and span-elapsed or elapsed) end;if self.spark then local d=ABRDB.elements[id];local tex=self.bar:GetStatusBarTexture();self.spark:ClearAllPoints();self.spark:SetPoint('CENTER',tex,'RIGHT',0,0);self.spark:SetSize(math.max(8,self:GetHeight()*1.7),self:GetHeight()*1.5);local r,g,b=A.rgb(d.glowColor);self.spark:SetVertexColor(r,g,b,d.glow/100);self.spark:SetShown(d.glow>0 and self.castStart~=nil) end end) end
end
local function setBar(f,cur,max)
 if (A.public(cur) and cur==nil) or (A.public(max) and max==nil) then f.bar:SetMinMaxValues(0,1);f.bar:SetValue(0);return end
 local ok=pcall(f.bar.SetMinMaxValues,f.bar,0,max);if ok then ok=pcall(f.bar.SetValue,f.bar,cur) end
 if not ok then f.bar:SetMinMaxValues(0,1);f.bar:SetValue(0) end
end
local powerColors={MANA={.22,.43,.72},RAGE={.8,.12,.12},ENERGY={.95,.8,.15},FOCUS={.75,.45,.2},RUNIC_POWER={0,.8,1}}
-- Fuse glow on party/target HP and resource bars (same as the action-bar side bars):
-- invisible at full, visible as the bar drains; decided natively by a step curve.
-- Health: dark class color (normal blend). Resource: bright power color (additive).
local fuseCurves={}
local function fuseCurve(alpha)
 alpha=math.floor(alpha*100+.5)/100
 if fuseCurves[alpha]==nil then
  local ok,c=pcall(function() local v=C_CurveUtil.CreateCurve();v:SetType(Enum.LuaCurveType.Step);v:AddPoint(0,alpha);v:AddPoint(1,0);return v end)
  fuseCurves[alpha]=ok and c or false
 end
 return fuseCurves[alpha] or nil
end
local function updateFuse(f,d,u,kind,ptype,cur,max)
 local fz=f.fuse;if not fz then return end
 local h=f:GetHeight() or 0;if h>0 and fz.h~=h then fz:SetSize(math.max(8,h*1.7),h*1.5);fz.h=h end
 local glow=(tonumber(d.glow) or 85)/100
 local r,g,b
 if kind=='hp' then
  local isPlayer=A.safe(UnitIsPlayer,u);local _,class=A.safe(UnitClass,u)
  local cc=A.public(isPlayer) and isPlayer==true and A.public(class) and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if cc then r,g,b=cc.r,cc.g,cc.b elseif f.bar.abrColor then r,g,b=unpack(f.bar.abrColor) else r,g,b=f.bar:GetStatusBarColor() end
  r,g,b=r*.4,g*.4,b*.4
  if fz.blend~='BLEND' then fz:SetBlendMode('BLEND');fz.blend='BLEND' end
 else
  local _,token=A.safe(UnitPowerType,u);local c=A.public(token) and token and powerColors[token]
  if c then r,g,b=c[1],c[2],c[3] else r,g,b=f.bar:GetStatusBarColor() end
  r,g,b=r+(1-r)*.35,g+(1-g)*.35,b+(1-b)*.35
  if fz.blend~='ADD' then fz:SetBlendMode('ADD');fz.blend='ADD' end
 end
 fz:SetVertexColor(r,g,b,1)
 local ok=false;local c=fuseCurve(glow)
 if c then
  local s,alpha
  if kind=='hp' then s,alpha=pcall(UnitHealthPercent,u,false,c) else s,alpha=pcall(UnitPowerPercent,u,ptype or 0,false,c) end
  if s then ok=pcall(fz.SetAlpha,fz,alpha) end
 end
 if not ok then
  if A.public(cur) and A.public(max) and type(cur)=='number' and type(max)=='number' and max>0 then fz:SetAlpha(cur<max and glow or 0) else fz:SetAlpha(0) end
 end
end
local function unitTextSettings()
 local cfg=ABRDB and ABRDB.unitText
 if type(cfg)~='table' then return A.unitTextDefaults end
 return cfg
end
local function unitClassColor(unitToken)
 local _,class=A.safe(UnitClass,unitToken)
 if not A.public(class) or type(class)~='string' then return end
 local palette=(CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)
 local c=palette and palette[class]
 if c then return c.r,c.g,c.b end
end
local function showLevelForGroup(group)
 local cfg=unitTextSettings()
 if group=='focus' then return cfg.focusLevel~=false end
 if group=='target' then return cfg.targetLevel~=false end
 if type(group)=='string' and group:match('^P%d+$') then return cfg.partyLevels~=false end
end
local function levelText(unitToken,group)
 if not showLevelForGroup(group) then return '' end
 local level=A.safe(UnitLevel,unitToken)
 if not A.public(level) or type(level)~='number' then return '' end
 return 'Lv'..(level<0 and '??' or tostring(level))
end
local function decoratedName(d,unitToken)
 local name=A.safe(UnitName,unitToken)
 if not A.public(name) or type(name)~='string' or name=='' then return name end
 return name
end
local function applyUnitLabelStyle(f,d,unitToken)
 local r,g,b=A.rgb(d.color)
 local cfg=unitTextSettings()
 local useClass=false
 if d.text and d.text:match('^P%d+$') then
  useClass=cfg.classColorIndicators~=false
 elseif d.text=='NAME' and (d.group=='target' or d.group=='focus' or (type(d.group)=='string' and d.group:match('^P%d+$'))) and cfg.classColorNames~=false then
  local isPlayer=A.safe(UnitIsPlayer,unitToken);useClass=A.public(isPlayer) and isPlayer==true
 end
 if useClass then local cr,cg,cb=unitClassColor(unitToken);if cr then r,g,b=cr,cg,cb end end
 f.label:SetTextColor(r,g,b,d.textOpacity)
 if f.level then f.level:SetTextColor(r,g,b,d.textOpacity) end
end
local function updateLevelLabel(f,d,unitToken)
 if not f.level then return end
 f.level:SetText(levelText(unitToken,d.group) or '')
end
local function classHealthColor(unitToken)
 if unitTextSettings().classColorHealth==false then return end
 local isPlayer=A.safe(UnitIsPlayer,unitToken)
 if not (A.public(isPlayer) and isPlayer==true) then return end
 return unitClassColor(unitToken)
end
local function applyHealthBarColor(f,d,unitToken)
 if not f.bar then return end
 local r,g,b=A.rgb(d.bar)
 local cr,cg,cb=classHealthColor(unitToken)
 if cr then r,g,b=cr,cg,cb end
 f.bar.abrColor={r,g,b};f.bar.abrGoal=nil;f.bar:SetScript('OnUpdate',nil);f.bar:SetStatusBarColor(r,g,b)
 local tex=f.bar:GetStatusBarTexture();if tex then tex:SetAlpha(d.fgOpacity) end
end
-- Altered adaptation of Grid2 4.1.17 StatusRange.lua, IndicatorAlpha.lua
-- and GridUtils.lua. See LICENSE-Grid2.txt.
-- Grid2's grouped 38-yard status returns the FIRST UnitInRange result.
-- It may be a secret boolean: never branch on, negate or compare that value.
-- The native evaluator selects the in/out alpha before it is sent to SetAlpha.
local function applyRangeAlpha(frame,state,normal,faded)
 local evaluate=C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
 if evaluate then
  local ok=pcall(function() frame:SetAlpha(evaluate(state,normal,faded)) end)
  if ok then return true end
 end
 -- Grid2's other indicators use this native setter; no Lua inspection needed.
 if frame.SetAlphaFromBoolean then
  local ok=pcall(frame.SetAlphaFromBoolean,frame,state,normal,faded)
  if ok then return true end
 end
 -- Only older clients with readable range values can use a Lua fallback.
 if A.public(state) then
  frame:SetAlpha(state and normal or faded)
  return true
 end
 return false
end
local function migrateRangeOpacity(cfg)
 -- One-time migration from the old barely-visible default (or disabled fade).
 -- Leave other user-selected values intact and never reset unrelated settings.
 if ABRDB.rangeOpacityVersion~=1 then
  if cfg.outOfRangeAlpha==nil or cfg.outOfRangeAlpha==.8 or cfg.outOfRangeAlpha==1 then cfg.outOfRangeAlpha=.25 end
  ABRDB.rangeOpacityVersion=1
 end
end
local function updatePartyRange(eventUnit)
 local fade=math.max(0,math.min(1,tonumber(unitTextSettings().outOfRangeAlpha) or .25))
 for group,p in pairs(rangeParents) do
  local u=unit(group)
  if not eventUnit or eventUnit==u then
   local grouped=u and (u:match('^party%d+$') or (IsInRaid() and u:match('^raid%d+$')))
   local exists=grouped and A.safe(UnitExists,u)
   local active=grouped and (not A.public(exists) or exists==true)
   -- Match Grid2's per-roster-unit event registration, rather than relying
   -- on a generic event subscription. Polling below also covers missed events.
   local listenUnit=active and u or nil
   if p.rangeListener and p.rangeEventUnit~=listenUnit then
    p.rangeListener:UnregisterEvent('UNIT_IN_RANGE_UPDATE')
    if listenUnit then pcall(p.rangeListener.RegisterUnitEvent,p.rangeListener,'UNIT_IN_RANGE_UPDATE',listenUnit) end
    p.rangeEventUnit=listenUnit
   end
   local state=true
   if active and not A.edit then
    local own=A.safe(UnitIsUnit,u,'player')
    if not (A.public(own) and own==true) then
     local ok,value=pcall(UnitInRange,u)
     if ok then
      -- Normalize only a PUBLIC nil (no range result) to out of range.
      -- Never discard a restricted boolean or use checkedRange to gate it.
      if A.public(value) and value==nil then state=false else state=value end
     elseif not A.rangeReadError then
      A.rangeReadError=true;A.say('UnitInRange unavailable: '..tostring(value))
     end
    end
   end
   -- Each visible component owns its range alpha. Its saved base opacity is
   -- baked into the two public endpoints, never multiplied by a secret result.
   -- The ordinary rendering loop must not overwrite these values.
   local applied=true
   for _,id in pairs(raidParts[group]) do
    local f,d=A.frames[id],ABRDB.elements[id]
    if f and d then
     local normal=d.opacity or 1
     if A.minimalShift(d)=='name' then normal=0 end -- Minimal: the name row stays hidden
     if not applyRangeAlpha(f,state,normal,normal*fade) then applied=false end
    end
   end
   if p.debuff and not applyRangeAlpha(p.debuff,state,1,fade) then applied=false end
   -- Mana and damage outlines are hidden (not faded) for out-of-range members.
   if p.awarenessLayer and not applyRangeAlpha(p.awarenessLayer,state,1,0) then applied=false end
   if not applied and not A.rangeAlphaError then
    A.rangeAlphaError=true;A.say('Native range opacity could not be applied by this client.')
   end
  end
 end
end
local awarenessCurve,curveKey
local function manaCurve(cfg)
 local key=tostring(cfg.manaThreshold)..':'..tostring(cfg.manaIntensity)
 if curveKey==key then return awarenessCurve end
 curveKey=key;awarenessCurve=nil
 local ok,c=pcall(function()
  local v=C_CurveUtil.CreateCurve();v:SetType(Enum.LuaCurveType.Step)
  local threshold=math.max(0,math.min(1,cfg.manaThreshold/100));local alpha=cfg.manaIntensity/100
  v:AddPoint(0,alpha);if threshold<1 then local stop=math.min(1,threshold+.000001);v:AddPoint(stop,0);if stop<1 then v:AddPoint(1,0) end else v:AddPoint(1,alpha) end
  return v
 end)
 if ok then awarenessCurve=c end;return awarenessCurve
end
-- SparklePanel-style perimeter: four solid two-pixel strips, no face texture.
local function makeOutline(parent,name,hp,color)
 local f=CreateFrame('Frame',nil,parent);f:EnableMouse(false);f:SetFrameStrata('MEDIUM');f:SetFrameLevel(math.max(name:GetFrameLevel(),hp:GetFrameLevel())+5)
 f:SetPoint('TOPLEFT',name,'TOPLEFT',-2,2);f:SetPoint('BOTTOMRIGHT',hp,'BOTTOMRIGHT',2,-2);f.bottom=hp
 f.edges={}
 for _,spec in ipairs({{'TOPLEFT','TOPRIGHT'},{'BOTTOMLEFT','BOTTOMRIGHT'},{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'}}) do
  local t=f:CreateTexture(nil,'OVERLAY');t:SetPoint(spec[1],f,spec[1],0,0);t:SetPoint(spec[2],f,spec[2],0,0)
  if #f.edges<2 then t:SetHeight(2) else t:SetWidth(2) end
  local r,g,b=A.rgb(color);t:SetColorTexture(r,g,b,1);f.edges[#f.edges+1]=t
 end
 f:SetAlpha(0);return f
end
-- Independent party debuff outline and center icon share the row spell resolver.
local function buildPartyDebuff(p)
 local layer
 local ok,err=pcall(function()
  layer=CreateFrame('Frame',nil,p.inner);layer:SetFrameStrata('MEDIUM');layer:SetFrameLevel(30);layer:EnableMouse(false)
  local assets=learnedRemovalAssets()
  p.removalAssets=assets
  -- Separate native outline and icon containers ('tint' is the outline).
  local function makeContainer(filter,dispel,tint)
   local c=CreateFrame('AuraContainer',nil,layer,'CustomAuraContainerTemplate')
   c:SetFrameLevel(tint and 31 or 50);c:EnableMouse(false)
   if tint then c:SetAllPoints(layer)
   else c:SetPoint('CENTER',layer,'CENTER');c:SetSize(18,18) end
   c:SetFlowLayoutAnchorPoint('TOPLEFT')
   local flow=AnchorUtil.FlowDirection
   c:SetFlowLayoutGrowthDirection(flow.Right,flow.Down)
   c:SetFlowLayoutMaximumLineSize(1000)
   c:AddAuraGroup('abrDebuff',filter,{maxFrameCount=1,templateNames={tint and 'ABRPartyDebuffTintTemplate' or 'ABRPartyDebuffIconTemplate'},layout={elementWidth=18,elementHeight=18,elementSpacing=0,lineSpacing=0},initializeFrame=function(b)
    b:EnableMouse(false)
    if tint then
     -- An outline only: four strips just inside the frame, clear of the outlines on its edge.
     b.Tint:Hide()
     local inset,thick=2,2
     for k=1,4 do
      local e=b:CreateTexture(nil,'OVERLAY')
      e:SetColorTexture(1,1,1,1);e:SetBlendMode('BLEND')
      if k==1 then e:SetPoint('TOPLEFT',c,'TOPLEFT',inset,-inset);e:SetPoint('TOPRIGHT',c,'TOPRIGHT',-inset,-inset);e:SetHeight(thick)
      elseif k==2 then e:SetPoint('BOTTOMLEFT',c,'BOTTOMLEFT',inset,inset);e:SetPoint('BOTTOMRIGHT',c,'BOTTOMRIGHT',-inset,inset);e:SetHeight(thick)
      elseif k==3 then e:SetPoint('TOPLEFT',c,'TOPLEFT',inset,-inset-thick);e:SetPoint('BOTTOMLEFT',c,'BOTTOMLEFT',inset,inset+thick);e:SetWidth(thick)
      else e:SetPoint('TOPRIGHT',c,'TOPRIGHT',-inset,-inset-thick);e:SetPoint('BOTTOMRIGHT',c,'BOTTOMRIGHT',-inset,inset+thick);e:SetWidth(thick) end
      b:AddDispelTypeTexture(e,{showWhenHarmful=true,showWhenHelpful=false,showWithoutDispelType=true,style=Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset})
     end
    else
     b.Icon:ClearAllPoints();b.Icon:SetAllPoints(c)
     if dispel then
      b.Icon:SetTexCoord(0,1,0,1)
      -- Never substitute an actual debuff or generic category icon here.
      local registered,why=registerRemovalIcon(b,b.Icon,assets)
      if not registered then p.dispelIconError=tostring(why) end
     else b:SetIcon(b.Icon) end
    end
   end})
   c:Hide();return c
  end
  p.harmful=makeContainer('HARMFUL',false,true)
  p.dispellable=makeContainer(dispelFilter,true,true)
  p.dispellableIcon=makeContainer(playerDispelFilter,true,false)
  layer:Hide()
 end)
 if ok then p.debuff=layer else if layer then pcall(layer.Hide,layer) end;p.debuffError=tostring(err);A.say('Party debuff setup: '..tostring(err)) end
end
local function updatePartyDebuffs()
 for group,p in pairs(rangeParents) do
  local c=p.debuff
  if c then
   local parts=raidParts[group];local name,hp,mp=A.frames[parts.NAME],A.frames[parts.HP],A.frames[parts.MP]
   local active=not A.edit and not IsInRaid() and name.active and hp.active and name.label:IsShown() and hp.label:IsShown() and not name.offline and not hp.offline
   if active then
    local bottom=mp.label:IsShown() and mp or hp
    local w,h=name:GetWidth(),name:GetTop() and bottom:GetBottom() and name:GetTop()-bottom:GetBottom()
    if h and h>0 and w>0 then
     if p.debuffW~=w or p.debuffH~=h or p.debuffBottom~=bottom then
      c:ClearAllPoints();c:SetPoint('TOPLEFT',name,'TOPLEFT');c:SetPoint('BOTTOMRIGHT',bottom,'BOTTOMRIGHT')
      for _,native in ipairs({p.harmful,p.dispellable}) do
       native:SetFlowLayoutMaximumLineSize(w+.01)
       native:SetAuraGroupLayout('abrDebuff',{elementWidth=w,elementHeight=h,elementSpacing=0,lineSpacing=0})
      end
      p.debuffW=w;p.debuffH=h;p.debuffBottom=bottom
     end
     local u=unit(group)
     if p.debuffUnit~=u then for _,native in ipairs({p.harmful,p.dispellable,p.dispellableIcon}) do native:SetUnit(u) end;p.debuffUnit=u end
     -- Grid2 uses the existence of a filtered aura record, not its secret fields.
     local aura=A.safe(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex,u,1,dispelFilter)
     local priority=A.public(aura) and aura~=nil
     p.dispellable:SetShown(priority);p.harmful:SetShown(not priority)
     -- Native filtering handles both public and restricted auras. Do not gate
     -- the icon container on Lua aura access; it is empty when no match exists.
     p.dispellableIcon:SetShown(next(p.removalAssets)~=nil)
     c:Show()
    else c:Hide() end
   else c:Hide() end
  end
 end
end
function A.buildAwareness()
 for group,p in pairs(rangeParents) do local parts=raidParts[group];local name=A.frames[parts.NAME];local hp=A.frames[parts.HP];p.rangeListener=CreateFrame('Frame');p.rangeListener:SetScript('OnEvent',function(_,_,u) updatePartyRange(u) end);p.awarenessLayer=CreateFrame('Frame',nil,p.inner);p.awarenessLayer:SetAllPoints(p.inner);p.blue=makeOutline(p.awarenessLayer,name,hp,'#86DAFF');p.red=makeOutline(p.awarenessLayer,name,hp,'#FF4040');if tonumber(group:sub(2))<=5 then buildPartyDebuff(p) end end
end
local function updateAwareness()
 local cfg=unitTextSettings();local now=GetTime()
 for group,p in pairs(rangeParents) do if p.blue then
  local u=unit(group);local hp=A.frames[raidParts[group].HP];local exists=A.safe(UnitExists,u);local connected=A.safe(UnitIsConnected,u);local dead=A.safe(UnitIsDeadOrGhost,u)
  local active=not A.edit and hp.active and not hp.offline and A.public(exists) and exists==true and A.public(connected) and connected==true and A.public(dead) and dead==false
  local mp=A.frames[raidParts[group].MP];local bottom=(mp and mp.label:IsShown()) and mp or hp
  for _,outline in ipairs({p.blue,p.red}) do if outline.bottom~=bottom then outline:SetPoint('BOTTOMRIGHT',bottom,'BOTTOMRIGHT',2,-2);outline.bottom=bottom end end
  local guid=A.safe(UnitGUID,u);if not A.public(guid) or type(guid)~='string' then guid=nil end
  if not guid or p.guid~=guid or not active then p.guid=guid;p.lastHP=nil;p.hitUntil=nil end
  if active then
   local health=A.safe(UnitHealth,u,false)
   if A.public(health) and type(health)=='number' then if guid and p.lastHP and health<p.lastHP then p.hitUntil=now+cfg.damageDuration end;p.lastHP=health else p.lastHP=nil end
  end
  local hit=active and cfg.damageAlert and p.hitUntil and p.hitUntil>now
  if not hit then p.hitUntil=nil end
  local r,g,b=A.rgb(cfg.damageColor);for _,t in ipairs(p.red.edges) do t:SetColorTexture(r,g,b) end
  p.red:SetAlpha(hit and cfg.damageIntensity/100*math.min(1,(p.hitUntil-now)/math.max(.05,cfg.damageDuration)) or 0)
  local power=A.safe(UnitPowerType,u)
  if active and not hit and cfg.manaAlert and A.public(power) and power==0 then
   local c=manaCurve(cfg);local ok=false
   if c then local success,alpha=pcall(UnitPowerPercent,u,0,false,c);if success then ok=pcall(p.blue.SetAlpha,p.blue,alpha) end end
   if not ok then local pct=A.safe(UnitPowerPercent,u,0,false);if A.public(pct) and type(pct)=='number' then p.blue:SetAlpha(pct<=cfg.manaThreshold/100 and cfg.manaIntensity/100 or 0) else p.blue:SetAlpha(0) end end
  else p.blue:SetAlpha(0) end
 end end
end
local function damageEvent(u,action,amount)
 if not A.public(u) or type(u)~='string' or not A.public(action) or action~='WOUND' or not A.public(amount) or type(amount)~='number' or amount<=0 then return end
 for group,p in pairs(rangeParents) do local token=unit(group);local same=A.safe(UnitIsUnit,u,token);if token==u or (A.public(same) and same==true) then local guid=A.safe(UnitGUID,token);if A.public(guid) and type(guid)=='string' then p.guid=guid;p.hitUntil=GetTime()+unitTextSettings().damageDuration end end end
end
-- Role chosen in the game's role check or group finder: tank, healer or damage.
local roleArt={TANK={'roleicon-tiny-tank',0,19/64,22/64,41/64},HEALER={'roleicon-tiny-healer',20/64,39/64,1/64,20/64},DAMAGER={'roleicon-tiny-dps',20/64,39/64,22/64,41/64}}
local function showRole(f,on,unitToken)
 local role=on and A.safe(UnitGroupRolesAssigned,unitToken)
 local art=A.public(role) and type(role)=='string' and roleArt[role]
 if not art then f.partyRole:Hide();return end
 if f.partyRole.role~=role then
  f.partyRole.role=role
  local ok=f.partyRole.SetAtlas and pcall(f.partyRole.SetAtlas,f.partyRole,art[1])
  if not ok then f.partyRole:SetTexture('Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES');f.partyRole:SetTexCoord(art[2],art[3],art[4],art[5]) end
 end
 f.partyRole:Show()
end
local function visual(f,d,on,unitToken)
 f.active=on
 if A.edit or not d.group:match('^P%d+$') then f:SetAlpha(A.minimalShift(d)=='name' and 0 or (d.opacity or 1)) end
 if f.unitButton and not A.combat() then f.unitButton:EnableMouse(not A.edit and d.visible and on) end
 -- Never change protected parent visibility during combat. Its visual children are independent.
 if not f.unitButton then f:SetShown(A.edit or (d.visible and on)) end
 local show=A.edit or (d.visible and on)
 if f.partyCrown then
  local leader=A.safe(UnitIsGroupLeader,unitToken)
  local crown=show and not A.edit and not IsInRaid() and not f.offline and A.public(leader) and leader==true
  f.partyCrown:SetShown(crown)
  f.level:ClearAllPoints()
  if crown then f.level:SetPoint('LEFT',f.partyCrown,'RIGHT',2*A.scale(),0) else f.level:SetPoint('LEFT',f,'LEFT',6*A.scale(),0) end
 end
 if f.partyRole then showRole(f,show and not A.edit and not f.offline,unitToken) end
 if d.text=='MP' and d.group:match('^P%d+$') and (ABRDB.raidProfileMode=='raid' or unitTextSettings().partyManaMode) then show=false end
 if f.unitButton and not A.combat() and not show then f.unitButton:EnableMouse(false) end
 if f.leader then local leader=A.safe(UnitIsGroupLeader,unitToken);f.leader:SetShown(show and not A.edit and not f.offline and A.public(leader) and leader==true) end
 local r,g,b=A.rgb(d.fill);f.bg:SetColorTexture(r,g,b,show and (A.edit and d.guideOpacity or d.bgOpacity) or 0)
 f.label:SetShown(show);if f.level then f.level:SetShown(show);if not show then f.level:SetText('') end end;if f.bar then f.bar:SetShown(show);f.track:SetShown(show);if not show and f.spark then f.spark:Hide() end end
 for _,edge in ipairs(f.edges) do edge:SetShown(show and d.thickness>0) end
end
-- Minimal mode: party (including you), raid and focus bars show no HP or resource numbers.
-- OFFLINE is written elsewhere so it still shows. Off in the layout editor.
local function minimalNumbersHidden(d)
 if A.edit or not ABRDB.minimalUnits or type(d.group)~='string' then return false end
 return d.group=='focus' or d.group:match('^P%d+$')~=nil
end
local function values(f,cur,max,d)
 if minimalNumbersHidden(d) then f.label:SetText('');return end
 -- The client permits direct formatting even when Lua cannot inspect the values.
 local ok=pcall(f.label.SetFormattedText,f.label,'%d/%d',cur,max)
 if not ok then f.label:SetText('') end
end
-- Read only public unit data; never evaluate secret booleans or numbers.
local function publicValue(fn,...)
 local v=A.safe(fn,...);if A.public(v) then return v end
end
local function threatOn(unitToken,target)
 local v=publicValue(UnitThreatSituation,unitToken,target)
 if type(v)=='number' and v>=0 and v<=3 then return true end
 local _,status=A.safe(UnitDetailedThreatSituation,unitToken,target)
 return A.public(status) and type(status)=='number' and status>=0 and status<=3
end
function A.targetEngaged(u)
 if publicValue(UnitAffectingCombat,'player')~=true and not A.combat() then return false end
 if publicValue(UnitCanAttack,'player',u)~=true or publicValue(UnitIsDeadOrGhost,u)==true then return false end
 local fighting=publicValue(UnitAffectingCombat,u)
 if fighting==false then return false end
 local function involved(token)
  if threatOn(token,u) then return true end
  return fighting==true and publicValue(UnitIsUnit,u..'target',token)==true
 end
 if involved('player') or involved('pet') then return true end
 local raid=publicValue(IsInRaid)==true
 local count=publicValue(raid and GetNumGroupMembers or GetNumSubgroupMembers)
 if type(count)~='number' then count=0 end
 for i=1,math.min(count,raid and 40 or 4) do
  if involved((raid and 'raid' or 'party')..i) then return true end
 end
 return false
end
local function targetHealthColor(f,d,u,reset)
 local settings=ABRDB.elements.name_target
 local engaged=not reset and not A.edit and settings.combatHealth and A.targetEngaged(u)
 local cr,cg,cb=classHealthColor(u)
 local r,g,b
 if engaged then r,g,b=A.rgb(settings.engagedHealthColor) elseif cr then r,g,b=cr,cg,cb else r,g,b=A.rgb(d.bar) end
 local bar=f.bar
 if reset or not settings.smoothHealthColor or A.edit or not bar.abrColor then
  bar.abrColor={r,g,b};bar.abrGoal=nil;bar:SetStatusBarColor(r,g,b);bar:SetScript('OnUpdate',nil);return
 end
 local old=bar.abrGoal or bar.abrColor
 if old[1]==r and old[2]==g and old[3]==b then return end
 bar.abrGoal={r,g,b};local from={unpack(bar.abrColor)};local elapsed=0
 bar:SetScript('OnUpdate',function(self,dt)
  elapsed=elapsed+dt;local t=math.min(1,elapsed/.16)
  local rr,gg,bb=from[1]+(r-from[1])*t,from[2]+(g-from[2])*t,from[3]+(b-from[3])*t
  self.abrColor={rr,gg,bb};self:SetStatusBarColor(rr,gg,bb)
  if t>=1 then self.abrGoal=nil;self:SetScript('OnUpdate',nil) end
 end)
end
local function updateOne(id,f)
 local d=ABRDB.elements[id];local u=f.unitButton and f.unitButton:GetAttribute('unit') or unit(d.group);local t=d.text;if not u then return end
 if ABRDB.raidProfileMode~='raid' and d.group:match('^P[1-5]$') and t==d.group then visual(f,d,false,u);f.label:Hide();f.bg:SetAlpha(0);if f.leader then f.leader:Hide() end;if f.overlay then f.overlay:Hide() end;return end
 local exists=UnitExists(u);local present=not A.public(exists) or exists
 if d.group:match('^P%d+$') and ABRDB.raidProfileMode~='raid' and tonumber(d.group:sub(2))>10 then f.active=false;if f.overlay then f.overlay:Hide() end;if not A.combat() then f:Hide() end;return end
 -- A vacant roster slot is not a disconnected member.
 local slot=tonumber(d.group:match('^P(%d+)$'))
 if slot then
  local raid=A.safe(IsInRaid);if A.public(raid) and raid~=nil then
   local count=A.safe(raid and GetNumGroupMembers or GetNumSubgroupMembers)
   if A.public(count) and type(count)=='number' and slot>(raid and count or count+1) then present=false end
  end
 end
 if not present then
  f.offline=nil;local r,g,b=A.rgb(d.color);f.label:SetTextColor(r,g,b,d.textOpacity)
  if f.level then f.level:SetText('');f.level:Hide() end
  if f.nativeAura then f.nativeAura:Hide();f.nativeEdit=nil end
  if t=='TARGET NAME AND HP' then targetHealthColor(f,d,u,true) end
  f.castStart=nil;f.castEnd=nil;f.powerGUID=nil;f.knownPowerMax=nil;if f.icons then for _,ic in ipairs(f.icons) do ic:Hide();ic.auraUnit=nil end end
  if f.bar then f.bar:SetMinMaxValues(0,1);f.bar:SetValue(0);if t~='TARGET NAME AND HP' then f.bar:SetStatusBarColor(A.rgb(d.bar)) end end
  f.label:SetText(A.edit and t or '');visual(f,d,false,u);if id=='name_target' and A.updateMarkers then A.updateMarkers(f,d,false) end;return
 end
 local connected=A.safe(UnitIsConnected,u)
 local offline=A.public(connected) and connected==false and (d.group:match('^P%d+$') or d.group=='focus' or d.group=='target')
 -- A target can retain cached health after its matching roster unit disconnects.
 if d.group=='target' and not offline then
  local raid=publicValue(IsInRaid)==true
  local count=publicValue(raid and GetNumGroupMembers or GetNumSubgroupMembers)
  if type(count)=='number' then
   for i=1,math.min(count,raid and 40 or 4) do
    local member=(raid and 'raid' or 'party')..i
    if publicValue(UnitIsUnit,u,member)==true and publicValue(UnitIsConnected,member)==false then offline=true;break end
   end
  end
 end
 if offline and not A.edit then
  if f.nativeAura then f.nativeAura:Hide() end
  if f.icons then for _,ic in ipairs(f.icons) do ic:Hide();ic.auraUnit=nil end end
  if t=='HP' or t=='TARGET NAME AND HP' then
   f.bar:SetScript('OnUpdate',nil);f.bar.abrColor=nil;f.bar.abrGoal=nil
   f.bar:SetMinMaxValues(0,1);f.bar:SetValue(1);f.bar:SetStatusBarColor(.32,.32,.32);f.label:SetText('OFFLINE');f.label:SetTextColor(.8,.8,.8);visual(f,d,true,u);f.offline=true;if f.partyCrown then f.partyCrown:Hide() end;if f.partyRole then f.partyRole:Hide() end
  elseif (t=='MP' and d.group:match('^P%d+$')) or t=='TARGET MP' then
   -- Keep the resource row while disconnected. No stale power values.
   f.powerGUID=nil;f.knownPowerMax=nil
   f.bar:SetMinMaxValues(0,1);f.bar:SetValue(1);f.bar:SetStatusBarColor(.32,.32,.32);f.label:SetText('');visual(f,d,true,u);f.offline=true
  elseif t=='NAME' or t:match('^P%d+$') or t=='F' then
   f.label:SetText(t=='NAME' and decoratedName(d,u) or t);updateLevelLabel(f,d,u);f.label:SetTextColor(.65,.65,.65);if f.level then f.level:SetTextColor(.65,.65,.65) end;visual(f,d,true,u);f.offline=true;if f.partyCrown then f.partyCrown:Hide() end;if f.partyRole then f.partyRole:Hide() end
  else f.castStart=nil;f.castEnd=nil;visual(f,d,false,u) end
  if id=='name_target' and A.updateMarkers then A.updateMarkers(f,d,false) end
  return
 end
 if f.offline then
  f.offline=nil
  if t=='NAME' or t:match('^P%d+$') then applyUnitLabelStyle(f,d,u) else local r,g,b=A.rgb(d.color);f.label:SetTextColor(r,g,b,d.textOpacity) end
  if f.bar then if t=='HP' then applyHealthBarColor(f,d,u) else f.bar:SetStatusBarColor(A.rgb(d.bar)) end end
 end
 local active=true
 if t=='HP' or t=='TARGET NAME AND HP' then
  local cur,max=A.safe(UnitHealth,u),A.safe(UnitHealthMax,u);setBar(f,cur,max);values(f,cur,max,d)
  if t=='TARGET NAME AND HP' then targetHealthColor(f,d,u,false) else applyHealthBarColor(f,d,u) end
  updateFuse(f,d,u,'hp',nil,cur,max)
 elseif t=='NAME' then A.safe(f.label.SetText,f.label,decoratedName(d,u));updateLevelLabel(f,d,u)
 elseif t=='MP' or t=='TARGET MP' then
  local max=A.safe(UnitPowerMax,u);local cur=A.safe(UnitPower,u)
  local knownMax=A.public(max) and type(max)=='number'
  -- For targets only, suppress unconfirmed resource pools rather than displaying 0/0.
  -- Keep a verified maximum only for the exact same readable unit GUID.
  if t=='TARGET MP' then
   local guid=A.safe(UnitGUID,u);if not A.public(guid) or type(guid)~='string' then guid=nil end
   if not guid or guid~=f.powerGUID then f.powerGUID=guid;f.knownPowerMax=nil end
   if knownMax then f.knownPowerMax=max end
  end
  if (knownMax and max<=0) or (t=='TARGET MP' and not knownMax and not (f.knownPowerMax and f.knownPowerMax>0)) then active=false;f.bar:SetMinMaxValues(0,1);f.bar:SetValue(0);f.label:SetText(A.edit and t or '') else setBar(f,cur,max);values(f,cur,max,d) end
  local _,token=A.safe(UnitPowerType,u);local c=A.public(token) and token and powerColors[token];local r,g,b=A.rgb(d.bar);if d.autoPower and c then r,g,b=c[1],c[2],c[3] end;f.bar:SetStatusBarColor(r,g,b);local tex=f.bar:GetStatusBarTexture();if tex then tex:SetAlpha(d.fgOpacity) end
  if active then local pt=A.safe(UnitPowerType,u);updateFuse(f,d,u,'mp',A.public(pt) and type(pt)=='number' and pt or 0,cur,max) elseif f.fuse then f.fuse:SetAlpha(0) end
 elseif t=='TARGET CASTBAR' then
  local name,_,_,st,en=A.safe(UnitCastingInfo,u);local channel=false
  if A.public(name) and not name then name,_,_,st,en=A.safe(UnitChannelInfo,u);channel=true end
  active=not A.public(name) or name~=nil
  if active and A.public(st) and A.public(en) and type(st)=='number' and type(en)=='number' and en>st then
   if f.castStart~=st or f.castEnd~=en or f.channel~=channel then f.castStart=st;f.castEnd=en;f.channel=channel;f.bar:SetMinMaxValues(0,en-st) end
  else
   f.castStart=nil;f.castEnd=nil
   if active and f.bar.SetTimerDuration then
    local duration=A.safe(channel and UnitChannelDuration or UnitCastingDuration,u)
    if not (A.public(duration) and duration==nil) then A.safe(f.bar.SetTimerDuration,f.bar,duration) end
   else f.bar:SetMinMaxValues(0,1);f.bar:SetValue(0) end
  end
  if active then A.safe(f.label.SetText,f.label,name) else f.label:SetText(A.edit and t or '') end
 elseif f.nativeAura and (C_Secrets and C_Secrets.ShouldAurasBeSecret and A.safe(C_Secrets.ShouldAurasBeSecret)~=false) then
  -- Never inspect generated AuraButtons or aura counts. Empty native groups draw nothing.
  local c=f.nativeAura
  for _,ic in ipairs(f.icons) do ic:Hide();ic.auraUnit=nil end
  if f.nativeUnit~=u then local ok,err=pcall(c.SetUnit,c,u);if ok then f.nativeUnit=u else f.nativeAuraError=tostring(err) end end
  f.label:SetText(A.edit and t or '')
  visual(f,d,true,u)
  if not A.edit then f.bg:SetAlpha(0);for _,edge in ipairs(f.edges) do edge:Hide() end else f.bg:SetAlpha(1) end
  if c:IsShown()~=(not A.edit) then c:SetShown(not A.edit) end;f.nativeEdit=A.edit
  return
 elseif f.icons then
  if f.nativeAura then f.nativeAura:Hide();f.nativeEdit=nil;f.bg:SetAlpha(1);if not A.combat() and f.nativeUnit~=u then local ok,err=pcall(f.nativeAura.SetUnit,f.nativeAura,u);if ok then f.nativeUnit=u else f.nativeAuraError=tostring(err) end end end
  if C_Secrets and C_Secrets.ShouldAurasBeSecret and A.safe(C_Secrets.ShouldAurasBeSecret)~=false then
   for _,ic in ipairs(f.icons) do ic:Hide();ic.auraUnit=nil end;f.label:SetText(A.edit and t or '');visual(f,d,false,u);return
  end
  local n=0;local offset=0
  -- Same size as the in-combat (native) icons, so the row does not grow out of combat.
  local base=(d.group=='target' or d.group=='player') and 32 or math.max(14,math.min(d.h*A.scaleY(),d.w*A.scale()/#f.icons));f.label:SetText(A.edit and t or '')
  local function scan(filter)
   local before=n
   local api=C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
   if not api then return 0 end
   for j=1,40 do
    if n>=#f.icons then break end
    local a=A.safe(api,u,j,filter)
    -- A restricted record is not safe to inspect; try other filters independently.
    if not A.public(a) or type(a)~='table' then break end
    local ic=f.icons[n+1];local harmless=filter~='HELPFUL' and A.isHarmless(a)
    local ok=A.safe(function()
     local icon=a.icon
     if A.public(icon) and icon==nil then return false end
     local replacement=fallbackRemovalTexture(d,u,filter,a)
     if replacement then ic.tex:SetTexture(replacement) else ic.tex:SetTexture(icon) end;return true
    end)
    if ok then
     n=n+1;local z=(filter=='HELPFUL' or harmless) and base or base*1.25;ic:SetSize(z,z);ic:ClearAllPoints();ic:SetPoint('LEFT',f,'LEFT',offset,0);offset=offset+z+3;ic.auraUnit=u;ic.auraIndex=j;ic.auraFilter=filter
     ic.count:SetText('');ic.cool:Hide()
     -- Public aura metadata only. Unknown harmful effects use the generic red border.
     if not ic.dispelEdges then
      ic.dispelEdges={}
      for k=1,4 do local edge=ic:CreateTexture(nil,'OVERLAY',nil,5);ic.dispelEdges[k]=edge end
     end
     local cfg=ABRDB.elements.name_target
     local color;local ownBuff=false
     if cfg.auraBorders~=false and filter~='HELPFUL' and not harmless then
      local typ=A.safe(function() return a.dispelName end)
      if A.public(typ) then color=({Curse=cfg.auraCurse,Disease=cfg.auraDisease,Poison=cfg.auraPoison,Magic=cfg.auraMagic})[type(typ)=='string' and typ or ''] or cfg.auraOther end
     end
     if filter=='HELPFUL' then
      local mine=A.safe(function() return a.sourceUnit=='player' end) -- isFromPlayerOrPlayerPet means any player, not you
      if A.public(mine) and mine==true then color='#33FF33';ownBuff=true end
     end
     if not ic.dispelGlow then
      ic.dispelGlow=ic:CreateTexture(nil,'OVERLAY',nil,1);ic.dispelGlow:SetPoint('TOPLEFT',-4,4);ic.dispelGlow:SetPoint('BOTTOMRIGHT',4,-4);ic.dispelGlow:SetTexture('Interface\\AddOns\\ABR\\DebuffGlow.tga');ic.dispelGlow:SetBlendMode('ADD')
     end
     if color then ic.dispelGlow:SetVertexColor(A.rgb(color)) end;ic.dispelGlow:SetShown(color~=nil and not ownBuff)
     local z=math.max(0,tonumber(cfg.auraBorderPx) or 2)
     if ownBuff and not ic.ownInner then ic.ownInner=innerEdges(ic) end
     for _,e in ipairs(ic.ownInner or {}) do e:SetShown(ownBuff and z>0) end
     for k,edge in ipairs(ic.dispelEdges) do
      edge:ClearAllPoints()
      if k==1 then edge:SetPoint('TOPLEFT');edge:SetPoint('TOPRIGHT');edge:SetHeight(math.max(.01,z))
      elseif k==2 then edge:SetPoint('BOTTOMLEFT');edge:SetPoint('BOTTOMRIGHT');edge:SetHeight(math.max(.01,z))
      elseif k==3 then edge:SetPoint('TOPLEFT');edge:SetPoint('BOTTOMLEFT');edge:SetWidth(math.max(.01,z))
      else edge:SetPoint('TOPRIGHT');edge:SetPoint('BOTTOMRIGHT');edge:SetWidth(math.max(.01,z)) end
      if ownBuff then thinEdge(edge,k>2);local r,g,b=A.rgb(color);edge:SetColorTexture(r,g,b,OWN_BUFF_ALPHA) elseif color then edge:SetColorTexture(A.rgb(color)) end;edge:SetShown(color~=nil and z>0)
     end
     -- Optional metadata must never block a valid icon from appearing.
     pcall(function()
      local stacks=a.applications
      if A.public(stacks) and type(stacks)=='number' and stacks>1 then ic.count:SetText(tostring(stacks)) end
      local dur,exp=a.duration,a.expirationTime
      if A.public(dur) and A.public(exp) and type(dur)=='number' and type(exp)=='number' and dur>0 and exp>0 then
       -- All aura rows use the same swipe-only duration display; stacks are separate.
       if ic.cool.SetHideCountdownNumbers then
        ic.cool:SetHideCountdownNumbers(true)
        ic.cool:SetCooldown(exp-dur,dur);ic.cool:Show()
       end
      end
     end)
     ic:SetShown(d.visible or A.edit)
    end
   end
   return n-before
  end
  if scan('HARMFUL')==0 and u=='target' then scan('HARMFUL|PLAYER') end
  scan('HELPFUL')
  for j=n+1,#f.icons do local ic=f.icons[j];ic:Hide();ic.auraUnit=nil;ic.cool:Hide();ic.count:SetText('') end
  active=n>0

 else f.label:SetText(t) end
 if t=='NAME' or t:match('^P%d+$') then if t=='NAME' then updateLevelLabel(f,d,u) end;applyUnitLabelStyle(f,d,u) end
 visual(f,d,active,u)
 if id=='name_target' and A.updateMarkers then A.updateMarkers(f,d,true) end
end
-- Move the whole target stack using one secure anchor. The target-of-target
-- row stays fixed, while the state driver expands/collapses the stack in combat.
local targetStack={'name_target','e17','e16','e36','e35'}
local anchorSnippet=[=[
 local offset=0
 if self:GetAttribute('state-abrstack')=='compact' then offset=self:GetAttribute('abrshift') or 0 end
 self:ClearAllPoints()
 self:SetPoint('TOPLEFT',self:GetFrameRef('root'),'TOPLEFT',0,offset)
]=]
function A.dynamicTarget()
 if not A.ready then return end
 local e,frames=ABRDB.elements,A.frames
 local collapse=not A.edit and ABRDB.autoCollapse~=false
 local top=e.targettarget_name
 -- Ensure saved layouts cannot overlap the reserved top row in locked mode.
 local correction=not A.edit and top.visible and math.max(0,top.y+top.h+2-e.name_target.y) or 0
 local shift=math.max(0,e.name_target.y+correction-top.y)
 local casting=frames.e36.active and e.e36.visible
 local castHeight=math.max(1,e.e36.h)
 local castShift=(not A.edit and collapse and not casting) and castHeight or 0
 local powerShift=collapse and (not frames.e16.active or not e.e16.visible) and e.e16.h or 0
 local anchor=A.targetAnchor
 if not A.combat() then
  if not anchor and not A.anchorFailed then
   local ok,result=pcall(function()
    local f=CreateFrame('Frame','ABRTargetStackAnchor',UIParent,'SecureHandlerStateTemplate')
    f:SetSize(1,1);f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',0,0)
    f:SetFrameRef('root',UIParent);f:SetAttribute('_onstate-abrstack',anchorSnippet)
    return f
   end)
   if ok then anchor=result;A.targetAnchor=anchor else A.anchorFailed=true;A.say('Secure target stacking unavailable; keeping the top row reserved.') end
  end
  if anchor then
   local condition=collapse and (top.visible and '[@targettarget,exists] expanded; compact' or 'compact') or 'expanded'
   local scaled=shift*A.scaleY()
   if anchor.abrCondition~=condition or anchor.abrShift~=scaled then
    local ok=pcall(function()
     anchor:SetAttribute('abrshift',scaled)
     if anchor.abrCondition~=condition then RegisterStateDriver(anchor,'abrstack',condition) end
     anchor:Execute(anchorSnippet)
    end)
    if ok then anchor.abrCondition=condition;anchor.abrShift=scaled else
     A.safe(UnregisterStateDriver,anchor,'abrstack');A.targetAnchor=nil;A.anchorFailed=true;anchor=nil
     A.say('Secure target stacking unavailable; keeping the top row reserved.')
    end
   end
  end
  A.targetCorrection=correction
 end
 A.targetPowerShift=powerShift
 for _,id in ipairs(targetStack) do
  local f,d=frames[id],e[id]
  local isLower=id=='e36' or id=='e35'
  local offset=0
  if isLower then offset=A.targetPowerShift or 0 end
  if id=='e35' then offset=offset+castShift end
  local rowY=d.y+(A.targetCorrection or 0)-offset
  if not A.combat() or (isLower and not f.unitButton) then
   local x,y=d.x*A.scale(),-rowY*A.scaleY()
   local relative=anchor or UIParent
   if f.dynamicX~=x or f.dynamicY~=y or f.dynamicAnchor~=relative then
    local ok=pcall(function() f:ClearAllPoints();f:SetPoint('TOPLEFT',relative,'TOPLEFT',x,y) end)
    if ok then f.dynamicX=x;f.dynamicY=y;f.dynamicAnchor=relative end
   end
  end
 end
end
-- Glowing gold outline around the party member you have targeted (SparklePanel's target gold),
-- so you can see that your click landed. Display only; never targets anything.
local targetBoxes={}
local function targetBox(group)
 local b=targetBoxes[group]
 if b then return b end
 b=CreateFrame('Frame',nil,UIParent);b:SetFrameStrata('HIGH');b:EnableMouse(false);b:Hide()
 -- Same as SparklePanel's target: four crisp 2 px gold edges drawn just inside the bars,
 -- flush with them. No glow, so nothing spills onto the auras below.
 for _,e in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'}}) do
  local t=b:CreateTexture(nil,'OVERLAY');t:SetColorTexture(1,.79,.14,1);t:SetPoint(e[1],b,e[1],0,0);t:SetPoint(e[2],b,e[2],0,0)
  if e[3] then t:SetHeight(2) else t:SetWidth(2) end
 end
 targetBoxes[group]=b;return b
end
local function isTargeted(token)
 if not token or A.safe(UnitExists,'target')~=true then return false end
 local same=A.safe(UnitIsUnit,token,'target')
 if A.public(same) and same==true then return true end
 local a,b=A.safe(UnitGUID,token),A.safe(UnitGUID,'target')
 return A.public(a) and A.public(b) and type(a)=='string' and a==b
end
local function updateTargetBoxes()
 local boxes={}
 for id,f in pairs(A.frames) do
  local d=ABRDB.elements[id]
  local g=d and d.group
  if g and (g=='player' or g:match('^P%d+$')) and (d.text=='NAME' or d.text=='HP' or d.text=='MP') and f:IsShown() then
   local l,r,t,bt=f:GetLeft(),f:GetRight(),f:GetTop(),f:GetBottom()
   if l and r and t and bt then
    local box=boxes[g] or {l=l,r=r,t=t,b=bt};boxes[g]=box
    box.l=math.min(box.l,l);box.r=math.max(box.r,r);box.t=math.max(box.t,t);box.b=math.min(box.b,bt)
   end
  end
 end
 for g,b in pairs(targetBoxes) do if not boxes[g] then b:Hide() end end
 for g,box in pairs(boxes) do
  local on=not A.edit and isTargeted(unit(g))
  if on then
   local b=targetBox(g);local sc=UIParent:GetEffectiveScale()/b:GetEffectiveScale();local pad=0
   -- Kept on screen: bars at the screen's edge (top-left party) lost their top and left line.
   local L,B=math.max(box.l-pad,0),math.max(box.b-pad,0)
   local R,T=math.min(box.r+pad,UIParent:GetRight() or box.r+pad),math.min(box.t+pad,UIParent:GetTop() or box.t+pad)
   b:ClearAllPoints();b:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',L*sc,B*sc);b:SetPoint('TOPRIGHT',UIParent,'BOTTOMLEFT',R*sc,T*sc);b:Show()
  elseif targetBoxes[g] then targetBoxes[g]:Hide() end
 end
end
function A.update()
 if not A.ready then return end
 pcall(updateTargetBoxes)
 for id,f in pairs(A.frames) do local ok,err=pcall(updateOne,id,f);if not ok then A.errors=A.errors or {};if not A.errors[id] then A.errors[id]=tostring(err);A.say(id..' update: '..tostring(err)) end end end
 updatePartyDebuffs()
 updatePartyRange()
 updateAwareness()
 A.dynamicTarget()
end
-- Native bars preserve Blizzard action paging, bindings, drag/drop and combat handling.
function A.nativeLayout()
 -- Diagnostic isolation: do not reposition any Blizzard frames.
end
-- Unit buttons swallow every mouse button, so a spell bound to a mouse button never
-- reached its action bar while hovering a frame. Hand the buttons ABR does not use
-- back to the game; the hovered unit stays [@mouseover], and left/right click keep
-- targeting and opening the menu. The client forbids this call in combat, so it runs
-- only from A.refresh, which always waits for combat to end. Once per button is enough.
local passButtons={'MiddleButton','Button4','Button5'}
local passed=setmetatable({},{__mode='k'})
local passError
local function passMouseButtons(b)
 if not b or passed[b] or A.combat() then return end
 if type(b.SetPassThroughButtons)~='function' then passError='SetPassThroughButtons is not available';return end
 local ok,err=pcall(b.SetPassThroughButtons,b,unpack(passButtons))
 if ok then passed[b]=true else passError=tostring(err) end
end
-- /abrclicks: read-only check. Type it, hover a frame, then press Enter.
SLASH_ABRCLICKS1='/abrclicks';SlashCmdList.ABRCLICKS=function()
 local total,ready=0,0
 for _,f in pairs(A.frames) do if f.unitButton then total=total+1;if passed[f.unitButton] then ready=ready+1 end end end
 A.say('Mouse pass-through: '..ready..' of '..total..' unit buttons ready.'..(ready<total and passError and ' '..passError or ''))
 for i=3,5 do
  local action=A.safe(GetBindingAction,'BUTTON'..i,true)
  A.say((i==3 and 'Middle button' or 'Mouse button '..i)..': '..(A.public(action) and type(action)=='string' and action~='' and action or 'not bound'))
 end
 local foci=A.safe(GetMouseFoci)
 if not A.public(foci) or type(foci)~='table' or #foci==0 then A.say('Under the mouse: nothing.');return end
 for i=1,math.min(#foci,5) do
  local region=foci[i]
  local name=A.safe(function() return region:GetName() end)
  A.say('Under the mouse: '..(A.public(name) and type(name)=='string' and name or 'unnamed frame')..(passed[region] and ' (passes through)' or ''))
 end
end
function A.refresh() if not A.ready then return end; if A.combat() then A.pending=true;return end; A.syncRaidProfile(); for id,f in pairs(A.frames) do if f.unitButton then local u=unit(ABRDB.elements[id].group); f.unitButton:SetAttribute('unit',u);passMouseButtons(f.unitButton) end;A.apply(id) end; A.nativeLayout();A.update();if A.applyNatives then A.applyNatives() end end
-- Big pulls: every mob's nameplate fires UNIT_COMBAT / UNIT_AURA / UNIT_TARGET / casts many
-- times a second. ABR only shows you, your pet, target, focus and your group, so events for
-- nameplate units (and anything else) are skipped instead of making ABR work every frame.
local function abrUnit(u)
 if type(u)~='string' then return false end
 return u=='player' or u=='pet' or u=='target' or u=='focus' or u=='targettarget' or u:find('^party')~=nil or u:find('^raid')~=nil
end
local ev=CreateFrame('Frame');ev:RegisterEvent('PLAYER_LOGIN');ev:RegisterEvent('PLAYER_REGEN_ENABLED');ev:RegisterEvent('PLAYER_REGEN_DISABLED');ev:RegisterEvent('GROUP_ROSTER_UPDATE');ev:RegisterEvent('PLAYER_ROLES_ASSIGNED');ev:RegisterEvent('DISPLAY_SIZE_CHANGED');ev:RegisterEvent('PLAYER_TARGET_CHANGED');ev:RegisterEvent('PLAYER_FOCUS_CHANGED');ev:RegisterEvent('UNIT_SPELLCAST_START');ev:RegisterEvent('UNIT_SPELLCAST_STOP');ev:RegisterEvent('UNIT_SPELLCAST_CHANNEL_START');ev:RegisterEvent('UNIT_SPELLCAST_CHANNEL_STOP');ev:RegisterEvent('UNIT_SPELLCAST_INTERRUPTED');ev:RegisterEvent('UNIT_SPELLCAST_DELAYED');ev:RegisterEvent('UNIT_SPELLCAST_FAILED');ev:RegisterEvent('UNIT_SPELLCAST_CHANNEL_UPDATE');ev:RegisterEvent('UNIT_TARGET');ev:RegisterEvent('UNIT_AURA');ev:RegisterEvent('UNIT_CONNECTION');ev:RegisterEvent('PLAYER_ENTERING_WORLD');pcall(ev.RegisterEvent,ev,'UNIT_COMBAT');ev:SetScript('OnEvent',function(_,event,...)
 if event=='PLAYER_LOGIN' then if A.ready then return end; ABRDB=type(ABRDB)=='table' and ABRDB or {};ABRDB.elements=type(ABRDB.elements)=='table' and ABRDB.elements or {};ABRDB.unitText=type(ABRDB.unitText)=='table' and ABRDB.unitText or {};for k,v in pairs(A.unitTextDefaults) do if ABRDB.unitText[k]==nil then ABRDB.unitText[k]=v end end;migrateRangeOpacity(ABRDB.unitText);if ABRDB.finalBuildVersion~=1 then ABRDB.unitText.classColorNames=true;ABRDB.unitText.classColorHealth=true;ABRDB.finalBuildVersion=1 end;if ABRDB.layoutVersion~=1920 then for id,old in pairs(ABRDB.elements) do if defaults[id] and type(old)=='table' and type(old.x)=='number' and type(old.y)=='number' and type(old.w)=='number' and type(old.h)=='number' and type(old.font)=='number' then convert(old) end end;ABRDB.layoutVersion=1920 end;if not ABRDB.debuff30 then local cfg=ABRDB.elements.name_target;if cfg and cfg.auraBorderPx==1 then cfg.auraBorderPx=2 end;ABRDB.debuff30=true end;if ABRDB.styleVersion~=5 then
 for id,d in pairs(defaults) do local saved=ABRDB.elements[id];if type(saved)=='table' and (d.group=='target' or d.group:match('^P%d+$')) then local offset=d.group=='target' and 48 or 23;if type(saved.y)=='number' then saved.y=saved.y+offset end;if d.text=='HP' or d.text=='TARGET NAME AND HP' or d.text=='MP' or d.text=='TARGET MP' then saved.align='center';saved.font=d.font end end end
 ABRDB.styleVersion=5 end;if ABRDB.targetLayoutVersion~=6 then reorderTarget(ABRDB.elements);ABRDB.targetLayoutVersion=6 end;for id,d in pairs(defaults) do local saved=type(ABRDB.elements[id])=='table' and ABRDB.elements[id] or {};if saved.autoPower==nil and saved.bar and saved.bar~=d.bar then saved.autoPower=false end;for k,v in pairs(d) do if saved[k]==nil then saved[k]=v end end;ABRDB.elements[id]=saved end;migrateTargetBarHeights(ABRDB);migrateCompactParty(ABRDB);migratePartyLeft(ABRDB);migratePartyTop(ABRDB);rollbackPartyInset(ABRDB);migrateTargetRight(ABRDB);for id in pairs(defaults) do make(id) end;A.buildAwareness();A.buildEditor();A.ready=true;A.refresh();A.say('Loaded. /abr edit opens layout editor. /abr wownatives manages Blizzard visibility.');local elapsed=0;ev:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt;if elapsed>=.2 or A.updateSoon then elapsed=0;A.updateSoon=nil;local ok,err=pcall(A.update);if not ok and not A.reported then A.reported=true;A.say('Update error: '..tostring(err)) end end end)
 elseif not A.ready then return
 elseif event=='PLAYER_REGEN_DISABLED' then if A.edit then A.toggle(false) end;A.update()
 elseif event=='PLAYER_REGEN_ENABLED' then A.pending=nil;A.refresh()
 elseif event=='PLAYER_TARGET_CHANGED' then targetHealthColor(A.frames.e17,ABRDB.elements.e17,'target',true);A.update()
 elseif event=='UNIT_COMBAT' then local u,action,_,amount=...;if not abrUnit(u) then return end;damageEvent(u,action,amount);updateAwareness()
 elseif event=='GROUP_ROSTER_UPDATE' then A.refresh()
 elseif event=='PLAYER_ROLES_ASSIGNED' then A.update()
 elseif event=='UNIT_CONNECTION' or event=='UNIT_AURA' or event=='UNIT_TARGET' or event:find('UNIT_SPELLCAST',1,true) then if abrUnit((...)) then A.updateSoon=true end else A.refresh() end
end)
-- Boosted Rest (the Bonus XP icon) is the Camp Tent's one-hour lockout, filed by the game as a
-- debuff. The game's aura displays ignore spell-ID filters for debuffs on friendly players
-- (Blizzard_AuraContainerUtil.lua, CanApplyIdentityCandidateFilters), so it is left out by length:
-- debuffs of an hour or more, and permanent ones, get no red outline. Debuffs that someone in the
-- group can dispel have their own displays and are never left out.
-- ABRDB.harmlessDebuffs[id]: a name = no red border where ABR draws the icon itself; false = keep it.
do
 local BOOSTED_REST=1229451
 local LONGEST=3599
 local function list()
  if type(ABRDB.harmlessDebuffs)~='table' then ABRDB.harmlessDebuffs={} end
  if ABRDB.harmlessDebuffs[BOOSTED_REST]==nil then ABRDB.harmlessDebuffs[BOOSTED_REST]='Boosted Rest' end
  return ABRDB.harmlessDebuffs
 end
 local function auraID(a)
  local id=A.safe(function() return a.spellId end)
  if A.public(id) and type(id)=='number' then return id end
 end
 function A.isHarmless(a)
  local id=auraID(a);return id~=nil and list()[id] and true or false
 end
 local function apply()
  local filters={};if list()[BOOSTED_REST] then filters.maxDuration=LONGEST end
  A.harmlessError=nil;A.harmlessApplied=0
  local function filter(c,group)
   if not c then return end
   local ok,err=pcall(c.SetAuraGroupCandidateFilters,c,group,filters)
   if ok then A.harmlessApplied=A.harmlessApplied+1 else A.harmlessError=tostring(err) end
  end
  for _,f in pairs(A.frames) do if f.nativeAura and f.nativeHarmful then filter(f.nativeAura,'harmful') end end
  for _,p in pairs(rangeParents) do if p.debuff then filter(p.harmful,'abrDebuff') end end
 end
 local watch=CreateFrame('Frame');local wait=0
 watch:SetScript('OnUpdate',function(self,dt)
  wait=wait+dt;if wait<1 then return end
  wait=0;if not A.ready or A.combat() then return end
  self:SetScript('OnUpdate',nil);apply();A.update()
  if A.harmlessError then A.say('Could not stop Bonus XP turning frames red: '..A.harmlessError) end
 end)
 function A.harmlessCommand(msg)
  if A.combat() then A.say('Leave combat first.');return end
  local id=tonumber(msg:match('^notdebuff%s+(%d+)$'))
  if id then
   if list()[id] then list()[id]=false else local n=A.safe(C_Spell and C_Spell.GetSpellName,id);list()[id]=A.public(n) and type(n)=='string' and n or 'spell '..id end
   apply();A.update()
   A.say(list()[id] and list()[id]..': no red border out of combat.' or 'Spell '..id..' is treated as a debuff again.')
   if list()[id] and id~=BOOSTED_REST then A.say('The game does not let addons remove the red frame outline for a single debuff.') end
  else
   local u=A.safe(UnitExists,'target')==true and 'target' or 'player';local api=C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
   A.say('Debuffs on '..(u=='target' and 'your target' or 'you')..':')
   for i=1,40 do
    local a=A.safe(api,u,i,'HARMFUL')
    if not A.public(a) then A.say('  hidden by the game here');break end
    if type(a)~='table' then break end
    local n=auraID(a);local name=A.safe(function() return a.name end);local length=A.safe(function() return a.duration end)
    A.say('  '..(A.public(name) and type(name)=='string' and name or 'hidden name')..' #'..(n or 'hidden')..', '..(A.public(length) and type(length)=='number' and math.floor(length)..' sec' or 'hidden length')..(n and list()[n] and ' (not treated as a debuff)' or ''))
   end
   A.say('Bonus XP filter set on '..tostring(A.harmlessApplied or 0)..' displays. /abr notdebuff NUMBER switches one on or off.')
  end
  if A.harmlessError then A.say('The game refused the filter: '..A.harmlessError) end
 end
end
function A.toggleAuraPreview()
 if A.auraPreview then local f=A.auraPreview;f:SetShown(not f:IsShown());return end
 if A.combat() then A.say('Create aura preview outside combat first.');return end
 local f=CreateFrame('Frame',nil,UIParent);f:SetSize(360,64);f:SetPoint('CENTER',UIParent,'CENTER',0,150);f:SetFrameStrata('DIALOG')
 local bg=texture(f,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.12,.12,.14,.8)
 local label=f:CreateFontString(nil,'OVERLAY','GameFontNormal');label:SetPoint('BOTTOM',f,'TOP',0,3);label:SetText('ABR native target aura preview')
 f.icons={};for i=1,12 do f.icons[i]=true end
 initNativeAura(f,{group='target',w=360/A.scale(),h=32/A.scaleY(),tooltips=true})
 A.auraPreview=f;A.say('Native aura preview: '..tostring(f.nativeAura~=nil)..' '..tostring(f.nativeAuraError or ''));f:Show()
end
local function auraProbe()
 local f=A.frames.e35;local d=ABRDB.elements.e35
 A.say('Target aura row: active='..tostring(f.active)..' enabled='..tostring(d.visible)..' shown='..tostring(f:IsShown()))
 A.say('Renderer: '..(f.nativeAura and 'native AuraContainer' or 'legacy fallback')..' unit='..tostring(f.nativeUnit))
 if f.nativeStackError then A.say('Native stack counter: '..f.nativeStackError) end
 if f.nativeBorderError then A.say('Native dispel border: '..f.nativeBorderError) end
 if f.nativeAuraError then A.say('Native setup/layout error: '..f.nativeAuraError) end
 if f.nativeIconSetupError then A.say('Native icon setup error: '..f.nativeIconSetupError) end
 if f.nativeAura then
  local c=f.nativeAura
  A.say('Groups harmful='..tostring(f.nativeHarmful)..' helpful='..tostring(f.nativeHelpful)..' callbacks='..tostring(f.nativeCreated or 0)..' initialized='..tostring(f.nativeInitialized or 0))
  A.say('Container size='..tostring(A.safe(c.GetWidth,c))..' x '..tostring(A.safe(c.GetHeight,c)))
  if f.nativeCallbackError then A.say('Callback error: '..f.nativeCallbackError) end
  if A.auraPreview then local q=A.auraPreview;A.say('Preview callbacks='..tostring(q.nativeCreated or 0)..' initialized='..tostring(q.nativeInitialized or 0)..' error='..tostring(q.nativeCallbackError or q.nativeAuraError or 'none')) end
 end
 if C_Secrets and C_Secrets.ShouldAurasBeSecret and A.safe(C_Secrets.ShouldAurasBeSecret)~=false then A.say('Aura reads restricted; fallback paused.');return end
 local api=C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
 if not api then A.say('Aura API unavailable');return end
 local scratch=f.probeTexture
 if not scratch then scratch=f:CreateTexture(nil,'ARTWORK');scratch:Hide();f.probeTexture=scratch end
 for _,filter in ipairs({'HARMFUL','HARMFUL|PLAYER','HELPFUL'}) do
  local records,icons,restricted=0,0,0
  for i=1,40 do
   local ok,a=pcall(api,'target',i,filter)
   if not ok then A.say(filter..' API rejected at '..i);break end
   if not A.public(a) then restricted=restricted+1;break end
   if type(a)~='table' then break end
   records=records+1
   local passed,result=pcall(function() local icon=a.icon;if A.public(icon) and icon==nil then return false end;scratch:SetTexture(icon);return true end)
   if passed and result then icons=icons+1 end
  end
  A.say(filter..': records='..records..' renderable='..icons..' restricted='..restricted)
 end
 if A.errors and A.errors.e35 then A.say('Last row error: '..A.errors.e35) end
end
local function dispelProbe()
 local assets=learnedRemovalAssets()
 for _,kind in ipairs({'Curse','Magic','Poison','Disease'}) do
  local id=removalIDs[kind]
  if id then
   local name=A.safe(C_Spell and C_Spell.GetSpellName,id)
   A.say(kind..': '..(A.public(name) and type(name)=='string' and name or 'spell')..' #'..id..' texture='..assets[kind].asset)
  else A.say(kind..': no supported learned player spell') end
 end
 local rows,groups,errors=0,0,0
 for id,f in pairs(A.frames) do
  local d=ABRDB.elements[id]
  if f.icons and friendlyDispelRow(d) then
   rows=rows+1;if f.nativeRemovalGroup and f.nativeAura then groups=groups+1 end
   local err=f.nativeIconSetupError or f.nativeCallbackError or f.nativeAuraError
   if err then errors=errors+1;if errors<=5 then A.say(id..': '..err) end end
  end
 end
 A.say('Friendly aura rows='..rows..' native dispel groups='..groups..' setup errors='..errors)
 for group,p in pairs(rangeParents) do
  local err=p.dispelIconError or p.debuffError
  if err then A.say(group..' center icon: '..err) end
 end
 A.say('Spell selections are resolved at login; /reload after learning a dispel.')
end
SLASH_ABR1='/abr';SlashCmdList.ABR=function(msg) if not A.ready then A.say('Initialization incomplete. /reload and report any Lua errors.');return end; msg=msg:lower():match('^%s*(.-)%s*$');if msg=='actiontest on' or msg=='actiontest off' then if A.combat() then A.say('Leave combat before changing diagnostic mode.');return end;ABRDB.actionDiagnostic=(msg=='actiontest on');ReloadUI() elseif msg=='equip' then if A.equipmentPanel then A.equipmentPanel() else A.say('Equipment module not loaded. Check the ABR installation and reload.') end elseif msg=='paging' or msg=='paging on' or msg=='paging off' then A.pagingCommand(msg) elseif msg=='pagekeys' or msg=='pagekeys reset' then if A.pageKeysCommand then A.pageKeysCommand(msg) end elseif msg:match('^ranks') then if A.ranksCommand then A.ranksCommand(msg) end elseif msg=='aurapreview' then A.toggleAuraPreview() elseif msg=='auraprobe' then auraProbe() elseif msg=='dispelprobe' then dispelProbe() elseif msg=='nameplates bar' or msg=='nameplates bar on' or msg=='nameplates bar off' then if A.nameplatesHealthCommand then A.nameplatesHealthCommand(msg:match('bar%s+(%a+)$')) end elseif msg=='nameplates' then if A.nameplatesOpen then A.nameplatesOpen() end elseif msg=='nameplates probe' then if A.nameplatesProbe then A.nameplatesProbe() end elseif msg=='camp' or msg=='camp toggle' then A.campCommand(msg) elseif msg:match('^flightmap') then A.flightMapCommand(msg) elseif msg:match('^minimap') then A.minimapCommand(msg) elseif msg=='chat' or msg:match('^chat ') then if A.chatLayoutCommand then A.chatLayoutCommand(msg) end elseif msg=='raidpreview' then if not A.combat() then ABRDB.raidPreview=not ABRDB.raidPreview;A.toggle(true) end elseif msg=='mana' then if A.manaPanel then A.manaPanel() end elseif msg=='markerprobe' then if A.markerProbe then A.markerProbe() end elseif msg=='action' then if A.actionRoot then A.actionCommand() else A.say('Diagnostic: custom bars disabled. /abr actiontest on to test.') end elseif msg:match('^action size %d+$') then A.resizePrimary(tonumber(msg:match('%d+$'))) elseif msg=='castprobe' then local function fmt(v) if not A.public(v) then return 'restricted' end;return tostring(v) end;local n,_,_,st,en=A.safe(UnitCastingInfo,'target');local cn,_,_,cs,ce=A.safe(UnitChannelInfo,'target');A.say('Cast: '..fmt(n)..' start='..fmt(st)..' end='..fmt(en)..' channel='..fmt(cn)..' start='..fmt(cs)..' end='..fmt(ce)..' active='..fmt(A.frames.e36.active)..' visible='..fmt(ABRDB.elements.e36.visible));if A.errors and A.errors.e36 then A.say(A.errors.e36) end elseif msg=='action settings' then A.actionPanel() elseif msg=='text' or msg=='unittext' then if A.unitTextPanel then A.unitTextPanel() end elseif msg=='wownatives' or msg=='wownatives restore' then if A.nativeCommand then A.nativeCommand(msg=='wownatives restore') end elseif msg=='native' then if A.combat() then A.say('Leave combat first.');return end;ABRDB.native=not ABRDB.native;if ABRDB.native then A.nativeLayout();A.say('Native layout enabled; verify bars and chat.') else A.say('Native layout disabled. /reload restores Blizzard positions.') end elseif msg=='partyplates' then if A.partyPlatesCommand then A.partyPlatesCommand() end elseif msg=='minimal' then if A.combat() then A.say('Leave combat first.');return end;ABRDB.minimalUnits=not ABRDB.minimalUnits;A.refresh();A.say('Minimal party/raid bars: '..(ABRDB.minimalUnits and 'ON (HP, mana and auras; no name row, no numbers on party or focus)' or 'OFF'))
 elseif msg=='notdebuff' or msg:match('^notdebuff%s+%d+$') then A.harmlessCommand(msg) elseif msg=='collapse' then ABRDB.autoCollapse=ABRDB.autoCollapse==false;A.update();A.say('Auto-collapse: '..(ABRDB.autoCollapse and 'ON' or 'OFF')) elseif msg=='reset' then if A.combat() then return end;StaticPopup_Show('ABR_RESET') elseif msg=='sidebars' or msg=='sidebars reset' then if A.combat() then A.say('after combat.') elseif A.sideOffset then local h,m=A.sideOffset('hp'),A.sideOffset('mp');if msg=='sidebars reset' then h.x,h.y,m.x,m.y,h.hide,m.hide=0,0,0,0,false,false;A.say('side HP / power bars back beside the action bars.') else local hide=not (h.hide and m.hide);h.hide,m.hide=hide,hide;A.say('side HP / power bars '..(hide and 'hidden' or 'shown')) end;if A.applyActions then A.applyActions() end end elseif msg=='lock' then A.toggle(false) elseif msg=='help' then A.say('/abr edit | text | lock | minimal | partyplates | action | action settings | equip | paging | paging on/off | ranks | actiontest on/off | native | wownatives | collapse | markerprobe | auraprobe | dispelprobe | notdebuff [id] | aurapreview | minimap | chat | flightmap | camp | nameplates | nameplates bar [on/off] | nameplates probe | reset | help') else A.toggle(not A.edit) end end
StaticPopupDialogs.ABR_RESET={text='Restore ABR factory defaults?',button1='Reset',button2='Cancel',OnAccept=function() ABRDB.elements=copy(defaults);ABRDB.raidProfiles=nil;ABRDB.raidProfileMode=nil;ABRDB.autoCollapse=true;A.refresh();if A.inspect then A.inspect(A.selected) end end,timeout=0,whileDead=true,hideOnEscape=true}
