-- Native taxi overlays; no changes to taxi click handlers or quest selection.
local A=ABR
local M=C_Map or {}
local report={}
local function call(fn,...)
 if type(fn)~='function' then return end
 local ok,a,b,c=pcall(fn,...)
 if ok and A.public(a) and A.public(b) and A.public(c) then return a,b,c end
end
local function enabled() return not ABRDB or ABRDB.flightMap~=false end
local function norm(s) return type(s)=='string' and s:lower():gsub('[^%w]','') or '' end
local function hide() end
local function safeRefresh()
 report={}
 for i=1,(call(NumTaxiNodes) or 0) do
  report[#report+1]=tostring(i)..': '..tostring(call(TaxiNodeName,i))..' ['..tostring(call(TaxiNodeGetType,i))..']'
 end
end
local open=false
local f=CreateFrame('Frame')
f:RegisterEvent('TAXIMAP_OPENED'); f:RegisterEvent('QUEST_LOG_UPDATE'); f:RegisterEvent('PLAYER_ENTERING_WORLD')
f:SetScript('OnEvent',function(_,event)
 if event=='TAXIMAP_OPENED' then open=true; safeRefresh(); if C_Timer then C_Timer.After(.2,safeRefresh) end
 elseif event=='PLAYER_ENTERING_WORLD' then open=false; hide()
 elseif open then safeRefresh() end
end)
function A.flightMapCommand(msg)
 if msg=='flightmap off' then ABRDB.flightMap=false; A.say('Flight overlay OFF')
 elseif msg=='flightmap on' then ABRDB.flightMap=true; A.say('Flight overlay ON')
 elseif msg=='flightmap probe' then safeRefresh(); for _,line in ipairs(report) do A.say(line) end
 else A.say('Flight map: /abr flightmap on | off | probe') end
end

-- Experimental world-map taxi overlay. Keep native taxi window alive as fallback.
local overlay, active, openedMap = {}, false, nil
local hiddenTaxi, oldAlpha, oldMouse
local ownsMap=false
local function closeOwnedMap()
 local close=ownsMap; ownsMap=false
 if close and WorldMapFrame and WorldMapFrame:IsShown() then WorldMapFrame:Hide() end
end
local function restoreTaxi()
 if hiddenTaxi then
  hiddenTaxi:SetAlpha(oldAlpha)
  if oldMouse~=nil then hiddenTaxi:EnableMouse(oldMouse) end
  hiddenTaxi=nil
 end
end
local function concealTaxi()
 local t=TaxiFrame or FlightMapFrame
 if not t or not t:IsShown() or hiddenTaxi or ABRDB.flightWorldNative==true then return end
 oldAlpha=t:GetAlpha(); oldMouse=t:IsMouseEnabled(); hiddenTaxi=t
 t:SetAlpha(0); t:EnableMouse(false)
end
local wf=CreateFrame('Frame')
local function clearWorld()
 restoreTaxi()
 for _,b in pairs(overlay) do b:Hide(); if b.abrGlow then b.abrGlow:Hide(); b.abrGlow.abrPulse:Stop() end end
end
local function worldRefresh()
 if not active or not enabled() or ABRDB.flightWorld==false then clearWorld(); return end
 local w=WorldMapFrame
 if not w or not w:IsShown() or not w.GetMapID then clearWorld(); return end
 local id=w:GetMapID()
 if id~=openedMap then clearWorld(); return end
 local canvas=w.GetCanvas and w:GetCanvas() or (w.ScrollContainer and w.ScrollContainer.Child)
 if not canvas then clearWorld(); return end
 -- Prefer native map-coordinate taxi data; never assume taxi artwork coordinates match world map.
 local list=call(M.GetTaxiNodesForMap,id)
 if not list and C_TaxiMap then list=call(C_TaxiMap.GetTaxiNodesForMap,id) end
 if type(list)~='table' then clearWorld(); return end
 local seen={}
 local byName={}
 for i=1,(call(NumTaxiNodes) or 0) do
  local name=call(TaxiNodeName,i)
  if name then byName[norm(name)]=i; byName[norm(name:match('^[^,]+'))]=i end
 end
 for _,node in pairs(list) do
  local pos=node.position
  local index=byName[norm(node.name)] or byName[norm(type(node.name)=='string' and node.name:match('^[^,]+'))]
  local x,y
  if pos then if pos.GetXY then x,y=pos:GetXY() else x,y=pos.x,pos.y end end
  if index and type(x)=='number' and type(y)=='number' and x>=0 and x<=1 and y>=0 and y<=1 then
   local b=overlay[index]
   if not b then
    b=CreateFrame('Button',nil,canvas); b:SetSize(5.5,5.5); b:SetFrameStrata('HIGH'); b:SetNormalTexture('Interface\\TaxiFrame\\UI-Taxi-Icon-Green'); overlay[index]=b
    b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText(self.taxiName or 'Flight point'); GameTooltip:Show() end)
    b:SetScript('OnLeave',function() GameTooltip:Hide() end)
    b:SetScript('OnClick',function(self) local native=_G['TaxiButton'..self.taxiIndex]; if native and native:IsShown() and TaxiNodeGetType(self.taxiIndex)=='REACHABLE' then native:Click(); if UnitOnTaxi and UnitOnTaxi("player") then closeOwnedMap() end end end)
   end
   seen[index]=true
   local state=call(TaxiNodeGetType,index)
   local current=state=='CURRENT'
   local icon=current and 'Green' or 'Gray'
   b:SetNormalTexture('Interface\\TaxiFrame\\UI-Taxi-Icon-'..icon)
   local texture=b:GetNormalTexture()
   if texture then
    if texture.SetDesaturated then texture:SetDesaturated(not current) end
    texture:SetVertexColor(1,1,1)
    texture:SetBlendMode(current and 'BLEND' or 'ADD')
   end
   if current or state=='REACHABLE' then
    local m=b.abrGlow
    if not m then
     m=b:CreateTexture(nil,'BACKGROUND'); m:SetTexture('Interface\\AddOns\\ABR\\FlightGlow.tga'); m:SetPoint('CENTER',b,'CENTER'); m:SetSize(18,18); m:SetBlendMode('ADD'); b.abrGlow=m
     local pulse=m:CreateAnimationGroup()
     local up=pulse:CreateAnimation('Alpha'); up:SetFromAlpha(.15); up:SetToAlpha(.65); up:SetDuration(1.1); up:SetOrder(1)
     local down=pulse:CreateAnimation('Alpha'); down:SetFromAlpha(.65); down:SetToAlpha(.15); down:SetDuration(1.1); down:SetOrder(2)
     pulse:SetLooping('REPEAT'); m.abrPulse=pulse
    end
    if current then m:SetVertexColor(.2,1,.15) else m:SetVertexColor(1,.72,.12) end; m:Show(); if not m.abrPulse:IsPlaying() then m.abrPulse:Play() end
   elseif b.abrGlow then b.abrGlow:Hide(); b.abrGlow.abrPulse:Stop() end
   b:SetParent(canvas); b:ClearAllPoints(); b:SetPoint('CENTER',canvas,'TOPLEFT',x*canvas:GetWidth(),-y*canvas:GetHeight()); b.taxiIndex=index; b.taxiName=call(TaxiNodeName,index); b:SetAlpha((current or state=='REACHABLE') and 1 or .45); b:Show()
  end
 end
 if next(seen) then concealTaxi() else restoreTaxi() end
 for index,b in pairs(overlay) do if not seen[index] then b:Hide(); if b.abrGlow then b.abrGlow:Hide(); b.abrGlow.abrPulse:Stop() end end end
