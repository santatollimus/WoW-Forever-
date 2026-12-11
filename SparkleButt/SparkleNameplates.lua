-- Keep enemy nameplate tokens available to SparklePanel, without visible bars.
-- Transparency is active only while the combat panel is enabled.
local originals = setmetatable({}, {__mode = "k"})
local active = false
local hooked = setmetatable({}, {__mode = "k"})
local busy = setmetatable({}, {__mode = "k"})
local desired = setmetatable({}, {__mode = "k"})
local originalCVar
local defaults = {selected=100, other=0, debuffs=true, own=true, size=24, spacing=2, offset=5, countdown=true, stacks=true, tooltips=true, selective=true}
local function Settings()
    if not SparkleButtDB then return defaults end
    if type(SparkleButtDB.selectiveNameplates) ~= "table" then SparkleButtDB.selectiveNameplates = {} end
    local d = SparkleButtDB.selectiveNameplates
    for k,v in pairs(defaults) do if type(d[k]) ~= type(v) then d[k]=v end end
    return d
end
local function Public(v)
    return not (issecretvalue and issecretvalue(v))
end
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok and Public(value) then return value end
end
local function Alpha(frame, value)
    if not frame or not Public(frame) then return end
    if frame.IsForbidden and Call(frame.IsForbidden, frame) ~= false then return end
    if not frame.SetAlpha then return end
    return pcall(frame.SetAlpha, frame, value)
end
-- Reassert opacity synchronously when Blizzard resets a tracked visual.
local function Arm(frame)
    if hooked[frame] then return end
    hooked[frame] = true
    local function Enforce(self)
        if busy[self] or originals[self] == nil or not active or not (SparkleButtDB and SparkleButtDB.panelEnabled) then return end
        local value = desired[self] or 0
        if Call(self.GetAlpha, self) == value then return end
        busy[self] = true
        Alpha(self, value)
        busy[self] = nil
    end
    if type(hooksecurefunc) == "function" then
        pcall(hooksecurefunc, frame, "SetAlpha", Enforce)
    end
    if type(frame.HookScript) == "function" then
        pcall(frame.HookScript, frame, "OnShow", Enforce)
    end
end
local function Hide(frame, seen, value)
    value = value or 0
    if not frame or not Public(frame) then return end
    if frame.IsForbidden and Call(frame.IsForbidden, frame) ~= false then return end
    local alpha = Call(frame.GetAlpha, frame)
    if originals[frame] == nil then
        if type(alpha) ~= "number" then return end
        originals[frame] = alpha
    end
    seen[frame] = true
    desired[frame] = value
    Arm(frame)
    if alpha ~= value then Alpha(frame, value) end
end
-- A single reusable aura row follows the selected plate, never changes its unit.
local row, icons = nil, {}
local function HideAuras()
    if row then row:Hide() end
    for _, b in ipairs(icons) do b:Hide(); b.index=nil end
