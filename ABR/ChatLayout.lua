-- Murphy's Chat Log. Keep Blizzard chat, native tabs, filters and embedded views.
-- Only the main dock's layout and chrome are managed; all native chat padding is cleared.
local A=ABR
local defaults={enabled=true,hideIdle=true,x=0,y=0,composerHeight=32,background=.78,menu=true,playerLevels=true}
local settingsPanel,backdrop,menuButton,popup,queued,applying,lastError
local anchors,sizes,insets,hidden,alphas,mouse,topGaps={},{},{},{},{},{},{}
local stripHeight=32
local reloadPadding=false
local unpack=unpack or table.unpack
local function db()
 if type(ABRDB.chatLayout)~='table' then ABRDB.chatLayout={} end
 local d=ABRDB.chatLayout
 if not d.murphy140 then
  if d.enabled==false and d.x==nil and d.y==nil then d.enabled=true end
  d.murphy140=true
 end
 for k,v in pairs(defaults) do if d[k]==nil then d[k]=v end end
 return d
end
local function num(v) return A.public(v) and type(v)=='number' and v==v end
local function limit(v,low,high,fallback)
 v=tonumber(v);if not v or v~=v then v=fallback end
 return math.max(low,math.min(high,v))
end
local function available(f)
 if not f then return false end
 if f.IsForbidden and A.safe(f.IsForbidden,f)==true then return false end
 return true
