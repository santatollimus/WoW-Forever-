-- ABR experimental three-row paging. No action slots are copied or cleared.
-- Native actionpage technique reference: esuvii/ActionBarPaging (MIT), Engine.lua.
-- Independent implementation of a persistent, hardware-driven two-bank selector.
local A=ABR
local prefixes={'ActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton'}
local alternate={2,13,14}
local third={3,4,15} -- rank mode's page 3
local proxy,click,indicator,active,equipClick
local function say(s) A.say('Paging: '..s) end
local function pageOf(b,i)
 local s=b and b.action
 if not A.public(s) or type(s)~='number' or s<1 or (s-i)%12~=0 then return nil end
 return math.floor((s-1)/12)+1
end
local function currentPages()
 local p={}
 for r,prefix in ipairs(prefixes) do
  p[r]=pageOf(_G[prefix..1],1)
  if not p[r] then return nil end
  for i=2,12 do if pageOf(_G[prefix..i],i)~=p[r] then return nil end end
 end
 return p
end
local function specialPage(name,fallback)
 local fn=C_ActionBar and C_ActionBar[name] or _G[name]
 local n=A.safe(fn)
 if A.public(n) and type(n)=='number' and n>0 then return n end
 return fallback
end
-- Both state handlers use the same secure body. Only the restricted environment
-- writes protected actionpage attributes; insecure event handlers never page in combat.
local apply=[=[
 local context=self:GetAttribute('state-context')
 if not context then return end
 local bank=self:GetAttribute('state-bank') or 'shield'
 local special=string.sub(context,1,1)=='s'
 local main=tonumber(string.sub(context,2))
 if not main then return end
 for row=1,3 do
  local page
  if special then
   page=row==1 and main or self:GetAttribute('base'..row)
  elseif bank=='twohand' then
   page=self:GetAttribute('alt'..row)
  elseif bank=='rankb' then
   page=self:GetAttribute('third'..row)
  else
   page=row==1 and main or self:GetAttribute('base'..row)
  end
  for i=1,12 do
   local native=self:GetFrameRef('r'..row..'b'..i)
   if native then native:SetAttribute('actionpage',page) end
  end
 end
]=]
-- Preserve the proven paging-only binding for unconfigured banks.
function A.refreshEquipmentBindings()
 if not active or A.combat() or not equipClick then return end
 if A.rankMode and A.rankMode() then
  SetOverrideBindingClick(proxy,true,'SHIFT-MOUSEWHEELUP','ABRPagingSwitch','LeftButton')
  SetOverrideBindingClick(proxy,true,'SHIFT-MOUSEWHEELDOWN','ABRPagingSwitch','RightButton')
  return
 end
 for _,v in ipairs({{'twohand','SHIFT-MOUSEWHEELUP','LeftButton',1},{'shield','SHIFT-MOUSEWHEELDOWN','RightButton',2}}) do
  local macro=A.equipmentMacro and A.equipmentMacro(v[1])
  equipClick:SetAttribute('type'..v[4],macro and 'macro' or nil)
  equipClick:SetAttribute('macrotext'..v[4],macro)
  SetOverrideBindingClick(proxy,true,v[2],macro and 'ABREquipmentSwitch' or 'ABRPagingSwitch',v[3])
 end
