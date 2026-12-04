local root=assert(arg[1])
local group,raid,leader=true,false,"player"
local p={state="party",leader={unit="player"}}
HaploBox={TeamManagement={GetActiveTeam=function() p.leader={unit=leader};return p end}}
local HB=HaploBox
function IsInGroup()return group end
function IsInRaid()return raid end
local rows={{guid="g1",name="A",class="DRUID"},{guid="g2",name="B",class="PRIEST"}}
local party={id="live:g1:g2",leader="g1",rows=rows}
HB.UniversalTeam={LiveParty=function() return party end,SoloProfessionTeam=function()return {id="solo:g1"},{rows[1]}end}
HB.TeamManagement.ResolvePartyMember=function(s)
    if s=="Actual-Realm" then return {unit="party1",guid="g2",name="B",trusted=true} end
    if s=="Guest" then return {unit="party2",guid="g3",name="B",trusted=false} end
end
assert(loadfile(root.."/MenuAccess.lua"))()
local M=HB.MenuAccess
assert(M.CanOpenLeaderMenu(),"any actual leader can open")
leader="party3";assert(not M.CanOpenLeaderMenu(),"follower cannot open leader menu")
leader="player";p.state="pending";assert(not M.CanOpenLeaderMenu());p.state="party"
raid=true;assert(not M.CanOpenLeaderMenu());raid=false
group=false;assert(M.CanOpenLeaderMenu(),"solo");group=true
local function canonical(n)return n end
local allowed={A=true,B=true}
assert(not M.LegacyLootContext(canonical,"A",allowed),"mixed group must not use legacy scores")
rows[2].class="DRUID";assert(M.LegacyLootContext(canonical,"A",allowed)=="live:g1:g2|g1")
party.leader="g2";assert(not M.LegacyLootContext(canonical,"A",allowed),"old legacy scan must not run with a changed leader")
assert(M.LegacyLootContext(canonical,"B",allowed)=="live:g1:g2|g2","context depends on supplied legacy engine")
party.leader="g1";rows[2].name="A";assert(not M.LegacyLootContext(canonical,"A",allowed),"ambiguous aliases")
rows[2].name="B"
assert(M.LegacySender("Actual-Realm",canonical,allowed)=="B")
assert(not M.LegacySender("Guest",canonical,allowed))
assert(not M.LegacySender("B",canonical,allowed))
local f=assert(io.open(root.."/LootPlanner.lua"));local s=f:read("*a");f:close()
local fn=assert(s:match("(function HB.ToggleLootPlanner%(%).-)\n%-%- HF26%.20%.13"))
local seen=0
local frame={shown=false,Show=function(self)self.shown=true;seen=seen+1 end,Hide=function(self)self.shown=false end,IsShown=function(self)return self.shown end}
HB.DungeonBiSView={RefreshAccess=function()end,IsBrowse=function()return true end}
HB.WindowManager={Open=function()end}
local setup=[[
local HB,frame=...
local function say()end
local function makeUI() error("Unexpected frame creation") end
]]
assert(loadstring(setup..fn.."\nreturn HB.ToggleLootPlanner"))(HB,frame)
HB.ToggleLootPlanner();assert(frame.shown and seen==1)
HB.ToggleLootPlanner();assert(not frame.shown)
leader="party1";HB.ToggleLootPlanner();assert(not frame.shown)
leader="player"
local entries=assert(s:match("(function HB.DungeonBiSEntriesForView%(%).-)\nlocal ICON_TANK"))
local setup2=[[
local HB=...
local chosen={id="d"}
local function state() return {} end
local function bossesFor()return {{index=1,name="Boss"}}end
local function rawDrops()return {123,456}end
]]
assert(loadstring(setup2..entries.."\nreturn HB.DungeonBiSEntriesForView"))(HB)
local r=HB.DungeonBiSEntriesForView()
assert(#r==3 and r[1].heading=="Boss" and r[2].id==123 and r[2].unranked and r[2].browse and not r[2].need)
assert(s:find('if HB.DungeonBiSView.IsBrowse() or allScan and allScan.running then b:Disable()',1,true))
assert(s:find('if HB.DungeonBiSView.IsBrowse() or allScan and allScan.running then\n        runScanButton:Disable()',1,true))
assert(s:find('function HB.OpenDungeonBiSRun(d)\n    if not d or not HB.MenuAccess.CanOpenLeaderMenu()',1,true))
assert(s:find('function HB.ToggleDungeonRunGuide()\n    if not HB.MenuAccess.CanOpenLeaderMenu()',1,true))
assert(s:find('if HB.DungeonBiSView.IsBrowse() then return "NOSCALE"',1,true))
assert(s:find('wipe(batch.sendQueue);wipe(pendingCache);wipe(scans);wipe(best)',1,true))
print("Leader/solo/follower/raid/pending, mixed roster fence, sender trust, native menu toggle, unscored drops, scan disable and reset PASS")
