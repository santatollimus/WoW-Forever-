-- SparkleButt v0.8.1: Druid and Warrior range bands + public Starfall Trail API.
-- Reads navigation only through Starfall Trail's documented public API.
local ADDON = ...
local MEDIA = "Interface\\AddOns\\SparkleButt\\Media\\"
local WHELP_DISPLAY = 6291
local PI2 = math.pi * 2
local floor, abs, min, max = math.floor, math.abs, math.min, math.max
local sin, cos, exp = math.sin, math.cos, math.exp
local defaults = { enabled=true, mode="3d", scale=1, displayID=WHELP_DISPLAY, appearanceTint={0.12,1,0.22},
    compass=true, chase=true, ahead=12, lift=3, reverse=false, test=false, x=0, y=-110, burst=true, smooth=5, chaseSmooth=7, selectorX=-18, selectorY=-145, selectorVisible=true, faceTurns=true, faceFlip=false, faceEase=7, petSide="right", autoMode=false, rangeAura=true, rangeOpacity=70 }
local db, holder, sprite, model, sparks, burstSparks, emeraldHalo, driver
local clock, ticker, bearingX, lastSide = 0, 0, 0, 1
local alignedFor, wasAligned, lastBurst, burstStarted = 0, false, -20, -20
local previewUntil = -1
local alignmentGlow=0
local chaseX, chaseY, chaseTargetX, chaseTargetY
local modelFacing=math.pi -- forward, away from the viewer
local lateralVelocity=0
local previousChaseX=nil
local lastStatus="no frame"
local autoAtDestination=false -- session state, never inferred from screen position
-- Manual mode state lives in one table so the main update function stays under
-- Lua's 60-upvalue limit. manualPending: Manual is heading to a player waypoint.
local nav={manualPending=false}
local autoRouteSeenFor=0 -- debounce reactivation after arrival
local flightTransition=nil -- purely visual, never used as arrival detection
local commentaryPet=false
local commentaryReturning=false
local corpseRun=false -- temporary visual-only suspension; never changes saved navigation mode
local selector, modeButtons, rangeButton, wardrobeButton, snackButton
local UpdateRangeUI
local snack=nil -- temporary, visual-only interaction; navigation mode is preserved
local snackHearts, snackTreat
-- Celebration state is based on confirmed Starfall arrival, never screen visibility.
-- Keep it while beside Santa Nicholas until a NEW navigable route appears.
local arrivalGlowHeld=false
local snackCount=0
local lastSnackClock=-1000
local snackLastLine={}
local Say
local snackLines={
    arrival={
        eager={"Snack time! Sparklebutt is coming over!", "Sparklebutt swoops in for a treat!", "Sparklebutt heard the snack call!", "Sparklebutt flutters over, eyes bright.", "Did someone say snack? Sparklebutt is on his way!"},
        spoiled={"Sparklebutt arrives with professional snack expectations.", "Sparklebutt seems to know exactly who carries the treats.", "Sparklebutt circles back for just one more!", "Sparklebutt approaches with the dignity of a dragon expecting room service."},
        stuffed={"Sparklebutt drifts over with a suspiciously full belly.", "Sparklebutt comes over... but he's taking his time.", "Sparklebutt returns for another snack. Really?", "Sparklebutt is not hungry. Sparklebutt is merely curious."},
    },
    nibble={
        eager={"Sparklebutt nibbles happily. Hearts everywhere!", "Sparklebutt chirps and munches with delight!", "A happy little dragon enjoys his snack.", "Sparklebutt gives a little wiggle of approval."},
        spoiled={"Sparklebutt seems very pleased with this arrangement.", "Sparklebutt acts like snacks are part of his contract.", "Sparklebutt crunches contentedly and waits for praise.", "Sparklebutt accepts this tribute to his magnificence."},
        stuffed={"Sparklebutt pats his tiny belly. Still room for a crumb!", "Critical snack saturation! Sparklebutt munches anyway.", "Sparklebutt may be getting spoiled beyond repair.", "Sparklebutt has discovered that snacks occupy a surprising amount of dragon."},
    },
    departure={
        eager={"Snack accepted! Back to adventuring!", "Sparklebutt flutters back to guiding duty.", "Sparklebutt zips away, thoroughly delighted.", "Sparklebutt is fueled up and ready for adventure!"},
        spoiled={"Sparklebutt reluctantly returns to work.", "Sparklebutt flies off, already planning his next snack.", "Sparklebutt resumes guiding... probably.", "Sparklebutt declares the snack service acceptable. For now."},
        stuffed={"Sparklebutt suggests we complete a quest between snacks.", "Sparklebutt returns to duty, slightly rounder in spirit.", "The quest awaits! Sparklebutt takes a very full-bellied bow.", "Sparklebutt insists the extra weight improves his flying stability."},
    }
}
local function SnackMood()
    if snackCount<=2 then return "eager" end
    if snackCount<=5 then return "spoiled" end
    return "stuffed"
