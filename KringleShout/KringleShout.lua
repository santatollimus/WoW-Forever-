-- Both shouts are warrior-only; stay idle on other classes. Saved settings are untouched.
if select(2,UnitClass('player'))~='WARRIOR' then return end
local battleButton
local SPELL = 1160
local spellName = C_Spell.GetSpellName(SPELL) or 'Demoralizing Shout'
local spellIcon = C_Spell.GetSpellTexture(SPELL) or 132366
local function readable(v) return not issecretvalue or not issecretvalue(v) end
-- Bind each secure button to its own numeric spell ID, preferring a learned rank.
local function learnedRank(base, ranks)
 for i=#ranks,1,-1 do
  for _,fn in pairs({known=IsSpellKnown, player=IsPlayerSpell}) do
   if type(fn)=='function' then
    local ok,v=pcall(fn,ranks[i])
    if ok and readable(v) and v==true then return ranks[i] end
   end
  end
 end
 return base
end
local demoRanks={1160,6190,11554,11555,11556,25202,25203}
local battleRanks={6673,5242,6192,11549,11550,11551,25289,2048,47436}
local function bindShout(button,base,ranks)
 if InCombatLockdown() then return end
 button:SetAttribute('type1','spell')
 button:SetAttribute('spell1',learnedRank(base,ranks))
 button:SetAttribute('ctrl-type1','none')
end
local b = CreateFrame('Button', 'KringleShoutButton', UIParent, 'SecureActionButtonTemplate')
b:SetSize(26,26)
b:SetPoint('CENTER', UIParent, 'CENTER', 80,-150)
b:SetMovable(true)
b:SetClampedToScreen(false)
b:EnableMouse(true)
b:RegisterForClicks('LeftButtonDown','LeftButtonUp')
b:SetAttribute('type1','spell')
bindShout(b,SPELL,demoRanks)
b:SetAttribute('ctrl-type1','none')
b:SetAttribute('ctrl-type','none')
local rim = b:CreateTexture(nil,'BACKGROUND')
rim:SetAllPoints()
rim:SetTexture('Interface\\AddOns\\KringleShout\\Rounded.tga')
local icon = b:CreateTexture(nil,'ARTWORK')
icon:SetPoint('TOPLEFT',2,-2)
icon:SetPoint('BOTTOMRIGHT',-2,2)
icon:SetTexture(spellIcon)
icon:SetTexCoord(.07,.93,.07,.93)
local mask = b:CreateMaskTexture()
mask:SetAllPoints(icon)
mask:SetTexture('Interface\\AddOns\\KringleShout\\Rounded.tga','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE')
icon:AddMaskTexture(mask)
local active, cast = false,false
local demoExpires, demoSwipeEnd
local demoRenewal=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate')
demoRenewal:SetAllPoints(icon)
demoRenewal:SetFrameLevel(b:GetFrameLevel()+1)
demoRenewal:EnableMouse(false)
demoRenewal:SetDrawEdge(false)
if demoRenewal.SetDrawBling then demoRenewal:SetDrawBling(false) end
if demoRenewal.SetHideCountdownNumbers then demoRenewal:SetHideCountdownNumbers(true) end
if demoRenewal.SetSwipeColor then demoRenewal:SetSwipeColor(0,0,0,.65) end
demoRenewal:Hide()
local state, unavailable = 'gray',false
local function paint(s)
 state=s
 local colors={gray={.43,.43,.43},red={1,.12,.12},green={.15,1,.36}}
 local c=colors[s]
 rim:SetVertexColor(c[1],c[2],c[3])
 icon:SetDesaturated(s=='gray')
 if s=='gray' then icon:SetVertexColor(.55,.55,.55) else icon:SetVertexColor(1,1,1) end
end
local function ready()
 local bound=b:GetAttribute('spell1') or SPELL
 local usable, noPower = C_Spell.IsSpellUsable(bound)
 if readable(usable) and readable(noPower) then
  if usable then unavailable=false; return true end
  if noPower then unavailable=false; return false end
 end
 local rage=UnitPower('player',1)
 if readable(rage) and type(rage)=='number' then
  local cost=10
  local costs=C_Spell.GetSpellPowerCost(bound)
  if readable(costs) and type(costs)=='table' then
   for _,entry in ipairs(costs) do
    if readable(entry) and readable(entry.type) and readable(entry.cost) and entry.type==1 and type(entry.cost)=='number' then cost=entry.cost; break end
   end
  end
  unavailable=false; return rage>=cost
 end
 unavailable=true; return false
