-- Murphy's Munchies: four smart consumable buttons on the end of the campfire belt.
--   Health potion and mana potion, directly left of Munchies and Sippies.
--   Munchies: food (health)    Sippies: drinks (mana)
-- The addon only decides which item each secure button holds. Nothing is ever
-- consumed without a physical click on the button.
local A=ABR
local SIZE,GAP=36,4
local FOOD,DRINK,HP,MP=1,2,3,4
local buttons,info,pending={},{},{}
local belt,leftward
local scrolls,elixirs -- roll-out buttons from Flyouts.lua, left of the potions
local level,queued,deferred
local retries=0
local fighting=false -- food and drink cannot be used in combat
local kinds={
 [FOOD]={name='Munchies',frame='ABRMunchies',empty='Interface\\Icons\\INV_Misc_Food_15',none='No food you can use in your bags.'},
 [DRINK]={name='Sippies',frame='ABRSippies',empty='Interface\\Icons\\INV_Drink_07',none='No drinks you can use in your bags.'},
 [HP]={name='Health potion',frame='ABRHealthPotion',empty='Interface\\Icons\\INV_Potion_49',none='No health potions you can use in your bags.'},
 [MP]={name='Mana potion',frame='ABRManaPotion',empty='Interface\\Icons\\INV_Potion_70',none='No mana potions you can use in your bags.'},
}
-- Order in which items are offered. Lower comes first.
local ORDINARY,REAGENT,BUFF=0,1,2
local notes={
 [REAGENT]='Only a crafting ingredient or unidentified item is left.',
 [BUFF]='Buff food: no ordinary supplies left.',
}

local function public(v) return not (issecretvalue and issecretvalue(v)) end
local function num(v) return public(v) and type(v)=='number' end
local function str(v) return public(v) and type(v)=='string' and v~='' end
local function call(f,...) if type(f)~='function' then return end local ok,a,b,c=pcall(f,...);if ok then return a,b,c end end
local function has(text,word) return str(word) and text:find(word:lower(),1,true)~=nil end

