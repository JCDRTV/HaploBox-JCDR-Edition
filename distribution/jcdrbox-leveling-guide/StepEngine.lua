-- Original LG-01 pure state model; no game API, timers or third-party data.
local E = {}
function E.new(route)
    assert(type(route)=="table" and #route>0)
    local seen={}
    for _,step in ipairs(route) do
        assert(type(step.id)=="string" and not seen[step.id])
        seen[step.id]=true
    end
    return {route=route,index=1,epoch=0,members={},progress={},leader=nil}
end
function E.roster(s,leader,members)
    assert(type(members)=="table")
    local nextMembers={}
    for id,m in pairs(members) do
        assert(type(id)=="string" and type(m)=="table")
        nextMembers[id]={class=m.class,online=m.online==true}
    end
    if leader and not nextMembers[leader] then return false end
    -- Duplicate roster events must not discard fresh objective reports.
    local changed=s.leader~=leader
    for id,m in pairs(nextMembers) do
        local old=s.members[id]
        if not old or old.class~=m.class or old.online~=m.online then changed=true end
    end
    for id in pairs(s.members) do
        if not nextMembers[id] then changed=true end
    end
    if not changed then return true end
    s.members=nextMembers
    s.leader=leader
    s.epoch=s.epoch+1
    s.progress={}
    return true
end
function E.required(s,id)
    local member=s.members[id]
    local step=s.route[s.index]
    if not member or not step then return nil end
    if not step.class then return true end
    if type(member.class)~="string" then return nil end
    return member.class==step.class
end
function E.report(s,sender,epoch,stepID,sequence,done)
    local member=s.members[sender]
    local step=s.route[s.index]
    if not member or not member.online or not step or epoch~=s.epoch or stepID~=step.id then return false end
    if type(sequence)~="number" or sequence<1 or sequence%1~=0 or type(done)~="boolean" then return false end
    local old=s.progress[sender]
    if old and sequence<=old.sequence then return false end
    s.progress[sender]={sequence=sequence,done=done}
    return true
end
function E.status(s)
    if not s.route[s.index] then return "COMPLETE" end
    if not s.leader or not s.members[s.leader] or not s.members[s.leader].online then return "WAITING" end
    local count=0
    for id,m in pairs(s.members) do
        local required=E.required(s,id)
        if required==nil then return "WAITING" end
        if required then
            count=count+1
            if not m.online or not s.progress[id] or not s.progress[id].done then return "WAITING" end
        end
    end
    if count==0 then return "NOT_APPLICABLE" end
    return "READY"
end
function E.ready(s)
    return E.status(s)=="READY"
end
function E.advance(s,actor)
    local status=E.status(s)
    if actor~=s.leader or (status~="READY" and status~="NOT_APPLICABLE") then return false end
    s.index=s.index+1
    s.epoch=s.epoch+1
    s.progress={}
    return true
end
-- Event boundary: actor is the local client identity supplied by the adapter.
-- Return ordered transitions for the adapter to synchronize, never send here.
local function autoAdvance(s,actor)
    local transitions={}
    if actor~=s.leader then return transitions end
    while E.status(s)=="READY" or E.status(s)=="NOT_APPLICABLE" do
        local from=s.route[s.index].id
        local reason=E.status(s)
        if not E.advance(s,actor) then break end
        local nextStep=s.route[s.index]
        transitions[#transitions+1]={from=from,to=nextStep and nextStep.id or nil,
            index=s.index,epoch=s.epoch,reason=reason}
        -- Newly active objectives must be independently evaluated; only
        -- explicitly inapplicable class steps can be skipped in this event.
    end
    return transitions
end
function E.onRoster(s,actor,leader,members)
    if not E.roster(s,leader,members) then return false,{} end
    return true,autoAdvance(s,actor)
end
function E.onReport(s,actor,sender,epoch,stepID,sequence,done)
    if not E.report(s,sender,epoch,stepID,sequence,done) then return false,{} end
    return true,autoAdvance(s,actor)
end
return E
