-- Native nameplate debuff presentation only. No aura data or secure attributes.
local function accessible(f)
 if not f then return false end
 if f.IsForbidden and f:IsForbidden() then return false end
 return true
end
local function visit(f,depth)
 if not accessible(f) then return end
 local cd=f.Cooldown
 if accessible(cd) and cd.SetHideCountdownNumbers then
  cd:SetHideCountdownNumbers(true)
 end
 if depth>0 and f.GetChildren then
  for _,child in ipairs({f:GetChildren()}) do
   pcall(visit,child,depth-1)
  end
 end
end
local function apply(plate)
 if not accessible(plate) then return end
 local unit=plate.UnitFrame
 if not accessible(unit) then return end
 local auras=unit.AurasFrame
 if not accessible(auras) then return end
 local list=auras.DebuffListFrame
 if accessible(list) then visit(list,3) end
end
local function scan()
 if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
 local ok,plates=pcall(C_NamePlate.GetNamePlates)
 if ok and type(plates)=='table' then
  for _,plate in ipairs(plates) do pcall(apply,plate) end
 end
end
local frame=CreateFrame('Frame')
for _,event in ipairs({'PLAYER_ENTERING_WORLD','NAME_PLATE_UNIT_ADDED','UNIT_AURA'}) do
 pcall(frame.RegisterEvent,frame,event)
end
local pending=true
frame:SetScript('OnEvent',function(_,event,unit)
 if event~='UNIT_AURA' or (type(unit)=='string' and unit:match('^nameplate%d+$')) then pending=true end
end)
-- Native aura buttons may be allocated or recycled after the event fires.
local elapsed=0
frame:SetScript('OnUpdate',function(_,dt)
 elapsed=elapsed+dt
 if elapsed >= (pending and .1 or .5) then
  elapsed=0;pending=false;scan()
 end
end)
