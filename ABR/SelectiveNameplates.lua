-- Keep enemy nameplate tokens available to SparklePanel, without visible bars.
-- ABR owns transparency independently of SparklePanel. Native world names are untouched.
local originals = setmetatable({}, {__mode = "k"})
local active = false
local hooked = setmetatable({}, {__mode = "k"})
local busy = setmetatable({}, {__mode = "k"})
local desired = setmetatable({}, {__mode = "k"})
local originalCVar
local defaults = {enabled=true,selected=100, other=0, debuffs=true, own=true, size=24, spacing=2, offset=5, countdown=true, stacks=true, tooltips=true, selective=true, showSelectedHealth=true, outlineSelectedName=true, pulseSelectedName=true, showOtherNames=true}
local function Settings()
    if not ABRDB then return defaults end
    if type(ABRDB.selectiveNameplates) ~= "table" then
        ABRDB.selectiveNameplates = {}
        local old = SparkleButtDB and SparkleButtDB.selectiveNameplates
        if type(old)=="table" then for k,v in pairs(old) do ABRDB.selectiveNameplates[k]=v end end
    end
    local d = ABRDB.selectiveNameplates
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
        if busy[self] or originals[self] == nil or not active or not Settings().enabled then return end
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
-- Keep only the selected plate's existing native name visible above the alpha-zero
-- plate. No secret text is inspected and no world-name CVars are changed.
local unpack = unpack or table.unpack
local outlined = setmetatable({}, {__mode="k"})
-- Accent for the selected name's letters. Combat events drive this flag;
-- InCombatLockdown can still read false in PLAYER_REGEN_DISABLED.
local inCombat = false
local yellow = {1,.92,.08}
local deepRed, brightRed = {.65,.05,.03}, {1,.16,.12}
-- Out of combat: yellow to red. In combat: deep to bright red, never yellow, so
-- the name always reads as "in combat". Tagged by someone else: gray, in or out
-- of combat. Too low to give XP: white, likewise. mix runs 0 to 1.
local targetTagged, targetNoXP = false, false -- refreshed by every Scan
local darkGray, lightGray = {.42,.42,.42}, {.68,.68,.68}
local softWhite, white = {.78,.78,.78}, {1,1,1}
-- The game's own "too low level to provide experience" check. If it gives no
-- readable answer, use the classic gray-level table.
local function GivesNoXP(unit)
    if Call(UnitIsPlayer,unit)~=false then return false end
    local trivial=Call(UnitIsTrivial,unit)
    if type(trivial)=="boolean" then return trivial end
    local mob,me=Call(UnitLevel,unit),Call(UnitLevel,"player")
    if type(mob)~="number" or type(me)~="number" or mob<=0 or me<6 then return false end
    local gray
    if me<40 then gray=me-math.floor(me/10)-5
    elseif me<60 then gray=me-math.floor(me/5)-1
    else gray=me-9 end
    return mob<=gray
end
local function BreathColor(mix)
    local from,to=yellow,brightRed
    if targetTagged then from,to=darkGray,lightGray
    elseif targetNoXP then from,to=softWhite,white
    elseif inCombat then from=deepRed end
    return from[1]+(to[1]-from[1])*mix, from[2]+(to[2]-from[2])*mix, from[3]+(to[3]-from[3])*mix
end
local function RestoreColor(name,r)
    r.tinted=nil
    pcall(name.SetTextColor,name,unpack(r.color,1,4))
end
local function ReadPublic(fn, obj)
    if type(fn)~="function" then return end
    local ok,a,b,c,d=pcall(fn,obj)
    if ok and Public(a) and Public(b) and Public(c) and Public(d) then return a,b,c,d end
end
local function RestoreName(name)
    local r=outlined[name]
    if not r then return end
    outlined[name]=nil
    if not Public(name) or (name.IsForbidden and Call(name.IsForbidden,name)~=false) then return end
    pcall(name.SetIgnoreParentAlpha,name,r.ignore)
    pcall(name.SetFont,name,r.font,r.size,r.flags or "")
    if r.tinted then RestoreColor(name,r) end
