-- Original LG recovery model: persisted checkpoints are hints, not authority.
-- The caller supplies verified server/team/route and authenticated peer GUIDs.
local R={}
local function str(x) return type(x)=="string" and #x>0 and #x<=128 end
local function index(route,n)
    return type(n)=="number" and n%1==0 and n>=1 and n<=#route+1
end
local function step(route,n)
    return route[n] and route[n].id or false
end
local function scope(x,server,team,revision)
    return type(x)=="table" and x.schema==1 and x.server==server
        and x.team==team and x.revision==revision
end
function R.key(server,team,revision)
    assert(str(server) and str(team) and str(revision))
    return #server..":"..server..#team..":"..team..#revision..":"..revision
end
function R.read(db,route,server,team,revision,localID)
    if type(db)~="table" or not str(localID) then return nil end
    local x=db[R.key(server,team,revision)]
    if not scope(x,server,team,revision) or x.owner~=localID
        or not index(route,x.index) or x.step~=step(route,x.index) then return nil end
    return x.index
end
-- Save only a snapshot already accepted by the protocol. No epoch or report
-- is restored: every connection must establish a new authority term.
function R.save(db,p,server)
    if type(db)~="table" or type(p)~="table" or not str(server)
        or not str(p.team) or not str(p.routeKey) or not str(p.localID) then return false end
    local s=p.snapshot
    if type(s)~="table" or not p.term or s.term~=p.term or s.team~=p.team
        or s.route~=p.routeKey or s.index~=p.index or not index(p.route,s.index)
        or (s.step or false)~=step(p.route,s.index) then return false end
    local old=R.read(db,p.route,server,p.team,p.routeKey,p.localID)
    if old and old>s.index then return false end
    db[R.key(server,p.team,p.routeKey)]={schema=1,server=server,team=p.team,
        revision=p.routeKey,owner=p.localID,index=s.index,step=step(p.route,s.index)}
    return true
end
-- Expected roster is the trusted configured team, NOT just online party units.
-- Unknown or conflicting claims block recovery; never choose the highest index.
function R.begin(route,server,team,revision,term,leader,expected)
    assert(str(term) and str(leader) and type(expected)=="table")
    R.key(server,team,revision)
    local members={}
    for id in pairs(expected) do assert(str(id));members[id]=true end
    assert(members[leader])
    return {route=route,server=server,team=team,revision=revision,
        term=term,leader=leader,members=members,claims={},conflict=false}
end
function R.claim(r,sender,msg)
    if not r.members[sender] or not scope(msg,r.server,r.team,r.revision)
        or msg.term~=r.term or not index(r.route,msg.index)
        or msg.step~=step(r.route,msg.index) then return false end
    local old=r.claims[sender]
    if old and old~=msg.index then r.conflict=true;return false end
    r.claims[sender]=msg.index
    return true
end
function R.evidence(r,sender,n)
    if not r.members[sender] or not index(r.route,n) then return nil end
    return {schema=1,server=r.server,team=r.team,revision=r.revision,
        term=r.term,index=n,step=step(r.route,n)}
end
function R.confirm(r,actor)
    if actor~=r.leader or r.conflict then return nil,"BLOCKED" end
    local agreed
    for id in pairs(r.members) do
        local n=r.claims[id]
        if not n then return nil,"WAITING" end
        if agreed and agreed~=n then return nil,"CONFLICT" end
        agreed=n
    end
    return agreed,"CONFIRMED"
end
return R
