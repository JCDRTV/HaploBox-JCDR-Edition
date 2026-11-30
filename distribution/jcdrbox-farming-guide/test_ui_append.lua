
-- .36: actual UI model loaded after the existing selection regressions.
dofile(root.."/ProfessionGuide/Materials.lua")
dofile(root.."/ProfessionGuide/Farming.lua")
local requests,opened,closed=0,0,0
P.Inventory={open=false,Label=function()return "Stock: Cached"end,
    Stock=function()return {["Bronze Bar"]=10,["Coarse Grinding Stone"]=2},"cached",{}end,
    Sync=function()requests=requests+1;return true end,
    Open=function(s)P.Inventory.open=true;opened=opened+1;P.Inventory.Sync(s) end,
    Close=function()P.Inventory.open=false;closed=closed+1 end}
mael.skill={skill=95,cap=150}
team={name="Team A"};active={mael};available={mael}
P.GetRows=function(k) return k=="BS" and available or {} end
P.OpenRun("BS")
assert(requests==1 and opened==1 and run.craft.value:find("Patterned Bronze Bracers"))
assert(run.materialRows[1]:IsShown() and run.materialRows[2]:IsShown())
run.materialRows[1]:Click()
assert(P.farm:IsShown() and requests==1)
assert(P.farm.selection.value:find("Bronze Bar"))
run.materialRows[2]:Click()
assert(P.farm.selection.value:find("Coarse Grinding Stone") and requests==1)
click("Sync Stock");assert(requests==2)
for _,b in ipairs(P.farm.children)do if b.value=="Sync Stock" and b.scripts.OnClick then b:Click() end end
assert(requests==3)
mael.skill.skill=100;P.RefreshUI()
assert(run.craft.value:find("Heavy Grinding Stone") and requests==3)
assert(P.farm.selection.value:find("Heavy Stone"))
run:Hide()
assert(P.viewOpen and P.Inventory.open)
P.farm:Hide()
assert(not P.viewOpen and not P.Inventory.open)
print("Actual integrated farming UI PASS: material clicks, one shared Sync Stock, skill progression, independent view lifetime")
