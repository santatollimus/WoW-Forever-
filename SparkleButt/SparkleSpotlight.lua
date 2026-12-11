-- SparkleSpotlight v0.6.66: native target-priority model highlight probe,
-- plus v0.6.59 party-only nameplate markers and in-instance roster.
-- The client does not expose a supported addon API to light party models in 3D.
-- A native self-highlight CVar may or may not exist in WoW Forever 1.60.1.
-- If absent, we report unsupported rather than pretending a model is lit.
local MODULE = "|cff86dfffSparkleSpotlight|r "
local tracked = {}
local roster, rosterRows
local elapsed = 0
-- This experiment controls Blizzard's built-in highlight of YOUR OWN model.
-- It cannot force a mouseover highlight onto every party member.
local SELF_CVARS = {
    findYourselfAnywhere = "1", -- enable the self-visibility effect everywhere
    findYourselfAnywhereOnlyInCombat = "0", -- keep it on out of combat
    findYourselfMode = "2", -- outline only, rather than a ground circle
    findYourselfModeOutline = "1", -- newer clients use this separate switch
}
local selfOutlineActive = false
local warnedUnsupported = false
local previousSelf = nil -- session-only snapshot, restored on disable
-- Diagnostic ONLY: historical client-side model highlight switch.
-- Whether it affects live 3D units in Forever is unverified; it may act only
-- when the game UI is hidden. Never enable it without a direct user command.
local previousUnitHighlights = nil
local lightTestEnabled = false
local function ReadCVar(name)
    if type(GetCVar) ~= "function" then return nil end
    local ok,value=pcall(GetCVar,name)
    if not ok or value==nil or value=="" then return nil end
    if type(issecretvalue)=="function" and issecretvalue(value) then return nil end
    if type(value)~="string" and type(value)~="number" then return nil end
    return tostring(value)
end
local function WriteCVar(name,value)
    if type(SetCVar)~="function" then return false end
    return pcall(SetCVar,name,tostring(value))
