-- JB26.3.36: display-only farming model. No transport, events or polling.
local PG=assert(HaploBoxProfessionGuide)
local F={}
PG.Farming=F
F.SOURCES=__SOURCES__
local function sum(a,b) return (a or 0)+(b or 0) end
function F.Direct(plan)
    local list,seen={},{}
    if not plan or not plan.direct then return list end
    for _,m in ipairs(plan.direct) do
        if not seen[m.item] then
            local row={name=m.item,need=0};seen[m.item]=row;list[#list+1]=row
        end
        local row=seen[m.item]
        row.need=row.need+m.count
    end
    for _,row in ipairs(list) do
        local t=plan.byTarget and plan.byTarget[row.name]
        if plan.stockStatus~="unknown" and t then
            row.stock=t.stockUsed[row.name] or 0
            row.missing=math.max(0,row.need-row.stock-(t.carryUsed[row.name] or 0))
            row.available=plan.inventoryDetail and plan.inventoryDetail[row.name] and plan.inventoryDetail[row.name].bags
        end
        local d=plan.inventoryDetail and plan.inventoryDetail[row.name]
        row.bank=d and d.bank
    end
    return list
end
function F.Select(list,prior)
    for _,row in ipairs(list) do if row.name==prior then return prior end end
    return list[1] and list[1].name or nil
end
function F.Requirements(plan,selection)
    local rows,seen={},{}
    local t=plan and plan.byTarget and plan.byTarget[selection]
    if not t then return rows end
    -- Only leaves actually required after upstream stock and shared surplus.
    local function add(name)
        if seen[name] then return end
        seen[name]=true
        local known=plan.stockStatus~="unknown"
        local used=t.stockUsed[name] or 0
        local extra=t.carryUsed[name] or 0
        local missing=sum(t.raw[name],t.unresolved[name])
        local row={name=name,need=used+missing+extra,source=F.SOURCES[name],
            unresolved=not PG.Materials.RAW[name] and not F.SOURCES[name]}
        if known then row.stock=used;row.missing=missing end
        local d=plan.inventoryDetail and plan.inventoryDetail[name]
        row.bank=d and d.bank
        rows[#rows+1]=row
    end
    local function leaf(name)
        if PG.Materials.RECIPES[name] then return end
        if name~=selection or not PG.Materials.RECIPES[selection] then add(name) end
    end
    for name in pairs(t.raw) do leaf(name) end
    for name in pairs(t.unresolved) do leaf(name) end
    for name in pairs(t.stockUsed) do leaf(name) end
    table.sort(rows,function(a,b)return a.name<b.name end)
    return rows
end
function F.CraftText(step,plan)
    if not step then return "" end
    if not plan or not plan.remainingCrafts or step.crafts==0 then return step.name end
    return tostring(plan.remainingCrafts).."x "..step.name.." (estimated)"
end
function F.StockText(row)
    if not row then return "? / ? / ?" end
    return tostring(row.need or "?").." / "..tostring(row.stock or "?").." / "..tostring(row.missing or "?")
end
function F.SourceText(name)
    local s=F.SOURCES[name]
    if s then return s.kind..": "..s.location end
    return "No verified Forever farming location yet."
end
