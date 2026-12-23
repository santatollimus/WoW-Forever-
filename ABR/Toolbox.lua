-- ABR Toolbox: a tiny movable on-screen toolbox. Click opens a panel with every /abr command
-- as a button; drag moves it. Buttons run the same slash commands, so behavior is identical.
local A=ABR
local SIZE=22
local function run(cmd) if SlashCmdList and SlashCmdList.ABR then SlashCmdList.ABR(cmd) end end

local groups={
 {'Layout',{
  {'Edit layout','edit'},{'Lock layout','lock'},
  {'Unit text','text'},{'Mana alert','mana'},
  {'Auto-collapse','collapse'},{'Raid preview','raidpreview'},
  {'Aura preview','aurapreview'},{'Minimap','minimap'},{"Murphy's Campsite",'camp'},
 }},
 {'Action bars',{
  {'Action bar settings','action settings'},{'Equipment loadouts','equip'},
  {'Action mode on/off','action'},{'Paging status','paging'},
  {'Paging ON (reload)','paging on'},{'Paging OFF (reload)','paging off'},
  {'Custom bars ON (reload)','actiontest on'},{'Custom bars OFF (reload)','actiontest off'},
 }},
 {'WoW native UI',{
  {'WoW natives','wownatives'},{'Restore natives (reload)','wownatives restore'},
  {'Native layout','native'},{'Nameplates','nameplates'},
  {'Combat details',function() if A.combatDetails then A.combatDetails() end end},
 }},
 {'Chat',{
  {'Friends & Social',function() local r=A.chatMenuRows;if r and r[1] then r[1][2]() end end},
  {'Chat Channels',function() local r=A.chatMenuRows;if r and r[2] then r[2][2]() end end},
  {'Chat Menu',function() local r=A.chatMenuRows;if r and r[3] then r[3][2]() end end},
  {"Murphy's Chat Log",'chat'},
 }},
 {'Combat numbers',slider=true},
 {'Diagnostics',{
  {'Cast probe','castprobe'},{'Aura probe','auraprobe'},
  {'Marker probe','markerprobe'},{'Party probe',function() if SlashCmdList.ABRPARTYPROBE then SlashCmdList.ABRPARTYPROBE() end end},
 }},
 {'',{
  {'Reload UI',function() if InCombatLockdown() then A.say('Leave combat before reloading.') else ReloadUI() end end},
  {'Reset to defaults','reset'},
 }},
}

local panel
local function makePanel()
 local p=CreateFrame('Frame','ABRToolboxPanel',UIParent,'BackdropTemplate');panel=p
 p:SetFrameStrata('DIALOG');p:EnableMouse(true);p:SetMovable(true);p:SetClampedToScreen(true)
 p:RegisterForDrag('LeftButton');p:SetScript('OnDragStart',p.StartMoving);p:SetScript('OnDragStop',p.StopMovingOrSizing)
 p:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1})
 p:SetBackdropColor(.10,.11,.14,.98);p:SetBackdropBorderColor(.35,.36,.42,1)
 local icon=p:CreateTexture(nil,'ARTWORK');icon:SetTexture('Interface\\AddOns\\ABR\\Toolbox.tga');icon:SetSize(20,20);icon:SetPoint('TOPLEFT',12,-10)
 local title=p:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('LEFT',icon,'RIGHT',6,0);title:SetText('ABR Toolbox')
 local close=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');close:SetSize(65,22);close:SetPoint('TOPRIGHT',-10,-8);close:SetText('Close');close:SetScript('OnClick',function() p:Hide() end)
 local W,BW,BH=360,165,22
 local y=40
 for _,g in ipairs(groups) do
  if g[1]~='' then local l=p:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');l:SetPoint('TOPLEFT',14,-y);l:SetText(g[1]);y=y+16 end
  if g.slider then
   local sl=CreateFrame('Slider',nil,p,'OptionsSliderTemplate');sl:SetPoint('TOPLEFT',20,-(y+14));sl:SetSize(W-120,16)
   sl:SetMinMaxValues(30,250);sl:SetValueStep(5);sl:SetObeyStepOnDrag(true)
   if sl.Low then sl.Low:SetText('30%') end;if sl.High then sl.High:SetText('250%') end
   local txt=sl:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');txt:SetPoint('BOTTOM',sl,'TOP',0,3)
   local busy
   local function show(v) txt:SetText('Damage, heal and XP numbers: '..v..'%') end
   sl:SetScript('OnValueChanged',function(_,v)
    v=math.floor(v/5+.5)*5;show(v)
    if not busy then A.combatTextSize(v,true) end
   end)
   p:HookScript('OnShow',function() local v=A.combatTextSize() ;busy=true;sl:SetValue(v);show(v);busy=false end)
   local save=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');save:SetSize(64,22);save:SetPoint('LEFT',sl,'RIGHT',14,0);save:SetText('Save')
   save:SetScript('OnClick',function()
    local v=math.floor(sl:GetValue()/5+.5)*5
    A.combatTextSize(v,false);A.combatTextReported=nil;A.combatTextSize(v,true)
    A.say('Combat numbers saved at '..ABRDB.combatTextSize..'%. ABR puts this back every time you log in.')
   end)
   y=y+44
  end
  for i,item in ipairs(g[2] or {}) do
   local col=(i-1)%2;if col==0 and i>1 then y=y+BH+4 end
   local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');b:SetSize(BW,BH);b:SetPoint('TOPLEFT',12+col*(BW+6),-y);b:SetText(item[1])
   local act=item[2]
   b:SetScript('OnClick',function() if type(act)=='function' then act() else run(act) end end)
  end
  if g[2] then y=y+BH+12 end
 end
 p:SetSize(W,y+4);p:SetPoint('CENTER',UIParent,'CENTER',0,60)
 tinsert(UISpecialFrames,'ABRToolboxPanel')
 p:Hide()
