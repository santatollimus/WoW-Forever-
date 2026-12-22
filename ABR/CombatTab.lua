-- "Details" view inside the native Combat Log tab, beside its filter buttons.
-- Data comes from the game's own meter (C_DamageMeter). During combat its names
-- and amounts are secret: they may be displayed, but never compared or summed, so
-- rows keep the game's order and everything else waits until values are public.
-- The view is an overlay: the selected log filter is never changed and the log
-- keeps running underneath, because other addons may depend on both.
local A=ABR
local ROWS,ROW=40,18
local panel,link,log,bar
-- Windows from other addons folded into the log like Details: each gets a button on the bar.
local folds={
 {global='ForeverDungeonJournalRunTracker',label='Dungeon',name='Dungeon'}, -- Forever's dungeon run tracker
 {global='MurphysAdvisorGoldPanel',label='Gold/XP',name='Rates'},           -- Murphy's Market XP/hr and G/hr
 -- SparkleButt's column of dots, laid out left to right (snack heart first, commentary last).
 {global='SparkleButtModeSelector',label='SparkleButt',name='Sparkle',arrange=function(t)
  if t.abrRow then return end
  local moved=0
  for _,c in ipairs({t:GetChildren()}) do
   local p,rel,_,_,y=c:GetPoint(1)
   if p=='TOP' and rel==t and type(y)=='number' then
    local idx=math.floor((17-y)/21+.5)
    c:ClearAllPoints();c:SetPoint('LEFT',t,'LEFT',idx*24,0);moved=moved+1
   end
  end
  if moved>0 then t.abrRow=true;t:SetSize(14*24,24) end
 end,at={8,-12}},
 -- Toolbox: just a link that opens the usual Toolbox menu (it replaces the floating icon).
 {label='Toolbox',name='Toolbox',own=true},
}
local function isFoldLink(b) for _,f in ipairs(folds) do if f.link==b then return true end end end
local rows,hooked={},setmetatable({},{__mode='k'})
local offset=0
local modes={
 {name='Damage',key='DamageDone',id=0},
 {name='Healing',key='HealingDone',id=2},
 {name='Damage taken',key='DamageTaken',id=7},
}
local function public(v) return not (issecretvalue and issecretvalue(v)) end
local function num(v) return public(v) and type(v)=='number' end
-- A secret counts as present without being inspected.
local function present(v) return not public(v) or v~=nil end
local function call(f,...) if type(f)~='function' then return end local ok,a,b=pcall(f,...);if ok then return a,b end end
local function db()
 if type(ABRDB)~='table' then return {mode=1} end
 local d=ABRDB.combatDetails
 if type(d)~='table' then d={};ABRDB.combatDetails=d end
 if not modes[d.mode] then d.mode=1 end
 return d
end

-- Returns the session, or nil and a message for the status line.
local function session()
 local M=C_DamageMeter
 if not M or not M.GetCombatSessionFromType then return nil,"The game's damage meter is not available." end
 local available,reason=call(M.IsDamageMeterAvailable)
 if public(available) and available==false then
  return nil,(public(reason) and type(reason)=='string' and reason~='') and reason or "The game's damage meter is turned off."
 end
 local d=db();local m=modes[d.mode]
 local kinds,spans=Enum and Enum.DamageMeterType,Enum and Enum.DamageMeterSessionType
 local kind=kinds and kinds[m.key] or m.id
 local span
 if d.overall then span=spans and spans.Overall or 0 else span=spans and spans.Current or 1 end
 local s=call(M.GetCombatSessionFromType,span,kind)
 if not public(s) or type(s)~='table' or not public(s.combatSources) or type(s.combatSources)~='table' or #s.combatSources==0 then
  return nil,'No data yet.'
 end
 return s
end
local function total(s)
 local sum=0
 for _,p in ipairs(s.combatSources) do if not num(p.totalAmount) then return end;sum=sum+p.totalAmount end
 return sum>0 and sum or nil
end
local function classColor(file)
 local c=public(file) and type(file)=='string' and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
 if c then return c.r,c.g,c.b end
 return .45,.5,.55
