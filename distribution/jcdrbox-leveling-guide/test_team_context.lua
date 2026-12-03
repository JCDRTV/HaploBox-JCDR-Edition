local A=dofile(arg[1])
local team={id="team alpha",slots={{guid="g1"},{guid="g2"},{guid="g3"}}}
local live={state="party",leader={guid="g1"},members={
    {guid="g1",unit="player",online=true,trusted=true},
    {guid="g2",unit="party1",online=true,trusted=true},
    {guid="x",unit="party2",online=true,trusted=false}}}
local records={g1={class="MAGE"},g2={class="PRIEST"},g3={class="DRUID"}}
local HB={db={unrelated={keep=true}},TeamPlanner={Active=function()return team end},
    CharacterManagement={GetCharacter=function(id)return records[id] end},
    TeamManagement={GetActiveTeam=function()return live end,
        IsTrustedPartyMember=function(s)return s=="alias" or s=="guest" end,
        ResolvePartyMember=function(s)return s=="alias" and live.members[2] or live.members[3] end}}
local api={guid=function()return "g1" end,realm=function()return "Forever EU" end,
    class=function(u)return "Mage",u=="player" and "MAGE" or "PRIEST" end}
local c=assert(A.capture(HB,api))
assert(c.expected.g3 and not c.members.g3.online and c.members.g3.class=="DRUID")
assert(not c.expected.x and not c.members.x)
assert(A.resolve(HB,c,"alias")=="g2" and not A.resolve(HB,c,"guest"))
local db=assert(A.storage(HB,c));db.checkpoint=2
assert(A.storage(HB,c).checkpoint==2 and HB.db.unrelated.keep)
local another={exactScope=c.exactScope,localID="g2"}
assert(not A.storage(HB,another).checkpoint)
api.realm=function()return "Other server" end
local other=assert(A.capture(HB,api));assert(other.team==c.team and other.server==c.server and other.exactScope==c.exactScope)
assert(A.storage(HB,other).checkpoint==2)
-- A distinct GUID roster never reuses this scope.
team.slots[3].guid="g4";records.g4={class="DRUID"}
local different=assert(A.capture(HB,api))
assert(different.team~=c.team and different.exactScope~=c.exactScope and not A.storage(HB,different).checkpoint)
team.slots[3].guid="g3"
api.realm=function()return "Forever EU" end
live.leader={guid="x"};assert(not A.capture(HB,api))
live.leader={guid="g1"};live.members[2].trusted=false;assert(not A.capture(HB,api))
live.members[2].trusted=true
local saved=HB.db.levelingGuide;HB.db.levelingGuide="invalid";assert(not A.storage(HB,c));HB.db.levelingGuide=saved
assert(A.storage(HB,c).checkpoint==2)
print("LG actual team context and SavedVariables adapter mock PASS")

-- Actual ingame failure: cached names were surnames, not realm names.
api.realm=function()return "Ironclaw" end
records.g1.realm="Ironclaw";records.g2.realm="Lightforge"
local a=assert(A.capture(HB,api))
api.realm=function()return "Lightforge" end
api.guid=function()return "g2" end
local b=assert(A.capture(HB,api))
assert(a.team==b.team and a.server==b.server and a.exactScope==b.exactScope)
api.realm=function()return nil end
local fallback=assert(A.capture(HB,api))
assert(fallback.team==b.team and fallback.server==b.server)
api.guid=function()return nil end
local no,why=A.capture(HB,api)
assert(no==nil and why=="PLAYER_GUID_PENDING")
-- Realm-bearing GUIDs isolate identical team names across server IDs.
local function modern(realm)
    local x,y="Player-"..realm.."-00000001","Player-"..realm.."-00000002"
    team.slots={{guid=x},{guid=y}}
    records[x]={class="MAGE"};records[y]={class="PRIEST"}
    live.leader={guid=x};live.members={{guid=x,unit="player",online=true,trusted=true},{guid=y,unit="party1",online=true,trusted=true}}
    api.guid=function()return x end
    return assert(A.capture(HB,api))
end
local p=modern("10");local q=modern("11")
assert(p.server~=q.server and p.team~=q.team and p.exactScope~=q.exactScope)
print("LG surname regression, absent realm and GUID scope isolation PASS")
