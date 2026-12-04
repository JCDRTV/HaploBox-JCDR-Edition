local root=assert(arg[1])
local who="Leader"
local combat=false
local leader="Leader"
local sent,events={},{}
function UnitGUID()return who end
function GetTime()return 100 end
function InCombatLockdown()return combat end
local function clone(t)local r={};for k,v in pairs(t)do r[k]=type(v)=="table" and clone(v) or v end;return r end
local function Hdb() return {ui={auraSize=26,hideBlizzardParty=false},inventory={autoRepair=true}} end
HaploBoxA4={db=Hdb(),PREFIX="HB4EX",Norm=function(n)return n end,Secret=function()return false end,
    AmLeader=function()return who==leader end,LeaderName=function()return leader end,
    Trusted=function(s)return s=="Leader" or s=="Follower" end,PartyUnits=function()return {"player","party1"}end,
    UnitName=function(u)return u=="player" and who or (who=="Leader" and "Follower" or "Leader") end,
    Print=function()end,After=function(_,fn)if _<1 then fn()end end,
    On=function(e,fn)events[e]=events[e] or {};table.insert(events[e],fn)end,OnReady=function()end}
local H=HaploBoxA4
local leaderDB={teamW=333,teamRowH=64,partyScale=1.2,teamFrame="hide",teamClassColors=false,hotMonitorEnabled=false,partyDebuffsEnabled=false,
    xpPresentation={Leader={blizzard=true,party=true,numbers=false,chat=false,immersive=false,custom=true,width=95,height=32}},
    gatheringPresentation={Leader={scale=250,icons=false,iconSize=76}},gatheringProgress={Leader={enabled=true,unlocked=true,collapsed=true,secondaryCollapsed=true,primaryCollapsed=true,scale=1.3,x=.2,y=.8}},
    gatheringMapByGUID={Leader=false},miniHealMode=false,boxMode=true,tradeEnabled=true,trustedMembers="do not send",
    quickMenuPos={.2,.3},hotMonitorPos={-30,180},windowManagement={QuickMenu={docked=false,scale=.85}},
    submenuLocks={XPSettings=false},submenuPositions={XPSettings={.3,.4}},quickMenuCollapsed={gathering=true},
    lootPlanner={advisorWidth=1100,runGuide={width=500,height=700,collapsed=true},personalData="keep local"},managementWindow={width=900,height=600,locked=true}}
local followerDB={teamW=250,miniHealMode=true,gatheringMapByGUID={Follower=true},boxMode=false,tradeEnabled=false,trustedMembers="local trust",
    xpPresentation={Follower={width=40},Other={width=50}},gatheringPresentation={Follower={iconSize=32}},gatheringProgress={Follower={enabled=false}},
    windowManagement={Other={scale=1}},submenuPositions={Other={.1,.1}},submenuLocks={Other=false},
    lootPlanner={personalData="local"},controlsOpen=true}
local PGleader={tooltipModifier="SHIFT",tooltipManagement={pawn=false},byGUID={Leader={skill=75}}}
local PGfollower={tooltipModifier="CTRL",tooltipManagement={},byGUID={Follower={skill=11}}}
HaploBoxProfessionGuide={db=PGleader}
local PG=HaploBoxProfessionGuide
local refresh=0
HaploBox={db=leaderDB,GetControlFractions=function()return .1,.2 end,GetBuffOverviewFractions=function()return .3,.4 end,
    SetControlFractions=function(x,y)HaploBox.db.controlsFrac={x,y}end,SetBuffOverviewFractions=function(x,y)HaploBox.db.buffOverviewPos={x,y}end,
    LayoutPartyFrame=function()refresh=refresh+1 end,
    XPSettings={Get=function()return HaploBox.db.xpPresentation[who] or {}end,PartyVisible=function()return false end,ApplyNative=function()refresh=refresh+1 end},
    GatheringPresentation={Get=function()return HaploBox.db.gatheringPresentation[who] or {}end},
    GatheringProgress={Get=function()return HaploBox.db.gatheringProgress[who] or {}end,Update=function()refresh=refresh+1 end},
    TooltipManagement={Enabled=function(k)local v=PG.db.tooltipManagement[k];if v==nil then return true end;return v end}}
