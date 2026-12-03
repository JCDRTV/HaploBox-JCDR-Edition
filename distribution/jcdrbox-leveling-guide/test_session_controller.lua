local path=arg[1]
local M={}
for _,n in ipairs({"StepEngine","SyncProtocol","WireCodec","Transport","Recovery","SessionController"}) do M[n]=dofile(path.."/"..n..".lua") end
local S=M.SessionController
local route={{id="one"},{id="two"}}
local expected,roster,clients,db,queue={},{},{},{},{}
for i=1,5 do local id="g"..i;expected[id]=true;roster[id]={class="MAGE",online=true};db[id]={} end
local function client(id)
    return S.new(M,{db=db[id],route=route,server="server",team="A",revision="v1",localID=id,
        expected=expected,resolve=function(x) if expected[x] then return x end end,
        send=function(wire) queue[#queue+1]={id,wire};return true end})
end
local function flush()
    local i=0
    while #queue>0 do
        i=i+1;assert(i<100,"message loop")
        local p=table.remove(queue,1)
        for id,c in pairs(clients) do if id~=p[1] then S.receive(c,p[1],p[2]) end end
    end
end
for id in pairs(expected) do clients[id]=client(id);assert(S.begin(clients[id],"g1","term1",roster,true)) end
assert(not S.report(clients.g1,true))
flush()
for _,c in pairs(clients) do assert(c.state=="ACTIVE" and c.transport.p.index==1) end
for i=1,4 do assert(S.report(clients["g"..i],true)) end
flush()
assert(clients.g1.transport.p.index==1)
assert(S.report(clients.g5,true));flush()
for id,c in pairs(clients) do
    assert(c.transport.p.index==2)
    assert(M.Recovery.read(db[id],route,"server","A","v1",id)==2)
end
-- All clients reloaded: persisted index restores under fresh term/new leader.
for id in pairs(expected) do clients[id]=client(id);assert(S.begin(clients[id],"g2","term2",roster,false)) end
flush()
for _,c in pairs(clients) do assert(c.state=="ACTIVE" and c.transport.p.index==2) end
assert(not S.begin(clients.g2,"g2","term2",roster,false))
for id,c in pairs(clients) do assert(S.report(c,true)) end
flush()
for _,c in pairs(clients) do assert(c.state=="COMPLETE" and c.transport.p.index==3) end
-- Missing checkpoint or absent roster member must not invent progress.
local old=db.g5;db.g5={}
local missing=client("g5")
assert(not S.begin(missing,"g2","term3",roster,false) and missing.state=="BLOCKED")
db.g5=old
local incomplete={g1=roster.g1,g2=roster.g2}
assert(not S.begin(client("g1"),"g1","term3",incomplete,false))
-- Codec roundtrip and scope bounds.
local x={kind="CLAIM",schema=1,team="A",revision="v1",term="t",server="s",index=3,step=false}
local wire=assert(M.WireCodec.encode(x));local y=assert(M.WireCodec.decode(wire))
assert(y.kind=="CLAIM" and y.step==false and y.index==3)
assert(not M.WireCodec.decode(wire.."|extra"))
print("LG five-client controller and reload model PASS")
