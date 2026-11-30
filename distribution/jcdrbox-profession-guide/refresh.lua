    if not code or not run:IsShown() then return end
    local keys={team and team.name or ""}
    for _,r in ipairs(members) do keys[#keys+1]=r.guid end
    local teamKey=table.concat(keys,"|")
    if lastTeamKey~=teamKey then chosen=nil;manualIndex=nil;lastTeamKey=teamKey end
    local row,idx,rows=selected()
    if chosen and not row then manualIndex=nil end
    -- Only explicit clicks persist a selection; a sole known row is provisional.
    run.heading:SetText(PG.PROFESSIONS[code].name)
    run.icon:SetTexture(PG.PROFESSIONS[code].icon)
    run.member:SetText(#rows==0 and "No trained team member with skill data" or #rows==1 and "CHARACTER" or "SELECT CHARACTER")
    for i,b in ipairs(run.selectors) do
        local r=rows[i]
        if r then
            b:SetText(short(r.name))
            local label=b:GetFontString()
            if label then color(label,classColor(r)) end
            if row and r.guid==row.guid then b:LockHighlight() else b:UnlockHighlight() end
            b:Show()
        else b:UnlockHighlight();b:Hide() end
    end
    local skill=row and row.skill.skill
    local cap=row and row.skill.cap
    run.skill:SetText(skill and ("Skill: "..skill.." / "..(cap>0 and cap or "?").."  |  "..row.status) or "No character selected")
    color(run.skill,skillColor(row and row.skill))
    local band=""
    for _,b in ipairs(PG.BANDS) do if skill and skill<b.endSkill then band=b.name;break end end
    local capRank=({[75]="Apprentice",[150]="Journeyman",[225]="Expert",[300]="Artisan"})[cap or 0]
    run.rank:SetText(skill and (capRank or (band~="" and band or "Artisan")) or "Select a team member or browse the guide manually")
    local steps=PG.GUIDES[code] or {}
    local objective=PG.GuideObjective(code,row)
    run.currentIndex=objective.index
    run.completed=objective.state=="complete"
    local s=steps[manualIndex or objective.index or 1]
    local nextIndex=manualIndex or objective.index
    run.source:SetText("Source: "..(PG.GUIDE_SOURCES[code] or "Not available"):gsub("^https://www%.",""))
    if manualIndex and s then
        run.step:SetText("BROWSE | "..s.from.." -> "..s.to)
        run.detail:SetText(PG.GuideDetail(s))
    elseif objective.state=="complete" then
        run.step:SetText("300 | COMPLETE")
        run.detail:SetText("Maximum profession skill reached.")
        nextIndex=nil
    elseif objective.state=="train" then
        run.step:SetText("TRAINER / QUEST REQUIRED | "..objective.rank)
        run.detail:SetText(objective.advice)
        if s then run.detail:SetText(objective.advice.."\nAfter training: "..s.name) end
    elseif objective.state=="step" and s then
        run.step:SetText("CURRENT OBJECTIVE | "..objective.skill.." -> "..objective.goal)
        run.detail:SetText(PG.GuideDetail(s))
    elseif objective.state=="choose" then
        run.step:SetText(#rows>1 and "SELECT A CHARACTER" or "GENERAL GUIDE")
        run.detail:SetText(#rows>1 and "Choose a character above to see their next task. Previous / Next browses the general route." or "No measured skill for a trained team member. Use Next / Previous to browse the route.")
        nextIndex=nil
    else
        run.step:SetText("GUIDE STEP NOT AVAILABLE")
        run.detail:SetText("No source-backed step for this skill.")
        nextIndex=nil
    end
    if not manualIndex and objective.state=="train" and s then
        run.nextStep:SetText("NEXT | "..s.from.." - "..s.to.." : "..s.name)
    elseif not manualIndex and objective.state=="step" and objective.goal<s.to then
        run.nextStep:SetText("NEXT | Train the next rank at "..objective.goal)
    elseif nextIndex and steps[nextIndex+1] then
        local n=steps[nextIndex+1]
        run.nextStep:SetText("NEXT | "..n.from.." - "..n.to.." : "..n.name)
    elseif nextIndex and s then run.nextStep:SetText("NEXT | Profession complete at 300")
    else run.nextStep:SetText("") end
end
