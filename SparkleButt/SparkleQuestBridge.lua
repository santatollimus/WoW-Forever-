-- SparkleButt-owned compatibility layer for Questie and Starfall Trail 1.3+.
-- Never writes external addon files or Questie's saved focus state.
local selected, owned, arrived, modules, hooked, lastError
local PREFIX = "SparkleButt quest: "
local function say(text) print("|cff69df91SparkleButt|r " .. text) end
local function api()
    local a = StarfallTrailAPI
    if a and type(a.GetWaypoint)=="function" and type(a.SetWaypoint)=="function" and type(a.ClearWaypoint)=="function" then return a end
end
local function focus()
    return Questie and Questie.db and Questie.db.char and Questie.db.char.TrackerFocus
end
local function same(a,b)
    return a and b and a.map==b.map and math.abs(a.x-b.x)<0.00001 and math.abs(a.y-b.y)<0.00001 and a.label==b.label
end
local function current(a)
    local m,x,y,label=a.GetWaypoint()
    if m then return {map=m,x=x,y=y,label=label} end
end
local function release()
    local a=api()
    if a and same(owned,current(a)) then a.ClearWaypoint() end
    owned=nil
end
local function clear()
    selected=nil; arrived=nil; lastError=nil; release()
end
local function getModules()
    if modules then return modules end
    if not (Questie and Questie.started and QuestieLoader) then return end
    local ok,m=pcall(function() return {
        utils=QuestieLoader:ImportModule("TrackerUtils"),
        eligibility=QuestieLoader:ImportModule("TrackerMapEligibility"),
        distance=QuestieLoader:ImportModule("DistanceUtils"),
        zones=QuestieLoader:ImportModule("ZoneDB"),
        menu=QuestieLoader:ImportModule("TrackerMenu")
    } end)
    if ok and m.utils and m.eligibility and m.distance and m.zones then modules=m; return m end
end
local function destination(id)
    local m=getModules()
    if not m then return nil,"Questie not ready" end
    local q,c=m.eligibility.RefreshAndGetCapabilities(id)
    if not q then return nil,"quest not in log",true end
    local map,x,y
    if c and c.canNavigateQuest then
        local spawn,zone=m.distance.GetNearestSpawnForQuest(q)
        if spawn and zone then map=m.zones:GetUiMapIdByAreaId(zone); x=spawn[1]/100; y=spawn[2]/100 end
    end
    if not map and C_QuestLog and C_QuestLog.GetNextWaypoint then map,x,y=C_QuestLog.GetNextWaypoint(id) end
    if not (type(map)=="number" and type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1) then return nil,"no usable objective coordinates" end
    local name=q.name or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or tostring(id)
    return {map=map,x=x,y=y,label=PREFIX..name}
end
local function update()
    if not selected then return end
    local a=api(); if not a then return end
    if SparkleButtDB and SparkleButtDB.enabled==false then clear(); return end
    -- Native focus always wins; the fallback must not mask a normal focus change.
    if focus()~=selected.priorFocus then clear(); return end
    local live=current(a)
    if owned and not same(owned,live) then
        -- An explicit clear or replacement by another addon cancels our selection.
        clear(); return
    end
    if live and not same(owned,live) then return end
    local ok,target,reason,gone=pcall(destination,selected.id)
    if not ok then reason=tostring(target); target=nil end
    if gone then clear(); return end
    if not target then
        release()
        if lastError~=reason then lastError=reason; say(reason or "destination unavailable") end
        return
    end
    if same(target,owned) or same(target,arrived) then return end
    local success,why=a.SetWaypoint(target.map,target.x,target.y,target.label,function()
        arrived=target; owned=nil
    end)
    if success then owned=target; arrived=nil; lastError=nil
    elseif lastError~=why then lastError=why; say(why or "waypoint unavailable") end
end
local function selectQuest(id)
    id=tonumber(id)
    if not id or id<=0 or id%1~=0 then say("Select a quest in your quest log or enter /sbquest QUESTID."); return end
    clear()
    selected={id=id,priorFocus=focus()}
    update()
end
local function install()
    if hooked then return end
    local m=getModules(); if not m then return end
    if type(m.utils.FocusQuest)~="function" or type(m.utils.UnFocus)~="function" then return end
    -- Expected quest identity is supplied by explicit menu/button actions, not startup restore.
    hooksecurefunc(m.utils,"FocusQuest",function(_,id,expected)
        if not expected then return end
        if focus()==id then clear() else selectQuest(id) end
    end)
    hooksecurefunc(m.utils,"UnFocus",function() clear() end)
    -- Offer an explicit navigation action even where Questie suppresses its Focus menu.
    if m.menu and type(m.menu.GetMenuForQuest)=="function" then
        local original=m.menu.GetMenuForQuest
        m.menu.GetMenuForQuest=function(self,q,...)
            local menu=original(self,q,...)
            if type(menu)=="table" and q and type(q.Id)=="number" then
                local id=q.Id
                local active=selected and selected.id==id
                table.insert(menu,math.max(1,#menu),{text=active and "Stop SparkleButt navigation" or "Navigate with SparkleButt",func=function()
                    if selected and selected.id==id then clear() else selectQuest(id) end
                end})
            end
            return menu
        end
    end
    hooked=true
end
SLASH_SPARKLEQUEST1="/sbquest"
SlashCmdList.SPARKLEQUEST=function(input)
    input=(input or ""):match("^%s*(.-)%s*$")
    if input=="clear" then clear(); say("Quest navigation cleared."); return end
    if input=="status" then say("Focus: "..tostring(focus()).."; bridge: "..tostring(selected and selected.id).."; waypoint: "..tostring(owned and owned.label).."; hook: "..tostring(hooked==true)); return end
    local id=tonumber(input)
    if input=="" and C_QuestLog and C_QuestLog.GetSelectedQuest then id=C_QuestLog.GetSelectedQuest() end
    if input=="" and not id and GetQuestLogSelection and GetQuestLogTitle then id=select(8,GetQuestLogTitle(GetQuestLogSelection())) end
    selectQuest(id)
end
local timer=CreateFrame("Frame")
local elapsed=0
timer:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt; if elapsed<0.5 then return end; elapsed=0
    local ok,err=pcall(function() install(); update() end)
    if not ok and err~=lastError then lastError=err; say("Quest bridge: "..tostring(err)) end
end)
