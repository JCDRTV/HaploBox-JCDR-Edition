local root=assert(arg[1])
HaploBoxProfessionGuide=nil
dofile(root.."/ProfessionGuide/Data.lua")
dofile(root.."/ProfessionGuide/Materials.lua")
dofile(root.."/ProfessionGuide/Inventory.lua")
local P=HaploBoxProfessionGuide
local I=P.Inventory
local M=P.Materials
local team={id="a",name="A"}
local rows={{guid="G1"},{guid="G2"}}
P.GetActiveTeam=function() return team,rows end
P.db={}
local sent={}
P.SendInventoryMessage=function(m) assert(#m<=250);sent[#sent+1]=m end
function UnitGUID() return "G1" end
function GetServerTime() return 100 end
local reads=0
local data={bags={{{itemID=2840,itemLink="|Hitem:2840|h[Copper Bar]|h",itemCount=10},
 {itemID=2770,itemLink="|Hitem:2770|h[Copper Ore]|h",itemCount=3},
 {itemID=2841,itemLink="|Hitem:2841|h[Bronze Bar]|h",itemCount=20},
 {itemID=2771,itemLink="|Hitem:2771|h[Tin Ore]|h",itemCount=9,isBound=true}}},
 bank={{{itemID=2770,itemLink="|Hitem:2770|h[Copper Ore]|h",itemCount=90}}}}
Syndicator={API={IsReady=function() return true end,GetCurrentCharacter=function() return "Mael-Forever" end,
GetCharacter=function(k) assert(k=="Mael-Forever");reads=reads+1;return data end}}
local step={from=100,to=110,crafts=20,materials={{item="Bronze Bar",count=55}}}
assert(reads==0 and #sent==0)
assert(I.Sync(step)==false and reads==0)
local snapshot=I.ReadLocal()
assert(snapshot.bags["Copper Bar"]==10 and snapshot.bags["Tin Ore"]==nil)
assert(snapshot.bank["Copper Ore"]==90 and snapshot.bankStatus=="cached")
assert(I.Open(step) and reads==2 and #sent==1)
assert(not I.Open(step) and reads==2 and #sent==1)
assert(I.Stock(step)==nil)
local id=I.round.id
local function packet(round,bag,bank)
    local list={}
    for _,name in ipairs(round.groups[1]) do list[#list+1]=(bag[name] or 0)..","..(bank[name] or 0) end
    return "I|A|"..round.id.."|1|LC;"..table.concat(list,";")
end
local payload=packet(I.round,{["Bronze Bar"]=5,["Tin Ore"]=4},{["Tin Ore"]=8})
I.Receive("outsider",payload)
assert(I.Stock(step)==nil)
I.Receive("G2",payload)
local stock,status,detail=I.Stock(step)
assert(status=="cached" and stock["Bronze Bar"]==25 and stock["Copper Ore"]==3)
assert(detail["Copper Ore"].bank==90 and detail["Tin Ore"].bank==8)
local plan=M.Recalculate("BS",{guid="G1",skill={skill=100}},step,{goal=110},nil)
assert(plan.stockUsed["Bronze Bar"]==25 and plan.stockStatus=="cached")
assert(plan.raw["Copper Ore"]==2 and plan.raw["Tin Ore"]==11)
I.Receive("G2",payload)
assert(I.Stock(step)["Bronze Bar"]==25)
assert(#sent==1 and reads==2)
-- New generation: never combine old sender snapshots with fresh ones.
data.bags[1][3].itemCount=5
I.Sync(step)
assert(I.Stock(step)==nil and #sent==2 and reads==3)
I.Receive("G2",payload)
assert(I.Stock(step)==nil)
assert(I.Character("G2","Bronze Bar").bagStatus=="cached")
I.Receive("G2",packet(I.round,{["Bronze Bar"]=20},{}))
assert(I.Stock(step)["Bronze Bar"]==25)
-- Closing disables requests and live responses. Only cached per-character data remains.
I.Close()
assert(I.Stock(step)==nil and I.Character("G1","Bronze Bar").bagStatus=="cached")
assert(not I.Sync(step) and #sent==2)
-- Respond to an explicit trusted teammate request even when our own guide is closed.
I.Receive("G2","I|Q|G2-100-1|1|Bronze Bar;Copper Ore")
assert(#sent==3 and reads==4 and sent[3]:find("I|A|G2%-100%-1"))
I.Receive("G2","I|Q|G2-100-1|1|Bronze Bar;Copper Ore")
assert(#sent==3 and reads==4)
I.Receive("G2","I|Q|G1-100-2|1|Bronze Bar")
assert(#sent==3)
-- Missing addon / unavailable bank / unknown item names cannot be confirmed zero.
Syndicator=nil
assert(I.ReadLocal().bagStatus=="unknown")
assert(I.Open(step))
assert(I.Stock(step)==nil)
I.Close()
Syndicator={API={IsReady=function() return true end,GetCurrentCharacter=function() return "x" end,
GetCharacter=function() return {bags={{}},bank={}} end}}
local empty=I.ReadLocal()
assert(empty.bagStatus=="live" and empty.bankStatus=="unknown")
assert(next(empty.bags)==nil)
print("Syndicator mock PASS: read-only API, relevant items, unknown/cache, one-shot, no duplicate generation, trade-safe cached policy")
