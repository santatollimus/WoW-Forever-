local function safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function call(fn,...)
    if type(fn)~='function' then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return safe(a),safe(b) end
end
local function field(t,k)
    if type(t)=='table' then return safe(t[k]) end
end
local function str(v) return type(v)=='string' and v or nil end
local function num(v) return type(v)=='number' and v or nil end
local function trim(s) return s:match('^%s*(.-)%s*$'):lower() end
local function match(r,q,exclusive,lo,hi)
    if r.delisted then return false,'delisted' end
    if q~='' then
        local found=false
        for _,a in ipairs(r.activities) do if a:lower():find(q,1,true) then found=true end end
        if not found then return false,'dungeon' end
    end
    if exclusive and (not r.complete or #r.activities~=1) then return false,'multiple/unknown activities' end
    if lo or hi then
        if not r.minLevel or not r.maxLevel or not r.levelsComplete then return false,'unknown level' end
        if lo and r.minLevel<lo or hi and r.maxLevel>hi then return false,'level range' end
    end
    return true
end
local function read(id,api)
    local info=call(api.GetSearchResultInfo,id)
    if type(info)~='table' then return nil end
    local r={id=id,activities={},complete=true,levelsComplete=true,delisted=field(info,'isDelisted')==true}
    r.leader=str(field(info,'leaderName'))
    r.count=num(field(info,'numMembers'))
    r.comment=str(field(info,'comment')); r.mine=field(info,'hasSelf')==true; r.newbie=field(info,'newPlayerFriendly')==true
    local ids=field(info,'activityIDs')
    if type(ids)=='table' then
        for _,raw in ipairs(ids) do
            local aid=num(safe(raw))
            local a=aid and call(api.GetActivityInfoTable,aid)
            local name=str(field(a,'fullName')) or (aid and str(call(api.GetActivityFullName,aid)))
            if not name then r.complete=false end
            r.activities[#r.activities+1]=name or ('Unknown activity '..tostring(aid or '?'))
        end
    else r.complete=false end
    if #r.activities==0 then r.complete=false end
    r.members={}
    if not r.count or r.count<1 then r.levelsComplete=false end
    for i=1,math.min(r.count or 0,40) do
        local p=call(api.GetSearchResultPlayerInfo,id,i)
        local level=num(field(p,'level'))
        local name=str(field(p,'name')) or 'Unknown'
        if field(p,'isLeader')==true and not r.leader then r.leader=name end
        if level then
            r.minLevel=math.min(r.minLevel or level,level)
            r.maxLevel=math.max(r.maxLevel or level,level)
        else r.levelsComplete=false end
        r.members[#r.members+1]={name=name,level=level,class=str(field(p,'className')),file=str(field(p,'classFilename')),wants=field(p,'lfgRoles'),role=str(field(p,'assignedRole')),leader=field(p,'isLeader')==true or name==r.leader}
    end
    table.sort(r.members,function(a,b) if a.leader~=b.leader then return a.leader end return a.name<b.name end)
    return r
end
local function kind(r) return r.count==1 and 'Players' or r.count and r.count>1 and 'Groups' or 'Unknown' end
local function role(v) return ({DAMAGER='DPS',TANK='Tank',HEALER='Healer',NONE='Unassigned'})[v or ''] or 'Unknown' end
-- Missing roles are inferred only from a complete, assigned five-player roster.
local function needs(r)
 local c={TANK=0,HEALER=0,DAMAGER=0}
 if not r.count or r.count<2 or r.count>5 or #r.members~=r.count then return nil end
 for _,m in ipairs(r.members) do
  if c[m.role]==nil then return nil end
  c[m.role]=c[m.role]+1
 end
 return {TANK=r.count<5 and c.TANK<1,HEALER=r.count<5 and c.HEALER<1,DAMAGER=r.count<5 and c.DAMAGER<3},c
end
local function roleMatch(r,filters)
 if not (filters.TANK or filters.HEALER or filters.DAMAGER) then return true end
 if kind(r)~='Groups' then return true end
 local n=needs(r); if not n then return false,'unknown roles' end
 for k,v in pairs(filters) do if v and n[k] then return true end end
 return false,'role not needed'
end
local function level(s) if trim(s)=='' then return nil,true end local n=tonumber(s); return n,n~=nil and n>=1 and n<=60 and n==math.floor(n) end
-- The filtered list is Murphy's own, drawn over the native one. Blizzard's list, rows and data
-- are never written to: rows built by an addon break ("secret number value ... tainted") the
-- moment the game hides group info, which it does while chat is locked (fights in dungeons).
local ROW=52
local panel, status, details, loBox, hiBox, strictBox, overlay, native
local roles, rows, shown = {}, {}, {}
local enabled, queued, wasLocked = false, false, false
local offset, selected, lastFilters = 0, nil, nil
local schedule
local ROLE_ATLAS={TANK='groupfinder-icon-role-large-tank',HEALER='groupfinder-icon-role-large-heal',DAMAGER='groupfinder-icon-role-large-dps'}
local ROLE_ORDER={'TANK','HEALER','DAMAGER'}
local function locked()
 local f=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
 if not f then return false end
 local ok,v=pcall(f)
 return not ok or (issecretvalue and issecretvalue(v)) or v==true
end
local function classColor(file)
 local c=file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
 if c then return c.r,c.g,c.b end
 return 1,.82,0
end
local function leaderOf(r) for _,m in ipairs(r.members) do if m.leader then return m end end return r.members[1] end
local function selectedResult() for _,r in ipairs(shown) do if r.id==selected then return r end end end
local function canMessage(r) return r and r.leader and not r.mine and not locked() end
local function canInvite(r)
 return canMessage(r) and r.count==1 and (not IsInGroup() or UnitIsGroupLeader('player') or UnitIsGroupAssistant('player')) and true or false
end
local function message(r)
 if not canMessage(r) then return end
 local tell=ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
 if tell then tell(r.leader) end
end
local function invite(r) if canInvite(r) then C_PartyInfo.InviteUnit(r.leader) end end
local function updateButtons()
 local r=selectedResult()
 overlay.message:SetEnabled(canMessage(r) and true or false); overlay.invite:SetEnabled(canInvite(r))
end
local function tooltip(row)
 local r=row.result; if not r then return end
 GameTooltip:SetOwner(row,'ANCHOR_NONE'); GameTooltip:SetPoint('TOPLEFT',row,'TOPRIGHT',24,0)
 GameTooltip:AddLine(r.leader or 'Unknown',classColor((leaderOf(r) or {}).file))
 if r.newbie then GameTooltip:AddLine('New player friendly',.3,1,.3) end
 for _,m in ipairs(r.members) do
  local cr,cg,cb=classColor(m.file)
  GameTooltip:AddDoubleLine((m.leader and r.count>1 and '* ' or '')..m.name,'Lv '..(m.level or '?')..(r.count>1 and '  '..role(m.role) or ''),cr,cg,cb,.8,.8,.8)
 end
 if r.comment then GameTooltip:AddLine('"'..r.comment..'"',.75,.75,.75,true) end
 GameTooltip:AddLine(' ')
 for i,a in ipairs(r.activities) do
  if i>12 then GameTooltip:AddLine('and '..(#r.activities-12)..' more',.6,.6,.6); break end
  GameTooltip:AddLine(a,.5,.75,1)
 end
 GameTooltip:Show()
end
local draw
local function makeRow(i)
 local b=CreateFrame('Button',nil,overlay); b:SetPoint('TOPLEFT',2,-2-(i-1)*ROW); b:SetPoint('RIGHT',-18,0); b:SetHeight(ROW-1)
 b:RegisterForClicks('LeftButtonUp','RightButtonUp')
 local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.15,.13,.10,.9)
 b.pick=b:CreateTexture(nil,'BORDER'); b.pick:SetAllPoints(); b.pick:SetColorTexture(.85,.65,.15,.28)
 b:SetHighlightTexture('Interface/QuestFrame/UI-QuestTitleHighlight','ADD')
 b.class=b:CreateTexture(nil,'ARTWORK'); b.class:SetSize(22,22); b.class:SetPoint('TOPLEFT',7,-5)
 b.name=b:CreateFontString(nil,'OVERLAY','GameFontNormal'); b.name:SetPoint('TOPLEFT',33,-9); b.name:SetWidth(170); b.name:SetJustifyH('LEFT'); b.name:SetWordWrap(false)
 b.activity=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); b.activity:SetPoint('BOTTOMLEFT',10,8); b.activity:SetPoint('RIGHT',-8,0); b.activity:SetJustifyH('LEFT'); b.activity:SetWordWrap(false)
 b.icons={}
 for k=1,5 do local t=b:CreateTexture(nil,'ARTWORK'); t:SetSize(18,18); t:SetPoint('TOPRIGHT',-6-(5-k)*19,-7); b.icons[k]=t end
 b.counts=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); b.counts:SetPoint('TOPRIGHT',-8,-11)
 b:SetScript('OnEnter',tooltip); b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:SetScript('OnClick',function(self,button)
  local r=self.result; if not r or r.mine then return end
  if button=='RightButton' then
   selected=r.id; draw()
   MenuUtil.CreateContextMenu(self,function(_,root)
    root:CreateTitle(r.leader or 'Unknown')
    root:CreateButton('Send Message',function() message(r) end):SetEnabled(canMessage(r) and true or false)
    root:CreateButton('Invite',function() invite(r) end):SetEnabled(canInvite(r))
   end)
  else
   if selected==r.id then selected=nil else selected=r.id end
   draw()
  end
 end)
 return b
end
local function icons(b,r)
 local list={}
 if r.count==1 then
  local w=r.members[1] and r.members[1].wants
  if field(w,'tank')==true then list[#list+1]=ROLE_ATLAS.TANK end
  if field(w,'healer')==true then list[#list+1]=ROLE_ATLAS.HEALER end
  if field(w,'dps')==true then list[#list+1]=ROLE_ATLAS.DAMAGER end
 elseif r.count and r.count<=5 then
  for _,k in ipairs(ROLE_ORDER) do for _,m in ipairs(r.members) do if m.role==k then list[#list+1]=ROLE_ATLAS[k] end end end
  while #list<5 do list[#list+1]='groupfinder-icon-emptyslot' end
 end
 local start=5-#list
 for k=1,5 do local a=k>start and list[k-start] or nil; b.icons[k]:SetShown(a~=nil); if a then b.icons[k]:SetAtlas(a) end end
 b.counts:SetText(r.count and r.count>5 and r.count..' players' or '')
end
draw=function()
 local visible=math.max(1,math.floor(((overlay:GetHeight() or 0)-4)/ROW)); local limit=math.max(0,#shown-visible)
 offset=math.max(0,math.min(offset,limit))
 overlay.syncing=true; overlay.scroll:SetMinMaxValues(0,math.max(1,limit)); overlay.scroll:SetValue(offset); overlay.scroll:SetShown(limit>0); overlay.syncing=false
 for i=1,math.max(visible,#rows) do
  local r=i<=visible and shown[offset+i] or nil
  local b=rows[i]; if not b and r then b=makeRow(i); rows[i]=b end
  if b then
   b.result=r; b:SetShown(r~=nil)
   if r then
    local lead=leaderOf(r) or {}
    b.name:SetText((r.leader or 'Unknown')..(r.count==1 and lead.level and '  |cff999999Lv '..lead.level..'|r' or '')); b.name:SetTextColor(classColor(lead.file))
    b.class:SetShown(lead.file~=nil); if lead.file then b.class:SetAtlas('groupfinder-icon-class-'..lead.file:lower()) end
    b.activity:SetText(r.mine and '|cff80ff80Your listing|r' or #r.activities==1 and r.activities[1] or #r.activities..' activities')
    b.pick:SetShown(selected==r.id); icons(b,r)
   end
  end
 end
 overlay.empty:SetShown(#shown==0); updateButtons()
end
local function native_(text,detail) overlay:Hide(); status:SetText(text); details:SetText(detail or '') end
local function apply()
 if not panel or not panel:IsVisible() then return end
 local lo,a=level(loBox:GetText()); local hi,b=level(hiBox:GetText())
 if not a or not b or (lo and hi and lo>hi) then status:SetText('Invalid level range'); return end
 local rf={}; for k,v in pairs(roles) do rf[k]=v:GetChecked() and true or false end
 local byRole=rf.TANK or rf.HEALER or rf.DAMAGER
 if not enabled or not (lo or hi or strictBox:GetChecked() or byRole) then native_('Native results','Filters inactive'); return end
 if locked() then native_('Paused','The game hides group info\nwhile chat is locked. Filters\ncome back by themselves.'); return end
 local api=C_LFGList or {}
 local ok,_,ids=pcall(api.GetFilteredSearchResults)
 if not ok or type(ids)~='table' then native_('Native results','No readable results'); return end
 local list={}; for _,id in ipairs(ids) do if num(safe(id)) then list[#list+1]=id end end
 if LFGBrowseUtil_SortSearchResults then
  local sorted={unpack(list)}
  if pcall(LFGBrowseUtil_SortSearchResults,sorted) then list=sorted end -- a private copy, same order as the native list
 end
 local excluded={}; shown={}
 for _,id in ipairs(list) do
  local fine,r=pcall(read,id,api); local pass,why=false,'unreadable'
  if fine and r then
   pass,why=match(r,'',strictBox:GetChecked(),lo,hi)
   if pass and byRole then
    if kind(r)~='Groups' then pass=false; why='not a group' else pass,why=roleMatch(r,rf) end
   end
  end
  if pass then shown[#shown+1]=r else excluded[why or 'other']=(excluded[why or 'other'] or 0)+1 end
 end
 -- Keep the reading position on live updates; go to the top when the filters change.
 local filters=table.concat({tostring(lo),tostring(hi),tostring(strictBox:GetChecked()),tostring(rf.TANK),tostring(rf.HEALER),tostring(rf.DAMAGER)},':')
 if filters~=lastFilters then offset=0; lastFilters=filters end
 if selected and not selectedResult() then selected=nil end
 overlay:Show(); draw()
 status:SetText(#shown..' / '..#list..' matching')
 local lines={}; for k,v in pairs(excluded) do lines[#lines+1]=k..': '..v end; table.sort(lines)
 details:SetText(#lines>0 and table.concat(lines,'\n') or 'No exclusions')
end
local function run()
 local ok,err=pcall(apply)
 if not ok then enabled=false; if panel.toggle then panel.toggle:SetChecked(false) end; native_('Filters unavailable',tostring(err)) end
end
schedule=function()
 if queued or not panel then return end
 queued=true; C_Timer.After(.1,function() queued=false; run() end)
end
local function buildOverlay()
 overlay=CreateFrame('Frame',nil,panel); overlay:SetFrameLevel(native:GetFrameLevel()+60)
 overlay:SetPoint('TOPLEFT',native,'TOPLEFT',7,-112); overlay:SetPoint('BOTTOMRIGHT',native,'BOTTOMRIGHT',-6,46)
 overlay:EnableMouse(true); overlay:EnableMouseWheel(true)
 local bg=overlay:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.06,.05,.045,1)
 overlay.empty=overlay:CreateFontString(nil,'OVERLAY','GameFontDisable'); overlay.empty:SetPoint('CENTER'); overlay.empty:SetText('No groups match these filters')
 local s=CreateFrame('Slider',nil,overlay); overlay.scroll=s; s:SetOrientation('VERTICAL'); s:SetPoint('TOPRIGHT',-1,-2); s:SetPoint('BOTTOMRIGHT',-1,2); s:SetWidth(15)
 s:SetMinMaxValues(0,1); s:SetValueStep(1); s:SetObeyStepOnDrag(true); s:SetThumbTexture('Interface/Buttons/UI-ScrollBar-Knob')
 s:SetScript('OnValueChanged',function(_,v) if not overlay.syncing then offset=math.floor(v+.5); draw() end end)
 overlay:SetScript('OnMouseWheel',function(_,d) offset=offset-d; draw() end)
 -- Over the native buttons, which only know about selections in the native list.
 local function cover(over,text,fn)
  local b=CreateFrame('Button',nil,overlay,'UIPanelButtonTemplate'); b:SetFrameLevel(native:GetFrameLevel()+62); b:SetText(text)
  if over then b:SetAllPoints(over) else b:Hide() end
  b:SetScript('OnClick',function() fn(selectedResult()) end); return b
 end
 overlay.message=cover(native.SendMessageButton,'Send Message',message); overlay.invite=cover(native.GroupInviteButton,'Invite',invite)
 overlay:Hide()
end
local function attach()
 if panel then return end
 native=_G.LFGBrowseFrame
 if not native or not C_LFGList or not C_LFGList.GetFilteredSearchResults then return end
 panel=CreateFrame('Frame',nil,native,'BackdropTemplate'); panel:SetSize(205,176); panel:SetPoint('TOPLEFT',native,'TOPRIGHT',58,0)
 panel:SetBackdrop({bgFile='Interface/Buttons/WHITE8X8',edgeFile='Interface/Tooltips/UI-Tooltip-Border',edgeSize=14}); panel:SetBackdropColor(.08,.07,.05,.96)
 local function label(x,y,t) local f=panel:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); f:SetPoint('TOPLEFT',x,y); f:SetText(t); return f end
 local function check(x,y,t,fn) local c=CreateFrame('CheckButton',nil,panel,'UICheckButtonTemplate'); c:SetSize(22,22); c:SetPoint('TOPLEFT',x,y); label(x+23,y-5,t); c:SetScript('OnClick',fn or schedule); return c end
 local function edit(x,y) local e=CreateFrame('EditBox',nil,panel,'InputBoxTemplate'); e:SetSize(42,22); e:SetPoint('TOPLEFT',x,y); e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(2); e:SetScript('OnEnterPressed',function(self) self:ClearFocus(); schedule() end); e:SetScript('OnEditFocusLost',schedule); e:SetScript('OnEscapePressed',function(self) self:ClearFocus() end); return e end
 panel.toggle=check(8,-8,'Additional filters',function(self) enabled=self:GetChecked(); schedule() end)
 label(12,-39,'Level'); loBox=edit(62,-33); label(110,-39,'-'); hiBox=edit(130,-33)
 roles.TANK=check(8,-61,'Tank'); roles.HEALER=check(75,-61,'Heal'); roles.DAMAGER=check(140,-61,'DPS')
 strictBox=check(8,-85,'Single activity')
 status=label(12,-115,'Native results')
 local adv=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate'); adv:SetSize(170,22); adv:SetPoint('TOPLEFT',12,-140); adv:SetText('> Advanced details')
 details=label(12,-168,''); details:SetWidth(180); details:SetJustifyH('LEFT'); details:Hide()
 adv:SetScript('OnClick',function() local show=not details:IsShown(); details:SetShown(show); panel:SetHeight(show and 270 or 176); adv:SetText(show and 'v Advanced details' or '> Advanced details') end)
 buildOverlay()
 panel:SetScript('OnShow',schedule)
 local wait=0
 panel:SetScript('OnUpdate',function(_,dt)
  wait=wait+dt; if wait<.3 then return end; wait=0
  local now=locked(); if now~=wasLocked then wasLocked=now; run() end
 end)
 schedule()
end
local events=CreateFrame('Frame'); for _,e in ipairs({'PLAYER_LOGIN','ADDON_LOADED','LFG_LIST_SEARCH_RESULTS_RECEIVED','LFG_LIST_SEARCH_FAILED','GROUP_ROSTER_UPDATE','LFG_LIST_SEARCH_RESULT_UPDATED','PLAYER_REGEN_ENABLED'}) do pcall(events.RegisterEvent,events,e) end
events:SetScript('OnEvent',function() attach(); schedule() end)
SLASH_MURPHYSLFG1='/mlfg'; SlashCmdList.MURPHYSLFG=function() attach(); if panel then print('Murphy LFG: open native Group Browser; use Additional filters.') else print('Murphy LFG: native browser not available.') end end
