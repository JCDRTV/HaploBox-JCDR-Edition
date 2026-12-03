local E=dofile(arg[1])
local P=dofile(arg[2])
local route={{id="kill"},{id="mage",class="MAGE"},{id="turnin"}}
local ids={"a","b","c","d","e"}
local roster={}
local clients={}
for _,id in ipairs(ids) do
    roster[id]={class=id=="c" and "MAGE" or "WARRIOR",online=true}
    clients[id]=P.new(E,route,"team","route-v1",id,id=="a" and 1 or nil)
end
local leader=clients.a
local function broadcast(sender,snap)
    for _,id in ipairs(ids) do
        if id~=sender then assert(P.accept(clients[id],sender,snap)) end
    end
end
for _,id in ipairs(ids) do assert(P.bind(clients[id],"a","term-1",roster)) end
local first=P.snapshot(leader)
broadcast("a",first)
assert(not P.accept(clients.b,"c",first))
assert(not P.accept(clients.b,"a",{kind="STEP",team="wrong",route="route-v1",term="term-1",epoch=2,index=2,step="mage"}))
for i=1,4 do
    local id=ids[i]
    local ok,snap=P.receive(leader,id,P.makeReport(clients[id],true))
    assert(ok and not snap and leader.index==1)
end
local late=P.makeReport(clients.e,true)
local ok,snap,events=P.receive(leader,"e",late)
assert(ok and snap.index==2 and #events==1)
broadcast("a",snap)
assert(not P.accept(clients.b,"a",first))
assert(not P.receive(leader,"e",late))
for _,id in ipairs(ids) do assert(clients[id].index==2) end
-- Reconnection: roster keeps required offline member; old reports invalidated.
roster.c.online=false
ok,snap=P.bind(leader,"a","term-1",roster)
assert(ok and snap.index==2)
broadcast("a",snap)
assert(not P.receive(leader,"c",P.makeReport(clients.c,true)))
roster.c.online=true
ok,snap=P.bind(leader,"a","term-1",roster)
broadcast("a",snap)
-- Leader changes with a fresh term; old leader cannot authorize transitions.
for _,id in ipairs(ids) do assert(P.bind(clients[id],"b","term-2",roster)) end
leader=clients.b
assert(leader.index==2)
broadcast("b",P.snapshot(leader))
assert(not P.accept(clients.a,"a",snap))
assert(not P.accept(clients.a,"b",snap))
assert(not P.receive(clients.a,"c",P.makeReport(clients.c,true)))
ok,snap=P.receive(leader,"c",P.makeReport(clients.c,true))
assert(ok and snap.index==3)
broadcast("b",snap)
for _,id in ipairs(ids) do assert(clients[id].index==3) end
-- No confirmed step means no leader authority to progress.
local unknown=P.new(E,route,"team","route-v1","a",nil)
assert(not P.bind(unknown,"a","new-term",roster))
assert(not P.snapshot(unknown))
print("LG-01 five-client protocol model PASS")
