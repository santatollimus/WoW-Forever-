-- Side panel for the Buy tab, like Murphy's LFG: tick boxes on the right and a filtered list is
-- drawn over Blizzard's results. It reads Blizzard's search box and category but never changes
-- Blizzard's frames. Items come from the last Murphy scan. Nothing here buys, bids or posts.
local DEAL_PERCENT = 25  -- "Deals": lowest price at least this far below the typical price
local DEAL_LISTINGS = 5  -- and at least this many buyout listings, so the typical price means something
local ROW = 20

-- The 49 random suffixes in WoW Forever and what they give.
MurphysItemSuffixes={
    ["of the Bear"]="Str, Sta",["of the Beast"]="Str, Agi, Sta",["of the Boar"]="Str, Spi",["of the Eagle"]="Sta, Int",["of the Falcon"]="Agi, Int",
    ["of the Gorilla"]="Str, Int",["of the Monkey"]="Agi, Sta",["of the Owl"]="Int, Spi",["of the Tiger"]="Str, Agi",["of the Whale"]="Sta, Spi",["of the Wolf"]="Agi, Spi",
    ["of the Bandit"]="Agi, Sta, AP",["of the Champion"]="Str, Sta, Defense",["of the Channeler"]="Sta, Spi, spell",["of the Defender"]="Sta, Defense, spell",
    ["of the Elder"]="Int, Spi, spell",["of the Hierophant"]="Sta, Spi, healing",["of the Knight"]="Str, Sta, spell",["of the Physician"]="Sta, Int, healing",
    ["of the Prophet"]="Int, Spi, healing",["of the Sorcerer"]="Sta, Int, spell",
    ["of Agility"]="Agi",["of Strength"]="Str",["of Stamina"]="Sta",["of Intellect"]="Int",["of Spirit"]="Spi",["of Power"]="AP",["of Defense"]="Defense",["of Eluding"]="Agi, dodge",
    ["of Healing"]="healing",["of Magic"]="spell",["of Concentration"]="mana regen",["of Regeneration"]="health regen",
    ["of Arcane Wrath"]="Arcane dmg",["of Fiery Wrath"]="Fire dmg",["of Frozen Wrath"]="Frost dmg",["of Holy Wrath"]="Holy dmg",["of Nature's Wrath"]="Nature dmg",["of Shadow Wrath"]="Shadow dmg",
    ["of Arcane Resistance"]="Arcane res",["of Fire Resistance"]="Fire res",["of Frost Resistance"]="Frost res",["of Nature Resistance"]="Nature res",["of Shadow Resistance"]="Shadow res",
    ["of Arcane Protection"]="Sta, Arcane res",["of Fire Protection"]="Sta, Fire res",["of Frost Protection"]="Sta, Frost res",["of Nature Protection"]="Sta, Nature res",["of Shadow Protection"]="Sta, Shadow res",
}
-- "Cloak of Night of the Owl" -> "of the Owl", true. An unknown ending returns the last "of ..." and false.
function MurphysSuffixOf(name)
    local from,last=1,nil
    while true do
        local at=name:find(" of ",from,true); if not at then return last,false end
        last=name:sub(at+1); if MurphysItemSuffixes[last] then return last,true end
        from=at+1
    end
end
local function shortSuffix(s) return (s:gsub("^of the ",""):gsub("^of ","")) end

local function public(v) return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v)) end
local function text(v) return public(v) and type(v)=="string" and v~="" and v or nil end
local function number(v) return public(v) and type(v)=="number" and v==v and v or nil end
local function coin(kind) return "|TInterface\\MoneyFrame\\UI-"..kind.."Icon:12:12:1:0|t" end
local GOLD,SILVER,COPPER=coin("Gold"),coin("Silver"),coin("Copper")
local function money(c)
    c=math.max(1,math.floor(c+0.5))
    local g,s,k=math.floor(c/10000),math.floor(c/100)%100,c%100
    if g>=100 then return g..GOLD elseif g>0 then return string.format("%d%s %02d%s",g,GOLD,s,SILVER) elseif s>0 then return string.format("%d%s %02d%s",s,SILVER,k,COPPER) end
    return k..COPPER
end

local ANIMALS={"Bear","Beast","Boar","Eagle","Falcon","Gorilla","Monkey","Owl","Tiger","Whale","Wolf"}
local TITLES={"Bandit","Champion","Channeler","Defender","Elder","Hierophant","Knight","Physician","Prophet","Sorcerer"}
local STATS={"Agility","Strength","Stamina","Intellect","Spirit","Power","Defense","Eluding","Healing","Magic","Concentration","Regeneration"}
local WRATH={"Arcane Wrath","Fiery Wrath","Frozen Wrath","Holy Wrath","Nature's Wrath","Shadow Wrath"}
local RESIST={"Arcane Resistance","Fire Resistance","Frost Resistance","Nature Resistance","Shadow Resistance"}
local PROTECT={"Arcane Protection","Fire Protection","Frost Protection","Nature Protection","Shadow Protection"}

