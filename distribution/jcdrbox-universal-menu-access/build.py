from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="bb9618c37d8538afa2a1d05f6c03da411bba3cc6"
BASE_PATH="distribution/jcdrbox-assist-recovery/output/JCDRbox_JB26.3.51_Assist_Recovery_TEST.zip"
BASE_SHA="4843c6e4f4beebe039c305806a05fb443058337226f7f4dc484ff5f641b0f669"
VERSION="JB26.3.52"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def sub(s,old,new,count=1):
    assert s.count(old)==count,(repr(old),s.count(old))
    return s.replace(old,new)
def read(n):return original["HaploBox/"+n].decode()
def save(n,s):changes["HaploBox/"+n]=s.encode()
t=sub(read("HaploBox.toc"),"## Version: JB26.3.51","## Version: "+VERSION)
save("HaploBox.toc",sub(t,"UniversalTeam.lua\n","UniversalTeam.lua\nMenuAccess.lua\n"))
save("MenuAccess.lua",(HERE/"MenuAccess.lua").read_text())
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.51-TEST"','PG.VERSION = "JB26.3.52-TEST"'))
p=read("LootPlanner.lua")
p=sub(p,'function HB.BuildDungeonBiS()\n','''function HB.BuildDungeonBiS()
    if HB.DungeonBiSView.IsBrowse() then return {},"BROWSE ONLY - party scoring not supported for this roster" end
''')
p=sub(p,'local function rebuildVisible()\n    wipe(visibleDungeons)','''local function rebuildVisible()
    wipe(visibleDungeons)
    if HB.DungeonBiSView.IsBrowse() then
        for _,d in ipairs(dungeons) do visibleDungeons[#visibleDungeons+1]=d end
        local perPage=HB.DungeonBiSView.dungeonPageSize or 12
        dungeonPage=math.max(1,math.min(dungeonPage,math.max(1,#visibleDungeons-perPage+1)))
        return #visibleDungeons
    end''')
p=sub(p,'function HB.DungeonBiSForDungeon(dungeonID)\n','''function HB.DungeonBiSForDungeon(dungeonID)
    if HB.DungeonBiSView.IsBrowse() then return nil end
''')
p=sub(p,'''function HB.DungeonBiSEntriesForView()
    local rows={}
    if not chosen then return rows end''','''function HB.DungeonBiSEntriesForView()
    local rows={}
    if not chosen then return rows end
    if HB.DungeonBiSView.IsBrowse() then
        local db=state()
        local collapsed=db and db.advisorCollapsed and db.advisorCollapsed[chosen.id] or {}
        for _,boss in ipairs(bossesFor(chosen)) do
            local drops=rawDrops(chosen,boss.index)
            local expanded=collapsed[boss.index]~=true
            rows[#rows+1]={heading=boss.name,headingBoss=boss.index,headingCount=#drops,headingExpanded=expanded}
            if expanded then
                for _,id in ipairs(drops) do rows[#rows+1]={id=id,unranked=true,browse=true} end
            end
        end
        return rows
    end''')
p=sub(p,'row.percent:SetText(entry.pending and "UNVERIFIED" or "â")','row.percent:SetText(entry.browse and "NOT SCORED" or entry.pending and "UNVERIFIED" or "--")') if 'row.percent:SetText(entry.pending and "UNVERIFIED" or "â")' in p else sub(p,'row.percent:SetText(entry.pending and "UNVERIFIED" or "—")','row.percent:SetText(entry.browse and "NOT SCORED" or entry.pending and "UNVERIFIED" or "--")')
p=sub(p,'HB.DungeonBiSView.header:SetText("BIS LOOT")','HB.DungeonBiSView.header:SetText(HB.DungeonBiSView.IsBrowse() and "DUNGEON DROPS" or "BIS LOOT")')
p=sub(p,'titleText:SetText("PARTY BIS")','titleText:SetText(HB.DungeonBiSView.IsBrowse() and "DUNGEON LOOT - BROWSE" or "PARTY BIS")')
# Title initialization may be different; all replacements are checked.
p=sub(p,'    if chosen then\n        local target=HB.DungeonBiSForDungeon(chosen.id)','''    if chosen and HB.DungeonBiSView.IsBrowse() then
        selectedSummary:SetText(pretty(chosen.name,48).." - unscored drops")
    elseif chosen then
        local target=HB.DungeonBiSForDungeon(chosen.id)''')
