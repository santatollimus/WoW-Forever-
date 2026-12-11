local A=ABR
-- Do not unregister Blizzard events, overwrite its state drivers, or reparent frames.
local rows={
 {'player','Player frame',{'PlayerFrame'}},
 {'party','Party frames',{'PartyFrame','CompactPartyFrame','PartyMemberFrame1','PartyMemberFrame2','PartyMemberFrame3','PartyMemberFrame4','CompactPartyFrameMember1','CompactPartyFrameMember2','CompactPartyFrameMember3','CompactPartyFrameMember4','CompactPartyFrameMember5','PartyFrameContainer','PartyMemberFrame5','PartyFrameMember1','PartyFrameMember2','PartyFrameMember3','PartyFrameMember4','PartyFrameMember5'}},
 {'raid','Raid frames (40 members max)',{'CompactRaidFrameContainer','CompactRaidFrameManager','CompactRaidFrameManagerToggleButton'}},
 {'target','Target frame',{'TargetFrame'}},
 {'tot','Target-of-target frame',{'TargetFrameToT','TargetofTargetFrame'}},
 {'focus','Focus frame',{'FocusFrame'}},
 {'targetcast','Target castbar',{'TargetFrameSpellBar','TargetFrameSpellBarFrame'},function() return TargetFrame and TargetFrame.spellbar end},
 {'buffs','Blizzard buff bar',{'BuffFrame'}},
 {'debuffs','Blizzard debuff bar',{'DebuffFrame'}},
 {'enchants','Weapon enchant display',{'TemporaryEnchantFrame'}},
 {'bottomart','Decorative artwork',{'MainMenuBarArtFrame','MainMenuBarArtFrameBackground','MainMenuBarLeftEndCap','MainMenuBarRightEndCap'},function() return MainActionBar and MainActionBar.EndCaps end},
 {'bottomxp','Experience / reputation',{'StatusTrackingBarManager','MainMenuExpBar','ReputationWatchBar'}},
 {'bottommicro','Micro menu',{'MicroMenuContainer','MicroMenu','MicroButtonAndBagsBar'}},
 {'bottombags','Bag buttons',{'BagsBar','BagBar','MainMenuBarBackpackButton'}},
 {'bottomstance','Stance bar',{'StanceBar','StanceBarFrame','ShapeshiftBarFrame'}},
 {'bottompet','Pet action bar',{'PetActionBar','PetActionBarFrame'}},
 {'yuiparty','YUI party frames',{'YUIPartyAnchor'}},
}
-- Main/bottom action bars are no longer hidden: ABR places Blizzard's own buttons (Actions.lua).
local bottomKeys={'bottomart','bottomxp','bottommicro','bottombags','bottomstance','bottompet'}
local roleApplied={};local hooked={};local suppressed={};local originalAlpha={};local panel;local switches={};local status;local applied={};local queued=false
local function db()
 if type(ABRDB.wowNatives)~='table' then ABRDB.wowNatives={} end
 -- Require an explicit new opt-in; Alpha 13 ignored old bottom preferences.
 if not ABRDB.bottomTest14Initialized then
  for _,key in ipairs(bottomKeys) do ABRDB.wowNatives[key]=nil end
  ABRDB.bottomTest14Initialized=true
 end
 if not ABRDB.yuiParty32Initialized then
  ABRDB.wowNatives.yuiparty=true
  ABRDB.yuiParty32Initialized=true
 end
 return ABRDB.wowNatives