end
local function MakeRow()
    row=CreateFrame("Frame",nil,UIParent)
    row:SetSize(1,1); row:EnableMouse(false); row:Hide()
    for i=1,12 do
        local b=CreateFrame("Button",nil,row)
        b.texture=b:CreateTexture(nil,"ARTWORK"); b.texture:SetAllPoints()
        b.cool=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate"); b.cool:SetAllPoints(); b.cool:EnableMouse(false)
        b.count=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); b.count:SetPoint("BOTTOMRIGHT",-1,1)
        b:SetScript("OnEnter",function(self)
            if not Settings().tooltips or not self.index then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            local ok=pcall(GameTooltip.SetUnitDebuff,GameTooltip,"target",self.index,self.filter)
            if ok then GameTooltip:Show() else GameTooltip:Hide() end
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        b:Hide(); icons[i]=b
    end
end
local function UpdateAuras(anchor)
    local d=Settings()
    if not anchor or not d.selective or not d.debuffs or d.selected<=0 or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then HideAuras(); return end
    if not row then MakeRow() end
    local filter=d.own and "HARMFUL|PLAYER" or "HARMFUL"
    local count=0
    for i,b in ipairs(icons) do
        b.index=nil
        local a=Call(C_UnitAuras.GetAuraDataByIndex,"target",i,filter)
        if type(a)=="table" then
            local ok=pcall(b.texture.SetTexture,b.texture,a.icon)
            if ok then
                count=count+1; b.index=i; b.filter=filter
                b:SetSize(d.size,d.size); b:ClearAllPoints(); b:SetPoint("LEFT",row,"LEFT",(count-1)*(d.size+d.spacing),0)
                b:EnableMouse(d.tooltips)
                b.count:SetText("")
                if d.stacks and (not Public(a.applications) or (type(a.applications)=="number" and a.applications>1)) then pcall(b.count.SetFormattedText,b.count,"%d",a.applications) end
                b.cool:Hide()
                if d.countdown and Public(a.duration) and Public(a.expirationTime) and type(a.duration)=="number" and type(a.expirationTime)=="number" and a.duration>0 then
                    if pcall(b.cool.SetCooldown,b.cool,a.expirationTime-a.duration,a.duration) then b.cool:Show() end
                end
                b:Show()
            end
        end
        if not b.index then b:Hide() end
    end
    if count==0 then HideAuras(); return end
    row:SetSize(count*(d.size+d.spacing)-d.spacing,d.size)
    row:ClearAllPoints(); row:SetPoint("BOTTOM",anchor,"TOP",0,d.offset)
    row:SetAlpha(d.selected/100); row:Show()
end
local function Scan()
    local enabled = SparkleButtDB and SparkleButtDB.panelEnabled
    local locked = InCombatLockdown and InCombatLockdown()
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    local seen = {}
    local selectedAnchor
    local d=Settings()
    local targetPlate=C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit,"target")
    if enabled then
        if not active then originalCVar = Call(get, "nameplateShowEnemies"); active = true end
        if not locked and Call(get, "nameplateShowEnemies") ~= "1" and set then
            pcall(set, "nameplateShowEnemies", "1")
        end
        local plates = C_NamePlate and Call(C_NamePlate.GetNamePlates)
        if type(plates) == "table" then
            for _, plate in ipairs(plates) do
                if Public(plate) and plate and (not plate.IsForbidden or Call(plate.IsForbidden, plate) == false) then
                    local unit = plate.namePlateUnitToken or plate.unitToken
                    local friendsOff = Call(get, "nameplateShowFriends") == "0"
                    if Public(unit) and (type(unit) == "string" or (unit == nil and friendsOff)) then
                        local enemy
                        if type(unit) == "string" then enemy = Call(UnitCanAttack, "player", unit) end
                        -- Unknown combat reactions are treated as enemies only if friendly plates are off.
                        if enemy == true or (enemy == nil and Call(get, "nameplateShowFriends") == "0") then
                            local upper, lower = plate.UnitFrame, plate.unitFrame
                            local selected = d.selective and (plate == targetPlate or (type(unit)=="string" and Call(UnitIsUnit,unit,"target")==true))
                            local value = d.selective and (selected and d.selected or d.other)/100 or 0
                            if selected then selectedAnchor=upper or lower or plate end
                            if upper then Hide(upper, seen, value) end
                            if lower and lower ~= upper then Hide(lower, seen, value) end
                            if not upper and not lower then Hide(plate, seen, value) end
                        end
                    end
                end
            end
        end
    elseif active and not locked then
        if originalCVar and set then pcall(set, "nameplateShowEnemies", originalCVar) end
        active = false
        originalCVar = nil
    end
    for frame, alpha in pairs(originals) do
        -- Keep recycled, unlisted visuals blank while friendly plates are off.
        -- When friendly plates are enabled, revert to per-unit classification.
        if not seen[frame] then
            local keep = enabled and Call(get, "nameplateShowFriends") == "0" and not Call(frame.IsShown, frame)
            if not keep then
                desired[frame] = nil
                originals[frame] = nil -- disarm before restoring opacity
                if not Alpha(frame, alpha) then originals[frame] = alpha end
            end
        end
    end
    if not pcall(UpdateAuras, selectedAnchor) then HideAuras() end
