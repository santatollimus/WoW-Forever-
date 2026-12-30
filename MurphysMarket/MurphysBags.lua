-- Murphy's Bags 0.0.53: configurable, reversible key override.
local function accessible(v)
    return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
local function safe(v) if accessible(v) then return v end end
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
local frame=CreateFrame("Frame","MurphysBagsFrame",UIParent,"BackdropTemplate,SecureHandlerStateTemplate")
frame:SetSize(840,548); frame:SetPoint("CENTER"); frame:SetFrameStrata("DIALOG")
frame:SetBackdrop({bgFile="Interface\\ChatFrame\\ChatFrameBackground",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
frame:SetBackdropColor(.075,.065,.05,.98); frame:SetBackdropBorderColor(.65,.49,.24,1)
frame:EnableMouse(true); frame:SetMovable(true); frame:SetClampedToScreen(true); frame:Hide()
-- Temporary overlay suppression is not an intentional inventory/session close.
local overlay={advisor=false,map=false,restore=false,hiding=false}
function overlay:blocked() return self.advisor or self.map end
function overlay:sync()
    if InCombatLockdown() then return end
    if self:blocked() then
        if frame:IsShown() then
            self.restore=true; self.hiding=true; frame:Hide(); self.hiding=false
        end
    elseif self.restore then
        self.restore=false
        if not frame:IsShown() then frame:Show() end
    end
end
function overlay:openAuto()
    if frame:IsShown() or self.restore then return false end
    if self:blocked() then self.restore=true else frame:Show() end
    return true
end
function overlay:closeAuto(wasAuto)
    if not wasAuto then return end
    self.restore=false
    if not InCombatLockdown() and frame:IsShown() then frame:Hide() end
end
function MurphysBagsSetAdvisorVisible(visible)
    overlay.advisor=not not visible; overlay:sync()
end
local function hookMapVisibility()
    local map=WorldMapFrame
    if not map or overlay.mapFrame==map then return end
    overlay.mapFrame=map
    map:HookScript("OnShow",function() overlay.map=true; overlay:sync() end)
    map:HookScript("OnHide",function() overlay.map=false; overlay:sync() end)
    overlay.map=map:IsShown(); overlay:sync()
end
local overlayEvents=CreateFrame("Frame")
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_REGEN_ENABLED"}) do overlayEvents:RegisterEvent(event) end
overlayEvents:SetScript("OnEvent",function(_,event)
    hookMapVisibility()
    if event=="PLAYER_REGEN_ENABLED" then overlay:sync() end
end)
-- Secure visibility changes are performed only by restricted handlers.
local secureReady=type(RegisterStateDriver)=="function"
local normal=CreateFrame("Frame","MurphysBagsNormalPanel",frame,"SecureHandlerStateTemplate"); normal:SetAllPoints(frame)
local combatPanel=CreateFrame("Frame","MurphysBagsCombatPanel",frame,"SecureHandlerStateTemplate"); combatPanel:SetAllPoints(frame); combatPanel:Hide()
local function label(parent,x,y,w,h,txt,align,template)
    local f=parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",x,y); f:SetSize(w,h); f:SetJustifyH(align or "LEFT"); f:SetText(txt or ""); return f
end
local function button(parent,x,y,w,h,txt,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y); b:SetSize(w,h); b:SetText(txt); b:SetScript("OnClick",fn); return b
end
local title=label(frame,16,-7,700,28,"Murphy's Bags  |  Inventory",nil,"GameFontNormalLarge")
local drag=CreateFrame("Frame",nil,frame); drag:SetPoint("TOPLEFT",12,-4); drag:SetSize(770,30); drag:EnableMouse(true); drag:RegisterForDrag("LeftButton"); drag:SetScript("OnDragStart",function() if not InCombatLockdown() then frame:StartMoving() end end); drag:SetScript("OnDragStop",function() if not InCombatLockdown() then frame:StopMovingOrSizing() end end)
local close=CreateFrame("Button","MurphysBagsCloseButton",frame,"SecureHandlerClickTemplate"); close:SetPoint("TOPRIGHT",-3,-3)
close:SetSize(32,32)
close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
close:SetFrameRef("inventory",frame)
close:SetAttribute("_onclick",[[ self:GetFrameRef("inventory"):Hide() ]])
local search=CreateFrame("EditBox",nil,normal,"InputBoxTemplate"); search:SetPoint("TOPLEFT",18,-43); search:SetSize(255,25); search:SetAutoFocus(false); search:SetScript("OnEscapePressed",function(s) s:ClearFocus() end); search:SetScript("OnEnterPressed",function(s) s:ClearFocus() end)
local summary=label(normal,16,-78,382,22,"",nil,"GameFontNormal")
local footer=label(normal,16,-508,600,28,""); footer:ClearAllPoints(); footer:SetPoint("BOTTOMLEFT",16,12)
local wallet=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
wallet:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-16,13)
wallet:SetWidth(204); wallet:SetJustifyH("RIGHT")
local function updateWallet()
    local value=safe(GetMoney())
    wallet:SetText(type(value)=="number" and money(value) or "--")
end
local list=CreateFrame("Frame",nil,normal); list:SetPoint("TOPLEFT",15,-130); list:SetSize(790,368); list:EnableMouseWheel(true)
local rows,headers,all,filtered={},{},{},{}
local physical,showEmpty=false,false
local grouped=true
local groupButton
local physicalRows,slotData,bagSizes={},{},{}
local offset,free,capacity,skipped=0,0,0,0
local sortKey,ascending,mode="name",true,"details"
local nameClicks=0
local categories={{"Armor",57},{"Weapon",66},{"Craft",55},{"Trade",55},{"Misc",51},{"Quest",55},{"Recipe",61},{"etc",42}}
local hidden,solo={},nil
local categoryControls={}
local function classify(id)
    if id==4 then return "Armor" elseif id==2 then return "Weapon" elseif id==5 or id==19 then return "Craft" elseif id==7 then return "Trade" elseif id==15 then return "Misc" elseif id==12 then return "Quest" elseif id==9 then return "Recipe" else return "etc" end
end
local function categoryVisible(cat)
    if solo then return cat==solo end
    return not hidden[cat]
end
local function cycleCategory(cat)
    if solo==cat then solo=nil; hidden[cat]=nil
    elseif solo then solo=cat
    elseif hidden[cat] then solo=cat
    else hidden[cat]=true end
end
local draw,filter,collect,refresh
local iconButton,detailButton,categoryButton
local x=401
for _,spec in ipairs(categories) do
    local cat,w=spec[1],spec[2]
    local b=CreateFrame("Button",nil,normal); b:SetPoint("TOPLEFT",x,-79); b:SetSize(w,22)
    local mark=b:CreateTexture(nil,"ARTWORK"); mark:SetPoint("LEFT",0,0); mark:SetSize(11,11)
    local name=label(b,14,0,w-14,22,cat,nil,"GameFontNormalSmall")
    b:SetScript("OnClick",function() cycleCategory(cat); offset=0; filter() end)
    b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:AddLine(cat); GameTooltip:AddLine("Click: hide / isolate / show + restore others",1,1,1); GameTooltip:Show() end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    categoryControls[#categoryControls+1]={cat=cat,mark=mark,name=name,b=b}; x=x+w
end
local function save() MurphysBagsDB=MurphysBagsDB or {}; MurphysBagsDB.grouped=grouped; MurphysBagsDB.mode=mode; MurphysBagsDB.physical=physical; MurphysBagsDB.showEmpty=showEmpty; MurphysBagsDB.sortKey=sortKey; MurphysBagsDB.ascending=ascending; MurphysBagsDB.nameClicks=nameClicks end
local function sortRows()
    table.sort(filtered,function(a,b)
        local x,y=a[sortKey],b[sortKey]
        if sortKey=="qty" then x,y=a.displayQty or x,b.displayQty or y end
        if x==nil or y==nil then if x~=nil then return true elseif y~=nil then return false end
        elseif x~=y then if ascending then return x<y else return x>y end end
        if (sortKey=="recent" or sortKey=="quality") and a.name~=b.name then return a.name<b.name end
        if a.bag~=b.bag then return a.bag<b.bag end
        return a.slot<b.slot
    end)
end
-- Preserve the original first two Name clicks, then extend the cycle.
local function advanceNameSort()
    local wrapped=nameClicks==6
    nameClicks=nameClicks%6+1
    if nameClicks<=2 then
        if wrapped then ascending=false elseif sortKey=="name" then ascending=not ascending else ascending=true end
        sortKey="name"
    elseif nameClicks<=4 then sortKey="recent"; ascending=nameClicks==4
    else sortKey="quality"; ascending=nameClicks==6 end
end
local specs={{"name","Name",34,350},{"qty","Qty",388,42},{"kind","Type",434,140},{"price","Market/unit",578,100},{"vendor","Vendor/unit",682,104}}
for _,s in ipairs(specs) do
    local key,caption,x,w=unpack(s)
    local b=button(normal,15+x,-105,w,23,caption,function() if key=="name" then advanceNameSort() else nameClicks=0; if sortKey==key then ascending=not ascending else sortKey=key; ascending=key=="kind" end end; offset=0; save(); sortRows(); draw() end)
    headers[#headers+1]={b=b,key=key,caption=caption}
end
local scroll=CreateFrame("Slider",nil,normal); scroll:SetOrientation("VERTICAL"); scroll:SetPoint("TOPLEFT",list,"TOPRIGHT",6,0); scroll:SetPoint("BOTTOMLEFT",list,"BOTTOMRIGHT",6,0); scroll:SetWidth(16); scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true); scroll:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob"); scroll:GetThumbTexture():SetSize(16,24)
local syncing=false
local destroyMode=false
local lockMode=0
local lockLabels={[0]="All items",[1]="Unlocked only",[2]="Locked only"}
local function protected(id)
    local d=MurphysBagsDB
    return id and d and type(d.protectedItems)=="table" and d.protectedItems[id]==true
end
local function refuseProtected(r)
    if r and protected(r.id) then print("Murphy's Bags: "..(r.name or "Item").." is protected."); return true end
end
local function toggleProtected(r)
    if not r or r.empty or not r.id then return end
    MurphysBagsDB=MurphysBagsDB or {}
    local d=MurphysBagsDB
    d.protectedItems=d.protectedItems or {}
    d.protectedItems[r.id]=not protected(r.id) or nil
    filter(); if MurphysBankRefresh then MurphysBankRefresh() end
end
local pendingDestroy
local trash=CreateFrame("Button",nil,normal,"UIPanelButtonTemplate")
trash:SetPoint("TOPLEFT",list,"TOPRIGHT",1,25); trash:SetSize(24,24)
local trashIcon=trash:CreateTexture(nil,"ARTWORK"); trashIcon:SetPoint("CENTER"); trashIcon:SetSize(16,16); trashIcon:SetTexture("Interface\\AddOns\\MurphysMarket\\Media\\Trash")
local function disarm()
    destroyMode=false; pendingDestroy=nil
    if StaticPopup_Hide then StaticPopup_Hide("MURPHYS_BAGS_DESTROY") end
end
local function checkStack(r)
    if not r or InCombatLockdown() or not C_Item.DeleteItem or not C_Item.GetItemGUID or not ItemLocation or not GetCursorInfo then return end
    local cursor=safe(GetCursorInfo()); if not accessible(GetCursorInfo()) or cursor~=nil then return end
    local info=C_Container.GetContainerItemInfo(r.bag,r.slot)
    if not accessible(info) or type(info)~="table" or (canaccesstable and not canaccesstable(info)) then return end
    if safe(info.itemID)~=r.id or safe(info.stackCount)~=r.qty or safe(info.isLocked)~=false or safe(info.hyperlink)~=r.link or not r.link then return end
    local guid=safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)))
    if type(guid)=="string" and guid~="" and guid==r.guid then return guid end
