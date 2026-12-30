-- ABR experimental three-row paging. No action slots are copied or cleared.
-- Native actionpage technique reference: esuvii/ActionBarPaging (MIT), Engine.lua.
-- Independent implementation of a persistent, hardware-driven two-bank selector.
local A=ABR
local prefixes={'ActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton'}
local alternate={2,13,14}
local third={3,4,15} -- three-page mode's page 3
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
-- Your two page keys. Default Shift + mouse wheel up / down; /abr pagekeys sets your own.
local function pageKey(which)
 local d=type(ABRPagingDB)=='table' and ABRPagingDB or {}
 local k=which=='up' and d.upKey or d.downKey
 if type(k)=='string' and k~='' then return k end
 return which=='up' and 'SHIFT-MOUSEWHEELUP' or 'SHIFT-MOUSEWHEELDOWN'
end
local function nice(k) return (k:gsub('MOUSEWHEELUP','wheel up'):gsub('MOUSEWHEELDOWN','wheel down'):gsub('BUTTON(%d)','mouse %1'):gsub('%-','+')) end
-- Preserve the proven paging-only binding for unconfigured banks.
function A.refreshEquipmentBindings()
 if not active or A.combat() or not equipClick then return end
 if A.rankMode and A.rankMode() then
  SetOverrideBindingClick(proxy,true,pageKey('up'),'ABRPagingSwitch','LeftButton')
  SetOverrideBindingClick(proxy,true,pageKey('down'),'ABRPagingSwitch','RightButton')
  return
 end
 for _,v in ipairs({{'twohand',pageKey('up'),'LeftButton',1},{'shield',pageKey('down'),'RightButton',2}}) do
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
 -- The main bar was left on another native page (2, 3, 4...). Put it back on page 1 and carry on
 -- instead of switching paging off.
 local function overlaps(v) for j=1,3 do if v==alternate[j] or (A.rankMode() and v==third[j]) then return true end end end
 if overlaps(base[1]) then
  if type(ChangeActionBarPage)=='function' then pcall(ChangeActionBarPage,1) end
  base[1]=1
 end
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
   -- Three pages: wheel up steps 1 > 2 > 3, wheel down steps back. A wheel notch clicks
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
 SetOverrideBindingClick(proxy,true,pageKey('up'),'ABRPagingSwitch','LeftButton')
 SetOverrideBindingClick(proxy,true,pageKey('down'),'ABRPagingSwitch','RightButton')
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
  SetOverrideBindingClick(proxy,true,pageKey('up'),'ABRPagingSwitch','LeftButton')
  SetOverrideBindingClick(proxy,true,pageKey('down'),'ABRPagingSwitch','RightButton')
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
   indicator:SetText((n==1 and '|cff99ccff' or '|cffd9a6ff')..n..'|r')
  elseif bank=='twohand' then indicator:SetText('|cffffc078'..(A.equipmentName and A.equipmentName('twohand') or '2H')..'|r')
  else indicator:SetText('|cff99ccff'..(A.equipmentName and A.equipmentName('shield') or 'Shield')..'|r') end
 end)
 if A.rankMode() then say('three pages on; '..nice(pageKey('up'))..' / '..nice(pageKey('down'))..' step through pages 1, 2 and 3. All three are yours: ABR never fills or changes them.')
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

---------------------------------------------------------------- three pages
-- Per character (/abr ranks on). Pages 1, 2 and 3 all belong to the player: nothing here
-- writes to an action slot by itself. Only /abr ranks max does, when it is typed.
local function rdb()
 ABRPagingDB=type(ABRPagingDB)=='table' and ABRPagingDB or {}
 ABRPagingDB.ranks=type(ABRPagingDB.ranks)=='table' and ABRPagingDB.ranks or {}
 return ABRPagingDB.ranks
end
function A.rankMode() return rdb().on==true end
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
local function knows(sid)
 if not A.public(sid) or type(sid)~='number' then return nil end
 return A.safe(IsPlayerSpell,sid)==true or A.safe(IsSpellKnown,sid)==true or (C_SpellBook and C_SpellBook.IsSpellKnown and A.safe(C_SpellBook.IsSpellKnown,sid)==true)
end
-- Your own bars (page 1: main, bottom left, bottom right) get the highest rank you know of
-- every ranked spell. Only runs when /abr ranks max is typed. Out of combat only.
local function maxRanks()
 if A.combat() then say('leave combat first');return end
 if GetCursorInfo() then say('empty your cursor first');return end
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
 say('page 1: '..fixed..' spells set to their highest rank.')
