-- Sparkle Commentary v0.2: observed hostile auras, not combat automation.
local frame=CreateFrame("Frame")
local enabled=false
local combat=false
local elapsed=0
local previous, pending, lastLine={}, {}, {}
local lastSpeech=-100
local diagnostic="not scanned"
local targetEpoch=0
local spellKinds={}
for _,id in ipairs({122,865,6131,10230,27088,42917,12494,33395,44572}) do spellKinds[id]="frost" end
local themes={
 frost={rgb={0.35,0.78,1},bg={0.035,0.13,0.25},word="FROZEN",lines={"Oh, look at the frost! %s %s!","A chilly surprise! %s %s!","Magnificent ice! %s %s!"}},
 fire={rgb={1,0.48,0.14},bg={0.25,0.065,0.025},word="BURNING",lines={"Glorious! %s %s!","Look at those flames! %s %s!","Now that's a dragon's kind of magic. %s %s!"}},
 fear={rgb={0.73,0.46,1},bg={0.13,0.055,0.22},word="AFRAID",lines={"Look at them run! %s %s!","Oh dear, someone lost their courage. %s %s!"}},
 silence={rgb={1,0.85,0.48},bg={0.19,0.14,0.055},word="SILENCED",lines={"Much quieter now. %s %s!","Not a word out of them! %s %s!"}},
 sheep={rgb={0.55,1,0.70},bg={0.055,0.19,0.12},word="POLYMORPHED",lines={"That's a rather unusual enemy! %s %s!","Oh! A little transformation. %s %s!"}},
}
-- Exact aura names: do not mistake slows (Frostbolt) or fire damage for a debuff.
local names={
 ["Frost Nova"]="frost",["Frostbite"]="frost",["Freeze"]="frost",["Deep Freeze"]="frost",["Freezing Trap Effect"]="frost",
 ["Ignite"]="fire",["Immolate"]="fire",["Fireball"]="fire",["Pyroblast"]="fire",["Living Bomb"]="fire",["Flame Shock"]="fire",["Holy Fire"]="fire",
 ["Fear"]="fear",["Psychic Scream"]="fear",["Howl of Terror"]="fear",["Intimidating Shout"]="fear",["Scare Beast"]="fear",["Terrifying Screech"]="fear",
 ["Silence"]="silence",["Improved Counterspell"]="silence",["Garrote - Silence"]="silence",["Spell Lock"]="silence",["Silencing Shot"]="silence",
 ["Polymorph"]="sheep",["Polymorph: Pig"]="sheep",["Polymorph: Turtle"]="sheep",["Polymorph: Black Cat"]="sheep",["Polymorph: Rabbit"]="sheep",
}
-- Restricted values must not be indexed, compared or formatted.
local function public(v)
 if type(issecretvalue)=="function" and issecretvalue(v) then return nil end
 return v
end
local function safe(fn,...)
 if type(fn)~="function" then return nil end
 local ok,v=pcall(fn,...); if ok then return public(v) end
end
local function now() return GetTime() end
local function active()
 return enabled and combat and SparkleButtDB and SparkleButtDB.enabled~=false and not safe(UnitIsDeadOrGhost,"player")
end
function SparkleCommentaryIsEnabled() return enabled end
function SparkleCommentaryIsActive() return active() end
local function clear()
 previous={};pending={};lastSpeech=-100;elapsed=0
 if SparkleExpressionClear then SparkleExpressionClear("commentary") end
