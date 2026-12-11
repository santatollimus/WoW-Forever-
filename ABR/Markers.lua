local A=ABR
local palette={elite={'eliteA','eliteB','ELITE'},worldboss={'eliteA','eliteB','ELITE'},rare={'rareA','rareB','RARE'},rareelite={'rareEliteA','rareEliteB','RARE ELITE'}}
local function public(fn,...)
 local v=A.safe(fn,...);if A.public(v) then return v end
end
local function evidence(tip,prefix)
 local count=public(tip.NumLines,tip);if type(count)~='number' then return false end
 local section,complete=false,false
 for i=2,math.min(count,30) do
  local line=_G[prefix..'TextLeft'..i];local text=line and public(line.GetText,line)
  if type(text)=='string' then
   text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
   if text:match('^%s*%[%d+%]') then section=true;complete=text:lower():find('complete',1,true)~=nil
   elseif section and not complete then
    local current,required=text:match('^%s*(%d+)%s*/%s*(%d+)%s+.+')
    if current and required and tonumber(current)<tonumber(required) then return true end
   end
  end
 end
 return false
end
local tip=CreateFrame('GameTooltip','ABRQuestScanTooltip',UIParent,'GameTooltipTemplate')
tip:Hide()
local guidCache,lastScan,questCache=nil,0,false
local function quest()
 local guid=public(UnitGUID,'target');if type(guid)~='string' then return false end
 if guid~=guidCache then guidCache=guid;lastScan=0;questCache=false end
 -- Read only an already visible tooltip if its unit matches the selected target.
 if GameTooltip and public(GameTooltip.IsShown,GameTooltip) then
  local _,u=A.safe(GameTooltip.GetUnit,GameTooltip)
  if A.public(u) and type(u)=='string' and public(UnitGUID,u)==guid then
   if evidence(GameTooltip,'GameTooltip') then questCache=true;return true end
  end
 end
 if not A.combat() and (lastScan==0 or GetTime()-lastScan>=1) then
  lastScan=GetTime();questCache=false
  local ok,result=pcall(function()
   tip:SetOwner(UIParent,'ANCHOR_NONE');tip:ClearLines();tip:SetUnit('target');return evidence(tip,'ABRQuestScanTooltip')
  end)
  tip:Hide();questCache=ok and result==true
 end
 return questCache
end
local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_TARGET_CHANGED','QUEST_LOG_UPDATE','PLAYER_ENTERING_WORLD'}) do events:RegisterEvent(e) end
events:SetScript('OnEvent',function() guidCache=nil;lastScan=0;questCache=false end)
local function create(f)
 local m={left={},right={},edges={}}
 for i=1,3 do
  m.left[i]=f:CreateTexture(nil,'OVERLAY');m.right[i]=f:CreateTexture(nil,'OVERLAY')
  for _,t in ipairs({m.left[i],m.right[i]}) do t:SetTexture('Interface\\AddOns\\ABR\\MarkerCircle.tga') end
 end
 m.lt=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');m.rt=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 for i=1,4 do m.edges[i]=f:CreateTexture(nil,'OVERLAY');m.edges[i]:Hide() end
 f.markers=m;return m
end
local function clear(m)
 for i=1,3 do m.left[i]:Hide();m.right[i]:Hide() end
 m.lt:Hide();m.rt:Hide();for _,edge in ipairs(m.edges) do edge:Hide() end
end
function A.initMarkers(f)
 if not f.markers then clear(create(f)) end
end
local classGuid,classCache,tagCache
local function classification()
 local guid=public(UnitGUID,'target')
 if type(guid)~='string' or guid~=classGuid then classGuid=guid;classCache=nil;tagCache=nil end
 local cls=public(UnitClassification,'target')
 if type(cls)~='string' and type(guid)=='string' and public(UnitGUID,'mouseover')==guid then
  cls=public(UnitClassification,'mouseover')
 end
 if type(cls)=='string' then classCache=cls end
 local tagged=public(UnitIsTapDenied,'target')
 if type(tagged)=='boolean' then tagCache=tagged end
 return cls or classCache,tagged -- never assert an old tag status when unavailable