end
local function update()
 local remaining=demoExpires and demoExpires-GetTime()
 cast=active and remaining~=nil and remaining>0 or false
 if not active then paint('gray') elseif cast then paint('green') elseif ready() then paint('red') else paint('gray') end
 if cast and remaining<=15 then
  if demoSwipeEnd~=demoExpires then demoRenewal:SetCooldown(demoExpires-15,15); demoSwipeEnd=demoExpires end
  demoRenewal:Show()
 else
  demoRenewal:Hide(); demoSwipeEnd=nil
 end
end
-- One saved position, for Demoralizing Shout (left). Battle Shout is
-- permanently anchored to its right; old independent positions are obsolete.
local GAP=4
local function clampPair(x,y,size)
 local w,h=UIParent:GetWidth(),UIParent:GetHeight()
 local lo,hi=-w/2+size/2,w/2-size*1.5-GAP
 return math.max(lo,math.min(hi,x)),math.max(-h/2+size/2,math.min(h/2-size/2,y))
end
local function placePair(x,y)
 if InCombatLockdown() or not KringleShoutDB then return false end
 x,y=clampPair(x,y,b:GetWidth())
 b:ClearAllPoints(); b:SetPoint('CENTER',UIParent,'CENTER',x,y)
 if battleButton then
  battleButton:ClearAllPoints(); battleButton:SetPoint('LEFT',b,'RIGHT',GAP,0)
 end
 KringleShoutDB.x=x; KringleShoutDB.y=y
 KringleShoutDB.battleX=nil; KringleShoutDB.battleY=nil
 return true
end
local function currentPairPosition()
 local x,y=b:GetCenter(); local px,py=UIParent:GetCenter()
 if x and y and px and py then return x-px,y-py end
 return tonumber(KringleShoutDB.x) or 80,tonumber(KringleShoutDB.y) or -150
end
b:SetScript('OnEnter',function(self)
 GameTooltip:SetOwner(self,'ANCHOR_TOP')
 GameTooltip:SetText(spellName)
 GameTooltip:AddLine('Bound spell ID: '..tostring(self:GetAttribute('spell1')),.8,.8,.8)
 GameTooltip:AddLine(cast and ('Estimated debuff: '..math.max(0,math.ceil(demoExpires-GetTime()))..'s') or state=='red' and 'Ready: enough rage' or 'Waiting',1,1,1)
 if unavailable and active and not cast then GameTooltip:AddLine('Rage data restricted by client.',1,.6,.2) end
 GameTooltip:AddLine('Ctrl + drag either icon to move both; combat moves apply after combat.',.8,.8,.8)
 GameTooltip:AddLine('/ks size 26 | /ks reset',.8,.8,.8)
 GameTooltip:Show()
end)
b:SetScript('OnLeave',function() GameTooltip:Hide() end)
local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','UNIT_POWER_UPDATE','UNIT_POWER_FREQUENT','UNIT_SPELLCAST_SUCCEEDED','SPELL_UPDATE_USABLE','SPELLS_CHANGED'}) do events:RegisterEvent(e) end
events:SetScript('OnEvent',function(self,event,unit,castGUID,spellID)
 if event=='PLAYER_LOGIN' then
  KringleShoutDB=KringleShoutDB or {}
  local d=KringleShoutDB
  d.size=math.max(16,math.min(100,tonumber(d.size) or 26))
  b:SetSize(d.size,d.size)
  placePair(tonumber(d.x) or 80,tonumber(d.y) or -150)
  active=InCombatLockdown(); cast=false; demoExpires=nil; bindShout(b,SPELL,demoRanks)
 elseif event=='PLAYER_REGEN_DISABLED' then
  active=true; cast=false; demoExpires=nil
 elseif event=='PLAYER_REGEN_ENABLED' then
  active=false; cast=false; demoExpires=nil
 elseif event=='UNIT_SPELLCAST_SUCCEEDED' then
  if not readable(unit) or unit~='player' or not active or not readable(spellID) then return end
  if type(spellID)=='number' then
   for _,id in ipairs(demoRanks) do
    if spellID==id then demoExpires=GetTime()+(KringleShoutDB.demoDuration or 45); break end
   end
  end
 elseif event=='UNIT_POWER_UPDATE' or event=='UNIT_POWER_FREQUENT' then
  if not readable(unit) or unit~='player' then return end
 elseif event=='SPELLS_CHANGED' and not InCombatLockdown() then
  spellName=C_Spell.GetSpellName(SPELL) or spellName
  bindShout(b,SPELL,demoRanks)
 end
 update()
end)
local demoElapsed=0
events:SetScript('OnUpdate',function(_,dt)
 demoElapsed=demoElapsed+dt
 if demoElapsed>=.15 then demoElapsed=0; if active then update() end end
end)
SLASH_KRINGLESHOUT1='/ks'
SLASH_KRINGLESHOUT2="/kringleshout"
SlashCmdList.KRINGLESHOUT=function(msg)
 local cmd,arg=msg:lower():match('^%s*(%S*)%s*(.-)%s*$')
 if cmd=='status' then print('KringleShout:',state, 'combat:',active,'cast:',cast,'rage restricted:',unavailable); return end
 if InCombatLockdown() then print('KringleShout: change settings outside combat.'); return end
 if cmd=='demotimer' and tonumber(arg) then
  KringleShoutDB.demoDuration=math.max(15,math.min(120,tonumber(arg)))
  print('KringleShout: estimated Demoralizing Shout duration',KringleShoutDB.demoDuration)
 elseif cmd=='size' and tonumber(arg) then
  local x,y=currentPairPosition(); local n=math.max(16,math.min(100,tonumber(arg))); KringleShoutDB.size=n; b:SetSize(n,n); if battleButton then battleButton:SetSize(n,n) end; placePair(x,y)
 elseif cmd=='reset' then
  KringleShoutDB.size=26; b:SetSize(26,26); if battleButton then battleButton:SetSize(26,26) end; placePair(80,-150)
 else print('KringleShout: /ks size 26, /ks reset, /ks status. Ctrl-drag to move.') end
