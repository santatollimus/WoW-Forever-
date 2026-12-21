local themes = {
 {"Dark", {0.06,0.07,0.09}, {0.16,0.18,0.22}, {0.25,0.65,1}},
 {"Alliance", {0.03,0.08,0.19}, {0.10,0.20,0.36}, {1,0.78,0.25}},
 {"Horde", {0.18,0.035,0.035}, {0.32,0.09,0.09}, {1,0.48,0.27}},
 {"Fel", {0.04,0.12,0.06}, {0.12,0.24,0.13}, {0.55,1,0.18}},
 {"Arcane", {0.13,0.06,0.23}, {0.25,0.13,0.38}, {0.79,0.55,1}},
 {"Light", {0.76,0.77,0.80}, {0.26,0.29,0.34}, {0.12,0.35,0.7}},
 {"Forever", {0.15,0.12,0.09}, {0.30,0.24,0.16}, {0.83,0.66,0.35}},
}

local STAR_ON = 'Interface\\AddOns\\ForeverCraft\\star_on'
local STAR_OFF = 'Interface\\AddOns\\ForeverCraft\\star_off'
-- Recursive descent: no execution of user-provided Lua.
local function calculate(s)
 if #s > 256 then error('Too long') end
 s=s:gsub('%s',''); local i=1
 local function peek() return s:sub(i,i) end
 local expr,term,factor
 factor=function()
  local c=peek(); local v
  if c=='+' or c=='-' then i=i+1; v=factor(); if c=='-' then v=-v end; return v end
  if c=='(' then i=i+1; v=expr(); if peek()~=')' then error('Missing )') end; i=i+1
  else local n=s:sub(i):match('^%d+%.?%d*') or s:sub(i):match('^%.%d+'); if not n then error('Invalid number') end; i=i+#n; v=tonumber(n) end
  while peek()=='%' do v=v/100; i=i+1 end
  return v
 end
 term=function() local v=factor(); while peek()=='*' or peek()=='/' do local c=peek(); i=i+1; local n=factor(); if c=='*' then v=v*n else if n==0 then error('Division by zero') end; v=v/n end end; return v end
 expr=function() local v=term(); while peek()=='+' or peek()=='-' do local c=peek(); i=i+1; local n=term(); if c=='+' then v=v+n else v=v-n end end; return v end
 local v=expr(); if i<=#s or v~=v or math.abs(v)==math.huge then error('Invalid expression') end; return v
end
local f=CreateFrame('Frame','ForeverCraftFrame',UIParent,'BackdropTemplate')
f:SetSize(800,510); f:SetPoint('CENTER'); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag('LeftButton'); f:Hide()
f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1})
-- The window holds secure profession buttons, so the client forbids showing, hiding,
-- moving or resizing it in combat. Say so once and finish the request after the fight.
local afterCombat
local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function waitForCombat(action,text)
 if not inCombat() then return false end
 if action then afterCombat=action end
 print('ForeverCraft: '..(text or 'that will happen as soon as combat ends.'))
 return true
end
local heading=f:CreateFontString(nil,'OVERLAY','GameFontNormalLarge'); heading:SetPoint('TOPLEFT',14,-13); heading:SetText('ForeverCraft')
local close=CreateFrame('Button',nil,f,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT',-3,-3)
close:SetScript('OnClick',function() if not waitForCombat(function() f:Hide() end,'the window will close when combat ends.') then f:Hide() end end)
local display=CreateFrame('EditBox',nil,f,'InputBoxTemplate'); display:SetSize(250,34); display:SetPoint('TOPLEFT',450,-115); display:SetAutoFocus(false); display:SetMaxLetters(256); display:SetFontObject('ChatFontNormal'); display:SetText('0'); display:SetJustifyH('RIGHT')
local status=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); status:SetPoint('TOPLEFT',450,-152); status:SetText('Enter expression or use keypad')
local buttons={}; local fresh=false
local function evaluate()
 local ok,v=pcall(calculate,display:GetText()); if ok then local result=string.format('%.12g',v); if result:find('[eE]') then result=string.format('%.12f',v):gsub('0+$',''):gsub('%.$','') end; display:SetText(result); status:SetText('Result (select and Ctrl+C to copy)'); fresh=true else status:SetText('Invalid expression or division by zero'); fresh=false end
