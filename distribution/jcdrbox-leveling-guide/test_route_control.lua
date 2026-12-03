local C=dofile(arg[1])
local ids={a=true,b=true,c=true}
local q,clients,chosen={}, {}, {a="route1"}
local count=0
for id in pairs(ids) do
    clients[id]=C.new({team="team",leader="a",localID=id,expected=ids,
        resolve=function(x)return ids[x] and x end,
        nonce=function()count=count+1;return id.."-"..count end,
        send=function(w)q[#q+1]={id,w};return true end,
        selected=function()return chosen[id],true end,
        needs=function(r)return r~=chosen[id] end,
        adopt=function(r,new)assert(new);chosen[id]=r;return true end})
end
assert(not C.announce(clients.b))
assert(not C.receive(clients.b,"c","LG1|A|team|evil"))
assert(C.announce(clients.a))
local n=0
while #q>0 do
    n=n+1;assert(n<50)
    local p=table.remove(q,1)
    for id,c in pairs(clients) do if id~=p[1] then C.receive(c,p[1],p[2]) end end
end
assert(chosen.b=="route1" and chosen.c=="route1")
assert(not C.receive(clients.b,"a","LG1|V|team|b-1|b|evil|1"))
assert(not C.decode("LG1|V|team|n|b|~|1"))
print("LG leader-only route selection PASS")
