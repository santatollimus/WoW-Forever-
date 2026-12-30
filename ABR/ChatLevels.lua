-- Murphy's Chat Log: decorate only the visible player name, never the link target.
-- All information is obtained from public game data; no automatic /who requests.
local A=ABR
local MAX_AGE=86400
local MAX_ENTRIES=3000
local hooked=setmetatable({},{__mode='k'})
local types={'SAY','YELL','WHISPER','WHISPER_INFORM','PARTY','PARTY_LEADER',
 'RAID','RAID_LEADER','RAID_WARNING','GUILD','OFFICER','CHANNEL',
 'INSTANCE_CHAT','INSTANCE_CHAT_LEADER','EMOTE','TEXT_EMOTE'}
local function readable(v,kind) return A.public(v) and type(v)==kind end
local function enabled()
 local d=ABRDB and ABRDB.chatLayout
 return A.ready and (not d or (d.enabled~=false and d.playerLevels~=false))
end
local function restricted()
 local fn=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
 if type(fn)~='function' then return false end
 local ok,v=pcall(fn)
 return not ok or not readable(v,'boolean') or v
end
local function key(name,realm)
 if not readable(name,'string') or name=='' then return end
 local n,r=name:match('^([^%-]+)%-(.+)$')
 if n then name,realm=n,r end
 if not readable(realm,'string') or realm=='' then realm=A.safe(GetNormalizedRealmName) end
 if not readable(realm,'string') or realm=='' then realm=A.safe(GetRealmName) end
 if not readable(realm,'string') or realm=='' then return end
 return name:lower()..'-'..realm:gsub('%s',''):lower()
end
local function cache()
 if type(ABRDB.chatPlayerLevels)~='table' then ABRDB.chatPlayerLevels={} end
 return ABRDB.chatPlayerLevels
end
local function validLevel(level)
 return readable(level,'number') and level>=1 and level<=255 and level%1==0
end
local function remember(name,level,realm)
 if not validLevel(level) then return end
 local k=key(name,realm)
 if k then cache()[k]={level=level,seen=time()} end
end
local function unit(token)
 if A.safe(UnitIsPlayer,token)~=true then return end
 local name,realm=A.safe(UnitFullName or UnitName,token)
 remember(name,A.safe(UnitLevel,token),realm)
