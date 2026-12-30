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
-- Icon order, left to right; spells not learned yet leave no gap, and Moonfire is always last.
-- Highest rank last. hot = seconds it lasts until the real duration has been seen.
-- at = heal below this health %; for an enemy spell, only worth casting above it.
-- track = always warn before it runs out on whoever is watched, whatever their health.
-- pre = heads-up this many % before that point.
local spells={
 {key='rejuv',at=99,hot=12,color={.78,.3,1},ranks={774,1058,1430,2090,2091,3627,8910,9839,9840,9841,25299,26981,26982}},
 {key='regrowth',at=83,pre=5,with='touch',track=true,color={.3,.95,.35},hot=21,ranks={8936,8938,8939,8940,8941,9750,9856,9857,9858,26980}},
 {key='touch',at=77,pre=5,color={.15,.6,1},ranks={5185,5186,5187,5188,5189,6778,8903,9758,9888,9889,25297,26978,26979}},
 {key='swiftmend',at=40,needsHot=true,ranks={18562}},
 {key='moonfire',at=0,hot=12,first=9,enemy=true,color={.62,.5,1},ranks={8921,8924,8925,8926,8927,8928,8929,9833,9834,9835,26987,26988}},
}
local defaults={size=34,always=true,x=0,y=-200,auras=true,bar=true,fxX=0,fxY=0,fxSize=100,hurt=true,hurtAt=50,headsIcons=true,headsAuras=true,headsHots=true,theme='forest'}
local db
-- The health % a spell alerts at. Regrowth never waits longer than Healing Touch: if that is
-- due and Regrowth is missing, both light up.
local function lineOf(s)
 local at=db[s.key]
 if s.with then for _,o in ipairs(spells) do if o.key==s.with and o.id then at=math.max(at,db[o.key]) end end end
 return at
end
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
 -- Moonfire; each heal uses its own color (purple, green, blue).
 if s.hot or s.pre then
  local hr,hg,hb=.3,.95,.35; if s.enemy then hr,hg,hb=.95,.8,.3 elseif s.color then hr,hg,hb=cr,cg,cb end
  s.heads=CreateFrame('Frame',nil,b); s.heads:SetAllPoints(); s.heads:EnableMouse(false); s.heads:Hide()
  s.soon=face(s.heads); s.soon.rim:SetVertexColor(hr,hg,hb); s.soon.icon:SetDesaturated(true); s.soon.icon:SetVertexColor(.55,.55,.55)
  s.soonGlow=glow(s.heads,hr,hg,hb)
 end
 b:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:SetText(s.name)
  GameTooltip:AddLine(s.enemy and 'Alerts when missing from your enemy, above '..db[s.key]..'% health' or 'Alerts below '..lineOf(s)..'% health',1,1,1)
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
 header:SetAlpha(db.bar and 1 or 0)
 for _,s in ipairs(spells) do s.button:EnableMouse(db.bar) end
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
local careNeeded
local function visibility()
 if InCombatLockdown() then return end
 -- Out of combat, stay hidden unless a heal is due. A running HoT or an enemy in
 -- range is not a reason to show; Moonfire still lights up if the bar is on screen.
 local rule=(db.always or careNeeded()) and 'show' or '[combat] show; hide'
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
 local at=lineOf(s)/100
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
 local line=lineOf(s)
 local at,near=line/100,math.min(1,(line+s.pre)/100)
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
careNeeded=function()
 if InCombatLockdown() or call(UnitIsDeadOrGhost,'player') then return false end
 local unit,now=watched(),GetTime()
 local hp,max=call(UnitHealth,unit),call(UnitHealthMax,unit)
 if type(hp)~='number' or type(max)~='number' or max<=0 or hp<=0 then return false end
 local need,anyHot=false,false
 for _,s in ipairs(spells) do if s.id and not s.enemy then
  local up=false
  if s.hot then up=hotState(s,unit,now); anyHot=anyHot or up end
  local _,noMana=call(C_Spell.IsSpellUsable,s.id)
  if not up and noMana~=true and (not s.needsHot or anyHot) and hp/max*100<=lineOf(s) then need=true end
 end end
 return need
end
---------------------------------------------------------------- heal auras
-- PowerAuras-style effects painted on the person you heal: a purple swirl at the feet
-- for Rejuvenation, a green spiral for Regrowth, a blue burst for Healing Touch. They
-- follow your friendly target's nameplate (like HealthRing), or sit around you at the
-- center of the screen when you heal yourself. Each effect has two layers: "due" and a
-- softer "soon" heads-up. The game sets their opacity from hidden health, exactly like
-- the icons, so they light up at the same moments.
local fxRoot=CreateFrame('Frame','BoonhealAuras',UIParent); fxRoot:SetAllPoints(); fxRoot:EnableMouse(false)
fxRoot:SetFrameStrata('BACKGROUND'); fxRoot:Hide()
-- Each aura (and the red brackets) has its own size and position: db.fx[key]={x=,y=,size=}.
local function fxCfg(key)
 if type(db.fx)~='table' then db.fx={} end
 local c=db.fx[key]
 if type(c)~='table' then
  local old=key~='hurt'
  c={x=old and db.fxX or 0,y=old and db.fxY or 0,size=old and db.fxSize or 100}; db.fx[key]=c
 end
 if type(c.alpha)~='number' then c.alpha=100
 end
 return c
