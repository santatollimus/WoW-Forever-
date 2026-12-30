local A=ABR
local function label(p,text,x,y)
 local f=p:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');f:SetPoint('TOPLEFT',p,'TOPLEFT',x,-y);f:SetText(text);return f
end
local function button(p,text,x,y,w,fn)
 local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate');b:SetSize(w,24);b:SetPoint('TOPLEFT',p,'TOPLEFT',x,-y);b:SetText(text);b:SetScript('OnClick',fn);return b
end
local function panel(w,h)
 local f=CreateFrame('Frame',nil,UIParent,'BackdropTemplate');f:SetSize(w,h);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing);f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});f:SetBackdropColor(.12,.12,.15,.98);f:SetBackdropBorderColor(.4,.4,.45,1);f:Hide();return f
end
local function field(p,x,y,w,fn)
 local e=CreateFrame('EditBox',nil,p,'InputBoxTemplate');e:SetSize(w,24);e:SetPoint('TOPLEFT',p,'TOPLEFT',x,-y);e:SetAutoFocus(false);e:SetFontObject('GameFontHighlightSmall');e:SetScript('OnEnterPressed',function(self) fn(self:GetText());self:ClearFocus() end);e:SetScript('OnEscapePressed',function(self) self:ClearFocus() end);return e
end
local function hsv(h,s,v)
 local c=v*s;local k=h*6;local x=c*(1-math.abs(k%2-1));local r,g,b=0,0,0
 if k<1 then r,g=c,x elseif k<2 then r,g=x,c elseif k<3 then g,b=c,x elseif k<4 then g,b=x,c elseif k<5 then r,b=x,c else r,b=c,x end;local m=v-c;return r+m,g+m,b+m
end
local function tohsv(r,g,b)
 local mx,mn=math.max(r,g,b),math.min(r,g,b);local d=mx-mn;local h=0;if d>0 then if mx==r then h=((g-b)/d)%6 elseif mx==g then h=(b-r)/d+2 else h=(r-g)/d+4 end end;return h/6,mx==0 and 0 or d/mx,mx
end
local picker=panel(470,345);picker:SetFrameStrata('FULLSCREEN_DIALOG');label(picker,'Edit colors',18,14)
local square=CreateFrame('Frame',nil,picker);square:SetSize(230,230);square:SetPoint('TOPLEFT',18,-45);square:EnableMouse(true)
-- Fine-grained spectrum made from native textures; no external assets.
for col=0,47 do for row=0,23 do local t=square:CreateTexture(nil,'ARTWORK');t:SetPoint('TOPLEFT',square,'TOPLEFT',col*230/48,-row*230/24);t:SetSize(230/48+.1,230/24+.1);t:SetColorTexture(hsv(col/47,1-row/23,1)) end end
local bright=CreateFrame('Frame',nil,picker);bright:SetSize(20,230);bright:SetPoint('TOPLEFT',260,-45);bright:EnableMouse(true);local strips={};for i=0,31 do local t=bright:CreateTexture(nil,'ARTWORK');t:SetPoint('TOPLEFT',0,-i*230/32);t:SetSize(20,230/32+.1);strips[i]=t end
local marker=square:CreateTexture(nil,'OVERLAY');marker:SetTexture('Interface\\Buttons\\UI-CheckBox-Check');marker:SetSize(18,18)
local bm=bright:CreateTexture(nil,'OVERLAY');bm:SetColorTexture(1,1,1,1);bm:SetSize(24,3)
local preview=picker:CreateTexture(nil,'ARTWORK');preview:SetPoint('TOPLEFT',306,-45);preview:SetSize(140,35)
local H,S,V=0,0,1;local colorID,colorKey,original,originalOpacity,originalAuto;local fields={};local function update()
 local r,g,b=hsv(H,S,V);local hex=A.hex(r,g,b);preview:SetColorTexture(r,g,b,1);for i=0,31 do strips[i]:SetColorTexture(hsv(H,S,1-i/31)) end;marker:ClearAllPoints();marker:SetPoint('CENTER',square,'TOPLEFT',H*230,-(1-S)*230);bm:ClearAllPoints();bm:SetPoint('CENTER',bright,'TOPLEFT',10,-(1-V)*230);fields.hex:SetText(hex);fields.r:SetText(tostring(math.floor(r*255+.5)));fields.g:SetText(tostring(math.floor(g*255+.5)));fields.b:SetText(tostring(math.floor(b*255+.5)));if colorID then ABRDB.elements[colorID][colorKey]=hex;if colorKey=='bar' then ABRDB.elements[colorID].autoPower=false end;A.apply(colorID) end
