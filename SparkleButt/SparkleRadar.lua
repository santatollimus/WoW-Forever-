-- SparkleRadar v0.4.2: live hostile creature health tooltip; quest circles preserved.
-- Formerly standalone SparkleRadar v0.1.1; no protected tooltip access.
local addon = CreateFrame("Frame")
local enabled = true
SparkleButtRadarIsEnabled = function() return enabled end
local lastGUID = nil
local lastIdentity = nil
local lastAt = 0
local elapsed = 0
local seen = {}
local announceWindow = 20 -- suppress same GUID within this many seconds
local lastObjectText = nil
local lastObjectAt = 0

local function clock()
  if type(GetTime) == "function" then return GetTime() end
  return 0
end
local function chat(message)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage("|cff52d875SparkleRadar|r: " .. message)
  end
end
local function colorize(message, hex)
  return "|cff" .. hex .. message .. "|r"
end
-- The plain filled circle is already proven to render in WoW Forever chat.
-- Do not use Unicode emoji or texture escapes for these alerts.
local function radarDots(first, second)
  return colorize("●", first) .. colorize("●", second)
end
local function classificationDecor(classification)
  if classification == "rareelite" then
    return "RARE ELITE SPOTTED", radarDots("AB64E8", "D7B5FF"), "AB64E8"
  elseif classification == "rare" then
    return "RARE SPOTTED", radarDots("C0C0C0", "F3F4F6"), "C0C0C0"
  elseif classification == "elite" or classification == "worldboss" then
    return "ELITE SPOTTED", radarDots("FF8A00", "FFD166"), "FF8A00"
  end
  return nil, nil, nil
end
-- Native WoW player hyperlinks support the game chat interaction behavior:
-- left-click usually whispers, right-click usually opens the player menu.
-- WoW Forever may use multiword player names. Prefer the complete name
-- verified by the current unit tooltip when it extends UnitName().
local function playerChatLink(targetName, shownName, hex)
  if type(targetName) ~= "string" or targetName == "" then
    return colorize(shownName, hex)
  end
  -- Keep chat link control characters out of untrusted names/tooltip labels.
  local target = targetName:gsub("[|%[%]\r\n]", "")
  local label = shownName:gsub("[|\r\n]", "")
  if target == "" then return colorize(shownName, hex) end
  return "|cff" .. hex .. "|Hplayer:" .. target .. "|h[" .. label .. "]|h|r"
end
local classColors = {
  WARRIOR="C79C6E", PALADIN="F58CBA", HUNTER="ABD473", ROGUE="FFF569",
  PRIEST="FFFFFF", SHAMAN="0070DE", MAGE="69CCF0", WARLOCK="9482C9",
  DRUID="FF7D0A", DEATHKNIGHT="C41F3B"
}
local function reactionColor(unit)
  if type(UnitReaction) == "function" then
    local ok, value = pcall(UnitReaction, unit, "player")
    if ok and not (type(issecretvalue) == "function" and issecretvalue(value)) and type(value) == "number" then
      if value <= 3 then return "FF4D4D" end
      if value == 4 then return "FFD35B" end
      return "69D875"
    end
  end
  if type(UnitCanAttack) == "function" then
    local ok, result = pcall(UnitCanAttack, "player", unit)
    if ok and not (type(issecretvalue) == "function" and issecretvalue(result)) and result then return "FF4D4D" end
  end
  return "DFDFDF"
