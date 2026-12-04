local root=assert(arg[1])
local guid="Player-A"
local combat=false
function UnitGUID()return guid end
function InCombatLockdown()return combat end
local frames={}
local function frame(parent)
    local f={parent=parent,width=140,height=140,scale=1,alpha=1,shown=true,level=5,strata="LOW",mouse=true,points={},children={}}
    if parent then parent.children[#parent.children+1]=f end
    function f:GetParent()return self.parent end
    function f:SetParent(p)self.parent=p end
    function f:SetSize(w,h)self.width=w;self.height=h end
    function f:GetWidth()return self.width end
    function f:GetHeight()return self.height end
    function f:SetScale(s)self.scale=s end
    function f:GetScale()return self.scale end
    function f:GetAlpha()return self.alpha end
    function f:SetAlpha(a)self.alpha=a end
    function f:IsShown()return self.shown end
    function f:Show()self.shown=true end
    function f:Hide()self.shown=false end
    function f:SetShown(v)self.shown=v end
    function f:SetPoint(...)self.points[#self.points+1]={...} end
    function f:ClearAllPoints()self.points={} end
    function f:GetNumPoints()return #self.points end
    function f:GetPoint(i)return unpack(self.points[i] or {})end
    function f:SetFrameLevel(v)self.level=v end
    function f:GetFrameLevel()return self.level end
    function f:SetFrameStrata(v)self.strata=v end
    function f:GetFrameStrata()return self.strata end
    function f:EnableMouse(v)self.mouse=v end
    function f:IsMouseEnabled()return self.mouse end
    function f:CreateTexture()return {SetAllPoints=function()end,SetPoint=function()end,SetColorTexture=function()end,SetTexture=function(_,v)self.texture=v end,SetTexCoord=function()end}end
    function f:RegisterEvent()end
    function f:SetScript(_,fn)self.event=fn end
    return f
end
function CreateFrame(_,_,parent)local f=frame(parent);frames[#frames+1]=f;return f end
UIParent=frame();UIParent:SetSize(1600,900)
local oldParent=frame(UIParent)
Minimap=frame(oldParent);Minimap:SetPoint("TOPRIGHT",oldParent,"TOPRIGHT",-12,-12);Minimap:SetScale(1.25)
local tracking={{name="Find Minerals",active=true,spellID=2580},{name="Find Herbs",active=false,spellID=2383}}
C_Minimap={GetNumTrackingTypes=function()return #tracking end,GetTrackingInfo=function(i)return tracking[i]end}
local skin=true
local reads=0
HaploBoxProfessionGuide={ReadMySkills=function()reads=reads+1;return skin and {SKIN={skill=1,cap=75}} or {} end}
HaploBox={db={miniHealMode=true,gatheringMapByGUID={[guid]=true}}}
local HB=HaploBox
assert(loadfile(root.."/GatheringPresentation.lua"))()
local events=frames[1]
assert(loadfile(root.."/GatheringMap.lua"))()
local G=HB.GatheringPresentation
assert(G.Get().scale==0 and G.Get().icons and G.Get().iconSize==52)
local t,ok=G.ReadTracking();assert(ok and t.MIN and not t.HERB)
assert(HB.ApplyGatheringMiniMap())
local size=math.floor(math.min(430,900*.5,1600*.255))
assert(Minimap.scale>2 and math.abs(Minimap.width*Minimap.scale-size)<.0001)
assert(math.abs(Minimap.points[1][4]*Minimap.scale-8)<.0001)
local overlay=frames[2]
assert(overlay.shown and overlay.children[1].shown and not overlay.children[2].shown and overlay.children[3].shown)
assert(not overlay.mouse and overlay.children[3].texture:find("ShortBlade",1,true))
assert(overlay.children[1].width==52 and overlay.children[3].height==52)
assert(G.Set("iconSize",64) and overlay.children[1].width==64 and overlay.children[3].height==64)
assert(G.Set("iconSize",999) and G.Get().iconSize==80)
assert(G.Set("iconSize",52))
HB.ApplyGatheringMiniMap();assert(reads==1,"do not scan skills per layout tick")
tracking[1].active=false;tracking[2].active=true
events.event(events,"MINIMAP_UPDATE_TRACKING")
assert(not overlay.children[1].shown and overlay.children[2].shown and overlay.children[3].shown)
skin=false;events.event(events,"SKILL_LINES_CHANGED")
assert(not overlay.children[3].shown)
assert(G.Set("scale",300) and Minimap.scale==3 and math.abs(Minimap.width*3-size)<.0001)
assert(G.Set("scale",100) and Minimap.scale==1 and Minimap.width==size)
assert(G.Set("icons",false) and not overlay.shown)
assert(G.Set("icons",true) and overlay.shown)
combat=true;assert(not G.Set("scale",200));assert(not HB.ApplyGatheringMiniMap());combat=false
HB.db.miniHealMode=false;assert(HB.RestoreGatheringMiniMap())
assert(Minimap.parent==oldParent and Minimap.scale==1.25 and Minimap.width==140 and Minimap.mouse and not overlay.shown)
assert(Minimap.points[1][1]=="TOPRIGHT" and Minimap.points[1][4]==-12)
guid="Player-B";assert(G.Get().scale==0 and G.Get().icons and G.Get().iconSize==52)
C_Minimap=nil
function GetNumTrackingTypes()return 2 end
function GetTrackingInfo(i) if i==1 then return "Minerais",nil,1,"spell",nil else return "Herbes",nil,true,"spell",nil end end
function GetSpellInfo(id)return id==2580 and "Minerais" or "Herbes" end
t,ok=G.ReadTracking();assert(ok and t.MIN and t.HERB)
function GetTrackingInfo(i)return "Unrelated",nil,true end
t=G.ReadTracking();assert(not t.MIN and not t.HERB)
print("Native map scaling, fixed footprint, restoration, modern and legacy tracking, Skinning, dynamic refresh and local settings PASS")
