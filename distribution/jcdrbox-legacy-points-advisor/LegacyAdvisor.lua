-- JB26.3.41 | Read-only WoW Forever Legacy advisor.
-- Blizzard Forever UI: LegacySystemUtil.lua, LegacyTree.lua, SharedTraitsDocumentation.lua.
-- Challenge names: https://wowhandbook.com/legacy/challenges/
-- No point purchases, no achievement writes, no addon messages, no polling.
local HB=assert(HaploBox)
local PG=assert(HaploBoxProfessionGuide)
local L={VERSION="JB26.3.41"}
HB.LegacyAdvisor=L
local function secret(v) return issecretvalue and issecretvalue(v) end
local function safe(f,...)
    if type(f)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(f,...)
    if not ok or secret(a) or secret(b) or secret(c) or secret(d) or secret(e) then return nil end
    return a,b,c,d,e
end
local function int(n,max)
    return not secret(n) and type(n)=="number" and n>=0 and n<=max and n==math.floor(n)
end
local function tbl(v) return not secret(v) and type(v)=="table" end
local function text(v) return not secret(v) and type(v)=="string" and v~="" end
local classes={
    {"WARRIOR","Warrior"},{"PALADIN","Paladin"},{"HUNTER","Hunter"},
    {"ROGUE","Rogue"},{"PRIEST","Priest"},{"SHAMAN","Shaman"},
    {"MAGE","Mage"},{"WARLOCK","Warlock"},{"DRUID","Druid"},
}
local crafts={
    {"Alchemy","Alchemist"},{"Blacksmithing","Blacksmith"},{"Enchanting","Enchanter"},
    {"Engineering","Engineer"},{"Leatherworking","Leatherworker"},{"Tailoring","Tailor"},
}
L.catalog={Classes={},Crafting={},Dungeons={}}
local byName={}
local function add(group,name,target,key)
    local x={group=group,name=name,target=target,key=key}
    L.catalog[group][#L.catalog[group]+1]=x;byName[name]=x
end
for _,c in ipairs(classes) do
    for i,n in ipairs({25,45,60}) do
        add("Classes",({"Novice ","Experienced ","Master "})[i]..c[2],n,c[1])
    end
end
for _,c in ipairs(crafts) do
    for i,n in ipairs({150,225,300}) do
        add("Crafting",({"Journeyman ","Expert ","Artisan "})[i]..c[2],n,c[1])
    end
end
for _,n in ipairs({"Novice","Experienced","Master"}) do add("Dungeons",n.." Spelunker",nil,n) end
L.perks={
    {name="Well Rested",tree="ADVENTURE",goal=5,effect="+4% rested XP accrual and cap per rank"},
    {name="Working Overtime",tree="PROFESSIONS",goal=5,effect="+4% skill-up chance per rank"},
    {name="Thrill of Adventure",tree="ADVENTURE",goal=5,effect="+1% Health/Mana recovery per rank after qualifying kills"},
}
local function constants()
    local c=Constants and Constants.LegacyConsts
    if not tbl(c) then return nil end
    for _,k in ipairs({"LEGACY_TREE_PROFESSIONS_ID","LEGACY_TREE_ADVENTURE_ID","LEGACY_POINTS_TRAIT_CURRENCY_ID","LEGACY_REWARD_TRACK_FACTION_ID"}) do
        if not int(c[k],1000000) or c[k]==0 then return nil end
    end
    return c
end
local function spellName(def)
    if not tbl(def) then return nil end
    if text(def.overrideName) then return def.overrideName end
    if int(def.spellID,10000000) and def.spellID>0 then
        local n=safe(C_Spell and C_Spell.GetSpellName,def.spellID)
        if text(n) then return n end
        n=safe(GetSpellInfo,def.spellID)
        if text(n) then return n end
    end
end
local function readRanks(out,treeID,config)
    if not config then return end
    local staged=safe(C_Traits.ConfigHasStagedChanges,config)
    -- Avoid confusing staged/unapplied ranks with the actual character state.
    if staged~=false then return end
    local nodes=safe(C_Traits.GetTreeNodes,treeID)
    if not tbl(nodes) or #nodes>256 then return end
    local seen={}
    for _,id in ipairs(nodes) do
        local node=safe(C_Traits.GetNodeInfo,config,id)
        if tbl(node) and tbl(node.entryIDs) and #node.entryIDs<=20 then
            for _,eid in ipairs(node.entryIDs) do
                local entry=safe(C_Traits.GetEntryInfo,config,eid)
                local def=tbl(entry) and safe(C_Traits.GetDefinitionInfo,entry.definitionID)
                local name=spellName(def)
                for _,p in ipairs(L.perks) do
                    if name==p.name and int(node.currentRank,p.goal) and node.maxRanks==p.goal then
                        if seen[name] and seen[name]~=id then out[name]=nil;seen[name]=false
                        elseif seen[name]~=false then out[name]=node.currentRank;seen[name]=id end
                    end
                end
            end
        end
    end
end
function L.ReadCurrency()
    local out={ranks={}}
    local c=constants()
    if not c then return out end
    local earned=safe(C_MajorFactions and C_MajorFactions.GetCurrentRenownLevel,c.LEGACY_REWARD_TRACK_FACTION_ID)
    if int(earned,10000) then out.earned=earned end
    if not C_Traits then return out end
    local professions=c.LEGACY_TREE_PROFESSIONS_ID
    local adv=c.LEGACY_TREE_ADVENTURE_ID
    local cfg=safe(C_Traits.GetConfigIDByTreeID,professions)
    if int(cfg,10000000) and cfg>0 then
        local currencies=safe(C_Traits.GetTreeCurrencyInfo,cfg,professions,true)
        if tbl(currencies) then
            for _,v in ipairs(currencies) do
                if tbl(v) and v.traitCurrencyID==c.LEGACY_POINTS_TRAIT_CURRENCY_ID then
                    if int(v.quantity,10000) then out.available=v.quantity end
                    if int(v.maxQuantity,10000) then out.cap=v.maxQuantity end
                    if int(v.spent,10000) then out.spent=v.spent end
                    break
                end
            end
        end
        readRanks(out.ranks,professions,cfg)
    end
    local acfg=safe(C_Traits.GetConfigIDByTreeID,adv)
    if int(acfg,10000000) and acfg>0 then readRanks(out.ranks,adv,acfg) end
    return out
end
function L.Recommend(currency)
    if not int(currency.available,10000) then return "Available points unknown",nil end
    if currency.available==0 then return "Earn the next Legacy Point",nil end
    for _,p in ipairs(L.perks) do
        local rank=currency.ranks and currency.ranks[p.name]
        if not int(rank,p.goal) then return "Check "..p.name.." rank in Legacy Tree",nil end
        if rank<p.goal then return p.name.." "..(rank+1).."/"..p.goal,p.name end
    end
    return "Priority build complete; review remaining perks",nil
end
-- Current ruleset's native achievement state only. Unknown is never inferred as incomplete.
-- Names are exact English challenge titles; unsupported locale/unready API => unknown.
function L.ReadChallenges()
    local found={}
    local categories=safe(GetCategoryList)
    if not tbl(categories) or #categories>256 then return found end
    local budget=2048
    for _,cat in ipairs(categories) do
        local n=safe(GetCategoryNumAchievements,cat)
        if int(n,512) then
            for i=1,n do
                budget=budget-1
                if budget<0 then return found end
                local id,name,_,completed=safe(GetAchievementInfo,cat,i)
                if int(id,10000000) and id>0 and text(name) and byName[name] and type(completed)=="boolean" then
                    if found[name] and found[name].id~=id then
                        found[name]={ambiguous=true}
                    elseif not (found[name] and found[name].ambiguous) then
                        local row={id=id,done=completed}
                        if byName[name].group=="Dungeons" then
                            local total=safe(GetAchievementNumCriteria,id)
                            if int(total,100) and total>0 then
                                row.criteria={};row.total=total;row.count=0;local valid=true
                                for j=1,total do
                                    local label,_,done=safe(GetAchievementCriteriaInfo,id,j)
                                    if not text(label) or type(done)~="boolean" then valid=false;break end
                                    row.criteria[#row.criteria+1]={name=label,done=done}
                                    if done then row.count=row.count+1 end
                                end
                                if not valid then row.criteria=nil;row.total=nil;row.count=nil end
                            end
                        end
                        found[name]=row
                    end
                end
            end
        end
    end
    return found
end
local function nameOf(member)
    return text(member.name) and member.name:match("^([^%s%-]+)") or "?"
end
-- Cached active-team data only. Current character gets a fresh read on window refresh.
-- Duplicate classes/professions collapse to the highest observed candidate for each milestone.
function L.TeamProgress()
    local classBest,craftBest={},{}
    local team,members
    if PG.GetActiveTeam then team,members=PG.GetActiveTeam() end
    if not team or not tbl(members) then return classBest,craftBest end
    local me=safe(UnitGUID,"player")
    local localSkills=safe(PG.ReadMySkills)
    local function best(map,key,v,member,cached,cap)
        if not int(v,300) or v<1 or not text(key) then return end
        if not map[key] or v>map[key].value or (v==map[key].value and map[key].cached and not cached) then
            map[key]={name=nameOf(member),value=v,cached=cached,cap=cap,class=member.class}
        end
    end
    local craftSet={}
    for _,c in ipairs(crafts) do craftSet[c[1]]=true end
    for _,m in ipairs(members) do
        if tbl(m) then
            local localMember=m.guid==me
            local level
            if localMember then level=safe(UnitLevel,"player") else level=m.level end
            if int(level,60) then best(classBest,m.class,level,m,not localMember) end
            local snapshot=safe(PG.GetProfessionSkills,m.guid)
            local skills
            if localMember then skills=localSkills elseif tbl(snapshot) then skills=snapshot.skills end
            if tbl(skills) then
                for code,s in pairs(skills) do
                    local p=PG.PROFESSIONS and PG.PROFESSIONS[code]
                    if tbl(p) and craftSet[p.name] and tbl(s) then
                        best(craftBest,p.name,s.skill,m,not localMember,int(s.cap,300) and s.cap or nil)
                    end
                end
            end
        end
    end
    return classBest,craftBest
end
function L.BuildModel(currency,challenges,classBest,craftBest)
    local model={currency=currency,groups={},candidates={}}
    model.recommend=L.Recommend(currency)
    for _,group in ipairs({"Classes","Crafting","Dungeons"}) do
        local rows={};model.groups[group]=rows
        local firstMissing={}
        for _,c in ipairs(L.catalog[group]) do
            local a=challenges[c.name]
            local done
            if a and not a.ambiguous and type(a.done)=="boolean" then done=a.done end
            local state=done==true and "DONE" or done==false and "OPEN" or "UNKNOWN"
            local p=group=="Classes" and classBest[c.key] or group=="Crafting" and craftBest[c.key] or nil
            local row={name=c.name,key=c.key,target=c.target,state=state,progress=p,
                criteria=a and a.criteria,count=a and a.count,total=a and a.total}
            rows[#rows+1]=row
            -- Only next verified missing milestone per class/craft; unknown earlier milestone
            -- blocks a later suggestion rather than counting it twice.
            if state~="DONE" and not firstMissing[c.key] then
                firstMissing[c.key]=true
                if state=="OPEN" then
                    local candidate
                    if p and c.target then
                        candidate={name=c.name,group=group,who=p.name,remaining=math.max(0,c.target-p.value),
                            current=p.value,target=c.target,cached=p.cached,cap=p.cap}
                        if p.cap and p.cap<c.target then candidate.needsTraining=true end
                    elseif group=="Dungeons" and row.total and row.count then
                        candidate={name=c.name,group=group,remaining=row.total-row.count,current=row.count,target=row.total}
                    end
                    if candidate then model.candidates[#model.candidates+1]=candidate end
                end
            end
        end
    end
    -- Rank separately per category; a skill-up is not equivalent to a dungeon or level.
    local order={Crafting=1,Dungeons=2,Classes=3}
    table.sort(model.candidates,function(a,b)
        if a.group~=b.group then return order[a.group]<order[b.group] end
        if a.remaining~=b.remaining then return a.remaining<b.remaining end
        return a.name<b.name
    end)
    return model
end
function L.Refresh()
    local currency=L.ReadCurrency()
    local a,b=L.TeamProgress()
    L.model=L.BuildModel(currency,L.ReadChallenges(),a,b)
    if L.Render then L.Render() end
    return L.model
end
local frame
local tab="Summary"
local function showValue(n) return n==nil and "?" or tostring(n) end
local function color(state)
    if state=="DONE" then return .25,1,.4 elseif state=="OPEN" then return 1,.73,.3 end
    return .65,.69,.74
end
local function rowText(r)
    if r.target and r.progress then
        return r.name.."  -  "..r.progress.name.."  "..r.progress.value.."/"..r.target..
            (r.progress.cached and " (cached)" or "")..(r.progress.cap and r.progress.cap<r.target and " | train" or "")
    elseif r.total then return r.name.."  -  "..r.count.."/"..r.total.." bosses" end
    return r.name
end
local function candidateText(c)
    if c.remaining==0 then return c.name.." - verify credit in native Legacy Challenges" end
    local unit=c.group=="Crafting" and "skill" or c.group=="Classes" and "levels" or "criteria"
    return c.name.."  |  "..(c.who and c.who.."  " or "")..c.current.."/"..c.target..
        "  ("..c.remaining.." "..unit.." left)"..(c.cached and " [cached]" or "")..
        (c.needsTraining and " | train next rank" or "")
end
function L.Rows(model,selected)
    local rows={}
    local function add(s,state) rows[#rows+1]={text=s,state=state} end
    if selected=="Summary" then
        local c=model.currency
        add("Account earned (current ruleset): "..showValue(c.earned),"HEADER")
        add("This character  |  Available: "..showValue(c.available).."  |  Spent: "..showValue(c.spent).."  |  Cap: "..showValue(c.cap))
        add("Recommended next: "..model.recommend,"HEADER")
        for _,p in ipairs(L.perks) do
            local rank=c.ranks and c.ranks[p.name]
            add(p.name.."  "..showValue(rank).."/"..p.goal.."  |  "..p.effect,rank==p.goal and "DONE" or "UNKNOWN")
        end
        add("Next account challenges (active team; cached members marked)","HEADER")
        local count={}
        for _,c in ipairs(model.candidates) do
            count[c.group]=(count[c.group] or 0)+1
            if count[c.group]==1 then add(candidateText(c),"OPEN") end
        end
        if #model.candidates==0 then add("No verified candidate; open native Legacy Challenges / check team data.") end
        add("No automatic spending. Check the game before spending points.")
    else
        for _,r in ipairs(model.groups[selected] or {}) do
            add("["..r.state.."]  "..rowText(r),r.state)
            if r.criteria then
                for _,v in ipairs(r.criteria) do add("    "..(v.done and "[x] " or "[ ] ")..v.name,v.done and "DONE" or "OPEN") end
            end
        end
    end
    return rows
end
function L.Render()
    if not frame or not frame:IsShown() or not L.model then return end
    local rows=L.Rows(L.model,tab)
    local y=0
    for i,r in ipairs(rows) do
        local line=frame.lines[i]
        if not line then
            line=frame.content:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            line:SetJustifyH("LEFT");line:SetJustifyV("TOP")
            line:SetWidth(578);frame.lines[i]=line
        end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT",frame.content,"TOPLEFT",4,-y)
        line:SetText(r.text)
        if r.state=="HEADER" then line:SetTextColor(.396,.851,1)
        elseif r.state then line:SetTextColor(color(r.state))
        else line:SetTextColor(.87,.91,.95) end
        line:Show()
        local h=safe(line.GetStringHeight,line)
        y=y+math.max(23,(type(h)=="number" and h or 14)+7)
    end
    for i=#rows+1,#frame.lines do frame.lines[i]:Hide() end
    frame.content:SetHeight(math.max(1,y+4))
end
local function button(f,label,x,y,w,fn)
    local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    b:SetSize(w,23);b:SetPoint("TOPLEFT",f,"TOPLEFT",x,y);b:SetText(label)
    b:SetScript("OnClick",fn)
    if HB.MenuStyle and HB.MenuStyle.Button then HB.MenuStyle.Button(b,"neutral") end
    return b
end
local function make()
    local f=CreateFrame("Frame","JCDRboxLegacyAdvisor",UIParent,BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(640,475);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true)
    if f.SetBackdrop then
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        f:SetBackdropColor(.045,.07,.095,.98);f:SetBackdropBorderColor(.26,.35,.42,1)
    end
    local title=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("TOPLEFT",f,"TOPLEFT",12,-9);title:SetText("JCDRbox | Legacy Points")
    title:SetTextColor(.396,.851,1)
    local close=button(f,"X",602,-3,26,function() f:Hide() end)
    if HB.MenuStyle and HB.MenuStyle.HeaderTitle then HB.MenuStyle.HeaderTitle(title,f);HB.MenuStyle.CloseButton(close,f) end
    for i,k in ipairs({"Summary","Classes","Crafting","Dungeons"}) do
        local selected=k
        button(f,k,12+(i-1)*113,-36,106,function() tab=selected;f.scroll:SetVerticalScroll(0);L.Render() end)
    end
    button(f,"Refresh",478,-36,100,function() L.Refresh() end)
    local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",f,"TOPLEFT",12,-70);scroll:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-32,14)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(590,1);scroll:SetScrollChild(content)
    f.scroll=scroll;f.content=content;f.lines={}
    f:Hide()
    if HB.WindowManager and HB.WindowManager.Fixed and HB.db then HB.WindowManager.Fixed(f,"LegacyAdvisor") end
    f:SetScript("OnShow",function() L.Refresh();if HB.WindowManager then HB.WindowManager.Open(f) end end)
    return f
end
function L.Open()
    if not frame then frame=make() end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end
local events=CreateFrame("Frame")
for _,e in ipairs({"ACHIEVEMENT_EARNED","CRITERIA_UPDATE","TRAIT_CONFIG_UPDATED","TRAIT_TREE_CURRENCY_INFO_UPDATED",
    "MAJOR_FACTION_RENOWN_LEVEL_CHANGED","PLAYER_LEVEL_UP","SKILL_LINES_CHANGED","GROUP_ROSTER_UPDATE"}) do
    pcall(events.RegisterEvent,events,e)
end
events:SetScript("OnEvent",function()
    if frame and frame:IsShown() then L.Refresh() end
end)
L.events=events
if SlashCmdList then
    SLASH_JCDRLEGACY1="/hblegacy"
    SlashCmdList.JCDRLEGACY=function() L.Open() end
end
