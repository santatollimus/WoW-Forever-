-- Murphy's Character Sheet 0.0.14: equipped gear and character stats in one window, themed like
-- Murphy's Bags/Bank (Alliance gold / Horde green). Each item stat is one coloured number
-- (the colour says which stat); special effects stay in the hover tooltip.
-- "Copy for Murphy" puts everything in a pre-selected text box: press Ctrl+C.
local function safe(v) if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return nil end return v end
local function pass(ok,...) if ok then return ... end end
local function call(fn,...) if type(fn)~="function" then return end return pass(pcall(fn,...)) end
local function num(v) v=safe(v) return type(v)=="number" and v or nil end
local function big(v) v=num(v) if not v then return "--" end v=math.floor(v+.5) return BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v) end

-- Stat colours (also used in the legend). Order is the order numbers are shown in a row.
local KINDS={
 {key="str",label="Str",hex="ff8a8a"},{key="agi",label="Agi",hex="f2e27a"},{key="sta",label="Sta",hex="ffb07a"},
 {key="int",label="Int",hex="8fc3ff"},{key="spi",label="Spi",hex="9ff0e0"},{key="heal",label="Healing",hex="7dff8a"},
 {key="arm",label="Armor",hex="d0d0d0"},{key="oth",label="Other",hex="e0b3ff"},
}
local HEX={} for _,k in ipairs(KINDS) do HEX[k.key]=k.hex end
local function kindOf(stat)
 if stat:find("STRENGTH") then return "str" elseif stat:find("AGILITY") then return "agi"
 elseif stat:find("STAMINA") then return "sta" elseif stat:find("INTELLECT") then return "int"
 elseif stat:find("SPIRIT") then return "spi" elseif stat:find("HEAL") then return "heal"
 elseif stat=="RESISTANCE0_NAME" or stat:find("ARMOR") then return "arm" end
 return "oth"
end
local NAMES={str="Str",agi="Agi",sta="Sta",int="Int",spi="Spi",heal="healing",arm="Armor",oth="other"}
-- Totals per kind for one item link: {str=5,int=8,...}
local function itemStats(link)
 local stats=(C_Item and C_Item.GetItemStats and call(C_Item.GetItemStats,link)) or (GetItemStats and call(GetItemStats,link))
 local out={}
 if type(stats)~="table" then return out end
 for stat,value in pairs(stats) do
  local v=num(value)
  if type(stat)=="string" and v and v~=0 then local k=kindOf(stat) out[k]=(out[k] or 0)+v end
 end
 return out
