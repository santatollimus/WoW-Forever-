-- BoonHelp: rogue helper. Loads only for rogues; the druid side (Boonheal.lua) is untouched.
-- A bar of your rogue spells that grows as you learn them, combo points and energy above it,
-- and a gold glow on the spell that is worth pressing right now.
if select(2,UnitClass('player'))~='ROGUE' then return end
local ADDON='Interface\\AddOns\\Boonheal\\'
local function readable(v)
 return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
local function call(fn,...)
 if type(fn)~='function' then return end
 local ok,a,b,c,d=pcall(fn,...)
 if ok and readable(a) then return a,b,c,d end
end
local function say(t) print('|cff7fe07fBoonHelp|r: '..t) end

-- Left to right. Spells you have not learned leave no gap.
-- why = when it glows (see glowRule below).
local spells={
 {name='Sinister Strike',id=1752},
 {name='Eviscerate',id=2098,why='finisher'},
 {name='Backstab',id=53},
 {name='Slice and Dice',id=5171,why='snd'},
 {name='Kick',id=1766,why='kick'},
 {name='Gouge',id=1776,why='kick'},
 {name='Cheap Shot',id=1833,why='opener'},
 {name='Garrote',id=703,why='opener'},
 {name='Ambush',id=8676,why='opener'},
 {name='Kidney Shot',id=408,why='finisher'},
 {name='Evasion',id=5277,why='lowhp'},
 {name='Sprint',id=2983},
 {name='Vanish',id=1856,why='lowhp'},
 {name='Stealth',id=1784,why='stealth'},
}
local defaults={size=36,x=0,y=-220,always=false,theme='forest',finisherAt=3,stealthNag=false,icons=true}
local db

---------------------------------------------------------------- bar
local bar=CreateFrame('Frame','BoonHelpRogueBar',UIParent)
bar:SetSize(36,36);bar:SetPoint('CENTER',0,-220);bar:SetMovable(true);bar:SetClampedToScreen(true);bar:Hide()
local pips,energy={},nil
for i=1,5 do
 local p=bar:CreateTexture(nil,'ARTWORK');p:SetColorTexture(.2,.2,.2,.9);pips[i]=p
end
energy=CreateFrame('StatusBar',nil,bar);energy:SetMinMaxValues(0,100);energy:SetValue(0);energy:SetStatusBarTexture('Interface\\Buttons\\WHITE8x8');energy:SetStatusBarColor(1,.86,.18)
energy.bg=energy:CreateTexture(nil,'BACKGROUND');energy.bg:SetAllPoints();energy.bg:SetColorTexture(0,0,0,.6)
energy.text=energy:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');energy.text:SetPoint('CENTER');energy.text:Hide() -- bar only, no number

local function startMove() if IsShiftKeyDown() and not InCombatLockdown() then bar:StartMoving() end end
local function stopMove()
 bar:StopMovingOrSizing()
 local x,y=bar:GetCenter();local px,py=UIParent:GetCenter()
 if x and px then db.x=math.floor(x-px+.5);db.y=math.floor(y-py+.5) end
