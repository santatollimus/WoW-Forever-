-- ABR experimental three-row paging. No action slots are copied or cleared.
-- Native actionpage technique reference: esuvii/ActionBarPaging (MIT), Engine.lua.
-- Independent implementation of a persistent, hardware-driven two-bank selector.
local A=ABR
local prefixes={'ActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton'}
local alternate={2,13,14}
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
 for r=1,3 do for j=1,3 do if base[r]==alternate[j] then error('alternate page overlaps current layout; select normal primary page first') end end end
 if base[2]~=6 or base[3]~=5 then error('bottom native bars are already remapped') end
 proxy=CreateFrame('Frame','ABRPagingState',UIParent,'SecureHandlerStateTemplate')
 for r=1,3 do
  proxy:SetAttribute('base'..r,base[r]);proxy:SetAttribute('alt'..r,alternate[r])
  for i=1,12 do proxy:SetFrameRef('r'..r..'b'..i,_G[prefixes[r]..i]) end
 end
 proxy:SetAttribute('_onstate-bank',apply)
 proxy:SetAttribute('_onstate-context',apply)
 proxy:SetAttribute('state-bank','shield')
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
  if button=='LeftButton' then controller:SetAttribute('state-bank','twohand')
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
 local f=CreateFrame('Frame',nil,UIParent);f:SetSize(150,18);f:SetPoint('BOTTOMRIGHT',_G.MultiBarBottomRightButton12,'TOPRIGHT',0,3);f:EnableMouse(false)
 indicator=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');indicator:SetAllPoints()
 local elapsed=0
 f:SetScript('OnUpdate',function(_,dt)
  elapsed=elapsed+dt;if elapsed<.2 then return end;elapsed=0
  local bank=proxy:GetAttribute('state-bank');local context=proxy:GetAttribute('state-context')
  if not A.public(bank) or not A.public(context) or type(context)~='string' then return end
  if context:sub(1,1)=='s' then indicator:SetText('ABR: SPECIAL BAR')
  elseif bank=='twohand' then indicator:SetText('|cffffc078ABR: '..(A.equipmentName and A.equipmentName('twohand') or '2H')..'|r')
  else indicator:SetText('|cff99ccffABR: '..(A.equipmentName and A.equipmentName('shield') or 'Shield')..'|r') end
 end)
 say('enabled; Shift+wheel up = 2H, down = shield. Alternate pages 2/13/14; existing slots retained.')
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
 if not (type(ABRPagingDB)=='table' and ABRPagingDB.enabled) then return end
 C_Timer.After(0,function()
  local ok,err=pcall(setup)
  if not ok then
   if proxy then pcall(ClearOverrideBindings,proxy);pcall(UnregisterStateDriver,proxy,'context') end
   active=false;ABRPagingDB.enabled=false
   say('setup failed: '..tostring(err)..'; disabled. /reload to restore native pages.')
  end
 end)
end)