end
local function OutlineName(name, seen, nameSeen)
    if not name or not Public(name) or (name.IsForbidden and Call(name.IsForbidden,name)~=false) then return false end
    if type(name.SetIgnoreParentAlpha)~="function" or type(name.SetFont)~="function" then return false end
    local r=outlined[name]
    if not r then
        local f,size,flags=ReadPublic(name.GetFont,name)
        local ignore=Call(name.IsIgnoringParentAlpha,name)
        if type(f)~="string" or type(size)~="number" or type(ignore)~="boolean" then return false end
        r={font=f,size=size,flags=flags,ignore=ignore}
        -- Keep the native color for restoring even if it is secret; only blend
        -- from it when it is public, otherwise blend from white.
        local cOk,cr,cg,cb,ca=pcall(name.GetTextColor,name)
        if cOk then
            r.color={cr,cg,cb,ca}
            local pr,pg,pb=ReadPublic(name.GetTextColor,name)
            if type(pr)=="number" and type(pg)=="number" and type(pb)=="number" then r.base={pr,pg,pb} else r.base={1,1,1} end
        end
        local newFlags={"THICKOUTLINE"}
        for token in (flags or ""):gmatch("[^,%s]+") do
            if token~="OUTLINE" and token~="THICKOUTLINE" then newFlags[#newFlags+1]=token end
        end
        r.newFlags=table.concat(newFlags,",")
        outlined[name]=r
        local aOk,aResult=pcall(name.SetIgnoreParentAlpha,name,true)
        local fOk,fResult=pcall(name.SetFont,name,r.font,r.size,r.newFlags)
        if not aOk or aResult==false or not fOk or fResult==false then RestoreName(name); return false end
    else
        if Call(name.IsIgnoringParentAlpha,name)==false then pcall(name.SetIgnoreParentAlpha,name,true) end
        local f,size,flags=ReadPublic(name.GetFont,name)
        if f and (f~=r.font or size~=r.size or not (flags or ""):find("THICKOUTLINE",1,true)) then
            pcall(name.SetFont,name,r.font,r.size,r.newFlags)
        end
    end
    nameSeen[name]=true
    Hide(name,seen,1)
    return true
end

-- Full-length selected name. The native name is confined to the health bar's
-- width and its anchors cannot be read on this client, so it is never moved.
-- Instead a label on the same parent is centered on it with natural width, and
-- the native name is faded out beneath it. Text goes straight from GetText to
-- SetText. If the client rejects any of this, the native name is used as before.
-- Passing a unit draws a plain label for an enemy that is not highlighted: thin
-- outline, the game's reaction color, no breathing.
local labels = setmetatable({}, {__mode="k"})
local shownLabels = setmetatable({}, {__mode="k"})
local failedLabels = setmetatable({}, {__mode="k"})
local function HideLabel(name)
    local l=shownLabels[name]
    shownLabels[name]=nil
    if l then pcall(l.text.Hide,l.text) end
end
-- Hostile red, neutral yellow, as on native world names; gray if tapped by others,
-- white if too low to give XP.
-- The color may be secret, so it is only handed on, never inspected.
local function ColorByReaction(text, unit)
    if Call(UnitIsTapDenied,unit)==true then text:SetTextColor(.5,.5,.5,1); return end
    if GivesNoXP(unit) then text:SetTextColor(1,1,1,1); return end
    if pcall(function()
        local r,g,b=UnitSelectionColor(unit)
        text:SetTextColor(r,g,b)
    end) then return end
    if Call(UnitReaction,unit,"player")==4 then text:SetTextColor(1,1,0,1) else text:SetTextColor(1,.1,.1,1) end
end
local function ShowLabel(name, unit)
    if failedLabels[name] or not name or not Public(name) or (name.IsForbidden and Call(name.IsForbidden,name)~=false) then return false end
    local f,size,flags=ReadPublic(name.GetFont,name)
    if type(f)~="string" or type(size)~="number" then return false end
    local ok=pcall(function()
        local l=labels[name]
        if not l then
            l={text=name:GetParent():CreateFontString(nil,"OVERLAY")}
            l.text:Hide()
            l.text:SetIgnoreParentAlpha(true)
            l.text:SetPoint("CENTER",name,"CENTER",0,0)
            labels[name]=l
        end
        local t=l.text
        local glow=unit==nil
        if not shownLabels[name] or l.glow~=glow then
            l.glow=glow; l.tinted=nil
            local newFlags={glow and "THICKOUTLINE" or "OUTLINE"}
            for token in (flags or ""):gmatch("[^,%s]+") do
                if token~="OUTLINE" and token~="THICKOUTLINE" then newFlags[#newFlags+1]=token end
            end
            t:SetFont(f,size,table.concat(newFlags,","))
            t:SetWordWrap(false)
            local scale=Call(name.GetTextScale,name)
            if type(scale)=="number" then t:SetTextScale(scale) end
            local cr,cg,cb=ReadPublic(name.GetTextColor,name)
            if type(cr)=="number" and type(cg)=="number" and type(cb)=="number" then l.base={cr,cg,cb} else l.base={1,1,1} end
            t:SetTextColor(l.base[1],l.base[2],l.base[3],1)
        end
        if glow then
            t:SetText(name:GetText())
            if Call(name.IsShown,name)==false then t:Hide() else t:Show() end
        else
            -- Blizzard may hide, and stop updating, names of unselected units.
            t:SetText((UnitName(unit)))
            ColorByReaction(t,unit) -- refreshed, as neutral enemies can turn hostile
            t:Show()
        end
        shownLabels[name]=l
    end)
    if not ok then
        failedLabels[name]=true
        if labels[name] then pcall(labels[name].text.Hide,labels[name].text) end
        shownLabels[name]=nil
    end
    return ok
end
local function HighlightName(name, seen, nameSeen)
    if ShowLabel(name) then
        if outlined[name] then RestoreName(name) end
        nameSeen[name]=true
        Hide(name,seen,0)
        return true
    end
    return OutlineName(name,seen,nameSeen)
end

-- The selected name's letters breathe in color (see BreathColor):
-- 1.1s in, 1.1s out on one public clock. Nothing is drawn behind the text.
local breath=0
local function PulseName(dt)
    breath=(breath+dt)%2.2
    local pulse=Settings().pulseSelectedName
    local breathe=pulse and (1-math.cos(breath*math.pi/1.1))*.5 or .3
    local recolor=pulse or targetTagged or targetNoXP -- these still apply with the pulse off
    for _,l in pairs(shownLabels) do
        local n=l.base
        if recolor and l.glow then
            l.tinted=true
            local cr,cg,cb=BreathColor(breathe)
            pcall(l.text.SetTextColor,l.text,cr,cg,cb,1)
        elseif l.tinted then
            l.tinted=nil
            pcall(l.text.SetTextColor,l.text,n[1],n[2],n[3],1)
        end
    end
    for name,r in pairs(outlined) do
        if Public(name) and (not name.IsForbidden or Call(name.IsForbidden,name)==false) then
            if recolor and r.color then
                local cr,cg,cb=BreathColor(breathe)
                r.tinted=true
                pcall(name.SetTextColor,name,cr,cg,cb,1)
            elseif r.tinted then
                RestoreColor(name,r)
            end
        end
    end
end
local function SetCombatAccent(combat)
    if inCombat==combat then return end
    inCombat=combat
    PulseName(0) -- recolor now, keeping the current breathing phase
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
        b.cool=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate"); b.cool:SetAllPoints(); b.cool:EnableMouse(false); if b.cool.SetHideCountdownNumbers then b.cool:SetHideCountdownNumbers(true) end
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
-- ABR keeps enemy plates switched on (but invisible) for the selected name, so
-- the native Show Enemy Nameplates key would appear dead. While enabled, that key
-- toggles the other enemies' names instead; as a click binding it works in combat.
local namesButton, boundKeys, namesCheck
local cvarOn, uptime = false, 0
-- ABR names belong above heads. This game setting puts nameplates at the feet instead
-- and can be left behind by another addon, even after that addon is removed. Checked
-- once per login, out of combat, after saved settings have arrived from the server.
local headsChecked = false
local function NamesAboveHeads(get, set)
    if headsChecked or uptime <= 5 or not set then return end
    headsChecked = true
    -- HealthRing needs the feet position while its ring is in use.
    local hr = type(SlashCmdList)=="table" and SlashCmdList.HEALTHRING and HealthRingDB
    if type(hr)=="table" and hr.enabled~=false and hr.feet~=false then return end
    local where = Call(get, "nameplateOtherAtBase")
    if where ~= nil and tostring(where) ~= "0" then pcall(set, "nameplateOtherAtBase", "0") end
end
-- alpha.96 switched these game settings off; this only puts back what it saved.
local gameNames = {"UnitNameNPC","UnitNameHostleNPC"}
local function GameNames(get, set, on)
    if not set or type(ABRDB)~="table" then return end
    if on then
        ABRDB.savedGameNames = ABRDB.savedGameNames or {}
        for _,k in ipairs(gameNames) do
            local v = Call(get, k)
            if v ~= nil and tostring(v) ~= "0" then
                if ABRDB.savedGameNames[k] == nil then ABRDB.savedGameNames[k] = tostring(v) end
                pcall(set, k, "0")
            end
        end
    elseif ABRDB.savedGameNames then
        for k,v in pairs(ABRDB.savedGameNames) do pcall(set, k, v) end
        ABRDB.savedGameNames = nil
    end
end
local function ToggleOtherNames()
    local d=Settings()
    d.showOtherNames=not d.showOtherNames
    if namesCheck then namesCheck:SetChecked(d.showOtherNames) end
end
local function SyncNamesKey(enabled, onClick)
    if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings then return end
    local keys=enabled and {GetBindingKey("NAMEPLATES")} or {}
    local wanted=table.concat(keys," ")
    if wanted==(boundKeys or "") then return end
    if not namesButton then
        namesButton=CreateFrame("Button","ABRNamesToggle",UIParent)
        namesButton:SetScript("OnClick",onClick)
    end
    ClearOverrideBindings(namesButton)
    for _,key in ipairs(keys) do SetOverrideBindingClick(namesButton,false,key,"ABRNamesToggle","LeftButton") end
    boundKeys=wanted
end
-- The target already has its highlighted name, so never give it a plain one too.
local function SameAsTarget(unit, plate, targetPlate)
    if plate==targetPlate then return true end
    if Call(UnitIsUnit,unit,"target")==true then return true end
    local a,b=Call(UnitGUID,unit),Call(UnitGUID,"target")
    return type(a)=="string" and a==b
end
-- The target's plate can carry a second name (seen in Forever inside a child frame of
-- UnitFrame) that stays visible over ABR's breathing name. Fade every other text on the
-- selected plate; aura counts are left alone. Hide() restores them when the target changes.
local function HideOtherTexts(f, keep, seen, depth)
    if depth > 6 or not f or not Public(f) then return end
    if f.IsForbidden and Call(f.IsForbidden, f) ~= false then return end
    local regions = {pcall(f.GetRegions, f)}
    for i = 2, #regions do
        local t = regions[i]
        if t and t ~= keep and Public(t) and not keep[t] and Call(t.GetObjectType, t) == "FontString" then Hide(t, seen, 0) end
    end
    local kids = {pcall(f.GetChildren, f)}
    for i = 2, #kids do
        local c = kids[i]
        if c and Public(c) and Call(c.GetObjectType, c) ~= "Cooldown" then
            local aura = false
            pcall(function() for k, v in pairs(f) do if v == c and type(k) == "string" and (k:find("ura") or k:find("uff")) then aura = true end end end)
            if not aura then HideOtherTexts(c, keep, seen, depth + 1) end
        end
    end
end
local probe -- /abr nameplates probe: one scan, reported in chat
local Scan
function Scan()
    local enabled = ABRDB and Settings().enabled
    local locked = InCombatLockdown and InCombatLockdown()
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    local seen, nameSeen = {}, {}
    targetTagged = Call(UnitIsTapDenied,"target")==true
    targetNoXP = not targetTagged and Call(UnitExists,"target")==true and GivesNoXP("target")
    local selectedAnchor
    local d=Settings()
    local targetPlate=C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit,"target")
    if enabled then
        if not active then originalCVar = Call(get, "nameplateShowEnemies"); active = true end
        if not locked then NamesAboveHeads(get, set) end
        local shown = Call(get, "nameplateShowEnemies")
        if shown == "1" then
            cvarOn = true
        elseif not locked and set then
            -- Switched off some other way (options, show-all key): same meaning as
            -- the key. Ignored at login while saved settings are still arriving.
            if cvarOn and shown == "0" and uptime > 5 then ToggleOtherNames() end
            cvarOn = false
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
                            -- Names-only selected mode uses the same native world-name path
                            -- as unselected enemies, without altering their opacity or aura row.
                            if selected and not d.showSelectedHealth then value = 0 end
                            if selected then selectedAnchor=upper or lower or plate end
                            local highlight = selected and not d.showSelectedHealth and d.outlineSelectedName
                            local name = highlight and ((upper and upper.name) or (lower and lower.name))
                            if upper then
                                Hide(upper, seen, value)
                                if selected and upper.name and not (upper.name==name and HighlightName(name,seen,nameSeen)) then Hide(upper.name,seen,0) end
                            end
                            if lower and lower ~= upper then
                                Hide(lower, seen, value)
                                if selected and lower.name and not (lower.name==name and HighlightName(name,seen,nameSeen)) then Hide(lower.name,seen,0) end
                            end
                            if not upper and not lower then Hide(plate, seen, value) end
                            if highlight then
                                local keep = {}
                                for _, l in pairs(labels) do keep[l.text] = true end
                                if upper and upper.name then keep[upper.name] = true end
                                if lower and lower.name then keep[lower.name] = true end
                                pcall(HideOtherTexts, plate, keep, seen, 0)
                            end
                            if probe and (selected or Call(UnitIsUnit,unit,"target")~=false or SameAsTarget(unit,{},nil)) then
                                probe[#probe+1]=string.format("%s: selected %s, same plate %s, UnitIsUnit %s, same GUID %s, two frames %s, two names %s, highlight %s",
                                    tostring(unit),tostring(selected),tostring(plate==targetPlate),tostring(Call(UnitIsUnit,unit,"target")),
                                    tostring(SameAsTarget(unit,{},nil)),tostring(upper~=nil and lower~=nil and upper~=lower),
                                    tostring(upper and lower and upper.name and lower.name and upper.name~=lower.name or false),tostring(highlight and true or false))
                            end
                            -- Plain names for enemies whose plate is fully hidden.
                            if d.showOtherNames and value==0 and not highlight and not (selected and d.showSelectedHealth) and type(unit)=="string" then
                                local plain=(upper and upper.name) or (lower and lower.name)
                                if plain and not SameAsTarget(unit,plate,targetPlate) and ShowLabel(plain,unit) then
                                    if outlined[plain] then RestoreName(plain) end
                                    nameSeen[plain]=true
                                    -- Other addons (YUI) draw a second name on the plate; keep only this one.
                                    local keep = {[plain]=true}
                                    for _, l in pairs(labels) do keep[l.text] = true end
                                    pcall(HideOtherTexts, plate, keep, seen, 0)
                                end
                            end
                        end
                    end
                end
            end
        end
    elseif active and not locked then
        if originalCVar and set then pcall(set, "nameplateShowEnemies", originalCVar) end
        active = false
        originalCVar = nil
        cvarOn = false
    end
    if not locked and type(ABRDB)=='table' and ABRDB.savedGameNames then GameNames(get, set, false) end -- undo alpha.96
    if not locked then pcall(SyncNamesKey, enabled, function() ToggleOtherNames(); Scan() end) end
    for name in pairs(outlined) do if not nameSeen[name] then RestoreName(name) end end
    for name in pairs(shownLabels) do if not nameSeen[name] then HideLabel(name) end end
    PulseName(0)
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
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:RegisterEvent("NAME_PLATE_UNIT_ADDED")
watcher:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
-- Some client builds expose creation before unit assignment.
pcall(watcher.RegisterEvent, watcher, "NAME_PLATE_CREATED")
watcher:SetScript("OnEvent", function(_, event, arg)
    if event == "UNIT_AURA" and arg ~= "target" then return end
    if event == "PLAYER_REGEN_DISABLED" then SetCombatAccent(true); return end
    if event == "PLAYER_REGEN_ENABLED" then SetCombatAccent(false) end
    -- A reload during combat fires no transition event, so seed the state once.
    if event == "PLAYER_LOGIN" then SetCombatAccent((InCombatLockdown and InCombatLockdown()) and true or false) end
    if event == "PLAYER_TARGET_CHANGED" then HideAuras() end
    if event == "NAME_PLATE_CREATED" and type(arg) == "table" and ABRDB and Settings().enabled then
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
    if next(outlined) or next(shownLabels) then PulseName(dt) end
    elapsed = elapsed + dt
    if uptime <= 5 then uptime = uptime + dt end
    if elapsed >= 0.15 then elapsed = 0; Scan() end
end)