end
local function prune()
 local c=cache();local keys={};local now=time()
 for k,v in pairs(c) do
  if type(k)~='string' or type(v)~='table' or not validLevel(v.level)
   or type(v.seen)~='number' or v.seen~=v.seen or now-v.seen>MAX_AGE or v.seen>now then c[k]=nil
  else keys[#keys+1]=k end
 end
 if #keys>MAX_ENTRIES then
  table.sort(keys,function(a,b) return c[a].seen>c[b].seen end)
  for i=MAX_ENTRIES+1,#keys do c[keys[i]]=nil end
 end
end
local function group()
 unit('player');unit('target');unit('mouseover');unit('focus')
 for i=1,4 do unit('party'..i) end
 if A.safe(IsInRaid)==true then for i=1,40 do unit('raid'..i) end end
end
local function friendData(who)
 local api=C_FriendList;if not api then return end
 local count=A.safe(who and api.GetNumWhoResults or (not who and api.GetNumFriends))
 if not readable(count,'number') then return end
 for i=1,math.min(count,500) do
  local row=A.safe(who and api.GetWhoInfo or (not who and api.GetFriendInfoByIndex),i)
  if readable(row,'table') and (who or row.connected==true) then
   remember(who and row.fullName or row.name,row.level)
  end
 end
end
local guildAsked
local function guild()
 -- Legacy guild roster when available, otherwise the modern guild club roster.
 if not guildAsked and C_GuildInfo and type(C_GuildInfo.GuildRoster)=='function' and A.safe(IsInGuild)==true then guildAsked=true;pcall(C_GuildInfo.GuildRoster) end
 local count=A.safe(GetNumGuildMembers)
 if readable(count,'number') and type(GetGuildRosterInfo)=='function' then
  for i=1,math.min(count,1000) do
   local name,_,_,level=A.safe(GetGuildRosterInfo,i)
   remember(name,level)
  end
  if count>0 then return end
 end
 if not C_Club then return end
 local id=A.safe(C_Club.GetGuildClubId)
 if not readable(id,'number') then return end
 local members=A.safe(C_Club.GetClubMembers,id)
 if not readable(members,'table') then return end
 for _,member in ipairs(members) do
  if readable(member,'number') then
   local row=A.safe(C_Club.GetMemberInfo,id,member)
   if readable(row,'table') then remember(row.name,row.level) end
  end
 end
end
local function allowedType(id)
 if not readable(id,'number') then return false end
 for _,kind in ipairs(types) do
  local t=ChatTypeInfo and ChatTypeInfo[kind]
  if t and t.id==id then return true end
 end
 return false
end
local function decorate(msg,id)
 if not enabled() or restricted() or not readable(msg,'string') or not allowedType(id) then return msg end
 -- The first player hyperlink is the author (or the recipient on an outgoing
 -- whisper). Do not rewrite message bodies, link metadata or any other links.
 local a,b,link,caption=msg:find('(|Hplayer:[^|]+|h)(.-)|h')
 if not a then return msg end
 local name=link:match('^|Hplayer:([^:|]+)')
 local k=key(name)
 local data=k and cache()[k]
 if not data or not validLevel(data.level) or type(data.seen)~='number' or time()-data.seen>MAX_AGE then return msg end
 -- The native link caption typically includes brackets. Insert before the name
 -- (inside the hyperlink), preserving the original link and class colour.
 if caption:match('^%[~?%d+:') or caption:match('^~?%d+:') then return msg end
 local prefix=(time()-data.seen>900 and '~' or '')..data.level..':'
 local display=caption:sub(1,1)=='[' and ('['..prefix..caption:sub(2)) or (prefix..caption)
 return msg:sub(1,a-1)..link..display..'|h'..msg:sub(b+1)
end
-- The chat window's own AddMessage is never replaced: swapping it made every chat line run
-- through ABR, and the game's whisper code then broke on secret names ("tainted by ABR").
-- Now ABR only watches after a line is added, and a moment later (outside the game's chat
-- code) adds the level to that line in the window's history.
local pending={}
local flushing
local function flush()
 flushing=nil
 for f,lines in pairs(pending) do
  pending[f]=nil
  if type(f.TransformMessages)=='function' then
   pcall(f.TransformMessages,f,function(entry)
    local m=type(entry)=='table' and entry.message
    return readable(m,'string') and lines[m]~=nil
   end,function(entry)
    local m=entry.message;local out=decorate(m,lines[m]);lines[m]=nil
    if readable(out,'string') and out~=m then entry.message=out;return true end
   end)
  end
 end
end
local function install(f)
 if not f or hooked[f] or (f.IsForbidden and f:IsForbidden()) or type(f.AddMessage)~='function' or not hooksecurefunc then return end
 hooksecurefunc(f,'AddMessage',function(self,msg,r,g,b,id)
  if not readable(msg,'string') or not readable(id,'number') or not enabled() or restricted() or not allowedType(id) then return end
  if not msg:find('|Hplayer:',1,true) then return end
  pending[self]=pending[self] or {};pending[self][msg]=id
  if not flushing and C_Timer and C_Timer.After then flushing=true;C_Timer.After(0,function() pcall(flush) end) end
 end)
 hooked[f]=true
end
local function installAll()
 for i=1,NUM_CHAT_WINDOWS or 10 do
  local f=_G['ChatFrame'..i]
  if f~=_G.COMBATLOG and f~=_G.ChatFrame2 then pcall(install,f) end
 end
 for _,name in pairs(CHAT_FRAMES or {}) do
  local f=type(name)=='string' and _G[name]
  if f~=_G.COMBATLOG and f~=_G.ChatFrame2 then pcall(install,f) end
 end
end
local function refreshAll()
 if restricted() then return end
 pcall(group);pcall(friendData,false);pcall(guild)
 if C_NamePlate and C_NamePlate.GetNamePlates then
  local plates=A.safe(C_NamePlate.GetNamePlates)
  if readable(plates,'table') then
   for _,plate in ipairs(plates) do
    local token=plate.namePlateUnitToken
    if readable(token,'string') then pcall(unit,token) end
   end
  end
 end
 prune()
end
function A.chatLevelsRefresh()
 if not A.ready or not ABRDB then return end
 installAll()
 if enabled() then refreshAll() end
end
-- Strangers who whisper you are in no list the game shares, so their level is unknown until
-- a /who. Addons may only send /who from a real click, so: clicking a player's name in chat
-- (left to reply, right for the menu) also looks them up once. The game prints the answer
-- ("Name: Level 23 Night Elf Druid - Zone") and their later lines show the level.
local asked={}
local lastName,lastAt
-- Forever names are "First Last", but the character's real name is only the first word
-- (that is what /who searches), so the lookup uses that.
local whoPending
-- Who answers show in your main tab AND in any tab that shows party chat (your Party tab),
-- plus the tab you are looking at. Only on your screen: nothing is sent to any channel.
local function whoSay(msg)
 local text='|cffb49affABR:|r '..msg
 local done={}
 local function put(f) if f and f.AddMessage and not done[f] then done[f]=true;pcall(f.AddMessage,f,text) end end
 put(DEFAULT_CHAT_FRAME)
 for i=1,(NUM_CHAT_WINDOWS or 10) do
  local f=_G['ChatFrame'..i]
  if f and i~=2 and type(ChatFrame_ContainsMessageGroup)=='function' and A.safe(ChatFrame_ContainsMessageGroup,f,'PARTY')==true then put(f) end
 end
 if SELECTED_CHAT_FRAME and SELECTED_CHAT_FRAME~=_G.ChatFrame2 then put(SELECTED_CHAT_FRAME) end
end
-- The game opens its /who window (Looking For Group) with the results. For our own lookups
-- it is closed again right away: windows that were not open before the /who get hidden.
local WHO_WINDOWS={'FriendsFrame','WhoFrame','LFGParentFrame','LFGBrowseFrame','LFGListingFrame','PVEFrame'}
local function openWindows()
 local open={}
 for _,name in ipairs(WHO_WINDOWS) do local f=_G[name] if f and f.IsShown and f:IsShown() then open[name]=true end end
 for name in pairs(UIPanelWindows or {}) do local f=_G[name] if f and f.IsShown and f:IsShown() then open[name]=true end end
 for _,name in ipairs(UISpecialFrames or {}) do local f=_G[name] if f and f.IsShown and f:IsShown() then open[name]=true end end
 return open
end
-- No blip: while our lookup runs, the who window is invisible (alpha 0) the moment it shows,
-- then closed. Windows the lookup ever opened are remembered so this works from then on.
local hushUntil=0
local hooked={}
local function hushed() return GetTime()<hushUntil end
local function hook(name)
 local f=_G[name]
 if hooked[name] or not f or not f.HookScript or (f.IsProtected and f:IsProtected()) then return end
 hooked[name]=true
 f:HookScript('OnShow',function(self) if hushed() then self:SetAlpha(0) else self:SetAlpha(1) end end)
 f:HookScript('OnHide',function(self) self:SetAlpha(1) end)
end
local function known()
 ABRDB.whoWindows=type(ABRDB.whoWindows)=='table' and ABRDB.whoWindows or {}
 return ABRDB.whoWindows
end
local function closeNewWindows(before)
 if not before or A.combat() then return end
 local function sweep(name)
  local f=_G[name]
  if not before[name] and f and f.IsShown and f:IsShown() and not (f.IsProtected and f:IsProtected()) then
   if type(name)=='string' then known()[name]=true;hook(name) end
   if HideUIPanel and UIPanelWindows and UIPanelWindows[name] then pcall(HideUIPanel,f) else pcall(f.Hide,f) end
  end
 end
 for name in pairs(UIPanelWindows or {}) do sweep(name) end
 for _,name in ipairs(WHO_WINDOWS) do sweep(name) end
 for _,name in ipairs(UISpecialFrames or {}) do sweep(name) end
end
local function lookup(name)
 if not readable(name,'string') or name=='' then return end
 if lastName==name and lastAt and GetTime()-lastAt<.5 then return end
 lastName,lastAt=name,GetTime()
 local display=name:match('^([^%-]+)') or name
 local first=display:match('^(%S+)') or display
 local k=key(name)
 local data=k and cache()[k]
 if data and validLevel(data.level) and type(data.seen)=='number' and time()-data.seen<900 then
  whoSay(display..' is level '..data.level..'.');return
 end
 local api=C_FriendList
 if not api or type(api.SendWho)~='function' then whoSay('/who is not available here.');return end
 whoPending={first=first:lower(),display=display,at=GetTime(),open=openWindows()}
 for _,n in ipairs(WHO_WINDOWS) do hook(n) end
 for n in pairs(known()) do hook(n) end
 hushUntil=GetTime()+3
 local ok,err=pcall(api.SendWho,'n-"'..first..'"')
 if ok then whoSay('who: '..display..'...') else whoPending=nil;whoSay('could not /who '..display..': '..tostring(err)) end
end
-- Answer from the /who result itself, wherever the game sends it (chat or the Who list).
function A.chatLevelWhoResult()
 local p=whoPending
 if not p or GetTime()-p.at>10 then return end
 local before=p.open
 closeNewWindows(before)
 if C_Timer and C_Timer.After then
  C_Timer.After(0,function() closeNewWindows(before) end)
  C_Timer.After(.2,function() closeNewWindows(before);hushUntil=0 end)
 else hushUntil=0 end
 local api=C_FriendList
 local count=api and A.safe(api.GetNumWhoResults)
 if not readable(count,'number') then return end
 for i=1,math.min(count,50) do
  local row=A.safe(api.GetWhoInfo,i)
  if readable(row,'table') and readable(row.fullName,'string') then
   local n=(row.fullName:match('^([^%-]+)') or row.fullName):lower()
   if n==p.first or n:match('^(%S+)')==p.first then
    remember(row.fullName,row.level)
    whoPending=nil
    whoSay(p.display..': level '..tostring(row.level)..(readable(row.classStr,'string') and (' '..row.classStr) or '')..(readable(row.area,'string') and (' - '..row.area) or ''))
    return
   end
  end
 end
 if count==0 then whoPending=nil;whoSay(p.display..': not found (offline?)') end
end
A.chatLevelLookup=lookup
-- Strangers, automatically. When someone whispers you (or you whisper them):
--  1. if they are anywhere near you, their level is read straight away;
--  2. otherwise they are queued, and the /who goes out on your very next click or keypress
--     (the game only allows /who from input, so it rides along on whatever you do next).
local function known(k)
 local d=k and cache()[k]
 return d and validLevel(d.level) and type(d.seen)=='number' and time()-d.seen<900
end
-- Someone near you who whispers (or whom you whisper) gets their level read straight away.
local function onWhisper(name,guid)
 if not readable(name,'string') or name=='' then return end
 local k=key(name)
 if not k or known(k) then return end
 if readable(guid,'string') and type(UnitTokenFromGUID)=='function' then
  local token=A.safe(UnitTokenFromGUID,guid)
  if readable(token,'string') then pcall(unit,token) end
 end
end
local function hookInput() end
-- Their Drustvar profile (drustvar.com/forever/character/us/first-last), ready to copy:
-- addons cannot open web pages, so the address is shown selected for Ctrl+C.
local linkBox
local function showProfile(name)
 local display=(name:match('^([^%-]+)') or name)
 local slug=display:lower():gsub('%s+','-'):gsub("[^%w%-]",'')
 local url='https://drustvar.com/forever/character/us/'..slug
 if not linkBox then
  local f=CreateFrame('Frame','ABRProfileLinkBox',UIParent,'BackdropTemplate')
  f:SetSize(460,92);f:SetPoint('CENTER',0,140);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
  f:SetBackdrop({bgFile='Interface\\ChatFrame\\ChatFrameBackground',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14,insets={left=4,right=4,top=4,bottom=4}})
  f:SetBackdropColor(.06,.05,.04,.96);f:SetBackdropBorderColor(.85,.64,.25,1)
  f.title=f:CreateFontString(nil,'OVERLAY','GameFontNormal');f.title:SetPoint('TOPLEFT',12,-10)
  f.hint=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');f.hint:SetPoint('TOPLEFT',12,-28);f.hint:SetText('Selected: press Ctrl+C, then paste it in your browser.')
  f.edit=CreateFrame('EditBox',nil,f,'InputBoxTemplate');f.edit:SetSize(430,22);f.edit:SetPoint('TOPLEFT',16,-48);f.edit:SetAutoFocus(false)
  f.edit:SetScript('OnEscapePressed',function() f:Hide() end);f.edit:SetScript('OnEnterPressed',function() f:Hide() end)
  f.edit:SetScript('OnEditFocusLost',function() f:Hide() end)
  local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',0,0)
  if UISpecialFrames then tinsert(UISpecialFrames,'ABRProfileLinkBox') end
  linkBox=f
 end
 linkBox.title:SetText(display..' on Drustvar')
 linkBox.edit:SetText(url);linkBox:Show();linkBox.edit:SetFocus();linkBox.edit:HighlightText()
end
-- Right-click a player (chat name, portrait, party frame) -> "Who is this?" sends /who for
-- just them. The game prints "Name: Level N Race Class - Zone"; their lines then show the level.
if Menu and type(Menu.ModifyMenu)=='function' then
 local function addWho(owner,root,ctx)
  if not enabled() or type(ctx)~='table' then return end
  local name=ctx.name
  if not readable(name,'string') or name=='' then return end
  if readable(ctx.server,'string') and ctx.server~='' and not name:find('-',1,true) then name=name..'-'..ctx.server end
  pcall(root.CreateDivider,root)
  root:CreateButton('Who is this? (/who)',function() pcall(lookup,name) end)
  root:CreateButton('Drustvar profile link',function() pcall(showProfile,name) end)
 end
 for _,tag in ipairs({'MENU_UNIT_FRIEND','MENU_UNIT_PLAYER','MENU_UNIT_PARTY','MENU_UNIT_RAID_PLAYER','MENU_UNIT_CHAT_ROSTER','MENU_UNIT_COMMUNITIES_GUILD_MEMBER','MENU_UNIT_GUILD'}) do
  pcall(Menu.ModifyMenu,tag,addWho)
 end
end
-- Learn levels from the /who lines the game prints (system messages with a player link).
local function learnWho(_,_,msg)
 if readable(msg,'string') then
  local name=msg:match('|Hplayer:([^:|]+)')
  local lv=msg:match('[Ll]evel (%d+)') or msg:match('[Ll]vl%.? (%d+)')
  if name and lv then remember(name,tonumber(lv)) end
  -- Short /who results come back as these chat lines instead of the who list:
  -- answer our right-click lookup from them too (so it also reaches the Party tab).
  local p=whoPending
  if p and GetTime()-p.at<=10 then
   local plain=msg:gsub('|H.-|h(.-)|h','%1'):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
   local who,rest=plain:match('^%[?([^%]:]+)%]?: (Level %d+.*)$')
   if who then
    local n=(who:match('^([^%-]+)') or who):lower()
    if n==p.first or n:match('^(%S+)')==p.first then
     whoPending=nil
     whoSay(p.display..': '..rest:gsub('^Level','level'))
    end
   elseif plain:match('^0 players? total') then
    whoPending=nil;whoSay(p.display..': not found (offline?)')
   end
  end
 end
 return false
end
-- No chat message filter: adding one from an addon taints the game's chat code for every
-- message (whispers broke with "secret string ... tainted by ABR"). /who lines are read
-- from ABR's own event frame instead.
local events=CreateFrame('Frame')
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED',
 'PLAYER_TARGET_CHANGED','UPDATE_MOUSEOVER_UNIT','PLAYER_FOCUS_CHANGED','GROUP_ROSTER_UPDATE',
 'UNIT_LEVEL','NAME_PLATE_UNIT_ADDED','FRIENDLIST_UPDATE','WHO_LIST_UPDATE','GUILD_ROSTER_UPDATE',
 'CLUB_MEMBER_UPDATED','CLUB_MEMBER_ADDED','UPDATE_CHAT_WINDOWS','UPDATE_FLOATING_CHAT_WINDOWS'}) do
 pcall(events.RegisterEvent,events,event)