end
paint('gray')


-- Battle Shout: actual player aura, independent of combat boundaries.
local BS=6673
local bsName=C_Spell.GetSpellName(BS) or 'Battle Shout'
local bb=CreateFrame('Button','KringleBattleShoutButton',UIParent,'SecureActionButtonTemplate')
battleButton=bb
bb:SetSize(26,26)
bb:SetPoint('LEFT',b,'RIGHT',4,0)
bb:SetMovable(true); bb:SetClampedToScreen(false); bb:EnableMouse(true)
bb:RegisterForClicks('LeftButtonDown','LeftButtonUp')
bb:SetAttribute('type1','spell'); bindShout(bb,BS,battleRanks)
bb:SetAttribute('ctrl-type1','none'); bb:SetAttribute('ctrl-type','none')
local br=bb:CreateTexture(nil,'BACKGROUND'); br:SetAllPoints()
br:SetTexture('Interface\\AddOns\\KringleShout\\Rounded.tga')
local bi=bb:CreateTexture(nil,'ARTWORK'); bi:SetPoint('TOPLEFT',2,-2); bi:SetPoint('BOTTOMRIGHT',-2,2)
bi:SetTexture(C_Spell.GetSpellTexture(BS) or 132333); bi:SetTexCoord(.07,.93,.07,.93)
local bm=bb:CreateMaskTexture(); bm:SetAllPoints(bi)
bm:SetTexture('Interface\\AddOns\\KringleShout\\Rounded.tga','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE'); bi:AddMaskTexture(bm)
-- Battle Shout renewal cue: animate only the rounded border texture.
local pulsePhase=0
local pulseEnd
local bsState='unknown'
local bsExpires, bsSource = nil, 'unknown'
local bsNeedsRenewal=false
local ranks=battleRanks
-- Aura IDs are separate from castable ranks (PowerAuras Warrior.lua).
local auraIDs={6673,5242,6192,11549,11550,11551,25289,9128,24438,25101,26043,26099,27578,2048,47436}
local gate, gateError, gateAttempted, gateMismatch
local castAt, learnedDuration = nil, 120
-- Adapted from PowerAuras Core.lua, MIT, copyright 2026 Phantomaz.
-- Native filtered aura slot; no secret values are inspected by the callback.
local function buildGate()
 if gateAttempted or InCombatLockdown() then return end
 gateAttempted=true
 local container
 local ok,err=pcall(function()
  if not CustomAuraContainerAuraProcessingPolicy and C_AddOns and C_AddOns.LoadAddOn then
   C_AddOns.LoadAddOn('Blizzard_AuraContainer')
  end
  local g={seen=nil,verified=false}
  local ids={}; for _,id in ipairs(auraIDs) do ids[id]=true end
  container=CreateFrame('AuraContainer',nil,UIParent,'CustomAuraContainerTemplate')
  container:SetSize(1,1); container:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',0,0)
  container:SetAlpha(0); container:EnableMouse(false); container:SetEnabled(false)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  container:AddAuraSlot('gate','HELPFUL',{
   candidateFilters={includeSpellIDs=ids},
   initializeFrame=function(button)
    button:SetAllPoints(container); button:EnableMouse(false)
    button:SetScript('OnUpdate',function() g.seen=GetTime() end)
   end,
  })
  container:SetUnit('player'); container:Show(); container:SetEnabled(true); container:UpdateAllAuras()
  g.container=container; gate=g
 end)
 if not ok then
  gateError=tostring(err)
  if container then pcall(function() container:SetEnabled(false); container:Hide() end) end
 end