end
local function safe(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok then
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
  end
  return nil
end
-- World-object tooltip scanning disabled: caused duplicate NPC reports and noisy chat.
-- SparkleRadar currently reports actual mouseover units only.

-- Prefer an explicitly displayed full unit name when the tooltip belongs to
-- the same GUID. Player realm names are provided as a fallback where supported.
-- Do not assume a surname exists when none is exposed by the client.
local function displayedUnitName(unit, baseName, guid, isPlayer)
  local full = baseName
  if isPlayer then
    if type(GetUnitName) == "function" then
      local value = safe(GetUnitName, unit, true)
      if type(value) == "string" and value ~= "" then full = value end
    end
    if full == baseName and type(UnitFullName) == "function" then
      local ok, playerName, realm = pcall(UnitFullName, unit)
      if ok and not (type(issecretvalue) == "function" and issecretvalue(playerName)) and type(playerName) == "string" and playerName ~= "" then
        full = playerName
        if not (type(issecretvalue) == "function" and issecretvalue(realm)) and type(realm) == "string" and realm ~= "" then full = full .. "-" .. realm end
      end
    end
  end
  if not (GameTooltip and safe(GameTooltip.IsShown, GameTooltip)) then return full end
  if type(GameTooltip.GetUnit) ~= "function" then return full end
  local ok, _, tooltipUnit = pcall(GameTooltip.GetUnit, GameTooltip)
  if not ok or (type(issecretvalue) == "function" and issecretvalue(tooltipUnit)) or type(tooltipUnit) ~= "string" or tooltipUnit == "" then return full end
  local tooltipGUID = safe(UnitGUID, tooltipUnit)
  if not guid or tooltipGUID ~= guid then return full end
  local line = _G.GameTooltipTextLeft1
  local text = line and safe(line.GetText, line)
  if type(text) ~= "string" or text == "" or text == "<secret>" then return full end
  -- A visible unit tooltip is the source for its presentation name, including
  -- surnames supplied by the game or an active roleplay display addon.
  return text
end

-- Quest tooltip text can contain both incomplete and completed quest sections.
-- Treat progress as relevant only in a non-completed quest section.  For
-- example, [14] Patrolling Westfall (Complete) followed by 8/8 Gnoll Paw
-- must NOT mark another gnoll as a current quest target.
local function questTooltipEvidence(guid)
  if not (GameTooltip and safe(GameTooltip.IsShown, GameTooltip)) then return false, "tooltip-hidden" end
  if type(GameTooltip.GetUnit) ~= "function" then return false, "no-tooltip-unit-api" end
  local ok, _, tooltipUnit = pcall(GameTooltip.GetUnit, GameTooltip)
  if not ok or (type(issecretvalue) == "function" and issecretvalue(tooltipUnit)) or type(tooltipUnit) ~= "string" or tooltipUnit == "" then return false, "tooltip-not-unit" end
  if not guid or safe(UnitGUID, tooltipUnit) ~= guid then return false, "tooltip-other-unit" end
  local count = safe(GameTooltip.NumLines, GameTooltip) or 0
  local hasQuestSection, sectionComplete = false, false
  for i = 2, math.min(count, 18) do
    local region = _G["GameTooltipTextLeft" .. i]
    local value = region and safe(region.GetText, region)
    if type(value) == "string" and value ~= "" and value ~= "<secret>" then
      local plain = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      -- Quest headers are displayed as [14] Quest Name or similar.
      if plain:match("^%s*%[%d+%]") then
        hasQuestSection = true
        sectionComplete = plain:lower():find("complete", 1, true) ~= nil
      elseif hasQuestSection and not sectionComplete then
        local current, required, label = plain:match("^%s*(%d+)%s*/%s*(%d+)%s+(.+)")
        if current and required and label and tonumber(required) and tonumber(required) > 0
           and tonumber(current) and tonumber(current) < tonumber(required) then
          return true, "unfinished-objective-line-" .. i
        end
      end
    end
  end
  return false, "no-unfinished-quest-objective"
end

local function inspectUnit()
  if not enabled then return end
  if not safe(UnitExists, "mouseover") then
    lastGUID = nil
    lastIdentity = nil
    return
  end
  lastObjectText = nil
  local name = safe(UnitName, "mouseover")
  -- Secret names cannot be compared, concatenated, or used as table keys.
  -- `safe` filters them before this check.
  if type(name) ~= "string" or name == "" then return end
  local guid = safe(UnitGUID, "mouseover")
  local level = safe(UnitLevel, "mouseover")
  local className, classToken
  if type(UnitClass) == "function" then
    local ok, n, t = pcall(UnitClass, "mouseover")
    if ok then
      if type(issecretvalue) == "function" and issecretvalue(n) then n = nil end
      if type(issecretvalue) == "function" and issecretvalue(t) then t = nil end
      className, classToken = n, t
    end
  end
  local isPlayer = safe(UnitIsPlayer, "mouseover")
  local classification = safe(UnitClassification, "mouseover")
  local creatureType = safe(UnitCreatureType, "mouseover")
  local dead = safe(UnitIsDeadOrGhost, "mouseover")
  local shownName = displayedUnitName("mouseover", name, guid, isPlayer)
  local questRelevant = questTooltipEvidence(guid)
  local identity = guid or (name .. ":" .. tostring(level) .. ":" .. tostring(classification))
  if identity == lastIdentity then return end
  lastIdentity = identity
  lastGUID = guid
  local now = clock()
  if guid and seen[guid] and now-seen[guid] < announceWindow then return end
  if guid then seen[guid] = now end

  local hex = reactionColor("mouseover")
  if isPlayer and classToken then hex = classColors[classToken] or hex end
  local levelText = (type(level) == "number" and level > 0) and ("Lv " .. tostring(level)) or "Lv ?"
  local descriptor = (isPlayer and (className or "Player")) or (creatureType or "NPC")
  -- WoW Forever may display a character's full name (including spaces) in
  -- the unit tooltip while UnitName() returns only its first token. The
  -- shorter token cannot reliably address that character for whispers.
  -- When the tooltip extends the base name, preserve the full visible name
  -- in the native player hyperlink payload as well as the chat label.
  local linkName = name
  if isPlayer and type(shownName) == "string" and shownName ~= "" then
    local cleanShown = shownName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    cleanShown = cleanShown:match("^%s*(.-)%s*$") or cleanShown
    if cleanShown == name or cleanShown:sub(1, #name + 1) == name .. " " then
      linkName = cleanShown
    end
  end
  local displayName = isPlayer and playerChatLink(linkName, shownName, hex) or colorize(shownName, hex)
  local title, dots, alertColor = classificationDecor(classification)
  local output = displayName .. " - " .. levelText .. " " .. descriptor
  -- Faction tag: Alliance (blue) or Horde (red); neutral units get none.
  local faction = safe(UnitFactionGroup, "mouseover")
  if faction == "Alliance" then output = output .. " " .. colorize("[Alliance]", "4A9EFF")
  elseif faction == "Horde" then output = output .. " " .. colorize("[Horde]", "FF4A4A") end
  if title then
    output = dots .. " " .. colorize(title, alertColor) .. " " .. output
  end
  -- Quest relevance is independent of creature classification. Keep the
  -- established yellow circle on BOTH ends for any unfinished quest target.
  if questRelevant then
    output = colorize("● ", "FFD100") .. output .. colorize(" ●", "FFD100")
  end
  if dead then output = output .. " (dead)" end
  chat(output)
end
-- Only modify a verified, visible native mouseover unit tooltip.
-- Reuse its own line on refresh; never rebuild or replace native threat text.
local healthSuffix = "% Health"
local healthStatus = "Not inspected yet"
local function refreshHealthTooltip()
  local tip = GameTooltip
  if not tip or not safe(tip.IsShown, tip) then return end
  healthStatus = "Checking visible tooltip"
  local count = safe(tip.NumLines, tip)
  if type(count) ~= "number" then healthStatus = "Tooltip lines unavailable"; return end
  local hpLine
  for i = 2, count do
    local line = _G["GameTooltipTextLeft" .. i]
    local value = line and safe(line.GetText, line)
    if type(value) == "string" and (value == healthSuffix or value:match("^%d+%% Health$")) then
      hpLine = line
      break
    end
  end
  local function clearHealth()
    if hpLine then hpLine:SetText(healthSuffix); hpLine:Hide() end
  end
  if not enabled or not safe(UnitExists, "mouseover") then clearHealth(); return end
  if type(tip.GetUnit) ~= "function" then healthStatus = "No tooltip unit API"; clearHealth(); return end
  local ok, _, unit = pcall(tip.GetUnit, tip)
  if not ok or (type(issecretvalue) == "function" and issecretvalue(unit))
     or type(unit) ~= "string" then healthStatus = "Tooltip unit unavailable"; clearHealth(); return end
  local guid = safe(UnitGUID, unit)
  if type(guid) ~= "string" or guid ~= safe(UnitGUID, "mouseover") then
    healthStatus = "Tooltip and mouseover GUID mismatch"; clearHealth(); return
  end
  -- Older clients can return nil, not false, for non-player units.
  -- A creature/vehicle GUID independently verifies the unit type.
  if not (guid:match("^Creature%-") or guid:match("^Vehicle%-"))
     or not safe(UnitCanAttack, "player", unit) then
    healthStatus = "Not an attackable creature"; clearHealth(); return
  end
  -- The live client probe confirmed a fractional result for mouseover.
  local fraction = safe(UnitHealthPercent, "mouseover")
  if type(fraction) ~= "number" or fraction ~= fraction or fraction < 0 or fraction > 1 then
    healthStatus = "UnitHealthPercent unavailable or restricted"; clearHealth(); return
  end
  local percent = math.max(0, math.min(100, math.floor(fraction * 100 + 0.5)))
  local r, g, b = 0.45, 0.9, 0.4
  if percent <= 25 then r, g, b = 1, 0.3, 0.3
  elseif percent <= 50 then r, g, b = 1, 0.82, 0.25 end
  local label = percent .. healthSuffix
  if hpLine then
    if safe(hpLine.GetText, hpLine) ~= label then
      hpLine:SetText(label)
      hpLine:SetTextColor(r, g, b)
    end
    hpLine:Show()
  else
    tip:AddLine(label, r, g, b)
    tip:Show()
  end
  healthStatus = "Displayed " .. label
end

-- Automatic rare discovery, using companion shimmer and map ping.
local rareIDs = { [1720]=true, [3586]=true, [3872]=true, [4425]=true, [4842]=true, [5912]=true, [6228]=true, [6488]=true, [6489]=true, [6490]=true, [7354]=true, [8923]=true, [9217]=true, [9218]=true, [9219]=true, [9596]=true, [9718]=true, [10080]=true, [10081]=true, [10082]=true, [10376]=true, [10393]=true, [10509]=true, [10558]=true, [10809]=true, [11467]=true, [12237]=true, [247032]=true, [247412]=true, [250034]=true, [260468]=true, [261993]=true, [262716]=true, [264172]=true, [264177]=true, [269104]=true, [269111]=true, [269151]=true }
local rarePlates, rareActive = {}, {}
local rareElapsed = 0
local function rareObserve(unit, found, now)
  if type(unit) ~= "string" or not safe(UnitExists, unit) then return end
  if safe(UnitIsPlayer, unit) or safe(UnitPlayerControlled, unit) then return end
  local guid = safe(UnitGUID, unit)
  if type(guid) ~= "string" or not guid:match("^Creature%-") then return end
  local dead = safe(UnitIsDeadOrGhost, unit)
  if dead == nil then dead = safe(UnitIsDead, unit) end
  if dead ~= false then return end
  local cls = safe(UnitClassification, unit)
  local id = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
  if cls ~= "rare" and cls ~= "rareelite" and not rareIDs[id] then return end
  if found[guid] then return end
  local name = safe(UnitName, unit)
  if type(name) ~= "string" or name == "" then name = "Rare spawn" end
  found[guid] = {unit=unit, name=name, cls=cls, at=now}
end
local function rareScan()
  if not enabled then
    rareActive = {}
    if SparkleExpressionRare then SparkleExpressionRare(false,false) end
    return
  end
  local now, found = clock(), {}
  -- Seed already-visible nameplates on reload; events also supply unit tokens.
  if C_NamePlate and C_NamePlate.GetNamePlates then
    local plates = safe(C_NamePlate.GetNamePlates)
    if type(plates) == "table" then
      for _,plate in ipairs(plates) do
        local unit = safe(function() return plate.namePlateUnitToken or plate.unitToken end)
        rareObserve(unit, found, now)
      end
    end
  end
  for unit in pairs(rarePlates) do rareObserve(unit, found, now) end
  -- A bounded token scan also covers clients that omit the frame token field.
  for i=1,40 do rareObserve("nameplate"..i, found, now) end
  rareObserve("target", found, now)
  rareObserve("mouseover", found, now)
  rareObserve("focus", found, now)
  local raid = safe(IsInRaid)
  for i=1,(raid and 40 or 4) do
    rareObserve((raid and "raid" or "party")..i.."target", found, now)
  end
  local ordered, ping = {}, false
  for guid, info in pairs(found) do
    ordered[#ordered+1] = guid
    if not rareActive[guid] then
      ping = true
      local title,dots,hex = classificationDecor(info.cls == "rareelite" and "rareelite" or "rare")
      if not seen[guid] or now-seen[guid] >= announceWindow then
        chat(dots .. " " .. colorize(title,hex) .. " " .. colorize(info.name,reactionColor(info.unit)))
        seen[guid] = now
      end
    end
  end
  if ping and type(PlaySound)=="function" then
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175, "Master")
  end
  if SparkleExpressionRare then SparkleExpressionRare(#ordered>0,ping) end
  rareActive=found
end
local function rareEvent(event, unit)
  if event=="NAME_PLATE_UNIT_ADDED" and type(unit)=="string" then rarePlates[unit]=true
  elseif event=="NAME_PLATE_UNIT_REMOVED" and type(unit)=="string" then rarePlates[unit]=nil
  elseif event=="PLAYER_ENTERING_WORLD" then rarePlates={}; rareActive={} end
  -- The periodic pass handles event ordering and delayed unit data.
  rareElapsed=0.5
end

for _, event in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "UNIT_TARGET"}) do
  pcall(addon.RegisterEvent, addon, event)
end
addon:RegisterEvent("ADDON_LOADED")
addon:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
addon:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == "SparkleButt" then
    if type(SparkleButtDB) ~= "table" then SparkleButtDB = {} end
    if SparkleButtDB.radarEnabled == false then enabled = false end
    chat("integrated v0.4.2: companion rare shimmer, map ping and health tooltip active")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    inspectUnit()
  else
    rareEvent(event, arg1)
  end
end)
addon:SetScript("OnUpdate", function(self, dt)
  rareElapsed = rareElapsed + (dt or 0)
  if rareElapsed >= 0.5 then
    rareElapsed = 0
    pcall(rareScan)
  end
  elapsed = elapsed + (dt or 0)
  if elapsed < 0.15 then return end
  elapsed = 0
  inspectUnit()
  -- Some clients restrict tooltip mutation or health values during combat.
  -- Fail closed rather than interrupt the radar update loop.
  local ok = pcall(refreshHealthTooltip)
  if not ok then healthStatus = "Tooltip update rejected or failed" end
end)

