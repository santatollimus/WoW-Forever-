-- SparkleButt visual expressions. No navigation or external addon writes.
local MEDIA="Interface\\AddOns\\SparkleButt\\Media\\"
local themes={
 crimson={{.24,.067,.098},{.94,.41,.26},{1,.91,.81}},
 emerald={{.063,.176,.118},{.45,.78,.40},{.91,1,.87}},
 azure={{.063,.137,.247},{.38,.75,1},{.89,.96,1}},
 dark={{.141,.125,.122},{.84,.54,.30},{.96,.90,.84}},
 bronze={{.22,.15,.086},{.85,.71,.42},{1,.94,.82}},
 sprite={{.208,.125,.212},{.89,.61,.78},{1,.94,.98}},
}
local bubble, effect, glow, particles
-- ABR Actions.lua: native loot particle model and smooth pulse.
local LOOT_MODEL_ID=165434
local lootModel, lootLoaded, lootFailed
local function resetLoot()
 lootLoaded=false; lootFailed=false
 if lootModel and lootModel.ClearModel then pcall(lootModel.ClearModel,lootModel) end
end
local expires, source, priority=0,nil,0
local rare, pulse, testUntil, phase= false,0,0,0
local priorities={snack=3,rare=2,mana=2,commentary=1,test=4}
local function db() return SparkleButtDB or {} end
local function holder() return _G.SparkleButtCompanion end
local function now() return GetTime() end
local function theme() return themes[db().appearance] or themes.emerald end
-- Read-only access for other SparkleButt modules that draw themed bubbles.
function SparkleExpressionTheme() return theme() end
-- Native WoW chat-bubble look: rounded silver frame, dark fill and tail,
-- lightly tinted toward the current SparkleButt theme.
SPARKLE_BUBBLE_FONT=SPARKLE_BUBBLE_FONT or "Fonts\\FRIZQT__.TTF"
local BUBBLE_EDGE=16
function SparkleExpressionStyleBubble(f)
 f:SetBackdrop({bgFile="Interface\\Tooltips\\ChatBubble-Background",edgeFile="Interface\\Tooltips\\ChatBubble-Backdrop",tile=true,tileSize=BUBBLE_EDGE,edgeSize=BUBBLE_EDGE,insets={left=BUBBLE_EDGE,right=BUBBLE_EDGE,top=BUBBLE_EDGE,bottom=BUBBLE_EDGE}})
 f.tail=f:CreateTexture(nil,"ARTWORK")
 f.tail:SetTexture("Interface\\Tooltips\\ChatBubble-Tail"); f.tail:SetSize(BUBBLE_EDGE,BUBBLE_EDGE)
 f.tail:SetPoint("TOP",f,"BOTTOM",0,3)
end
function SparkleExpressionTintBubble(f)
 local a=theme()[2]; local r,g,b=.7+.3*a[1],.7+.3*a[2],.7+.3*a[3]
 f:SetBackdropColor(r,g,b,1); f:SetBackdropBorderColor(r,g,b,1)
 if f.tail then f.tail:SetVertexColor(r,g,b,1) end
end
local function buildBubble()
 if bubble then return bubble end
 local h=holder(); if not h then return end
 bubble=CreateFrame("Frame",nil,h,"BackdropTemplate")
 bubble:SetFrameStrata("HIGH"); bubble:SetFrameLevel(h:GetFrameLevel()+20)
 bubble:EnableMouse(false); bubble:SetClampedToScreen(true)
 bubble:SetPoint("BOTTOM",h,"TOP",0,5)
 SparkleExpressionStyleBubble(bubble)
 bubble.text=bubble:CreateFontString(nil,"OVERLAY")
 bubble.text:SetPoint("TOP",bubble,"TOP",0,-13); bubble.text:SetJustifyH("CENTER"); bubble.text:SetWordWrap(true)
 bubble:Hide(); return bubble
end
function SparkleExpressionClear(kind)
 if not kind or source==kind then
  if bubble then bubble:Hide() end
  expires=0; source=nil; priority=0
 end
end
function SparkleExpressionSpeak(text,kind,duration)
 if db().speechBubbles==false or db().enabled==false then return false end
 local p=priorities[kind] or 1
 if now()<expires and p<priority then return false end
 local b=buildBubble(); if not b then return false end
 b.text:SetFont(SPARKLE_BUBBLE_FONT,15,"")
 b.text:SetWidth(240); b.text:SetText(text)
 local width=math.max(80,math.min(240,b.text:GetStringWidth()+2))
 b.text:SetWidth(width)
 b:SetSize(width+30,math.max(42,b.text:GetStringHeight()+26))
 source=kind; priority=p; expires=now()+(duration or 4.5)
 b:SetAlpha(1); b:Show(); return true
