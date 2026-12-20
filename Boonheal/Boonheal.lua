-- Boonheal: druid healing cues for a friendly target, or yourself without one,
-- plus Moonfire on the enemy you are fighting.
if select(2,UnitClass('player'))~='DRUID' then return end
local ADDON='Interface\\AddOns\\Boonheal\\'
local function readable(v)
 return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
local function call(fn,...)
 if type(fn)~='function' then return end
 local ok,a,b=pcall(fn,...)
 if ok and readable(a) and readable(b) then return a,b end
end
-- Highest rank last. hot = seconds it lasts until the real duration has been seen.
-- at = heal below this health %; for an enemy spell, only worth casting above it.
-- pre = heads-up this many % before that point.
local spells={
 {key='rejuv',at=85,hot=12,ranks={774,1058,1430,2090,2091,3627,8910,9839,9840,9841,25299,26981,26982}},
 {key='regrowth',at=70,hot=21,ranks={8936,8938,8939,8940,8941,9750,9856,9857,9858,26980}},
 {key='touch',at=50,pre=5,color={.15,.6,1},ranks={5185,5186,5187,5188,5189,6778,8903,9758,9888,9889,25297,26978,26979}},
 {key='swiftmend',at=40,needsHot=true,ranks={18562}},
 {key='moonfire',at=0,hot=12,first=9,enemy=true,color={.62,.5,1},ranks={8921,8924,8925,8926,8927,8928,8929,9833,9834,9835,26987,26988}},
}
local defaults={size=34,always=false,x=0,y=-200}
local db
local function say(t) print('|cff7fe07fBoonheal|r: '..t) end

---------------------------------------------------------------- icons
local header=CreateFrame('Frame','BoonhealFrame',UIParent,'SecureHandlerStateTemplate')
header:SetSize(34,34); header:SetPoint('CENTER',0,-200); header:SetMovable(true); header:SetClampedToScreen(true); header:Hide()
local who=header:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); who:SetPoint('BOTTOM',header,'TOP',0,3)

local function face(parent)
 local f={}
 f.rim=parent:CreateTexture(nil,'BACKGROUND'); f.rim:SetAllPoints(); f.rim:SetTexture(ADDON..'Rounded.tga')
 f.icon=parent:CreateTexture(nil,'ARTWORK'); f.icon:SetPoint('TOPLEFT',2,-2); f.icon:SetPoint('BOTTOMRIGHT',-2,2); f.icon:SetTexCoord(.07,.93,.07,.93)
 local m=parent:CreateMaskTexture(); m:SetAllPoints(f.icon)
 m:SetTexture(ADDON..'Rounded.tga','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE'); f.icon:AddMaskTexture(m)
 return f
end
local function glow(parent,cr,cg,cb)
 local f=CreateFrame('Frame',nil,parent); f:SetAllPoints(); f:EnableMouse(false)
 local t=f:CreateTexture(nil,'OVERLAY'); t:SetTexture('Interface\\Buttons\\UI-ActionButton-Border'); t:SetBlendMode('ADD')
 t:SetPoint('CENTER'); t:SetVertexColor(cr,cg,cb); f.light=t
 return f
end
local dragging=false
local function stopDrag()
 if not dragging then return end
 dragging=false; header:StopMovingOrSizing()
 local x,y=header:GetCenter(); local px,py=UIParent:GetCenter()
 if x and y and px and py then
  db.x,db.y=x-px,y-py
  header:ClearAllPoints(); header:SetPoint('CENTER',UIParent,'CENTER',db.x,db.y)
 end
