local R=dofile(arg[1])
local route={{id="one"},{id="two"}}
local db={}
local p={route=route,team="A",routeKey="v1",localID="g1",term="old",index=2,
snapshot={team="A",route="v1",term="old",index=2,step="two"}}
assert(R.save(db,p,"server"))
assert(R.read(db,route,"server","A","v1","g1")==2)
assert(not R.read(db,route,"other","A","v1","g1"))
assert(not R.read(db,route,"server","B","v1","g1"))
assert(not R.read(db,route,"server","A","v2","g1"))
assert(not R.read(db,route,"server","A","v1","g2"))
p.index=1;p.snapshot.index=1;p.snapshot.step="one"
assert(not R.save(db,p,"server"))
p.index=3;p.snapshot.index=3;p.snapshot.step=nil
assert(R.save(db,p,"server") and R.read(db,route,"server","A","v1","g1")==3)
local expected={g1=true,g2=true,g3=true,g4=true,g5=true}
local r=R.begin(route,"server","A","v1","fresh","g2",expected)
assert(not R.confirm(r,"g2"))
for _,id in ipairs({"g1","g2","g3","g4"}) do
    assert(R.claim(r,id,R.evidence(r,id,2)))
end
assert(not R.confirm(r,"g2"))
assert(not R.claim(r,"stranger",R.evidence(r,"g1",2)))
local stale=R.evidence(r,"g5",2);stale.term="old"
assert(not R.claim(r,"g5",stale))
assert(R.claim(r,"g5",R.evidence(r,"g5",2)))
assert(not R.confirm(r,"g1"))
assert(R.confirm(r,"g2")==2)
assert(not R.claim(r,"g5",R.evidence(r,"g5",1)))
assert(not R.confirm(r,"g2"))
local q=R.begin(route,"server","A","v1","new","g2",expected)
for id in pairs(expected) do assert(R.claim(q,id,R.evidence(q,id,id=="g5" and 1 or 2))) end
local n,why=R.confirm(q,"g2");assert(not n and why=="CONFLICT")
print("LG recovery storage and five-peer consensus model PASS")
