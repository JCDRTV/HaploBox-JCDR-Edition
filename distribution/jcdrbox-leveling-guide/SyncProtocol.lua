-- LG-01 transport-independent protocol model. No WoW API or network calls.
-- Adapter must supply canonical authenticated sender IDs and a fresh,
-- independently established authority term on every leader/session change.
local P={}
local function validString(x) return type(x)=="string" and #x>0 end
local function int(x,min,max)
    return type(x)=="number" and x%1==0 and x>=min and x<=max
end
local function stepID(p,index)
    local step=p.route[index]
    return step and step.id or nil
end
local function scope(p,msg)
    return type(msg)=="table" and msg.team==p.team and msg.route==p.routeKey
        and msg.term==p.term
end
function P.new(E,route,team,routeKey,localID,confirmedIndex)
    assert(validString(team) and validString(routeKey) and validString(localID))
    E.new(route) -- validate route before accepting it
    assert(confirmedIndex==nil or int(confirmedIndex,1,#route+1))
    return {E=E,route=route,team=team,routeKey=routeKey,localID=localID,
        index=confirmedIndex,leader=nil,term=nil,snapshot=nil,seq=0}
end
function P.snapshot(p)
    if p.localID~=p.leader or not p.engine then return nil end
    local e=p.engine
    return {kind="STEP",team=p.team,route=p.routeKey,term=p.term,
        epoch=e.epoch,index=e.index,step=stepID(p,e.index)}
end
function P.bind(p,leader,term,members)
    if not validString(leader) or not validString(term)
        or type(members)~="table" or not members[leader]
        or not members[p.localID] then return false end
    if p.term==term and p.leader~=leader then return false end
    if p.term~=term then
        p.leader,p.term,p.snapshot,p.seq,p.engine=leader,term,nil,0,nil
    end
    if p.localID~=leader then return true,nil end
    -- Do not guess the active step during handoff/reload.
    if not p.index then return false end
    if not p.engine then
        p.engine=p.E.new(p.route)
        p.engine.index=p.index
    end
    local ok,transitions=p.E.onRoster(p.engine,p.localID,leader,members)
    if not ok then return false end
    p.index=p.engine.index
    local snap=P.snapshot(p)
    if not p.snapshot or p.snapshot.epoch~=snap.epoch then p.seq=0 end
    p.snapshot=snap
    return true,snap,transitions
end
function P.accept(p,sender,msg)
    if p.localID==p.leader or sender~=p.leader or not scope(p,msg)
        or msg.kind~="STEP" or not int(msg.epoch,1,2147483647)
        or not int(msg.index,1,#p.route+1)
        or msg.step~=stepID(p,msg.index) then return false end
    if p.index and msg.index<p.index then return false end
    if p.snapshot then
        if msg.epoch<p.snapshot.epoch then return false end
        if msg.epoch==p.snapshot.epoch then
            return msg.index==p.snapshot.index
        end
    end
    p.index=msg.index
    -- Copy validated fields; caller must not be able to mutate accepted state.
    p.snapshot={kind="STEP",team=p.team,route=p.routeKey,term=p.term,
        epoch=msg.epoch,index=msg.index,step=msg.step}
    p.seq=0
    return true
end
function P.makeReport(p,done)
    local s=p.snapshot
    if not s or not s.step or type(done)~="boolean" then return nil end
    p.seq=p.seq+1
    return {kind="REPORT",team=p.team,route=p.routeKey,term=p.term,
        epoch=s.epoch,step=s.step,seq=p.seq,done=done}
end
function P.receive(p,sender,msg)
    if p.localID~=p.leader or not p.engine or not scope(p,msg)
        or msg.kind~="REPORT" then return false end
    local ok,transitions=p.E.onReport(p.engine,p.localID,sender,
        msg.epoch,msg.step,msg.seq,msg.done)
    if not ok then return false end
    p.index=p.engine.index
    if #transitions==0 then return true,nil,transitions end
    p.snapshot=P.snapshot(p)
    p.seq=0
    return true,P.snapshot(p),transitions
end
return P