end
for _,s in ipairs(spells) do
 s.name=C_Spell.GetSpellName(s.ranks[1]) or s.key
 local b=CreateFrame('Button','Boonheal_'..s.key,header,'SecureActionButtonTemplate'); s.button=b
 b:SetSize(34,34); b:Hide()
 b:RegisterForClicks('LeftButtonDown','LeftButtonUp')
 b:SetAttribute('type1','spell'); b:SetAttribute('ctrl-type1','none')
 -- Gray is the resting look; the color layer above it only shows when it is time to cast.
 s.base=face(b); s.base.rim:SetVertexColor(.43,.43,.43); s.base.icon:SetDesaturated(true); s.base.icon:SetVertexColor(.55,.55,.55)
 -- The alert sits on its own layer: the game sets its opacity from hidden health.
 local a=CreateFrame('Frame',nil,b); a:SetAllPoints(); a:EnableMouse(false); a:SetAlpha(0); s.alert=a
 s.hurt=face(a); local cr,cg,cb=unpack(s.color or {1,.2,.15}); s.hurt.rim:SetVertexColor(cr,cg,cb)
 -- Same glow for every spell: red unless the spell has its own color.
 s.pulse=glow(a,cr,cg,cb)
 -- Border heads-up shortly before a timed spell ends; the icon stays gray. Yellow for
 -- Moonfire, leaf green for heals over time, the spell's own color for Healing Touch.
 if s.hot or s.pre then
  local hr,hg,hb=.3,.95,.35; if s.enemy then hr,hg,hb=.95,.8,.3 elseif s.pre then hr,hg,hb=cr,cg,cb end
  s.heads=CreateFrame('Frame',nil,b); s.heads:SetAllPoints(); s.heads:EnableMouse(false); s.heads:Hide()
  s.soon=face(s.heads); s.soon.rim:SetVertexColor(hr,hg,hb); s.soon.icon:SetDesaturated(true); s.soon.icon:SetVertexColor(.55,.55,.55)
  s.soonGlow=glow(s.heads,hr,hg,hb)
 end
 b:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:SetText(s.name)
  GameTooltip:AddLine(s.enemy and 'Alerts when missing from your enemy, above '..db[s.key]..'% health' or 'Alerts below '..db[s.key]..'% health',1,1,1)
  GameTooltip:AddLine('Click to cast. Ctrl-drag out of combat to move. /bh for options',.8,.8,.8); GameTooltip:Show()
 end)
 b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:HookScript('OnMouseDown',function(_,button)
  if button=='LeftButton' and IsControlKeyDown() and not InCombatLockdown() then dragging=true; header:StartMoving() end
 end)
 b:HookScript('OnMouseUp',stopDrag)
end

---------------------------------------------------------------- learned spells
local function known(id) return call(IsSpellKnown,id)==true or call(IsPlayerSpell,id)==true end
local function bestRank(s)
 -- The spellbook entry for the name is the highest rank, including ranks not listed here.
 local info=call(C_Spell.GetSpellInfo,s.name)
 local named=type(info)=='table' and readable(info.spellID) and info.spellID or nil
 local listed=false
 for _,id in ipairs(s.ranks) do if id==named then listed=true end end
 if named and not listed and known(named) then return named end
 for i=#s.ranks,1,-1 do if known(s.ranks[i]) then return s.ranks[i] end end
end
local function layout()
 if InCombatLockdown() or not db then return end
 local n,size=0,db.size
 for _,s in ipairs(spells) do
  s.id=bestRank(s)
  local b=s.button
  if s.id then
   b:SetAttribute('spell1',s.id); b:SetSize(size,size)
   s.pulse.light:SetSize(size*1.9,size*1.9); if s.heads then s.soonGlow.light:SetSize(size*1.9,size*1.9) end
   b:ClearAllPoints(); b:SetPoint('LEFT',header,'LEFT',n*(size+4),0); n=n+1
   local tex=C_Spell.GetSpellTexture(s.id) or 134400
   s.base.icon:SetTexture(tex); s.hurt.icon:SetTexture(tex); if s.soon then s.soon.icon:SetTexture(tex) end
  end
  b:SetShown(s.id~=nil)
 end
 header:SetSize(math.max(1,n)*(size+4)-4,size)
 header:ClearAllPoints(); header:SetPoint('CENTER',UIParent,'CENTER',db.x,db.y)
