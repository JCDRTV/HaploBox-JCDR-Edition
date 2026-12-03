-- Full staged bootstrap in five isolated mock client environments.
local addon=arg[1]
local names={"StepEngine","SyncProtocol","WireCodec","Transport","GameBridge","Recovery","SessionController","TeamContext","SessionHandshake","RouteControl","LiveRuntime","QuestState","LiveEvents","PilotRoute","PilotUI","Bootstrap"}
local ids={"g1","g2","g3","g4","g5"}
local clients,stores,quests,queue={},{},{},{}
local team={id="alpha",slots={}}
local leader="g1"
local surnames={g1="Ironclaw",g2="Lightforge",g3="Blackthorn",g4="Frostwhisper",g5="Starwind"}
for i,id in ipairs(ids) do
    stores[id]={keep=true};quests[id]={};team.slots[i]={guid=id}
end
local function frame()
    local f={shown=true,scripts={},events={},enabled=true}
    for _,name in ipairs({"SetSize","SetPoint","SetClampedToScreen","SetMovable","EnableMouse","RegisterForDrag","StartMoving","StopMovingOrSizing","SetJustifyH","SetJustifyV"}) do f[name]=function()end end
    f.SetText=function(self,t)self.text=t end
    f.SetEnabled=function(self,v)self.enabled=v end
    f.SetScript=function(self,k,v)assert(k~="OnUpdate");self.scripts[k]=v end
    f.RegisterEvent=function(self,k)self.events[k]=true end
    f.CreateFontString=function()return frame()end
    f.Hide=function(self)self.shown=false end
    f.Show=function(self)self.shown=true end
    f.IsShown=function(self)return self.shown end
    return f
end
local function create(id)
    local function members()
        local a={}
        for _,g in ipairs(ids) do a[#a+1]={guid=g,unit=g,online=true,trusted=true} end
        return a
    end
    local hb={db=stores[id],TeamPlanner={Active=function()return team end},
        CharacterManagement={GetCharacter=function(g)return {class="MAGE",realm=surnames[g]} end},
        TeamManagement={GetActiveTeam=function()return {state="party",leader={guid=leader},members=members()} end,
            IsTrustedPartyMember=function(g)return stores[g]~=nil end,
            ResolvePartyMember=function(g)if stores[g] then return {guid=g,online=true,trusted=true} end end},
        SendTeamMessage=function(w)queue[#queue+1]={id,w}end}
    local env=setmetatable({HaploBox=hb,SlashCmdList={},UIParent={},
        CreateFrame=function()return frame()end,UnitGUID=function()return id end,
        GetNormalizedRealmName=function()return "" end,GetRealmName=function()return nil end,
        UnitFullName=function()return id,surnames[id] end,UnitName=function()return id,surnames[id] end,
        UnitClass=function()return "Mage","MAGE" end,GetServerTime=function()return 1000 end,
        IsInGroup=function()return true end,IsInRaid=function()return false end,
        C_QuestLog={IsQuestFlaggedCompleted=function(q)return quests[id][q]=="turned" end,
            IsOnQuest=function(q)return quests[id][q]=="accepted" or quests[id][q]=="ready" end,
            ReadyForTurnIn=function(q)return quests[id][q]=="ready" end}}, {__index=_G})
    env._G=env
    for _,n in ipairs(names) do local fn=assert(loadfile(addon.."/LevelingGuide/"..n..".lua"));setfenv(fn,env);fn("HaploBox",{}) end
    assert(env.SlashCmdList.JCDRLEVELINGGUIDE and hb.LevelingGuideEvents.events.QUEST_LOG_UPDATE)
    return hb
end
local function event(id,name)
    local c=clients[id];local f=c.LevelingGuideEvents
    assert(f.scripts.OnEvent);f.scripts.OnEvent(f,name)
end
local function flush()
    local n=0
    while #queue>0 do
        n=n+1;assert(n<3000,"message loop")
        local p=table.remove(queue,1)
        for id,c in pairs(clients) do if id~=p[1] then c.LevelingGuideReceive(p[1],p[2]) end end
    end
end
local function all(state,index)
    for id,c in pairs(clients) do
        local s,i=c.LevelingGuide.Current();assert(s==state and i==index,id..":"..tostring(s)..":"..tostring(i))
    end
end
local function quest(q,v,count)
    for i=1,count or #ids do local id=ids[i];quests[id][q]=v;event(id,"QUEST_LOG_UPDATE") end
    flush()
end
for _,id in ipairs(ids) do clients[id]=create(id) end
for _,id in ipairs(ids) do event(id,"PLAYER_LOGIN") end
flush()
assert(not clients.g2.LevelingGuide.SelectRoute("crv-pilot-v1",true))
assert(clients.g1.LevelingGuide.SelectRoute("crv-pilot-v1",true))
flush();all("ACTIVE",1)
quest(179,"accepted",4);all("ACTIVE",1)
quests.g5[179]="accepted";event("g5","QUEST_ACCEPTED");flush();all("ACTIVE",2)
clients.g3=create("g3");event("g3","PLAYER_LOGIN");flush();all("ACTIVE",2)
quest(179,"ready");all("ACTIVE",3)
quest(179,"turned");all("ACTIVE",4)
quest(170,"accepted");all("ACTIVE",5)
quest(170,"ready");all("ACTIVE",6)
quest(170,"turned");all("COMPLETE",7)
for _,id in ipairs(ids) do assert(stores[id].keep) end
print("LG staged five-client pilot: actual bootstrap, events, UI mocks and reload PASS")
