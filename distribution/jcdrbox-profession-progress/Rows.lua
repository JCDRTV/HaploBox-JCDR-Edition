local colors={MIN={.71,.53,.27},HERB={.29,.68,.34},SKIN={.62,.39,.25},
    BS={.56,.62,.7},LW={.65,.43,.3},ENG={.72,.59,.32},TAIL={.56,.43,.75},
    ALCH={.32,.68,.55},ENCH={.48,.46,.82},FISH={.28,.57,.76},COOK={.74,.44,.28},FA={.66,.35,.37}}
local function displayMembers(members)
    local tm=HB.TeamManagement
    local display=tm and call(tm.GetDisplayMembers)
    if type(display)~="table" then return members end
    local byGUID,out={},{}
    for _,m in ipairs(members) do byGUID[m.guid]=m end
    for _,m in ipairs(display) do
        if byGUID[m.guid] then out[#out+1]=byGUID[m.guid];byGUID[m.guid]=nil end
    end
    for _,m in ipairs(members) do if byGUID[m.guid] then out[#out+1]=m;byGUID[m.guid]=nil end end
    return out
end
function M.Rows()
    local out,waiting={},0
    if not M.Eligible() then return out,waiting end
    local _,members
    if call(IsInGroup) then
        _,members=PG.GetActiveTeam()
        members=displayMembers(members or {})
    else
        local u=HB.UniversalTeam
        if u and u.SoloProfessionTeam then _,members=u.SoloProfessionTeam() end
    end
    local order={}
    for _,secondary in ipairs({false,true}) do
        for _,code in ipairs(PG.ORDER) do
            if (PG.SECONDARY[code]==true)==secondary then order[#order+1]=code end
        end
    end
    for _,m in ipairs(members or {}) do
        local rec=PG.GetProfessionSkills(m.guid)
        if not rec or rec.status~="live" then waiting=waiting+1 end
        for _,code in ipairs(order) do
            local s=rec and rec.skills and rec.skills[code]
            local prof=PG.PROFESSIONS[code]
            if prof and s and num(s.skill) and num(s.cap) and s.skill>=0 and s.cap>0 then
                out[#out+1]={guid=m.guid,name=m.name,code=code,profession=prof.name,icon=prof.icon,
                    skill=s.skill,cap=s.cap,status=rec.status,color=colors[code] or {.4,.59,.69}}
            end
        end
    end
    return out,waiting
end
