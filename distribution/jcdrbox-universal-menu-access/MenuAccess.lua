-- JB26.3.52: menu authorization is separate from the legacy scoring model.
local HB=HaploBox
local M={}
HB.MenuAccess=M
local function call(f,...)
    if type(f)~="function" then return nil end
    local ok,v=pcall(f,...)
    if not ok or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end
function M.CanOpenLeaderMenu()
    if call(IsInRaid)==true then return false end
    local group=call(IsInGroup)
    if group==false then return true end
    if group~=true then return false end
    local tm=HB.TeamManagement
    local p=tm and call(tm.GetActiveTeam)
    return type(p)=="table" and p.state=="party" and p.leader and p.leader.unit=="player" and true or false
end
-- Compatibility fence, NOT a menu permission. The old engine still assumes
-- specific druid specs, weapon types and role priorities. Do not rank mixed
-- teams, or send old-protocol requests to an unsupported roster.
function M.LegacyLootContext(canonical,legacyLeader,allowed)
    local u=HB.UniversalTeam
    if not u or call(IsInRaid)==true then return nil end
    local rows,leader,signature
    if call(IsInGroup)==true then
        local p=call(u.LiveParty)
        if not p then return nil end
        rows,leader,signature=p.rows,p.leader,p.id.."|"..p.leader
    elseif call(IsInGroup)==false then
        local ok,team,r=pcall(u.SoloProfessionTeam)
        if not ok or not team or not r or not r[1] then return nil end
        rows,leader,signature=r,r[1].guid,team.id
    else return nil end
    if type(rows)~="table" or #rows<1 or #rows>5 then return nil end
    local seen,actualLeader={},nil
    for _,r in ipairs(rows) do
        local n=canonical(r.name)
        if r.class~="DRUID" or not n or not allowed[n] or seen[n] then return nil end
        seen[n]=true
        if r.guid==leader then actualLeader=n end
    end
    if actualLeader~=legacyLeader then return nil end
    return signature
end
function M.LegacySender(sender,canonical,allowed)
    local tm=HB.TeamManagement
    local r=tm and call(tm.ResolvePartyMember,sender)
    if not r or r.unit=="player" or not r.guid or not r.trusted then return nil end
    local n=canonical(r.name)
    if n and allowed[n] then return n end
end