end
StaticPopupDialogs["MURPHYS_BAGS_DESTROY"]={
    text="Permanently destroy %s?", button1="Destroy", button2="Cancel", timeout=0, whileDead=false, hideOnEscape=true,
    OnAccept=function()
        local r=pendingDestroy; pendingDestroy=nil
        if not destroyMode or not frame:IsShown() or (SpellIsTargeting and SpellIsTargeting()) or (SpellCanTargetItem and SpellCanTargetItem()) or (SpellCanTargetItemID and SpellCanTargetItemID()) then return end
        if refuseProtected(r) then return end
        local ok,guid=pcall(checkStack,r)
        if not ok or not guid then print("Murphy's Bags: item changed or unavailable; nothing destroyed."); return end
        local success,err=pcall(C_Item.DeleteItem,guid)
        if not success then print("Murphy's Bags: deletion failed; "..tostring(err)) end
    end,
    OnCancel=function() pendingDestroy=nil end,
}
trash:SetScript("OnClick",function()
    if destroyMode then disarm() elseif not InCombatLockdown() then disarm(); destroyMode=true end
    filter()
end)
trash:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:AddLine(destroyMode and "Destruction mode ON" or "Destruction mode OFF"); GameTooltip:AddLine("Click to toggle. Select a stack to confirm destruction.",1,1,1,true); GameTooltip:Show() end)
trash:SetScript("OnLeave",function() GameTooltip:Hide() end)

-- Bag equipment slots are independent of the sorted inventory list.
local bagStrip=CreateFrame("Frame",nil,normal); bagStrip:SetPoint("TOPLEFT",15,-104); bagStrip:SetSize(790,54); bagStrip:Hide()
local bagSlots={}
local lockPath="Interface\\AddOns\\MurphysMarket\\Media\\Lock"
local lockFilter=CreateFrame("Button",nil,normal,"UIPanelButtonTemplate")
lockFilter:SetSize(24,23)
local lockFilterIcon=lockFilter:CreateTexture(nil,"ARTWORK")
lockFilterIcon:SetPoint("CENTER"); lockFilterIcon:SetSize(14,16)
lockFilter:RegisterForClicks("LeftButtonUp","RightButtonUp")
StaticPopupDialogs["MURPHY_UNLOCK_ALL"]={text="Unlock all protected items?",button1="Unlock all",button2="Cancel",timeout=0,hideOnEscape=true,OnAccept=function()
 if InCombatLockdown() then return end
 MurphysBagsDB.protectedItems={}; filter(); if MurphysBankRefresh then MurphysBankRefresh() end
end}
lockFilter:SetScript("OnClick",function(_,which)
    if InCombatLockdown() then return end
    disarm(); if which=="RightButton" then StaticPopup_Show("MURPHY_UNLOCK_ALL"); return end; lockMode=(lockMode+1)%3; offset=0; filter()
end)
lockFilter:SetScript("OnEnter",function(self)
    GameTooltip:SetOwner(self,"ANCHOR_TOP")
    GameTooltip:AddLine(lockLabels[lockMode])
    GameTooltip:AddLine("Left: cycle filters | Right: unlock all",1,1,1,true)
    GameTooltip:Show()
end)
lockFilter:SetScript("OnLeave",function() GameTooltip:Hide() end)
local function bagClass(id)
    if not C_Item.GetItemInfoInstant or not id then return false end
    local _,_,_,_,_,classID=C_Item.GetItemInfoInstant(id)
    return safe(classID)==1
end
local function cursorBag()
    if not GetCursorInfo then return false end
    local kind,id=GetCursorInfo(); kind=safe(kind); id=safe(id)
    return kind=="item" and type(id)=="number" and bagClass(id)
end
local function equipAction(b)
    if InCombatLockdown() or not b.inv or not PickupInventoryItem or not GetCursorInfo then return end
    local kind=GetCursorInfo(); if not accessible(kind) then return end
    if kind~=nil and not cursorBag() then return end
    if kind==nil and not safe(GetInventoryItemID("player",b.inv)) then return end
    PickupInventoryItem(b.inv)
end
for i=1,4 do
    local b=CreateFrame("Button",nil,bagStrip); b:SetSize(42,42); b:SetPoint("TOPLEFT",(i-1)*52,0)
    b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetAllPoints(); b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    b.bag=i; b:RegisterForClicks("LeftButtonUp"); b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick",equipAction); b:SetScript("OnDragStart",function(self) if GetCursorInfo and GetCursorInfo()==nil then equipAction(self) end end)
    b:SetScript("OnReceiveDrag",function(self) if cursorBag() then equipAction(self) end end)
    b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); if self.inv and GameTooltip.SetInventoryItem and safe(GetInventoryItemID("player",self.inv)) then GameTooltip:SetInventoryItem("player",self.inv) else GameTooltip:AddLine("Bag slot "..self.bag) end; GameTooltip:Show() end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b.caption=label(b,0,-42,42,12,"", "CENTER"); bagSlots[i]=b
end
label(bagStrip,218,0,400,20,"Equipped bags  |  Drag a bag to swap (out of combat)")
local function updateBagStrip()
    local convert=C_Container.ContainerIDToInventoryID or ContainerIDToInventoryID
    for _,b in ipairs(bagSlots) do
        b.inv=convert and safe(convert(b.bag)) or nil
        local texture=b.inv and safe(GetInventoryItemTexture("player",b.inv))
        b.icon:SetTexture(texture or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        local slots=safe(C_Container.GetContainerNumSlots(b.bag)); b.caption:SetText(type(slots)=="number" and tostring(slots) or "?")
    end
end
local layoutButton=button(bagStrip,218,-22,130,24,"Separate bags",function() disarm(); physical=not physical; offset=0; save(); draw() end)
local emptyButton=button(bagStrip,353,-22,130,24,"Empty slots",function() disarm(); showEmpty=not showEmpty; offset=0; save(); draw() end)
-- Virtual communicator: independent of actual inventory slots.
local remote=CreateFrame("Button",nil,normal)
remote:SetPoint("TOPLEFT",frame,"TOPLEFT",793,-43); remote:SetSize(30,30)
local remoteIcon=remote:CreateTexture(nil,"ARTWORK"); remoteIcon:SetAllPoints(); remoteIcon:SetTexture("Interface\\Icons\\INV_Gizmo_02")
local bagTheme=MurphysWindowThemes.Alliance
local function applyBagTheme()
 local horde=MurphysWindowFaction()=="Horde"; bagTheme=MurphysWindowColors()
 frame:SetBackdropColor(unpack(bagTheme.bg)); frame:SetBackdropBorderColor(unpack(bagTheme.border)); title:SetTextColor(unpack(bagTheme.color))
 remoteIcon:SetTexture(horde and "Interface\\AddOns\\MurphysMarket\\Media\\SoulCrystal" or "Interface\\Icons\\INV_Gizmo_02")
end
function MurphysBagsApplyTheme() if not InCombatLockdown() then applyBagTheme(); if draw and frame:IsShown() then draw() end end end
remote:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
remote:SetScript("OnClick",function() if MurphysAdvisorToggle then MurphysAdvisorToggle() end end)
remote:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:AddLine(MurphysWindowFaction()=="Horde" and "Murphy's Soul Crystal" or "Murphy's Communicator",1,.82,0); GameTooltip:AddLine("Call Murphy for farming advice. Virtual device; no bag space used.",1,1,1,true); GameTooltip:Show() end)
remote:SetScript("OnLeave",function() GameTooltip:Hide() end)
local function buildPhysical()
    physicalRows={}
    local visible={}; for _,r in ipairs(filtered) do visible[r.bag..":"..r.slot]=r end
    local function addSlots(bag,n)
        local row={}
        for slot=1,n do
            local key=bag..":"..slot; local r=visible[key]; local state=slotData[key]
            if r or (showEmpty and state==false) then
                row[#row+1]=r or {bag=bag,slot=slot,empty=true}
                if #row==14 then physicalRows[#physicalRows+1]=row; row={} end
            end
        end
        if #row>0 then physicalRows[#physicalRows+1]=row end
    end
    for bag=0,5 do
        local n=bagSizes[bag] or 0
        if n>0 then
            if physical then physicalRows[#physicalRows+1]={heading=(bag==0 and "Backpack" or bag==5 and "Profession bag" or "Bag "..bag).." ("..n.." slots)"} end
            addSlots(bag,n)
        end
    end
end
local function visibleLines() return math.max(1,math.floor((frame:GetHeight()-(mode=="details" and 180 or 216))/(mode=="details" and 23 or 60))) end
local function limit() local n=visibleLines(); if mode=="details" then return math.max(0,#filtered-n) elseif physical or showEmpty then return math.max(0,#physicalRows-n) else return math.max(0,math.ceil(#filtered/14)-n) end end
local function tradeVisible() return TradeFrame and TradeFrame:IsShown() end
local function bankVisible() return BankFrame and BankFrame:IsShown() end
local function mailVisible() return MailFrame and MailFrame:IsShown() end
local function guildBankVisible() return GuildBankFrame and GuildBankFrame:IsShown() end
local function auctionVisible() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end
local function auctionScanLocked()
    return auctionVisible() and type(MurphysMarketIsScanning)=="function" and MurphysMarketIsScanning()
end
-- A targeting cursor must never fall through to pickup, sale or destruction.
local function itemTargetPending()
    return (SpellCanTargetItem and SpellCanTargetItem()) or (SpellCanTargetItemID and SpellCanTargetItemID())
end
local function anySpellPending()
    return (SpellIsTargeting and SpellIsTargeting()) or itemTargetPending()
end
local function targetStack(r)
    if not r or r.empty or InCombatLockdown() or not r.guid or not ItemLocation or not C_Item.GetItemGUID then return false end
    local info=C_Container.GetContainerItemInfo(r.bag,r.slot)
    if not accessible(info) or type(info)~="table" or (canaccesstable and not canaccesstable(info)) then return false end
    return safe(info.itemID)==r.id and safe(info.stackCount)==r.qty and safe(info.isLocked)==false and safe(info.hyperlink)==r.link and r.link~=nil
        and safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)))==r.guid
end
local function moveSlot(b,drop,dragging)
    if auctionScanLocked() then return end
    local r=b.record
    if r and protected(r.id) and (auctionVisible() or tradeVisible() or guildBankVisible() or (MerchantFrame and MerchantFrame:IsShown())) then refuseProtected(r); return end
    if (mode~="icons" and not dragging and not tradeVisible() and not auctionVisible() and not bankVisible() and not mailVisible() and not guildBankVisible()) or destroyMode or not r or InCombatLockdown() or not GetCursorInfo or not C_Container.PickupContainerItem then return end
    local kind=GetCursorInfo(); if not accessible(kind) or (kind~=nil and kind~="item") or (drop and kind~="item") then return end
    if dragging and (kind~=nil or (IsShiftKeyDown and IsShiftKeyDown())) then return end
    if anySpellPending() then return end
    local info=C_Container.GetContainerItemInfo(r.bag,r.slot)
    if not accessible(info) then return end
    if r.empty then
        if info~=nil or kind~="item" then return end
        if C_Container.GetContainerItemID then local id=C_Container.GetContainerItemID(r.bag,r.slot); if not accessible(id) or id~=nil then return end end
    else
        if type(info)~="table" or (canaccesstable and not canaccesstable(info)) or safe(info.itemID)~=r.id or safe(info.stackCount)~=r.qty or safe(info.isLocked)~=false then return end
        if not r.guid or not ItemLocation or not C_Item.GetItemGUID or safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)))~=r.guid then return end
    end
    C_Container.PickupContainerItem(r.bag,r.slot)
