local C=dofile(arg[1])
local m={kind="STEP",team="test-team",route="route-v1",term="term:1",epoch=2,index=3,step="turnin"}
local wire=assert(C.encode(m))
local r=assert(C.decode(wire))
for k,v in pairs(m) do assert(r[k]==v,k) end
m.step=nil
r=assert(C.decode(assert(C.encode(m))))
assert(r.index==3 and r.step==nil)
m.kind="REPORT";m.step="kill";m.seq=9;m.done=false;m.index=nil
r=assert(C.decode(assert(C.encode(m))))
assert(r.seq==9 and r.done==false and r.step=="kill")
m.done=true
assert(C.decode(assert(C.encode(m))).done==true)
for _,bad in ipairs({"LG1|R|a|b|c|0|kill|1|1","LG1|R|a|b|c|01|kill|1|1",
"LG1|R|a|b|c|1|kill|1|2","LG1|R|a|b|c|1|kill|1|1|extra",
"LG1|S|a|b|c|1|2|","LG1|S|a|b|c|2147483648|2|kill",
"LG1|S|a||c|1|2|kill","LG1|S|a|b|c|1|2|bad token",
"OTHER|S|a|b|c|1|2|kill",string.rep("x",241)}) do
    assert(C.decode(bad)==nil,bad)
end
m.team="team|injected";assert(not C.encode(m))
m.team="a";m.seq=0;assert(not C.encode(m))
print("LG-01 wire codec PASS")
