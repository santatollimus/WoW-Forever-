-- SparkleMana: ABR's low-mana alert as a SparkleButt chat bubble.
-- The only input is ABR's existing alert (the blue party outline). SparkleButt does not
-- read mana itself and never writes to ABR. Threshold and on/off live in ABR (/abr mana).
local SLOTS=5
local manaLines={MAGE="Even mages need a drink, %s!",PRIEST="%s, our healer, looks tired. Shall we rest?",SHAMAN="%s could use a drink. Those totems look thirsty!",PALADIN="Even the Light needs a drink, %s!",DRUID="%s could use a little rest and a drink.",WARLOCK="%s, a little drink before more magic?",HUNTER="%s looks thirsty. Let's take a moment.",OTHER="%s could use a drink. Shall we rest?"}
local GROUP_LINE="I think our friends could use a little drink. Shall we rest?"
local states, outlines, mirrors, slotInfo = {}, {}, {}, {}
local elapsed, lastAlert = 0, -100
local TICK, CLEAR_AFTER, COOLDOWN = .5, 4, 20

local function secret(v) return issecretvalue and issecretvalue(v) end
-- Returns a value only when the client lets Lua inspect it.
local function read(fn,...)
 if type(fn)~="function" then return end
 local ok,a,b=pcall(fn,...); if not ok then return end
 if secret(a) then a=nil end
 if secret(b) then b=nil end
 return a,b
end
local function db() return SparkleButtDB or {} end
local function unitFor(i) return i==1 and "player" or "party"..(i-1) end

-- Locate ABR's blue mana outline for party slot P<i> without touching ABR.
-- ABR parents each party slot to an "inner" frame; its awareness layer holds two
-- outline frames (blue mana first, red damage second), each with .edges and .bottom.
local function abrOutline(i)
 if outlines[i] then return outlines[i] end
 local A=_G.ABR
 if type(A)~="table" or not A.ready or type(A.frames)~="table" then return end
 local name=A.frames["name_P"..i]; if not name or not name.GetParent then return end
 local inner=name:GetParent(); if not inner or not inner.GetChildren then return end
 for _,layer in ipairs({inner:GetChildren()}) do
  if layer.edges==nil and layer.GetChildren then
   for _,c in ipairs({layer:GetChildren()}) do
    if type(c.edges)=="table" and c.bottom~=nil then outlines[i]=c; return c end
   end
  end
 end
end
local function abrMana() local u=ABRDB and ABRDB.unitText; return not (u and u.manaAlert==false) end

local function colorName(name,class)
 local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""]
 if c then return string.format("|cff%02x%02x%02x%s|r",math.floor(c.r*255+.5),math.floor(c.g*255+.5),math.floor(c.b*255+.5),name) end
 return name
end
-- Bubble and local chat line.
local function say(text,plain,test)
 local cfg=db()
 if text then
  if SparkleExpressionSpeak and cfg.speechBubbles~=false then SparkleExpressionSpeak(text,test and "test" or "mana",6) end
  print("|cff8fd5ffSparkleButt:|r "..text)
 end
end

-- When the client hides ABR's outline value: a themed bubble parented to ABR's outline,
-- so the game shows it exactly when ABR's outline shows.
local function mirror(i,outline)
 if mirrors[i] then return mirrors[i] end
 local h=_G.SparkleButtCompanion; if not h then return end
 local m=CreateFrame("Frame",nil,outline,"BackdropTemplate")
 if m.SetIgnoreParentScale then m:SetIgnoreParentScale(true) end
 m:SetScale(UIParent:GetEffectiveScale())
 m:SetFrameStrata("HIGH"); m:EnableMouse(false); m:SetSize(230,70)
 m:SetPoint("BOTTOM",h,"TOP",0,5+(i-1)*78)
 if SparkleExpressionStyleBubble then SparkleExpressionStyleBubble(m) end
 local font=SPARKLE_BUBBLE_FONT or "Fonts\\FRIZQT__.TTF"
 m.name=m:CreateFontString(nil,"OVERLAY"); m.name:SetFont(font,15,""); m.name:SetPoint("TOP",m,"TOP",0,-15)
 m.line=m:CreateFontString(nil,"OVERLAY"); m.line:SetFont(font,15,""); m.line:SetPoint("BOTTOM",m,"BOTTOM",0,15)
 m.line:SetText("could use a drink!")
 m:Hide(); mirrors[i]=m; return m