end
local function main() return _G.ChatFrame1 end
local function frameList()
 local result,seen={},{}
 local function add(f)
  if available(f) and not seen[f] then seen[f]=true;result[#result+1]=f end
 end
 for i=1,NUM_CHAT_WINDOWS or 10 do add(_G['ChatFrame'..i]) end
 for _,name in pairs(CHAT_FRAMES or {}) do if type(name)=='string' then add(_G[name]) end end
 return result
end
local function docked(f) return f==main() or f.isDocked==true or f.isDocked==1 end
local function tabFor(f) local n=f:GetName();return f.Tab or (n and _G[n..'Tab']) end
local function editFor(f) local n=f:GetName();return f.editBox or f.EditBox or (n and _G[n..'EditBox']) end
local function current()
 local f=main();if not available(f) then return end
 local x,y=f:GetLeft(),f:GetBottom()
 if num(x) and num(y) then return x,y end
end
local function remember(f)
 if anchors[f] then return end
 local points={}
 for i=1,f:GetNumPoints() do points[i]={f:GetPoint(i)} end
 if #points==0 then return false end
 anchors[f]=points;return true
end
local function setPoints(f,points)
 if not remember(f) and not anchors[f] then return end
 local same=f:GetNumPoints()==#points
 if same then for i,p in ipairs(points) do
  local a,b,c,d,e=f:GetPoint(i)
  if a~=p[1] or b~=p[2] or c~=p[3] or d~=p[4] or e~=p[5] then same=false;break end
 end end
 if same then return end
 f:ClearAllPoints()
 for _,p in ipairs(points) do f:SetPoint(unpack(p)) end
end
local function ownPoints(f,points)
 local same=f:GetNumPoints()==#points
 if same then for i,p in ipairs(points) do
  local a,b,c,d,e=f:GetPoint(i)
  if a~=p[1] or b~=p[2] or c~=p[3] or d~=p[4] or e~=p[5] then same=false;break end
 end end
 if same then return end
 f:ClearAllPoints();for _,p in ipairs(points) do f:SetPoint(unpack(p)) end
end
local function restorePoints(f)
 local p=anchors[f];if not p then return end
 if available(f) then f:ClearAllPoints();for _,pt in ipairs(p) do f:SetPoint(unpack(pt)) end end
 anchors[f]=nil
end
local function resize(f,w,h)
 if not sizes[f] then sizes[f]={f:GetWidth(),f:GetHeight()} end
 if math.abs(f:GetWidth()-w)>.01 or math.abs(f:GetHeight()-h)>.01 then f:SetSize(w,h) end
end
local function restoreSize(f)
 local s=sizes[f]
 if s and available(f) and num(s[1]) and num(s[2]) then f:SetSize(s[1],s[2]) end
 sizes[f]=nil
end
local function unpad(f)
 if type(f.SetClampRectInsets)~='function' then return end
 if insets[f]==nil then
  local original=false
  if type(f.GetClampRectInsets)=='function' then
   local ok,l,r,t,b=pcall(f.GetClampRectInsets,f)
   if ok and num(l) and num(r) and num(t) and num(b) then original={l,r,t,b} end
  end
  insets[f]=original
 end
 f:SetClampRectInsets(0,0,0,0)
end
local function restoreInset(f)
 local p=insets[f]
 if type(p)=='table' and available(f) then f:SetClampRectInsets(unpack(p))
 elseif p==false then reloadPadding=true end
 insets[f]=nil
end
local function hideRegion(r)
 if not available(r) or not r.IsShown or not r.Hide then return end
 if hidden[r]==nil then hidden[r]=r:IsShown() end
 if r:IsShown() then r:Hide() end
end
local function restoreHidden(r)
 if available(r) and hidden[r]==true then r:Show() end
 hidden[r]=nil
end
local function alpha(f,value)
 if not available(f) or not f.SetAlpha or not f.GetAlpha then return end
 if alphas[f]==nil then alphas[f]=f:GetAlpha() end
 if f:GetAlpha()~=value then f:SetAlpha(value) end
end
local function restoreAlpha(f)
 if available(f) and num(alphas[f]) then f:SetAlpha(alphas[f]) end
 alphas[f]=nil
end
local function mouseOff(f)
 if not available(f) or not f.EnableMouse or not f.IsMouseEnabled then return end
 if mouse[f]==nil then mouse[f]=f:IsMouseEnabled() end
 if f:IsMouseEnabled() then f:EnableMouse(false) end
end
local function restoreMouse(f)
 if available(f) then f:EnableMouse(mouse[f]) end
 mouse[f]=nil
end
local function style(d,on)
 local get=(C_CVar and C_CVar.GetCVar) or GetCVar
 local set=(C_CVar and C_CVar.SetCVar) or SetCVar
 if not get or not set then return end
 local value=get('chatStyle')
 if on then
  if value and value~='classic' then
   if not d.previousStyle then d.previousStyle=value end
   set('chatStyle','classic')
  end
 elseif d.previousStyle then
  if value=='classic' then set('chatStyle',d.previousStyle) end
  d.previousStyle=nil
 end
end
local white='Interface\\Buttons\\WHITE8X8'
local function construct()
 if backdrop then return end
 local b=CreateFrame('Frame','ABRMurphysChatBackdrop',UIParent);backdrop=b
 b:SetFrameStrata('BACKGROUND');b:SetFrameLevel(1);b:EnableMouse(false)
 b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
 b.footer=b:CreateTexture(nil,'BORDER');b.footer:SetPoint('BOTTOMLEFT');b.footer:SetPoint('BOTTOMRIGHT');b.footer:SetColorTexture(.025,.027,.024,1)
 b.top=b:CreateTexture(nil,'ARTWORK');b.top:SetPoint('TOPLEFT');b.top:SetPoint('TOPRIGHT');b.top:SetHeight(1);b.top:SetColorTexture(.61,.54,.40,.9)
 b.right=b:CreateTexture(nil,'ARTWORK');b.right:SetPoint('TOPRIGHT');b.right:SetPoint('BOTTOMRIGHT');b.right:SetWidth(1);b.right:SetColorTexture(.47,.42,.33,.9)
 b:Hide()
 local m=CreateFrame('Button','ABRMurphysChatMenuButton',UIParent,'BackdropTemplate');menuButton=m
 m:SetSize(25,20);m:SetFrameStrata('MEDIUM');m:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1});m:SetBackdropColor(.16,.18,.15,.96);m:SetBackdropBorderColor(.55,.49,.36,1)
 m.label=m:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');m.label:SetPoint('CENTER');m.label:SetText('...')
 m:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP');GameTooltip:SetText("Murphy's Chat Log");GameTooltip:AddLine('Social, channels and chat controls',1,1,1);GameTooltip:Show() end)
 m:SetScript('OnLeave',function() GameTooltip:Hide() end)
 local p=CreateFrame('Frame','ABRMurphysChatMenu',UIParent,'BackdropTemplate');popup=p
 p:SetSize(181,125);p:SetPoint('BOTTOMRIGHT',m,'TOPRIGHT',0,5);p:SetClampedToScreen(true);p:SetFrameStrata('DIALOG');p:EnableMouse(true)
 p:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1});p:SetBackdropColor(.08,.10,.09,.98);p:SetBackdropBorderColor(.55,.49,.36,1)
 local function nativeClick(name,fallback)
  if A.combat() then A.say('Chat controls: leave combat first.');return end
  p:Hide()
  if type(fallback)=='function' then local ok=pcall(fallback);if ok then return end end
  local f=_G[name]
  if available(f) and type(f.Click)=='function' then
   local ok=pcall(f.Click,f,'LeftButton');if ok then return end
  end
  A.say('Native control unavailable. /abr chat lets you restore the original buttons.')
 end
 local rows={
  {'Friends & Social',function() nativeClick('QuickJoinToastButton',_G.ToggleFriendsFrame) end},
  {'Chat Channels',function() nativeClick('ChatFrameChannelButton',_G.ToggleChannelFrame) end},
  {'Chat Menu',function() nativeClick('ChatFrameMenuButton') end},
  {'Chat Layout settings',function() p:Hide();A.chatLayoutCommand('chat') end},
 }
 -- The same actions, for the ABR Toolbox (the '...' button itself is no longer shown).
 A.chatMenuRows=rows
 for i,row in ipairs(rows) do
  local btn=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');btn:SetSize(165,25);btn:SetPoint('TOPLEFT',8,-7-(i-1)*28);btn:SetText(row[1]);btn:SetScript('OnClick',row[2])
 end
 m:SetScript('OnClick',function() if A.combat() then return end;p:SetShown(not p:IsShown()) end)
 if UISpecialFrames then tinsert(UISpecialFrames,'ABRMurphysChatMenu') end
 p:Hide();m:Hide()