end
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
watcher:RegisterEvent("UNIT_AURA")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:RegisterEvent("NAME_PLATE_UNIT_ADDED")
watcher:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
-- Some client builds expose creation before unit assignment.
pcall(watcher.RegisterEvent, watcher, "NAME_PLATE_CREATED")
watcher:SetScript("OnEvent", function(_, event, arg)
    if event == "UNIT_AURA" and arg ~= "target" then return end
    if event == "PLAYER_TARGET_CHANGED" then HideAuras() end
    if event == "NAME_PLATE_CREATED" and type(arg) == "table" and SparkleButtDB and SparkleButtDB.panelEnabled then
        local get = (C_CVar and C_CVar.GetCVar) or GetCVar
        if Call(get, "nameplateShowFriends") == "0" and Public(arg) and (not arg.IsForbidden or Call(arg.IsForbidden, arg) == false) then
            local seen = {}
            if arg.UnitFrame then Hide(arg.UnitFrame, seen) end
            if arg.unitFrame and arg.unitFrame ~= arg.UnitFrame then Hide(arg.unitFrame, seen) end
            if not arg.UnitFrame and not arg.unitFrame then Hide(arg, seen) end
        end
        return
    end
    Scan()
end)
local elapsed = 0
watcher:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed >= 0.15 then elapsed = 0; Scan() end
end)

-- Settings panel: no changes to other SparkleButt modules or native CVars.
local panel
function SparkleButtNameplatesOpen()
    if panel then if panel:IsShown() then panel:Hide() else panel:Show() end; return end
    local d=Settings()
    panel=CreateFrame("Frame","SparkleButtSelectiveNameplates",UIParent,"BackdropTemplate")
    panel:SetSize(400,470); panel:SetPoint("CENTER"); panel:SetFrameStrata("DIALOG")
    panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}); panel:SetBackdropColor(.08,.09,.11,.98); panel:SetBackdropBorderColor(.35,.39,.42,1)
    panel:EnableMouse(true); panel:SetMovable(true); panel:RegisterForDrag("LeftButton"); panel:SetScript("OnDragStart",panel.StartMoving); panel:SetScript("OnDragStop",panel.StopMovingOrSizing)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOP",0,-16); title:SetText("Selective Nameplates")
    local info=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); info:SetPoint("TOP",0,-40); info:SetText("Active while SparklePanel is enabled")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT")
    local y=-65
    local function check(key,label)
        local b=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate"); b:SetPoint("TOPLEFT",16,y); b:SetChecked(d[key]); b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlight"); b.text:SetPoint("LEFT",b,"RIGHT",4,0); b.text:SetText(label)
        b:SetScript("OnClick",function(self) d[key]=self:GetChecked() and true or false; Scan() end); y=y-26
    end
    local function slider(key,label,lo,hi)
        local b=CreateFrame("Slider",nil,panel,"OptionsSliderTemplate"); b:SetPoint("TOPLEFT",25,y-15); b:SetSize(350,16); b:SetMinMaxValues(lo,hi); b:SetValueStep(1); b:SetObeyStepOnDrag(true); b:SetValue(d[key]);
        local t=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); t:SetPoint("BOTTOM",b,"TOP",0,3); t:SetText(label..": "..d[key]); b:SetScript("OnValueChanged",function(_,v) d[key]=math.floor(v+.5); t:SetText(label..": "..d[key]); Scan() end); y=y-43
    end
    check("selective","Show selected enemy"); check("debuffs","Show selected enemy debuffs"); check("own","Only my debuffs"); check("countdown","Show cooldown timer"); check("stacks","Show stacks"); check("tooltips","Show spell tooltips")
    slider("selected","Selected opacity %",0,100); slider("other","Other enemies opacity %",0,100); slider("size","Icon size",12,32); slider("spacing","Icon spacing",0,10); slider("offset","Vertical offset",0,30)
    panel:Show()
end