end
local shownRule
local selfNeedsCare,enemyReady
local function visibility()
 if InCombatLockdown() then return end
 -- Out of combat, show whenever you need healing, your own HoT is running, or an
 -- enemy you could open on is in range.
 local rule=(db.always or selfNeedsCare() or enemyReady()) and 'show' or '[combat] show; [@target,help,nodead] show; hide'
 if rule~=shownRule then RegisterStateDriver(header,'visibility',rule); shownRule=rule end
end

---------------------------------------------------------------- who is watched
-- The same secure rule picks the click-cast unit, so display and cast always agree.
local function watched() return header:GetAttribute('unit')=='target' and 'target' or 'player' end
local targetSerial,targetAt=0,0
local HEADS_UP=3 -- seconds of border pulsing before a timed spell ends
local targetKey
local function keyOf(unit)
 if unit=='player' then return 'player' end -- one fixed key, as the ID may be hidden in combat
 local guid=call(UnitGUID,unit)
 if type(guid)=='string' then return guid==call(UnitGUID,'player') and 'player' or guid end
 if call(UnitIsUnit,unit,'player')==true then return 'player' end
 return unit=='target' and 'target'..targetSerial or unit
end
-- An enemy's ID can become hidden when combat starts. Settle it once per target, so a
-- spell cast to open the fight still belongs to the same enemy afterwards.
local function watchedTargetKey()
 if not targetKey then targetKey=keyOf('target') end
 return targetKey
end

---------------------------------------------------------------- your HoTs
-- [person][spell key] = {t=when it falls off, direct/gate=when each check last saw it}
local ends={}
local function setEnd(who,key,t)
 ends[who]=ends[who] or {}; local rec=ends[who][key]
 if rec then rec.t=t else rec={t=t}; ends[who][key]=rec end
 return rec
end
local function durationOf(s,id) return db.durations[id] or (id==s.ranks[1] and s.first) or s.hot end
-- Adapted from PowerAuras Core.lua, MIT, copyright 2026 Phantomaz (via KringleShout).
-- The game itself shows a hidden button while the HoT is up; no restricted data is read.
local function buildGates()
 for _,s in ipairs(spells) do if s.hot and not s.gates then
  if InCombatLockdown() then return end
  s.gates={}
  for _,unit in ipairs(s.enemy and {'target'} or {'player','target'}) do
   local c
   local g={proven=unit=='player'}
   local ok,err=pcall(function()
    if not CustomAuraContainerAuraProcessingPolicy and C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn('Blizzard_AuraContainer') end
    local ids={}; for _,id in ipairs(s.ranks) do ids[id]=true end; if s.id then ids[s.id]=true end
    c=CreateFrame('AuraContainer',nil,UIParent,'CustomAuraContainerTemplate')
    c:SetSize(1,1); c:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',0,0); c:SetAlpha(0); c:EnableMouse(false); c:SetEnabled(false)
    c:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    c:AddAuraSlot('gate',s.enemy and 'HARMFUL|PLAYER' or 'HELPFUL|PLAYER',{candidateFilters={includeSpellIDs=ids},initializeFrame=function(button)
     button:SetAllPoints(c); button:EnableMouse(false)
     button:SetScript('OnUpdate',function() g.seen=GetTime() end)
    end})
    c:SetUnit(unit); c:Show(); c:SetEnabled(true); c:UpdateAllAuras()
   end)
   g.frame=c
   if ok then s.gates[unit]=g else s.gateError=tostring(err); if c then pcall(c.Hide,c) end end
  end
 end end
end
-- After a target change the hidden button can keep showing the previous target's state.
-- Switch it off briefly; trust it again only if it really went dark in between.
local function recheckTarget()
 local serial=targetSerial
 local function each(fn) for _,s in ipairs(spells) do local g=s.gates and s.gates.target; if g then fn(g) end end end
 each(function(g) g.seen=nil; g.proven=false; g.off=pcall(g.frame.SetEnabled,g.frame,false) end)
 C_Timer.After(.2,function()
  if serial~=targetSerial then return end
  local now=GetTime()
  each(function(g)
   if not g.off then return end
   local dark=not g.seen or now-g.seen>.12
   g.seen=nil
   if pcall(function() g.frame:SetEnabled(true); g.frame:UpdateAllAuras() end) and dark then g.proven=true end
  end)
 end)
