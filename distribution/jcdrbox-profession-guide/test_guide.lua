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

assert(P.ResolveGuideMember({mael},"B")==nil,"explicit selection must not silently switch")
-- Real UI event handlers tested against lightweight WoW widget mock.
local function noop() end
local function widget(parent)
    local f={shown=true,value="",scripts={},hooks={},children={},w=1920,h=1080}
    if parent then parent.children[#parent.children+1]=f end
    for _,k in ipairs({"SetPoint","SetJustifyH","SetJustifyV","SetFont","SetTextColor","SetFrameStrata","SetClampedToScreen","EnableMouse","SetMovable","RegisterForDrag","StartMoving","StopMovingOrSizing","SetScale","SetAllPoints","SetColorTexture","SetTexture"}) do f[k]=noop end
    function f:SetSize(w,h) self.w=w;self.h=h end
    function f:SetWidth(w) self.w=w end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetText(s) self.value=s end
    function f:GetText() return self.value end
    function f:CreateFontString() return widget(self) end
    function f:CreateTexture() return widget(self) end
    function f:GetFontString() self.label=self.label or widget();return self.label end
    function f:LockHighlight() self.highlight=true end
    function f:UnlockHighlight() self.highlight=false end
    function f:SetScript(k,fn) self.scripts[k]=fn end
    function f:HookScript(k,fn) self.hooks[k]=fn end
    function f:IsShown() return self.shown end
    function f:Show() local old=self.shown;self.shown=true;if not old and self.hooks.OnShow then self.hooks.OnShow(self) end end
    function f:Hide() local old=self.shown;self.shown=false;if old and self.hooks.OnHide then self.hooks.OnHide(self) end end
    function f:Click() assert(self.scripts.OnClick)(self) end
    return f
end
UIParent=widget()
CreateFrame=function(_,_,parent) return widget(parent) end
SlashCmdList={}
HaploBox={MenuStyle={Window=noop,HeaderTitle=noop,CloseButton=noop,Button=noop},WindowManager={Fixed=noop,Open=noop}}
RAID_CLASS_COLORS={DRUID={r=1,g=.5,b=0}}
mael.class="DRUID";ayla.class="DRUID";ayla.skill={skill=112,cap=150}
local team={name="Team A"}
local active={mael,ayla}
local available={mael,ayla}
P.db={selected="MIN"}
P.GetActiveTeam=function() return team,active end
P.GetRows=function(k) return k=="MIN" and available or {} end
P.GetProfessionSkills=function(g) return {skills={}} end
P.SetViewOpen=function(v) P.viewOpen=v end
P.RequestSync=noop
dofile(root.."/ProfessionGuide/UI.lua")
P.CreateUI()
P.ToggleMain()
P.OpenRun("MIN")
local run=P.run
local function click(label)
    for _,b in ipairs(run.children) do
        if b.value==label and b.scripts.OnClick then b:Click();return end
    end
    error("missing button "..label)
end
assert(run.step.value=="SELECT A CHARACTER")
assert(run.selectors[1].value=="Mael" and run.selectors[2].value=="Ayla")
assert(not run.selectors[3]:IsShown())
click("Next");assert(run.step.value=="BROWSE | 1 -> 65")
run.selectors[2]:Click()
assert(run.step.value=="CURRENT OBJECTIVE | 112 -> 125" and run.detail.value:find("Wetlands"))
assert(run.selectors[2].highlight and not run.selectors[1].highlight)
ayla.skill.skill=125;P.RefreshUI()
assert(run.step.value=="CURRENT OBJECTIVE | 125 -> 150")
click("Next");assert(run.step.value=="BROWSE | 175 -> 245")
ayla.skill.skill=150;P.RefreshUI();assert(run.step.value=="BROWSE | 175 -> 245")
click("Current step");assert(run.step.value=="TRAINER / QUEST REQUIRED | Expert")
run.selectors[1]:Click();assert(run.step.value=="CURRENT OBJECTIVE | 155 -> 175")
available={ayla};P.RefreshUI();assert(run.step.value=="GENERAL GUIDE","do not silently switch")
available={mael,ayla};P.RefreshUI();assert(run.step.value=="CURRENT OBJECTIVE | 155 -> 175")
-- On opening a guide with one available snapshot, do not persist an implicit selection.
available={mael};P.OpenRun("MIN");assert(run.step.value=="CURRENT OBJECTIVE | 155 -> 175")
available={mael,ayla};P.RefreshUI();assert(run.step.value=="SELECT A CHARACTER")
-- Team switch removes stale selection and chooses only a sole trained member.
run.selectors[1]:Click()
team={name="Team B"};active={ayla};available={ayla};P.RefreshUI()
assert(run.step.value=="TRAINER / QUEST REQUIRED | Expert")
ayla.skill={skill=300,cap=300};P.RefreshUI();assert(run.step.value=="300 | COMPLETE")
click("Next");assert(run.step.value=="BROWSE | 275 -> 300")
click("Current step");assert(run.step.value=="300 | COMPLETE")
run:Hide();assert(P.viewOpen==true)
P.main:Hide();assert(P.viewOpen==false)
print("Actual Leveling Guide UI mock: selectors, delayed snapshots, skill update, browse, cap, team switch, completion and view lifetime PASS")
