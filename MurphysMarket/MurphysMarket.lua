local VERSION = "0.2.1"
local COOLDOWN = 900
-- Forever can mark API results secret. Never compare or persist those values.
local function public(v) return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v)) end
local function finite(v) return public(v) and type(v)=="number" and v==v and v<math.huge and v>-math.huge end
-- Cooperative work budget, in milliseconds. Never reset the client's profiler.
local SCAN_BUDGET_MS = 1.5
local function scanClock()
    if type(debugprofilestop)=="function" then return debugprofilestop() end
    if type(GetTimePreciseSec)=="function" then return GetTimePreciseSec()*1000 end
end
local function workLimit(maximum, fallback)
    local started=scanClock()
    return function(n)
        if not started then return n>=fallback end
        if n>=maximum then return true end
        local current=scanClock()
        return current and current-started>=SCAN_BUDGET_MS
    end
end
local frame = CreateFrame("Frame")
local state, job, deadline = "idle", nil, 0
local opened, panel, status, details = false
local scanShield, scanTopShield
function MurphysMarketIsScanning() return opened and state ~= "idle" end
local scanStrip, scanButton, scanProgress, scanText, scanDate, refreshScan
local message = "Ready. Scan manually at the Auction House."
local function now() return time() end
local function key()
    return GetRealmName() .. " / " .. (UnitFactionGroup("player") or "Unknown")
end
-- Read-only tooltip valuation. Use the same realm/faction snapshot as inventory.
local function addMarketTooltip(tooltip, data)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    if not public(data) or type(data)~="table" or (canaccesstable and not canaccesstable(data)) then return end
    local id = data.id
    if not finite(id) or id <= 0 then return end
    local db = MurphysMarketDB
    local snapshot = db and db.markets and db.markets[key()]
    local record = snapshot and snapshot.items and snapshot.items[id]
    local price = record and record.medianBuyout
    local label = "Murphy Market / unit: "
    if type(price) == "number" and price > 0 and price < math.huge then
        local c = math.max(1, math.floor(price + 0.5))
        label = label .. string.format("%dg %02ds %02dc", math.floor(c/10000), math.floor(c/100)%100, c%100)
    else
        label = label .. "No market data"
    end
    tooltip:AddLine(label, 1, 0.82, 0)
end
local function registerMarketTooltip()
    if TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall) == "function"
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item ~= nil then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addMarketTooltip)
    end
end
local inventory, refreshInventory
local refreshFilters
local function refresh()
    if not panel or not MurphysMarketDB then return end
    local s = MurphysMarketDB.markets[key()]
    local remaining = math.max(0, (MurphysMarketDB.lastRequest or 0) + COOLDOWN - now())
    status:SetText(message)
    details:SetText(key() .. "\nLast snapshot: " .. (s and date("%Y-%m-%d %H:%M:%S", s.timestamp) or "Never") .. "\nListings: " .. (s and s.listings or 0) .. "   Unique item IDs: " .. (s and s.uniqueItems or 0) .. "\nLocal scan cooldown: " .. (remaining > 0 and (remaining .. " sec") or "Ready"))
    if refreshScan then refreshScan() end
end
local function abort(reason)
    state, job = "idle", nil
    message = reason .. " Previous snapshot retained."
    refresh()
end
local function start()
    if not opened or state ~= "idle" or not scanShield then return end
    if GetCursorInfo and GetCursorInfo() ~= nil then print("Murphy's Market: return the held item before scanning."); return end
    if now() < (MurphysMarketDB.lastRequest or 0) + COOLDOWN then return end
    local a = C_AuctionHouse
    if not a or not a.ReplicateItems or not a.GetNumReplicateItems or not a.GetReplicateItemInfo then
        message = "Required Auction House API unavailable."; refresh(); return
    end
    state, deadline = "waiting", GetTime() + 120
    MurphysMarketDB.lastRequest = now()
    message = "Request sent. Waiting for Blizzard's market data..."
    if GetCurrentKeyBoardFocus then
        local focus=GetCurrentKeyBoardFocus()
        if focus and focus.ClearFocus then focus:ClearFocus() end
    end
    refresh()
    local ok, err = pcall(a.ReplicateItems)
    if not ok then abort("Request failed: " .. tostring(err)) end
end
local host, portraitButton, portraitImage, lastTab, active
local hidden = {}
local function leaveMarket(restore)
    if not active then return end
    active = false
    panel:Hide()
    portraitImage:Hide()
    if restore then
        for _, child in ipairs(hidden) do child:Show() end
    end
    hidden = {}
    if refreshScan then refreshScan() end
