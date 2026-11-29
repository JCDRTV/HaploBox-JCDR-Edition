-- JB26.3.25: same MenuStyle window/button primitives and palette as Management.
local PG,HB=HaploBoxProfessionGuide,HaploBox
local accent,muted,silver={.396,.851,1},{.51,.58,.65},{.863,.910,.945}
local function color(t,c) t:SetTextColor(unpack(c)) end
local function text(p,s,x,y,w,c)
    local f=p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",p,"TOPLEFT",x,y);f:SetWidth(w);f:SetJustifyH("LEFT")
    if STANDARD_TEXT_FONT then f:SetFont(STANDARD_TEXT_FONT,11,"OUTLINE") end
    f:SetText(s or "");color(f,c or silver);return f
end
local function button(p,s,x,y,w,fn)
    local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
    b:SetSize(w,23);b:SetPoint("TOPLEFT",p,"TOPLEFT",x,y);b:SetText(s)
    if HB.MenuStyle then HB.MenuStyle.Button(b,"blue") end
    b:SetScript("OnClick",fn);return b
end
local function panel(name,title,w,h)
    local f=CreateFrame("Frame",name,UIParent)
    f:SetSize(w,h);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true)
    f.hbMenuName="Profession Guide"
    if HB.MenuStyle then HB.MenuStyle.Window(f,30) end
    text(f,title,12,-9,w-60,accent)
    button(f,"X",w-40,-3,30,function() f:Hide() end)
    local drag=CreateFrame("Frame",nil,f)
    drag:SetPoint("TOPLEFT",f,"TOPLEFT",0,0);drag:SetSize(w-55,30)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() f:StartMoving() end)
    drag:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    if UIParent.GetHeight and UIParent:GetHeight()>0 then
        f:SetScale(math.min(1,(UIParent:GetHeight()-30)/h,(UIParent:GetWidth()-30)/w))
    end
    f:Hide();return f
end
local function rule(p,y,w)
    local t=p:CreateTexture(nil,"ARTWORK")
    t:SetPoint("TOPLEFT",p,"TOPLEFT",12,y);t:SetSize(w-24,1)
    t:SetColorTexture(.28,.39,.47,.8)
end
local function classColor(r)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
    return c and {c.r,c.g,c.b} or silver