end
local function press(k)
 local s=display:GetText(); if k=='C' then display:SetText('0'); fresh=false; status:SetText('Cleared') elseif k=='DEL' then display:SetText(s:sub(1,-2)); fresh=false elseif k=='=' then evaluate() else if fresh and k:match('^[%d%.%(]$') or s=='0' and k:match('^[%d%(]$') then s='' end; display:SetText(s..k); fresh=false end; display:SetCursorPosition(#display:GetText())
end
local function button(label,w,h,x,y,action)
 local b=CreateFrame('Button',nil,f,'BackdropTemplate'); b:SetSize(w,h); b:SetPoint('TOPLEFT',x,y); b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8'}); b:SetNormalFontObject('GameFontHighlight'); b:SetText(label); b:SetHighlightTexture('Interface\\Buttons\\WHITE8X8'); b:GetHighlightTexture():SetVertexColor(1,1,1,0.12); b:SetScript('OnClick',action); buttons[#buttons+1]=b; return b
end
local keys={'C','DEL','%','/','7','8','9','*','4','5','6','-','1','2','3','+','(', '0','.',')'}
for n,k in ipairs(keys) do local key=k; button(key,70,36,450+((n-1)%4)*76,-180-math.floor((n-1)/4)*42,function() press(key) end) end
local eq=button('=',298,36,450,-398,evaluate)
local themeButton=button('Theme',155,23,620,-12,function() ForeverCraftDB.theme=ForeverCraftDB.theme%#themes+1; f:ApplyTheme() end)
function f:ApplyTheme() local t=themes[ForeverCraftDB.theme] or themes[1]; self:SetBackdropColor(unpack(t[2])); self:SetBackdropBorderColor(unpack(t[4])); heading:SetTextColor(unpack(t[4])); for _,b in ipairs(buttons) do b:SetBackdropColor(unpack(t[3])) end; eq:SetBackdropColor(t[4][1]*0.45,t[4][2]*0.45,t[4][3]*0.45,1); themeButton:SetText('Theme: '..t[1]); if t[1]=='Light' then status:SetTextColor(0.1,0.1,0.1) else status:SetTextColor(1,1,1) end end
local dragging=false
local function stopDrag()
 if not dragging then return end
 dragging=false; f:StopMovingOrSizing(); local p,_,rp,x,y=f:GetPoint(); ForeverCraftDB.position={p,rp,x,y}
end
f:SetScript('OnDragStart',function(self) if inCombat() then return end; dragging=true; self:StartMoving() end)
f:SetScript('OnDragStop',stopDrag)
display:SetScript('OnEnterPressed',function(self) evaluate(); self:HighlightText() end)
display:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
display:SetScript('OnTextChanged',function(self,user) if user then fresh=false end end)
tinsert(UISpecialFrames,'ForeverCraftFrame')
local combatEvents=CreateFrame('Frame'); combatEvents:RegisterEvent('PLAYER_REGEN_DISABLED'); combatEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
combatEvents:SetScript('OnEvent',function(_,event)
 -- Escape would try to hide the locked window, so leave it out of that list during combat.
 for i=#UISpecialFrames,1,-1 do if UISpecialFrames[i]=='ForeverCraftFrame' then table.remove(UISpecialFrames,i) end end
 if event=='PLAYER_REGEN_DISABLED' then stopDrag(); if f.StopResize then f.StopResize() end; return end
 tinsert(UISpecialFrames,'ForeverCraftFrame')
 local action=afterCombat; afterCombat=nil; if action then action() end
end)
local init=CreateFrame('Frame'); init:RegisterEvent('ADDON_LOADED'); init:SetScript('OnEvent',function(self,_,name) if name~='ForeverCraft' then return end; if ForeverCalcDB and not ForeverCraftDB then ForeverCraftDB=ForeverCalcDB end; ForeverCalcDB=nil; if ForeverCalcRecipes and not ForeverCraftRecipes then ForeverCraftRecipes=ForeverCalcRecipes end; ForeverCalcRecipes=nil; if type(ForeverCraftRecipes)=='table' then for k,r in pairs(ForeverCraftRecipes) do if type(r)~='table' or type(r.name)~='string' then ForeverCraftRecipes[k]=nil elseif type(r.mats)~='table' then r.mats={}; r.incomplete=true end end end; ForeverCraftDB=ForeverCraftDB or {}; ForeverCraftDB.theme=tonumber(ForeverCraftDB.theme) or 1; if not themes[ForeverCraftDB.theme] then ForeverCraftDB.theme=1 end; local p=ForeverCraftDB.position; if p then f:ClearAllPoints(); f:SetPoint(p[1],UIParent,p[2],p[3],p[4]) end; f:ApplyTheme(); if f.RestoreHeight then f:RestoreHeight() end; self:UnregisterEvent('ADDON_LOADED') end)
SLASH_FOREVERCRAFT1='/calc'; SLASH_FOREVERCRAFT2='/craft'; SlashCmdList.FOREVERCRAFT=function(msg) msg=msg:lower():match('^%s*(.-)%s*$'); if msg=='reset' then f:ClearAllPoints(); f:SetPoint('CENTER'); f:SetHeight(510); ForeverCraftDB.height=nil; ForeverCraftDB.position=nil; f:Show() elseif msg=='theme' then ForeverCraftDB.theme=ForeverCraftDB.theme%#themes+1; f:ApplyTheme(); f:Show() elseif f:IsShown() then f:Hide() else f:Show() end end


local function label(parent,x,y,text,large)
 local l=parent:CreateFontString(nil,'OVERLAY',large and 'GameFontNormalLarge' or 'GameFontHighlight'); l:SetPoint('TOPLEFT',x,y); l:SetText(text); return l
end
local function edit(parent,w,x,y)
 local e=CreateFrame('EditBox',nil,parent,'InputBoxTemplate'); e:SetSize(w,26); e:SetPoint('TOPLEFT',x,y); e:SetAutoFocus(false); e:SetScript('OnEscapePressed',function(o) o:ClearFocus() end); return e
end
local function panel(x,w)
 local p=CreateFrame('Frame',nil,f,'BackdropTemplate'); p:SetPoint('TOPLEFT',x,-48); p:SetWidth(w); p:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',x,15); p:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); p:SetBackdropColor(0.035,0.04,0.055,0.85); p:SetBackdropBorderColor(.38,.32,.22); return p
end
local left=panel(12,415); local craft=panel(437,351); craft:Hide()
local function cb(parent,text,w,x,y,fn)
 local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate'); b:SetSize(w,24); b:SetPoint('TOPLEFT',x,y); b:SetText(text); b:SetScript('OnClick',fn); return b
end
label(left,12,-12,'RECIPE LIBRARY',true)
local search=edit(left,366,16,-36); search:SetMaxLetters(100)
local matches,selected,selectedID,rows={},nil,nil,{}
local skillOnly=false; local recipeFilter='All recipes'; local prof='All'; local sort='Name'; local filter,refresh,safeScan,requestProfession
local function itemName(id) return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id)) or ('Item '..id) end
local function favorites() ForeverCraftDB.favorites=ForeverCraftDB.favorites or {}; return ForeverCraftDB.favorites end
local function favKey(id) return tostring(UnitName('player'))..':'..tostring(id) end
local function call(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b,c,d,e,f,g,h,i,j=pcall(fn,...); if ok then return a,b,c,d,e,f,g,h,i,j end
 return nil
end

local inventory={}
local function bagCount(itemIDs)
 local total,seen=0,{}
 for _,id in ipairs(itemIDs or {}) do
  if not seen[id] then
   seen[id]=true
   if inventory[id]==nil then
    local modern=call(C_Item and C_Item.GetItemCount,id,false,false,false,false)
    local legacy=call(GetItemCount,id,false,false)
    local n=math.max(tonumber(modern) or 0,tonumber(legacy) or 0)
    if n==0 then
     local slots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
     local info=C_Container and C_Container.GetContainerItemInfo
     local getID=C_Container and C_Container.GetContainerItemID or GetContainerItemID
     for bag=0,(NUM_BAG_SLOTS or 4) do
      for slot=1,(call(slots,bag) or 0) do
       local v=call(info,bag,slot)
       if type(v)=='table' then if v.itemID==id then n=n+(v.stackCount or 1) end
       elseif call(getID,bag,slot)==id then local _,count=call(GetContainerItemInfo,bag,slot); n=n+(tonumber(count) or 1) end
      end
     end
    end
    inventory[id]=n
   end
   total=total+inventory[id]
  end
 end
 return total
end
local function readyCount(r)
 if r.incomplete or not r.mats or #r.mats==0 then return 0 end
 local demands,used={},{}
 for _,m in ipairs(r.mats) do
  if not m.count or m.count<=0 or not m.ids or #m.ids==0 then return 0 end
  local key=tostring(m.ids[1]); if #m.ids>1 then
   for _,id in ipairs(m.ids) do if used[id] then return 0 end end
   key=table.concat(m.ids,':')
  end
  for _,id in ipairs(m.ids) do if used[id] and used[id]~=key then return 0 end; used[id]=key end
  if not demands[key] then demands[key]={ids=m.ids,count=0} end
  demands[key].count=demands[key].count+m.count
 end
 local n=math.huge
 for _,m in pairs(demands) do n=math.min(n,math.floor(bagCount(m.ids)/m.count)) end
 return n==math.huge and 0 or n
end
local function createStarButton(parent,size)
 local b=CreateFrame('Button',nil,parent)
 b:SetSize(size,size)
 b.tex=b:CreateTexture(nil,'ARTWORK')
 b.tex:SetAllPoints()
 b.hover=b:CreateTexture(nil,'HIGHLIGHT')
 b.hover:SetAllPoints()
 b.hover:SetColorTexture(1,1,1,0.08)
 return b
end
local function setStarState(button,isFav)
 if not button or not button.tex then return end
 button.tex:SetTexture(isFav and STAR_ON or STAR_OFF)
 button.tex:SetVertexColor(1,1,1,isFav and 1 or 0.95)
end
local skillNames={[164]='Blacksmithing',[186]='Mining',[129]='First Aid',[185]='Cooking',[171]='Alchemy',[165]='Leatherworking',[197]='Tailoring',[202]='Engineering',[333]='Enchanting',[182]='Herbalism',[393]='Skinning',[356]='Fishing',[755]='Jewelcrafting',[773]='Inscription'}
local enumNames={[0]='First Aid',[1]='Blacksmithing',[2]='Leatherworking',[3]='Alchemy',[4]='Herbalism',[5]='Cooking',[6]='Mining',[7]='Tailoring',[8]='Engineering',[9]='Enchanting',[10]='Fishing',[11]='Skinning',[12]='Jewelcrafting',[13]='Inscription'}
local function cleanProfession(n)
 if type(n)~='string' or n:match('^%s*$') or n=='Unknown' or n=='Other recipes' then return nil end
 if n=='Smelting' then return 'Mining' end
 return n
end
local function professionName(pi)
 if type(pi)=='string' then return cleanProfession(pi) end
 if type(pi)~='table' then return nil end
 -- With no profession open the client returns a blank record whose profession enum is 0,
 -- which is First Aid. Only trust a record that names a real skill line.
 local id,parent=tonumber(pi.professionID) or 0,tonumber(pi.parentProfessionID) or 0
 if id<=0 and parent<=0 then return nil end
 return skillNames[parent] or skillNames[id] or cleanProfession(pi.parentProfessionName) or cleanProfession(pi.professionName) or enumNames[pi.profession] or cleanProfession(pi.name)
end
-- The character's professions, from all seven GetProfessions slots, keyed by the same
-- English name the recipe cache uses so localized clients match too. Rebuilt on skill changes.
local roster
local function professions()
 if roster then return roster end
 local list={}
 if GetProfessions and GetProfessionInfo then
  local slots={call(GetProfessions)}
  for k=1,10 do
   if slots[k] then
    local name,_,rank,cap,numSpells,offset,skillLine=call(GetProfessionInfo,slots[k])
    local key=skillNames[skillLine] or cleanProfession(name)
    if key then list[#list+1]={name=key,rank=rank,cap=cap,numSpells=numSpells,offset=offset,skillLine=skillLine} end
   end
  end
 end
 if #list>0 then roster=list end
 return list
end
local function findProfession(name)
 for _,p in ipairs(professions()) do if p.name==name then return p end end
end
-- The spell that opens a profession's crafting window, by spell ID from the spellbook
-- (works in any client language); the English spell name is only a fallback.
local craftingSpells={Blacksmithing='Blacksmithing',Mining='Smelting',['First Aid']='First Aid',Cooking='Cooking',Alchemy='Alchemy',Leatherworking='Leatherworking',Tailoring='Tailoring',Engineering='Engineering',Enchanting='Enchanting',Jewelcrafting='Jewelcrafting',Inscription='Inscription'}
local function professionSpell(name)
 local p=findProfession(name)
 local book=C_SpellBook; local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
 local canShow=C_TradeSkillUI and C_TradeSkillUI.CanTradeSkillShowCraftingUI
 if p and type(p.offset)=='number' and book and book.GetSpellBookItemInfo and bank and canShow then
  for k=1,math.max(1,tonumber(p.numSpells) or 1) do
   local info=call(book.GetSpellBookItemInfo,p.offset+k,bank)
   local id=type(info)=='table' and info.spellID
   if id and call(canShow,id) then return id end
  end
 end
 -- A cached profession the character no longer knows has nothing to cast.
 if not p and #professions()>0 then return nil end
 return craftingSpells[name]
end
-- The profession whose recipes the client is serving right now, if any. The native
-- window closes the trade skill when it hides, so a hidden window means none.
local function activeProfession()
 local frame=_G.ProfessionsFrame or _G.TradeSkillFrame
 if frame and not frame:IsShown() then return nil end
 local api=C_TradeSkillUI or {}
 return professionName(call(api.GetBaseProfessionInfo)) or professionName(call(api.GetChildProfessionInfo))
end
local function recipeProfession(id,info)
 local api=C_TradeSkillUI or {}
 local n=professionName(call(api.GetProfessionInfoByRecipeID,id)); if n then return n end
 local sid,name,parent=call(api.GetTradeSkillLineForRecipe,id)
 n=skillNames[parent] or skillNames[sid] or cleanProfession(name); if n then return n end
 if info and info.skillLineAbilityID then return cleanProfession(call(api.GetProfessionNameForSkillLineAbility,info.skillLineAbilityID)) end
end
-- Relabel cached recipes once per session (older versions could file them under the
-- wrong profession). Runs again later only if the client had no data yet.
local relabeled,relabelTries=false,0
local function relabelCache()
 if relabeled or not next(ForeverCraftRecipes or {}) then return end
 local any=false; relabelTries=relabelTries+1
 for id,r in pairs(ForeverCraftRecipes) do local n=type(id)=='number' and recipeProfession(id); if n then any=true; r.profession=n end end
 relabeled=any or relabelTries>=3
end
local function learnedProfessions()
 local found={}; local function add(n) if type(n)=='string' and n~='' and n~='Unknown' then found[n]=true end end
 for _,p in ipairs(professions()) do add(p.name) end
 relabelCache()
 for _,r in pairs(ForeverCraftRecipes or {}) do add(r.profession) end
 return found
end
local professionHeader=f:CreateFontString(nil,'OVERLAY','GameFontNormal')
professionHeader:SetPoint('TOPLEFT',165,-16); professionHeader:SetWidth(445); professionHeader:SetJustifyH('CENTER')
local function updateProfessionHeader()
 local ranks={}
 for _,p in ipairs(professions()) do if type(p.rank)=='number' then ranks[p.name]={p.rank,p.cap} end end
 local name=prof~='All' and prof or nil
 if not name then for k,v in pairs(ranks) do if not name or v[1]>ranks[name][1] or (v[1]==ranks[name][1] and k<name) then name=k end end end
 local v=name and ranks[name]
 professionHeader:SetText(name and (name..(v and ('  '..v[1]..(type(v[2])=='number' and v[2]>0 and ('/'..v[2]) or '')) or '')) or 'All professions')
end
local function difficulty(r)
 local d=r.difficulty
 if d==0 or d=='optimal' or d=='orange' then return 1,.5,.25,'Orange','>>> ' end
 if d==1 or d=='medium' or d=='yellow' then return 1,1,0,'Yellow','>> ' end
 if d==2 or d=='easy' or d=='green' then return .25,.8,.25,'Green','> ' end
 if d==3 or d=='trivial' or d=='gray' or d=='grey' then return .65,.65,.65,'Trivial','- ' end
 return 1,1,1,'Unknown','? '
end
local function skillRank(r)
 local _,_,_,name=difficulty(r)
 return ({Orange=1,Yellow=2,Green=3,Trivial=4,Unknown=5})[name] or 5
end
local function canSkill(r)
 local _,_,_,name=difficulty(r)
 if name=='Trivial' or r.canSkillUp==false then return false end
 return name=='Orange' or name=='Yellow' or name=='Green'
end
local function itemIcon(id)
 if not id then return end
 local api=C_Item or {}; local icon=call(api.GetItemIconByID,id) or call(GetItemIcon,id); if icon and icon~=134400 then return icon end
 local _,_,_,_,_,_,_,_,_,texture=call(GetItemInfo,id); if texture then return texture end
 call(api.RequestLoadItemDataByID,id)
end
local outputTried={}
local function outputItem(r)
 local api=C_TradeSkillUI or {}
 local link=r.outputLink
 -- Ask the client once per recipe per session; this runs for every visible row.
 if not link and not r.outputItemID and type(r.id)=='number' and not outputTried[r.id] then
  outputTried[r.id]=true
  local l=call(api.GetRecipeItemLink,r.id)
  if type(l)~='string' then local out=call(api.GetRecipeOutputItemData,r.id); if type(out)=='table' then l=out.hyperlink; if out.itemID then r.outputItemID=out.itemID end end end
  if type(l)=='string' and l:match('item:%d+') then link=l; r.outputLink=l end
 end
 local id=tonumber(r.outputItemID) or (type(link)=='string' and tonumber(link:match('item:(%d+)')))
 if id then r.outputItemID=id end
 return id,link
end
local function recipeIcon(r)
 local id=outputItem(r); local icon=itemIcon(id); if icon then return icon end
 local spell=C_Spell or {}; return call(spell.GetSpellTexture,r.id) or call(GetSpellTexture,r.id) or r.icon or 134400
end
local function showRecipeTooltip(owner,r)
 if not r then return end
 local id,link=outputItem(r)
 GameTooltip:SetOwner(owner,'ANCHOR_CURSOR')
 if id and GameTooltip.SetItemByID then GameTooltip:SetItemByID(id)
 elseif id and GameTooltip.SetHyperlink then GameTooltip:SetHyperlink(link or ('item:'..id))
 elseif r.id and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(r.id)
 else GameTooltip:SetText(r.name or 'Recipe'); GameTooltip:AddLine('Crafted item information unavailable',1,.82,0,true) end
 GameTooltip:Show()
end
local function hideRecipeTooltip(owner)
 if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end
local profButton,profMenu,buildProfessionMenu
profButton=cb(left,'All professions',185,10,-68,function()
 if InCombatLockdown and InCombatLockdown() then return end
 if profMenu and profMenu:IsShown() then profMenu:Hide(); return end
 if buildProfessionMenu then buildProfessionMenu(); profMenu:Show() end
end)
-- Forward-declared widget is assigned below to avoid closure scope issues.
local favButton=cb(left,'All recipes',126,198,-68,function(b) recipeFilter=recipeFilter=='All recipes' and 'Ready' or recipeFilter=='Ready' and 'Favorites' or 'All recipes'; b:SetText(recipeFilter); filter(true) end)
local sortButton=cb(left,'A-Z',65,327,-68,function(b) sort=sort=='Name' and 'Skill+' or sort=='Skill+' and 'Skill-' or 'Name'; b:SetText(sort=='Name' and 'A-Z' or sort); filter(true) end)
local count=label(left,12,-102,'Open a profession to scan')
local skillButton=cb(left,'Skill-ups',88,304,-97,function(b) skillOnly=not skillOnly; b:SetText(skillOnly and 'Skill-ups ON' or 'Skill-ups'); if skillOnly then b:LockHighlight(); sort='Skill+'; sortButton:SetText(sort) else b:UnlockHighlight() end; filter(true) end)
skillButton:SetFrameLevel(left:GetFrameLevel()+8)
local scroll=CreateFrame('ScrollFrame',nil,left,'UIPanelScrollFrameTemplate'); scroll:SetPoint('TOPLEFT',9,-151); scroll:SetPoint('BOTTOMRIGHT',-29,34); scroll:EnableMouseWheel(true)
local content=CreateFrame('Frame',nil,scroll); content:SetSize(372,1); scroll:SetScrollChild(content)
scroll:SetScript('OnMouseWheel',function(self,d) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*90))) end)
local scanStatus=label(left,12,-423,'Cached learned recipes'); scanStatus:ClearAllPoints(); scanStatus:SetPoint('BOTTOMLEFT',left,'BOTTOMLEFT',12,12); scanStatus:SetWidth(390); scanStatus:SetJustifyH('LEFT')
local product=CreateFrame('Button',nil,craft); product:SetPoint('TOPLEFT',12,-49); product:SetSize(327,62)
product.icon=product:CreateTexture(nil,'ARTWORK'); product.icon:SetSize(44,44); product.icon:SetPoint('TOPLEFT',0,-3)
local title=label(product,54,-3,'Select a recipe',true); title:SetWidth(246); title:SetWordWrap(false); title:SetJustifyH('LEFT')
local sub=label(product,54,-35,''); sub:SetWidth(270); sub:SetJustifyH('LEFT')
local productStar=createStarButton(product,22); productStar:SetPoint('TOPRIGHT',0,0); productStar:SetFrameLevel(product:GetFrameLevel()+2); productStar:SetScript('OnClick',function() if selectedID then local k=favKey(selectedID); favorites()[k]=not favorites()[k] or nil; filter(false) end end)
product:SetScript('OnEnter',function(self) showRecipeTooltip(self,selected) end)
product:SetScript('OnLeave',hideRecipeTooltip)
product:SetScript('OnHide',hideRecipeTooltip)
label(craft,12,-116,'Desired finished items'); local qty=edit(craft,110,112,-141); qty:SetNumeric(true); qty:SetMaxLetters(7); qty:SetText('20')
cb(craft,'-',36,70,-141,function() qty:SetText(tostring(math.max(1,(tonumber(qty:GetText()) or 1)-1))) end)
cb(craft,'+',36,228,-141,function() qty:SetText(tostring(math.min(9999999,(tonumber(qty:GetText()) or 0)+1))) end)
for i,n in ipairs({1,5,20,100,200}) do local v=n; cb(craft,tostring(v),56,12+(i-1)*61,-174,function() qty:SetText(tostring(v)) end) end
local result=label(craft,12,-209,''); result:SetWidth(307); result:SetJustifyH('LEFT')
label(craft,12,-244,'REQUIRED MATERIALS',true)
local ms=CreateFrame('ScrollFrame',nil,craft,'UIPanelScrollFrameTemplate'); ms:SetPoint('TOPLEFT',12,-268); ms:SetPoint('BOTTOMRIGHT',-28,76); ms:EnableMouseWheel(true); ms:SetScript('OnMouseWheel',function(self,d) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*60))) end)
local mc=CreateFrame('Frame',nil,ms); mc:SetSize(308,1); ms:SetScrollChild(mc)
local materialRows={}; local copyText=''; local copy=edit(craft,294,17,-411); copy:Hide(); copy:SetScript('OnEscapePressed',function(o) o:ClearFocus(); o:Hide() end)
local copyButton=cb(craft,'Copy List',140,12,-410,function() copy:SetText(copyText); copy:Show(); copy:SetFocus(); copy:HighlightText() end)
local craftButton
local updateLoadButton
local function recipeIsActive(r)
 local api=C_TradeSkillUI or {}
 local frame=_G.ProfessionsFrame or _G.TradeSkillFrame
 if not frame or not frame:IsShown() then return false end
 local active=activeProfession()
 if active and r.profession and active~=r.profession then return false end
 local ids=call(api.GetAllRecipeIDs)
 if type(ids)=='table' then for _,id in pairs(ids) do if id==r.id then return true end end; return false end
 -- Without the full list, trust the client's own record once the open profession matches.
 if not active then return false end
 local info=call(api.GetRecipeInfo,r.id)
 return type(info)=='table' and info.learned==true
