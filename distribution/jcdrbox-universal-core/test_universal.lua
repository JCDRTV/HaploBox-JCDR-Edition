local root=assert(arg[1])
local group=true
local me="G2"
local roster={
 {unit="party1",guid="G1",name="A warrior",trusted=true,online=true,native="tank"},
 {unit="player",guid="G2",name="B priest",trusted=true,online=true,native="healer"},
 {unit="party2",guid="G3",name="C mage",trusted=true,online=true,native="dps"},
}
local leader=roster[2]
local classes={party1="WARRIOR",player="PRIEST",party2="MAGE"}
IsInGroup=function()return group end
IsInRaid=function()return false end
UnitGUID=function(u)for _,m in ipairs(roster) do if m.unit==u then return m.guid end end end
UnitClass=function(u)return classes[u],classes[u] end
UnitLevel=function()return 29 end
HaploBox={db={teamManagement={revoked={},roles={}}},UnitIdent=function(u)for _,m in ipairs(roster) do if m.unit==u then return m.name end end end,
 TeamManagement={GetActiveTeam=function()return {state="party",key="G1;G2;G3",leader=leader,members=roster}end},
 CharacterManagement={GetCharacter=function(g)return {guid=g,account="owned-"..g}end},
 TeamPlanner={Active=function()return {id="old-team",slots={{guid="OTHER",role="tank"}}}end}}
dofile(root.."/UniversalTeam.lua")
local U=HaploBox.UniversalTeam
local t,rows=U.LiveProfessionTeam()
assert(t.id=="live:G1:G2:G3" and #rows==3 and rows[2].class=="PRIEST" and rows[3].class=="MAGE")
assert(rows[1].role=="tank" and rows[2].role=="healer" and rows[3].level==29)
leader=roster[3]
local t2,rows2=U.LiveProfessionTeam()
assert(t2.id==t.id and rows2[1].guid==rows[1].guid)
HaploBox.db.teamManagement.revoked.G3=true
local blocked,empty=U.LiveProfessionTeam()
assert(blocked==nil and #empty==0,"revocation must block broadcast")
HaploBox.db.teamManagement.revoked.G3=nil
roster[3].trusted=false
HaploBox.CharacterManagement.GetCharacter=function(g)if g~="G3" then return {guid=g,account="owned-"..g} end end
assert(U.LiveProfessionTeam()==nil,"outsider must block broadcast")
roster[3].trusted=true
group=false
local solo,srows=U.SoloProfessionTeam()
assert(solo.id=="solo:G2" and #srows==1 and srows[1].class=="PRIEST")
local function read(n)local f=assert(io.open(root.."/"..n));local s=f:read("*a");f:close();return s end
local mini=read("MiniHeal.lua")
assert(mini:find("else r,g,b=teamColor(unit) end",1,true))
local fn=assert(mini:match("(local function teamColor%(unit%).-)local function knownTrue"))
RAID_CLASS_COLORS={PRIEST={r=1,g=1,b=1},MAGE={r=.25,g=.78,b=.92},WARRIOR={r=.78,g=.61,b=.43},DRUID={r=1,g=.49,b=.04}}
CUSTOM_CLASS_COLORS={PRIEST={r=.8,g=.9,b=1}}
local color=assert(loadstring("local NEUTRAL={.65,.68,.72}; local function plain(v)return v end\n"..fn.."\nreturn teamColor"))()
local r,g,b=color("player");assert(r==.8 and g==.9 and b==1)
r,g,b=color("party2");assert(r==.25 and g==.78 and b==.92)
classes.party2="DRUID";r,g,b=color("party2");assert(r==1 and g==.49 and b==.04)
classes.party2=nil;r,g,b=color("party2");assert(r==.65 and g==.68 and b==.72)
assert(read("ProfessionGuide/Core.lua"):find("return u.LiveProfessionTeam()",1,true))
assert(read("TeamManagement.lua"):find("own.account~=nil",1,true))
print("Universal live GUID roster, wrong saved team, mixed classes, leader transfer, solo, outsider/revocation and Mini class colors PASS")
