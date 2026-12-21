-- Per-character weapon loadouts. Slots store references, never consume items.
local A=ABR
local keys={'shield','twohand'}
local defaults={shield='Shield',twohand='2H'}
local panel,rows
local function db()
 ABRPagingDB=type(ABRPagingDB)=='table' and ABRPagingDB or {}
 ABRPagingDB.equipment=type(ABRPagingDB.equipment)=='table' and ABRPagingDB.equipment or {}
 for _,k in ipairs(keys) do
  local d=ABRPagingDB.equipment[k]
  if type(d)~='table' then d={};ABRPagingDB.equipment[k]=d end
  if type(d.name)~='string' or d.name=='' then d.name=defaults[k] end
 end
 return ABRPagingDB.equipment
end
function A.equipmentName(k) return db()[k].name end
local function loc(id)
 local fn=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
 if fn then local _,_,_,l=fn(id);return l end
 local _,_,_,_,_,_,_,_,l=GetItemInfo(id);return l
end
local main={INVTYPE_WEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_2HWEAPON=true}
local off={INVTYPE_WEAPON=true,INVTYPE_WEAPONOFFHAND=true,INVTYPE_SHIELD=true,INVTYPE_HOLDABLE=true}
function A.equipmentMacro(k)
 if A.rankMode and A.rankMode() then return nil end -- rank pages replace weapon swaps
 local d=db()[k]
 if type(d.main)~='number' then return nil end
 local l=loc(d.main)
 if not main[l] then return nil end
 local s='/equipslot 16 item:'..d.main
 if l~='INVTYPE_2HWEAPON' and type(d.off)=='number' and off[loc(d.off)] then s=s..'\n/equipslot 17 item:'..d.off end
 return s
end
local function refresh()
 if not rows then return end
 for _,k in ipairs(keys) do
  local d=db()[k];local r=rows[k]
  for _,s in ipairs({'main','off'}) do
   local b=r[s];local id=d[s];local locked=s=='off' and d.main and loc(d.main)=='INVTYPE_2HWEAPON'
   local icon=id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)))
   b.icon:SetTexture(icon or (s=='main' and 'Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand' or 'Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand'))
   b.icon:SetDesaturated(not not locked);b:SetAlpha(locked and .35 or 1)
   b.caption:SetText(locked and '2H locked' or (s=='main' and 'Main hand' or 'Off hand'))
  end
 end
end
local function changed() refresh();if A.refreshEquipmentBindings then A.refreshEquipmentBindings() end end
local function drop(k,s)
 if A.combat() then A.say('Leave combat to edit equipment.');return end
 local kind,id=GetCursorInfo();if kind~='item' or type(id)~='number' then return end
 local d=db()[k];local l=loc(id)
 if s=='off' and d.main and loc(d.main)=='INVTYPE_2HWEAPON' then A.say('Off hand is locked by a two-handed weapon.');return end
 if not (s=='main' and main[l] or s=='off' and off[l]) then A.say('That item cannot go in this weapon slot.');return end
 if (s=='main' and d.off==id and l~='INVTYPE_2HWEAPON') or (s=='off' and d.main==id) then A.say('Identical item IDs in both hands are not supported.');return end
 d[s]=id;if s=='main' and l=='INVTYPE_2HWEAPON' then d.off=nil end
 ClearCursor();changed()
end
local function build()
 panel=CreateFrame('Frame','ABREquipmentPanel',UIParent,'BackdropTemplate');panel:SetSize(350,255);panel:SetPoint('CENTER');panel:SetFrameStrata('DIALOG');panel:SetClampedToScreen(true);panel:EnableMouse(true);panel:SetMovable(true);panel:RegisterForDrag('LeftButton');panel:SetScript('OnDragStart',panel.StartMoving);panel:SetScript('OnDragStop',panel.StopMovingOrSizing)
 panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});panel:SetBackdropColor(.10,.11,.14,.98);panel:SetBackdropBorderColor(.35,.36,.42,1)
 local title=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('TOPLEFT',14,-14);title:SetText('ABR | Equipment')
 local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton');close:SetPoint('TOPRIGHT');close:SetScript('OnClick',function() panel:Hide() end)
 rows={}
 for i,key in ipairs(keys) do
  local k=key;local r={};rows[k]=r;local x= i==1 and 20 or 184
  local name=CreateFrame('EditBox',nil,panel,'InputBoxTemplate');name:SetSize(142,24);name:SetPoint('TOPLEFT',x+4,-43);name:SetAutoFocus(false);name:SetMaxLetters(20);name:SetText(db()[k].name);r.name=name
  local function save(self) local d=db()[k];if not A.combat() then local n=self:GetText():match('^%s*(.-)%s*$');if n~='' then d.name=n end end;self:SetText(d.name) end
  name:SetScript('OnEditFocusLost',save);name:SetScript('OnEnterPressed',function(self) self:ClearFocus() end);name:SetScript('OnEscapePressed',function(self) self:SetText(db()[k].name);self:ClearFocus() end)
  local bind=panel:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');bind:SetPoint('TOPLEFT',x,-73);bind:SetText(i==1 and 'Shift + Wheel Down' or 'Shift + Wheel Up')
  for j,slot in ipairs({'main','off'}) do
   local s=slot;local b=CreateFrame('Button',nil,panel);r[s]=b;b:SetSize(52,52);b:SetPoint('TOPLEFT',x+(j-1)*72,-97);b:RegisterForClicks('LeftButtonUp','RightButtonUp');b:RegisterForDrag('LeftButton');b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetAllPoints();b:SetNormalTexture('Interface\\Buttons\\UI-Quickslot2');b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
   b.caption=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');b.caption:SetPoint('TOP',b,'BOTTOM',0,-5)
   b:SetScript('OnReceiveDrag',function() drop(k,s) end);b:SetScript('OnClick',function(_,button) if A.combat() then return end;if button=='RightButton' then if not GetCursorInfo() then db()[k][s]=nil;changed() end else drop(k,s) end end)
   b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT');local id=db()[k][s];if id then GameTooltip:SetHyperlink('item:'..id) else GameTooltip:SetText(s=='main' and 'Main hand' or 'Off hand') end;GameTooltip:AddLine('Drop an item to assign. Right-click to clear.',.7,.7,.7,true);GameTooltip:Show() end);b:SetScript('OnLeave',function() GameTooltip:Hide() end)
  end
 end
 local hint=panel:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');hint:SetPoint('TOPLEFT',15,-180);hint:SetWidth(320);hint:SetJustifyH('LEFT');hint:SetText('Drag weapons from bags or character slots. Right-click to clear. Rename above. Empty slots are not equipped or removed. Two-handed weapons clear the off-hand assignment.')
 tinsert(UISpecialFrames,'ABREquipmentPanel');panel:Hide()
end
function A.equipmentPanel()
 if A.combat() then A.say('Leave combat to edit equipment.');return end
 if not panel then build() end
 if panel:IsShown() then panel:Hide() else refresh();panel:Show() end
end
local ev=CreateFrame('Frame');ev:RegisterEvent('PLAYER_REGEN_DISABLED');ev:RegisterEvent('PLAYER_REGEN_ENABLED');ev:SetScript('OnEvent',function(_,event) if event=='PLAYER_REGEN_DISABLED' then if panel then panel:Hide() end else if A.refreshEquipmentBindings then A.refreshEquipmentBindings() end end end)
