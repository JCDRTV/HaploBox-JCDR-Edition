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
function E.ready(s)
    if not s.leader or not s.members[s.leader] or not s.members[s.leader].online or not s.route[s.index] then return false end
    local count=0
    for id,m in pairs(s.members) do
        local required=E.required(s,id)
        if required==nil then return false end
        if required then
            count=count+1
            if not m.online or not s.progress[id] or not s.progress[id].done then return false end
        end
    end
    return count>0
end
function E.advance(s,actor)
    if actor~=s.leader or not E.ready(s) then return false end
    s.index=s.index+1
    s.epoch=s.epoch+1
    s.progress={}
    return true
end
return E