end
local function setup()
 if active then return end
 if not A.actionBuilt then error('ABR native action layout is not enabled') end
 if A.combat() then error('leave combat and reload') end
 local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
 if loaded and loaded('ActionBarPaging') then error('disable ActionBarPaging first; two paging engines conflict') end
 if not RegisterStateDriver or not SetOverrideBindingClick then error('secure paging APIs unavailable') end
 local base=currentPages()
 if not base then error('could not verify all 36 native action slots') end
 if base[1]>=16 or base[1]==12 then error('leave vehicle/override bar and reload') end
 for r=1,3 do for j=1,3 do if base[r]==alternate[j] or (A.rankMode() and base[r]==third[j]) then error('alternate page overlaps current layout; select normal primary page first') end end end
 if base[2]~=6 or base[3]~=5 then error('bottom native bars are already remapped') end
 proxy=CreateFrame('Frame','ABRPagingState',UIParent,'SecureHandlerStateTemplate')
 for r=1,3 do
  proxy:SetAttribute('base'..r,base[r]);proxy:SetAttribute('alt'..r,alternate[r]);proxy:SetAttribute('third'..r,third[r])
  for i=1,12 do proxy:SetFrameRef('r'..r..'b'..i,_G[prefixes[r]..i]) end
 end
 proxy:SetAttribute('_onstate-bank',apply)
 proxy:SetAttribute('_onstate-context',apply)
 proxy:SetAttribute('state-bank','shield') -- always start on page 1, your own bars
 proxy:SetAttribute('rankmode',A.rankMode() and true or nil)
 -- Keep stance/form and special pages in charge of the main bar in the normal bank.
 -- Other manual native page commands are not supported while this experiment is enabled.
 local default=base[1]
 if default>=7 and default<=10 then default=1 end
 local vehicle=specialPage('GetVehicleBarIndex',16)
 local override=specialPage('GetOverrideBarIndex',18)
 local temp=specialPage('GetTempShapeshiftBarIndex',17)
 local driver=('[vehicleui] s%d; [overridebar] s%d; [possessbar] s%d; [shapeshift] s%d; [bonusbar:1] n7; [bonusbar:2] n8; [bonusbar:3] n9; [bonusbar:4] n10; n%d'):format(vehicle,override,vehicle,temp,default)
 RegisterStateDriver(proxy,'context',driver)
 click=CreateFrame('Button','ABRPagingSwitch',UIParent,'SecureHandlerClickTemplate')
 click:SetSize(1,1);click:EnableMouse(false)
 click:RegisterForClicks('AnyDown','AnyUp')
 click:SetFrameRef('controller',proxy)
 click:SetAttribute('_onclick',[=[
  local controller=self:GetFrameRef('controller')
  if controller:GetAttribute('rankmode') then
   -- Rank pages: wheel up steps 1 > 2 > 3, wheel down steps back. A wheel notch clicks
   -- down and up; only the down half steps.
   if down==false then return end
   local bank=controller:GetAttribute('state-bank')
   if button=='LeftButton' then
    if bank=='shield' then controller:SetAttribute('state-bank','twohand') else controller:SetAttribute('state-bank','rankb') end
   elseif button=='RightButton' then
    if bank=='rankb' then controller:SetAttribute('state-bank','twohand') else controller:SetAttribute('state-bank','shield') end
   end
  elseif button=='LeftButton' then controller:SetAttribute('state-bank','twohand')
  elseif button=='RightButton' then controller:SetAttribute('state-bank','shield') end
 ]=])
 SetOverrideBindingClick(proxy,true,'SHIFT-MOUSEWHEELUP','ABRPagingSwitch','LeftButton')
 SetOverrideBindingClick(proxy,true,'SHIFT-MOUSEWHEELDOWN','ABRPagingSwitch','RightButton')
 active=true
 -- Separate secure action button, so the original paging-only path remains intact.
 local ok,err=pcall(function()
  equipClick=CreateFrame('Button','ABREquipmentSwitch',UIParent,'SecureActionButtonTemplate')
  equipClick:SetSize(1,1);equipClick:EnableMouse(false);equipClick:RegisterForClicks('AnyDown','AnyUp')
  proxy:WrapScript(equipClick,'OnClick',[=[
   local context=control:GetAttribute('state-context')
   if context and string.sub(context,1,1)=='s' then return false end
   if button=='LeftButton' then control:SetAttribute('state-bank','twohand')
   elseif button=='RightButton' then control:SetAttribute('state-bank','shield') end
  ]=])
  A.refreshEquipmentBindings()
 end)
 if not ok then
  equipClick=nil
  SetOverrideBindingClick(proxy,true,'SHIFT-MOUSEWHEELUP','ABRPagingSwitch','LeftButton')
  SetOverrideBindingClick(proxy,true,'SHIFT-MOUSEWHEELDOWN','ABRPagingSwitch','RightButton')
  say('equipment binding unavailable: '..tostring(err)..'; paging remains enabled')
 end
 -- Independent, non-interactive visual status. Never modifies protected buttons.
 -- Just the page number, right of the main bar's up/down arrows (out of the camp button's way).
 local f=CreateFrame('Frame',nil,UIParent);f:SetSize(40,18);f:EnableMouse(false);f:SetFrameStrata('HIGH')
 local arrows=_G.MainActionBar and _G.MainActionBar.ActionBarPageNumber
 if arrows then f:SetPoint('LEFT',arrows,'RIGHT',3,0) else f:SetPoint('BOTTOMRIGHT',_G.MultiBarBottomRightButton12,'TOPRIGHT',0,3) end
 indicator=f:CreateFontString(nil,'OVERLAY','GameFontNormal');indicator:SetAllPoints();indicator:SetJustifyH('LEFT')
 local elapsed=0
 f:SetScript('OnUpdate',function(_,dt)
  elapsed=elapsed+dt;if elapsed<.2 then return end;elapsed=0
  local bank=proxy:GetAttribute('state-bank');local context=proxy:GetAttribute('state-context')
  if not A.public(bank) or not A.public(context) or type(context)~='string' then return end
  if context:sub(1,1)=='s' then indicator:SetText('S')
  elseif A.rankMode() then
   local n=bank=='twohand' and 2 or bank=='rankb' and 3 or 1
   local rk=A.rankFor(n)
   indicator:SetText((n==1 and '|cff99ccff' or '|cffd9a6ff')..n..'|r')
  elseif bank=='twohand' then indicator:SetText('|cffffc078'..(A.equipmentName and A.equipmentName('twohand') or '2H')..'|r')
  else indicator:SetText('|cff99ccff'..(A.equipmentName and A.equipmentName('shield') or 'Shield')..'|r') end
 end)
 if A.rankMode() then say('rank pages on; Shift+wheel up/down steps through pages 1, 2 and 3. Page 1 = highest ranks, page 2 = your rank, page 3 = Rank 1. They fill themselves; /abr ranks for options.');C_Timer.After(7,function() local d=type(ABRPagingDB)=='table' and type(ABRPagingDB.ranks)=='table' and ABRPagingDB.ranks or {};if not d.rebuilt119 then d.rebuilt119=true;d.sig=nil end;A.fillRanks(true) end) -- once: rebuild under the 119 rules
 else say('enabled; Shift+wheel up = 2H, down = shield. Alternate pages 2/13/14; existing slots retained.') end