end
local function buildEffect()
 if effect then return true end
 local h=holder(); if not h then return false end
 effect=CreateFrame("Frame",nil,h)
 effect:SetAllPoints(h); effect:SetFrameLevel(h:GetFrameLevel()+8); effect:EnableMouse(false)
 glow=effect:CreateTexture(nil,"ARTWORK"); glow:SetTexture(MEDIA.."glow.tga")
 glow:SetBlendMode("ADD"); glow:SetVertexColor(1,.73,.25); glow:SetPoint("CENTER")
 particles={}
 for i=1,8 do
  local t=effect:CreateTexture(nil,"OVERLAY"); t:SetTexture(MEDIA.."glow.tga")
  t:SetBlendMode("ADD"); t:SetVertexColor(1,.87,.48); particles[i]=t
 end
 local ok,m=pcall(CreateFrame,"PlayerModel",nil,effect)
 if ok and m then
  lootModel=m; m:SetPoint("CENTER",effect,"CENTER"); m:SetSize(132,132)
  m:SetFrameLevel(effect:GetFrameLevel()+1); m:EnableMouse(false); m:Hide()
 end
 effect:SetScript("OnHide",resetLoot)
 effect:Hide(); return true
end
local rareLines={"Something unusual is nearby!","My scales are tingling. Something rare!","Ooh, something special! Can we investigate?"}
local lastRareLine=0
function SparkleExpressionRare(active,newDetection)
 rare=active==true
 if rare and newDetection then
  local pick=math.random(#rareLines); if pick==lastRareLine then pick=pick%#rareLines+1 end; lastRareLine=pick
  SparkleExpressionSpeak(rareLines[pick],"rare",4.5)
 elseif not rare then SparkleExpressionClear("rare") end
end
local driver=CreateFrame("Frame")
driver:SetScript("OnUpdate",function(_,dt)
 local h=holder(); local settings=db(); local t=now()
 if bubble and bubble:IsShown() then
  if t>=expires or settings.speechBubbles==false or settings.enabled==false or not h or not h:IsVisible() then SparkleExpressionClear()
  else
   SparkleExpressionTintBubble(bubble); bubble.text:SetTextColor(unpack(theme()[3])); bubble:SetAlpha(math.min(1,(expires-t)/.6))
  end
 end
 local want=(rare or t<testUntil) and settings.enabled~=false and h and h:IsVisible()
 if not want and pulse<=0 then return end
 if not buildEffect() then return end
 dt=math.min(dt,.1); pulse=math.max(0,math.min(1,pulse+(want and 3 or -2)*dt)); phase=(phase+dt)%(math.pi*4)
 if pulse<=0 or not h:IsVisible() then effect:Hide(); return end
 effect:Show()
 local z=h.zoomVisualScale or 1
 -- Same native particle model, 80% intensity, .35s smooth pulse and 8% expansion as ABR.
 if lootModel and not lootLoaded and not lootFailed then
  if lootModel.ClearModel then pcall(lootModel.ClearModel,lootModel) end
  local ok,result=pcall(lootModel.SetModel,lootModel,LOOT_MODEL_ID)
  lootLoaded=ok and result~=false; lootFailed=not lootLoaded
 end
 if lootLoaded then
  glow:Hide(); for _,p in ipairs(particles) do p:Hide() end
  local w=(1-math.cos((t/.35)%1*math.pi*2))/2
  lootModel:SetSize(132*z*(1+.08*w),132*z*(1+.08*w))
  lootModel:SetAlpha(.8*pulse); lootModel:Show(); return
 end
 -- Retain the previous texture shimmer if native model loading fails.
 glow:Show(); for _,p in ipairs(particles) do p:Show() end
 local wave=.5+.5*math.sin(phase*5.5)
 glow:SetSize((90+25*wave)*z,(90+25*wave)*z); glow:SetAlpha(pulse*(.12+.20*wave))
 for i,p in ipairs(particles) do
  local a=phase*1.5+i*math.pi/4; local f=.5+.5*math.sin(phase*7+i*2.4)
  p:ClearAllPoints(); p:SetPoint("CENTER",effect,"CENTER",math.cos(a)*36*z,math.sin(a)*29*z)
  p:SetSize((7+11*f)*z,(7+11*f)*z); p:SetAlpha(pulse*(.12+.72*f*f))
 end
end)
function SparkleExpressionCommand(arg)
 arg=arg or ""
 if arg=="on" or arg=="off" then
  SparkleButtDB.speechBubbles=arg=="on"; if arg=="off" then SparkleExpressionClear() end
  print("SparkleButt speech bubbles: "..arg)
 elseif arg=="test" then SparkleExpressionSpeak("A little snack would be lovely, you know.","test",5)
 elseif arg=="radar" then testUntil=now()+8; SparkleExpressionSpeak("Something unusual is nearby!","test",4.5)
 else print("/sb bubble on | off | test | radar (simulated shimmer)") end
end
