local lastTeamKey
local function guideRows()
    return PG.GuideMembers(PG.GetRows(code))
end
local function selected()
    local rows=guideRows()
    local r,i=PG.ResolveGuideMember(rows,chosen)
    return r,i,rows
end
local function selectMember(index)
    local rows=guideRows()
    local r=rows[index]
    if r then chosen=r.guid;manualIndex=nil;PG.RefreshUI() end
end