end
local function hover(b)
    local r=b.record; if not r then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if r.empty then GameTooltip:AddLine("Empty: Bag "..r.bag..", slot "..r.slot) elseif GameTooltip.SetBagItem then GameTooltip:SetBagItem(r.bag,r.slot) elseif r.link then GameTooltip:SetHyperlink(r.link) else GameTooltip:AddLine(r.name) end
    if r.displayQty then GameTooltip:AddLine(string.format("Total: %d in %d stacks | Actions: one stack (%d)",r.displayQty,r.stackCount,r.qty),1,.82,.3,true) end
    GameTooltip:Show()
end
local vendorClick
-- Trade placement is separate from secure use/equip and never accepts a trade.
local function tradeClick(r)
    if refuseProtected(r) then return end
    if not tradeVisible() or destroyMode or InCombatLockdown() or not r or r.empty then return end
    if not GetTradePlayerItemInfo or not GetTradePlayerItemLink or not ClickTradeButton or not C_Container.PickupContainerItem then return end
    if anySpellPending() then return end
    -- A trade offer can leave its source bag slot occupied but locked.
    -- Resolve the next available physical member, not the grouped row's first slot.
    local candidate
    for _,member in ipairs(r.members or {r}) do
        local ok,guid=pcall(checkStack,member)
        if ok and guid then candidate=member; break end
    end
    if not candidate then print("Murphy's Bags: no available stack for trade."); return end
    r=candidate
    local function emptyTradeSlot(i)
        local n,t,q=GetTradePlayerItemInfo(i)
        local l=GetTradePlayerItemLink(i)
        return accessible(n) and accessible(t) and accessible(q) and accessible(l) and n==nil and (t==nil or t==0) and (q==nil or q==0) and l==nil
    end
    local slot
    for i=1,6 do if emptyTradeSlot(i) then slot=i; break end end
    if not slot then print("Murphy's Bags: no empty trade slot."); return end
    C_Container.PickupContainerItem(r.bag,r.slot)
    local kind,id,link=GetCursorInfo()
    if safe(kind)~="item" or safe(id)~=r.id or not tradeVisible() or not emptyTradeSlot(slot) then
        print("Murphy's Bags: trade placement unavailable; check your cursor."); return
    end
    ClickTradeButton(slot)
    if safe(GetCursorInfo())=="item" then print("Murphy's Bags: item still held; place it manually or return it to your bag.") end
end
-- A split is committed by dropping the cursor into an empty physical slot.
-- The source and destination can update in separate BAG_UPDATE_DELAYED events.
local pendingMailSplit
local splitEvents=CreateFrame("Frame")
local function verifiedMailSplit(r)
    local a=C_Container.GetContainerItemInfo(r.sourceBag,r.sourceSlot)
    local b=C_Container.GetContainerItemInfo(r.bag,r.slot)
    local function matches(v,n)
        return accessible(v) and type(v)=="table" and (not canaccesstable or canaccesstable(v))
            and safe(v.itemID)==r.id and safe(v.hyperlink)==r.link
            and safe(v.stackCount)==n and safe(v.isLocked)==false
    end
    return matches(a,r.sourceQty-r.qty) and matches(b,r.qty)
        and accessible(GetCursorInfo()) and GetCursorInfo()==nil
end
-- Attach only the verified, committed physical stack; never send the message.
local function finishMailSplit(r)
    if pendingMailSplit~=r or r.committing or not verifiedMailSplit(r) then return end
    pendingMailSplit=nil
    if not mailVisible() or not SendMailFrame or not SendMailFrame:IsVisible()
        or InCombatLockdown() or destroyMode or anySpellPending() then
        print("Murphy: split ready in bags; mail attachment cancelled."); return
    end
    if not ItemLocation or not C_Item or not C_Item.GetItemGUID then
        print("Murphy: split ready in bags; item identity unavailable."); return
    end
    r.guid=safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)))
    if not r.guid then print("Murphy: split ready in bags; item identity unavailable."); return end
    local ok,err=pcall(frame.MailItemClick,frame,r,r.qty)
    if not ok then print("Murphy: automatic attachment unavailable; check your bags and cursor. "..tostring(err)) end
end
splitEvents:RegisterEvent("BAG_UPDATE_DELAYED")
splitEvents:RegisterEvent("ITEM_LOCK_CHANGED")
splitEvents:RegisterEvent("MAIL_CLOSED")
splitEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
splitEvents:SetScript("OnEvent",function(_,event)
    local r=pendingMailSplit
    if not r then return end
    if event=="MAIL_CLOSED" or event=="PLAYER_REGEN_DISABLED" then
        pendingMailSplit=nil; print("Murphy: split verification cancelled; check your bags."); return
    end
    finishMailSplit(r)
end)
-- Mail placement uses one validated physical stack per click, never sends mail.
function frame:MailItemClick(r, amount)
    if not mailVisible() or not SendMailFrame or not SendMailFrame:IsVisible()
        or InCombatLockdown() or destroyMode or anySpellPending() or not r or r.empty then return end
    if auctionVisible() or tradeVisible() or bankVisible() or guildBankVisible()
        or (MerchantFrame and MerchantFrame:IsShown()) then return end
    if not GetCursorInfo or not GetSendMailItem or not GetSendMailItemLink
        or not ClickSendMailItemButton or not C_Container.PickupContainerItem then
        print("Murphy's Bags: mail attachment action unavailable; use /mbagsnative."); return
    end
    local cursor=GetCursorInfo()
    if not accessible(cursor) or cursor~=nil then return end
    local candidate
    for _,member in ipairs(r.members or {r}) do
        local ok,valid=pcall(targetStack,member)
        if ok and valid and (not amount or member.qty>=amount) then candidate=member; break end
    end
    if not candidate then print("Murphy's Bags: no available stack for mail."); return end
    local function emptyMailSlot(i)
        local name=GetSendMailItem(i)
        local link=GetSendMailItemLink(i)
        return accessible(name) and accessible(link) and name==nil and link==nil
    end
    local slot
    for i=1,(ATTACHMENTS_MAX_SEND or 12) do
        if emptyMailSlot(i) then slot=i; break end
    end
    if not slot then print("Murphy's Bags: no empty mail attachment slot."); return end
    if pendingMailSplit then print("Murphy: waiting for previous split to settle."); return end
    if amount and amount<candidate.qty then
        -- Do not attach a split cursor directly: some clients resolve it to the
        -- original full stack. Stage in an empty bag slot and verify before attaching.
        if not C_Container.SplitContainerItem or not C_Container.GetContainerItemID then return end
        local destBag,destSlot
        for bag=0,NUM_BAG_SLOTS or 4 do
            local slots=safe(C_Container.GetContainerNumSlots(bag)) or 0
            for i=1,slots do
                local info=C_Container.GetContainerItemInfo(bag,i)
                local id=C_Container.GetContainerItemID(bag,i)
                if accessible(info) and info==nil and accessible(id) and id==nil then destBag,destSlot=bag,i; break end
            end
            if destBag then break end
        end
        if not destBag then print("Murphy: an empty bag slot is required for a partial mail transfer."); return end
        C_Container.SplitContainerItem(candidate.bag,candidate.slot,amount)
        local kind,id=GetCursorInfo()
        -- Cursor identity is available before the source count changes.
        if safe(kind)~="item" or safe(id)~=candidate.id then
            print("Murphy: split cursor unavailable; nothing attached."); return
        end
        local dest=C_Container.GetContainerItemInfo(destBag,destSlot)
        if not accessible(dest) or dest~=nil then print("Murphy: destination changed; return cursor item to bag."); return end
        local r={bag=destBag,slot=destSlot,id=candidate.id,qty=amount,link=candidate.link,name=candidate.name or r.name,
            sourceBag=candidate.bag,sourceSlot=candidate.slot,sourceQty=candidate.qty,committing=true}
        pendingMailSplit=r
        C_Container.PickupContainerItem(destBag,destSlot)
        r.committing=false
        if not accessible(GetCursorInfo()) or GetCursorInfo()~=nil then
            pendingMailSplit=nil; print("Murphy: split remains on cursor; place it manually. Nothing attached."); return
        end
        -- Handle synchronous clients too, without requiring an extra event.
        finishMailSplit(r)
        if C_Timer and C_Timer.After then C_Timer.After(8,function()
            if pendingMailSplit==r then pendingMailSplit=nil; print("Murphy: split verification timed out; inspect your bags. Nothing attached.") end
        end) end
        return
    else C_Container.PickupContainerItem(candidate.bag,candidate.slot) end
    local kind,id=GetCursorInfo()
    if safe(kind)~="item" or safe(id)~=candidate.id or not mailVisible()
        or not SendMailFrame:IsVisible() or not emptyMailSlot(slot) then
        print("Murphy's Bags: mail placement unavailable; check your cursor."); return
    end
    ClickSendMailItemButton(slot)
    if safe(GetCursorInfo())=="item" then
        print("Murphy's Bags: item remains on cursor; place it manually or return it to your bag.")
    end
end
-- Right-click uses the same native Sell-slot drag receiver as manual placement.
-- Never call SetPostItem, QueryItem or posting methods directly.
local function auctionClick(r)
    if refuseProtected(r) then return end
    if auctionScanLocked() then print("Murphy's Bags: wait for the market scan to finish."); return end
    if not auctionVisible() or destroyMode or InCombatLockdown() or not r or r.empty then return end
    local ah=AuctionHouseFrame
    if (MerchantFrame and MerchantFrame:IsShown()) or tradeVisible() or (BankFrame and BankFrame:IsShown()) or mailVisible() or guildBankVisible() then
        print("Murphy's Bags: conflicting interaction windows; reopen the auction house."); return
    end
    if not checkStack(r) or (SpellIsTargeting and SpellIsTargeting()) then return end
    if not C_AuctionHouse or not C_AuctionHouse.IsSellItemValid or safe(C_AuctionHouse.IsSellItemValid(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)))~=true then
        print("Murphy's Bags: item cannot be auctioned or is not ready."); return
    end
    local function visibleSellFrame()
        if ah.ItemSellFrame and ah.ItemSellFrame:IsVisible() then return ah.ItemSellFrame end
        if ah.CommoditiesSellFrame and ah.CommoditiesSellFrame:IsVisible() then return ah.CommoditiesSellFrame end
    end
    local f=visibleSellFrame()
    if not f then
        -- Use the native tab click, including existing Market tab hooks.
        -- Switch before taking the item onto the cursor.
        local tab=ah.SellTab
        if not tab or type(tab.Click)~="function" or not tab:IsVisible() or not tab:IsEnabled() then
            print("Murphy's Bags: native Sell tab unavailable."); return
        end
        tab:Click()
        f=visibleSellFrame()
    end
    if not f or not auctionVisible() then print("Murphy's Bags: Sell tab not ready; try again."); return end
    local overlay=f.Overlay
    local receiver=overlay and overlay:GetScript("OnReceiveDrag")
    if type(receiver)~="function" or not C_Container.PickupContainerItem then
        print("Murphy's Bags: native drop handler unavailable; drag the item manually."); return
    end
    -- Tab hooks may refresh the UI; revalidate the original stack and cursor.
    if destroyMode or not checkStack(r) or (SpellIsTargeting and SpellIsTargeting()) then return end
    if (MerchantFrame and MerchantFrame:IsShown()) or tradeVisible() or (BankFrame and BankFrame:IsShown()) or mailVisible() or guildBankVisible() then return end
    C_Container.PickupContainerItem(r.bag,r.slot)
    local kind,id=GetCursorInfo()
    if safe(kind)~="item" or safe(id)~=r.id or not auctionVisible() or not f:IsVisible() then
        print("Murphy's Bags: auction pickup unavailable; check your cursor."); return
    end
    receiver(overlay)
    -- Native swap can leave the previous selection on the cursor. Do not discard it.
    if safe(GetCursorInfo())=="item" then print("Murphy's Bags: item remains on cursor; return it to your bag if needed.") end