end
pcall(events.RegisterEvent,events,'CHAT_MSG_WHISPER');pcall(events.RegisterEvent,events,'CHAT_MSG_WHISPER_INFORM');pcall(events.RegisterEvent,events,'CHAT_MSG_SYSTEM')
events:SetScript('OnEvent',function(_,event,arg,...)
 if not A.ready or not ABRDB then return end
 if event=='CHAT_MSG_SYSTEM' then pcall(learnWho,nil,event,arg);return end
 if event=='CHAT_MSG_WHISPER' or event=='CHAT_MSG_WHISPER_INFORM' then
  if enabled() and not restricted() then local guid=select(11,...);pcall(onWhisper,select(1,...),guid) end
  return
 end
 if event=='UPDATE_CHAT_WINDOWS' or event=='UPDATE_FLOATING_CHAT_WINDOWS' then
  installAll();pcall(hookInput);if C_Timer and C_Timer.After then C_Timer.After(0,installAll) end;return
 end
 if event=='PLAYER_LOGIN' or event=='PLAYER_ENTERING_WORLD' or event=='PLAYER_REGEN_ENABLED' then
  A.chatLevelsRefresh();pcall(hookInput);return
 end
 if not enabled() or restricted() then return end
 if event=='PLAYER_TARGET_CHANGED' then pcall(unit,'target')
 elseif event=='UPDATE_MOUSEOVER_UNIT' then pcall(unit,'mouseover')
 elseif event=='PLAYER_FOCUS_CHANGED' then pcall(unit,'focus')
 elseif event=='GROUP_ROSTER_UPDATE' then pcall(group)
 elseif event=='UNIT_LEVEL' or event=='NAME_PLATE_UNIT_ADDED' then
  if readable(arg,'string') then pcall(unit,arg) end
 elseif event=='WHO_LIST_UPDATE' then pcall(friendData,true);pcall(A.chatLevelWhoResult)
 elseif event=='FRIENDLIST_UPDATE' then pcall(friendData,false)
 else pcall(guild) end
end)
-- Periodic refresh keeps long-lived party members' levels current, bounds the
-- saved cache, and discovers late-created whisper windows.
local elapsed=0
events:SetScript('OnUpdate',function(_,dt)
 elapsed=elapsed+dt
 if elapsed<30 then return end
 elapsed=0
 if A.ready and not A.combat() then A.chatLevelsRefresh() end
end)