end
local function craftCheck()
 local r=selected; local q=tonumber(qty:GetText()) or 0
 if not r or q<1 or not r.min or r.min<1 then return nil,'Select recipe and quantity' end
 local n=math.ceil(q/r.min); local api=C_TradeSkillUI or {}
 if r.incomplete or not r.id or type(api.CraftRecipe)~='function' then return nil,'Crafting data unavailable' end
 for _,key in ipairs({'IsTradeSkillLinked','IsTradeSkillGuild','IsTradeSkillGuildMember','IsNPCCrafting'}) do if call(api[key]) then return nil,'Open your own profession' end end
 if not recipeIsActive(r) then return nil,'Open '..(r.profession or 'profession'),'load' end
 local info=call(api.GetRecipeInfo,r.id)
 if not info or not info.learned or info.disabled or info.craftable==false or info.isGatheringRecipe or info.isEnchantingRecipe or info.isSalvageRecipe or info.isRecraft or info.isDummyRecipe then return nil,'Recipe unavailable' end
 if info.canCreateMultiple==false and n>1 then return nil,'Only one craft allowed' end
 local available=call(api.GetCraftableCount,r.id)
 if type(available)~='number' then return nil,'Craftable count unavailable' end
 if available<n then return nil,'Only '..available..' crafts available' end
 return n,'Craft '..n..' times; output '..(n*r.min)
