-- Announces winning Need rolls to party chat.
-- Reads the game's loot history, so it does not depend on the wording or language of loot messages.
local PREFIX = "[Loot Watch] "
local RETRY_SECONDS = 2
local EXPIRE_SECONDS = 600

local frame = CreateFrame("Frame")
local seen = {}  -- drops already announced, or decided before the addon loaded
local queue = {} -- messages waiting to be sent
local wait = 0

local function isNeed(state)
    local s = Enum.EncounterLootDropRollState
    return state == s.NeedMainSpec or state == s.NeedOffSpec
end

-- The same boss can drop loot again in a later run, so the start time is part of the key.
local function dropKey(encounterID, drop)
    return encounterID .. ":" .. drop.lootListKey .. ":" .. drop.startTime
end

-- Dungeon finder groups use instance chat instead of party chat.
local function chatType()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInGroup(LE_PARTY_CATEGORY_HOME) then return "PARTY" end
end

-- The game can block addon chat for a while (such as during a boss fight).
local function chatBlocked()
    return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end

local function sendNext()
    local now = GetTime()
    while queue[1] and now - queue[1].time > EXPIRE_SECONDS do table.remove(queue, 1) end
    if queue[1] and not chatBlocked() then
        local entry = table.remove(queue, 1)
        local where = chatType()
        if where then C_ChatInfo.SendChatMessage(entry.text, where) end
    end
    if not queue[1] then frame:SetScript("OnUpdate", nil) end
end

local function onUpdate(_, elapsed)
    wait = wait + elapsed
    if wait < RETRY_SECONDS then return end
    wait = 0
    sendNext()
end

local function announce(text)
    queue[#queue + 1] = { text = text, time = GetTime() }
    if #queue == 1 then
        wait = 0
        frame:SetScript("OnUpdate", onUpdate)
        sendNext()
    end
end

local function describe(name, link, roll)
    return PREFIX .. name .. " won " .. link .. " with a Need roll of " .. roll .. "."
end

local function checkDrop(encounterID, lootListKey)
    local drop = C_LootHistory.GetSortedInfoForDrop(encounterID, lootListKey)
    local winner = drop and drop.winner
    if not winner then return end
    local key = dropKey(encounterID, drop)
    if seen[key] then return end
    if isNeed(winner.state) then
        if not winner.roll then return end -- the roll arrives in a later update
        announce(describe(winner.playerName, drop.itemHyperlink, winner.roll))
    end
    seen[key] = true
end

-- Do not announce old results again after a /reload.
local function skipFinished()
    for _, encounter in ipairs(C_LootHistory.GetAllEncounterInfos()) do
        for _, drop in ipairs(C_LootHistory.GetSortedDropsForEncounter(encounter.encounterID) or {}) do
            if drop.winner then seen[dropKey(encounter.encounterID, drop)] = true end
        end
    end
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("LOOT_HISTORY_UPDATE_DROP")
frame:SetScript("OnEvent", function(_, event, encounterID, lootListKey)
    if event == "PLAYER_LOGIN" then skipFinished() else checkDrop(encounterID, lootListKey) end
end)

-- /lootwatch: shows a sample only to you, and where real messages would go.
SLASH_MURPHYSLOOTWATCH1 = "/lootwatch"
SlashCmdList.MURPHYSLOOTWATCH = function()
    local where = chatType()
    print(PREFIX .. "loaded. " .. (where and "Wins go to " .. (where == "PARTY" and "party" or "instance") .. " chat." or "You are not in a group, so nothing will be sent."))
    print("Sample: " .. describe(UnitName("player"), "[Sample Item]", 87))
end