end
label(picker,'HEX',306,90);fields.hex=field(picker,306,106,140,function(s) if s:match('^#?%x%x%x%x%x%x$') then H,S,V=tohsv(A.rgb(s));update() end end)
local function rgbInput() local function n(e) return math.max(0,math.min(255,tonumber(e:GetText()) or 0))/255 end;H,S,V=tohsv(n(fields.r),n(fields.g),n(fields.b));update() end
for i,k in ipairs({'r','g','b'}) do label(picker,({'Red','Green','Blue'})[i],306,145+(i-1)*36);fields[k]=field(picker,366,140+(i-1)*36,80,rgbInput) end
local function cursor(f) local x,y=GetCursorPosition();local sc=f:GetEffectiveScale();return math.max(0,math.min(1,(x/sc-f:GetLeft())/f:GetWidth())),math.max(0,math.min(1,(f:GetTop()-y/sc)/f:GetHeight())) end
local function drag(f,fn) f:SetScript('OnMouseDown',function(self) fn();self:SetScript('OnUpdate',function() if IsMouseButtonDown('LeftButton') then fn() else self:SetScript('OnUpdate',nil) end end) end) end
drag(square,function() local x,y=cursor(square);H,S=x,1-y;update() end);drag(bright,function() local _,y=cursor(bright);V=1-y;update() end)
label(picker,'Element opacity %',306,255); local opacityField=field(picker,366,270,80,function(v) if colorID then ABRDB.elements[colorID].opacity=math.max(0,math.min(100,tonumber(v) or 100))/100; A.apply(colorID) end end)
button(picker,'Cancel',18,300,90,function() if colorID then ABRDB.elements[colorID][colorKey]=original;ABRDB.elements[colorID].opacity=originalOpacity;ABRDB.elements[colorID].autoPower=originalAuto;A.apply(colorID);A.inspect(colorID) end;picker:Hide() end)
button(picker,'Reset',118,300,90,function() if colorID then H,S,V=tohsv(A.rgb(A.defaults[colorID][colorKey]));update() end end)
button(picker,'Apply',356,300,90,function() picker:Hide();A.inspect(colorID) end)
function A.pick(id,key) colorID,colorKey=id,key;original=ABRDB.elements[id][key];originalOpacity=ABRDB.elements[id].opacity;originalAuto=ABRDB.elements[id].autoPower;opacityField:SetText(tostring(math.floor(originalOpacity*100+.5)));H,S,V=tohsv(A.rgb(original));picker:Show();update();ABRDB.elements[id].autoPower=originalAuto end
function A.markerPanel()
 if A.combat() then return end
 local d=ABRDB.elements.name_target
 if not A.markersEditor then
  local p=panel(360,610);A.markersEditor=p
  label(p,'ABR / Target markers',16,12);button(p,'Close',270,8,74,function() p:Hide() end)
  local toggles={{'classMarkers','Classification circles'},{'questMarkers','Quest circles'},{'markerLabels','Text labels'},{'markerTagged','Gray denied tags'},{'combatHealth','Combat health coloring'},{'smoothHealthColor','Smooth HP color transition'}}
  p.toggles={};for i,v in ipairs(toggles) do local k=v[1];local text=v[2];p.toggles[k]=button(p,'',16,40+(i-1)*29,328,function(self) local d=ABRDB.elements.name_target;d[k]=not d[k];self:SetText(text..(d[k] and ': ON' or ': OFF'));A.update() end) end
  p.specs={{'markerSize','Circle size',5,40},{'markerGap','Circle spacing',0,20},{'markerFont','Label size',6,32},{'markerBorder','Outline px',0,10}};p.fields={}
  for i,v in ipairs(p.specs) do local k=v[1];local y=220+(i-1)*29;label(p,v[2],16,y+4);p.fields[k]=field(p,220,y,124,function(val) local n=tonumber(val);if n then ABRDB.elements.name_target[k]=math.max(v[3],math.min(v[4],n));A.update() end end) end
  local colors={{'eliteA','Elite 1'},{'eliteB','Elite 2'},{'rareA','Rare 1'},{'rareB','Rare 2'},{'rareEliteA','Rare elite 1'},{'rareEliteB','Rare elite 2'},{'questColor','Quest'},{'taggedColor','Denied tag'},{'taggedBackground','Tagged background'},{'engagedHealthColor','Engaged HP color'}}
  for i,v in ipairs(colors) do local k=v[1];button(p,v[2],16+((i-1)%2)*166,342+math.floor((i-1)/2)*30,158,function() A.pick('name_target',k) end) end
  button(p,'Reset marker settings',16,514,328,function() local d=ABRDB.elements.name_target;for _,v in ipairs(toggles) do d[v[1]]=A.defaults.name_target[v[1]] end;for _,v in ipairs(p.specs) do d[v[1]]=A.defaults.name_target[v[1]] end;for _,v in ipairs(colors) do d[v[1]]=A.defaults.name_target[v[1]] end;A.markerPanel();A.update() end)
  button(p,'Debuff outlines',16,550,328,function() A.debuffPanel() end)
  p.toggleSpecs=toggles
 end
 local p=A.markersEditor;for _,v in ipairs(p.toggleSpecs) do p.toggles[v[1]]:SetText(v[2]..(d[v[1]] and ': ON' or ': OFF')) end;for k,e in pairs(p.fields) do e:SetText(tostring(d[k])) end;p:Show()