end
local function speak(kind,subject)
 local t=themes[kind]
 local n=math.random(#t.lines);if n==lastLine[kind] then n=n%#t.lines+1 end;lastLine[kind]=n
 local r,g,bl=unpack(t.rgb);local hex=string.format("%02x%02x%02x",math.floor(r*255),math.floor(g*255),math.floor(bl*255))
 local line=string.format(t.lines[n],subject,"|cff"..hex..t.word.."|r")
 if SparkleExpressionSpeak then SparkleExpressionSpeak(line,"commentary",3.5) end
 lastSpeech=now()
end
-- Read both public aura interfaces. An unreadable field is not an end-of-list
-- signal; spell IDs may be readable even when names are not.
local function classify(name,id)
 if type(id)=="number" and spellKinds[id] then return spellKinds[id] end
 if type(name)=="string" then return names[name] end
end
local function auraKind(unit,i)
 local label,kind,seen
 if C_UnitAuras and type(C_UnitAuras.GetAuraDataByIndex)=="function" then
  local a=safe(C_UnitAuras.GetAuraDataByIndex,unit,i,"HARMFUL")
  if type(a)=="table" then
   local n,id=public(a.name),public(a.spellId)
   seen=true;label=type(n)=="string" and n or (type(id)=="number" and ("spell "..id) or "restricted fields")
   kind=classify(n,id)
   if kind then return kind,label,true end
  end
 end
 if type(UnitDebuff)=="function" then
  local ok,n,_,_,_,_,_,_,_,_,id=pcall(UnitDebuff,unit,i)
  if ok then
   n,id=public(n),public(id)
   if type(n)=="string" or type(id)=="number" then
    seen=true;label=type(n)=="string" and n or ("spell "..id)
    kind=classify(n,id)
   end
  end
 end
 return kind,label,seen
end
local function inspect(unit,found,visited,probe)
 if not safe(UnitExists,unit) then if probe then diagnostic="no target" end;return end
 if safe(UnitIsDeadOrGhost,unit) then return end
 local attack=safe(UnitCanAttack,"player",unit)
 if attack==false then if probe then diagnostic="target not attackable" end;return end
 if unit~="target" then
  if not attack or not safe(UnitAffectingCombat,unit) then return end
  if safe(UnitIsUnit,unit,"target") then return end
 end
 local guid=safe(UnitGUID,unit)
 -- A public unit token still identifies the current target; invalidate on
 -- PLAYER_TARGET_CHANGED rather than requiring a readable GUID in combat.
 if type(guid)~="string" then guid=unit=="target" and ("target:"..targetEpoch) or unit end
 if visited[guid] then return end
 visited[guid]=true
 local labels={}
 for i=1,40 do
  local kind,label,seen=auraKind(unit,i)
  if probe and seen then labels[#labels+1]=label or "unreadable" end
  if kind then
   local key=guid..":"..kind
   found[key]={kind=kind,target=unit=="target"}
  end
 end
 if probe then diagnostic=#labels>0 and table.concat(labels,", ") or "no readable harmful auras" end
end
local function scan()
 local found,visited={},{}
 inspect("target",found,visited,true)
 -- Public unit tokens only. No assumption that every combatant is visible.
 for i=1,40 do inspect("nameplate"..i,found,visited) end
 for key,v in pairs(found) do if not previous[key] then pending[key]=v end end
 for key in pairs(pending) do if not found[key] then pending[key]=nil end end
 previous=found
 if now()-lastSpeech<3.5 then return end
 local order={"frost","silence","sheep","fear","fire"}
 for _,kind in ipairs(order) do
  local count,target=0,false
  for _,v in pairs(pending) do if v.kind==kind then count=count+1;target=target or v.target end end
  if count>0 then
   local subject=count>1 and (count.." enemies are") or (target and "Your target is" or "An enemy is")
   speak(kind,subject)
   for key,v in pairs(pending) do if v.kind==kind then pending[key]=nil end end
   return
  end
 end
end
local function setEnabled(on)
 enabled=on;SparkleButtDB=SparkleButtDB or {};SparkleButtDB.commentaryEnabled=on
 clear();if not on and SparkleExpressionClear then SparkleExpressionClear("mana") end -- water alerts go quiet too
 if SparkleButtRefreshSelector then SparkleButtRefreshSelector() end
end
function SparkleCommentaryToggle() setEnabled(not enabled) end
function SparkleCommentaryCommand(arg)
 if arg=="on" then setEnabled(true) elseif arg=="off" then setEnabled(false)
 elseif arg=="" or arg=="toggle" then SparkleCommentaryToggle()
 elseif arg=="test" or themes[arg] then speak(themes[arg] and arg or "frost","Your target is")
 elseif arg=="probe" then
  local f,v={},{};inspect("target",f,v,true)
  local detected={};for _,entry in pairs(f) do detected[#detected+1]=entry.kind end
  print("Sparkle Commentary: active="..tostring(active()).."; target auras="..diagnostic.."; detected="..table.concat(detected,","))
 elseif arg=="status" then print("Sparkle Commentary: "..(enabled and "ON" or "OFF").."; aura API: "..((C_UnitAuras and type(C_UnitAuras.GetAuraDataByIndex)=="function") and "C_UnitAuras" or (type(UnitDebuff)=="function" and "UnitDebuff" or "unavailable")))
 else print("/sb commentary on | off | status | probe | test | frost | fire | fear | silence | sheep") end
end
frame:RegisterEvent("UNIT_AURA");frame:RegisterEvent("PLAYER_TARGET_CHANGED");frame:RegisterEvent("PLAYER_LOGIN");frame:RegisterEvent("PLAYER_REGEN_DISABLED");frame:RegisterEvent("PLAYER_REGEN_ENABLED");frame:RegisterEvent("PLAYER_ENTERING_WORLD");frame:RegisterEvent("PLAYER_DEAD")
frame:SetScript("OnEvent",function(_,event,unit)
 if event=="PLAYER_TARGET_CHANGED" then targetEpoch=targetEpoch+1; if active() then scan() end; return end
 if event=="UNIT_AURA" then if active() and unit=="target" then scan() end;return end
 if event=="PLAYER_LOGIN" then enabled=SparkleButtDB and SparkleButtDB.commentaryEnabled==true or false; if SparkleButtRefreshSelector then SparkleButtRefreshSelector() end end
 if event=="PLAYER_REGEN_DISABLED" then combat=true;clear()
 elseif event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_DEAD" then combat=false;clear()
 elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGIN" then combat=safe(UnitAffectingCombat,"player")==true;clear() end
end)
frame:SetScript("OnUpdate",function(_,dt)
 if not active() then return end
 elapsed=elapsed+dt;if elapsed<0.25 then return end;elapsed=0;scan()
end)
