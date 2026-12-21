-- Murphy's roll-outs: Scrolls and Elixirs buttons on the campfire belt, left of the potions
-- (left to right: Scrolls, Elixirs, health potion, mana potion, Munchies, Sippies). Clicking one
-- rolls out a column of buttons upward, one per kind of that item in your bags. Clicking an
-- item uses it and rolls the column back in. Opening and closing work in combat (secure
-- handler); the lists themselves are rebuilt only out of combat. Nothing is used without a click.
local A=ABR
local SIZE,GAP,MAX=36,4,12
local function public(v) return not (issecretvalue and issecretvalue(v)) end
local function num(v) return public(v) and type(v)=='number' end
local function str(v) return public(v) and type(v)=='string' and v~='' end
local function call(f,...) if type(f)~='function' then return end local ok,a,b,c=pcall(f,...);if ok then return a,b,c end end
-- Consumables (item class 0) by subclass: Elixir 2, Scroll 4. The name is the backup check.
local KINDS={
 {title='Scrolls',frame='ABRScrolls',slot='ABRScrollSlot',empty='Interface\\Icons\\INV_Scroll_03',sub=4,word=str(ITEM_SUBCLASS_SCROLL) and ITEM_SUBCLASS_SCROLL or 'Scroll',prefix='Scroll of ',noun='scroll'},
 {title='Elixirs',frame='ABRElixirs',slot='ABRElixirSlot',empty='Interface\\Icons\\INV_Potion_45',sub=2,word=str(ITEM_SUBCLASS_ELIXIR) and ITEM_SUBCLASS_ELIXIR or 'Elixir',prefix='Elixir of ',noun='elixir'},
}
local known={}
local function kindOf(id)
 if known[id]~=nil then return known[id] end
 local I=C_Item or {}
 local r={pcall(I.GetItemInfoInstant or GetItemInfoInstant,id)}
 if not r[1] then return end
 local subType,class,sub=r[4],r[7],r[8]
 if not num(class) then return end
 local name=call(I.GetItemNameByID,id)
 local found=false
 if class==0 then
  for _,K in ipairs(KINDS) do
   if (num(sub) and sub==K.sub) or (str(subType) and subType==K.word) or (str(name) and name:find('^'..K.prefix)) then found=K;break end
  end
 end
 known[id]=found
 return found