end
-- Use the native container action only in a verified personal-bank context.
local function bankClick(r)
    if not bankVisible() or InCombatLockdown() or destroyMode or anySpellPending() or not r or r.empty then return end
    if auctionVisible() or tradeVisible() or mailVisible() or guildBankVisible() or (MerchantFrame and MerchantFrame:IsShown()) then return end
    if not GetCursorInfo then return end
    local cursor=GetCursorInfo()
    if not accessible(cursor) or cursor~=nil then return end
    if not targetStack(r) then print("Murphy's Bags: bank item changed or unavailable."); return end
    if type(C_Container.UseContainerItem)~="function" then print("Murphy's Bags: bank action unavailable; use /mbagsnative."); return end
    C_Container.UseContainerItem(r.bag,r.slot)
end
-- Quantity selection is deliberately limited to one physical stack.
function MurphysQuantityPrompt(maximum, name, callback)
    if type(maximum)~="number" or maximum<1 then return end
    local dialog=StaticPopup_Show("MURPHY_SPLIT_QUANTITY",name,tostring(maximum),{max=maximum,action=callback})
    if dialog then
        local edit=dialog.EditBox or dialog.editBox
        if edit then edit:SetText(tostring(maximum)); edit:SetFocus(); edit:HighlightText() end
    end
end
StaticPopupDialogs["MURPHY_SPLIT_QUANTITY"]={
    text="Transfer %s (1-%s)",button1="Transfer",button2="Cancel",hasEditBox=true,
    timeout=0,hideOnEscape=true,whileDead=false,
    OnAccept=function(self,data)
        local edit=self.EditBox or self.editBox
        local n=edit and tonumber(edit:GetText())
        if not data or not n or n~=math.floor(n) or n<1 or n>data.max then print("Murphy: invalid quantity; nothing transferred."); return end
        local ok=pcall(data.action,n)
        if not ok then print("Murphy: transfer unavailable; check your cursor.") end
    end,
}
-- For bank splits, use an empty physical destination slot. Never overwrite a slot.
function MurphysBankSplitTransfer(r,n,withdraw)
    if not bankVisible() or InCombatLockdown() or anySpellPending() or not GetCursorInfo or not accessible(GetCursorInfo()) or GetCursorInfo()~=nil then return end
    local info=C_Container.GetContainerItemInfo(r.bag,r.slot)
    if not accessible(info) or type(info)~="table" or (canaccesstable and not canaccesstable(info)) or safe(info.itemID)~=r.id or safe(info.stackCount)~=r.qty or safe(info.hyperlink)~=r.link or safe(info.isLocked)~=false then print("Murphy: stack changed; retry."); return end
    if n==r.qty then C_Container.UseContainerItem(r.bag,r.slot); return end
    if not C_Container.SplitContainerItem or not C_Container.PickupContainerItem then return end
    local ids={}; local enum=Enum and Enum.BagIndex
    if withdraw then for i=0,NUM_BAG_SLOTS or 4 do ids[#ids+1]=i end
    else
        ids[1]=enum and enum.Bank or BANK_CONTAINER or -1
        local first=enum and enum.BankBag_1 or (NUM_BAG_SLOTS or 4)+1
        if enum and first==enum.ReagentBag then first=first+1 end
        for i=first,first+(NUM_BANKBAGSLOTS or 7)-1 do ids[#ids+1]=i end
    end
    local bag,slot
    for _,b in ipairs(ids) do
        local count=safe(C_Container.GetContainerNumSlots(b)) or 0
        for i=1,count do
            local v=C_Container.GetContainerItemInfo(b,i)
            if accessible(v) and v==nil and C_Container.GetContainerItemID and accessible(C_Container.GetContainerItemID(b,i)) and C_Container.GetContainerItemID(b,i)==nil then bag,slot=b,i; break end
        end
        if bag then break end
    end
    if not bag then print("Murphy: no empty destination slot; nothing transferred."); return end
    C_Container.SplitContainerItem(r.bag,r.slot,n)
    local kind,id=GetCursorInfo()
    if safe(kind)=="item" and safe(id)==r.id and bankVisible() and C_Container.GetContainerItemInfo(bag,slot)==nil then C_Container.PickupContainerItem(bag,slot) end
    if safe(GetCursorInfo())=="item" then print("Murphy: split item remains on cursor; place it manually.") end
end
-- Trade splits: like mail, stage the part in an empty bag slot first, let it settle, then
-- offer that new stack. (Trading straight from a split cursor never worked: old bug.)
local function tradeSplit(candidate,n)
    if not tradeVisible() or InCombatLockdown() or anySpellPending() then return end
    if n>=candidate.qty then tradeClick(candidate); return end
    if not C_Container.SplitContainerItem or not C_Container.GetContainerItemID or not GetCursorInfo then return end
    if not accessible(GetCursorInfo()) or GetCursorInfo()~=nil then return end
    local destBag,destSlot
    for bag=0,NUM_BAG_SLOTS or 4 do
        local slots=safe(C_Container.GetContainerNumSlots(bag)) or 0
        for i=1,slots do
            local info=C_Container.GetContainerItemInfo(bag,i)
            local id=C_Container.GetContainerItemID(bag,i)
            if accessible(info) and info==nil and accessible(id) and id==nil then destBag,destSlot=bag,i; break end
        end
        if destBag then break end
    end
    if not destBag then print("Murphy: an empty bag slot is required to trade part of a stack."); return end
    C_Container.SplitContainerItem(candidate.bag,candidate.slot,n)
    local kind,id=GetCursorInfo()
    if safe(kind)~="item" or safe(id)~=candidate.id then print("Murphy: split cursor unavailable; nothing traded."); return end
    C_Container.PickupContainerItem(destBag,destSlot)
    if not accessible(GetCursorInfo()) or GetCursorInfo()~=nil then print("Murphy: split remains on cursor; place it manually."); return end
    local tries=0
    local function offer()
        tries=tries+1
        if not tradeVisible() or InCombatLockdown() then return end
        local info=C_Container.GetContainerItemInfo(destBag,destSlot)
        local ok=accessible(info) and type(info)=="table" and safe(info.itemID)==candidate.id and safe(info.stackCount)==n and safe(info.isLocked)==false and safe(info.hyperlink)
        local guid=ok and ItemLocation and C_Item.GetItemGUID and safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(destBag,destSlot)))
        if ok and type(guid)=="string" and guid~="" then
            tradeClick({bag=destBag,slot=destSlot,id=candidate.id,qty=n,link=info.hyperlink,guid=guid,name=candidate.name})
        elseif tries<20 and C_Timer and C_Timer.After then C_Timer.After(.15,offer)
        else print("Murphy: split is ready in your bags; drag it to the trade window.") end
    end
    if C_Timer and C_Timer.After then C_Timer.After(.15,offer) else offer() end
end
local function quantityClick(r)
    if destroyMode or InCombatLockdown() or anySpellPending() or not r or r.empty or not (mailVisible() or bankVisible() or tradeVisible()) then return end
    local candidate
    for _,m in ipairs(r.members or {r}) do if targetStack(m) then candidate=m; break end end
    if not candidate then return end
    local isMail=mailVisible()
    MurphysQuantityPrompt(candidate.qty,candidate.name or r.name,function(n)
        if not targetStack(candidate) then print("Murphy: stack changed; retry."); return end
        if tradeVisible() then tradeSplit(candidate,n) elseif isMail then frame:MailItemClick(candidate,n) else MurphysBankSplitTransfer(candidate,n,false) end
    end)
end
local function rightClickAllowed(r)
    if not r or r.empty or not r.guid or destroyMode or InCombatLockdown() then return false end
    if (MerchantFrame and MerchantFrame:IsShown()) or (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (BankFrame and BankFrame:IsShown()) or mailVisible() or guildBankVisible() or (TradeFrame and TradeFrame:IsShown()) then return false end
    if not GetCursorInfo or not accessible(GetCursorInfo()) or GetCursorInfo()~=nil then return false end
    if SpellIsTargeting and SpellIsTargeting() then return false end
    local info=C_Container.GetContainerItemInfo(r.bag,r.slot)
    if not accessible(info) or type(info)~="table" or (canaccesstable and not canaccesstable(info)) then return false end
    if safe(info.itemID)~=r.id or safe(info.stackCount)~=r.qty or safe(info.isLocked)~=false or safe(info.hyperlink)~=r.link or not r.link then return false end
    return ItemLocation and C_Item.GetItemGUID and safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(r.bag,r.slot)))==r.guid
