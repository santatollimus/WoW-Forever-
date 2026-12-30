local A=ABR
local bars,buttons={},{}
local defaults={
 {name='Action bar 1',x=750,y=1010,count=12,cols=12,size=32.11645746164576,gap=2.552301255230123,edge='#8b7954',alpha=100,keys=true,cool=true,glow=true,visible=true,base=0,prefix='ACTIONBUTTON'},
 {name='Action bar 2',x=750,y=979,count=12,cols=12,size=32.11645746164576,gap=2.552301255230123,edge='#8b7954',alpha=100,keys=true,cool=true,glow=true,visible=true,base=60,prefix='MULTIACTIONBAR1BUTTON'},
 {name='Action bar 3',x=750,y=948,count=12,cols=12,size=32,gap=2.552301255230123,edge='#8b7954',alpha=100,keys=true,cool=true,glow=true,visible=true,base=48,prefix='MULTIACTIONBAR2BUTTON'},
 {name='Utility bar',x=250,y=562,count=8,cols=8,size=24,gap=3,edge='#555967',alpha=100,keys=false,cool=false,glow=false,visible=false,base=24,prefix=''},
}
local settings={enabled=true,pulseCycle=.35,pulseExpansion=4,sparkleIntensity=20,animationStyle='smooth',animateIcon=true,rotation=0,combatOnly=true,readyPulse=true,procPulse=true,hideUnavailable=true,animateSpells=true,animateSpellMacros=true,animateItems=false,animateItemMacros=false,animateUnknown=false,color='#ffe4a0',hideOutOfCombat=true,revealCursor=true,revealCtrl=true,particleCount=12,particleSize=100,twinkleSpeed=2.9,lootModelSize=200,showBorders=false,showEmptySlots=false,editOutlines=true,borderThickness=1}
local function init()
 ABRDB.action=type(ABRDB.action)=='table' and ABRDB.action or {};local d=ABRDB.action
 for k,v in pairs(settings) do if d[k]==nil then d[k]=v end end
 d.bars=type(d.bars)=='table' and d.bars or {};for i,base in ipairs(defaults) do d.bars[i]=type(d.bars[i])=='table' and d.bars[i] or {};for k,v in pairs(base) do if d.bars[i][k]==nil then d.bars[i][k]=v end end end
 d.overrides=type(d.overrides)=='table' and d.overrides or {}
 d.actionOverrides=type(d.actionOverrides)=='table' and d.actionOverrides or {}
 return d
end
local function api(name) return (C_ActionBar and C_ActionBar[name]) or _G[name] end
local function call(name,...) return A.safe(api(name),...) end
local function public(v) return A.public(v) end
local function bool(v) if public(v) and type(v)=='boolean' then return v end;if public(v) and type(v)=='number' then return v~=0 end end
local function number(v) if public(v) and type(v)=='number' then return v end end
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,tonumber(v) or lo)) end
local function makeTexture(f,layer) local t=f:CreateTexture(nil,layer);return t end
local function slot(b) return b:GetAttribute('action') end
local function special() return bool(call('HasVehicleActionBar')) or bool(call('HasOverrideActionBar')) or bool(call('HasTempShapeshiftActionBar')) or bool(call('IsPossessBarVisible')) end
local function cooldown(b,s)
 local a,d,e,m=call('GetActionCooldown',s)
 local active,known
 if public(a) and type(a)=='table' then
  local info=a;active=bool(info.isActive);known=active~=nil
  a,d,e,m=info.startTime,info.duration,info.isEnabled,info.modRate
 end
 if number(a) and number(d) then active=a>0 and d>0 and a+d>GetTime();known=true end
 local charges=call('GetActionCharges',s)
 if public(charges) and type(charges)=='table' then local n=number(charges.currentCharges);if n and n>0 then active=false;known=true end end
 -- Do not restart an identical sweep every visual poll.
 local start,duration,rate=number(a),number(d),number(m) or 1
 if b.cdSlot~=s then b.cdSlot=s;b.cdStart=nil;b.cdDuration=nil;b.cdRate=nil;b.cdApplied=false;A.safe(b.cooldown.Clear,b.cooldown) end
 if b.config.cool and start and duration and start>0 and duration>0 and start+duration>GetTime() then
  if not b.cdApplied or b.cdStart~=start or b.cdDuration~=duration or b.cdRate~=rate then
   local ok=pcall(b.cooldown.SetCooldown,b.cooldown,start,duration,rate)
   if ok then b.cdStart=start;b.cdDuration=duration;b.cdRate=rate;b.cdApplied=true end
  end
 elseif not b.config.cool or (start and duration) then
  if b.cdApplied then A.safe(b.cooldown.Clear,b.cooldown);b.cdApplied=false end
 end
 -- Unknown values do not repeatedly clear a previously started cooldown.

 return active,known
end
local function classify(s)
 local kind,id,sub=A.safe(GetActionInfo,s)
 if not public(kind) or kind==nil then kind,id,sub=call('GetActionInfo',s) end
 if not public(kind) then return 'unknown' end
 if kind=='spell' then return 'spell',id end
 if kind=='item' then return 'item',id end
 if kind=='macro' and public(sub) then
  if sub=='spell' then return 'spellmacro',id end
  if sub=='item' then return 'itemmacro',id end
 end
 return 'unknown'