p=sub(p,'            b.labels[8]:SetText(tostring(farm and farm.priority or 0))','''            b.labels[8]:SetText(tostring(farm and farm.priority or 0))
            if HB.DungeonBiSView.IsBrowse() then
                for j=4,8 do b.labels[j]:SetText("--") end
                b.priorityDetail=nil;b.priorityDungeon=nil;b.priorityProvisional=nil
            end''')
p=sub(p,'string.format("Farm dungeons %d-%d / %d",','string.format(HB.DungeonBiSView.IsBrowse() and "Dungeons %d-%d / %d" or "Farm dungeons %d-%d / %d",')
p=sub(p,'    if allScan and allScan.running then\n        statusText:SetText("SCANNING...")','''    if HB.DungeonBiSView.IsBrowse() then
        statusText:SetText("BROWSE ONLY - mixed-class Pawn ranking is not yet available")
    elseif allScan and allScan.running then
        statusText:SetText("SCANNING...")''')
p=sub(p,'if allScan and allScan.running then b:Disable();btnState(b,"disabled")','if HB.DungeonBiSView.IsBrowse() or allScan and allScan.running then b:Disable();btnState(b,"disabled")')
p=sub(p,'startAllScan=function(scope, singleDungeon)\n    if scanJob then return end\n    if me()~="Mael" then say("Start full scan on Mael (Team A leader).");return end','''startAllScan=function(scope, singleDungeon)
    HB.DungeonBiSView.RefreshAccess()
    if not HB.MenuAccess.CanOpenLeaderMenu() or HB.DungeonBiSView.IsBrowse() then
        say("Party scan unavailable for this roster; dungeon browsing is available.");return
    end
    if scanJob then return end''')
p=sub(p,'startDungeonScan=function(target)\n    if not target or scanJob then return end','''startDungeonScan=function(target)
    if HB.DungeonBiSView.IsBrowse() or not HB.MenuAccess.CanOpenLeaderMenu() then return end
    if not target or scanJob then return end''')
p=sub(p,'local function addonMessage(message)\n','''local function addonMessage(message)
    if HB.DungeonBiSView.IsBrowse() then return false end
''')
p=sub(p,'local function evaluate(id,exactItemString,allowFuturePercent,signedHover)\n','''local function evaluate(id,exactItemString,allowFuturePercent,signedHover)
    if HB.DungeonBiSView.IsBrowse() then return "NOSCALE",nil,"UNKNOWN",0,0,nil,nil,"UNSUPPORTED" end
''')
p=sub(p,'    if me()~="Mael" then say("Open Loot Advisor on Mael (team leader).") return end','''    if not HB.MenuAccess.CanOpenLeaderMenu() then say("Open Dungeon Loot on the current party leader.") return end
    HB.DungeonBiSView.RefreshAccess()''')
p=sub(p,'    if me()~="Mael" or not d then return end','''    if not d or not HB.MenuAccess.CanOpenLeaderMenu() then return end
    HB.DungeonBiSView.RefreshAccess()''')
p=sub(p,'    if me()~="Mael" then say("Open Run Guide on Mael (Team A leader).") return end','''    if not HB.MenuAccess.CanOpenLeaderMenu() then say("Open Run Guide on the current party leader.") return end
    HB.DungeonBiSView.RefreshAccess()''')
