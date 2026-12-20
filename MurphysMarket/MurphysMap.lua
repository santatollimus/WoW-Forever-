local ADDON = ...
local event = CreateFrame('Frame')
local db, session, pending, seen, names, object = nil, nil, {}, {}, {}, nil
local markers, canvas, hooked = {}, nil, false
local waitingReceipts={}
local WINDOW, CACHE = 12, 15
local refresh, updatePanels
local selected, selectedMap
local focusSource, focusMap, focusCategory, focusItem
local dungeonFocus,dungeonPin,dungeonCanvas
local query=''
local searchBox
local categories = {"Creature", "Herbalism", "Mining", "Treasure", "Rare", "Unknown"}
local colors = {Creature={.88,.58,.27}, Herbalism={.25,.9,.35}, Mining={.55,.76,1}, Treasure={1,.85,.22}, Rare={.8,.4,1}, Unknown={.8,.8,.8}}
local categoryOrder = {Creature=1, Herbalism=2, Mining=3, Treasure=4, Rare=5, Unknown=6}
local function iconText(cat)
    if cat=='Creature' then return '[C]' end
    if cat=='Herbalism' then return '[H]' end
    if cat=='Mining' then return '[M]' end
    if cat=='Treasure' then return '[$]' end
    if cat=='Rare' then return '[R]' end
    return '[?]'
end
local filters = {}
for _,k in ipairs(categories) do filters[k]=true end
local knownHerbs = {Peacebloom=true, Silverleaf=true, Earthroot=true}
-- Reject protected values before comparison, indexing or persistence.
local function public(v)
    return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
local function publicTable(v)
    return public(v) and type(v)=='table' and (not canaccesstable or canaccesstable(v))
end
local function textValue(v)
    return public(v) and type(v)=='string' and v~=''
end
local function tooltipName(d)
    if not publicTable(d) or not publicTable(d.lines) or not publicTable(d.lines[1]) then return end
    local n=d.lines[1].leftText
    if textValue(n) then return n end
end
local function objectCategory(name,lines)
    for _,l in ipairs(publicTable(lines) and lines or {}) do
        local v=publicTable(l) and l.leftText
        local t=textValue(v) and v:lower() or ""
        if t:find("herbalism",1,true) then return "Herbalism" end
        if t:find("mining",1,true) then return "Mining" end
    end
    if knownHerbs[name] then return "Herbalism" end
    local n=(name or ""):lower()
    if n:find("vein",1,true) or n:find("deposit",1,true) then return "Mining" end
    if n:find("chest",1,true) then return "Treasure" end
    return "Unknown"
end
local function category(r)
    if (r.kind=="Creature" or r.kind=="Vehicle") and db and db.rareIDs and r.sourceID and db.rareIDs[r.sourceID] then return "Rare" end
    if r.category and colors[r.category] then return r.category end
    if r.kind=="Creature" or r.kind=="Vehicle" then return "Creature" end
    if r.kind=="GameObject" then return objectCategory(r.name) end
    return "Unknown"