end
local function SnackSay(phase,mood)
    local pool=snackLines[phase] and snackLines[phase][mood]
    if not pool or #pool==0 then return end
    local pick=math.random(1,#pool)
    if #pool>1 and snackLastLine[phase]==pick then pick=pick%#pool+1 end
    snackLastLine[phase]=pick
    Say(pool[pick])
    if SparkleExpressionSpeak then SparkleExpressionSpeak(pool[pick],"snack",phase=="arrival" and 2 or 4.5) end
end
local UpdateModeUI

Say=function(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff6cff70SparkleButt|r "..msg) end
end

-- Map-visible waypoint confirmation toast restored from the original custom
-- waypoint bridge. The fullscreen world map can cover chat, so this appears
-- above it without intercepting clicks.
local waypointToast, waypointToastElapsed
local function ShowWaypointToast(message,errorMessage)
    if not waypointToast then
        waypointToast=CreateFrame("Frame",nil,UIParent)
        waypointToast:SetSize(475,52)
        waypointToast:SetPoint("TOP",UIParent,"TOP",0,-105)
        waypointToast:SetFrameStrata("TOOLTIP")
        waypointToast:SetFrameLevel(100)
        waypointToast:EnableMouse(false)

        local bg=waypointToast:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints(waypointToast)
        waypointToast.bg=bg

        local text=waypointToast:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        text:SetPoint("CENTER",waypointToast,"CENTER",0,0)
        text:SetWidth(455)
        text:SetJustifyH("CENTER")
        waypointToast.text=text

        waypointToast:SetScript("OnUpdate",function(self,dt)
            waypointToastElapsed=(waypointToastElapsed or 0)+dt
            if waypointToastElapsed>=3.2 then
                self:Hide()
            elseif waypointToastElapsed>2.5 then
                self:SetAlpha((3.2-waypointToastElapsed)/0.7)
            end
        end)
    end

    waypointToastElapsed=0
    waypointToast:SetAlpha(1)
    if errorMessage then
        waypointToast.bg:SetColorTexture(0.22,0.065,0.045,0.90)
        waypointToast.text:SetText("|cffffb39aSparkleButt:|r "..message)
    else
        waypointToast.bg:SetColorTexture(0.015,0.09,0.055,0.88)
        waypointToast.text:SetText("|cff78ff94SparkleButt:|r "..message)
    end
    waypointToast:Show()
end
-- The client does not expose exact enemy distance on every map/client.
-- Read exact yards only when the API validates them; otherwise report a
-- bounded spell/interact range rather than pretending we have a precise value.
local function SafeRange(func, ...)
    if type(func)~="function" then return nil end
    local ok,val=pcall(func,...)
    if not ok or (type(issecretvalue)=="function" and issecretvalue(val)) or val==nil then return nil end
    if type(val)=="boolean" then return val end
    if type(val)=="number" then return val~=0 end
    return nil
end
-- Class range probes use client spell metadata, never hardcoded spell yard caps.
-- Action slots are optional fallbacks; no actions are executed.
local warriorRangeNames={"Heroic Strike","Rend","Sunder Armor","Hamstring","Revenge",
    "Shield Bash","Mocking Blow","Taunt","Charge","Intercept","Throw","Shoot",
    "Shoot Bow","Shoot Gun","Shoot Crossbow"}
-- These are hostile-target checks, not healing/buff spells. Unknown ranks,
-- unavailable forms, and zero-range melee results are ignored.
local druidRangeNames={"Wrath","Moonfire","Entangling Roots","Starfire","Faerie Fire",
    "Faerie Fire (Feral)","Insect Swarm","Feral Charge","Growl","Bash","Maul","Claw","Rake","Rip"}
local rangeNames={WARRIOR=warriorRangeNames,DRUID=druidRangeNames}
local rangeSets={}
for class,names in pairs(rangeNames) do
    local set={}
    for _,name in ipairs(names) do set[name]=true end
    rangeSets[class]=set
end
local rangeSlots, rangeSlotsAt, rangeSlotsClass={},-100,nil
local function RangeReadable(v)
    return not (type(issecretvalue)=="function" and issecretvalue(v))
end
local function RangeNumber(v)
    return RangeReadable(v) and type(v)=="number" and v==v and v>=0 and v<math.huge
end
local function RangeSpellInfo(id)
    if C_Spell and type(C_Spell.GetSpellInfo)=="function" then
        local ok,info=pcall(C_Spell.GetSpellInfo,id)
        if ok and RangeReadable(info) and type(info)=="table"
            and RangeReadable(info.name) and type(info.name)=="string"
            and RangeNumber(info.minRange) and RangeNumber(info.maxRange) then
            return info.name,info.minRange,info.maxRange,
                RangeNumber(info.spellID) and info.spellID or nil
        end
    end
    -- Modern/Classic legacy tuple: name, rank, icon, castTime, min, max, ID.
    if type(GetSpellInfo)=="function" then
        local ok,name,_,_,_,lo,hi,spellID=pcall(GetSpellInfo,id)
        if ok and RangeReadable(name) and type(name)=="string"
            and RangeNumber(lo) and RangeNumber(hi) then
            return name,lo,hi,RangeNumber(spellID) and spellID or nil
        end
    end
end
local function RangeSpellKnown(id)
    if not id then return nil end
    local v
    if C_SpellBook then
        v=SafeRange(C_SpellBook.IsSpellKnown,id)
        if v~=nil then return v end
    end
    v=SafeRange(IsPlayerSpell,id)
    if v~=nil then return v end
    return SafeRange(IsSpellKnown,id)
end
local function ClassActionSlots(class)
    if rangeSlotsClass==class and clock-rangeSlotsAt<1.5 then return rangeSlots end
    rangeSlotsAt=clock
    rangeSlotsClass=class
    rangeSlots={}
    local set=rangeSets[class] or {}
    local infoFn=GetActionInfo or (C_ActionBar and C_ActionBar.GetActionInfo)
    if type(infoFn)~="function" then return rangeSlots end
    -- Scan the standard slots at a low cadence; ignore macros/items.
    for slot=1,180 do
        local ok,kind,id=pcall(infoFn,slot)
        if ok and RangeReadable(kind) and kind=="spell" and RangeNumber(id) then
            local name,lo,hi,spellID=RangeSpellInfo(id)
            if name and set[name] then
                local list=rangeSlots[name] or {}
                list[#list+1]={slot=slot,lo=lo,hi=hi,id=spellID or id}
                rangeSlots[name]=list
            end
        end
    end
    return rangeSlots
end
local function ClassSpellProbe(name,slots,preferAction)
    local _,lo,hi,id=RangeSpellInfo(name)
    local v,source
    local known=RangeSpellKnown(id)
    local function fromAction()
        for _,a in ipairs(slots[name] or {}) do
            local result
            if C_ActionBar then result=SafeRange(C_ActionBar.IsActionInRange,a.slot,"target") end
            if result==nil then result=SafeRange(IsActionInRange,a.slot,"target") end
            if result~=nil then return result,a.lo,a.hi,"action "..a.slot,true end
        end
    end
    -- Druid forms and spell ranks may change; prefer the actual action slot
    -- when it yields a public range result. Preserve Warrior's prior order.
    if preferAction then
        local result,a,b,src,learned=fromAction()
        if result~=nil then return result,a,b,src,learned end
    end
    if known~=false then
        if C_Spell then
            if id then v=SafeRange(C_Spell.IsSpellInRange,id,"target") end
            if v==nil then v=SafeRange(C_Spell.IsSpellInRange,name,"target") end
        end
        if v==nil then v=SafeRange(IsSpellInRange,name,"target") end
        if v~=nil then source="spell" end
    end
    if v==nil and not preferAction then
        local result,a,b,src,learned=fromAction()
        if result~=nil then return result,a,b,src,learned end
    end
    return v,lo,hi,source,known
end
local function PlayerClass()
    if type(UnitClass)~="function" then return nil end
    local ok,_,token=pcall(UnitClass,"player")
    if ok and RangeReadable(token) and type(token)=="string" then return token end
end
-- Only vanilla-era items. Read range information; never use an item.
-- Candidate thresholds from public range-check implementations; the Forever
-- client may return nil for any of these. Unknown is not out of range.
local warriorItemBands={
    {20,{10645,21519}}, -- Gnomish Death Ray, Mistletoe
    {30,{17202,835,7734}}, -- Snowball, Large Rope Net, Six Demon Bag
    {35,{18904}}, -- Zorbin's Ultra-Shrinker
}
local requestedRangeItems={}
local function WarriorItemProbe(id)
    if not C_Item then return nil end
    if SafeRange(C_Item.IsItemDataCachedByID,id)==false then
        if not requestedRangeItems[id] and type(C_Item.RequestLoadItemDataByID)=="function" then
            requestedRangeItems[id]=true
            pcall(C_Item.RequestLoadItemDataByID,id)
        end
        return nil
    end
    return SafeRange(C_Item.IsItemInRange,id,"target")
end
local function ClassTargetRange(class,report)
    local upper,lower,upperName,lowerName
    local function bound(v,hi,name)
        if v==true and (not upper or hi<upper) then upper,upperName=hi,name end
        if v==false and (not lower or hi>lower) then lower,lowerName=hi,name end
    end
    for _,band in ipairs(warriorItemBands) do
        local hi,ids=band[1],band[2]
        local result,conflict,source
        for _,id in ipairs(ids) do
            local v=WarriorItemProbe(id)
            if report then Say("Item "..id.." ["..hi.." yd]: "..tostring(v)) end
            if v~=nil then
                if result~=nil and result~=v then conflict=true end
                result,source=v,"item "..id
            end
        end
        if not conflict and result~=nil then bound(result,hi,source)
        elseif conflict and report then Say("Ignoring conflicting item checks at "..hi.." yd") end
    end
    if lower and upper and lower>=upper then
        if report then Say("Conflicting item thresholds; ignoring item bands") end
        lower,upper,lowerName,upperName=nil,nil,nil,nil
    end
    local interact=SafeRange(CheckInteractDistance,"target",3)
    local slots=ClassActionSlots(class)
    local spellLower,spellLowerName
    for _,name in ipairs(rangeNames[class] or {}) do
        local v,lo,hi,source,known=ClassSpellProbe(name,slots,class=="DRUID")
        local valid=RangeNumber(lo) and RangeNumber(hi) and hi>0 and lo<=hi
        if report then
            Say(name..": "..tostring(v).." ["..tostring(lo).."-"..tostring(hi).."] "..(source or "unavailable")..(valid and "" or " (ignored: no numeric range)"))
        end
        -- Zero-range melee checks can claim true at any distance on Forever.
        -- A positive ranged check may tighten an item band, but a failed
        -- minimum-range check cannot establish an outer distance.
        if valid and v==true and (not lower or hi>lower) and (not upper or lo<=upper) then
            bound(true,hi,name)
        elseif class=="DRUID" and valid and v==false and known==true and lo==0 then
            -- Only learned, zero-minimum hostile spells can support a lower
            -- bound. An unknown spell/form or minimum-range failure cannot.
            if not spellLower or hi>spellLower then spellLower,spellLowerName=hi,name end
        end
    end
    if class=="DRUID" and spellLower and (not upper or spellLower<upper)
        and (not lower or spellLower>lower) and interact~=true then
        bound(false,spellLower,spellLowerName)
    end
    -- Interact is an approximate near-range check, not proof of melee reach.
    if interact==true and (not lower or lower<10) and (not upper or upper>=10) then
        return "10 yd",.63,1,.64,"near interaction range"
    end
    if upper then
        local r,g,b=1,.30,.30
        if upper<=10 then r,g,b=.63,1,.64
        elseif upper<=20 then r,g,b=.22,.78,.35
        elseif upper<=30 then r,g,b=1,.84,.22
        elseif upper<=40 then r,g,b=1,.52,.17 end
        local label=string.format("%g yd",upper)
        return label,r,g,b,upperName.." estimated range band"
    end
    if lower then return string.format("%g yd",lower),1,.30,.30,lowerName.." estimated outer range" end
    return "",1,1,1,"no reliable "..class:lower().." range data" -- no label instead of "? yd"
end

-- A range band is NOT an exact measurement. Only the validated distance
-- API supplies exact distance; fallbacks return the band threshold.
-- Existing colors distinguish in-range bands from outer-range warnings.
local function SampleTargetRange()
    if SafeRange(UnitExists,"target")~=true or
       SafeRange(UnitIsDeadOrGhost,"player")==true or
       SafeRange(UnitIsDeadOrGhost,"target")==true or
       SafeRange(UnitCanAttack,"player","target")~=true then
        return "",1,1,1,"no hostile target"
    end
    if type(UnitDistanceSquared)=="function" then
        local ok,squared,valid=pcall(UnitDistanceSquared,"target")
        if ok and RangeReadable(valid) and valid==true and RangeNumber(squared) then
            local yards=math.sqrt(squared)
            local r,g,b=1,0.30,0.30
            -- Only used on verified, numeric distances; NOT claimed spell caps.
            if yards<10 then r,g,b=.63,1,.64
            elseif yards<20 then r,g,b=.22,.78,.35
            elseif yards<30 then r,g,b=1,.84,.22
            elseif yards<40 then r,g,b=1,.52,.17 end
            return string.format("%d yd",floor(yards+.5)),r,g,b,"exact API"
        end
    end
    local class=PlayerClass()
    if rangeNames[class] then return ClassTargetRange(class,false) end
    local function SpellRange(name)
        if C_Spell and type(C_Spell.IsSpellInRange)=="function" then
            local v=SafeRange(C_Spell.IsSpellInRange,name,"target")
            if v~=nil then return v end
        end
        return SafeRange(IsSpellInRange,name,"target")
    end
    local interact=SafeRange(CheckInteractDistance,"target",3)
    if interact==true then return "10 yd",.63,1,.64,"interact <=10" end
    local blast=SpellRange("Fire Blast")
    if blast==true then return "20 yd",.22,.78,.35,"Fire Blast in" end
    local frost=SpellRange("Frostbolt")
    if frost==true then return "30 yd",1,.84,.22,"Frostbolt in" end
    if frost==false then return "30 yd",1,.30,.30,"Frostbolt out" end
    return "",1,1,1,"range unavailable" -- no label instead of "? yd"
end
local function TargetDistanceText()
    local value=SampleTargetRange()
    return value
end
-- A single on-demand diagnostic; no inaccessible or secret values are coerced.
local lastBand=nil
local collecting=false
local collected=0
local nextSampleAt=0
local function LogBand(force)
    local value,r,g,b,source=SampleTargetRange()
    if value=="" then
        if force then Say("range: "..source) end
        lastBand=nil
        return
    end
    local key=value.." / "..source
    if force or key~=lastBand then
        Say("range "..value.." ["..source.."]"..(collecting and " sample="..collected or ""))
        lastBand=key
    end
end
local rangeAura={alpha=0,nextAt=0,r=1,g=1,b=1,wanted=nil}
local function DebugDistance()
    local function describe(v)
        if not RangeReadable(v) then return "<protected>" end
        if v==nil then return "nil" end
        if type(v)=="number" or type(v)=="boolean" or type(v)=="string" then return tostring(v) end
        return "("..type(v)..")"
    end
    local function probe(label,fn,...)
        if type(fn)~="function" then Say(label.." unavailable"); return end
        local ok,a,b,c=pcall(fn,...)
        if not ok then Say(label.." error/protected"); return end
        Say(label.." = "..describe(a)..", "..describe(b)..", "..describe(c))
    end
    Say("range aura="..tostring(db and db.rangeAura).." state="..tostring(rangeAura and rangeAura.wanted).." target="..tostring(UnitExists and UnitExists("target")))
    if not (UnitExists and UnitExists("target")) then return end
    Say("detected range label: "..TargetDistanceText())
    probe("UnitDistanceSquared", UnitDistanceSquared,"target")
    probe("UnitPosition target", UnitPosition,"target")
    probe("UnitPosition player", UnitPosition,"player")
    probe("UnitDistance", UnitDistance,"target")
    probe("CheckInteractDistance(3)", CheckInteractDistance,"target",3)
    if C_Spell and type(C_Spell.IsSpellInRange)=="function" then
        probe("C_Spell Frostbolt", C_Spell.IsSpellInRange,"Frostbolt","target")
    end
    probe("IsSpellInRange Frostbolt", IsSpellInRange,"Frostbolt","target")
    local class=PlayerClass()
    Say("Range class: "..tostring(class))
    if rangeNames[class] then
        rangeSlotsAt=-100
        ClassTargetRange(class,true)
    end
end
-- Range is shown by tinting SparkleButt's own aura, never as text. Same texture, same
-- size: only the color changes. Facing your quest still brightens it, and the sparkles
-- and arrival burst keep the companion's color. Works in every navigation mode.
local RANGE_COLORS={
    near={0.25,0.95,0.45}, -- in range
    close={1,0.66,0.20},   -- a few steps away
    far={0.95,0.22,0.20},  -- out of range
}
local ALMOST=10 -- yards beyond reach that still count as a few steps away
local function ClassReach()
    local class=PlayerClass()
    if class=="WARRIOR" then return 10 end
    local reach
    if class=="DRUID" then
        -- Client metadata, so range talents are included.
        for _,name in ipairs({"Wrath","Moonfire"}) do
            local _,_,hi=RangeSpellInfo(name)
            if RangeNumber(hi) and hi>10 and (not reach or hi>reach) then reach=hi end
        end
    end
    return reach or 30
end
-- "near", "close", "far", or nil when there is nothing to say.
local function RangeState()
    local value,_,_,_,source=SampleTargetRange()
    local yards=tonumber(tostring(value):match("[%d%.]+"))
    if not yards then return nil end
    local reach=ClassReach()
    if source:find("outer range",1,true) or source=="Frostbolt out" then
        -- Only known to be farther than this band.
        if yards>=reach then return "far" end
        return nil
    end
    if yards<=reach then return "near" end
    return yards<=reach+ALMOST and "close" or "far"
end
-- questAlpha: how bright the quest glow alone would make the aura right now.
local function TintHalo(questAlpha)
    if not emeraldHalo or not db then return end
    if questAlpha then rangeAura.quest=questAlpha end
    local tint=db.appearanceTint or {0.12,1,0.22}
    local m=rangeAura.alpha
    emeraldHalo:SetVertexColor(tint[1]+(rangeAura.r-tint[1])*m,tint[2]+(rangeAura.g-tint[2])*m,tint[3]+(rangeAura.b-tint[3])*m)
    -- db.rangeOpacity (/sb range 1-100) sets the strength with a target; facing the quest
    -- raises it by up to 44%. Without a target the quest glow is exactly as it was.
    local quest=rangeAura.quest or 0
    local ranged=min(1,(tonumber(db.rangeOpacity) or 70)/100*(1+0.44*quest/0.72))
    emeraldHalo:SetAlpha(quest+(ranged-quest)*m)
end
local function UpdateRangeAura(dt)
    if not db or not holder then return end
    if clock>=rangeAura.nextAt then
        rangeAura.nextAt=clock+0.12
        rangeAura.wanted=db.enabled and db.rangeAura and not corpseRun and RangeState() or nil
    end
    local color=rangeAura.wanted and RANGE_COLORS[rangeAura.wanted]
    if color then
        -- Just appearing: start in the right color. Already visible: blend across.
        local k=rangeAura.alpha<0.02 and 1 or 1-exp(-6*dt)
        rangeAura.r=rangeAura.r+(color[1]-rangeAura.r)*k
        rangeAura.g=rangeAura.g+(color[2]-rangeAura.g)*k
        rangeAura.b=rangeAura.b+(color[3]-rangeAura.b)*k
    end
    rangeAura.alpha=rangeAura.alpha+((color and 1 or 0)-rangeAura.alpha)*(1-exp(-5*dt))
    if rangeAura.alpha<0.005 and not color then rangeAura.alpha=0 end
    TintHalo()
end
local function SetRangeAura(on)
    if not db then return end
    db.rangeAura=on and true or false
    rangeAura.nextAt=0
    if UpdateRangeUI then UpdateRangeUI() end
    Say("Range aura "..(db.rangeAura and "on: green = in range, amber = a few steps away, red = too far." or "off."))
end

local function InitDB()
    SparkleButtDB = SparkleButtDB or {}
    db = SparkleButtDB
    if db.appearance=="wisp" or tonumber(db.displayID)==10045 then
        db.appearance="crimson"; db.displayID=6290; db.appearanceTint={1,.11,.13}; db.mode="3d"
    end
    -- The old range text became the range aura; anyone who had it off keeps it off.
    if db.rangeAura==nil and db.range067Initialized and db.textPosition=="off" then db.rangeAura=false end
    db.range067Initialized=true
    for k,v in pairs(defaults) do if db[k]==nil then db[k]=v end end
    if SparkleCamera then SparkleCamera.Init(db) end
    -- One-time migration: retired Compass mode becomes Chase.
    -- Preserve Pet, Off, the selected Pet side and all custom settings.
    if not db.threeModeRelease then
        if db.compass and not db.chase then db.chase=true end
        db.threeModeRelease=true
    end
    -- Auto is opt-in. Existing saved Chase/Pet/Off selections are unchanged.
end
-- Starfall Trail 1.3.0+ exposes a documented public API for companion addons.
-- Keep the old local status strings so the rest of SparkleButt's state machine
-- remains unchanged while no longer touching Starfall Trail private internals.
local ROUTE_OWNER="SparkleButt"
local mapWaypointHandlerInstalled=false

local function GetStarfallAPI()
    local api=StarfallTrailAPI
    if not (api and tonumber(api.version) and api.version>=1) then return nil end
    return api
end

local function ReadStarfall()
    local api=GetStarfallAPI()
    if not api or type(api.GetDirection)~="function" then
        return nil,"Starfall Trail 1.3.0+ API missing"
    end
    local ok,angle,distance,arrived,onRoute=pcall(api.GetDirection)
    if not ok then return nil,"direction API error: "..tostring(angle) end
    if not angle then return nil,tostring(distance or "no destination") end
    if arrived then return angle,"arrived" end
    return angle,onRoute and "tracking trail" or "tracking direct"
end

local function ReadProjected()
    local api=GetStarfallAPI()
    if not api or type(api.GetRoutePoint)~="function" then
        return nil,nil,nil,"Starfall Trail 1.3.0+ projection API missing"
    end
    local ok,x,y,depth=pcall(api.GetRoutePoint,db.ahead,db.lift)
    if not ok then return nil,nil,nil,"projection API error: "..tostring(x) end
    if not x then return nil,nil,nil,tostring(y or "no route") end
    return x,y,depth,"tracking trail"
end

local function UpdateRouteRequest()
    local api=GetStarfallAPI()
    if api and type(api.RequestRoute)=="function" and db then
        -- Auto must retain the route while waiting beside the player for the
        -- next destination. Manual Chase also needs projection data.
        api.RequestRoute(ROUTE_OWNER,db.enabled and (db.autoMode or db.chase) and not db.test)
    end
end

local function ClearWaypoint()
    local api=GetStarfallAPI()
    if not api or type(api.ClearWaypoint)~="function" then
        return false,"Starfall Trail 1.3.0+ waypoint API missing"
    end
    api.ClearWaypoint()
    return true
end

local function SetWaypoint(mapID,x,y,label)
    local api=GetStarfallAPI()
    if not api or type(api.SetWaypoint)~="function" then
        return false,"Starfall Trail 1.3.0+ waypoint API missing"
    end
    local ok,success,reason=pcall(api.SetWaypoint,mapID,x,y,label or "SparkleButt waypoint")
    if not ok then return false,"waypoint API error: "..tostring(success) end
    if not success then return false,tostring(reason or "unable to set waypoint") end

    -- A fresh custom waypoint must wake Auto out of its previous arrived/Pet state.
    -- StarfallTrail can initially expose a waypoint as direct guidance before a
    -- projected route point is available, so let the main updater use the
    -- directional fallback until projection becomes ready.
    if db and db.enabled and db.autoMode then
        if db.manualMode then nav.manualPending=true end
        autoAtDestination=false
        arrivalGlowHeld=false
        autoRouteSeenFor=0
        db.compass=true
        db.chase=false
        chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
        UpdateRouteRequest()
    end
    return true
end

-- One place that turns an Alt+click on the world map into a waypoint.
local lastMapWaypointAt=0
local function SetWaypointFromMap(map)
    -- A marker that also passes the click to the map must not set it twice.
    local now=GetTime()
    if now-lastMapWaypointAt<0.25 then return true end
    lastMapWaypointAt=now
    local x,y=map:GetNormalizedCursorPosition()
    local mapID=map:GetMapID()
    if not (mapID and x and y) then
        Say("Custom waypoint click detected, but map coordinates were unavailable.")
        return false
    end
    local ok,reason=SetWaypoint(mapID,x,y,"SparkleButt waypoint")
    if ok then
        local message=string.format("Waypoint set! Map %d: %.1f, %.1f. Follow Sparklebutt!",mapID,x*100,y*100)
        Say(message)
        ShowWaypointToast(message,false)
    else
        local message="Custom waypoint failed: "..tostring(reason)
        Say(message)
        ShowWaypointToast(message,true)
    end
    return ok
end

-- Map markers (quest pins, flight points, town icons...) catch clicks before the
-- map canvas sees them. Listen on those markers too, so Alt+click works on top
-- of a marker exactly like on blank map.
local hookedPins=setmetatable({},{__mode="k"})
local function PinAltClick(pin,button)
    if button~="LeftButton" or not IsAltKeyDown() or not WorldMapFrame then return end
    SetWaypointFromMap(WorldMapFrame)
end
local function HookMapPins()
    if not (WorldMapFrame and type(WorldMapFrame.EnumerateAllPins)=="function") then return end
    for pin in WorldMapFrame:EnumerateAllPins() do
        if not hookedPins[pin] and type(pin.HookScript)=="function" then
            hookedPins[pin]=true
            pin:HookScript("OnMouseUp",PinAltClick)
        end
    end
end
local pinWatcher=CreateFrame("Frame")
local pinWatchElapsed=0
pinWatcher:SetScript("OnUpdate",function(_,dt)
    pinWatchElapsed=pinWatchElapsed+dt
    if pinWatchElapsed<0.5 then return end
    pinWatchElapsed=0
    if WorldMapFrame and WorldMapFrame:IsShown() then HookMapPins() end
end)

local function InstallMapWaypointHandler()
    if mapWaypointHandlerInstalled then return true end
    if not (WorldMapFrame and type(WorldMapFrame.AddCanvasClickHandler)=="function") then return false end

    WorldMapFrame:AddCanvasClickHandler(function(map,button)
        if button~="LeftButton" or not IsAltKeyDown() then return false end
        return SetWaypointFromMap(map)
    end,10000)

    mapWaypointHandlerInstalled=true
    return true
end

local mapShowHookInstalled=false
local function InstallMapShowWaypointHook()
    if mapShowHookInstalled or not WorldMapFrame then return end
    WorldMapFrame:HookScript("OnShow",function()
        InstallMapWaypointHandler()
        HookMapPins()
    end)
    mapShowHookInstalled=true
end

local function SetModel()
    if not holder then return end
    if db.mode=="3d" and model.SetDisplayInfo then
        sprite:Hide()
        model:Show()
        model:SetDisplayInfo(db.displayID)
        if model.SetFacing then model:SetFacing(modelFacing) end
    else
        if db.mode=="3d" then db.mode="2d"; Say("3D model API unavailable; using 2D.") end
        model:Hide(); sprite:Show()
    end
end
SparkleButtRefreshModel = SetModel
local function Move(x)
    if not holder then return end
    holder:ClearAllPoints()
    if db.compass then holder:SetPoint("TOP",UIParent,"TOP",x,db.y)
    else holder:SetPoint("CENTER",UIParent,"CENTER",db.petSide=="left" and -180 or 180,-90) end
    holder:SetScale(db.scale)
end

-- Projected point uses UIParent bottom-left coordinates, rather than screen-top compass offset.
local function MoveProjected(x,y)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
    holder:SetScale(db.scale)
end

-- Flights interpolate real screen-space coordinates for Auto AND manual
-- role switches. They do not change Starfall route or arrival detection.
local function StartAutoFlight(kind, targetX, targetY)
    if not holder then return end
    local x,y=holder:GetCenter()
    if not x or not y then
        x=UIParent:GetWidth()/2
        y=UIParent:GetHeight()/2
    end
    -- A dragon behind the camera can be far outside the screen. Start his
    -- return flight at the nearest viewport edge rather than teleporting.
    x=max(-120,min(UIParent:GetWidth()+120,x))
    y=max(-120,min(UIParent:GetHeight()+120,y))
    flightTransition={kind=kind,x0=x,y0=y,x1=targetX,y1=targetY,elapsed=0,
                      duration=kind=="pet" and 0.90 or 1.10}
    holder:SetAlpha(1)
    holder:Show()
    MoveProjected(x,y)
end

-- Usually a fixed place on screen; with /sb ar, where his spot in the world appears.
-- onScreen asks for the fixed place regardless (combat commentary must stay readable).
local function PetScreenPosition(onScreen)
    if not onScreen and SparkleCamera then
        local x,y=SparkleCamera.Position()
        if x then return x,y end
    end
    return UIParent:GetWidth()/2+(db.petSide=="left" and -180 or 180),
           UIParent:GetHeight()/2-90
end

-- Optional treat interaction: approach the player, face the camera, nibble,
-- release hearts and return to whichever mode was active. Never alters route.
local function StartSnack()
    if not db or not db.enabled then Say("Turn SparkleButt on before offering a snack."); return end
    if snack then Say("Sparklebutt is already enjoying his snack!"); return end
    if not holder then return end
    local x,y=holder:GetCenter()
    if not x or not y then x,y=PetScreenPosition() end
    local tx=UIParent:GetWidth()/2 + (db.petSide=="left" and -112 or 112)
    local ty=UIParent:GetHeight()/2-83
    -- A missing/offscreen projection should not force a long flight across the HUD.
    x=max(-80,min(UIParent:GetWidth()+80,x))
    y=max(-80,min(UIParent:GetHeight()+80,y))
    -- Reset feeding streak after ten minutes without snacks.
    if clock-lastSnackClock>600 then snackCount=0 end
    snackCount=snackCount+1
    lastSnackClock=clock
    local mood=SnackMood()
    snack={phase="approach",elapsed=0,x0=x,y0=y,tx=tx,ty=ty,
           fromX=x,fromY=y,animationAttempted=false,animationPlayed=false,
           mood=mood}
    flightTransition=nil
    holder:SetAlpha(1)
    holder:Show()
    if snackHearts then for _,t in ipairs(snackHearts) do t:SetAlpha(0) end end
    if snackTreat then snackTreat:SetAlpha(0) end
    SnackSay("arrival",mood)
end
local function UpdateSnack(dt)
    local a=snack
    if not a or not holder then return false end
    a.elapsed=a.elapsed+dt
    local x,y=a.tx,a.ty
    if a.phase=="approach" then
        local p=min(1,a.elapsed/0.90)
        local e=p*p*(3-2*p)
        x=a.x0+(a.tx-a.x0)*e
        y=a.y0+(a.ty-a.y0)*e+19*sin(p*math.pi)
        if p>=1 then a.phase="eat"; a.elapsed=0; SnackSay("nibble",a.mood) end
    elseif a.phase=="eat" then
        -- Gentle nibble/bounce even when this whelp lacks an eat sequence.
        y=y+3*sin(a.elapsed*13)
        if not a.animationAttempted then
            a.animationAttempted=true
            if model and model.SetAnimation then
                local can=false
                if model.HasAnimation then
                    local ok,v=pcall(model.HasAnimation,model,61)
                    can=ok and v
                end
                if can then
                    a.animationPlayed=pcall(model.SetAnimation,model,61)
                end
            end
        end
        if a.elapsed>=2.55 then
            a.phase="return"; a.elapsed=0
            SnackSay("departure",a.mood)
            if a.animationPlayed and model and model.SetAnimation then
                -- Restore default idle; native idle may vary with the model.
                pcall(model.SetAnimation,model,0)
            end
        end
    elseif a.phase=="return" then
        local gx,gy
        if db.compass and db.chase then
            gx,gy=ReadProjected()
        end
        if not gx or not gy then gx,gy=PetScreenPosition() end
        local p=min(1,a.elapsed/0.90)
        local e=p*p*(3-2*p)
        x=a.tx+(gx-a.tx)*e
        y=a.ty+(gy-a.ty)*e+15*sin(p*math.pi)
        if p>=1 then
            snack=nil
            if db.chase and gx and gy then
                chaseX,chaseY=gx,gy
                chaseTargetX,chaseTargetY=gx,gy
                MoveProjected(gx,gy)
            else
                Move(0)
            end
            if snackHearts then for _,t in ipairs(snackHearts) do t:SetAlpha(0) end end
            if snackTreat then snackTreat:SetAlpha(0) end
            return false
        end
    end
    holder:Show()
    holder:SetAlpha(1)
    MoveProjected(x,y)
    local desired=0 -- face the player for the treat
    if a.phase=="approach" then
        local k=min(1,a.elapsed/0.90)
        desired=math.pi*(1-k)
    elseif a.phase=="return" then
        desired=math.pi*min(1,a.elapsed/0.90)
    end
    local diff=(desired-modelFacing+math.pi)%(PI2)-math.pi
    modelFacing=modelFacing+diff*(1-exp(-10*dt))
    if model and model.SetFacing then model:SetFacing(modelFacing) end
    if snackTreat then
        if a.phase=="eat" then
            snackTreat:SetAlpha(0.78)
            snackTreat:ClearAllPoints()
            snackTreat:SetPoint("CENTER",holder,"CENTER",0,-15+2*sin(a.elapsed*12))
        else snackTreat:SetAlpha(0) end
    end
    if snackHearts then
        for i,t in ipairs(snackHearts) do
            local phase=a.elapsed-((i-1)*0.31)
            if a.phase=="eat" and phase>=0 and phase<1.1 then
                local q=phase/1.1
                t:SetAlpha(0.90*(1-q))
                t:SetSize(11+9*q,11+9*q)
                t:ClearAllPoints()
                t:SetPoint("CENTER",holder,"CENTER",(i-3)*15+7*sin(q*4+i),17+52*q)
            else t:SetAlpha(0) end
        end
    end
    return true
end

-- Camera-only visual scaling. Keep the holder and its anchors unchanged so
-- navigation, pet flight, dialogue and screen-space coordinates are unaffected.

local function Build()
 -- Local math copies keep Build (and its update closures) well under Lua's 60-upvalue limit.
 local sin,cos,exp,abs,min,max=math.sin,math.cos,math.exp,math.abs,math.min,math.max
 local PI2=math.pi*2
    if holder then return end
    holder=CreateFrame("Frame","SparkleButtCompanion",UIParent)
    holder:SetSize(128,128)
    holder:SetFrameStrata("HIGH")
    holder:EnableMouse(false)
    sprite=holder:CreateTexture(nil,"ARTWORK")
    sprite:SetTexture(MEDIA.."dragon.tga")
    sprite:SetSize(112,112)
    sprite:SetPoint("CENTER")
    model=CreateFrame("PlayerModel","SparkleButtWhelpModel",holder)
    model:SetSize(160,160)
    model:SetPoint("CENTER")
    model:EnableMouse(false)
    sparks={}
    for i=1,5 do
        local t=holder:CreateTexture(nil,"OVERLAY")
        t:SetTexture(MEDIA.."glow.tga")
        t:SetBlendMode("ADD")
        t:SetSize(12,12)
        sparks[i]=t
    end
    burstSparks={}
    for i=1,10 do
        local t=holder:CreateTexture(nil,"OVERLAY")
        t:SetTexture(MEDIA.."glow.tga")
        t:SetBlendMode("ADD")
        t:SetSize(10,10)
        t:SetAlpha(0)
        burstSparks[i]=t
    end
    -- A diffuse emerald aura behind the whelp. No text or UI prompt.
    emeraldHalo=holder:CreateTexture(nil,"BACKGROUND")
    emeraldHalo:SetTexture(MEDIA.."glow.tga")
    emeraldHalo:SetBlendMode("ADD")
    emeraldHalo:SetVertexColor(unpack(db.appearanceTint or {0.12,1,0.22}))
    emeraldHalo:SetPoint("CENTER",holder,"CENTER",0,5)
    emeraldHalo:SetSize(145,145)
    emeraldHalo:SetAlpha(0)
    snackHearts={}
    for i=1,5 do
        local h=holder:CreateTexture(nil,"OVERLAY")
        h:SetTexture(MEDIA.."heart.tga")
        h:SetBlendMode("BLEND")
        h:SetSize(15,15)
        h:SetPoint("CENTER",holder,"CENTER",0,20)
        h:SetAlpha(0)
        snackHearts[i]=h
    end
    snackTreat=holder:CreateTexture(nil,"OVERLAY")
    snackTreat:SetTexture(MEDIA.."glow.tga")
    snackTreat:SetBlendMode("ADD")
    snackTreat:SetVertexColor(1,0.70,0.20)
    snackTreat:SetSize(12,12)
    snackTreat:SetPoint("CENTER")
    snackTreat:SetAlpha(0)
    holder.UpdateRangeAura=function(_,dt) UpdateRangeAura(dt) end
    holder.TintHalo=function(_,questAlpha) TintHalo(questAlpha) end
    SetModel()
    Move(0)
    holder.zoomVisualScale=1
    local function CameraVisualTarget(zoom)
        if type(zoom)~="number" or zoom~=zoom or zoom<0 then return 1 end
        return 1 + (max(0.30,min(1.80,12/(6+zoom))) - 1) * 0.5
    end
    function holder:UpdateCameraVisualScale(dt)
        local target=1
        if GetCameraZoom then
            local ok,zoom=pcall(GetCameraZoom)
            if ok then target=CameraVisualTarget(zoom) end
        end
        if self.arParked then target=target*SparkleCamera.scale end
        local nextScale=dt and (self.zoomVisualScale+(target-self.zoomVisualScale)*(1-exp(-12*dt))) or target
        if abs(nextScale-target)<0.001 then nextScale=target end
        if nextScale==self.zoomVisualScale then return end
        self.zoomVisualScale=nextScale
        sprite:SetSize(112*nextScale,112*nextScale)
        model:SetSize(160*nextScale,160*nextScale)
    end
    holder:UpdateCameraVisualScale()
    -- Independent always-visible updater: hiding the dragon must not stop polling for new quests.
    driver=CreateFrame("Frame",nil,UIParent)
    driver:SetScript("OnUpdate",function(_,dt)
        local self=holder
        dt=min(dt,0.1)
        clock=clock+dt
        -- Estimate the camera every frame, whatever he is doing, so it is right when he parks.
        if SparkleCamera then SparkleCamera.Update(dt) end
        self.arParked=SparkleCamera and not db.compass and not snack and not commentaryPet and not corpseRun and SparkleCamera.Position()~=nil
        self:UpdateCameraVisualScale(dt)
        if collecting and clock>=nextSampleAt then
            nextSampleAt=clock+0.5
            collected=collected+1
            LogBand(false)
        end
        -- Range aura is independent of the animation/early returns below.
        self:UpdateRangeAura(dt)
        -- A corpse run is not a navigation route. Suspend every chase/auto
        -- update until resurrection, but preserve the selected navigation mode.
        -- Only enter/leave this state on actual player life-state transitions.
        local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
        if dead and not corpseRun then
            corpseRun=true
            snack=nil
            flightTransition=nil
            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
            autoRouteSeenFor=0
            alignmentGlow=0
            if db and db.enabled then
                local px,py=PetScreenPosition()
                StartAutoFlight("pet",px,py)
            end
        elseif not dead and corpseRun then
            corpseRun=false
            flightTransition=nil
            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
            autoRouteSeenFor=0
            arrivalGlowHeld=false
            if db and db.enabled then
                if db.autoMode then
                    local angle,status=ReadStarfall()
                    autoAtDestination=(status=="arrived" or not angle) or (db.manualMode and not nav.manualPending)
                    db.chase=not autoAtDestination
                    db.compass=db.chase
                end
                if db.chase and db.compass then
                    local x,y=ReadProjected()
                    if x and y then StartAutoFlight("chase",x,y) end
                else
                    local x,y=PetScreenPosition()
                    StartAutoFlight("pet",x,y)
                end
            end
        end
        -- Combat role uses the same screen-space flight easing as manual modes.
        local talkPet=db and db.enabled and not dead and SparkleCommentaryIsActive and SparkleCommentaryIsActive()
        if talkPet then
            local px,py=PetScreenPosition(true)
            if not commentaryPet then
                commentaryPet=true; commentaryReturning=false
                snack=nil; flightTransition=nil
                chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
                if snackHearts then for _,t in ipairs(snackHearts) do t:SetAlpha(0) end end
                if snackTreat then snackTreat:SetAlpha(0) end
                for _,t in ipairs(burstSparks) do t:SetAlpha(0) end
                StartAutoFlight("pet",px,py)
            end
            if flightTransition then
                local t=flightTransition
                t.x1,t.y1=px,py
                t.elapsed=min(t.duration,t.elapsed+dt)
                local p=t.elapsed/t.duration
                local eased=p*p*(3-2*p)
                MoveProjected(t.x0+(t.x1-t.x0)*eased,t.y0+(t.y1-t.y0)*eased)
                if p>=1 then flightTransition=nil end
            else
                MoveProjected(px,py)
            end
            holder:SetAlpha(1); holder:Show()
            if model and model.SetFacing then
                local diff=(math.pi-modelFacing+math.pi)%PI2-math.pi
                modelFacing=modelFacing+diff*(1-exp(-db.faceEase*dt))
                model:SetFacing(modelFacing)
            end
            local bob=5*sin(clock*2.2)
            sprite:ClearAllPoints(); sprite:SetPoint("CENTER",holder,"CENTER",0,bob)
            model:ClearAllPoints(); model:SetPoint("CENTER",holder,"CENTER",0,bob)
            return
        elseif commentaryPet then
            commentaryPet=false
            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
            if not dead then
                flightTransition=nil
                commentaryReturning=db.enabled and db.compass
                if db.enabled and not db.compass then
                    local px,py=PetScreenPosition()
                    StartAutoFlight("pet",px,py)
                end
            else commentaryReturning=false end
        end
        -- Wait for a real projection before flying back. Never snap to a
        -- newly acquired route point after combat, even if it was absent initially.
        if commentaryReturning then
            if dead or not db.enabled or not db.compass then commentaryReturning=false
            elseif db.chase and not db.test then
                local px,py=ReadProjected()
                if px and py then
                    commentaryReturning=false
                    StartAutoFlight("chase",px,py)
                else
                    local _,status=ReadStarfall()
                    if db.autoMode and status=="arrived" then
                        commentaryReturning=false
                        -- Let the normal Auto state machine process arrival.
                    else
                        return
                    end
                end
            else
                -- Compass fallback has a screen-space destination of its own.
                local angle=ReadStarfall()
                if angle then
                    if db.reverse then angle=-angle end
                    local offscreen=UIParent:GetWidth()/2+180
                    local want=cos(angle)>0 and max(-offscreen,min(offscreen,angle/1.35*offscreen)) or lastSide*offscreen
                    bearingX=want
                    commentaryReturning=false
                    StartAutoFlight("compass",UIParent:GetWidth()/2+want+db.x,UIParent:GetHeight()+db.y-64*db.scale)
                else return end
            end
        end
        -- Snack takes temporary priority over chase, auto transitions and
        -- model turning. No route data or saved mode is modified.
        if snack then
            if UpdateSnack(dt) then return end
        end
        -- Animate Auto mode changes every render frame. This overlays the usual
        -- chase smoothing only for the brief flight between roles.
        if flightTransition then
            local t=flightTransition
            if t.kind=="pet" and self.arParked then t.x1,t.y1=SparkleCamera.Position() end
            t.elapsed=min(t.duration,t.elapsed+dt)
            local p=t.elapsed/t.duration
            local eased=p*p*(3-2*p)
            MoveProjected(t.x0+(t.x1-t.x0)*eased,t.y0+(t.y1-t.y0)*eased)
            if t.elapsed>=t.duration then
                flightTransition=nil
                if t.kind=="compass" then
                    Move(bearingX+db.x)
                elseif t.kind=="pet" then
                    Move(0) -- identical destination, restores Pet anchoring
                else
                    chaseX,chaseY=t.x1,t.y1
                    chaseTargetX,chaseTargetY=t.x1,t.y1
                end
            end
        end
        if not flightTransition then
            if self.arParked then MoveProjected(SparkleCamera.Position()); self.arMoved=true
            elseif self.arMoved and not db.compass then self.arMoved=nil; Move(0) end
        end
        -- While dead, only finish the one-time return to Pet. Ignore changing
        -- world routes, projections, arrival notices, and quest retargeting.
        if corpseRun then
            if not flightTransition and holder and db and db.enabled then
                holder:Show()
            end
            return
        end
        -- Interpolate the 20Hz route samples at the actual render frame rate.
        -- The exponential response is frame-rate independent and removes hard
        -- SetPoint jumps caused by Starfall route point / camera quantization.
        if db and db.enabled and db.chase and not db.test and chaseTargetX and not flightTransition then
            local oldX=chaseX
            local k=1-exp(-db.chaseSmooth*dt)
            chaseX=chaseX+(chaseTargetX-chaseX)*k
            chaseY=chaseY+(chaseTargetY-chaseY)*k
            MoveProjected(chaseX,chaseY)
            -- Screen-space motion indicates a pan/turn. Filter it to avoid
            -- twitching from Starfall's small projection quantization steps.
            if oldX and dt>0.0001 then
                local dxPerSecond=max(-900,min(900,(chaseX-oldX)/dt))
                lateralVelocity=lateralVelocity+(dxPerSecond-lateralVelocity)*(1-exp(-5*dt))
            end
        else
            lateralVelocity=lateralVelocity*(1-exp(-7*dt))
        end
        -- Rotate the actual native 3D whelp; no texture swapping.
        -- Compass shares Chase's ability to fly offscreen. Its only constraint
        -- is a fixed Y position at the top of the HUD. Never dim Chase/Pet.
        if holder and db and db.enabled and db.compass and not db.chase and not db.test and not flightTransition then
            -- Bearing visibility wins over smoothing: NEVER show a compass
            -- dragon when the quest lies behind or outside the forward view.
            -- Position smoothing can still complete offscreen unnoticed.
            local angle=ReadStarfall()
            if not angle then
                holder:SetAlpha(0)
            else
                if db.reverse then angle=-angle end
                local deviation=abs(angle)
                if cos(angle)<=0 or deviation>=1.45 then
                    holder:SetAlpha(0)
                else
                    -- Feather the last ~15 degrees before the view edge.
                    holder:SetAlpha(max(0,min(1,(1.45-deviation)/0.26)))
                end
            end
        elseif holder then
            holder:SetAlpha(1)
        end
        -- Forward = facing away; lateral motion turns him to face his flight.
        -- No route/waypoint logic is altered by this visual-only feature.
        if model and model.SetFacing and db then
            local desired=math.pi
            if db.faceTurns and db.chase and db.enabled and not db.test then
                local magnitude=abs(lateralVelocity)
                local weight=max(0,min(1,(magnitude-20)/90))
                if weight>0 then
                    local direction=lateralVelocity>0 and -1 or 1
                    if db.faceFlip then direction=-direction end
                    desired=math.pi+direction*(math.pi/2)*weight
                end
            elseif not db.faceTurns then
                desired=0 -- restore original camera-facing orientation
            end
            -- In AR he keeps his heading in the world, so turning shows his side.
            if self.arParked and not flightTransition and db.faceTurns then desired=SparkleCamera.Facing() end
            local diff=(desired-modelFacing+math.pi)%(PI2)-math.pi
            modelFacing=modelFacing+diff*(1-exp(-(self.arParked and 30 or db.faceEase)*dt))
            model:SetFacing(modelFacing)
        end
        local bob=5*sin(clock*2.2)
        sprite:ClearAllPoints(); sprite:SetPoint("CENTER",self,"CENTER",0,bob)
        model:ClearAllPoints(); model:SetPoint("CENTER",self,"CENTER",0,bob)
        local wardrobeGlowScale=1
        -- A modest boost for Crimson and Azure; all other models keep their current strength.
        local appearanceGlowBoost=(db.appearance=="azure") and 1.45 or ((db.appearance=="crimson") and 1.15 or 1)
        for i,t in ipairs(sparks) do
            local p=(clock*0.4+i/#sparks)%1
            t:ClearAllPoints()
            t:SetPoint("CENTER",self,"CENTER",-34-50*p,-10-18*p+6*sin(clock*3+i*1.7))
            t:SetAlpha(min(1,(1-p)*0.75*wardrobeGlowScale*appearanceGlowBoost))
            local s=5+10*(1-p); t:SetSize(s,s)
        end
        -- The green grows stronger as you align to the route, fading gently
        -- when you turn away. This is decorative only: Starfall owns navigation.
        local shown=holder:IsShown() and db.enabled and (db.compass or not db.chase)
        local strength=shown and alignmentGlow or 0
        if emeraldHalo then
            -- Azure needs a visible blue aura even when not facing the route; keep its existing hue.
            -- Other companions retain their original direction-driven halo behavior.
            local azureBaseHalo=(db.appearance=="azure" and shown) and 0.32 or 0
            self:TintHalo(db.burst and min(1,(azureBaseHalo+strength*0.72)*wardrobeGlowScale*appearanceGlowBoost) or 0)
            local sz=132+18*strength+7*sin(clock*3)
            emeraldHalo:SetSize(sz*self.zoomVisualScale,sz*self.zoomVisualScale)
        end
        local tint=db.appearanceTint or {0.12,1,0.22}
        for i,t in ipairs(sparks) do
            t:SetVertexColor(min(1,tint[1]*0.85+0.18*strength),min(1,tint[2]*0.85+0.15*strength),min(1,tint[3]*0.85+0.15*strength))
            if db.burst then
                local p=(clock*0.4+i/#sparks)%1
                t:SetAlpha(min(1,(1-p)*(0.25+0.75*strength)*wardrobeGlowScale*appearanceGlowBoost))
            end
        end
        local age=clock-burstStarted
        for i,t in ipairs(burstSparks) do
            if age>=0 and age<0.85 and db.burst and holder:IsShown() then
                local spread=age/0.85
                local a=(i-1)*(PI2/#burstSparks)
                local radius=14+56*spread
                t:ClearAllPoints()
                t:SetPoint("CENTER",self,"CENTER",radius*cos(a),radius*sin(a)+5)
                t:SetVertexColor(tint[1],tint[2],tint[3])
                t:SetAlpha(min(1,(1-spread)*0.75*wardrobeGlowScale*appearanceGlowBoost))
                t:SetSize(4+10*(1-spread),4+10*(1-spread))
            else
                t:SetAlpha(0)
            end
        end
        ticker=ticker+dt
        if ticker<0.05 then return end
        local step=ticker; ticker=0
        if UpdateModeUI then UpdateModeUI() end
        if not db.enabled then self:Hide(); chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil; alignmentGlow=0; wasAligned=false; alignedFor=0; return end
        -- Auto state machine is driven ONLY by Starfall's arrival and route state.
        -- Offscreen dragon, missing projection, and camera rotation are NOT arrivals.
        if db.autoMode and not db.test then
            local liveAngle, liveStatus=ReadStarfall()

            -- Custom waypoints may begin as direct guidance. Keep SparkleButt
            -- actively guiding with the bearing fallback, then switch back to
            -- projected Chase automatically as soon as a route point exists.
            if not autoAtDestination and liveAngle and liveStatus=="tracking direct" then
                db.compass=true
                db.chase=false
                local px,py=ReadProjected()
                if px and py then
                    db.chase=true
                    chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
                    StartAutoFlight("chase",px,py)
                end
            elseif not autoAtDestination and liveAngle and liveStatus=="tracking trail" and not db.chase then
                db.compass=true
                local px,py=ReadProjected()
                if px and py then
                    db.chase=true
                    chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
                    StartAutoFlight("chase",px,py)
                end
            end

            if not autoAtDestination and liveStatus=="arrived" then
                nav.manualPending=false
                arrivalGlowHeld=true
                autoAtDestination=true
                autoRouteSeenFor=0
                db.chase=false; db.compass=false
                chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
                local tx,ty=PetScreenPosition()
                StartAutoFlight("pet",tx,ty)
            elseif autoAtDestination then
                -- Wait for a stable destination before leaving Pet.
                -- Direct guidance is valid even before terrain projection.
                if liveAngle and (liveStatus=="tracking trail" or liveStatus=="tracking direct") and (not db.manualMode or nav.manualPending) then
                    autoRouteSeenFor=autoRouteSeenFor+step
                    if autoRouteSeenFor>=0.8 then
                        -- Wait until the projected route point really exists.
                        -- This prevents a visible snap or blink into Chase.
                        local px,py=ReadProjected()
                        if px and py then
                            autoAtDestination=false
                            arrivalGlowHeld=false
                            autoRouteSeenFor=0
                            db.chase=true; db.compass=true
                            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
                            StartAutoFlight("chase",px,py)
                        elseif liveStatus=="tracking direct" then
                            -- A valid direct destination can precede terrain projection.
                            autoAtDestination=false
                            arrivalGlowHeld=false
                            autoRouteSeenFor=0
                            db.compass=true; db.chase=false
                        end
                    end
                else
                    autoRouteSeenFor=0
                end
            end
        end
        if not db.compass then
            -- Pet stays alongside the character but listens to the same
            -- direction signal as Chase for its green alignment glow.
            self:Show()
            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
            local petAngle,petStatus=ReadStarfall()
            lastStatus=petStatus
            if petStatus=="arrived" then
                if not arrivalGlowHeld then
                    burstStarted=clock
                    lastBurst=clock
                end
                arrivalGlowHeld=true
            elseif petAngle and petStatus=="tracking trail" and not autoAtDestination then
                -- An actual new route ends the arrival celebration.
                arrivalGlowHeld=false
            end
            local targetGlow=0
            local aligned=false
            if petAngle then
                if db.reverse then petAngle=-petAngle end
                local deviation=abs(petAngle)
                if cos(petAngle)>0 and deviation<0.80 then
                    targetGlow=max(0,min(1,(0.80-deviation)/0.69))
                    targetGlow=targetGlow*targetGlow*(3-2*targetGlow)
                end
                aligned=cos(petAngle)>0 and deviation<0.10
            end
            -- Arrival means mission accomplished even if we turn to face away.
            -- Pet keeps its original directional glow when still navigating.
            if arrivalGlowHeld then targetGlow=1 end
            alignmentGlow=alignmentGlow+(targetGlow-alignmentGlow)*(1-exp(-4*step))
            if aligned then alignedFor=alignedFor+step else alignedFor=0 end
            if aligned and not wasAligned and alignedFor>=0.20 and clock-lastBurst>4 then
                lastBurst=clock; burstStarted=clock; wasAligned=true
            elseif not aligned then
                wasAligned=false
            end
            return
        end
        local angle,status
        if db.test then
            angle=sin(clock*0.7)*2.9; status="test"
        else
            angle,status=ReadStarfall()
        end
        lastStatus=status
        if angle and status=="tracking trail" and not autoAtDestination then
            arrivalGlowHeld=false
        end
        if not angle then
            if flightTransition and flightTransition.kind=="chase" then return end
            if clock<previewUntil then self:Show() else self:Hide() end
            local goal=(clock<previewUntil) and 1 or 0
            alignmentGlow=alignmentGlow+(goal-alignmentGlow)*(1-exp(-5*step))
            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
            wasAligned=false; alignedFor=0; return
        end
        -- Chase mode uses the projected 3D route spot rather than a HUD bearing offset.
        -- Keep compass/bearing calculations intact for glow and for easy fallback.
        if db.chase and not db.test then
            local x,y,depth,projectStatus=ReadProjected()
            lastStatus=projectStatus
            if not x then
                if flightTransition then return end
                self:Hide(); chaseTargetX=nil; chaseTargetY=nil
                chaseX=nil; chaseY=nil
                alignmentGlow=0; wasAligned=false; alignedFor=0; return
            end
            self:Show()
            chaseTargetX, chaseTargetY=x,y
            if flightTransition and flightTransition.kind=="chase" then
                -- Retarget gently if the projected destination moves during flight.
                flightTransition.x1=x; flightTransition.y1=y
            elseif not chaseX then
                -- First acquisition: start at the real projected spot, not
                -- at (0,0). Subsequent samples glide smoothly from here.
                chaseX,chaseY=x,y
                MoveProjected(x,y)
            end
        else
            self:Show()
            chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
        end
        if db.reverse then angle=-angle end
        -- Center when facing the target. Slide toward edges as the bearing turns.
        -- A target directly BEHIND the camera must not misleadingly appear centered.
        local s=sin(angle)
        if abs(s)>0.08 then lastSide=s>0 and 1 or -1 end
        -- Compass uses screen width rather than a fixed +/-440px limit.
        -- Its whelp travels entirely offscreen when looking away from a target.
        -- Keep Chase's projected position independent of this calculation.
        local halfWidth=UIParent:GetWidth()/2
        local offscreen=halfWidth+180
        local want
        if cos(angle)>0 then
            -- +/- ~80 degrees carries him completely past the screen edge.
            want=max(-offscreen,min(offscreen,(angle/1.35)*offscreen))
        else
            -- Behind the viewer: remember which edge he exited by.
            -- Do not jump back across the screen when angle wraps at pi.
            want=lastSide*offscreen
        end
        -- Time-based steering damping: smooth across different frame rates.
        bearingX=bearingX+(want-bearingX)*(1-exp(-db.smooth*step))
        if (not db.chase or db.test) and not flightTransition then Move(bearingX+db.x) end
        -- Begin glowing inside a roughly 45-degree cone and brighten to full
        -- intensity within 6 degrees. Behind the player never counts as aligned.
        local deviation=abs(angle)
        local targetGlow=0
        if cos(angle)>0 and deviation<0.80 then
            targetGlow=max(0,min(1,(0.80-deviation)/0.69))
            targetGlow=targetGlow*targetGlow*(3-2*targetGlow)
        end
        alignmentGlow=alignmentGlow+(targetGlow-alignmentGlow)*(1-exp(-4*step))
        -- Trigger only on a real turn INTO alignment, not continuously while facing forward.
        local aligned=cos(angle)>0 and abs(angle)<0.10
        if aligned then alignedFor=alignedFor+step else alignedFor=0 end
        if aligned and not wasAligned and alignedFor>=0.20 and clock-lastBurst>4 then
            lastBurst=clock
            burstStarted=clock
            wasAligned=true
        elseif not aligned then
            wasAligned=false
        end
    end)
end


-- Wardrobe cycle above the existing selector: Auto, Chase, Pet, Range Aura, Radar, Off, SparkleBag.
-- Its position and selected mode are saved in SparkleButtDB.
local buttonDefinitions = {
    { key="auto",    label="Auto",    rgb={0.18,0.44,0.82} },
    { key="chase",   label="Chase",   rgb={0.18,0.85,0.38} },
    { key="pet",     label="Pet",     rgb={0.98,0.76,0.18} },
    { key="radar", label="SparkleRadar (click to toggle on/off)", rgb={1.00,0.46,0.06} },
    { key="off",     label="Off",     rgb={0.94,0.24,0.26} },
    { key="wand",    label="SparkleWand: right-click wand attacks (click to toggle)", rgb={0.57,0.30,0.72} },
    { key="panel",   label="Panel: engaged enemy bars (dark red = ON; /sb panel to move)", rgb={0.48,0.10,0.14} },
    { key="silence", label="SparkleSilence: click cycles OFF -> hide error text -> hide text + error sounds", rgb={0.20,0.72,0.82} },
    { key="bag",     label="SparkleBag: deposit inventory items already in your bank (requires open bank)", rgb={0.80,0.84,0.90} },
    { key="commentary", label="Sparkle Commentary", rgb={1,1,1} },
}
local function CurrentMode()
    if not db or not db.enabled then return "off" end
    if db.autoMode and db.manualMode then return "manual" end
    if db.autoMode then return "auto" end
    if db.chase then return "chase" end
    return "pet"
end
-- Off is a global shutdown: stop Radar as well as dragon navigation.
-- Leave Radar independent when selecting Auto, Chase or Pet.
local function DisableRadarForOff()
    if type(SparkleButtRadarCommand)=="function" then
        local active=type(SparkleButtRadarIsEnabled)=="function" and SparkleButtRadarIsEnabled()
        if active then SparkleButtRadarCommand("off") end
    end
end
local function ApplyMode(key)
    -- Preserve the visible starting position before changing any mode flags.
    -- Manual mode switches should share Auto's existing flight animator.
    local wasEnabled=db.enabled
    local wasChasing=db.chase and db.compass
    local oldMode=CurrentMode()
    local oldX,oldY
    if holder and wasEnabled and holder:IsShown() then
        oldX,oldY=holder:GetCenter()
    end
    if key=="commentary" then
        if SparkleCommentaryToggle then SparkleCommentaryToggle() end
        if UpdateModeUI then UpdateModeUI() end
        return
    end
    if key=="panel" then
        if type(SparkleButtPanelToggle)=="function" then SparkleButtPanelToggle()
        else Say("SparklePanel module unavailable. Check SparklePanel.lua.") end
        if UpdateModeUI then UpdateModeUI() end
        return
    end
    if key=="wand" then
        if type(SparkleWandToggle)=="function" then SparkleWandToggle()
        else Say("SparkleWand module unavailable. Check SparkleWand.lua.") end
        if UpdateModeUI then UpdateModeUI() end
        return
    end
    if key=="silence" then
        if type(SparkleSilenceToggle)=="function" then SparkleSilenceToggle()
        else Say("SparkleSilence module unavailable. Check SparkleSilence.lua.") end
        if UpdateModeUI then UpdateModeUI() end
        return
    end
    -- SparkleBag is an independent bank action, not a navigation mode.
    if key=="bag" then
        if type(SparkleBagToggle)=="function" then SparkleBagToggle()
        else Say("SparkleBag module unavailable. Check SparkleBag.lua.") end
        return
    end
    -- SparkleRadar is independent from the dragon's navigation mode.
    -- Toggle before touching snack, flight, or mode state.
    if key=="radar" then
        if type(SparkleButtRadarCommand)=="function" then
            local active = type(SparkleButtRadarIsEnabled)=="function" and SparkleButtRadarIsEnabled()
            SparkleButtRadarCommand(active and "off" or "on")
        else
            Say("SparkleRadar module unavailable. Check SparkleRadar.lua.")
        end
        if UpdateModeUI then UpdateModeUI() end
        return
    end
    snack=nil
    if snackHearts then for _,t in ipairs(snackHearts) do t:SetAlpha(0) end end
    if snackTreat then snackTreat:SetAlpha(0) end
    if key~="manual" then db.manualMode=false end
    if key=="off" then
        DisableRadarForOff()
        db.enabled=false; db.autoMode=false
    elseif key=="manual" then
        -- Start beside the player as Pet; Alt+click the world map to send him somewhere.
        db.enabled=true; db.autoMode=true; db.manualMode=true; db.test=false
        nav.manualPending=false
        autoRouteSeenFor=0
        autoAtDestination=true; arrivalGlowHeld=false
        db.chase=false; db.compass=false
    elseif key=="auto" then
        db.enabled=true; db.autoMode=true; db.test=false
        autoRouteSeenFor=0
        -- Enter Chase when there is a route; otherwise wait alongside as Pet.
        local a,st=ReadStarfall()
        autoAtDestination=(st=="arrived" or not a)
        if st=="arrived" then arrivalGlowHeld=true end
        db.chase=not autoAtDestination; db.compass=db.chase
    elseif key=="chase" then db.enabled=true; db.autoMode=false; db.chase=true; db.compass=true; db.test=false
    elseif key=="pet" then
        if oldMode=="pet" then
            db.petSide=(db.petSide=="left") and "right" or "left"
        end
        db.enabled=true; db.autoMode=false; db.chase=false; db.compass=false; db.test=false
    else return end

    flightTransition=nil
    chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
    if holder then
        holder:SetAlpha(1)
        if not db.enabled then
            holder:Hide()
        else
            local nowChasing=db.chase and db.compass
            -- Animate manual Chase/Pet switches, Auto entry from the other
            -- role, and a Pet-side switch. Never invent an absent projection.
            local canFly=wasEnabled and holder:IsShown()
            local needsFlight=(wasChasing~=nowChasing) or (key=="pet" and oldMode=="pet")
            if canFly and needsFlight then
                if nowChasing then
                    local x,y=ReadProjected()
                    if x and y then StartAutoFlight("chase",x,y) end
                    -- No projected target: keep the existing position. The
                    -- regular Chase updater will acquire/hide as appropriate.
                else
                    local x,y=PetScreenPosition()
                    StartAutoFlight("pet",x,y)
                end
            elseif not nowChasing then
                Move(0)
                holder:Show()
            else
                -- Chase-to-Chase must continue smoothing from its current
                -- visible location, even when switching Auto <-> Chase.
                local x,y=ReadProjected()
                if wasEnabled and oldX and oldY then
                    chaseX,chaseY=oldX,oldY
                elseif x and y then
                    MoveProjected(x,y)
                    chaseX,chaseY=x,y
                end
                holder:Show()
            end
        end
    end
    UpdateRouteRequest()
    if UpdateModeUI then UpdateModeUI() end
end
local function BuildSelector()
    if selector then return end
    selector=CreateFrame("Frame","SparkleButtModeSelector",UIParent)
    selector:SetSize(20,246)
    selector:SetFrameStrata("DIALOG")
    selector:SetClampedToScreen(true)
    selector:SetMovable(true)
    selector:EnableMouse(true)
    selector:RegisterForDrag("LeftButton")
    selector:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",db.selectorX,db.selectorY)
    -- No tray or rectangular backing: wardrobe plus seven original circular controls.
    selector:SetScript("OnDragStart",function(self) self:StartMoving() end)
    local function SavePosition(self)
        self:StopMovingOrSizing()
        local right=self:GetRight()
        local top=self:GetTop()
        if right and top then
            db.selectorX=right-UIParent:GetRight()
            db.selectorY=top-UIParent:GetTop()
            self:ClearAllPoints()
            self:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",db.selectorX,db.selectorY)
        end
    end
    selector:SetScript("OnDragStop",SavePosition)
    modeButtons={}
    -- Snack sits directly above the wardrobe dot. The hollow outline fills
    -- during the snack sequence and returns to hollow when feeding ends.
    snackButton=CreateFrame("Button",nil,selector)
    snackButton:SetSize(19,19)
    snackButton:SetPoint("TOP",selector,"TOP",0,17)
    snackButton:RegisterForClicks("LeftButtonUp")
    snackButton:RegisterForDrag("LeftButton","RightButton")
    snackButton:SetScript("OnMouseDown",function(self) self.didDrag=false end)
    snackButton:SetScript("OnDragStart",function(self) self.didDrag=true; selector:StartMoving() end)
    snackButton:SetScript("OnDragStop",function() SavePosition(selector) end)
    snackButton.outline=snackButton:CreateTexture(nil,"ARTWORK")
    snackButton.outline:SetSize(14,14)
    snackButton.outline:SetPoint("CENTER")
    snackButton.outline:SetTexture(MEDIA.."heart_outline.tga")
    snackButton.outline:SetVertexColor(1,0.52,0.71)
    snackButton.fill=snackButton:CreateTexture(nil,"OVERLAY")
    snackButton.fill:SetSize(14,14)
    snackButton.fill:SetPoint("CENTER")
    snackButton.fill:SetTexture(MEDIA.."heart.tga")
    snackButton.fill:Hide()
    snackButton:SetScript("OnClick",function(self)
        if self.didDrag then self.didDrag=false; return end
        if not snack then StartSnack() end
        if snack then self.fill:Show() end
    end)
    snackButton:SetScript("OnUpdate",function(self)
        if snack then self.fill:Show() else self.fill:Hide() end
    end)
    snackButton:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("Give SparkleButt a snack",1,1,1)
        GameTooltip:AddLine("Click to start the snack animation.",0.8,0.8,0.8)
        GameTooltip:Show()
    end)
    snackButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    -- The top dot cycles: Emerald -> Crimson -> Azure -> Dark -> Bronze -> Sprite -> Emerald.
    wardrobeButton=CreateFrame("Button",nil,selector)
    wardrobeButton:SetSize(18,18)
    wardrobeButton:SetPoint("TOP",selector,"TOP",0,-7)
    wardrobeButton:RegisterForClicks("LeftButtonUp")
    wardrobeButton:RegisterForDrag("LeftButton","RightButton")
    wardrobeButton:SetScript("OnMouseDown",function(self) self.didDrag=false end)
    wardrobeButton:SetScript("OnDragStart",function(self) self.didDrag=true; selector:StartMoving() end)
    wardrobeButton:SetScript("OnDragStop",function() SavePosition(selector) end)
    wardrobeButton:SetScript("OnClick",function(self)
        if self.didDrag then self.didDrag=false; return end
        if type(SparkleButtWardrobeCycle)=="function" then SparkleButtWardrobeCycle()
        else Say("Wardrobe module unavailable. Check SparkleWardrobe.lua.") end
    end)
    wardrobeButton:SetScript("OnEnter",function(self)
        local name="Emerald Whelp"
        if type(SparkleButtWardrobeGetCurrent)=="function" then
            local currentKey,currentName=SparkleButtWardrobeGetCurrent()
            name=currentName or name
        end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("Companion: "..(name or "Emerald Whelp"),1,1,1)
        GameTooltip:AddLine("Click to cycle appearances. /sb wardrobe opens the full list.",0.8,0.8,0.8,true)
        GameTooltip:Show()
    end)
    wardrobeButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    wardrobeButton.disc=wardrobeButton:CreateTexture(nil,"ARTWORK")
    wardrobeButton.disc:SetSize(9,9)
    wardrobeButton.disc:SetPoint("CENTER")
    wardrobeButton.disc:SetTexture(MEDIA.."mode_circle.tga")
    for i,def in ipairs(buttonDefinitions) do
        local button=CreateFrame("Button",nil,selector)
        button:SetSize(18,18) -- Invisible 18px click target; visual circle is 9px (75% smaller).
        -- Slot 4 is reserved for the independent target-range control.
        local slot=(i<=3) and i or (i+1)
        button:SetPoint("TOP",selector,"TOP",0,-7-slot*21)
        button:RegisterForClicks("LeftButtonUp")
        button:RegisterForDrag("LeftButton", "RightButton")
        button:SetScript("OnMouseDown",function(self) self.didDrag=false end)
        button:SetScript("OnDragStart",function(self) self.didDrag=true; selector:StartMoving() end)
        button:SetScript("OnDragStop",function() SavePosition(selector) end)
        button:SetScript("OnClick",function(self)
            if self.didDrag then self.didDrag=false; return end
            -- The Auto dot flips between Auto and Manual.
            if def.key=="auto" then
                local m=CurrentMode()
                if m=="auto" then ApplyMode("manual");Say("Manual: Alt+click the world map to set a waypoint. I'll fly there, then wait beside you.");return
                elseif m=="manual" then ApplyMode("auto");Say("Auto: following your quests.");return end
            end
            ApplyMode(def.key)
        end)
        button:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            local text=def.label
            if def.key=="commentary" then text="Sparkle Commentary: "..((SparkleCommentaryIsEnabled and SparkleCommentaryIsEnabled()) and "ON" or "OFF")
            elseif def.key=="auto" then
                local m=CurrentMode()
                text=(m=="manual" and "Manual (click for Auto)") or (m=="auto" and "Auto (click for Manual)") or "Auto"
            end
            GameTooltip:SetText(text,1,1,1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave",function() GameTooltip:Hide() end)
        -- Borderless 9px dot. The larger button remains an invisible hit target.
        local disc=button:CreateTexture(nil,"ARTWORK")
        disc:SetSize(9,9)
        disc:SetPoint("CENTER")
        if def.key=="commentary" then
            disc:SetSize(18,18)
            disc:SetTexture(MEDIA.."commentary_dragon.tga")
        elseif def.key=="panel" then
            disc:SetColorTexture(0.24,0.24,0.24,0.9) -- empty gray square when OFF
        else
            disc:SetTexture("Interface\\AddOns\\SparkleButt\\Media\\mode_circle.tga")
        end
        button.disc=disc
        if def.key=="silence" then
            -- White ring appears only in SparkleSilence state 2 (text + error audio muted).
            local ring=button:CreateTexture(nil,"BACKGROUND")
            ring:SetSize(13,13)
            ring:SetPoint("CENTER")
            ring:SetTexture("Interface\\AddOns\\SparkleButt\\Media\\mode_circle.tga")
            ring:SetVertexColor(1,1,1,1)
            ring:Hide()
            button.silenceRing=ring
        end
        if def.key=="auto" then
            -- Grey ring (same style as Silence's ring) marks Manual.
            local ring=button:CreateTexture(nil,"BACKGROUND")
            ring:SetSize(13,13)
            ring:SetPoint("CENTER")
            ring:SetTexture("Interface\\AddOns\\SparkleButt\\Media\\mode_circle.tga")
            ring:SetVertexColor(0.62,0.62,0.66,1)
            ring:Hide()
            button.manualRing=ring
        end
        if def.key=="pet" then
            -- One half of the original circular texture; no extra assets.
            local half=button:CreateTexture(nil,"OVERLAY")
            half:SetTexture("Interface\\AddOns\\SparkleButt\\Media\\mode_circle.tga")
            half:SetSize(4.5,9)
            half:Hide()
            button.petHalf=half
        end
        modeButtons[i]=button
    end
    rangeButton=CreateFrame("Button",nil,selector)
    rangeButton:SetSize(18,18)
    rangeButton:SetPoint("TOP",selector,"TOP",0,-7-4*21)
    rangeButton:RegisterForClicks("LeftButtonUp")
    rangeButton:RegisterForDrag("LeftButton","RightButton")
    rangeButton:SetScript("OnMouseDown",function(self) self.didDrag=false end)
    rangeButton:SetScript("OnDragStart",function(self) self.didDrag=true; selector:StartMoving() end)
    rangeButton:SetScript("OnDragStop",function() SavePosition(selector) end)
    rangeButton:SetScript("OnClick",function(self)
        if self.didDrag then self.didDrag=false; return end
        SetRangeAura(not db.rangeAura)
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    rangeButton:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("Range aura: "..(db.rangeAura and "on" or "off").." (click to toggle)",1,1,1)
        GameTooltip:AddLine("Green: in range",0.25,0.95,0.45)
        GameTooltip:AddLine("Amber: a few steps away",1,0.66,0.20)
        GameTooltip:AddLine("Red: too far",0.95,0.22,0.20)
        GameTooltip:AddLine("Opacity "..db.rangeOpacity.."% (/sb range 1-100)",0.8,0.8,0.8)
        GameTooltip:Show()
    end)
    rangeButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    rangeButton.disc=rangeButton:CreateTexture(nil,"ARTWORK")
    rangeButton.disc:SetSize(9,9)
    rangeButton.disc:SetPoint("CENTER")
    rangeButton.disc:SetTexture(MEDIA.."mode_circle.tga")
    UpdateModeUI()
end
UpdateModeUI=function()
    if not modeButtons then return end
    if wardrobeButton and wardrobeButton.disc then
        local tint
        if type(SparkleButtWardrobeGetCurrent)=="function" then
            local key,name,currentTint=SparkleButtWardrobeGetCurrent()
            tint=currentTint
        end
        if tint then wardrobeButton.disc:SetVertexColor(unpack(tint))
        else wardrobeButton.disc:SetVertexColor(0.12,1,0.22) end
    end
    local mode=CurrentMode()
    for i,def in ipairs(buttonDefinitions) do
        local b=modeButtons[i]
        local active=(mode==def.key) or (def.key=="auto" and mode=="manual")
        if def.key=="commentary" then
            local on=SparkleCommentaryIsEnabled and SparkleCommentaryIsEnabled()
            b.disc:SetDesaturated(not on)
            b.disc:SetVertexColor(1,1,1,on and 1 or 0.35)
        elseif def.key=="panel" then
            local panelOn=type(SparkleButtPanelIsEnabled)=="function" and SparkleButtPanelIsEnabled()
            if panelOn then b.disc:SetColorTexture(0.48,0.10,0.14,1)
            else b.disc:SetColorTexture(0.24,0.24,0.24,0.9) end
        elseif def.key=="wand" then
            local wandOn=type(SparkleWandIsEnabled)=="function" and SparkleWandIsEnabled()
            if wandOn then b.disc:SetVertexColor(unpack(def.rgb))
            else b.disc:SetVertexColor(0.29,0.22,0.35,1) end
        elseif def.key=="silence" then
            local silenceState=type(SparkleSilenceGetState)=="function" and SparkleSilenceGetState() or 0
            if silenceState>=1 then b.disc:SetVertexColor(unpack(def.rgb))
            else b.disc:SetVertexColor(0.24,0.30,0.32,1) end
            if b.silenceRing then
                if silenceState>=2 then b.silenceRing:Show() else b.silenceRing:Hide() end
            end
        elseif def.key=="bag" then
            -- Always silver: bank transfers are actions, never navigation modes.
            b.disc:SetVertexColor(unpack(def.rgb))
        elseif def.key=="radar" then
            -- Radar is a separate toggle, not a navigation mode.
            local radarOn = type(SparkleButtRadarIsEnabled)=="function" and SparkleButtRadarIsEnabled()
            if radarOn then b.disc:SetVertexColor(unpack(def.rgb))
            else b.disc:SetVertexColor(0.27,0.31,0.36,1) end
        elseif def.key=="pet" and active then
            b.disc:SetVertexColor(0.27,0.31,0.36,1)
            b.petHalf:ClearAllPoints()
            if db.petSide=="left" then
                b.petHalf:SetPoint("LEFT",b.disc,"LEFT")
                b.petHalf:SetTexCoord(0,0.5,0,1)
            else
                b.petHalf:SetPoint("RIGHT",b.disc,"RIGHT")
                b.petHalf:SetTexCoord(0.5,1,0,1)
            end
            b.petHalf:SetVertexColor(unpack(def.rgb))
            b.petHalf:Show()
        else
            if b.petHalf then b.petHalf:Hide() end
            if b.manualRing then b.manualRing:SetShown(mode=="manual") end
            if active then b.disc:SetVertexColor(unpack(def.rgb))
            else b.disc:SetVertexColor(0.27,0.31,0.36,1) end
        end
    end
    if UpdateRangeUI then UpdateRangeUI() end
end
SparkleButtRefreshSelector=function() if UpdateModeUI then UpdateModeUI() end end
UpdateRangeUI=function()
    if not rangeButton or not db then return end
    if db.rangeAura then rangeButton.disc:SetVertexColor(1,0.82,0.22,1)
    else rangeButton.disc:SetVertexColor(0.27,0.31,0.36,1) end
end

local events=CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_LOADED" then
        if name==ADDON then InitDB() end
        -- Blizzard_WorldMap is commonly loaded on demand after PLAYER_LOGIN.
        -- Retry on addon loads so Alt+left-click waypoints work when the map
        -- frame becomes available later in the session.
        InstallMapWaypointHandler()
        InstallMapShowWaypointHook()
    end
    if event=="PLAYER_LOGIN" then
        if not db then InitDB() end
        if type(SparkleButtWardrobeSyncGlow)=="function" then SparkleButtWardrobeSyncGlow() end
        Build()
        BuildSelector()
        InstallMapWaypointHandler()
        InstallMapShowWaypointHook()
        -- Auto resumes in its saved mode; reconcile to live route on login.
        if db.autoMode then
            local a,st=ReadStarfall()
            autoAtDestination=(st=="arrived" or not a) or db.manualMode==true
            if st=="arrived" then arrivalGlowHeld=true end
            db.chase=not autoAtDestination; db.compass=db.chase
            autoRouteSeenFor=0
            if not db.chase then Move(0) end
        end
        UpdateRouteRequest()
        Say("v0.8.1 Druid and Warrior range bands + public Starfall Trail API ready. Click the top dot to cycle, or /sb wardrobe for the menu.")
    end
end)

SLASH_SPARKLEBUTT1="/sb"
SLASH_SPARKLEBUTT2="/sparklebutt"
SlashCmdList.SPARKLEBUTT=function(input)
    if not db then InitDB() end
    local cmd,arg=(input or ""):lower():match("^(%S*)%s*(.-)%s*$")
    if cmd=="mana" then
        if SparkleManaCommand then SparkleManaCommand(arg) end
        return
    end
    if cmd=="bubble" then
        if SparkleExpressionCommand then SparkleExpressionCommand(arg) end
        return
    end
    if cmd=="nameplates" then
        if ABR and ABR.nameplatesOpen then ABR.nameplatesOpen() else Say("Nameplate controls moved to ABR. Install ABR alpha.54 or later.") end
        return
    end
    if cmd=="commentary" then
        if SparkleCommentaryCommand then SparkleCommentaryCommand(arg) end
        return
    end
    if cmd=="wardrobe" or cmd=="looks" then
        if type(SparkleButtWardrobeOpen)=="function" then SparkleButtWardrobeOpen()
        else Say("Wardrobe module missing; check SparkleWardrobe.lua.") end
        return
    end
    if cmd=="look" then
        if type(SparkleButtWardrobeSelect)=="function" then SparkleButtWardrobeSelect(arg)
        else Say("Wardrobe module missing; check SparkleWardrobe.lua.") end
        return
    end
    if cmd=="silence" then
        if type(SparkleSilenceCommand)=="function" then SparkleSilenceCommand(arg)
        else Say("SparkleSilence module missing; check SparkleSilence.lua.") end
        if UpdateModeUI then UpdateModeUI() end
        return
    end
    if cmd=="panel" then
        if type(SparkleButtPanelDiagnostic)=="function" and (arg=="status" or arg=="test") then
            SparkleButtPanelDiagnostic(arg)
        elseif type(SparkleButtPanelPositionToggle)=="function" then SparkleButtPanelPositionToggle()
        else Say("SparklePanel module unavailable. Check SparklePanel.lua.") end
        return
    end
    if cmd=="radar" then
        if type(SparkleButtRadarCommand)=="function" then
            SparkleButtRadarCommand(arg)
        else
            Say("SparkleRadar module unavailable. Check the addon files.")
        end
        return
    end
    if cmd=="sample" then
        LogBand(true)
        return
    end
    if cmd=="calibrate" then
        collecting=not collecting
        if collecting then
            collected=0; lastBand=nil; nextSampleAt=0
            Say("sampling ON: walk toward/away from the SAME enemy, then /sb calibrate to stop")
        else
            Say("sampling OFF: "..collected.." readings; chat logs band changes only")
        end
        return
    end
    if cmd=="rangecheck" then
        DebugDistance()
        return
    end
    if cmd=="range" or cmd=="text" then -- "text" is the old name
        Build()
        local n=tonumber((arg:gsub("^opacity%s*",""):gsub("%%$","")))
        if n and n>0 then
            db.rangeOpacity=max(1,min(100,floor(n+.5)))
            if not db.rangeAura then SetRangeAura(true) end
            Say("Range aura opacity "..db.rangeOpacity.."%. Target an enemy to see it.")
        elseif n then SetRangeAura(false)
        elseif arg=="opacity" then Say("Range aura opacity is "..db.rangeOpacity.."%. Change it with /sb range 1-100 (default is 70).")
        elseif arg=="on" or arg=="above" or arg=="below" then SetRangeAura(true)
        elseif arg=="off" then SetRangeAura(false)
        else SetRangeAura(not db.rangeAura) end
        return
    end
    if cmd=="ar" then
        Build()
        if SparkleCamera then SparkleCamera.Command(arg or "",Say) end
        return
    end
    if cmd=="snack" then
        Build()
        StartSnack()
        return
    end
    if cmd=="on" then db.enabled=true
    elseif cmd=="off" then DisableRadarForOff(); db.enabled=false; db.autoMode=false; db.manualMode=false
    elseif cmd=="auto" then ApplyMode("auto"); return
    elseif cmd=="manual" then
        ApplyMode("manual")
        Say("Manual: Alt+click the world map to set a waypoint. I'll fly there, then wait beside you.")
        return
    elseif cmd=="3d" or cmd=="model" then db.mode="3d"; db.enabled=true
    elseif cmd=="2d" or cmd=="sprite" then db.mode="2d"; db.enabled=true
    elseif cmd=="compass" or cmd=="top" then
        -- Compatibility alias for old macros; Compass UI is retired.
        db.chase=true; db.compass=true; db.enabled=true; db.autoMode=false; db.manualMode=false; db.test=false
        Say("Compass retired; using Chase instead.")
    elseif cmd=="chase" then db.chase=true; db.compass=true; db.enabled=true; db.autoMode=false; db.manualMode=false; db.test=false
    elseif cmd=="clear" or cmd=="cancel" then
        local ok,err=ClearWaypoint()
        if not ok then Say(err) end
        return
    elseif cmd=="waypoint" or cmd=="goto" then
        local a,b,c = arg:match("^(%d+)%s+([%d%.]+)%s+([%d%.]+)$")
        if not a then Say("Usage: /sb waypoint MAPID X Y  (e.g. /sb waypoint 37 42.5 65.0)"); return end
        b,c=tonumber(b),tonumber(c)
        if not (b and c and b>=0 and b<=100 and c>=0 and c<=100) then
            Say("X and Y must be map percentages between 0 and 100."); return
        end
        local mapID=tonumber(a)
        local ok,err=SetWaypoint(mapID,b/100,c/100,"SparkleButt waypoint")
        if ok then
            local message=string.format("Waypoint set! Map %d: %.1f, %.1f. Follow Sparklebutt!",mapID,b,c)
            Say(message)
            ShowWaypointToast(message,false)
        else
            Say(err)
            ShowWaypointToast(tostring(err),true)
        end
        return
    elseif cmd=="ahead" then
        local n=tonumber(arg); if not n then Say("Usage: /sb ahead 12 (2-45 yards)"); return end
        db.ahead=max(2,min(45,n))
    elseif cmd=="lift" then
        local n=tonumber(arg); if not n then Say("Usage: /sb lift 3 (0-12 yards)"); return end
        db.lift=max(0,min(12,n))
    elseif cmd=="pet" or cmd=="center" then db.chase=false; db.compass=false; db.enabled=true; db.autoMode=false; db.manualMode=false
    elseif cmd=="petside" then
        if arg~="left" and arg~="right" then Say("Usage: /sb petside left | right"); return end
        db.petSide=arg; db.chase=false; db.compass=false; db.enabled=true; db.autoMode=false
    elseif cmd=="test" then db.test=not db.test; db.enabled=true; db.autoMode=false; db.compass=true; if db.test then db.chase=false end
    elseif cmd=="flip" then db.reverse=not db.reverse
    elseif cmd=="y" or cmd=="height" then
        local n=tonumber(arg)
        if not n then Say("Usage: /sb height -110 (range -400 to -20; closer to 0 is higher)"); return end
        db.y=max(-400,min(-20,n))
    elseif cmd=="glow" or cmd=="preview" or cmd=="yes" then
        -- Preview only. Does not change navigation, test mode, or route state.
        db.enabled=true
        db.burst=true
        Build()
        holder:Show()
        lastBurst=clock
        burstStarted=clock
        previewUntil=clock+2.5
        alignmentGlow=1
        Say("Companion glow preview (no text).")
        return
    elseif cmd=="sparkles" or cmd=="burst" then
        if arg=="on" then db.burst=true
        elseif arg=="off" then db.burst=false
        else db.burst=not db.burst end
    elseif cmd=="face" then
        if arg=="on" then db.faceTurns=true
        elseif arg=="off" then db.faceTurns=false
        else Say("Usage: /sb face on | off"); return end
        Say("Directional facing "..(db.faceTurns and "enabled" or "disabled"))
        return
    elseif cmd=="faceflip" then
        db.faceFlip=not db.faceFlip
        Say("Side-facing direction "..(db.faceFlip and "reversed" or "normal"))
        return
    elseif cmd=="faceease" then
        local n=tonumber(arg)
        if not n then Say("Usage: /sb faceease 7 (1-20; larger turns faster)"); return end
        db.faceEase=max(1,min(20,n))
        Say("Facing turn speed "..db.faceEase)
        return
    elseif cmd=="chaseease" then
        local n=tonumber(arg)
        if not n then Say("Usage: /sb chaseease 7 (1-20; lower = softer, more lag; higher = faster)"); return end
        db.chaseSmooth=max(1,min(20,n))
        Say("Chase smoothing "..db.chaseSmooth.." (lower=softer, higher=faster)")
        return
    elseif cmd=="smooth" then
        local n=tonumber(arg)
        if not n then Say("Usage: /sb smooth 5 (range 1-15; smaller glides more)"); return end
        db.smooth=max(1,min(15,n))
    elseif cmd=="x" then db.x=max(-300,min(300,tonumber(arg) or db.x))
    elseif cmd=="scale" then
        local n=tonumber(arg); if not n then Say("Usage: /sb scale 0.5-2") return end
        db.scale=max(0.5,min(2,n))
    elseif cmd=="id" then
        local n=tonumber(arg)
        if not n or n<1 or n>1000000 then Say("Usage: /sb id 6291") return end
        db.displayID=floor(n); db.mode="3d"; db.enabled=true
    elseif cmd=="reset" then
        for k,v in pairs(defaults) do db[k]=v end
    elseif cmd=="status" then
        local angle,status=ReadStarfall()
        Say("pet side="..tostring(db.petSide).." range aura="..tostring(db.rangeAura).." ("..tostring(rangeAura.wanted or "no target").. ")".." arrival glow="..tostring(arrivalGlowHeld).." snacks="..tostring(snackCount))
        Say("model="..db.mode.." navigation="..(not db.enabled and "off" or db.autoMode and ((db.manualMode and "manual" or "auto")..(autoAtDestination and ":pet" or ":chase")) or db.chase and "chase" or "pet").." chaseease="..tostring(db.chaseSmooth).." facing="..tostring(db.faceTurns).." state="..tostring(lastStatus).." heading="..(angle and string.format("%.1f",angle*180/math.pi) or "none"))
        if model and model.GetDisplayInfo then Say("model display="..tostring(model:GetDisplayInfo())) end
        return
    else
        Say("Alt+left-click the world map to set a destination; /sb clear to cancel; /sb waypoint MAPID X Y manually.")
        Say("/sb wardrobe | /sb look emerald|crimson|azure|dark|bronze|sprite")
        Say("/sb panel (positioning) | /sb silence [off|text|sound|status] | /sb radar on|off|status|reset | /sb range [on/off/1-100 opacity] | /sb ar [on/off/live/status] | snack | auto | manual | chase | pet | petside left/right | status | off")
        return
    end
    snack=nil
    Build(); SetModel()
    UpdateRouteRequest()
    if UpdateModeUI then UpdateModeUI() end
    flightTransition=nil
    chaseTargetX=nil; chaseTargetY=nil; chaseX=nil; chaseY=nil
    if not db.chase then Move(bearingX+db.x) end
    if db.enabled then holder:Show() else holder:Hide() end
    Say("mode="..db.mode.."; chase="..tostring(db.chase).."; compass="..tostring(db.compass).."; test="..tostring(db.test))
end