end
function A.pagingCommand(msg)
 if msg=='paging on' or msg=='paging off' then
  if A.combat() then say('leave combat before enabling or disabling');return end
  ABRPagingDB=type(ABRPagingDB)=='table' and ABRPagingDB or {}
  ABRPagingDB.enabled=msg=='paging on';ReloadUI();return
 end
 local p=currentPages()
 local bank=active and proxy:GetAttribute('state-bank') or 'off'
 if not A.public(bank) then bank='restricted' end
 say('bank='..tostring(bank)..'; actual pages='..(p and table.concat(p,'/') or 'unknown/mixed')..'; alternate=2/13/14')
 if not active then say('/abr paging on enables the experimental bindings; /abr paging off restores native behavior after reload.') end
end
local ev=CreateFrame('Frame');ev:RegisterEvent('PLAYER_LOGIN')
ev:SetScript('OnEvent',function()
 -- Once: turn paging back on after the old "reloaded in combat" failure switched it off.
 if type(ABRPagingDB)=='table' and ABRPagingDB.enabled==false and not ABRPagingDB.back139 then ABRPagingDB.enabled=true end
 if type(ABRPagingDB)=='table' then ABRPagingDB.back139=true end
 if not (type(ABRPagingDB)=='table' and ABRPagingDB.enabled) then return end
 C_Timer.After(0,function()
  -- Reloaded mid-fight: wait for combat to end and set up then, instead of switching off.
  if A.combat() then
   local w=CreateFrame('Frame');w:RegisterEvent('PLAYER_REGEN_ENABLED')
   w:SetScript('OnEvent',function(self) self:UnregisterAllEvents();local ok,err=pcall(setup);if ok then say('paging ready (set up after combat).') else say('paging setup failed: '..tostring(err)) end end)
   say('paging will turn on when combat ends.');return
  end
  local ok,err=pcall(setup)
  if not ok then
   if proxy then pcall(ClearOverrideBindings,proxy);pcall(UnregisterStateDriver,proxy,'context') end
   active=false;ABRPagingDB.enabled=false
   say('setup failed: '..tostring(err)..'; disabled. /reload to restore native pages.')
  end
 end)
end)

