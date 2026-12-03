-- LG-01: actual .48 TeamPlanner and TeamManagement interfaces.
-- No polling, game mutation or live controller startup.
local A={}
local function safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return safe(a),safe(b) end
end
local function str(v) return type(v)=="string" and v:find("%S")~=nil and #v<=128 end
local function part(v) return tostring(#v)..":"..v end
-- Routing fingerprint only; exact storage scope and trust remain separate.
local function fingerprint(v)
    local a,b=1,7
    for i=1,#v do
        local c=v:byte(i)
        a=(a*131+c)%2147483647
        b=(b*257+c)%2147483629
    end
    return string.format("%08x%08x",a,b)
end
function A.capture(HB,api)
    local planner,tm,cm=HB.TeamPlanner,HB.TeamManagement,HB.CharacterManagement
    if not planner or not tm or not cm then return nil,"REGISTRY_UNAVAILABLE" end
    local team=call(planner.Active)
    local live=call(tm.GetActiveTeam)
    local localID=call(api.guid,"player")
    if not str(localID) then return nil,"PLAYER_GUID_PENDING" end
    if type(team)~="table" or not str(team.id) or type(team.slots)~="table" then return nil,"NO_TEAM" end
    if type(live)~="table" or live.state~="party" or type(live.members)~="table"
        or type(live.leader)~="table" then return nil,"PARTY_PENDING" end
    local expected,members,ids={},{},{}
    for i=1,5 do
        local slot=team.slots[i]
        if slot then
            local id=slot.guid
            if not str(id) or expected[id] then return nil,"INVALID_TEAM" end
            local r=call(cm.GetCharacter,id)
            if type(r)~="table" then return nil,"CHARACTER_PENDING" end
            expected[id]=true
            members[id]={class=str(r.class) and r.class or nil,online=false}
            ids[#ids+1]=id
        end
    end
    if #ids<2 or not expected[localID] or not expected[live.leader.guid] then return nil,"OUTSIDE_TEAM" end
    local seen={}
    for _,m in ipairs(live.members) do
        local id=m.guid
        if expected[id] then
            if seen[id] or m.trusted~=true then return nil,"UNTRUSTED_OR_DUPLICATE" end
            seen[id]=true
            local _,class=call(api.class,m.unit)
            if str(class) then members[id].class=class end
            members[id].online=m.online==true
        end
    end
    if not seen[localID] or not members[localID].online or not members[live.leader.guid].online then return nil,"LEADER_PENDING" end
    table.sort(ids)
    -- Forever's UnitName/UnitFullName second return is a surname on some
    -- clients; neither it nor cached character.realm is a realm identity.
    -- Use the shared, complete configured GUID roster, never a local name.
    local roster,realmSet,allModern="",{},true
    for _,id in ipairs(ids) do
        roster=roster..part(id)
        local realm=id:match("^Player%-(%d+)%-[%x]+$")
        if realm then realmSet[realm]=true else allModern=false end
    end
    local server
    if allModern then
        local realms={}
        for realm in pairs(realmSet) do realms[#realms+1]=realm end
        table.sort(realms)
        server="guid-realms:"..table.concat(realms,",")
    else
        -- Opaque legacy GUIDs: roster-bound scope, not a guessed server name.
        server="guid-roster:"..fingerprint(roster)
    end
    local scope=part("guid-v2")..part(server)..part(team.id)..roster
    return {expected=expected,members=members,leader=live.leader.guid,localID=localID,
        exactScope=scope,serverName=server,teamName=team.id,
        team="t"..fingerprint(scope),server="s"..fingerprint(server)}
end
function A.storage(HB,ctx)
    if type(HB.db)~="table" or not ctx or not str(ctx.localID) or type(ctx.exactScope)~="string" then return nil end
    local d=HB.db.levelingGuide
    if d==nil then d={schema=1,scopes={}};HB.db.levelingGuide=d end
    if type(d)~="table" or d.schema~=1 or type(d.scopes)~="table" then return nil end
    local scope=d.scopes[ctx.exactScope]
    if scope==nil then scope={};d.scopes[ctx.exactScope]=scope end
    if type(scope)~="table" then return nil end
    local owner=scope[ctx.localID]
    if owner==nil then owner={};scope[ctx.localID]=owner end
    if type(owner)~="table" then return nil end
    return owner
end
function A.resolve(HB,ctx,sender)
    local tm=HB.TeamManagement
    if not tm or not call(tm.IsTrustedPartyMember,sender) then return nil end
    local m=call(tm.ResolvePartyMember,sender)
    if type(m)~="table" or not ctx.expected[m.guid] or m.guid==ctx.localID
        or m.online~=true or m.trusted==false then return nil end
    return m.guid
end
return A