end
-- Finds your buff or debuff when the game lets us read it. Finding nothing proves
-- nothing by itself, as the game may simply be hiding it.
local function findAura(s,unit)
 if not C_UnitAuras then return end
 local filter=s.enemy and 'HARMFUL|PLAYER' or 'HELPFUL|PLAYER'
 local function read(fn,...)
  if type(fn)~='function' then return end
  local ok,a=pcall(fn,...)
  if ok and readable(a) and type(a)=='table' and (not canaccesstable or canaccesstable(a)) then return a end
 end
 local a=read(C_UnitAuras.GetAuraDataBySpellName,unit,s.name,filter)
 if a then return a end
 for i=1,40 do
  a=read(C_UnitAuras.GetAuraDataByIndex,unit,i,filter)
  if not a then return end
  if readable(a.name) and a.name==s.name then return a end
 end
end
local function hotState(s,unit,now,key)
 local who=key or (unit=='target' and watchedTargetKey()) or keyOf(unit); local rec=ends[who] and ends[who][s.key]
 local combat=InCombatLockdown() and true or false
 local a=findAura(s,unit)
 if a then
  local e,d,id=a.expirationTime,a.duration,a.spellId
  if readable(e) and type(e)=='number' and e>0 then rec=setEnd(who,s.key,e) end
  -- Talents lengthen these spells; remember the real duration for estimates.
  if readable(d) and readable(id) and type(d)=='number' and d>0 and type(id)=='number' then db.durations[id]=d end
 end
 local g=s.gates and s.gates[unit]
 local lit=g and g.proven and g.seen~=nil and now-g.seen<.3
 if lit then g.verified=true end
 if rec then
  -- After a gap (other target, bar hidden) or a combat change, old sightings mean nothing.
  if not rec.polled or now-rec.polled>.5 or rec.combat~=combat or rec.unit~=unit then rec.direct,rec.gate=nil,nil end
  rec.polled,rec.combat,rec.unit=now,combat,unit
  if a then rec.direct=now end
  if lit then rec.gate=now end
 end
 local left=rec and rec.t>now and rec.t-now or nil
 if a or lit then return true,left end
 if not left then return false end
 -- Your cast says it is up. Only overrule that if a check that had really seen it lost it.
 local last=math.max(rec.direct or 0,rec.gate or 0)
 if last>0 and now-last>.6 then ends[who][s.key]=nil; return false end
 return true,left
end

---------------------------------------------------------------- health alerts
-- 1 below the threshold, 0 above. The game evaluates it, so hidden health still works.
local function alertAlpha(s,unit)
 local at=db[s.key]/100
 if UnitHealthPercent and C_CurveUtil then
  if s.curveAt~=at then
   local c=C_CurveUtil.CreateCurve(); c:SetType(Enum.LuaCurveType.Step)
   local low,high=1,0; if s.enemy then low,high=0,1 end
   c:AddPoint(0,low); if at<1 then c:AddPoint(at+.000001,high); c:AddPoint(1,high) else c:AddPoint(1,low) end
   if s.enemy then pcall(c.AddPoint,c,2,high) end -- keep exactly full health inside the last step
   s.curve,s.curveAt=c,at
  end
  return UnitHealthPercent(unit,true,s.curve)
 end
 local hp,max=call(UnitHealth,unit),call(UnitHealthMax,unit)
 if not hp or not max or max<=0 then return 0 end
 return (hp/max<=at)==not s.enemy and 1 or 0