end
local function Say(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(MODULE..message) end
end
local function LightTest(enable)
    if enable then
        local available=ReadCVar("unitHighlights")
        if available==nil then
            Say("Light probe: unitHighlights is not readable on this client. No setting changed.")
            return
        end
        if previousUnitHighlights==nil then previousUnitHighlights=available end
        if not WriteCVar("unitHighlights","1") then
            Say("Light probe: client refused unitHighlights change.")
            return
        end
        lightTestEnabled=true
        Say("Light probe ON: unitHighlights="..tostring(ReadCVar("unitHighlights")).." (original "..tostring(previousUnitHighlights).."). Check whether party character models brighten, including with UI hidden (Alt-Z). This is NOT a confirmed party spotlight.")
    else
        if previousUnitHighlights~=nil then
            WriteCVar("unitHighlights",previousUnitHighlights)
        end
        previousUnitHighlights=nil
        lightTestEnabled=false
        Say("Light probe OFF; original unitHighlights restored where possible.")
    end
end
-- Experimental native engine highlight probe. The optional unit argument of
-- ToggleSelfHighlight is documented for Forever 1.60.1 but party highlighting
-- is not confirmed. Never automate or loop this call; test one unit at a time.
-- Invoking it again with the same unit should reverse a toggle if the client
-- honors that parameter. A party member must be present for a partyN test.
local function Safe(fn,...)
    if type(fn) ~= "function" then return nil end
    local ok,value=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" and issecretvalue(value) then return nil end
    return value
end

-- This is a distinct native 3D-unit highlight mechanism. It highlights the
-- next unit the client would choose with priority targeting; it does not
-- accept a unit token. This is an explicit, reversible experiment, NOT a
-- claimed method for lighting the player or the entire party.
local priorityProbeActive = false
local function PriorityHighlightProbe(enable)
    if enable then
        if type(TargetPriorityHighlightStart) ~= "function" then
            Say("Priority probe unavailable: TargetPriorityHighlightStart missing.")
            return
        end
        local ok,err = pcall(TargetPriorityHighlightStart,false)
        if not ok then
            Say("Priority probe refused by the client: "..tostring(err))
            return
        end
        priorityProbeActive = true
        Say("Priority probe ON. Look for a change in the 3D model of the NEXT targetable unit. It may not affect your character. Use /sb spotlight priority off to undo.")
    else
        if type(TargetPriorityHighlightEnd)=="function" then
            local ok,err=pcall(TargetPriorityHighlightEnd)
            if not ok then Say("Priority probe cleanup error: "..tostring(err)) end
        end
        priorityProbeActive = false
        Say("Priority probe OFF.")
    end
end

local function ProbeUnitHighlight(token)
    token = token or "party1"
    if token ~= "player" and not token:match("^party[1-4]$") then
        Say("Usage: /sb spotlight probe party1 (or party2-4 / player). Repeat to toggle back.")
        return
    end
    if not Safe(UnitExists, token) then
        Say("Probe cancelled: "..token.." is not a present group member.")
        return
    end
    if type(ToggleSelfHighlight) ~= "function" then
        Say("Probe unavailable: this client does not expose ToggleSelfHighlight.")
        return
    end
    local before = Safe(UnitHasMouseoverHighlight,token)
    local ok,result = pcall(ToggleSelfHighlight,token)
    if not ok then
        Say("Native highlight probe refused "..token..": "..tostring(result))
        return
    end
    local after = Safe(UnitHasMouseoverHighlight,token)
    Say("Native highlight probe invoked for "..token.."; return="..tostring(result)..", mouseoverHighlight before="..tostring(before)..", after="..tostring(after)..". LOOK at the 3D character model. Repeat this command to reverse the toggle if it changed a highlight.")
end
local function ReadSelfOutline()
    return ReadCVar("findYourselfAnywhere")
end

local function DB()
    SparkleButtDB = SparkleButtDB or {}
    if SparkleButtDB.spotlightEnabled == nil then SparkleButtDB.spotlightEnabled = false end
    return SparkleButtDB
end
local function IsPartyMember(unit)
    if Safe(UnitIsUnit,unit,"player") then return true end
    for i=1,4 do
        if Safe(UnitExists,"party"..i) and Safe(UnitIsUnit,unit,"party"..i) then
            return true
        end
    end
    return false
end
local function InInstance()
    if type(IsInInstance) ~= "function" then return false end
    local kind = select(2, IsInInstance())
    return kind=="party" or kind=="raid" or kind=="scenario"
end
local function ClearPlate(unit)
    local plate = tracked[unit]
    if plate and plate.sparkleSpotlightMark then plate.sparkleSpotlightMark:Hide() end
    tracked[unit]=nil
end
local function UpdatePlate(unit)
    if not DB().spotlightEnabled or InInstance() or not IsPartyMember(unit) then
        ClearPlate(unit)
        return
    end
    if not C_NamePlate or type(C_NamePlate.GetNamePlateForUnit)~="function" then return end
    local plate = Safe(C_NamePlate.GetNamePlateForUnit,unit)
    if not plate then return end
    if tracked[unit] and tracked[unit]~=plate then ClearPlate(unit) end
    if not plate.sparkleSpotlightMark then
        local mark = plate:CreateTexture(nil,"OVERLAY",nil,7)
        mark:SetTexture("Interface\\AddOns\\SparkleButt\\Media\\mode_ring.tga")
        mark:SetSize(44,22)
        -- A nameplate-attached marker, not a physical ground circle.
        mark:SetPoint("TOP",plate,"BOTTOM",0,4)
        mark:SetVertexColor(0.35,0.88,1,0.95)
        plate.sparkleSpotlightMark=mark
    end
    plate.sparkleSpotlightMark:Show()
    tracked[unit]=plate
end
local function RefreshPlates()
    for unit in pairs(tracked) do ClearPlate(unit) end
    if not DB().spotlightEnabled or InInstance() then return end
    if C_NamePlate and type(C_NamePlate.GetNamePlates)=="function" then
        local plates=Safe(C_NamePlate.GetNamePlates)
        if type(plates)=="table" then
            for _,p in ipairs(plates) do
                local unit=p.namePlateUnitToken
                if type(unit)=="string" then UpdatePlate(unit) end
            end
        end
    end
end
local function BuildRoster()
    if roster then return end
    roster=CreateFrame("Frame","SparkleButtSpotlightRoster",UIParent)
    roster:SetSize(135,114)
    roster:SetPoint("TOPLEFT",UIParent,"TOPLEFT",18,-205)
    roster:SetFrameStrata("MEDIUM")
    roster:SetClampedToScreen(true)
    roster:SetMovable(true)
    roster:EnableMouse(true)
    roster:RegisterForDrag("LeftButton")
    roster:SetScript("OnDragStart",function(self) self:StartMoving() end)
    roster:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    local bg=roster:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.025,0.06,0.09,0.76)
    local title=roster:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    title:SetPoint("TOPLEFT",roster,"TOPLEFT",8,-6)
    title:SetText("SPARKLE SPOTLIGHT")
    title:SetTextColor(0.44,0.85,1)
    rosterRows={}
    for i=1,5 do
        local row=CreateFrame("Frame",nil,roster)
        row:SetSize(126,17)
        row:SetPoint("TOPLEFT",roster,"TOPLEFT",6,-21-(i-1)*18)
        local ring=row:CreateTexture(nil,"OVERLAY")
        ring:SetTexture("Interface\\AddOns\\SparkleButt\\Media\\mode_ring.tga")
        ring:SetSize(13,13)
        ring:SetPoint("LEFT",row,"LEFT",0,0)
        local name=row:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        name:SetPoint("LEFT",ring,"RIGHT",5,0)
        name:SetWidth(105)
        name:SetJustifyH("LEFT")
        row.name=name
        row.ring=ring
        rosterRows[i]=row
    end
    roster:Hide()