local function RadarCommand(input)
  local cmd = string.lower((input or ""):match("^%s*(%S+)") or "status")
  if cmd == "on" then
    enabled = true
    if type(SparkleButtDB) ~= "table" then SparkleButtDB = {} end
    SparkleButtDB.radarEnabled = true
    chat("ON. Automatic rare detection and mouseover details active.")
    if type(SparkleButtRefreshSelector)=="function" then SparkleButtRefreshSelector() end
  elseif cmd == "off" then
    enabled = false
    pcall(rareScan)
    if type(SparkleButtDB) ~= "table" then SparkleButtDB = {} end
    SparkleButtDB.radarEnabled = false
    chat("OFF")
    if type(SparkleButtRefreshSelector)=="function" then SparkleButtRefreshSelector() end
  elseif cmd == "healthprobe" then
    local ok = pcall(refreshHealthTooltip)
    if not ok then healthStatus = "Tooltip update rejected or failed" end
    chat("Last health tooltip: " .. healthStatus)
  elseif cmd == "questprobe" then
    local guid = safe(UnitGUID, "mouseover")
    local yes, why = questTooltipEvidence(guid)
    chat("QUEST probe: unit=" .. tostring(safe(UnitName, "mouseover")) .. " flag=" .. tostring(yes) .. " reason=" .. tostring(why))
    if GameTooltip and safe(GameTooltip.IsShown, GameTooltip) then
      local count = math.min(safe(GameTooltip.NumLines, GameTooltip) or 0, 12)
      for i=1,count do
        local line = _G["GameTooltipTextLeft" .. i]
        local value = line and safe(line.GetText, line)
        if type(value) == "string" and value ~= "" then
          chat("QUEST line " .. i .. ": " .. (value == "<secret>" and "<protected>" or value:sub(1, 100)))
        end
      end
    end
  elseif cmd == "probe" then
    local focus = safe(GetMouseFocus)
    local owner = GameTooltip and safe(GameTooltip.GetOwner, GameTooltip)
    local shown = GameTooltip and safe(GameTooltip.IsShown, GameTooltip)
    local first = _G.GameTooltipTextLeft1
    local name = first and safe(first.GetText, first)
    local function frameName(f)
      if not f then return "nil" end
      if f == WorldFrame then return "WorldFrame" end
      if f == UIParent then return "UIParent" end
      return tostring(safe(f.GetName, f) or "unnamed-frame")
    end
    chat("PROBE focus=" .. frameName(focus) .. " owner=" .. frameName(owner) .. " tooltip=" .. tostring(shown) .. " mouseover=" .. tostring(safe(UnitExists, "mouseover")))
    chat("PROBE text=" .. ((type(name) == "string" and name ~= "" and name ~= "<secret>") and name or "unavailable/protected"))
  elseif cmd == "reset" then
    seen = {}
    rareActive = {}
    lastIdentity = nil
    lastObjectText = nil
    chat("Radar history cleared.")
  elseif cmd == "status" or cmd == "help" then
    chat((enabled and "ON" or "OFF") .. " - /sb radar on | off | reset | probe | questprobe | healthprobe; right-click a player name in chat for the native menu")
  else
    chat("Unknown command; use /sb radar help")
  end
end

SparkleButtRadarCommand = RadarCommand
-- Retain the standalone probe command as a convenience, but no separate addon folder.
SLASH_SPARKLERADAR1 = "/sr"
SlashCmdList.SPARKLERADAR = RadarCommand