end
function A.updateMarkers(f,d,present)
 local m=f.markers
 if not m then return end
 clear(m)
 local cls,denied
 if present then cls,denied=classification() else classGuid=nil;classCache=nil;tagCache=nil end
 local tagged=present and denied==true
 local color=tagged and d.markerTagged~=false and d.taggedColor or d.color
 f.label:SetTextColor(A.rgb(color));f.label:SetAlpha(d.textOpacity)
 local bg=tagged and d.markerTagged~=false and d.taggedBackground or d.fill
 local r,g,b=A.rgb(bg);f.bg:SetColorTexture(r,g,b,(present and d.visible) and (A.edit and d.guideOpacity or d.bgOpacity) or 0)
 if not d.visible or not present then return end
 local p=type(cls)=='string' and palette[cls]
 local q=false
 if d.questMarkers~=false then local ok,result=pcall(quest);q=ok and result==true end
 if not p and not q then return end
 local sy=A.scaleY();local s=A.scale();local h=f:GetHeight();local w=f:GetWidth()
 local size=math.max(5,math.min(d.markerSize*sy,h*.8,w/12));local gap=d.markerGap*s;local x=math.max(2, gap);local colors={}
 if q then colors[#colors+1]=d.questColor end
 if p and d.classMarkers~=false then colors[#colors+1]=d[p[1]];colors[#colors+1]=d[p[2]] end
 for i,c in ipairs(colors) do
  local r=m.right[i];r:SetSize(size,size);r:SetVertexColor(A.rgb(c));r:Show();r:ClearAllPoints();r:SetPoint('RIGHT',f,'RIGHT',-x,0);x=x+size+gap
 end
 if d.markerLabels~=false and w>220 then
  local font=math.max(6,math.min(d.markerFont*sy,h*.7));local function txt(v,str,c,side)
   v:SetFont(STANDARD_TEXT_FONT,font,'OUTLINE');v:SetText(str);v:SetTextColor(A.rgb(c));v:ClearAllPoints();v:SetPoint(side,f,side,side=='LEFT' and x or -x,0);v:Show()
  end
  if p and d.classMarkers~=false then txt(m.rt,p[3]..(q and ' / QUEST' or ''),d[p[1]],'RIGHT')
  elseif q then txt(m.rt,'QUEST',d.questColor,'RIGHT') end
 end
 if p and d.classMarkers~=false and d.markerBorder>0 then
  local z=math.max(.5,d.markerBorder*s);for i,t in ipairs(m.edges) do
   t:SetColorTexture(A.rgb(d[p[1]]));t:ClearAllPoints()
   if i==1 then t:SetPoint('TOPLEFT');t:SetPoint('TOPRIGHT');t:SetHeight(z)
   elseif i==2 then t:SetPoint('BOTTOMLEFT');t:SetPoint('BOTTOMRIGHT');t:SetHeight(z)
   elseif i==3 then t:SetPoint('TOPLEFT');t:SetPoint('BOTTOMLEFT');t:SetWidth(z)
   else t:SetPoint('TOPRIGHT');t:SetPoint('BOTTOMRIGHT');t:SetWidth(z) end;t:Show()
  end
 end
end

function A.markerProbe()
 local f=A.frames.name_target
 local cls=public(UnitClassification,'target');local guid=public(UnitGUID,'target');local mouse=type(guid)=='string' and public(UnitGUID,'mouseover')==guid
 local max=public(UnitPowerMax,'target');local tag=public(UnitIsTapDenied,'target')
 A.say('Markers: classification='..tostring(cls)..' matching mouseover='..tostring(mouse)..' tagDenied='..tostring(tag)..' powerMax='..tostring(max)..' initialized='..tostring(f and f.markers~=nil))
 if A.errors and A.errors.name_target then A.say('Previous target update error: '..A.errors.name_target) end
 if f and f.markers then A.say('Left marker visible: '..tostring(f.markers.left[1]:IsShown())) end
end