end

local function db()
 ABRDB.toolbox=type(ABRDB.toolbox)=='table' and ABRDB.toolbox or {}
 return ABRDB.toolbox
end
local button
local function build()
 local d=db()
 button=CreateFrame('Button','ABRToolboxButton',UIParent)
 button:SetSize(SIZE,SIZE);button:SetFrameStrata('MEDIUM');button:SetClampedToScreen(true)
 button:SetMovable(true);button:EnableMouse(true);button:RegisterForDrag('LeftButton');button:RegisterForClicks('LeftButtonUp')
 local t=button:CreateTexture(nil,'ARTWORK');t:SetAllPoints();t:SetTexture('Interface\\AddOns\\ABR\\Toolbox.tga');button.icon=t
 local hl=button:CreateTexture(nil,'HIGHLIGHT');hl:SetAllPoints();hl:SetTexture('Interface\\AddOns\\ABR\\Toolbox.tga');hl:SetBlendMode('ADD');hl:SetAlpha(.35)
 button:ClearAllPoints()
 if d.x and d.y then button:SetPoint('CENTER',UIParent,'BOTTOMLEFT',d.x,d.y) else button:SetPoint('CENTER',UIParent,'CENTER',300,0) end
 button:SetScript('OnDragStart',function(self) self:StartMoving() end)
 button:SetScript('OnDragStop',function(self)
  self:StopMovingOrSizing()
  local x,y=self:GetCenter();local s=self:GetEffectiveScale()/UIParent:GetEffectiveScale()
  d.x,d.y=x*s,y*s
  self:ClearAllPoints();self:SetPoint('CENTER',UIParent,'BOTTOMLEFT',d.x,d.y)
 end)
function A.toolboxToggle() if not panel then makePanel() end;panel:SetShown(not panel:IsShown()) end
 button:SetScript('OnClick',function() A.toolboxToggle() end)
 button:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_LEFT');GameTooltip:SetText('ABR Toolbox');GameTooltip:AddLine('Click: open commands',1,1,1);GameTooltip:AddLine('Drag: move',1,1,1);GameTooltip:Show() end)
 button:SetScript('OnLeave',function() GameTooltip:Hide() end)
end

local ev=CreateFrame('Frame');ev:RegisterEvent('PLAYER_LOGIN')
ev:SetScript('OnEvent',function() if ABRDB then local ok,err=pcall(build);if not ok and A.say then A.say('Toolbox: '..tostring(err)) end end end)

---------------------------------------------------------------- combat number size
-- Kept in ABRDB and put back at every login, because the game may not keep it. The game
-- setting is found by searching its list for anything that sizes world/combat text.
local textCVars
local function findTextCVars()
 if textCVars then return textCVars end
 textCVars={}
 local get=(C_CVar and C_CVar.GetCVar) or GetCVar
 local seen={}
 local function add(n) if not seen[n] then seen[n]=true;local ok,v=pcall(get,n);if ok and v~=nil then textCVars[#textCVars+1]=n end end end
 for _,n in ipairs({'WorldTextScale','WorldTextScale_v2','worldTextScale','floatingCombatTextScale','WorldTextMinSize','CombatTextScale'}) do add(n) end
 local all=C_Console and C_Console.GetAllCommands and select(2,pcall(C_Console.GetAllCommands))
 if type(all)=='table' then
  for _,c in ipairs(all) do
   local n=type(c)=='table' and c.command
   if type(n)=='string' then
    local l=n:lower()
    if (l:find('worldtext') or l:find('combattext')) and (l:find('scale') or l:find('size')) then add(n) end
   end
  end
 end
 return textCVars
end
local function applySize(pct,report)
 local get=(C_CVar and C_CVar.GetCVar) or GetCVar; local set=(C_CVar and C_CVar.SetCVar) or SetCVar
 local lines={}
 for _,n in ipairs(findTextCVars()) do
  if not n:lower():find('minsize') then
   local before=select(2,pcall(get,n))
   pcall(set,n,string.format('%.2f',pct/100))
   local after=select(2,pcall(get,n))
   lines[#lines+1]=n..' '..tostring(before)..' -> '..tostring(after)
  end
 end
 if report then
  if #lines==0 then A.say('Combat numbers: this game has no setting for their size that ABR can find.')
  else A.say('Combat numbers '..pct..'%: '..table.concat(lines,', ')) end
 end
end
function A.combatTextSize(pct,report)
 ABRDB.combatTextSize=type(ABRDB.combatTextSize)=='number' and ABRDB.combatTextSize or 100
 if not pct then return ABRDB.combatTextSize end
 ABRDB.combatTextSize=pct
 applySize(pct,report and not A.combatTextReported)
 if report then A.combatTextReported=true end
end
local ctev=CreateFrame('Frame');ctev:RegisterEvent('PLAYER_ENTERING_WORLD')
ctev:SetScript('OnEvent',function()
 if type(ABRDB)=='table' and type(ABRDB.combatTextSize)=='number' and ABRDB.combatTextSize~=100 then
  C_Timer.After(2,function() pcall(applySize,ABRDB.combatTextSize,false) end)
 end
end)