end
local function allowed(key) return db()[key]==true and not (key:match('^bottom') and not A.actionBuilt) and not ((key=='raid' or key=='party') and GetNumGroupMembers and GetNumGroupMembers()>40) end
-- Discover dynamically allocated members only under known Blizzard group roots.
local function frames(row)
 local result,seen={},{}
 local function add(f)
  if f and type(f.Hide)=='function' and not seen[f] then seen[f]=true;result[#result+1]=f end
 end
 local function descend(f,depth)
  if not f or depth>4 then return end
  add(f)
  if type(f.GetChildren)=='function' then
   local children={pcall(f.GetChildren,f)}
   if children[1] then for i=2,#children do descend(children[i],depth+1) end end
  end
 end
 local function poolMembers(pool)
  if pool and type(pool.EnumerateActive)=='function' then
   pcall(function() for f in pool:EnumerateActive() do descend(f,0) end end)
  end
 end
 for _,name in ipairs(row[3]) do add(_G[name]) end
 if row[1]=='party' or row[1]=='raid' then
  local party=row[1]=='party'
  local roots=party and {'PartyFrame','CompactPartyFrame','PartyFrameContainer'} or {'CompactRaidFrameContainer','CompactRaidFrameManager'}
  if party and not IsInRaid() then
   roots[#roots+1]='CompactRaidFrameContainer';roots[#roots+1]='CompactRaidFrameManager'
   add(_G.CompactRaidFrameManagerToggleButton)
   for i=1,5 do add(_G['CompactRaidFrame'..i]) end
  end
  for _,name in ipairs(roots) do
   local f=_G[name]
   if f then
    descend(f,0)
    poolMembers(f.PartyMemberFramePool);poolMembers(f.partyMemberFramePool);poolMembers(f.memberFramePool);poolMembers(f.framePool)
   end
  end
 end
 if row[4] then add(row[4]()) end
 return result
end
local function updatePanel()
 if not panel then return end
 for _,row in ipairs(rows) do local key=row[1];local b=switches[key];b:SetChecked(db()[key]==true);local count=#frames(row);local text=count==0 and 'Not found' or (allowed(key) and (A.combat() and 'Pending combat end' or (applied[key] and 'Suppression active' or 'Pending')) or (applied[key] and 'Reload to restore' or 'Native enabled'));if key:match('^bottom') and not A.actionBuilt then text='Enable actiontest first' end;if key=='raid' and db()[key] and not allowed(key) then text='Safety: raid >40' end;b.state:SetText(text) end
 status:SetText(A.combat() and 'Changes queued until combat ends.' or 'Uncheck to restore via UI reload. Minimap rules: /abr minimap.')
end
function A.applyNatives()
 if not A.ready then return end
 if A.combat() then queued=true;updatePanel();return end
 queued=false
 -- If a raid grows beyond coverage, restore its native UI by reload on request.
 if (applied.raid or applied.party) and GetNumGroupMembers and GetNumGroupMembers()>40 then db().raid=nil;db().party=nil;for _,row in ipairs(rows) do if row[1]=='raid' or row[1]=='party' then for _,f in ipairs(frames(row)) do suppressed[f]=nil;if roleApplied[f] and f.RemoveRoleset then pcall(f.RemoveRoleset,f,'alwaysBlocked');roleApplied[f]=nil end;pcall(f.SetAlpha,f,originalAlpha[f] or 1);if f==_G.PartyFrame or f==_G.CompactPartyFrame or f==_G.CompactRaidFrameContainer or f==_G.CompactRaidFrameManager then pcall(f.Show,f) end end end end;A.say('Raid exceeds ABR coverage. Native raid frames restored where possible; reload if necessary.');applied.raid=nil;applied.party=nil end
 for _,row in ipairs(rows) do local key=row[1];if allowed(key) then
  for _,f in ipairs(frames(row)) do
   if not hooked[f] then
    hooked[f]=true
    pcall(f.HookScript,f,'OnShow',function(self)
     if not A.ready or not suppressed[self] or not allowed(suppressed[self]) then return end
     queued=true
     -- Alpha is established before combat; do not change protected visibility in combat.
     if not A.combat() then pcall(self.SetAlpha,self,0) end
    end)
   end
   suppressed[f]=key
   if (key=='party' or key=='raid') and f.AddRoleset and not roleApplied[f] then
    local ok=pcall(f.AddRoleset,f,'alwaysBlocked');if ok then roleApplied[f]=true end
   end
   if originalAlpha[f]==nil then local ok,a=pcall(f.GetAlpha,f);if ok then originalAlpha[f]=a end end
   local faded=pcall(f.SetAlpha,f,0)
   local ok=pcall(f.Hide,f);if ok or faded then applied[key]=true end
  end
 end end
 if A.refreshActionBindings then A.refreshActionBindings() end
 updatePanel()
end
local function restore()
 ABRDB.wowNatives={};if A.combat() then A.say('Restore saved. Reload after combat to restore all native frames.');updatePanel();return end
 ReloadUI()
end
local function makePanel()
 panel=CreateFrame('Frame','ABRWoWNativesPanel',UIParent,'BackdropTemplate');panel:SetSize(475,761);panel:SetPoint('CENTER');panel:SetFrameStrata('DIALOG');panel:EnableMouse(true);panel:SetMovable(true);panel:RegisterForDrag('LeftButton');panel:SetScript('OnDragStart',panel.StartMoving);panel:SetScript('OnDragStop',panel.StopMovingOrSizing);panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});panel:SetBackdropColor(.10,.11,.14,.98);panel:SetBackdropBorderColor(.35,.36,.42,1)
 local function label(text,x,y) local l=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');l:SetPoint('TOPLEFT',x,-y);l:SetText(text);return l end
 local function button(text,x,y,w,fn) local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate');b:SetSize(w,25);b:SetPoint('TOPLEFT',x,-y);b:SetText(text);b:SetScript('OnClick',fn);return b end
 label('ABR / WoW Natives',18,14);button('Close',385,9,75,function() panel:Hide() end);label('Checked = hide listed component',18,45)
 for i,row in ipairs(rows) do local key=row[1];local y=65+(i-1)*31;local b=CreateFrame('CheckButton',nil,panel,'UICheckButtonTemplate');b:SetSize(27,27);b:SetPoint('TOPLEFT',15,-y);label(row[2],49,y+7);b.state=label('',300,y+7);switches[key]=b;b:SetScript('OnClick',function(self) if key:match('^bottom') and not A.actionBuilt then updatePanel();A.say('Enable custom bars with /abr actiontest on first.');return end;if self:GetChecked() then db()[key]=true;A.applyNatives() else db()[key]=nil;updatePanel();A.say('Native visibility saved. Use Reload UI to restore frame.') end end) end
 status=label('',18,661);status:SetFont(STANDARD_TEXT_FONT,10,'');button('ABR unit preset',18,688,145,function() for _,k in ipairs({'player','party','target','tot','focus','targetcast'}) do db()[k]=true end;A.applyNatives() end);button('Restore all',170,688,130,restore);button('Reload UI',307,688,150,function() if not A.combat() then ReloadUI() else A.say('Leave combat before reloading.') end end);button('Hide entire native bottom UI',18,721,220,function() if not A.actionBuilt then A.say('Enable custom bars with /abr actiontest on first.');return end;if A.combat() then A.say('Leave combat before testing bottom suppression.');return end;for _,k in ipairs(bottomKeys) do db()[k]=true end;A.applyNatives() end);button('Restore bottom (reload)',245,721,212,function() for _,k in ipairs(bottomKeys) do db()[k]=nil end;if not A.combat() then ReloadUI() else A.say('Reload after combat to restore bottom UI.') end end)
 panel:Hide()