end
local function gatePresent(direct,now)
 if not gate or gate.broken then return nil end
 local up=gate.seen~=nil and now-gate.seen<.3
 if direct~=nil then
  if direct==up then
   gateMismatch=nil
   if up then gate.verified=true end
  else
   gateMismatch=gateMismatch or now
   if now-gateMismatch>1.5 then gate.broken=true; return nil end
  end
 elseif up and castAt and gate.seen>=castAt then gate.verified=true end
 if up then return true end
 if gate.verified then return false end
 return nil
end
local function buffPresent()
 if not C_UnitAuras then return nil end
 if C_Secrets and C_Secrets.ShouldAurasBeSecret then
  local ok,v=pcall(C_Secrets.ShouldAurasBeSecret)
  if not ok or not readable(v) or v then return nil end
 end
 local function inspect(a)
  if not readable(a) then return nil end
  if not a then return false end
  local expires,duration=a.expirationTime,a.duration
  if readable(expires) and type(expires)=='number' and expires>0 then bsExpires=expires end
  if readable(duration) and type(duration)=='number' and duration>0 then learnedDuration=duration end
  return true
 end
 local available=false
 if type(C_UnitAuras.GetAuraDataBySpellName)=='function' then
  local ok,a=pcall(C_UnitAuras.GetAuraDataBySpellName,'player',bsName,'HELPFUL')
  if not ok or not readable(a) then return nil end
  if a then return inspect(a) end
  available=true
 end
 if type(C_UnitAuras.GetPlayerAuraBySpellID)=='function' then
  for _,id in ipairs(auraIDs) do
   local ok,a=pcall(C_UnitAuras.GetPlayerAuraBySpellID,id)
   if not ok or not readable(a) then return nil end
   if a then return inspect(a) end
  end
  return false
 end
 if available then return false end
 return nil
end
local function bsReady()
 local bound=bb:GetAttribute('spell1') or BS
 local ok,usable,noPower=pcall(C_Spell.IsSpellUsable,bound)
 if ok and readable(usable) and readable(noPower) then
  if usable then return true end
  if noPower then return false end
 end
 local rage=UnitPower('player',1)
 if not readable(rage) or type(rage)~='number' then return false end
 local cost=10
 local good,costs=pcall(C_Spell.GetSpellPowerCost,bound)
 if good and readable(costs) and type(costs)=='table' then
  for _,entry in ipairs(costs) do
   if readable(entry) and readable(entry.type) and readable(entry.cost) and entry.type==1 and type(entry.cost)=='number' then cost=entry.cost; break end
  end
 end
 return rage>=cost