end
-- 1 only in the last few % above the threshold.
local function nearAlpha(s,unit)
 local at,near=db[s.key]/100,math.min(1,(db[s.key]+s.pre)/100)
 if UnitHealthPercent and C_CurveUtil then
  if s.nearAt~=at then
   local c=C_CurveUtil.CreateCurve(); c:SetType(Enum.LuaCurveType.Step)
   c:AddPoint(0,0); if at<1 then c:AddPoint(at+.000001,1) end
   if near<1 then c:AddPoint(near+.000001,0); c:AddPoint(1,0) end
   s.nearCurve,s.nearAt=c,at
  end
  return UnitHealthPercent(unit,true,s.nearCurve)
 end
 local hp,max=call(UnitHealth,unit),call(UnitHealthMax,unit)
 if not hp or not max or max<=0 then return 0 end
 return hp/max>at and hp/max<=near and 1 or 0
end
local function label(unit)
 if UnitHealthPercent and CurveConstants and pcall(function()
  who:SetFormattedText('%s  %.0f%%',(UnitName(unit)),UnitHealthPercent(unit,true,CurveConstants.ScaleTo100))
 end) then return end
 if not pcall(function() who:SetText((UnitName(unit))) end) then who:SetText('') end
end
-- Can this spell be cast on the target right now? The game answers nothing for a target
-- the spell cannot hit. In combat that answer may be hidden, so only a clear no counts.
local function canHit(s,unit)
 if call(UnitCanAttack,'player',unit)~=true or call(UnitIsDead,unit)==true then return false end
 local inRange=call(C_Spell.IsSpellInRange,s.id,unit)
 if inRange==true or inRange==1 then return true end
 if inRange==false or inRange==0 then return false end
 return InCombatLockdown() and true or false
end
-- The enemy you are fighting. While you target yourself or a friend to heal, keep
-- following your last enemy through its nameplate, until it dies or leaves view.
local lastEnemy
local function enemyUnit()
 if call(UnitCanAttack,'player','target')==true then
  local plate=C_NamePlate and call(C_NamePlate.GetNamePlateForUnit,'target')
  local token=type(plate)=='table' and (plate.namePlateUnitToken or plate.unitToken)
  if not readable(token) or type(token)~='string' then token=nil end
  lastEnemy=token and {token=token,key=watchedTargetKey()} or nil
  return 'target'
 end
 if lastEnemy and InCombatLockdown() then return lastEnemy.token,lastEnemy.key end
 return 'target'
end
enemyReady=function()
 if call(UnitIsDeadOrGhost,'player') then return false end
 for _,s in ipairs(spells) do if s.enemy and s.id and canHit(s,'target') then return true end end
 return false
end
selfNeedsCare=function()
 if call(UnitIsDeadOrGhost,'player') then return false end
 local now,list=GetTime(),ends[keyOf('player')]
 if list then for _,rec in pairs(list) do if rec.t>now then return true end end end
 local hp,max=call(UnitHealth,'player'),call(UnitHealthMax,'player')
 if type(hp)~='number' or type(max)~='number' or max<=0 then return false end
 for _,s in ipairs(spells) do if s.id and not s.needsHot and not s.enemy and hp/max*100<=db[s.key] then return true end end
 return false
end
local function update()
 local unit,now=watched(),GetTime()
 local anyHot=false
 label(unit)
 for _,s in ipairs(spells) do if s.id then
  local up,left=false,nil
  local on,wanted,key=unit,true,nil
  if s.enemy then
   on,key=enemyUnit(); wanted=canHit(s,on)
  end
  if s.hot then up,left=hotState(s,on,now,key); if not s.enemy then anyHot=anyHot or up end end
  local _,noMana=call(C_Spell.IsSpellUsable,s.id)
  s.up,s.left=up,left
  if s.heads then
   if s.pre then s.ending=noMana~=true else s.ending=up and left~=nil and left<=HEADS_UP end
   -- A heal only warns when they are hurt enough to need it again. The game judges
   -- hidden health, through this layer's opacity.
   if s.ending and pcall(function() s.heads:SetAlpha(s.enemy and 1 or s.pre and nearAlpha(s,on) or alertAlpha(s,on)) end) then s.heads:Show()
   else s.heads:Hide() end
   if s.enemy and on=='target' and now-targetAt<.5 then wanted=false end -- let the check settle on a new enemy first
  end
  if up or (noMana==true and not s.enemy) or not wanted or (s.needsHot and not anyHot) then s.alert:Hide()
  else
   if pcall(function() s.alert:SetAlpha(alertAlpha(s,on)) end) then s.alert:Show() else s.alert:Hide(); s.alertError=true end
  end
 end end
