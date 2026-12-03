local E=dofile(arg[1])
local P=dofile(arg[2])
local C=dofile(arg[3])
local T=dofile(arg[4])
local G=dofile(arg[5])
local route={{id="kill"},{id="turnin"}}
local roster={A={class="WARRIOR",online=true},B={class="MAGE",online=true}}
local queue={}
local function endpoint(me,other)
    local HB={TeamManagement={IsTrustedPartyMember=function(s)return s==other end},
        Norm=function(s)return s and s:lower() end,
        UnitIdent=function(unit)return unit=="party1" and other or me end,
        SendTeamMessage=function(w)queue[#queue+1]={from=me,wire=w} end}
    local api={exists=function(u)return u=="party1" end,guid=function(u)return u=="player" and me or other end,
        inGroup=function()return true end,inRaid=function()return false end}
    local count=0
    local t=G.new(HB,T,P,C,E,route,"team","r1",me,me=="A" and 1 or nil,api,function()count=count+1 end)
    assert(not HB.LevelingGuideReceive and #queue==0)
    assert(G.attach(HB,T,t))
    assert(not G.attach(HB,T,t))
    return HB,t,function()return count end
end
local a,A,ac=endpoint("A","B")
local b,B,bc=endpoint("B","A")
assert(T.bind(B,"A","term1",roster))
assert(T.bind(A,"A","term1",roster))
assert(#queue==1)
local first=table.remove(queue,1)
assert(not b.LevelingGuideReceive("intruder",first.wire))
assert(b.LevelingGuideReceive("A",first.wire))
assert(A.p.index==1 and B.p.index==1)
assert(T.bind(A,"A","term1",roster) and #queue==0)
assert(T.report(A,true) and #queue==0)
assert(T.report(B,true) and #queue==1)
assert(T.report(B,true) and #queue==1)
local report=table.remove(queue,1)
assert(not a.LevelingGuideReceive("intruder",report.wire))
assert(a.LevelingGuideReceive("B",report.wire))
assert(A.p.index==2 and #queue==1)
local next=table.remove(queue,1)
assert(b.LevelingGuideReceive("A",next.wire) and B.p.index==2)
assert(not a.LevelingGuideReceive("B",report.wire))
assert(not b.LevelingGuideReceive("A",first.wire))
assert(T.resync(A) and #queue==1)
assert(b.LevelingGuideReceive("A",table.remove(queue,1).wire))
assert(ac()==2 and bc()==2)
print("LG-01 existing transport bridge mock PASS")