end
craftButton=cb(craft,'Craft',155,162,-410,function()
 local n,reason=craftCheck(); if not n then scanStatus:SetText(reason); return end
 local ok,err=pcall(C_TradeSkillUI.CraftRecipe,selected.id,n)
 scanStatus:SetText(ok and ('Requested '..n..' crafts') or ('Craft failed: '..tostring(err):sub(1,55)))
end)
local function updateCraftButton()
 local r=selected; local q=tonumber(qty:GetText()) or 0; local n,reason,action=craftCheck()
 craftButton:SetText(r and r.min and r.min>0 and q>0 and ('Craft '..(math.ceil(q/r.min)*r.min)) or 'Craft')
 craftButton:SetEnabled(n~=nil); craftButton.reason=reason
 if updateLoadButton then updateLoadButton(action,r) end
end
craftButton:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_CURSOR'); GameTooltip:SetText(self.reason or 'Craft selected quantity'); GameTooltip:Show() end)
craftButton:SetScript('OnLeave',hideRecipeTooltip)
copy:ClearAllPoints(); copy:SetPoint('BOTTOMLEFT',craft,'BOTTOMLEFT',17,10)
copyButton:ClearAllPoints(); copyButton:SetPoint('BOTTOMLEFT',craft,'BOTTOMLEFT',12,13)
craftButton:ClearAllPoints(); craftButton:SetPoint('BOTTOMLEFT',craft,'BOTTOMLEFT',162,13)
local track=CreateFrame('CheckButton',nil,craft,'UICheckButtonTemplate')
track:SetSize(24,24); track:SetPoint('BOTTOMLEFT',craft,'BOTTOMLEFT',164,37)
local trackLabel=track:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); trackLabel:SetPoint('LEFT',track,'RIGHT',2,0); trackLabel:SetText('Track Recipe')
local function updateTracking()
 local api=C_TradeSkillUI or {}; local state
 if selected and type(selected.id)=='number' and type(api.SetRecipeTracked)=='function' then state=call(api.IsRecipeTracked,selected.id,false) end
 track:SetChecked(state==true); track:SetEnabled(type(state)=='boolean'); trackLabel:SetTextColor(1,1,1,type(state)=='boolean' and 1 or .45)
end
track:SetScript('OnClick',function(self)
 local api=C_TradeSkillUI or {}; local id=selected and selected.id; local wanted=self:GetChecked() and true or false
 if type(id)=='number' and type(api.SetRecipeTracked)=='function' then
  local ok=pcall(api.SetRecipeTracked,id,wanted,false)
  updateTracking()
  if not ok or (self:GetChecked() and true or false)~=wanted then scanStatus:SetText('Tracking unavailable; open recipe profession') end
 else updateTracking() end
end)
local trackingEvents=CreateFrame('Frame'); pcall(trackingEvents.RegisterEvent,trackingEvents,'TRACKED_RECIPE_UPDATE'); trackingEvents:SetScript('OnEvent',updateTracking)


