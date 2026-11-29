local dir=arg[1]
local sent,events,hooks={},{},{}
local team={id="a",name="A",slots={{guid="G1"},{guid="G2"},{guid="G3"},{guid="G4"},{guid="G5"}}}
local names={G1="Mael Ashgrove",G2="Lyra Ashgrove",G3="Elya Ashgrove",G4="Nyra Ashgrove",G5="Ayla Ashgrove"}
local units={player="G1",party1="G5",party2="G2",party3="G3",party4="G4"}
HaploBox={TeamPlanner={Active=function() return team end,Select=function() end,Save=function() end,Delete=function() end},
 CharacterManagement={GetCharacter=function(g) return {guid=g,name=names[g],class="DRUID",level=28} end},
 CharacterRegistry={},TeamManagement={ResolvePartyMember=function(n) for g,name in pairs(names) do if name==n then return {guid=g} end end end}}
function CreateFrame() return {RegisterEvent=function(_,e) events[e]=true end,SetScript=function(self,k,f) self[k]=f end} end
function UnitGUID(u) return units[u] end
function UnitName(u) return names[units[u]] end
function UnitIsConnected(u) return units[u]~=nil end
function GetServerTime() return 100 end
function GetTime() return 1 end
function IsInGroup() return true end
function IsInRaid() return false end
function hooksecurefunc(t,k,f) hooks[k]=f end
C_ChatInfo={RegisterAddonMessagePrefix=function(p) assert(p=="HBPG2") end,SendAddonMessage=function(p,m,c) sent[#sent+1]=m end}
C_Timer={After=function(_,f) f() end,NewTicker=function() error("Ticker forbidden") end}
local ranks={Mining=113,Engineering=150,Cooking=150,Fishing=110,["First Aid"]=150}
local professionNames={"Mining","Engineering","Cooking","Fishing","First Aid"}
function GetProfessions() return 1,2,nil,3,4,5 end
function GetProfessionInfo(i) local n=professionNames[i];return n,nil,ranks[n],150,nil,nil,nil end
dofile(dir.."/ProfessionGuide/Data.lua")
dofile(dir.."/ProfessionGuide/Core.lua")
local P=HaploBoxProfessionGuide
assert(#P.ORDER==12 and P.ORDER[1]=="FISH" and P.ORDER[2]=="COOK" and P.ORDER[3]=="FA")
local function event(e,...) P.events.OnEvent(P.events,e,...) end
event("PLAYER_LOGIN")
assert(P.GetProfessionSkills("G1").skills.FISH.skill==110)
assert(HaploBox.CharacterRegistry.GetProfessionSkills("G1").skills.FA.skill==150)
assert(#P.GetRows("FISH")==5 and #P.GetRows("MIN")==1)
assert(P.GetRows("FISH")[2].guid=="G2" and P.GetRows("FISH")[5].guid=="G5")
event("CHAT_MSG_ADDON","HBPG2","S|MIN:112:150,FISH:69:150","PARTY",names.G5)
assert(#P.GetRows("MIN")==2 and P.GetRows("MIN")[2].guid=="G5")
assert(P.Lowest("MIN").guid=="G5" and P.Lowest("FISH").guid=="G5")
event("CHAT_MSG_ADDON","HBPG2","S|MIN:1:150","GUILD",names.G5)
assert(P.GetProfessionSkills("G5").skills.MIN.skill==112)
event("CHAT_MSG_ADDON","HBPG2","S|MIN:1:150,MIN:2:150","PARTY",names.G5)
assert(P.GetProfessionSkills("G5").skills.MIN.skill==112)
ranks.Mining=114
event("SKILL_LINES_CHANGED")
assert(P.GetProfessionSkills("G1").skills.MIN.skill==114 and sent[#sent]:find("MIN:114:150",1,true))
local n=#sent;event("SKILL_LINES_CHANGED");assert(#sent==n)
units.party1=nil;event("GROUP_ROSTER_UPDATE")
assert(P.GetProfessionSkills("G5").status=="cached")
team={id="b",name="B",slots={{guid="G1"},{guid="G2"}}};hooks.Select()
assert(#P.GetRows("FISH")==2 and #P.GetRows("MIN")==1)
assert(#P.GetRows("LW")==0)
team=nil;hooks.Delete();assert(#P.GetRows("FISH")==0)
print("Profession core mocked tests PASS")