-- Settings panel: no changes to other SparkleButt modules or native CVars.
local panel, healthCheck
function ABR.nameplatesHealthCommand(msg)
    local d=Settings()
    if msg=="on" then d.showSelectedHealth=true
    elseif msg=="off" then d.showSelectedHealth=false
    else d.showSelectedHealth=not d.showSelectedHealth end
    if healthCheck then healthCheck:SetChecked(d.showSelectedHealth) end
    Scan()
    if ABR.say then ABR.say("Selected enemy health bar: "..(d.showSelectedHealth and "ON" or "OFF")) end
end
function ABR.nameplatesProbe()
    probe={}
    local ok,err=pcall(Scan)
    local lines=probe; probe=nil
    local say=ABR.say or print
    say("Nameplate probe: target plate found "..tostring(C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit,"target")~=nil)..", other names "..tostring(Settings().showOtherNames)..(ok and "" or ", error "..tostring(err)))
    if #lines==0 then say("  no plate matched your target") end
    for _,l in ipairs(lines) do say("  "..l) end
    local plate=C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit,"target")
    if plate then
        local ours={}
        for n,l in pairs(labels) do ours[l.text]=true end
        local count=0
        local function key(parent,obj)
            local found
            pcall(function() for k,v in pairs(parent) do if v==obj and type(k)=="string" then found=k; break end end end)
            return found or "?"
        end
        local function walk(f,path,depth)
            if depth>6 or count>14 then return end
            local regions={pcall(f.GetRegions,f)}
            for i=2,#regions do
                local r=regions[i]
                if Public(r) and Call(r.GetObjectType,r)=="FontString" and Call(r.IsVisible,r)==true then
                    count=count+1
                    local txt=Call(r.GetText,r)
                    say(string.format("  text %s.%s: %s, alpha %s, ignores parent alpha %s%s",path,key(f,r),
                        type(txt)=="string" and ('"'..txt..'"') or "hidden text",tostring((Call(r.GetAlpha,r))),
                        tostring((Call(r.IsIgnoringParentAlpha,r))),ours[r] and " (ABR's)" or ""))
                end
            end
            local kids={pcall(f.GetChildren,f)}
            for i=2,#kids do
                local c=kids[i]
                if Public(c) and c and (not c.IsForbidden or Call(c.IsForbidden,c)==false) then
                    walk(c,path.."."..key(f,c),depth+1)
                end
            end
        end
        walk(plate,"plate",0)
        if count==0 then say("  no visible text found on the target's plate") end
    end
    say("Screenshot this for Claude.")