-- Background updates redraw the same recipe; keep the copy box and scroll position then.
local refreshKey
f:HookScript('OnHide',function() refreshKey=nil end)
refresh=function()
 local key=tostring(selectedID)..':'..qty:GetText(); local same=key==refreshKey; refreshKey=key; local materialScroll=ms:GetVerticalScroll()
 for _,b in ipairs(materialRows) do b:Hide() end; if not same then copy:Hide() end; copyText=''; title:SetText(selected and (selected.name..(readyCount(selected)>0 and (' ['..readyCount(selected)..']') or '')) or 'Select a recipe'); sub:SetText(selected and (selected.profession or 'Cached recipe') or ''); result:SetText(''); mc:SetHeight(1)
 productStar:SetShown(selected~=nil); setStarState(productStar, selectedID and favorites()[favKey(selectedID)]); updateCraftButton(); updateTracking(); copyButton:SetEnabled(selected~=nil); local r=selected; if r then product.icon:SetTexture(recipeIcon(r)); product.icon:Show(); local a,b,c,d=difficulty(r); title:SetTextColor(a,b,c); sub:SetText((r.profession or 'Cached recipe')..' | '..d..(r.canSkillUp==false and ' (no skill-up)' or '')) else product.icon:Hide(); hideRecipeTooltip(product); title:SetTextColor(1,.82,0) end; local q=tonumber(qty:GetText()) or 0; if not r or q<1 then return end; if not r.min or r.min<1 then result:SetText('Recipe yield unavailable'); return end
 local n=math.ceil(q/r.min); local hi=r.max or r.min; result:SetText('Yield: '..r.min..(hi>r.min and ('-'..hi) or '')..'   |   Crafts: '..n..'\nOutput: '..n*r.min..(hi>r.min and ('-'..n*hi) or ''))
 local lines={r.name}; for i,m in ipairs(r.mats) do local b=materialRows[i]; if not b then b=CreateFrame('Button',nil,mc); b:SetSize(308,34); b:SetPoint('TOPLEFT',0,-(i-1)*36); b.icon=b:CreateTexture(nil,'ARTWORK'); b.icon:SetSize(28,28); b.icon:SetPoint('LEFT'); b.text=label(b,34,-3,''); b.text:SetWidth(270); b.text:SetJustifyH('LEFT'); b:SetScript('OnEnter',function(self) if self.item then GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetItemByID(self.item); GameTooltip:Show() end end); b:SetScript('OnLeave',function() GameTooltip:Hide() end); materialRows[i]=b end
 local names={}; for _,id in ipairs(m.ids) do names[#names+1]=itemName(id) end; local needed=n*m.count; local owned=bagCount(m.ids); local text=owned..'/'..needed..' x '..(#names>0 and table.concat(names,' OR ') or 'Unknown reagent'); b.text:SetText(text); b.item=m.ids[1]; b.icon:SetTexture(itemIcon(b.item) or 134400); b:Show(); lines[#lines+1]=needed..' x '..(#names>0 and table.concat(names,' OR ') or 'Unknown reagent') end
 if r.incomplete then result:SetText(result:GetText()..' (incomplete data)') end; mc:SetHeight(math.max(1,#r.mats*36)); ms:SetVerticalScroll(same and materialScroll or 0); copyText=table.concat(lines,'; ')
end
local mode
filter=function(reset)
 inventory={}; updateProfessionHeader(); local old=scroll:GetVerticalScroll(); matches={}; local query=search:GetText():lower(); for id,r in pairs(ForeverCraftRecipes or {}) do local found=r.name:lower():find(query,1,true); if not found then for _,m in ipairs(r.mats) do for _,item in ipairs(m.ids) do if itemName(item):lower():find(query,1,true) then found=true end end end end; if found and (prof=='All' or (r.profession or 'Other recipes')==prof) and (recipeFilter~='Favorites' or favorites()[favKey(id)]) and (recipeFilter~='Ready' or readyCount(r)>0) and (not skillOnly or canSkill(r)) then matches[#matches+1]={id=id,r=r} end end
 table.sort(matches,function(a,b) if sort~='Name' then local aa,bb=skillRank(a.r),skillRank(b.r); if aa~=bb then if sort=='Skill+' then return aa<bb else return aa>bb end end end; local an,bn=a.r.name:lower(),b.r.name:lower(); if an==bn then return tostring(a.id)<tostring(b.id) end; return an<bn end)
 local visible=false; for _,v in ipairs(matches) do if v.id==selectedID then visible=true end end; if not visible then selectedID=matches[1] and matches[1].id or nil end; selected=selectedID and ForeverCraftRecipes[selectedID] or nil; count:SetText(#matches..' matching recipes'); for _,b in ipairs(rows) do b:Hide() end
 for i,v in ipairs(matches) do local b=rows[i]; if not b then b=CreateFrame('Button',nil,content,'BackdropTemplate'); b:SetSize(372,30); b:SetPoint('TOPLEFT',0,-(i-1)*32); b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8'}); b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight'); b.icon=b:CreateTexture(nil,'ARTWORK'); b.icon:SetSize(25,25); b.icon:SetPoint('LEFT',3,0); b.text=label(b,34,-8,''); b.text:SetWidth(302); b.text:SetWordWrap(false); b.text:SetJustifyH('LEFT'); b.star=createStarButton(b,18); b.star:SetPoint('RIGHT',-4,0); b.star:SetScript('OnClick',function() local key=favKey(b.id); favorites()[key]=not favorites()[key] or nil; filter(false) end); b:SetScript('OnClick',function() selectedID=b.id; selected=b.r; ForeverCraftDB.selectedID=b.id; mode(true); filter(false) end); b:SetScript('OnEnter',function(self) showRecipeTooltip(self,self.r) end); b:SetScript('OnLeave',hideRecipeTooltip); b:SetScript('OnHide',hideRecipeTooltip); rows[i]=b end; b.id=v.id; b.r=v.r; local a,c,d,_,prefix=difficulty(v.r); local available=readyCount(v.r); b.text:SetText(prefix..v.r.name..(available>0 and (' ['..available..']') or '')); b.text:SetTextColor(a,c,d); b.icon:SetTexture(recipeIcon(v.r)); setStarState(b.star, favorites()[favKey(v.id)]); if selectedID==v.id then b:SetBackdropColor(.37,.28,.12,1) else b:SetBackdropColor(.12,.14,.17,.8) end; b:Show() end
 content:SetHeight(math.max(1,#matches*32)); scroll:SetVerticalScroll(reset and 0 or math.min(old,scroll:GetVerticalScrollRange())); if selectedID and ForeverCraftRecipes then selected=ForeverCraftRecipes[selectedID] end; if #matches==0 then scanStatus:SetText(prof=='All' and 'No matching recipes' or ('No matches; open '..prof..' to refresh')) end; refresh()
end
local function legacyScan()
 if not GetNumTradeSkills or not GetTradeSkillInfo then return 0 end
 local profession=professionName(call(GetTradeSkillLine)); if not profession then return 0 end
 if profession=='Smelting' then profession='Mining' end
 if call(IsTradeSkillLinked) or call(IsTradeSkillGuild) then return 0 end
 local total=0; ForeverCraftRecipes=ForeverCraftRecipes or {}
 for i=1,(call(GetNumTradeSkills) or 0) do
  local name,kind=call(GetTradeSkillInfo,i)
  if name and kind and kind~='header' and kind~='subheader' then
   local link=call(GetTradeSkillRecipeLink,i); local id=type(link)=='string' and tonumber(link:match('spell:(%d+)') or link:match('enchant:(%d+)') or link:match('recipe:(%d+)'))
   local output=call(GetTradeSkillItemLink,i); local item=type(output)=='string' and tonumber(output:match('item:(%d+)'))
   local lo,hi=call(GetTradeSkillNumMade,i); local slots=call(GetTradeSkillNumReagents,i)
   if slots and lo and lo>0 then
    local key=id or ('legacy:'..profession..':'..name)
    local r={id=id,name=name,profession=profession,difficulty=kind,min=lo,max=hi or lo,mats={},outputItemID=item,outputLink=output,icon=call(GetTradeSkillIcon,i)}
    for j=1,slots do local _,_,num=call(GetTradeSkillReagentInfo,i,j); local l=call(GetTradeSkillReagentItemLink,i,j); local rid=type(l)=='string' and tonumber(l:match('item:(%d+)')); if num and num>0 then r.mats[#r.mats+1]={count=num,ids=rid and {rid} or {}}; if not rid then r.incomplete=true end end end
    ForeverCraftRecipes[key]=r; total=total+1
   end
  end
 end
 return total,profession
end
local function scan()
 local api=C_TradeSkillUI; if not api or not api.GetRecipeInfo or not api.GetRecipeSchematic then return legacyScan() end
 for _,key in ipairs({'IsTradeSkillLinked','IsTradeSkillGuild','IsTradeSkillGuildMember','IsNPCCrafting'}) do if call(api[key]) then return end end
 local profession=professionName(call(api.GetBaseProfessionInfo)) or professionName(call(api.GetChildProfessionInfo)) or professionName(call(GetTradeSkillLine)) or professionName(call(GetCraftSkillLine)) or 'Other recipes'
 if profession=='Smelting' then profession='Mining' end; local ids,seen={},{}; for _,fn in ipairs({'GetAllRecipeIDs','GetFilteredRecipeIDs'}) do local list=call(api[fn]); if type(list)=='table' then for _,id in pairs(list) do if type(id)=='number' and not seen[id] then seen[id]=true; ids[#ids+1]=id end end end end
 ForeverCraftRecipes=ForeverCraftRecipes or {}; local count=0; local scanned={}
 for _,id in ipairs(ids) do
 local info=call(api.GetRecipeInfo,id); local rp=recipeProfession(id,info); if info and info.learned and info.name then
 local schematic=call(api.GetRecipeSchematic,id,false); if schematic then
 local lo=schematic.quantityMin; local hi=schematic.quantityMax; if (not lo or lo<1) and api.GetRecipeNumItemsProduced then lo,hi=api.GetRecipeNumItemsProduced(id) end
 local r={name=info.name,min=lo,max=hi or lo or 0,mats={},id=id, icon=info.icon, profession=rp or (ForeverCraftRecipes[id] and ForeverCraftRecipes[id].profession) or 'Other recipes', outputItemID=schematic.outputItemID, difficulty=info.relativeDifficulty or info.difficulty,canSkillUp=info.canSkillUp}
 for _,slot in ipairs(schematic.reagentSlotSchematics or {}) do
 if slot.required or (Enum and Enum.CraftingReagentType and slot.reagentType==Enum.CraftingReagentType.Basic) then
 local m={count=slot.quantityRequired or 0,ids={}}; for _,reagent in ipairs(slot.reagents or {}) do if reagent.itemID then m.ids[#m.ids+1]=reagent.itemID end end
 if m.count>0 then r.mats[#r.mats+1]=m; if #m.ids==0 then r.incomplete=true end end
 end end
 if not schematic.reagentSlotSchematics then r.incomplete=true end
 local previous=ForeverCraftRecipes[id]; if previous then r.outputItemID=r.outputItemID or previous.outputItemID; r.outputLink=previous.outputLink end; outputItem(r); ForeverCraftRecipes[id]=r; count=count+1; scanned[r.profession]=(scanned[r.profession] or 0)+1
 end end end
 local legacyN,legacyP=legacyScan(); if legacyN and legacyN>0 then scanned[legacyP]=math.max(scanned[legacyP] or 0,legacyN) end; if count==0 then return legacyN or 0,legacyP or profession end; local names={}; for n,v in pairs(scanned) do names[#names+1]=n..':'..v end; table.sort(names); return count,table.concat(names,', ')
end

safeScan=function() local ok,n,p=pcall(scan); if not ok then scanStatus:SetText('Scan failed: '..tostring(n):sub(1,55)); return end; if n and n>0 then if f:IsShown() then filter(false) end; scanStatus:SetText('Scanned '..n..' '..(p or '')..' recipes') end; return n,p end
-- Secure, user-clicked profession spell buttons. No direct OpenTradeSkill calls.
local discovery={status='Select a profession from the dropdown',serial=0}

-- Visual-only suppression: keep the native frame shown and its data source alive.
-- A see-through window still catches mouse clicks, so it is also parked off screen.
-- Its own position is remembered and put back when it is shown again.
local nativeSession=false
local nativeFrames={}
local function savePoints(frame)
 local points={}
 for k=1,(frame:GetNumPoints() or 0) do points[k]={frame:GetPoint(k)} end
 return points
end
local function restoreNative()
 for frame,saved in pairs(nativeFrames) do
  pcall(frame.SetAlpha,frame,saved.alpha)
  if saved.points and #saved.points>0 then
   pcall(function()
    frame:ClearAllPoints()
    for _,p in ipairs(saved.points) do frame:SetPoint(unpack(p)) end
    frame:SetClampedToScreen(saved.clamped)
   end)
  end
 end
 nativeFrames={}
end
local function suppressNative()
 if not nativeSession or not f:IsShown() or not ForeverCraftDB or ForeverCraftDB.showNative then restoreNative(); return end
 if InCombatLockdown and InCombatLockdown() then return end
 for _,name in ipairs({'ProfessionsFrame','TradeSkillFrame'}) do
  local frame=_G[name]
  if frame and frame.GetAlpha and frame.SetAlpha then
   local saved=nativeFrames[frame]
   if not saved then saved={alpha=frame:GetAlpha(),clamped=frame:IsClampedToScreen()}; nativeFrames[frame]=saved end
   if frame:GetAlpha()~=0 then frame:SetAlpha(0) end
   -- The game re-lays out its windows when others open; park it again each time.
   local x=frame:GetRight()
   if frame:IsShown() and (frame:GetNumPoints() or 0)>0 and (not x or x>-100) then
    saved.points=savePoints(frame)
    pcall(function() frame:SetClampedToScreen(false); frame:ClearAllPoints(); frame:SetPoint('TOPRIGHT',UIParent,'TOPLEFT',-4000,0) end)
   end
  end
 end
end
local nativeToggle=cb(left,'Native UI',78,315,-125,function()
 ForeverCraftDB.showNative=not ForeverCraftDB.showNative
 if ForeverCraftDB.showNative then restoreNative() else nativeSession=true; suppressNative() end
end)
nativeToggle:SetSize(88,18); nativeToggle:ClearAllPoints(); nativeToggle:SetPoint('TOPRIGHT',left,'TOPRIGHT',-12,-123)
local function updateNativeToggle()
 nativeToggle:SetText(ForeverCraftDB and ForeverCraftDB.showNative and 'Hide native' or 'Show native')
end
nativeToggle:HookScript('OnClick',updateNativeToggle)
f:HookScript('OnShow',updateNativeToggle)
-- Close only the native windows we suppressed, before restoring their opacity.
-- Leave explicitly visible native windows alone. Never force a protected close in combat.
f:HookScript('OnHide',function()
 local owned=nativeSession and ForeverCraftDB and not ForeverCraftDB.showNative
 nativeSession=false
 if owned and not (InCombatLockdown and InCombatLockdown()) then
  -- Close through the game's window manager so its layout stays correct.
  for frame in pairs(nativeFrames) do
   if frame:IsShown() then if HideUIPanel then pcall(HideUIPanel,frame) else pcall(frame.Hide,frame) end end
  end
 end
 restoreNative()
end)
-- Catch frames that are created lazily by the native profession loader.
local nativeWatch=CreateFrame('Frame')
nativeWatch:RegisterEvent('ADDON_LOADED')
nativeWatch:SetScript('OnEvent',function() if nativeSession then suppressNative() end end)
nativeWatch:SetScript('OnUpdate',function()
 if nativeSession and f:IsShown() and ForeverCraftDB and not ForeverCraftDB.showNative then suppressNative() end
end)

-- Each dropdown entry is its own secure spell button, not a proxy click.
local professionButtons={}
-- In the combined library, use a separate secure activation click before crafting.
-- Never auto-craft from a delayed callback or change the combined filter.
local loadButton=CreateFrame('Button',nil,craft,'SecureActionButtonTemplate,SecureHandlerStateTemplate,UIPanelButtonTemplate')
loadButton:SetSize(155,24); loadButton:SetPoint('BOTTOMLEFT',craft,'BOTTOMLEFT',162,13)
loadButton:SetFrameLevel(craftButton:GetFrameLevel()+2); loadButton:RegisterForClicks('AnyUp','AnyDown'); loadButton:Hide()
loadButton:SetAttribute('_onstate-combat',[[ if newstate == 'combat' then self:SetAttribute('type',nil); self:Hide() else self:SetAttribute('type','spell') end ]])
if RegisterStateDriver then RegisterStateDriver(loadButton,'combat','[combat] combat; normal') end
local function scanSoon() if C_Timer and C_Timer.After then C_Timer.After(.5,safeScan); C_Timer.After(2,safeScan) else safeScan() end end
loadButton:HookScript('PreClick',function() nativeSession=true; suppressNative() end)
loadButton:HookScript('PostClick',function(self,_,down)
 if down then return end
 discovery.status='Secure recipe activation: '..(self.profession or '?'); discovery.blocked=false
 nativeSession=true; suppressNative(); scanStatus:SetText('Loading '..(self.profession or 'profession')..'; then click Craft')
 scanSoon()
end)
loadButton:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_CURSOR'); GameTooltip:SetText('Load '..(self.profession or 'profession')..' before crafting'); GameTooltip:Show() end)
loadButton:SetScript('OnLeave',hideRecipeTooltip)
-- Offer the load click whenever the selected recipe's profession is not the open one,
-- whatever the filter and whether or not the bags already hold the materials.
updateLoadButton=function(action,r)
 if inCombat() then return end
 local name=r and r.profession
 local spell=action=='load' and name and activeProfession()~=name and professionSpell(name)
 if spell then
  loadButton.profession=name
  if loadButton:GetAttribute('spell')~=spell then loadButton:SetAttribute('spell',spell) end
  if loadButton:GetAttribute('type')~='spell' then loadButton:SetAttribute('type','spell') end
  loadButton:SetText('Load '..name); loadButton:Show()
 elseif loadButton:IsShown() then loadButton:Hide() end
end
local function selectProfession(name)
 prof=name; profButton:SetText(name=='All' and 'All professions' or name)
 if profMenu and not inCombat() then profMenu:Hide() end
 filter(true)
end
buildProfessionMenu=function()
 if InCombatLockdown and InCombatLockdown() then return end
 if not profMenu then
  profMenu=CreateFrame('Frame',nil,f,'BackdropTemplate'); profMenu:SetFrameStrata('TOOLTIP'); profMenu:SetPoint('TOPLEFT',profButton,'BOTTOMLEFT',0,-2)
  profMenu:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); profMenu:SetBackdropColor(.08,.09,.12,1); profMenu:SetBackdropBorderColor(.7,.58,.32,1); profMenu:Hide()
 end
 local known=learnedProfessions(); local list={}
 for name in pairs(known) do if name~='Other recipes' then list[#list+1]=name end end
 table.sort(list); table.insert(list,1,'All'); if known['Other recipes'] then list[#list+1]='Other recipes' end
 for _,button in pairs(professionButtons) do button:Hide() end
 local active=activeProfession()
 local totals={}; for _,r in pairs(ForeverCraftRecipes or {}) do if r.profession then totals[r.profession]=(totals[r.profession] or 0)+1 end; totals.All=(totals.All or 0)+1 end
 for i,name in ipairs(list) do
  local spell=name~='All' and name~='Other recipes' and professionSpell(name) or nil
  local key=name..(spell and '#secure' or '#plain')
  local button=professionButtons[key]
  if not button then
   if spell then
    button=CreateFrame('Button',nil,profMenu,'SecureActionButtonTemplate')
    button:SetNormalFontObject('GameFontHighlight'); button:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
    button:RegisterForClicks('AnyUp','AnyDown')
    button:HookScript('PreClick',function() nativeSession=true; suppressNative() end)
    button:HookScript('PostClick',function(self,_,down)
     if down then return end
     discovery.status='Secure dropdown: '..self.profession; discovery.blocked=false; nativeSession=true; suppressNative()
     selectProfession(self.profession)
     scanSoon()
    end)
   else
    button=cb(profMenu,'',205,3,-3,function(self) selectProfession(self.profession) end)
   end
   button.profession=name; professionButtons[key]=button
  end
  if spell then
   if button:GetAttribute('spell')~=spell then button:SetAttribute('spell',spell) end
   -- Casting the spell of the profession that is already open would close its window.
   button:SetAttribute('type',active~=name and 'spell' or nil)
  end
  button:SetSize(205,24); button:ClearAllPoints(); button:SetPoint('TOPLEFT',3,-3-(i-1)*25)
  button:SetText((name=='All' and 'All professions' or name)..' ('..(totals[name] or 0)..')'); button:Show()
 end
 profMenu:SetSize(211,#list*25+6)
end
local openWatch=CreateFrame('Frame')
for _,e in ipairs({'ADDON_ACTION_BLOCKED','ADDON_ACTION_FORBIDDEN','PLAYER_REGEN_ENABLED','SKILL_LINES_CHANGED','SPELLS_CHANGED','TRADE_SKILL_SHOW','TRADE_SKILL_CLOSE'}) do pcall(openWatch.RegisterEvent,openWatch,e) end
openWatch:SetScript('OnEvent',function(_,event,addon,action)
 if event=='SKILL_LINES_CHANGED' or event=='SPELLS_CHANGED' then roster=nil end
 if event=='PLAYER_REGEN_ENABLED' or event=='SKILL_LINES_CHANGED' or event=='SPELLS_CHANGED' or event=='TRADE_SKILL_SHOW' or event=='TRADE_SKILL_CLOSE' then
  -- Keep each dropdown entry's cast in step with which profession is open.
  if f:IsShown() then if C_Timer and C_Timer.After then C_Timer.After(0,buildProfessionMenu) else buildProfessionMenu() end end
  return
 end
 if addon=='ForeverCalc' or addon=='ForeverCraft' then discovery.blocked=true; discovery.status=event..' '..tostring(action); scanStatus:SetText('Profession action blocked; use spellbook') end
end)
search:SetScript('OnTextChanged',function() filter(true) end); qty:SetScript('OnTextChanged',refresh)
local tab1,tab2
mode=function(on) if waitForCombat(function() mode(on) end,'the tab will switch when combat ends.') then return end; refreshKey=nil; craft:SetShown(on); display:SetShown(not on); status:SetShown(not on); for _,b in ipairs(buttons) do if b~=themeButton and b~=tab1 and b~=tab2 then b:SetShown(not on) end end; if on then display:ClearFocus(); refresh() else qty:ClearFocus(); copy:ClearFocus() end end
 tab1=button('Crafting Calc',150,28,449,-59,function() mode(true) end); tab2=button('Standard Calc',150,28,602,-59,function() mode(false) end); tab1:SetFrameLevel(craft:GetFrameLevel()+2); tab2:SetFrameLevel(craft:GetFrameLevel()+2)
local originalTheme=f.ApplyTheme
local plainBackdrop={bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}
local foreverBackdrop={bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}
function f:ApplyTheme()
 local t=themes[ForeverCraftDB.theme] or themes[1]; local native=t[1]=='Forever'
 self:SetBackdrop(native and foreverBackdrop or plainBackdrop); originalTheme(self)
 for _,p in ipairs({left,craft}) do
  p:SetBackdrop(native and foreverBackdrop or plainBackdrop)
  if native then p:SetBackdropColor(.12,.10,.08,1) elseif t[1]=='Light' then p:SetBackdropColor(.19,.21,.25,1) else p:SetBackdropColor(t[2][1]*.65,t[2][2]*.65,t[2][3]*.65,1) end
  p:SetBackdropBorderColor(unpack(t[4]))
 end
 if self.resizeGrip then self.resizeGrip.lines:SetVertexColor(unpack(t[4])) end
end
-- Height-only resizing; preserve the top-left position and fixed panel widths.
local grip=CreateFrame('Button',nil,f); f.resizeGrip=grip
 grip:SetSize(100,13); grip:SetPoint('BOTTOM',f,'BOTTOM',0,1)
 grip.lines=grip:CreateTexture(nil,'ARTWORK'); grip.lines:SetSize(42,3); grip.lines:SetPoint('CENTER'); grip.lines:SetColorTexture(.72,.61,.42,1)
 grip:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_CURSOR'); GameTooltip:SetText('Drag to resize vertically'); GameTooltip:Show() end)
 grip:SetScript('OnLeave',function() GameTooltip:Hide() end)
 local dragY,dragHeight
 local function maxHeight() return math.max(510,(f:GetTop() or UIParent:GetHeight())-8) end
 function f:RestoreHeight() self:SetHeight(math.max(510,math.min(tonumber(ForeverCraftDB.height) or 510,math.max(510,UIParent:GetHeight()-20)))) end
 local function stopResize(self)
  if not dragY then return end
  dragY=nil; grip:SetScript('OnUpdate',nil); ForeverCraftDB.height=f:GetHeight()
  local p,_,rp,x,y=f:GetPoint(); ForeverCraftDB.position={p,rp,x,y}
 end
 f.StopResize=stopResize
 grip:SetScript('OnMouseDown',function(self,button)
  if button~='LeftButton' or inCombat() then return end
  GameTooltip:Hide(); local scale=f:GetEffectiveScale(); local _,y=GetCursorPosition()
  local xTop,yTop=f:GetLeft(),f:GetTop(); if not xTop or not yTop then return end
  f:ClearAllPoints(); f:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',xTop,yTop)
  dragY=y/scale; dragHeight=f:GetHeight()
  self:SetScript('OnUpdate',function(g)
   if not IsMouseButtonDown('LeftButton') then stopResize(g); return end
   local _,cy=GetCursorPosition(); f:SetHeight(math.max(510,math.min(maxHeight(),dragHeight+dragY-cy/scale)))
  end)
 end)
 grip:SetScript('OnMouseUp',stopResize); grip:SetScript('OnHide',stopResize)

local events=CreateFrame('Frame'); for _,e in ipairs({'TRADE_SKILL_SHOW','TRADE_SKILL_LIST_UPDATE','TRADE_SKILL_DATA_SOURCE_CHANGED','TRADE_SKILL_UPDATE','TRADE_SKILL_DETAILS_UPDATE','SKILL_LINES_CHANGED'}) do pcall(events.RegisterEvent,events,e) end; 
-- Profession events arrive in bursts; one early scan and one late scan cover the whole burst.
local earlyScan,lateScan=false,false
events:SetScript('OnEvent',function()
 if not (C_Timer and C_Timer.After) then safeScan(); return end
 if not earlyScan then earlyScan=true; C_Timer.After(.3,function() earlyScan=false; safeScan() end) end
 if not lateScan then lateScan=true; C_Timer.After(1.5,function() lateScan=false; safeScan() end) end
end)
f:HookScript('OnShow',function() selectedID=selectedID or ForeverCraftDB.selectedID; if not selectedID and ForeverCraftRecipes then selectedID=next(ForeverCraftRecipes) end; mode(true); filter(false) end)
local oldSlash=SlashCmdList.FOREVERCRAFT; SlashCmdList.FOREVERCRAFT=function(msg) local m=msg:lower():match('^%s*(.-)%s*$'); if m=='craft' or m=='math' then f:Show(); mode(m=='craft'); filter(false) else oldSlash(msg) end end

local itemEvents=CreateFrame('Frame'); local pending=false
for _,e in ipairs({'GET_ITEM_INFO_RECEIVED','ITEM_DATA_LOAD_RESULT'}) do pcall(itemEvents.RegisterEvent,itemEvents,e) end
itemEvents:SetScript('OnEvent',function() if pending or not f:IsShown() then return end; pending=true; local function update() pending=false; if f:IsShown() then filter(false) end end; if C_Timer and C_Timer.After then C_Timer.After(.2,update) else update() end end)
f:HookScript('OnHide',function() if profMenu then profMenu:Hide() end end)
f:HookScript('OnShow',function() buildProfessionMenu(); safeScan(); filter(false); if not next(ForeverCraftRecipes or {}) then scanStatus:SetText('Select a profession to load recipes') end end)

-- Watch the native profession window even if switching tabs fires no trade event.
local watcher=CreateFrame('Frame'); local elapsed=0; local lastSignature; local lastScan=0
watcher:SetScript('OnUpdate',function(_,dt)
 elapsed=elapsed+dt; if elapsed<1 then return end; elapsed=0
 local frame=_G.ProfessionsFrame or _G.TradeSkillFrame
 if not frame or not frame:IsShown() then lastSignature=nil; return end
 local api=C_TradeSkillUI or {}; local pi=call(api.GetBaseProfessionInfo) or call(api.GetChildProfessionInfo)
 local name=professionName(pi) or professionName(call(GetTradeSkillLine)) or 'Unknown'
 local ids=call(api.GetAllRecipeIDs); if type(ids)~='table' or not next(ids) then ids=call(api.GetFilteredRecipeIDs) or {} end
 local sig=name..':'..tostring(type(pi)=='table' and pi.skillLevel or '')..':'..#ids..':'..tostring(ids[1])..':'..tostring(ids[#ids])
 local now=GetTime(); if sig~=lastSignature or now-lastScan>=8 then lastSignature=sig; lastScan=now; safeScan() end
end)
local priorSlash=SlashCmdList.FOREVERCRAFT
SlashCmdList.FOREVERCRAFT=function(msg)
 if msg:lower():match('^%s*debug%s*$') then
  local api=C_TradeSkillUI or {}; local pi=call(api.GetBaseProfessionInfo); local child=call(api.GetChildProfessionInfo)
  local ids=call(api.GetAllRecipeIDs); local filtered=call(api.GetFilteredRecipeIDs)
  print('ForeverCraft: base='..tostring(professionName(pi))..' child='..tostring(professionName(child))..' all='..tostring(type(ids)=='table' and #ids or 'unavailable')..' filtered='..tostring(type(filtered)=='table' and #filtered or 'unavailable'))
  local totals={}; for _,r in pairs(ForeverCraftRecipes or {}) do local k=r.profession or 'Unknown'; totals[k]=(totals[k] or 0)+1 end
  for k,v in pairs(totals) do print('ForeverCraft cache: '..k..' = '..v) end
  local groups={}; local seen={}; for _,list in pairs({all=ids,filtered=filtered}) do if type(list)=='table' then for _,id in pairs(list) do if not seen[id] then seen[id]=true; local ri=call(api.GetRecipeInfo,id); if ri and ri.learned then local n=recipeProfession(id,ri) or 'Unclassified'; groups[n]=(groups[n] or 0)+1 end end end end end; for n,v in pairs(groups) do print('ForeverCraft API learned: '..n..' = '..v) end
  print('ForeverCraft native: session='..tostring(nativeSession)..' showNative='..tostring(ForeverCraftDB.showNative)..' suppressed='..tostring(next(nativeFrames)~=nil))
  print('ForeverCraft discovery: '..discovery.status..' blocked='..tostring(discovery.blocked)..' selected='..prof)
  roster=nil; for _,p in ipairs(professions()) do print('ForeverCraft profession: '..p.name..' skillLine='..tostring(p.skillLine)..' rank='..tostring(p.rank)..' spell='..tostring(professionSpell(p.name))..(activeProfession()==p.name and ' (open)' or '')) end
  local known={}; for name in pairs(learnedProfessions()) do known[#known+1]=name end; table.sort(known); print('ForeverCraft known professions: '..(#known>0 and table.concat(known,', ') or 'none detected'))
  print('ForeverCraft probe: OpenTradeSkill='..type(api.OpenTradeSkill)..' legacy='..type(GetNumTradeSkills)..' legacyLine='..tostring((call(GetTradeSkillLine))))
  if type(filtered)=='table' then for i=1,math.min(3,#filtered) do local ri=call(api.GetRecipeInfo,filtered[i]); if ri then print('ForeverCraft filtered: '..tostring(ri.name)..' / '..tostring((recipeProfession(filtered[i],ri)))..' learned='..tostring(ri.learned)..' difficulty='..tostring(ri.relativeDifficulty)) end end end
  local sample=(type(filtered)=='table' and filtered[1]) or (type(ids)=='table' and ids[1]) or (type(filtered)=='table' and filtered[1]); local info=sample and call(api.GetRecipeInfo,sample)
  if info then print('ForeverCraft sample: '..tostring(info.name)..' difficulty='..tostring(info.relativeDifficulty)..' learned='..tostring(info.learned)..' canSkillUp='..tostring(info.canSkillUp)) end
 elseif not waitForCombat(function() priorSlash(msg) end,f:IsShown() and 'the window will update when combat ends.' or 'the window will open when combat ends.') then priorSlash(msg) end
end

local craftUpdates=CreateFrame('Frame'); craftUpdates:RegisterEvent('BAG_UPDATE_DELAYED'); craftUpdates:SetScript('OnEvent',function() inventory={}; if f:IsShown() then filter(false) end end)
local craftPoll=0; craftUpdates:SetScript('OnUpdate',function(_,dt) if not f:IsShown() then return end; craftPoll=craftPoll+dt; if craftPoll>=0.5 then craftPoll=0; updateCraftButton(); updateTracking() end end)
