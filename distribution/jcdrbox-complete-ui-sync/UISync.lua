-- JB26.3.57: explicit UI-only manifest, complete typed snapshot, per-character remapping.
local HB,H=HaploBox,HaploBoxA4
local U={}
HB.UISync=U
local function plain(v) return not (issecretvalue and issecretvalue(v)) end
local function finite(v,a,b) return type(v)=="number" and plain(v) and v==v and v>=a and v<=b end
local function guid()
    if not UnitGUID then return nil end
    local ok,g=pcall(UnitGUID,"player")
    if ok and plain(g) and type(g)=="string" and g~="" then return g end
end
local function tableAt(t,k)
    if type(t[k])~="table" then t[k]={} end
    return t[k]
end
local function own(t,k)
    return tableAt(tableAt(t,k),assert(guid()))
end
local function get(t,...)
    for i=1,select("#",...) do if type(t)~="table" then return nil end;t=t[select(i,...)] end
    return t
end
local function schema(kind,a,b,default)
    return {kind=kind,a=a,b=b,default=default}
end
local function B(d) return schema("b",nil,nil,d) end
local function N(a,b,d) return schema("n",a,b,d) end
local function E(values,d) return schema("e",values,nil,d) end
local function S(d) return schema("s",nil,nil,d) end
local function optional(s) s.optional=true;return s end
local function valid(s,v)
    if s.kind=="b" then return type(v)=="boolean" end
    if s.kind=="n" then return finite(v,s.a,s.b) end
    if s.kind=="e" then return type(v)=="string" and s.a[v]==true end
    if s.kind=="s" then return type(v)=="string" and #v<=100 and not v:find("[%c;=]") end