end
local skinNames={'Background','TopLeftTexture','BottomLeftTexture','TopRightTexture','BottomRightTexture','LeftTexture','RightTexture','BottomTexture','TopTexture',
 'ButtonFrameBackground','ButtonFrameTopLeftTexture','ButtonFrameBottomLeftTexture','ButtonFrameTopRightTexture','ButtonFrameBottomRightTexture','ButtonFrameLeftTexture','ButtonFrameRightTexture','ButtonFrameBottomTexture','ButtonFrameTopTexture'}
local controls={'QuickJoinToastButton','ChatFrameChannelButton','ChatFrameMenuButton','ChatFrameToggleVoiceDeafenButton','ChatFrameToggleVoiceMuteButton'}
local function paint(d,frames)
 local usedH,usedA,usedM={},{},{}
 local visible,lastTab,lastRight=false,nil,nil
 for _,f in ipairs(frames) do if docked(f) then
  if f:IsShown() then visible=true end
  local name=f:GetName()
  for _,key in ipairs(skinNames) do
   local r=f[key] or (name and _G[name..key])
   if available(r) then hideRegion(r);usedH[r]=true end
  end
  local tab=tabFor(f)
  if available(tab) and tab:IsShown() then
   -- Tabs are left to Blizzard's own fade: forcing them solid fought the fade and made them strobe.
   local r=tab:GetRight();if num(r) and (not lastRight or r>lastRight) then lastTab,lastRight=tab,r end
  end
  if d.menu then
   local b=f.buttonFrame or (name and _G[name..'ButtonFrame'])
   if available(b) then
    alpha(b,0);mouseOff(b);usedA[b]=true;usedM[b]=true
    if b.GetChildren then for _,child in ipairs({b:GetChildren()}) do
     if available(child) and child.EnableMouse then mouseOff(child);usedM[child]=true end
    end end
   end
  end
 end end
 if d.menu then
  for _,name in ipairs(controls) do
   local b=_G[name]
   if available(b) then alpha(b,0);mouseOff(b);usedA[b]=true;usedM[b]=true end
  end
 end
 for r in pairs(hidden) do if not usedH[r] then restoreHidden(r) end end
 for r in pairs(alphas) do if not usedA[r] then restoreAlpha(r) end end
 for r in pairs(mouse) do if not usedM[r] then restoreMouse(r) end end
 backdrop:SetShown(visible)
 backdrop.fill:SetColorTexture(.035,.045,.036,limit(d.background,0,1,.78))
 backdrop.footer:SetHeight(stripHeight)
 if d.menu and visible then
  local f=main();local r=f:GetRight()
  if lastTab and num(r) and lastRight+30<=r then ownPoints(menuButton,{{'LEFT',lastTab,'RIGHT',4,0}})
  else ownPoints(menuButton,{{'BOTTOMRIGHT',f,'TOPRIGHT',0,26}}) end
  menuButton:Hide() -- kept as an invisible anchor for the native chat popups; its menu lives in the Toolbox
 else menuButton:Hide();popup:Hide() end
