-- JB26.3.50: authoritative live identity for profession and inventory consumers.
-- Never use a fixed name, account number, slot or old selected team as leader.
local HB=HaploBox
local U={}
HB.UniversalTeam=U
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if not ok or (issecretvalue and issecretvalue(a)) then return nil end
    if issecretvalue and issecretvalue(b) then b=nil end
    return a,b
end
local function key(v)
    return type(v)=="string" and v~="" and not v:find("[%c|;]") and v or nil
end
local function registered(g)
    local cm=HB.CharacterManagement
    return cm and cm.GetCharacter and cm.GetCharacter(g)
end
local function role(m,r)
    local tm=HB.db and HB.db.teamManagement
    local v=tm and tm.roles and tm.roles[m.guid]
    if v then return v end
    local p=HB.TeamPlanner
    local plan=p and p.Active and p.Active()
    for _,s in pairs(plan and plan.slots or {}) do
        if s.guid==m.guid and s.role then return s.role end
    end
    return m.native or (r and r.role)
end
local function row(m)
    local r=registered(m.guid)
    local _,class=call(UnitClass,m.unit)
    local level=call(UnitLevel,m.unit)
    return {guid=m.guid,unit=m.unit,name=m.name,class=key(class) or (r and r.class),
        level=type(level)=="number" and level>0 and level or (r and r.level),
        account=r and r.account,role=role(m,r),online=m.online}
end
function U.LiveParty()
    if not call(IsInGroup) or call(IsInRaid) then return nil end
    local tm=HB.TeamManagement
    local p=tm and tm.GetActiveTeam and tm.GetActiveTeam()
    if type(p)~="table" or p.state~="party" or not p.key or not p.leader or
        type(p.members)~="table" or #p.members<2 or #p.members>5 then return nil end
    local rows,ids,seen={}, {},{}
    for _,m in ipairs(p.members) do
        if not key(m.guid) or not key(m.name) or seen[m.guid] then return nil end
        local tmdb=HB.db and HB.db.teamManagement
        if tmdb and tmdb.revoked and tmdb.revoked[m.guid] then return nil end
        local own=registered(m.guid)
        if not (m.trusted or (type(own)=="table" and own.account~=nil)) then return nil end
        seen[m.guid]=true
        rows[#rows+1]=row(m);ids[#ids+1]=m.guid
    end
    if not seen[p.leader.guid] or not seen[call(UnitGUID,"player")] then return nil end
    table.sort(rows,function(a,b)return a.guid<b.guid end)
    table.sort(ids)
    return {id="live:"..table.concat(ids,":"),leader=p.leader.guid,rows=rows}
end
function U.LiveProfessionTeam()
    local p=U.LiveParty()
    if not p then return nil,{} end
    local slots={}
    for i,r in ipairs(p.rows) do
        r.position=i
        slots[i]={guid=r.guid,account=r.account,role=r.role}
    end
    -- The same ID and order must exist on all five clients, even if a different
    -- saved team is selected locally. No saved plan is mutated.
    return {id=p.id,name="Current party",slots=slots},p.rows
end
function U.SoloProfessionTeam()
    local g=key(call(UnitGUID,"player"))
    local n=key(call(HB.UnitIdent,"player"))
    if not g or not n then return nil,{} end
    local r=row({unit="player",guid=g,name=n,online=true})
    r.position=1
    return {id="solo:"..g,name=n,slots={{guid=g,account=r.account,role=r.role}}},{r}
end