end
local points={TOPLEFT=true,TOP=true,TOPRIGHT=true,LEFT=true,CENTER=true,RIGHT=true,BOTTOMLEFT=true,BOTTOM=true,BOTTOMRIGHT=true}
-- Only display preferences. No identities, trust, gameplay rules, macros, inventory, Pawn scoring or saved profession progress.
local specs={
 B={teamFrame=E({show=true,hide=true,auto=true},"show"),partyFrameSolo=B(false),teamLocked=B(false),teamClassColors=B(true),
 partyScale=N(.5,2,1),teamW=N(150,500,250),teamRowH=N(28,140,60),
 buffOverviewEnabled=B(true),buffOverviewUnlocked=B(false),partyDebuffsEnabled=B(true),
 hotMonitorEnabled=B(true),hotMonitorUnlocked=B(false),quickMenuLocked=B(true),
 goldDetailsOpen=B(false),bagsDetailsOpen=B(false),lootPlannerUnlocked=B(false),
 showRelayedErrors=B(false),focusAlerts=B(false)},
 A={auraEnabled=B(true),auraSize=N(7,28,20),squareFollow=B(true),hideBlizzardParty=B(true),
 showKTL=B(false),showGold=B(false),showBags=B(false),showClassColors=B(true),
 layoutFix=B(true),wideFrames=B(false),partyWidth=N(150,490,365)},
 X={blizzard=B(true),party=B(false),numbers=B(true),chat=B(true),immersive=B(false),custom=B(false),
 width=N(25,100,100),height=N(6,48,18)},
 G={scale=N(0,300,0),icons=B(true),iconSize=N(32,80,52)},
 M={enabled=B(true),unlocked=B(false),scale=N(.65,1.5,1),x=optional(N(0,.98)),y=optional(N(.02,1))},
 T={pawn=B(true),stock=B(true),keep=B(true),details=B(true),modifier=E({CTRL=true,SHIFT=true},"CTRL")},
 L={advisorWidth=optional(N(350,3000)),advisorHeight=optional(N(200,3000))},
 R={width=optional(N(350,3000)),height=optional(N(200,3000)),collapsed=B(false),
 left=optional(N(-10000,10000)),top=optional(N(-10000,10000)),offsetX=optional(N(-10000,10000)),offsetY=optional(N(-10000,10000))},
 C={width=optional(N(690,1200)),height=optional(N(444,1000)),locked=B(false),point=optional(E(points)),relativePoint=optional(E(points)),x=optional(N(-10000,10000)),y=optional(N(-10000,10000))},
 P={controlX=optional(N(0,1)),controlY=optional(N(0,1)),buffX=optional(N(0,1)),buffY=optional(N(0,1)),
 hotX=optional(N(-10000,10000)),hotY=optional(N(-10000,10000)),quickX=optional(N(0,1)),quickY=optional(N(0,1))}
}
U.Specs=specs
local function ordered(t)
    local r={};for k in pairs(t) do r[#r+1]=k end;table.sort(r);return r
end
local function safeID(k) return type(k)=="string" and #k>0 and #k<=64 and k:match("^[%w_]+$")~=nil end
local function encode(s,v)
    if v==nil and s.optional then return "-" end
    if not valid(s,v) then v=s.default end
    if not valid(s,v) then return "-" end
    if s.kind=="b" then return v and "1" or "0" end
    if s.kind=="n" then return string.format("%.8g",v) end
    return v
end
local function decode(s,v)
    if v=="-" and s.optional then return nil,true end
    if s.kind=="b" then
        if v=="1" then return true,true elseif v=="0" then return false,true end
        return nil,false
    end
    if s.kind=="n" then v=tonumber(v) end
    return v,valid(s,v)
end
local function pgdb() return HaploBoxProfessionGuide and HaploBoxProfessionGuide.db end
local function snapshots()
    local d=HB.db
    local g=guid()
    local p=pgdb()
    if not (d and g and H.db and H.db.ui and p and HB.XPSettings and HB.GatheringPresentation and HB.GatheringProgress) then return nil end
    local t={}
    for k in pairs(specs.T) do
        if k=="modifier" then t[k]=p.tooltipModifier or "CTRL"
        elseif HB.TooltipManagement then t[k]=HB.TooltipManagement.Enabled(k) end
    end
    local function coords(fn)
        if type(fn)=="function" then local ok,x,y=pcall(fn);if ok and finite(x,0,1) and finite(y,0,1) then return x,y end end
    end
    local cx,cy=coords(HB.GetControlFractions)
    local bx,by=coords(HB.GetBuffOverviewFractions)
    local x=HB.XPSettings.Get()
    local y=HB.GatheringPresentation.Get()
    local m=HB.GatheringProgress.Get()
    return {B=d,A=H.db.ui,X=x,G=y,M=m,T=t,L=d.lootPlanner or {},R=get(d,"lootPlanner","runGuide") or {},C=d.managementWindow or {},
        P={controlX=cx,controlY=cy,buffX=bx,buffY=by,hotX=get(d,"hotMonitorPos",1),hotY=get(d,"hotMonitorPos",2),
        quickX=get(d,"quickMenuPos",1),quickY=get(d,"quickMenuPos",2)}}
end
local dynamic={W={docked=B(true),scale=N(.35,1.5,1)},Q={x=N(0,1),y=N(0,1)},K={locked=B(true)},D={collapsed=B(false)}}
local function dynamicSource(section,d)
    if section=="W" then return d.windowManagement
    elseif section=="Q" then return d.submenuPositions
    elseif section=="K" then return d.submenuLocks
    elseif section=="D" then return d.quickMenuCollapsed end
end
function U.Encode()
    local source=snapshots()
    if not source then return nil end
    local out={"3"}
    for _,section in ipairs(ordered(specs)) do
        for _,k in ipairs(ordered(specs[section])) do
            out[#out+1]=section.."."..k.."="..encode(specs[section][k],source[section][k])
        end
    end
    -- Only safe scalar layout fields from window dictionaries, never arbitrary saved variables.
    for _,section in ipairs(ordered(dynamic)) do
        local src=dynamicSource(section,HB.db)
        local ids={}
        for k in pairs(type(src)=="table" and src or {}) do if safeID(k) then ids[#ids+1]=k end end
        table.sort(ids)
        if #ids>80 then return nil end
        for _,id in ipairs(ids) do
            local v=src[id]
            local rec=section=="Q" and type(v)=="table" and {x=v[1],y=v[2]}
                or section=="K" and {locked=v} or section=="D" and {collapsed=v} or v
            if type(rec)=="table" then
                local tokens={}
                local good=true
                for _,k in ipairs(ordered(dynamic[section])) do
                    local val=encode(dynamic[section][k],rec[k])
                    if val=="-" then good=false end
                    tokens[#tokens+1]=section.."."..id.."."..k.."="..val
                end
                if good then for _,tok in ipairs(tokens) do out[#out+1]=tok end end
            end
        end
    end
    local text=table.concat(out,";")
    if #text>13000 then return nil end
    return text
end
function U.Decode(payload)
    if type(payload)~="string" or #payload>13000 or payload:sub(1,2)~="3;" then return nil end
    local result,seen,ds={},{},{}
    for s in pairs(specs) do result[s]={} end
    for s in pairs(dynamic) do result[s]={};ds[s]={} end
    for token in payload:sub(3):gmatch("[^;]+") do
        local s,k,v=token:match("^([A-Z])%.([%w_]+)=([^;]+)$")
        local def=s and specs[s] and specs[s][k]
        if def then
            local key=s.."."..k
            if seen[key] then return nil end
            local val,ok=decode(def,v);if not ok then return nil end
            result[s][k]=val;seen[key]=true
        else
            local a,id,field,value=token:match("^([A-Z])%.([%w_]+)%.([%w_]+)=([^;]+)$")
            local spec=a and dynamic[a] and dynamic[a][field]
            if not spec or not safeID(id) then return nil end
            local key=a.."."..id.."."..field
            if seen[key] then return nil end
            local val,ok=decode(spec,value);if not ok then return nil end
            if not result[a][id] then result[a][id]={};ds[a][id]=0 end
            result[a][id][field]=val;ds[a][id]=ds[a][id]+1;seen[key]=true
        end
    end
    for s,fields in pairs(specs) do for k in pairs(fields) do if not seen[s.."."..k] then return nil end end end
    for s,records in pairs(ds) do
        local n=0;for _ in pairs(dynamic[s]) do n=n+1 end
        local total=0;for _,count in pairs(records) do total=total+1;if count~=n or total>80 then return nil end end
    end
    if result.G.scale~=0 and (result.G.scale<100 or result.G.scale%25~=0) then return nil end
    if result.G.iconSize%4~=0 then return nil end
    for _,pair in ipairs({{"controlX","controlY"},{"buffX","buffY"},{"hotX","hotY"},{"quickX","quickY"}}) do
        if (result.P[pair[1]]==nil)~=(result.P[pair[2]]==nil) then return nil end
    end
    if (result.M.x==nil)~=(result.M.y==nil) then return nil end
    return result
end
local function assign(dst,src,fields)
    for k in pairs(fields) do dst[k]=src[k] end
end
local function invoke(fn,...)
    if type(fn)~="function" then return true end
    local ok=pcall(fn,...)
    return ok
end
function U.Apply(payload)
    local data=U.Decode(payload)
    if not data or not snapshots() then return "BAD" end
    if not H.CanEditUI() then return "WAIT" end
    local d,p=HB.db,pgdb()
    local old=HB.XPSettings.PartyVisible()
    assign(d,data.B,specs.B);assign(H.db.ui,data.A,specs.A)
    assign(own(d,"xpPresentation"),data.X,specs.X)
    assign(own(d,"gatheringPresentation"),data.G,specs.G)
    assign(own(d,"gatheringProgress"),data.M,specs.M)
    local tt=tableAt(p,"tooltipManagement")
    for k in pairs(specs.T) do if k~="modifier" then tt[k]=data.T[k] end end
    p.tooltipModifier=data.T.modifier
    local l=tableAt(d,"lootPlanner")
    assign(l,data.L,specs.L);assign(tableAt(l,"runGuide"),data.R,specs.R)
    assign(tableAt(d,"managementWindow"),data.C,specs.C)
    d.windowManagement=data.W
    d.submenuPositions={}
    for id,v in pairs(data.Q) do d.submenuPositions[id]={v.x,v.y} end
    d.submenuLocks={};for id,v in pairs(data.K) do d.submenuLocks[id]=v.locked end
    d.quickMenuCollapsed={};for id,v in pairs(data.D) do d.quickMenuCollapsed[id]=v.collapsed end
    local a=data.P
    d.quickMenuPos=a.quickX and {a.quickX,a.quickY} or nil
    d.hotMonitorPos=a.hotX and {a.hotX,a.hotY} or nil
    -- Keep native per-client Main/Mini, gathering map activation, menu-open state and game settings.
    local ok=true
    local function run(fn,...) if not invoke(fn,...) then ok=false end end
    if a.controlX then run(HB.SetControlFractions,a.controlX,a.controlY) else d.controlsFrac=nil;d.controlsPos=nil;run(HB.ApplyControlPosition) end
    if a.buffX then run(HB.SetBuffOverviewFractions,a.buffX,a.buffY) else run(HB.ResetBuffOverviewPosition) end
    run(HB.SetBuffOverviewUnlocked,d.buffOverviewUnlocked)
    run(HB.SetHotMonitorEnabled,d.hotMonitorEnabled)
    run(HB.SetHotMonitorUnlocked,d.hotMonitorUnlocked)
    if HB.RefreshHotMonitorPosition then run(HB.RefreshHotMonitorPosition) end
    run(HB.SetTeamFrameLocked,d.teamLocked)
    run(HB.XPSettings.ApplyNative)
    run(HB.ApplyGatheringMiniMap)
    if HB.GatheringProgress.ApplyLayout then run(HB.GatheringProgress.ApplyLayout) end
    run(HB.GatheringProgress.Update)
    run(HB.LayoutPartyFrame);run(HB.RefreshPartyFrame)
    run(HB.ApplyBlizzardAuraVisibility);run(HB.RefreshControls)
    if HB.WindowManager then run(HB.WindowManager.RefreshViewport) end
    run(H.UpdateInformationUI);run(H.UpdateBlizzardParty)
    -- Native resizable windows read saved geometry at creation; use reload for an already-created window.
    return ok and "OK" or "BAD"
end