local HB=HaploBox
HB.MiniAdvanced={Get=function()return {xpSpace=true,cast=false,swing=true,nodesOnly=true}end,Refresh=function()refresh=refresh+1 end}
dofile(root.."/Alpha4/Sync.lua")
dofile(root.."/UISync.lua")
local U=HB.UISync
local data=assert(U.Encode())
assert(U.Decode(data:gsub(';M.collapsed=1','')).M.collapsed==false)
assert(U.Decode(data).M.collapsed==true)
assert(U.Decode(data).M.secondaryCollapsed==true and U.Decode(data).M.primaryCollapsed==true)
assert(U.Decode(data:gsub(';M.primaryCollapsed=1','')).M.primaryCollapsed==false)
assert(U.Decode(data:gsub(";M.secondaryCollapsed=1","")).M.secondaryCollapsed==false)
assert(U.Decode(data) and not data:find("local trust",1,true) and not data:find("Leader",1,true))
assert(not U.Decode(data..";X.width=10") and not U.Decode(data:gsub("X.width=95","X.width=999")))
assert(not U.Decode(data:gsub(";X.height=32","")) and not U.Decode(data..";Q.Bad.x=0.1"))
assert(not U.Decode(data..";B.boxMode=1"))
H.SendTo=function(target,kind,body)sent[#sent+1]={target,kind,body};return true end
assert(H.ShareUI())
local packets=clone(sent)
assert(#packets>1)
for _,a in ipairs(packets) do assert(a[2]=="CFG" and #a[3]<240)end
who="Follower";HB.db=followerDB;PG.db=PGfollower;H.db=Hdb()
local function receive(sender,kind,body)
    for _,fn in ipairs(events.CHAT_MSG_ADDON)do fn(H.PREFIX,"1|"..kind.."|"..body,"WHISPER",sender)end
end
local function verify()
    assert(HB.db.xpPresentation.Follower.width==95 and HB.db.xpPresentation.Follower.height==32 and HB.db.xpPresentation.Follower.custom)
    assert(HB.db.xpPresentation.Other.width==50 and not HB.db.xpPresentation.Leader)
    assert(HB.db.gatheringPresentation.Follower.iconSize==76 and not HB.db.gatheringPresentation.Follower.icons)
    assert(HB.db.gatheringProgress.Follower.scale==1.3 and HB.db.gatheringProgress.Follower.enabled==false and HB.db.gatheringProgress.Follower.collapsed and HB.db.gatheringProgress.Follower.secondaryCollapsed and HB.db.gatheringProgress.Follower.primaryCollapsed)
    assert(HB.db.miniHealMode and HB.db.gatheringMapByGUID.Follower and not HB.db.boxMode and not HB.db.tradeEnabled and HB.db.trustedMembers=="local trust")
    assert(HB.db.controlsOpen and HB.db.lootPlanner.personalData=="local" and PG.db.byGUID.Follower.skill==11)
    assert(HB.db.miniAdvanced.Follower.nodesOnly and not HB.db.miniAdvanced.Follower.cast)
    assert(HB.db.teamW==333 and not HB.db.partyDebuffsEnabled and HB.db.windowManagement.QuickMenu.scale==.85)
    assert(HB.db.submenuPositions.XPSettings[1]==.3 and HB.db.submenuLocks.XPSettings==false and HB.db.quickMenuCollapsed.gathering)
    assert(PG.db.tooltipModifier=="SHIFT" and not PG.db.tooltipManagement.pawn)
    assert(HB.db.managementWindow.width==900 and HB.db.lootPlanner.runGuide.collapsed)
end
combat=true
for _,a in ipairs(packets) do receive("Leader",a[2],a[3])end
assert(HB.db.xpPresentation.Follower.width==40 and sent[#sent][3]:match(",WAIT$"))
combat=false
for _,fn in ipairs(events.PLAYER_REGEN_ENABLED)do fn()end
verify();assert(sent[#sent][3]:match(",OK$") and refresh>=3)
assert(U.Apply(data:gsub("X.width=95","X.width=999"))=="BAD")
assert(HB.db.xpPresentation.Follower.width==95)
print("Actual chunked CFG v3 sender/receiver, combat deferral, strict validation, recipient GUID mapping, private/gameplay isolation, all UI domains PASS")
