local function validSkill(v)
    return type(v)=="number" and v>=0 and v<=10000
end
-- Explicit selection: only trained active-team rows; no lowest-skill fallback.
function PG.GuideMembers(rows)
    local out={}
    for _,r in ipairs(rows or {}) do
        if r.guid and r.skill and validSkill(r.skill.skill) and r.skill.skill>0 then out[#out+1]=r end
    end
    return out
end
function PG.ResolveGuideMember(rows,chosen)
    for i,r in ipairs(rows) do if r.guid==chosen then return r,i end end
    if not chosen and #rows==1 then return rows[1],1 end
    return nil,0
end
function PG.GuideIndex(skill,steps)
    if not validSkill(skill) then return nil end
    for i,s in ipairs(steps or {}) do if skill>=s.from and skill<s.to then return i end end
end
function PG.GuideObjective(code,row)
    local steps=PG.GUIDES[code] or {}
    if not row or not row.skill or not validSkill(row.skill.skill) then return {state="choose"} end
    local skill,cap=row.skill.skill,row.skill.cap
    local idx=PG.GuideIndex(skill,steps)
    if skill>=300 then return {state="complete",index=nil,skill=skill} end
    if validSkill(cap) and cap>0 and skill>=cap and cap<300 then
        local t=PG.GUIDE_TRAINING[code] or {}
        local rank=cap==75 and "Journeyman" or cap==150 and "Expert" or cap==225 and "Artisan" or "next rank"
        local advice=cap==75 and t[1] or cap==150 and t[2] or cap==225 and t[3] or nil
        return {state="train",index=idx,rank=rank,advice=advice or "Check a profession trainer or the relevant training quest.",skill=skill}
    end
    local s=idx and steps[idx]
    if not s then return {state="missing",skill=skill} end
    local goal=s.to
    if validSkill(cap) and cap>skill then goal=math.min(goal,cap) end
    return {state="step",index=idx,skill=skill,goal=goal,cap=cap}
end
function PG.GuideDetail(s)
    if not s then return "" end
    local parts={s.name,s.note or ""}
    if (s.crafts or 0)>0 then
        parts[#parts+1]="Full range "..s.from.." - "..s.to.." | estimated crafts: "..s.crafts
        local m={}
        for _,v in ipairs(s.materials or {}) do m[#m+1]=v.count.."x "..v.item end
        if #m>0 then parts[#parts+1]="Full-range inputs: "..table.concat(m,", ") end
        parts[#parts+1]="Stop at the goal; extra crafts may be needed. Check retained components."
    end
    return table.concat(parts,"\n")
end