end
local function makeRow(i)
    local b=CreateFrame("Button",nil,list,secureReady and "SecureActionButtonTemplate" or nil); b:EnableMouse(true); b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    if secureReady then
        b:SetAttribute("useOnKeyDown",false)
        -- Arm only on the actual right click, after validating the visible row.
        b:SetScript("PreClick",function(self,which)
            if InCombatLockdown() then return end
            self:SetAttribute("type2",nil); self:SetAttribute("item2",nil)
            self:SetAttribute("target-bag1",nil); self:SetAttribute("target-slot1",nil)
            self.murphyTargetClick=false
            if anySpellPending() then
                self.murphyTargetClick=true
                if which=="LeftButton" and itemTargetPending() and not auctionScanLocked() and not destroyMode
                    and not auctionVisible() and not tradeVisible() and not (MerchantFrame and MerchantFrame:IsShown()) then
                    local ok,valid=pcall(targetStack,self.record)
                    if ok and valid then
                        self:SetAttribute("target-bag1",self.record.bag)
                        self:SetAttribute("target-slot1",self.record.slot)
                    else print("Murphy's Bags: target item changed or unavailable.") end
                end
                return
            end
            if which~="RightButton" then return end
            if IsShiftKeyDown and IsShiftKeyDown() then quantityClick(self.record); return end
            if bankVisible() then local ok=pcall(bankClick,self.record); if not ok then print("Murphy's Bags: bank deposit unavailable; use /mbagsnative.") end; return end
            if auctionVisible() then local ok=pcall(auctionClick,self.record); if not ok then print("Murphy's Bags: auction selection unavailable; drag the item manually.") end; return end
            if tradeVisible() then local ok=pcall(tradeClick,self.record); if not ok then print("Murphy's Bags: trade placement unavailable; use /mbagsnative.") end; return end
            if mailVisible() then local ok=pcall(frame.MailItemClick,frame,self.record); if not ok then print("Murphy's Bags: mail placement unavailable; use /mbagsnative.") end; return end
            if MerchantFrame and MerchantFrame:IsShown() then if vendorClick then vendorClick(self.record) end; return end
            local ok,allowed=pcall(rightClickAllowed,self.record)
            if ok and allowed then
                self:SetAttribute("item2",self.record.bag.." "..self.record.slot)
                self:SetAttribute("type2","item")
            elseif self.record and not self.record.empty and not destroyMode then
                print("Murphy's Bags: item action unavailable; use /mbagsnative.")
            end
        end)
        b:SetScript("PostClick",function(self)
            if not InCombatLockdown() then
                self:SetAttribute("type2",nil); self:SetAttribute("item2",nil)
                self:SetAttribute("target-bag1",nil); self:SetAttribute("target-slot1",nil)
            end
            self.murphyTargetClick=false
        end)
    end
    b.bg=b:CreateTexture(nil,"BACKGROUND"); b.bg:SetAllPoints()
    b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetPoint("LEFT",4,0)
    -- A dedicated child button consumes its own clicks; never invoke the item row.
    b.lock=CreateFrame("Button",nil,b)
    b.lock:SetFrameLevel(b:GetFrameLevel()+3)
    b.lock:RegisterForClicks("LeftButtonUp")
    b.lock:SetSize(14,22)
    b.protection=b.lock:CreateTexture(nil,"ARTWORK"); b.protection:SetPoint("CENTER"); b.protection:SetSize(12,14)
    b.lock:SetScript("OnClick",function()
        if InCombatLockdown() or anySpellPending() or not GetCursorInfo or not accessible(GetCursorInfo()) or GetCursorInfo()~=nil then return end
        local r=b.record
        local ok,valid=pcall(targetStack,r)
        if not ok or not valid then return end
        if destroyMode then disarm() end
        toggleProtected(r)
    end)
    b.lock:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        local r=b.record
        if r and r.id then
            GameTooltip:AddLine(protected(r.id) and "Protected - click to unlock" or "Unprotected - click to lock")
            GameTooltip:AddLine("Applies to all copies of this item.",1,1,1,true)
        end
        GameTooltip:Show()
    end)
    b.lock:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b.lock:EnableMouseWheel(true); b.lock:SetScript("OnMouseWheel",function(_,d) offset=offset-d*(mode=="details" and 3 or 1); draw() end)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b.cells={}; for j,s in ipairs(specs) do b.cells[j]=label(b,s[3],0,s[4],23,"",(j==1 or j==3) and "LEFT" or "RIGHT") end
    b.cells[1]:SetJustifyH("LEFT"); b.cells[3]:SetJustifyH("LEFT")
    b.count=label(b,0,0,50,18,"","RIGHT"); b.count:ClearAllPoints(); b.count:SetPoint("BOTTOMRIGHT",-4,2)
    b:SetScript("OnEnter",hover); b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    local function rowClick(self,which)
        if self.murphyTargetClick or anySpellPending() then return end
        if which=="RightButton" and IsShiftKeyDown and IsShiftKeyDown() then
            if not secureReady then quantityClick(self.record) end
            return
        end
        if self.record and not self.record.empty and MurphysTryDressUp(self.record.link,which) then return end
        -- Modified clicks are non-destructive, even with no active chat edit box.
        if which=="LeftButton" and IsShiftKeyDown and IsShiftKeyDown() then
            local r=self.record
            if r and not r.empty and type(r.link)=="string" then
                MurphysInsertLink(r.link)
            end
            return
        end
        if which=="LeftButton" and destroyMode and self.record and not self.record.empty and not pendingDestroy then
        if refuseProtected(self.record) then return end
        local ok,guid=pcall(checkStack,self.record)
        if not ok or not guid then print("Murphy's Bags: stack unavailable or changed; nothing destroyed."); return end
        pendingDestroy=self.record
        if not StaticPopup_Show("MURPHYS_BAGS_DESTROY",self.record.name.." x"..self.record.qty) then pendingDestroy=nil end
    elseif which=="LeftButton" and not destroyMode then moveSlot(self,false) elseif which=="RightButton" and not secureReady and self.record then print("Murphy's Bags: secure item actions unavailable; use /mbagsnative.") end end
    if secureReady then b:HookScript("OnClick",rowClick) else b:SetScript("OnClick",rowClick) end
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function(self) moveSlot(self,false,true) end)
    b:SetScript("OnReceiveDrag",function(self) moveSlot(self,true) end)
    b:EnableMouseWheel(true); b:SetScript("OnMouseWheel",function(_,d) offset=offset-d*(mode=="details" and 3 or 1); draw() end)
    return b
