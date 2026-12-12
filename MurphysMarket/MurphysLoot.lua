-- Murphy's Loot Advisor 0.0.8. Independent of bag display filters.
local function public(v)
 return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
local function readable(t) return public(t) and type(t)=='table' and (not canaccesstable or canaccesstable(t)) end
local function money(v)
    if type(v)~="number" then return "--" end
    v=math.floor(v+0.5)
    do
        local parts={}
        local g,s,c=math.floor(v/10000),math.floor(v%10000/100),v%100
        local base="Interface\\AddOns\\MurphysMarket\\Media\\Coin"
        local function add(n,coin)
            if n>0 then parts[#parts+1]=tostring(n).."|T"..base..coin..":12:12:0:0|t" end
        end
        add(g,"Gold"); add(s,"Silver"); add(c,"Copper")
        return #parts>0 and table.concat(parts," ") or "0|T"..base.."Copper:12:12:0:0|t"
    end
end
local function locked(id) return MurphysBagsDB and MurphysBagsDB.protectedItems and MurphysBagsDB.protectedItems[id]==true end
local function enabled() return not MurphysMarketDB or MurphysMarketDB.lootAdvisorEnabled~=false end
local function bagRange() return NUM_BAG_SLOTS or 4 end
local function candidate(bag,slot)
 local i=C_Container.GetContainerItemInfo(bag,slot)
 if not readable(i) then return end
 for _,k in ipairs({'itemID','stackCount','hyperlink','isLocked','hasLoot','isReadable','isBound'}) do if not public(i[k]) then return end end
 local id,qty,link=i.itemID,i.stackCount,i.hyperlink
 if type(id)~='number' or type(qty)~='number' or qty<1 or type(link)~='string' or i.isLocked~=false or locked(id) or i.hasLoot~=false or i.isReadable~=false then return end
 local name,_,quality,_,_,_,_,_,_,icon,vendor,class=C_Item.GetItemInfo(link)
 if not public(name) or not public(quality) or not public(vendor) or not public(class) or not public(icon) then return end
 if type(name)~='string' or type(vendor)~='number' or vendor<=0 or type(class)~='number' or type(quality)~='number' or quality>1 then return end
 -- Only common/poor consumables, trade goods and miscellaneous items. No gear, recipes, quest items or containers.
 if class~=0 and class~=7 and class~=15 then return end
 if not C_Container.GetContainerItemQuestInfo then return end
 local q=C_Container.GetContainerItemQuestInfo(bag,slot)
 if not readable(q) or not public(q.isQuestItem) or not public(q.questID) or not public(q.isActive) or q.isQuestItem or q.questID or q.isActive then return end
 local guid
 if ItemLocation and C_Item.GetItemGUID then guid=C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag,slot)); if not public(guid) or type(guid)~='string' or guid=='' then guid=nil end end
 local db=MurphysMarketDB; local m=db and db.markets and db.markets[GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown')]; m=m and m.items and m.items[id]
 local market=i.isBound==false and m and m.medianBuyout or nil
 if type(market)~='number' or market<=0 then market=nil end
 return {bag=bag,slot=slot,id=id,qty=qty,link=link,name=name,icon=icon,vendor=vendor,total=vendor*qty,market=market,guid=guid}
end
local function scan()
 local rows,free={},0; local known=false
 for bag=0,bagRange() do
  local n=C_Container.GetContainerNumSlots(bag)
  if not public(n) or type(n)~='number' then return end
  if n>0 then
   local f,family=C_Container.GetContainerNumFreeSlots(bag)
   if not public(f) or not public(family) or type(f)~='number' or type(family)~='number' then return end
   if family==0 then
    known=true; free=free+f
    for slot=1,n do local ok,r=pcall(candidate,bag,slot); if ok and r then rows[#rows+1]=r end end
   end
  end
 end
 if not known then return end
 return rows,free
end
local frame=CreateFrame('Frame','MurphysLootAdvisorFrame',UIParent,'BackdropTemplate')
frame:SetSize(502,278); frame:SetFrameStrata('DIALOG'); frame:SetClampedToScreen(true); frame:EnableMouse(true)
frame:SetBackdrop({bgFile='Interface\\ChatFrame\\ChatFrameBackground',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=16,insets={left=4,right=4,top=4,bottom=4}}); frame:Hide()
local function label(x,y,w,h,t,align)
 local f=frame:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); f:SetPoint('TOPLEFT',x,y); f:SetSize(w,h); f:SetJustifyH(align or 'LEFT'); f:SetText(t or ''); return f
end
local title=label(12,-8,435,20,"Murphy's Loot Advisor")
local status=label(12,-31,455,18,''); local hint=label(12,-50,455,28,'Lowest vendor price first. Whole stacks free one slot.')
local function button(x,y,w,h,text,fn)
 local b=CreateFrame('Button',nil,frame,'UIPanelButtonTemplate'); b:SetPoint('TOPLEFT',x,y); b:SetSize(w,h); b:SetText(text); b:SetScript('OnClick',fn); return b
end
local session,suppressed,pending=false,false,nil
local generation=0
local intended,retryJob,retrying=nil,nil,false
local manualNeeded,lastResult=false,"No automatic pickup attempted."
local rows,offset,sortKey,ascending={},0,'vendor',true
local refresh,draw,stopRetry
local ROW_TOP,ROW_HEIGHT,BOTTOM_SPACE=96,25,32
local function visibleRows() return math.max(1,math.floor((frame:GetHeight()-ROW_TOP-BOTTOM_SPACE)/ROW_HEIGHT)) end
local function scrollLimit() return math.max(0,#rows-visibleRows()) end
local popupKey='MURPHY_LOOT_DISCARD'
local popupPositions={}
local function restorePopup(p)
 local old=popupPositions[p]; if not old then return end
 popupPositions[p]=nil
 p:ClearAllPoints(); for _,point in ipairs(old) do p:SetPoint(unpack(point,1,5)) end
end
local function cancel()
 pending=nil; if StaticPopup_Hide then StaticPopup_Hide(popupKey) end
end
local function close() suppressed=true; if stopRetry then stopRetry() end; cancel(); frame:Hide() end
frame:SetScript('OnHide',cancel)
button(472,-5,24,22,'X',close)
status:SetWidth(350)
local count=label(365,-31,125,18,'','RIGHT')
local scroll=CreateFrame('Slider',nil,frame)
scroll:SetOrientation('VERTICAL'); scroll:SetPoint('TOPRIGHT',-7,-ROW_TOP); scroll:SetPoint('BOTTOMRIGHT',-7,BOTTOM_SPACE)
scroll:SetWidth(16); scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true)
scroll:SetThumbTexture('Interface\\Buttons\\UI-ScrollBar-Knob'); scroll:GetThumbTexture():SetSize(16,24)
local track=scroll:CreateTexture(nil,'BACKGROUND'); track:SetAllPoints(); track:SetColorTexture(0,0,0,.35)
local syncing=false
local widgets={}
local function hideRowTooltip()
 for _,w in ipairs(widgets) do if GameTooltip:IsOwned(w.b) then GameTooltip:Hide(); break end end
end
local function scrollTo(v)
 v=math.max(0,math.min(scrollLimit(),math.floor(v+.5)))
 if v==offset then return end
 cancel(); hideRowTooltip(); offset=v; draw()
end
local function wheel(_,delta) scrollTo(offset-delta*3) end
frame:EnableMouseWheel(true); frame:SetScript('OnMouseWheel',wheel)
scroll:EnableMouseWheel(true); scroll:SetScript('OnMouseWheel',wheel)
scroll:SetScript('OnValueChanged',function(_,v) if not syncing then scrollTo(v) end end)
local headers={}
for _,spec in ipairs({{'name','Name / quantity',12,178},{'market','Market/unit',194,104},{'vendor','Vendor/unit',302,104}}) do
 local key,caption,x,w=unpack(spec)
 local h=button(x,-75,w,20,caption,function()
  cancel(); hideRowTooltip(); if sortKey==key then ascending=not ascending else sortKey=key; ascending=true end
  offset=0; refresh()
 end)
 headers[#headers+1]={b=h,key=key,caption=caption}
end
local function actionSafe()
 if not session or not frame:IsShown() or InCombatLockdown() or not GetCursorInfo or not C_Item.DeleteItem then return false end
 local cursor=GetCursorInfo(); if not public(cursor) or cursor~=nil then return false end
 if (SpellIsTargeting and SpellIsTargeting()) or (SpellCanTargetItem and SpellCanTargetItem()) or (SpellCanTargetItemID and SpellCanTargetItemID()) then return false end
 return true
end
local function report(message) lastResult=message; print("Murphy's Loot Advisor: "..message) end
-- Identify loot by slot, exact link, quantity and source GUID/quantity set.
-- A fresh explicit click wins; otherwise quest first, then total cached market/vendor value.
local function retryEnabled() return not MurphysMarketDB or MurphysMarketDB.lootAdvisorRetry~=false end
local function lootIdentity(slot)
 if not session or type(slot)~='number' or not public(slot) or not GetLootSourceInfo or not GetLootSlotInfo then return end
 local link=GetLootSlotLink(slot); local _,name,qty,_,_,isLocked,isQuest,questID=GetLootSlotInfo(slot)
 if not public(isLocked) or isLocked==true then return end
 if not public(link) or not public(name) or not public(qty) or type(link)~='string' or not link:find('item:',1,true) or type(name)~='string' or type(qty)~='number' or qty<1 then return end
 local raw={GetLootSourceInfo(slot)}; local parts={}
 if #raw%2~=0 then return end
 for i=1,#raw,2 do
  local guid,n=raw[i],raw[i+1]
  if not public(guid) or not public(n) or type(guid)~='string' or guid=='' or type(n)~='number' or n<1 then return end
  parts[#parts+1]=guid..':'..n
 end
 table.sort(parts)
 local source=table.concat(parts,';')
 local snapshot
 if source=='' then
  -- Some loot slots return no source GUID. Bind to the entire unchanged loot list
  -- in this open session, in addition to the exact selected slot/link/quantity.
  local n=GetNumLootItems(); if not public(n) or type(n)~='number' then return end
  local list={}
  for i=1,n do
   local l=GetLootSlotLink(i); local _,nm,q=GetLootSlotInfo(i)
   if not public(l) or not public(nm) or not public(q) then return end
   list[#list+1]=tostring(i)..':'..tostring(l)..':'..tostring(nm)..':'..tostring(q)
  end
  snapshot=table.concat(list,'\n')
 end
 local id=tonumber(link:match('item:(%d+)'))
 local db=MurphysMarketDB; local m=db and db.markets and db.markets[GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown')]; m=m and m.items and m.items[id]
 local market=m and m.medianBuyout
 local _,_,_,_,_,_,_,_,_,_,_,vendor,class=pcall(C_Item.GetItemInfo,link)
 local quest=(public(isQuest) and isQuest==true) or (public(questID) and type(questID)=='number' and questID>0) or (public(class) and class==12)
 local price=(public(market) and type(market)=='number' and market>0 and market) or (public(vendor) and type(vendor)=='number' and vendor>=0 and vendor) or 0
 return {slot=slot,link=link,name=name,qty=qty,source=source,snapshot=snapshot,generation=generation,quest=quest,value=price*qty}
end
local function identity(slot) local ok,t=pcall(lootIdentity,slot); if ok then return t end end
local function sameLoot(a,b)
 return a and b and a.generation==b.generation and a.slot==b.slot and a.link==b.link and a.qty==b.qty and a.source==b.source and a.snapshot==b.snapshot
end
local function currentLoot(t) return t and sameLoot(t,identity(t.slot)) end
local function chooseLoot()
 if not retryEnabled() or not LootSlot or not C_Timer or not C_Timer.After then return end
 if intended then
  if currentLoot(intended) then return intended end
  intended=nil
 end
 -- Resolve fresh slot identities for every discard, including after a previous pickup.
 -- The native confirmation explicitly names the chosen item before any destruction.
 local n=GetNumLootItems(); if not public(n) or type(n)~='number' then return end
 local best
 for i=1,n do
  local t=identity(i)
  if t and (not best or (t.quest and not best.quest) or (t.quest==best.quest and t.value>best.value)) then best=t end
 end
 return best
end
stopRetry=function(message)
 if not retryJob then return end
 retryJob=nil; if message then report(message) end
end
local function finishRetry(job,message)
 if retryJob~=job then return end
 retryJob=nil
 if intended and sameLoot(intended,job.target) then intended=nil end
 if message then manualNeeded=true; report(message) else manualNeeded=false; lastResult="Pickup confirmed: "..job.target.name end
 if refresh then refresh() end
end
local function attemptRetry(job,final)
 if retryJob~=job or job.issued then return end
 if not enabled() or not retryEnabled() or not session or generation~=job.target.generation or not currentLoot(job.target) or InCombatLockdown() or not GetCursorInfo or not public(GetCursorInfo()) or GetCursorInfo()~=nil or (SpellIsTargeting and SpellIsTargeting()) or (SpellCanTargetItem and SpellCanTargetItem()) or (SpellCanTargetItemID and SpellCanTargetItemID()) then
  finishRetry(job,'Automatic pickup canceled; loot manually if still available.'); return
 end
 local ok,info=pcall(C_Container.GetContainerItemInfo,job.bag,job.slot)
 local freeOK,free,family=pcall(C_Container.GetContainerNumFreeSlots,job.bag)
 -- Require the actual discarded slot to be empty and a usable general-bag slot free.
 if not ok or not public(info) or info~=nil or not freeOK or not public(free) or not public(family) or type(free)~='number' or free<1 or family~=0 then
  if final then finishRetry(job,'Discard not verified; automatic pickup canceled.') end; return
 end
 job.issued=true; intended=nil; retrying=true; lastResult='Pickup requested: '..job.target.name
 local good,err=pcall(LootSlot,job.target.slot)
 retrying=false
 if not good or err==false then finishRetry(job,'Automatic pickup failed; loot manually. '..tostring(err)); return end
 -- Keep this transaction busy until the slot clears or a bounded timeout expires.
 -- A new discard is never allowed to overlap this pickup.
 C_Timer.After(1.5,function()
  if retryJob~=job then return end
  if not session or generation~=job.target.generation then stopRetry(); return end
  if job.cleared then finishRetry(job)
  else finishRetry(job,'Pickup was not confirmed by the game; use the loot window manually.') end
 end)
end
-- Observe native loot attempts without replacing protected game functions.
if hooksecurefunc and LootSlot then pcall(hooksecurefunc,'LootSlot',function(slot)
 if retrying or not session then return end
 if retryJob and retryJob.issued then return end
 local t=identity(slot)
 if not t then return end
 local ok,_,free=pcall(scan)
 if ok and free==0 then
  if retryJob then stopRetry('Another loot attempt was made; automatic pickup canceled.') end
  if pending and pending.target and not sameLoot(pending.target,t) then cancel() end
  intended=t
 end
end) end
local function accept()
 local r=pending; pending=nil
 if not r then report('Confirmation expired; select the item again.'); return end
 if retryJob then report('Waiting for the previous pickup; nothing destroyed.'); return end
 if not actionSafe() then report('Deletion unavailable (combat, cursor or loot state); nothing destroyed.'); return end
 local ok,v=pcall(candidate,r.bag,r.slot)
 if not ok or not v or not r.guid or v.guid~=r.guid or v.id~=r.id or v.qty~=r.qty or v.link~=r.link or v.vendor~=r.vendor then report('Item changed or is protected; nothing destroyed.'); return end
 if r.target and (not retryEnabled() or not currentLoot(r.target)) then report('Intended loot changed; nothing destroyed. Select the item again.'); return end
 -- Run directly from the native confirmation click. Never retry a delete automatically.
 local job
 if r.target then job={target=r.target,bag=r.bag,slot=r.slot}; retryJob=job; manualNeeded=false; lastResult='Waiting for freed slot: '..r.target.name end
 local good,err=pcall(C_Item.DeleteItem,v.guid)
 if not good then if job and retryJob==job then finishRetry(job) end; report('Deletion failed; '..tostring(err)); return end
 if job then
  for _,delay in ipairs({.05,.15,.35,.75,1.5,2.5}) do local final=delay==2.5; C_Timer.After(delay,function() attemptRetry(job,final) end) end
  if refresh then refresh() end
 end
 if C_Timer and C_Timer.After then C_Timer.After(1.5,function()
  local success,current=pcall(function() return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)) end)
  if success and public(current) and current==r.guid then
   local read,info=pcall(C_Container.GetContainerItemInfo,r.bag,r.slot)
   if read and readable(info) and public(info.stackCount) and info.stackCount==r.qty then report('Stack still present; deletion was not confirmed by the game. Try again manually.') end
  end
 end) end
end
StaticPopupDialogs[popupKey]={text='Permanently destroy %s? This cannot be undone.',button1='Destroy',button2='Cancel',timeout=0,whileDead=false,hideOnEscape=true,
 OnAccept=accept,OnCancel=function() pending=nil end,
 OnHide=function(p) pending=nil; restorePopup(p) end}
local function positionPopup(p,origin)
 if not p or not origin then return end
 local old={}; for i=1,p:GetNumPoints() do old[i]={p:GetPoint(i)} end
 if #old==0 then return end
 local ps,bs,rs=p:GetEffectiveScale(),origin:GetEffectiveScale(),UIParent:GetEffectiveScale()
 local right,top,bottom=origin:GetRight(),origin:GetTop(),origin:GetBottom()
 if not right or not top or not bottom or ps<=0 or bs<=0 or rs<=0 then return end
 local w,h=p:GetWidth()*ps/rs,p:GetHeight()*ps/rs
 local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
 if w>sw-8 or h>sh-8 then return end
 local x=math.max(w+4,math.min(sw-4,right*bs/rs))
 local y=top*bs/rs+4
 if y+h>sh-4 then y=bottom*bs/rs-h-4 end
 y=math.max(4,math.min(sh-h-4,y))
 popupPositions[p]=old
 local good=pcall(function() p:ClearAllPoints(); p:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMLEFT',x*rs/ps,y*rs/ps) end)
 if not good then restorePopup(p) end
end
local function requestDiscard(r,origin)
 if retryJob then report('Waiting for the previous pickup; nothing destroyed.'); return end
 if not r or not r.guid or not actionSafe() then report('Deletion unavailable; nothing destroyed.'); return end
 cancel(); local t=chooseLoot()
 if retryEnabled() and not t then report('Cannot identify eligible loot; nothing destroyed. Select a loot item first, or use /mloot retry off for discard only.'); return end
 pending={bag=r.bag,slot=r.slot,id=r.id,qty=r.qty,link=r.link,name=r.name,vendor=r.vendor,total=r.total,guid=r.guid,target=t}
 StaticPopupDialogs[popupKey].button1=t and 'Destroy & Loot' or 'Destroy'
 local details=r.name..' x'..r.qty..' (vendor '..money(r.total)..')'
 if t then details=details..' to pick up '..t.name..' x'..t.qty end
 local p=StaticPopup_Show(popupKey,details)
 if not p then pending=nil; report('Could not open confirmation; nothing destroyed.'); return end
 -- Only this popup is moved. Restore its original anchors on hide.
 pcall(positionPopup,p,origin)
end
local function makeRow(i)
 local y=-ROW_TOP-(i-1)*ROW_HEIGHT
 local b=CreateFrame('Button',nil,frame); b:SetPoint('TOPLEFT',10,y); b:SetSize(396,24)
 local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); b.bg=bg
 local icon=b:CreateTexture(nil,'ARTWORK'); icon:SetSize(18,18); icon:SetPoint('LEFT',2,0)
 local function cell(x,w,align) local f=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); f:SetPoint('LEFT',x,0); f:SetSize(w,24); f:SetJustifyH(align); f:SetWordWrap(false); return f end
 local name=cell(24,156,'LEFT'); local market=cell(184,104,'RIGHT'); local unit=cell(292,104,'RIGHT')
 local d=button(410,y,60,23,'Discard',function(self) requestDiscard(b.record,self) end)
 b:SetScript('OnEnter',function(self) local r=self.record; if not r then return end; GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetHyperlink(r.link); GameTooltip:AddLine('Vendor stack: '..money(r.total),1,1,1); GameTooltip:AddLine('Cached AH/unit: '..money(r.market),1,.82,0); GameTooltip:Show() end)
 b:SetScript('OnLeave',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
 b:EnableMouseWheel(true); b:SetScript('OnMouseWheel',wheel); d:EnableMouseWheel(true); d:SetScript('OnMouseWheel',wheel)
 return {b=b,icon=icon,name=name,unit=unit,market=market,d=d}
end
local footer=label(12,-280,455,20,'Protected, quest, equipment and uncommon+ items excluded.')
footer:ClearAllPoints(); footer:SetPoint('BOTTOMLEFT',12,12)
local function theme()
 local t=MurphysWindowThemes[MurphysWindowFaction()]; frame:SetBackdropColor(unpack(t.bg)); frame:SetBackdropBorderColor(unpack(t.border)); title:SetTextColor(unpack(t.color))
 for i,w in ipairs(widgets) do w.b.bg:SetColorTexture(t.row[1],t.row[2],t.row[3],i%2==0 and .8 or .35) end
end
local anchoredTarget
local function lootAnchorTarget()
 return LootFrame and LootFrame:IsVisible() and LootFrame or (MurphysBagsFrame and MurphysBagsFrame:IsVisible() and MurphysBagsFrame) or UIParent
end
local function anchor()
 local target=lootAnchorTarget(); anchoredTarget=target
 frame:ClearAllPoints()
 if target~=UIParent and target:GetRight() then
  local right=target:GetRight()*target:GetEffectiveScale()/UIParent:GetEffectiveScale()
  if right+frame:GetWidth()+8<=UIParent:GetWidth() then frame:SetPoint('TOPLEFT',target,'TOPRIGHT',6,0)
  else frame:SetPoint('TOPRIGHT',target,'TOPLEFT',-6,0) end
 else frame:SetPoint('RIGHT',UIParent,'RIGHT',-25,0) end
end
draw=function()
 local visible=visibleRows(); offset=math.max(0,math.min(offset,scrollLimit()))
 syncing=true; scroll:SetMinMaxValues(0,math.max(1,scrollLimit())); scroll:SetValue(offset); scroll:SetShown(scrollLimit()>0); syncing=false
 local t=MurphysWindowThemes[MurphysWindowFaction()]
 for i=1,math.min(visible,#rows) do
  local w=widgets[i] or makeRow(i); widgets[i]=w
  local r=rows[offset+i]
  if w.b.record~=r and GameTooltip:IsOwned(w.b) then GameTooltip:Hide() end
  w.b.record=r; w.b:SetShown(r~=nil); w.d:SetShown(r~=nil)
  if r then
   w.b.bg:SetColorTexture(t.row[1],t.row[2],t.row[3],i%2==0 and .8 or .35)
   w.icon:SetTexture(r.icon); w.name:SetText(r.name..' x'..r.qty); w.market:SetText(money(r.market)); w.unit:SetText(money(r.vendor)); w.d:SetEnabled(not retryJob and not manualNeeded and r.guid~=nil and not InCombatLockdown() and C_Item.DeleteItem~=nil)
  end
 end
 for i=math.min(visible,#rows)+1,#widgets do
  local w=widgets[i]; if GameTooltip:IsOwned(w.b) then GameTooltip:Hide() end; w.b.record=nil; w.b:Hide(); w.d:Hide()
 end
 count:SetText(#rows==0 and '0' or (offset+1)..'-'..math.min(offset+visible,#rows)..' / '..#rows)
 for _,h in ipairs(headers) do h.b:SetText(h.caption..(sortKey==h.key and (ascending and ' ^' or ' v') or '')) end
end
MurphysWindowResize(frame,'loot',203,278,function()
 cancel(); hideRowTooltip(); if frame:IsShown() then draw() end
end,function() if frame:IsShown() then anchor() end end)
local function hasLoot()
 local n=GetNumLootItems(); if not public(n) or type(n)~='number' then return false end
 for i=1,n do local link=GetLootSlotLink(i); if public(link) and type(link)=='string' and link:find('item:',1,true) then return true end end
 return false
end
refresh=function()
 if not session or suppressed or not enabled() then cancel(); frame:Hide(); return end
 -- A free slot is an intermediate state, not a reason to hide a live transaction.
 if retryJob then
  status:SetText('Pickup pending: '..retryJob.target.name)
  hint:SetText('Waiting for inventory / loot confirmation...')
  draw(); return
 end
 if not hasLoot() then cancel(); frame:Hide(); return end
 local ok,r,free=pcall(scan)
 if not ok or not r then cancel(); frame:Hide(); return end
 if free>0 then
  cancel()
  if manualNeeded then
   rows={}; offset=0; status:SetText('Free slot available | pickup not confirmed')
   hint:SetText('Loot manually; discard is disabled until bags are full again.')
   theme(); draw(); frame:Show(); return
  end
  frame:Hide(); return
 end
 manualNeeded=false
 rows=r; table.sort(rows,function(a,b)
  local x,y=a[sortKey],b[sortKey]
  if x==nil or y==nil then if x~=nil then return true elseif y~=nil then return false end
  elseif x~=y then if ascending then return x<y else return x>y end end
  if a.total~=b.total then return a.total<b.total end
  if a.bag~=b.bag then return a.bag<b.bag end
  return a.slot<b.slot
 end)
 offset=math.max(0,math.min(offset,scrollLimit()))
 if pending then
  local match=false
  for i=1,math.min(visibleRows(),#widgets) do local old=widgets[i].b.record; local new=rows[offset+i]
   if old and new and old.guid==pending.guid and new.guid==pending.guid and new.qty==pending.qty and new.link==pending.link and new.vendor==pending.vendor and new.bag==pending.bag and new.slot==pending.slot then match=true; break end
  end
  if not match or not actionSafe() then cancel(); report('Selection changed; select the item again.') end
 end
 status:SetText('General bags full | '..#rows..' eligible stacks'); hint:SetText(#rows==0 and 'No safe recommendations. Review your inventory manually.' or (retryEnabled() and 'Whole stacks free one slot. Click a column to sort.' or 'Automatic pickup OFF. Discard only. /mloot retry on'))
 theme(); if not frame:IsShown() or anchoredTarget~=lootAnchorTarget() then anchor() end; draw(); frame:Show()
end
local function safeRefresh() local ok,err=pcall(refresh); if not ok then report('Refresh error: '..tostring(err)); cancel(); if not retryJob then frame:Hide() end end end
local e=CreateFrame('Frame')
for _,event in ipairs({'LOOT_OPENED','LOOT_READY','LOOT_CLOSED','LOOT_SLOT_CLEARED','BAG_UPDATE_DELAYED','BAG_UPDATE','GET_ITEM_INFO_RECEIVED','ITEM_LOCK_CHANGED','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','PLAYER_ENTERING_WORLD'}) do pcall(e.RegisterEvent,e,event) end
e:SetScript('OnEvent',function(_,event,slot)
 if event=='LOOT_CLOSED' or event=='PLAYER_ENTERING_WORLD' then session=false; generation=generation+1; intended=nil; manualNeeded=false; if retryJob and retryJob.issued then lastResult='Loot window closed after pickup request.' end; stopRetry(); cancel(); frame:Hide(); return end
 if event=='LOOT_OPENED' or event=='LOOT_READY' then
  if not session then session=true; suppressed=false; offset=0; generation=generation+1; intended=nil; manualNeeded=false; stopRetry() end
  local g=generation; safeRefresh(); if C_Timer and C_Timer.After then C_Timer.After(.15,function() if session and generation==g then safeRefresh() end end) end
 elseif session then
  if event=='LOOT_SLOT_CLEARED' then
   if intended and slot==intended.slot then intended=nil end
   if retryJob then
    local job=retryJob
    if job.issued and slot==job.target.slot then
     job.cleared=true; C_Timer.After(.2,function() if retryJob==job then finishRetry(job) end end)
    elseif not job.issued and not currentLoot(job.target) then finishRetry(job,'Loot changed before pickup; loot manually.') end
   end
   if pending and pending.target and not currentLoot(pending.target) then cancel() end
  elseif event=='PLAYER_REGEN_DISABLED' then stopRetry('Combat started; automatic pickup canceled.') end
  -- Bag events can confirm the freed slot earlier than the fallback timers.
  if (event=='BAG_UPDATE_DELAYED' or event=='BAG_UPDATE') and retryJob and not retryJob.issued then
   local job=retryJob; C_Timer.After(0,function() attemptRetry(job,false) end)
  end
  safeRefresh()
 end
end)
SLASH_MURPHYLOOT1='/mloot'
SlashCmdList.MURPHYLOOT=function(msg)
 MurphysMarketDB=MurphysMarketDB or {}; msg=(msg or ''):lower():match('^%s*(.-)%s*$')
 if msg=='status' then print("Murphy's Loot Advisor: automatic pickup "..(retryEnabled() and 'ON' or 'OFF')..' | '..lastResult); return
 elseif msg=='retry off' then MurphysMarketDB.lootAdvisorRetry=false; stopRetry(); manualNeeded=false; cancel(); safeRefresh(); report('Automatic pickup off.')
 elseif msg=='retry on' then MurphysMarketDB.lootAdvisorRetry=true; cancel(); report('Automatic pickup on.')
 elseif msg=='off' then MurphysMarketDB.lootAdvisorEnabled=false; stopRetry(); close(); print("Murphy's Loot Advisor: off.")
 elseif msg=='on' then MurphysMarketDB.lootAdvisorEnabled=true; suppressed=false; safeRefresh(); print("Murphy's Loot Advisor: on.")
 else suppressed=false; safeRefresh(); if not frame:IsShown() then print("Murphy's Loot Advisor: opens when general bags are full and loot remains. /mloot on | off | retry on | retry off | status") end end
end