end
local function restore(d)
 if backdrop then backdrop:Hide();menuButton:Hide();popup:Hide() end
 for f in pairs(anchors) do restorePoints(f) end
 for f in pairs(sizes) do restoreSize(f) end
 for f in pairs(insets) do restoreInset(f) end
 for r in pairs(hidden) do restoreHidden(r) end
 for r in pairs(alphas) do restoreAlpha(r) end
 for r in pairs(mouse) do restoreMouse(r) end
 topGaps={}
 style(d,false)
 if reloadPadding then A.say('Chat: /reload to restore native padding.');reloadPadding=false end
end
local function apply()
 local d=db()
 if not d.enabled then restore(d);return true end
 local f=main();if not available(f) or not num(f:GetLeft()) or not num(f:GetWidth()) or f:GetWidth()<=0 then return false end
 construct()
 local frames=frameList()
 if d.width==nil then d.width=f:GetWidth() end
 if d.height==nil then local fh=f:GetHeight();if not num(fh) or fh<=0 then return false end;d.height=fh end
 local screenW,screenH=UIParent:GetWidth(),UIParent:GetHeight()
 local w=limit(d.width,200,math.max(200,screenW-4),450)
 local h=limit(d.height,135,math.max(135,screenH-40),200)
 local x=limit(d.x,0,math.max(0,screenW-w),0)
 local y=limit(d.y,0,math.max(0,screenH-h-28),0)
 style(d,d.hideIdle)
 stripHeight=limit(d.composerHeight,24,55,32)
 -- Reserve room for the largest native editbox; never cover the scrolling text.
 for _,c in ipairs(frames) do if docked(c) then local e=editFor(c);if available(e) then local eh=e:GetHeight();if num(eh) and eh>0 then stripHeight=math.max(stripHeight,eh+4) end end end end
 h=math.max(h,stripHeight+65)
 local usedPoints,usedSizes,usedInsets={},{},{}
 local oldTop=f:GetTop()
 -- Capture native geometry before moving the main frame, because dock anchors
 -- may automatically resize or translate their dependent windows immediately.
 for _,c in ipairs(frames) do if docked(c) then
  remember(c);if not sizes[c] then sizes[c]={c:GetWidth(),c:GetHeight()} end
 end end
 for _,c in ipairs(frames) do if docked(c) and c~=f and topGaps[c]==nil then
  local ct=c:GetTop()
  local gap=num(ct) and num(oldTop) and math.max(0,oldTop-ct) or 0
  -- Native Combat Log quick filters occupy a header above its message area.
  if c==_G.COMBATLOG or c==_G.ChatFrame2 then
   local filters=_G.CombatLogQuickButtonFrame_Custom or _G.CombatLogQuickButtonFrame
   local fh=filters and filters:GetHeight()
   if num(fh) and fh>0 then gap=math.max(gap,fh) end
  end
  topGaps[c]=math.min(gap,45)
 end end
 -- The screen edge belongs to the footer; the native message frame begins above it.
 -- Remove clamp padding before moving any native anchors (the exact tested macro).
 for _,c in ipairs(frames) do unpad(c);usedInsets[c]=true end
 setPoints(f,{{'BOTTOMLEFT',UIParent,'BOTTOMLEFT',x,y+stripHeight}});usedPoints[f]=true
 resize(f,w,h-stripHeight);usedSizes[f]=true
 for _,c in ipairs(frames) do if docked(c) then
  if c~=f then
   remember(c);if not sizes[c] then sizes[c]={c:GetWidth(),c:GetHeight()} end;usedSizes[c]=true
   setPoints(c,{{'BOTTOMLEFT',f,'BOTTOMLEFT',0,0},{'TOPRIGHT',f,'TOPRIGHT',0,-(topGaps[c] or 0)}});usedPoints[c]=true
  end
  local e=editFor(c)
  if available(e) then
   setPoints(e,{{'BOTTOMLEFT',f,'BOTTOMLEFT',3,2-stripHeight},{'BOTTOMRIGHT',f,'BOTTOMRIGHT',-3,2-stripHeight}});usedPoints[e]=true
  end
 end end
 -- The native menu buttons stay parented to Blizzard. Anchor their native popups
 -- near our compact menu, not offscreen at the original side strip.
 if d.menu then
  for _,name in ipairs({'ChatFrameMenuButton','ChatFrameChannelButton'}) do
   local b=_G[name];if available(b) then setPoints(b,{{'CENTER',menuButton,'CENTER',0,0}});usedPoints[b]=true end
  end
 end
 for obj in pairs(anchors) do if not usedPoints[obj] then restorePoints(obj);topGaps[obj]=nil end end
 for obj in pairs(sizes) do if not usedSizes[obj] then restoreSize(obj) end end
 for obj in pairs(insets) do if not usedInsets[obj] then restoreInset(obj) end end
 ownPoints(backdrop,{{'TOPLEFT',f,'TOPLEFT',0,0},{'BOTTOMRIGHT',f,'BOTTOMRIGHT',0,-stripHeight}})
 paint(d,frames)
 return true
