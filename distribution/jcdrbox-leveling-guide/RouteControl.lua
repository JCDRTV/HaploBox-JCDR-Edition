-- Authenticated leader-only route selection. Followers adopt only a reply
-- matching a fresh challenge; announcements do not change saved selection.
local C={}
local function token(v,n)
    return type(v)=="string" and #v>0 and #v<=n and v:match("^[%w_.:%-]+$")~=nil
end
local function rev(v) return v=="~" or token(v,40) end
function C.decode(wire)
    if type(wire)~="string" or #wire>240 or wire:sub(1,4)~="LG1|" then return nil end
    local f={}
    for v in (wire.."|"):gmatch("(.-)|") do f[#f+1]=v;if #f>7 then return nil end end
    if not token(f[3],48) then return nil end
    if f[2]=="A" and #f==4 and rev(f[4]) then return {kind="A",team=f[3],revision=f[4]} end
    if f[2]=="D" and #f==4 and token(f[4],40) then return {kind="D",team=f[3],nonce=f[4]} end
    if f[2]=="V" and #f==7 and token(f[4],40) and token(f[5],48)
        and rev(f[6]) and (f[7]=="0" or f[7]=="1") and not(f[6]=="~" and f[7]=="1") then
        return {kind="V",team=f[3],nonce=f[4],target=f[5],revision=f[6],newRoute=f[7]=="1"}
    end
end
local function send(c,kind,...)
    local f={"LG1",kind,c.cfg.team,...}
    local wire=table.concat(f,"|")
    return C.decode(wire)~=nil and c.cfg.send(wire)==true
end
function C.new(cfg)
    assert(token(cfg.team,48) and token(cfg.localID,48) and token(cfg.leader,48))
    return {cfg=cfg,issued={}}
end
function C.request(c)
    local f=c.cfg
    if f.localID==f.leader then return false end
    if not c.pending then
        local n=f.nonce()
        if not token(n,40) or c.issued[n] then return false end
        c.issued[n]=true;c.pending=n
        if f.pause then f.pause() end
    end
    return send(c,"D",c.pending)
end
function C.announce(c)
    local f=c.cfg
    if f.localID~=f.leader then return false end
    local r=f.selected()
    return send(c,"A",r or "~")
end
function C.receive(c,sender,wire)
    local f=c.cfg
    local id=f.resolve(sender)
    local m=C.decode(wire)
    if not id or not f.expected[id] or id==f.localID or not m or m.team~=f.team then return false end
    if f.localID==f.leader then
        if m.kind~="D" then return false end
        local r,new=f.selected()
        return send(c,"V",m.nonce,id,r or "~",(r and new==true) and "1" or "0")
    end
    if id~=f.leader then return false end
    if m.kind=="A" then
        if not c.pending and f.needs and not f.needs(m.revision) then return true end
        return C.request(c)
    end
    if m.kind~="V" or m.target~=f.localID or not c.pending or m.nonce~=c.pending then return false end
    c.pending=nil
    local r=m.revision~="~" and m.revision or nil
    return f.adopt(r,m.newRoute)==true
end
return C
