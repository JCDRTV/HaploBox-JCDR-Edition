local root=assert(arg[1])
dofile(root.."/ProfessionGuide/Data.lua")
dofile(root.."/ProfessionGuide/Materials.lua")
dofile(root.."/ProfessionGuide/Advisor.lua")
local P=HaploBoxProfessionGuide
local T=P.TooltipAdvisor
local roster={{guid="G1",name="Mael Ashgrove",class="DRUID"},{guid="G2",name="Nyra Ashgrove",class="DRUID"},{guid="G3",name="Unknown",class="MAGE"}}
local team={id="a"}
local skills={G1={MIN={skill=80,cap=150}},G2={MIN={skill=113,cap=150}}}
function UnitGUID() return "G1" end
local scans=0
P.GetActiveTeam=function() return team,roster end
P.GetProfessionSkills=function(g) return skills[g] and {skills=skills[g]} end
P.ReadMySkills=function() scans=scans+1;return skills.G1 end
P.db={}
T.RefreshLocal()
local iron=T.Query("Iron Ore")
assert(#iron==2 and iron[1].name=="Mael" and iron[2].name=="Nyra")
assert(T.RangeText(iron[1].ranges)=="125-138")
assert(T.Query("Copper Ore")[1].name=="Mael")
assert(T.Query("Not a material")==nil)
local before=scans
for i=1,100 do assert(T.Query("IRON ORE")) end
assert(scans==before)
skills.G1={MIN={skill=138,cap=150}}
T.RefreshLocal()
assert(#T.Query("Iron Ore")==1 and T.Query("Iron Ore")[1].name=="Nyra")
skills.G2.MIN.skill=138;T.Rebuild()
assert(T.Query("Iron Ore")==nil)
skills.G1={BS={skill=1,cap=75}};T.RefreshLocal()
assert(T.Query("Iron Ore")[1].profession=="Blacksmithing")
team=nil;T.Rebuild();assert(not T.Query("Iron Ore"))
team={id="a"};skills.G1={MIN={skill=80,cap=150}};skills.G2.MIN.skill=100;T.RefreshLocal()
assert(not T.SetModifier("ALT"));assert(T.SetModifier("SHIFT"));assert(T.SetModifier("CTRL"))
-- Simulate both actual tooltip event surfaces. All work is local.
local ctrl,shift=false,false
function IsControlKeyDown() return ctrl end
function IsShiftKeyDown() return shift end
function IsAltKeyDown() return false end
local function noop()end
local detail
local function widget()
    local f={shown=false,lines={},scripts={},hooks={},value=""}
    for _,k in ipairs({"SetFrameStrata","EnableMouse","SetClampedToScreen","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetPoint","ClearAllPoints","SetJustifyH","SetJustifyV","SetTextColor","SetWidth","SetHeight"}) do f[k]=noop end
    function f:SetText(s) self.value=s end
    function f:GetText() return self.value end
    function f:GetStringHeight()return 14 end
    function f:CreateFontString() local l=widget();self.fontstrings=self.fontstrings or {};self.fontstrings[#self.fontstrings+1]=l;return l end
    function f:Show()self.shown=true end
    function f:Hide()self.shown=false end
    function f:IsShown()return self.shown end
    function f:RegisterEvent()end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:HookScript(k,fn)self.hooks[k]=fn end
    return f
end
UIParent=widget()
CreateFrame=function(_,_,parent) local f=widget();if parent then detail=f end;return f end
GameTooltip=widget()
GameTooltip.shown=true
GameTooltip.name="Iron Ore"
function GameTooltip:GetItem() return self.name,"|Hitem:2772|h["..self.name.."]|h" end
function GameTooltip:GetName()return "GameTooltip" end
function GameTooltip:NumLines()return #self.lines end
function GameTooltip:AddLine(s) local l=widget();l:SetText(s);self.lines[#self.lines+1]=l;_G["GameTooltipTextLeft"..#self.lines]=l end
function GameTooltip:GetWidth()return 240 end
function GameTooltip:GetBottom()return 500 end
function GameTooltip:Show()error("must not rebuild original tooltip")end
RAID_CLASS_COLORS={DRUID={r=1,g=.5,b=0}}
Enum={TooltipDataType={Item=1,Unit=2,Spell=3}}
local callbacks={}
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn)callbacks[kind]=fn end}
SlashCmdList={}
P.RequestSync=function()error("hover must not sync")end
P.SendInventoryMessage=P.RequestSync
C_ChatInfo={SendAddonMessage=P.RequestSync}
dofile(root.."/ProfessionGuide/Tooltip.lua")
T.events.scripts.OnEvent(nil,"PLAYER_LOGIN")
callbacks[1](GameTooltip,{id=2772})
assert(#GameTooltip.lines==1 and GameTooltip.lines[1].value:find("KEEP"))
assert(not detail or not detail.shown)
GameTooltip.hooks.OnTooltipSetItem(GameTooltip)
assert(#GameTooltip.lines==1,"duplicate hooks added duplicate KEEP")
ctrl=true;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL")
assert(detail and detail.shown and #detail.lines==2)
assert(detail.lines[1].value:find("Mael") and detail.lines[1].value:find("125%-138"))
assert(detail.lines[2].value:find("Nyra"))
ctrl=false;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL")
assert(not detail.shown and #GameTooltip.lines==1)
ctrl=true;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL");assert(detail.shown)
GameTooltip.hooks.OnTooltipCleared(GameTooltip);GameTooltip.lines={}
GameTooltip.name="Not a material";callbacks[1](GameTooltip,{id=1})
assert(not detail.shown and #GameTooltip.lines==0)
GameTooltip.name="Iron Ore";callbacks[1](GameTooltip,{id=2772})
assert(detail.shown and #GameTooltip.lines==1)
callbacks[2](GameTooltip,{})
assert(not detail.shown)
GameTooltip.hooks.OnHide(GameTooltip);assert(not detail.shown)
assert(scans==before+3)
print("Profession Tooltip PASS: local index, direct and indirect need, source smelting, skill/team removal, dual tooltip dedupe, CTRL hold/release, no rescan/network on hover")