end
function A.applyChatLayout()
 if not A.ready or A.combat() then queued=true;return end
 if applying then return end
 applying=true
 local ok,result=pcall(apply)
 applying=false;queued=ok and not result or false
 if not ok then
  if lastError~=tostring(result) then A.say('Murphy Chat: '..tostring(result)) end
  lastError=tostring(result)
 else lastError=nil end
end
local fields={}
local function sync()
 if not settingsPanel then return end
 local d=db()
 settingsPanel.enable:SetChecked(d.enabled);settingsPanel.idle:SetChecked(d.hideIdle);settingsPanel.menu:SetChecked(d.menu);settingsPanel.levels:SetChecked(d.playerLevels)
 for k,e in pairs(fields) do
  local v=d[k]
  if v==nil and main() then v=k=='width' and main():GetWidth() or k=='height' and main():GetHeight() or 0 end
  if not e:HasFocus() then e:SetText(tostring(math.floor((v or 0)*100+.5)/100)) end
 end
end
local function change(k,v) db()[k]=v;A.applyChatLayout();if k=='playerLevels' and A.chatLevelsRefresh then A.chatLevelsRefresh() end;sync() end
local function makeSettings()
 local p=CreateFrame('Frame','ABRChatLayoutPanel',UIParent,'BackdropTemplate');settingsPanel=p
 p:SetSize(390,385);p:SetPoint('CENTER',UIParent,'CENTER',290,0);p:SetFrameStrata('DIALOG')
 p:EnableMouse(true);p:SetMovable(true);p:SetClampedToScreen(true);p:RegisterForDrag('LeftButton')
 p:SetScript('OnDragStart',p.StartMoving);p:SetScript('OnDragStop',p.StopMovingOrSizing)
 p:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1});p:SetBackdropColor(.10,.11,.14,.98);p:SetBackdropBorderColor(.35,.36,.42,1)
 local title=p:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('TOPLEFT',14,-14);title:SetText("ABR / Murphy's Chat Log")
 local close=CreateFrame('Button',nil,p,'UIPanelCloseButton');close:SetPoint('TOPRIGHT')
 local function checkbox(key,label,y)
  local b=CreateFrame('CheckButton',nil,p,'UICheckButtonTemplate');b:SetSize(24,24);b:SetPoint('TOPLEFT',12,-y)
  local t=p:CreateFontString(nil,'OVERLAY','GameFontHighlight');t:SetPoint('LEFT',b,'RIGHT',4,0);t:SetText(label)
  b:SetScript('OnClick',function(self) change(key,not not self:GetChecked()) end);return b
 end
 p.enable=checkbox('enabled',"Enable Murphy's Chat Log",35)
 p.idle=checkbox('hideIdle','Hide composer when not typing',61)
 p.menu=checkbox('menu','Compact chat controls menu',87)
 p.levels=checkbox('playerLevels','Show known player levels in chat',113)
 local rows={{'x','Panel X from left',0,2000,1},{'y','Panel Y from bottom',0,2000,1},{'width','Panel width',200,3000,1},{'height','Panel height (includes composer)',135,2000,1},{'composerHeight','Composer height',24,55,1},{'background','Background opacity (0–1)',0,1,.05}}
 for i,row in ipairs(rows) do
  local key,label,lo,hi,step=row[1],row[2],row[3],row[4],row[5];local y=143+(i-1)*30
  local l=p:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');l:SetPoint('TOPLEFT',17,-(y+6));l:SetText(label)
  local e=CreateFrame('EditBox',nil,p,'InputBoxTemplate');fields[key]=e;e:SetSize(65,22);e:SetPoint('TOPRIGHT',-51,-y);e:SetAutoFocus(false)
  e:SetScript('OnEnterPressed',function(self) local v=tonumber(self:GetText());self:ClearFocus();if v then change(key,limit(v,lo,hi,lo)) else sync() end end)
  e:SetScript('OnEscapePressed',function(self) self:ClearFocus();sync() end)
  for j,delta in ipairs({-step,step}) do
   local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');b:SetSize(25,22);b:SetPoint('TOPRIGHT',j==1 and -123 or -20,-y);b:SetText(delta<0 and '-' or '+')
   b:SetScript('OnClick',function() change(key,limit((tonumber(db()[key]) or tonumber(e:GetText()) or lo)+delta,lo,hi,lo)) end)
  end
 end
 local hint=p:CreateFontString(nil,'OVERLAY','GameFontDisableSmall');hint:SetPoint('TOPLEFT',16,-326);hint:SetText('Enter saves values. Settings apply outside combat.')
 local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');b:SetSize(170,24);b:SetPoint('BOTTOMLEFT',14,12);b:SetText('Flush preset')
 b:SetScript('OnClick',function() local d=db();d.x=0;d.y=0;A.applyChatLayout();sync() end)
 if UISpecialFrames then tinsert(UISpecialFrames,'ABRChatLayoutPanel') end
 p:Hide()
