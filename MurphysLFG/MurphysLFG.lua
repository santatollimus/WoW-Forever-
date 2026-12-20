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
        r.members[#r.members+1]={name=name,level=level,class=str(field(p,'className')),role=str(field(p,'assignedRole')),leader=field(p,'isLeader')==true or name==r.leader}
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
-- Native provider adapter: preserve original elements and native row templates.
local panel, scroll, source, filtered, status, details, loBox, hiBox, strictBox
local roles, busy, queued = {}, false, false
local enabled = false
local lastFilters, nativeRetain
local function combat() return InCombatLockdown and InCombatLockdown() end
local function resultID(e)
 if type(e)=='number' then return num(safe(e)) end
 return num(field(e,'resultID')) or num(field(e,'searchResultID')) or num(field(e,'searchResultId')) or num(field(e,'resultId'))
end
local function apply()
 if not panel or not panel:IsVisible() or combat() or busy then return end
 local lo,a=level(loBox:GetText()); local hi,b=level(hiBox:GetText())
 if not a or not b or (lo and hi and lo>hi) then status:SetText('Invalid level range'); return end
 local current=scroll:GetDataProvider()
 if current~=filtered then source=current; filtered=nil end
 local rf={}; for k,v in pairs(roles) do rf[k]=v:GetChecked() end
 local active=enabled and (lo or hi or strictBox:GetChecked() or rf.TANK or rf.HEALER or rf.DAMAGER)
 if not active then
  if filtered and current==filtered and source then scroll:SetDataProvider(source); filtered=nil end
  status:SetText('Native results'); details:SetText('Filters inactive'); return
 end
 assert(source and source.GetRootNode and CreateTreeDataProvider,'Native tree provider unavailable')
 local out=CreateTreeDataProvider(); local total,shown,unknown=0,0,0
 local excluded={}; local sample=''
 local function copyChildren(parent,dest)
  local nodes=parent:GetNodes() or {}
  for _,node in ipairs(nodes) do
   local data=node:GetData(); local children=node:GetNodes() or {}
   if #children>0 then
    local branch=dest:Insert(data)
    copyChildren(node,branch)
    if node.IsCollapsed and branch.SetCollapsed then branch:SetCollapsed(node:IsCollapsed()) end
   else
    local id=resultID(data); local pass,why=true,nil
    if id then
     total=total+1
     local ok,r=pcall(read,id,C_LFGList or {})
     if ok and r then
      pass,why=match(r,'',strictBox:GetChecked(),lo,hi)
      if pass and (rf.TANK or rf.HEALER or rf.DAMAGER) then
       if kind(r)~='Groups' then pass=false; why='not a group' else pass,why=roleMatch(r,rf) end
      end
     else unknown=unknown+1 end
     if pass then shown=shown+1 end
    else
     unknown=unknown+1
     if sample=='' and type(data)=='table' then
      local keys={}; for k,v in pairs(data) do keys[#keys+1]=tostring(k)..':'..type(v) end
      table.sort(keys); sample=table.concat(keys,', ')
     end
    end
    if pass then dest:Insert(data) else excluded[why or 'other']=(excluded[why or 'other'] or 0)+1 end
   end
  end
 end
 copyChildren(source:GetRootNode(),out:GetRootNode())
 if unknown>0 or total==0 then
  if filtered and current==filtered and source then scroll:SetDataProvider(source); filtered=nil end
  status:SetText('Native results (unfiltered)'); details:SetText('Readable: '..total..'; unknown: '..unknown..'\nLeaf keys: '..sample); return
 end
 -- Live group updates rebuild this list. Keep the reading position unless the filters
 -- changed or a new search replaced the native list.
 local filters=table.concat({tostring(lo),tostring(hi),tostring(strictBox:GetChecked()),tostring(rf.TANK),tostring(rf.HEALER),tostring(rf.DAMAGER)},':')
 local retain=filters==lastFilters and (current==filtered or nativeRetain==true)
 lastFilters=filters; nativeRetain=nil
 filtered=out; scroll:SetDataProvider(out,retain)
 status:SetText(shown..' / '..total..' matching')
 local lines={}; for k,v in pairs(excluded) do lines[#lines+1]=k..': '..v end; table.sort(lines)
 details:SetText(#lines>0 and table.concat(lines,'\n') or 'No exclusions')
end
local function run()
 if busy then return end
 busy=true -- released before apply; hook scheduling is suppressed during mutation below
 busy=false
 local ok,err=pcall(apply)
 if not ok then
  busy=true
  if source and filtered and scroll:GetDataProvider()==filtered then pcall(scroll.SetDataProvider,scroll,source) end
  filtered=nil; enabled=false; if panel.toggle then panel.toggle:SetChecked(false) end
  busy=false; status:SetText('Filters unavailable'); details:SetText(tostring(err))
 end
end
local function schedule()
 if busy or queued then return end
 queued=true; C_Timer.After(0,function() queued=false; run() end)
end
local function attach()
 if panel then return end
 local native=_G.LFGBrowseFrame
 if not native or not native.ScrollBox then return end
 scroll=native.ScrollBox
 if not scroll.GetDataProvider or not scroll.SetDataProvider then return end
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
 hooksecurefunc(scroll,'SetDataProvider',function(_,p,keep) if p~=filtered and p~=source then nativeRetain=keep; schedule() end end)
 native:HookScript('OnShow',schedule)
 schedule()
end
local events=CreateFrame('Frame'); for _,e in ipairs({'PLAYER_LOGIN','ADDON_LOADED','LFG_LIST_SEARCH_RESULTS_RECEIVED','LFG_LIST_SEARCH_RESULT_UPDATED','PLAYER_REGEN_ENABLED'}) do pcall(events.RegisterEvent,events,e) end
events:SetScript('OnEvent',function() attach(); schedule() end)
SLASH_MURPHYSLFG1='/mlfg'; SlashCmdList.MURPHYSLFG=function() attach(); if panel then print('Murphy LFG: open native Group Browser; use Additional filters.') else print('Murphy LFG: native browser not available.') end end