end
local function enterMarket()
    if not opened or active or not panel then return end
    -- Normalize to the verified Buy layout before hiding its content.
    host.BuyTab:Click()
    hidden = {}
    for _, child in ipairs({host.SearchBar, host.CategoriesList, host.BrowseResultsFrame}) do
        if child:IsShown() then hidden[#hidden+1]=child; child:Hide() end
    end
    active = true
    if refreshScan then refreshScan() end
    SetPortraitTexture(portraitImage, "player")
    portraitImage:Show()
    panel:Show(); refresh()
end
local function toggleMarket()
    if MurphysMarketIsScanning() then return end
    if active then
        local tab = lastTab or host.BuyTab
        leaveMarket(true)
        tab:Click()
    else
        local tab = lastTab or host.BuyTab
        enterMarket()
        lastTab = tab
    end
end
-- Read-only inventory view. Prices are median listing unit buyouts, in copper.
local function createInventory(parent, marketKey)
    local view = CreateFrame("Frame", nil, parent)
    view:SetPoint("TOPLEFT", 12, -58); view:SetPoint("BOTTOMRIGHT", -12, 12)
    local function label(x,y,w,text,align)
        local f=view:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        f:SetPoint("TOPLEFT",view,"TOPLEFT",x,y); f:SetWidth(w); f:SetJustifyH(align or "LEFT"); f:SetText(text or ""); return f
    end
    local function money(c)
        c=math.floor(c+0.5)
        return string.format("%dg %02ds %02dc",math.floor(c/10000),math.floor(c%10000/100),c%100)
    end
    local function adjusted(p,m) return math.max(1,math.floor(p*(1+m/100)+0.5)) end
    local rows, data, offset, markup = {}, {}, 0, 0
    local syncing = false
    local sortKey, ascending = "name", true
    local headers = {}
    local function sortData()
        local function value(r)
            if sortKey=="adjusted" then return r.price and adjusted(r.price,markup) end
            if sortKey=="name" then return string.lower(r.name) end
            return r[sortKey]
        end
        table.sort(data,function(a,b)
            local av,bv=value(a),value(b)
            if av==nil then return bv==nil and a.id<b.id end
            if bv==nil then return true end
            if av==bv then return a.id<b.id end
            if ascending then return av<bv end
            return av>bv
        end)
        for _,h in ipairs(headers) do
            h.text:SetText(h.caption..(sortKey==h.key and (ascending and " ^" or " v") or ""))
        end
    end
    local summary=label(0,0,700,"", "LEFT")
    local adjustment=label(0,-22,190,"Markup: 0%")
    local slider=CreateFrame("Slider",nil,view,"OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT",125,-25); slider:SetSize(260,16); slider:SetMinMaxValues(-99,2000); slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
    local reset=CreateFrame("Button",nil,view,"UIPanelButtonTemplate"); reset:SetSize(80,22); reset:SetPoint("TOPLEFT",400,-22); reset:SetText("Reset")
    local draw
    local function header(x,w,caption,key,align)
        local b=CreateFrame("Button",nil,view)
        b:SetPoint("TOPLEFT",view,"TOPLEFT",x,-49); b:SetSize(w,20)
        local text=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        text:SetAllPoints(); text:SetJustifyH(align or "LEFT")
        text:SetText(caption)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        headers[#headers+1]={text=text,caption=caption,key=key}
        b:SetScript("OnClick",function()
            if sortKey==key then ascending=not ascending else sortKey=key; ascending=(key=="name") end
            offset=0; sortData(); draw()
        end)
    end
    header(0,220,"Item","name"); header(230,45,"Qty","qty","RIGHT")
    header(285,110,"Market / unit","price","RIGHT"); header(405,115,"Your price / unit","adjusted","RIGHT")
    -- Virtual rows: only the visible portion of the inventory is rendered.
    local list=CreateFrame("Frame",nil,view)
    list:SetPoint("TOPLEFT",0,-73); list:SetPoint("BOTTOMLEFT",0,48); list:SetWidth(530)
    list:EnableMouseWheel(true)
    local scroll=CreateFrame("Slider",nil,view)
    scroll:SetOrientation("VERTICAL")
    scroll:SetPoint("TOPLEFT",list,"TOPRIGHT",4,0)
    scroll:SetPoint("BOTTOMLEFT",list,"BOTTOMRIGHT",4,0)
    scroll:SetWidth(18); scroll:SetMinMaxValues(0,1)
    scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true)
    scroll:EnableMouse(true); scroll:EnableMouseWheel(true)
    local track=scroll:CreateTexture(nil,"BACKGROUND")
    track:SetAllPoints(); track:SetColorTexture(0.10,0.09,0.07,0.9)
    scroll:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    scroll:GetThumbTexture():SetSize(18,24)
    local footer=label(0,0,540,"")
    footer:ClearAllPoints(); footer:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",0,28)
    local warning=label(0,0,540,"")
    warning:ClearAllPoints(); warning:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",0,6)
    local issue=""
    draw=function()
        local base,total,unknown=0,0,0
        for _,r in ipairs(data) do
            if r.price then base=base+r.price*r.qty; total=total+adjusted(r.price,markup)*r.qty else unknown=unknown+1 end
        end
        summary:SetText("Market: "..money(base).."   Proposed: "..money(total).." (priced items)")
        adjustment:SetText(string.format("Markup: %+d%%",markup))
        local visible=math.max(1,math.floor((list:GetHeight() or 0)/20))
        local limit=math.max(0,#data-visible)
        offset=math.max(0,math.min(offset,limit))
        syncing=true
        scroll:SetMinMaxValues(0,math.max(1,limit)); scroll:SetValue(offset)
        scroll:SetShown(limit>0)
        syncing=false
        for i=1,visible do
            if not rows[i] then
                local y=-73-(i-1)*20
                rows[i]={label(0,y,225),label(230,y,45,nil,"RIGHT"),label(285,y,110,nil,"RIGHT"),label(405,y,115,nil,"RIGHT")}
            end
        end
        for i,cells in ipairs(rows) do
            local r=i<=visible and data[offset+i] or nil
            cells[1]:SetText(r and r.name or ""); cells[2]:SetText(r and tostring(r.qty) or "")
            cells[3]:SetText(r and (r.price and money(r.price) or "Unknown") or "")
            cells[4]:SetText(r and (r.price and money(adjusted(r.price,markup)) or "--") or "")
            for _,cell in ipairs(cells) do cell:SetShown(i<=visible) end
        end
        footer:SetText(string.format("%d-%d of %d items | %d unpriced",#data>0 and offset+1 or 0,math.min(#data,offset+visible),#data,unknown))
        warning:SetText(issue~="" and issue or "Median buyout estimate; excludes bound/unknown binding. Not guaranteed proceeds.")
    end
    local function collect()
        data={}; issue=""
        local c=C_Container
        if not c or not c.GetContainerNumSlots or not c.GetContainerItemInfo then issue="Container API unavailable."; draw(); return end
        local snapshot=MurphysMarketDB and MurphysMarketDB.markets[marketKey()]
        local byID={}; local uncertain=0
        local maxBag=(Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or NUM_BAG_SLOTS or 4
        for bag=0,maxBag do
            for slot=1,(c.GetContainerNumSlots(bag) or 0) do
                local info=c.GetContainerItemInfo(bag,slot)
                if type(info)=="table" and info.itemID and (info.stackCount or 0)>0 then
                    local bound=info.isBound
                    if bound==nil and C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot then
                        local ok,result=pcall(function() return C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag,slot)) end)
                        if ok then bound=result end
                    end
                    if bound==false then
                        local id=info.itemID; local r=byID[id]
                        if not r then
                            local s=snapshot and snapshot.items and snapshot.items[id]
                            local p=s and s.medianBuyout
                            local name=(s and s.name) or (info.hyperlink and info.hyperlink:match("%[(.-)%]")) or ("Item "..id)
                            r={id=id,name=name,qty=0,price=type(p)=="number" and p>0 and math.max(1,math.floor(p+0.5)) or nil}; byID[id]=r; data[#data+1]=r
                        end
                        r.qty=r.qty+info.stackCount
                    elseif bound==nil then uncertain=uncertain+1 end
                end
            end
        end
        sortData()
        if uncertain>0 then issue=uncertain.." slots skipped: binding status unavailable." elseif not snapshot then issue="No market snapshot. Scan from Overview." end
        draw()
    end
    local function refreshInventory()
        local ok,err=pcall(collect)
        if not ok then data={}; issue="Inventory read failed; see chat."; print("Murphy's Market: "..tostring(err)); draw() end
    end
    sortData()
    slider:SetValue(0); slider:SetScript("OnValueChanged",function(_,v) markup=math.floor(v+0.5); if sortKey=="adjusted" then sortData() end; draw() end)
    reset:SetScript("OnClick",function() slider:SetValue(0) end)
    scroll:SetScript("OnValueChanged",function(_,v)
        if not syncing then offset=math.floor(v+0.5); draw() end
    end)
    local function wheel(_,delta) offset=offset-delta*3; draw() end
    list:SetScript("OnMouseWheel",wheel)
    scroll:SetScript("OnMouseWheel",wheel)
    list:SetScript("OnSizeChanged",function() if view:IsVisible() then draw() end end)
    view:RegisterEvent("BAG_UPDATE_DELAYED"); view:SetScript("OnEvent",function() if view:IsVisible() then refreshInventory() end end)
    view:SetScript("OnShow",refreshInventory)
    view:Hide()
    return view,refreshInventory
end


-- Intercept track clicks so only dragging the thumb changes position directly.
local function installPrecisionPricing(slider)
    local mouse=CreateFrame("Frame",nil,slider)
    mouse:SetAllPoints(slider)
    mouse:SetFrameLevel(slider:GetFrameLevel()+1)
    mouse:EnableMouse(true)
    local mode, direction, delay, startX, startValue
    local function stop() mode=nil end
    local function cursorX() return GetCursorPosition()/slider:GetEffectiveScale() end
    local function setValue(value)
        local low,high=slider:GetMinMaxValues()
        slider:SetValue(math.max(low,math.min(high,math.floor(value+0.5))))
    end
    local function step() setValue(slider:GetValue()+direction) end
    mouse:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" or not slider:IsEnabled() then return end
        local thumb=slider:GetThumbTexture()
        local center=thumb and thumb:GetCenter()
        if not center then return end
        local x=cursorX()
        if math.abs(x-center)<=thumb:GetWidth()/2 then
            mode="drag"; startX=x; startValue=slider:GetValue()
        else
            mode="step"; direction=x<center and -1 or 1; delay=0.40
            step()
        end
    end)
    mouse:SetScript("OnMouseUp",function(_,button) if button=="LeftButton" then stop() end end)
    mouse:SetScript("OnHide",stop)
    mouse:SetScript("OnUpdate",function(_,dt)
        if not mode then return end
        if not slider:IsEnabled() or not IsMouseButtonDown("LeftButton") then stop(); return end
        if mode=="drag" then
            local low,high=slider:GetMinMaxValues()
            local thumb=slider:GetThumbTexture()
            local width=math.max(1,slider:GetWidth()-(thumb and thumb:GetWidth() or 0))
            setValue(startValue+(cursorX()-startX)*(high-low)/width)
        else
            delay=delay-dt
            if delay<=0 then step(); delay=0.075 end
        end
    end)
end

-- Extend both native sell forms; never select, query or post an item.
local function createSellPricing(f, individual)
    if not f or not f.PostButton or not f.PriceInput then return end
    if type(f.PriceInput.GetAmount)~="function" or type(f.PriceInput.SetAmount)~="function" then return end
    local box=CreateFrame("Frame",nil,f)
    box:SetPoint("TOP",f.PostButton,"BOTTOM",0,-8)
    box:SetSize(210,66)
    local label=box:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    label:SetPoint("TOP",0,0)
    local slider=CreateFrame("Slider",nil,box,"OptionsSliderTemplate")
    slider:SetPoint("TOP",0,-18); slider:SetSize(190,16)
    slider:SetMinMaxValues(-99,2000); slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
    installPrecisionPricing(slider)
    -- The template's "Low" and "High" captions sit on top of Base and Reset.
    for _,name in ipairs({"Low","High","Text"}) do local caption=slider[name]; if caption then caption:SetText(""); caption:Hide() end end
    local reset=CreateFrame("Button",nil,box,"UIPanelButtonTemplate")
    reset:SetSize(62,20); reset:SetPoint("TOPRIGHT",0,-42); reset:SetText("Reset")
    local ref=box:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    ref:SetPoint("TOPLEFT",box,"TOPLEFT",0,-44); ref:SetWidth(145); ref:SetJustifyH("LEFT")
    local base,last,identity=nil,nil,nil
    local syncing=false
    local function money(c)
        local function coin(n,kind) return n.."|TInterface\\MoneyFrame\\UI-"..kind.."Icon:12:12:1:0|t" end
        local g,s,k=math.floor(c/10000),math.floor(c%10000/100),c%100
        if g>0 then return coin(g,"Gold").." "..coin(s,"Silver").." "..coin(k,"Copper") elseif s>0 then return coin(s,"Silver").." "..coin(k,"Copper") end
        return coin(k,"Copper")
    end
    local function preference()
        local p=MurphysMarketDB and MurphysMarketDB.sellMarkup
        if type(p)~="number" or p~=p then return 0 end
        return math.max(-99,math.min(2000,math.floor(p+0.5)))
    end
    local function display(pct)
        syncing=true; slider:SetValue(pct); syncing=false
        label:SetText(string.format("Murphy's Pricing  %+d%%",pct))
    end
    local function inactive()
        display(preference()); slider:Disable(); reset:Disable()
        ref:SetText(individual and "Select a buyout-only item" or "Select a priced item")
    end
    local function read()
        if not f:IsVisible() or type(f.GetItem)~="function" then return end
        -- Do not modify a buyout while a separate starting bid is enabled.
        if individual then
            if f.BuyoutModeCheckButton and f.BuyoutModeCheckButton.GetChecked and not f.BuyoutModeCheckButton:GetChecked() then return end
            if f.SecondaryPriceInput and f.SecondaryPriceInput:IsShown() then return end
        end
        local loc=f:GetItem()
        if not loc or not loc:IsValid() or not C_Item or not C_Item.GetItemID then return end
        local id=C_Item.GetItemID(loc)
        if not id then return end
        local b,s=loc:GetBagAndSlot()
        local price=f.PriceInput:GetAmount()
        return tostring(id)..":"..tostring(b)..":"..tostring(s),price,f.PostButton:IsEnabled()
    end
    local function apply(pct)
        if MurphysMarketIsScanning() then return false end
        local ok,id,price,ready=pcall(read)
        if not ok or not ready or id~=identity or price~=last or not base then return false end
        local target=math.max(1,math.floor(base*(1+pct/100)+0.5))
        if target~=price then
            local applied,actual=pcall(function() f.PriceInput:SetAmount(target); return f.PriceInput:GetAmount() end)
            if not applied or actual~=target then return false end
            last=actual
        end
        display(pct); ref:SetText("Base: "..money(base)); return true
    end
    local function refreshPrice()
        if MurphysMarketIsScanning() then inactive(); return false end
        local ok,id,price,ready=pcall(read)
        if not ok then inactive(); return false end
        if not id then base,last,identity=nil,nil,nil; inactive(); return false end
        if not ready or type(price)~="number" or price<=0 then inactive(); return false end
        if identity~=id then
            identity,base,last=id,price,price
            if not apply(preference()) then inactive(); return false end
        elseif last~=price then
            -- Preserve manual/native price changes; do not compound markup.
            base,last=price,price
            display(preference()); ref:SetText("Base: "..money(base).." (edited)")
        else
            display(preference()); ref:SetText("Base: "..money(base))
        end
        slider:Enable(); reset:Enable(); return true
    end
    slider:SetScript("OnValueChanged",function(_,v)
        if syncing or not base then return end
        local pct=math.floor(v+0.5)
        if apply(pct) then MurphysMarketDB.sellMarkup=pct else inactive() end
    end)
    reset:SetScript("OnClick",function()
        if apply(0) then MurphysMarketDB.sellMarkup=0 else inactive() end
    end)
    local elapsed=0
    box:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=0.15 then elapsed=0; refreshPrice() end
    end)
    box:SetScript("OnHide",inactive)
    inactive()
end

-- Shared scanner header: no native item selection or search calls.
local function createScanStrip()
    -- Shield the auction interface without changing native button scripts or enabled states.
    -- Leave the upper-right native close control uncovered.
    local function shield()
        local f=CreateFrame("Frame",nil,host)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetFrameLevel(100)
        f:EnableMouse(true); f:EnableMouseWheel(true)
        f:SetScript("OnMouseDown",function() end)
        f:SetScript("OnMouseWheel",function() end)
        local shade=f:CreateTexture(nil,"BACKGROUND")
        shade:SetAllPoints(); shade:SetColorTexture(0.02,0.015,0.01,0.46)
        f:Hide(); return f
    end
    scanShield=shield()
    scanShield:SetPoint("TOPLEFT",host,"TOPLEFT",0,-26)
    scanShield:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",0,-38)
    scanTopShield=shield()
    scanTopShield:SetPoint("TOPLEFT",host,"TOPLEFT",0,0)
    scanTopShield:SetPoint("BOTTOMRIGHT",host,"TOPRIGHT",-30,-26)
    local notice=scanShield:CreateFontString(nil,"OVERLAY","GameFontNormal")
    notice:SetPoint("CENTER",0,0)
    notice:SetText("Market scan in progress - trading locked.")
    scanStrip=CreateFrame("Frame",nil,host)
    scanStrip:SetPoint("TOP",host,"TOP",0,-23)
    scanStrip:SetSize(350,46)
    scanStrip:SetFrameLevel(host:GetFrameLevel()+12)
    scanButton=CreateFrame("Button",nil,scanStrip,"UIPanelButtonTemplate")
    scanButton:SetPoint("TOP",0,0); scanButton:SetSize(300,24)
    scanButton:SetScript("OnClick",start)
    scanProgress=CreateFrame("StatusBar",nil,scanStrip)
    scanProgress:SetAllPoints(scanButton)
    scanProgress:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    scanProgress:SetStatusBarColor(0.58,0.43,0.15)
    local bg=scanProgress:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.10,0.09,0.08,1)
    scanProgress:SetMinMaxValues(0,1)
    scanText=scanProgress:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    scanText:SetPoint("CENTER"); scanText:SetWidth(298)
    scanDate=scanStrip:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    scanDate:SetPoint("TOP",scanButton,"BOTTOM",0,-2)
    scanDate:SetWidth(350)
    scanStrip:EnableMouse(true)
    scanStrip:SetScript("OnEnter",function(self)
        local db=MurphysMarketDB
        local snap=db and db.markets[key()]
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:SetText("Murphy's Market")
        if snap then GameTooltip:AddLine(string.format("%d listings | %d unique items",snap.listings or 0,snap.uniqueItems or 0),1,1,1) end
        GameTooltip:AddLine(message,1,1,1,true); GameTooltip:Show()
    end)
    scanStrip:SetScript("OnLeave",function() GameTooltip:Hide() end)
    refreshScan=function()
        if not MurphysMarketDB then return end
        local sell=false
        for _,name in ipairs({"ItemSellFrame","CommoditiesSellFrame","WoWTokenSellFrame"}) do
            local f=host[name]; if f and f:IsVisible() then sell=true end
        end
        local locked=MurphysMarketIsScanning()
        scanShield:SetShown(locked); scanTopShield:SetShown(locked)
        if locked then
            scanStrip:SetFrameStrata("FULLSCREEN_DIALOG"); scanStrip:SetFrameLevel(110)
        else
            scanStrip:SetFrameStrata(host:GetFrameStrata()); scanStrip:SetFrameLevel(host:GetFrameLevel()+12)
        end
        scanStrip:SetShown(locked or (opened and not active and sell))
        local snap=MurphysMarketDB.markets[key()]
        scanDate:SetText(snap and ("Last updated "..date("%m/%d/%Y %I:%M:%S %p",snap.timestamp)) or "Last updated: Never")
        local remaining=math.max(0,(MurphysMarketDB.lastRequest or 0)+COOLDOWN-now())
        scanButton:SetShown(state=="idle")
        scanProgress:SetShown(state~="idle")
        if state=="idle" then
            scanButton:SetEnabled(opened and remaining==0)
            scanButton:SetText(remaining>0 and ("Scan Cooldown: "..remaining.." sec") or "Scan Auction House")
        elseif state=="waiting" then
            scanProgress:SetValue(0); scanText:SetText("Waiting for market data...")
        elseif state=="reading" and job then
            local fraction=job.index/math.max(1,job.total)
            scanProgress:SetValue(fraction)
            scanText:SetText(string.format("%d / %d (%.1f%%)",job.index,job.total,fraction*100))
        elseif state=="summarizing" and job then
            local completed=job.summarized or 0
            local fraction=completed/math.max(1,job.unique)
            scanProgress:SetValue(fraction)
            scanText:SetText(string.format("Summarizing: %d / %d (%.1f%%)",completed,job.unique,fraction*100))
        end
    end
    scanStrip:Hide()
end

-- Position only the native individual-auction buyout confirmation. No clicks,
-- purchase calls, keyboard handling, or changes to native confirmation scripts.
local buyoutHookInstalled=false
local popupPositions=setmetatable({}, {__mode="k"})
local function restoreBuyoutPosition(popup)
    local old=popupPositions[popup]
    if not old then return end
    popupPositions[popup]=nil
    pcall(function()
        popup:ClearAllPoints()
        for _,point in ipairs(old) do popup:SetPoint(unpack(point,1,5)) end
    end)
end
local function findBuyoutPopup()
    if type(StaticPopup_FindVisible)=="function" then
        local p=StaticPopup_FindVisible("BUYOUT_AUCTION")
        if p and p.which=="BUYOUT_AUCTION" and p:IsVisible() then return p end
    end
    for i=1,(tonumber(STATICPOPUP_NUMDIALOGS) or 4) do
        local p=_G["StaticPopup"..i]
        if p and p.which=="BUYOUT_AUCTION" and p:IsVisible() then return p end
    end
end
local function positionBuyoutPopup()
    if not opened or active or state~="idle" or not host or not host:IsVisible() then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local buy=host.ItemBuyFrame
    local button=buy and buy.BuyoutFrame and buy.BuyoutFrame.BuyoutButton
    if not button or not button:IsVisible() then return end
    local popup=findBuyoutPopup()
    if not popup or popupPositions[popup] then return end
    local name=popup:GetName()
    local accept=popup.button1 or popup.Button1 or (name and _G[name.."Button1"])
    if not accept or not accept:IsVisible() then return end
    local bx=button:GetCenter()
    local by=button:GetTop()
    local px=popup:GetCenter()
    local ax=accept:GetCenter()
    local ps=popup:GetEffectiveScale()
    local bs=button:GetEffectiveScale()
    local rootScale=UIParent:GetEffectiveScale()
    if not (bx and by and px and ax and ps and bs and rootScale and rootScale>0) then return end
    local acceptScale=accept:GetEffectiveScale()
    if not acceptScale or ps<=0 or bs<=0 then return end
    local width=popup:GetWidth()*ps/rootScale
    local height=popup:GetHeight()*ps/rootScale
    local screenW,screenH=UIParent:GetWidth(),UIParent:GetHeight()
    if width<=0 or height<=0 or width>screenW-8 or height>screenH-8 then return end
    local x=(bx*bs-(ax*acceptScale-px*ps))/rootScale
    -- Align the actual Accept button, not the popup border, just above Buyout.
    local acceptBottom=accept:GetBottom()
    local popupBottom=popup:GetBottom()
    local y=by*bs/rootScale+2
    if acceptBottom and popupBottom then
        local inset=(acceptBottom*acceptScale-popupBottom*ps)/rootScale
        y=by*bs/rootScale+3-inset
    end
    x=math.max(width/2+4,math.min(screenW-width/2-4,x))
    y=math.max(4,math.min(screenH-height-4,y))
    local old={}
    for i=1,popup:GetNumPoints() do old[i]={popup:GetPoint(i)} end
    if #old==0 then return end
    -- Save only while this dialog is visible; other popup types retain native placement.
    if not popup.MurphyBuyoutPositionHook then
        popup:HookScript("OnHide",restoreBuyoutPosition)
        popup.MurphyBuyoutPositionHook=true
    end
    popupPositions[popup]=old
    local ok=pcall(function()
        popup:ClearAllPoints()
        popup:SetPoint("BOTTOM",UIParent,"BOTTOMLEFT",x*rootScale/ps,y*rootScale/ps)
    end)
    if not ok then restoreBuyoutPosition(popup) end
end
local function installBuyoutPosition()
    if buyoutHookInstalled or type(hooksecurefunc)~="function" or type(StaticPopup_Show)~="function" then return end
    hooksecurefunc("StaticPopup_Show",function(which)
        if which=="BUYOUT_AUCTION" then pcall(positionBuyoutPopup) end
    end)
    buyoutHookInstalled=true
end

local function createPanel()
    if panel then return true end
    host = AuctionHouseFrame
    local portrait = AuctionHouseFramePortrait
    if not host or not portrait or not host.BuyTab or not host.SellTab or not host.AuctionsTab or not host.SearchBar or not host.CategoriesList or not host.BrowseResultsFrame then
        return false
    end
    panel = CreateFrame("Frame", nil, host, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", host, "TOPLEFT", 12, -65)
    panel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -12, 44)
    panel:SetFrameLevel(host:GetFrameLevel()+15)
    panel:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=12, insets={left=4,right=4,top=4,bottom=4}})
    panel:SetBackdropColor(0.09,0.085,0.075,1)
    panel:EnableMouse(true)
    local title = panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",0,-24); title:SetText("Murphy's Market  v"..VERSION)
    details = panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    details:SetPoint("TOPLEFT",24,-70); details:SetPoint("RIGHT",panel,"RIGHT",-24,0); details:SetJustifyH("LEFT"); details:SetJustifyV("TOP")
    status = panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    status:SetPoint("TOPLEFT",24,-155); status:SetPoint("RIGHT",panel,"RIGHT",-24,0); status:SetJustifyH("LEFT"); status:SetJustifyV("TOP")
    local scanHint=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    scanHint:SetPoint("TOP",0,-220); scanHint:SetText("Scan Auction House is now on the Sell tab.")
    local hint=panel:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    hint:SetPoint("BOTTOM",0,18); hint:SetText("Click the portrait or a native tab to return.")
    inventory,refreshInventory=createInventory(panel,key)
    local switch=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    switch:SetSize(120,22); switch:SetPoint("TOPRIGHT",-12,-12); switch:SetText("Inventory")
    switch:SetScript("OnClick",function()
        local show=not inventory:IsShown()
        if show then details:Hide(); status:Hide(); scanHint:Hide(); hint:Hide(); inventory:Show(); switch:SetText("Overview")
        else inventory:Hide(); details:Show(); status:Show(); scanHint:Show(); hint:Show(); switch:SetText("Inventory"); refresh() end
    end)
    panel:Hide()
    portraitButton=CreateFrame("Button",nil,host)
    portraitButton:SetAllPoints(portrait)
    portraitButton:SetFrameLevel(host:GetFrameLevel()+20)
    portraitImage=portraitButton:CreateTexture(nil,"ARTWORK")
    portraitImage:SetAllPoints(); portraitImage:Hide()
    portraitButton:SetScript("OnClick",toggleMarket)
    portraitButton:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText(active and "Return to Auction House" or "Open Murphy's Market"); GameTooltip:Show()
    end)
    portraitButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    for _, tab in ipairs({host.BuyTab,host.SellTab,host.AuctionsTab}) do
        tab:HookScript("OnClick",function(self)
            if active then leaveMarket(self == host.BuyTab) end
            lastTab=self
        end)
    end
    -- Native Sell can be entered by a bag right-click, not just a tab click.
    for _,name in ipairs({"ItemSellFrame","CommoditiesSellFrame","AuctionsFrame","WoWTokenSellFrame"}) do
        local child=host[name]
        local destination=(name=="AuctionsFrame") and host.AuctionsTab or host.SellTab
        if child then
            child:HookScript("OnShow",function()
                if active then leaveMarket(false) end
                lastTab=destination
            end)
        end
    end
    createSellPricing(host.CommoditiesSellFrame)
    createSellPricing(host.ItemSellFrame, true)
    createScanStrip()
    installBuyoutPosition()
    if MurphysMarketCreateFilters then
        local ok,result=pcall(MurphysMarketCreateFilters,host,function() return MurphysMarketDB and MurphysMarketDB.markets[key()] end)
        if ok then refreshFilters=result else print("Murphy's Market: filter panel unavailable: "..tostring(result)) end
    end
    if MurphysMarketCreateSellPanel then
        local ok,err=pcall(MurphysMarketCreateSellPanel,host,function() return MurphysMarketDB and MurphysMarketDB.markets[key()] end)
        if not ok then print("Murphy's Market: sell panel unavailable: "..tostring(err)) end
    end
    lastTab=host.BuyTab
    return true
