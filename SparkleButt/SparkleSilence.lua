-- SparkleSilence: persistent UI error-message and error-fizzle suppression for SparkleButt.
-- State 0: normal UI errors + sounds
-- State 1: center-screen UI error messages hidden
-- State 2: center-screen UI error messages hidden + spell-fizzle error sounds muted
local frame=CreateFrame("Frame")
local state=0

-- Classic-era FileDataIDs for spell failure/fizzle sounds.
-- These are intentionally narrow: they suppress routine cast-error audio without
-- disabling the global Sound Effects channel or normal spell/world sounds.
local ERROR_FIZZLE_FILES={
    569772, -- sound/spells/fizzle/fizzleholya.ogg
    569773, -- sound/spells/fizzle/fizzlefirea.ogg
    569774, -- sound/spells/fizzle/fizzlenaturea.ogg
    569775, -- sound/spells/fizzle/fizzlefrosta.ogg
    569776, -- sound/spells/fizzle/fizzleshadowa.ogg
}

local function Log(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff55c7d9SparkleSilence:|r "..msg) end
end

local function SetFizzleMuted(muted)
    local fn=muted and MuteSoundFile or UnmuteSoundFile
    if type(fn)~="function" then return false end
    for _,fileID in ipairs(ERROR_FIZZLE_FILES) do
        pcall(fn,fileID)
    end
    return true
end

local function Apply()
    local uiReady=UIErrorsFrame~=nil
    if uiReady then
        if state>=1 then UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
        else UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE") end
    end
    local soundReady=SetFizzleMuted(state>=2)
    return uiReady,soundReady
end

function SparkleSilenceGetState()
    return state
end

function SparkleSilenceIsEnabled()
    return state>=1
end

function SparkleSilenceIsAudioMuted()
    return state>=2
end

local function StateText()
    if state==2 then return "TEXT + ERROR AUDIO MUTED"
    elseif state==1 then return "TEXT MUTED"
    else return "OFF" end
end

local function SetState(value,quiet)
    value=tonumber(value) or 0
    if value<0 then value=0 elseif value>2 then value=2 end
    state=value
    SparkleButtDB=SparkleButtDB or {}
    SparkleButtDB.sparkleSilenceState=state
    -- Keep the original boolean for backward compatibility with v0.6.59.
    SparkleButtDB.sparkleSilenceEnabled=(state>=1)
    local uiReady,soundReady=Apply()
    if not quiet then
        if state==0 then
            Log("OFF - center-screen UI errors and error sounds restored.")
        elseif state==1 then
            Log("TEXT MUTED - center-screen UI error messages hidden; error sounds remain enabled.")
        else
            if soundReady then
                Log("TEXT + AUDIO MUTED - center-screen UI errors and spell-fizzle error sounds hidden.")
            else
                Log("TEXT MUTED; MuteSoundFile is unavailable on this client, so error audio could not be muted.")
            end
        end
        if not uiReady then Log("UIErrorsFrame is not available yet; setting saved and will be reapplied when the UI loads.") end
    end
    if type(SparkleButtRefreshSelector)=="function" then SparkleButtRefreshSelector() end
end

function SparkleSilenceToggle()
    SetState((state+1)%3,false)
end

function SparkleSilenceCommand(arg)
    arg=(arg or ""):lower()
    if arg=="on" or arg=="text" then SetState(1,false)
    elseif arg=="sound" or arg=="audio" or arg=="full" then SetState(2,false)
    elseif arg=="off" then SetState(0,false)
    elseif arg=="status" then Log(StateText())
    elseif arg=="" or arg=="toggle" then SparkleSilenceToggle()
    else
        Log("Usage: /sb silence [off|text|sound|status]  (button cycles off -> text -> text+audio)")
    end
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        if SparkleButtDB and SparkleButtDB.sparkleSilenceState~=nil then
            state=tonumber(SparkleButtDB.sparkleSilenceState) or 0
        elseif SparkleButtDB and SparkleButtDB.sparkleSilenceEnabled==true then
            -- Upgrade v0.6.59 users without changing their existing behavior.
            state=1
        else
            state=0
        end
    end
    Apply()
    if type(SparkleButtRefreshSelector)=="function" then SparkleButtRefreshSelector() end
end)
