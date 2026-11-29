-- JB26.3.25: active saved team, GUID-keyed profession data; no polling.
-- This file replaces the legacy core below its existing skill scanner.
local HB = HaploBox
local function call(fn,...)
    if type(fn) ~= "function" then return nil end
    local ok,a,b = pcall(fn,...)
    if not ok or (issecretvalue and issecretvalue(a)) then return nil end
    if issecretvalue and issecretvalue(b) then b=nil end
    return a,b
end
local function guid(unit)
    local g=call(UnitGUID,unit)
    return type(g)=="string" and g~="" and g or nil
end
local function planner() return HB and HB.TeamPlanner end
local function catalog() return HB and HB.CharacterManagement end
local function active()
    local t=planner()
    return t and t.Active and t.Active()
end
function PG.GetActiveTeam()
    local team=active()
    local rows={}
    if not team then return nil,rows end
    local cm=catalog()
    for i=1,5 do
        local slot=team.slots and team.slots[i]
        if slot and slot.guid then
            local r=cm and cm.GetCharacter and cm.GetCharacter(slot.guid)
            rows[#rows+1]={position=i,guid=slot.guid,name=r and r.name or "Unknown character",class=r and r.class,level=r and r.level}
        end
    end
    return team,rows
end
local function planned(g)
    if not g then return false end
    local _,rows=PG.GetActiveTeam()
    for _,r in ipairs(rows) do if r.guid==g then return true end end
    return false
end
local function unitFor(g)
    if not g then return nil end
    for _,u in ipairs({"player","party1","party2","party3","party4"}) do
        if guid(u)==g then return u end
    end
end
function PG.GetRoster()
    local _,rows=PG.GetActiveTeam()
    local names={}
    for _,r in ipairs(rows) do names[#names+1]=r.name end
    return names
end
local function copySkills(skills)
    local out={}
    for code,s in pairs(skills or {}) do
        if PG.PROFESSIONS[code] then out[code]={skill=s.skill,cap=s.cap} end
    end
    return out
end
local sessionSeen={}
function PG.GetProfessionSkills(g)
    local rec=PG.db and PG.db.byGUID and PG.db.byGUID[g]
    if not rec then return nil end
    local unit=unitFor(g)
    local connected=unit and (unit=="player" or call(UnitIsConnected,unit)==true)
    local status=connected and sessionSeen[g] and "live" or "cached"
    return {skills=copySkills(rec.skills),updated=rec.updated,status=status}
end
function PG.GetRows(code)
    local _,members=PG.GetActiveTeam()
    local rows={}
    for _,r in ipairs(members) do
        local rec=PG.GetProfessionSkills(r.guid)
        local skill=rec and rec.skills[code]
        if PG.SECONDARY[code] or skill then
            r.skill=skill
            r.status=rec and rec.status or "unknown"
            r.hasData=rec~=nil
            rows[#rows+1]=r
        end
    end
    return rows
end
function PG.Lowest(code)
    local best
    for _,r in ipairs(PG.GetRows(code)) do
        if r.skill and (not best or r.skill.skill<best.skill.skill) then best=r end
    end
    return best
end
local function refresh() if PG.RefreshUI then PG.RefreshUI() end end
function PG.ScanMySkills()
    if not PG.db then return end
    local g=guid("player")
    if not g then return end
    local data=PG.ReadMySkills()
    PG.db.byGUID[g]={skills=data,updated=now()}
    sessionSeen[g]=true
    refresh()
    return data
end
local function transport()
    if not call(IsInGroup) or call(IsInRaid) then return nil end
    if type(LE_PARTY_CATEGORY_INSTANCE)=="number" and call(IsInGroup,LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return "PARTY"
end
local function send(message)
    local channel=transport()
    if not channel or not planned(guid("player")) or #message>250 then return false end
    local fn=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if type(fn)~="function" then return false end
    local ok,res=pcall(fn,PG.PREFIX,message,channel)
    return ok and res~=false
end
local lastSent
function PG.Broadcast(force)
    if not PG.db then return end
    local g=guid("player")
    local rec=g and PG.db.byGUID[g]
    if not rec or not planned(g) then return end
    local parts={}
    for _,code in ipairs(PG.ORDER) do
        local s=rec.skills[code]
        if s then parts[#parts+1]=code..":"..s.skill..":"..s.cap end
    end
    local msg="S|"..table.concat(parts,",")
    if force or lastSent~=msg then
        if send(msg) then lastSent=msg end
    end
end
function PG.RequestSync()
    PG.ScanMySkills()
    PG.Broadcast(true)
    send("R|")
end
local function senderGuid(sender)
    -- Resolve via the existing Team Management identity resolver, never the first name.
    local tm=HB and HB.TeamManagement
    local member=tm and tm.ResolvePartyMember and tm.ResolvePartyMember(sender)
    if type(member)~="table" or not member.guid then return nil end
    local g=member.guid
    if g==guid("player") or not unitFor(g) or not planned(g) then return nil end
    return g
end
local function accept(g,msg)
    local payload=msg:sub(3)
    local skills={}
    if payload~="" then
        for part in (payload..","):gmatch("(.-),") do
            local code,s,c=part:match("^([A-Z]+):(%d+):(%d+)$")
            s,c=tonumber(s),tonumber(c)
            if not code or not PG.PROFESSIONS[code] or not s or not c or s<0 or c<0 or s>10000 or c>10000 or skills[code] then return false end
            skills[code]={skill=s,cap=c}
        end
    end
    PG.db.byGUID[g]={skills=skills,updated=now()}
    sessionSeen[g]=true
    refresh()
    return true
end
local pending=false
local function queueScan()
    if pending then return end
    if C_Timer and C_Timer.After then
        pending=true
        C_Timer.After(0,function()
            pending=false
            PG.ScanMySkills()
            PG.Broadcast(false)
        end)
    else
        PG.ScanMySkills()
        PG.Broadcast(false)
    end
end
local function teamChanged()
    lastSent=nil
    PG.RequestSync()
end
local events=CreateFrame("Frame")
PG.events=events
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","CHAT_MSG_ADDON","SKILL_LINES_CHANGED","CHAT_MSG_SKILL","TRADE_SKILL_SHOW","TRADE_SKILL_UPDATE","TRADE_SKILL_CLOSE"}) do
    pcall(events.RegisterEvent,events,event)
end
events:SetScript("OnEvent",function(_,event,...)
    if event=="PLAYER_LOGIN" then
        HaploBoxProfessionDB=HaploBoxProfessionDB or {}
        PG.db=HaploBoxProfessionDB
        PG.db.byGUID=type(PG.db.byGUID)=="table" and PG.db.byGUID or {}
        PG.db.selected=PG.PROFESSIONS[PG.db.selected] and PG.db.selected or "FISH"
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            call(C_ChatInfo.RegisterAddonMessagePrefix,PG.PREFIX)
        else call(RegisterAddonMessagePrefix,PG.PREFIX) end
        local reg=HB and HB.CharacterRegistry
        if reg then reg.GetProfessionSkills=PG.GetProfessionSkills end
        local t=planner()
        if t and hooksecurefunc then
            for _,key in ipairs({"Select","Save","Delete"}) do
                if type(t[key])=="function" then hooksecurefunc(t,key,teamChanged) end
            end
        end
        PG.ScanMySkills()
        if PG.CreateUI then PG.CreateUI() end
    elseif not PG.db then return
    elseif event=="CHAT_MSG_ADDON" then
        local prefix,msg,channel,sender=...
        if prefix~=PG.PREFIX or type(msg)~="string" or #msg>250 or (channel~="PARTY" and channel~="INSTANCE_CHAT") then return end
        if not planned(guid("player")) then return end
        local g=senderGuid(sender)
        if not g then return end
        if msg=="R|" then PG.Broadcast(true)
        elseif msg:sub(1,2)=="S|" then accept(g,msg) end
    elseif event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_ENTERING_WORLD" then
        -- Old sessions are explicitly stale when the party composition changes.
        for g in pairs(sessionSeen) do if not unitFor(g) then sessionSeen[g]=nil end end
        teamChanged()
    else queueScan() end
end)
