-- JB26.3.34 deterministic Lua 5.1 tests against the packaged addon.
local root = assert(arg[1])
HaploBoxProfessionGuide = nil
dofile(root .. "/ProfessionGuide/Data.lua")
dofile(root .. "/ProfessionGuide/Materials.lua")
local P = HaploBoxProfessionGuide
local M = assert(P.Materials)
local function eq(actual, expected, message)
    assert(actual == expected, (message or "mismatch") ..
        ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function plan(item, quantity, options)
    local p, err = M.ForOutput(item, quantity, options)
    assert(p, tostring(err))
    return p
end
local bronze = plan("Bronze Bar", 55)
eq(bronze.requested["Bronze Bar"], 55)
eq(bronze.crafts["Bronze Bar"], 28)
eq(bronze.produced["Bronze Bar"], 56)
eq(bronze.surplus["Bronze Bar"], 1)
eq(bronze.raw["Copper Ore"], 28)
eq(bronze.raw["Tin Ore"], 28)
eq(bronze.unresolved["Bronze Bar"], nil)
eq(bronze.stockStatus, "unknown")
eq(bronze.complete, true)
local merged = M.Compute({
    {item = "Bronze Bar", count = 30},
    {item = "Bronze Bar", count = 25},
})
eq(merged.crafts["Bronze Bar"], 28)
eq(merged.raw["Copper Ore"], 28)
eq(merged.raw["Tin Ore"], 28)
local stocked = plan("Bronze Bar", 55, {
    stock = {["Bronze Bar"] = 20, ["Copper Bar"] = 10, ["Copper Ore"] = 3,
             ["Tin Ore"] = 2},
    stockStatus = "live"
})
eq(stocked.stockStatus, "live")
eq(stocked.stockUsed["Bronze Bar"], 20)
eq(stocked.crafts["Bronze Bar"], 18)
eq(stocked.stockUsed["Copper Bar"], 10)
eq(stocked.crafts["Copper Bar"], 8)
eq(stocked.stockUsed["Copper Ore"], 3)
eq(stocked.raw["Copper Ore"], 5)
eq(stocked.raw["Tin Ore"], 16)
eq(stocked.surplus["Bronze Bar"], 1)
local steel = plan("Steel Bar", 2)
eq(steel.raw["Iron Ore"], 2)
eq(steel.raw["Coal"], 2)
eq(steel.crafts["Iron Bar"], 2)
local forever = plan("Azerothium Bar", 3)
eq(forever.raw.Pitchblende, 6)
eq(forever.raw.Coal, 3)
local unknown = plan("Unknown Crafted Example", 2)
eq(unknown.complete, false)
eq(unknown.unresolved["Unknown Crafted Example"], 2)
eq(unknown.raw["Unknown Crafted Example"], nil)
local bad, err = M.ForOutput("Bronze Bar", -1)
eq(bad, nil)
assert(type(err) == "string")
M.RECIPES["Cycle One"] = {output=1,ingredients={{item="Cycle Two",count=1}}}
M.RECIPES["Cycle Two"] = {output=1,ingredients={{item="Cycle One",count=1}}}
bad, err = M.ForOutput("Cycle One", 1)
eq(bad, nil)
assert(err:find("recipe cycle"))
M.RECIPES["Cycle One"], M.RECIPES["Cycle Two"] = nil, nil
local s = {from=100,to=110,crafts=20,materials={{item="Bronze Bar",count=20}}}
local first = assert(M.PlanStep(s,100,110))
eq(first.remainingCrafts,20)
eq(first.raw["Copper Ore"],10)
eq(first.estimated,true)
eq(first.confirmedRawNeed,false)
local progress = assert(M.PlanStep(s,105,110))
eq(progress.remainingCrafts,10)
eq(progress.raw["Copper Ore"],5)
local capped = assert(M.PlanStep(s,105,107))
eq(capped.remainingCrafts,4)
eq(capped.raw["Copper Ore"],2)
local browse = assert(M.PlanStep(s,109,110,{manualBrowse=true}))
eq(browse.remainingCrafts,20)
local gathering = assert(M.PlanStep({from=1,to=65,crafts=0,materials={}},10,65))
eq(gathering.gatheringOnly,true)
eq(gathering.remainingCrafts,0)
local member = {guid="test",skill={skill=100,cap=150}}
local obj = {goal=110}
local current = M.Recalculate("BS",member,s,obj,nil)
eq(current.raw["Tin Ore"],10)
member.skill.skill=105
local updated = M.Recalculate("BS",member,s,obj,nil)
eq(updated.raw["Tin Ore"],5)
eq(updated.characterGUID,"test")
local manual = M.Recalculate("BS",member,s,obj,7)
eq(manual.remainingCrafts,20)
eq(manual.manualBrowse,true)
local missing = M.Recalculate("BS",member,nil,obj,nil)
eq(missing.status,"no-step")
-- Do not add a background ticker or new mutation of SavedVariables.
local f = assert(io.open(root.."/ProfessionGuide/Materials.lua"))
local src = f:read("*a"); f:close()
for _,token in ipairs({"C_Timer.NewTicker", "C_Timer.After", "OnUpdate",
    "SendTeamMessage", "SavedVariables", "GetContainerItemInfo"}) do
    assert(not src:find(token,1,true) or token=="SavedVariables",
        "unexpected side effect: "..token)
end
local u = assert(io.open(root.."/ProfessionGuide/UI.lua"))
local ui=u:read("*a");u:close()
assert(ui:find("PG.Materials.Recalculate",1,true),"guide refresh integration missing")
print("JB26.3.34 PASS: bronze ceiling, aggregation, stock balancing, nested smelting, unresolved, cycle, skillup, browse")
