local root=assert(arg[1])
HaploBoxProfessionGuide=nil
dofile(root.."/ProfessionGuide/Data.lua")
local P=HaploBoxProfessionGuide
local n,total=0,0
for _,k in ipairs(P.ORDER) do
    local steps=assert(P.GUIDES[k],k)
    local last=1
    for i,s in ipairs(steps) do
        assert(s.from==last and s.to>s.from and s.to<=300,k.." gap/overlap")
        assert(P.GuideIndex(s.from,steps)==i,k.." start")
        assert(P.GuideIndex(s.to-1,steps)==i,k.." end")
        assert(type(s.name)=="string" and #s.name>0 and type(s.note)=="string" and #s.note>0)
        if s.crafts>0 then assert(#s.materials>0,k.." missing materials") end
        for _,m in ipairs(s.materials) do assert(type(m.item)=="string" and m.count>0) end
        last=s.to;total=total+1
    end
    assert(last==300 and P.GuideIndex(300,steps)==nil)
    assert(P.GUIDE_SOURCES[k]:match("^https://www%.wow%-professions%.com/forever/"))
    assert(#P.GUIDE_TRAINING[k]==3)
    n=n+1
end
assert(n==12)
local mael={guid="A",name="Mael",position=1,skill={skill=155,cap=225},status="live"}
local ayla={guid="B",name="Ayla",position=5,skill={skill=112,cap=150},status="cached"}
local rows=P.GuideMembers({mael,{guid="C",name="No mining"},ayla})
assert(#rows==2 and rows[1]==mael and rows[2]==ayla)
assert(P.ResolveGuideMember(rows,nil)==nil)
assert(P.ResolveGuideMember(rows,"C")==nil)
assert(P.ResolveGuideMember(rows,"B")==ayla)
assert(P.ResolveGuideMember({mael},nil)==mael)
assert(P.ResolveGuideMember({},nil)==nil)
local a=P.GuideObjective("MIN",mael)
assert(a.state=="step" and a.skill==155 and a.goal==175)
local b=P.GuideObjective("MIN",ayla)
assert(b.state=="step" and b.skill==112 and b.goal==125)
ayla.skill.skill=125
b=P.GuideObjective("MIN",ayla)
assert(b.state=="step" and b.goal==150)
ayla.skill.skill=150
b=P.GuideObjective("MIN",ayla)
assert(b.state=="train" and b.rank=="Expert" and b.advice:find("125"))
ayla.skill.skill=300;ayla.skill.cap=300
assert(P.GuideObjective("MIN",ayla).state=="complete")
assert(P.GuideObjective("MIN",nil).state=="choose")
assert(P.GuideDetail(P.GUIDES.BS[5]):find("Full%-range inputs"))
local file=assert(io.open(root.."/ProfessionGuide/UI.lua"));local ui=file:read("*a");file:close()
assert(not ui:find("PG.Lowest",1,true))
assert(ui:find("run.selectors",1,true) and ui:find("PG.ResolveGuideMember",1,true))
assert(ui:find("PG.SetViewOpen(main:IsShown() or run:IsShown())",1,true))
assert(ui:find("lastTeamKey",1,true) and ui:find("HB.WindowManager.Open(run)",1,true))
print("Guide coverage and selection tests PASS: "..n.." professions, "..total.." source-backed ranges; live UI pending")