end

---------------------------------------------------------------- events
local sent={}
local function plain(n) return type(n)=='string' and n:gsub('%-.*','') or nil end
-- Which person did this heal go to? Whoever is being watched, unless the game
-- names you or somebody else in the group (a mouseover heal, for example).
local function castTarget(name)
 if readable(name) and type(name)=='string' and name~='' then
  name=plain(name)
  if name==plain(call(UnitName,'player')) then return 'player' end
  if watched()=='target' and name==plain(call(UnitName,'target')) then return watchedTargetKey() end
  for i=1,4 do if plain(call(UnitName,'party'..i))==name then return keyOf('party'..i) end end
  for i=1,40 do if plain(call(UnitName,'raid'..i))==name then return keyOf('raid'..i) end end
 end
 return watched()=='target' and watchedTargetKey() or 'player'
end
local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_TARGET_CHANGED','SPELLS_CHANGED','NAME_PLATE_UNIT_REMOVED','UNIT_SPELLCAST_SENT','UNIT_SPELLCAST_SUCCEEDED'}) do events:RegisterEvent(e) end
events:SetScript('OnEvent',function(_,event,unit,a,b,c)
 if event=='PLAYER_LOGIN' then
  BoonhealDB=type(BoonhealDB)=='table' and BoonhealDB or {}; db=BoonhealDB
  for k,v in pairs(defaults) do if type(db[k])~=type(v) then db[k]=v end end
  for _,s in ipairs(spells) do if type(db[s.key])~='number' then db[s.key]=s.at end end
  db.warn=nil
  if not db.moonfireAnyHealth then -- 20% used to be the default; now it alerts until the enemy dies
   db.moonfireAnyHealth=true; if db.moonfire==20 then db.moonfire=0 end
  end
  if type(db.durations)~='table' then db.durations={} end
  local rule='[@target,help,nodead] target; player'
  RegisterAttributeDriver(header,'unit',rule)
  for _,s in ipairs(spells) do if s.enemy then s.button:SetAttribute('unit','target') else RegisterAttributeDriver(s.button,'unit',rule) end end
  layout(); visibility(); buildGates()
 elseif not db then return
 elseif event=='PLAYER_REGEN_DISABLED' then stopDrag()
 elseif event=='PLAYER_REGEN_ENABLED' then
  local now=GetTime()
  for who,list in pairs(ends) do
   for k,rec in pairs(list) do if rec.t<=now then list[k]=nil end end
   if not next(list) then ends[who]=nil end
  end
  lastEnemy=nil; sent={}; layout(); visibility(); buildGates()
 elseif event=='SPELLS_CHANGED' then layout()
 elseif event=='NAME_PLATE_UNIT_REMOVED' then
  if lastEnemy and (not readable(unit) or unit==lastEnemy.token) then lastEnemy=nil end
 elseif event=='PLAYER_TARGET_CHANGED' then
  targetSerial=targetSerial+1; targetAt=GetTime(); targetKey=nil; if call(UnitExists,'target')==true then watchedTargetKey() end
  recheckTarget()
 elseif not readable(unit) or unit~='player' then return
 elseif event=='UNIT_SPELLCAST_SENT' then
  if readable(b) and b then sent[b]={heal=castTarget(a),enemy=watchedTargetKey()} end
 elseif event=='UNIT_SPELLCAST_SUCCEEDED' then
  if not readable(b) or not b then return end
  local name=call(C_Spell.GetSpellName,b)
  for _,s in ipairs(spells) do
   if s.hot and name==s.name then
    -- Your own cast makes the game refresh the check on this target.
    if s.gates and s.gates.target then s.gates.target.proven=true end
    local to=readable(a) and a and sent[a] or {heal=castTarget(),enemy=watchedTargetKey()}
    if readable(a) and a then sent[a]=nil end
    setEnd(s.enemy and to.enemy or to.heal,s.key,GetTime()+durationOf(s,b)).polled=nil
   end
  end
 end
end)
local elapsed,clock,careCheck=0,0,0
events:SetScript('OnUpdate',function(_,dt)
 if not db then return end
 careCheck=careCheck+dt
 if careCheck>=.25 then careCheck=0; visibility() end
 if not header:IsShown() then return end
 elapsed=elapsed+dt; clock=(clock+dt)%1
 if elapsed>=.1 then
  elapsed=0
  local ok,err=pcall(update)
  if not ok and not events.reported then events.reported=true; say('error: '..tostring(err)) end
 end
 local beat=.55+.45*math.cos(clock*2*math.pi)
 for _,s in ipairs(spells) do if s.id then
  s.pulse:SetAlpha(beat)
  if s.ending then
   s.soon.rim:SetAlpha(beat); s.soonGlow:SetAlpha(beat*.65) -- same clock as every other pulse
  end
 end end
end)

