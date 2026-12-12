-- Personal discovery advisor, read-only.
local f=CreateFrame('Frame','MurphysAdvisorFrame',UIParent,'BackdropTemplate')
f:SetSize(760,630); f:SetPoint('CENTER',UIParent,'CENTER',180,0); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:Hide()
f:SetBackdrop({bgFile='Interface\\ChatFrame\\ChatFrameBackground',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=16,insets={left=4,right=4,top=4,bottom=4}}); f:SetBackdropColor(.075,.065,.05,.98); f:SetBackdropBorderColor(.65,.49,.24,1)
local function text(x,y,w,h,s,style)
 local t=f:CreateFontString(nil,'OVERLAY',style or 'GameFontHighlight'); t:SetPoint('TOPLEFT',x,y); t:SetSize(w,h); t:SetJustifyH('LEFT'); t:SetText(s); return t
end
local title=text(12,-5,695,28,"Murphy's Advisor | Signal connected",'GameFontNormalLarge')
local drag=CreateFrame('Frame',nil,f); drag:SetPoint('TOPLEFT',12,-4); drag:SetSize(700,30); drag:EnableMouse(true); drag:RegisterForDrag('LeftButton'); drag:SetScript('OnDragStart',function() f:StartMoving() end); drag:SetScript('OnDragStop',function() f:StopMovingOrSizing() end)
local close=CreateFrame('Button',nil,f,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT',-3,-3)
local portrait=f:CreateTexture(nil,'ARTWORK'); portrait:SetPoint('TOPLEFT',8,-32); portrait:SetSize(150,150); portrait:SetTexture('Interface\\AddOns\\MurphysMarket\\Media\\MurphyPortrait')
local intro=text(170,-40,570,48,'Greetings, colleague! What shall we investigate today?\nPersonal discoveries only.'); intro:SetJustifyV('TOP')
local status=text(170,-98,570,66,'','GameFontNormal'); status:SetJustifyV('TOP')
local function rule(y)
 local t=f:CreateTexture(nil,'ARTWORK'); t:SetPoint('TOPLEFT',12,y); t:SetSize(736,1); t:SetColorTexture(.56,.43,.24,.7)
end
rule(-247); local bottomRule=f:CreateTexture(nil,'ARTWORK'); bottomRule:SetPoint('BOTTOMLEFT',12,40); bottomRule:SetSize(736,1); bottomRule:SetColorTexture(.56,.43,.24,.7)
local headers={}
local sortKey,descending=nil,true
local selected='Herbs'
local dungeonNameMode=0
local update
local requestClose
local function header(key,x,w,label,align)
 local b=CreateFrame('Button',nil,f); b:SetPoint('TOPLEFT',x,-250); b:SetSize(w,20)
 local t=b:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); t:SetAllPoints(); t:SetJustifyH(align); t:SetText(label)
 b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
 headers[key]={text=t,label=label}
 b:SetScript('OnClick',function()
  if selected=='Dungeons' and key=='name' then
   dungeonNameMode=dungeonNameMode%4+1; sortKey='name'; descending=dungeonNameMode%2==0
  else
   if sortKey==key then descending=not descending else sortKey=key; descending=(key=='price' or key=='qty') end
  end
  update()
 end)
end
header('name',16,235,'Resource','LEFT')
header('zone',257,310,'Zone / source','LEFT')
header('price',571,90,'Market/unit','RIGHT')
header('qty',666,60,'Looted','RIGHT')
local function sortRows(out,key,desc)
 local function value(a)
  if key=='zone' then return string.lower(a.zone..' / '..a.source) end
  if key=='name' then return string.lower(a.name) end
  if key=='total' then return a.price*a.qty end
  return a[key]
 end
 table.sort(out,function(a,b)
  local x,y=value(a),value(b)
  if x~=y then if desc then return x>y else return x<y end end
  if a.name~=b.name then return a.name<b.name end
  if a.zone~=b.zone then return a.zone<b.zone end
  if a.source~=b.source then return a.source<b.source end
  if a.price~=b.price then return a.price>b.price end
  return a.qty>b.qty
 end)
