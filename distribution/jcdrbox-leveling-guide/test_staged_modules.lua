local HB={}
local names={"StepEngine","SyncProtocol","WireCodec","Transport","GameBridge","Recovery","SessionController","TeamContext","SessionHandshake","RouteControl","LiveRuntime","QuestState","LiveEvents"}
for _,name in ipairs(names) do
    local f=assert(loadfile(arg[1].."/LevelingGuide/"..name..".lua"))
    f("HaploBox",HB)
    assert(type(HB.LevelingGuideModules[name])=="table")
end
assert(HB.LevelingGuideReceive==nil)
print("LG-01 staged modules load dormant PASS")
