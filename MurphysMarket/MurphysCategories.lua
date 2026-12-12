-- Named display presets. Never stores item actions, item locks, or inventory contents.
local function copy(t)
    local out={}; for k,v in pairs(t or {}) do out[k]=type(v)=='table' and copy(v) or v end; return out
end
local function equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~='table' then return a==b end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function presets(scope)
    MurphysBagsDB=MurphysBagsDB or {}
    MurphysBagsDB.filterPresets=MurphysBagsDB.filterPresets or {}
    MurphysBagsDB.filterPresets[scope]=MurphysBagsDB.filterPresets[scope] or {}
    return MurphysBagsDB.filterPresets[scope]
end
function MurphysFilterPresets(button,scope,getState,applyState,defaultState)
    local parent=button:GetParent()
    local menu=CreateFrame('Frame',nil,UIParent,'BackdropTemplate')
    menu:SetSize(254,332); menu:SetPoint('TOPLEFT',button,'BOTTOMLEFT',0,-3)
    menu:SetFrameStrata('FULLSCREEN_DIALOG'); menu:SetFrameLevel(100); menu:SetClampedToScreen(true); menu:EnableMouse(true)
    menu:SetBackdrop({bgFile='Interface\\ChatFrame\\ChatFrameBackground',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}); menu:Hide()
    local function make(p,x,y,w,h,text,fn)
        local b=CreateFrame('Button',nil,p,'UIPanelButtonTemplate'); b:SetPoint('TOPLEFT',x,y); b:SetSize(w,h); b:SetText(text); b:RegisterForClicks('LeftButtonUp'); b:SetScript('OnClick',fn); return b
    end
    local heading=menu:CreateFontString(nil,'OVERLAY','GameFontNormal'); heading:SetPoint('TOPLEFT',12,-10); heading:SetText('Saved filters')
    local name=CreateFrame('EditBox',nil,menu,'InputBoxTemplate'); name:SetPoint('TOPLEFT',15,-35); name:SetSize(190,24); name:SetAutoFocus(false); name:SetMaxLetters(48)
    local status=menu:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); status:SetPoint('TOPLEFT',12,-64); status:SetWidth(230); status:SetJustifyH('LEFT'); status:SetText('Type a name, then click Save.')
    local active,page,pending=nil,1,nil
    local choices={}; local pageText,prev,nextPage
    local function message(t) status:SetText(t) end
    local function names()
        local out={}; for n,v in pairs(presets(scope)) do if type(n)=='string' and type(v)=='table' then out[#out+1]=n end end
        table.sort(out,function(a,b) if a:lower()==b:lower() then return a<b end; return a:lower()<b:lower() end); return out
    end
    function button:MurphyPresetUpdate()
        if active and equal(getState(),presets(scope)[active]) then self:SetText('Filter: '..active)
        elseif equal(getState(),defaultState) then self:SetText('Filter: All')
        else self:SetText('Load filter...') end
    end
    local function sync()
        local ns=names(); local pages=math.max(1,math.ceil(#ns/7)); page=math.max(1,math.min(page,pages))
        for i=1,7 do local n=ns[(page-1)*7+i]; local b=choices[i]; b.preset=n; b:SetText(n or ''); b:SetShown(n~=nil) end
        pageText:SetText(page..' / '..pages); prev:SetEnabled(page>1); nextPage:SetEnabled(page<pages)
    end
    local function close() name:ClearFocus(); menu:Hide(); pending=nil end
    local function load(n)
        if InCombatLockdown() then return end
        local s=presets(scope)[n]; if type(s)~='table' then return end
        active=n; close(); applyState(copy(s)); button:MurphyPresetUpdate()
    end
    local function store()
        if InCombatLockdown() then return end
        local n=name:GetText():match('^%s*(.-)%s*$')
        if not n or n=='' or n:find('[|%c]') then message('Enter a valid filter name.'); name:SetFocus(); return end
        local db=presets(scope)
        if db[n] and pending~=n then pending=n; message('Click Save again to overwrite.'); return end
        db[n]=copy(getState()); active=n; pending=nil; name:ClearFocus(); button:MurphyPresetUpdate(); close(); print("Murphy's Market: saved filter "..n.." ("..scope..").")
    end
    local icon='|TInterface\\AddOns\\MurphysMarket\\Media\\FilterSave:16:16|t'
    make(menu,212,-35,29,24,icon,store)
    name:SetScript('OnTextChanged',function() pending=nil; message('Type a name, then click Save.') end)
    name:SetScript('OnEnterPressed',store); name:SetScript('OnEscapePressed',close)
    make(menu,10,-86,234,24,'All / reset filters',function() if InCombatLockdown() then return end; active=nil; close(); applyState(copy(defaultState)); button:MurphyPresetUpdate() end)
    for i=1,7 do
        local b=make(menu,10,-112-(i-1)*24,234,23,'',function(self) if self.preset then load(self.preset) end end); choices[i]=b
    end
    prev=make(menu,10,-284,35,24,'<',function() page=page-1; sync() end)
    nextPage=make(menu,209,-284,35,24,'>',function() page=page+1; sync() end)
    pageText=menu:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); pageText:SetPoint('TOP',0,-291)
    local function open(focus)
        if InCombatLockdown() then return end
        local theme=MurphysWindowThemes[MurphysWindowFaction()]; menu:SetBackdropColor(theme.bg[1],theme.bg[2],theme.bg[3],1); menu:SetBackdropBorderColor(unpack(theme.border)); heading:SetTextColor(unpack(theme.color))
        pending=nil; name:SetText(''); sync(); GameTooltip:Hide(); menu:Show(); if focus then name:SetFocus() end
    end
    button:RegisterForClicks('LeftButtonUp'); button:SetScript('OnClick',function() if InCombatLockdown() then return end; if menu:IsShown() then close() else open(false) end end)
    local save=make(parent,600,-43,25,25,icon,function() if InCombatLockdown() then return end; if menu:IsShown() then store() else open(true) end end)
    save:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:AddLine('Save current filter'); GameTooltip:AddLine('Enter a name and click the floppy disk.',1,1,1,true); GameTooltip:Show() end)
    save:SetScript('OnLeave',function() GameTooltip:Hide() end)
    button:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_TOP'); GameTooltip:AddLine('Load a named filter'); if active then GameTooltip:AddLine(active,1,1,1,true) end; GameTooltip:Show() end)
    button:SetScript('OnLeave',function() GameTooltip:Hide() end)
    button:HookScript('OnHide',close); parent:HookScript('OnHide',close)
    menu:RegisterEvent('PLAYER_REGEN_DISABLED'); menu:SetScript('OnEvent',close)
end
