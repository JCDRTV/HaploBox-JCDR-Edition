local root=assert(arg[1])
local currentGUID="Player-1"
local combat=false
local filter
function UnitGUID()return currentGUID end
function InCombatLockdown()return combat end
function ChatFrame_AddMessageEventFilter(event,fn)assert(event=="CHAT_MSG_COMBAT_XP_GAIN");filter=fn end
function CreateFrame()return {RegisterEvent=function()end,SetScript=function()end} end
local function frame(w,h)
    local f={width=w,height=h,alpha=1,mouse=true,points={}}
    function f:GetSize()return self.width,self.height end
    function f:GetWidth()return self.width end
    function f:GetEffectiveScale()return 1 end
    function f:SetSize(w,h)self.width=w;self.height=h end
    function f:GetAlpha()return self.alpha end
    function f:SetAlpha(v)self.alpha=v end
    function f:IsMouseEnabled()return self.mouse end
    function f:EnableMouse(v)self.mouse=v end
    function f:GetNumPoints()return #self.points end
    function f:GetPoint(i)return unpack(self.points[i] or {})end
    function f:ClearAllPoints()self.points={}end
    function f:SetPoint(...)self.points[#self.points+1]={...}end
    function f:HookScript()end
    return f
end
UIParent=frame(1920,1080)
local xp=frame(800,11)
xp.isExpBar=true;xp.StatusBar=frame(800,10);xp.OverlayFrame={Text=frame(1,1)}
local rep=frame(800,11)
local c=frame(802,13)
c.bars={xp,rep};c.shown=xp;c.BarFrameTexture=frame(802,13)
c.GetShownBar=function(self)return self.shown end
c.GetExpectedSegments=function()return 20 end
c:SetPoint("CENTER",UIParent,"CENTER",0,-100)
local divider=frame(3,10)
local count=0
c.HorizontalDividersPool={EnumerateActive=function()return ipairs({divider}) end}
-- Blizzard pool yields the frame, not an array index.
c.HorizontalDividersPool.EnumerateActive=function()
    local used=false
    return function()if not used then used=true;return divider end end
end
function c:ResizeContainerBars()
    for _,b in ipairs(self.bars) do
        b:SetSize(self.width-2,self.height-2)
        if b.StatusBar then b.StatusBar:SetSize(self.width-2,self.height-2) end
    end
end
function c:UpdateDividers(n)
    count=count+1
    assert(n==20)
    divider:ClearAllPoints();divider:SetPoint("LEFT",self,"LEFT",self.width/n,0)
end
StatusTrackingBarManager={barContainers={c}}
xp:SetPoint("CENTER",UIParent,"CENTER",0,-100)
local layouts=0
HaploBox={db={},LayoutPartyFrame=function()layouts=layouts+1 end,RefreshPartyFrame=function()end}
assert(loadfile(root.."/XPSettings.lua"))()
local X=HaploBox.XPSettings
assert(X.Get().blizzard and not X.PartyVisible() and not X.Get().custom and not filter())
X.ApplyNative();assert(xp.width==800 and xp.alpha==1 and rep.alpha==1)
assert(X.Set("custom",true) and xp.width==1920 and xp.height==18 and xp.StatusBar.width==1920)
assert(c.points[1][1]=="BOTTOM" and c.BarFrameTexture.alpha==1 and rep.alpha==1)
assert(c.BarFrameTexture.width==1922 and divider.alpha==1 and divider.height>10 and count==1)
assert(math.abs(divider.points[1][4]-1922/20)<.001)
X.ApplyNative();assert(count==1,"do not rebuild divider pool on idle updates")
assert(X.Set("width",75) and xp.width==1440)
assert(X.Set("height",30) and xp.height==30)
assert(X.Set("width",999) and xp.width==1920)
c.shown=rep;X.ApplyNative();assert(c.width==802 and xp.width==800 and rep.width==800 and divider.height==10 and c.BarFrameTexture.width==802)
c.shown=xp;X.ApplyNative();assert(xp.width==1920 and c.BarFrameTexture.alpha==1)
assert(X.Set("party",true) and X.PartyVisible() and layouts==1)
assert(X.Set("numbers",false) and not X.NumbersVisible() and xp.OverlayFrame.Text.alpha==0 and not xp.mouse)
assert(X.Set("immersive",true) and not X.PartyVisible() and xp.alpha==0 and filter() and layouts==2)
assert(xp.width==800 and xp.StatusBar.width==800 and c.BarFrameTexture.alpha==0)
c.shown=rep;X.ApplyNative();assert(c.BarFrameTexture.alpha==1 and rep.alpha==1)
assert(X.Set("immersive",false) and X.PartyVisible() and xp.alpha==1 and layouts==3)
assert(X.Set("numbers",true) and xp.mouse and xp.OverlayFrame.Text.alpha==1)
c.shown=xp;X.ApplyNative()
assert(X.ResetSize() and xp.width==800 and xp.height==11 and c.points[1][1]=="CENTER" and divider.height==10 and c.BarFrameTexture.alpha==1)
assert(X.Set("blizzard",false) and xp.alpha==0 and rep.alpha==1)
currentGUID="Player-2";assert(X.Get().blizzard and not X.Get().party and not X.Get().custom)
X.ApplyNative();assert(xp.alpha==1)
combat=true;assert(not X.Set("party",true));X.ApplyNative();assert(not X.PartyVisible());combat=false
currentGUID="Player-1";assert(not X.Get().blizzard and X.PartyVisible())
-- Render the actual restored function, including hide-number preference.
local f=assert(io.open(root.."/Party.lua"));local p=f:read("*a");f:close()
local renderer=assert(p:match("(local function updateXP%(r%).-)\nlocal function updateStatus"))
local prep=[[
local HB=...
HB.Norm=function(n)return n end
HB.xp={Alice={current=250,maximum=1000,rested=500}}
return (function()
]]
local render=assert(loadstring(prep..renderer.."\nreturn updateXP end)()"))(HaploBox)
local function bar() return {SetMinMaxValues=function(self,a,b)self.max=b end,SetValue=function(self,v)self.v=v end} end
local function label() return {SetText=function(self,v)self.text=v end,SetShown=function(self,v)self.shown=v end} end
local row={unit="player",name="Alice",xp=bar(),xpRested=bar(),xpLeft=label(),restRight=label()}
render(row);assert(row.xp.v==250 and row.xpRested.v==750 and row.xpLeft.text=="25%" and row.restRight.text=="50%")
X.Set("numbers",false);render(row);assert(not row.xpLeft.shown and not row.restRight.shown)
X.Set("immersive",true);row.xp.v=999;render(row);assert(row.xp.v==999)
assert(p:find("local tickH,xpH=0,(HB.XPSettings and HB.XPSettings.PartyVisible() and 12 or 0)",1,true))
assert(p:find("local square=hpH+manaH+castH+3+(xpH>0 and xpH+2 or 0)",1,true))
assert(p:find("r.xpTrack:SetShown(xpH>0)",1,true))
local ui=assert(io.open(root.."/ConfigUI.lua"));local s=ui:read("*a");ui:close()
assert(s:find('action("OPEN XP SETTINGS"',1,true) and s:find('function HB.OpenXPSettings()',1,true))
print("XP native size/restore, visibility, chat, reputation isolation, character isolation, combat guard, old party XP/rested renderer and UI route PASS")