end
-- Weapons and armor with random stats share one item ID. Keep each suffix ("of the Owl") apart.
local function addVariant(r,id,index,name,count,buyout)
    if r.gear==nil then
        local class=C_Item and C_Item.GetItemInfoInstant and select(6,C_Item.GetItemInfoInstant(id))
        r.gear=class==2 or class==4
    end
    if not r.gear or not MurphysSuffixOf then return end
    local link=C_AuctionHouse.GetReplicateItemLink and C_AuctionHouse.GetReplicateItemLink(index)
    if not public(link) or type(link)~="string" then link=nil end
    local shown=link and link:match("|h%[(.-)%]|h") or (public(name) and type(name)=="string" and name) or ""
    local number=link and tonumber(link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)"))
    local rolled=number~=nil and number~=0
    local suffix,known=MurphysSuffixOf(shown)
    if rolled and not known and C_Item.GetItemInfo then
        local full=C_Item.GetItemInfo(link)
        if public(full) and type(full)=="string" then local s,k=MurphysSuffixOf(full); if s and (k or not suffix) then shown,suffix,known=full,s,k end end
    end
    suffix=suffix or ""
    r.variants=r.variants or {}
    local v=r.variants[suffix]; if not v then v={quantity=0,prices={}}; r.variants[suffix]=v end
    v.quantity=v.quantity+count
    if shown~="" then v.name=shown end
    if rolled then v.rolled=true; v.link=v.link or link end
    if finite(buyout) and buyout>0 then local p=buyout/count; v.prices[#v.prices+1]=p; v.minBuyout=math.min(v.minBuyout or p,p) end
end
local function median(p)
    table.sort(p); local n=#p
    if n>0 then return (p[math.floor((n+1)/2)]+p[math.ceil((n+1)/2)])/2 end
end
-- Drop the split again for items whose own name just happens to contain "of ...".
local function finishVariants(r,id)
    r.gear=nil; if not r.variants then return end
    local base=C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id); base=public(base) and type(base)=="string" and base or nil
    local kinds,random=0,false
    for s,v in pairs(r.variants) do
        if s~="" then
            kinds=kinds+1
            if v.rolled or (MurphysItemSuffixes[s] and base and base~=v.name) then random=true end
        end
    end
    if not random and kinds<2 then r.variants=nil; return end
    for _,v in pairs(r.variants) do v.buyoutListings=#v.prices; v.medianBuyout=median(v.prices); v.prices=nil; v.rolled=nil end
