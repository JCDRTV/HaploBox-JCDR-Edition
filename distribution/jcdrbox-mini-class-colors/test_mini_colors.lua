local f=assert(io.open(arg[1].."/MiniHeal.lua","r"))
local code=f:read("*a");f:close()
local cut=assert(code:find("-- HF17 MIN%-06:"))
HaploBox={db={teamClassColors=true}}
local classes={player="DRUID",party1="PRIEST",party2="WARLOCK",party3="MAGE",party4="HUNTER"}
local colors={DRUID={r=1,g=.49,b=.04},PRIEST={r=1,g=1,b=1},
WARLOCK={r=.53,g=.53,b=.93},MAGE={r=.25,g=.78,b=.92},HUNTER={r=.67,g=.83,b=.45}}
RAID_CLASS_COLORS=colors
C_ClassColor={GetClassColor=function(c)return colors[c] end}
UnitClass=function(u)return classes[u],classes[u] end
UnitExists=function()return true end
UnitIsConnected=function()return true end
UnitIsDeadOrGhost=function()return false end
UnitInRange=function()return true,true end
UnitHealth=function()return 100 end
UnitHealthMax=function()return 100 end
local paint=assert(loadstring(code:sub(1,cut-1).."\nreturn paint"))()
local function widget()
    return {SetColorTexture=function()end,SetValue=function(s,v)s.value=v end,
        SetStatusBarColor=function(s,r,g,b)s.color={r,g,b}end,
        SetAlpha=function(s,v)s.alpha=v end,SetMinMaxValues=function()end,
        SetTexture=function()end,SetVertexColor=function()end,Show=function()end,Hide=function()end}
end
local function slot(u,kind)return {active=true,unit=u,kind=kind or "party",bar=widget(),bg=widget(),icon=widget()} end
local function same(a,r,g,b)assert(a[1]==r and a[2]==g and a[3]==b)end
for u,c in pairs(classes) do local s=slot(u,u=="player" and "self" or "party");paint(s);local x=colors[c];same(s.bar.color,x.r,x.g,x.b)end
local target=slot("party1","target");paint(target);same(target.bar.color,.95,.17,.13)
local s=slot("party1");HaploBox.db.teamClassColors=false;paint(s);same(s.bar.color,1,.49,.04)
HaploBox.db.teamClassColors=true;C_ClassColor.GetClassColor=function()error("not supported")end
paint(s);same(s.bar.color,1,1,1)
CUSTOM_CLASS_COLORS={MAGE={r=.1,g=.2,b=.3}};s=slot("party3");paint(s);same(s.bar.color,.1,.2,.3)
CUSTOM_CLASS_COLORS={};s=slot("party4");paint(s);same(s.bar.color,.67,.83,.45)
UnitInRange=function()return false,true end;paint(s);assert(s.bar.alpha==.37);same(s.bar.color,.67,.83,.45)
UnitIsDeadOrGhost=function()return true end;paint(s);same(s.bar.color,.07,.075,.08);assert(s.bar.value==0)
UnitIsDeadOrGhost=function()return false end;UnitIsConnected=function()return false end;paint(s);same(s.bar.color,.07,.075,.08)
print("MINI mixed class colors, target, preference, fallbacks and states PASS")