end
function A.debuffPanel()
 if A.combat() then return end
 if not A.debuffEditor then
  local p=panel(360,325);A.debuffEditor=p
  label(p,'ABR / Debuff outlines',16,12);button(p,'Close',270,8,74,function() p:Hide() end)
  p.toggle=button(p,'',16,40,328,function(self) local d=ABRDB.elements.name_target;d.auraBorders=not d.auraBorders;self:SetText(d.auraBorders and 'Outlines: ON' or 'Outlines: OFF');A.say('Reload UI to apply native outline setting.');A.update() end)
  label(p,'Unrestricted outline thickness',16,79);p.width=field(p,250,74,94,function(v) local n=tonumber(v);if n then ABRDB.elements.name_target.auraBorderPx=math.max(0,math.min(5,n));A.update() end end)
  for i,v in ipairs({{'auraCurse','Curse'},{'auraDisease','Disease'},{'auraPoison','Poison'},{'auraMagic','Magic'},{'auraOther','Other harmful'}}) do local k=v[1];button(p,v[2],16+((i-1)%2)*166,110+math.floor((i-1)/2)*30,158,function() A.pick('name_target',k) end) end
  label(p,'Custom colors apply to unrestricted auras.',16,213)
  label(p,'Combat uses Blizzard native dispel colors.',16,232)
  button(p,'Reload UI',16,265,328,function() if not A.combat() then ReloadUI() end end)
 end
 local p=A.debuffEditor;local d=ABRDB.elements.name_target;p.toggle:SetText(d.auraBorders and 'Outlines: ON' or 'Outlines: OFF');p.width:SetText(tostring(d.auraBorderPx));p:Show()
end

local function unitTextDB()
 ABRDB.unitText=type(ABRDB.unitText)=='table' and ABRDB.unitText or A.copy(A.unitTextDefaults)
 return ABRDB.unitText
end
function A.unitTextPanel()
 if A.combat() then return end
 if not A.unitTextEditor then
  local p=panel(360,360);A.unitTextEditor=p
  label(p,'ABR / Unit text',16,12);button(p,'Close',270,8,74,function() p:Hide() end)
  local toggles={{'partyLevels','Party levels'},{'focusLevel','Focus level'},{'targetLevel','Target level'},{'classColorIndicators','Class-colored P labels'},{'classColorNames','Class-colored names'},{'classColorHealth','Class-colored HP bars'}}
  p.toggles={};p.toggleSpecs=toggles
  for i,v in ipairs(toggles) do local k=v[1];local text=v[2];p.toggles[k]=button(p,'',16,40+(i-1)*29,328,function(self) local d=unitTextDB();d[k]=not d[k];self:SetText(text..(d[k] and ': ON' or ': OFF'));A.update() end) end
  label(p,'Out-of-range party opacity %',16,223)
  p.range=field(p,250,218,94,function(v) local n=tonumber(v);if n then unitTextDB().outOfRangeAlpha=math.max(0,math.min(100,n))/100;A.update() end end)
  label(p,'Fallback colors come from each selected NAME / P component.',16,257)
  label(p,'Target unknown levels display as ?? when readable.',16,276)
  button(p,'Reset unit text settings',16,309,328,function() ABRDB.unitText=A.copy(A.unitTextDefaults);A.unitTextPanel();A.update() end)
 end
 local p=A.unitTextEditor;local d=unitTextDB()
 for _,v in ipairs(p.toggleSpecs) do p.toggles[v[1]]:SetText(v[2]..(d[v[1]] and ': ON' or ': OFF')) end
 p.range:SetText(tostring(math.floor((d.outOfRangeAlpha or .25)*100+.5)))
 p:Show()