end
energy:RegisterForDrag('LeftButton');energy:SetScript('OnDragStart',startMove);energy:SetScript('OnDragStop',stopMove)
local buttons={}
local function makeButton(s)
 local b=CreateFrame('Button','BoonHelpRogue'..s.id,bar,'SecureActionButtonTemplate')
 b:RegisterForClicks('AnyUp','AnyDown')
 b:SetAttribute('type','spell');b:SetAttribute('spell',s.name)
 b.rim=b:CreateTexture(nil,'BACKGROUND');b.rim:SetAllPoints();b.rim:SetTexture(ADDON..'Rounded.tga')
 b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetPoint('TOPLEFT',2,-2);b.icon:SetPoint('BOTTOMRIGHT',-2,2);b.icon:SetTexCoord(.07,.93,.07,.93)
 local m=b:CreateMaskTexture();m:SetAllPoints(b.icon);m:SetTexture(ADDON..'Rounded.tga','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE');b.icon:AddMaskTexture(m)
 b.cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');b.cd:SetAllPoints(b.icon);b.cd:SetDrawEdge(false)
 b.glow=b:CreateTexture(nil,'OVERLAY');b.glow:SetTexture('Interface\\Buttons\\UI-ActionButton-Border');b.glow:SetBlendMode('ADD');b.glow:SetPoint('CENTER');b.glow:Hide()
 b:SetScript('OnEnter',function(self) if GameTooltip and not InCombatLockdown() then GameTooltip:SetOwner(self,'ANCHOR_TOP');pcall(GameTooltip.SetSpellByID,GameTooltip,s.id);GameTooltip:Show() end end)
 b:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 -- Shift + drag moves the whole bar (out of combat).
 b:RegisterForDrag('LeftButton')
 b:SetScript('OnDragStart',function() if IsShiftKeyDown() and not InCombatLockdown() then bar:StartMoving() end end)
 b:SetScript('OnDragStop',function()
  bar:StopMovingOrSizing()
  local x,y=bar:GetCenter();local px,py=UIParent:GetCenter()
  if x and px then db.x=math.floor(x-px+.5);db.y=math.floor(y-py+.5) end
 end)
 s.button=b
 return b
end

local function known(s)
 if call(IsPlayerSpell,s.id)==true or call(IsSpellKnown,s.id)==true then return true end
 if C_Spell and C_Spell.GetSpellInfo then local info=call(C_Spell.GetSpellInfo,s.name);return type(info)=='table' and info.spellID~=nil end
 return false
end
local function iconOf(s)
 if C_Spell and C_Spell.GetSpellTexture then local t=call(C_Spell.GetSpellTexture,s.name) or call(C_Spell.GetSpellTexture,s.id);if t then return t end end
 return 136243
end