end
local function proc(id)
 if not public(id) or type(id)~='number' then return false end
 local fn=(C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
 return bool(A.safe(fn,id))==true
end
local function identity(s,kind,id)
 if kind=='spellmacro' or kind=='itemmacro' or kind=='unknown' then
  local name=A.safe(GetActionText,s)
  if public(name) and type(name)=='string' and name~='' then return kind..':'..name..':'..(public(id) and type(id)=='number' and tostring(id) or '') end
 end
 if public(id) and type(id)=='number' then return kind..':'..id end
end
local function mode(d,s,kind,id)
 local key=identity(s,kind,id)
 return (key and d.actionOverrides[key]) or d.overrides[tostring(s)] or 'default',key
end
local function eligible(d,kind,override,isproc)
 if override=='never' then return false end
 if override=='ready' then return true end
 if override=='proc' then return isproc end
 return (kind=='spell' and d.animateSpells) or (kind=='spellmacro' and d.animateSpellMacros) or (kind=='item' and d.animateItems) or (kind=='itemmacro' and d.animateItemMacros) or (kind=='unknown' and d.animateUnknown)
end
local function reveal(d)
 if A.edit then return true end
 if A.combat() then return false end
 local k=A.safe(GetCursorInfo)
 return (d.revealCtrl and IsControlKeyDown()) or (d.revealCursor and public(k) and (k=='spell' or k=='item' or k=='macro' or k=='action' or k=='mount' or k=='petaction' or k=='flyout'))
end
-- Native loot particle model confirmed by the user's Forever client probe.
-- Only the unprotected visual child is modified; secure hitboxes stay fixed.
local LOOT_MODEL_ID=165434
local function updateLootModel(b,d)
 local m=b.lootModel
 if not m then return end
 local size=b.visual:GetWidth()*clamp(d.lootModelSize,100,600)/100
 if b.lootSize~=size then m:SetSize(size,size);b.lootSize=size end
 if not b.lootLoaded then
  if m.ClearModel then A.safe(m.ClearModel,m) end
  local ok,err=pcall(m.SetModel,m,LOOT_MODEL_ID)
  if not ok then
   if not A.lootModelError then A.lootModelError=true;A.say('Native loot model: '..tostring(err)) end
   return
  end
  b.lootLoaded=true
 end
 b.spark:SetAlpha(clamp(d.sparkleIntensity,0,100)/100)
end
local function updateButton(b)
 local d=ABRDB.action;local c=b.config;local s=slot(b)
 local has=bool(call('HasAction',s));local icon=call('GetActionTexture',s)
 if has==nil and public(icon) then has=icon~=nil end
 if has==false then b.icon:SetTexture(nil) else pcall(b.icon.SetTexture,b.icon,icon) end
 local usable=bool(call('IsUsableAction',s));local range=bool(call('IsActionInRange',s,'target'))
 local harmful=bool(call('IsHarmfulAction',s));local attackable=bool(A.safe(UnitCanAttack,'player','target'))
 local cd,known=cooldown(b,s)
 local blocked=usable==false or range==false or cd==true or (harmful==true and attackable==false)
 local ready=has==true and usable==true and not blocked and known
 local kind,id=classify(s);local isproc=proc(id);local override=mode(d,s,kind,id)
 local actionable=eligible(d,kind,override,true)
 local revealing=reveal(d)
 local show=(revealing and (c.visible or A.edit)) or (c.visible and (not d.enabled or not d.hideOutOfCombat or A.combat()) and (not d.enabled or not d.hideUnavailable or not actionable or (has~=false and not blocked) or (has==false and d.showEmptySlots)) and (has~=false or d.showEmptySlots))
 if not revealing and has==false and not d.showEmptySlots then show=false end
 b.visual:SetShown(show);
 local outline=(revealing and d.editOutlines) or (d.showBorders and d.borderThickness>0)
 local thickness=math.min(math.max(0,tonumber(d.borderThickness) or 1),c.size/2)*math.min(A.scale(),A.scaleY())
 if revealing and d.editOutlines then thickness=math.max(1,thickness) end
 for j,t in ipairs(b.edges) do if j<=2 then t:SetHeight(math.max(.01,thickness)) else t:SetWidth(math.max(.01,thickness)) end;t:SetShown(outline) end
 b.back:SetShown(outline or has==false or revealing);b.key:SetShown(c.keys and (has~=false or revealing or d.showEmptySlots));b.visual:SetAlpha(c.alpha/100);b.icon:SetDesaturated(usable==false or range==false or (harmful==true and attackable==false))
 local showCooldown=c.cool and has~=false and b.cdApplied==true
 if b.cooldown:IsShown()~=showCooldown then b.cooldown:SetShown(showCooldown) end;b.count:SetText('')
 local count=call('GetActionDisplayCount',s);if public(count) and count~=nil then b.count:SetText(count) else local n=number(call('GetActionCount',s));if n and n>1 then b.count:SetText(n) end end
 b.pulsing=show and not revealing and d.enabled and c.glow and (not d.combatOnly or A.combat()) and ready and eligible(d,kind,override,isproc) and ((isproc and d.procPulse) or (not isproc and d.readyPulse)) and GetTime()>(b.popUntil or 0)
 if b.pulsing and b.visual:IsVisible() then updateLootModel(b,d) end;b.spark:SetShown(b.pulsing and b.lootLoaded==true);if not b.pulsing then b.visual:SetScale(1);b.spark:SetScale(1) end
end
local pageSnippet=[=[
 local page=tonumber(newstate) or 1
 for i=1,12 do local b=self:GetFrameRef('button'..i);if b then b:SetAttribute('action',(page-1)*12+i) end end
]=]
local function createButton(parent,row,i)
 local b=CreateFrame('Button','ABRAction'..row..'_'..i,parent,'SecureActionButtonTemplate');b:RegisterForClicks('AnyDown','AnyUp');b:SetAttribute('type','action');b:SetAttribute('type2','none');b:SetAttribute('ctrl-type1','none');b:SetAttribute('action',defaults[row].base+i);b:RegisterForDrag('LeftButton')
 b.config=ABRDB.action.bars[row];b.row=row;b.index=i
 local v=CreateFrame('Frame',nil,b);v:SetPoint('CENTER',b,'CENTER');v:SetSize(44,44);v:EnableMouse(false);b.visual=v
 b.back=makeTexture(v,'BACKGROUND');b.back:SetAllPoints();b.back:SetColorTexture(.06,.06,.08,1)
 b.icon=makeTexture(v,'ARTWORK');b.icon:SetPoint('TOPLEFT',2,-2);b.icon:SetPoint('BOTTOMRIGHT',-2,2);b.icon:SetTexCoord(.07,.93,.07,.93)
 b.edges={};for j=1,4 do local t=makeTexture(v,'OVERLAY');b.edges[j]=t;if j==1 then t:SetPoint('TOPLEFT');t:SetPoint('TOPRIGHT');t:SetHeight(1) elseif j==2 then t:SetPoint('BOTTOMLEFT');t:SetPoint('BOTTOMRIGHT');t:SetHeight(1) elseif j==3 then t:SetPoint('TOPLEFT');t:SetPoint('BOTTOMLEFT');t:SetWidth(1) else t:SetPoint('TOPRIGHT');t:SetPoint('BOTTOMRIGHT');t:SetWidth(1) end end
 b.cooldown=CreateFrame('Cooldown',nil,v,'CooldownFrameTemplate');b.cooldown:SetAllPoints(b.icon);A.safe(b.cooldown.SetReverse,b.cooldown,false);A.safe(b.cooldown.SetSwipeColor,b.cooldown,0,0,0,.65);A.safe(b.cooldown.SetDrawEdge,b.cooldown,false);A.safe(b.cooldown.SetDrawBling,b.cooldown,false)
 b.spark=CreateFrame('Frame',nil,v);b.spark:SetAllPoints();b.spark:EnableMouse(false)
 local m=CreateFrame('PlayerModel',nil,b.spark);m:SetPoint('CENTER',b.spark,'CENTER');m:SetSize(132,132);m:SetFrameLevel(b.spark:GetFrameLevel()+1);m:EnableMouse(false);b.lootModel=m
 b.spark:SetScript('OnHide',function()
  b.lootLoaded=false
  if m.ClearModel then A.safe(m.ClearModel,m) end
 end)
 b.spark:Hide()
 local text=CreateFrame('Frame',nil,v);text:SetAllPoints();text:SetFrameLevel(b.spark:GetFrameLevel()+2);text:EnableMouse(false)
 b.key=text:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');b.key:SetPoint('TOPRIGHT',-2,-2);b.key:SetTextColor(1,1,1);b.count=text:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');b.count:SetPoint('BOTTOMRIGHT',-2,2)
 b:SetScript('OnEnter',function(self) if self.visual:IsShown() and not A.edit then GameTooltip:SetOwner(self,'ANCHOR_RIGHT');A.safe(GameTooltip.SetAction,GameTooltip,slot(self));GameTooltip:Show() end end);b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:SetScript('OnDragStart',function(self) if not A.combat() and (A.edit or IsControlKeyDown()) then A.safe(PickupAction,slot(self)) end end)
 local function place(self) if not A.combat() then local kind=GetCursorInfo();if kind then A.safe(PlaceAction or api('PutActionInSlot'),slot(self)) end end end
 b:SetScript('OnReceiveDrag',place)
 b:HookScript('PostClick',function(self,mouse) if A.edit and mouse=='RightButton' and not A.combat() then if A.configureAction then A.configureAction(slot(self)) end;return end;self.popUntil=GetTime()+.25;self.pulsing=false;self.visual:SetScale(1);self.spark:Hide() end)
 buttons[#buttons+1]=b;return b
end
local function shortKey(key)
 if not key then return '' end
 local k=key:upper():gsub('SHIFT%-','S-'):gsub('CTRL%-','C-'):gsub('ALT%-','A-'):gsub('META%-','M-')
 k=k:gsub('MOUSE BUTTON%s*(%d+)','M%1'):gsub('BUTTON(%d+)','M%1'):gsub('MOUSEWHEELUP','MWU'):gsub('MOUSEWHEELDOWN','MWD'):gsub('NUMPAD','N'):gsub('SPACE','SPC'):gsub('PAGEUP','PGUP'):gsub('PAGEDOWN','PGDN')
 return k
end
-- Native buttons show Blizzard's own keybind labels; nothing to refresh here.
local function bindings() end
A.refreshActionBindings=bindings
local guideRows={actionrow1=1,actionrow2=2,actionrow3=3,e48=4}
local guideSnapshot={}
local function bounds(c) local n=math.floor(clamp(c.count,1,12));local cols=math.floor(clamp(c.cols,1,n));local size=clamp(c.size,8,100);local gap=clamp(c.gap,0,20);return cols*(size+gap)-gap,math.ceil(n/cols)*(size+gap)-gap end
local function syncGuides()
 if not ABRDB.elements then return end
 local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
 for id,row in pairs(guideRows) do local c=ABRDB.action.bars[row];local d=ABRDB.elements[id];d.label=A.defaults[id].label;d.text=A.defaults[id].text;local w,h=bounds(c);d.x,d.y,d.w,d.h=c.x,c.y,w,h;d.opacity=c.alpha/100;d.border=c.edge;d.visible=c.visible;d.font=c.keyFont or 10;d.color=c.keyColor or '#ffffff';guideSnapshot[id]=A.copy(d)
 if row<=3 then minX=math.min(minX,c.x);minY=math.min(minY,c.y);maxX=math.max(maxX,c.x+w);maxY=math.max(maxY,c.y+h) end end
 local d=ABRDB.elements.e47;d.label=A.defaults.e47.label;d.text=A.defaults.e47.text;d.x,d.y,d.w,d.h=minX,minY,maxX-minX,maxY-minY;guideSnapshot.e47=A.copy(d)
end
function A.applyActionGuide(id)
 if not A.actionBuilt or A.combat() or not guideSnapshot[id] then return end
 local d,old=ABRDB.elements[id],guideSnapshot[id];local row=guideRows[id];local changed=false
 for _,k in ipairs({'x','y','w','h','opacity','border','visible','font','color'}) do if d[k]~=old[k] then changed=true end end
 if not changed then return end
 local function style(c) if d.opacity~=old.opacity then c.alpha=d.opacity*100 end;if d.border~=old.border then c.edge=d.border end;if d.visible~=old.visible then c.visible=d.visible end;if d.font~=old.font then c.keyFont=d.font end;if d.color~=old.color then c.keyColor=d.color end end
 if row then local c=ABRDB.action.bars[row];local n=math.floor(clamp(c.count,1,12));local cols=math.floor(clamp(c.cols,1,n));local nr=math.ceil(n/cols);c.x,c.y=d.x,d.y
 if d.w~=old.w or d.h~=old.h then local a=d.w~=old.w and (d.w-(cols-1)*c.gap)/cols or nil;local b=d.h~=old.h and (d.h-(nr-1)*c.gap)/nr or nil;c.size=clamp(a and b and math.min(a,b) or a or b,8,100) end;style(c)
 elseif id=='e47' then local sx=d.w/ math.max(1,old.w);local sy=d.h/math.max(1,old.h);local factor=d.w==old.w and sy or d.h==old.h and sx or math.min(sx,sy);for i=1,3 do local c=ABRDB.action.bars[i];c.x=d.x+(c.x-old.x)*factor;c.y=d.y+(c.y-old.y)*factor;c.size=clamp(c.size*factor,8,100);c.gap=clamp(c.gap*factor,0,20);style(c) end end
 A.applyActions()
end
-- Native action buttons (same method as Beardley's Diablo Orbs): ABR places and scales
-- Blizzard's own buttons instead of hiding Blizzard's bars and drawing its own.
-- Paging, vehicles/override bars, cooldowns, keybinds and clicks all stay native.
local nativeRows={'ActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton'}
local function hideNativeArt()
 local m=MainActionBar;if not m then return end
 if m.BorderArt then m.BorderArt:SetAlpha(0) end
 if m.EndCaps then m.EndCaps:SetAlpha(0) end
 for _,pool in ipairs({m.HorizontalDividersPool,m.VerticalDividersPool}) do
  if pool and pool.EnumerateActive then for div in pool:EnumerateActive() do div:Hide() end end
 end
end
local function placeNative(row,c,sx,sy,k)
 local prefix=nativeRows[row];if not prefix then return end
 local cols=math.floor(clamp(c.cols,1,12));local size=clamp(c.size,8,100)*k;local gap=clamp(c.gap,0,20)*k
 local ui=UIParent:GetEffectiveScale()
 for i=1,12 do
  local b=_G[prefix..i];local base=b and b:GetWidth()
  if b and base and base>0 then
   local parent=b:GetParent();local pe=parent and parent:GetEffectiveScale() or ui
   local scale=size*ui/(base*pe);b:SetScale(scale)
   local eff=pe*scale
   local ox=(c.x*sx+((i-1)%cols)*(size+gap))*ui/eff
   local oy=(c.y*sy+math.floor((i-1)/cols)*(size+gap))*ui/eff
   b:ClearAllPoints();b:SetPoint('TOPLEFT',UIParent,'TOPLEFT',ox,-oy)
   b.ignoreFramePositionManager=true
  end
 end
 if row==1 then
  local pn=MainActionBar and MainActionBar.ActionBarPageNumber;local last=_G[prefix..cols]
  if pn and last then pn:ClearAllPoints();pn:SetPoint('LEFT',last,'RIGHT',6,0) end
 end
end

-- Visual extras on native buttons: overlay frames parented to UIParent and anchored to each
-- Blizzard button. They never modify the button, never take the mouse, and only draw:
-- custom borders, ready/proc pulse (a pulsing copy of the icon) and loot sparkles.
local function cdActive(s)
 local a,dur=call('GetActionCooldown',s)
 if public(a) and type(a)=='table' then local info=a;local on=bool(info.isActive);if on~=nil then return on end;a,dur=info.startTime,info.duration end
 if number(a) and number(dur) then return a>0 and dur>1.5 and a+dur>GetTime() end
end
local function createOverlay(native,row)
 local o=CreateFrame('Frame',nil,UIParent);o:SetAllPoints(native);o:EnableMouse(false);o.native=native;o.config=ABRDB.action.bars[row];o.row=row
 local v=CreateFrame('Frame',nil,o);v:SetPoint('CENTER',o,'CENTER');v:SetSize(36,36);v:EnableMouse(false);o.visual=v
 o.icon=makeTexture(v,'ARTWORK');o.icon:SetAllPoints();o.icon:SetTexCoord(.07,.93,.07,.93);o.icon:Hide()
 o.edges={};for j=1,4 do local t=makeTexture(o,'OVERLAY');o.edges[j]=t;if j==1 then t:SetPoint('TOPLEFT');t:SetPoint('TOPRIGHT') elseif j==2 then t:SetPoint('BOTTOMLEFT');t:SetPoint('BOTTOMRIGHT') elseif j==3 then t:SetPoint('TOPLEFT');t:SetPoint('BOTTOMLEFT') else t:SetPoint('TOPRIGHT');t:SetPoint('BOTTOMRIGHT') end;t:Hide() end
 o.spark=CreateFrame('Frame',nil,v);o.spark:SetAllPoints();o.spark:EnableMouse(false)
 local m=CreateFrame('PlayerModel',nil,o.spark);m:SetPoint('CENTER',o.spark,'CENTER');m:SetSize(132,132);m:EnableMouse(false);o.lootModel=m
 o.spark:SetScript('OnHide',function() o.lootLoaded=false;if m.ClearModel then A.safe(m.ClearModel,m) end end)
 o.spark:Hide()
 buttons[#buttons+1]=o;return o
end
local function updateOverlay(o)
 local d=ABRDB.action;local c=o.config;local b=o.native
 local visible=b:IsVisible()
 if not visible then o:Hide();o.pulsing=false;return end
 o:Show()
 o:SetFrameStrata(b:GetFrameStrata());o:SetFrameLevel(b:GetFrameLevel()+10)
 local w=o:GetWidth();if w and w>0 and o.visualSize~=w then o.visual:SetSize(w,w);o.visualSize=w end
 local s=b.action;if not public(s) or type(s)~='number' then o.pulsing=false;o.icon:Hide();o.spark:Hide();return end
 local has=bool(call('HasAction',s));local icon=call('GetActionTexture',s)
 if has==nil and public(icon) then has=icon~=nil end
 -- Borders
 local outline=d.showBorders and (tonumber(d.borderThickness) or 0)>0 and has~=false
 local thickness=math.min(math.max(0,tonumber(d.borderThickness) or 1),w/2)
 for j,t in ipairs(o.edges) do if j<=2 then t:SetHeight(math.max(.01,thickness)) else t:SetWidth(math.max(.01,thickness)) end;t:SetColorTexture(A.rgb(c.edge));t:SetShown(outline) end
 -- Ready / proc pulse
 local usable=bool(call('IsUsableAction',s));local range=bool(call('IsActionInRange',s,'target'))
 local harmful=bool(call('IsHarmfulAction',s));local attackable=bool(A.safe(UnitCanAttack,'player','target'))
 local cd=cdActive(s)
 local ready=has==true and usable==true and range~=false and cd==false and not (harmful==true and attackable==false)
 local kind,id=classify(s);local isproc=proc(id);local override=mode(d,s,kind,id)
 o.pulsing=d.enabled and c.glow and (not d.combatOnly or A.combat()) and ready and eligible(d,kind,override,isproc) and ((isproc and d.procPulse) or (not isproc and d.readyPulse))
 if o.pulsing then pcall(o.icon.SetTexture,o.icon,icon);o.icon:Show();o.visual:SetAlpha(1) else o.icon:Hide() end
 if o.pulsing and o.visual:IsVisible() then updateLootModel(o,d) end
 o.spark:SetShown(o.pulsing and o.lootLoaded==true)
 if not o.pulsing then o.visual:SetScale(1);o.spark:SetScale(1) end
end

-- Vertical player health (left) and resource (right) bars beside the three action bars.
-- Styled from the P1 party HP/MP elements. A fuse glow like the cast bar rides the fill edge;
-- it is invisible at full and appears as the bar drains. Values and glow visibility are applied
-- natively (StatusBar values and a step curve), so hidden values are never read in Lua.
local sidePower={MANA={.22,.43,.72},RAGE={.8,.12,.12},ENERGY={.95,.8,.15},FOCUS={.75,.45,.2},RUNIC_POWER={0,.8,1}}
local side={}
local function sideStyle(id) return (ABRDB.elements and ABRDB.elements[id]) or {} end
local function glowCurve(alpha)
 local ok,c=pcall(function()
  local v=C_CurveUtil.CreateCurve();v:SetType(Enum.LuaCurveType.Step)
  v:AddPoint(0,alpha);v:AddPoint(1,0);return v
 end)
 if ok then return c end
end
local function makeSide(kind)
 local f=CreateFrame('Frame',nil,UIParent);f:SetFrameStrata('MEDIUM');f:EnableMouse(false)
 f.track=f:CreateTexture(nil,'BACKGROUND');f.track:SetAllPoints()
 f.bar=CreateFrame('StatusBar',nil,f);f.bar:SetAllPoints();f.bar:SetOrientation('VERTICAL')
 f.bar:SetStatusBarTexture('Interface\\AddOns\\ABR\\Bar.tga');f.bar:SetMinMaxValues(0,1);f.bar:SetValue(1)
 f.spark=f.bar:CreateTexture(nil,'OVERLAY');f.spark:SetTexture('Interface\\AddOns\\ABR\\Glow.tga');f.spark:SetBlendMode('ADD')
 f.spark:SetPoint('CENTER',f.bar:GetStatusBarTexture(),'TOP',0,0);f.spark:SetAlpha(0)
 -- The cast-bar fuse is drawn for a horizontal bar; rotate it 90 degrees so it lies across a vertical bar.
 f.spark:SetTexCoord(0,1,1,1,0,0,1,0)
 -- Edit mode: drag to move it (an offset from its spot beside the action bars),
 -- right-click to hide or show it. Hidden bars stay faint in edit mode so you can find them.
 f.label=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');f.label:SetPoint('BOTTOM',f,'TOP',0,4);f.label:Hide()
 f:SetScript('OnMouseDown',function(self,button)
  if A.combat() or not A.edit then return end
  local o=A.sideOffset(kind)
  if button=='RightButton' then o.hide=not o.hide;A.applyActions();A.say((kind=='hp' and 'Health' or 'Resource')..' bar beside the action bars: '..(o.hide and 'hidden' or 'shown'));return end
  local cx,cy=GetCursorPosition();local sx,sy=o.x,o.y
  self:SetScript('OnUpdate',function()
   if A.combat() or not A.edit or not IsMouseButtonDown('LeftButton') then self:SetScript('OnUpdate',nil);if A.hideGuides then A.hideGuides() end;return end
   local nx,ny=GetCursorPosition();local sc=UIParent:GetEffectiveScale()
   o.x=math.floor(sx+(nx-cx)/sc+.5);o.y=math.floor(sy+(ny-cy)/sc+.5);A.applyActions();if A.alignGuides then A.alignGuides(self) end
  end)
 end)
 f.kind=kind;side[kind]=f;A.sideFrames=side;return f
end
function A.sideOffset(kind)
 local d=ABRDB.action;d.side=type(d.side)=='table' and d.side or {}
 local o=d.side[kind];if type(o)~='table' then o={x=0,y=0,hide=false};d.side[kind]=o end
 o.x=tonumber(o.x) or 0;o.y=tonumber(o.y) or 0;o.hide=o.hide==true
 return o
end
local function setSmooth(bar,value)
 local interp=Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
 if interp and pcall(bar.SetValue,bar,value,interp) then return true end
 return pcall(bar.SetValue,bar,value)
end
local function updateSide(kind)
 local f=side[kind];if not f then return end
 local d=sideStyle(kind=='hp' and 'raid_1_HP' or 'raid_1_MP')
 local glow=(tonumber(d.glow) or 85)/100
 if f.glowLevel~=glow then f.glowLevel=glow;f.curve=glowCurve(glow) end
 local cur,max,pctFn,ptype
 if kind=='hp' then
  cur,max=A.safe(UnitHealth,'player'),A.safe(UnitHealthMax,'player')
  local _,class=A.safe(UnitClass,'player');local cc=public(class) and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  -- The action-bar health bar is always green; only its fuse uses the class color.
  f.bar:SetStatusBarColor(A.rgb('#3fae4c'))
  f.fuseColor=cc and {cc.r,cc.g,cc.b} or nil
 else
  local pt,token=A.safe(UnitPowerType,'player');ptype=public(pt) and type(pt)=='number' and pt or 0
  cur,max=A.safe(UnitPower,'player',ptype),A.safe(UnitPowerMax,'player',ptype)
  local c=public(token) and token and sidePower[token];if c then f.bar:SetStatusBarColor(c[1],c[2],c[3]) else f.bar:SetStatusBarColor(A.rgb(d.bar or '#386db8')) end
  f.fuseColor=c
 end
 if not pcall(f.bar.SetMinMaxValues,f.bar,0,max) then f.bar:SetMinMaxValues(0,1) end
 setSmooth(f.bar,cur)
 local tex=f.bar:GetStatusBarTexture();if tex then tex:SetAlpha(d.fgOpacity or 1) end
 local r,g,b=A.rgb(d.track or '#17191c');f.track:SetColorTexture(r,g,b,d.trackOpacity or .8)
 local gr,gg,gb=A.rgb(d.glowColor or '#ffe4a0')
 -- Fuse color: class color on health, power color on the resource bar (rage red, mana blue,
 -- energy yellow), brightened so it still glows.
 -- Health fuse is dark (class color darkened, normal blend so it stays visible);
 -- resource fuse is bright (power color brightened, additive glow).
 if f.fuseColor then local c=f.fuseColor
  if kind=='hp' then gr,gg,gb=c[1]*.4,c[2]*.4,c[3]*.4 else gr,gg,gb=c[1]+(1-c[1])*.35,c[2]+(1-c[2])*.35,c[3]+(1-c[3])*.35 end
 end
 local blend=(kind=='hp' and f.fuseColor) and 'BLEND' or 'ADD'
 if f.blend~=blend then f.spark:SetBlendMode(blend);f.blend=blend end
 f.spark:SetVertexColor(gr,gg,gb,1)
 -- Fuse glow: invisible at full, visible while drained (decided natively by the curve).
 local ok=false
 if f.curve then
  local s,alpha
  if kind=='hp' then s,alpha=pcall(UnitHealthPercent,'player',false,f.curve) else s,alpha=pcall(UnitPowerPercent,'player',ptype,false,f.curve) end
  if s then ok=pcall(f.spark.SetAlpha,f.spark,alpha) end
 end
 if not ok then
  if number(cur) and number(max) and max>0 then f.spark:SetAlpha(cur<max and glow or 0) else f.spark:SetAlpha(0) end
 end
end
local function placeSide(sx,sy,k)
 -- Work in UIParent units, exactly as placeNative lays out the buttons.
 local d=ABRDB.action;local left,top,right,bottom=math.huge,math.huge,-math.huge,-math.huge;local gap=3*k
 for row=1,3 do local c=d.bars[row];local cols=math.floor(clamp(c.cols,1,12));local size=clamp(c.size,8,100)*k;local g=clamp(c.gap,0,20)*k
  local w,h=cols*(size+g)-g,math.ceil(12/cols)*(size+g)-g
  left=math.min(left,c.x*sx);top=math.min(top,c.y*sy);right=math.max(right,c.x*sx+w);bottom=math.max(bottom,c.y*sy+h);gap=g end
 local width=math.max(6,clamp(d.bars[1].size,8,100)*.35*k)
 for kind,f in pairs(side) do
  local x=kind=='hp' and (left-gap-width) or (right+gap)
  local o=A.sideOffset(kind)
  f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',x+o.x,-top+o.y);f:SetSize(width,bottom-top)
  f.spark:SetSize(width*1.5,math.max(8,width*1.7))
  f:EnableMouse(A.edit and true or false)
  f.label:SetText(kind=='hp' and 'HP' or 'Power');f.label:SetShown(A.edit and true or false)
  f:SetAlpha((A.edit and o.hide) and .3 or 1)
  f:SetShown(A.edit or not o.hide)
 end
end
function A.applyActions()
 if not A.actionBuilt or A.combat() then return end
 local d=ABRDB.action;local sx,sy=A.scale(),A.scaleY();local scale=math.min(sx,sy)
 hideNativeArt()
 for row,f in ipairs(bars) do local c=d.bars[row];local cols=math.floor(clamp(c.cols,1,12));local size=clamp(c.size,8,100)*scale;local gap=clamp(c.gap,0,20)*scale
  -- Plain frame only carries the edit-mode drag handle; it holds no buttons.
  f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',c.x*sx,-c.y*sy);f:SetSize(cols*(size+gap)-gap,math.ceil(12/cols)*(size+gap)-gap);f:SetShown(A.edit);if f.handle then f.handle:SetShown(A.edit) end
  placeNative(row,c,sx,sy,scale)
 end
 placeSide(sx,sy,scale);updateSide('hp');updateSide('mp')
 syncGuides()
 for id in pairs(guideSnapshot) do if A.frames[id] then A.apply(id) end end
end
local panel,selected= nil,1
local function makePanel()
 local p=CreateFrame('Frame','ABRActionSettings',UIParent,'BackdropTemplate');panel=p;p:SetSize(420,1062);p:SetPoint('CENTER',UIParent,'CENTER',330,0);p:SetFrameStrata('DIALOG');p:EnableMouse(true);p:SetMovable(true);p:RegisterForDrag('LeftButton');p:SetScript('OnDragStart',p.StartMoving);p:SetScript('OnDragStop',p.StopMovingOrSizing);p:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});p:SetBackdropColor(.10,.11,.14,.98);p:SetBackdropBorderColor(.35,.36,.42,1)
 local function label(t,x,y) local l=p:CreateFontString(nil,'OVERLAY','GameFontNormal');l:SetPoint('TOPLEFT',x,-y);l:SetText(t);return l end
 local function button(t,x,y,w,fn) local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');b:SetSize(w,24);b:SetPoint('TOPLEFT',x,-y);b:SetText(t);b:SetScript('OnClick',fn);return b end
 -- Fields save on Enter, on clicking away, and when the panel closes; Escape cancels.
 local fieldsList={}
 local function field(x,y,w,fn) local b=CreateFrame('EditBox',nil,p,'InputBoxTemplate');b:SetSize(w,23);b:SetPoint('TOPLEFT',x,-y);b:SetAutoFocus(false)
  b.commit=function(self) if self.cancel then self.cancel=false;return end;if self.dirty then self.dirty=false;fn(self:GetText()) end end
  b:SetScript('OnTextChanged',function(self,user) if user then self.dirty=true end end)
  b:SetScript('OnEnterPressed',function(self) self.dirty=true;self:commit();self:ClearFocus() end)
  b:SetScript('OnEditFocusLost',function(self) self:commit() end)
  b:SetScript('OnEscapePressed',function(self) self.cancel=true;self.dirty=false;self:ClearFocus() end)
  fieldsList[#fieldsList+1]=b;return b end
 p:HookScript('OnHide',function() for _,b in ipairs(fieldsList) do b:commit() end end)
 local d=ABRDB.action;local redraw;local barFields={};local checks={};local style
 label('ABR / Action bars & Bubble Wrap',15,15);button('Close',340,8,65,function() p:Hide() end)
 local function check(t,key,x,y,bar) local b=CreateFrame('CheckButton',nil,p,'UICheckButtonTemplate');b:SetSize(24,24);b:SetPoint('TOPLEFT',x,-y);label(t,x+27,y+5);checks[#checks+1]={b=b,key=key,bar=bar};b:SetScript('OnClick',function(self) if bar and A.combat() then redraw();return end;local target=bar and d.bars[selected] or d;target[key]=self:GetChecked() and true or false;A.applyActions();redraw() end) end
 check('Active action mode','enabled',15,45);check('Combat-only animation','combatOnly',210,45);check('Hide unavailable','hideUnavailable',15,70);check('Ready pulse','readyPulse',210,70);check('Proc pulse','procPulse',15,95);check('Animate icon','animateIcon',210,95)
 local fields={{'pulseCycle','Pulse cycle (seconds)',.1,4},{'pulseExpansion','Expansion %',0,40},{'sparkleIntensity','Sparkle intensity %',0,100}}
 local inputs={};for i,s in ipairs(fields) do local k=s[1];label(s[2],15,127+(i-1)*30);inputs[k]=field(270,122+(i-1)*30,125,function(v) d[k]=clamp(v,s[3],s[4]);redraw() end) end
 label('Native loot model: 165434',15,217)
 style=button('Style',15,243,185,function() d.animationStyle=d.animationStyle=='smooth' and 'spring' or d.animationStyle=='spring' and 'bounce' or 'smooth';redraw() end)
 button('Reset animation',210,243,185,function() for k,v in pairs(settings) do if k~='bars' then d[k]=v end end;redraw() end)
 local sel=button('',15,280,390,function() selected=selected%#defaults+1;redraw() end)
 local geometry={{'x','X',-2000,4000},{'y','Y',-2000,4000},{'size','Button size',8,100},{'gap','Spacing',0,20},{'cols','Columns',1,12},{'count','Button count',1,12},{'alpha','Opacity %',0,100},{'edge','Border HEX'}}
 for i,s in ipairs(geometry) do local col=(i-1)%2;local y=317+math.floor((i-1)/2)*42;local x=15+col*200;label(s[2],x,y);barFields[s[1]]=field(x+5,y+15,174,function(v) if A.combat() then redraw();return end;local c=d.bars[selected];if s[1]=='edge' then if v:match('^#?%x%x%x%x%x%x$') then c.edge=v end else c[s[1]]=clamp(v,s[3],s[4]);if s[1]=='cols' or s[1]=='count' then c[s[1]]=math.floor(c[s[1]]) end end;A.applyActions();redraw() end) end
 check('Show bar','visible',15,490,true);check('Key labels','keys',210,490,true);check('Cooldowns','cool',15,515,true);check('Sparkle pulse','glow',210,515,true)
 button('Native bottom UI',15,550,185,function() A.nativeCommand(false) end);button('Reset bar',210,550,185,function() if not A.combat() then for k,v in pairs(defaults[selected]) do d.bars[selected][k]=v end;A.applyActions();redraw() end end)
 check('Animate spells','animateSpells',15,585);check('Animate spell macros','animateSpellMacros',210,585)
 check('Animate items','animateItems',15,610);check('Animate item macros','animateItemMacros',210,610)
 check('Animate unknown','animateUnknown',15,635)
 local overrideSlot=1;local overrideButton
 label('Action slot override (1-180)',15,669)
 local slotInput=field(270,664,125,function(v) overrideSlot=math.floor(clamp(v,1,180));redraw() end)
 overrideButton=button('Override',15,697,390,function() local kind,id=classify(overrideSlot);local old,key=mode(d,overrideSlot,kind,id);local new=({default='never',never='ready',ready='proc',proc='default'})[old] or 'default';if key then d.actionOverrides[key]=new else d.overrides[tostring(overrideSlot)]=new end;redraw() end)
 check('Hide outside combat','hideOutOfCombat',15,730);check('Reveal on cursor','revealCursor',210,730);check('Reveal on Ctrl','revealCtrl',15,755)
 label('Loot effect size (% of button)',15,785);inputs.lootModelSize=field(270,780,125,function(v) d.lootModelSize=clamp(v,100,600);redraw() end)
 local preview=CreateFrame('PlayerModel',nil,p);preview:SetSize(160,160);preview:SetPoint('RIGHT',p,'LEFT',-15,0);preview:EnableMouse(false);preview:Hide()
 button('Preview native loot sparkles',15,815,390,function()
  if preview:IsShown() then preview:Hide() else
   preview:SetSize(44*clamp(d.lootModelSize,100,600)/100,44*clamp(d.lootModelSize,100,600)/100)
   preview:SetAlpha(clamp(d.sparkleIntensity,0,100)/100)
   if preview.ClearModel then A.safe(preview.ClearModel,preview) end
   local ok,err=pcall(preview.SetModel,preview,LOOT_MODEL_ID);if ok then preview:Show() else A.say(tostring(err)) end
  end
 end)
 p:HookScript('OnHide',function() preview:Hide() end)
 check('Show button borders','showBorders',15,845);check('Show empty slots','showEmptySlots',210,845)
 check('Edit / drag outlines','editOutlines',15,870)
 label('Border thickness (px)',15,909);inputs.borderThickness=field(270,904,125,function(v) d.borderThickness=clamp(v,0,10);redraw() end)
 label('Ctrl-drag to move; right-click in edit to classify.',15,945)
 -- Health and power bars beside the action bars (also: drag them in /abr edit, right-click hides).
 label('Side bars beside the action bars',15,975)
 local sideChecks={}
 local function sideCheck(t,kind,x,y)
  local b=CreateFrame('CheckButton',nil,p,'UICheckButtonTemplate');b:SetSize(24,24);b:SetPoint('TOPLEFT',x,-y);label(t,x+27,y+5)
  b:SetScript('OnClick',function(self) if A.combat() then self:SetChecked(not A.sideOffset(kind).hide);return end;A.sideOffset(kind).hide=not self:GetChecked();A.applyActions() end)
  sideChecks[kind]=b
 end
 sideCheck('Show health bar','hp',15,995);sideCheck('Show power bar','mp',210,995)
 button('Reset side bar positions',15,1003+22,390,function() if A.combat() then return end;for _,k in ipairs({'hp','mp'}) do local o=A.sideOffset(k);o.x,o.y=0,0 end;A.applyActions() end)
 p:HookScript('OnShow',function() for k,b in pairs(sideChecks) do b:SetChecked(not A.sideOffset(k).hide) end end)
 for k,b in pairs(sideChecks) do b:SetChecked(not A.sideOffset(k).hide) end
 redraw=function() for _,c in ipairs(checks) do c.b:SetChecked((c.bar and d.bars[selected] or d)[c.key]) end;for k,b in pairs(inputs) do b:SetText(tostring(d[k])) end;for k,b in pairs(barFields) do b:SetText(tostring(d.bars[selected][k])) end;sel:SetText(d.bars[selected].name..' (click to cycle)');style:SetText('Style: '..d.animationStyle);slotInput:SetText(tostring(overrideSlot));local kind,id=classify(overrideSlot);local m=mode(d,overrideSlot,kind,id);overrideButton:SetText('Slot '..overrideSlot..': '..m..' (click to cycle)') end
 A.selectActionOverride=function(s) overrideSlot=s;redraw() end
 p:SetScript('OnShow',redraw);p:Hide()
end
function A.actionPanel() if not A.actionBuilt then A.say('Diagnostic: custom bars disabled. /abr actiontest on to enable after reload.');return end;if not panel then makePanel() end;panel:SetShown(not panel:IsShown()) end
function A.configureAction(s) if not panel then makePanel() end;panel:Show();A.selectActionOverride(s) end
function A.resizePrimary(size)
 if A.combat() or not A.actionBuilt then A.say('Enable custom bars and leave combat first.');return end
 size=clamp(size,8,100);local d=ABRDB.action;local bottom=d.bars[1].y+d.bars[1].size;local x=d.bars[1].x
 for i=1,3 do local c=d.bars[i];c.size=size;c.x=x;local _,h=bounds(c);c.y=bottom-h;bottom=c.y-c.gap end
 A.applyActions();if A.edit and A.inspect then A.inspect('e47') end
end
function A.actionCommand() local d=ABRDB.action;d.enabled=not d.enabled;A.say('Active Action Mode: '..(d.enabled and 'ON' or 'OFF')) end
local function build()
 local d=init();A.actionRoot=CreateFrame('Frame','ABRActionRoot',UIParent)
 for row=1,3 do local c=d.bars[row];c.count=12
  local f=CreateFrame('Frame','ABRActionBar'..row,UIParent);f.buttons={};bars[row]=f
  local h=CreateFrame('Frame',nil,UIParent);h:SetFrameStrata('HIGH');h:SetSize(120,18);h:SetPoint('BOTTOMLEFT',f,'TOPLEFT',0,2);h:EnableMouse(true);h:Hide();f.handle=h
  local bg=h:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.18,.14,.28,.95);local txt=h:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');txt:SetAllPoints();txt:SetText(c.name)
  h:SetScript('OnMouseDown',function(self,button) if button~='LeftButton' or A.combat() or not A.edit then return end;if A.inspect then A.inspect('actionrow'..row) end;local x,y=GetCursorPosition();local bx,by=c.x,c.y;self:SetScript('OnUpdate',function(w) if not A.edit or A.combat() or not IsMouseButtonDown('LeftButton') then w:SetScript('OnUpdate',nil);return end;local nx,ny=GetCursorPosition();local scale=UIParent:GetEffectiveScale();c.x=math.floor(bx+(nx-x)/scale/A.scale()+.5);c.y=math.floor(by-(ny-y)/scale/A.scaleY()+.5);A.applyActions() end) end)
 end
 for row=1,3 do for i=1,12 do local nb=_G[nativeRows[row]..i];if nb then createOverlay(nb,row) end end end
 -- Edit Mode and the bars' grid layout re-anchor native buttons after we do; re-apply once
 -- per frame at most, and after combat if needed (PLAYER_REGEN_ENABLED re-applies).
 local queued=false
 local function request() if queued then return end;queued=true;C_Timer.After(0,function() queued=false;A.applyActions() end) end
 if EditModeManagerFrame and EditModeManagerFrame.UpdateLayoutInfo then hooksecurefunc(EditModeManagerFrame,'UpdateLayoutInfo',request) end
 for _,bar in ipairs({MainActionBar,MultiBarBottomLeft,MultiBarBottomRight}) do if bar and bar.UpdateGridLayout then hooksecurefunc(bar,'UpdateGridLayout',request) end end
 if MainActionBar and MainActionBar.UpdateDividers then hooksecurefunc(MainActionBar,'UpdateDividers',hideNativeArt) end
 makeSide('hp');makeSide('mp')
 local sev=CreateFrame('Frame')
 for _,e in ipairs({'UNIT_HEALTH','UNIT_MAXHEALTH'}) do pcall(sev.RegisterUnitEvent,sev,e,'player') end
 for _,e in ipairs({'UNIT_POWER_UPDATE','UNIT_POWER_FREQUENT','UNIT_MAXPOWER','UNIT_DISPLAYPOWER'}) do pcall(sev.RegisterUnitEvent,sev,e,'player') end
 sev:SetScript('OnEvent',function(_,e) if e=='UNIT_HEALTH' or e=='UNIT_MAXHEALTH' then updateSide('hp') else updateSide('mp') end end)
 A.actionBuilt=true;A.applyActions();if A.applyNatives then A.applyNatives() end
 A.say('Action bars: ABR layout applied to Blizzard\'s action buttons.')
end
local ev=CreateFrame('Frame');for _,e in ipairs({'PLAYER_LOGIN','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','UPDATE_BINDINGS','DISPLAY_SIZE_CHANGED','CURSOR_CHANGED','MODIFIER_STATE_CHANGED','ACTIONBAR_SLOT_CHANGED'}) do ev:RegisterEvent(e) end
local elapsed=0;ev:SetScript('OnEvent',function(_,event) if event=='PLAYER_LOGIN' then if not ABRDB or ABRDB.actionDiagnostic~=true then return end;local ok,err=pcall(build);if not ok then A.say('Action bar initialization: '..tostring(err)) end elseif A.actionRoot and not A.combat() then A.applyActions() end;if event=='PLAYER_REGEN_DISABLED' then if panel then panel:Hide() end;for _,f in ipairs(bars) do if f.handle then f.handle:Hide() end end end;elapsed=1 end)
ev:SetScript('OnUpdate',function(_,dt)
 if not A.actionBuilt or not ABRDB.action then return end;local d=ABRDB.action;elapsed=elapsed+dt
 if elapsed>=.08 then elapsed=0;for _,b in ipairs(buttons) do local ok,err=pcall(updateOverlay,b);if not ok then b.pulsing=false;b.visual:SetScale(1);b.spark:Hide();if not b.reported then b.reported=true;A.say('Action state: '..tostring(err)) end end end end
 local now=GetTime();for _,b in ipairs(buttons) do if b.pulsing then local t=(now/math.max(.1,d.pulseCycle))%1;local wave=(1-math.cos(t*math.pi*2))/2;if d.animationStyle=='bounce' then wave=(1-math.cos(t*math.pi*4))/2 elseif d.animationStyle=='spring' then wave=wave*(.8+.2*math.sin(t*math.pi*4)) end;local scale=1+wave*d.pulseExpansion/100;b.visual:SetScale(d.animateIcon and scale or 1);b.spark:SetScale(d.animateIcon and 1 or scale) end end
end)