end
local function fill(row,rank,p,max,sum)
 row:SetMinMaxValues(0,max);row:SetValue(p.totalAmount)
 local r,g,b=classColor(p.classFilename);row:SetStatusBarColor(r,g,b,.7)
 if present(p.name) then row.left:SetFormattedText('%d. %s',rank,p.name) else row.left:SetFormattedText('%d. Unknown',rank) end
 if sum and num(p.amountPerSecond) then
  row.right:SetFormattedText('%.0f (%.1f)  %.0f%%',p.totalAmount,p.amountPerSecond,p.totalAmount/sum*100)
 elseif present(p.amountPerSecond) then row.right:SetFormattedText('%.0f (%.1f)',p.totalAmount,p.amountPerSecond)
 else row.right:SetFormattedText('%.0f',p.totalAmount) end
 row:Show()
end
local function refresh()
 if not panel or not panel:IsVisible() then return end
 local d=db();local title=modes[d.mode].name;local span=d.overall and 'Overall' or 'Current'
 panel.metric:SetText(title);panel.segment:SetText(span)
 local s,err=session()
 local count=s and #s.combatSources or 0
 local fit=math.max(1,math.min(ROWS,math.floor((panel:GetHeight()-54)/ROW)))
 offset=math.max(0,math.min(offset,count-fit))
 local ok=pcall(function()
  if not s then panel.status:SetText(err);return end
  if present(s.durationSeconds) then panel.status:SetFormattedText('%.0f seconds',s.durationSeconds) else panel.status:SetText('') end
 end)
 if not ok then panel.status:SetText('') end
 local sum=s and total(s)
 for i,row in ipairs(rows) do
  local p=s and i<=fit and s.combatSources[i+offset]
  if not p or not pcall(fill,row,i+offset,p,s.maxAmount,sum) then row:Hide() end
 end
end

