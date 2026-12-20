-- Murphy's Campsite: independent secure spell belt.
local A=ABR
local root,belt,panel,db
local slots={}
local function combat() return InCombatLockdown() end
local function guard() if combat() then A.say('Campsite: leave combat first.');return false end return true end
local function refresh(b)
 local s=db.slots[b.index]
 local item=s and s.kind=='item'
 b:SetAttribute('type',s and (item and 'item' or 'spell') or nil)
 b:SetAttribute('spell',s and not item and s.name or nil)
 b:SetAttribute('item',item and ('item:'..s.id) or nil)
 b:SetAttribute('type2','none')
 b:SetAttribute('shift-type1','none')
 b:SetAttribute('ctrl-type1','none')
 b.icon:SetTexture(s and s.icon or 'Interface\\Buttons\\UI-EmptySlot')
end
local function cooldown(b)
 local s=db.slots[b.index];local start,duration,enabled
 if s then
  if s.kind=='item' then
   local fn=C_Container and C_Container.GetItemCooldown or GetItemCooldown
   if fn then start,duration,enabled=fn(s.id) end
  elseif C_Spell and C_Spell.GetSpellCooldown then local ok,v=pcall(C_Spell.GetSpellCooldown,s.id or s.name);if ok and type(v)=='table' then start,duration,enabled=v.startTime,v.duration,v.isEnabled end
  elseif GetSpellCooldown then start,duration,enabled=GetSpellCooldown(s.name) end
 end
 if b.count then local n=0;if s and s.kind=='item' then local fn=C_Item and C_Item.GetItemCount or GetItemCount;if fn then n=fn(s.id) or 0 end end;b.count:SetText(s and s.kind=='item' and tostring(n) or '') end
 if start and duration and enabled~=false and enabled~=0 then pcall(b.cd.SetCooldown,b.cd,start,duration) else b.cd:SetCooldown(0,0) end
end
local function assign(b)
 if not guard() then return end
 local kind,index,book,id=GetCursorInfo()
 if kind=='item' then
  local itemID=tonumber(index) or tonumber(tostring(book):match('item:(%d+)'))
  if not itemID then A.say('Campsite: unable to resolve item.');return end
  local fn=C_Item and C_Item.GetItemIconByID or GetItemIcon
  local icon=fn and fn(itemID)
  db.slots[b.index]={kind='item',id=itemID,icon=icon,name=type(book)=='string' and book or tostring(itemID)}
  refresh(b);ClearCursor();cooldown(b);return
 end
 if kind~='spell' then return end
 local name,icon
 if type(id)=='number' and C_Spell and C_Spell.GetSpellInfo then local v=C_Spell.GetSpellInfo(id);if v then name,icon=v.name,v.iconID end end
 if not name and GetSpellBookItemName then name=GetSpellBookItemName(index,book);if GetSpellBookItemTexture then icon=GetSpellBookItemTexture(index,book) end end
 if not name and type(id)=='number' and GetSpellInfo then local n,_,t=GetSpellInfo(id);name,icon=n,t end
 if not name then A.say('Campsite: unable to resolve dragged spell.');return end
 db.slots[b.index]={name=name,icon=icon,id=type(id)=='number' and id or nil};refresh(b);ClearCursor();cooldown(b)
end
local function style(b,texture)
 b:SetSize(36,36);b:SetNormalTexture('Interface\\Buttons\\UI-Quickslot2');b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
 b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetPoint('TOPLEFT',4,-4);b.icon:SetPoint('BOTTOMRIGHT',-4,4);b.icon:SetTexture(texture)
end
local function layout()
 belt:ClearAllPoints();if db.left then belt:SetPoint('RIGHT',root,'LEFT',-4,0) else belt:SetPoint('LEFT',root,'RIGHT',4,0) end
 if A.layoutMunchies then A.layoutMunchies(db.left) end
