local path=arg[1]
local M={}
for _,n in ipairs({"StepEngine","SyncProtocol","WireCodec","Transport","Recovery","SessionController","TeamContext","SessionHandshake","RouteControl","LiveRuntime"}) do M[n]=dofile(path.."/"..n..".lua") end
local R=M.LiveRuntime
local route={{id="one"},{id="two"}}
local queue,clients,stores,online,ids={},{},{},{},{"g1","g2","g3","g4","g5"}
local leader="g1"
local team={id="alpha",slots={}}
for i,id in ipairs(ids) do team.slots[i]={guid=id};online[id]=true;stores[id]={keep=true} end
local function client(id)
    local function members()
        local a={}
        for _,g in ipairs(ids) do if online[g] then a[#a+1]={guid=g,unit=g,online=true,trusted=true} end end
        return a
    end
    local HB={db=stores[id],TeamPlanner={Active=function()return team end},
        CharacterManagement={GetCharacter=function()return {class="MAGE"} end},
        TeamManagement={GetActiveTeam=function()return {state="party",leader={guid=leader},members=members()} end,
            IsTrustedPartyMember=function(g)return online[g]==true end,
            ResolvePartyMember=function(g)if online[g] then return {guid=g,online=true,trusted=true} end end},
        SendTeamMessage=function(w)queue[#queue+1]={id,w}end}
    local api={guid=function()return id end,realm=function()return "Forever" end,
        class=function()return "Mage","MAGE" end,time=function()return 1000 end,
        inGroup=function()return true end,inRaid=function()return false end}
    local r=R.new(HB,M,api)
    assert(R.register(r,"route1",route))
    return r
end
local function flush()
    local n=0
    while #queue>0 do
        n=n+1;assert(n<1000,"message loop")
        local p=table.remove(queue,1)
        for id,c in pairs(clients) do if id~=p[1] and online[id] then R.receive(c,p[1],p[2]) end end
    end
end
local function all(state,index)
    for id,c in pairs(clients) do if online[id] then
        local s,i=R.current(c);assert(s==state and i==index,id..":"..tostring(s)..":"..tostring(i))
    end end
end
for _,id in ipairs(ids) do clients[id]=client(id) end
assert(not R.selectLeader(clients.g2,"route1",true))
assert(R.selectLeader(clients.g1,"route1",true))
flush();all("ACTIVE",1)
assert(not R.report(clients.g1,"wrong",true))
for i=1,4 do assert(R.report(clients[ids[i]],"one",true)) end
flush();all("ACTIVE",1)
assert(R.report(clients.g5,"one",true));flush();all("ACTIVE",2)
for _,id in ipairs(ids) do assert(stores[id].keep) end
-- Client reload restores persisted selection; fresh term requires fresh reports.
clients.g3=client("g3");assert(R.refresh(clients.g3));flush();all("ACTIVE",2)
-- New leader uses real roster, old authority is invalidated.
leader="g2"
for _,id in ipairs(ids) do assert(R.refresh(clients[id])) end
flush();all("ACTIVE",2)
-- Disconnected planned member blocks all completion, not just live roster.
online.g5=false
for _,id in ipairs(ids) do if online[id] then R.refresh(clients[id]) end end
flush()
assert(not R.report(clients.g2,"two",true))
online.g5=true
clients.g5=client("g5")
for _,id in ipairs(ids) do R.refresh(clients[id]) end
flush();all("ACTIVE",2)
for _,id in ipairs(ids) do assert(R.report(clients[id],"two",true)) end
flush();all("COMPLETE",3)
print("LG five-client runtime, reload, leader and disconnect PASS")