end
local function bsUpdate()
 buildGate()
 local now=GetTime()
 local expired=bsExpires and now>=bsExpires
 local ok,present=pcall(buffPresent)
 if not ok or not readable(present) then present=nil end
 local gated=gatePresent(present,now)
 local grace=castAt and now-castAt<.8
 if present==true then
  bsSource='aura'
 elseif present==false and not grace then
  bsExpires=nil; bsSource='aura'
 elseif present==nil and gated==true then
  present=true; bsSource='native gate'
 elseif present==nil and gated==false and not grace then
  present=false; bsExpires=nil; bsSource='native gate'
 elseif bsExpires and now<bsExpires then
  present=true; bsSource='estimated'
 else
  present=nil; bsExpires=nil; bsSource='unknown'
 end
 -- Unknown aura status must not suppress the rage-ready cue.
 -- Red means ready to cast; it does not prove the buff is absent.
 if present==true then bsState='green'
 elseif bsReady() then bsState='red'
 elseif present==nil then bsState='unknown'
 else bsState='gray' end
 local c=({unknown={.43,.43,.43},gray={.43,.43,.43},red={1,.12,.12},green={.15,1,.36}})[bsState]
 br:SetVertexColor(c[1],c[2],c[3]); bi:SetDesaturated(bsState=='gray' or bsState=='unknown')
 local v=(bsState=='gray' or bsState=='unknown') and .55 or 1; bi:SetVertexColor(v,v,v)
 local remaining=bsExpires and bsExpires-now
 if present==true then
  bsNeedsRenewal=remaining~=nil and remaining<=15
 elseif present==false or expired then
  bsNeedsRenewal=true
 end
 if bsState=='green' and remaining and remaining>0 and remaining<=15 then
  if pulseEnd~=bsExpires then pulsePhase=0; pulseEnd=bsExpires end
 else
  pulseEnd=nil; pulsePhase=0; br:SetAlpha(1)
 end
end
bb:SetScript('OnEnter',function(self)
 GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:SetText(bsName); GameTooltip:AddLine('Bound spell ID: '..tostring(self:GetAttribute('spell1')),.8,.8,.8)
 GameTooltip:AddLine(({green='Buff active',red='Ready to cast (buff may be unverified)',gray='Buff missing - waiting for rage',unknown='Buff status unavailable from client'})[bsState],1,1,1)
 if bsSource=='estimated' then GameTooltip:AddLine('Estimated duration: client aura restricted.',1,.6,.2) elseif bsSource=='unknown' then GameTooltip:AddLine('Aura unavailable; cast to start estimate.',1,.6,.2) end
 GameTooltip:AddLine('Ctrl + drag either icon to move both; combat moves apply after combat.',.8,.8,.8); GameTooltip:Show()
end)
bb:SetScript('OnLeave',function() GameTooltip:Hide() end)
local be=CreateFrame('Frame')
local bsElapsed=0
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','UNIT_AURA','UNIT_SPELLCAST_SUCCEEDED','PLAYER_DEAD','UNIT_POWER_UPDATE','UNIT_POWER_FREQUENT','SPELL_UPDATE_USABLE','SPELLS_CHANGED'}) do be:RegisterEvent(e) end
be:SetScript('OnEvent',function(_,event,unit,castGUID,spellID)
 if event=='PLAYER_LOGIN' then
  KringleShoutDB=KringleShoutDB or {}; local d=KringleShoutDB
  local n=math.max(16,math.min(100,tonumber(d.size) or 26)); bb:SetSize(n,n); bindShout(bb,BS,battleRanks)
  placePair(tonumber(d.x) or 80,tonumber(d.y) or -150)
 elseif event=='UNIT_SPELLCAST_SUCCEEDED' then
  if not readable(unit) or unit~='player' or not readable(spellID) then return end
  for _,id in ipairs(ranks) do
   if spellID==id then castAt=GetTime(); bsExpires=castAt+learnedDuration; bsNeedsRenewal=false; break end
  end
  -- Aura updates may arrive after the cast event; defer the first scan.
  if bsExpires then C_Timer.After(.2,bsUpdate); return end
 elseif event=='PLAYER_DEAD' then bsExpires=nil; castAt=nil; bsNeedsRenewal=true
 elseif event=='SPELLS_CHANGED' and not InCombatLockdown() then
  bsName=C_Spell.GetSpellName(BS) or bsName; bindShout(bb,BS,battleRanks)
 elseif event=='UNIT_AURA' or event=='UNIT_POWER_UPDATE' or event=='UNIT_POWER_FREQUENT' then
  if not readable(unit) or unit~='player' then return end
 end
 -- These arrive in bursts; let the next update (within .1s) handle them all at once.
 if event=='UNIT_AURA' or event=='UNIT_POWER_UPDATE' or event=='UNIT_POWER_FREQUENT' or event=='SPELL_UPDATE_USABLE' then
  bsElapsed=math.max(bsElapsed,.4); return
 end
 bsUpdate()
end)
be:SetScript('OnUpdate',function(_,dt)
 bsElapsed=bsElapsed+dt
 -- Scan aura data at the existing cadence, not on every rendered frame.
 if bsElapsed>=.5 or (pulseEnd and GetTime()>=pulseEnd) then bsElapsed=0; bsUpdate() end
 if pulseEnd and bsState=='green' then
  local remaining=pulseEnd-GetTime()
  if remaining>0 and remaining<=15 then
   local progress=1-remaining/15
   -- Smoothly accelerate from a 2.4s breath to a 0.55s breath.
   local hz=1/2.4+(1/.55-1/2.4)*progress*progress
   pulsePhase=(pulsePhase+dt*hz*2*math.pi)%(2*math.pi)
   br:SetAlpha(.25+.75*(.5+.5*math.cos(pulsePhase)))
  else
   br:SetAlpha(1)
  end
 else
  br:SetAlpha(1)
 end
end)
local priorSlash=SlashCmdList.KRINGLESHOUT
SlashCmdList.KRINGLESHOUT=function(msg)
 priorSlash(msg)
 if msg:lower():match('^%s*status%s*$') then print('Battle Shout:',bsState,'source:',bsSource,'native gate:',gate and (gate.broken and 'mismatch' or gate.verified and 'verified' or 'unverified') or gateError or 'pending') end