end
local roots={}
for _,key in ipairs({'rejuv','regrowth','touch'}) do
 local f=CreateFrame('Frame',nil,fxRoot); f:SetSize(140,190); f:EnableMouse(false); roots[key]=f
end
local function placeRoots()
 for key,f in pairs(roots) do
  local c=fxCfg(key); local sc=math.max(.1,(c.size or 100)/100)
  f:SetScale(sc); f:ClearAllPoints(); f:SetPoint('CENTER',UIParent,'CENTER',(c.x or 0)/sc,(-40+(c.y or 0))/sc)
  f:SetAlpha(1)
 end
end
local fx,fxTest={},0
local fxPreview -- chosen in the /bh window: {key=..., soft=true/false}, or nil to take turns
-- Smoky spirit fire, as in the HTML draft: many soft glows (additive) that drift,
-- swirl and fade, so they blend into a living flame. Colors are the draft's.
local GLOW=ADDON..'FxGlow.tga'
local FXCOL={rejuv={.75,.30,1},regrowth={.30,.95,.42},touch={.31,.71,1}}
local FEET=-83 -- feet, relative to the center of the effect
local function tex(parent,file,r,g,b,layer)
 local t=parent:CreateTexture(nil,layer or 'ARTWORK'); t:SetTexture(file); t:SetBlendMode('ADD'); t:SetVertexColor(r,g,b); t:Hide()
 return t
end
local POOL=40
local function layer(key,soft)
 local r,g,b=unpack(FXCOL[key])
 local root=roots[key]
 local L=CreateFrame('Frame',nil,root); L:SetAllPoints(); L:EnableMouse(false); L:Hide(); L.root=root
 local inner=CreateFrame('Frame',nil,L); inner:SetAllPoints(); inner:EnableMouse(false); L.inner=inner
 L.key,L.soft,L.pool,L.live,L.acc,L.t=key,soft,{},{},0,0
 for i=1,POOL do L.pool[i]=tex(inner,GLOW,r,g,b) end
 if key=='touch' then
  L.body=tex(inner,GLOW,r,g,b,'BACKGROUND'); L.body:SetPoint('CENTER',root,'CENTER',0,FEET+60); L.body:SetSize(190,190); L.body:Show()
 end
 return L