---------------------------------------------------------------- rank pages
-- Per character. Page 1 is your own bars; ABR copies it onto pages 2 and 3 with
-- every ranked spell swapped to the rank you chose for that page. Items, macros
-- and unranked spells are copied as they are. Only empty or ABR-filled pages are
-- written, and only out of combat. Flipping pages works in combat.
local function rdb()
 ABRPagingDB=type(ABRPagingDB)=='table' and ABRPagingDB or {}
 ABRPagingDB.ranks=type(ABRPagingDB.ranks)=='table' and ABRPagingDB.ranks or {}
 return ABRPagingDB.ranks
end
function A.rankMode() return rdb().on==true end
function A.rankFor(n) if n==3 then return 1 end return rdb()[n] end
local pending=false
-- name -> spell IDs by rank, from the spellbook
local function spellbookRanks()
 local byName={}
 local function add(id,name,sub)
  if not A.public(id) or type(id)~='number' or not A.public(name) or type(name)~='string' then return end
  local rank=A.public(sub) and type(sub)=='string' and tonumber(sub:match('(%d+)')) or nil
  local t=byName[name] or {};byName[name]=t;t[#t+1]={id=id,rank=rank}
 end
 if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
  local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  for line=1,(A.safe(C_SpellBook.GetNumSpellBookSkillLines) or 0) do
   local info=A.safe(C_SpellBook.GetSpellBookSkillLineInfo,line)
   if type(info)=='table' and info.itemIndexOffset and info.numSpellBookItems then
    for i=info.itemIndexOffset+1,info.itemIndexOffset+info.numSpellBookItems do
     local it=A.safe(C_SpellBook.GetSpellBookItemInfo,i,bank)
     if type(it)=='table' and it.spellID and not it.isPassive then
      local sub=it.subName
      if (not sub or sub=='') and C_Spell and C_Spell.GetSpellSubtext then sub=A.safe(C_Spell.GetSpellSubtext,it.spellID) end
      add(it.spellID,it.name,sub)
     end
    end
   end
  end
 elseif GetNumSpellTabs then
  for tab=1,GetNumSpellTabs() do
   local _,_,offset,count=GetSpellTabInfo(tab)
   for i=offset+1,offset+count do
    local name,sub=GetSpellBookItemName(i,'spell');local kind,id=GetSpellBookItemInfo(i,'spell')
    if kind=='SPELL' then add(id,name,sub) end
   end
  end
 end
 for _,t in pairs(byName) do
  for i,e in ipairs(t) do e.order=i end
  table.sort(t,function(a,b) if a.rank and b.rank and a.rank~=b.rank then return a.rank<b.rank end return a.order<b.order end)
 end
 return byName
end
local function spellName(id) local n=C_Spell and C_Spell.GetSpellName and A.safe(C_Spell.GetSpellName,id) or (GetSpellInfo and A.safe(GetSpellInfo,id));return A.public(n) and n or nil end
local function pickSpell(id) if C_Spell and C_Spell.PickupSpell then C_Spell.PickupSpell(id) else PickupSpell(id) end end
local function pickItem(id) if C_Item and C_Item.PickupItem then C_Item.PickupItem(id) else PickupItem(id) end end
local function knows(sid)
 if not A.public(sid) or type(sid)~='number' then return nil end
 return A.safe(IsPlayerSpell,sid)==true or A.safe(IsSpellKnown,sid)==true or (C_SpellBook and C_SpellBook.IsSpellKnown and A.safe(C_SpellBook.IsSpellKnown,sid)==true)
end
-- The spell now on the cursor, if it is one you know.
local function cursorKnown()
 local kind,a,b,c=GetCursorInfo()
 if kind~='spell' then return false end
 for _,v in ipairs({c,a,b}) do local k=knows(v); if k~=nil then return k end end
 return true -- cannot tell: trust it
end
-- The macro in an action slot. For a macro that casts a spell the game may report that
-- spell instead of the macro, so it is found by name, then by its spell, then by icon.
local function macroOf(slot,id)
 local name=A.safe(GetActionText,slot)
 if A.public(name) and type(name)=='string' and name~='' then
  local i=A.safe(GetMacroIndexByName,name); if type(i)=='number' and i>0 then return i end
 end
 local icon=A.safe(GetActionTexture,slot)
 local total=(A.safe(GetNumMacros) or 0); local char=select(2,GetNumMacros()) or 0
 local function each(fn)
  for i=1,total do if fn(i) then return i end end
  for i=121,120+char do if fn(i) then return i end end
 end
 local bySpell=type(id)=='number' and GetMacroSpell and each(function(i) return A.safe(GetMacroSpell,i)==id end)
 if bySpell then return bySpell end
 local byIcon=icon and each(function(i) local _,ic=GetMacroInfo(i); return ic==icon end)
 if byIcon then return byIcon end
 if type(id)=='number' and GetMacroInfo(id) then return id end
end
local function slotEmpty(slot) return A.safe(HasAction,slot)~=true end
-- Fill pages 2 and 3. quiet=true skips chat unless something is wrong.
local function fillNow(quiet)
 local d=rdb()
 local base={1,6,5} -- caster main bar, bottom left, bottom right
 local book=spellbookRanks()
 d.owned=type(d.owned)=='table' and d.owned or {}
 local swapped,missing,failed=0,{},{}
 -- Page 2 is yours: ABR never fills or changes it. Only page 3 (Rank 1) is filled.
 for n,pages in pairs({[3]=third}) do
  -- Never write over a page someone else filled.
  for _,pg in ipairs(pages) do
   if not d.owned[pg] then
    for i=1,12 do if not slotEmpty((pg-1)*12+i) then
     if not quiet or not d.warned then say('page '..pg..' already has actions, so rank page '..n..' was not filled. Clear it or pick other bars.') end
     d.warned=true;return
    end end
   end
  end
  local want=n==3 and 1 or (d[2] or 2) -- page 3 is always the lowest rank
  for row=1,3 do
   local pg=pages[row];d.owned[pg]=true
   for i=1,12 do
    local src,dst=(base[row]-1)*12+i,(pages[row]-1)*12+i
    local kind,id=GetActionInfo(src)
    local dkind=GetActionInfo(dst)
    local placed=false
    -- Macros are yours to add on pages 2 and 3: never copied from page 1, never overwritten.
    if kind=='macro' or dkind=='macro' then kind='keep' end
    if kind=='spell' and A.public(id) and type(id)=='number' then
     -- Always fill the slot: the exact rank from the spellbook, else the spell by name with
     -- that rank, else the nearest known rank, else the spell from page 1.
     local name=spellName(id)
     local list=book[name or '']
     local exact,near
     for _,e in ipairs(list or {}) do
      if e.rank==want then exact=e end
      if e.rank and e.rank<=want and (not near or e.rank>near.rank) then near=e end
     end
     local tries={}
     if exact then tries[#tries+1]=exact.id end
     if near then tries[#tries+1]=near.id end
     tries[#tries+1]=id
     for n,t in ipairs(tries) do
      ClearCursor();pcall(pickSpell,t)
      -- A rank you have not learned would leave an empty-looking slot: skip it (page 1's spell is always kept).
      if GetCursorInfo() and t~=id and not cursorKnown() then ClearCursor() end
      if GetCursorInfo() then
       if t~=id then swapped=swapped+1 end
       if not exact and n>1 and t==(near and near.id) then missing[name or '?']=near.rank end
       break
      end
     end
     placed=true
    elseif kind=='item' and A.public(id) then pickItem(id);placed=true
    end
    if placed and not GetCursorInfo() then local f=(row==1 and 'main bar ' or (row==2 and 'bottom left bar ' or 'bottom right bar '))..'button '..i..' ('..tostring(kind)..')'; if not failed[f] then failed[f]=true; failed[#failed+1]=f end end
    if placed and GetCursorInfo() then PlaceAction(dst);ClearCursor()
     if kind=='spell' then
      local _,got=GetActionInfo(dst)
      local gotRank,floor
      local list=book[spellName(id) or '']
      for _,e in ipairs(list or {}) do
       if e.id==got then gotRank=e.rank end
       if e.rank and e.rank<=want and knows(e.id) and (not floor or e.rank>floor) then floor=e.rank end
      end
      if (gotRank and floor and gotRank<floor) or (not A.public(got)) then
       ClearCursor();pcall(pickSpell,id);if GetCursorInfo() then PlaceAction(dst) end;ClearCursor()
      end
     end
    elseif kind~='keep' and not slotEmpty(dst) then PickupAction(dst);ClearCursor() end
   end
  end
 end
 d.warned=nil
 if quiet then return true end
 do
  say(('page 3 filled with Rank 1. Page 2 is yours and was not touched.'))
  for name,rk in pairs(missing) do say(name..' only goes up to Rank '..rk..' for you so far; using that.') end
  for _,f in ipairs(failed) do say('could not copy '..f..' from page 1. Tell Claude.') end
 end
 return true
end
-- Your own bars (page 1: main, bottom left, bottom right) get the highest rank you know of
-- every ranked spell. Runs at login and with /abr ranks max. Out of combat only.
function A.maxRanks(quiet)
 if A.combat() then if not quiet then say('leave combat first') end;return end
 if GetCursorInfo() then if not quiet then say('empty your cursor first') end;return end
 local book=spellbookRanks()
 local get=(C_CVar and C_CVar.GetCVar) or GetCVar;local set=(C_CVar and C_CVar.SetCVar) or SetCVar
 local sfx=A.safe(get,'Sound_EnableSFX')
 if sfx=='1' then pcall(set,'Sound_EnableSFX','0') end
 local fixed=0
 pcall(function()
  for _,pg in ipairs({1,6,5}) do
   for i=1,12 do
    local slot=(pg-1)*12+i
    local kind,id=GetActionInfo(slot)
    if kind=='spell' and A.public(id) and type(id)=='number' then
     local list=book[spellName(id) or '']
     local best
     if list then for k=#list,1,-1 do if list[k].rank and knows(list[k].id) then best=list[k];break end end end
     if best and best.id~=id then
      local cur
      for _,e in ipairs(list) do if e.id==id then cur=e end end
      if not (cur and cur.rank and cur.rank>=best.rank) then
       ClearCursor();pcall(pickSpell,best.id)
       if GetCursorInfo() then PlaceAction(slot);fixed=fixed+1 end
       ClearCursor()
      end
     end
    end
   end
  end
 end)
 ClearCursor()
 if sfx=='1' then pcall(set,'Sound_EnableSFX','1') end
 if fixed>0 or not quiet then say('page 1: '..fixed..' spells set to their highest rank.') end
end
-- Everything the pages are built from: page 1's 36 slots, the chosen ranks, the spells and
-- macros you know. When it has not changed, the pages are left alone.
local function signature()
 local d=rdb()
 local parts={tostring(d[2]),tostring(d[3])}
 for _,pg in ipairs({1,6,5}) do
  for i=1,12 do local kind,id=GetActionInfo((pg-1)*12+i);parts[#parts+1]=tostring(kind)..':'..tostring(A.public(id) and id or '?') end
 end
 local book=spellbookRanks();local names={}
 for name,list in pairs(book) do local ids={} for _,e in ipairs(list) do ids[#ids+1]=e.id end;names[#names+1]=name..'='..table.concat(ids,',') end
 table.sort(names);parts[#parts+1]=table.concat(names,';')
 local g,c=0,0;if GetNumMacros then g,c=GetNumMacros() end;parts[#parts+1]=tostring(g)..'/'..tostring(c)
 if GetMacroInfo then
  local function add(i) local n,ic=GetMacroInfo(i);if n then parts[#parts+1]=tostring(n)..'#'..tostring(ic) end end
  for i=1,g or 0 do add(i) end;for i=121,120+(c or 0) do add(i) end
 end
 return table.concat(parts,'|')
end
-- Picking up and placing actions makes the game's pickup sounds, so sound effects are
-- muted while ABR fills, and filling only happens when something changed.
function A.fillRanks(quiet,force)
 local d=rdb()
 if not d.on or not active then return end
 if A.combat() then pending=true;return end
 pending=false
 if GetCursorInfo() then if not quiet then say('empty your cursor first') end;pending=true;return end
 local sig=signature()
 if not force and d.sig==sig then return true end -- pages already good
 local get=(C_CVar and C_CVar.GetCVar) or GetCVar;local set=(C_CVar and C_CVar.SetCVar) or SetCVar
 local sfx=A.safe(get,'Sound_EnableSFX')
 if sfx=='1' then pcall(set,'Sound_EnableSFX','0') end
 local ok,err=pcall(fillNow,quiet)
 local filled=ok and err==true
 ClearCursor()
 if sfx=='1' then pcall(set,'Sound_EnableSFX','1') end
 if not ok then
  if proxy and not A.combat() then pcall(proxy.SetAttribute,proxy,'state-bank','shield') end
  say('could not fill the rank pages, back on page 1: '..tostring(err));return
 end
 if not filled then return end -- a page was in use, so it was not filled
 d.sig=signature() -- the pages themselves are not part of it, so this matches until something real changes
 return true
end
function A.ranksCommand(msg)
 local d=rdb()
 local a,b=msg:match('^ranks%s+(%d)%s+(%d+)$')
 if msg=='ranks on' or msg=='ranks off' then
  if A.combat() then say('leave combat first');return end
  d.on=msg=='ranks on'
  if d.on then ABRPagingDB.enabled=true end
  ReloadUI();return
 elseif a then
  a,b=tonumber(a),tonumber(b)
  if a~=2 then say('only page 2 can be set: page 1 is your highest ranks, page 3 is Rank 1.');return end
  d[a]=b;say('page '..a..' will use Rank '..b..'.');A.fillRanks(false,true)
  return
 elseif msg=='ranks fill' then A.fillRanks(false,true);return
 elseif msg=='ranks max' then A.maxRanks(false);return end
 say('rank pages '..(d.on and 'ON' or 'OFF')..'. Page 1 = your bars at highest rank, page 2 = Rank '..(d[2] or 2)..', page 3 = Rank 1. Macros on pages 2 and 3 are yours to add.')
 say('/abr ranks on|off, /abr ranks 2 5 (page 2 uses Rank 5), /abr ranks fill (refill now), /abr ranks max (page 1 to highest ranks).')
end
local mx=CreateFrame('Frame');mx:RegisterEvent('PLAYER_LOGIN')
mx:SetScript('OnEvent',function() C_Timer.After(4,function() A.maxRanks(true) end) end)
local rf=CreateFrame('Frame')
rf:RegisterEvent('PLAYER_REGEN_ENABLED');rf:RegisterEvent('SPELLS_CHANGED');rf:RegisterEvent('ACTIONBAR_SLOT_CHANGED');rf:RegisterEvent('UPDATE_MACROS')
local filling=false
rf:SetScript('OnEvent',function(_,event,slot)
 if not A.rankMode() or not active or filling then return end
 if event=='ACTIONBAR_SLOT_CHANGED' then
  -- Only your own page 1 bars trigger a refill.
  if type(slot)~='number' or not (slot<=12 or (slot>60 and slot<=72) or (slot>48 and slot<=60)) then return end
 elseif event=='PLAYER_REGEN_ENABLED' and not pending then return end
 rf.wait=.5
end)
rf:SetScript('OnUpdate',function(_,dt)
 if not rf.wait then return end
 rf.wait=rf.wait-dt;if rf.wait>0 then return end
 rf.wait=nil;filling=true;pcall(A.fillRanks,true);filling=false
end)