end
local function showMirror(i,outline,u,on)
 local m=on and mirror(i,outline) or mirrors[i]; if not m then return end
 if not on then m:Hide(); return end
 if SparkleExpressionTintBubble then SparkleExpressionTintBubble(m) end
 local c=SparkleExpressionTheme and SparkleExpressionTheme()
 if c then m.name:SetTextColor(unpack(c[3])); m.line:SetTextColor(unpack(c[3])) end
 pcall(m.name.SetText,m.name,UnitName(u)) -- the client can display names Lua cannot read
 m:Show()
end

-- Is ABR's blue outline lit? The outline is the only input.
local function outlineLit(o)
 local a=read(o.GetAlpha,o); if a~=nil then return a>.01,"outline" end
 a=read(o.GetEffectiveAlpha,o); if a~=nil then return a>.01,"outline" end
 return nil,"hidden by client"
end

local function scan()
 local cfg=db()
 -- Water alerts are commentary: Sparkle Commentary OFF silences them (snack lines are not affected).
 local talk=not SparkleCommentaryIsEnabled or SparkleCommentaryIsEnabled()
 local off=cfg.enabled==false or cfg.manaAlerts==false or cfg.speechBubbles==false or not abrMana() or not talk
 local busy=read(InCombatLockdown)~=false or read(UnitIsDeadOrGhost,"player") or read(IsInRaid)
 local pending={}
 for i=1,SLOTS do
  local u=unitFor(i); local o=abrOutline(i); local info="ABR outline not found"
  if o and read(UnitExists,u)~=false then
   -- Bubble rides on ABR's outline, so the game shows it exactly when the outline shows.
   showMirror(i,o,u,not off and not busy)
   local lit,how=outlineLit(o)
   if lit==nil then
    info="ABR outline: "..how.." (bubble follows the outline)"
   else
    local key=read(UnitGUID,u) or u
    local s=states[key] or {clear=0}; states[key]=s
    info="ABR alert "..(lit and "ON" or "off").." (read via "..how..")"
    if lit then
     s.clear=0
     if not s.alerted then pending[#pending+1]={u=u,s=s} end
    elseif s.alerted then
     -- ABR briefly hides the blue outline during red damage flashes; only re-arm after a steady off.
     s.clear=s.clear+TICK; if s.clear>=CLEAR_AFTER then s.alerted=false; s.clear=0 end
    end
   end
  else showMirror(i,o,u,false) end
  slotInfo[i]=u..": "..info
 end
 if off or busy or #pending==0 then return end
 local now=GetTime(); if now-lastAlert<COOLDOWN then return end
 local text,plain
 if #pending>1 then text=GROUP_LINE; plain=GROUP_LINE
 else
  local u=pending[1].u; local n=read(UnitName,u) or "Our friend"; local _,c=read(UnitClass,u)
  local template=manaLines[c or ""] or manaLines.OTHER
  text=string.format(template,colorName(n,c)); plain=string.format(template,n)
 end
 say(text,plain)
 for _,p in ipairs(pending) do p.s.alerted=true end
 lastAlert=now
end

local f=CreateFrame("Frame")
f:SetScript("OnUpdate",function(_,dt) elapsed=elapsed+dt; if elapsed>=TICK then elapsed=0; scan() end end)
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:SetScript("OnEvent",function() states={} end)

function SparkleManaCommand(arg)
 local cfg=SparkleButtDB
 if arg=="on" or arg=="off" then cfg.manaAlerts=arg=="on"; states={}; if arg=="off" and SparkleExpressionClear then SparkleExpressionClear("mana") end
 elseif arg=="test" then say(colorName("Our priest","PRIEST").." looks tired. Shall we rest?","",true); return
 elseif arg=="test group" then say(GROUP_LINE,"",true); return
  elseif arg=="status" then
  if not (_G.ABR and _G.ABR.ready) then print("SparkleButt mana: ABR is not loaded; mana alerts come from ABR's party outline.") end
  if not abrMana() then print("SparkleButt mana: ABR low-mana outline is OFF (/abr mana).") end
  for i=1,SLOTS do print("  P"..i.." "..(slotInfo[i] or "not scanned yet")) end
 else print("/sb mana on | off | test | test group | status   (threshold: /abr mana)") end
 print("SparkleButt mana: "..(cfg.manaAlerts==false and "OFF" or "ON").."; source: ABR low-mana outline")
end