end
function A.nativeCommand(all) if all then restore();return end;if not panel then makePanel() end;updatePanel();panel:SetShown(not panel:IsShown()) end
local ev=CreateFrame('Frame');for _,event in ipairs({'PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD','GROUP_ROSTER_UPDATE','ADDON_LOADED','PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','UNIT_TARGET'}) do ev:RegisterEvent(event) end;ev:SetScript('OnEvent',function() if A.ready then queued=true end end)
local elapsed=0;ev:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt;if elapsed<.05 then return end;elapsed=0;if A.ready and not A.combat() and queued then A.applyNatives() end end)

-- Retry late group-frame allocations outside combat, never touch protected frames in combat.
local groupPoll=CreateFrame('Frame');local groupElapsed=0
local function visibleGroupFrame(f)
 local ok,shown=pcall(f.IsShown,f);if not ok or not A.public(shown) or not shown then return false end
 local ok2,alpha=pcall(f.GetAlpha,f);return ok2 and A.public(alpha) and type(alpha)=='number' and alpha>0
end
groupPoll:SetScript('OnUpdate',function(_,dt)
 groupElapsed=groupElapsed+dt;if groupElapsed<0.75 then return end;groupElapsed=0
 if not A.ready or A.combat() or not IsInGroup() then return end
 for _,row in ipairs(rows) do
  if (row[1]=='party' or row[1]=='raid' or row[1]=='yuiparty') and allowed(row[1]) then
   for _,f in ipairs(frames(row)) do
    if not suppressed[f] or visibleGroupFrame(f) then queued=true;return end
   end
  end
 end
end)
-- Read-only mouse frame ancestry probe; no changes to hovered frames.
SLASH_ABRPARTYPROBE1='/abrpartyprobe'
SlashCmdList.ABRPARTYPROBE=function()
 A.say('Hover the remaining native party frame now. Reporting in 3 seconds.')
 C_Timer.After(3,function()
  local f
  if type(GetMouseFoci)=='function' then local ok,list=pcall(GetMouseFoci);if ok and type(list)=='table' then f=list[1] end
  elseif type(GetMouseFocus)=='function' then local ok,v=pcall(GetMouseFocus);if ok then f=v end end
  for i=1,10 do
   if not f then break end
   local ok,name=pcall(f.GetName,f);local ok2,debugName=pcall(function() return f:GetDebugName() end)
   A.say('Party probe '..i..': '..(ok and A.public(name) and name or ok2 and A.public(debugName) and debugName or 'unnamed'))
   local good,parent=pcall(f.GetParent,f);if not good or parent==f then break end;f=parent
  end
 end)
end