end
br:SetVertexColor(.43,.43,.43); bi:SetDesaturated(true); bi:SetVertexColor(.55,.55,.55)


-- Immersive visibility: secure state drivers handle combat transitions.
local demoDriver,battleDriver
local function ApplyImmersive()
 if InCombatLockdown() or not KringleShoutDB then return false end
 local immersive=KringleShoutDB.immersive
 local dc=immersive and '[combat] show; hide' or 'show'
 -- Outside combat, show only actionable renewal cues. A red state also
 -- covers unknown aura status when the existing readiness logic allows it.
 local actionable=bsState=='red' or (bsState=='green' and bsNeedsRenewal and bsReady())
 local bc=immersive and (actionable and '[combat] show; show' or '[combat] show; hide') or 'show'
 if dc~=demoDriver then RegisterStateDriver(b,'visibility',dc); demoDriver=dc end
 if bc~=battleDriver then RegisterStateDriver(bb,'visibility',bc); battleDriver=bc end
 return true
end
local immersiveEvents=CreateFrame('Frame')
immersiveEvents:RegisterEvent('PLAYER_LOGIN')
immersiveEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
immersiveEvents:SetScript('OnEvent',function()
 KringleShoutDB=KringleShoutDB or {}
 if KringleShoutDB.immersive==nil then KringleShoutDB.immersive=true end
 ApplyImmersive()
end)
local visElapsed=0
immersiveEvents:SetScript('OnUpdate',function(_,dt)
 visElapsed=visElapsed+dt
 if visElapsed>=.2 then visElapsed=0; ApplyImmersive() end
end)

-- One non-protected drag preview for both secure buttons, in or out of combat.
-- The real pair moves on release, or after lockdown ends.
local ghost=CreateFrame('Frame',nil,UIParent)
ghost:SetFrameStrata('TOOLTIP'); ghost:EnableMouse(false)
local function makeGhost(texture)
 local f=CreateFrame('Frame',nil,ghost); f:EnableMouse(false)
 local rim=f:CreateTexture(nil,'BACKGROUND'); rim:SetAllPoints()
 rim:SetTexture('Interface\\AddOns\\KringleShout\\Rounded.tga'); rim:SetVertexColor(1,.8,.2)
 local i=f:CreateTexture(nil,'ARTWORK'); i:SetPoint('TOPLEFT',2,-2); i:SetPoint('BOTTOMRIGHT',-2,2)
 i:SetTexture(texture); i:SetAlpha(.65)
 return f,i
end
local gd=makeGhost(spellIcon)
local gb,gbi=makeGhost(C_Spell.GetSpellTexture(BS) or 132333)
gd:SetPoint('LEFT',ghost,'LEFT',0,0); gb:SetPoint('LEFT',gd,'RIGHT',GAP,0)
ghost:Hide()
local drag,pending
local function ghostPosition()
 if not drag then return end
 local x,y=GetCursorPosition(); local scale=UIParent:GetEffectiveScale()
 local px,py=UIParent:GetCenter(); if not px or not py then return end
 x,y=clampPair(x/scale+drag.dx-px,y/scale+drag.dy-py,drag.size)
 ghost:ClearAllPoints(); ghost:SetPoint('CENTER',UIParent,'CENTER',x+(drag.size+GAP)/2,y)
 drag.x,drag.y=x,y
