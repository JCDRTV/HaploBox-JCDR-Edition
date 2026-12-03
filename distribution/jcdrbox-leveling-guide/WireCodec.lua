-- LG-01: bounded wire format for the existing team transport.
-- Authentication and trusted roster membership belong to the game adapter.
local C={}
local function token(s,limit)
    return type(s)=="string" and #s>0 and #s<=limit and s:match("^[%w_.:%-]+$")~=nil
end
local function int(n)
    return type(n)=="number" and n%1==0 and n>=1 and n<=2147483647
end
local function parseInt(s)
    if type(s)~="string" or #s>10 or not s:match("^[1-9]%d*$") then return nil end
    local n=tonumber(s)
    if int(n) then return n end
end
function C.encode(m)
    if type(m)=="table" and m.kind=="CLAIM" then
        if m.schema~=1 or not token(m.team,48) or not token(m.revision,40)
            or not token(m.term,48) or not token(m.server,48) or not int(m.index)
            or (m.step~=false and not token(m.step,48)) then return nil end
        local out=table.concat({"LG1","K",m.team,m.revision,m.term,m.server,tostring(m.index),m.step or "~"},"|")
        if #out<=240 then return out end
        return nil
    end
    if type(m)~="table" or not token(m.team,48) or not token(m.route,40)
        or not token(m.term,48) or not int(m.epoch) then return nil end
    local fields={"LG1",m.kind=="STEP" and "S" or "R",m.team,m.route,m.term,tostring(m.epoch)}
    if m.kind=="STEP" then
        if not int(m.index) or (m.step~=nil and not token(m.step,48)) then return nil end
        fields[7]=tostring(m.index)
        fields[8]=m.step or "~"
    elseif m.kind=="REPORT" then
        if not token(m.step,48) or not int(m.seq) or type(m.done)~="boolean" then return nil end
        fields[7]=m.step
        fields[8]=tostring(m.seq)
        fields[9]=m.done and "1" or "0"
    else return nil end
    local out=table.concat(fields,"|")
    if #out>240 then return nil end
    return out
end
function C.decode(s)
    if type(s)~="string" or #s>240 or s:sub(1,4)~="LG1|" then return nil end
    local f={}
    for part in (s.."|"):gmatch("(.-)|") do
        f[#f+1]=part
        if #f>9 then return nil end
    end
    if not token(f[3],48) or not token(f[4],40) or not token(f[5],48) then return nil end
    if f[2]=="K" and #f==8 then
        local n=parseInt(f[7])
        if not n or not token(f[6],48) or (f[8]~="~" and not token(f[8],48)) then return nil end
        local step=false
        if f[8]~="~" then step=f[8] end
        return {kind="CLAIM",schema=1,team=f[3],revision=f[4],term=f[5],server=f[6],index=n,step=step}
    end
    local epoch=parseInt(f[6])
    if not epoch then return nil end
    local m={team=f[3],route=f[4],term=f[5],epoch=epoch}
    if f[2]=="S" and #f==8 then
        m.kind="STEP"
        m.index=parseInt(f[7])
        if not m.index then return nil end
        if f[8]~="~" then
            if not token(f[8],48) then return nil end
            m.step=f[8]
        end
    elseif f[2]=="R" and #f==9 then
        if not token(f[7],48) or (f[9]~="0" and f[9]~="1") then return nil end
        m.kind="REPORT"
        m.step=f[7]
        m.seq=parseInt(f[8])
        if not m.seq then return nil end
        m.done=f[9]=="1"
    else return nil end
    return m
end
return C