end
local function scan()
 local lists={};for _,K in ipairs(KINDS) do lists[K]={} end
 local found={}
 local C=C_Container
 if not C or not C.GetContainerNumSlots then return lists end
 for bag=0,(num(NUM_BAG_SLOTS) and NUM_BAG_SLOTS or 4) do
  for slot=1,(call(C.GetContainerNumSlots,bag) or 0) do
   local it=call(C.GetContainerItemInfo,bag,slot)
   if public(it) and type(it)=='table' and num(it.itemID) then
    local K=kindOf(it.itemID)
    if K then
     local n=num(it.stackCount) and it.stackCount or 1
     local e=found[it.itemID]
     if e then e.count=e.count+n
     else
      e={id=it.itemID,count=n,icon=num(it.iconFileID) and it.iconFileID or K.empty,bag=bag,slot=slot,name=call((C_Item or {}).GetItemNameByID,it.itemID) or ''}
      found[it.itemID]=e;local l=lists[K];l[#l+1]=e
     end
    end
   end
  end
 end
 for _,l in pairs(lists) do table.sort(l,function(a,b) if a.name~=b.name then return a.name<b.name end return a.id<b.id end) end
 return lists
end
local function cooldown(b)
 local start,dur
 if b.entry then start,dur=call(C_Container and C_Container.GetItemCooldown or GetItemCooldown,b.entry.id) end
 if num(start) and num(dur) and dur>0 then pcall(b.cd.SetCooldown,b.cd,start,dur) else pcall(b.cd.SetCooldown,b.cd,0,0) end
end
local built,queued,deferred
local function update()
 if not built then return end
 local lists=scan()
 if InCombatLockdown() then
  deferred=true -- only the numbers can change in combat
  for _,K in ipairs(KINDS) do
   local counts={};for _,e in ipairs(lists[K]) do counts[e.id]=e.count end
   for _,b in ipairs(K.slots) do if b.entry then local c=counts[b.entry.id] or 0;b.count:SetText(c>1 and c or '');b.icon:SetDesaturated(c==0) end end
  end
  return
 end
 deferred=nil
 for _,K in ipairs(KINDS) do
  local list=lists[K]
  for i,b in ipairs(K.slots) do
   local e=list[i];b.entry=e
   b:SetAttribute('type',e and 'item' or nil);b:SetAttribute('item',e and 'item:'..e.id or nil)
   if e then b.icon:SetTexture(e.icon);b.icon:SetDesaturated(false);b.count:SetText(e.count>1 and e.count or '');cooldown(b);b:Show() else b:Hide() end
  end
  local n=#list;K.count=n
  K.main.icon:SetTexture(n>0 and list[1].icon or K.empty)
  K.main.icon:SetDesaturated(n==0);K.main.icon:SetAlpha(n>0 and 1 or .4)
  K.main.count:SetText(n>0 and tostring(n) or '')
 end
end
function A.refreshFlyouts()
 if queued then return end
 queued=true
 C_Timer.After(.1,function() queued=nil;local ok,err=pcall(update);if not ok and not A.flyoutsReported then A.flyoutsReported=true;A.say('Scrolls/Elixirs: '..tostring(err)) end end)
end
local function tip(self)
 GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
 local K=self.kind
 if K then
  local n=K.count or 0
  GameTooltip:SetText(K.title)
  GameTooltip:AddLine(n>0 and ('Click to show your '..n..' kind'..(n==1 and '' or 's')..' of '..K.noun..'.') or ('No '..K.noun..'s in your bags.'),1,1,1,true)
 elseif self.entry then
  if not pcall(GameTooltip.SetBagItem,GameTooltip,self.entry.bag,self.entry.slot) then pcall(GameTooltip.SetHyperlink,GameTooltip,'item:'..self.entry.id) end
 end
 GameTooltip:Show()
end
-- Called by Munchies with the belt and the camping button style. Returns the two buttons,
-- Scrolls first, for the belt layout.
function A.buildFlyouts(belt,style)
 if built then return KINDS[1].main,KINDS[2].main end
 for _,K in ipairs(KINDS) do
  local m=CreateFrame('Button',K.frame,belt,'SecureHandlerClickTemplate');K.main=m;m.kind=K
  style(m,K.empty);m:SetSize(SIZE,SIZE);m:RegisterForClicks('AnyUp')
  m.count=m:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall');m.count:SetPoint('BOTTOMRIGHT',-3,3)
  m:SetScript('OnEnter',tip);m:SetScript('OnLeave',function() GameTooltip:Hide() end)
  local f=CreateFrame('Frame',K.frame..'Flyout',m,'SecureFrameTemplate')
  f:SetPoint('BOTTOM',m,'TOP',0,GAP);f:SetSize(SIZE,SIZE);f:Hide()
  m:SetFrameRef('flyout',f)
  m:SetAttribute('_onclick',[=[
   local f=self:GetFrameRef('flyout')
   if f:IsShown() then f:Hide() else f:Show() end
  ]=])
  K.slots={}
  for i=1,MAX do
   local b=CreateFrame('Button',K.slot..i,f,'SecureActionButtonTemplate')
   style(b,K.empty);b:SetSize(SIZE,SIZE);b:SetPoint('BOTTOM',f,'BOTTOM',0,(i-1)*(SIZE+GAP))
   b:RegisterForClicks('AnyDown','AnyUp');b:SetAttribute('type2','none')
   b.cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');b.cd:SetAllPoints(b.icon);b.cd:EnableMouse(false);b.cd.noCooldownCount=true
   if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
   b.count=b:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall');b.count:SetPoint('BOTTOMRIGHT',-3,3)
   b:SetScript('OnEnter',tip);b:SetScript('OnLeave',function() GameTooltip:Hide() end)
   -- Roll the column back in after the release half, so the item is used first.
   m:WrapScript(b,'OnClick','return nil, true',[=[
    if not down then control:GetFrameRef('flyout'):Hide() end
   ]=])
   b:Hide();K.slots[i]=b
  end
 end
 built=true
 A.refreshFlyouts()
 return KINDS[1].main,KINDS[2].main
end
local ev=CreateFrame('Frame')
for _,e in ipairs({'BAG_UPDATE_DELAYED','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','BAG_UPDATE_COOLDOWN','GET_ITEM_INFO_RECEIVED'}) do pcall(ev.RegisterEvent,ev,e) end
ev:SetScript('OnEvent',function(_,event)
 if not built then return end
 if event=='BAG_UPDATE_COOLDOWN' then for _,K in ipairs(KINDS) do for _,b in ipairs(K.slots) do cooldown(b) end end;return end
 if event=='PLAYER_REGEN_ENABLED' and not deferred then return end
 A.refreshFlyouts()
end)
