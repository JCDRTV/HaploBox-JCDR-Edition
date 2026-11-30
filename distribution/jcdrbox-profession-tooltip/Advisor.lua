-- JB26.3.37 | local, indexed profession KEEP advice; never sends messages.
local PG=assert(HaploBoxProfessionGuide)
local T={VERSION="JB26.3.37",DEFAULT_MODIFIER="CTRL"}
PG.TooltipAdvisor=T
local function safe(f,...)
    if type(f)~="function" then return nil end
    local ok,a,b=pcall(f,...)
    if not ok or (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return nil end
    return a,b
end
local function normalized(name)
    if type(name)~="string" or name=="" then return nil end
    return name:lower():gsub("^%s+",""):gsub("%s+$","")
end
local function validSkill(n) return type(n)=="number" and n>=1 and n<=300 end
local function range(from,to) return {from=from,to=to} end
-- Gathering an already-owned herb/ore does not give a skill-up.
-- The optional Mining smelting route actually consumes these inputs.
-- https://www.wow-professions.com/forever/mining-leveling-guide
local smelting={
    {from=1,to=65,materials={{item="Copper Ore"}}},
    {from=65,to=75,materials={{item="Tin Ore"}}},
    {from=75,to=105,materials={{item="Copper Bar"},{item="Tin Bar"}}},
    {from=105,to=120,materials={{item="Silver Ore"}}},
    {from=125,to=138,materials={{item="Iron Ore"}}},
    {from=155,to=175,materials={{item="Gold Ore"}}},
}
T.SMELTING_SOURCE="https://www.wow-professions.com/forever/mining-leveling-guide"
local function addStep(index,code,step)
    local seen={}
    local function walk(item)
        local key=normalized(item)
        if not key or seen[key] then return end
        seen[key]=true
        index[key]=index[key] or {}
        index[key][code]=index[key][code] or {}
        local rows=index[key][code]
        rows[#rows+1]=range(step.from,step.to)
        local recipe=PG.Materials and PG.Materials.RECIPES[item]
        for _,m in ipairs(recipe and recipe.ingredients or {}) do walk(m.item) end
    end
    for _,m in ipairs(step.materials or {}) do walk(m.item) end
end
function T.BuildIndex()
    local index={}
    for _,code in ipairs(PG.ORDER) do
        for _,step in ipairs(PG.GUIDES[code] or {}) do
            if (step.crafts or 0)>0 then addStep(index,code,step) end
        end
    end
    for _,step in ipairs(smelting) do addStep(index,"MIN",step) end
    T.index=index
    return index
end
local function remainingRanges(ranges,skill)
    local out={}
    for _,r in ipairs(ranges or {}) do
        if skill<r.to then out[#out+1]=range(r.from,r.to) end
    end
    table.sort(out,function(a,b) return a.from==b.from and a.to<b.to or a.from<b.from end)
    local merged={}
    for _,r in ipairs(out) do
        local prev=merged[#merged]
        if prev and r.from<=prev.to then prev.to=math.max(prev.to,r.to)
        else merged[#merged+1]=r end
    end
    return merged
end
local function firstName(name)
    return type(name)=="string" and name:match("^([^%s%-]+)") or "?"
end
-- Rebuilt only on a local profession event or existing team/snapshot event.
-- No profession scans or team lookup in Query()/hover.
function T.Rebuild()
    local byItem={}
    T.advice=byItem
    local team,members
    if PG.GetActiveTeam then team,members=PG.GetActiveTeam() end
    if not team then return byItem end
    local me=safe(UnitGUID,"player")
    local people={}
    for _,member in ipairs(members or {}) do
        local snapshot=PG.GetProfessionSkills and PG.GetProfessionSkills(member.guid)
        local skills=member.guid==me and T.localSkills or (snapshot and snapshot.skills)
        if type(skills)=="table" then
            people[#people+1]={member=member,skills=skills}
        end
    end
    for item,professions in pairs(T.index or T.BuildIndex()) do
        local rows={}
        for _,p in ipairs(people) do
            for _,code in ipairs(PG.ORDER) do
                local skill=p.skills[code] and p.skills[code].skill
                if validSkill(skill) and professions[code] then
                    local ranges=remainingRanges(professions[code],skill)
                    if #ranges>0 then
                        rows[#rows+1]={guid=p.member.guid,name=firstName(p.member.name),
                            class=p.member.class,profession=PG.PROFESSIONS[code].name,
                            code=code,ranges=ranges}
                    end
                end
            end
        end
        if #rows>0 then byItem[item]=rows end
    end
    return byItem
end
function T.LocalSnapshot(skills)
    if type(skills)=="table" then T.localSkills=skills end
end
function T.RefreshLocal()
    -- This is a local skill read only, not PG.ScanMySkills or RequestSync.
    local skills=safe(PG.ReadMySkills)
    -- Avoid erasing a usable snapshot on a transient empty/not-ready read.
    if type(skills)=="table" and next(skills) then T.LocalSnapshot(skills) end
    T.Rebuild()
end
function T.Query(item)
    local key=normalized(item)
    return key and T.advice and T.advice[key] or nil
end
function T.RangeText(ranges)
    local parts={}
    for _,r in ipairs(ranges or {}) do parts[#parts+1]=r.from.."-"..r.to end
    return table.concat(parts,", ")
end
local function modifier()
    local key=PG.db and PG.db.tooltipModifier
    if key=="ALT" or key=="SHIFT" or key=="CTRL" then return key end
    return T.DEFAULT_MODIFIER
end
function T.ModifierDown()
    local key=modifier()
    return not not safe(key=="ALT" and IsAltKeyDown or key=="SHIFT" and IsShiftKeyDown or IsControlKeyDown)
end
function T.SetModifier(key)
    if not PG.db or (key~="CTRL" and key~="SHIFT" and key~="ALT") then return false end
    PG.db.tooltipModifier=key
    if T.UpdateDetails then T.UpdateDetails() end
    return true
end
T.BuildIndex()