---------------------------------------------------------------- /bh
SLASH_BOONHEAL1='/bh'; SLASH_BOONHEAL2='/boonheal'
SlashCmdList.BOONHEAL=function(msg)
 local cmd,arg=msg:lower():match('^%s*(%S*)%s*(%S*)'); local n=tonumber((arg:gsub('%%','')))
 if cmd=='status' then
  say('watching '..watched()..'; buffs readable: '..tostring(not (C_Secrets and C_Secrets.ShouldAurasBeSecret) or call(C_Secrets.ShouldAurasBeSecret)==false))
  for _,s in ipairs(spells) do
   local g=s.gates and s.gates[s.enemy and 'target' or watched()]
   say(s.name..': '..(s.id and 'spell '..s.id or 'not learned')..(s.enemy and ', alert above ' or ', alert below ')..db[s.key]..'%'..(s.hot and (', '..(s.up and 'UP' or 'not up')..(s.left and ' '..math.ceil(s.left)..'s' or '')..', lasts '..durationOf(s,s.id)..'s, readable '..(findAura(s,s.enemy and 'target' or watched()) and 'yes' or 'no')..', backup check '..(g and (g.verified and 'working' or 'waiting') or s.gateError or 'off')) or '')..(s.enemy and ', can hit target: '..tostring(s.id~=nil and canHit(s,(enemyUnit())))..' ('..(enemyUnit())..')' or '')..(s.alertError and ', health alert failed' or ''))
  end
  return
 end
 for _,s in ipairs(spells) do if cmd==s.key and n then
  db[s.key]=math.max(s.enemy and 0 or 1,math.min(100,math.floor(n))); say(s.name..(s.enemy and ' alerts while the enemy is above ' or ' alerts below ')..db[s.key]..'%'); return
 end end
 if InCombatLockdown() and (cmd=='size' or cmd=='always' or cmd=='reset') then say('change that after combat.'); return end
 if cmd=='size' and n then db.size=math.max(16,math.min(100,n)); layout(); say('size '..db.size)
 elseif cmd=='always' then db.always=not db.always; visibility(); say(db.always and 'always shown' or 'shown in combat, with a friendly target, when you need healing, or with an enemy in range')
 elseif cmd=='reset' then
  for k,v in pairs(defaults) do db[k]=v end; for _,s in ipairs(spells) do db[s.key]=s.at end
  layout(); visibility(); say('settings reset')
 else
  say('/bh rejuv 85 | regrowth 70 | touch 50 | swiftmend 40 - alert below that health %')
  say('/bh moonfire 0 - alert when missing from an enemy above that health %')
  say('/bh size 34 | /bh always | /bh reset | /bh status')
 end
end
