-- Shared presentation and vertical resizing. No inventory operations.
MurphysWindowThemes={
 Alliance={bg={.075,.065,.05,.98},border={.65,.49,.24,1},color={1,.82,0},row={.17,.14,.10}},
 Horde={bg={.045,.075,.04,.98},border={.38,.65,.18,1},color={.68,.92,.28},row={.10,.17,.08}}
}
function MurphysWindowFaction()
 local mode=MurphysMarketDB and MurphysMarketDB.advisorTheme
 if mode=='Alliance' or mode=='Horde' then return mode end
 return UnitFactionGroup('player')=='Horde' and 'Horde' or 'Alliance'
end
function MurphysWindowResize(frame,key,minimum,initial,changed,finished)
 local handle=CreateFrame('Frame',nil,frame)
 handle:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',8,2)
 handle:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-8,2)
 handle:SetHeight(10); handle:SetFrameLevel(frame:GetFrameLevel()+30); handle:EnableMouse(true)
 for i=1,2 do local line=handle:CreateTexture(nil,'OVERLAY'); line:SetSize(36,1); line:SetPoint('CENTER',0,i*3-4); line:SetColorTexture(.65,.65,.55,.7) end
 local startY,startH,active,last
 local function store()
  MurphysMarketDB=MurphysMarketDB or {}; MurphysMarketDB.windowHeights=MurphysMarketDB.windowHeights or {}
  MurphysMarketDB.windowHeights[key]=frame:GetHeight()
 end
 local function stop()
  if not active then return end
  active=false; handle:SetScript('OnUpdate',nil); store()
  if finished and not InCombatLockdown() then finished() end
 end
 handle:SetScript('OnMouseDown',function(_,button)
  if button~='LeftButton' or InCombatLockdown() then return end
  local x,y=frame:GetLeft(),frame:GetTop(); if not x or not y then return end
  local _,cy=GetCursorPosition(); startY=cy; startH=frame:GetHeight(); active=true; last=startH
  local scale=frame:GetEffectiveScale(); local rootScale=UIParent:GetEffectiveScale()
  frame:ClearAllPoints(); frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',x*scale/rootScale,y*scale/rootScale)
  handle:SetScript('OnUpdate',function()
   if InCombatLockdown() or not IsMouseButtonDown('LeftButton') then stop(); return end
   local _,current=GetCursorPosition(); local height=math.floor(startH+(startY-current)/scale+.5)
   height=math.max(minimum,math.min(math.max(minimum,math.floor(y-8)),height))
   if height~=last then last=height; frame:SetHeight(height); changed() end
  end)
 end)
 handle:SetScript('OnMouseUp',stop); handle:SetScript('OnHide',stop)
 handle:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:AddLine('Drag up or down to resize'); GameTooltip:Show() end)
 handle:SetScript('OnLeave',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
 local events=CreateFrame('Frame'); events:RegisterEvent('PLAYER_LOGIN')
 events:SetScript('OnEvent',function()
  local h=MurphysMarketDB and MurphysMarketDB.windowHeights and MurphysMarketDB.windowHeights[key]
  if type(h)=='number' and h==h and not InCombatLockdown() then
   frame:SetHeight(math.max(minimum,math.min(math.max(minimum,UIParent:GetHeight()-16),h)))
  end
  changed(); if key=='bags' and finished then finished() end
 end)
end

-- Bank first-visit guard. The game needs each character's first bank visit to happen in
-- Blizzard's own bank with no addon involved; otherwise the bank gets blocked ("only
-- available to the Blizzard UI") until the addon is disabled. So for a character's first
-- visit Murphy's Bank and Bags stay completely out of the way; from the next visit on
-- they take over as usual. Characters that already have items in Murphy's bank cache count
-- as visited.
local function bankKey() return (GetRealmName() or "?").." / "..(UnitName("player") or "?") end
function MurphysBankNeedsNative()
    MurphysBagsDB=MurphysBagsDB or {}
    MurphysBagsDB.bankVisited=MurphysBagsDB.bankVisited or {}
    local k=bankKey()
    if MurphysBagsDB.bankVisited[k] then return false end
    local c=MurphysBagsDB.bankCache and MurphysBagsDB.bankCache[k]
    if type(c)=="table" and type(c.items)=="table" and #c.items>0 then MurphysBagsDB.bankVisited[k]=true; return false end
    return true
end
function MurphysBankMarkVisited()
    MurphysBagsDB=MurphysBagsDB or {}
    MurphysBagsDB.bankVisited=MurphysBagsDB.bankVisited or {}
    MurphysBagsDB.bankVisited[bankKey()]=true
end
