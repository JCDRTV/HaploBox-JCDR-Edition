local rootPath=assert(arg[1])
local who="P1"
local now=100
local combat=false
local interface=16001
local casting,channel,duration=nil,nil,nil
local frames={}
function UnitGUID()return who end
function UnitClass()return "Hunter","HUNTER" end
function GetTime()return now end
function GetBuildInfo()return "1.60.1","70009","",interface end
function InCombatLockdown()return combat end
function UnitCastingInfo()if casting then return unpack(casting)end end
function UnitChannelInfo()if channel then return unpack(channel)end end
function UnitCastingDuration()return duration end
function UnitChannelDuration()return duration end
Enum={PlayerSwingType={Ranged=2},StatusBarTimerDirection={ElapsedTime=0,RemainingTime=1},StatusBarInterpolation={Immediate=0}}
local function obj()
    local f={shown=true,alpha=1,points={},scripts={}}
    setmetatable(f,{__index=function(_,k)
        if k=="GetAlpha" then return function(self)return self.alpha end end
        if k=="SetAlpha" then return function(self,v)self.alpha=v end end
        if k=="IsShown" then return function(self)return self.shown end end
        if k=="Show" then return function(self)self.shown=true end end
        if k=="Hide" then return function(self)self.shown=false end end
        if k=="SetPoint" then return function(self,...)self.points[#self.points+1]={...}end end
        if k=="ClearAllPoints" then return function(self)self.points={}end end
        if k=="SetScript" then return function(self,e,fn)self.scripts[e]=fn end end
        if k=="SetText" then return function(self,t)self.text=t end end
        if k=="SetTimerDuration" then return function(self,d,i,dir)self.duration=d;self.dir=dir end end
        if k=="SetValue" then return function(self,v)self.value=v end end
        if k=="SetMinMaxValues" then return function(self,a,b)self.cap=b end end
        if k=="CreateTexture" or k=="CreateFontString" then return function()return obj()end end
        if k=="IsForbidden" then return function()return false end end
        return function()end
    end})
    return f
end
function CreateFrame(_,name,parent)local f=obj();f.name=name;frames[#frames+1]=f;return f end
UIParent=obj()
PlayerCastingBarFrame=obj();PlayerCastingBarFrame.alpha=.8
SwingTimerRangedFrame=obj()
HaploBox={db={miniHealMode=true},XPSettings={MiniReserve=function()return 22 end}}
local HB=HaploBox
dofile(rootPath.."/MiniAdvanced.lua")
local A=HB.MiniAdvanced
local ev=frames[1]
local function event(e,...)ev.scripts.OnEvent(ev,e,...)end
local root=obj()
A.Attach(root,true)
local f
for _,v in ipairs(frames)do if v.name=="HaploBoxMiniCastBar" then f=v end end
assert(f and not f.shown and PlayerCastingBarFrame.alpha==.8 and A.XPGap()==22)
assert(f.points[1][1]=="BOTTOMLEFT" and f.points[1][2]==root and f.points[2][1]=="BOTTOMRIGHT")
casting={"Shadow Bolt","Shadow Bolt",123,100000,103000}
event("UNIT_SPELLCAST_START","player")
assert(f.shown and f.text.text=="Shadow Bolt" and f.bar.cap==3 and PlayerCastingBarFrame.alpha==0)
now=101;f.scripts.OnUpdate()
assert(f.bar.value==1 and f.remaining.text=="2.0s")
casting=nil;event("UNIT_SPELLCAST_INTERRUPTED","player")
assert(not f.shown and PlayerCastingBarFrame.alpha==.8)
channel={"Drain Life","Drain Life",123,101000,106000}
duration={GetRemainingDuration=function()return 5 end}
event("UNIT_SPELLCAST_CHANNEL_START","player")
assert(f.shown and f.bar.duration==duration and f.bar.dir==1)
channel=nil;duration=nil;event("UNIT_SPELLCAST_CHANNEL_STOP","player")
event("PLAYER_SWING",3,0);assert(not f.shown)
event("PLAYER_SWING",3,2);assert(f.shown and f.text.text=="Auto Shot" and SwingTimerRangedFrame.alpha==0)
now=102;f.scripts.OnUpdate();assert(f.bar.value==1)
casting={"Aimed Shot","Aimed Shot",123,102000,104000}
event("UNIT_SPELLCAST_START","player");assert(f.text.text=="Aimed Shot")
casting=nil;event("UNIT_SPELLCAST_STOP","player");assert(f.text.text=="Auto Shot")
event("STOP_AUTOREPEAT_SPELL");assert(not f.shown and SwingTimerRangedFrame.alpha==1)
A.Set("nodesOnly",true);assert(A.MapAlpha()==0)
interface=11508;assert(A.MapAlpha()==1)
interface=16001;A.Set("nodesOnly",false);assert(A.MapAlpha()==1)
A.Set("xpSpace",false);assert(A.XPGap()==0)
who="P2";assert(A.XPGap()==22 and not A.Get().nodesOnly)
who="P1";combat=true;assert(not A.Set("cast",false));combat=false
casting={"Heal","Heal",1,102000,105000};event("UNIT_SPELLCAST_START","player")
A.Attach(root,false);assert(not f.shown and PlayerCastingBarFrame.alpha==.8)
print("Mini cast, channel native duration, ranged native swing priority, restoration, XP clearance, per-GUID and Forever-only map alpha PASS")