end
local rows={}
local function makeAdvisorRow(i)
 local y=-273-(i-1)*26
 local bg=f:CreateTexture(nil,'BACKGROUND'); bg:SetPoint('TOPLEFT',12,y); bg:SetSize(716,25); bg:SetColorTexture(1,.88,.65,i%2==0 and .045 or .015)
 local a=text(16,y,235,25,'','GameFontHighlightSmall'); a:SetWordWrap(false)
 local b=text(257,y,310,25,'','GameFontHighlightSmall'); b:SetWordWrap(false)
 local c=text(571,y,90,25,'','GameFontHighlightSmall'); c:SetJustifyH('RIGHT')
 local d=text(666,y,60,25,'','GameFontHighlightSmall'); d:SetJustifyH('RIGHT')
 local link=CreateFrame('Button',nil,f); link:SetPoint('TOPLEFT',12,y); link:SetSize(716,25)
 link:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
 link:Hide()
 link:SetScript('OnClick',function(self)
  local v=self.result
  if not v then return end
  local opened
  if v.gatherCategory then
   if MurphysMapFocusGathering then opened=MurphysMapFocusGathering(v.mapID,v.creature,v.gatherCategory,v.id) end
  elseif MurphysMapFocusCreature then opened=MurphysMapFocusCreature(v.mapID,v.creature) end
  if opened then requestClose() end
 end)
 link:SetScript('OnEnter',function(self)
  if not self.result then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:AddLine('Show '..self.result.creature..' on the map'); GameTooltip:AddLine(self.result.gatherCategory and 'Recorded gathering locations in this zone' or 'Recorded loot locations',.8,.8,.8); GameTooltip:Show()
 end)
 link:SetScript('OnLeave',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
 link:SetScript('OnHide',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
 rows[i]={a,b,c,d}; rows[i].link=link; rows[i].bg=bg
end
local empty=text(16,-274,700,40,'','GameFontHighlightSmall'); empty:SetJustifyV('TOP')
local footer=text(16,-598,730,20,'Market asking prices, not guaranteed profit. No farming-time estimates.','GameFontHighlightSmall'); footer:ClearAllPoints(); footer:SetPoint('BOTTOMLEFT',16,12)
local function public(v) return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v)) end
local function coin(v)
 local a={}; local function add(n,c) if n>0 then a[#a+1]=n..'|TInterface\\AddOns\\MurphysMarket\\Media\\Coin'..c..':12:12|t' end end
 add(math.floor(v/10000),'Gold'); add(math.floor(v%10000/100),'Silver'); add(v%100,'Copper'); return table.concat(a,' ')
end
local offset,results=0,{}
local filter='All'; local dungeonIndex=1; local dungeonNames={'All dungeons'}
local scroll=CreateFrame('Slider',nil,f); scroll:SetOrientation('VERTICAL'); scroll:SetPoint('TOPLEFT',730,-273); scroll:SetSize(16,310); scroll:SetMinMaxValues(0,1); scroll:SetValueStep(1); scroll:SetObeyStepOnDrag(true); scroll:SetThumbTexture('Interface\\Buttons\\UI-ScrollBar-Knob'); scroll:GetThumbTexture():SetSize(16,24)
local count=text(16,-218,210,25,'','GameFontHighlightSmall')
local dungeonButton=CreateFrame('Button',nil,f,'UIPanelButtonTemplate'); dungeonButton:SetPoint('TOPLEFT',230,-218); dungeonButton:SetSize(270,25)
local filterButton=CreateFrame('Button',nil,f,'UIPanelButtonTemplate'); filterButton:SetPoint('TOPLEFT',505,-218); filterButton:SetSize(220,25)
local function visibleRows() return math.max(1,math.floor((f:GetHeight()-313)/26)) end
local function draw()
 local n=visibleRows(); for i=#rows+1,n do makeAdvisorRow(i) end
 for i,r in ipairs(rows) do
  local a=i<=n and results[offset+i] or nil; r.bg:SetShown(i<=n)
  r[1]:SetText(a and a.name or ''); r[2]:SetText(a and (a.zone..' / '..a.source) or '')
  r[3]:SetText(a and (a.price>0 and coin(a.price) or '--') or ''); r[4]:SetText(a and a.qty or '')
  r.link.result=a and a.creature and (selected=='Monsters' or a.gatherCategory) and a or nil; r.link:SetShown(not not r.link.result)
 end
 count:SetText(#results>0 and (offset+1)..'-'..math.min(offset+visibleRows(),#results)..' / '..#results..' results' or '0 results')
end
scroll:SetScript('OnValueChanged',function(_,v) offset=math.floor(v+.5); draw() end)
f:EnableMouseWheel(true); f:SetScript('OnMouseWheel',function(_,d) scroll:SetValue(math.max(0,math.min(math.max(0,#results-visibleRows()),offset-d*3))) end)
local function display(out)
 results=out; offset=0; scroll:SetMinMaxValues(0,math.max(0,#out-visibleRows())); scroll:SetValue(0); scroll:SetShown(#out>visibleRows()); draw()
end
local filters={'All','Equipment','Trade Goods','Other Loot','Unknown'}
local function itemCategory(id)
 if not C_Item.GetItemInfoInstant then return 'Unknown' end
 local ok,_,_,_,_,_,class=pcall(C_Item.GetItemInfoInstant,id)
 if not ok or not public(class) or type(class)~='number' then return 'Unknown' end
 if class==2 or class==4 then return 'Equipment' end
 if class==7 then return 'Trade Goods' end
 return 'Other Loot'
end
 dungeonButton:SetScript('OnClick',function() dungeonIndex=dungeonIndex%#dungeonNames+1; update() end)
 filterButton:SetScript('OnClick',function() local i=1; for j,v in ipairs(filters) do if v==filter then i=j end end; filter=filters[i%#filters+1]; update() end)
-- Read existing receipt sessions and GUID-confirmed map observations only.
-- A matching item and visit interval are required; ambiguous visits are excluded.
local function dungeonMonsterRows(resources)
 local sessions=MurphysDungeonDB and MurphysDungeonDB.sessions or {}
 local eligible,by={},{}
 for _,a in ipairs(resources) do
  eligible[a.zone]=eligible[a.zone] or {}; eligible[a.zone][a.id]=a
 end
 for _,r in ipairs(MurphysMapDB and MurphysMapDB.observations or {}) do
  if (r.kind=='Creature' or r.kind=='Vehicle') and r.confidence=='guid' and type(r.name)=='string' and type(r.time)=='number' then
   local visit,ambiguous
   for _,v in ipairs(sessions) do
    if type(v.started)=='number' and type(v.last)=='number' and r.time>=v.started and r.time<=v.last then
     if visit then ambiguous=true; break end
     visit=v
    end
   end
   if visit and not ambiguous and eligible[visit.name] then
    for _,it in ipairs(r.items or {}) do
     local a=eligible[visit.name][it.id]
     if a and visit.items and visit.items[it.id] and type(it.quantity)=='number' and it.quantity>0 then
      local key=visit.name..'\031'..r.name..'\031'..tostring(it.id)
      local b=by[key]
      if not b then
       b={name=r.name,zone=visit.name,source=a.name,id=it.id,price=a.price,qty=0}; by[key]=b
      end
      b.qty=b.qty+it.quantity
     end
    end
   end
  end
 end
 local out={}; for _,a in pairs(by) do out[#out+1]=a end
 return out
end
local buttons={}
update=function()
 for _,r in ipairs(rows) do for _,cell in ipairs(r) do cell:SetText('') end end
 empty:SetText('')
 for name,b in pairs(buttons) do if name==selected then b:LockHighlight() else b:UnlockHighlight() end end
 dungeonButton:SetShown(selected=='Dungeons'); filterButton:SetShown(selected=='Dungeons')
 local monsterMode=selected=='Dungeons' and dungeonNameMode>=3
 headers.name.label=(selected=='Monsters' or monsterMode) and 'Monster' or 'Resource'
 if selected=='Monsters' then headers.name.label='Creature' end
 headers.zone.label=(selected=='Monsters' or monsterMode) and 'Zone / known drop' or 'Zone / source'
 headers.price.label=selected=='Dungeons' and 'Value/unit' or 'Market/unit'
 local effective=sortKey or (selected=='Dungeons' and 'total' or 'price')
 for k,h in pairs(headers) do h.text:SetText(h.label..(effective==k and (descending and ' v' or ' ^') or '')) end
 if selected=='Dungeons' then
  local all=MurphysDungeonAdvice(); local old=dungeonNames[dungeonIndex]; dungeonNames={'All dungeons'}; local names={}; for _,a in ipairs(all) do names[a.zone]=true end
  local ordered={}; for n in pairs(names) do ordered[#ordered+1]=n end; table.sort(ordered); for _,n in ipairs(ordered) do dungeonNames[#dungeonNames+1]=n end
  dungeonIndex=1; for i,n in ipairs(dungeonNames) do if n==old then dungeonIndex=i end end
  dungeonButton:SetText(dungeonNames[dungeonIndex]); filterButton:SetText(filter)
  local out={}; for _,a in ipairs(all) do if (dungeonIndex==1 or a.zone==dungeonNames[dungeonIndex]) and (filter=='All' or itemCategory(a.id)==filter) then out[#out+1]=a end end
  if monsterMode then out=dungeonMonsterRows(out) end
  sortRows(out,effective,descending)
  status:SetText(#out>0 and ('Recorded dungeon loot, sorted by '..(sortKey and headers[sortKey].label or 'observed total value')..'.') or 'No dungeon loot recorded yet.')
  if monsterMode then
   status:SetText(#out>0 and 'Recorded monster drops. Click Monster to cycle sorting.' or 'No matched monster observations for these visits.')
   if #out==0 then empty:SetText('No GUID-confirmed monster drops match these filters.') end
  elseif #out==0 then empty:SetText('No recorded items match these filters.') end
  display(out)
  return
 end
 local market=MurphysMarketDB; local key=GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown'); local snap=market and market.markets and market.markets[key]; local prices=snap and snap.items or {}; local by={}
 for _,r in ipairs(MurphysMapDB and MurphysMapDB.observations or {}) do
  local cat=r.category or r.kind
  if not r.instance and r.mapID then for _,it in ipairs(r.items or {}) do
   local include=(selected=='Herbs' and cat=='Herbalism') or (selected=='Mining' and cat=='Mining') or (selected=='Monsters' and (r.kind=='Creature' or r.kind=='Vehicle' or cat=='Creature'))
   if selected=='Trade Goods' and C_Item.GetItemInfoInstant then local ok,_,_,_,_,_,class=pcall(C_Item.GetItemInfoInstant,it.id); include=ok and public(class) and class==7 end
   local p=prices[it.id]; p=p and p.medianBuyout
   if include and type(p)=='number' and p>0 and p<math.huge and type(it.quantity)=='number' and it.quantity>0 then
    local k=tostring(it.id)..':'..tostring(r.mapID)..':'..tostring(r.name); local a=by[k]
    if not a then local m=C_Map.GetMapInfo(r.mapID); a={name=it.name or ('Item '..it.id),zone=m and m.name or ('Map '..r.mapID),source=r.name or 'Unknown',mapID=r.mapID,creature=r.name,id=it.id,gatherCategory=(selected=='Mining' or selected=='Herbs') and cat or nil,price=math.floor(p+.5),qty=0}; by[k]=a end
    a.qty=a.qty+it.quantity
   end
  end end
 end
 local out={}; for _,a in pairs(by) do if selected=='Monsters' then a.name,a.source=a.source,a.name end; out[#out+1]=a end; sortRows(out,'price',true)
 status:SetText(#out>0 and ((selected=='Monsters' and 'Hunt ' or 'Investigate ')..out[1].name..' in '..out[1].zone..'.') or 'No priced personal discoveries in this category.')
 sortRows(out,effective,descending)
 display(out)
end
for i,s in ipairs({'Herbs','Mining','Trade Goods','Monsters','Dungeons'}) do local b=CreateFrame('Button',nil,f,'UIPanelButtonTemplate'); b:SetPoint('TOPLEFT',12+(i-1)*148,-181); b:SetSize(144,26); b:SetText(s); buttons[s]=b; b:SetScript('OnClick',function() selected=s; if s=='Dungeons' and dungeonNameMode>0 and sortKey=='name' then descending=dungeonNameMode%2==0 end; update() end) end


-- Potential Profits: snapshot-only, manual purchase and copy.
local profit=CreateFrame('Frame',nil,f,'BackdropTemplate'); profit:SetPoint('TOPLEFT',12,-218); profit:SetPoint('BOTTOMRIGHT',-12,12); profit:SetFrameLevel(f:GetFrameLevel()+10); profit:EnableMouse(true); profit:SetBackdrop({bgFile='Interface\\ChatFrame\\ChatFrameBackground'}); profit:SetBackdropColor(.075,.065,.05,1); profit:Hide()
local function plabel(x,y,w,t)
 local a=profit:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); a:SetPoint('TOPLEFT',x,y); a:SetSize(w,22); a:SetJustifyH('LEFT'); a:SetText(t); return a
end
local info=plabel(5,-2,720,'')
local copy=CreateFrame('EditBox',nil,profit,'InputBoxTemplate'); copy:SetPoint('BOTTOMLEFT',12,8); copy:SetSize(490,25); copy:SetAutoFocus(false); copy:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
local help=profit:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); help:SetPoint('BOTTOMRIGHT',-10,9); help:SetSize(210,24); help:SetJustifyH('RIGHT'); help:SetText('Ctrl+C to copy name')
local pr,po,pi={}, {},0
local profitKey,profitDesc='total',true
local requestProfitSort
local columns={
 {key='name',label='Item',x=4,w=201,align='LEFT'},
 {key='price',label='Auction/unit',x=209,w=112,align='RIGHT'},
 {key='vendor',label='Vendor/unit',x=325,w=110,align='RIGHT'},
 {key='gain',label='Profit/unit',x=439,w=105,align='RIGHT'},
 {key='qty',label='Quantity',x=548,w=65,align='RIGHT'},
 {key='total',label='Total profit',x=617,w=105,align='RIGHT'},
}
local profitHeaders={}
local function updateProfitHeaders(busy)
 for _,h in ipairs(profitHeaders) do
  local active=profitKey==h.column.key
  h.text:SetText(h.column.label..(active and (profitDesc and ' v' or ' ^') or ''))
  h.text:SetTextColor(active and 1 or .86,active and .85 or .72,active and .35 or .45)
  h:SetEnabled(not busy and #po>0)
 end
end
for _,c in ipairs(columns) do
 local h=CreateFrame('Button',nil,profit); h:SetPoint('TOPLEFT',c.x,-27); h:SetSize(c.w,23); h:RegisterForClicks('LeftButtonUp'); h:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD'); h.column=c
 local bg=h:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.35,.24,.12,.55)
 h.text=h:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); h.text:SetPoint('LEFT',4,0); h.text:SetPoint('RIGHT',-4,0); h.text:SetJustifyH(c.align); h.text:SetWordWrap(false)
 h:SetScript('OnClick',function(self) requestProfitSort(self.column.key) end); profitHeaders[#profitHeaders+1]=h
end
local function profitCoin(v,approx)
 if v==nil then return '--' end
 v=math.floor(v)
 local g,si,cu=math.floor(v/10000),math.floor(v%10000/100),v%100
 local base='|TInterface\\AddOns\\MurphysMarket\\Media\\Coin'
 local function unit(n,c,padded) return (padded and string.format('%02d',n) or tostring(n))..base..c..':12:12|t' end
 local out={}
 if g>0 then out[#out+1]=unit(g,'Gold',false) end
 if g>0 or si>0 then out[#out+1]=unit(si,'Silver',g>0) end
 out[#out+1]=unit(cu,'Copper',g>0 or si>0)
 return (approx and '~' or '')..table.concat(out,' ')
end
local makeProfitRow
local function visibleProfitRows() return math.max(1,math.floor((f:GetHeight()-323)/26)) end
local function renderProfit()
 local n=visibleProfitRows(); pi=math.max(0,math.min(pi,#po-n)); for i=#pr+1,n do makeProfitRow(i) end
 for i,b in ipairs(pr) do
  local a=i<=n and po[pi+i] or nil; b.record=a; b:SetShown(a~=nil)
  if a then
   b.cells[1]:SetText(a.name); b.cells[2]:SetText(profitCoin(a.price,a.approx)); b.cells[3]:SetText(profitCoin(a.vendor)); b.cells[4]:SetText(profitCoin(a.gain,a.approx)); b.cells[5]:SetText(a.qty and tostring(a.qty) or '--'); b.cells[6]:SetText(profitCoin(a.total))
  end
 end
end
makeProfitRow=function(i)
 local b=CreateFrame('Button',nil,profit); b:SetPoint('TOPLEFT',4,-52-(i-1)*26); b:SetSize(718,25); b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD'); b.cells={}
 local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(1,.88,.65,i%2==0 and .065 or .018)
 for j,c in ipairs(columns) do
  local t=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); t:SetPoint('LEFT',c.x,0); t:SetSize(c.w-8,24); t:SetJustifyH(c.align); t:SetWordWrap(false); b.cells[j]=t
  if c.key=='gain' or c.key=='total' then t:SetTextColor(.38,1,.48) end
 end
 b:SetScript('OnClick',function(self) if self.record then copy:SetText(self.record.name); copy:SetFocus(); copy:HighlightText() end end)
 b:SetScript('OnEnter',function(self)
  local a=self.record; if not a then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:AddLine(a.name)
  GameTooltip:AddLine('Auction/unit: '..profitCoin(a.price,a.approx)); GameTooltip:AddLine('Vendor/unit: '..profitCoin(a.vendor)); GameTooltip:AddLine('Profit/unit: '..profitCoin(a.gain,a.approx))
  GameTooltip:AddLine('Quantity: '..(a.qty or 'Unknown')); GameTooltip:AddLine('Total profit: '..profitCoin(a.total))
  if a.cost then GameTooltip:AddLine('Total buyout: '..profitCoin(a.cost)); GameTooltip:AddLine('Total vendor: '..profitCoin(a.qty*a.vendor)) end
  if a.approx then GameTooltip:AddLine('~ Unit values rounded to whole copper; total uses exact snapshot cost.',.8,.8,.8,true) end
  GameTooltip:AddLine('Verify live buyout. Click to copy item name.',.8,.8,.8,true); GameTooltip:Show()
 end)
 local function hideTooltip(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end
 b:SetScript('OnLeave',hideTooltip); b:SetScript('OnHide',hideTooltip); pr[i]=b
end
updateProfitHeaders(false)
-- Analyze only the already saved snapshot. Never query or trade at the AH here.
local auctionOpen=false
local profitJob, cachedSnapshot, cachedRows, cachedMissing, displayedSnapshot
local lastGate, cachedKey, cachedDesc
local function snapshot()
 local key=GetRealmName()..' / '..(UnitFactionGroup('player') or 'Unknown')
 return MurphysMarketDB and MurphysMarketDB.markets and MurphysMarketDB.markets[key]
end
local function allowed()
 return auctionOpen and not (MurphysMarketIsScanning and MurphysMarketIsScanning())
end
local function resultText(snap,missing)
 local stamp=type(snap.timestamp)=='number' and date('%m/%d %H:%M',snap.timestamp) or 'unknown date'
 info:SetText('Snapshot '..stamp..' | '..#po..' opportunities; verify live buyout'..(missing>0 and (' | '..missing..' missing vendor values') or ''))
end
local function clearProfit()
 profitJob=nil; po={}; pi=0; copy:ClearFocus(); copy:SetText(''); renderProfit(); updateProfitHeaders(false)
end
local function closeProfit()
 clearProfit(); profit:Hide()
end
local function validNumber(n) return type(n)=='number' and n==n and n>0 and n<math.huge end
local function compareProfit(a,b,key,desc)
 local x,y=a[key],b[key]
 if key=='name' then x,y=string.lower(x),string.lower(y) end
 if key=='price' then x,y=a.rawPrice,b.rawPrice end
 if key=='gain' then x,y=a.rawGain,b.rawGain end
 -- Unknown quantities/totals always last, regardless of direction.
 if x==nil then return y==nil end
 if y==nil then return true end
 if x==y then return true end -- stable merge, preserve previous order for ties
 if desc then return x>y else return x<y end
end
local function sortProfit(j,step)
 j.phase='Sorting'; local src,dst=j.out,{}; local n=#src; local width=1
 while width<n do
  for left=1,n,2*width do
   local mid=math.min(left+width,n+1); local stop=math.min(left+2*width,n+1)
   local i,k=left,mid
   for at=left,stop-1 do
    if i<mid and (k>=stop or compareProfit(src[i],src[k],j.key,j.desc)) then dst[at]=src[i]; i=i+1
    else dst[at]=src[k]; k=k+1 end
    step()
   end
  end
  src,dst=dst,src; width=width*2
 end
 j.out=src
end
local function startProfitJob(j,work)
 profitJob=j; updateProfitHeaders(true)
 j.thread=coroutine.create(function()
  local budget=0
  local function step()
   budget=budget+1
   if budget>=80 then budget=0; coroutine.yield() end
  end
  work(step); sortProfit(j,step)
 end)
end
local function sortCached(snap)
 local source=cachedRows
 local j={snap=snap,seen=0,missing=cachedMissing,phase='Sorting',out={},key=profitKey,desc=profitDesc}
 startProfitJob(j,function(step)
  for i,a in ipairs(source) do j.out[i]=a; step() end
 end)
 info:SetText('Sorting saved results...')
end
requestProfitSort=function(key)
 if profitJob or not allowed() or not profit:IsShown() or #po==0 or cachedSnapshot~=snapshot() then return end
 if profitKey==key then profitDesc=not profitDesc else profitKey=key; profitDesc=key~='name' end
 pi=0; sortCached(cachedSnapshot)
end
local function refreshProfit()
 clearProfit()
 if not allowed() then return end
 local snap=snapshot(); displayedSnapshot=snap
 if not snap or type(snap.items)~='table' then info:SetText('No snapshot. Scan the Auction House first.'); return end
 if cachedSnapshot==snap and cachedRows then
  if cachedKey==profitKey and cachedDesc==profitDesc then po=cachedRows; resultText(snap,cachedMissing); renderProfit(); updateProfitHeaders(false)
  else sortCached(snap) end
  return
 end
 local j={snap=snap,seen=0,missing=0,phase='Analyzing',out={},key=profitKey,desc=profitDesc}
 startProfitJob(j,function(step)
  for _,r in pairs(snap.items) do
   j.seen=j.seen+1
   if type(r)=='table' then
    local vendor=r.vendorPrice
    if not validNumber(vendor) then j.missing=j.missing+1
    elseif validNumber(r.minBuyout) and r.minBuyout<vendor and type(r.name)=='string' then
     if type(r.priceTiers)=='table' then
      for _,tier in pairs(r.priceTiers) do
       if type(tier)=='table' and validNumber(tier.qty) and validNumber(tier.cost) and tier.cost<tier.qty*vendor then
        local raw=tier.cost/tier.qty; local total=tier.qty*vendor-tier.cost
        j.out[#j.out+1]={name=r.name,price=math.ceil(raw),vendor=vendor,gain=math.floor(total/tier.qty),rawPrice=raw,rawGain=total/tier.qty,approx=tier.cost%tier.qty~=0,qty=tier.qty,total=total,cost=tier.cost}
       end
       step()
      end
     else
      local raw=r.minBuyout
      j.out[#j.out+1]={name=r.name,price=math.ceil(raw),vendor=vendor,gain=math.floor(vendor-raw),rawPrice=raw,rawGain=vendor-raw,approx=raw%1~=0}
     end
    end
   end
   step()
  end
 end)
 info:SetText('Analyzing saved auction snapshot...')
end
profit:EnableMouseWheel(true); profit:SetScript('OnMouseWheel',function(_,d) pi=math.max(0,math.min(math.max(0,#po-visibleProfitRows()),pi-d*3)); renderProfit() end)
local pb=CreateFrame('Button',nil,f,'UIPanelButtonTemplate'); pb:SetPoint('TOPLEFT',308,-145); pb:SetSize(144,26); pb:SetText('Potential Profits'); pb:Disable()
local function gate()
 local enabled=allowed()
 if lastGate~=enabled then pb:SetEnabled(enabled); lastGate=enabled end
 if not enabled and profit:IsShown() then closeProfit() end
end
pb:SetScript('OnClick',function()
 if not allowed() then gate(); return end
 if profit:IsShown() then closeProfit() else profit:Show(); refreshProfit() end
end)
for _,b in pairs(buttons) do b:HookScript('OnClick',closeProfit) end
local profitEvents=CreateFrame('Frame')
profitEvents:RegisterEvent('AUCTION_HOUSE_SHOW'); profitEvents:RegisterEvent('AUCTION_HOUSE_CLOSED')
profitEvents:SetScript('OnEvent',function(_,event)
 auctionOpen=event=='AUCTION_HOUSE_SHOW'; gate()
end)
f:HookScript('OnShow',gate)
f:HookScript('OnHide',closeProfit)
f:HookScript('OnUpdate',function()
 gate()
 if not profit:IsShown() or not allowed() then return end
 local j=profitJob
 if not j then
  if displayedSnapshot~=snapshot() then refreshProfit() end
  return
 end
 if j.snap~=snapshot() then refreshProfit(); return end
 local ok=coroutine.resume(j.thread)
 if not ok then clearProfit(); info:SetText('Unable to analyze this snapshot. Close and reopen Potential Profits.'); return end
 if coroutine.status(j.thread)=='dead' then
  profitJob=nil; cachedSnapshot=j.snap; cachedRows=j.out; cachedMissing=j.missing; cachedKey=j.key; cachedDesc=j.desc; po=j.out; pi=0
  resultText(j.snap,j.missing); renderProfit(); updateProfitHeaders(false)
 else info:SetText(j.phase..' saved '..(j.phase=='Sorting' and 'results...' or ('snapshot... '..j.seen..' items checked'))) end
end)
-- Local communicator audio. Invalidate delayed playback on every transition.
local greetings={540421,540428,540436}
local farewells={540460,540416}
local media='Interface\\AddOns\\MurphysMarket\\Media\\'
local profiles={
 Alliance={portrait='MurphyPortrait',greetings=greetings,farewells=farewells,connect='Connect',disconnect='Disconnect',effectDelay=.43,byeDelay=.8,
  intro='Greetings, colleague! What shall we investigate today?\nPersonal discoveries only.',heading="Murphy's Advisor",bg={.075,.065,.05,.98},border={.65,.49,.24,1},color={1,.82,0}},
 Horde={portrait='MurphyHordePortrait',greetings={556966,556965,556972,556983},farewells={556981,556969,556976},connect=593912,disconnect=1685538,effectDelay=.60,byeDelay=2.69,
  intro='Ah, colleague! Let us experiment with the market.\nPersonal discoveries only.',heading="Murphy's Advisor | Horde",bg={.045,.075,.04,.98},border={.38,.65,.18,1},color={.68,.92,.28}}
}
local function chosenProfile()
 return MurphysWindowFaction()
end
local active=profiles.Alliance
local function applyProfile()
 active=profiles[chosenProfile()]
 portrait:SetTexture(media..active.portrait)
 intro:SetText(active.intro)
 local theme=MurphysWindowThemes[chosenProfile()]; f:SetBackdropColor(unpack(theme.bg)); f:SetBackdropBorderColor(unpack(theme.border)); title:SetTextColor(unpack(theme.color))
end
local handles={}
local serial=0
local function resetAudio()
 serial=serial+1
 for _,h in ipairs(handles) do if type(StopSound)=='function' then pcall(StopSound,h) end end
 handles={}
 return serial
end
local function play(file,channel)
 if type(PlaySoundFile)~='function' then return false end
 local ok,played,handle=pcall(PlaySoundFile,file,channel)
 if ok and played and handle then handles[#handles+1]=handle end
 return ok and played
end
local function effect(name)
 if type(name)=='number' then return play(name,'Master') end
 return play('Interface\\AddOns\\MurphysMarket\\Media\\Murphy'..name..'.ogg','SFX')
end
local function later(delay,token,fn)
 if C_Timer and type(C_Timer.After)=='function' then
  C_Timer.After(delay,function() if token==serial then fn() end end)
 elseif token==serial then fn() end
end
local closing=false
-- Escape dismisses this proxy, not the visible advisor during its farewell.
local escapeProxy=CreateFrame('Frame','MurphysAdvisorEscapeProxy',UIParent)
escapeProxy:Hide()
if UISpecialFrames then table.insert(UISpecialFrames,escapeProxy:GetName()) end
escapeProxy:SetScript('OnHide',function() if f:IsShown() and not closing then requestClose() end end)
f:HookScript('OnShow',function()
 closing=false; close:Enable(); applyProfile(); title:SetText(active.heading..' | Signal connected'); escapeProxy:Show()
 if MurphysBagsSetAdvisorVisible then MurphysBagsSetAdvisorVisible(true) end
 local token=resetAudio()
 local played=effect(active.connect)
 later(played and active.effectDelay or 0,token,function() play(active.greetings[math.random(#active.greetings)],'Master') end)
end)
requestClose=function()
 if closing or not f:IsShown() then return end
 closing=true; close:Disable(); title:SetText(active.heading..' | Disconnecting...')
 escapeProxy:Hide()
 local token=resetAudio()
 -- Horde: farewell first, then approved fel-fire extinguish sound.
 if active==profiles.Horde then
  local spoken=play(active.farewells[math.random(#active.farewells)],'Master')
  later(spoken and active.byeDelay or 0,token,function()
   if not closing or not f:IsShown() then return end
   effect(active.disconnect)
   f:Hide()
  end)
  return
 end
 local played=effect(active.disconnect)
 later(played and active.effectDelay or 0,token,function()
  if not closing or not f:IsShown() then return end
  local spoken=play(active.farewells[math.random(#active.farewells)],'Master')
  later((active==profiles.Horde and not spoken) and .8 or active.byeDelay,token,function() if closing then f:Hide() end end)
 end)
end
close:SetScript('OnClick',requestClose)
f:HookScript('OnHide',function()
 -- Mark closing before hiding the Escape proxy to avoid recursive close requests.
 closing=true; escapeProxy:Hide(); closing=false; close:Enable()
 if MurphysBagsSetAdvisorVisible then MurphysBagsSetAdvisorVisible(false) end
end)
function MurphysAdvisorToggle()
 if closing then return end
 if f:IsShown() then requestClose() else f:Show(); update() end
end

-- Theme changes take effect on the next open; no interruption of current audio.
SLASH_MURPHYSADVISOR1='/madvisor'
SlashCmdList.MURPHYSADVISOR=function(msg)
 local arg=(msg or ''):lower():match('^%s*(.-)%s*$')
 if arg=='' then MurphysAdvisorToggle(); return end
 if arg=='auto' or arg=='alliance' or arg=='horde' then
  MurphysMarketDB=MurphysMarketDB or {}
  MurphysMarketDB.advisorTheme=arg=='auto' and nil or (arg=='alliance' and 'Alliance' or arg=='horde' and 'Horde' or nil)
  if MurphysBagsApplyTheme then MurphysBagsApplyTheme() end
  if MurphysBankApplyTheme then MurphysBankApplyTheme() end
  print("Murphy's Advisor: "..chosenProfile().." ("..arg.."; applies on next open).")
 else print('/madvisor [auto | alliance | horde]') end
end

MurphysWindowResize(f,'advisor',425,630,function()
 local n=visibleRows(); offset=math.max(0,math.min(offset,#results-n)); scroll:SetHeight(n*26); scroll:SetMinMaxValues(0,math.max(0,#results-n)); scroll:SetValue(offset); scroll:SetShown(#results>n); draw(); if profit:IsShown() then renderProfit() end
end)
-- Gold performance panel v0.1: independent, display-only session meter.
-- Measures net wallet change, not auction estimates or loot-only income.
do
    local goldPanel, started, baseline, tick
    local meterIcons = "Interface\\AddOns\\MurphysMarket\\Media\\"
    local pausedAt, goldTotal = nil, 0
    local xpStarted, xpPausedAt
    local xpTotal, xpLast, xpMax, xpLevel = 0
    local function XPSample(reset)
        local xp, cap, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
        if not public(xp) or not public(cap) or not public(level) or type(xp)~="number" or type(cap)~="number" or type(level)~="number" then return end
        if reset then xpLast=nil end
        if xpLast then
            if level==xpLevel then
                if xp<xpLast then return end
                xpTotal=xpTotal+xp-xpLast
            elseif level==xpLevel+1 then xpTotal=xpTotal+math.max(0,xpMax-xpLast)+xp
            end
        end
        xpLast,xpMax,xpLevel=xp,cap,level
    end
    local function GoldDB()
        MurphysMarketDB = MurphysMarketDB or {}
        local db=MurphysMarketDB
        if db.goldPanelEnabled==nil then db.goldPanelEnabled=false end
        if type(db.goldPanelGoal)~="number" or db.goldPanelGoal~=db.goldPanelGoal then db.goldPanelGoal=1 end
        db.goldPanelGoal=math.max(1,math.min(10,math.floor(db.goldPanelGoal)))
        if type(db.xpPanelGoal)~="number" or db.xpPanelGoal~=db.xpPanelGoal then db.xpPanelGoal=10000 end
        db.xpPanelGoal=math.max(1000,math.min(100000,math.floor(db.xpPanelGoal)))
        if type(db.goldPanelX)~="number" then db.goldPanelX=-270 end
        if type(db.goldPanelY)~="number" then db.goldPanelY=-150 end
        return db
    end
    local function GoldMoney()
        local value=GetMoney()
        if public(value) and type(value)=="number" then return value end
    end
    local function ResetGoldOnly()
        pausedAt=nil; goldTotal=0; baseline=GoldMoney(); started=GetTime()
    end
    local function ResetXPOnly()
        xpStarted=GetTime(); xpPausedAt=nil; xpTotal=0; xpLast=nil; XPSample(true)
    end
    local function GoldReset()
        ResetGoldOnly(); ResetXPOnly()
    end
    local function GoldAnchor()
        local db=GoldDB()
        goldPanel:ClearAllPoints()
        goldPanel:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",db.goldPanelX,db.goldPanelY+42)
    end
    local function GoldUpdate()
        if not goldPanel then return end
        local db=GoldDB()
        if not db.goldPanelEnabled then goldPanel:Hide(); return end
        goldPanel:Show()
        if not started then GoldReset() end
        if not xpStarted then ResetXPOnly() end
        if not xpPausedAt then XPSample(false) end
        goldPanel.pause.icon:SetTexture(pausedAt and meterIcons.."MeterPlay" or meterIcons.."MeterPause")
        goldPanel.xpPause.icon:SetTexture(xpPausedAt and meterIcons.."MeterPlay" or meterIcons.."MeterPause")
        local xpSeconds=math.max(0,(xpPausedAt or GetTime())-xpStarted)
        local xpRate=xpSeconds>=1 and math.floor(xpTotal*3600/xpSeconds) or 0
        goldPanel.xpRate:SetText(xpLast and string.format("%.1fk / %.1fk",xpRate/1000,db.xpPanelGoal/1000) or "N/A")
        goldPanel.xpBar:SetMinMaxValues(0,db.xpPanelGoal)
        goldPanel.xpBar:SetValue(math.min(db.xpPanelGoal,xpRate))
        goldPanel.xpDetail:SetText(string.format("+%d XP | %d:%02d",xpTotal,math.floor(xpSeconds/60),math.floor(xpSeconds%60)))
        goldPanel.bar:SetMinMaxValues(0,db.goldPanelGoal)
        local money=pausedAt and baseline or GoldMoney()
        if not pausedAt and not money then
            goldPanel.rate:SetText("Unavailable")
            goldPanel.detail:SetText("Wallet data unavailable")
            goldPanel.bar:SetValue(0)
            return
        end
        if not pausedAt and not baseline then baseline=money end
        local seconds=math.max(0,(pausedAt or GetTime())-started)
        local delta=goldTotal+(not pausedAt and money and baseline and (money-baseline) or 0)
        local rate=seconds>=1 and delta*3600/seconds/10000 or 0
        goldPanel.rate:SetText(string.format("%.2f / %dg",rate,db.goldPanelGoal))
        goldPanel.bar:SetValue(math.max(0,math.min(db.goldPanelGoal,rate)))
        goldPanel.detail:SetText(string.format("%+.2fg | %d:%02d",delta/10000,math.floor(seconds/60),math.floor(seconds%60)))
    end
    local function GoldPause()
        if pausedAt then
            started=started+GetTime()-pausedAt
            baseline=GoldMoney()
            pausedAt=nil
        else
            if not started then GoldReset() end
            local money=GoldMoney()
            if money and baseline then goldTotal=goldTotal+money-baseline end
            pausedAt=GetTime()
        end
        GoldUpdate()
    end
    local function XPPause()
        if xpPausedAt then
            xpStarted=xpStarted+GetTime()-xpPausedAt
            xpLast=nil; XPSample(false); xpPausedAt=nil
        else
            if not xpStarted then ResetXPOnly() end
            XPSample(false); xpPausedAt=GetTime()
        end
        GoldUpdate()
    end
    local function GoldBuild()
        if goldPanel then return end
        goldPanel=CreateFrame("Frame","MurphysAdvisorGoldPanel",UIParent)
        goldPanel:SetSize(128,84)
        goldPanel:SetFrameStrata("HIGH")
        goldPanel:SetClampedToScreen(true)
        goldPanel:SetMovable(true)
        goldPanel:EnableMouse(true)
        goldPanel:RegisterForDrag("LeftButton")
        goldPanel:SetScript("OnDragStart",function(self) self:StartMoving() end)
        goldPanel:SetScript("OnDragStop",function(self)
            self:StopMovingOrSizing()
            local right,top=self:GetRight(),self:GetTop()
            if right and top then
                local db=GoldDB()
                db.goldPanelX=right-UIParent:GetRight()
                db.goldPanelY=top-UIParent:GetTop()-42
                GoldAnchor()
            end
        end)
        -- Two identical rows in one movable, clamped stack. Gold retains its old anchor.
        local function MakeMeter(offset,label,blue)
            local row=CreateFrame("Frame",nil,goldPanel)
            row:SetSize(128,42); row:SetPoint("TOPLEFT",goldPanel,"TOPLEFT",0,-offset)
            local bg=row:CreateTexture(nil,"BACKGROUND")
            bg:SetAllPoints(); bg:SetColorTexture(0.075,0.065,0.075,0.77)
            local edge=row:CreateTexture(nil,"BORDER")
            edge:SetPoint("TOPLEFT"); edge:SetPoint("TOPRIGHT"); edge:SetHeight(1)
            if blue then edge:SetColorTexture(0.18,0.46,0.85,0.9) else edge:SetColorTexture(0.70,0.52,0.16,0.9) end
            local title=row:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
            title:SetPoint("TOPLEFT",5,-3); title:SetText(label)
            local rate=row:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
            rate:SetPoint("TOPRIGHT",-4,-3)
            local barBg=row:CreateTexture(nil,"ARTWORK")
            barBg:SetPoint("TOPLEFT",5,-16); barBg:SetSize(118,9)
            local bar=CreateFrame("StatusBar",nil,row)
            bar:SetAllPoints(barBg); bar:SetStatusBarTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
            if blue then
                title:SetTextColor(0.35,0.68,1); rate:SetTextColor(0.62,0.82,1)
                barBg:SetColorTexture(0.07,0.15,0.30,0.95); bar:SetStatusBarColor(0.20,0.52,0.95,1)
            else
                title:SetTextColor(1,0.79,0.14); rate:SetTextColor(1,0.85,0.45)
                barBg:SetColorTexture(0.25,0.19,0.07,0.95); bar:SetStatusBarColor(0.90,0.66,0.15,1)
            end
            local detail=row:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
            detail:SetPoint("TOPLEFT",5,-28); detail:SetTextColor(0.82,0.73,0.69)
            detail:SetWidth(94); detail:SetJustifyH("LEFT"); detail:SetWordWrap(false)
            return rate,bar,detail,row
        end
        local xpRow,goldRow
        goldPanel.xpRate,goldPanel.xpBar,goldPanel.xpDetail,xpRow=MakeMeter(0,"XP/hr",true)
        goldPanel.rate,goldPanel.bar,goldPanel.detail,goldRow=MakeMeter(42,"G/hr",false)
        local function Control(row,icon,x,blue,action,tip)
            local b=CreateFrame("Button",nil,row)
            b:SetSize(12,12); b:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",x,1)
            b.icon=b:CreateTexture(nil,"ARTWORK")
            b.icon:SetSize(11,11); b.icon:SetPoint("CENTER")
            b.icon:SetTexture(meterIcons..icon)
            local r,g,bl=1,0.79,0.35
            if blue then r,g,bl=0.35,0.68,1 end
            b.icon:SetVertexColor(r,g,bl)
            b:SetScript("OnEnter",function(self)
                self.icon:SetVertexColor(1,1,1)
                GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
                GameTooltip:SetText(type(tip)=="function" and tip() or tip)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave",function(self)
                self.icon:SetVertexColor(r,g,bl); GameTooltip:Hide()
            end)
            b:SetScript("OnClick",action)
            return b
        end
        goldPanel.xpPause=Control(xpRow,"MeterPause",-15,true,XPPause,function() return xpPausedAt and "Resume XP meter" or "Pause XP meter" end)
        Control(xpRow,"MeterReset",-2,true,function() ResetXPOnly(); GoldUpdate() end,"Reset XP meter")
        goldPanel.pause=Control(goldRow,"MeterPause",-15,false,GoldPause,function() return pausedAt and "Resume gold meter" or "Pause gold meter" end)
        Control(goldRow,"MeterReset",-2,false,function() ResetGoldOnly(); GoldUpdate() end,"Reset gold meter")
        GoldAnchor(); goldPanel:Hide()
    end
    local toggle=CreateFrame('Button',nil,f,'UIPanelButtonTemplate')
    toggle:SetPoint('TOPRIGHT',-40,-145); toggle:SetSize(144,26); toggle:SetText('Gold / XP per hour')
    toggle:SetScript('OnClick',function() SlashCmdList.MURPHYSADVISORGOLD('toggle') end)
    local function GoldSay(message) print("Murphy's Advisor | Gold: "..message) end
    SLASH_MURPHYSADVISORGOLD1="/magold"
    SlashCmdList.MURPHYSADVISORGOLD=function(msg)
        local db=GoldDB()
        local cmd,arg=(msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
        GoldBuild()
        if cmd=="" or cmd=="toggle" then cmd=db.goldPanelEnabled and "off" or "on" end
        if cmd=="on" then
            if not db.goldPanelEnabled or not started then GoldReset() end
            db.goldPanelEnabled=true; GoldSay("ON. Net wallet gold per hour.")
        elseif cmd=="off" then
            db.goldPanelEnabled=false; started=nil; xpStarted=nil; baseline=nil; GoldSay("OFF. Session ended.")
        elseif cmd=="pause" or cmd=="play" then
            if db.goldPanelEnabled then
                if (cmd=="pause" and not pausedAt) or (cmd=="play" and pausedAt) then GoldPause() end
                if (cmd=="pause" and not xpPausedAt) or (cmd=="play" and xpPausedAt) then XPPause() end
            end
        elseif cmd=="reset" then
            GoldReset(); GoldSay("Session reset.")
        elseif cmd=="xpgoal" then
            local n=tonumber(arg)
            if not n or n<1000 or n>100000 or n~=math.floor(n) then GoldSay("Choose an XP/hour goal from 1000 to 100000."); return end
            db.xpPanelGoal=n; GoldSay("Target: "..n.." XP/hour.")
        elseif cmd=="goal" then
            local n=tonumber(arg)
            if not n or n<1 or n>10 or n~=math.floor(n) then GoldSay("Choose a whole-number goal from 1 to 10."); return end
            db.goldPanelGoal=n; GoldSay("Target: "..n.." gold/hour.")
        else
            GoldSay("/magold [on | off | pause | play | reset | goal 1-10 | xpgoal 1000-100000]. Drag to move. Sales and spending affect net rate.")
        end
        GoldUpdate()
    end
    local watcher=CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_LOGIN")
    watcher:RegisterEvent("PLAYER_XP_UPDATE")
    watcher:RegisterEvent("PLAYER_LEVEL_UP")
    watcher:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_LOGIN" then
            GoldBuild()
            if GoldDB().goldPanelEnabled then GoldReset() end
        end
        GoldUpdate()
    end)
    tick=0
    watcher:SetScript("OnUpdate",function(_,dt)
        tick=tick+dt
        if tick<1 then return end
        tick=0
        if goldPanel and GoldDB().goldPanelEnabled then GoldUpdate() end
    end)
end
