-- Murphy's Bank 0.0.14: matching inventory views and explicit native lifecycle.
local function safe(v) if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return nil end return v end
local function db() MurphysBagsDB=MurphysBagsDB or {}; MurphysBagsDB.bankCache=MurphysBagsDB.bankCache or {}; return MurphysBagsDB.bankCache end
local function key() return GetRealmName()..' / '..UnitName('player') end
local function locked(id) return MurphysBagsDB and MurphysBagsDB.protectedItems and MurphysBagsDB.protectedItems[id]==true end
local function money(v, compact)
    if not v then return "--" end
    v=math.floor(v+0.5)
    if compact then
        local parts={}
        local g,s,c=math.floor(v/10000),math.floor(v%10000/100),v%100
        local base="Interface\\AddOns\\MurphysMarket\\Media\\Coin"
        local function add(n,coin)
            if n>0 then parts[#parts+1]=tostring(n).."|T"..base..coin..":12:12:0:0|t" end
        end
        add(g,"Gold"); add(s,"Silver"); add(c,"Copper")
        return #parts>0 and table.concat(parts," ") or "--"
    end
    return string.format("%d|TInterface\\AddOns\\MurphysMarket\\Media\\CoinGold:12:12:0:0|t %02d|TInterface\\AddOns\\MurphysMarket\\Media\\CoinSilver:12:12:0:0|t %02d|TInterface\\AddOns\\MurphysMarket\\Media\\CoinCopper:12:12:0:0|t",math.floor(v/10000),math.floor(v%10000/100),v%100)
end
local f=CreateFrame('Frame','MurphysBankFrame',UIParent,'BackdropTemplate')
f:SetSize(840,548); f:SetPoint('LEFT',UIParent,'LEFT',12,0); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:Hide()
f:SetBackdrop({bgFile='Interface\\ChatFrame\\ChatFrameBackground',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=16,insets={left=4,right=4,top=4,bottom=4}}); f:SetBackdropColor(.075,.065,.05,.98); f:SetBackdropBorderColor(.65,.49,.24,1)
local function label(parent,x,y,w,h,t,align,style) local a=parent:CreateFontString(nil,'OVERLAY',style or 'GameFontHighlightSmall'); a:SetPoint('TOPLEFT',x,y); a:SetSize(w,h); a:SetJustifyH(align or 'LEFT'); a:SetWordWrap(false); a:SetText(t or ''); return a end
local function button(x,y,w,h,t,fn) local b=CreateFrame('Button',nil,f,'UIPanelButtonTemplate'); b:SetPoint('TOPLEFT',x,y); b:SetSize(w,h); b:SetText(t); b:SetScript('OnClick',fn); return b end
local title=label(f,16,-7,700,28,"Murphy's Bank  |  Inventory",nil,'GameFontNormalLarge')
local bankTheme=MurphysWindowThemes.Alliance
local function applyBankTheme()
 bankTheme=MurphysWindowColors()
 f:SetBackdropColor(unpack(bankTheme.bg)); f:SetBackdropBorderColor(unpack(bankTheme.border)); title:SetTextColor(unpack(bankTheme.color))
end
local drag=CreateFrame('Frame',nil,f); drag:SetPoint('TOPLEFT',12,-4); drag:SetSize(770,30); drag:EnableMouse(true); drag:RegisterForDrag('LeftButton'); drag:SetScript('OnDragStart',function() if not InCombatLockdown() then f:StartMoving() end end); drag:SetScript('OnDragStop',function() f:StopMovingOrSizing(); local x,y=f:GetCenter(); if x and y then db().windowPosition={x=x-UIParent:GetWidth()/2,y=y-UIParent:GetHeight()/2} end end)
local close=CreateFrame('Button',nil,f,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT',-3,-3)
local search=CreateFrame('EditBox',nil,f,'InputBoxTemplate'); search:SetPoint('TOPLEFT',18,-43); search:SetSize(255,25); search:SetAutoFocus(false); search:SetScript('OnEscapePressed',function(self) self:ClearFocus() end); search:SetScript('OnEnterPressed',function(self) self:ClearFocus() end)
local status=label(f,16,-78,382,22,'',nil,'GameFontNormal'); local footer=label(f,16,-508,650,28,''); footer:ClearAllPoints(); footer:SetPoint('BOTTOMLEFT',16,12)
local list=CreateFrame('Frame',nil,f); list:SetPoint('TOPLEFT',15,-130); list:SetSize(790,368); list:EnableMouseWheel(true)
local live,nativeMode,closing=false,false,false
local nativeState,generation=nil,0
local function restoreNative()
 if not nativeState then return end
 local s=nativeState; nativeState=nil; pcall(s.frame.SetAlpha,s.frame,s.alpha)
end
local function suppressNative()
 if nativeMode or closing or not live or not f:IsShown() or InCombatLockdown() or not BankFrame or not BankFrame:IsShown() then return end
 if not nativeState then nativeState={frame=BankFrame,alpha=BankFrame:GetAlpha()} end
 if not pcall(BankFrame.SetAlpha,BankFrame,0) then restoreNative(); print("Murphy's Bank: native visual suppression unavailable.") end
end
local function showNative()
 if not live or InCombatLockdown() then return end
 generation=generation+1; nativeMode=true; restoreNative(); f:Hide()
end
local function closeBank()
 if not live then f:Hide(); return end
 if InCombatLockdown() then return end
 generation=generation+1; closing=true
 -- Close the active session using the normal client close path, not opacity.
 local ok=false
 if type(CloseBankFrame)=='function' then ok=pcall(CloseBankFrame) end
 if (not ok or (BankFrame and BankFrame:IsShown())) and BankFrame and BankFrame:IsShown() then
  if BankFrame.CloseButton and BankFrame.CloseButton.Click then pcall(BankFrame.CloseButton.Click,BankFrame.CloseButton) end
  if BankFrame:IsShown() then pcall(BankFrame.Hide,BankFrame) end
 end
 closing=false
 if BankFrame and BankFrame:IsShown() then print("Murphy's Bank: close unavailable; use Native bank."); return end
 live=false; restoreNative(); f:Hide()
end
close:SetScript('OnClick',closeBank)
local rows,records,headers,controls={},{},{},{}
local offset,sort,asc,lockMode=0,'name',true,0
local grouped,mode=true,'details'
local categories={{'Armor',57},{'Weapon',66},{'Craft',55},{'Trade',55},{'Misc',51},{'Quest',55},{'Recipe',61},{'etc',42}}
local hidden,solo={},nil
local render,refresh
local lockPath='Interface\\AddOns\\MurphysMarket\\Media\\Lock'
local lockLabels={[0]='All items',[1]='Unlocked only',[2]='Locked only'}
local function cat(id) return ({[4]='Armor',[2]='Weapon',[5]='Craft',[19]='Craft',[7]='Trade',[15]='Misc',[12]='Quest',[9]='Recipe'})[id] or 'etc' end
local function visible(c) return solo and c==solo or not solo and not hidden[c] end
local function changeCategory(c) if solo==c then solo=nil; hidden[c]=nil elseif solo then solo=c elseif hidden[c] then solo=c else hidden[c]=true end; offset=0; refresh() end
local x=401
for _,s in ipairs(categories) do local c,w=s[1],s[2]; local b=CreateFrame('Button',nil,f); b:SetPoint('TOPLEFT',x,-79); b:SetSize(w,22); local mark=b:CreateTexture(nil,'ARTWORK'); mark:SetPoint('LEFT',0,0); mark:SetSize(11,11); local name=label(b,14,0,w-14,22,c,nil,'GameFontNormalSmall'); b:SetScript('OnClick',function() changeCategory(c) end); controls[#controls+1]={cat=c,mark=mark,name=name}; x=x+w end
local ib=button(290,-43,85,25,'Icons',function() mode='icons'; offset=0; refresh() end)
local dt=button(380,-43,85,25,'Details',function() mode='details'; offset=0; refresh() end)
local cb=button(475,-43,122,25,'Load filter...',function() end)
MurphysFilterPresets(cb,'Bank',function()
 return {hidden=hidden,solo=solo,query=search:GetText(),sort=sort,asc=asc,grouped=grouped,mode=mode,lockMode=lockMode}
end,function(p)
 hidden=p.hidden or {}; solo=p.solo; sort=p.sort; asc=p.asc; grouped=p.grouped; mode=p.mode; lockMode=p.lockMode; offset=0; search:SetText(p.query or ''); search:ClearFocus(); refresh()
end,{hidden={},query='',sort='name',asc=true,grouped=true,mode='details',lockMode=0})
local gb=button(635,-43,80,25,'Group: On',function() grouped=not grouped; offset=0; refresh() end)
button(719,-43,66,25,'Refresh',function() refresh() end)
local nb=button(680,-510,128,25,'Native bank',showNative); nb:ClearAllPoints(); nb:SetPoint('BOTTOMRIGHT',-32,13)
local lock=button(15,-105,24,23,'',function(_,which) if InCombatLockdown() then return end; if which=='RightButton' then StaticPopup_Show('MURPHY_UNLOCK_ALL') else lockMode=(lockMode+1)%3; offset=0; refresh() end end); lock:RegisterForClicks('LeftButtonUp','RightButtonUp')
local li=lock:CreateTexture(nil,'ARTWORK'); li:SetPoint('CENTER'); li:SetSize(14,16)
lock:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:AddLine(lockLabels[lockMode]); GameTooltip:AddLine('Left: cycle filters | Right: unlock all',1,1,1,true); GameTooltip:Show() end); lock:SetScript('OnLeave',function() GameTooltip:Hide() end)
local specs={{'name','Name',34,350},{'qty','Qty',388,42},{'kind','Type',434,140},{'price','Market/unit',578,100},{'vendor','Vendor/unit',682,104}}
for _,s in ipairs(specs) do local k=s[1]; local b=button(15+s[3],-105,s[4],23,s[2],function() if sort==k then asc=not asc else sort=k; asc=k=='name' or k=='kind' end; offset=0; refresh() end); headers[#headers+1]={b=b,key=k,caption=s[2]} end
local scroll=CreateFrame('Slider',nil,f); scroll:SetOrientation('VERTICAL'); scroll:SetPoint('TOPLEFT',list,'TOPRIGHT',6,0); scroll:SetPoint('BOTTOMLEFT',list,'BOTTOMRIGHT',6,0); scroll:SetWidth(16); scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true); scroll:SetThumbTexture('Interface\\Buttons\\UI-ScrollBar-Knob'); scroll:GetThumbTexture():SetSize(16,24)
local syncing=false
local function scan()
 if not live or InCombatLockdown() or not C_Container then return end
 local list={}; local slots=0; local skipped=0
 local ids={Enum and Enum.BagIndex and Enum.BagIndex.Bank or BANK_CONTAINER or -1}; local n=NUM_BAG_SLOTS or 4; local count=NUM_BANKBAGSLOTS or 7
 local first=Enum and Enum.BagIndex and Enum.BagIndex.BankBag_1 or n+1
 if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag and first==Enum.BagIndex.ReagentBag then first=first+1 end
 for i=first,first+count-1 do ids[#ids+1]=i end
 for _,bag in ipairs(ids) do
  local ok,num=pcall(C_Container.GetContainerNumSlots,bag); num=ok and safe(num) or nil
  if type(num)=='number' then slots=slots+num; for slot=1,num do
   local good,info=pcall(C_Container.GetContainerItemInfo,bag,slot)
   if good and safe(info) and type(info)=='table' and (not canaccesstable or canaccesstable(info)) then
    local id,qty,link=safe(info.itemID),safe(info.stackCount),safe(info.hyperlink)
    if type(id)=='number' and type(qty)=='number' and qty>0 then
     local name,_,rarity,_,_,kind,_,_,_,icon,vendor,class=C_Item.GetItemInfo(link or id)
     list[#list+1]={id=id,qty=qty,link=link,name=safe(name) or (link and link:match('%[(.-)%]')) or ('Item '..id),kind=safe(kind) or 'Unknown',category=cat(safe(class)),vendor=safe(vendor),icon=safe(info.iconFileID) or safe(icon),quality=safe(info.quality) or safe(rarity),bound=safe(info.isBound),bag=bag,slot=slot}
    else skipped=skipped+1 end
   elseif not good or not safe(info) and info~=nil then skipped=skipped+1 end
  end end
 end
 if slots>0 then db()[key()]={items=list,slots=slots,skipped=skipped,timestamp=time()} end
end

local function visibleLines() return math.max(1,math.floor((f:GetHeight()-180)/(mode=='details' and 23 or 60))) end
local function limit() local n=visibleLines(); return mode=='details' and math.max(0,#records-n) or math.max(0,math.ceil(#records/14)-n) end
refresh=function()
 if live and not InCombatLockdown() then pcall(scan) end
 local cache=db()[key()]; records={}; local by={}; local q=search:GetText():lower(); local market=MurphysMarketDB and MurphysMarketDB.markets and MurphysMarketDB.markets[GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown')]
 for _,r in ipairs(cache and cache.items or {}) do
  if (lockMode==0 or lockMode==1 and not locked(r.id) or lockMode==2 and locked(r.id)) and visible(r.category) and r.name:lower():find(q,1,true) then
   local k=grouped and mode=='details' and r.category~='Armor' and r.category~='Weapon' and type(r.link)=='string' and type(r.bound)=='boolean' and tostring(r.bound)..r.link or nil; local a=k and by[k]
   if a then a.qty=a.qty+r.qty else a={}; for x,v in pairs(r) do a[x]=v end; a.stackQty=r.qty; local m=market and market.items and market.items[r.id]; a.price=r.bound==false and m and m.medianBuyout or nil; if type(a.price)~='number' or a.price<=0 then a.price=nil end; records[#records+1]=a; if k then by[k]=a end end
  end
 end
 table.sort(records,function(a,b) local x,y=a[sort],b[sort]; if x==nil or y==nil then if x~=nil then return true elseif y~=nil then return false end elseif x~=y then if asc then return x<y else return x>y end end; if a.bag~=b.bag then return a.bag<b.bag end; return a.slot<b.slot end)
 status:SetText(cache and ((live and 'Bank open' or 'Cached')..' | '..date('%m/%d %H:%M',cache.timestamp)..' | '..#cache.items..' stacks / '..cache.slots..' slots') or 'No bank snapshot. Visit a banker.')
 render()
end
function MurphysBankRefresh() if f:IsShown() and not InCombatLockdown() then refresh() end end
local function scrollBy(d) offset=offset-d*(mode=='details' and 3 or 1); render() end
local function action(self,which)
 local r=self.record; if not r then return end
 if MurphysTryDressUp(r.link,which) then return end
 if which=='LeftButton' and IsShiftKeyDown and IsShiftKeyDown() then if r.link then MurphysInsertLink(r.link) end; return end
 if which~='RightButton' or not live or nativeMode or InCombatLockdown() or not BankFrame or not BankFrame:IsShown() or not GetCursorInfo or GetCursorInfo() or (SpellIsTargeting and SpellIsTargeting()) then return end
 if (MailFrame and MailFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown()) or (MerchantFrame and MerchantFrame:IsShown()) or (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return end
 local ok,info=pcall(C_Container.GetContainerItemInfo,r.bag,r.slot); if not ok or not safe(info) or type(info)~='table' or (canaccesstable and not canaccesstable(info)) or safe(info.itemID)~=r.id or safe(info.stackCount)~=r.stackQty or safe(info.hyperlink)~=r.link or safe(info.isLocked)~=false then print("Murphy's Bank: stack changed; refresh first."); return end
 if IsShiftKeyDown and IsShiftKeyDown() then local snapshot={bag=r.bag,slot=r.slot,id=r.id,qty=r.stackQty,link=r.link}; local token=generation; MurphysQuantityPrompt(snapshot.qty,r.name,function(n) if live and not nativeMode and generation==token then MurphysBankSplitTransfer(snapshot,n,true) end end); return end
 if not pcall(C_Container.UseContainerItem,r.bag,r.slot) then print("Murphy's Bank: withdraw using native bank.") end
end
local function makeRow()
 local b=CreateFrame('Button',nil,list); b:RegisterForClicks('LeftButtonUp','RightButtonUp'); b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight'); b.bg=b:CreateTexture(nil,'BACKGROUND'); b.bg:SetAllPoints(); b.icon=b:CreateTexture(nil,'ARTWORK'); b.cells={}
 for j,s in ipairs(specs) do b.cells[j]=label(b,s[3],0,s[4],23,'',(j==1 or j==3) and 'LEFT' or 'RIGHT') end
 b.count=label(b,0,0,50,18,'','RIGHT'); b.count:ClearAllPoints(); b.count:SetPoint('BOTTOMRIGHT',-4,2)
 local l=CreateFrame('Button',nil,b); l:SetFrameLevel(b:GetFrameLevel()+3); l:RegisterForClicks('LeftButtonUp'); b.lock=l; l.icon=l:CreateTexture(nil,'ARTWORK'); l.icon:SetPoint('CENTER'); l.icon:SetSize(12,14)
 l:SetScript('OnClick',function() local r=b.record; if not r or InCombatLockdown() or (GetCursorInfo and GetCursorInfo()) or (SpellIsTargeting and SpellIsTargeting()) then return end; MurphysBagsDB.protectedItems=MurphysBagsDB.protectedItems or {}; MurphysBagsDB.protectedItems[r.id]=not locked(r.id) or nil; refresh(); if MurphysBagsRefresh then MurphysBagsRefresh() end end)
 l:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); if b.record then GameTooltip:AddLine(locked(b.record.id) and 'Protected - click to unlock' or 'Unprotected - click to lock'); GameTooltip:AddLine('Applies to all copies of this item.',1,1,1,true) end; GameTooltip:Show() end); l:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:SetScript('OnEnter',function(self) local r=self.record; if r and r.link then GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetHyperlink(r.link); GameTooltip:AddLine('Murphy Market / unit: '..money(r.price,true)); GameTooltip:AddLine('Bank quantity shown: '..r.qty); GameTooltip:Show() end end); b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:SetScript('OnClick',action); b:EnableMouseWheel(true); b:SetScript('OnMouseWheel',function(_,d) scrollBy(d) end); l:EnableMouseWheel(true); l:SetScript('OnMouseWheel',function(_,d) scrollBy(d) end)
 return b
end
render=function()
 applyBankTheme()
 local details=mode=='details'; offset=math.max(0,math.min(offset,limit())); syncing=true; scroll:SetMinMaxValues(0,math.max(1,limit())); scroll:SetValue(offset); scroll:SetShown(limit()>0); syncing=false
 list:SetHeight(f:GetHeight()-180)
 local count,start=visibleLines()*(details and 1 or 14),details and offset or offset*14
 li:SetTexture(lockPath..(lockMode==2 and 'Closed' or 'Open')); li:SetVertexColor(lockMode~=0 and 1 or .65,lockMode~=0 and .85 or .65,lockMode==2 and .2 or .65)
 for _,h in ipairs(headers) do h.b:SetShown(details); h.b:SetText(h.caption..(sort==h.key and (asc and ' ^' or ' v') or '')) end
 for i=1,count do local b=rows[i] or makeRow(); rows[i]=b; b:ClearAllPoints(); b.icon:ClearAllPoints(); b.lock:ClearAllPoints()
  if details then b:SetPoint('TOPLEFT',0,-(i-1)*23); b:SetSize(790,23); b.icon:SetPoint('LEFT',15,0); b.icon:SetSize(17,17); b.lock:SetPoint('LEFT',0,0); b.lock:SetSize(14,22)
  else b:SetPoint('TOPLEFT',(i-1)%14*56,-math.floor((i-1)/14)*60); b:SetSize(52,52); b.icon:SetPoint('LEFT',4,0); b.icon:SetSize(44,44); b.lock:SetPoint('TOPRIGHT',-1,-1); b.lock:SetSize(17,19) end
  local r=records[start+i]; b.record=r; b:SetShown(r~=nil)
  if r then b.bg:SetColorTexture(bankTheme.row[1],bankTheme.row[2],bankTheme.row[3],details and (i%2==0 and .6 or .24) or .85); b.icon:SetTexture(r.icon or 134400); b.lock.icon:SetTexture(lockPath..(locked(r.id) and 'Closed' or 'Open')); b.lock.icon:SetVertexColor(locked(r.id) and 1 or .55,locked(r.id) and .85 or .55,locked(r.id) and .2 or .55)
   local vals={r.name,tostring(r.qty),r.kind,money(r.price,true),money(r.vendor,true)}; for j,c in ipairs(b.cells) do c:SetShown(details); c:SetText(vals[j]); c:SetTextColor(1,1,1) end; local q=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality or -1]; if q then b.cells[1]:SetTextColor(q.r,q.g,q.b) end; b.count:SetShown(not details); b.count:SetText(r.qty>1 and r.qty or '')
  end
 end
 for i=count+1,#rows do rows[i].record=nil; rows[i]:Hide() end
 for _,c in ipairs(controls) do if solo==c.cat then c.mark:SetColorTexture(.25,.85,.95,1); c.name:SetTextColor(.25,.85,.95) elseif visible(c.cat) then c.mark:SetColorTexture(1,.78,.12,1); c.name:SetTextColor(1,.78,.12) else c.mark:SetColorTexture(.3,.3,.3,1); c.name:SetTextColor(.55,.55,.55) end end
 cb:MurphyPresetUpdate(); gb:SetText(grouped and 'Group: On' or 'Group: Off'); gb:SetEnabled(details); dt:SetText(details and 'Details *' or 'Details'); ib:SetText(details and 'Icons' or 'Icons *'); nb:SetShown(live)
 footer:SetText(#records..' visible rows | '..lockLabels[lockMode]..(live and ' | Right-click: withdraw' or ' | Cached view (read-only)'))
end
function MurphysBankApplyTheme()
 if InCombatLockdown() then return end
 applyBankTheme(); if f:IsShown() then render() end
end
search:SetScript('OnTextChanged',function() offset=0; refresh() end); scroll:SetScript('OnValueChanged',function(_,v) if not syncing then offset=math.floor(v+.5); render() end end); list:SetScript('OnMouseWheel',function(_,d) scrollBy(d) end)
local function placeWindows() local pos=db().windowPosition; f:ClearAllPoints(); if pos and type(pos.x)=='number' and type(pos.y)=='number' then f:SetPoint('CENTER',UIParent,'CENTER',pos.x,pos.y) else f:SetPoint('LEFT',UIParent,'LEFT',12,0) end end
local e=CreateFrame('Frame'); for _,v in ipairs({'BANKFRAME_OPENED','BANKFRAME_CLOSED','PLAYERBANKSLOTS_CHANGED','BAG_UPDATE_DELAYED','GET_ITEM_INFO_RECEIVED','PLAYER_REGEN_ENABLED'}) do pcall(e.RegisterEvent,e,v) end
e:SetScript('OnEvent',function(_,event)
 if event=='BANKFRAME_OPENED' and MurphysBankNeedsNative and MurphysBankNeedsNative() then
  -- Bank not set up yet: leave Blizzard's bank completely alone so Purchase works.
  generation=generation+1; live=true; nativeMode=true; closing=false; f:Hide(); f.firstVisit=true
  print("Murphy's Bank: first visit on this character uses the normal bank. Murphy's Bank takes over from your next visit.")
 elseif event=='BANKFRAME_OPENED' then generation=generation+1; local token=generation; live=true; nativeMode=false; closing=false; placeWindows(); f:Show(); refresh(); suppressNative(); if C_Timer and C_Timer.After then C_Timer.After(0,function() if live and generation==token then suppressNative() end end); C_Timer.After(.3,function() if live and generation==token then refresh(); suppressNative() end end) end
 elseif event=='BANKFRAME_CLOSED' then if f.firstVisit then f.firstVisit=nil; if MurphysBankMarkVisited then MurphysBankMarkVisited() end end; generation=generation+1; live=false; nativeMode=false; closing=false; restoreNative(); f:Hide()
 elseif event=='PLAYER_REGEN_ENABLED' then MurphysBankApplyTheme()
 elseif event=='GET_ITEM_INFO_RECEIVED' and C_Timer and C_Timer.After then
  -- Item data arrives one item at a time; redraw once for the whole batch.
  if live and f:IsShown() and not f.itemRefreshQueued then
   f.itemRefreshQueued=true
   C_Timer.After(.2,function() f.itemRefreshQueued=false; if live and f:IsShown() and not InCombatLockdown() then refresh() end end)
  end
 elseif live and f:IsShown() and not InCombatLockdown() then refresh() end
end)
MurphysWindowResize(f,'bank',340,548,function() if f:IsShown() then render() end end,function() local x,y=f:GetCenter(); if x and y then db().windowPosition={x=x-UIParent:GetWidth()/2,y=y-UIParent:GetHeight()/2} end end)
SLASH_MURPHYSBANK1='/mbank'; SlashCmdList.MURPHYSBANK=function() if InCombatLockdown() then return end; if f:IsShown() then closeBank() else nativeMode=false; placeWindows(); f:Show(); refresh(); if live then suppressNative() end end end
SLASH_MURPHYSBANKNATIVE1='/mbanknative'; SlashCmdList.MURPHYSBANKNATIVE=showNative
