-- LG-01 event-driven transport boundary, independently testable.
local T={}
function T.new(P,C,state,send,resolve,changed)
    assert(type(send)=="function" and type(resolve)=="function")
    return {P=P,C=C,p=state,send=send,resolve=resolve,changed=changed,
        lastReport=nil,pending=nil}
end
local function publish(t,msg)
    if not msg then return true end
    local wire=t.C.encode(msg)
    if not wire then return false end
    if t.send(wire)~=true then t.pending=msg;return false end
    t.pending=nil
    return true
end
local function key(s)
    if not s then return nil end
    return s.term..":"..tostring(s.epoch)..":"..tostring(s.index)
end
local function notify(t,before)
    local after=key(t.p.snapshot)
    if after~=before then
        t.lastReport=nil
        if t.changed then t.changed(t.p.index,t.p.snapshot) end
    end
end
function T.bind(t,leader,term,members)
    local before=key(t.p.snapshot)
    local ok,snap=t.P.bind(t.p,leader,term,members)
    if not ok then return false end
    if key(t.p.snapshot)~=before then
        t.pending=nil
        publish(t,snap)
    end
    notify(t,before)
    return true
end
-- Explicit event-driven recovery request; only leader can resend a snapshot.
function T.resync(t)
    local snap=t.P.snapshot(t.p)
    if not snap then return false end
    return publish(t,snap)
end
function T.report(t,done)
    if type(done)~="boolean" then return false end
    local p=t.p
    local before=key(p.snapshot)
    if not before or not p.snapshot.step then return false end
    local previous=t.lastReport
    if previous and previous.key==before and previous.done==done then return true end
    local msg=t.P.makeReport(p,done)
    if not msg then return false end
    if p.localID==p.leader then
        local ok,snap=t.P.receive(p,p.localID,msg)
        if not ok then return false end
        publish(t,snap)
        notify(t,before)
    else
        local wire=t.C.encode(msg)
        if not wire or t.send(wire)~=true then return false end
    end
    if key(p.snapshot)==before then t.lastReport={key=before,done=done} end
    return true
end
function T.receive(t,sender,wire)
    local id=t.resolve(sender)
    if not id or id==t.p.localID then return false end
    local msg=t.C.decode(wire)
    if not msg then return false end
    local before=key(t.p.snapshot)
    local ok,snap
    if msg.kind=="STEP" then
        ok=t.P.accept(t.p,id,msg)
    elseif msg.kind=="REPORT" then
        ok,snap=t.P.receive(t.p,id,msg)
    end
    if not ok then return false end
    publish(t,snap)
    notify(t,before)
    return true
end
return T