end
local function process()
    local j = job
    local shouldYield=workLimit(300,35)
    local processed=0
    while j.index < j.total do
        local name, _, count, quality, _, level, levelType, _, _, buyout, _, _, _, _, _, _, id = C_AuctionHouse.GetReplicateItemInfo(j.index)
        j.index = j.index + 1
        if finite(id) and id>0 and finite(count) and count>0 then
            local r=j.items[id]
            if not r then r={listings=0,quantity=0,buyoutQuantity=0,prices={},priceTiers={}}; j.items[id]=r; j.unique=j.unique+1 end
            r.listings=r.listings+1; r.quantity=r.quantity+count
            if public(name) and type(name)=="string" and name~="" then r.name=name end
            if finite(quality) and quality>=0 then r.quality=quality end
            if finite(level) and level>=0 and public(levelType) and (levelType==nil or levelType=="" or levelType=="REQ_LEVEL_ABBR") then r.level=level end
            if finite(buyout) and buyout>0 then
                local p=buyout/count
                r.prices[#r.prices+1]=p; r.buyoutQuantity=r.buyoutQuantity+count
                local tier=r.priceTiers[p]; if not tier then tier={qty=0,cost=0}; r.priceTiers[p]=tier end; tier.qty=tier.qty+count; tier.cost=tier.cost+buyout
                r.minBuyout=math.min(r.minBuyout or p,p)
            end
            addVariant(r,id,j.index-1,name,count,buyout)
        else j.skipped=j.skipped+1 end
        processed=processed+1
        if shouldYield(processed) then break end
    end
    if j.index>=j.total then state="summarizing"; j.cursor=nil; j.summarized=0 else message=string.format("Reading listings: %d / %d",j.index,j.total) end
end
local function summarize()
    local j=job
    local shouldYield=workLimit(150,8)
    for i=1,150 do
        local id,r=next(j.items,j.cursor)
        if not id then
            MurphysMarketDB.markets[j.key]={timestamp=now(),suffixes=true,listings=j.total,uniqueItems=j.unique,skipped=j.skipped,items=j.items}
            state,job="idle",nil
            message=string.format("Saved %d item IDs; %d unreadable listings. /reload to flush to disk.",j.unique,j.skipped)
            print("Murphy's Market: "..message); refresh(); if inventory and inventory:IsVisible() then refreshInventory() end; if refreshFilters then refreshFilters() end; return
        end
        j.cursor=id
        local p=r.prices; table.sort(p); local n=#p
        if n>0 then r.medianBuyout=(p[math.floor((n+1)/2)]+p[math.ceil((n+1)/2)])/2 end
        r.buyoutListings=n; r.prices=nil
        finishVariants(r,id)
        if C_Item and C_Item.GetItemInfo then
            local name,_,_,_,_,_,_,_,_,_,vendor=C_Item.GetItemInfo(id)
            if public(name) and type(name)=="string" then r.name=r.name or name end
            if finite(vendor) and vendor>=0 then r.vendorPrice=vendor end
            if finite(vendor) and vendor>=0 then for unit in pairs(r.priceTiers) do if unit>=vendor then r.priceTiers[unit]=nil end end end
        end
        j.summarized=(j.summarized or 0)+1
        if shouldYield(i) then break end
    end
    message=string.format("Summarizing unit prices: %d / %d",j.summarized,j.unique)
end
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
frame:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" and arg=="MurphysMarket" then
        MurphysMarketDB=MurphysMarketDB or {schema=1,markets={}}
        MurphysMarketDB.markets=MurphysMarketDB.markets or {}
        registerMarketTooltip()
        frame:UnregisterEvent("ADDON_LOADED")
    elseif event=="AUCTION_HOUSE_SHOW" then
        opened=true; if createPanel() then leaveMarket(true); lastTab=host.BuyTab; refresh() else print("Murphy's Market: Auction House integration unavailable.") end
    elseif event=="AUCTION_HOUSE_CLOSED" then
        opened=false; if state~="idle" then abort("Auction House closed.") end; if panel then leaveMarket(true); refresh() end
    elseif event=="REPLICATE_ITEM_LIST_UPDATE" and state=="waiting" and opened then
        local ok,total=pcall(C_AuctionHouse.GetNumReplicateItems)
        if not ok then abort("Unable to read market response."); return end
        if not finite(total) or total<=0 then abort("Empty or unavailable response."); return end
        job={total=total,index=0,items={},unique=0,skipped=0,key=key()}; state="reading"; message="Processing market snapshot..."; refresh()
    end
end)
local elapsed=0
frame:SetScript("OnUpdate",function(_,dt)
    if state=="waiting" and GetTime()>deadline then abort("Scan timed out (server cooldown or no response).")
    elseif state=="reading" or state=="summarizing" then
        local ok,err=pcall(state=="reading" and process or summarize)
        if not ok then abort("Processing error: "..tostring(err)) end
    end
    elapsed=elapsed+dt; if elapsed>=0.5 then elapsed=0; if panel and opened then refresh() end end
end)
SLASH_MURPHYSMARKET1="/mmarket"
SlashCmdList.MURPHYSMARKET=function() if opened and createPanel() then toggleMarket() else print("Murphy's Market: Open the Auction House first.") end end