end
local function safeWorld() local ok,err=pcall(worldRefresh); if not ok then clearWorld(); A.say('World taxi overlay: '..tostring(err)) end end
local function openWorld()
 if not enabled() or ABRDB.flightWorld==false or not WorldMapFrame then return end
 local id=call(M.GetBestMapForUnit,'player')
 for i=1,8 do local info=id and call(M.GetMapInfo,id); if not info then break end; if info.mapType==2 then openedMap=id; break end; id=info.parentMapID end
 if not openedMap then return end
 active=true
 ownsMap=not WorldMapFrame:IsShown()
 WorldMapFrame:Show(); if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(openedMap) end
 safeWorld()
end
wf:RegisterEvent('TAXIMAP_OPENED'); wf:RegisterEvent('TAXIMAP_CLOSED'); wf:RegisterEvent('PLAYER_ENTERING_WORLD')
wf:SetScript('OnEvent',function(_,event)
 if event=='TAXIMAP_OPENED' then openedMap=nil; local ok,err=pcall(openWorld); if not ok then A.say('World taxi: '..tostring(err)) end; if C_Timer then C_Timer.After(.3,safeWorld) end
 else active=false; clearWorld(); closeOwnedMap() end
end)
local elapsed=0
wf:SetScript('OnUpdate',function(_,dt) if not active then return end; if UnitOnTaxi and UnitOnTaxi('player') then active=false; clearWorld(); closeOwnedMap(); return end; if hiddenTaxi and not hiddenTaxi:IsShown() then active=false; clearWorld(); closeOwnedMap(); return end; elapsed=elapsed+dt; if elapsed>.5 then elapsed=0; safeWorld() end end)
if WorldMapFrame then
 WorldMapFrame:HookScript('OnHide',function()
  if not active then return end
  active=false; ownsMap=false; clearWorld()
  if type(CloseTaxiMap)=='function' then CloseTaxiMap() else local t=TaxiFrame or FlightMapFrame; if t then t:Hide() end end
 end)
end
local oldCommand=A.flightMapCommand
function A.flightMapCommand(msg)
 if msg=='flightmap world native' then ABRDB.flightWorldNative=not ABRDB.flightWorldNative; if ABRDB.flightWorldNative then restoreTaxi() else safeWorld() end; A.say('Native taxi window: '..(ABRDB.flightWorldNative and 'shown' or 'automatic'))
 elseif msg=='flightmap world off' then ABRDB.flightWorld=false; clearWorld(); A.say('World taxi overlay OFF')
 elseif msg=='flightmap world on' then ABRDB.flightWorld=true; A.say('World taxi overlay ON; reopen flight master')
 elseif msg=='flightmap world probe' then local count=0; for _,b in pairs(overlay) do if b:IsShown() then count=count+1 end end; A.say('World taxi map='..tostring(openedMap)..' pins='..count..' native provider='..tostring(type(M.GetTaxiNodesForMap))..' taxi provider='..tostring(type(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap)))
 else oldCommand(msg) end
end
