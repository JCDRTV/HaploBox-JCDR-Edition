-- LG-01 runtime: actual team context + saved selection + handshake + controller.
-- No polling, game actions, hardcoded routes or addon prefixes.
local R={}
local function token(v,n)
    return type(v)=="string" and #v>0 and #v<=n and v:match("^[%w_.:%-]+$")~=nil
end
local function part(v) return tostring(#v)..":"..v end
local function signature(ctx)
    local ids={}
    for id in pairs(ctx.expected) do ids[#ids+1]=id end
    table.sort(ids)
    local s=part(ctx.exactScope)..part(ctx.leader)..part(ctx.localID)
    for _,id in ipairs(ids) do
        local m=ctx.members[id]
        s=s..part(id)..part(m.class or "")..(m.online and "1" or "0")
    end
    return s
end
local function clear(r)
    r.handshake,r.session,r.sig,r.ctx,r.owner,r.revision=nil,nil,nil,nil,nil,nil
end
local function nonce(r,ctx,db)
    -- Durable local counter across reloads plus game time; GUID-scoped.
    local n=db.nonce
    if n==nil then n=0 end
    if type(n)~="number" or n%1~=0 or n<0 or n>=2147483646 then return nil end
    local stamp=r.api.time()
    if type(stamp)~="number" or stamp%1~=0 or stamp<0 then return nil end
    n=n+1;db.nonce=n
    local h=1
    for i=1,#ctx.localID do h=(h*131+ctx.localID:byte(i))%2147483647 end
    return string.format("%08x-%x-%x",h,stamp,n)
end
function R.new(HB,M,api,changed)
    assert(type(HB)=="table" and type(M)=="table" and type(api)=="table")
    assert(type(api.time)=="function" and type(api.inGroup)=="function" and type(api.inRaid)=="function")
    return {HB=HB,M=M,api=api,routes={},changed=changed,reason="IDLE"}
end
function R.register(r,revision,route)
    if not token(revision,40) or r.routes[revision] or type(route)~="table" then return false end
    local ok=pcall(r.M.StepEngine.new,route)
    if not ok then return false end
    local copy={}
    for i,step in ipairs(route) do
        if not token(step.id,48) then return false end
        local row={}
        for k,v in pairs(step) do
            -- Route records use scalar fields at this boundary; no external mutable tables.
            if type(v)~="string" and type(v)~="number" and type(v)~="boolean" then return false end
            row[k]=v
        end
        copy[i]=row
    end
    r.routes[revision]=copy
    return true
end
local function send(r,wire)
    if not r.api.inGroup() or r.api.inRaid() or type(r.HB.SendTeamMessage)~="function" then return false end
    return pcall(r.HB.SendTeamMessage,wire)
end
local function notify(r,state,index)
    if r.changed then pcall(r.changed,state,index) end
end
local function setup(r,ctx,owner,revision,sig)
    clear(r)
    r.ctx,r.owner,r.revision,r.sig=ctx,owner,revision,sig
    local M=r.M
    local resolve=function(sender) return M.TeamContext.resolve(r.HB,ctx,sender) end
    local out=function(wire) return send(r,wire) end
    local function pause()
        r.session=nil;r.reason="SYNCHRONIZING";notify(r,r.reason,nil)
    end
    local function bound(term)
        local s=M.SessionController.new(M,{db=owner,route=r.routes[revision],server=ctx.server,
            team=ctx.team,revision=revision,localID=ctx.localID,expected=ctx.expected,
            resolve=resolve,send=out,changed=function(state,index)
                if state=="ACTIVE" or state=="COMPLETE" then owner.newRoute=nil end
                notify(r,state,index)
            end})
        r.session=s
        if not M.SessionController.begin(s,ctx.leader,term,ctx.members,owner.newRoute==true) then
            r.reason="RECOVERY_BLOCKED";notify(r,r.reason,nil)
        end
    end
    local ok,h=pcall(M.SessionHandshake.new,{team=ctx.team,route=revision,localID=ctx.localID,
        leader=ctx.leader,expected=ctx.expected,resolve=resolve,send=out,
        nonce=function()return nonce(r,ctx,owner) end,pause=pause,bound=bound})
    if not ok then clear(r);r.reason="IDENTITY_INVALID";return false end
    r.handshake=h;r.reason="SYNCHRONIZING"
    return M.SessionHandshake.start(h)
end
local function controlKey(ctx)
    return part(ctx.exactScope)..part(ctx.leader)..part(ctx.localID)
end
function R.refresh(r)
    if not next(r.routes) then clear(r);r.reason="NO_ROUTE";return false end
    local ctx,why=r.M.TeamContext.capture(r.HB,r.api)
    if not ctx then clear(r);r.reason=why;return false end
    if r.selectionPending==controlKey(ctx) then clear(r);r.reason="ROUTE_SYNC";return false end
    if r.selectionPending then r.selectionPending=nil end
    local owner=r.M.TeamContext.storage(r.HB,ctx)
    if not owner then clear(r);r.reason="STORAGE_BLOCKED";return false end
    local revision=owner.selected
    if not r.routes[revision] then clear(r);r.reason="NO_ROUTE";return false end
    local sig=signature(ctx)
    if r.sig==sig and r.revision==revision and r.handshake then return true end
    return setup(r,ctx,owner,revision,sig)
end
function R.select(r,revision,newRoute)
    if not r.routes[revision] then return false end
    local ctx=r.M.TeamContext.capture(r.HB,r.api)
    if not ctx then return false end
    local owner=r.M.TeamContext.storage(r.HB,ctx)
    if not owner then return false end
    local key=r.M.Recovery.key(ctx.server,ctx.team,revision)
    if not r.M.Recovery.read(owner,r.routes[revision],ctx.server,ctx.team,revision,ctx.localID)
        and (newRoute~=true or owner[key]~=nil) then return false end
    if owner.selected==revision and r.revision==revision and r.handshake then return R.refresh(r) end
    owner.selected=revision;owner.newRoute=newRoute==true and owner[key]==nil or nil
    clear(r)
    return R.refresh(r)
end
local function controlFor(r)
    if not next(r.routes) then return nil end
    local ctx=r.M.TeamContext.capture(r.HB,r.api)
    if not ctx then return nil end
    local owner=r.M.TeamContext.storage(r.HB,ctx)
    if not owner then return nil end
    local key=controlKey(ctx)
    if r.control and r.controlKey==key then return r.control end
    r.selectionPending=nil
    local M=r.M
    local ok,c=pcall(M.RouteControl.new,{team=ctx.team,localID=ctx.localID,leader=ctx.leader,
        expected=ctx.expected,resolve=function(sender)return M.TeamContext.resolve(r.HB,ctx,sender)end,
        send=function(wire)return send(r,wire)end,nonce=function()return nonce(r,ctx,owner)end,
        selected=function()if r.routes[owner.selected] then return owner.selected,owner.newRoute end end,
        needs=function(revision)return revision~=(owner.selected or "~") or not r.handshake end,
        pause=function()clear(r);r.selectionPending=key;r.reason="ROUTE_SYNC";notify(r,r.reason,nil)end,
        adopt=function(revision,newRoute)
            r.selectionPending=nil
            if not revision then owner.selected=nil;owner.newRoute=nil;clear(r);r.reason="NO_ROUTE";notify(r,r.reason,nil);return true end
            if R.select(r,revision,newRoute) then return true end
            clear(r);r.selectionPending=key;r.reason="ROUTE_BLOCKED";notify(r,r.reason,nil);return false
        end})
    if not ok then return nil end
    r.control,r.controlKey=c,key
    return c
end
function R.selectLeader(r,revision,newRoute)
    local c=controlFor(r)
    if not c or c.cfg.localID~=c.cfg.leader then return false end
    if not R.select(r,revision,newRoute) then return false end
    return r.M.RouteControl.announce(c)
end
function R.discover(r)
    local c=controlFor(r)
    if not c then return false end
    if c.cfg.localID==c.cfg.leader then return r.M.RouteControl.announce(c) end
    return r.M.RouteControl.request(c)
end
function R.receive(r,sender,wire)
    if r.M.RouteControl.decode(wire) then
        local c=controlFor(r)
        return c~=nil and r.M.RouteControl.receive(c,sender,wire)
    end
    if not R.refresh(r) or not r.handshake then return false end
    if r.M.SessionHandshake.decode(wire) then return r.M.SessionHandshake.receive(r.handshake,sender,wire) end
    if not r.session then return false end
    return r.M.SessionController.receive(r.session,sender,wire)
end
function R.current(r)
    local s=r.session
    local snap=s and s.transport and s.transport.p.snapshot
    return s and s.state or r.reason,snap and snap.index,snap and snap.step
end
function R.report(r,stepID,done)
    if not R.refresh(r) then return false end
    local state,_,step=R.current(r)
    if state~="ACTIVE" or type(stepID)~="string" or step~=stepID then return false end
    return r.M.SessionController.report(r.session,done)
end
function R.resync(r)
    if not R.refresh(r) then return false end
    if r.session then
        local state=r.session.state
        if state=="RECOVERING" or (r.ctx.localID==r.ctx.leader and (state=="ACTIVE" or state=="COMPLETE")) then
            return r.M.SessionController.resync(r.session)
        end
        if state=="BLOCKED" then return false end
    end
    -- Explicit recovery only; follower starts a fresh challenge, no timer.
    return r.M.SessionHandshake.start(r.handshake)
end
function R.summary(r)
    local p=r.session and r.session.transport and r.session.transport.p
    local e=p and p.engine
    if not e or not e.route[e.index] then return nil end
    local done,total,offline,unknown=0,0,0,0
    for id,m in pairs(e.members) do
        local required=r.M.StepEngine.required(e,id)
        if required~=false then
            total=total+1
            if required==nil then unknown=unknown+1
            elseif not m.online then offline=offline+1
            elseif e.progress[id] and e.progress[id].done then done=done+1 end
        end
    end
    return done,total,offline,unknown
end
function R.attach(HB,M,api)
    if HB.LevelingGuide or HB.LevelingGuideReceive then return false end
    local r=R.new(HB,M,api,function(state,index)
        local cb=HB.LevelingGuide and HB.LevelingGuide.OnChanged
        if type(cb)=="function" then cb(state,index) end
    end)
    local function display()
        local cb=HB.LevelingGuide and HB.LevelingGuide.OnDisplayChanged
        if type(cb)=="function" then pcall(cb) end
    end
    local function action(fn,...)
        local ok=fn(r,...)
        display()
        return ok
    end
    HB.LevelingGuide={
        RegisterRoute=function(revision,route)return R.register(r,revision,route)end,
        SelectRoute=function(revision,newRoute)return action(R.selectLeader,revision,newRoute)end,
        Discover=function()return action(R.discover)end,
        IsLeader=function()local c=M.TeamContext.capture(HB,api);return c~=nil and c.localID==c.leader end,
        Summary=function()return R.summary(r)end,
        Current=function()return R.current(r)end,
        CurrentStep=function()
            local state,index=R.current(r)
            if state~="ACTIVE" or not index or not r.revision then return nil end
            local step=r.routes[r.revision][index]
            local copy={};for k,v in pairs(step) do copy[k]=v end
            return copy
        end,
        Report=function(stepID,done)return action(R.report,stepID,done)end,
        Resync=function()return action(R.resync)end,
        Refresh=function()return action(R.refresh)end}
    HB.LevelingGuideReceive=function(sender,wire)return action(R.receive,sender,wire)end
    return true
end
return R