end
for _,key in ipairs({'rejuv','regrowth','touch'}) do fx[key]={due=layer(key,false),soon=layer(key,true)} end
local function spawn(L)
 local p=table.remove(L.pool); if not p then return end
 local q={tex=p,life=1}
 if L.key=='rejuv' then q.ang=math.random()*6.283; q.r=1.6+math.random()*1.8
 elseif L.key=='regrowth' then q.ph=math.random()*6.283; q.h=0; q.r=1.6+math.random()*1.6
 else q.x=(math.random()-.5)*60; q.y=FEET+math.random()*110; q.vy=36+math.random()*60; q.r=1.5+math.random()*2 end
 local size=q.r*8; p:SetSize(size,size); p:Show()
 L.live[#L.live+1]=q
end
local function animate(L,dt)
 L.t=L.t+dt
 local pulse=.5+.5*math.sin(L.t*math.pi/1.1) -- Boonheal's 2.2s breath
 local op=(fxCfg(L.key).alpha or 100)/100; local boost=math.max(1,op); L.boost=boost
 L.inner:SetAlpha(math.min(1,(L.soft and (.18+.22*pulse) or (.75+.25*pulse))*op))
 L.acc=L.acc+dt*(L.soft and 6 or 19)
 while L.acc>1 do L.acc=L.acc-1; spawn(L) end
 for i=#L.live,1,-1 do
  local q=L.live[i]; local x,y
  if L.key=='rejuv' then
   q.ang=q.ang+dt*1.6; q.life=q.life-dt*.55
   x,y=math.cos(q.ang)*48,FEET+math.sin(q.ang)*12+(1-q.life)*70
  elseif L.key=='regrowth' then
   q.ph=q.ph+dt*4; q.h=q.h+dt*95; q.life=q.life-dt*.62
   x,y=math.sin(q.ph)*(30-q.h*.12),FEET+q.h
  else
   q.y=q.y+q.vy*dt; q.life=q.life-dt*.9
   x,y=q.x,q.y
  end
  if q.life<=0 then q.tex:Hide(); L.pool[#L.pool+1]=q.tex; table.remove(L.live,i)
  else q.tex:ClearAllPoints(); q.tex:SetPoint('CENTER',L.root,'CENTER',x,y); q.tex:SetAlpha(math.min(1,.8*q.life*L.boost)) end
 end
 if L.body then
  L.body:SetAlpha(math.min(1,.55*L.boost))
 end
end
local fxGray
-- 0.2.3-0.2.7 switched friendly nameplates on to follow your target. The auras now always
-- sit on you, so this only puts back any setting those versions changed.
local function cvarGet(k) local get=(C_CVar and C_CVar.GetCVar) or GetCVar; return call(get,k) end
local function restorePlates()
 if db.friendPlates==nil or InCombatLockdown() then return end
 local set=(C_CVar and C_CVar.SetCVar) or SetCVar
 if type(db.friendPlates)=='table' then for k,v in pairs(db.friendPlates) do pcall(set,k,v) end
 else pcall(set,'nameplateShowFriends',db.friendPlates) end
 db.friendPlates=nil
end
local function placeFX(unit)
 if not db.auras then fxRoot:Hide(); return end
 -- Always on you (screen center, PowerAuras style), whoever you heal.
 placeRoots()
 -- Out of range: the effects turn gray.
 local gray=false
 if unit=='target' and spells[1].id then gray=call(C_Spell.IsSpellInRange,spells[1].id,'target')==false end
 if gray~=fxGray then
  fxGray=gray
  for _,f in pairs(fx) do for _,L in pairs(f) do for _,t in ipairs({L.inner:GetRegions()}) do t:SetDesaturated(gray) end end end
 end
 fxRoot:Show()
end
-- Moving: /bh auras move opens X and Y sliders; the effects play while it is open.
-- The offset is used both on your target's nameplate and around you.
---------------------------------------------------------------- hurt brackets
-- Red smoky torches up both edges of the screen while YOU are below your own line,
-- whoever you are healing. They flare when you take a hit and fade once you are well.
-- Your hidden health sets their opacity, like the icons.
local hurtFx=CreateFrame('Frame','BoonhealHurt',UIParent); hurtFx:SetAllPoints(); hurtFx:EnableMouse(false)
hurtFx:SetFrameStrata('BACKGROUND'); hurtFx:Hide()
local hurtInner=CreateFrame('Frame',nil,hurtFx); hurtInner:SetAllPoints(); hurtInner:EnableMouse(false)
local HURT={1,.22,.12}
local hurtPool,hurtLive,hurtAcc,hurtT,impact={}, {},0,0,0
for i=1,60 do hurtPool[i]=tex(hurtInner,GLOW,HURT[1],HURT[2],HURT[3]) end
local edges={}
for n,side in ipairs({'LEFT','RIGHT'}) do
 local t=tex(hurtInner,GLOW,HURT[1],HURT[2],HURT[3],'BACKGROUND'); t:SetPoint('CENTER',hurtFx,side,0,-60); t:Show(); edges[n]=t
end
local hurtCurve,hurtCurveAt,hurtPreview
local function hurtAlpha()
 local at=(db.hurtAt or 50)/100
 if UnitHealthPercent and C_CurveUtil then
  if hurtCurveAt~=at then
   local c=C_CurveUtil.CreateCurve(); c:SetType(Enum.LuaCurveType.Step)
   c:AddPoint(0,1); c:AddPoint(at+.000001,0); c:AddPoint(1,0); hurtCurve,hurtCurveAt=c,at
  end
  return UnitHealthPercent('player',true,hurtCurve)
 end
 local hp,max=call(UnitHealth,'player'),call(UnitHealthMax,'player')
 return hp and max and max>0 and hp/max<=at and 1 or 0
end
local function hurtIn() local c=fxCfg('hurt'); return math.max(0,math.min(100,c.center or 0))/100*(UIParent:GetWidth()/2-40) end
local function hurtSpawn(burst)
 local p=table.remove(hurtPool); if not p then return end
 local W,H=UIParent:GetWidth(),UIParent:GetHeight()
 local side=math.random()<.5 and -1 or 1
 local c=fxCfg('hurt'); local k=(c.size or 100)/100
 local q={tex=p,life=1,side=side,x=(side<0 and 0 or W)-side*((10+math.random()*45)*k+hurtIn()),y=H*(.05+math.random()*(burst and .6 or .3))+(c.y or 0),
  vy=55+math.random()*80,ph=math.random()*6.28,r=(burst and 44+math.random()*30 or 30+math.random()*36)*k,fade=burst and 1.2 or .5}
 p:SetSize(q.r,q.r); p:Show(); hurtLive[#hurtLive+1]=q
end
local function hurtAnimate(dt)
 hurtT=hurtT+dt; impact=math.max(0,impact-dt*1.8)
 local pulse=.5+.5*math.sin(hurtT*math.pi/1.1)
 local op=(fxCfg('hurt').alpha or 100)/100; local boost=math.max(1,op)
 hurtInner:SetAlpha(math.min(1,(.7+.3*pulse)*op))
 local H=UIParent:GetHeight()
 local c=fxCfg('hurt'); local k=(c.size or 100)/100
 for n,t in ipairs(edges) do
  t:SetSize((150+impact*60)*k,H*.95); t:ClearAllPoints(); t:SetPoint('CENTER',hurtFx,n==1 and 'LEFT' or 'RIGHT',(n==1 and 1 or -1)*hurtIn(),-60+(c.y or 0))
  t:SetAlpha(math.min(1,(.30+.15*pulse+impact*.4)*boost))
 end
 hurtAcc=hurtAcc+dt*(32+impact*40)
 while hurtAcc>1 do hurtAcc=hurtAcc-1; hurtSpawn(false) end
 for i=#hurtLive,1,-1 do
  local q=hurtLive[i]
  q.ph=q.ph+dt*3; q.y=q.y+q.vy*dt; q.life=q.life-dt*q.fade
  if q.life<=0 then q.tex:Hide(); hurtPool[#hurtPool+1]=q.tex; table.remove(hurtLive,i)
  else
   q.tex:ClearAllPoints(); q.tex:SetPoint('CENTER',UIParent,'BOTTOMLEFT',q.x+math.sin(q.ph)*8*q.side,q.y)
   q.tex:SetAlpha(math.min(1,.6*q.life*boost))
  end
 end
end
local function hurtUpdate(dt)
 if not db.hurt and not hurtPreview then hurtFx:Hide(); return end
 if hurtPreview then hurtFx:SetAlpha(1)
 elseif call(UnitIsDeadOrGhost,'player')==true or not pcall(function() hurtFx:SetAlpha(hurtAlpha()) end) then hurtFx:Hide(); return end
 hurtFx:Show(); hurtAnimate(dt)
end
local function hurtHit() impact=1; for i=1,10 do hurtSpawn(true) end end
-- Each aura can have its own color (db.fx[key].color); the drawn color comes from here.
local function fxColor(key)
 local c=fxCfg(key).color
 if type(c)=='table' and c[1] then return c[1],c[2],c[3] end
 if key=='hurt' then return HURT[1],HURT[2],HURT[3] end
 return unpack(FXCOL[key])
end
local function recolor(key)
 local r,g,b=fxColor(key)
 local frames=key=='hurt' and {hurtInner} or {fx[key].due.inner,fx[key].soon.inner}
 for _,f in ipairs(frames) do for _,t in ipairs({f:GetRegions()}) do t:SetVertexColor(r,g,b) end end
end
local function recolorAll() for _,k in ipairs({'rejuv','regrowth','touch','hurt'}) do pcall(recolor,k) end end
-- The game's own color picker (color square, brightness and hex).
local function pickColor(key,done)
 local r,g,b=fxColor(key); local before={r,g,b}
 local function apply(nr,ng,nb) fxCfg(key).color={nr,ng,nb}; recolor(key); if done then done() end end
 local function current() local cr,cg,cb=ColorPickerFrame:GetColorRGB(); apply(cr,cg,cb) end
 local info={r=r,g=g,b=b,hasOpacity=false,swatchFunc=current,func=current,
  cancelFunc=function() apply(before[1],before[2],before[3]) end}
 if ColorPickerFrame.SetupColorPickerAndShow then ColorPickerFrame:SetupColorPickerAndShow(info)
 else
  ColorPickerFrame.func,ColorPickerFrame.cancelFunc,ColorPickerFrame.hasOpacity=current,info.cancelFunc,false
  ColorPickerFrame:SetColorRGB(r,g,b); ShowUIPanel(ColorPickerFrame)
 end
end

-- /bh opens this panel. Every setting lives here; the heal auras play while it is open
-- so you can see where they sit. Settings that change the icon bar wait for combat to end.
local fxPanel
local function openPanel()
 if fxPanel then fxPanel:SetShown(not fxPanel:IsShown()); if fxPanel:IsShown() then fxPanel.refresh() end; return end
 local p=CreateFrame('Frame','BoonhealOptions',UIParent,'BackdropTemplate'); fxPanel=p
 p:SetSize(360,610); p:SetPoint('RIGHT',UIParent,'RIGHT',-80,0); p:SetFrameStrata('DIALOG'); p:EnableMouse(true)
 p:SetMovable(true); p:RegisterForDrag('LeftButton'); p:SetClampedToScreen(true)
 p:SetScript('OnDragStart',p.StartMoving); p:SetScript('OnDragStop',p.StopMovingOrSizing)
 p:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1})
 p:SetBackdropColor(.07,.08,.10,.96); p:SetBackdropBorderColor(.35,.39,.42,1)
 local title=p:CreateFontString(nil,'OVERLAY','GameFontNormalLarge'); title:SetPoint('TOP',0,-12); title:SetText('Boonheal')
 local close=CreateFrame('Button',nil,p,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT')
 local controls={}
 local y=-40
 -- Looks: forest = gunmetal grey window, neon green edges and titles, forest green lines.
 local heads,lines,lists={},{},{}
 local function paintTheme()
  local forest=db.theme=='forest'
  p:SetBackdropColor(unpack(forest and {.105,.115,.125,.97} or {.07,.08,.10,.96}))
  p:SetBackdropBorderColor(unpack(forest and {.22,1,.08,1} or {.35,.39,.42,1}))
  title:SetTextColor(unpack(forest and {.45,1,.2} or {1,.82,0}))
  for _,h in ipairs(heads) do h:SetTextColor(unpack(forest and {.45,1,.2} or {1,.82,0})) end
  for _,l in ipairs(lines) do l:SetColorTexture(unpack(forest and {.13,.42,.16,.9} or {.35,.39,.42,.6})) end
  for _,l in ipairs(lists) do l:SetBackdropColor(unpack(forest and {.08,.09,.10,.98} or {.05,.06,.08,.98})); l:SetBackdropBorderColor(unpack(forest and {.13,.55,.18,1} or {.45,.49,.52,1})) end
 end
 controls[#controls+1]=paintTheme
 local function header(text)
  local h=p:CreateFontString(nil,'OVERLAY','GameFontNormal'); h:SetPoint('TOPLEFT',16,y); h:SetText(text); heads[#heads+1]=h
  local line=p:CreateTexture(nil,'ARTWORK'); line:SetColorTexture(.35,.39,.42,.6); line:SetHeight(1); lines[#lines+1]=line
  line:SetPoint('TOPLEFT',16,y-16); line:SetPoint('TOPRIGHT',-16,y-16); y=y-30
 end
 local function slider(label,lo,hi,get,set,fmt)
  local b=CreateFrame('Slider',nil,p,'OptionsSliderTemplate'); b:SetPoint('TOPLEFT',24,y-14); b:SetSize(312,16)
  b:SetMinMaxValues(lo,hi); b:SetValueStep(1); b:SetObeyStepOnDrag(true)
  if b.Low then b.Low:SetText(lo) end; if b.High then b.High:SetText(hi) end
  local txt=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); txt:SetPoint('BOTTOM',b,'TOP',0,3)
  local busy
  b:SetScript('OnValueChanged',function(_,v) v=math.floor(v+.5); txt:SetText(label..': '..(fmt and fmt(v) or v)); if not busy then set(v) end end)
  controls[#controls+1]=function() busy=true; b:SetValue(get()); txt:SetText(label..': '..(fmt and fmt(get()) or get())); busy=false end
  -- A cover over the slider takes the mouse: on the knob it drags; beside it, each click
  -- moves one step toward that side, and holding keeps stepping.
  local cover=CreateFrame('Frame',nil,b); cover:SetPoint('TOPLEFT',-4,4); cover:SetPoint('BOTTOMRIGHT',4,-4); cover:EnableMouse(true)
  cover:SetFrameLevel(b:GetFrameLevel()+5)
  local function cursor() local x=GetCursorPosition(); return x/b:GetEffectiveScale() end
  local function knob()
   local th=b:GetThumbTexture(); local x=th and th:GetCenter()
   if x then return x end
   local l,w=b:GetLeft(),b:GetWidth(); return l and l+(b:GetValue()-lo)/(hi-lo)*w
  end
  local mode,dir,wait
  cover:SetScript('OnMouseDown',function(_,button)
   if button~='LeftButton' then return end
   local cx,kx=cursor(),knob(); if not kx then return end
   if math.abs(cx-kx)<=9 then mode='drag'
   else mode='step'; dir=cx<kx and -1 or 1; wait=.4; b:SetValue(math.max(lo,math.min(hi,b:GetValue()+dir))) end
  end)
  cover:SetScript('OnMouseUp',function() mode=nil end)
  cover:SetScript('OnHide',function() mode=nil end)
  cover:SetScript('OnUpdate',function(_,dt)
   if not mode then return end
   if not IsMouseButtonDown('LeftButton') then mode=nil; return end
   if mode=='drag' then
    local l,w=b:GetLeft(),b:GetWidth()
    if l and w and w>0 then b:SetValue(math.floor(lo+math.max(0,math.min(1,(cursor()-l)/w))*(hi-lo)+.5)) end
   else
    wait=wait-dt
    if wait<=0 then wait=.05; b:SetValue(math.max(lo,math.min(hi,b:GetValue()+dir))) end
   end
  end)
  y=y-42
  return b
 end
 local function check(label,get,set)
  local b=CreateFrame('CheckButton',nil,p,'UICheckButtonTemplate'); b:SetPoint('TOPLEFT',18,y); b:SetSize(24,24)
  local txt=b:CreateFontString(nil,'OVERLAY','GameFontHighlight'); txt:SetPoint('LEFT',b,'RIGHT',4,0); txt:SetText(label)
  b:SetScript('OnClick',function(self) if not set(self:GetChecked() and true or false) then self:SetChecked(get()) end end)
  controls[#controls+1]=function() b:SetChecked(get()) end
  y=y-26
 end
 local function button(label,x,width,fn)
  local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate'); b:SetSize(width,22); b:SetPoint('TOPLEFT',x,y); b:SetText(label); b:SetScript('OnClick',fn)
  return b
 end
 local function later() if InCombatLockdown() then say('change that after combat.'); return true end end
 header('Alert when health is below')
 for _,sp in ipairs(spells) do local s=sp
  if s.enemy then
   slider(s.name..' (enemy above)',0,100,function() return db[s.key] end,function(v) db[s.key]=v end,function(v) return v..'%' end)
  else
   slider(s.name,1,100,function() return db[s.key] end,function(v) db[s.key]=v end,function(v) return v..'%' end)
  end
 end
 header('Icon bar')
 check('Show the icon bar',function() return db.bar end,function(v) if later() then return end; db.bar=v; layout(); return true end)
 check('Always show (even out of combat)',function() return db.always end,function(v) if later() then return end; db.always=v; visibility(); return true end)
 check('Heads-up borders on the icons',function() return db.headsIcons end,function(v) db.headsIcons=v; return true end)
 check('Heads-ups for HoTs (Rejuv, Regrowth)',function() return db.headsHots~=false end,function(v) db.headsHots=v; return true end)
 slider('Icon size',16,100,function() return db.size end,function(v) if InCombatLockdown() then return end; db.size=v; layout() end)
 header('When you are hurt')
 check('Red smoke brackets at the screen edges',function() return db.hurt end,function(v) db.hurt=v; return true end)
 slider('You: alert below',1,100,function() return db.hurtAt end,function(v) db.hurtAt=v end,function(v) return v..'%' end)
 header('Heal auras')
 check('Show heal auras on you',function() return db.auras end,function(v) db.auras=v; if not v then fxRoot:Hide() end; return true end)
 check('Heads-up auras on you',function() return db.headsAuras end,function(v) db.headsAuras=v; return true end)
 -- Preview drop-down: which animation plays while this window is open.
 local choices={{'Rejuvenation','rejuv',false},{'Regrowth','regrowth',false},{'Healing Touch','touch',false},
  {'Rejuvenation, heads-up','rejuv',true},{'Regrowth, heads-up','regrowth',true},{'Healing Touch, heads-up','touch',true},{'All three, taking turns'},{'You are hurt: red brackets','hurt'}}
 local sel,adjLabel='rejuv'
 local names={rejuv='Rejuvenation',regrowth='Regrowth',touch='Healing Touch',hurt='Red brackets'}
 local lbl=p:CreateFontString(nil,'OVERLAY','GameFontHighlight'); lbl:SetPoint('TOPLEFT',24,y-4); lbl:SetText('Preview')
 local pick=button('',86,250,nil); pick:SetPoint('TOPLEFT',86,y)
 local list=CreateFrame('Frame',nil,p,'BackdropTemplate'); list:SetPoint('TOPLEFT',pick,'BOTTOMLEFT',0,-2); list:SetSize(250,#choices*22+8)
 list:SetFrameLevel(pick:GetFrameLevel()+10); list:Hide()
 list:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); list:SetBackdropColor(.05,.06,.08,.98); list:SetBackdropBorderColor(.45,.49,.52,1); lists[#lists+1]=list
 local function choose(c)
  fxPreview=c[2] and c[2]~='hurt' and {key=c[2],soft=c[3]} or nil
  hurtPreview=c[2]=='hurt' or nil
  if c[2] then sel=c[2] end
  pick:SetText(c[1]..'  v'); list:Hide()
  if adjLabel then adjLabel:SetText('Look of: '..(names[sel] or '')) end
  p.refresh()
 end
 for n,c in ipairs(choices) do
  local o=CreateFrame('Button',nil,list); o:SetSize(242,22); o:SetPoint('TOPLEFT',4,-4-(n-1)*22)
  local t=o:CreateFontString(nil,'OVERLAY','GameFontHighlight'); t:SetPoint('LEFT',6,0); t:SetText(c[1])
  local hl=o:CreateTexture(nil,'HIGHLIGHT'); hl:SetAllPoints(); hl:SetColorTexture(1,1,1,.12)
  o:SetScript('OnClick',function() choose(c) end)
 end
 pick:SetScript('OnClick',function() list:SetShown(not list:IsShown()) end)
 p:HookScript('OnHide',function() hurtPreview=nil end)
 y=y-30
 adjLabel=p:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); adjLabel:SetPoint('TOPLEFT',24,y)
 y=y-10
 local function adj() return fxCfg(sel or 'rejuv') end
 slider('Size',25,300,function() return adj().size end,function(v) adj().size=v end,function(v) return v..'%' end)
 local row=y
 local lr=slider('Left / right',-300,300,function() return adj().x end,function(v) adj().x=v end)
 y=row
 local cc=slider('Closer to center',0,100,function() return adj().center or 0 end,function(v) adj().center=v end,function(v) return v..'%' end)
 controls[#controls+1]=function() lr:SetShown(sel~='hurt'); cc:SetShown(sel=='hurt') end
 slider('Down / up',-300,300,function() return adj().y end,function(v) adj().y=v end)
 slider('Opacity',5,300,function() return adj().alpha end,function(v) adj().alpha=v end,function(v) return v..'%' end)
 local cl=p:CreateFontString(nil,'OVERLAY','GameFontHighlight'); cl:SetPoint('TOPLEFT',24,y-4); cl:SetText('Color')
 local sw=CreateFrame('Button',nil,p,'BackdropTemplate'); sw:SetSize(60,20); sw:SetPoint('TOPLEFT',86,y-1)
 sw:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); sw:SetBackdropBorderColor(.8,.8,.8,1)
 local function paint() sw:SetBackdropColor(fxColor(sel or 'rejuv')) end
 sw:SetScript('OnClick',function() pickColor(sel or 'rejuv',paint) end)
 local dflt=button('Default color',156,180,function() fxCfg(sel or 'rejuv').color=nil; recolor(sel or 'rejuv'); paint() end); dflt:SetPoint('TOPLEFT',156,y)
 controls[#controls+1]=paint
 y=y-30
 button('Reset this one',24,150,function() local c=adj(); c.x,c.y,c.size,c.alpha,c.color,c.center=0,0,100,100,nil,0; recolor(sel or 'rejuv'); p.refresh() end)
 button('Check status',186,150,function() SlashCmdList.BOONHEAL('status') end)
 y=y-34
 check('Forest look (gunmetal + neon green)',function() return db.theme=='forest' end,function(v) db.theme=v and 'forest' or 'classic'; paintTheme(); return true end)
 y=y-4
 button('Reset everything',24,312,function()
  if later() then return end
  for k,v in pairs(defaults) do db[k]=v end; for _,s in ipairs(spells) do db[s.key]=s.at end; db.fx=nil; recolorAll()
  layout(); visibility(); p.refresh(); say('settings reset')
 end)
 y=y-30
 button('Save and close',24,312,function() p:Hide(); say('settings saved') end)
 local hint=p:CreateFontString(nil,'OVERLAY','GameFontDisableSmall'); hint:SetPoint('BOTTOM',0,10)
 hint:SetText('The chosen preview plays while this window is open. Drag the title to move it.')
 p:SetHeight(-y+58)
 function p.refresh() for _,f in ipairs(controls) do f() end end
 choose(choices[1])
 tinsert(UISpecialFrames,'BoonhealOptions')
end
local function mirror(s,which,show,alpha)
 local f=fx[s.key]; if not f then return end
 local L=f[which]
 if show and db.auras and pcall(function() L:SetAlpha(alpha()) end) then L:Show() else L:Hide() end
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
   local falling=up and left~=nil and left<=HEADS_UP
   local near=s.pre and not up and noMana~=true
   s.ending=falling or near
   -- Heads-ups for heals over time (Rejuvenation, Regrowth) can be switched off on their own;
   -- Healing Touch and Moonfire keep theirs.
   if s.hot and not s.enemy and db.headsHots==false then s.ending=false end
   -- A heal only warns when they are hurt enough to need it again. The game judges
   -- hidden health, through this layer's opacity.
   local function soonAlpha() return (s.enemy or s.track and falling) and 1 or near and nearAlpha(s,on) or alertAlpha(s,on) end
   if s.ending and db.headsIcons and pcall(function() s.heads:SetAlpha(soonAlpha()) end) then s.heads:Show()
   else s.heads:Hide() end
   mirror(s,'soon',s.ending and db.headsAuras,soonAlpha)
   if s.enemy and on=='target' and now-targetAt<.5 then wanted=false end -- let the check settle on a new enemy first
  end
  if up or noMana==true or not wanted or (s.needsHot and not anyHot) then s.alert:Hide()
  else
   if pcall(function() s.alert:SetAlpha(alertAlpha(s,on)) end) then s.alert:Show() else s.alert:Hide(); s.alertError=true end
  end
  mirror(s,'due',s.alert:IsShown(),function() return alertAlpha(s,on) end)
 end end
 placeFX(unit)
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
events:RegisterUnitEvent('UNIT_COMBAT','player')
events:SetScript('OnEvent',function(_,event,unit,a,b,c)
 if event=='UNIT_COMBAT' then
  if db and readable(a) and a=='WOUND' then hurtHit() end
  return
 elseif event=='PLAYER_LOGIN' then
  BoonhealDB=type(BoonhealDB)=='table' and BoonhealDB or {}; db=BoonhealDB
  for k,v in pairs(defaults) do if type(db[k])~=type(v) then db[k]=v end end
  for _,s in ipairs(spells) do if type(db[s.key])~='number' then db[s.key]=s.at end end
  db.warn=nil
  if not db.alwaysOn then db.alwaysOn=true; db.always=true end -- 0.4.5: works in and out of combat
  if not db.moonfireAnyHealth then -- 20% used to be the default; now it alerts until the enemy dies
   db.moonfireAnyHealth=true; if db.moonfire==20 then db.moonfire=0 end
  end
  if type(db.durations)~='table' then db.durations={} end
  local rule='[@target,help,nodead] target; player'
  RegisterAttributeDriver(header,'unit',rule)
  for _,s in ipairs(spells) do if s.enemy then s.button:SetAttribute('unit','target') else RegisterAttributeDriver(s.button,'unit',rule) end end
  layout(); visibility(); buildGates(); recolorAll()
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
local elapsed,clock,careCheck,fxClock=0,0,0,0
events:SetScript('OnUpdate',function(_,dt)
 if not db then return end
 hurtUpdate(dt)
 if fxPanel and fxPanel:IsShown() and fxTest<=0 and not InCombatLockdown() then fxTest=1 end
 careCheck=careCheck+dt
 if careCheck>=.25 then careCheck=0; visibility(); restorePlates() end
 if fxTest>0 then
  -- /bh auras test: all three effects at full strength for a few seconds.
  fxTest=fxTest-dt; fxClock=(fxClock or 0)+dt
  if fxPanel and fxPanel:IsShown() and not InCombatLockdown() then fxTest=math.max(fxTest,1) end -- keep playing while the window is open
  if fxTest<=0 then
   for _,f in pairs(fx) do f.due:Hide(); f.soon:Hide() end; if not header:IsShown() then fxRoot:Hide() end
  else
   placeRoots(); fxRoot:Show()
   local k,soft=({'rejuv','regrowth','touch'})[math.floor(fxClock/2)%3+1],false
   if fxPreview and fxPanel and fxPanel:IsShown() then k,soft=fxPreview.key,fxPreview.soft end
   if hurtPreview then k=nil end
   for key,f in pairs(fx) do
    local on=key==k
    f.due:SetAlpha(1); f.soon:SetAlpha(1)
    f.due:SetShown(on and not soft); f.soon:SetShown(on and soft)
    if on then animate(soft and f.soon or f.due,dt) end
   end
   return
  end
 end
 if not header:IsShown() then fxRoot:Hide(); return end
 elapsed=elapsed+dt; clock=(clock+dt)%1; fxClock=(fxClock or 0)+dt
 if elapsed>=.1 then
  elapsed=0
  local ok,err=pcall(update)
  if not ok and not events.reported then events.reported=true; say('error: '..tostring(err)) end
 end
 local beat=.55+.45*math.cos(clock*2*math.pi)
 if fxRoot:IsShown() then for _,f in pairs(fx) do for _,L in pairs(f) do if L:IsShown() then animate(L,dt) end end end end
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
   say(s.name..': '..(s.id and 'spell '..s.id or 'not learned')..(s.enemy and ', alert above ' or ', alert below ')..lineOf(s)..'%'..(s.hot and (', '..(s.up and 'UP' or 'not up')..(s.left and ' '..math.ceil(s.left)..'s' or '')..', lasts '..durationOf(s,s.id)..'s, readable '..(findAura(s,s.enemy and 'target' or watched()) and 'yes' or 'no')..', backup check '..(g and (g.verified and 'working' or 'waiting') or s.gateError or 'off')) or '')..(s.enemy and ', can hit target: '..tostring(s.id~=nil and canHit(s,(enemyUnit())))..' ('..(enemyUnit())..')' or '')..(s.alertError and ', health alert failed' or ''))
  end
  local plates=call(C_NamePlate.GetNamePlates)
  say('auras: '..(db.auras and 'on' or 'off')..', shown on you; '..(db.bar and 'icon bar shown' or 'icon bar hidden'))
  return
 end
 for _,s in ipairs(spells) do if cmd==s.key and n then
  db[s.key]=math.max(s.enemy and 0 or 1,math.min(100,math.floor(n))); if fxPanel then fxPanel.refresh() end; say(s.name..(s.enemy and ' alerts while the enemy is above ' or ' alerts below ')..db[s.key]..'%'); return
 end end
 if InCombatLockdown() and (cmd=='size' or cmd=='always' or cmd=='reset' or cmd=='bar') then say('change that after combat.'); return end
 if cmd=='hurt' and n then db.hurtAt=math.max(1,math.min(100,math.floor(n))); if fxPanel then fxPanel.refresh() end; say('red brackets below '..db.hurtAt..'% of your health')
 elseif cmd=='headsup' and arg=='hots' then db.headsHots=db.headsHots==false; if fxPanel then fxPanel.refresh() end; say('heads-ups for HoTs '..(db.headsHots~=false and 'on' or 'off'))
 elseif cmd=='headsup' and arg=='icons' then db.headsIcons=not db.headsIcons; if fxPanel then fxPanel.refresh() end; say('heads-up borders '..(db.headsIcons and 'on' or 'off'))
 elseif cmd=='headsup' and arg=='auras' then db.headsAuras=not db.headsAuras; if fxPanel then fxPanel.refresh() end; say('heads-up auras '..(db.headsAuras and 'on' or 'off'))
 elseif cmd=='hurt' then db.hurt=not db.hurt; if fxPanel then fxPanel.refresh() end; say('red brackets '..(db.hurt and 'on' or 'off'))
 elseif cmd=='aurasize' and n then for _,k in ipairs({'rejuv','regrowth','touch'}) do fxCfg(k).size=math.max(25,math.min(300,math.floor(n))) end; if fxPanel then fxPanel.refresh() end; say('all heal auras sized '..math.floor(n)..'%')
 elseif cmd=='size' and n then db.size=math.max(16,math.min(100,n)); layout(); say('size '..db.size)
 elseif cmd=='auras' and arg=='test' then if InCombatLockdown() then say('try the test after combat.') return end; fxTest=6; say('showing the heal auras for 6 seconds')
 elseif cmd=='auras' and arg=='move' then openPanel()
 elseif cmd=='auras' and arg=='reset' then db.fx=nil; db.fxX,db.fxY,db.fxSize=0,0,100; if fxPanel then fxPanel.refresh() end; say('every aura back to its starting size and place')
 elseif cmd=='auras' then db.auras=not db.auras; if not db.auras then fxRoot:Hide() end; say('heal auras '..(db.auras and 'on' or 'off'))
 elseif cmd=='bar' then db.bar=not db.bar; layout(); say(db.bar and 'icon bar shown' or 'icon bar hidden; heal auras still show')
 elseif cmd=='always' then db.always=not db.always; visibility(); say(db.always and 'always shown' or 'hidden out of combat unless a heal is due')
 elseif cmd=='reset' then
  for k,v in pairs(defaults) do db[k]=v end; for _,s in ipairs(spells) do db[s.key]=s.at end; db.fx=nil
  layout(); visibility(); if fxPanel then fxPanel.refresh() end; say('settings reset')
 elseif cmd=='' then openPanel()
 else
  say('/bh opens the settings window. Typed commands also work:')
  say('/bh rejuv 99 | regrowth 83 | touch 77 | swiftmend 40 - alert below that health %')
  say('/bh moonfire 0 - alert when missing from an enemy above that health %')
  say('/bh auras (on/off) | /bh auras test | /bh auras move (sliders) | /bh auras reset | /bh bar (show/hide the icons)')
  say('/bh size 34 | /bh always | /bh reset | /bh status')
 end
end