end
-- Classify from local item metadata, never from the item name.
local function isEquipment(id)
    if not public(id) or type(id)~='number' then return false end
    local fn=(C_Item and C_Item.IsEquippableItem) or IsEquippableItem
    if type(fn)=='function' then
        local ok,result=pcall(fn,id)
        if ok and public(result) and (result==true or result==1) then return true end
    end
    -- Positive armor/weapon classification also covers gear for other classes.
    fn=(C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(fn)~='function' then return false end
    local ok,item,itemType,subType,equip,icon,class=pcall(fn,id)
    if not ok or not public(item) or not item or not public(class) then return false end
    return class==2 or class==4
end
local function itemVisible(id)
    return not db or db.showEquipment~=false or not isEquipment(id)
end
local function sourceMatches(r,mapID,name,cat)
    if r.mapID~=mapID or r.name~=name then return false end
    if cat then return (r.category or r.kind)==cat or category(r)==cat end
    return r.kind=='Creature' or r.kind=='Vehicle' or r.category=='Creature'
end
local function matches(r)
    if focusSource then
        return sourceMatches(r,focusMap,focusSource,focusCategory)
    end
    if not filters[category(r)] then return false end
    for _,it in ipairs(r.items) do if itemVisible(it.id) and (not selected or it.id==selected) then return true end end
    return false
end
local function unitPrice(id)
    local market=MurphysMarketDB
    local k=GetRealmName().." / "..(UnitFactionGroup("player") or "Unknown")
    local snap=market and market.markets and market.markets[k]
    local rec=snap and snap.items and snap.items[id]
    local v=rec and rec.medianBuyout
    if type(v)=="number" and v>0 and v<math.huge then return math.max(1,math.floor(v+.5)) end
end
local function fullMoney(v)
    if not v then return 'No market data' end
    return string.format('%dg %02ds %02dc',math.floor(v/10000),math.floor(v/100)%100,v%100)
end
local function money(v)
    if not v then return "--" end
    if v>=10000 then return string.format("%dg%02ds",math.floor(v/10000),math.floor(v/100)%100) end
    if v>=100 then return string.format("%ds%02dc",math.floor(v/100),v%100) end
    return v.."c"
end
local function say(s) print('|cffff66ffMurphy\'s Map:|r '..s) end
local function location()
    local m = C_Map.GetBestMapForUnit('player')
    if not public(m) or not m then return end
    local p = C_Map.GetPlayerMapPosition(m,'player')
    if not public(p) or not p then return end
    local x,y = p:GetXY()
    if public(x) and public(y) and x and y and x>=0 and x<=1 and y>=0 and y<=1 and (x~=0 or y~=0) then return m,x,y end
end
local function itemID(link) return textValue(link) and tonumber(link:match('item:(%d+)')) or nil end
local function sourceID(g) return g and tonumber(g:match('^[^-]+%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-')) end
local function sourceKind(g) return g and g:match('^([^-]+)') or 'Unknown' end
-- Read rarity only from a matching live unit GUID; retain positive observations.
local function rememberUnit(unit)
    if not db or not UnitClassification then return end
    local g=UnitGUID(unit)
    if not textValue(g) or (sourceKind(g)~='Creature' and sourceKind(g)~='Vehicle') then return end
    local id=sourceID(g)
    local okName,n=pcall(UnitName,unit)
    if okName and textValue(n) then names[g]={name=n,at=GetTime()} end
    local ok,c=pcall(UnitClassification,unit)
    if not ok or not textValue(c) then return end
    if id and (c=='rare' or c=='rareelite') then
        if not db.rareIDs[id] then
            db.rareIDs[id]=true
            for _,r in ipairs(db.observations) do
                if r.sourceID==id and (r.kind=='Creature' or r.kind=='Vehicle') then r.category='Rare' end
            end
            if refresh then refresh() end
        end
    end
end
local function remember(t,d)
    if t~=GameTooltip or not publicTable(d) or not public(d.type) then return end
    local n=tooltipName(d)
    if not n then return end
    if d.type==2 and textValue(d.guid) then names[d.guid]={name=n,at=GetTime()}
    elseif d.type==4 then object={name=n,at=GetTime(),category=objectCategory(n,d.lines)} end
end
local function identify(g, cursor, now)
    local kind=sourceKind(g)
    local id=sourceID(g)
    if kind=='Creature' or kind=='Vehicle' then
        local target=UnitGUID('target')
        if textValue(target) and target==g then
            local n=UnitName('target'); if textValue(n) then return n,kind,id,'guid' end
        end
        if publicTable(cursor) and textValue(cursor.guid) and cursor.guid==g then
            local n=tooltipName(cursor); if n then return n,kind,id,'guid' end
        end
        if names[g] then return names[g].name,kind,id,'guid' end
    elseif kind=='GameObject' and object and now-object.at<=CACHE then
        return object.name,kind,id,'tooltip (inferred)',object.category
    end
    return kind..(id and (' #'..id) or ''),kind,id,'unknown'
end
local function hideTooltip(f) if GameTooltip:IsOwned(f) then GameTooltip:Hide() end end
local function markerItem(records)
    if focusSource and focusItem then return focusItem end
    if selected then return selected end
    local totals={}
    for _,r in ipairs(records) do
        for _,it in ipairs(r.items) do if focusSource or itemVisible(it.id) then totals[it.id]=(totals[it.id] or 0)+it.quantity end end
    end
    local best,qty
    for id,n in pairs(totals) do
        if not best or n>qty or (n==qty and id<best) then best,qty=id,n end
    end
    return best
end
-- Persist quality on observed loot, including old records resolved from item data.
local requestedQuality={}
local function lootQuality(it)
    if type(it.quality)=='number' then return it.quality end
    local fn=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return end
    local ok,_,_,q=pcall(fn,it.id)
    if ok and public(q) and type(q)=='number' and q>=0 then
        it.quality=q; return q
    end
    if not requestedQuality[it.id] and C_Item and C_Item.RequestLoadItemDataByID then
        requestedQuality[it.id]=true
        pcall(C_Item.RequestLoadItemDataByID,it.id)
    end
end
local function chestTexture(q)
    if q>=5 then return 132595 end
    if q>=3 then return 132597 end
    if q==2 then return 132596 end
    return 132594
end
local function treasureQuality(records)
    local highest=-1
    for _,r in ipairs(records) do
        for _,it in ipairs(r.items) do
            local q=lootQuality(it)
            if q and q>highest then highest=q end
        end
    end
    return highest
end
local function configureMarker(f, records, allTreasure)
    local r=records[1]
    local cat=category(r)
    local col=colors[cat] or colors.Unknown
    local id=markerItem(records)
    local icon=id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    local outlined=(selected and selectedMap==r.mapID) or (focusSource and focusMap==r.mapID)
    -- Treasure markers represent the source, not the loot or selected item.
    if cat=='Treasure' then icon=chestTexture(treasureQuality(allTreasure or records)) end
    f.itemIcon:SetTexture(icon or 'Interface\\Icons\\INV_Misc_QuestionMark')
    f.itemIcon:SetSize(outlined and 12 or 8,outlined and 12 or 8)
    f.itemIcon:Show()
    f.edge:SetSize(outlined and 14 or 10,outlined and 14 or 10)
    f.edge:SetColorTexture(col[1],col[2],col[3],1)
    f.ring:SetShown(not not outlined)
end
local function newMarker(c)
    local f=CreateFrame('Frame',nil,c)
    f:SetSize(22,22); f:SetFrameStrata('HIGH'); f:SetFrameLevel(c:GetFrameLevel()+100)
    f.edge=f:CreateTexture(nil,'ARTWORK'); f.edge:SetPoint('CENTER')
    f.itemIcon=f:CreateTexture(nil,'OVERLAY'); f.itemIcon:SetPoint('CENTER')
    f.ring=f:CreateTexture(nil,'ARTWORK'); f.ring:SetSize(22,22); f.ring:SetPoint('CENTER')
    f.ring:SetTexture('Interface\\AddOns\\MurphysMarket\\Media\\SelectionRing')
    f.ring:Hide()
    f:SetScript('OnEnter',function(self)
        if not self.records then return end
        GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
        if #self.records>1 then
            GameTooltip:AddLine(#self.records..' observations at this location',1,.95,.75)
            GameTooltip:AddLine(' ')
        end
        for i,r in ipairs(self.records) do
            local cat=category(r)
            local col=colors[cat] or colors.Unknown
            if i>1 then GameTooltip:AddLine(' ') end
            GameTooltip:AddLine(iconText(cat)..' '..r.name,col[1],col[2],col[3])
            GameTooltip:AddLine(string.format('%.2f, %.2f | %s',r.x*100,r.y*100,r.kind),.82,.82,.82)
            if r.confidence~='guid' then GameTooltip:AddLine('Source: '..r.confidence,.7,.7,.7) end
            for _,it in ipairs(r.items) do
                local p=unitPrice(it.id)
                if p then
                    GameTooltip:AddLine(' - '..it.name..' x'..it.quantity..' | '..money(p)..'/ea',1,1,1)
                else
                    GameTooltip:AddLine(' - '..it.name..' x'..it.quantity,1,1,1)
                end
            end
            GameTooltip:AddLine(date('%m/%d/%Y %H:%M',r.time),.65,.65,.65)
        end
        GameTooltip:Show()
    end)
    f:SetScript('OnLeave',hideTooltip); f:SetScript('OnHide',hideTooltip)
    f:EnableMouse(true)
    if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
    return f
end
-- A reference entrance is a separate map overlay, never an observed loot/spawn marker.
local function hideDungeonPin()
 if dungeonPin then dungeonPin:Hide() end
end
local function refreshDungeonPin(c,m,w,h)
 hideDungeonPin()
 if not dungeonFocus then return end
 if dungeonFocus.mapID~=m then dungeonFocus=nil; return end
 if w<=0 or h<=0 then return end
 if dungeonCanvas~=c then dungeonCanvas=c; dungeonPin=nil end
 if not dungeonPin then
  local pin=CreateFrame('Frame',nil,c); dungeonPin=pin
  pin:SetSize(34,34); pin:SetFrameStrata('HIGH'); pin:SetFrameLevel(c:GetFrameLevel()+150); pin:EnableMouse(true)
  if pin.SetMouseClickEnabled then pin:SetMouseClickEnabled(false) end
  local ring=pin:CreateTexture(nil,'BACKGROUND'); ring:SetAllPoints(); ring:SetTexture('Interface\\AddOns\\MurphysMarket\\Media\\SelectionRing')
  local icon=pin:CreateTexture(nil,'ARTWORK'); icon:SetSize(22,22); icon:SetPoint('CENTER'); icon:SetTexture('Interface\\Icons\\INV_Misc_Map_01')
  pin:SetScript('OnEnter',function(self)
   local d=dungeonFocus; if not d then return end
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:AddLine(d.zone..' entrance',1,.82,0)
   GameTooltip:AddLine(d.mapName..string.format('  %.1f, %.1f',d.x*100,d.y*100),.85,.85,.85)
   if d.creature then GameTooltip:AddLine('Selected: '..d.creature,.8,.8,.8) end
   GameTooltip:AddLine('Reference approach; not an observed monster location.',.8,.8,.8)
   if d.note then GameTooltip:AddLine(d.note,.8,.8,.8,true) end
   GameTooltip:Show()
  end)
  pin:SetScript('OnLeave',hideTooltip); pin:SetScript('OnHide',hideTooltip)
 end
 dungeonPin:ClearAllPoints(); dungeonPin:SetPoint('CENTER',c,'TOPLEFT',w*dungeonFocus.x,-h*dungeonFocus.y); dungeonPin:Show()
end
refresh=function()
    if not db or not WorldMapFrame or not WorldMapFrame.GetCanvas then return end
    local c=WorldMapFrame:GetCanvas(); if not c then return end
    if canvas~=c then for _,f in ipairs(markers) do f:Hide() end; markers={}; canvas=c end
    for _,f in ipairs(markers) do f:Hide(); f.records=nil end
    if not WorldMapFrame:IsShown() then hideDungeonPin(); return end
    local m=WorldMapFrame:GetMapID(); if selectedMap~=m then selected=nil; selectedMap=m end
    if focusMap and focusMap~=m then focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil end
    if updatePanels then updatePanels(m) end
    local w,h=c:GetWidth(),c:GetHeight()
    refreshDungeonPin(c,m,w,h)
    if not db.enabled and not focusSource then return end
    if w<=0 or h<=0 then return end
    local groups,order,treasureGroups={},{},{}
    for _,r in ipairs(db.observations) do
        if r.mapID==m then
            local k=math.floor(r.x*w/10)..':'..math.floor(r.y*h/10)..':'..category(r)
            if category(r)=='Treasure' then
                treasureGroups[k]=treasureGroups[k] or {}
                table.insert(treasureGroups[k],r)
            end
        end
        if r.mapID==m and matches(r) then
            local k=math.floor(r.x*w/10)..':'..math.floor(r.y*h/10)..':'..category(r)
            if not groups[k] then groups[k]={}; order[#order+1]=groups[k] end
            table.insert(groups[k],r)
        end
    end
    for i,records in ipairs(order) do
        local f=markers[i] or newMarker(c); markers[i]=f; f.records=records
        local r=records[1]
        local k=math.floor(r.x*w/10)..':'..math.floor(r.y*h/10)..':'..category(r)
        configureMarker(f, records, treasureGroups[k])
        f:ClearAllPoints(); f:SetPoint('CENTER',c,'TOPLEFT',w*r.x,-h*r.y); f:Show()
    end
end

-- Panels are children of the native map; the canvas and existing pins are unchanged.
local left,right, rows, headers, buttons, scroll, summary, toggle, reset, list, footer
local equipmentButton
local data, offset, sortKey, ascending, syncing = {},0,'name',true,false
local function zoneData(m)
    local byID,out={},{}
    for _,r in ipairs(db.observations) do
        if r.mapID==m and (focusSource and matches(r) or not focusSource and filters[category(r)]) then
            for _,it in ipairs(r.items) do
                if (focusSource or itemVisible(it.id)) and (query=='' or it.name:lower():find(query,1,true)) then
                local v=byID[it.id]
                if not v then v={id=it.id,name=it.name,qty=0,price=unitPrice(it.id),category=category(r),sources=0}; byID[it.id]=v; out[#out+1]=v end
                v.qty=v.qty+it.quantity
                v.sources=v.sources+1
                end
            end
        end
    end
    table.sort(out,function(a,b)
        local av,bv=a[sortKey],b[sortKey]
        if sortKey=='name' then av,bv=av:lower(),bv:lower() end
        if av==nil then return bv==nil and a.id<b.id end
        if bv==nil then return true end
        if av==bv then return a.id<b.id end
        if ascending then return av<bv else return av>bv end
    end)
    return out
end
local function label(parent,x,y,w,text,align)
    local f=parent:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y); f:SetWidth(w); f:SetJustifyH(align or 'LEFT'); f:SetText(text or '')
    return f
end
local function button(parent,x,y,w,h,text,fn)
    local b=CreateFrame('Button',nil,parent); b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y); b:SetSize(w,h)
    local t=b:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); t:SetAllPoints(); t:SetText(text)
    b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight'); b:SetScript('OnClick',fn); b.label=t
    return b
end
local function panel(anchor,relative,dx,h)
    local f=CreateFrame('Frame',nil,WorldMapFrame); f:SetSize(200,h); f:SetPoint(anchor,WorldMapFrame,relative,dx,-45); f:SetFrameStrata('HIGH')
    local t=f:CreateTexture(nil,'BACKGROUND'); t:SetAllPoints(); t:SetColorTexture(.15,.18,.23,.95)
    return f
end
-- Coin artwork is the default; text is a fallback for unknown or oversized prices.
local coinAssets={"Gold", "Silver", "Copper"}
local function drawPrice(b,v)
    for _,part in ipairs(b.coins) do part.text:Hide(); part.icon:Hide() end
    b.price:Hide()
    if not v then b.price:SetText(fullMoney(v)); b.price:Show(); return end
    local amounts={math.floor(v/10000),math.floor(v/100)%100,v%100}
    local x=0
    for i=3,1,-1 do
        if amounts[i]>0 or (i==3 and v==0) then
            local part=b.coins[i]
            part.icon:ClearAllPoints(); part.icon:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-x-3,3)
            part.icon:Show()
            part.text:SetText(tostring(amounts[i])); part.text:ClearAllPoints()
            part.text:SetPoint('RIGHT',part.icon,'LEFT',-2,0); part.text:Show()
            x=x+part.text:GetStringWidth()+15
        end
    end
    if x>154 then
        for _,part in ipairs(b.coins) do part.text:Hide(); part.icon:Hide() end
        b.price:SetText(fullMoney(v)); b.price:Show()
    end