function MurphysMarketCreateFilters(host, getSnapshot)
    local results=host.BrowseResultsFrame
    local enabled,peek=true,false
    local state={minLevel=0,maxLevel=0,maxGold=0,usable=false,deals=false,quality={},suffixes={}}
    local index,source,cursor,building={},nil,nil,false
    local shown,offset,sortKey,ascending={},0,"min",true
    local rows,headers,sync,forSale={}, {}, {}, {}
    local waiting,unloaded,queue,queued=nil,0,{},{}
    local syncing=false
    local nativeText,nativeFilters="",nil
    local draw,apply

    local panel=CreateFrame("Frame",nil,host,"BackdropTemplate")
    panel:SetSize(310,538); panel:SetPoint("TOPLEFT",host,"TOPRIGHT",6,0); panel:SetClampedToScreen(true); panel:EnableMouse(true); panel:Hide()
    panel:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Tooltips/UI-Tooltip-Border",edgeSize=14,insets={left=3,right=3,top=3,bottom=3}})
    local overlay=CreateFrame("Frame",nil,results); overlay:SetAllPoints(results); overlay:SetFrameLevel(results:GetFrameLevel()+60); overlay:EnableMouse(true); overlay:Hide()
    local shade=overlay:CreateTexture(nil,"BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(.06,.05,.045,1)

    local function label(parent,x,y,w,t,style,align)
        local f=parent:CreateFontString(nil,"OVERLAY",style or "GameFontHighlightSmall")
        f:SetPoint("TOPLEFT",x,y); if w then f:SetWidth(w) end; f:SetJustifyH(align or "LEFT"); f:SetWordWrap(false); f:SetText(t or ""); return f
    end
    local function active()
        return state.minLevel>0 or state.maxLevel>0 or state.maxGold>0 or state.usable or state.deals or next(state.quality)~=nil or next(state.suffixes)~=nil
    end

    -- Matching
    local function loadLater(id) if not queued[id] then queued[id]=true; queue[#queue+1]=id end end
    local function details(e)
        if not e.loaded then
            local name,_,_,_,level=C_Item.GetItemInfo(e.id)
            if text(name) then e.loaded=true; e.base=name; e.name=e.suffix and name.." "..e.suffix or name; e.lower=e.name:lower(); e.level=number(level) or e.level end
        end
        return e.loaded
    end
    -- Blizzard's category: a list of {classID, subClassID, inventoryType}; any one may match.
    local function inCategory(e)
        if not nativeFilters or #nativeFilters==0 then return true end
        for _,f in ipairs(nativeFilters) do
            if e.class==f.classID and (f.subClassID==nil or e.sub==f.subClassID) and (f.inventoryType==nil or e.inventory==nil or e.inventory==f.inventoryType) then return true end
        end
        return false
    end
    local function matches(e)
        if next(state.suffixes) and not (e.suffix and state.suffixes[e.suffix]) then return false end
        if next(state.quality) and not state.quality[e.quality] then return false end
        for word in nativeText:lower():gmatch("%S+") do if not e.lower:find(word,1,true) then return false end end
        if not inCategory(e) then return false end
        if state.maxGold>0 and not (e.min and e.min<=state.maxGold*10000) then return false end
        if state.deals and not (e.off and e.off>=DEAL_PERCENT and e.buyouts>=DEAL_LISTINGS) then return false end
        local levels=state.minLevel>0 or state.maxLevel>0
        if levels or state.usable then
            local ready=details(e); if not ready then loadLater(e.id) end
            if levels then
                if not e.level then unloaded=unloaded+1; return false end
                if e.level<state.minLevel or (state.maxLevel>0 and e.level>state.maxLevel) then return false end
            end
            if state.usable then
                if not ready then unloaded=unloaded+1; return false end
                local ok,can=pcall(C_PlayerInfo.CanUseItem,e.id)
                if not ok or not public(can) or not can then return false end
            end
        end
        return true
    end
    local function sortShown()
        table.sort(shown,function(a,b)
            local x,y
            if sortKey=="name" then x,y=a.lower,b.lower else x,y=a[sortKey],b[sortKey] end
            if x==y then if a.lower~=b.lower then return a.lower<b.lower end; return a.id<b.id end
            if x==nil then return false elseif y==nil then return true end
            if ascending then return x<y end
            return x>y
        end)
    end

    -- Panel controls
    local function changed() peek=false; for _,f in ipairs(sync) do f() end; apply() end
    local function check(parent,x,y,caption,get,set,width,tip)
        local b=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate"); b:SetSize(20,20); b:SetPoint("TOPLEFT",x,y)
        label(parent,x+21,y-5,width,caption)
        b:SetScript("OnClick",function(self) set(self:GetChecked() and true or nil); changed() end)
        if tip then
            b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); tip(); GameTooltip:Show() end)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        end
        sync[#sync+1]=function() b:SetChecked(get() and true or false) end
        return b
    end
    check(panel,8,-8,"Additional filters",function() return enabled end,function(v) enabled=v==true end,130)
    local clear=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); clear:SetPoint("TOPRIGHT",-10,-8); clear:SetSize(80,21); clear:SetText("Clear all")
    local boxes={}
    local function numberBox(x,w,key,letters)
        local b=CreateFrame("EditBox",nil,panel,"InputBoxTemplate"); b:SetPoint("TOPLEFT",x,-33); b:SetSize(w,20); b:SetAutoFocus(false); b:SetNumeric(true); b:SetMaxLetters(letters)
        b:SetScript("OnTextChanged",function(self) if not syncing then state[key]=tonumber(self:GetText()) or 0; peek=false; waiting=0.3 end end)
        b:SetScript("OnEnterPressed",function(self) self:ClearFocus() end); b:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        sync[#sync+1]=function() if (tonumber(b:GetText()) or 0)~=state[key] then syncing=true; b:SetText(state[key]>0 and tostring(state[key]) or ""); syncing=false end end
        boxes[#boxes+1]=b; return b
    end
    label(panel,12,-38,nil,"Level","GameFontNormalSmall"); numberBox(52,26,"minLevel",2); label(panel,83,-38,nil,"-"); numberBox(96,26,"maxLevel",2)
    label(panel,154,-38,nil,"Max gold","GameFontNormalSmall"); numberBox(216,50,"maxGold",6)
    for i,b in ipairs(boxes) do b:SetScript("OnTabPressed",function() boxes[i%#boxes+1]:SetFocus() end) end
    for i,q in ipairs({2,3,4}) do
        local c=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        check(panel,8+(i-1)*98,-57,((c and c.hex) or "|cffffffff")..(text(_G["ITEM_QUALITY"..q.."_DESC"]) or ("Quality "..q)).."|r",function() return state.quality[q] end,function(v) state.quality[q]=v end,74)
    end
    check(panel,8,-78,"I can use",function() return state.usable end,function(v) state.usable=v==true end,90,function() GameTooltip:AddLine("Only items this character can use right now") end)
    check(panel,106,-78,"Deals",function() return state.deals end,function(v) state.deals=v==true end,90,function()
        GameTooltip:AddLine("Deals"); GameTooltip:AddLine("At least "..DEAL_PERCENT.."% below the typical price, with "..DEAL_LISTINGS.." or more buyouts listed. Gear is compared with the same item and suffix.",1,1,1,true)
    end)
    -- Suffix check boxes: two pages, so the panel stays as tall as the Auction House.
    local pages={}
    for i=1,2 do pages[i]=CreateFrame("Frame",nil,panel); pages[i]:SetPoint("TOPLEFT",0,-103); pages[i]:SetSize(310,350); pages[i]:SetShown(i==1) end
    local function group(page,y,title,names,prefix,plain)
        label(page,12,y,nil,title,"GameFontNormalSmall"); y=y-15
        for i,name in ipairs(names) do
            local s=prefix..name; local gives=MurphysItemSuffixes[s]
            check(page,8+((i-1)%2)*148,y-math.floor((i-1)/2)*17,plain and name or name.." |cff80c0ff"..gives:gsub(", ","/"):gsub("healing","heal"):gsub(" regen",""):gsub("Defense","Def").."|r",function() return state.suffixes[s] end,function(v) state.suffixes[s]=v end,125,function()
                GameTooltip:AddLine(s); GameTooltip:AddLine(gives,.5,.75,1); GameTooltip:AddLine((forSale[s] or 0).." different items in your last scan",1,1,1)
            end)
        end
        return y-math.ceil(#names/2)*17-5
    end
    local y=group(pages[1],0,"Animals",ANIMALS,"of the "); y=group(pages[1],y,"Titles",TITLES,"of the "); group(pages[1],y,"Single stats",STATS,"of ")
    y=group(pages[2],0,"Spell damage",WRATH,"of ",true); y=group(pages[2],y,"Resistance",RESIST,"of ",true); group(pages[2],y,"Resistance and Stamina",PROTECT,"of ",true)
    local more=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); more:SetPoint("TOPLEFT",10,-458); more:SetSize(290,21); more:SetText("Spell damage and resistance >")
    more:SetScript("OnClick",function()
        local second=not pages[2]:IsShown(); pages[1]:SetShown(not second); pages[2]:SetShown(second)
        more:SetText(second and "< Animals, titles and stats" or "Spell damage and resistance >")
    end)
    local status=label(panel,12,-486,286,"")
    local back=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); back:SetPoint("TOPLEFT",10,-506); back:SetSize(290,22); back:SetText("Back to filtered list")
    back:SetScript("OnClick",function() peek=false; apply(true) end)
    clear:SetScript("OnClick",function()
        state.minLevel,state.maxLevel,state.maxGold,state.usable,state.deals,state.quality,state.suffixes=0,0,0,false,false,{},{}
        for _,b in ipairs(boxes) do b:ClearFocus() end; changed()
    end)

    -- Filtered list
    local list=CreateFrame("Frame",nil,overlay); list:SetPoint("TOPLEFT",4,-24); list:SetPoint("BOTTOMRIGHT",-20,20); list:EnableMouseWheel(true)
    local scroll=CreateFrame("Slider",nil,overlay); scroll:SetOrientation("VERTICAL"); scroll:SetPoint("TOPLEFT",list,"TOPRIGHT",2,0); scroll:SetPoint("BOTTOMLEFT",list,"BOTTOMRIGHT",2,0); scroll:SetWidth(16)
    scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true); scroll:EnableMouseWheel(true); scroll:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    local footer=label(overlay,8,0,550); footer:ClearAllPoints(); footer:SetPoint("BOTTOMLEFT",8,5)
    local empty=list:CreateFontString(nil,"OVERLAY","GameFontHighlight"); empty:SetPoint("CENTER"); empty:SetWidth(440)
    local columns={{"name","Item",24,212,"LEFT"},{"level","Lvl",238,30,"RIGHT"},{"quantity","For sale",270,50,"RIGHT"},{"min","Lowest each",324,84,"RIGHT"},{"typical","Typical each",412,84,"RIGHT"},{"off","vs typical",500,56,"RIGHT"}}
    for _,c in ipairs(columns) do
        local b=CreateFrame("Button",nil,overlay); b:SetPoint("TOPLEFT",c[3]+4,-3); b:SetSize(c[4],20)
        local t=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); t:SetAllPoints(); t:SetJustifyH(c[5]); b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        headers[#headers+1]={text=t,caption=c[2],key=c[1]}
        b:SetScript("OnClick",function()
            if sortKey==c[1] then ascending=not ascending else sortKey=c[1]; ascending=not (c[1]=="off" or c[1]=="quantity") end
            sortShown(); offset=0; draw()
        end)
    end
    -- One live search per click; Blizzard's list shows the current listings to buy from.
    local function searchLive(e)
        if MurphysMarketIsScanning() then return end
        if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then footer:SetText("The Auction House is busy. Try again in a second."); return end
        details(e)
        local query={searchString=e.base or e.name,sorts={{sortOrder=Enum.AuctionHouseSortOrder.Price,reverseSort=false}},filters={},itemClassFilters={}}
        local ok,err=pcall(C_AuctionHouse.SendBrowseQuery,query)
        if not ok then print("Murphy's Market: live search failed: "..tostring(err)); return end
        peek=true; GameTooltip:Hide(); apply(true)
    end
    local function makeRow(i)
        local r=CreateFrame("Button",nil,list); r:SetPoint("TOPLEFT",0,-(i-1)*ROW); r:SetPoint("RIGHT"); r:SetHeight(ROW)
        r:RegisterForClicks("LeftButtonUp"); r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        r.icon=r:CreateTexture(nil,"ARTWORK"); r.icon:SetSize(17,17); r.icon:SetPoint("LEFT",1,0); r.cells={}
        for k,c in ipairs(columns) do local t=r:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); t:SetPoint("LEFT",c[3],0); t:SetWidth(c[4]); t:SetJustifyH(c[5]); t:SetWordWrap(false); r.cells[k]=t end
        r:SetScript("OnClick",function(self)
            local e=self.entry; if not e then return end
            if MurphysTryDressUp(e.link or "item:"..e.id) then return end
            if IsModifiedClick("CHATLINK") then
                local _,link=C_Item.GetItemInfo(e.id); link=e.link or link; if text(link) and MurphysInsertLink then MurphysInsertLink(link) end
            else searchLive(e) end
        end)
        r:SetScript("OnEnter",function(self)
            local e=self.entry; if not e then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); if e.link then GameTooltip:SetHyperlink(e.link) else GameTooltip:SetItemByID(e.id) end
            GameTooltip:AddLine("Click to see live listings",0.5,0.8,1); GameTooltip:Show()
        end)
        r:SetScript("OnLeave",function() GameTooltip:Hide() end)
        return r
    end
    draw=function()
        for _,h in ipairs(headers) do h.text:SetText(h.caption..(sortKey==h.key and (ascending and " ^" or " v") or "")) end
        local visible=math.max(1,math.floor((list:GetHeight() or 0)/ROW)); local limit=math.max(0,#shown-visible)
        offset=math.max(0,math.min(offset,limit))
        syncing=true; scroll:SetMinMaxValues(0,math.max(1,limit)); scroll:SetValue(offset); scroll:SetShown(limit>0); syncing=false
        for i=1,math.max(visible,#rows) do
            local e=i<=visible and shown[offset+i] or nil
            local r=rows[i]; if not r and e then r=makeRow(i); rows[i]=r end
            if r then
                r.entry=e; r:SetShown(e~=nil)
                if e then
                    if not details(e) then loadLater(e.id) end
                    local c=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality]
                    r.icon:SetTexture(e.icon)
                    r.cells[1]:SetText(((c and c.hex) or "|cffffffff")..e.name.."|r")
                    r.cells[2]:SetText(e.level and e.level>0 and tostring(e.level) or "-")
                    r.cells[3]:SetText(tostring(e.quantity))
                    r.cells[4]:SetText(e.min and money(e.min) or "|cff888888bid only|r")
                    r.cells[5]:SetText(e.typical and money(e.typical) or "-")
                    r.cells[6]:SetText(e.off and e.off>=1 and ((e.off>=DEAL_PERCENT and "|cff40ff40-" or "|cffffffff-")..math.floor(e.off).."%|r") or "-")
                end
            end
        end
        local snap=getSnapshot()
        empty:SetText(#shown>0 and "" or building and "Reading your last scan..." or not snap and "No scan yet. Open the Sell tab and click Scan Auction House."
            or next(state.suffixes) and not snap.suffixes and "Your last scan is from before suffixes were saved. Scan again from the Sell tab."
            or unloaded>0 and "Loading item details..." or "Nothing in your last scan matches.")
        footer:SetText(snap and "Scanned "..date("%m/%d %I:%M %p",snap.timestamp).."  |  click an item for live listings" or "")
    end
    apply=function(keep)
        waiting=nil
        local on=enabled and active()
        if on and getSnapshot()~=source then
            source,index,cursor,shown,queue,queued,forSale=getSnapshot(),{},nil,{},{},{},{}
            building=source~=nil
        end
        overlay:SetShown(on and not peek and true or false); back:SetShown(on and peek and true or false)
        if not on then status:SetText(active() and "Filters are off" or "Tick a box to filter"); return end
        if building then status:SetText("Reading your last scan..."); draw(); return end
        shown,unloaded={},0
        for _,e in ipairs(index) do if matches(e) then shown[#shown+1]=e end end
        sortShown(); if not keep then offset=0 end
        status:SetText(peek and "Showing live listings" or #shown.." / "..#index.." matching"..(unloaded>0 and ", loading "..unloaded.." more" or ""))
        draw()
    end

    -- Spread over frames so a big scan never freezes the game.
    local function build()
        local stop=(GetTimePreciseSec and GetTimePreciseSec() or 0)+0.004
        for n=1,400 do
            local id,rec=next(source.items,cursor)
            if id==nil then building=false; apply(); return end
            cursor=id
            local _,_,_,_,icon,class,sub=C_Item.GetItemInfoInstant(id)
            local inventory=C_Item.GetItemInventoryTypeByID and number(C_Item.GetItemInventoryTypeByID(id)) or nil
            local function add(part,suffix)
                local name=text(part.name) or text(rec.name) or ("Item "..id)
                local low,typical,buyouts=number(part.minBuyout),number(part.medianBuyout),part.buyoutListings or 0
                if suffix then forSale[suffix]=(forSale[suffix] or 0)+1 end
                index[#index+1]={id=id,name=name,lower=name:lower(),suffix=suffix,link=text(part.link),icon=icon,class=number(class),sub=number(sub),inventory=inventory,quality=rec.quality or 1,level=number(rec.level),
                    base=suffix and name:sub(-#suffix-1)==" "..suffix and name:sub(1,-#suffix-2) or nil,
                    quantity=part.quantity or 0,min=low,typical=typical,buyouts=buyouts,off=low and typical and typical>0 and buyouts>=3 and (1-low/typical)*100 or nil}
            end
            if rec.variants then for suffix,part in pairs(rec.variants) do add(part,suffix~="" and suffix or nil) end else add(rec) end
            if n%25==0 and GetTimePreciseSec and GetTimePreciseSec()>stop then return end
        end
    end
    -- Reads only: Blizzard's search text and chosen category.
    local function readNative()
        local t=host.SearchBar.SearchBox and host.SearchBar.SearchBox:GetText(); t=public(t) and type(t)=="string" and t or ""
        local c=host.CategoriesList; local f=c.GetCategoryFilterData and c:GetCategoryFilterData() or nil
        if t~=nativeText or f~=nativeFilters then nativeText,nativeFilters=t,f; return true end
    end
    local function buyTab()
        for _,name in ipairs({"BrowseResultsFrame","ItemBuyFrame","CommoditiesBuyFrame"}) do if host[name] and host[name]:IsVisible() then return true end end
    end
    local driver=CreateFrame("Frame",nil,host); local tick=0
    driver:SetScript("OnUpdate",function(_,dt)
        if building and panel:IsShown() then build() end
        for _=1,5 do local id=table.remove(queue); if not id then break end; pcall(C_Item.RequestLoadItemDataByID,id) end
        if waiting then waiting=waiting-dt; if waiting<=0 then apply(true) end end
        tick=tick+dt; if tick<0.15 then return end; tick=0
        local show=buyTab() and true or false
        if show~=panel:IsShown() then
            panel:SetShown(show)
            if show then
                local theme=MurphysWindowColors and MurphysWindowColors()
                if theme then panel:SetBackdropColor(theme.bg[1],theme.bg[2],theme.bg[3],.97); panel:SetBackdropBorderColor(unpack(theme.border)) end
                for _,f in ipairs(sync) do f() end; readNative(); apply(true)
            else for _,b in ipairs(boxes) do b:ClearFocus() end end
        elseif show and results:IsVisible() and readNative() then peek=false; apply() end
    end)
    driver:RegisterEvent("ITEM_DATA_LOAD_RESULT"); driver:RegisterEvent("AUCTION_HOUSE_CLOSED")
    driver:SetScript("OnEvent",function(_,event,id)
        if event=="AUCTION_HOUSE_CLOSED" then peek=false; queue,queued={},{}; panel:Hide()
        elseif public(id) and queued[id] and panel:IsShown() and not waiting then waiting=0.5 end
    end)
    local function wheel(_,delta) offset=offset-delta*3; draw() end
    list:SetScript("OnMouseWheel",wheel); scroll:SetScript("OnMouseWheel",wheel)
    scroll:SetScript("OnValueChanged",function(_,v) if not syncing then offset=math.floor(v+0.5); draw() end end)
    return function() if panel:IsShown() then apply(true) end end
end

-- Side panel for the Sell tab: live listings of the exact item being sold. The native list mixes
-- every suffix ("of the Whale", "of the Owl") together without saying which is which.
-- Clicking a price only fills in the price box; posting is always the player's own click.
function MurphysMarketCreateSellPanel(host, getSnapshot)
    local ROWS,FEE=12,0.05
    local panel=CreateFrame("Frame",nil,host,"BackdropTemplate")
    panel:SetSize(310,538); panel:SetPoint("TOPLEFT",host,"TOPRIGHT",6,0); panel:SetClampedToScreen(true); panel:EnableMouse(true); panel:Hide()
    panel:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Tooltips/UI-Tooltip-Border",edgeSize=14,insets={left=3,right=3,top=3,bottom=3}})
    local function label(x,y,w,style,align,t)
        local f=panel:CreateFontString(nil,"OVERLAY",style or "GameFontHighlightSmall"); f:SetPoint("TOPLEFT",x,y); f:SetWidth(w); f:SetJustifyH(align or "LEFT"); f:SetWordWrap(false); f:SetText(t or ""); return f
    end
    local onlyMine,offset,item,listings,mine,rows,pages,more,dirty,syncing=true,0,nil,{},{},{},0,false,true,false
    local draw
    local title=label(12,-14,286,"GameFontNormal")
    local facts={}
    for i,t in ipairs({"Lowest right now","Typical (last scan)","Vendor pays"}) do label(12,-40-(i-1)*18,130,"GameFontNormalSmall","LEFT",t); facts[i]=label(142,-40-(i-1)*18,156,nil,"RIGHT") end
    local warning=label(12,-98,286)

    local function sellFrame()
        for _,name in ipairs({"ItemSellFrame","CommoditiesSellFrame"}) do local f=host[name]; if f and f:IsVisible() then return f,name=="CommoditiesSellFrame" end end
    end
    local function suffixOfLink(link) local name=text(link) and link:match("|h%[(.-)%]|h"); if name then local s,known=MurphysSuffixOf(name); return known and s or "",name end end
    local function current()
        local f,commodity=sellFrame(); if not f or type(f.GetItem)~="function" then return end
        local loc=f:GetItem(); if not loc or not loc:IsValid() then return nil,f end
        local id=C_Item.GetItemID(loc); if not id then return nil,f end
        local link=text(C_Item.GetItemLink(loc)); local suffix,name=suffixOfLink(link)
        local key=C_AuctionHouse.GetItemKeyFromItem(loc)
        return {id=id,commodity=commodity,name=name or text(C_Item.GetItemName(loc)) or "Item",quality=number(C_Item.GetItemQuality(loc)),suffix=suffix or "",suffixID=key and key.itemSuffix or 0,
            key=not commodity and f.listDisplayedItemKey or nil,stamp=id..":"..(link or "")},f
    end
    local function read()
        listings={}
        if not item then return end
        if item.commodity then
            for i=1,math.min(C_AuctionHouse.GetNumCommoditySearchResults(item.id) or 0,300) do
                local r=C_AuctionHouse.GetCommoditySearchResultInfo(item.id,i)
                if r and number(r.unitPrice) then listings[#listings+1]={price=r.unitPrice,quantity=r.quantity or 1,mine=true,yours=r.containsOwnerItem} end
            end
        elseif item.key then
            for i=1,math.min(C_AuctionHouse.GetNumItemSearchResults(item.key) or 0,600) do
                local r=C_AuctionHouse.GetItemSearchResultInfo(item.key,i); local price=r and number(r.buyoutAmount)
                if price then
                    local s=suffixOfLink(r.itemLink); local id=r.itemKey and r.itemKey.itemSuffix or 0
                    local same; if s~=nil then same=s==item.suffix else same=id==item.suffixID end
                    listings[#listings+1]={price=price,quantity=r.quantity or 1,suffix=s,link=text(r.itemLink),mine=same,yours=r.containsOwnerItem}
                end
            end
            if not more and pages<4 and not C_AuctionHouse.HasFullItemSearchResults(item.key) and #listings>0 then
                pages=pages+1; more=true; pcall(C_AuctionHouse.RequestMoreItemSearchResults,item.key)
            end
        end
        table.sort(listings,function(a,b) return a.price<b.price end)
    end
    -- Lowest price from someone else, so you never undercut yourself.
    local function lowest() for _,l in ipairs(listings) do if l.mine and not l.yours then return l.price end end end
    local function typical()
        local snap=getSnapshot(); local rec=item and snap and snap.items and snap.items[item.id]; if not rec then return end
        local part=rec.variants and rec.variants[item.suffix] or not rec.variants and rec or nil
        return part and number(part.medianBuyout)
    end
    local function setPrice(price)
        local f=sellFrame()
        if not price or not item or not f or not f.PriceInput or MurphysMarketIsScanning() then return end
        f.PriceInput:SetAmount(math.max(1,math.floor(price+0.5))); dirty=true
    end

    local function button(x,w,t,fn,tip)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); b:SetPoint("TOPLEFT",x,-120); b:SetSize(w,23); b:SetText(t); b:SetScript("OnClick",fn)
        b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:AddLine(tip,1,1,1,true); GameTooltip:Show() end); b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        return b
    end
    local under=button(10,100,"Undercut 1",function() local p=lowest(); if p then setPrice(p-1) end end,"One copper below the lowest price for this exact item")
    local match=button(112,92,"Match",function() setPrice(lowest()) end,"Same as the lowest price for this exact item")
    local usual=button(206,94,"Typical",function() setPrice(typical()) end,"The typical price for this exact item in your last scan")

    local filter=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate"); filter:SetSize(20,20); filter:SetPoint("TOPLEFT",8,-152); filter:SetChecked(true)
    local filterText=label(30,-157,268)
    filter:SetScript("OnClick",function(self) onlyMine=self:GetChecked() and true or false; offset=0; draw() end)
    local scroll=CreateFrame("Slider",nil,panel); scroll:SetOrientation("VERTICAL"); scroll:SetPoint("TOPRIGHT",-6,-198); scroll:SetSize(14,ROWS*24); scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true); scroll:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    label(14,-180,90,"GameFontNormalSmall","RIGHT","Price each"); label(112,-180,30,"GameFontNormalSmall","RIGHT","Qty"); label(152,-180,130,"GameFontNormalSmall","LEFT","Suffix")
    local function makeRow(i)
        local b=CreateFrame("Button",nil,panel); b:SetPoint("TOPLEFT",10,-198-(i-1)*24); b:SetSize(276,23); b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        local bg=b:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1,1,1,i%2==0 and .06 or .02)
        local function cell(x,w,align) local t=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); t:SetPoint("LEFT",x,0); t:SetWidth(w); t:SetJustifyH(align); t:SetWordWrap(false); return t end
        b.price=cell(4,90,"RIGHT"); b.quantity=cell(102,30,"RIGHT"); b.suffix=cell(142,132,"LEFT")
        b:SetScript("OnClick",function(self) local e=self.entry; if e and not MurphysTryDressUp(e.link) then setPrice(e.price) end end)
        b:SetScript("OnEnter",function(self)
            local e=self.entry; if not e then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); if e.link then GameTooltip:SetHyperlink(e.link) end; GameTooltip:AddLine("Click to use this price",.5,.8,1); GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        return b
    end
    local empty=label(20,-240,262,"GameFontHighlight","CENTER"); empty:SetWordWrap(true)
    local footer=label(12,-508,286)
    draw=function()
        local count,total=0,0; mine={}
        for _,l in ipairs(listings) do
            total=total+l.quantity; if l.mine then count=count+l.quantity end
            if l.mine or not onlyMine then mine[#mine+1]=l end
        end
        local low,usualPrice=lowest(),typical()
        local vendor=item and number((select(11,C_Item.GetItemInfo(item.id)))); if vendor==0 then vendor=nil end
        local c=item and item.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
        title:SetText(item and ((c and c.hex) or "|cffffffff")..item.name.."|r" or "Murphy's Pricing")
        facts[1]:SetText(low and money(low) or "-"); facts[2]:SetText(usualPrice and money(usualPrice) or "-"); facts[3]:SetText(vendor and money(vendor) or "-")
        local f=sellFrame(); local asking=item and f and f.PriceInput and number(f.PriceInput:GetAmount())
        warning:SetText(asking and asking>0 and vendor and asking*(1-FEE)<=vendor and "|cffff6060A vendor pays as much or more, after a 5% fee|r" or "")
        under:SetEnabled(low~=nil and low>1); match:SetEnabled(low~=nil); usual:SetEnabled(usualPrice~=nil)
        local suffixed=item and not item.commodity and item.suffix~=""
        filter:SetShown(suffixed and true or false); filterText:SetText(suffixed and "Only "..item.suffix or "")
        local limit=math.max(0,#mine-ROWS); offset=math.max(0,math.min(offset,limit))
        syncing=true; scroll:SetMinMaxValues(0,math.max(1,limit)); scroll:SetValue(offset); scroll:SetShown(limit>0); syncing=false
        for i=1,ROWS do
            local e=mine[offset+i]; local b=rows[i]; if e and not b then b=makeRow(i); rows[i]=b end
            if b then
                b.entry=e; b:SetShown(e~=nil)
                if e then
                    b.price:SetText(money(e.price)); b.quantity:SetText(tostring(e.quantity))
                    b.suffix:SetText((e.mine and "|cffffffff" or "|cff999999")..(e.suffix and e.suffix~="" and e.suffix or "").."|r"..(e.yours and " |cff80ff80yours|r" or ""))
                end
            end
        end
        empty:SetText(not item and "Pick an item to sell and its live prices show up here." or #mine>0 and "" or #listings>0 and "Nobody is selling this suffix right now. Untick the box to see the others." or "No listings found.")
        footer:SetText(item and (item.commodity and total.." for sale" or suffixed and count.." "..item.suffix..", "..total.." in all" or total.." for sale")..(more and ", loading more" or "") or "")
    end
    scroll:SetScript("OnValueChanged",function(_,v) if not syncing then offset=math.floor(v+0.5); draw() end end)
    panel:EnableMouseWheel(true); panel:SetScript("OnMouseWheel",function(_,d) offset=offset-d*3; draw() end)

    local driver=CreateFrame("Frame",nil,host); local tick,lastPrice,lastKey=0,nil,nil
    for _,e in ipairs({"ITEM_SEARCH_RESULTS_UPDATED","ITEM_SEARCH_RESULTS_ADDED","COMMODITY_SEARCH_RESULTS_UPDATED","COMMODITY_SEARCH_RESULTS_ADDED","GET_ITEM_INFO_RECEIVED"}) do driver:RegisterEvent(e) end
    driver:SetScript("OnEvent",function(_,event) if event~="GET_ITEM_INFO_RECEIVED" then more=false end; dirty=true end)
    driver:SetScript("OnUpdate",function(_,dt)
        tick=tick+dt; if tick<0.15 then return end; tick=0
        local visible=sellFrame()~=nil
        if visible~=panel:IsShown() then
            panel:SetShown(visible); dirty=true
            local theme=visible and MurphysWindowColors and MurphysWindowColors()
            if theme then panel:SetBackdropColor(theme.bg[1],theme.bg[2],theme.bg[3],.97); panel:SetBackdropBorderColor(unpack(theme.border)) end
        end
        if not visible then return end
        local ok,now,f=pcall(current); if not ok then now,f=nil,nil end
        if (now and now.stamp)~=(item and item.stamp) then offset,pages,more,dirty=0,0,false,true end
        local price=f and f.PriceInput and f.PriceInput:GetAmount() or nil
        if (now and now.key)~=lastKey then lastKey=now and now.key; dirty=true end
        if price~=lastPrice then lastPrice=price; dirty=true end
        item=now
        if dirty then dirty=false; read(); draw() end
    end)
end