end
local function finishGhost()
 if not drag then return end
 ghostPosition()
 if drag.x and drag.y then pending={x=drag.x,y=drag.y} end
 drag=nil; ghost:Hide()
end
local function applyPending()
 if not pending or InCombatLockdown() then return end
 if placePair(pending.x,pending.y) then pending=nil end
end
local function startGhost(self,mouse)
 if mouse~='LeftButton' or not IsControlKeyDown() or drag or not KringleShoutDB then return end
 local x,y=b:GetCenter(); if not x or not y then return end
 local cx,cy=GetCursorPosition(); local scale=UIParent:GetEffectiveScale()
 drag={dx=x-cx/scale,dy=y-cy/scale,size=b:GetWidth()}
 gd:SetSize(drag.size,drag.size); gb:SetSize(drag.size,drag.size)
 ghost:SetSize(2*drag.size+GAP,drag.size)
 gbi:SetTexture(C_Spell.GetSpellTexture(BS) or 132333)
 ghostPosition(); ghost:Show()
end
for _,button in ipairs({b,bb}) do
 button:HookScript('OnMouseDown',startGhost)
 button:HookScript('OnMouseUp',function() finishGhost(); applyPending() end)
end
local dragWatcher=CreateFrame('Frame')
dragWatcher:RegisterEvent('PLAYER_REGEN_ENABLED')
dragWatcher:RegisterEvent('DISPLAY_SIZE_CHANGED')
dragWatcher:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED' then
  finishGhost(); applyPending()
 elseif not InCombatLockdown() and KringleShoutDB then
  local x,y=currentPairPosition(); placePair(x,y)
 end
end)
dragWatcher:SetScript('OnUpdate',function()
 if drag then
  if not IsMouseButtonDown('LeftButton') or not IsControlKeyDown() then finishGhost() else ghostPosition() end
 end
 applyPending()
end)
local previousCommand=SlashCmdList.KRINGLESHOUT
SlashCmdList.KRINGLESHOUT=function(msg)
 local cmd,arg=msg:lower():match('^%s*(%S*)%s*(.-)%s*$')
 if cmd=='immersive' or cmd=='immersion' then
  if InCombatLockdown() then print('KringleShout: change Immersive mode outside combat.'); return end
  if arg=='on' then KringleShoutDB.immersive=true
  elseif arg=='off' then KringleShoutDB.immersive=false
  elseif arg=='' then KringleShoutDB.immersive=not KringleShoutDB.immersive
  else print('KringleShout: /ks immersive [on|off]'); return end
  ApplyImmersive()
  print('KringleShout: Immersive mode '..(KringleShoutDB.immersive and 'ON (combat + Battle Shout renewal)' or 'OFF (always visible)'))
  return
 end
 if cmd=='reset' and not InCombatLockdown() then drag=nil; pending=nil; ghost:Hide() end
 previousCommand(msg)
 if cmd=='status' then
  print('Secure bindings: Demoralizing Shout',b:GetAttribute('spell1'),'Battle Shout',bb:GetAttribute('spell1'))
  local l,r,t,bot=b:GetLeft(),b:GetRight(),b:GetTop(),b:GetBottom()
  local bl,br,bt,bbot=bb:GetLeft(),bb:GetRight(),bb:GetTop(),bb:GetBottom()
  if l and r and t and bot and bl and br and bt and bbot and l<br and bl<r and bot<bt and bbot<t then print('Warning: shout buttons overlap; use /ks reset outside combat.') end
  print('Immersive mode:',KringleShoutDB.immersive and 'ON' or 'OFF','Battle renewal:',bsNeedsRenewal)
  print('Demo estimated duration:',KringleShoutDB.demoDuration or 45,'remaining:',demoExpires and math.max(0,math.ceil(demoExpires-GetTime())) or 0,'queued moves:',pending~=nil)
 elseif cmd=='' or cmd=='help' then print('/ks immersive [on|off] - toggle contextual visibility; /ks demotimer 45 - estimated duration.') end
end
