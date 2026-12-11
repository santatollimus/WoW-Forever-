local A=ABR
local saved={}
local lastError
local function settings()
 if type(ABRDB.minimapAuto)~='table' then ABRDB.minimapAuto={combat=true,target=true} end
 return ABRDB.minimapAuto
end
function A.updateMinimap()
 if not A.ready then return end
 local d=settings()
 local target=A.safe(UnitExists,'target')
 local hide=not A.edit and ((d.combat and A.combat()) or (d.target and A.public(target) and target))
 local frames={Minimap,MinimapCluster,GameTimeFrame,AddonCompartmentFrame}
 local function locked(f) return A.combat() and f.IsProtected and A.safe(f.IsProtected,f)~=false end
 local function change(f,show)
  local ok,err=pcall(show and f.Show or f.Hide,f)
  if not ok then lastError=tostring(err) end
  return ok
 end
 if hide then
  for _,f in pairs(frames) do
   if f and f.IsShown and not locked(f) and A.safe(f.IsShown,f)==true then
    if change(f,false) then saved[f]=true end
   end
  end
 else
  for f in pairs(saved) do
   if not locked(f) and (A.safe(f.IsShown,f)==true or change(f,true)) then saved[f]=nil end
  end
 end
end
local panel
function A.minimapCommand(msg)
 local d=settings()
 if msg=='minimap off' then d.combat=false;d.target=false;A.updateMinimap();A.say('Automatic minimap hiding OFF');return end
 if msg=='minimap on' then d.combat=true;d.target=true;A.updateMinimap();A.say('Automatic minimap hiding ON');return end
 if msg=='minimap probe' then A.say('Minimap error: '..tostring(lastError or 'none')..'; combat='..tostring(d.combat)..'; target='..tostring(d.target));return end
 if not panel then
  panel=CreateFrame('Frame',nil,UIParent,'BackdropTemplate');panel:SetSize(330,145);panel:SetPoint('CENTER',UIParent,'CENTER',320,0);panel:SetFrameStrata('DIALOG');panel:EnableMouse(true)
  panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});panel:SetBackdropColor(.1,.11,.14,.98)
  local title=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('TOPLEFT',12,-12);title:SetText('ABR / Minimap visibility')
  local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton');close:SetPoint('TOPRIGHT')
  for i,key in ipairs({'combat','target'}) do
   local b=CreateFrame('CheckButton',nil,panel,'UICheckButtonTemplate');b:SetPoint('TOPLEFT',12,-32-(i-1)*32);b:SetSize(26,26)
   local l=panel:CreateFontString(nil,'OVERLAY','GameFontNormal');l:SetPoint('LEFT',b,'RIGHT',4,0);l:SetText(key=='combat' and 'Hide during combat' or 'Hide while a target is selected')
   b:SetScript('OnClick',function(self) settings()[key]=not not self:GetChecked();A.updateMinimap() end);panel[key]=b
  end
  panel:Hide()
 end
 panel.combat:SetChecked(d.combat);panel.target:SetChecked(d.target);panel:SetShown(not panel:IsShown())
end
local e=CreateFrame('Frame');for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED'}) do e:RegisterEvent(event) end
e:SetScript('OnEvent',A.updateMinimap)
-- Reconcile only on state changes; no competing opacity polling.
local hooked=false
local function installHooks()
 if hooked or not Minimap then return end
 hooked=true
 for _,f in pairs({Minimap,MinimapCluster}) do
  if f and f.HookScript then f:HookScript('OnShow',function(self)
   if not A.ready or A.edit then return end
   local d=settings();local t=A.safe(UnitExists,'target')
   if (d.combat and A.combat()) or (d.target and A.public(t) and t) then
    if not (A.combat() and self.IsProtected and A.safe(self.IsProtected,self)~=false) then
     local ok,err=pcall(self.Hide,self);if ok then saved[self]=true else lastError=tostring(err) end
    end
   end
  end) end
 end
end
e:SetScript('OnEvent',function() installHooks();A.updateMinimap() end)