end
function A.manaPanel()
 if A.combat() then return end
 local cfg=unitTextDB()
 if not A.manaEditor then
  local p=panel(360,370);A.manaEditor=p
  label(p,'ABR / Mana and damage awareness',16,12);button(p,'Close',270,8,74,function() p:Hide() end)
  p.toggles={};p.specs={{'manaAlert','Low mana outline'},{'damageAlert','Damage reaction glow'},{'partyManaMode','Replace party resource bars'}}
  for i,v in ipairs(p.specs) do local k,txt=v[1],v[2];p.toggles[k]=button(p,'',16,40+(i-1)*29,328,function(self) if A.combat() then return end;local d=unitTextDB();d[k]=not d[k];self:SetText(txt..(d[k] and ': ON' or ': OFF'));A.refresh() end) end
  p.fields={};p.numbers={{'manaThreshold','Low mana threshold %',0,100},{'manaIntensity','Blue glow intensity %',0,100},{'damageIntensity','Red glow intensity %',0,100},{'damageDuration','Red glow duration (seconds)',.05,2}}
  for i,v in ipairs(p.numbers) do local k,txt,lo,hi=v[1],v[2],v[3],v[4];local y=135+(i-1)*30;label(p,txt,16,y+4);p.fields[k]=field(p,245,y,99,function(value) local n=tonumber(value);if n then unitTextDB()[k]=math.max(lo,math.min(hi,n));A.update() end end) end
  label(p,'Blue: active mana resource only. Red: readable hits.',16,265)
  button(p,'Toggle raid layout preview',16,293,328,function() if not A.combat() then ABRDB.raidPreview=not ABRDB.raidPreview;A.toggle(true) end end)
  button(p,'Reset awareness settings',16,323,328,function() for _,k in ipairs({'manaAlert','damageAlert','partyManaMode','manaThreshold','manaIntensity','damageIntensity','damageDuration','damageColor'}) do unitTextDB()[k]=A.unitTextDefaults[k] end;A.refresh();A.manaPanel() end)
 end
 local p=A.manaEditor;for _,v in ipairs(p.specs) do p.toggles[v[1]]:SetText(v[2]..(cfg[v[1]] and ': ON' or ': OFF')) end;for k,f in pairs(p.fields) do f:SetText(tostring(cfg[k])) end;p:Show()
