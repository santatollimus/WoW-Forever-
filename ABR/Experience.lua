-- Full-width experience bar; independent of unit-frame and action layouts.
local A = ABR
local bar = CreateFrame('StatusBar', 'ABRExperienceBar', UIParent)
bar:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 0, 0)
bar:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', 0, 0)
bar:SetHeight(3.75)
bar:SetFrameStrata('BACKGROUND')
bar:SetFrameLevel(20) -- above the chat backdrop, so its edge line runs behind the bar
bar:SetStatusBarTexture('Interface\\AddOns\\ABR\\Bar.tga')
bar:SetMinMaxValues(0, 1)
bar:SetValue(0)
local track = bar:CreateTexture(nil, 'BACKGROUND')
track:SetAllPoints()
track:SetColorTexture(.07, .07, .10, 1)
bar:EnableMouse(true)
bar:Hide()
-- Reserve only the space actually occupied by XP; leave other bars alone.
-- Native stance buttons are protected, so never reposition during combat.
local stanceState = {}
local function points(frame)
 local result = {}
 for i = 1, frame:GetNumPoints() do
  local a,b,c,x,y = frame:GetPoint(i)
  result[i] = {a,b,c,x or 0,y or 0}
 end
 return result
end
local function samePoints(a,b)
 if #a ~= #b then return false end
 for i = 1,#a do
  for j = 1,5 do if a[i][j] ~= b[i][j] then return false end end
 end
 return true
end
local function setPoints(frame, list, shift)
 frame:ClearAllPoints()
 for _,p in ipairs(list) do frame:SetPoint(p[1],p[2],p[3],p[4],p[5]+shift) end
end
local function stanceClearance()
 if not A.ready or A.combat() then return end
 local stance = _G.StanceBar or _G.StanceBarFrame or _G.ShapeshiftBarFrame
 for frame,state in pairs(stanceState) do
  if frame ~= stance or not bar:IsShown() then
   if samePoints(points(frame),state.applied) then setPoints(frame,state.base,0) end
   stanceState[frame] = nil
  end
 end
 if not stance or not bar:IsShown() or not stance:IsVisible() then return end
 local bottom,top = stance:GetBottom(),bar:GetTop()
 if not bottom or not top then return end
 local scale = stance:GetEffectiveScale()
 if not scale or scale <= 0 then return end
 local live = points(stance)
 if #live == 0 then return end
 local state = stanceState[stance]
 if state and not samePoints(live,state.applied) then state = nil; stanceState[stance] = nil end
 local oldShift = state and state.shift or 0
 local baseBottom = bottom - oldShift
 local required = math.max(0, top * bar:GetEffectiveScale() / scale - baseBottom)
 if math.abs(required - oldShift) < .1 then return end
 local base = state and state.base or live
 setPoints(stance,base,required)
 if required > 0 then stanceState[stance] = {base=base,shift=required,applied=points(stance)}
 else stanceState[stance] = nil end
end
-- Retry after native layout updates and after combat, without accumulating offsets.
local clearanceElapsed = 0
local clearanceDriver = CreateFrame('Frame')
clearanceDriver:SetScript('OnUpdate',function(_,dt)
 clearanceElapsed = clearanceElapsed + dt
 if clearanceElapsed < .5 then return end
 clearanceElapsed = 0
 if not A.combat() then pcall(stanceClearance) end
end)
local current, maximum
local function number(fn, ...)
 local v = A.safe(fn, ...)
 if A.public(v) and type(v) == 'number' then return v end
end
local function height()
 local db = ABRDB
 local elements = db and db.elements
 if db and db.raidProfileMode == 'raid' and db.raidProfiles and db.raidProfiles.party then
  elements = db.raidProfiles.party
 end
 local hp = elements and elements.e1
 local h = hp and hp.h or 15
 if type(h) ~= 'number' or h <= 0 then h = 15 end
 bar:SetHeight(math.max(1, h * A.scaleY() * 0.25)) -- half the old height
end
local function tooltip()
 if not current or not maximum then return end
 GameTooltip:SetOwner(bar, 'ANCHOR_CURSOR')
 GameTooltip:SetText(string.format('%d/%d', current, maximum), 1, 1, 1)
 GameTooltip:Show()
end
local function update()
 if not A.ready then return end
 height()
 current = number(UnitXP, 'player')
 maximum = number(UnitXPMax, 'player')
 if not current or not maximum or maximum <= 0 then
  if GameTooltip:IsOwned(bar) then GameTooltip:Hide() end
  bar:Hide()
  return
 end
 local rested = number(GetXPExhaustion) or 0
 if rested > 0 then bar:SetStatusBarColor(.06, .13, .27) -- softer blue
 else bar:SetStatusBarColor(.29, .13, .40) end
 bar:SetMinMaxValues(0, maximum)
 bar:SetValue(math.max(0, math.min(current, maximum)))
 bar:Show()
 if GameTooltip:IsOwned(bar) then tooltip() end
end
bar:SetScript('OnEnter', tooltip)
bar:SetScript('OnLeave', function() if GameTooltip:IsOwned(bar) then GameTooltip:Hide() end end)
bar:SetScript('OnHide', function() if GameTooltip:IsOwned(bar) then GameTooltip:Hide() end end)
for _, event in ipairs({'PLAYER_LOGIN', 'PLAYER_ENTERING_WORLD', 'PLAYER_XP_UPDATE', 'UPDATE_EXHAUSTION', 'PLAYER_LEVEL_UP', 'DISPLAY_SIZE_CHANGED', 'UI_SCALE_CHANGED'}) do
 pcall(bar.RegisterEvent, bar, event)
end
bar:SetScript('OnEvent', update)
-- Match changes made in the ABR layout editor as well as raid profile switches.
if hooksecurefunc then hooksecurefunc(A, 'apply', function(id) if id == 'e1' and A.ready then height() end end) end
