-- Party nameplates outlined in their class colour, so you can find your group in a crowd.
-- Only your party/raid members get it, never anyone else and never yourself.
-- Crisp 2 px edges like the party target outline. Display only: never targets anything.
-- Inside dungeons the game locks party plates to addons, so there the game's own class
-- colours (nameplateShowFriendlyClassColor) do the job instead.
local A=ABR
local boxes={}
local function on() return type(ABRDB)~='table' or ABRDB.partyPlates~=false end
local function box(plate)
 local b=boxes[plate]
 if b then return b end
 b=CreateFrame('Frame',nil,UIParent);b:SetFrameStrata('MEDIUM');b:EnableMouse(false);b:Hide()
 b.edges={}
 for _,e in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'}}) do
  local t=b:CreateTexture(nil,'OVERLAY');t:SetPoint(e[1],b,e[1],0,0);t:SetPoint(e[2],b,e[2],0,0)
  if e[3] then t:SetHeight(2) else t:SetWidth(2) end
  b.edges[#b.edges+1]=t
 end
 boxes[plate]=b;return b
end
-- The visible part of the plate: its health bar, or the name when bars are hidden.
local function target(plate)
 local f=plate.UnitFrame or plate.unitFrame
 if not f then return end
 local bar=f.HealthBarsContainer or f.healthBar
 if bar and A.safe(bar.IsVisible,bar)==true and (A.safe(bar.GetEffectiveAlpha,bar) or 1)>0.05 then return bar end
 local name=f.name
 if name and A.safe(name.IsVisible,name)==true then return name end
end
local function member(unit)
 if type(unit)~='string' then return end
 local me=A.safe(UnitIsUnit,unit,'player')
 if not A.public(me) or me==true then return end
 local p=A.safe(UnitInParty,unit);local r=A.safe(UnitInRaid,unit)
 if (A.public(p) and p==true) or (A.public(r) and r~=nil) then
  local cls=A.safe(UnitClassBase,unit)
  if A.public(cls) and type(cls)=='string' then return cls end
 end
end
local function grouped() local g=A.safe(IsInGroup);return A.public(g) and g==true end
local function scan()
 local used={}
 if on() and C_NamePlate and grouped() then
  local plates=A.safe(C_NamePlate.GetNamePlates)
  for _,plate in ipairs(type(plates)=='table' and plates or {}) do
   if A.public(plate) and plate and A.safe(plate.IsForbidden,plate)~=true then
    local unit=plate.namePlateUnitToken or plate.unitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    local cls=A.public(unit) and member(unit)
    local at=cls and target(plate)
    local c=cls and C_ClassColor and C_ClassColor.GetClassColor(cls)
    if at and c then
     local b=box(plate)
     b:ClearAllPoints();b:SetPoint('TOPLEFT',at,'TOPLEFT',-2,2);b:SetPoint('BOTTOMRIGHT',at,'BOTTOMRIGHT',2,-2)
     for _,t in ipairs(b.edges) do t:SetColorTexture(c.r,c.g,c.b,1) end
     b:Show();used[plate]=true
    end
   end
  end
 end
 for plate,b in pairs(boxes) do if not used[plate] then b:Hide() end end
end
local f=CreateFrame('Frame')
for _,ev in ipairs({'NAME_PLATE_UNIT_ADDED','NAME_PLATE_UNIT_REMOVED','GROUP_ROSTER_UPDATE','PLAYER_ENTERING_WORLD'}) do f:RegisterEvent(ev) end
-- A big pull adds dozens of plates at once: events only ask for one scan on the next frame.
local wait=0
f:SetScript('OnEvent',function() wait=0 end)
f:SetScript('OnUpdate',function(_,dt) wait=wait-dt;if wait>0 then return end;wait=0.2;pcall(scan) end)
function A.partyPlatesCommand()
 ABRDB.partyPlates=not on();pcall(scan)
 A.say('Party nameplate outlines: '..(on() and 'ON' or 'OFF'))
end