end
local function short(name) return type(name)=="string" and name:match("^%S+") or "?" end
local cards,main,run={},nil,nil
local code,chosen,manualIndex
local function guideRows()
    local r=PG.GetRows(code)
    local out={}
    for _,v in ipairs(r) do if v.skill then out[#out+1]=v end end
    return out
end
local function selected()
    local rows=guideRows()
    for i,r in ipairs(rows) do if r.guid==chosen then return r,i,rows end end
    local r=PG.Lowest(code)
    for i,v in ipairs(rows) do if r and v.guid==r.guid then return v,i,rows end end
    return nil,0,rows
end
local function guideIndex(skill,steps)
    for i,s in ipairs(steps) do if skill>=s.from and skill<s.to then return i end end
    return nil
end
function PG.CreateUI()
    if main then return end
    main=panel("HaploBoxProfessionAdvisor","JCDRbox | Profession Advisor",690,720)
    PG.main=main
    main.team=text(main,"",12,-37,500,accent)
    main.status=text(main,"",12,-57,660,muted)
    button(main,"Scan / Sync",555,-34,120,function() PG.RequestSync() end)
    text(main,"SECONDARY PROFESSIONS",12,-82,650,muted)
    rule(main,-103,690)
    text(main,"PRIMARY PROFESSIONS",12,-250,650,muted)
    rule(main,-271,690)
    for i,k in ipairs(PG.ORDER) do
        local index=i<=3 and i-1 or i-4
        local x=12+(index%3)*224
        local y=i<=3 and -109 or -277-math.floor(index/3)*139
        local box=CreateFrame("Frame",nil,main)
        box:SetPoint("TOPLEFT",main,"TOPLEFT",x,y);box:SetSize(218,133)
        local bg=box:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.063,.137,.196,.75)
        text(box,PG.PROFESSIONS[k].name,8,-5,202,accent)
        local rows={}
        for j=1,5 do
            local nm=text(box,"",8,-25-(j-1)*15,110,silver)
            local skill=text(box,"",119,-25-(j-1)*15,91,silver);skill:SetJustifyH("RIGHT")
            rows[j]={name=nm,skill=skill}
        end
        local empty=text(box,"",8,-25,202,muted)
        button(box,"Open Guide",8,-106,202,function() PG.OpenRun(k) end)
        cards[k]={rows=rows,empty=empty}
    end
    run=panel("HaploBoxProfessionRun","JCDRbox | Profession Guide",470,410)
    PG.run=run
    run.heading=text(run,"",12,-37,445,accent)
    run.member=text(run,"",12,-61,320,silver)
    button(run,"<",359,-55,42,function()
        local _,idx,rows=selected()
        if #rows>0 then chosen=rows[((idx-2)%#rows)+1].guid;manualIndex=nil;PG.RefreshUI() end
    end)
    button(run,">",407,-55,42,function()
        local _,idx,rows=selected()
        if #rows>0 then chosen=rows[(idx%#rows)+1].guid;manualIndex=nil;PG.RefreshUI() end
    end)
    run.skill=text(run,"",12,-88,445,silver)
    run.rank=text(run,"",12,-111,445,muted)
    rule(run,-138,470)
    run.step=text(run,"",12,-151,445,accent)
    run.detail=text(run,"",12,-177,445,silver);run.detail:SetJustifyV("TOP")
    button(run,"Previous",12,-345,100,function()
        if code then manualIndex=math.max(1,(manualIndex or run.currentIndex or 1)-1);PG.RefreshUI() end
    end)
    button(run,"Current step",119,-345,120,function() manualIndex=nil;PG.RefreshUI() end)
    button(run,"Next",246,-345,100,function()
        if code then manualIndex=math.min(math.max(1,#(PG.GUIDES[code] or {})),(manualIndex or run.currentIndex or 1)+1);PG.RefreshUI() end
    end)
    button(run,"Back",353,-345,105,function() run:Hide();main:Show();PG.RefreshUI() end)
    text(run,"Crafting data and farming routes are added in later phases.",12,-380,445,muted)
    main:SetScript("OnShow",function() PG.RefreshUI() end)
    if SlashCmdList and not PG.hookedSlash then
        PG.hookedSlash=true
        local previous=SlashCmdList.HAPLOBOX
        SlashCmdList.HAPLOBOX=function(msg,...)
            local s=(msg or ""):lower():match("^%s*(.-)%s*$")
            if s=="professions" or s=="profession" or s=="prof" then PG.ToggleMain()
            elseif previous then return previous(msg,...) end
        end
    end
    PG.RefreshUI()
end
function PG.RefreshUI()
    if not main or not PG.db then return end
    local team,members=PG.GetActiveTeam()
    main.team:SetText(team and ("TEAM | "..team.name) or "No active saved team")
    local known=0
    for _,r in ipairs(members) do if PG.GetProfessionSkills(r.guid) then known=known+1 end end
    main.status:SetText(known.."/"..#members.." character snapshots | ~ cached | ? unknown | -- not trained")
    for _,k in ipairs(PG.ORDER) do
        local card=cards[k]
        local rows=PG.GetRows(k)
        local low=PG.Lowest(k)
        for i=1,5 do
            local row=rows[i]
            local display=card.rows[i]
            if row then
                display.name:SetText(short(row.name));color(display.name,classColor(row))
                local s=row.skill
                local value=s and (s.skill.."/"..(s.cap>0 and s.cap or "?")) or (row.hasData and "--" or "?")
                if row.status=="cached" then value=value.." ~" end
                display.skill:SetText(value)
                color(display.skill,low and low.guid==row.guid and accent or silver)
            else display.name:SetText("");display.skill:SetText("") end
        end
        card.empty:SetText(#rows==0 and (known<#members and "Awaiting skill data" or "No team member trained") or "")
    end
    if not code or not run:IsShown() then return end
    local row,idx,rows=selected()
    chosen=row and row.guid or nil
    local skill=row and row.skill.skill
    local cap=row and row.skill.cap
    run.heading:SetText(PG.PROFESSIONS[code].name)
    run.member:SetText(row and (row.name.."  ("..idx.."/"..#rows..")") or "General guide")
    color(run.member,row and classColor(row) or silver)
    run.skill:SetText(skill and ("Skill: "..skill.." / "..(cap>0 and cap or "?").."  |  "..row.status) or "No measured skill")
    local band=""
    for _,b in ipairs(PG.BANDS) do if skill and skill<b.endSkill then band=b.name;break end end
    run.rank:SetText(skill and (band~="" and band or "Artisan") or "Train profession to begin")
    local steps=PG.GUIDES[code] or {}
    run.currentIndex=guideIndex(skill or 1,steps)
    local s=steps[manualIndex or run.currentIndex or 1]
    if skill and cap and cap>0 and skill>=cap and cap<300 and not manualIndex then
        run.step:SetText("TRAINER REQUIRED")
        run.detail:SetText("Train the next rank before gaining more skill.")
    elseif s then
        run.step:SetText(s.from.." - "..s.to)
        run.detail:SetText(s.name.."\n"..(s.note or "Verified material calculations will appear in a later phase."))
    else
        run.step:SetText("GUIDE DATABASE NOT LOADED")
        run.detail:SetText("The live skill and character selection are ready.\nVerified crafting steps, trainers and farming zones will be added next.")
    end
end
function PG.OpenRun(k)
    if not PG.db or not PG.PROFESSIONS[k] then return end
    PG.CreateUI();PG.db.selected=k;code=k
    local r=PG.Lowest(k);chosen=r and r.guid or nil;manualIndex=nil
    run:Show();PG.RefreshUI()
end
function PG.ToggleMain()
    if not PG.db then return end
    PG.CreateUI()
    if main:IsShown() then main:Hide() else PG.RequestSync();main:Show();PG.RefreshUI() end
end
SLASH_HBPG1="/hbprof"
SlashCmdList.HBPG=function(msg)
    if msg=="sync" then PG.RequestSync() else PG.ToggleMain() end
end