p=sub(p,'function HB.LootPlannerRescan() if me()=="Mael" then startAllScan(scanScope) end end','function HB.LootPlannerRescan() startAllScan(scanScope) end')
p=sub(p,'    if me()~="Mael" then say("Run /hbbiscoverage on Mael after SCAN PARTY BIS.");return end','    if not HB.MenuAccess.CanOpenLeaderMenu() or HB.DungeonBiSView.IsBrowse() then say("Party BiS coverage not available for this roster.");return end')
p=sub(p,'    local d=runSelected\n    if not d then return entries end\n    local farm=HB.DungeonBiSForDungeon(d.id)','''    local d=runSelected
    if not d then return entries end
    if HB.DungeonBiSView.IsBrowse() then
        local rs=runState()
        local opened=rs and rs.expanded[d.id] or {}
        for i,boss in ipairs(runBosses(d)) do
            local drops=rawDrops(d,boss.index)
            local expanded=opened[boss.name]~=false
            entries[#entries+1]={kind="boss",boss=boss,ordinal=i,count=#drops,expanded=expanded,browse=true}
            if expanded then
                for _,id in ipairs(drops) do entries[#entries+1]={kind="item",item={id=id,browse=true}} end
            end
        end
        return entries
    end
    local farm=HB.DungeonBiSForDungeon(d.id)''')
# Avoid false zero BiS scores in the browse selector.
p=sub(p,'b.dungeon=d;b:SetText(pretty(d.name,43)', 'b.dungeon=d;b:SetText(pretty(d.name,43)') # anchor for exact next line
import re
p,n=re.subn(r'(b\.dungeon=d;b:SetText\(pretty\(d\.name,43\))\.\..*?\+"?\\n',r'\1',p) if False else (p,0)
p=sub(p,'tostring(farm and farm.count or 0).." BiS targets")','(HB.DungeonBiSView.IsBrowse() and "browse" or tostring(farm and farm.count or 0).." BiS targets"))')
p=sub(p,'    if progress then\n        runStatus:SetText("SCANNING...")','''    if HB.DungeonBiSView.IsBrowse() then
        runStatus:SetText("BROWSE ONLY - drops not scored")
        runStatus:SetTextColor(.98,.77,.35)
    elseif progress then
        runStatus:SetText("SCANNING...")''')
p=sub(p,'    if allScan and allScan.running then\n        runScanButton:Disable();btnState(runScanButton,"disabled")','''    if HB.DungeonBiSView.IsBrowse() or allScan and allScan.running then
        runScanButton:Disable();btnState(runScanButton,"disabled")''')
p=sub(p,'            if e.certified then row.detail:SetText(tostring(e.count or 0).." OK")','''            if e.browse then row.detail:SetText("DROPS")
            elseif e.certified then row.detail:SetText(tostring(e.count or 0).." OK")''')
p=sub(p,'            if e.certified then row.detail:SetTextColor(.38,.92,.42)','''            if e.browse then row.detail:SetTextColor(.70,.71,.74)
            elseif e.certified then row.detail:SetTextColor(.38,.92,.42)''')
p=sub(p,'            if not item.certified or item.provisional then\n                row.percent:SetText("UNVERIFIED")','''            if item.browse then
                row.percent:SetText("NOT SCORED")
                row.percent:SetTextColor(.70,.71,.74)
                row.pawnArrow:Hide()
            elseif not item.certified or item.provisional then
                row.percent:SetText("UNVERIFIED")''')