end
draw=function()
    if InCombatLockdown() then return end
    applyBagTheme(); updateWallet()
    if mode=="icons" and (physical or showEmpty) then buildPhysical() end
    offset=math.max(0,math.min(offset,limit())); syncing=true; scroll:SetMinMaxValues(0,math.max(1,limit())); scroll:SetValue(offset); scroll:SetShown(limit()>0); syncing=false
    local details=mode=="details"; trash:Show(); trash:ClearAllPoints(); trash:SetPoint("TOPLEFT",list,"TOPRIGHT",1,25); trashIcon:SetVertexColor(1,destroyMode and .2 or .85,destroyMode and .2 or .65); local count=visibleLines()*(details and 1 or 14); local start=details and offset or offset*14
    bagStrip:SetShown(not details); if not details then updateBagStrip() end
    list:ClearAllPoints(); list:SetPoint("TOPLEFT",15,details and -130 or -166); list:SetHeight(frame:GetHeight()-(details and 180 or 216))
    lockFilter:ClearAllPoints()
    if details then lockFilter:SetPoint("TOPLEFT",frame,"TOPLEFT",15,-105)
    else lockFilter:SetPoint("TOPLEFT",bagStrip,"TOPLEFT",490,-22) end
    lockFilterIcon:SetTexture(lockPath..(lockMode==2 and "Closed" or "Open"))
    lockFilterIcon:SetVertexColor(lockMode~=0 and 1 or .65,lockMode~=0 and .85 or .65,lockMode==2 and .2 or .65)
    lockFilter:Show()
    for _,h in ipairs(headers) do
        h.b:SetShown(details)
        local key,caption=h.key,h.caption
        if key=="name" and sortKey=="recent" then key,caption="recent","Recent"
        elseif key=="name" and sortKey=="quality" then key,caption="quality","Rarity" end
        h.b:SetText(caption..(sortKey==key and (ascending and " ^" or " v") or ""))
    end
    layoutButton:SetText(physical and "Separate *" or "Separate bags"); emptyButton:SetText(showEmpty and "Empty slots *" or "Empty slots")
    for i=1,count do
        local b=rows[i] or makeRow(i); rows[i]=b; b:ClearAllPoints()
        if details then b:SetPoint("TOPLEFT",0,-(i-1)*23); b:SetSize(790,23); b.icon:SetSize(20,20) else b:SetPoint("TOPLEFT",(i-1)%14*56,-math.floor((i-1)/14)*60); b:SetSize(52,52); b.icon:SetSize(44,44) end
        local r=filtered[start+i]; local heading
        if not details and (physical or showEmpty) then
            local row=physicalRows[offset+math.floor((i-1)/14)+1]; local col=(i-1)%14+1
            r=row and row[col]; heading=(row and col==1 and row.heading) or nil
        end
        b.lock:Hide(); b.lock:ClearAllPoints(); b.icon:ClearAllPoints()
        if details then b.icon:SetPoint("LEFT",15,0); b.icon:SetSize(17,17); b.lock:SetPoint("LEFT",0,0); b.lock:SetSize(14,22) else b.icon:SetPoint("LEFT",4,0); b.lock:SetPoint("TOPRIGHT",-1,-1); b.lock:SetSize(17,19) end
        b.record=r; b:SetShown(r~=nil or heading~=nil)
        if not b.heading then b.heading=label(b,4,0,780,40,"",nil,"GameFontNormal") end
        b.heading:SetShown(heading~=nil); if heading then b.heading:SetText(heading); b:SetSize(780,52); b.icon:Hide(); b.count:Hide(); for _,c in ipairs(b.cells) do c:Hide() end; b.bg:SetColorTexture(bagTheme.row[1],bagTheme.row[2],bagTheme.row[3],.6) end
        if r then
            if not r.empty and r.id then
                b.protection:SetTexture(lockPath..(protected(r.id) and "Closed" or "Open")); b.protection:SetVertexColor(protected(r.id) and 1 or .55,protected(r.id) and .85 or .55,protected(r.id) and .2 or .55); b.protection:Show(); b.lock:Show()
            end
            b.bg:SetColorTexture(destroyMode and .35 or bagTheme.row[1],destroyMode and .06 or bagTheme.row[2],destroyMode and .10 or bagTheme.row[3],details and (i%2==0 and .6 or .24) or .85); b.icon:Show(); b.icon:SetTexture(r.empty and "Interface\\Buttons\\UI-EmptySlot" or r.icon or 134400)
            local vals={r.name or "",tostring(r.displayQty or r.qty or ""),r.kind or "",money(r.price,true),money(r.vendor,true)}
            for j,c in ipairs(b.cells) do c:SetShown(details); c:SetText(vals[j]); c:SetTextColor(1,1,1) end
            local q=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality or -1]; if q then b.cells[1]:SetTextColor(q.r,q.g,q.b) end
            b.count:SetShown(not details); b.count:SetText((r.qty or 0)>1 and r.qty or "")
        end
    end
    for i=count+1,#rows do rows[i].record=nil; rows[i]:Hide() end
    local total,unknown=0,0; for _,r in ipairs(all) do if protected(r.id) then elseif r.total then total=total+r.total elseif not r.bound then unknown=unknown+1 end end
    summary:SetText("Estimated sellable market value: "..money(total).."   |   "..free.." / "..capacity.." slots free")
    footer:SetText(destroyMode and "DESTRUCTION MODE ON | Click a stack to confirm deletion" or string.format("%d visible rows / %d stacks | %d unpriced | %d unreadable slots | %s",#filtered,#all,unknown,skipped,lockLabels[lockMode].." | Drag: move items"))
    for _,c in ipairs(categoryControls) do
        local visible=categoryVisible(c.cat)
        if solo==c.cat then c.mark:SetColorTexture(.25,.85,.95,1); c.name:SetTextColor(.25,.85,.95)
        elseif visible then c.mark:SetColorTexture(1,.78,.12,1); c.name:SetTextColor(1,.78,.12)
        else c.mark:SetColorTexture(.3,.3,.3,1); c.name:SetTextColor(.55,.55,.55) end
    end
    categoryButton:MurphyPresetUpdate()
    if groupButton then groupButton:SetText(grouped and "Group: On" or "Group: Off"); groupButton:SetEnabled(details) end
    detailButton:SetText(details and "Details *" or "Details"); iconButton:SetText(details and "Icons" or "Icons *")
end
filter=function()
    filtered={}; local query=search:GetText():lower()
    local groups={}
    for _,r in ipairs(all) do
        if (lockMode==0 or (lockMode==1 and not protected(r.id)) or (lockMode==2 and protected(r.id))) and categoryVisible(r.category) and (query=="" or r.name:lower():find(query,1,true)) then
            -- Exact hyperlinks preserve random suffixes and other item variations.
            -- Do not merge unknown binding states or unreadable links.
            if grouped and mode=="details" and not destroyMode and r.category~="Armor" and r.category~="Weapon" and type(r.link)=="string" and type(r.bound)=="boolean" then
                local key=r.link.."\031"..tostring(r.bound).."\031"..tostring(protected(r.id))
                local g=groups[key]
                if g then g.displayQty=g.displayQty+r.qty; g.stackCount=g.stackCount+1; g.members[#g.members+1]=r
                else
                    g={}; for k,v in pairs(r) do g[k]=v end
                    g.displayQty=r.qty; g.stackCount=1; g.members={r}; groups[key]=g; filtered[#filtered+1]=g
                end
            else filtered[#filtered+1]=r end
        end
    end
    for _,r in ipairs(filtered) do if r.stackCount==1 then r.displayQty=nil; r.stackCount=nil end end
    sortRows(); draw()
end
-- Record inventory gains independently of presentation/grouping. A complete
-- baseline is required before comparing totals; unreadable slots never erase it.
local function updateRecent(records,complete)
    MurphysBagsDB=MurphysBagsDB or {}
    local db=MurphysBagsDB
    db.recentInventory=db.recentInventory or {}
    local character=UnitGUID("player")
    if not accessible(character) or type(character)~="string" then return end
    local h=db.recentInventory[character] or {counts={}, stamps={}, sequence=0}
    db.recentInventory[character]=h
    if complete then
        local counts={}
        for _,r in ipairs(records) do counts[r.id]=(counts[r.id] or 0)+r.qty end
        if h.initialized then
            local gained={}
            for id,n in pairs(counts) do if n>(h.counts[id] or 0) then gained[#gained+1]=id end end
            if #gained>0 then
                h.sequence=h.sequence+1
                for _,id in ipairs(gained) do h.stamps[id]=h.sequence end
            end
        end
        for id in pairs(h.stamps) do if not counts[id] then h.stamps[id]=nil end end
        h.counts=counts; h.initialized=true
    end
    for _,r in ipairs(records) do r.recent=h.stamps[r.id] or 0 end
end
collect=function(background)
    all={}; slotData={}; bagSizes={}; free=0; capacity=0; skipped=0
    local db=MurphysMarketDB; local key=GetRealmName().." / "..(UnitFactionGroup("player") or "Unknown"); local market=db and db.markets and db.markets[key]; local items=market and market.items or {}
    local maxBag=(Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or NUM_BAG_SLOTS or 4
    for bag=0,maxBag do
        local slots=C_Container.GetContainerNumSlots(bag) or 0; capacity=capacity+slots; bagSizes[bag]=slots
        for slot=1,slots do
            local info=C_Container.GetContainerItemInfo(bag,slot)
            if not accessible(info) then skipped=skipped+1
            elseif not info then free=free+1; slotData[bag..":"..slot]=false
            elseif type(info)~="table" or (canaccesstable and not canaccesstable(info)) then skipped=skipped+1
            else
                local ok,r=pcall(function()
                    local id=safe(info.itemID); local qty=safe(info.stackCount); if type(id)~="number" or type(qty)~="number" or qty<1 then return end
                    local link=safe(info.hyperlink); local icon=safe(info.iconFileID); local quality=safe(info.quality); local bound=safe(info.isBound)
                    if bound==nil and C_Item.IsBound and ItemLocation then local good,value=pcall(function() return C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag,slot)) end); if good then bound=safe(value) end end
                    local name,_,rarity,_,_,kind,_,_,_,texture,vendor,classID=C_Item.GetItemInfo(link or id)
                    name=safe(name); kind=safe(kind); vendor=safe(vendor); classID=safe(classID); local m=items[id]; local price=m and m.medianBuyout
                    if bound~=false or type(price)~="number" or price<=0 then price=nil end
                    local cat=classify(classID)
                    local guid
                    if C_Item.GetItemGUID and ItemLocation then local good,value=pcall(function() return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag,slot)) end); if good then guid=safe(value) end end
                    return {guid=guid,id=id,bag=bag,slot=slot,qty=qty,name=name or (link and link:match("%[(.-)%]")) or (m and m.name) or ("Item "..id),link=link,icon=icon or safe(texture),quality=quality or safe(rarity),bound=bound,kind=kind or "Unknown",category=cat,price=price,total=price and price*qty,vendor=type(vendor)=="number" and vendor or nil}
                end)
                if ok and r then slotData[bag..":"..slot]=r; all[#all+1]=r else skipped=skipped+1 end
            end
        end
    end
    updateRecent(all,skipped==0 and capacity>0)
    if not background then filter() end
end
refresh=function() local ok,err=pcall(collect); if not ok then all={}; filtered={}; slotData={}; bagSizes={}; draw(); footer:SetText("Inventory read failed: "..tostring(err)); print("Murphy's Bags: "..tostring(err)) end end
iconButton=button(normal,290,-43,85,25,"Icons",function() disarm(); mode="icons"; offset=0; save(); filter() end)
detailButton=button(normal,380,-43,85,25,"Details",function() disarm(); mode="details"; offset=0; save(); filter() end)
categoryButton=button(normal,475,-43,122,25,"Load filter...",function() end)
MurphysFilterPresets(categoryButton,"Bags",function()
    return {hidden=hidden,solo=solo,query=search:GetText(),sort=sortKey,asc=ascending,grouped=grouped,mode=mode,lockMode=lockMode,physical=physical,showEmpty=showEmpty}
end,function(p)
    disarm(); hidden=p.hidden or {}; solo=p.solo; sortKey=p.sort; ascending=p.asc; nameClicks=sortKey=="recent" and (ascending and 4 or 3) or sortKey=="quality" and (ascending and 6 or 5) or 0; grouped=p.grouped; mode=p.mode; lockMode=p.lockMode; physical=p.physical; showEmpty=p.showEmpty; offset=0; save(); search:SetText(p.query or ""); search:ClearFocus(); filter()
end,{hidden={},query="",sort="name",asc=true,grouped=true,mode="details",lockMode=0,physical=false,showEmpty=false})
groupButton=button(normal,635,-43,80,25,"Group: On",function() disarm(); grouped=not grouped; offset=0; save(); filter() end)
button(normal,719,-43,66,25,"Refresh",refresh)
search:SetScript("OnTextChanged",function() offset=0; filter() end)
scroll:SetScript("OnValueChanged",function(_,v) if not syncing then offset=math.floor(v+.5); draw() end end)
list:SetScript("OnMouseWheel",function(_,d) offset=offset-d*(mode=="details" and 3 or 1); draw() end)
-- Combat view: one persistent secure action per actual physical bag slot.
-- Never change button attributes, visibility, dimensions or anchors in combat.
local combatSlots={}
local combatCaption=label(combatPanel,18,-43,790,30,"Combat inventory | Right-click an item to use it",nil,"GameFontNormal")
local combatFooter=label(combatPanel,18,-508,600,28,"Physical bag order | Sorting and item management resume after combat"); combatFooter:ClearAllPoints(); combatFooter:SetPoint("BOTTOMLEFT",18,12)
local function paintCombatSlots()
    for _,b in ipairs(combatSlots) do
        if b.active then
            local ok,info=pcall(C_Container.GetContainerItemInfo,b.bag,b.slot)
            local icon,count,locked
            if ok and accessible(info) and type(info)=="table" and (not canaccesstable or canaccesstable(info)) then
                icon=safe(info.iconFileID); count=safe(info.stackCount); locked=safe(info.isLocked)
            end
            b.icon:SetTexture(icon or "Interface\\Buttons\\UI-EmptySlot")
            b.icon:SetDesaturated(locked==true)
            b.count:SetText(type(count)=="number" and count>1 and tostring(count) or "")
            if b.cooldown and C_Container.GetContainerItemCooldown then
                local good,start,duration,enabled=pcall(C_Container.GetContainerItemCooldown,b.bag,b.slot)
                if good and accessible(start) and accessible(duration) and type(start)=="number" and type(duration)=="number" then
                    b.cooldown:SetCooldown(start,duration)
                else b.cooldown:SetCooldown(0,0) end
            end
        end
    end
    updateWallet()
end
local function prepareCombatSlots()
    if InCombatLockdown() then return end
    local slots={}
    local maxBag=(Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or NUM_BAG_SLOTS or 4
    for bag=0,maxBag do
        local n=safe(C_Container.GetContainerNumSlots(bag)) or 0
        for slot=1,n do slots[#slots+1]={bag,slot} end
    end
    local available=math.max(100,frame:GetHeight()-128)
    local cols=math.max(1,math.ceil(math.sqrt(math.max(1,#slots)*790/available)))
    local lines=math.max(1,math.ceil(#slots/cols))
    local pitch=math.min(55,math.floor(790/cols),math.floor(available/lines))
    for i,loc in ipairs(slots) do
        local b=combatSlots[i]
        if not b then
            b=CreateFrame("Button",nil,combatPanel,"SecureActionButtonTemplate")
            b:RegisterForClicks("RightButtonUp")
            b:SetAttribute("useOnKeyDown",false)
            b:SetAttribute("type2","item")
            b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetAllPoints()
            b.count=b:CreateFontString(nil,"OVERLAY","NumberFontNormal"); b.count:SetPoint("BOTTOMRIGHT",-2,2)
            b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
            b.cooldown=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate"); b.cooldown:SetAllPoints(); b.cooldown:EnableMouse(false)
            b:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                local ok=pcall(GameTooltip.SetBagItem,GameTooltip,self.bag,self.slot)
                if not ok then GameTooltip:Hide() else GameTooltip:Show() end
            end)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            combatSlots[i]=b
        end
        b.bag,b.slot,b.active=loc[1],loc[2],true
        b:SetAttribute("item2",b.bag.." "..b.slot)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT",18+(i-1)%cols*pitch,-80-math.floor((i-1)/cols)*pitch)
        b:SetSize(pitch-3,pitch-3); b:Show()
    end
    for i=#slots+1,#combatSlots do local b=combatSlots[i]; b.active=false; b:Hide() end
    paintCombatSlots()
end
-- Independent secure visibility drivers avoid restricted cross-frame handles.
RegisterStateDriver(normal,"visibility","[combat] hide; show")
RegisterStateDriver(combatPanel,"visibility","[combat] show; hide")
local combatEvents=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","ITEM_LOCK_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do combatEvents:RegisterEvent(event) end
combatEvents:SetScript("OnEvent",function(_,event)
    if InCombatLockdown() or event=="BAG_UPDATE_COOLDOWN" or event=="ITEM_LOCK_CHANGED" then paintCombatSlots() else prepareCombatSlots() end
end)
frame:RegisterEvent("PLAYER_LOGIN"); frame:RegisterEvent("ADDON_LOADED"); frame:RegisterEvent("BAG_UPDATE_DELAYED"); frame:RegisterEvent("GET_ITEM_INFO_RECEIVED"); frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED"); frame:RegisterEvent("PLAYER_MONEY"); frame:RegisterEvent("PLAYER_REGEN_DISABLED"); frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" and arg=="MurphysMarket" then
        MurphysBagsDB=MurphysBagsDB or {}; local d=MurphysBagsDB; grouped=d.grouped~=false; physical=d.physical==true; showEmpty=d.showEmpty==true; if d.mode=="icons" then mode="icons" end
        for _,s in ipairs(specs) do if d.sortKey==s[1] then sortKey=d.sortKey end end
        if d.sortKey=="recent" or d.sortKey=="quality" then sortKey=d.sortKey end
        nameClicks=type(d.nameClicks)=="number" and math.max(0,math.min(6,math.floor(d.nameClicks))) or 0
        if d.sortKey=="total" then sortKey="price"; ascending=false; save() elseif type(d.ascending)=="boolean" then ascending=d.ascending end
    elseif event=="PLAYER_REGEN_DISABLED" then
        search:ClearFocus(); disarm()
    elseif event=="PLAYER_MONEY" then
        if frame:IsShown() then updateWallet() end
    elseif event=="GET_ITEM_INFO_RECEIVED" and C_Timer and C_Timer.After then
        -- Item data arrives one item at a time; redraw once for the whole batch.
        if frame:IsShown() and not frame.itemRefreshQueued then
            frame.itemRefreshQueued=true
            C_Timer.After(.2,function() frame.itemRefreshQueued=false; if frame:IsShown() and not InCombatLockdown() then refresh() end end)
        end
    elseif event~="ADDON_LOADED" and not InCombatLockdown() then
        if frame:IsShown() then refresh()
        elseif event=="BAG_UPDATE_DELAYED" or event=="PLAYER_LOGIN" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_EQUIPMENT_CHANGED" then pcall(collect,true) end
    end
end)
frame:SetScript("OnShow",function() if InCombatLockdown() then paintCombatSlots() else prepareCombatSlots(); refresh() end end)
frame:SetScript("OnHide",disarm)
MurphysWindowResize(frame,"bags",340,548,function() if frame:IsShown() then draw() else applyBagTheme() end end,prepareCombatSlots)
-- Keep the native saved binding set intact; persist our override preference only.
do
local bindingOwner=CreateFrame("Frame")
local bindingButton=CreateFrame("Button","MurphysBagsToggleButton",UIParent,"SecureHandlerClickTemplate")
bindingButton:RegisterForClicks("AnyUp")
bindingButton:SetFrameRef("inventory",frame)
bindingButton:SetAttribute("_onclick",[[
    local f=self:GetFrameRef("inventory")
    if f:IsShown() then f:Hide() else f:Show() end
]])
-- Escape dismisses this window via a secure binding, not UISpecialFrames.
SecureHandlerWrapScript(frame,"OnShow",frame,[[ self:SetBindingClick(true,"ESCAPE","MurphysBagsCloseButton","LeftButton") ]])
SecureHandlerWrapScript(frame,"OnHide",frame,[[ self:ClearBindings() ]])
local function settings()
    MurphysBagsDB=MurphysBagsDB or {}
    return MurphysBagsDB
end
local function selectedKey()
    local key=settings().toggleKey
    return type(key)=="string" and key~="" and key or "B"
end
local function nativeAction(key)
    if type(GetBindingAction)~="function" then return nil end
    local ok,action=pcall(GetBindingAction,key)
    if ok and accessible(action) and type(action)=="string" then return action end
end
local function allowed(action)
    return action=="" or action=="TOGGLEBACKPACK" or action=="TOGGLEALLBAGS"
end
local activeKey
local function updateBagBinding()
    if InCombatLockdown() then return false end
    if not ClearOverrideBindings or not SetOverrideBindingClick then return false end
    ClearOverrideBindings(bindingOwner); activeKey=nil
    local key=selectedKey(); local action=nativeAction(key)
    if action~=nil and (allowed(action) or (settings().toggleKey==key and settings().toggleKeyApprovedAction==action)) then
        local ok=pcall(SetOverrideBindingClick,bindingOwner,false,key,"MurphysBagsToggleButton","LeftButton")
        if ok then activeKey=key; return true end
    end
    return false
end
local prompt=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
prompt:SetSize(420,190); prompt:SetPoint("CENTER"); prompt:SetFrameStrata("FULLSCREEN_DIALOG"); prompt:SetClampedToScreen(true)
prompt:SetBackdrop({bgFile="Interface\\ChatFrame\\ChatFrameBackground",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
prompt:SetBackdropColor(.075,.065,.05,.98); prompt:SetBackdropBorderColor(.65,.49,.24,1); prompt:EnableMouse(true); prompt:Hide()
label(prompt,16,-9,388,24,"Murphy's Bags | Keybinding","CENTER","GameFontNormalLarge")
local instruction=label(prompt,16,-36,388,36,"Press the key or combination you want to use.","CENTER")
local selection=label(prompt,16,-74,388,24,"","CENTER","GameFontNormalLarge")
local note=label(prompt,16,-100,388,43,"","CENTER")
local pending,pendingAction
local accept,reset
local function currentText()
    return "Current: "..selectedKey()..(activeKey==selectedKey() and "" or " (inactive)")
end
local function clearPending()
    pending,pendingAction=nil,nil
    selection:SetText(currentText()); note:SetText("Esc cancels. Native bindings are never changed.")
    accept:Disable()
end
local function setKey(key,action)
    if InCombatLockdown() then return end
    local d=settings(); local oldKey,oldApproval=d.toggleKey,d.toggleKeyApprovedAction
    d.toggleKey=key; d.toggleKeyApprovedAction=action
    if updateBagBinding() then prompt:Hide(); print("Murphy's Bags keybind: "..selectedKey())
    else
        d.toggleKey,d.toggleKeyApprovedAction=oldKey,oldApproval; updateBagBinding()
        clearPending(); note:SetText("Binding unavailable. Previous setting restored.")
    end
end
accept=button(prompt,16,-150,124,26,"Apply",function()
    if not pending or InCombatLockdown() then return end
    local action=nativeAction(pending)
    if action==nil or action~=pendingAction then
        clearPending(); note:SetText("Binding changed. Press your key again."); return
    end
    setKey(pending,not allowed(action) and action or nil)
end)
reset=button(prompt,148,-150,124,26,"Default (B)",function()
    if InCombatLockdown() then return end
    local action=nativeAction("B")
    if action~=nil and allowed(action) then setKey(nil,nil)
    else clearPending(); note:SetText("B is already assigned. Choose a key to confirm an override.") end
end)
button(prompt,280,-150,124,26,"Cancel",function() prompt:Hide() end)
prompt:SetScript("OnShow",function(self)
    self:EnableKeyboard(true)
    if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
    clearPending()
end)
prompt:SetScript("OnHide",function(self)
    self:EnableKeyboard(false); pending,pendingAction=nil,nil
end)
local modifiers={LSHIFT=true,RSHIFT=true,SHIFT=true,LCTRL=true,RCTRL=true,CTRL=true,LCONTROL=true,RCONTROL=true,CONTROL=true,LALT=true,RALT=true,ALT=true,LMETA=true,RMETA=true,META=true,UNKNOWN=true}
prompt:SetScript("OnKeyDown",function(self,key)
    if InCombatLockdown() then self:Hide(); return end
    if key=="ESCAPE" then self:Hide(); return end
    if type(key)~="string" or key=="" or modifiers[key] then return end
    local combo=(IsAltKeyDown() and "ALT-" or "")..(IsControlKeyDown() and "CTRL-" or "")..(IsShiftKeyDown() and "SHIFT-" or "")..key
    local action=nativeAction(combo)
    if action==nil then clearPending(); note:SetText("Unable to read that binding. Try another key."); return end
    pending,pendingAction=combo,action; selection:SetText(combo); accept:Enable()
    if allowed(action) then note:SetText("Click Apply to save. Esc cancels.")
    else note:SetText("Already assigned: "..action..". Apply temporarily overrides it while this addon is loaded.") end
end)
SLASH_MURPHYSBAGS1="/mbags"
SlashCmdList.MURPHYSBAGS=function(msg)
    if InCombatLockdown() then return end
    local cmd=(msg or ""):match("^%s*(.-)%s*$"):lower()
    if cmd=="keybind" then prompt:Show()
    elseif cmd=="" then if frame:IsShown() then frame:Hide() else frame:Show() end
    else print("Murphy's Bags: /mbags or /mbags keybind") end
end
bindingOwner:RegisterEvent("PLAYER_LOGIN")
bindingOwner:RegisterEvent("UPDATE_BINDINGS")
bindingOwner:RegisterEvent("PLAYER_REGEN_ENABLED")
bindingOwner:RegisterEvent("PLAYER_REGEN_DISABLED")
bindingOwner:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_DISABLED" then if prompt:IsShown() then prompt:Hide() end
    else updateBagBinding() end
end)
end

-- Merchant-only automatic opening. Do not replace Blizzard globals or bag events.
local merchantEvents=CreateFrame("Frame")
local merchantActive,merchantAuto,merchantNative=false,false,false
local merchantSerial=0
local function merchantVisible()
    return MerchantFrame and MerchantFrame:IsShown()
end
local function vendorSafe()
    return merchantActive and merchantVisible() and not InCombatLockdown() and not destroyMode
        and GetCursorInfo and accessible(GetCursorInfo()) and GetCursorInfo()==nil
        and not (SpellIsTargeting and SpellIsTargeting())
        and not (MerchantFrame.selectedTab and MerchantFrame.selectedTab~=1)
        and not (MerchantFrame.IsRepairMode and MerchantFrame:IsRepairMode())
        and not (InRepairMode and InRepairMode())
end
local selling=false
local function saleInfo(bag,slot,junk)
    local i=C_Container.GetContainerItemInfo(bag,slot)
    if not accessible(i) or type(i)~="table" or (canaccesstable and not canaccesstable(i)) then return end
    if safe(i.isLocked)~=false or safe(i.hasNoValue)~=false then return end
    local id,qty,link=safe(i.itemID),safe(i.stackCount),safe(i.hyperlink)
    if protected(id) then return end
    if type(id)~="number" or type(qty)~="number" or qty<1 or type(link)~="string" then return end
    local name,_,quality,_,_,_,_,_,_,_,price,class=C_Item.GetItemInfo(link)
    if not safe(name) or type(safe(price))~="number" or price<=0 then return end
    if junk then
        if safe(i.quality)~=0 or safe(quality)~=0 or type(safe(class))~="number" or class==12 or safe(i.hasLoot)~=false or safe(i.isReadable)~=false then return end
        if not C_Container.GetContainerItemQuestInfo then return end
        local qi=C_Container.GetContainerItemQuestInfo(bag,slot)
        if not accessible(qi) or type(qi)~="table" or (canaccesstable and not canaccesstable(qi)) then return end
        if not accessible(qi.isQuestItem) or not accessible(qi.questID) or not accessible(qi.isActive) or qi.isQuestItem or qi.questID or qi.isActive then return end
    end
    if not ItemLocation or not C_Item.GetItemGUID then return end
    local guid=safe(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag,slot)))
    if type(guid)~="string" or guid=="" then return end
    return {bag=bag,slot=slot,id=id,qty=qty,link=link,guid=guid,value=price*qty}
end
local function sameSale(a,b)
    return a and b and a.guid==b.guid and a.id==b.id and a.qty==b.qty and a.link==b.link
end
vendorClick=function(r)
    if refuseProtected(r) then return end
    if selling or not r or r.empty or not vendorSafe() then return end
    local ok,v=pcall(saleInfo,r.bag,r.slot,false)
    if not ok or not sameSale(r,v) then return end
    local good=pcall(C_Container.UseContainerItem,r.bag,r.slot)
    if not good then print("Murphy's Bags: vendor sale unavailable; use /mbagsnative.") end
end
local function autoRepair()
    if not vendorSafe() or not CanMerchantRepair or not GetRepairAllCost or not RepairAllItems then return end
    if safe(CanMerchantRepair())~=true then return end
    local cost,allowed=GetRepairAllCost(); cost=safe(cost)
    local cash=safe(GetMoney())
    if safe(allowed)~=true or type(cost)~="number" or cost<=0 or type(cash)~="number" then return end
    if cash<cost then print("Murphy's Bags: insufficient gold for repairs ("..money(cost,true)..")."); return end
    local ok=pcall(RepairAllItems,false)
    if ok then print("Murphy's Bags: repair requested ("..money(cost,true)..").") end
end
local function autoVendor(token,skip)
    if skip or token~=merchantSerial or not vendorSafe() or not C_Timer or not C_Timer.After then return end
    local d=MurphysBagsDB or {}; local queue={}
    if d.autoJunk~=false then
        for bag=0,4 do
            local n=safe(C_Container.GetContainerNumSlots(bag))
            if type(n)=="number" then for slot=1,n do
                local ok,r=pcall(saleInfo,bag,slot,true); if ok and r then queue[#queue+1]=r end
            end end
        end
    end
    local index,count,value=1,0,0
    local function active() return token==merchantSerial and vendorSafe() end
    local function finish(repair)
        if token~=merchantSerial then return end
        selling=false
        if count>0 then print("Murphy's Bags: sold "..count.." junk stack(s), estimated "..money(value,true)..".") end
        if repair and d.autoRepair~=false then pcall(autoRepair) end
    end
    local step
    step=function()
        if not active() then finish(false); return end
        local r=queue[index]; index=index+1
        if not r then finish(true); return end
        local ok,current=pcall(saleInfo,r.bag,r.slot,true)
        if not ok or not sameSale(r,current) then C_Timer.After(.25,step); return end
        local good=pcall(C_Container.UseContainerItem,r.bag,r.slot)
        if not good then finish(false); return end
        local tries=0
        local function verify()
            if not active() then finish(false); return end
            tries=tries+1
            local success,info=pcall(C_Container.GetContainerItemInfo,r.bag,r.slot)
            if success and accessible(info) and info==nil then
                count=count+1; value=value+r.value; step()
            elseif tries<8 then C_Timer.After(.25,verify)
            else print("Murphy's Bags: junk sale not confirmed; stopped."); finish(false) end
        end
        C_Timer.After(.25,verify)
    end
    selling=true; step()
end
SLASH_MURPHYSVENDOR1="/mvendor"
SlashCmdList.MURPHYSVENDOR=function(msg)
    MurphysBagsDB=MurphysBagsDB or {}; local d=MurphysBagsDB
    if msg=="junk" then d.autoJunk=d.autoJunk==false elseif msg=="repair" then d.autoRepair=d.autoRepair==false end
    print("Murphy's Bags: auto junk "..(d.autoJunk==false and "OFF" or "ON")..", auto repair "..(d.autoRepair==false and "OFF" or "ON")..". /mvendor junk or repair to toggle.")
end
local function openMerchantInventory(token)
    if token~=merchantSerial or not merchantActive or merchantNative or InCombatLockdown() or not merchantVisible() then return end
    if type(CloseAllBags)~="function" then return end
    -- Release the merchant's native bag reservation via its own frame.
    CloseAllBags(MerchantFrame)
    if overlay:openAuto() then merchantAuto=true end
end
local function scheduleMerchantInventory()
    local token=merchantSerial
    if C_Timer and C_Timer.After then C_Timer.After(0,function() openMerchantInventory(token) end)
    else openMerchantInventory(token) end
end
frame:HookScript("OnHide",function()
    if overlay.hiding then return end
    merchantAuto=false
    -- Native fallback intentionally keeps the merchant open.
    if not merchantActive or merchantNative or not merchantVisible() or InCombatLockdown() then return end
    -- Invalidate pending sales and deferred bag opens before requesting closure.
    merchantSerial=merchantSerial+1
    merchantActive=false; selling=false
    if type(CloseMerchant)=="function" then CloseMerchant() end
end)
merchantEvents:RegisterEvent("MERCHANT_SHOW")
merchantEvents:RegisterEvent("MERCHANT_CLOSED")
merchantEvents:SetScript("OnEvent",function(_,event)
    merchantSerial=merchantSerial+1
    if event=="MERCHANT_SHOW" then
        merchantActive=true; merchantNative=false; selling=false; disarm()
        local token=merchantSerial; local skip=IsShiftKeyDown and IsShiftKeyDown()
        scheduleMerchantInventory()
        if C_Timer and C_Timer.After then C_Timer.After(.5,function() autoVendor(token,skip) end) end
    else
        merchantActive=false; merchantNative=false; selling=false
        overlay:closeAuto(merchantAuto)
        merchantAuto=false
    end
end)
-- The merchant can show after its event; defer until native OnShow has completed.
-- Hook only the native open routine, never replace it.
if hooksecurefunc and type(OpenAllBags)=="function" then
    hooksecurefunc("OpenAllBags",function(owner)
        if merchantActive and not merchantNative and (owner==MerchantFrame or (owner==nil and merchantVisible())) then
            scheduleMerchantInventory()
        end
    end)
end
-- Trade lifecycle mirrors merchant lifecycle, with independent session state.
local tradeEvents=CreateFrame("Frame")
local tradeActive,tradeAuto,tradeNative=false,false,false
local tradeSerial=0
local function openTradeInventory(token)
    if token~=tradeSerial or not tradeActive or tradeNative or InCombatLockdown() or not tradeVisible() then return end
    if type(CloseAllBags)=="function" then CloseAllBags(TradeFrame) end
    if overlay:openAuto() then tradeAuto=true end
end
local function scheduleTradeInventory()
    local token=tradeSerial
    if C_Timer and C_Timer.After then C_Timer.After(0,function() openTradeInventory(token) end) else openTradeInventory(token) end
end
tradeEvents:RegisterEvent("TRADE_SHOW")
tradeEvents:RegisterEvent("TRADE_CLOSED")
tradeEvents:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED")
tradeEvents:SetScript("OnEvent",function(_,event)
    if event=="TRADE_PLAYER_ITEM_CHANGED" then
        local token=tradeSerial
        if C_Timer and C_Timer.After then C_Timer.After(0,function()
            if token==tradeSerial and tradeActive and frame:IsShown() and not InCombatLockdown() then refresh() end
        end) end
        return
    end
    tradeSerial=tradeSerial+1
    if event=="TRADE_SHOW" then
        tradeActive=true; tradeNative=false; disarm(); scheduleTradeInventory()
    else
        tradeActive=false; tradeNative=false
        local auto=tradeAuto; tradeAuto=false
        overlay:closeAuto(auto)
    end
end)
frame:HookScript("OnHide",function()
    if overlay.hiding then return end
    tradeAuto=false
    if not tradeActive or tradeNative or not tradeVisible() or InCombatLockdown() then return end
    tradeSerial=tradeSerial+1; tradeActive=false
    if type(CloseTrade)=="function" then CloseTrade() end
end)
if hooksecurefunc and type(OpenAllBags)=="function" then
    hooksecurefunc("OpenAllBags",function(owner)
        if tradeActive and not tradeNative and (owner==TradeFrame or (owner==nil and tradeVisible())) then scheduleTradeInventory() end
    end)
end
-- Auction house lifecycle: release only its own native bag reservation.
local auctionEvents=CreateFrame("Frame")
local auctionActive,auctionAuto,auctionNative=false,false,false
local auctionSerial=0
local function openAuctionInventory(token)
    if token~=auctionSerial or not auctionActive or auctionNative or InCombatLockdown() or not auctionVisible() then return end
    if type(CloseAllBags)~="function" then return end
    CloseAllBags(AuctionHouseFrame)
    if overlay:openAuto() then auctionAuto=true end
end
local function scheduleAuctionInventory()
    local token=auctionSerial
    if C_Timer and C_Timer.After then C_Timer.After(0,function() openAuctionInventory(token) end) else openAuctionInventory(token) end
end
auctionEvents:RegisterEvent("AUCTION_HOUSE_SHOW")
auctionEvents:RegisterEvent("AUCTION_HOUSE_CLOSED")
auctionEvents:SetScript("OnEvent",function(_,event)
    auctionSerial=auctionSerial+1
    if event=="AUCTION_HOUSE_SHOW" then
        auctionActive=true; auctionNative=false; disarm(); scheduleAuctionInventory()
    else
        auctionActive=false; auctionNative=false
        local auto=auctionAuto; auctionAuto=false
        overlay:closeAuto(auto)
    end
end)
frame:HookScript("OnHide",function()
    if overlay.hiding then return end
    auctionAuto=false
    -- Closing bags alone allows continued browsing; cancel deferred opening.
    auctionSerial=auctionSerial+1
end)
if hooksecurefunc and type(OpenAllBags)=="function" then
    hooksecurefunc("OpenAllBags",function(owner)
        if AuctionHouseFrame and owner==AuctionHouseFrame then
            if not auctionActive then auctionSerial=auctionSerial+1; auctionActive=true; auctionNative=false end
            if not auctionNative then scheduleAuctionInventory() end
        elseif owner==nil and auctionActive and not auctionNative and auctionVisible() then
            scheduleAuctionInventory()
        end
    end)
end
-- Storage and mail lifecycle: keep native destination windows, replace carried bags.
local function storageSession(openEvent,closeEvent,getOwner)
    local events=CreateFrame("Frame")
    local active,auto,native,serial=false,false,false,0
    local function visible()
        local owner=getOwner(); return owner and owner:IsShown()
    end
    local function schedule()
        local token=serial
        local function open()
            if token~=serial or not active or native or InCombatLockdown() or not visible() then return end
            if openEvent=="BANKFRAME_OPENED" and MurphysBankNeedsNative and MurphysBankNeedsNative() then return end -- bank not set up yet: hands off
            if type(CloseAllBags)~="function" then return end
            CloseAllBags(getOwner())
            if overlay:openAuto() then auto=true end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0,open) else open() end
    end
    events:RegisterEvent(openEvent)
    events:RegisterEvent(closeEvent)
    events:SetScript("OnEvent",function(_,event)
        serial=serial+1
        if event==openEvent then
            active=true; native=false; disarm(); schedule()
        else
            active=false; native=false
            local wasAuto=auto; auto=false
            overlay:closeAuto(wasAuto)
        end
    end)
    frame:HookScript("OnHide",function() if overlay.hiding then return end; auto=false; serial=serial+1 end)
    if hooksecurefunc and type(OpenAllBags)=="function" then
        hooksecurefunc("OpenAllBags",function(owner)
            local destination=getOwner()
            if destination and owner==destination then
                if not active then serial=serial+1; active=true; native=false end
                if not native then schedule() end
            elseif owner==nil and active and not native and visible() then schedule() end
        end)
    end
    return function() native=active or visible() end
end
local bankFallback=storageSession("BANKFRAME_OPENED","BANKFRAME_CLOSED",function() return BankFrame end)
local mailFallback=storageSession("MAIL_SHOW","MAIL_CLOSED",function() return MailFrame end)
local guildBankFallback=storageSession("GUILDBANKFRAME_OPENED","GUILDBANKFRAME_CLOSED",function() return GuildBankFrame end)
-- Explicit fallback for native item actions, including selling and trading.
SLASH_MURPHYSBAGSNATIVE1="/mbagsnative"
SlashCmdList.MURPHYSBAGSNATIVE=function()
    if auctionScanLocked() then print("Murphy's Bags: wait for the market scan to finish."); return end
    if InCombatLockdown() or type(OpenAllBags)~="function" then return end
    overlay.restore=false
    merchantNative=merchantActive; tradeNative=tradeActive; auctionNative=auctionActive or auctionVisible(); bankFallback(); mailFallback(); guildBankFallback()
    if frame:IsShown() then frame:Hide() end
    if tradeActive and tradeVisible() then OpenAllBags(TradeFrame) elseif merchantActive and merchantVisible() then OpenAllBags(MerchantFrame) elseif auctionVisible() then OpenAllBags(AuctionHouseFrame) elseif bankVisible() then OpenAllBags(BankFrame) elseif guildBankVisible() then OpenAllBags(GuildBankFrame) elseif mailVisible() then OpenAllBags(MailFrame) else OpenAllBags() end
end
function MurphysBagsRefresh() if frame:IsShown() and not InCombatLockdown() then refresh() end end
