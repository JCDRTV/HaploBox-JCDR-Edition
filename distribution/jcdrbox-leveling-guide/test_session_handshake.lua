local H=dofile(arg[1])
local ids={a=true,b=true,c=true,d=true,e=true}
local q,clients,terms,paused={}, {}, {}, {}
local counter=0
local function create(id)
    return H.new({team="team",route="route1",leader="a",localID=id,expected=ids,
        nonce=function()counter=counter+1;return id.."-"..counter end,
        resolve=function(x)if ids[x] then return x end end,
        send=function(wire)q[#q+1]={id,wire};return true end,
        pause=function()paused[id]=(paused[id] or 0)+1 end,
        bound=function(term)terms[id]=term end})
end
local function flush()
    local n=0
    while #q>0 do
        n=n+1;assert(n<300,"loop")
        local p=table.remove(q,1)
        for id,c in pairs(clients) do if id~=p[1] then H.receive(c,p[1],p[2]) end end
    end
end
for id in pairs(ids) do clients[id]=create(id) end
for id,c in pairs(clients) do assert(H.start(c)) end
flush()
local first=terms.a
for id in pairs(ids) do assert(terms[id]==first and clients[id].status=="BOUND") end
assert(not H.receive(clients.b,"c","LG1|O|team|route1|fake"))
assert(not H.receive(clients.b,"a","LG1|O|other|route1|fake"))
local oldWelcome="LG1|W|team|route1|"..first.."|"..clients.b.challenge.."|b"
assert(not H.receive(clients.b,"a",oldWelcome))
-- Follower reload under same leader triggers fresh shared term, not seq reuse.
clients.b=create("b");assert(H.start(clients.b));flush()
local second=terms.a
assert(second~=first)
for id in pairs(ids) do assert(terms[id]==second and clients[id].status=="BOUND") end
assert(not H.receive(clients.b,"a",oldWelcome))
assert(not H.decode("LG1|W|team|route1|term|n|b|extra"))
assert(not H.decode("LG1|H|team|route1|term|bad nonce"))
assert(not H.receive(clients.a,"guest","LG1|Q|team|route1|nonce"))
print("LG five-client session handshake and reconnect rotation PASS")
