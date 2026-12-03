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
local other=assert(A.capture(HB,api));assert(other.team~=c.team and other.exactScope~=c.exactScope)
assert(not A.storage(HB,other).checkpoint)
api.realm=function()return "Forever EU" end
live.leader={guid="x"};assert(not A.capture(HB,api))
live.leader={guid="g1"};live.members[2].trusted=false;assert(not A.capture(HB,api))
live.members[2].trusted=true
local saved=HB.db.levelingGuide;HB.db.levelingGuide="invalid";assert(not A.storage(HB,c));HB.db.levelingGuide=saved
assert(A.storage(HB,c).checkpoint==2)
print("LG actual team context and SavedVariables adapter mock PASS")

-- Forever may expose the normalized realm API but return no name.
api.realm=function()return nil end
records.g1.realm="Forever EU"
local fallback=assert(A.capture(HB,api))
assert(fallback.serverName=="ForeverEU")
records.g1.realm=nil
local no,why=A.capture(HB,api)
assert(no==nil and why=="SERVER_NAME_PENDING")
api.guid=function()return nil end
no,why=A.capture(HB,api)
assert(no==nil and why=="PLAYER_GUID_PENDING")
print("LG separated identity failure diagnostics PASS")
