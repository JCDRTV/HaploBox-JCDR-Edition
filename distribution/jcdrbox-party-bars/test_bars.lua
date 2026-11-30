local dir=arg[1]
local f=assert(io.open(dir.."/Party.lua"));local p=f:read("*a");f:close()
local geom=assert(p:match("(local function geometry%(%)%s*.-)\nlocal function sizeRow"))
local baseH=86
local g=assert(loadstring("local baseH=...;local rowW=function()return 320 end;local rowH=function()return baseH end;local BASE_HEADER=18\n"..geom.."\nreturn geometry"))
for h=60,110 do
    local W,H,header,hp,mana,xp,square,actual,_,tick,cast=g(h)()
    local inner=math.max(40,h-18-8)
    local oldHP=math.max(19,math.floor(inner*.44+.5))+3
    local oldMana=math.max(12,math.floor(inner*.29+.5))
    local oldCast=math.max(7,math.min(oldMana-4,math.floor(inner*.14+.5)))
    assert(hp==oldHP+7 and xp==12 and tick==0)
    assert(mana==oldMana and cast==oldCast)
    assert(square==oldHP+oldMana+oldCast+3+15+6 and actual==29+square+3)
end
local fn=assert(p:match("(local function fiveSRPosition.-)\nfunction HB.ReceivePulse"))
local now,connected,dead,exists=100,true,false,true
local HB={Norm=function(x)return x end}
local starts={}
local env=[[
local HB,fiveSRAt,clock,connection,death,exist=...
local function GetTime()return clock()end
local function UnitExists()return exist()end
local function UnitIsConnected()return connection()end
local function UnitIsDeadOrGhost()return death()end
local function safe(f,u)return f(u)end
]]
local pos,update=assert(loadstring(env.."\n"..fn.."\nreturn fiveSRPosition,updateFiveSR"))(HB,starts,function()return now end,function()return connected end,function()return dead end,function()return exists end)
assert(pos(nil,100,100,5)==nil and pos(100,99,100,5)==nil)
assert(pos(100,100,100,5)==2 and pos(100,102.5,100,5)==47.5)
assert(pos(100,105,100,5)==nil)
local marker={}
function marker:Hide()self.visible=false end
function marker:Show()self.visible=true end
function marker:ClearAllPoints()end
function marker:SetPoint(a,b,c,x,y)self.x=x end
function marker:GetWidth()return 5 end
local row={name="Nyra",unit="party1",power={GetWidth=function()return 100 end},fiveSR=marker}
update(row);assert(not marker.visible)
starts.Nyra=100;update(row);assert(marker.visible and marker.x==2)
now=102.5;update(row);assert(marker.x==47.5)
starts.Nyra=102.5;update(row);assert(marker.x==2)
now=107.5;update(row);assert(not marker.visible and not starts.Nyra)
starts.Nyra=now;connected=false;update(row);assert(not marker.visible and not starts.Nyra)
connected=true;dead=true;starts.Nyra=now;update(row);assert(not marker.visible and not starts.Nyra)
dead=false;exists=false;starts.Nyra=now;update(row);assert(not marker.visible and not starts.Nyra)
assert(p:find('r.castBar:SetPoint("TOPLEFT",r.power,"BOTTOMLEFT",0,-1)',1,true))
assert(p:find('r.health:SetStatusBarColor(1.0,0.49,0.12)',1,true))
assert(p:find('r.health:SetValue(h)',1,true))
assert(p:find('HB.UpdateIncomingHealBar(r.incomingHeal,u,m)',1,true))
assert(p:find('UnitHealthPercent(u, true, CurveConstants.ScaleTo100)',1,true))
assert(p:find('r.xpRested:SetValue(math.min(maximum, current + rested))',1,true))
print("Party bars: all 51 row heights unchanged; 5SR left/mid/reset/expiry/disconnect/death, native health/prediction and XP layering retained PASS")
