local A=ABR
local saved={}
local lastError
local function settings()
 if type(ABRDB.minimapAuto)~='table' then ABRDB.minimapAuto={combat=true,target=true} end
 return ABRDB.minimapAuto
end
-- With a target selected, the minimap moves down under ABR's target frames instead of hiding.
local moved,original=false,nil
local applying=false
local function targetBottom()
 local bottom=0
 for _,d in pairs(ABRDB.elements or {}) do
  if type(d)=='table' and (d.group=='target' or d.group=='targettarget') and d.visible~=false and type(d.y)=='number' and type(d.h)=='number' then bottom=math.max(bottom,d.y+d.h) end
 end
 return bottom
end
local function moveCluster(on)
 local c=MinimapCluster;if not c then return end
 if A.combat() and c.IsProtected and A.safe(c.IsProtected,c)~=false then return end -- retried after combat
 if on then
  if not moved then original={};for i=1,c:GetNumPoints() do original[i]={c:GetPoint(i)} end end
  -- Align the visible map (not the cluster's border/zone-text area) just under the
  -- target frames and fully on screen, plus the player's saved nudge.
  local ui=UIParent:GetEffectiveScale();local ce=c:GetEffectiveScale();local s=ce/ui
  local gapTop,gapRight=0,0
  local m=Minimap
  if m and m.GetTop and c:GetTop() and m:GetTop() then
   local me=m:GetEffectiveScale()
   gapTop=(c:GetTop()*ce-m:GetTop()*me)/ui
   gapRight=(c:GetRight()*ce-m:GetRight()*me)/ui
  end
  local d=settings()
  local x=(gapRight-4+(tonumber(d.nudgeX) or 0))/s
  local y=(targetBottom()*A.scaleY()+4-gapTop-(tonumber(d.nudgeY) or 0))/s
  applying=true
  local ok,err=pcall(function() c:ClearAllPoints();c:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',x,-y) end)
  applying=false
  if ok then moved=true else lastError=tostring(err) end
 elseif moved and original then
  applying=true
  local ok,err=pcall(function() c:ClearAllPoints();for _,pt in ipairs(original) do c:SetPoint(unpack(pt)) end end)
  applying=false
  if ok then moved=false;original=nil else lastError=tostring(err) end
 end
end
function A.updateMinimap()
 if not A.ready then return end
 local d=settings()
 local target=A.safe(UnitExists,'target')
 local hide=not A.edit and d.combat and A.combat()
 moveCluster(not A.edit and not hide and d.target and A.public(target) and target==true)
 local frames={Minimap,MinimapCluster,GameTimeFrame,AddonCompartmentFrame}
 local function locked(f) return A.combat() and f.IsProtected and A.safe(f.IsProtected,f)~=false end
 local function change(f,show)
  local ok,err=pcall(show and f.Show or f.Hide,f)
  if not ok then lastError=tostring(err) end
  return ok
 end
 if hide then
  for _,f in pairs(frames) do
   if f and f.IsShown and not locked(f) and A.safe(f.IsShown,f)==true then
    if change(f,false) then saved[f]=true end
   end
  end
 else
  for f in pairs(saved) do
   if not locked(f) and (A.safe(f.IsShown,f)==true or change(f,true)) then saved[f]=nil end
  end
 end
end
local panel
function A.minimapCommand(msg)
 local d=settings()
 if msg=='minimap off' then d.combat=false;d.target=false;A.updateMinimap();A.say('Automatic minimap hiding and moving OFF');return end
 if msg=='minimap on' then d.combat=true;d.target=true;A.updateMinimap();A.say('Minimap: hidden in combat, moved down with a target');return end
 if msg=='minimap probe' then A.say('Minimap error: '..tostring(lastError or 'none')..'; combat='..tostring(d.combat)..'; target='..tostring(d.target));return end
 if not panel then
  panel=CreateFrame('Frame',nil,UIParent,'BackdropTemplate');panel:SetSize(390,190);panel:SetPoint('CENTER',UIParent,'CENTER',320,0);panel:SetFrameStrata('DIALOG');panel:EnableMouse(true)
  panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});panel:SetBackdropColor(.1,.11,.14,.98)
  local title=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('TOPLEFT',12,-12);title:SetText('ABR / Minimap visibility')
  local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton');close:SetPoint('TOPRIGHT')
  for i,key in ipairs({'combat','target'}) do
   local b=CreateFrame('CheckButton',nil,panel,'UICheckButtonTemplate');b:SetPoint('TOPLEFT',12,-32-(i-1)*32);b:SetSize(26,26)
   local l=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');l:SetPoint('LEFT',b,'RIGHT',4,0);l:SetText(key=='combat' and 'Hide during combat' or 'Move down while a target is selected')
   b:SetScript('OnClick',function(self) settings()[key]=not not self:GetChecked();A.updateMinimap() end);panel[key]=b
  end
  -- Fine-tune where the minimap goes with a target (pixels; + is up / right).
  for i,key in ipairs({'nudgeY','nudgeX'}) do
   local l=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');l:SetPoint('TOPLEFT',16,-104-(i-1)*30);l:SetText(key=='nudgeY' and 'With target: move up (+) / down (-)' or 'With target: move right (+) / left (-)')
   local b=CreateFrame('EditBox',nil,panel,'InputBoxTemplate');b:SetSize(50,22);b:SetPoint('TOPRIGHT',-16,-99-(i-1)*30);b:SetAutoFocus(false)
   local function commit(self) local n=tonumber(self:GetText());settings()[key]=n and math.max(-500,math.min(500,n)) or 0;self:SetText(tostring(settings()[key]));A.updateMinimap() end
   b:SetScript('OnEnterPressed',function(self) commit(self);self:ClearFocus() end)
   b:SetScript('OnEditFocusLost',commit)
   b:SetScript('OnEscapePressed',function(self) self:SetText(tostring(settings()[key] or 0));self:ClearFocus() end)
   -- 1 pixel per press. Holding repeats, and holding longer counts faster.
   local function step(n) local d=settings();d[key]=math.max(-500,math.min(500,(tonumber(d[key]) or 0)+n));b:SetText(tostring(d[key]));A.updateMinimap() end
   local hold
   local holder=CreateFrame('Frame',nil,panel)
   holder:SetScript('OnUpdate',function(_,dt)
    if not hold then return end
    if not hold.down() then hold=nil;return end
    hold.t=hold.t+dt
    if hold.t>=hold.next then
     hold.count=hold.count+1
     local inc=hold.count<15 and 1 or hold.count<40 and 2 or hold.count<80 and 5 or 10
     step(inc*hold.dir)
     hold.next=hold.t+math.max(.02,.08-hold.count*.002)
    end
   end)
   local function press(dir,down)
    step(dir)
    if down then hold={dir=dir,down=down,t=0,next=.35,count=0} end
   end
   local function keyHeld(k) return function() return type(IsKeyDown)=='function' and IsKeyDown(k) end end
   local lastArrow,repeats=0,0
   b:SetScript('OnArrowPressed',function(self,k)
    local dir=(k=='UP' or (key=='nudgeX' and k=='RIGHT')) and 1 or (k=='DOWN' or (key=='nudgeX' and k=='LEFT')) and -1 or nil
    if not dir then return end
    if type(IsKeyDown)=='function' then
     if hold and hold.dir==dir then return end -- key repeat while our own hold is running
     press(dir,keyHeld(k))
    else
     -- No key-state API: use the keyboard's own repeat and speed up as it continues.
     local now=GetTime();repeats=(now-lastArrow<.2) and repeats+1 or 0;lastArrow=now
     step(dir*(repeats<15 and 1 or repeats<40 and 2 or repeats<80 and 5 or 10))
    end
   end)
   b:SetScript('OnChar',function(self,c)
    if c=='+' or c=='=' then step(1);b:SetText(tostring(settings()[key])) elseif c=='-' or c=='_' then step(-1);b:SetText(tostring(settings()[key])) end
   end)
   -- - / + buttons: 1 pixel per click; hold to repeat, faster the longer you hold.
   for jj,dir in ipairs({-1,1}) do
    local sb=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate');sb:SetSize(22,22)
    sb:SetPoint('RIGHT',b,'LEFT',jj==1 and -32 or -6,0);sb:SetText(dir<0 and '-' or '+')
    sb:SetScript('OnMouseDown',function() press(dir,function() return IsMouseButtonDown('LeftButton') end) end)
   end
   panel[key]=b
  end
  panel:Hide()
 end
 panel.combat:SetChecked(d.combat);panel.target:SetChecked(d.target)
 panel.nudgeY:SetText(tostring(d.nudgeY or 0));panel.nudgeX:SetText(tostring(d.nudgeX or 0))
 panel:SetShown(not panel:IsShown())
