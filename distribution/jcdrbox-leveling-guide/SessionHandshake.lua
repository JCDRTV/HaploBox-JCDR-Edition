-- LG-01 session handshake, no timers. Authenticated sender and fresh nonce
-- generator are supplied by the actual game adapter; never trust wire names.
local H={}
local function token(v,n)
    return type(v)=="string" and #v>0 and #v<=n and v:match("^[%w_.:%-]+$")~=nil
end
local function encode(m)
    if not token(m.team,48) or not token(m.route,40) then return nil end
    local f={"LG1",m.kind,m.team,m.route}
    if m.kind=="Q" then
        if not token(m.nonce,40) then return nil end
        f[5]=m.nonce
    elseif m.kind=="O" then
        if not token(m.term,48) then return nil end
        f[5]=m.term
    elseif m.kind=="H" or m.kind=="W" then
        if not token(m.term,48) or not token(m.nonce,40) then return nil end
        f[5],f[6]=m.term,m.nonce
        if m.kind=="W" then
            if not token(m.target,48) then return nil end
            f[7]=m.target
        end
    else return nil end
    local wire=table.concat(f,"|")
    if #wire<=240 then return wire end
end
function H.decode(wire)
    if type(wire)~="string" or #wire>240 or wire:sub(1,4)~="LG1|" then return nil end
    local f={}
    for v in (wire.."|"):gmatch("(.-)|") do
        f[#f+1]=v
        if #f>7 then return nil end
    end
    local kind=f[2]
    local m={kind=kind,team=f[3],route=f[4]}
    if kind=="Q" and #f==5 then m.nonce=f[5]
    elseif kind=="O" and #f==5 then m.term=f[5]
    elseif kind=="H" and #f==6 then m.term,m.nonce=f[5],f[6]
    elseif kind=="W" and #f==7 then m.term,m.nonce,m.target=f[5],f[6],f[7]
    else return nil end
    if encode(m)~=wire then return nil end
    return m
end
function H.new(cfg)
    assert(token(cfg.team,48) and token(cfg.route,40) and token(cfg.localID,48))
    assert(type(cfg.expected)=="table" and cfg.expected[cfg.localID] and cfg.expected[cfg.leader])
    assert(type(cfg.nonce)=="function" and type(cfg.send)=="function" and type(cfg.resolve)=="function")
    return {cfg=cfg,seen={},issued={},joined={},status="IDLE"}
end
local function fresh(h,limit)
    local n=h.cfg.nonce()
    if not token(n,limit) or h.issued[n] then return nil end
    h.issued[n]=true
    return n
end
local function send(h,kind,fields)
    fields.kind,fields.team,fields.route=kind,h.cfg.team,h.cfg.route
    local wire=encode(fields)
    return wire~=nil and h.cfg.send(wire)==true
end
local function bind(h,term)
    h.term,h.status=term,"BOUND"
    h.seen[term]=true
    if h.cfg.bound then h.cfg.bound(term) end
end
function H.start(h)
    local c=h.cfg
    if c.localID==c.leader then
        local term=fresh(h,40)
        if not term or h.seen[term] then return false end
        h.joined={}
        -- Pause previous session before announcing replacement.
        if c.pause then c.pause() end
        bind(h,term)
        return send(h,"O",{term=term})
    end
    local n=fresh(h,40)
    if not n then return false end
    h.challenge,h.offer,h.status=n,nil,"WAITING"
    if c.pause then c.pause() end
    return send(h,"Q",{nonce=n})
end
function H.receive(h,sender,wire)
    local c=h.cfg
    local id=c.resolve(sender)
    if not id or not c.expected[id] or id==c.localID then return false end
    local m=H.decode(wire)
    if not m or m.team~=c.team or m.route~=c.route then return false end
    if c.localID==c.leader then
        if not h.term then return false end
        if m.kind=="Q" then return send(h,"O",{term=h.term}) end
        if m.kind~="H" or m.term~=h.term then return false end
        local prior=h.joined[id]
        if prior and prior~=m.nonce then
            -- A new client incarnation cannot re-use the old report sequence.
            -- Rotate once, never welcome two incarnations under the same term.
            return H.start(h)
        end
        h.joined[id]=m.nonce
        return send(h,"W",{term=h.term,nonce=m.nonce,target=id})
    end
    if id~=c.leader then return false end
    if m.kind=="O" then
        if h.seen[m.term] then return false end
        if h.offer==m.term and h.challenge then
            return send(h,"H",{term=m.term,nonce=h.challenge})
        end
        local n=fresh(h,40)
        if not n then return false end
        h.offer,h.challenge,h.status=m.term,n,"WAITING"
        if c.pause then c.pause() end
        return send(h,"H",{term=m.term,nonce=n})
    end
    if m.kind~="W" or m.target~=c.localID or h.status~="WAITING"
        or m.term~=h.offer or m.nonce~=h.challenge or h.seen[m.term] then return false end
    bind(h,m.term)
    return true
end
return H