end
function A.chatLayoutCommand(msg)
 local d=db()
 if msg=='chat on' or msg=='chat off' then change('enabled',msg=='chat on');A.say("Murphy's Chat Log "..(d.enabled and 'ON' or 'OFF'));return end
 if msg=='chat levels on' or msg=='chat levels off' then change('playerLevels',msg=='chat levels on');A.say('Chat player levels '..(d.playerLevels and 'ON' or 'OFF'));return end
 if msg=='chat probe' then
  local x,y=current()
  A.say('Chat: enabled='..tostring(d.enabled)..' actual X/Y='..tostring(x)..'/'..tostring(y)..' panel X/Y='..tostring(d.x)..'/'..tostring(d.y)..' W/H='..tostring(d.width)..'/'..tostring(d.height)..' footer='..tostring(stripHeight)..' error='..tostring(lastError or 'none'));return
 end
 if not settingsPanel then makeSettings() end
 sync();settingsPanel:SetShown(not settingsPanel:IsShown())
end
-- Layout changes only outside combat. A low-frequency reconciliation handles native
-- re-docking, auto-fade and late-loaded chat buttons without replacing native scripts.
local watcher=CreateFrame('Frame')
local elapsed=0
local function schedule() if applying then return end;queued=true;elapsed=0 end
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED','UPDATE_CHAT_WINDOWS','UPDATE_FLOATING_CHAT_WINDOWS','ADDON_LOADED'}) do pcall(watcher.RegisterEvent,watcher,event) end
watcher:SetScript('OnEvent',schedule)
watcher:SetScript('OnUpdate',function(_,dt)
 if not A.ready or A.combat() then return end
 elapsed=elapsed+dt
 if elapsed<(queued and .20 or .75) then return end
 elapsed=0
 if queued or (ABRDB.chatLayout and ABRDB.chatLayout.enabled) then A.applyChatLayout() end
end)
if hooksecurefunc then
 for _,name in ipairs({'FCF_RestorePositionAndDimensions','FCF_DockUpdate','FCF_SetTabPosition','FCF_SelectDockFrame'}) do
  if type(_G[name])=='function' then pcall(hooksecurefunc,name,schedule) end
 end
end
