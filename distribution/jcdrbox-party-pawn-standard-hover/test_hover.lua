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
local callbacks={}
TooltipDataProcessor={AddTooltipPostCall=function(k,f)callbacks[k]=f end}
dofile(root.."/LootHover.lua")
local function fire(e,...) event.scripts.OnEvent(event,e,...)end
fire("PLAYER_LOGIN")
assert(event.events.PLAYER_EQUIPMENT_CHANGED and event.events.BAG_UPDATE_DELAYED and not event.events.MODIFIER_STATE_CHANGED)
local function hover(id)
    if GameTooltip.hooks.OnTooltipCleared then GameTooltip.hooks.OnTooltipCleared(GameTooltip) end
    GameTooltip.lines={};GameTooltip.shown=true;setItem(id)
    callbacks[1](GameTooltip,{id=id,hyperlink=GameTooltip.link})
end
local function request(i)
    local m=sent[i or #sent]
    local seq,id,link,targets=m:match("^Q|(%d+)|(%d+)|(item:[%d:%-]+)|(.+)$")
    assert(seq,m)
    return seq,id,link,targets
end
local function reply(n,seq,id,code,pct,owned)
    fire("CHAT_MSG_ADDON","JBPWN38","R|Mael|"..seq.."|"..id.."|"..code.."|"..pct.."|1|25|PAWN_UI|"..(owned or "-"),"PARTY",n.."-Realm")
end
local function textContains(v)
    for _,r in ipairs(GameTooltip.lines)do
        if r.left.value and r.left.value:find(v,1,true) or r.right and r.right.value and r.right.value:find(v,1,true) then return true end
    end
    return false
end
hover(99);assert(#sent==0 and count==0)
hover(10);assert(count==1 and #sent==1)
local seq,id,link,targets=request()
assert(id=="10" and targets=="Lyra,Elya,Nyra,Ayla")
reply("Lyra",seq,id,"DOWN",-3.2)
reply("Elya",seq,id,"UP",8.6)
reply("Nyra",seq,id,"EQUAL",0,"E")
reply("Ayla",seq,id,"DOWN",-6.8,"B")
assert(textContains("+12.4%") and textContains("-3.2%") and textContains("0.0%"))
assert(textContains("(Equipped)") and textContains("(In Bag)"))
assert(GameTooltip.textures[1].shown and GameTooltip.textures[2].shown,"Mael arrow and Need dice")
GameTooltip:Hide()
hover(10);assert(count==1 and #sent==1,"same bag session cache")
assert(textContains("-3.2%"))
fire("CHAT_MSG_ADDON","JBPWN38","I|","PARTY","Lyra-Realm")
assert(#sent==2 and count==1)
local seq2,id2,_,target2=request()
assert(seq~=seq2 and target2=="Lyra")
reply("Lyra",seq,id,"UP",999)
assert(not textContains("+999.0%"),"stale response")
reply("Lyra",seq2,id2,"UP",9.1);assert(textContains("+9.1%"))
localPct=5.1
fire("PLAYER_EQUIPMENT_CHANGED",11)
assert(count==2 and #sent==2 and textContains("+5.1%"))
-- A real bag close drops the old scores; the next hover requests again.
bags:Hide();assert(not C.scope and not next(C.items))
bags:Show();hover(10)
assert(count==3 and #sent==3)
local seq3,id3=request()
reply("Lyra",seq3,id3,"DOWN",-4.1)
assert(textContains("-4.1%"))
-- Ignore an untrusted character with a similar first name.
fire("CHAT_MSG_ADDON","JBPWN38","I|","PARTY","Lyra-OtherRealm")
assert(#sent==3)
-- Serve targeted requests only; one dirty notification after a served result.
fire("CHAT_MSG_ADDON","JBPWN38","Q|400|10|item:10:0:0:1|Elya","PARTY","Lyra-Realm")
assert(#sent==3)
fire("CHAT_MSG_ADDON","JBPWN38","Q|401|10|item:10:0:0:1|Mael","PARTY","Lyra-Realm")
assert(#sent==4 and sent[4]:find("R|Lyra|401",1,true))
GameTooltip:Hide()
fire("PLAYER_EQUIPMENT_CHANGED",12)
assert(#sent==5 and sent[5]=="I|")
fire("BAG_UPDATE_DELAYED")
assert(#sent==5)
-- Local explicit bag and scale hook clears / invalidates without idle polling.
secure.CloseAllBags();assert(not next(C.items))
hover(10);assert(#sent==6)
GameTooltip:Hide();secure.PawnSetStatValue()
assert(not C.Get("item:10:0:0:1").Mael)
fire("GROUP_ROSTER_UPDATE");assert(not next(C.items))
-- Unrecognized bag root does not retain cache between distinct hovers.
item.parent=UIParent
hover(10);local n=#sent;GameTooltip:Hide();hover(10);assert(#sent==n+1)
print("Party Pawn standard hover PASS: equipment guard, trusted targeted requests, signed values, unchanged Need dice/location, bag scope, per-character invalidation, stale reply rejection, no idle traffic")

-- Run the signed helper extracted from the actual packaged evaluator.
local file=assert(io.open(root.."/LootPlanner.lua"))
local planner=file:read("*a");file:close()
local helper=assert(planner:match("(local function signedHoverNoUp%b().-)\nlocal function evaluate"))
local signed=assert(loadstring(helper.."\nreturn signedHoverNoUp"))()
local code,pct=signed(true,80,100);assert(code=="DOWN" and pct==-20)
code,pct=signed(true,100,100);assert(code=="EQUAL" and pct==0)
code,pct=signed(true,100,0);assert(code=="NOUP" and pct==0)
code,pct=signed(false,80,100);assert(code=="NOUP" and pct==0)
code,pct=signed(true,nil,100);assert(code=="NOUP" and pct==0)
assert(planner:find("return evaluate(id,exactItemString,true,true)",1,true))
print("Signed evaluator helper PASS: no fabricated downgrade for unknown reference and dungeon behavior remains opt-out")