end
function ABR.nameplatesOpen()
    if panel then if panel:IsShown() then panel:Hide() else panel:Show() end; return end
    local d=Settings()
    panel=CreateFrame("Frame","ABRSelectiveNameplates",UIParent,"BackdropTemplate")
    panel:SetSize(400,608); panel:SetPoint("CENTER"); panel:SetFrameStrata("DIALOG")
    panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}); panel:SetBackdropColor(.08,.09,.11,.98); panel:SetBackdropBorderColor(.35,.39,.42,1)
    panel:EnableMouse(true); panel:SetMovable(true); panel:RegisterForDrag("LeftButton"); panel:SetScript("OnDragStart",panel.StartMoving); panel:SetScript("OnDragStop",panel.StopMovingOrSizing)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOP",0,-16); title:SetText("Selective Nameplates")
    local info=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); info:SetPoint("TOP",0,-40); info:SetText("ABR owns enemy nameplate visibility")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT")
    local y=-65
    local function check(key,label)
        local b=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate"); b:SetPoint("TOPLEFT",16,y); b:SetChecked(d[key]); b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlight"); b.text:SetPoint("LEFT",b,"RIGHT",4,0); b.text:SetText(label)
        b:SetScript("OnClick",function(self) d[key]=self:GetChecked() and true or false; Scan() end); y=y-26
        return b
    end
    local function slider(key,label,lo,hi)
        local b=CreateFrame("Slider",nil,panel,"OptionsSliderTemplate"); b:SetPoint("TOPLEFT",25,y-15); b:SetSize(350,16); b:SetMinMaxValues(lo,hi); b:SetValueStep(1); b:SetObeyStepOnDrag(true); b:SetValue(d[key]);
        local t=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); t:SetPoint("BOTTOM",b,"TOP",0,3); t:SetText(label..": "..d[key]); b:SetScript("OnValueChanged",function(_,v) d[key]=math.floor(v+.5); t:SetText(label..": "..d[key]); Scan() end); y=y-43
    end
    check("enabled","Enable selective nameplates"); check("selective","Show selected enemy visuals"); healthCheck=check("showSelectedHealth","Show selected enemy health bar"); check("outlineSelectedName","Outline selected name (bar off)"); check("pulseSelectedName","Pulse selected name glow"); namesCheck=check("showOtherNames","Show other enemy names (nameplate key)"); check("debuffs","Show selected enemy debuffs"); check("own","Only my debuffs"); check("countdown","Show cooldown sweep"); check("stacks","Show stacks"); check("tooltips","Show spell tooltips")
    slider("selected","Selected opacity %",0,100); slider("other","Other enemies opacity %",0,100); slider("size","Icon size",12,32); slider("spacing","Icon spacing",0,10); slider("offset","Vertical offset",0,30)
    panel:Show()
end