end
local function UpdateRoster()
    BuildRoster()
    if not DB().spotlightEnabled or not InInstance() then roster:Hide(); return end
    local count=0
    for i=1,5 do
        local unit = i==1 and "player" or "party"..(i-1)
        local row=rosterRows[i]
        if Safe(UnitExists,unit) then
            local name=Safe(UnitName,unit)
            -- Class color is read separately; no inference from names.
            local classColor={r=0.4,g=0.82,b=1}
            local classOk,_,classToken=pcall(UnitClass,unit)
            if classOk and type(classToken)=="string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken] then
                classColor=RAID_CLASS_COLORS[classToken]
            end
            row.name:SetText(type(name)=="string" and name or unit)
            row.name:SetTextColor(classColor.r,classColor.g,classColor.b)
            row.ring:SetVertexColor(classColor.r,classColor.g,classColor.b)
            row:Show()
            count=count+1
        else row:Hide() end
    end
    roster:SetHeight(25+count*18)
    roster:Show()
end
local function ApplySelfOutline()
    local db=DB()
    if db.spotlightEnabled and db.spotlightSelfOutline~=false then
        if previousSelf == nil then
            previousSelf={}
            local count=0
            for name in pairs(SELF_CVARS) do
                local old=ReadCVar(name)
                if old~=nil then previousSelf[name]=old; count=count+1 end
            end
            if count==0 and not warnedUnsupported then
                Say("This client exposes no tested self-highlight CVars; character-model highlight not applied.")
                warnedUnsupported=true
            end
        end
        local successes=0
        for name,value in pairs(SELF_CVARS) do
            if previousSelf[name]~=nil and WriteCVar(name,value) then
                successes=successes+1
            end
        end
        selfOutlineActive=successes>0
    else
        if previousSelf~=nil then
            for name,value in pairs(previousSelf) do WriteCVar(name,value) end
            previousSelf=nil
        end
        selfOutlineActive=false
    end
