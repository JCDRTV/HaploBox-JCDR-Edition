local root=assert(arg[1])
local group,raid,connected,leader=true,false,true,"P1"
local sent,frames={},{}
local members={{guid="P1",name="A",unit="player",trusted=true,online=true},{guid="P2",name="B",unit="party1",trusted=true,online=true},{guid="P3",name="C",unit="party2",trusted=true,online=true}}
function IsInGroup()return group end
function IsInRaid()return raid end
function UnitGUID(u)for _,m in ipairs(members)do if m.unit==u then return m.guid end end end
function UnitName(u)for _,m in ipairs(members)do if m.unit==u then return m.name end end end
function UnitIsConnected(u)return u~="party1" or connected end
function InCombatLockdown()return false end
function GetTime()return 1 end
function GetServerTime()return 123 end
function GetProfessions()return 1 end
local mySkill,myCap=24,75
function GetProfessionInfo()return "Mining",nil,mySkill,myCap,nil,nil,186 end
C_ChatInfo={RegisterAddonMessagePrefix=function()end,SendAddonMessage=function(_,msg)sent[#sent+1]=msg;return true end}
local function obj()
    local f={shown=true,width=284,height=100,scale=1,scripts={}}
    setmetatable(f,{__index=function(_,k)
        if k=="SetPoint" then return function(self,...)self.point={...}end end
        if k=="GetLeft" then return function(self)return 80 end end
        if k=="GetTop" then return function(self)return 500 end end
        if k=="GetEffectiveScale" then return function(self)return self.scale end end
        if k=="SetFrameStrata" then return function(self,v)self.strata=v end end
        if k=="Raise" then return function(self)self.raised=true end end
        if k=="SetShown" then return function(self,v)self.shown=v end end
        if k=="GetRight" then return function(self)return 80+self.width end end
        if k=="GetBottom" then return function(self)return 500-self.height end end
        if k=="GetScale" then return function(self)return self.scale end end
        if k=="GetThumbTexture" then return function()return nil end end
        if k=="SetFont" then return function(self,font,size,flags)self.fontSize=size;self.fontFlags=flags end end
        if k=="EnableMouse" then return function(self,v)self.mouse=v end end
        if k=="GetFrameLevel" then return function(self)return rawget(self,"level") or 0 end end
        if k=="SetFrameLevel" then return function(self,v)self.level=v end end
        if k=="RegisterForClicks" then return function(self,v)self.clicks=v end end
        if k=="StartMoving" then return function(self)self.moving=true end end
        if k=="StopMovingOrSizing" then return function(self)self.moving=false end end
        if k=="GetFont" then return function()return "font",10 end end
        if k=="SetFont" then return function(self,font,size,flags)self.fontSize=size end end
        if k=="SetColorTexture" then return function(self,...)self.rgba={...}end end
        if k=="GetStringWidth" then return function(self)return #(rawget(self,"text") or "")*6 end end
        if k=="SetWidth" then return function(self,w)self.width=w end end
        if k=="GetWidth" then return function(self)return self.width end end
        if k=="GetHeight" then return function(self)return self.height end end
        if k=="SetSize" then return function(self,w,h)self.width=w;self.height=h end end
        if k=="SetHeight" then return function(self,h)self.height=h end end
        if k=="SetScale" then return function(self,v)self.scale=v end end
        if k=="SetText" then return function(self,t)self.text=t end end
        if k=="SetValue" then return function(self,v)self.value=v end end
        if k=="SetMinMaxValues" then return function(self,a,b)self.cap=b end end
        if k=="SetScript" then return function(self,e,fn)self.scripts[e]=fn end end
        if k=="CreateTexture" or k=="CreateFontString" then return function()return obj()end end
        if k=="Show" then return function(self)self.shown=true end end
        if k=="Hide" then return function(self)self.shown=false end end
        return function()end
    end})
    return f
end
UIParent=obj();UIParent.width=1920;UIParent.height=1080
function CreateFrame(_,name,parent)local f=obj();f.name=name;f.parent=parent;frames[#frames+1]=f;return f end
HaploBox={db={},UnitIdent=UnitName,UniversalTeam={
    LiveParty=function()if group and not raid then return {leader=leader,rows=members}end end,
    LiveProfessionTeam=function()return {id="team"},members end,
    SoloProfessionTeam=function()return {id="solo"},{members[1]}end},
    TeamManagement={ResolvePartyMember=function(sender)for _,m in ipairs(members)do if m.name==sender then return m end end end}}
HaploBoxProfessionGuide={ORDER={"MIN","HERB","SKIN","ALCH","COOK","FISH","FA"},PROFESSIONS={MIN={id=186,name="Mining",icon="pick"},HERB={id=182,name="Herbalism",icon="herb"},SKIN={id=393,name="Skinning",icon="knife"},ALCH={id=171,name="Alchemy",icon="alchemy"},COOK={id=185,name="Cooking",icon="cook"},FISH={id=356,name="Fishing",icon="fish"},FA={id=129,name="First Aid",icon="aid"}},BY_ID={[186]="MIN",[182]="HERB",[393]="SKIN"},BY_NAME={mining="MIN",herbalism="HERB",skinning="SKIN"},SECONDARY={COOK=true,FISH=true,FA=true},PREFIX="HBPG2"}
local PG=HaploBoxProfessionGuide
dofile(root.."/WindowManager.lua")
dofile(root.."/ProfessionGuide/Core.lua")
dofile(root.."/ProfessionGuide/GatheringProgress.lua")
local M=HaploBox.GatheringProgress
assert(M==HaploBox.ProfessionProgress)
local styles={}
HaploBox.MenuStyle={Window=function()end,HeaderTitle=function()end,HeaderSlot=function()end,Button=function()end,Tooltip=function()end,CloseButton=function()styles.close=true end,LockButton=function()styles.lock=true end}
local function event(e,...)PG.events.scripts.OnEvent(PG.events,e,...)end
local function msg(sender,data)event("CHAT_MSG_ADDON","HBPG2",data,"PARTY",sender)end
local function count(m)local n=0;for _,v in ipairs(sent)do if v==m then n=n+1 end end;return n end
event("PLAYER_LOGIN")
M.Update()
assert(not M.Get().enabled and not PG.gatheringOpen)
assert(M.Open())
assert(PG.gatheringOpen and not PG.viewOpen and PG.HasSkillConsumers() and count("R|")==1)
local rows,waiting=M.Rows();assert(#rows==1 and rows[1].skill==24 and rows[1].status=="live" and waiting==2)
msg("B","S|HERB:11:75,SKIN:5:75");msg("C","S|MIN:32:75")
rows,waiting=M.Rows();assert(#rows==4 and waiting==0 and rows[2].skill==11 and rows[2].cap==75 and rows[3].code=="SKIN")
msg("B","S|HERB:12:150,SKIN:5:75")
rows=M.Rows();assert(rows[2].skill==12 and rows[2].cap==150)
PG.SetViewOpen(true);PG.SetViewOpen(false)
assert(PG.gatheringOpen and count("X|")==0 and count("R|")==1)
msg("B","S|HERB:13:150");rows=M.Rows();assert(rows[2].skill==13 and #rows==3)
msg("Outsider","S|HERB:99:150");assert(not PG.GetProfessionSkills("Outsider"))
connected=false;rows,waiting=M.Rows();assert(rows[2].status=="cached" and waiting==1);connected=true
mySkill=25;event("CHAT_MSG_SKILL");rows=M.Rows();assert(rows[1].skill==25)
PG.SetViewOpen(true);M.Set("enabled",false);assert(PG.viewOpen and not PG.gatheringOpen and count("X|")==0)
PG.SetViewOpen(false);assert(not PG.HasSkillConsumers() and count("X|")==1)
M.Set("enabled",true);assert(PG.gatheringOpen and count("R|")==2)
leader="P2";M.Update();assert(PG.gatheringOpen and #M.Rows()>0 and count("X|")==1)
leader="P1";M.Update();assert(PG.gatheringOpen and count("R|")==2)
HaploBox.db.miniHealMode=true;M.Update();assert(PG.gatheringOpen)
HaploBox.db.miniHealMode=false;M.Update();assert(PG.gatheringOpen)
raid=true;M.Update();assert(PG.gatheringOpen);raid=false
group=false;M.Update();rows=M.Rows();assert(PG.gatheringOpen and #rows==1 and rows[1].guid=="P1")
M.Set("scale",1.3);assert(M.Get().scale==1.3)
group=true;M.Update()
HaploBox.TeamManagement.GetDisplayMembers=function()return {members[3],members[1],members[2],{guid="outsider"}} end
msg("B","S|HERB:13:150,ALCH:40:75,COOK:11:75,FISH:7:75,FA:22:75")
msg("C","S|MIN:32:75,COOK:5:75")
rows=M.Rows()
assert(#rows==8 and rows[1].guid=="P3" and rows[1].code=="MIN" and rows[2].guid=="P1" and rows[3].guid=="P2" and rows[4].code=="ALCH" and rows[5].guid=="P3" and rows[5].code=="COOK" and rows[6].guid=="P2" and rows[6].code=="COOK")
local f
for _,v in ipairs(frames)do if v.name=="HaploBoxGatheringProgress" then f=v end end
assert(f and styles.close and styles.lock)
local n=count("X|")
assert(M.Set("collapsed",true) and f.height==30 and not f.body.shown and PG.gatheringOpen and count("X|")==n)
msg("B","S|HERB:14:150,ALCH:41:75,COOK:11:75,FISH:7:75,FA:22:75")
rows=M.Rows();assert(rows[3].skill==14)
assert(M.Set("collapsed",false) and f.body.shown and f.height>30)
assert(M.Set("reset",true) and not M.Get().collapsed and M.Get().scale==1)
print("All learned professions, Team Management order, secondary professions, styled buttons, live sync while collapsed, saved layout and prior progress behavior PASS")

-- Native class colors, including a class not in any baked-in list.
RAID_CLASS_COLORS={DRUID={r=1,g=.49,b=.04},PRIEST={r=1,g=1,b=1},WARLOCK={r=.53,g=.53,b=.93},FUTURECLASS={r=.2,g=.3,b=.4}}
local classByUnit={player="DRUID",party1="PRIEST",party2="WARLOCK"}
function UnitClass(unit) return "Localized class",classByUnit[unit] end
C_ClassColor={GetClassColor=function(file)return RAID_CLASS_COLORS[file]end}
group=true;M.Update()
msg("B","S|MIN:11:75,HERB:14:150")
msg("C","S|MIN:32:75,COOK:5:75")
rows=M.Rows()
local function check(g,r,gc,b)
    local n=0
    for _,a in ipairs(rows)do
        if a.guid==g then
            n=n+1
            assert(a.color[1]==r and a.color[2]==gc and a.color[3]==b, "wrong class color for "..a.guid.." "..a.code)
        end
    end
    assert(n>0)
end
check("P1",1,.49,.04);check("P2",1,1,1);check("P3",.53,.53,.93)
classByUnit.party1="FUTURECLASS"
rows=M.Rows();check("P2",.2,.3,.4)
-- Replace professions, same character color.
msg("B","S|ALCH:41:75,COOK:12:75")
rows=M.Rows();check("P2",.2,.3,.4)
-- Offline or unreadable class: trusted GUID-backed class record, never a guessed profession color.
classByUnit.party1=nil;members[2].class="PRIEST"
rows=M.Rows();check("P2",1,1,1)
members[2].class=nil
HaploBox.CharacterManagement={GetCharacter=function(g)if g=="P2" then return {class="DRUID"} end end}
rows=M.Rows();check("P2",1,.49,.04)
HaploBox.CharacterManagement=nil
rows=M.Rows();check("P2",.4,.59,.69)
C_ClassColor=nil
CUSTOM_CLASS_COLORS={DRUID={r=.8,g=.2,b=.1}}
rows=M.Rows();check("P1",.8,.2,.1);check("P3",.53,.53,.93)
group=false;M.Update()
rows=M.Rows();assert(#rows==1);check("P1",.8,.2,.1)
print("Actual class fill for same profession on different classes, different professions on same character, future classes, GUID fallback, custom/raid colors and solo PASS")

assert(f and f.drag and f.lock.parent==f and f.close.parent==f and f.fold.parent==f)
assert(f.lock.mouse==true and f.lock.clicks=="LeftButtonUp" and f.lock.level>f.drag.level)
M.Set("unlocked",false)
assert(not M.Get().unlocked and f.drag.mouse)
f.lock.scripts.OnClick()
assert(M.Get().unlocked and f.drag.mouse and f.lock.mouse)
f.drag.scripts.OnDragStart()
assert(f.moving==true)
f.lock.scripts.OnClick()
assert(not M.Get().unlocked and f.moving==false and f.drag.mouse and f.lock.mouse)
f.drag.scripts.OnDragStart()
assert(f.moving==false)
f.fold.scripts.OnClick();assert(M.Get().collapsed and f.height==30)
f.lock.scripts.OnClick();assert(M.Get().unlocked and f.drag.mouse)
f.lock.scripts.OnClick();assert(not M.Get().unlocked and f.drag.mouse)
f.fold.scripts.OnClick();assert(not M.Get().collapsed)
local row
for _,v in ipairs(frames) do if rawget(v,"bar") and rawget(v,"entry") then row=v;break end end
assert(row and row.name.fontSize==12 and row.value.fontSize==12)
assert(not rawget(row,"namePlate") and not rawget(row,"valuePlate") and row.name.fontFlags=="")
print("Actual header button clicks, independent drag zone, relock while dragging, collapsed toggle, 12px labels and dark text scrims PASS")

group=true;leader="P2";M.Update()
assert(M.Eligible() and PG.gatheringOpen)
PG.SetViewOpen(true)
f.close.scripts.OnClick()
assert(not M.Get().enabled and not PG.gatheringOpen and PG.viewOpen)
assert(M.Open() and PG.gatheringOpen and PG.viewOpen)
PG.SetViewOpen(false)
assert(PG.gatheringOpen)
M.Toggle()
assert(not M.Get().enabled and not PG.HasSkillConsumers())
assert(M.Open() and M.Get().enabled)
assert(HaploBox.db.gatheringProgress.P1.open==true)
print("Local open/close, follower, Mini UI, independent overview subscription and retained state PASS")

assert(f.mouse and f.head.mouse and f.drag.mouse and f.strata=="DIALOG")
M.Set("enabled",false)
assert(M.Open() and M.Set("reset",true) and M.Get().enabled and M.Get().unlocked)
assert(f.point[1]=="CENTER" and f.raised)
f.drag.scripts.OnDragStart()
assert(f.moving==true)
f.drag.scripts.OnMouseUp(f.drag,"LeftButton")
assert(not f.moving and M.Get().x and M.Get().y)
M.Set("unlocked",false)
f.drag.scripts.OnDragStart();assert(not f.moving)
HaploBox.db.gatheringProgress.P1.x=.98;HaploBox.db.gatheringProgress.P1.y=.02
M.ApplyLayout()
assert(f.point[1]=="TOPLEFT" and f.point[4]<=1920-f.width and f.point[5]>=f.height)
assert(M.Set("reset",true) and M.Get().unlocked and f.point[1]=="CENTER")
print("Move recovery opens/centers/unlocks, mouse input always live, actual drag saves, locked drag blocked, offscreen clamp PASS")

group=true;M.Update()
msg("B","S|HERB:14:150,ALCH:41:75,COOK:11:75,FISH:7:75,FA:22:75")
msg("C","S|MIN:32:75,COOK:5:75")
local function secondaryHeader()
    for _,r in ipairs(frames) do
        if rawget(r,"sectionKind")=="secondary" and r.shown and r.section.shown then return r.section end
    end
end
local expanded=f.height
local h=assert(secondaryHeader())
assert(h.text=="-  SECONDARY PROFESSIONS (4)")
local before=count("X|")
h.scripts.OnClick()
assert(M.Get().secondaryCollapsed and f.height<expanded and PG.gatheringOpen and count("X|")==before)
for _,r in ipairs(frames) do
    if r.shown and rawget(r,"entry") then assert(not r.entry.secondary) end
end
assert(#M.Rows()==8)
M.Set("collapsed",true);M.Set("collapsed",false)
assert(M.Get().secondaryCollapsed)
h=assert(secondaryHeader());assert(h.text=="+  SECONDARY PROFESSIONS (4)")
h.scripts.OnClick();assert(not M.Get().secondaryCollapsed and f.height==expanded)
print("Primary then secondary team order, independent secondary collapse, live subscription, full-window collapse persistence PASS")

M.Set("unlocked",false)
local function header(kind)
    for _,r in ipairs(frames) do
        if rawget(r,"sectionKind")==kind and r.shown and r.section.shown then return r.section end
    end
end
assert(header("primary"))
header("primary").scripts.OnClick()
assert(M.Get().primaryCollapsed and not M.Get().secondaryCollapsed)
header("secondary").scripts.OnClick()
assert(M.Get().primaryCollapsed and M.Get().secondaryCollapsed)
M.Set("collapsed",true);M.Set("collapsed",false)
assert(M.Get().primaryCollapsed and M.Get().secondaryCollapsed)
header("primary").scripts.OnClick()
assert(not M.Get().primaryCollapsed and M.Get().secondaryCollapsed)
assert(f.scaleControl and not f.scaleControl.slider.shown)
f.lock.scripts.OnClick()
assert(f.scaleControl.slider.shown and M.Get().unlocked)
f.scaleControl.slider.scripts.OnValueChanged(nil,1.2)
assert(M.Get().scale==1.2)
f.lock.scripts.OnClick()
assert(not f.scaleControl.slider.shown)
local W=HaploBox.WindowManager
HaploBox.MenuStyle.HEADER_HEIGHT=30
local other=CreateFrame("Frame","OtherWindow",UIParent)
local lock=CreateFrame("Button",nil,other)
local e=W.Fixed(other,"OtherWindow",nil,lock)
lock.scripts.OnClick()
assert(HaploBox.db.submenuLocks.OtherWindow==false)
local s
for _,v in ipairs(frames) do if v.parent==other and rawget(v,"scripts") and v.scripts.OnValueChanged then s=v end end
assert(s and s.shown)
s.scripts.OnValueChanged(nil,1.1)
assert(HaploBox.db.windowManagement.OtherWindow.scale==1.1 and HaploBox.db.windowManagement.OtherWindow.docked==false)
lock.scripts.OnClick();assert(not s.shown)
W.Open(other);assert(not HaploBox.db.windowManagement.OtherWindow.docked)
print("Both sections independent, clean labels, shared unlock slider, scale saved, detached window retained PASS")
