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
local temporaryAnchor=false
local madeBig=false -- we switched a mini map to full size; put it back afterwards
local function restoreSize()
 if not madeBig then return end
 madeBig=false
 local w=WorldMapFrame
 -- Wait a frame: the map may be in the middle of closing.
 local function back() if w and w.Minimize and w.IsMaximized and w:IsMaximized() then pcall(w.Minimize,w) end end
 if C_Timer and C_Timer.After then C_Timer.After(0,back) else back() end
end
local session=0
local pending=0
local lastStatus="idle"
local lastError
local function nativeTaxi()
 if TaxiFrame and TaxiFrame:IsVisible() then return TaxiFrame end
 if FlightMapFrame and FlightMapFrame:IsVisible() then return FlightMapFrame end
end
local function readyCanvas(w,c)
 if not w or not w:IsVisible() or not c or not c:IsVisible() then return false end
 local width,height=c:GetWidth(),c:GetHeight()
 return width and height and width>0 and height>0 and c:GetLeft()~=nil and c:GetTop()~=nil
end
local function closeOwnedMap()
 local close=ownsMap; ownsMap=false
 if close and WorldMapFrame and WorldMapFrame:IsShown() then WorldMapFrame:Hide() end
 if temporaryAnchor and WorldMapFrame then WorldMapFrame:ClearAllPoints(); temporaryAnchor=false end
end
local function restoreTaxi()
 if hiddenTaxi then
  hiddenTaxi:SetAlpha(oldAlpha)
  if oldMouse~=nil then hiddenTaxi:EnableMouse(oldMouse) end
  hiddenTaxi=nil
 end
end
local function concealTaxi()
 local t=nativeTaxi()
 if not t or hiddenTaxi or ABRDB.flightWorldNative==true then return end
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
 if not w or not w:IsShown() or not w.GetMapID then lastStatus="world map not shown"; clearWorld(); return end
 local id=w:GetMapID()
 if id~=openedMap then lastStatus="different world map"; clearWorld(); return end
 -- Raw Show() can bypass UIPanel positioning on an unanchored map.
 if ownsMap and w.GetNumPoints and w:GetNumPoints()==0 and UIParent then
  w:SetPoint('CENTER',UIParent,'CENTER'); temporaryAnchor=true
 end
 local canvas=w.GetCanvas and w:GetCanvas() or (w.ScrollContainer and w.ScrollContainer.Child)
 if not readyCanvas(w,canvas) then lastStatus="waiting for map canvas layout"; clearWorld(); return end
 -- Prefer native map-coordinate taxi data; never assume taxi artwork coordinates match world map.
 local list=call(M.GetTaxiNodesForMap,id)
 if not list and C_TaxiMap then list=call(C_TaxiMap.GetTaxiNodesForMap,id) end
 if type(list)~='table' then lastStatus='taxi map data unavailable'; clearWorld(); return end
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
 -- A pin can exist even when the map or the corresponding native button is unusable.
 local usable=0
 local reachable=0
 for i=1,(call(NumTaxiNodes) or 0) do
  if call(TaxiNodeGetType,i)=='REACHABLE' then
   reachable=reachable+1
   local native=_G['TaxiButton'..i]
   if seen[i] and native and native:IsVisible() then usable=usable+1 end
  end
 end
 if reachable>0 and usable==reachable and next(seen) and readyCanvas(w,canvas) and nativeTaxi() then
  lastStatus='custom map ready'; concealTaxi()
 else
  lastStatus='native fallback: '..usable..'/'..reachable..' reachable pins ready'
  restoreTaxi()
 end
 for index,b in pairs(overlay) do if not seen[index] then b:Hide(); if b.abrGlow then b.abrGlow:Hide(); b.abrGlow.abrPulse:Stop() end end end
end
local function safeWorld()
 local ok,err=pcall(worldRefresh)
 if not ok then
  clearWorld(); lastStatus='overlay error'
  if lastError~=tostring(err) then lastError=tostring(err); A.say('World taxi overlay: '..lastError) end
 end
