-- LG-01 event-driven session controller; injected transport, storage and identities.
-- The game adapter must establish a fresh shared term and complete trusted roster.
local S={}
function S.new(M,cfg)
    assert(type(cfg.db)=="table" and type(cfg.send)=="function" and type(cfg.resolve)=="function")
    assert(type(cfg.expected)=="table" and cfg.expected[cfg.localID])
    local expected={}
    for id in pairs(cfg.expected) do expected[id]=true end
    return {M=M,cfg=cfg,expected=expected,seen={},state="IDLE"}
end
local function roster(s,members,leader)
    if type(members)~="table" or not s.expected[leader] then return nil end
    local out={}
    for id in pairs(s.expected) do
        local m=members[id]
        if type(m)~="table" then return nil end
        out[id]={class=m.class,online=m.online==true}
    end
    for id in pairs(members) do if not s.expected[id] then return nil end end
    return out
end
local function checkpoint(s)
    local p=s.transport.p
    if not s.M.Recovery.save(s.cfg.db,p,s.cfg.server) then
        s.state="BLOCKED";return false
    end
    s.state=p.index>#p.route and "COMPLETE" or "ACTIVE"
    if s.cfg.changed then s.cfg.changed(s.state,p.index) end
    return true
end
local function finish(s)
    if s.state~="RECOVERING" or s.cfg.localID~=s.leader then return false end
    local n,why=s.M.Recovery.confirm(s.recovery,s.cfg.localID)
    if not n then
        if why=="CONFLICT" or why=="BLOCKED" then s.state="BLOCKED" end
        return false
    end
    s.transport.p.index=n
    return s.M.Transport.bind(s.transport,s.leader,s.term,s.members)
end
function S.begin(s,leader,term,members,newRoute)
    if type(term)~="string" or #term==0 or s.seen[term] then return false end
    local verified=roster(s,members,leader)
    if not verified or not verified[leader].online or not verified[s.cfg.localID].online then return false end
    local c,M=s.cfg,s.M
    local index=M.Recovery.read(c.db,c.route,c.server,c.team,c.revision,c.localID)
    -- New route must be explicitly selected; corrupted/missing old progress is not a new route.
    if not index and newRoute==true and c.db[M.Recovery.key(c.server,c.team,c.revision)]==nil then index=1 end
    s.seen[term]=true
    s.leader,s.term,s.members,s.state=leader,term,verified,"RECOVERING"
    s.recovery=M.Recovery.begin(c.route,c.server,c.team,c.revision,term,leader,s.expected)
    local p=M.SyncProtocol.new(M.StepEngine,c.route,c.team,c.revision,c.localID,index)
    s.transport=M.Transport.new(M.SyncProtocol,M.WireCodec,p,c.send,c.resolve,function() checkpoint(s) end)
    s.claim=index and M.Recovery.evidence(s.recovery,c.localID,index) or nil
    if s.claim then s.claim.kind="CLAIM" end
    if c.localID~=leader then
        if not M.Transport.bind(s.transport,leader,term,verified) then s.state="BLOCKED";return false end
    elseif s.claim then
        M.Recovery.claim(s.recovery,c.localID,s.claim)
    end
    if not s.claim then s.state="BLOCKED";return false end
    -- The adapter queues delivery. Explicit recovery events can re-send a claim
    -- if a receiver was not yet attached. No periodic retry.
    S.resync(s)
    return true
end
function S.resync(s)
    if s.state=="ACTIVE" or s.state=="COMPLETE" then
        if s.cfg.localID==s.leader then return s.M.Transport.resync(s.transport) end
        return false
    end
    if s.state~="RECOVERING" or not s.claim then return false end
    if s.cfg.localID==s.leader then finish(s);return s.state~="BLOCKED" end
    local wire=s.M.WireCodec.encode(s.claim)
    return wire~=nil and s.cfg.send(wire)==true
end
function S.receive(s,sender,wire)
    if not s.transport or s.state=="BLOCKED" or s.state=="IDLE" then return false end
    local id=s.cfg.resolve(sender)
    if not id or not s.expected[id] or id==s.cfg.localID then return false end
    local msg=s.M.WireCodec.decode(wire)
    if not msg then return false end
    if msg.kind=="CLAIM" then
        if s.cfg.localID~=s.leader or msg.term~=s.term then return false end
        if s.state=="RECOVERING" then
            local ok=s.M.Recovery.claim(s.recovery,id,msg)
            if s.recovery.conflict then s.state="BLOCKED";return false end
            if ok then finish(s) end
            return ok
        end
        -- A peer retry may request the current authoritative snapshot, not alter progress.
        local old=s.recovery.claims[id]
        if msg.server~=s.cfg.server or msg.team~=s.cfg.team or msg.revision~=s.cfg.revision
            or msg.index~=old then return false end
        return s.M.Transport.resync(s.transport)
    end
    if s.state=="RECOVERING" and (s.cfg.localID==s.leader or msg.kind~="STEP") then return false end
    return s.M.Transport.receive(s.transport,sender,wire)
end
function S.report(s,done)
    if s.state~="ACTIVE" then return false end
    return s.M.Transport.report(s.transport,done)
end
return S