end
local function drawRows()
    local visible=math.max(1,math.floor(list:GetHeight()/34))
    local limit=math.max(0,#data-visible); offset=math.max(0,math.min(offset,limit))
    syncing=true; scroll:SetMinMaxValues(0,math.max(1,limit)); scroll:SetValue(offset); scroll:SetShown(limit>0); syncing=false
    for i=1,visible do
        if not rows[i] then
            local b=CreateFrame('Button',nil,list); b:SetSize(180,34); b:SetPoint('TOPLEFT',list,'TOPLEFT',0,-(i-1)*34)
            b.icon=b:CreateTexture(nil,'ARTWORK'); b.icon:SetSize(16,16); b.icon:SetPoint('TOPLEFT',b,'TOPLEFT',1,-2)
            b.name=label(b,20,-3,157,''); b.price=label(b,20,-19,157,'','RIGHT')
            b.coins={}
            for i,coin in ipairs(coinAssets) do
                local t=b:CreateTexture(nil,'ARTWORK'); t:SetSize(11,11)
                t:SetTexture('Interface\\AddOns\\MurphysMarket\\Media\\Coin'..coin)
                local n=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
                b.coins[i]={icon=t,text=n}
            end
            if b.name.SetWordWrap then b.name:SetWordWrap(false) end
            b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight')
            local line=b:CreateTexture(nil,'BACKGROUND'); line:SetHeight(1); line:SetPoint('BOTTOMLEFT',0,0); line:SetPoint('BOTTOMRIGHT',0,0); line:SetColorTexture(.6,.65,.7,.16)
            local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.45,.35,.12,.7); b.selection=bg
            b:SetScript('OnClick',function(self) if self.item then focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; if selected==self.item.id then selected=nil else selected=self.item.id end; refresh() end end)
            b:SetScript('OnEnter',function(self) if not self.item then return end; GameTooltip:SetOwner(self,'ANCHOR_LEFT'); local col=colors[self.item.category] or colors.Unknown; GameTooltip:AddLine(iconText(self.item.category)..' '..self.item.name,col[1],col[2],col[3]); GameTooltip:AddLine('Collected: '..self.item.qty); GameTooltip:AddLine('Observed sources: '..(self.item.sources or 0)); GameTooltip:AddLine('Median unit buyout: '..fullMoney(self.item.price)); GameTooltip:Show() end)
            b:SetScript('OnLeave',hideTooltip); b:SetScript('OnHide',hideTooltip)
            b:EnableMouseWheel(true); b:SetScript('OnMouseWheel',function(_,delta) offset=offset-delta*3; drawRows() end)
            rows[i]=b
        end
    end
    for i,b in ipairs(rows) do
        local r=i<=visible and data[offset+i] or nil; b.item=r
        if r then
            local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.id)
            b.icon:SetTexture(icon or 'Interface\\Icons\\INV_Misc_QuestionMark'); b.icon:Show()
            b.name:SetText(r.name)
            drawPrice(b,r.price)
            local isSel = selected==r.id
            b.selection:SetShown(isSel)
            if isSel then
                b.name:SetTextColor(1,.95,.75,1); b.price:SetTextColor(1,.95,.75,1)
            else
                b.name:SetTextColor(1,1,1,1); b.price:SetTextColor(.9,.9,.9,1)
            end
            b:Show()
        else b:Hide() end
    end
    local suffix = selected and ' | map highlighted' or ''
    footer:SetText(string.format('%d-%d / %d items%s',#data>0 and offset+1 or 0,math.min(#data,offset+visible),#data,suffix))
end
local function buildPanels()
    left=panel('TOPRIGHT','TOPLEFT',-5,350); right=panel('TOPLEFT','TOPRIGHT',5,1100)
    rows,headers,buttons={},{},{}
    label(left,10,-10,180,'Murphy\'s Map')
    toggle=button(left,10,-34,180,24,'',function() focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; db.enabled=not db.enabled; refresh() end)
    for i,k in ipairs(categories) do
        local b=button(left,10,-65-(i-1)*30,180,25,iconText(k)..' '..k,function() focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; filters[k]=not filters[k]; offset=0; refresh() end)
        local t=b:CreateTexture(nil,'OVERLAY'); t:SetSize(7,7); t:SetPoint('LEFT',b,'LEFT',8,0); local col=colors[k]; t:SetColorTexture(col[1],col[2],col[3],1)
        buttons[k]=b
    end
    equipmentButton=button(left,10,-250,180,25,'Equipment',function() focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; db.showEquipment=db.showEquipment==false; if selected and not itemVisible(selected) then selected=nil end; offset=0; refresh() end)
    reset=button(left,10,-285,180,25,'Reset filters',function() focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; for _,k in ipairs(categories) do filters[k]=true end; db.showEquipment=true; selected=nil; offset=0; if searchBox then searchBox:SetText('') end; refresh() end)
    label(right,8,-8,184,'Zone loot index'); summary=label(right,8,-28,184,'')
    searchBox=CreateFrame('EditBox',nil,right,'InputBoxTemplate'); searchBox:SetSize(176,22); searchBox:SetPoint('TOPLEFT',right,'TOPLEFT',12,-48); searchBox:SetAutoFocus(false); searchBox:SetText(''); searchBox:SetScript('OnEscapePressed',function(self) self:ClearFocus() end); searchBox:SetScript('OnEnterPressed',function(self) self:ClearFocus() end); searchBox:SetScript('OnTextChanged',function(self) query=self:GetText():lower(); offset=0; refresh() end)
    button(right,8,-75,184,23,'Clear focus / item',function() focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; selected=nil; searchBox:SetText(''); refresh() end)
    for _,h in ipairs({{'name','Name',5,100},{'price','Price',105,75}}) do
        local key,caption,x,w=h[1],h[2],h[3],h[4]
        local b=button(right,x,-102,w,22,caption,function() if sortKey==key then ascending=not ascending else sortKey=key; ascending=key=='name' end; offset=0; refresh() end)
        headers[#headers+1]={key=key,caption=caption,b=b}
    end
    list=CreateFrame('Frame',nil,right); list:SetPoint('TOPLEFT',right,'TOPLEFT',5,-127); list:SetPoint('BOTTOMLEFT',right,'BOTTOMLEFT',5,40); list:SetWidth(180)
    list:EnableMouseWheel(true); list:SetScript('OnMouseWheel',function(_,delta) offset=offset-delta*3; drawRows() end)
    scroll=CreateFrame('Slider',nil,right); scroll:SetOrientation('VERTICAL'); scroll:SetPoint('TOPLEFT',list,'TOPRIGHT',0,0); scroll:SetPoint('BOTTOMLEFT',list,'BOTTOMRIGHT',0,0); scroll:SetWidth(12); scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true); scroll:EnableMouse(true)
    scroll:SetThumbTexture('Interface\\Buttons\\UI-ScrollBar-Knob'); scroll:GetThumbTexture():SetSize(12,20)
    scroll:SetScript('OnValueChanged',function(_,v) if not syncing then offset=math.floor(v+.5); drawRows() end end)
    footer=label(right,8,0,184,''); footer:ClearAllPoints(); footer:SetPoint('BOTTOMLEFT',right,'BOTTOMLEFT',8,12)
end
-- Side panels belong to the expanded map, not the compact quest log.
local function fullMapMode(map)
    if not map or not map:IsShown() then return false end
    -- The maximized flag may remain true when the quest log opens the compact map.
    -- Require actual expanded screen geometry regardless of that flag.
    local scale=map:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local w,h=map:GetWidth()*scale,map:GetHeight()*scale
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    return sw>0 and sh>0 and w>=sw*.65 and h>=sh*.65
end
local function hidePanels()
    if searchBox then searchBox:ClearFocus() end
    if left then left:Hide(); right:Hide() end
end
updatePanels=function(m)
    local map=WorldMapFrame
    if not fullMapMode(map) then hidePanels(); return end
    if not left then buildPanels() end
    local s=map:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local l,r=map:GetLeft(),map:GetRight()
    if not l or not r then left:Hide(); right:Hide(); return end
    local lh=map:GetHeight()-55
    local canLeft=l*s>=205*s and lh>=350
    local canRight=UIParent:GetWidth()-r*s>=205*s and lh>=245
    left:SetShown(canLeft); right:SetShown(canRight)
    if not canRight and not canLeft then return end
    toggle.label:SetText(focusSource and 'Markers: FOCUS' or (db.enabled and 'Markers: ON' or 'Markers: OFF'))
    equipmentButton.label:SetText(db.showEquipment==false and 'Equipment [off]' or 'Equipment [on]')
    for _,k in ipairs(categories) do buttons[k].label:SetText(iconText(k)..' '..k..(filters[k] and ' [on]' or ' [off]')) end
    if not canRight then return end
    right:SetHeight(math.min(1100,lh)); data=zoneData(m)
    do local sel='All items'; if selected then sel='Selected item'; for _,v in ipairs(data) do if v.id==selected then sel='Selected: '..v.name break end end end; summary:SetText(focusSource and ('Focus: '..focusSource) or (#data..' items | '..sel)) end
    for _,h in ipairs(headers) do h.b.label:SetText(h.caption..(sortKey==h.key and (ascending and ' ^' or ' v') or '')) end
    drawRows()
end

local function bindMap()
    if hooked or not WorldMapFrame or not WorldMapFrame.GetCanvas then return end
    hooked=true
    hooksecurefunc(WorldMapFrame,'OnMapChanged',refresh)
    WorldMapFrame:HookScript('OnShow',refresh)
    WorldMapFrame:HookScript('OnHide',function() hidePanels(); hideDungeonPin(); dungeonFocus=nil end)
    WorldMapFrame:HookScript('OnSizeChanged',refresh)
    for _,method in ipairs({'Maximize','Minimize','SynchronizeDisplayState'}) do
        if type(WorldMapFrame[method])=='function' then hooksecurefunc(WorldMapFrame,method,refresh) end
    end
    -- Check final display state after layout transitions, even if canvas size is unchanged.
    local lastMode
    WorldMapFrame:HookScript('OnUpdate',function(self)
        local mode=fullMapMode(self)
        if mode~=lastMode then lastMode=mode; refresh() end
    end)
    local c=WorldMapFrame:GetCanvas()
    if c then c:HookScript('OnSizeChanged',refresh) end
    refresh()
end
-- Advisor navigation: only actual saved observations, never inferred spawn points.
local function focusRecordedSource(mapID,name,cat,itemID)
    if not db or type(mapID)~='number' or type(name)~='string' or name=='' then return false end
    local found=false
    for _,r in ipairs(db.observations) do
        if sourceMatches(r,mapID,name,cat) then found=true; break end
    end
    if not found then say('No recorded locations for '..name); return false end
    if not WorldMapFrame and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,'Blizzard_WorldMap') end
    if not WorldMapFrame or not WorldMapFrame.SetMapID then say('World map is unavailable'); return false end
    bindMap()
    if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
    if not WorldMapFrame:IsShown() then say('Unable to open world map'); return false end
    WorldMapFrame:SetMapID(mapID)
    if WorldMapFrame:GetMapID()~=mapID then say('Unable to open recorded zone'); return false end
    dungeonFocus=nil; hideDungeonPin()
    selected=nil; selectedMap=mapID; focusSource=name; focusMap=mapID; focusCategory=cat; focusItem=itemID; offset=0
    if searchBox then searchBox:SetText('') end
    refresh()
    return true
end
function MurphysMapFocusCreature(mapID,name)
    return focusRecordedSource(mapID,name,nil,nil)
end
function MurphysMapFocusGathering(mapID,name,cat,itemID)
    if cat~='Mining' and cat~='Herbalism' then return false end
    return focusRecordedSource(mapID,name,cat,itemID)
end
-- Left-click from Advisor Dungeons. Never move the player, modify secure attributes,
-- set a persistent user waypoint, or invent an exact monster spawn inside an instance.
function MurphysMapFocusDungeon(zone,creature)
 if InCombatLockdown and InCombatLockdown() then say('Open the dungeon entrance after combat.'); return false end
 if not MurphysDungeonReference then say('Dungeon reference catalog unavailable'); return false end
 local ref=MurphysDungeonReference(zone)
 if not ref then say('No entrance reference for '..tostring(zone)); return false end
 if not C_Map or not C_Map.GetMapInfo then say('World map is unavailable'); return false end
 local mapID
 for _,id in ipairs({ref.mapID,ref.altMapID}) do
  local ok,info=pcall(C_Map.GetMapInfo,id)
  if ok and publicTable(info) and textValue(info.name) and info.name==ref.mapName then mapID=id; break end
 end
 if not mapID then say('Entrance zone not found in this client: '..ref.mapName); return false end
 if not WorldMapFrame and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,'Blizzard_WorldMap') end
 if not WorldMapFrame or not WorldMapFrame.SetMapID or not WorldMapFrame.GetCanvas then say('World map is unavailable'); return false end
 local ok,err=pcall(function()
  bindMap()
  if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
  if not WorldMapFrame:IsShown() then return end
  WorldMapFrame:SetMapID(mapID)
 end)
 if not ok or not WorldMapFrame:IsShown() or WorldMapFrame:GetMapID()~=mapID then say('Unable to open entrance zone '..ref.mapName); return false end
 selected=nil; selectedMap=mapID; focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; offset=0
 if searchBox then searchBox:SetText('') end
 dungeonFocus={zone=MurphysDungeonCanonicalZone(zone),creature=creature,mapID=mapID,mapName=ref.mapName,x=ref.x,y=ref.y,note=ref.note}
 refresh()
 return true
end
local function prune(now)
    for i=#pending,1,-1 do if pending[i].closed and now-pending[i].at>WINDOW then table.remove(pending,i) end end
    for id,t in pairs(seen) do if now-t>60 then seen[id]=nil end end
    for i=#waitingReceipts,1,-1 do if now-waitingReceipts[i].at>WINDOW then table.remove(waitingReceipts,i) end end
    for g,n in pairs(names) do if now-n.at>60 then names[g]=nil end end
end
-- Instances have their own collector; do not record their loot as world pins.
local function dungeonName()
    local _,kind=GetInstanceInfo()
    return public(kind) and kind=='party'
end
local function snapshot()
    local now=GetTime(); prune(now)
    if session and not session.closed then return end
    -- Dungeon observations are now captured independently in MurphysDungeon.lua.
    -- Do not duplicate new observations or attach instance drops to world map pins.
    if dungeonName() then session=nil; return end
    local m,x,y=location(); local instance
    if not m then session=nil; return end
    rememberUnit('target'); rememberUnit('mouseover')
    local cursor
    if C_TooltipInfo and C_TooltipInfo.GetWorldCursor then local ok,v=pcall(C_TooltipInfo.GetWorldCursor); if ok and publicTable(v) then cursor=v end end
    local s={mapID=m,x=x,y=y,instance=instance,time=time(),at=now,slots={},records={}}
    local count=GetNumLootItems()
    if not public(count) or type(count)~="number" then return end
    for i=1,count do
        local _,n,q=GetLootSlotInfo(i); local link=GetLootSlotLink(i); local id=itemID(link)
        if id and textValue(n) and public(q) and type(q)=="number" and q>0 then
            local raw={GetLootSourceInfo(i)}; local sources={}
            local complete=true
            for j=1,#raw,2 do
                local g,qty=raw[j],raw[j+1]
                if textValue(g) and public(qty) and type(qty)=='number' and qty>0 then
                    local name,kind,oid,confidence,cat=identify(g,cursor,now)
                    sources[#sources+1]={guid=g,quantity=qty,name=name,kind=kind,id=oid,confidence=confidence,category=cat}
                else complete=false end
            end
            -- Only geographically meaningful sources are tracked. Unknown GUIDs are not guessed.
            local world=complete and #sources>0
            for _,src in ipairs(sources) do if src.kind~='Creature' and src.kind~='Vehicle' and src.kind~='GameObject' then world=false end end
            if world then s.slots[i]={index=i,id=id,name=n,quantity=q,sources=sources,received=0} end
        end
    end
    if next(s.slots) then session=s; pending[#pending+1]=s end
end
local function record(s,src,slot,qty)
    local key=src.guid or 'ambiguous'
    local r=s.records[key]
    if not r then
        r={mapID=s.mapID,x=s.x,y=s.y,instance=s.instance,time=s.time,name=src.name,kind=src.kind,sourceID=src.id,confidence=src.confidence,category=(src.id and db.rareIDs[src.id] and (src.kind=='Creature' or src.kind=='Vehicle')) and 'Rare' or src.category,items={}}
        s.records[key]=r; table.insert(db.observations,r)
    end
    for _,it in ipairs(r.items) do if it.id==slot.id then it.quantity=it.quantity+qty; return end end
    r.items[#r.items+1]={id=slot.id,name=slot.name,quantity=qty}
    if category(r)=='Treasure' then lootQuality(r.items[#r.items]) end
end
-- CHAT_MSG_LOOT may precede LOOT_SLOT_CLEARED. Bind receipts to the slots that
-- existed when the message arrived, then wait for a clear; never match future loot.
local function applyReceipt(entry)
    local candidates=entry.candidates; local qty=entry.qty
    local available,cleared=0,0
    for _,v in ipairs(candidates) do
        local remaining=v.slot.quantity-v.slot.received
        available=available+remaining
        if v.slot.cleared then cleared=cleared+remaining end
    end
    if qty>available then return true end
    if cleared<qty then return false end
    if #candidates>1 and qty<available then
        local g=candidates[1].slot.sources[1].guid
        for _,v in ipairs(candidates) do if #v.slot.sources~=1 or v.slot.sources[1].guid~=g then return true end end
    end
    for _,v in ipairs(candidates) do
        local slot=v.slot
        local take=slot.cleared and math.min(qty,slot.quantity-slot.received) or 0
        if take>0 then
            if #slot.sources==1 then record(v.s,slot.sources[1],slot,take)
            else
                -- Full multi-source awards can be apportioned only when all quantities agree.
                local sum=0; for _,src in ipairs(slot.sources) do sum=sum+src.quantity end
                if slot.received==0 and take==slot.quantity and sum==take then
                    for _,src in ipairs(slot.sources) do record(v.s,src,slot,src.quantity) end
                else record(v.s,{name='Multiple loot sources',kind='Mixed',confidence='ambiguous source'},slot,take) end
            end
            slot.received=slot.received+take; qty=qty-take
        end
        if qty==0 then break end
    end
    refresh(); return true
end
local function flushReceipts()
    prune(GetTime())
    local i=1
    while i<=#waitingReceipts do
        if applyReceipt(waitingReceipts[i]) then table.remove(waitingReceipts,i) else i=i+1 end
    end
end
local function receipt(...)
    local msg=...; local line,guid=select(11,...)
    if not db or not textValue(msg) then return end
    local id,qty
    if MurphysParseSelfLootReceipt then id,qty=MurphysParseSelfLootReceipt(msg,true)
    else
        local player=UnitGUID('player')
        if not textValue(guid) or not textValue(player) or guid~=player or not msg:find('^You receive loot:') then return end
        id=itemID(msg); qty=tonumber(msg:match('|h|r%s*[xX]%s*(%d+)') or msg:match('|h%s*[xX]%s*(%d+)')) or 1
    end
    if not id or not qty or qty<1 then return end
    local now=GetTime(); prune(now)
    local validLine=public(line) and type(line)=='number' and line>0
    if validLine and seen[line] then return end
    local candidates={}
    for _,s in ipairs(pending) do
        for _,slot in pairs(s.slots) do
            if slot.id==id and slot.received<slot.quantity then candidates[#candidates+1]={s=s,slot=slot} end
        end
    end
    if #candidates==0 then return end
    local s=candidates[1].s
    for _,v in ipairs(candidates) do if v.s~=s then return end end
    table.sort(candidates,function(a,b) return a.slot.index<b.slot.index end)
    if validLine then seen[line]=now end
    waitingReceipts[#waitingReceipts+1]={candidates=candidates,qty=qty,at=now}
    flushReceipts()
end
local function init()
    MurphysMapDB=MurphysMapDB or {schema=1,enabled=true,observations={}}
    db=MurphysMapDB; db.observations=db.observations or {}; if db.enabled==nil then db.enabled=true end
    db.rareIDs=db.rareIDs or {}
    -- Operator-observed Snarlflare was confirmed rare in the supplied game capture.
    for _,r in ipairs(db.observations) do
        if r.kind=='Creature' and r.name=='Snarlflare' then
            r.category='Rare'
            if r.sourceID then db.rareIDs[r.sourceID]=true end
        end
    end
    rememberUnit('target'); rememberUnit('mouseover')
    TooltipDataProcessor.AddTooltipPostCall(2,remember); TooltipDataProcessor.AddTooltipPostCall(4,remember)
    for _,e in ipairs({'LOOT_READY','LOOT_OPENED','LOOT_SLOT_CLEARED','LOOT_CLOSED','CHAT_MSG_LOOT','PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','UPDATE_MOUSEOVER_UNIT','UNIT_CLASSIFICATION_CHANGED','GET_ITEM_INFO_RECEIVED'}) do event:RegisterEvent(e) end
    SLASH_MURPHYSMAP1='/mmap'
    SlashCmdList.MURPHYSMAP=function(msg)
        msg=msg:lower():match('^%s*(.-)%s*$')
        if msg=='clear' then dungeonFocus=nil; hideDungeonPin(); focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; selected=nil; refresh()
        elseif msg=='toggle' then dungeonFocus=nil; hideDungeonPin(); focusSource=nil; focusMap=nil; focusCategory=nil; focusItem=nil; db.enabled=not db.enabled; refresh(); say(db.enabled and 'Markers enabled' or 'Markers hidden')
        elseif msg=='status' then say(#db.observations..' saved observations; markers '..(db.enabled and 'on' or 'off'))
        else say('/mmap status | /mmap toggle | /mmap clear') end
    end
    bindMap(); say('v0.0.21 loaded. /mmap status')
end
event:RegisterEvent('ADDON_LOADED')
event:SetScript('OnEvent',function(_,e,...)
    if e=='ADDON_LOADED' then if ...==ADDON then init() elseif db then bindMap() end
    elseif e=='PLAYER_ENTERING_WORLD' then session=nil; pending={}; waitingReceipts={}; names={}; object=nil; bindMap(); rememberUnit('target'); rememberUnit('mouseover')
    elseif e=='PLAYER_TARGET_CHANGED' then rememberUnit('target')
    elseif e=='UPDATE_MOUSEOVER_UNIT' then rememberUnit('mouseover')
    elseif e=='UNIT_CLASSIFICATION_CHANGED' then local unit=...; if textValue(unit) then rememberUnit(unit) end
    elseif e=='GET_ITEM_INFO_RECEIVED' then
        local id,ok=...
        if public(id) and type(id)=='number' and requestedQuality[id] and public(ok) and ok then refresh() end
    elseif e=='LOOT_READY' or e=='LOOT_OPENED' then snapshot()
    elseif e=='LOOT_SLOT_CLEARED' then local i=...; if public(i) and type(i)=="number" and session and session.slots[i] then session.slots[i].cleared=true; flushReceipts() end
    elseif e=='LOOT_CLOSED' then if session then session.closed=true; session.at=GetTime() end
    elseif e=='CHAT_MSG_LOOT' then receipt(...) end
end)
