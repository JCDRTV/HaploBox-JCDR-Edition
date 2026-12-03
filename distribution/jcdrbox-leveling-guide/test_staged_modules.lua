local HB={}
HaploBox=HB
local names={"StepEngine","SyncProtocol","WireCodec","Transport","GameBridge","Recovery","SessionController","TeamContext","SessionHandshake","RouteControl","LiveRuntime","QuestState","LiveEvents","PilotRoute","PilotUI"}
for _,name in ipairs(names) do
    local f=assert(loadfile(arg[1].."/LevelingGuide/"..name..".lua"))
    f("HaploBox",HB)
    assert(type(HB.LevelingGuideModules[name])=="table")
end
assert(HB.LevelingGuideReceive==nil)
-- Actual addon global, not the unrelated addon-private varargs namespace.
local frame={RegisterEvent=function()end,SetScript=function()end}
CreateFrame=function()return frame end
GetServerTime=function()return 1000 end
IsInGroup=function()return false end
IsInRaid=function()return false end
SlashCmdList={}
UIParent={}
local boot=assert(loadfile(arg[1].."/LevelingGuide/Bootstrap.lua"))
boot("HaploBox",{})
assert(type(HB.LevelingGuideReceive)=="function")
assert(type(HB.LevelingGuide.SelectRoute)=="function")
assert(type(SlashCmdList.JCDRLEVELINGGUIDE)=="function")
assert(SLASH_JCDRLEVELINGGUIDE1=="/jcdrguide")
assert(HB.db==nil)
print("LG-01 staged modules and actual global bootstrap PASS")
