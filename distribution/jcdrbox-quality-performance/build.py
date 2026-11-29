#!/usr/bin/env python3
from pathlib import Path
import hashlib, json, subprocess, zipfile, io, tempfile, shutil
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent.parent
BASE_COMMIT="1beebebed01c53c529b336146939a01cace1ed78"
BASE_PATH="distribution/jcdrbox-profession-core/output/JCDRbox_JB26.3.25_Profession_Core_TEST.zip"
BASE_SHA="3066cc5ea89f663bd2371707ce798f4622c81c1ba4a786f3ab260a03a361ad25"
VERSION="JB26.3.26"
def replace(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
base=subprocess.check_output(["git","show",f"{BASE_COMMIT}:{BASE_PATH}"],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Quality_Performance_TEST.zip")
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
    info=z.infolist()
def read(n):return original["HaploBox/"+n].decode()
changes={}
def save(n,s):changes["HaploBox/"+n]=s.encode()
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.25","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.25-TEST"','PG.VERSION = "JB26.3.26-TEST"'))
s=read("ProfessionGuide/Core.lua")
s=replace(s,"local sessionSeen={}","local sessionSeen={}\nlocal subscribers={}\nlocal function hasSubscribers()\n    for g in pairs(subscribers) do\n        local u=unitFor(g)\n        if not u or not planned(g) or call(UnitIsConnected,u)~=true then subscribers[g]=nil end\n    end\n    return next(subscribers)~=nil\nend\nPG.viewOpen=false")
s=replace(s,'local status=connected and sessionSeen[g] and "live" or "cached"','local status=PG.viewOpen and connected and sessionSeen[g] and "live" or "cached"')
s=replace(s,"local function refresh() if PG.RefreshUI then PG.RefreshUI() end end","local function refresh() if PG.viewOpen and PG.RefreshUI then PG.RefreshUI() end end")
s=replace(s,"function PG.Broadcast(force)\n    if not PG.db then return end","function PG.Broadcast(force)\n    if not PG.db or not hasSubscribers() then return end")
s=replace(s,'function PG.RequestSync()\n    PG.ScanMySkills()\n    PG.Broadcast(true)\n    send("R|")\nend','''function PG.RequestSync()
    if not PG.db or not PG.viewOpen then return end
    PG.ScanMySkills()
    PG.Broadcast(true)
    send("R|")
end
function PG.SetViewOpen(open)
    open=not not open
    if PG.viewOpen==open then return end
    PG.viewOpen=open
    if open then
        sessionSeen={}
        PG.RequestSync()
    else
        send("X|")
        sessionSeen={}
    end
end''')
s=replace(s,"local function queueScan()\n    if pending then return end","local function queueScan()\n    if pending or (not PG.viewOpen and not hasSubscribers()) then return end")
s=replace(s,"            pending=false\n            PG.ScanMySkills()","            pending=false\n            if not PG.viewOpen and not hasSubscribers() then return end\n            PG.ScanMySkills()")
s=replace(s,"local function teamChanged()\n    lastSent=nil\n    PG.RequestSync()\nend","""local function teamChanged()
    lastSent=nil
    if PG.viewOpen then PG.RequestSync()
    elseif hasSubscribers() then PG.ScanMySkills();PG.Broadcast(true) end
end""")
s=replace(s,'"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","CHAT_MSG_ADDON"','"PLAYER_LOGIN","PLAYER_LOGOUT","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","UNIT_CONNECTION","CHAT_MSG_ADDON"')
s=replace(s,"        PG.ScanMySkills()\n        if PG.CreateUI then PG.CreateUI() end","        if PG.CreateUI then PG.CreateUI() end")
s=replace(s,'        if msg=="R|" then PG.Broadcast(true)\n        elseif msg:sub(1,2)=="S|" then accept(g,msg) end','''        if msg=="R|" then
            subscribers[g]=true
            PG.ScanMySkills()
            PG.Broadcast(true)
        elseif msg=="X|" then subscribers[g]=nil
        elseif PG.viewOpen and msg:sub(1,2)=="S|" then accept(g,msg) end''')
s=replace(s,'    elseif event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_ENTERING_WORLD" then','''    elseif event=="PLAYER_LOGOUT" then
        PG.SetViewOpen(false)
    elseif event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_ENTERING_WORLD" or event=="UNIT_CONNECTION" then''')
save("ProfessionGuide/Core.lua",s)
s=read("ProfessionGuide/UI.lua")
s=replace(s,'local accent,muted,silver={.396,.851,1},{.51,.58,.65},{.863,.910,.945}','''local accent,muted,silver={.396,.851,1},{.51,.58,.65},{.863,.910,.945}
local white,red,green={1,1,1},{1,.27,.27},{.33,.8,.47}
local function skillColor(s)
    if not s then return muted end
    if s.skill>=300 and s.cap>=300 then return green end
    if s.cap>0 and s.skill>=s.cap then return red end
    return white
end
PG.SkillColor=skillColor''')
s=replace(s,'        text(box,PG.PROFESSIONS[k].name,8,-5,202,accent)','''        local icon=box:CreateTexture(nil,"ARTWORK")
        icon:SetSize(18,18);icon:SetPoint("TOPLEFT",box,"TOPLEFT",8,-3)
        icon:SetTexture(PG.PROFESSIONS[k].icon)
        text(box,PG.PROFESSIONS[k].name,31,-5,179,accent)''')
s=replace(s,'    run.heading=text(run,"",12,-37,445,accent)','''    run.icon=run:CreateTexture(nil,"ARTWORK")
    run.icon:SetSize(21,21);run.icon:SetPoint("TOPLEFT",run,"TOPLEFT",12,-34)
    run.heading=text(run,"",40,-37,405,accent)''')
s=replace(s,'function() run:Hide();main:Show();PG.RefreshUI() end','function() main:Show();run:Hide();PG.RefreshUI() end')
s=replace(s,'    main:SetScript("OnShow",function() PG.RefreshUI() end)','''    local function visibility()
        PG.SetViewOpen(main:IsShown() or run:IsShown())
        if PG.viewOpen then PG.RefreshUI() end
    end
    main:HookScript("OnShow",visibility);main:HookScript("OnHide",visibility)
    run:HookScript("OnShow",visibility);run:HookScript("OnHide",visibility)''')
s=replace(s,'        local low=PG.Lowest(k)\n','')
s=replace(s,'                color(display.skill,low and low.guid==row.guid and accent or silver)','                color(display.skill,skillColor(s))')
s=replace(s,'    run.heading:SetText(PG.PROFESSIONS[code].name)','    run.heading:SetText(PG.PROFESSIONS[code].name)\n    run.icon:SetTexture(PG.PROFESSIONS[code].icon)')
s=replace(s,'    local band=""','    color(run.skill,skillColor(row and row.skill))\n    local band=""')
s=replace(s,'else PG.RequestSync();main:Show();PG.RefreshUI() end','else main:Show();PG.RefreshUI() end')
save("ProfessionGuide/UI.lua",s)
s=read("BoxMode.lua")
s=replace(s,'function HB.EnsureKnownBoxSpell(name,spell,kind)','function HB.EnsureKnownBoxSpell(name,spell,kind,adoptOnly)')
s=replace(s,'    if not sameBody(current,desired) and not changeMacro(name,desired) then','    if not adoptOnly and not sameBody(current,desired) and not changeMacro(name,desired) then')
s=replace(s,'        leaderBody=leader,applied=profile}','        leaderBody=leader,applied=not adoptOnly and profile or nil}')
s=replace(s,'    local ok,err=updateMacros(enabled)\n    if not ok then','''    if enabled and HB.RecoverMissingMacroRegistry then HB.RecoverMissingMacroRegistry() end
    local ok,err=updateMacros(enabled)
    if not ok then''')
save("BoxMode.lua",s)
s=read("MacroLibrary.lua")
s=replace(s,'function HB.PickupMacroPreset(id)','''-- Automatic recovery only for exact canonical, unregistered character macros.
-- Registration is done before the existing transactional profile apply.
function HB.RecoverMissingMacroRegistry()
    if locked() or type(MAX_ACCOUNT_MACROS)~="number" or not HB.EnsureKnownBoxSpell then return 0 end
    local reg=myRegistry() or {}
    local n=0
    for _,entry in ipairs(activeSpells()) do
        if entry.spell and not entry.passive and not reg[entry.name] then
            local idx=macroIndex(entry.name)
            if idx and idx>MAX_ACCOUNT_MACROS then
                local ok=HB.EnsureKnownBoxSpell(entry.name,entry.spell,entry.kind,true)
                if ok then n=n+1 end
            end
        end
    end
    return n
end
function HB.PickupMacroPreset(id)''')
s=replace(s,'    rows.sync=namedButton(spellContent,"Sync Team",335,-352,98,22,function()','''    rows.repair=namedButton(spellContent,"Repair Macros",12,-384,132,22,function()
        if locked() then say("Repair macros after combat.");return end
        HB.RepairExistingMacroPresets()
        HB.RefreshMacroMenu()
    end)
    local repairEvents=CreateFrame("Frame",nil,panel)
    repairEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
    repairEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
    local function refreshRepair() rows.repair:SetEnabled(not locked()) end
    repairEvents:SetScript("OnEvent",refreshRepair)
    panel:HookScript("OnShow",refreshRepair)
    refreshRepair()
    rows.sync=namedButton(spellContent,"Sync Team",335,-352,98,22,function()''')
# Existing notice is at y=-470; repair button y=-467 relative to panel would overlap.
# Move repair to the unused header space, outside spell grid and footer.
s=replace(s,'rows.repair=namedButton(spellContent,"Repair Macros",12,-384,132,22','rows.repair=namedButton(panel,"Repair Macros",460,-7,132,22')
save("MacroLibrary.lua",s)
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for item in info:z.writestr(item,changes.get(item.filename,original[item.filename]))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    for n in original:assert z.read(n)==changes.get(n,original[n]),n
    z.extractall(d)
    addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_macro.lua"),str(addon)],check=True)
    # Re-run the existing BOX profile regression from the immutable earlier release.
    old=subprocess.check_output(["git","show","cf3969c36f676d642301b63fddf2745b6d9297e4:distribution/jcdrbox-assist-migration/test_box.lua"],cwd=ROOT)
    p=Path(d)/"test_box.lua";p.write_bytes(old)
    subprocess.run(["lua5.1",str(p),str(addon/"BoxMode.lua"),str(addon/"Gameplay.lua")],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","profession_sync_mock":"PASS","macro_recovery_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