end
local e=CreateFrame('Frame');for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED'}) do e:RegisterEvent(event) end
e:SetScript('OnEvent',A.updateMinimap)
-- Reconcile only on state changes; no competing opacity polling.
local hooked=false
local function installHooks()
 if hooked or not Minimap then return end
 hooked=true
 if EditModeManagerFrame and EditModeManagerFrame.UpdateLayoutInfo then
  hooksecurefunc(EditModeManagerFrame,'UpdateLayoutInfo',function() if moved then moved=false;original=nil;C_Timer.After(0,A.updateMinimap) end end)
 end
 -- Blizzard can put the minimap cluster back at any time; while moved, move it down again
 -- (its new spot becomes the one restored when the target clears).
 if MinimapCluster then
  hooksecurefunc(MinimapCluster,'SetPoint',function()
   if moved and not applying then moved=false;original=nil;C_Timer.After(0,A.updateMinimap) end
  end)
 end
 for _,f in pairs({Minimap,MinimapCluster}) do
  if f and f.HookScript then f:HookScript('OnShow',function(self)
   if not A.ready or A.edit then return end
   local d=settings()
   if d.combat and A.combat() then
    if not (A.combat() and self.IsProtected and A.safe(self.IsProtected,self)~=false) then
     local ok,err=pcall(self.Hide,self);if ok then saved[self]=true else lastError=tostring(err) end
    end
   end
  end) end
 end
end
e:SetScript('OnEvent',function() installHooks();A.updateMinimap() end)
