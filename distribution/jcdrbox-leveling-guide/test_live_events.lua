local path=arg[1]
local V=dofile(path.."/LiveEvents.lua")
local Q=dofile(path.."/QuestState.lua")
local HB={}
local registered,script,reports,refresh={},nil,{},0
local active={id="a",kind="LEVEL",level=10}
local M={QuestState=Q,LiveRuntime={attach=function(h)
    h.LevelingGuide={Refresh=function()refresh=refresh+1 end,
        CurrentStep=function()return active end,Report=function(id,done)reports[#reports+1]={id,done}end,
        SelectRoute=function()return true end}
    return true
end}}
local frame={RegisterEvent=function(_,e)registered[e]=true end,
    SetScript=function(_,name,fn)assert(name=="OnEvent");script=fn end}
assert(V.attach(HB,M,{level=function()return 10 end},function()return frame end))
assert(registered.QUEST_LOG_UPDATE and registered.UNIT_CONNECTION and registered.PLAYER_LOGIN)
assert(not registered.OnUpdate)
script(frame,"QUEST_LOG_UPDATE")
assert(refresh==1 and #reports==1 and reports[1][1]=="a" and reports[1][2])
active={id="b",kind="OBJECTIVE",questID=4}
HB.LevelingGuide.OnChanged("ACTIVE",2)
assert(#reports==2 and reports[2][1]=="b" and reports[2][2]==false)
active=nil;script(frame,"PLAYER_LOGIN");assert(#reports==2)
assert(not V.attach(HB,M,{},function()return frame end))
print("LG event-triggered objective evaluation PASS")

GetNormalizedRealmName=function()return "" end
GetRealmName=function()return "Forever EU" end
assert(V.native().realm()=="ForeverEU")
GetNormalizedRealmName=function()error("unsupported")end
assert(V.realm()=="ForeverEU")
GetRealmName=function()return nil end
UnitFullName=function()return "Player","Forever RP" end
assert(V.realm()=="ForeverRP")
UnitFullName=function()return "Player","" end
UnitName=function()return "Player","Forever PvP" end
assert(V.realm()=="ForeverPvP")
GetNormalizedRealmName=function()return "ActualRealm" end
assert(V.realm()=="ActualRealm")
print("LG native realm API fallback PASS")