end

local function Refresh()
    ApplySelfOutline()
    RefreshPlates()
    UpdateRoster()
end
function SparkleSpotlightIsEnabled() return DB().spotlightEnabled end
function SparkleSpotlightToggle()
    local db=DB()
    db.spotlightEnabled=not db.spotlightEnabled
    Refresh()
    Say(db.spotlightEnabled and "ON. Self-model highlight test active where supported; party nameplate markers and dungeon roster remain. Party-model mouseover glow is not exposed to addons." or "OFF.")
    return db.spotlightEnabled
end
function SparkleSpotlightCommand(arg)
    arg=(arg or ""):lower()
    if arg=="on" then DB().spotlightEnabled=true; Refresh(); Say("ON")
    elseif arg=="off" then DB().spotlightEnabled=false; Refresh(); if priorityProbeActive then PriorityHighlightProbe(false) end; Say("OFF")
    elseif arg=="self on" then DB().spotlightSelfOutline=true; Refresh(); Say("Self outline enabled if available.")
    elseif arg=="self off" then DB().spotlightSelfOutline=false; Refresh(); Say("Self outline disabled; original setting restored if changed.")
    elseif arg=="lighttest on" or arg=="lighttest" then LightTest(true)
    elseif arg=="lighttest off" then LightTest(false)
    elseif arg=="priority on" or arg=="priority" then PriorityHighlightProbe(true)
    elseif arg=="priority off" then PriorityHighlightProbe(false)
    elseif arg=="priority status" then
        Say("Priority probe active="..tostring(priorityProbeActive).."; Start API="..tostring(type(TargetPriorityHighlightStart)).."; End API="..tostring(type(TargetPriorityHighlightEnd))..". This highlights the next candidate, not necessarily the player.")
    elseif arg=="probe" then ProbeUnitHighlight("party1")
    elseif arg:match("^probe%s+") then ProbeUnitHighlight(arg:match("^probe%s+(%S+)"))
    elseif arg=="lighttest status" then
        Say("Light probe: supported CVar="..tostring(ReadCVar("unitHighlights"))..", test enabled="..tostring(lightTestEnabled)..", saved initial value="..tostring(previousUnitHighlights)..". This is a diagnostic, not a guaranteed character highlight.")
    elseif arg=="self status" then
        Say("Self-highlight CVars: anywhere="..tostring(ReadCVar("findYourselfAnywhere"))..", mode="..tostring(ReadCVar("findYourselfMode"))..", outline="..tostring(ReadCVar("findYourselfModeOutline")).."; enabled="..tostring(selfOutlineActive))
    elseif arg=="status" then
        Say("enabled="..tostring(DB().spotlightEnabled).."; instance="..tostring(InInstance()).."; self-highlight anywhere="..tostring(ReadCVar("findYourselfAnywhere")).."; light-probe="..tostring(lightTestEnabled)..". Run /sb spotlight lighttest to test the separate client rendering switch.")
    else SparkleSpotlightToggle() end
    if type(SparkleButtRefreshSelector)=="function" then SparkleButtRefreshSelector() end
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","PLAYER_REGEN_ENABLED","PLAYER_LOGOUT"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent",function(_,event,unit)
    if event=="PLAYER_LOGOUT" then
        if priorityProbeActive and type(TargetPriorityHighlightEnd)=="function" then pcall(TargetPriorityHighlightEnd) end
        if previousUnitHighlights~=nil then WriteCVar("unitHighlights",previousUnitHighlights) end
        return
    end
    if event=="NAME_PLATE_UNIT_REMOVED" and unit then ClearPlate(unit)
    elseif event=="NAME_PLATE_UNIT_ADDED" and unit then UpdatePlate(unit)
    else Refresh() end
end)
events:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=1 then
        elapsed=0
        if DB().spotlightEnabled then UpdateRoster() end
    end
end)