-- Explicit player-requested help only; no automatic chat output.
SLASH_MURPHYSMARKETVERSION1="/mmversion"
SlashCmdList.MURPHYSMARKETVERSION=function()
    print("Murphy's Market "..VERSION.." | Map 0.0.21 | Bags 0.0.54 | Advisor 0.0.31 | Bank 0.0.13 | Loot 0.0.8 | Dungeon 0.0.4")
end
SLASH_MURPHYSMARKETHELP1="/mmhelp"
SlashCmdList.MURPHYSMARKETHELP=function()
    SlashCmdList.MURPHYSMARKETVERSION()
    print("/mmarket - market at Auction House | /mbags - bags | /mbagsnative - native bags")
    print("/mbags keybind - customize the Bags shortcut")
    print("/mbank - bank or cached inventory | /mbanknative - native bank at banker")
    print("/mcs or /mchar - Murphy's Character Sheet: gear, stats and Copy for Murphy")
    print("/mvendor [junk | repair] - settings or toggle auto junk/repair")
    print("/mmap [status | toggle | clear] - map markers and focus")
    print("/magold [toggle | on | off | pause | play | reset] - gold/XP meter")
    print("/magold goal 1-10 | /magold xpgoal 1000-100000 - hourly targets")
    print("/madvisor [auto | alliance | horde] - advisor and faction theme")
    print("/mloot [on | off | retry on | retry off | status] - full-inventory loot advisor")
    print("/mdungeon [status] - dungeon loot and diagnostics | /mmversion - version | /mmhelp - commands")
end