end
function A.buildEditor()
 local p=panel(310,910);A.editor=p;p:ClearAllPoints();p:SetPoint('CENTER',UIParent,'CENTER',0,0);label(p,'ABR / Layout editor',16,12);button(p,'Done',230,8,65,function() A.toggle(false) end)
 -- Undo: everything moved since edit mode opened goes back. Escape closes edit mode (keeps changes).
 button(p,'Undo',160,8,65,function() if A.undoEdit then A.undoEdit() end end)
 p:EnableKeyboard(true);p:SetScript('OnKeyDown',function(self,key)
  if key=='ESCAPE' and not A.combat() then if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end;A.toggle(false)
  elseif self.SetPropagateKeyboardInput and not A.combat() then self:SetPropagateKeyboardInput(true) end
 end)
 local title=label(p,'Select a component',16,44);local entries={};local swatches={};local selectedIndex=1
 button(p,'<',16,65,38,function() selectedIndex=(selectedIndex-2)%#A.order+1;A.inspect(A.order[selectedIndex]) end);button(p,'>',256,65,38,function() selectedIndex=selectedIndex%#A.order+1;A.inspect(A.order[selectedIndex]) end)
 local idx=label(p,'',75,70)
 local specs={{'x','X',-5000,5000},{'y','Y',-5000,5000},{'w','Width',1,5000},{'h','Height',1,5000},{'font','Font size',6,80},{'opacity','Opacity %',0,100},{'thickness','Border px',0,20},{'bgOpacity','Background %',0,100},{'fgOpacity','Bar opacity %',0,100},{'textOpacity','Text opacity %',0,100},{'guideOpacity','Edit guide %',0,100}}
 for i,s in ipairs(specs) do local key,min,max=s[1],s[3],s[4];local y=99+(i-1)*29;label(p,s[2],16,y+5);entries[key]=field(p,160,y,130,function(v) if not A.selected or A.combat() then return end;local d=ABRDB.elements[A.selected];local n=tonumber(v);if n then n=math.max(min,math.min(max,n));d[key]=(key=='opacity' or key:find('Opacity',1,true)) and n/100 or n;A.apply(A.selected);A.nativeLayout() end;A.inspect(A.selected) end) end
 for i,k in ipairs({'fill','bar','color','border'}) do local key=k;local y=425+(i-1)*29;label(p,({'Background','Bar / foreground','Text','Border'})[i],16,y+5);local b=button(p,'',160,y,130,function() if A.selected then A.pick(A.selected,key) end end);swatches[key]=b end
 local vis=button(p,'Visibility',16,549,135,function() if A.selected then local d=ABRDB.elements[A.selected];d.visible=not d.visible;A.apply(A.selected);A.inspect(A.selected) end end)
 button(p,'Reset element',160,549,130,function() if A.selected then ABRDB.elements[A.selected]=A.copy(A.defaults[A.selected]);A.refresh();A.inspect(A.selected) end end)
 local snap=button(p,'Snap: OFF',16,579,135,function(self) ABRDB.snap=not ABRDB.snap;self:SetText(ABRDB.snap and 'Snap: ON' or 'Snap: OFF') end)
 button(p,'Native layout',160,579,130,function() SlashCmdList.ABR('native') end);label(p,'Drag to move. Lower-right handle resizes.',16,885);button(p,'Action bars',16,800,135,function() if A.actionPanel then A.actionPanel() end end);button(p,'Native bottom UI',160,800,130,function() A.nativeCommand(false) end)
 button(p,'Target markers',16,827,135,function() A.markerPanel() end);button(p,'Minimap',160,827,130,function() A.minimapCommand('minimap') end)
 button(p,'Unit text',16,854,135,function() A.unitTextPanel() end);button(p,'Mana / raid',160,854,130,function() A.manaPanel() end)
 local auto=button(p,'Auto power',16,609,135,function() if A.selected then local d=ABRDB.elements[A.selected];d.autoPower=not d.autoPower;A.update();A.inspect(A.selected) end end);local tips=button(p,'Tooltips',160,609,130,function() if A.selected then local d=ABRDB.elements[A.selected];d.tooltips=not d.tooltips;A.inspect(A.selected) end end)

 local collapse=button(p,'Auto-collapse: ON',16,765,136,function(self) SlashCmdList.ABR('collapse');self:SetText(ABRDB.autoCollapse~=false and 'Auto-collapse: ON' or 'Auto-collapse: OFF') end)
 local minimal=button(p,'Minimal: OFF',158,765,136,function(self) SlashCmdList.ABR('minimal');self:SetText(ABRDB.minimalUnits and 'Minimal: ON' or 'Minimal: OFF') end)
 local scope=1;local scopes={'Selected','All HP','All resources','All names','All status bars'}
 button(p,'Scope: Selected',16,645,278,function(self) scope=scope%#scopes+1;self:SetText('Scope: '..scopes[scope]) end)
 button(p,'Apply selected style to scope',16,675,278,function()
  if not A.selected or A.combat() then return end;local src=ABRDB.elements[A.selected]
  for id,d in pairs(ABRDB.elements) do local hp=d.text=='HP' or d.text=='TARGET NAME AND HP';local mp=d.text=='MP' or d.text=='TARGET MP';if (scope==1 and id==A.selected) or (scope==2 and hp) or (scope==3 and mp) or (scope==4 and d.text=='NAME') or (scope==5 and (hp or mp or d.text=='TARGET CASTBAR')) then
   for _,k in ipairs({'fill','bar','color','border','thickness','bgOpacity','fgOpacity','textOpacity','opacity','depth','track','trackOpacity','glow','glowColor','autoPower'}) do d[k]=src[k] end;A.apply(id)
  end end;A.update();A.say('Applied appearance to '..scopes[scope]..'. Geometry unchanged.') end)
 button(p,'Track color',16,705,135,function() if A.selected then A.pick(A.selected,'track') end end)
 button(p,'Glow color',160,705,130,function() if A.selected then A.pick(A.selected,'glowColor') end end)
 button(p,'Depth on/off',16,735,135,function() if A.selected then local d=ABRDB.elements[A.selected];d.depth=d.depth>0 and 0 or 65;A.apply(A.selected) end end)
 field(p,230,735,60,function(v) if A.selected then ABRDB.elements[A.selected].glow=math.max(0,math.min(100,tonumber(v) or 85)) end end);label(p,'Glow %',160,740)
 function A.inspect(id) if not id then return end;minimal:SetText(ABRDB.minimalUnits and 'Minimal: ON' or 'Minimal: OFF');collapse:SetText(ABRDB.autoCollapse~=false and 'Auto-collapse: ON' or 'Auto-collapse: OFF');A.selected=id;for i,k in ipairs(A.order) do if k==id then selectedIndex=i;break end end;local d=ABRDB.elements[id];title:SetText(d.label);idx:SetText(selectedIndex..' / '..#A.order);for k,e in pairs(entries) do e:SetText(tostring((k=='opacity' or k:find('Opacity',1,true)) and math.floor(d[k]*100+.5) or d[k])) end;for k,b in pairs(swatches) do b:SetText(d[k]);b:GetFontString():SetTextColor(A.rgb(d[k])) end;auto:SetText(d.autoPower and 'Auto power: ON' or 'Auto power: OFF');tips:SetText(d.tooltips and 'Tooltips: ON' or 'Tooltips: OFF');vis:SetText(d.visible and 'Visible: YES' or 'Visible: NO');snap:SetText(ABRDB.snap and 'Snap: ON' or 'Snap: OFF') end
 for id,f in pairs(A.frames) do local eid=id;local o=CreateFrame('Frame',nil,UIParent,'BackdropTemplate');o:SetAllPoints(f);o:SetFrameStrata('HIGH');o:SetFrameLevel(100);o:SetBackdrop({edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});o:SetBackdropBorderColor(.8,.65,1,.9);o:EnableMouse(true);o:Hide();f.overlay=o;o.abrID=eid;local actionGuide= (A.defaults[eid].group=='actions' or A.defaults[eid].group=='menu');if actionGuide then o:EnableMouse(false) end
 local handle=CreateFrame('Frame',nil,o);handle:SetSize(9,9);handle:SetPoint('BOTTOMRIGHT',eid=='e47' and 12 or 0,eid=='e47' and -12 or 0);handle:EnableMouse(true);local t=handle:CreateTexture(nil,'OVERLAY');t:SetAllPoints();t:SetColorTexture(.8,.65,1,1)
 local function start(widget,resize) if A.combat() then return end;A.inspect(eid);local d=ABRDB.elements[eid];local x,y=GetCursorPosition();local sx,sy,sw,sh=d.x,d.y,d.w,d.h;widget:SetScript('OnUpdate',function(self) if A.combat() or not A.edit or not IsMouseButtonDown('LeftButton') then self:SetScript('OnUpdate',nil);if A.hideGuides then A.hideGuides() end;A.nativeLayout();return end;local nx,ny=GetCursorPosition();local sc=UIParent:GetEffectiveScale()*A.scale();local dx,dy=(nx-x)/sc,(y-ny)/(UIParent:GetEffectiveScale()*A.scaleY());local function round(v) local n=ABRDB.snap and 10 or 1;return math.floor(v/n+.5)*n end;if resize then d.w=math.max(1,round(sw+dx));d.h=math.max(1,round(sh+dy)) else d.x=round(sx+dx);d.y=round(sy+dy) end;A.apply(eid);A.inspect(eid);if A.alignGuides then A.alignGuides(A.frames[eid]) end end) end
 o:SetScript('OnMouseDown',function(_,b) if b=='LeftButton' then start(o,false) else A.inspect(eid) end end);handle:SetScript('OnMouseDown',function() start(handle,true) end);if eid=='e47' then local mover=CreateFrame('Frame',nil,o);mover:SetSize(150,18);mover:SetPoint('BOTTOMRIGHT',o,'TOPRIGHT',0,3);mover:EnableMouse(true);local bg=mover:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.18,.14,.28,.95);local text=mover:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');text:SetAllPoints();text:SetText('All primary bars');mover:SetScript('OnMouseDown',function() start(mover,false) end) end
 end
end
function A.toggle(on)
 if on and A.combat() then A.say('Edit mode is unavailable in combat.');return end
 if on and not A.edit then local function cp(t) local r={} for k,v in pairs(t) do r[k]=type(v)=='table' and cp(v) or v end return r end;A.editSnapshot={elements=cp(ABRDB.elements or {}),action=cp(ABRDB.action or {})} end
 A.edit=on;if A.updateMinimap then A.updateMinimap() end;if not A.editor then return end;A.editor:SetShown(on);if not on then picker:Hide();if A.markersEditor then A.markersEditor:Hide() end;if A.unitTextEditor then A.unitTextEditor:Hide() end;if A.manaEditor then A.manaEditor:Hide() end end
 for _,f in pairs(A.frames) do if f.overlay then f.overlay:SetShown(on);f.overlay:EnableMouse(on and A.defaults[f.overlay.abrID or 'e1'].group~='actions' and A.defaults[f.overlay.abrID or 'e1'].group~='menu') end end
 if not A.combat() then A.refresh();if A.applyActions then A.applyActions() end end;if on then A.inspect(A.selected or A.order[1]) end
end

-- Undo button: put back every element and the action bars as they were when edit mode opened.
function A.undoEdit()
 if A.combat() or not A.editSnapshot then return end
 local function cp(t) local r={} for k,v in pairs(t) do r[k]=type(v)=='table' and cp(v) or v end return r end
 -- In place: other parts of ABR keep references to these tables.
 local function restore(live,saved) for k in pairs(live) do if saved[k]==nil then live[k]=nil end end;for k,v in pairs(saved) do live[k]=type(v)=='table' and cp(v) or v end end
 restore(ABRDB.elements,A.editSnapshot.elements)
 restore(ABRDB.action,A.editSnapshot.action)
 A.refresh();if A.applyActions then A.applyActions() end
 if A.selected then A.inspect(A.selected) end
 A.say('layout put back to how it was when edit mode opened.')
end

-- Alignment guides: while you drag a piece, a line shows across the screen when one of its
-- edges or its center lines up with another piece (left, center, right / top, middle, bottom).
local guideLayer,guideLines
local TOL=3
local function line(i)
 guideLines=guideLines or {}
 if not guideLines[i] then local t=guideLayer:CreateTexture(nil,'OVERLAY');t:SetColorTexture(.22,1,.08,.85);guideLines[i]=t end
 return guideLines[i]
end
function A.hideGuides() if guideLines then for _,t in ipairs(guideLines) do t:Hide() end end end
function A.alignGuides(moving)
 if not moving or not moving.GetLeft then return end
 if not guideLayer then guideLayer=CreateFrame('Frame',nil,UIParent);guideLayer:SetAllPoints();guideLayer:SetFrameStrata('TOOLTIP');guideLayer:EnableMouse(false) end
 A.hideGuides()
 local l,r,t,b=moving:GetLeft(),moving:GetRight(),moving:GetTop(),moving:GetBottom()
 if not (l and r and t and b) then return end
 local mx,my={l,(l+r)/2,r},{t,(t+b)/2,b}
 local n,vx,hy=0,{},{}
 local others={}
 for _,f in pairs(A.frames or {}) do if f~=moving and f:IsShown() then others[#others+1]=f end end
 if A.sideFrames then for _,f in pairs(A.sideFrames) do if f~=moving and f:IsShown() then others[#others+1]=f end end end
 for _,f in ipairs(others) do
  local ol,orr,ot,ob=f:GetLeft(),f:GetRight(),f:GetTop(),f:GetBottom()
  if ol and orr and ot and ob then
   for _,a in ipairs(mx) do for _,o in ipairs({ol,(ol+orr)/2,orr}) do if math.abs(a-o)<=TOL then vx[math.floor(o+.5)]=true end end end
   for _,a in ipairs(my) do for _,o in ipairs({ot,(ot+ob)/2,ob}) do if math.abs(a-o)<=TOL then hy[math.floor(o+.5)]=true end end end
  end
 end
 for x in pairs(vx) do n=n+1;local g=line(n);g:ClearAllPoints();g:SetPoint('TOP',UIParent,'TOPLEFT',x,0);g:SetPoint('BOTTOM',UIParent,'BOTTOMLEFT',x,0);g:SetWidth(1);g:Show() end
 for y in pairs(hy) do n=n+1;local g=line(n);g:ClearAllPoints();g:SetPoint('LEFT',UIParent,'BOTTOMLEFT',0,y);g:SetPoint('RIGHT',UIParent,'BOTTOMRIGHT',0,y);g:SetHeight(1);g:Show() end
end
