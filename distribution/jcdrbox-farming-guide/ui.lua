-- integrated controls; both windows call exactly the same inventory function.
local farm,selectedMaterial
local lastContext
local function syncStock()
    if PG.Inventory then PG.Inventory.Sync(run.inventoryStep);PG.RefreshUI() end
end
local function openFarm()
    if not farm then return end
    farm:Show()
    HB.WindowManager.Open(farm)
    PG.RefreshUI()
end
local function rowButton(p,y,fn)
    local b=button(p,"",12,y,510,fn)
    return b
end
local function createFarming()
    farm=panel("HaploBoxProfessionFarm","JCDRbox | Farming Guide",540,370)
    PG.farm=farm
    farm.heading=text(farm,"",12,-37,510,accent)
    farm.selection=text(farm,"",12,-59,510,silver)
    farm.columns=text(farm,"MATERIAL                                    NEED / STOCK / MISSING",12,-83,510,muted)
    farm.rows={}
    for i=1,3 do farm.rows[i]=text(farm,"",12,-104-(i-1)*21,510,silver) end
    button(farm,"<",12,-169,42,function() farm.page=math.max(1,(farm.page or 1)-3);PG.RefreshUI() end)
    button(farm,">",60,-169,42,function() farm.page=math.min(farm.maxPage or 1,(farm.page or 1)+3);PG.RefreshUI() end)
    farm.pageLabel=text(farm,"",113,-173,200,muted)
    farm.route=text(farm,"",12,-199,510,muted)
    farm.route:SetJustifyV("TOP")
    farm.stockLabel=text(farm,"",12,-325,390,muted)
    button(farm,"Sync Stock",415,-317,112,syncStock)
end
local function refreshFarming(plan,step,member)
    if not PG.Farming or not farm then return end
    local F=PG.Farming
    local list=F.Direct(plan)
    local context=tostring(code).."|"..tostring(member and member.guid).."|"..tostring(step and step.from)
    if context~=lastContext then run.materialPage=1;farm.page=1;lastContext=context end
    selectedMaterial=F.Select(list,selectedMaterial)
    run.craft:SetText(F.CraftText(step,plan))
    local first=math.max(1,math.min(run.materialPage or 1,math.max(1,#list-4)))
    run.materialPage=first
    for i,b in ipairs(run.materialRows) do
        local row=list[first+i-1]
        if row then
            b.item=row.name
            b:SetText(row.name.."     "..F.StockText(row))
            if row.name==selectedMaterial then b:LockHighlight() else b:UnlockHighlight() end
            b:Show()
        else b.item=nil;b:UnlockHighlight();b:Hide() end
    end
    run.materialCount:SetText(#list>0 and (first.."-"..math.min(#list,first+4).." / "..#list) or "No crafting inputs")
    if not farm:IsShown() then return end
    farm.heading:SetText((member and short(member.name) or "General guide").." | "..(PG.PROFESSIONS[code] and PG.PROFESSIONS[code].name or ""))
    local requirements=F.Requirements(plan,selectedMaterial)
    local selected
    for _,r in ipairs(list) do if r.name==selectedMaterial then selected=r end end
    local target=plan and plan.byTarget and plan.byTarget[selectedMaterial]
    local crafts=target and target.crafts[selectedMaterial]
    farm.selection:SetText(selected and (selected.name.." | Missing: "..tostring(selected.missing or "?")..(crafts and (" | "..crafts.." crafts") or "")) or (step and step.name or "Select a guide objective"))
    farm.maxPage=math.max(1,math.floor((#requirements-1)/3)*3+1)
    farm.page=math.max(1,math.min(farm.page or 1,farm.maxPage))
    farm.pageLabel:SetText(#requirements>0 and (farm.page.."-"..math.min(#requirements,farm.page+2).." / "..#requirements) or "")
    local lines={}
    for i,label in ipairs(farm.rows) do
        local r=requirements[(farm.page or 1)+i-1]
        label:SetText(r and (r.name.."    "..F.StockText(r)..(r.bank and (" | Bank ~"..r.bank) or "")) or "")
        if r then lines[#lines+1]=r.name..": "..F.SourceText(r.name) end
    end
    if #requirements==0 then
        if not selected and step then lines[1]=step.note
        elseif selected and selected.missing==0 then lines[1]="Covered by allocated bags or crafting surplus."
        elseif selected and crafts then lines[1]="Craft using available intermediate materials."
        elseif selected then lines[1]=F.SourceText(selected.name)
        else lines[1]="No current material objective." end
    end
    farm.route:SetText(table.concat(lines,"\n"))
    farm.stockLabel:SetText(PG.Inventory and PG.Inventory.Label(step) or "Stock: Unknown")
end