local function report(channel)
 local s,err=session()
 if not s then A.say('Details: '..err);return end
 channel=channel or (IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and 'INSTANCE_CHAT' or IsInRaid() and 'RAID' or IsInGroup() and 'PARTY')
 if not channel then A.say('Details: you are not in a group. Right-click Report to use /say.');return end
 local d=db()
 local lines={'ABR '..modes[d.mode].name..' - '..(d.overall and 'Overall' or 'Current fight')}
 for i=1,math.min(5,#s.combatSources) do
  local p=s.combatSources[i]
  if not public(p.name) or not num(p.totalAmount) or not num(p.amountPerSecond) then A.say('Details: the game hides these numbers during combat. Try again after the fight.');return end
  lines[#lines+1]=string.format('%d. %s: %.0f (%.1f per second)',i,p.name or 'Unknown',p.totalAmount,p.amountPerSecond)
 end
 local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
 for _,line in ipairs(lines) do if not pcall(send,line,channel) then A.say('Details: the game blocked the chat report.');return end end
end

local function button(label,width,fn)
 local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate');b:SetSize(width,20);b:SetText(label);b:SetScript('OnClick',fn);return b
end
local function build()
 panel=CreateFrame('Frame','ABRCombatDetails',log);panel:Hide()
 panel:SetAllPoints(log);panel:SetFrameLevel(log:GetFrameLevel()+10);panel:EnableMouse(true);panel:EnableMouseWheel(true)
 panel.bg=panel:CreateTexture(nil,'BACKGROUND');panel.bg:SetAllPoints()
 panel.metric=button('Damage',104,function() local d=db();d.mode=d.mode%#modes+1;offset=0;refresh() end);panel.metric:SetPoint('TOPLEFT',2,-3)
 panel.segment=button('Current',76,function() local d=db();d.overall=not d.overall;offset=0;refresh() end);panel.segment:SetPoint('LEFT',panel.metric,'RIGHT',3,0)
 panel.status=panel:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');panel.status:SetPoint('LEFT',panel.segment,'RIGHT',8,0);panel.status:SetPoint('RIGHT',panel,'RIGHT',-4,0);panel.status:SetJustifyH('LEFT')
 local send=button('Report',70,function(_,key) if key=='RightButton' then report('SAY') else report() end end)
 send:RegisterForClicks('LeftButtonUp','RightButtonUp');send:SetPoint('BOTTOMLEFT',2,3)
 send:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText('Report top 5');GameTooltip:AddLine('Left-click: group chat',1,1,1);GameTooltip:AddLine('Right-click: /say',1,1,1);GameTooltip:Show() end)
 send:SetScript('OnLeave',function() GameTooltip:Hide() end)
 for i=1,ROWS do
  local row=CreateFrame('StatusBar',nil,panel);row:Hide();row:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar');row:SetHeight(ROW-2)
  row:SetPoint('TOPLEFT',4,-27-(i-1)*ROW);row:SetPoint('RIGHT',panel,'RIGHT',-4,0)
  row.right=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');row.right:SetPoint('RIGHT',-4,0)
  row.left=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');row.left:SetPoint('LEFT',4,0);row.left:SetPoint('RIGHT',row.right,'LEFT',-6,0);row.left:SetJustifyH('LEFT');row.left:SetWordWrap(false)
  rows[i]=row
 end
 panel:SetScript('OnMouseWheel',function(_,delta) offset=math.max(0,offset-delta);refresh() end)
 local elapsed=0;panel:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt;if elapsed>=.5 then elapsed=0;refresh() end end)
 panel:SetScript('OnShow',refresh)
end
-- Show or hide the view. Log text is only made transparent, never cleared.
local function setOpen(open)
 db().open=open and true or false
 local text=log.FontStringContainer
 local faded=text and pcall(text.SetAlpha,text,open and 0 or 1)
 panel.bg:SetColorTexture(.025,.035,.035,faded and .35 or .96)
 if open then link.text:SetTextColor(1,.82,0) else link.text:SetTextColor(.6,.6,.6) end
 panel:SetShown(open and true or false)
 if open then for _,f in ipairs(folds) do if f.open then A.setFoldOpen(f,false) end end end
end
-- A folded window is reparented to a holder over the log, so its own addon still decides
-- when it exists; the holder only decides whether it is seen.
local foldOne
function A.setFoldOpen(fd,open)
 if open then for _,o in ipairs(folds) do if o~=fd and o.open then o.open=false;o.holder:Hide();o.link.text:SetTextColor(.6,.6,.6) end end end
 fd.open=open and true or false
 if open and db().open then setOpen(false) end
 local any=false;for _,o in ipairs(folds) do any=any or o.open end
 local text=log.FontStringContainer
 if not db().open then pcall(text and text.SetAlpha,text,any and 0 or 1) end
 fd.holder:SetShown(fd.open)
 fd.link.text:SetTextColor(open and 1 or .6,open and .82 or .6,open and 0 or .6)
end
function A.setDungeonOpen(open) A.setFoldOpen(folds[1],open) end
foldOne=function(fd)
 if fd.own then
  if _G.ABRToolboxButton and _G.ABRToolboxButton:IsShown() then _G.ABRToolboxButton:Hide() end
  fd.link:Show();return
 end
 local t=_G[fd.global]
 if not t or not t.GetParent or (t.IsForbidden and t:IsForbidden()) then fd.link:Hide();return end
 if t:GetParent()~=fd.holder then pcall(t.SetParent,t,fd.holder) end
 local _,rel=t:GetPoint(1)
 if rel~=fd.holder then t:ClearAllPoints();t:SetPoint('TOPLEFT',fd.holder,'TOPLEFT',fd.at and fd.at[1] or 4,fd.at and fd.at[2] or -4) end
 if fd.arrange then pcall(fd.arrange,t) end
 local here=t:IsShown()
 fd.link:SetShown(here)
 if not here and fd.open then A.setFoldOpen(fd,false) end
end
local function foldTracker() for _,fd in ipairs(folds) do pcall(foldOne,fd) end end

-- Filter buttons currently in the bar, and the rightmost of them.
local function filters()
 local last,edge
 for _,b in ipairs({bar:GetChildren()}) do
  if b~=link and not isFoldLink(b) and b.GetText and b.IsObjectType and b:IsObjectType('Button') and b:IsShown() then
   local label=call(b.GetText,b)
   if public(label) and type(label)=='string' and label~='' then
    if not hooked[b] then hooked[b]=true;b:HookScript('OnClick',function() if db().open then setOpen(false) end;for _,f in ipairs(folds) do if f.open then A.setFoldOpen(f,false) end end end) end
    local right=call(b.GetRight,b)
    if num(right) and (not edge or right>edge) then last,edge=b,right end
   end
  end
 end
 return last,edge
end
local placed
local function place()
 local last,edge=filters()
 local limit=call(bar.GetRight,bar)
 -- No room after the last filter: use the right end, left of the filter menu.
 if last and num(limit) and edge+link:GetWidth()>limit-22 then last=nil end
 -- Re-place when the filters change or a fold button comes or goes (hidden ones leave no gap).
 local key=tostring(last or bar);for _,f in ipairs(folds) do key=key..(f.link:IsShown() and '1' or '0') end
 if placed==key then return end
 placed=key
 link:ClearAllPoints()
 if last then link:SetPoint('LEFT',last,'RIGHT',3,0) else link:SetPoint('RIGHT',bar,'RIGHT',-24,0) end
 local prev=link
 for _,f in ipairs(folds) do
  f.link:ClearAllPoints()
  if last then f.link:SetPoint('LEFT',prev,'RIGHT',3,0) else f.link:SetPoint('RIGHT',prev,'LEFT',-3,0) end
  if f.link:IsShown() then prev=f.link end
 end
end
local function attach()
 if link then return true end
 bar=_G.CombatLogQuickButtonFrame_Custom or _G.CombatLogQuickButtonFrame
 log=_G.COMBATLOG or _G.ChatFrame2
 if not bar or not log then return false end
 build()
 link=CreateFrame('Button','ABRCombatDetailsButton',bar);link:SetHeight(20)
 link.text=link:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');link.text:SetPoint('CENTER')
 local sample=filters()
 local font=sample and call(sample.GetNormalFontObject,sample)
 if font then pcall(link.text.SetFontObject,link.text,font) end
 link.text:SetText('Details');link:SetWidth(math.max(40,link.text:GetStringWidth()+14))
 link:SetScript('OnClick',function() setOpen(not db().open) end)
 for _,fd in ipairs(folds) do
  fd.holder=CreateFrame('Frame','ABRCombat'..fd.name,log);fd.holder:SetAllPoints(log);fd.holder:SetFrameLevel(log:GetFrameLevel()+10);fd.holder:Hide()
  local b=CreateFrame('Button','ABRCombat'..fd.name..'Button',bar);b:SetHeight(20);b:Hide();fd.link=b
  b.text=b:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');b.text:SetPoint('CENTER')
  if font then pcall(b.text.SetFontObject,b.text,font) end
  b.text:SetText(fd.label);b:SetWidth(math.max(40,b.text:GetStringWidth()+14))
  b:SetScript('OnClick',function() if fd.own then if A.toolboxToggle then A.toolboxToggle() end else A.setFoldOpen(fd,not fd.open) end end)
  A.setFoldOpen(fd,false)
 end
 place();setOpen(db().open)
 return true
end

local watcher,wait=CreateFrame('Frame'),0
watcher:RegisterEvent('PLAYER_LOGIN')
watcher:SetScript('OnEvent',function(self)
 -- The bar can be created late and its filters can change, so keep checking.
 self:SetScript('OnUpdate',function(_,dt)
  wait=wait+dt;if wait<.5 then return end;wait=0
  local ok,ready=pcall(attach)
  if not ok then self:SetScript('OnUpdate',nil);A.say('Details view: '..tostring(ready));return end
  if ready then pcall(foldTracker) end
  if ready and bar:IsVisible() then pcall(place) end
 end)
end)
function A.combatDetails()
 if not attach() then A.say('Details: the Combat Log tab is not available.');return end
 if FCF_SelectDockFrame and not InCombatLockdown() then pcall(FCF_SelectDockFrame,log) end
 setOpen(true)
end
SLASH_ABRCOMBAT1='/abrcombat';SlashCmdList.ABRCOMBAT=A.combatDetails
