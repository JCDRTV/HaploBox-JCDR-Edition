-- LG-01/04: attach runtime and read-only objective events. No timers/actions.
local V={}
local EVENTS={"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","PARTY_LEADER_CHANGED",
    "UNIT_CONNECTION","QUEST_ACCEPTED","QUEST_LOG_UPDATE","QUEST_TURNED_IN","PLAYER_LEVEL_UP"}
local function pick(a,b) if type(a)=="function" then return a end return b end
local function validRealm(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v)=="string" and v:find("%S") and #v<=128 then return v end
end
local function readRealm(fn,unit,second)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,unit)
    if ok then
        if second then return validRealm(b) end
        return validRealm(a)
    end
end
function V.realm()
    local n=readRealm(GetNormalizedRealmName)
    if n then return n end
    local raw=readRealm(GetRealmName) or readRealm(UnitFullName,"player",true) or readRealm(UnitName,"player",true)
    if raw then return (raw:gsub("%s","")) end
end
function V.native()
    local q=C_QuestLog or {}
    return {
        guid=function(unit)if type(UnitGUID)=="function" then return UnitGUID(unit) end end,realm=V.realm,class=UnitClass,
        time=pick(GetServerTime,time),inGroup=IsInGroup,inRaid=IsInRaid,
        level=UnitLevel,completed=pick(q.IsQuestFlaggedCompleted,IsQuestFlaggedCompleted),
        active=q.IsOnQuest,logIndex=pick(q.GetLogIndexForQuestID,GetQuestLogIndexByID),
        ready=q.ReadyForTurnIn
    }
end
function V.attach(HB,M,api,createFrame)
    if type(createFrame)~="function" or HB.LevelingGuideEvents then return false end
    if not M.LiveRuntime.attach(HB,M,api) then return false end
    local guide=HB.LevelingGuide
    local busy,pending=false,false
    local function evaluate()
        if busy then pending=true;return end
        busy=true
        -- A completion can synchronously produce a new step. Re-evaluate only
        -- on a real change, with bounded work and no polling or delayed retry.
        for _=1,64 do
            pending=false
            local step=guide.CurrentStep()
            if step then
                local done=M.QuestState.evaluate(step,api)
                -- If a previously positive reading becomes unknown, withdraw it.
                guide.Report(step.id,done==true)
            end
            if not pending then break end
        end
        busy=false
    end
    local previous=guide.OnChanged
    guide.OnChanged=function(state,index)
        if previous then pcall(previous,state,index) end
        evaluate()
    end
    local select=guide.SelectRoute
    guide.SelectRoute=function(...)
        local ok=select(...)
        if ok then evaluate() end
        return ok
    end
    local frame=createFrame("Frame")
    for _,event in ipairs(EVENTS) do pcall(frame.RegisterEvent,frame,event) end
    frame:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_LOGIN" or event=="PARTY_LEADER_CHANGED" then
            if guide.Discover then guide.Discover() end
        end
        guide.Refresh()
        evaluate()
    end)
    HB.LevelingGuideEvents=frame
    return true
end
return V