local active={}
local function layout()
 if InCombatLockdown() then return end
 local z=db.size;active={}
 for _,s in ipairs(spells) do
  local b=s.button or makeButton(s)
  if db.icons and known(s) then active[#active+1]=s;b.icon:SetTexture(iconOf(s));b:Show() else b:Hide() end
 end
 local n=math.max(1,#active)
 if db.icons then bar:SetSize(n*z+(n-1)*4,z) else bar:SetSize(2*z+4,1) end
 -- With the icons hidden, Shift + drag the energy bar itself to move it.
 bar:EnableMouse(not db.icons);energy:EnableMouse(not db.icons)
 bar:ClearAllPoints();bar:SetPoint('CENTER',UIParent,'CENTER',db.x,db.y)
 for i,s in ipairs(active) do
  local b=s.button;b:SetSize(z,z);b:ClearAllPoints();b:SetPoint('LEFT',bar,'LEFT',(i-1)*(z+4),0)
  b.glow:SetSize(z*1.75,z*1.75)
 end
 local pw=math.max(8,math.floor((bar:GetWidth()-16)/5))
 for i,p in ipairs(pips) do p:ClearAllPoints();p:SetSize(pw,6);p:SetPoint('BOTTOMLEFT',bar,'TOPLEFT',(i-1)*(pw+4),14) end
 energy:ClearAllPoints();energy:SetPoint('BOTTOMLEFT',bar,'TOPLEFT',0,3);energy:SetPoint('BOTTOMRIGHT',bar,'TOPRIGHT',0,3);energy:SetHeight(9)
end

---------------------------------------------------------------- what glows
local function theme()
 if db.theme=='forest' then return {.22,1,.08},{.07,.20,.09} end
 return {1,.82,0},{.25,.25,.25}
end
local function cp() local v=call(UnitPower,'player',(Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4);return type(v)=='number' and v or 0 end
local function hostile() return call(UnitExists,'target')==true and call(UnitCanAttack,'player','target')==true and call(UnitIsDeadOrGhost,'target')~=true end
local function myHealthPct()
 local h,m=call(UnitHealth,'player'),call(UnitHealthMax,'player')
 if type(h)=='number' and type(m)=='number' and m>0 then return h/m*100 end
 return 100
end
local function buffLeft(name)
 if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
 local a=call(C_UnitAuras.GetAuraDataBySpellName,'player',name,'HELPFUL')
 if type(a)~='table' then return 0 end
 local t=a.expirationTime
 if not readable(t) or type(t)~='number' or t==0 then return 99 end
 return math.max(0,t-GetTime())
end
local function targetCastingInterruptible()
 for _,fn in ipairs({UnitCastingInfo,UnitChannelInfo}) do
  if type(fn)=='function' then
   local ok,name,_,_,_,_,_,_,notInterruptible=pcall(fn,'target')
   if ok and readable(name) and name then
    if readable(notInterruptible) then return notInterruptible~=true end
    return true
   end
  end
 end
 return false
end
local function stealthed() return call(IsStealthed)==true end

local function glowRule(s,combo,inCombat)
 local why=s.why
 if why=='finisher' then return hostile() and combo>=db.finisherAt
 elseif why=='snd' then return combo>=1 and inCombat and (buffLeft('Slice and Dice') or 99)<3
 elseif why=='kick' then return hostile() and targetCastingInterruptible()
 elseif why=='opener' then return stealthed() and hostile()
 elseif why=='lowhp' then return inCombat and myHealthPct()<35
 elseif why=='stealth' then return db.stealthNag and not inCombat and not stealthed()
 end
 return false
end

local function usable(s)
 if C_Spell and C_Spell.IsSpellUsable then
  local ok,u,noPower=pcall(C_Spell.IsSpellUsable,s.name)
  if ok and readable(u) then return u==true,noPower==true end
 elseif IsUsableSpell then
  local ok,u,noPower=pcall(IsUsableSpell,s.name)
  if ok and readable(u) then return u==true,noPower==true end
 end
 return true,false
end
local function cooldown(s,b)
 if not (C_Spell and C_Spell.GetSpellCooldown) then return end
 local info=call(C_Spell.GetSpellCooldown,s.name)
 if type(info)=='table' and readable(info.startTime) and readable(info.duration) and type(info.duration)=='number' and info.duration>1.6 then
  b.cd:SetCooldown(info.startTime,info.duration)
 else b.cd:Clear() end
end

local pulse=0
local function update(dt)
 pulse=(pulse+(dt or 0)*4)%(math.pi*2)
 local combo=cp();local inCombat=call(UnitAffectingCombat,'player')==true
 local on,off=theme()
 for i,p in ipairs(pips) do
  if i<=combo then
   if combo>=5 then p:SetColorTexture(1,.25,.15,1) else p:SetColorTexture(on[1],on[2],on[3],1) end
  else p:SetColorTexture(off[1],off[2],off[3],.9) end
 end
 -- Energy can come back as a hidden (secret) number. The bar and its text can still show a
 -- hidden number, so it is handed straight to them instead of being checked first.
 local pt=(Enum and Enum.PowerType and Enum.PowerType.Energy) or 3
 local ok1,e=pcall(UnitPower,'player',pt);local ok2,em=pcall(UnitPowerMax,'player',pt)
 if ok1 and ok2 and e~=nil and em~=nil then
  pcall(energy.SetMinMaxValues,energy,0,em);pcall(energy.SetValue,energy,e)
  if not pcall(energy.text.SetFormattedText,energy.text,'%d',e) then pcall(energy.text.SetText,energy.text,e) end
 end
 for _,s in ipairs(active) do
  local b=s.button
  local ok,noPower=usable(s)
  b.icon:SetDesaturated(not ok and not noPower)
  b.icon:SetVertexColor(noPower and .45 or 1,noPower and .45 or 1,noPower and 1 or 1)
  b.rim:SetVertexColor(on[1]*.6,on[2]*.6,on[3]*.6)
  cooldown(s,b)
  if glowRule(s,combo,inCombat) and ok then
   b.glow:SetVertexColor(on[1],on[2],on[3]);b.glow:SetAlpha(.55+.45*math.sin(pulse));b.glow:Show()
  else b.glow:Hide() end
 end
end

local function shouldShow()
 if db.always then return true end
 return call(UnitAffectingCombat,'player')==true or hostile() or stealthed()
end
-- The bar has clickable spell buttons, so it can only be shown or hidden out of combat;
-- in combat it simply stays as it was (shown, since combat shows it).
local function visibility()
 if InCombatLockdown() then return end
 bar:SetShown(shouldShow())
end

---------------------------------------------------------------- events
local ev=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_LOGIN','SPELLS_CHANGED','PLAYER_LEVEL_UP','LEARNED_SPELL_IN_SKILL_LINE','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','PLAYER_TARGET_CHANGED','UPDATE_STEALTH'}) do pcall(ev.RegisterEvent,ev,e) end
local relayout=false
ev:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN' then
  BoonHelpRogueDB=type(BoonHelpRogueDB)=='table' and BoonHelpRogueDB or {}
  db=BoonHelpRogueDB
  for k,v in pairs(defaults) do if type(db[k])~=type(v) then db[k]=v end end
  layout();visibility()
  say('rogue helper ready. /bh for options.')
  return
 end
 if not db then return end
 if event=='SPELLS_CHANGED' or event=='PLAYER_LEVEL_UP' or event=='LEARNED_SPELL_IN_SKILL_LINE' then
  if InCombatLockdown() then relayout=true else layout() end
 elseif event=='PLAYER_REGEN_ENABLED' and relayout then relayout=false;layout() end
 visibility()
end)
local acc=0
bar:SetScript('OnUpdate',function(_,dt) acc=acc+dt;if acc<.1 then return end;local d=acc;acc=0;pcall(update,d) end)

---------------------------------------------------------------- /bh
local function help()
 say('/bh always - show the bar all the time (now '..(db.always and 'ON' or 'OFF: only in combat, with an enemy target, or stealthed')..')')
 say('/bh size 24-60 - icon size (now '..db.size..')')
 say('/bh finisher 1-5 - Eviscerate / Kidney Shot glow at this many combo points (now '..db.finisherAt..')')
 say('/bh stealth - remind me to Stealth out of combat (now '..(db.stealthNag and 'ON' or 'OFF')..')')
 say('/bh icons - show or hide the spell icons (now '..(db.icons and 'shown' or 'hidden: combo points and energy only')..')')
 say('/bh forest - forest look on/off   /bh reset - put the bar back')
 say('Shift + drag an icon (or the energy bar) to move it.')
end
SLASH_BOONHELPROGUE1='/bh';SLASH_BOONHELPROGUE2='/bhelp';SLASH_BOONHELPROGUE3='/boonhelp'
SlashCmdList.BOONHELPROGUE=function(msg)
 if not db then return end
 msg=(msg or ''):lower():gsub('^%s+',''):gsub('%s+$','')
 local cmd,arg=msg:match('^(%S*)%s*(.-)$')
 if InCombatLockdown() and cmd~='' then say('change settings after combat.');return end
 if cmd=='always' then db.always=not db.always;visibility();say('always show '..(db.always and 'ON' or 'OFF'))
 elseif cmd=='size' and tonumber(arg) then db.size=math.max(24,math.min(60,math.floor(tonumber(arg))));layout();say('size '..db.size)
 elseif cmd=='finisher' and tonumber(arg) then db.finisherAt=math.max(1,math.min(5,math.floor(tonumber(arg))));say('finishers glow at '..db.finisherAt..' combo points')
 elseif cmd=='icons' then db.icons=not db.icons;layout();say('spell icons '..(db.icons and 'shown' or 'hidden (combo points and energy stay)'))
 elseif cmd=='stealth' then db.stealthNag=not db.stealthNag;say('stealth reminder '..(db.stealthNag and 'ON' or 'OFF'))
 elseif cmd=='forest' then db.theme=db.theme=='forest' and 'classic' or 'forest';say('forest look '..(db.theme=='forest' and 'ON' or 'OFF'))
 elseif cmd=='reset' then db.x,db.y,db.size=defaults.x,defaults.y,defaults.size;layout();say('bar reset')
 else help() end
end
