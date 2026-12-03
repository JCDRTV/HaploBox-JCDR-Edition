-- LG-04 read-only native quest/objective evaluation. Unknown is never done.
local Q={}
local function safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a=pcall(fn,...)
    if ok then return safe(a) end
end
local function bool(v) if type(v)=="boolean" then return v end end
local function positive(v) return type(v)=="number" and v%1==0 and v>0 end
function Q.evaluate(step,api)
    if type(step)~="table" then return nil end
    if step.kind=="LEVEL" then
        local n=call(api.level,"player")
        if positive(n) and positive(step.level) then return n>=step.level end
        return nil
    end
    if step.kind~="ACCEPT" and step.kind~="OBJECTIVE" and step.kind~="TURNIN" then return nil end
    local id=step.questID
    if not positive(id) then return nil end
    local completed=bool(call(api.completed,id))
    if completed==true then return true end
    if step.kind=="TURNIN" then return completed end
    local active=bool(call(api.active,id))
    if active==nil then
        local idx=call(api.logIndex,id)
        if type(idx)=="number" and idx%1==0 and idx>=0 then active=idx>0 end
    end
    if step.kind=="ACCEPT" then
        if active==true then return true end
        if active==false and completed==false then return false end
        return nil
    end
    if active==false then
        if completed==false then return false end
        return nil
    end
    if active~=true then return nil end
    local ready=bool(call(api.ready,id))
    if ready==true then return true end
    -- ReadyForTurnIn is authoritative when available; a set of finished
    -- objectives alone may not include a scripted completion requirement.
    if ready==false then return false end
    return nil
end
return Q