end
local function coloured(stats)
 local parts={}
 for _,k in ipairs(KINDS) do local v=stats[k.key] if v then parts[#parts+1]="|cff"..k.hex..(v>0 and "+" or "")..math.floor(v+.5).."|r" end end
 return table.concat(parts,"  ")
end
local function plain(stats)
 local parts={}
 for _,k in ipairs(KINDS) do local v=stats[k.key] if v then parts[#parts+1]=(v>0 and "+" or "")..math.floor(v+.5).." "..NAMES[k.key] end end
 return table.concat(parts," ")
end

local SLOTS={
 {1,"Head"},{2,"Neck"},{3,"Shoulder"},{15,"Back"},{5,"Chest"},{4,"Shirt"},{19,"Tabard"},{9,"Wrist"},
 {10,"Hands"},{6,"Waist"},{7,"Legs"},{8,"Feet"},{11,"Ring 1"},{12,"Ring 2"},{13,"Trinket 1"},{14,"Trinket 2"},
 {16,"Main hand"},{17,"Off hand"},{18,"Ranged"},
}
local ROWH=22

local f=CreateFrame("Frame","MurphysCharacterFrame",UIParent,"BackdropTemplate")
f:SetSize(1010,600); f:SetPoint("CENTER",UIParent,"CENTER",0,40); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true)
f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:Hide()
f:SetScript("OnDragStart",function() if not InCombatLockdown() then f:StartMoving() end end)
f:SetScript("OnDragStop",f.StopMovingOrSizing)
f:SetBackdrop({bgFile="Interface\\ChatFrame\\ChatFrameBackground",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
if UISpecialFrames then tinsert(UISpecialFrames,"MurphysCharacterFrame") end
local function text(parent,x,y,w,h,t,style,align) local s=parent:CreateFontString(nil,"OVERLAY",style or "GameFontHighlightSmall") s:SetPoint("TOPLEFT",x,y) s:SetSize(w,h) s:SetJustifyH(align or "LEFT") s:SetWordWrap(false) s:SetText(t or "") return s end
-- No name stamp: the window just leads with your character.
local who=text(f,16,-22,700,24,"","GameFontNormalLarge")
local title=who -- themed colour goes on this line
local close=CreateFrame("Button",nil,f,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-3,-3)
local summary=text(f,16,-92,860,18,"","GameFontNormal")
-- Legend: the colour of every stat, written out once.
local legendParts={} for _,k in ipairs(KINDS) do legendParts[#legendParts+1]="|cff"..k.hex..k.label.."|r" end
-- (the stat column headers double as the colour legend)

local gearPane=CreateFrame("Frame",nil,f); gearPane:SetPoint("TOPLEFT",14,-134); gearPane:SetSize(744,(#SLOTS+1)*ROWH)
local statsPane=CreateFrame("Frame",nil,f); statsPane:SetPoint("TOPLEFT",776,-134); statsPane:SetSize(216,400)
-- One column per stat, like a spreadsheet: the header is the stat in its colour.
local COLX,COLW=400,43
local head={{"Slot",0,80},{"Item",84,270},{"iLvl",356,36}}
for _,h in ipairs(head) do text(gearPane,h[2],0,h[3],ROWH,h[1],"GameFontNormal",h[1]=="iLvl" and "RIGHT" or "LEFT") end
for c,k in ipairs(KINDS) do text(gearPane,COLX+(c-1)*COLW,0,COLW,ROWH,"|cff"..k.hex..(k.key=="heal" and "Heal" or k.label).."|r",nil,"RIGHT") end
local rows={}
for i,s in ipairs(SLOTS) do
 local r=CreateFrame("Button",nil,gearPane); r:SetPoint("TOPLEFT",0,-i*ROWH); r:SetSize(744,ROWH)
 r.bg=r:CreateTexture(nil,"BACKGROUND"); r.bg:SetAllPoints()
 r.slotText=text(r,4,0,76,ROWH,s[2]); r.slotText:SetTextColor(.75,.70,.6)
 r.item=text(r,84,0,270,ROWH,"","GameFontHighlight")
 r.ilvl=text(r,356,0,36,ROWH,"",nil,"RIGHT")
 r.cols={} for c in ipairs(KINDS) do r.cols[c]=text(r,COLX+(c-1)*COLW,0,COLW,ROWH,"",nil,"RIGHT") end
 r.slot=s[1]; r.label=s[2]
 r:SetScript("OnEnter",function(self) if self.link then if not pcall(GameTooltip.SetOwner,GameTooltip,self,"ANCHOR_CURSOR_RIGHT",16,0) then GameTooltip:SetOwner(self,"ANCHOR_CURSOR") end GameTooltip:SetInventoryItem("player",self.slot) GameTooltip:Show() end end)
 r:SetScript("OnLeave",function() GameTooltip:Hide() end)
 r:SetScript("OnClick",function(self) if self.link and MurphysTryDressUp(self.link) then return end if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and MurphysInsertLink then MurphysInsertLink(self.link) end end)
 rows[i]=r
end
-- Stats pane: section headers and name/value lines.
local statLines={}
local function statLine(y,label,hex)
 local l=text(statsPane,6,y,130,18,hex and ("|cff"..hex..label.."|r") or label)
 local v=text(statsPane,120,y,90,18,"","GameFontHighlight","RIGHT")
 return v
end
local function section(y,label) local t=text(statsPane,0,y,216,18,label,"GameFontNormal") return t end
local y=0
section(y,"General"); y=y-20
statLines.health=statLine(y,"Health"); y=y-18
statLines.mana=statLine(y,"Mana"); y=y-26
section(y,"Primary"); y=y-20
statLines.str=statLine(y,"Strength",HEX.str); y=y-18
statLines.agi=statLine(y,"Agility",HEX.agi); y=y-18
statLines.sta=statLine(y,"Stamina",HEX.sta); y=y-18
statLines.int=statLine(y,"Intellect",HEX.int); y=y-18
statLines.spi=statLine(y,"Spirit",HEX.spi); y=y-26
section(y,"Healing"); y=y-20
statLines.heal=statLine(y,"Bonus healing",HEX.heal); y=y-18
statLines.regen=statLine(y,"Mana regen (5s)"); y=y-18
statLines.crit=statLine(y,"Spell crit"); y=y-26
section(y,"Weapon"); y=y-20
statLines.weapon=statLine(y,"Main hand"); y=y-18
statLines.ap=statLine(y,"Attack power"); y=y-18
statLines.armor=statLine(y,"Armor",HEX.arm)

-- Wardrobe scene: your character model in place of the stats panel (drag to turn, wheel to zoom).
local model=CreateFrame("PlayerModel",nil,f); model:SetPoint("TOPLEFT",776,-134); model:SetSize(216,400); model:Hide()
model.bg=model:CreateTexture(nil,"BACKGROUND"); model.bg:SetAllPoints(); model.bg:SetColorTexture(0,0,0,.35)
model.facing=0; model.zoom=0
model:EnableMouse(true); model:EnableMouseWheel(true)
model:SetScript("OnMouseDown",function(self) self.dragX=GetCursorPosition() end)
model:SetScript("OnMouseUp",function(self) self.dragX=nil end)
model:SetScript("OnUpdate",function(self)
 if self.dragX then local x=GetCursorPosition(); self.facing=self.facing+(x-self.dragX)*.02; self.dragX=x; pcall(self.SetFacing,self,self.facing) end
end)
model:SetScript("OnMouseWheel",function(self,d) self.zoom=math.max(0,math.min(.9,self.zoom+d*.1)); pcall(self.SetPortraitZoom,self,self.zoom) end)
local function rightPane() MurphysMarketDB=MurphysMarketDB or {}; return MurphysMarketDB.characterPane=="model" and "model" or "stats" end
local view="all"
local snapshot={}
local function applyTheme()
 local th=MurphysWindowColors and MurphysWindowColors() or {bg={.075,.065,.05,.98},border={.65,.49,.24,1},color={1,.82,0},row={.17,.14,.10}}
 f:SetBackdropColor(unpack(th.bg)); f:SetBackdropBorderColor(unpack(th.border)); title:SetTextColor(unpack(th.color))
 for i,r in ipairs(rows) do local c=th.row; r.bg:SetColorTexture(c[1],c[2],c[3],i%2==0 and .55 or .25) end
end
local function readStats()
 local s={}
 s.health=big(call(UnitHealthMax,"player")); s.mana=big(call(UnitPowerMax,"player",0))
 for i,k in ipairs({"str","agi","sta","int","spi"}) do local _,eff=call(UnitStat,"player",i) s[k]=big(eff) end
 local heal=num(call(GetSpellBonusHealing)); s.heal=heal and ("+"..big(heal)) or "--"
 local base,casting=call(GetManaRegen); casting=num(casting); s.regen=casting and big(casting*5) or "--"
 local crit=num(call(GetSpellCritChance,2)); s.crit=crit and string.format("%.1f%%",crit) or "--"
 local lo,hi=call(UnitDamage,"player"); lo,hi=num(lo),num(hi); s.weapon=(lo and hi) and (math.floor(lo).." - "..math.floor(hi)) or "--"
 local apBase,apPos,apNeg=call(UnitAttackPower,"player"); apBase=num(apBase); s.ap=apBase and big(apBase+(num(apPos) or 0)+(num(apNeg) or 0)) or "--"
 local _,armor=call(UnitArmor,"player"); s.armor=big(armor)
 return s
end
local function refresh()
 if not f:IsShown() then return end
 applyTheme()
 -- Full name with your title, exactly as the game's own character sheet shows it.
 local name=safe(call(UnitPVPName,"player")) or safe(UnitName("player")) or "?"
 if name=="" then name=safe(UnitName("player")) or "?" end
 local level=safe(UnitLevel("player")) or "?"
 local race=safe(UnitRace("player")) or ""
 local class=safe(UnitClass("player")) or ""
 who:SetText(name.."  |  Level "..level.." "..race.." "..class)
 snapshot={who=name.." - Level "..level.." "..race.." "..class,gear={}}
 local filled,total=0,0
 for _,r in ipairs(rows) do
  local link=safe(call(GetInventoryItemLink,"player",r.slot))
  r.link=link
  if r.slot~=4 and r.slot~=19 then total=total+1 end
  if link then
   if r.slot~=4 and r.slot~=19 then filled=filled+1 end
   local nameText,_,quality,ilvl=call(GetItemInfo,link)
   nameText=safe(nameText) or link:match("%[(.-)%]") or "?"
   local detailed=C_Item and C_Item.GetDetailedItemLevelInfo and num(call(C_Item.GetDetailedItemLevelInfo,link))
   ilvl=detailed or num(ilvl)
   -- Rarity colour: from the quality table, the quality API, or the link's own colour code.
   quality=num(quality) or (C_Item and C_Item.GetItemQualityByID and num(call(C_Item.GetItemQualityByID,link)))
   local prefix
   local qc=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
   if qc and type(qc.hex)=="string" then prefix=qc.hex end
   if not prefix and quality then
    local _,_,_,hex=call((C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor,quality)
    if type(hex)=="string" and hex~="" then prefix="|c"..hex end
   end
   if not prefix then prefix=link:match("^(|c%x%x%x%x%x%x%x%x)") or link:match("^(|cn[^:]+:)") end
   r.item:SetText(prefix and (prefix..nameText.."|r") or nameText)
   r.ilvl:SetText(ilvl and tostring(ilvl) or "")
   local st=itemStats(link)
   for c,k in ipairs(KINDS) do local v=st[k.key] r.cols[c]:SetText(v and ("|cff"..k.hex..(v>0 and "+" or "")..math.floor(v+.5).."|r") or "") end
   snapshot.gear[#snapshot.gear+1]={r.label,nameText,ilvl,plain(st)}
  else
   r.item:SetText("|cff6c6250(empty)|r"); r.ilvl:SetText(""); for c in ipairs(r.cols) do r.cols[c]:SetText("") end
   snapshot.gear[#snapshot.gear+1]={r.label}
  end
 end
 local _,avg=call(GetAverageItemLevel); avg=num(avg)
 summary:SetText((avg and ("Average item level "..string.format("%.0f",avg).."   |   ") or "")..filled.." of "..total.." slots filled")
 snapshot.avg=avg
 local s=readStats(); snapshot.stats=s
 for k,line in pairs(statLines) do line:SetText(s[k] or "--") end
 gearPane:SetShown(view~="stats")
 local pane=rightPane()
 statsPane:SetShown(view~="gear" and pane=="stats")
 local showModel=view~="gear" and pane=="model"
 if showModel and not model:IsShown() then model:Show(); pcall(model.SetUnit,model,"player"); pcall(model.SetFacing,model,model.facing) elseif not showModel then model:Hide() end
 if f.paneButton then f.paneButton:SetText(pane=="model" and "Stats panel" or "Wardrobe") end
end

-- Copy for Murphy: plain text, pre-selected, Ctrl+C copies it.
local copy=CreateFrame("Frame","MurphysCharacterCopy",f,"BackdropTemplate")
copy:SetSize(600,330); copy:SetPoint("CENTER"); copy:SetFrameStrata("FULLSCREEN_DIALOG"); copy:EnableMouse(true); copy:Hide()
copy:SetBackdrop({bgFile="Interface\\ChatFrame\\ChatFrameBackground",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
copy:SetBackdropColor(.05,.045,.035,.98); copy:SetBackdropBorderColor(.85,.64,.25,1)
text(copy,14,-10,560,20,"Copy for Murphy","GameFontNormal")
text(copy,14,-30,560,16,"Already selected: press Ctrl+C, then paste anywhere.")
local scroll=CreateFrame("ScrollFrame",nil,copy,"UIPanelScrollFrameTemplate"); scroll:SetPoint("TOPLEFT",14,-52); scroll:SetPoint("BOTTOMRIGHT",-32,40)
local edit=CreateFrame("EditBox",nil,scroll); edit:SetMultiLine(true); edit:SetFontObject(ChatFontNormal); edit:SetWidth(540); edit:SetAutoFocus(false)
edit:SetScript("OnEscapePressed",function() copy:Hide() end); scroll:SetScrollChild(edit)
local done=CreateFrame("Button",nil,copy,"UIPanelButtonTemplate"); done:SetSize(90,24); done:SetPoint("BOTTOMRIGHT",-14,10); done:SetText("Close"); done:SetScript("OnClick",function() copy:Hide() end)
local function copyText()
 local t={snapshot.who..(snapshot.avg and string.format(" (avg iLvl %.0f)",snapshot.avg) or ""),"","GEAR"}
 for _,g in ipairs(snapshot.gear or {}) do
  if g[2] then t[#t+1]=g[1]..": "..g[2]..(g[3] and (" ["..g[3].."]") or "")..((g[4] and g[4]~="") and (" - "..g[4]) or "")
  else t[#t+1]=g[1]..": (empty)" end
 end
 local s=snapshot.stats or {}
 t[#t+1]="";t[#t+1]="STATS"
 t[#t+1]="Health "..(s.health or "--").." | Mana "..(s.mana or "--")
 t[#t+1]="Str "..(s.str or "--").." | Agi "..(s.agi or "--").." | Sta "..(s.sta or "--").." | Int "..(s.int or "--").." | Spi "..(s.spi or "--")
 t[#t+1]="Bonus healing "..(s.heal or "--").." | Regen "..(s.regen or "--").."/5s | Spell crit "..(s.crit or "--")
 t[#t+1]="Weapon "..(s.weapon or "--").." | AP "..(s.ap or "--").." | Armor "..(s.armor or "--")
 return table.concat(t,"\n")
end

local function button(x,label,fn) local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate") b:SetPoint("TOPLEFT",x,-60) b:SetSize(label=="Copy for Murphy" and 140 or 110,24) b:SetText(label) b:SetScript("OnClick",fn) return b end
local viewButtons={}
local function setView(v) view=v for k,b in pairs(viewButtons) do if b.LockHighlight then if k==v then b:LockHighlight() else b:UnlockHighlight() end end end refresh() end
viewButtons.all=button(16,"Gear + Stats",function() setView("all") end)
viewButtons.gear=button(132,"Gear",function() setView("gear") end)
viewButtons.stats=button(248,"Stats",function() setView("stats") end)
button(364,"Copy for Murphy",function() refresh() edit:SetText(copyText()) copy:Show() edit:SetFocus() edit:HighlightText() end)
button(510,"Refresh",refresh)
f.paneButton=button(626,"Wardrobe",function() MurphysMarketDB=MurphysMarketDB or {}; MurphysMarketDB.characterPane=rightPane()=="model" and "stats" or "model"; refresh() end)

f:SetScript("OnShow",function() setView(view) end)
local e=CreateFrame("Frame")
for _,ev in ipairs({"PLAYER_EQUIPMENT_CHANGED","UNIT_STATS","UNIT_MAXHEALTH","UNIT_MAXPOWER","GET_ITEM_INFO_RECEIVED","PLAYER_LEVEL_UP"}) do pcall(e.RegisterEvent,e,ev) end
e:SetScript("OnEvent",function(_,ev,unit)
 if not f:IsShown() then return end
 if (ev=="UNIT_STATS" or ev=="UNIT_MAXHEALTH" or ev=="UNIT_MAXPOWER") and unit~="player" then return end
 if ev=="PLAYER_EQUIPMENT_CHANGED" and model:IsShown() then pcall(model.SetUnit,model,"player") end
 if not f.queued and C_Timer and C_Timer.After then f.queued=true C_Timer.After(.2,function() f.queued=false refresh() end) else refresh() end
end)
function MurphysCharacterToggle() if f:IsShown() then f:Hide() else f:Show() end end
SLASH_MURPHYSCHARACTER1="/mchar"; SLASH_MURPHYSCHARACTER2="/mcs"; SlashCmdList.MURPHYSCHARACTER=MurphysCharacterToggle

-- A "Murphy" button on the game's character sheet.
local function addSheetButton()
 if f.sheetButton or not CharacterFrame then return end
 local b=CreateFrame("Button","MurphysCharacterSheetButton",CharacterFrame,"UIPanelButtonTemplate")
 b:SetSize(42,18); b:SetText("MCS"); b:SetPoint("RIGHT",CharacterFrame.CloseButton or CharacterFrame,CharacterFrame.CloseButton and "LEFT" or "TOPRIGHT",-2,CharacterFrame.CloseButton and 0 or -12)
 b:SetFrameStrata("HIGH"); b:SetFrameLevel((CharacterFrame:GetFrameLevel() or 1)+30) -- above the title bar art
 b:SetScript("OnClick",MurphysCharacterToggle)
 b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_TOP") GameTooltip:SetText("Murphy's Character Sheet") GameTooltip:AddLine("All gear and stats in one window, plus Copy for Murphy.",1,1,1,true) GameTooltip:Show() end)
 b:SetScript("OnLeave",function() GameTooltip:Hide() end)
 f.sheetButton=b
end
local l=CreateFrame("Frame"); l:RegisterEvent("PLAYER_LOGIN"); l:RegisterEvent("ADDON_LOADED")
l:SetScript("OnEvent",function() pcall(addSheetButton) end)

-- Window stacking for all of Murphy's windows: the one you open or click comes to the front,
-- so another window's text no longer shows through it (old layering bug).
-- ForeverCraft joins in, so it stacks cleanly with Murphy's windows too.
local stackNames={"MurphysBagsFrame","MurphysBankFrame","MurphysCharacterFrame","MurphysAdvisorFrame","MurphysLootAdvisorFrame","ForeverCraftFrame"}
-- Raising alone was not enough: a window's rows can sit at higher levels than another
-- window's background. So the front window gets its own drawing layer (DIALOG) and the
-- others step back one layer (HIGH), which keeps each window whole.
local function locked(fr) return InCombatLockdown() and fr.IsProtected and fr:IsProtected() end
local lastFront
local function mapUp() return WorldMapFrame and WorldMapFrame:IsShown() end
local function bringFront(fr)
 if not fr or not fr.Raise or locked(fr) then return end
 lastFront=fr
 if mapUp() then return end -- while the world map is open our windows stay under it
 for _,name in ipairs(stackNames) do
  local other=_G[name]
  if other and other~=fr and other.SetFrameStrata and not locked(other) then pcall(other.SetFrameStrata,other,"HIGH") end
 end
 pcall(fr.SetFrameStrata,fr,"DIALOG")
 pcall(fr.Raise,fr)
end
local stacker=CreateFrame("Frame")
stacker:RegisterEvent("PLAYER_LOGIN")
pcall(stacker.RegisterEvent,stacker,"GLOBAL_MOUSE_DOWN")
stacker:SetScript("OnEvent",function(_,event)
 if event=="PLAYER_LOGIN" then
  for _,name in ipairs(stackNames) do local fr=_G[name] if fr and fr.HookScript then fr:HookScript("OnShow",bringFront) end end
  -- World map open: every Murphy window drops under it; map closed: they come back.
  if WorldMapFrame and WorldMapFrame.HookScript then
   WorldMapFrame:HookScript("OnShow",function()
    for _,name in ipairs(stackNames) do local fr=_G[name] if fr and fr.SetFrameStrata and not locked(fr) then pcall(fr.SetFrameStrata,fr,"LOW") end end
   end)
   WorldMapFrame:HookScript("OnHide",function()
    for _,name in ipairs(stackNames) do local fr=_G[name] if fr and fr.SetFrameStrata and not locked(fr) then pcall(fr.SetFrameStrata,fr,"HIGH") end end
    if lastFront and lastFront:IsShown() then bringFront(lastFront) end
   end)
  end
  return
 end
 if mapUp() then return end
 -- A click: raise the topmost of our windows under the cursor.
 local hit
 for _,name in ipairs(stackNames) do
  local fr=_G[name]
  if fr and fr:IsShown() and fr.IsMouseOver and fr:IsMouseOver() and (not hit or (fr:GetFrameLevel() or 0)>(hit:GetFrameLevel() or 0)) then hit=fr end
 end
 if hit then bringFront(hit) end
end)