end
local function openWorld()
 if not enabled() or ABRDB.flightWorld==false or not WorldMapFrame then return end
 local id=call(M.GetBestMapForUnit,'player')
 for i=1,8 do local info=id and call(M.GetMapInfo,id); if not info then break end; if info.mapType==2 then openedMap=id; break end; id=info.parentMapID end
 if not openedMap then lastStatus="continent map unavailable"; return end
 if not nativeTaxi() then lastStatus="waiting for native taxi window"; return end
 active=true
 ownsMap=not WorldMapFrame:IsShown()
 lastStatus="opening world map"
 WorldMapFrame:Show()
 -- Showing a managed world map may close the taxi interaction. Never conceal
 -- or continue opening a map after TAXIMAP_CLOSED cancels the session.
 if not active then return end
 -- The flight map needs the full-size world map, even if you usually keep it small.
 local w=WorldMapFrame
 if w.IsMaximized and w.Maximize and not w:IsMaximized() and pcall(w.Maximize,w) then madeBig=true end
 if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(openedMap) end
 if active then safeWorld() end
end
wf:RegisterEvent('TAXIMAP_OPENED'); wf:RegisterEvent('TAXIMAP_CLOSED'); wf:RegisterEvent('PLAYER_ENTERING_WORLD')
local function stopWorld(close)
 session=session+1; pending=0; active=false
 clearWorld()
 restoreSize()
 if close then closeOwnedMap() else
  ownsMap=false
  if temporaryAnchor and WorldMapFrame then WorldMapFrame:ClearAllPoints(); temporaryAnchor=false end
 end
end
local function attemptOpen()
 if not enabled() or ABRDB.flightWorld==false then pending=0; return end
 if not nativeTaxi() then return end
 pending=0
 local ok,err=pcall(openWorld)
 if not ok then
  stopWorld(true); lastStatus='open error'; lastError=tostring(err); A.say('World taxi: '..lastError)
 end
end
wf:SetScript('OnEvent',function(_,event)
 if event=='TAXIMAP_OPENED' then
  stopWorld(true); openedMap=nil; lastError=nil
  if not enabled() or ABRDB.flightWorld==false then lastStatus='disabled'; return end
  -- Let the native taxi event handler finish before opening another UI panel.
  pending=2; lastStatus='waiting for native taxi window'
  local token=session
  if C_Timer and C_Timer.After then C_Timer.After(.15,function()
   if session==token and pending>0 then attemptOpen() end
  end) end
 else
  stopWorld(true); lastStatus=event
 end
end)
local elapsed=0
wf:SetScript('OnUpdate',function(_,dt)
 if pending>0 then
  pending=pending-dt
  if pending<=0 then pending=0; lastStatus='native taxi window did not open'
  elseif pending<1.85 then attemptOpen() end
 end
 if not active then return end
 if not enabled() or ABRDB.flightWorld==false then stopWorld(true); lastStatus='disabled'; return end
 if UnitOnTaxi and UnitOnTaxi('player') then stopWorld(true); return end
 if not nativeTaxi() then stopWorld(true); lastStatus='native taxi interaction closed'; return end
 elapsed=elapsed+dt
 if elapsed>.25 then elapsed=0; safeWorld() end
end)
if WorldMapFrame then
 WorldMapFrame:HookScript('OnHide',function()
  if not active then return end
  -- Only close the native taxi session when the custom map actually took over.
  local tookOver=hiddenTaxi~=nil
  stopWorld(false); lastStatus='world map hidden'
  if tookOver then
   if type(CloseTaxiMap)=='function' then CloseTaxiMap() else local t=nativeTaxi(); if t then t:Hide() end end
  end
 end)
end
local oldCommand=A.flightMapCommand
function A.flightMapCommand(msg)
 if msg=='flightmap world native' then ABRDB.flightWorldNative=not ABRDB.flightWorldNative; if ABRDB.flightWorldNative then restoreTaxi() else safeWorld() end; A.say('Native taxi window: '..(ABRDB.flightWorldNative and 'shown' or 'automatic'))
 elseif msg=='flightmap world off' then ABRDB.flightWorld=false; stopWorld(true); A.say('World taxi overlay OFF')
 elseif msg=='flightmap world on' then ABRDB.flightWorld=true; A.say('World taxi overlay ON; reopen flight master')
 elseif msg=='flightmap world probe' then local count=0; for _,b in pairs(overlay) do if b:IsShown() then count=count+1 end end; A.say('World taxi map='..tostring(openedMap)..' pins='..count..' status='..lastStatus..' native='..tostring(nativeTaxi()~=nil)..' concealed='..tostring(hiddenTaxi~=nil)..' native provider='..tostring(type(M.GetTaxiNodesForMap))..' taxi provider='..tostring(type(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap)))
 else oldCommand(msg) end
end
