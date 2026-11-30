local root=assert(arg[1])
HaploBox={}
local HB=HaploBox
dofile(root.."/PartyPawnCache.lua")
local C=HB.PartyPawnCache
local rootA={}
C.Begin(rootA)
C.Put("item:10:0","Mael",{code="UP",pct=12})
C.Put("item:10:0","Lyra",{code="DOWN",pct=-20})
C.Put("item:10:0","Nyra",{code="UNCACHED"})
C.Put("item:10:1","Mael",{code="EQUAL",pct=0})
assert(C.Get("item:10:0").Lyra.pct==-20 and not C.Get("item:10:0").Nyra)
C.Invalidate("Mael")
assert(not C.Get("item:10:0").Mael and C.Get("item:10:0").Lyra)
assert(not C.Get("item:10:1").Mael)
C.Begin(rootA);assert(C.Get("item:10:0").Lyra)
C.Begin(nil);assert(not next(C.Get("item:10:0")))
C.Begin(rootA)
for i=1,130 do C.Put("item:"..i,"Mael",{code="UP",pct=i}) end
assert(#C.order==128 and not next(C.Get("item:1")))
C.Clear()
-- Actual UI and transport handlers using the exact packaged Lua.
local names={"Mael","Lyra","Elya","Nyra","Ayla"}
local guids={player="G1",party1="G2",party2="G3",party3="G4",party4="G5"}
local roster={}
for i,n in ipairs(names) do roster[i]={name=n.." Realm",guid="G"..i} end
HaploBoxProfessionGuide={GetActiveTeam=function()return {id="A"},roster end}
HB.TeamManagement={ResolvePartyMember=function(sender)
    for i,n in ipairs(names) do if sender==n.."-Realm" then return {guid="G"..i} end end
end}
function UnitGUID(u)return guids[u]end
function UnitName()return "Mael Realm" end
function UnitIsConnected()return true end
function IsInGroup()return true end
function IsInRaid()return false end
local sent={}
C_ChatInfo={RegisterAddonMessagePrefix=function()return true end,
    SendAddonMessage=function(prefix,msg,ch) assert(prefix=="JBPWN38");sent[#sent+1]=msg;return true end}
local count,localPct=0,12.4
HB.HaploLootEvaluateHoverItem=function(id,link)
    count=count+1
    return "UP",localPct,nil,1,25,nil,nil,"PAWN_UI"
end
C_Item={GetItemInfoInstant=function(id)return id,"",0,id==99 and "" or "INVTYPE_FINGER" end}
function GetInventoryItemLink()return nil end
SlashCmdList={}
local function noop()end
local function widget(name,parent)
    local f={shown=true, name=name,parent=parent,scripts={},hooks={},lines={},textures={}}
    for _,k in ipairs({"SetPoint","ClearAllPoints","SetSize","SetTexture","SetWidth","SetJustifyH","SetTextColor"}) do f[k]=noop end
    function f:GetName()return self.name end
    function f:GetParent()return self.parent end
    function f:GetOwner()return self.owner end
    function f:IsShown()return self.shown end
    function f:Show()self.shown=true;if self.hooks.OnShow then self.hooks.OnShow(self) end end
    function f:Hide()self.shown=false;if self.hooks.OnHide then self.hooks.OnHide(self) end end
    function f:HookScript(k,fn)self.hooks[k]=fn end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:RegisterEvent(k)self.events=self.events or {};self.events[k]=true end
    function f:SetText(s)self.value=s end
    function f:GetText()return self.value end
    function f:CreateTexture()local x=widget();self.textures[#self.textures+1]=x;return x end
    function f:NumLines()return #self.lines end
    function f:AddLine(left)
        local l=widget();l:SetText(left);self.lines[#self.lines+1]={left=l}
        _G[self.name.."TextLeft"..#self.lines]=l
    end
    function f:AddDoubleLine(left,right)
        self:AddLine(left)
        local r=widget();r:SetText(right);self.lines[#self.lines].right=r
        _G[self.name.."TextRight"..#self.lines]=r
    end
    function f:GetItem()return "Item",self.link end
    return f
end
UIParent=widget("UIParent")
local bags=widget("Baganator_CategoryViewBackpackViewFrame",UIParent)
local item=widget("ItemButton",bags)
local currentID=10
local function setItem(id)
    currentID=id;item.BGR={itemLink="|Hitem:"..id..":0:0:1|h[Test]|h",itemID=id}
    GameTooltip.link=item.BGR.itemLink
end
GameTooltip=widget("GameTooltip")
GameTooltip.owner=item
setItem(10)
local event
CreateFrame=function()event=widget();return event end
local secure={}
hooksecurefunc=function(a,b,c)
    if type(a)=="string" then secure[a]=b else secure[b]=c end
end
function CloseAllBags()end
function PawnSetStatValue()end
Enum={TooltipDataType={Item=1,Unit=2,Spell=3}}
local callbacks,registration={},{}
TooltipDataProcessor={AddTooltipPostCall=function(k,f)
    registration[k]=(registration[k] or 0)+1;callbacks[k]=f
end}

-- Integrate all three actual .40 renderers on a single mocked native tooltip.
dofile(root.."/LootHover.lua")
local pawnEvent=event
local PG=HaploBoxProfessionGuide
PG.db={}
local ctrl,shift=false,false
local modifier="CTRL"
local detail
local function detailsWidget()
    local f=widget()
    for _,k in ipairs({"SetFrameStrata","EnableMouse","SetClampedToScreen","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetJustifyV","SetHeight"}) do f[k]=noop end
    function f:GetStringHeight()return 14 end
    function f:CreateFontString() return detailsWidget() end
    return f
end
CreateFrame=function(_,_,parent)
    local f=detailsWidget()
    if parent then detail=f end
    return f
end
function GameTooltip:GetWidth()return 240 end
function GameTooltip:GetBottom()return 500 end
local T={}
PG.TooltipAdvisor=T
function T.Query(name)
    if name=="Test" then return {{name="Mael",class="DRUID",profession="Mining",ranges={}}} end
end
function T.RangeText()return "125-138" end
function T.ModifierDown() return modifier=="CTRL" and ctrl or modifier=="SHIFT" and shift end
function T.SetModifier(m) if m=="CTRL" or m=="SHIFT" then modifier=m;return true end end
local S={preview=true}
PG.TeamStock=S
local stockLookups=0
function S.Query(id)
    stockLookups=stockLookups+1
    return {rows={{name="Mael",class="DRUID",bags=4,bank=2},
        {name="Lyra",class="DRUID",bags=0,bank=nil}},bags=4,bank=nil}
end
function S.Sync()S.synced=true end
RAID_CLASS_COLORS={DRUID={r=1,g=.5,b=0}}
dofile(root.."/ProfessionGuide/Tooltip.lua")
dofile(root.."/ProfessionGuide/TeamStockTooltip.lua")
dofile(root.."/TooltipManagement.lua")
local C=HB.TooltipManagement
pawnEvent.scripts.OnEvent(pawnEvent,"PLAYER_LOGIN")
T.events.scripts.OnEvent(T.events,"PLAYER_LOGIN")
S.InstallTooltip()
C.Install()
assert(registration[1]==1 and registration[2]==1 and registration[3]==1,"one native callback per type")
local function hover(id)
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines={};GameTooltip.shown=true
    setItem(id);callbacks[1](GameTooltip,{id=id,hyperlink=GameTooltip.link})
end
local function countText(s)
    local n=0
    for _,r in ipairs(GameTooltip.lines)do
        if r.left.value and r.left.value:find(s,1,true) then n=n+1 end
    end
    return n
end
hover(10)
assert(count==1 and #sent==1,"one pawn request")
assert(countText("Party Pawn")==1 and countText("Team Inventory")==1 and countText("KEEP")==1)
local len=#GameTooltip.lines
GameTooltip.hooks.OnTooltipSetItem(GameTooltip)
assert(#GameTooltip.lines==len and #sent==1 and count==1,"duplicate data callbacks")
ctrl=true;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL")
assert(detail and detail.shown and detail.lines[1].value:find("125%-138"))
ctrl=false;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL")
assert(not detail.shown and #GameTooltip.lines==len and #sent==1)
-- settings are local and saved without modifying either external provider
assert(C.Set("pawn",false) and PG.db.tooltipManagement.pawn==false)
assert(not C.Set("invalid",true))
hover(10)
assert(countText("Party Pawn")==0 and countText("Team Inventory")==1 and countText("KEEP")==1)
assert(#sent==1,"disabled Pawn must not request")
C.Command("stock off");C.Command("keep off")
hover(10)
assert(#GameTooltip.lines==0)
ctrl=true;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL")
assert(detail.shown,"details independent of KEEP")
C.Command("details off");hover(10)
assert(not detail.shown and #GameTooltip.lines==0)
C.Command("reset");C.Command("modifier shift")
hover(99)
assert(countText("Party Pawn")==0,"no score for non-equipment")
assert(countText("Team Inventory")==1 and countText("KEEP")==1)
ctrl=true;shift=false;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LCTRL")
assert(not detail.shown)
shift=true;T.events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LSHIFT")
assert(detail.shown)
callbacks[2](GameTooltip,{})
assert(not detail.shown)
GameTooltip:Hide()
assert(not detail.shown)
C.Command("sync");assert(S.synced)
-- OnShow after hidden modern callback must allow the equipment renderer once.
C.Command("modifier ctrl")
shift=false;ctrl=false
hover(10)
assert(countText("Party Pawn")==1 and countText("Team Inventory")==1 and countText("KEEP")==1)
local before=#sent
GameTooltip.hooks.OnShow(GameTooltip)
assert(#sent==before and countText("Party Pawn")==1 and countText("KEEP")==1)
print("Central Tooltip PASS: actual Pawn, stock and KEEP adapters share one native dispatcher; duplicate hooks, settings, independent modifier, non-item guard, no new network and no forced rebuild")