end
local function toggle() if guard() then db.open=not belt:IsShown();belt:SetShown(db.open) end end
local function build()
 ABRPagingDB=ABRPagingDB or {};ABRPagingDB.camp=ABRPagingDB.camp or {slots={}};db=ABRPagingDB.camp;db.slots=db.slots or {}
 root=CreateFrame('Button','ABRCampfire',UIParent);style(root,'Interface\\Icons\\Spell_Fire_Fire');root:SetMovable(true);root:SetClampedToScreen(true);root:SetFrameStrata('MEDIUM');root:RegisterForDrag('LeftButton');root:RegisterForClicks('LeftButtonUp','RightButtonUp')
 root:SetPoint('CENTER',UIParent,db.x and 'BOTTOMLEFT' or 'CENTER',db.x or 0,db.y or -180)
 root:SetScript('OnDragStart',function(self) if guard() and IsControlKeyDown() then self.moving=true;self:StartMoving() end end)
 root:SetScript('OnDragStop',function(self) if not self.moving then return end;self.moving=nil;self:StopMovingOrSizing();local x,y=self:GetCenter();if x then db.x,db.y=x,y end end)
 root:SetScript('OnClick',function(_,button) if button=='RightButton' then A.campCommand('camp') else toggle() end end)
 root:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP');GameTooltip:SetText("Murphy's Campsite");GameTooltip:AddLine('Click: utility belt | Right-click: settings',1,1,1);GameTooltip:AddLine('Ctrl + drag to move',1,1,1);GameTooltip:Show() end);root:SetScript('OnLeave',function() GameTooltip:Hide() end)
 belt=CreateFrame('Frame',nil,root);belt:SetSize(236,36);layout()
 for i=1,6 do
  local b=CreateFrame('Button','ABRCampSpell'..i,belt,'SecureActionButtonTemplate');b.index=i;style(b);b:SetPoint('LEFT',belt,'LEFT',(i-1)*40,0);b:RegisterForClicks('AnyDown','AnyUp');b:RegisterForDrag('LeftButton');b:SetScript('OnReceiveDrag',assign)
  b:SetScript('OnDragStart',function(self)
   if not IsShiftKeyDown() or not guard() or GetCursorInfo() then return end
   local s=db.slots[self.index];if not s then return end
   local fn,arg
   if s.kind=='item' then fn=C_Item and C_Item.PickupItem or PickupItem;arg=s.id else fn=C_Spell and C_Spell.PickupSpell or PickupSpell;arg=s.id or s.name end
   if not fn then return end
   local ok=pcall(fn,arg);if ok and GetCursorInfo() then db.slots[self.index]=nil;refresh(self);cooldown(self) end
  end)
  b:SetScript('PreClick',function(self,button,down)
   if combat() then return end
   local kind=GetCursorInfo()
   if kind=='spell' or kind=='item' then assign(self);self:SetAttribute('type',nil);self.suppress=true;self.skipRelease=down
   elseif self.skipRelease and not down then self.skipRelease=nil;self:SetAttribute('type',nil);self.suppress=true
   elseif IsShiftKeyDown() then self:SetAttribute('type',nil);self.suppress=true end
  end)
  b:SetScript('PostClick',function(self) if self.suppress and not combat() then self.suppress=nil;refresh(self) end end)
  b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP');local s=db.slots[self.index];if s and s.kind=='item' then GameTooltip:SetHyperlink('item:'..s.id) elseif s and s.id and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(s.id) else GameTooltip:SetText(s and s.name or 'Drag an item or spell here') end;GameTooltip:Show() end);b:SetScript('OnLeave',function() GameTooltip:Hide() end)
  b.cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');b.cd:SetAllPoints(b.icon);b.cd:EnableMouse(false);b.cd.noCooldownCount=true;if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end;b.count=b:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall');b.count:SetPoint('BOTTOMRIGHT',-3,3);slots[i]=b;refresh(b);cooldown(b)
 end
 if A.buildMunchies then local ok,err=pcall(A.buildMunchies,belt,style,db.left);if not ok then A.say('Munchies: '..tostring(err)) end end
 belt:SetShown(db.open==true);root:SetShown(db.hidden~=true)
end
function A.campCommand(msg)
 if not root or not guard() then return end
 if msg=='camp toggle' then toggle();return end
 if not panel then
  panel=CreateFrame('Frame','ABRCampSettings',UIParent,'BackdropTemplate');panel:SetSize(260,300);panel:SetPoint('CENTER');panel:SetFrameStrata('DIALOG');panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});panel:SetBackdropColor(.12,.09,.06,.98);panel:SetBackdropBorderColor(.65,.45,.22,1)
  local title=panel:CreateFontString(nil,'OVERLAY','GameFontNormalLarge');title:SetPoint('TOP',0,-12);title:SetText("Murphy's Campsite")
  local function button(label,y,fn) local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate');b:SetSize(220,24);b:SetPoint('TOP',0,y);b:SetText(label);b:SetScript('OnClick',function() if guard() then fn() end end) end
  button('Show / hide campfire',-42,function() db.hidden=root:IsShown();root:SetShown(not db.hidden) end)
  button('Expand / collapse belt',-72,toggle)
  button('Switch expansion direction',-132,function() db.left=not db.left;layout() end)
  button('Reset position',-162,function() db.x,db.y=nil,nil;root:ClearAllPoints();root:SetPoint('CENTER',UIParent,'CENTER',0,-180) end)
  button('Clear all utility slots',-192,function() db.slots={};for _,b in ipairs(slots) do refresh(b);cooldown(b) end end)
  button('Close',-252,function() panel:Hide() end)
  local hint=panel:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');hint:SetPoint('TOP',0,-224);hint:SetText('Ctrl-drag campfire; Shift-drag slots.');panel:Hide()
 end
 panel:SetShown(not panel:IsShown())
end
local ev=CreateFrame('Frame');ev:RegisterEvent('PLAYER_LOGIN');ev:RegisterEvent('SPELL_UPDATE_COOLDOWN');ev:RegisterEvent('BAG_UPDATE');ev:RegisterEvent('BAG_UPDATE_COOLDOWN');ev:RegisterEvent('PLAYER_REGEN_ENABLED');ev:SetScript('OnEvent',function(_,event) if event=='PLAYER_LOGIN' then local ok,err=pcall(build);if not ok then A.say('Campsite: '..tostring(err)) end else for _,b in ipairs(slots) do cooldown(b) end end end)
