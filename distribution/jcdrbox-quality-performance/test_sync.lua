local dir=arg[1]
local sent,hooks={},{}
local scans=0
local names={G1="Mael Ashgrove",G2="Nyra Ashgrove",G3="Ayla Ashgrove"}
local units={player="G1",party1="G2",party2="G3"}
local team={id="a",name="A",slots={{guid="G1"},{guid="G2"},{guid="G3"}}}
HaploBox={TeamPlanner={Active=function()return team end,Select=function()end,Save=function()end,Delete=function()end},CharacterManagement={GetCharacter=function(g)return {name=names[g],class="DRUID"} end},CharacterRegistry={},TeamManagement={ResolvePartyMember=function(n)for g,name in pairs(names) do if name==n then return {guid=g} end end end}}
function CreateFrame()return {RegisterEvent=function()end,SetScript=function(s,k,f)s[k]=f end}end
function UnitGUID(u)return units[u] end
function UnitName(u)return names[units[u]] end
function UnitIsConnected(u)return units[u]~=nil end
function GetServerTime()return 100 end
function IsInGroup()return true end
function IsInRaid()return false end
function hooksecurefunc(t,k,f)hooks[k]=f end
C_ChatInfo={RegisterAddonMessagePrefix=function()end,SendAddonMessage=function(p,m,c)sent[#sent+1]=m end}
local deferred={}
C_Timer={After=function(_,f)deferred[#deferred+1]=f end,NewTicker=function()error("Ticker forbidden")end}
local function flush()local q=deferred;deferred={};for _,f in ipairs(q)do f()end end
local rank=113
function GetProfessions()scans=scans+1;return 1 end
function GetProfessionInfo()return "Mining",nil,rank,150,nil,nil,186 end
dofile(dir.."/ProfessionGuide/Data.lua")
dofile(dir.."/ProfessionGuide/Core.lua")
local P=HaploBoxProfessionGuide
local function event(e,...)P.events.OnEvent(P.events,e,...)end
local function msg(g,m)event("CHAT_MSG_ADDON",P.PREFIX,m,"PARTY",names[g])end
event("PLAYER_LOGIN");event("PLAYER_ENTERING_WORLD");event("SKILL_LINES_CHANGED");flush()
assert(scans==0 and #sent==0)
msg("G2","S|MIN:112:150");assert(not P.GetProfessionSkills("G2"))
P.SetViewOpen(true)
assert(scans==1 and sent[1]=="R|")
msg("G2","S|MIN:112:150,FISH:78:150")
assert(P.GetProfessionSkills("G2").status=="live" and #P.GetRows("MIN")==2 and #P.GetRows("FISH")==3)
P.SetViewOpen(false);assert(sent[#sent]=="X|" and P.GetProfessionSkills("G2").status=="cached")
local n=#sent;local old=scans
event("SKILL_LINES_CHANGED");event("GROUP_ROSTER_UPDATE");flush()
assert(#sent==n and scans==old)
msg("G2","R|");assert(scans==old+1 and sent[#sent]:find("MIN:113:150",1,true))
rank=114;event("SKILL_LINES_CHANGED");flush();assert(sent[#sent]:find("MIN:114:150",1,true))
msg("G3","R|");msg("G2","X|");rank=115;event("SKILL_LINES_CHANGED");flush();assert(sent[#sent]:find("MIN:115:150",1,true))
msg("G3","X|");n=#sent;old=scans;event("SKILL_LINES_CHANGED");flush();assert(#sent==n and scans==old)
msg("G2","R|");event("SKILL_LINES_CHANGED");msg("G2","X|");old=scans;flush();assert(scans==old)
msg("G2","R|");units.party1=nil;event("GROUP_ROSTER_UPDATE");n=#sent;old=scans;event("SKILL_LINES_CHANGED");flush();assert(#sent==n and scans==old)
P.SetViewOpen(true);assert(sent[#sent]=="R|");event("PLAYER_LOGOUT");assert(sent[#sent]=="X|")
print("Profession sync: idle silent, open request, close unsubscribe, multiple viewers, deferred cancellation, departure PASS")