-- Everything on the tooltip's "Use:" lines, lower case, and whether it is conjured.
-- The client's own wording is used, so new Forever items need no item list.
local function readTooltip(bag,slot,id)
 local T=C_TooltipInfo
 if not T then return end
 local data=call(T.GetBagItem,bag,slot)
 if not public(data) or type(data)~='table' then data=call(T.GetItemByID,id) end
 if not public(data) or type(data)~='table' or not public(data.lines) or type(data.lines)~='table' then return end
 local prefix=(str(ITEM_SPELL_TRIGGER_ONUSE) and ITEM_SPELL_TRIGGER_ONUSE or 'Use:'):lower()
 local use,conjured={},false
 for _,line in ipairs(data.lines) do
  local text=public(line) and type(line)=='table' and line.leftText
  if str(text) then
   if text==ITEM_CONJURED or text=='Conjured Item' then conjured=true end
   text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):lower()
   if text:find(prefix,1,true)==1 then use[#use+1]=text end
  end
 end
 return #use>0 and table.concat(use,' ') or nil,conjured
end
-- Largest plain number in the text: the amount restored. Seconds are always
-- smaller on these items. Percentages cannot be compared, so they give nil.
local function amount(text)
 if text:find('%%') then return end
 text=text:gsub('(%d)[,.](%d%d%d)%f[%D]','%1%2')
 local best
 for n in text:gmatch('%d+%.?%d*') do n=tonumber(n);if n and (not best or n>best) then best=n end end
 return best
end
local function reject(id) info[id]=false;pending[id]=nil;return false end
local function spellName(id) local name=call(C_Spell and C_Spell.GetSpellName or GetSpellInfo,id);return str(name) and name or nil end

-- Returns a description of the item, false if it is not food, drink or a potion, or nil if
-- the client has not loaded it yet.
local function identify(bag,slot,id)
 if info[id]~=nil then return info[id] end
 local I=C_Item or {}
 local instant={pcall(I.GetItemInfoInstant or GetItemInfoInstant,id)}
 local class=instant[1] and instant[7]
 if num(class) and class~=0 then return reject(id) end -- consumables only
 local r={pcall(I.GetItemInfo or GetItemInfo,id)}
 -- r[1] is pcall's status, so each documented position is one higher here.
 if not r[1] or not str(r[2]) then
  pending[id]=true;call(I.RequestLoadItemDataByID,id);return nil
 end
 local minLevel,subclass=r[6],r[14]
 if not num(minLevel) then pending[id]=true;return nil end
 if num(r[13]) and r[13]~=0 then return reject(id) end
 local spell,spellID=call(I.GetItemSpell or GetItemSpell,id)
 local text,conjured=readTooltip(bag,slot,id)
 if not text then
  -- Nothing to use, or the description is still loading.
  if not str(spell) then
   if retries>=8 then return reject(id) end
   pending[id]=true;return nil
  end
  if retries<8 then pending[id]=true;if num(spellID) and C_Spell then call(C_Spell.RequestLoadSpellData,spellID) end;return nil end
 end
 pending[id]=nil
 -- Spells 433 and 430 are the basic Food and Drink spells, which gives their names
 -- in the player's language.
 local isFood=str(spell) and (spell=='Food' or spell==spellName(433))
 local isDrink=str(spell) and (spell=='Drink' or spell==spellName(430))
 local meal=isFood or isDrink or subclass==5
 local food,drink,rank,power=isFood,isDrink,REAGENT,nil
 local hp,mp=false,false
 if text then
  if text:find('must remain seated',1,true) then meal=true end
  -- The Well Fed sentence can mention mana or health, so judge the part before it.
  local base=text:match('^(.-)if you spend') or text
  local health=has(base,HEALTH) or base:find('health',1,true)
  local mana=has(base,MANA) or base:find('mana',1,true)
  if health or mana then food,drink=health and true,mana and true
  elseif text:find('restores',1,true) or not (isFood or isDrink) then food,drink=false,false end
  if text:find('alcohol',1,true) or text:find('drunk',1,true) then meal=false end
  local buff=text:find('well fed',1,true) or text:find('if you spend',1,true) or has(text,spellName(19705))
  for i=1,5 do buff=buff or has(text,_G['SPELL_STAT'..i..'_NAME']) end
  rank=buff and BUFF or r[18]==true and REAGENT or ORDINARY
  power=amount(base)
  -- Potions: restore health or mana at once, usable while standing and fighting.
  local kind=not num(subclass) or subclass==0 or subclass==1 or subclass==8
  if kind and not meal and (health or mana) and text:find('restores',1,true) and not text:find('must remain seated',1,true)
   and not text:find('over %d+%.?%d* sec') and not text:find('at the cost',1,true) and not text:find('alcohol',1,true) then
   hp,mp=health and true or false,mana and true or false
   food,drink,rank=false,false,ORDINARY -- weaker potions are often ingredients too; still potions first
  end
 end
 if not (hp or mp) and (not meal or not (food or drink)) then return reject(id) end
 local item={id=id,name=r[2],icon=r[11],level=minLevel,food=food and true or false,drink=drink and true or false,hp=hp,mp=mp,
  rank=rank,power=power or minLevel*50,conjured=conjured and true or false}
 if text then info[id]=item end -- without a description, look again next time
 return item
end

local function eachBagItem(fn)
 local C=C_Container
 if not C or not C.GetContainerNumSlots then return end
 for bag=0,(num(NUM_BAG_SLOTS) and NUM_BAG_SLOTS or 4) do
  local slots=call(C.GetContainerNumSlots,bag)
  for slot=1,num(slots) and slots or 0 do
   local item=call(C.GetContainerItemInfo,bag,slot)
   if public(item) and type(item)=='table' and num(item.itemID) then fn(bag,slot,item.itemID,num(item.stackCount) and item.stackCount or 1,item) end
  end
 end
end
-- Ordinary supplies first, then the strongest, then conjured (it vanishes when you
-- log out), then the smallest stack so partial stacks get used up.
local function better(a,b)
 if a.item.rank~=b.item.rank then return a.item.rank<b.item.rank end
 if a.item.power~=b.item.power then return a.item.power>b.item.power end
 if a.item.conjured~=b.item.conjured then return a.item.conjured end
 if a.count~=b.count then return a.count<b.count end
 return a.item.id<b.item.id
end
local function scan()
 local found,list={},{}
 eachBagItem(function(bag,slot,id,count,raw)
  local entry=found[id]
  if entry then entry.count=entry.count+count;return end
  local item=identify(bag,slot,id)
  if item then
   entry={item=item,count=count,bag=bag,slot=slot,icon=num(raw.iconFileID) and raw.iconFileID or item.icon}
   found[id]=entry;list[#list+1]=entry
  end
 end)
 table.sort(list,better)
 return list
end
local function playerLevel()
 local now=call(UnitLevel,'player')
 if num(now) and now>(level or 0) then level=now end
 return level or 1
end
local function pick(list,kind)
 local mine=playerLevel()
 for _,e in ipairs(list) do
  if e.item.level<=mine and ((kind==FOOD and e.item.food) or (kind==DRINK and e.item.drink) or (kind==HP and e.item.hp) or (kind==MP and e.item.mp)) then return e end
 end
end

local function cooldown(b)
 local start,duration
 if b.entry then start,duration=call(C_Container and C_Container.GetItemCooldown or GetItemCooldown,b.entry.item.id) end
 if num(start) and num(duration) and duration>0 then pcall(b.cd.SetCooldown,b.cd,start,duration) else pcall(b.cd.SetCooldown,b.cd,0,0) end
end
local function draw(b)
 local e=b.entry
 local ready=e and e.count>0
 -- Food and drink go dark in combat; potions stay usable.
 local dark=(b.kind==FOOD or b.kind==DRINK) and (fighting or InCombatLockdown())
 b.icon:SetTexture(e and e.icon or kinds[b.kind].empty)
 b.icon:SetDesaturated(not ready or dark);b.icon:SetAlpha(ready and not dark and 1 or .4)
 b.count:SetText(ready and tostring(e.count) or '')
 cooldown(b)
 if GameTooltip:IsOwned(b) then b:GetScript('OnEnter')(b) end
end
-- Protected attributes: only ever called outside combat.
local function assign(b,e)
 b.entry=e
 b:SetAttribute('type',e and 'item' or nil)
 b:SetAttribute('item',e and 'item:'..e.item.id or nil)
 draw(b)
end
local function recount()
 local counts={}
 eachBagItem(function(_,_,id,count) counts[id]=(counts[id] or 0)+count end)
 for _,b in ipairs(buttons) do if b.entry then b.entry.count=counts[b.entry.item.id] or 0;draw(b) end end
end
local function update()
 if #buttons==0 then return end
 -- In combat the buttons keep their item, so only the count shown can change.
 if InCombatLockdown() then deferred=true;recount();return end
 deferred=nil
 local list=scan()
 for _,b in ipairs(buttons) do assign(b,pick(list,b.kind)) end
 if next(pending) and retries<8 then
  retries=retries+1
  C_Timer.After(1,function() A.refreshMunchies() end)
 end
end
-- Bag events arrive in bursts; handle each burst once.
function A.refreshMunchies()
 if queued then return end
 queued=true
 C_Timer.After(.1,function()
  queued=nil
  local ok,err=pcall(update)
  if not ok and not A.munchiesReported then A.munchiesReported=true;A.say('Munchies: '..tostring(err)) end
 end)
end

-- Outer end of the belt, so the six camping slots keep their exact positions.
function A.layoutMunchies(left)
 leftward=left and true or false
 local food,drink,hp,mp=buttons[FOOD],buttons[DRINK],buttons[HP],buttons[MP]
 if not food or not drink or not hp or not mp or InCombatLockdown() then return end
 for _,b in ipairs(buttons) do b:ClearAllPoints() end
 if scrolls then scrolls:ClearAllPoints() end;if elixirs then elixirs:ClearAllPoints() end
 -- Left to right: Scrolls, Elixirs, health potion, mana potion, Munchies, Sippies, on either side of the fire.
 if leftward then
  drink:SetPoint('RIGHT',belt,'LEFT',-GAP,0);food:SetPoint('RIGHT',drink,'LEFT',-GAP,0);mp:SetPoint('RIGHT',food,'LEFT',-GAP,0);hp:SetPoint('RIGHT',mp,'LEFT',-GAP,0)
  if elixirs then elixirs:SetPoint('RIGHT',hp,'LEFT',-GAP,0) end
  if scrolls then scrolls:SetPoint('RIGHT',elixirs or hp,'LEFT',-GAP,0) end
 else
  local first=belt
  if scrolls then scrolls:SetPoint('LEFT',belt,'RIGHT',GAP,0);first=scrolls end
  if elixirs then elixirs:SetPoint('LEFT',first,'RIGHT',GAP,0);first=elixirs end
  hp:SetPoint('LEFT',first,'RIGHT',GAP,0);mp:SetPoint('LEFT',hp,'RIGHT',GAP,0);food:SetPoint('LEFT',mp,'RIGHT',GAP,0);drink:SetPoint('LEFT',food,'RIGHT',GAP,0)
 end
end
local function tooltip(b)
 GameTooltip:SetOwner(b,'ANCHOR_TOP')
 local e=b.entry
 if not e then GameTooltip:SetText(kinds[b.kind].name);GameTooltip:AddLine(kinds[b.kind].none,1,1,1,true);GameTooltip:Show();return end
 local at=call(C_Container and C_Container.GetContainerItemInfo,e.bag,e.slot)
 local here=public(at) and type(at)=='table' and num(at.itemID) and at.itemID==e.item.id
 if not here or not pcall(GameTooltip.SetBagItem,GameTooltip,e.bag,e.slot) then pcall(GameTooltip.SetHyperlink,GameTooltip,'item:'..e.item.id) end
 if notes[e.item.rank] then GameTooltip:AddLine(notes[e.item.rank],1,.82,0,true) end
 GameTooltip:Show()
end
-- Called by Camp.lua with its belt and its own button styling.
function A.buildMunchies(parent,style,left)
 if #buttons>0 then return end
 belt=parent
 for kind=FOOD,MP do
  local b=CreateFrame('Button',kinds[kind].frame,belt,'SecureActionButtonTemplate')
  style(b,kinds[kind].empty);b:SetSize(SIZE,SIZE);b.kind=kind
  -- Both phases, as on the camping slots: the client acts on exactly one of them.
  b:RegisterForClicks('AnyDown','AnyUp')
  b:SetAttribute('type2','none');b:SetAttribute('shift-type1','none');b:SetAttribute('ctrl-type1','none')
  b.cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');b.cd:SetAllPoints(b.icon);b.cd:EnableMouse(false);b.cd.noCooldownCount=true;if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
  b.count=b:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall');b.count:SetPoint('BOTTOMRIGHT',-3,3)
  b:SetScript('OnEnter',tooltip);b:SetScript('OnLeave',function() GameTooltip:Hide() end)
  buttons[kind]=b;draw(b)
 end
 if A.buildFlyouts then local ok,a,b=pcall(A.buildFlyouts,belt,style);if ok then scrolls,elixirs=a,b else A.say('Scrolls/Elixirs: '..tostring(a)) end end
 A.layoutMunchies(left);A.refreshMunchies()
end

local ev=CreateFrame('Frame')
for _,name in ipairs({'PLAYER_ENTERING_WORLD','BAG_UPDATE_DELAYED','BAG_UPDATE_COOLDOWN','PLAYER_LEVEL_UP','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','GET_ITEM_INFO_RECEIVED','ITEM_DATA_LOAD_RESULT'}) do pcall(ev.RegisterEvent,ev,name) end
ev:SetScript('OnEvent',function(_,event,arg)
 if event=='GET_ITEM_INFO_RECEIVED' or event=='ITEM_DATA_LOAD_RESULT' then
  if not num(arg) or not pending[arg] then return end -- other addons' items
 elseif event=='BAG_UPDATE_COOLDOWN' then for _,b in ipairs(buttons) do cooldown(b) end;return
 elseif event=='PLAYER_REGEN_DISABLED' then fighting=true;for _,b in ipairs(buttons) do draw(b) end;return
 elseif event=='PLAYER_REGEN_ENABLED' then fighting=false;for _,b in ipairs(buttons) do draw(b) end;if not deferred then return end
 elseif event=='PLAYER_LEVEL_UP' then if num(arg) then level=math.max(level or 0,arg) end -- UnitLevel can lag behind
 else retries=0 end
 A.refreshMunchies()
end)

-- Read-only report for testing item detection.
SLASH_ABRMUNCHIES1='/abrmunchies'
SlashCmdList.ABRMUNCHIES=function()
 if InCombatLockdown() then A.say('Munchies: leave combat first.');return end
 local list=scan();local mine=playerLevel()
 A.say('Munchies: level '..mine..', '..#list..' food, drink or potion types in bags.')
 for _,e in ipairs(list) do
  local i=e.item
  local use=(i.hp and i.mp and 'health+mana potion') or (i.hp and 'health potion') or (i.mp and 'mana potion') or i.food and i.drink and 'food+drink' or i.food and 'food' or 'drink'
  local chosen=false;for _,b in ipairs(buttons) do if b.entry and b.entry.item.id==i.id then chosen=true end end
  A.say(('%s%s x%d: %s, %s, restores %s, level %d%s%s'):format(chosen and '> ' or '',i.name,e.count,use,i.rank==ORDINARY and 'ordinary' or i.rank==BUFF and 'buff' or 'ingredient/unknown',tostring(i.power),i.level,i.conjured and ', conjured' or '',i.level>mine and ' (too high)' or ''))
 end
 local waiting=0;for _ in pairs(pending) do waiting=waiting+1 end
 if waiting>0 then A.say('Munchies: '..waiting..' item(s) still loading.') end
end