end
function A.ranksCommand(msg)
 local d=rdb()
 if msg=='ranks on' or msg=='ranks off' then
  if A.combat() then say('leave combat first');return end
  d.on=msg=='ranks on'
  if d.on then ABRPagingDB.enabled=true end
  ReloadUI();return
 elseif msg=='ranks max' then maxRanks();return end
 say('three pages '..(d.on and 'ON' or 'OFF')..'. Pages 1, 2 and 3 are all yours; ABR never fills or changes them.')
 say('/abr ranks on|off turns the third page on or off. /abr ranks max sets page 1 spells to your highest ranks, only when you type it.')
end

---------------------------------------------------------------- custom page keys
-- /abr pagekeys: press your key for "page up", then your key for "page down".
-- Any key, mouse button or wheel, with Shift / Ctrl / Alt. Escape cancels.
-- /abr pagekeys reset goes back to Shift + mouse wheel.
local function rebind()
 if not active or not proxy or A.combat() then return end
 pcall(ClearOverrideBindings,proxy)
 if equipClick and A.refreshEquipmentBindings then A.refreshEquipmentBindings()
 else
  SetOverrideBindingClick(proxy,true,pageKey('up'),'ABRPagingSwitch','LeftButton')
  SetOverrideBindingClick(proxy,true,pageKey('down'),'ABRPagingSwitch','RightButton')
 end
end
local catcher
local function combo(key)
 local m=''
 if IsAltKeyDown() then m=m..'ALT-' end
 if IsControlKeyDown() then m=m..'CTRL-' end
 if IsShiftKeyDown() then m=m..'SHIFT-' end
 return m..key
end
local function capture()
 if A.combat() then say('leave combat to set page keys.');return end
 if not catcher then
  local f=CreateFrame('Frame','ABRPageKeyCatcher',UIParent,'BackdropTemplate')
  f:SetSize(340,90);f:SetPoint('CENTER',0,120);f:SetFrameStrata('DIALOG');f:EnableMouse(true);f:EnableMouseWheel(true);f:EnableKeyboard(true)
  if f.SetBackdrop then f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8x8',edgeFile='Interface\\Buttons\\WHITE8x8',edgeSize=2});f:SetBackdropColor(.05,.05,.06,.92);f:SetBackdropBorderColor(.85,.7,.3,1) end
  f.text=f:CreateFontString(nil,'OVERLAY','GameFontHighlight');f.text:SetPoint('TOPLEFT',12,-12);f.text:SetPoint('BOTTOMRIGHT',-12,12);f.text:SetJustifyH('CENTER')
  local function take(key)
   if key=='ESCAPE' then f:Hide();say('page keys unchanged.');return end
   if key:match('SHIFT$') or key:match('CTRL$') or key:match('ALT$') then return end -- wait for the real key
   local k=combo(key)
   if f.step=='up' then f.up=k;f.step='down';f.text:SetText('Page UP: |cffffd100'..nice(k)..'|r\n\nNow press your key for |cffffd100page DOWN|r')
   else
    if k==f.up then f.text:SetText('That is already page up. Pick a different key for |cffffd100page DOWN|r');return end
    ABRPagingDB=type(ABRPagingDB)=='table' and ABRPagingDB or {}
    ABRPagingDB.upKey=f.up;ABRPagingDB.downKey=k;f:Hide();rebind()
    say('page keys: up = '..nice(f.up)..', down = '..nice(k)..'. /abr pagekeys reset for Shift+wheel.')
   end
  end
  f:SetScript('OnKeyDown',function(_,key) if f.SetPropagateKeyboardInput then f:SetPropagateKeyboardInput(false) end;take(key) end)
  f:SetScript('OnMouseWheel',function(_,d) take(d>0 and 'MOUSEWHEELUP' or 'MOUSEWHEELDOWN') end)
  f:SetScript('OnMouseDown',function(_,b) local map={LeftButton='BUTTON1',RightButton='BUTTON2',MiddleButton='BUTTON3',Button4='BUTTON4',Button5='BUTTON5'};if map[b] then take(map[b]) end end)
  f:SetScript('OnEvent',function() if f:IsShown() then f:Hide();say('page keys unchanged (combat started).') end end)
  f:RegisterEvent('PLAYER_REGEN_DISABLED')
  catcher=f
 end
 catcher.step='up';catcher.up=nil
 catcher.text:SetText('Press your key for |cffffd100page UP|r\n(any key, mouse button or wheel, with Shift/Ctrl/Alt)\n|cff999999Escape cancels|r')
 catcher:Show()
end
function A.pageKeysCommand(msg)
 if msg=='pagekeys reset' then
  if A.combat() then say('leave combat to reset page keys.');return end
  if type(ABRPagingDB)=='table' then ABRPagingDB.upKey=nil;ABRPagingDB.downKey=nil end
  rebind();say('page keys back to Shift + wheel up / down.')
 else capture() end
end