# Expand/collapse all works in both the original and browse modes.
p=sub(p,'        if not farm then return end\n        local db=state();if not db then return end','        if not farm and not HB.DungeonBiSView.IsBrowse() then return end\n        local db=state();if not db then return end')
p=sub(p,'        if not farm then return end\n        local opened=db.expanded[runSelected.id] or {}','        if not farm and not HB.DungeonBiSView.IsBrowse() then return end\n        local opened=db.expanded[runSelected.id] or {}')
p=sub(p,'if farm.byBoss[boss.index] and #farm.byBoss[boss.index]>0','if HB.DungeonBiSView.IsBrowse() or (farm and farm.byBoss[boss.index] and #farm.byBoss[boss.index]>0)',4)
# Same old scoring engine, fenced behind a complete approved compatible party.
# No extra chunk locals: the original Lua file is near the 200-local limit.
p=sub(p,'local events=CreateFrame("Frame")','''function HB.DungeonBiSView.IsBrowse()
    return HB.DungeonBiSView.legacyContext==nil
end
function HB.DungeonBiSView.RefreshAccess()
    local v=HB.DungeonBiSView
    local ctx=HB.MenuAccess.LegacyLootContext(canonicalTeamName,names[1],roster)
    if v.legacyContext~=ctx then
        v.legacyContext=ctx
        -- Never reuse ranked results, late cache replies, or queued packets
        -- after the party, its leader, or compatibility context changes.
        scanJob=nil;allScan=nil
        if worker then worker:SetScript("OnUpdate",nil) end
        if cacheFrame then cacheFrame:SetScript("OnUpdate",nil) end
        if batch.frame then batch.frame:SetScript("OnUpdate",nil) end
        wipe(batch.sendQueue);wipe(pendingCache);wipe(scans);wipe(best)
        wipe(evalCache);wipe(advisorCache);wipe(net.acks)
        activeNames=ctx and {me()} or {}
        v.cache=nil
    end
    return not v.IsBrowse()
end
local events=CreateFrame("Frame")''')
p=sub(p,'events:RegisterEvent("PLAYER_LOGIN")','''events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PARTY_LEADER_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")''')
p=sub(p,'    if event=="PLAYER_LOGIN" then\n        registerPrefix()\n        return\n    end','''    if event=="PLAYER_LOGIN" or event=="GROUP_ROSTER_UPDATE" or event=="PARTY_LEADER_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
        if event=="PLAYER_LOGIN" then registerPrefix() end
        HB.DungeonBiSView.RefreshAccess()
        if not HB.MenuAccess.CanOpenLeaderMenu() then
            if frame and frame:IsShown() then frame:Hide() end
            if runFrame and runFrame:IsShown() then runFrame:Hide() end
        else
            if frame and frame:IsShown() then refresh() end
            if runRefresh then runRefresh() end
        end
        return
    end''')
p=sub(p,'    local from=canonicalTeamName(sender)\n    if not from then','''    if HB.DungeonBiSView.IsBrowse() then return end
    local from=HB.MenuAccess.LegacySender(sender,canonicalTeamName,roster)
    if not from then''')
# Item/equipment listeners on other classes must not broadcast or run druid scoring.
p=sub(p,'    if event=="BAG_UPDATE_DELAYED" then\n','    if HB.DungeonBiSView.IsBrowse() and event~="CHAT_MSG_ADDON" then return end\n    if event=="BAG_UPDATE_DELAYED" then\n')
# Do not leave a public entry point dependent on a personal name.
p=sub(p,'    if me()~="Mael" then say("Open Loot Advisor on Mael (team leader).") return end','') if '    if me()~="Mael" then say("Open Loot Advisor on Mael (team leader).") return end' in p else p
save("LootPlanner.lua",p)
a=read("LootAdvisor.lua")
a=sub(a,'function HB.ToggleLootAdvisor()\n','''function HB.ToggleLootAdvisor()
    if not HB.MenuAccess.CanOpenLeaderMenu() then out("Open Dungeon Loot on the current party leader.") return end
    if not HB.MenuAccess.LegacyLootContext(who,names[1],roster) then
        return HB.ToggleLootPlanner()
    end
''')
a=sub(a,'    if not IsInGroup or not IsInGroup() then return end\n    local from=who(sender)','''    if not IsInGroup or not IsInGroup() then return end
    if not HB.MenuAccess.LegacyLootContext(who,names[1],roster) then return end
    local from=HB.MenuAccess.LegacySender(sender,who,roster)''')
save("LootAdvisor.lua",a)
h=read("LootHover.lua")
h=sub(h,'local function eligible()\n','''local function eligible()
    if not HB.MenuAccess.LegacyLootContext(who,ALL[1],TEAM) then return false end
''')
save("LootHover.lua",h)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Universal_Menu_Access_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_menu.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-assist-recovery/test_assist.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-universal-core/test_universal.lua"),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","menu_access_and_browse_mock":"PASS","assist_regression":"PASS","universal_core_mock":"PASS",
"scope":"Actual party leader or solo can open native Dungeon Loot and Run Guide. Unsupported rosters see all AtlasLoot boss drops, unscored, with scan buttons disabled. Original legacy druid ranking remains fenced to compatible approved roster; mixed-class Pawn, Party Pawn, weapon sets and full name removal from legacy scoring remain open. No new private account defaults.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
