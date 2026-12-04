from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="92c64443b04d6386ecebbdd4e87790d21bd21673"
BASE_PATH="distribution/jcdrbox-profession-lock/output/JCDRbox_JB26.3.62_Profession_Class_Colors_TEST.zip"
BASE_SHA="0b4fef0b66b266de5dfd6b124c73ea88b69c8c3080725032822cf49eb4a67f46"
VERSION="JB26.3.63"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.62","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.62-TEST"','PG.VERSION = "JB26.3.63-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
m=sub(m,"return {enabled=d.enabled~=false,","return {enabled=d.open==true,")
a=m.index("function M.Eligible()")
b=m.index("-- Resolve the character",a)
m=m[:a]+'''function M.Eligible()
    return HB.db~=nil and PG.db~=nil and type(guid())=="string" and M.Get().enabled
end
'''+m[b:]
a=m.index("    local _,members\n",m.index("function M.Rows()"))
b=m.index("    local order={}",a)
m=m[:a]+'''    local _,members=PG.GetActiveTeam()
    members=members or {}
    if #members==0 then
        local u=HB.UniversalTeam
        if u and u.SoloProfessionTeam then _,members=u.SoloProfessionTeam() end
    elseif call(IsInGroup) then
        members=displayMembers(members)
    end
'''+m[b:]
m=sub(m,'Reopen in Gathering / Profession UI settings.','Reopen from Profession Advisor > Overview.')
m=sub(m,'        d[key]=v\n    elseif key=="scale"','        if key=="enabled" then d.open=v else d[key]=v end\n    elseif key=="scale"')
m=sub(m,'    M.Update();return true\nend\nlocal events=','''    M.Update()
    if PG.RefreshProgressControls then PG.RefreshProgressControls() end
    return true
end
function M.Open()
    return M.Set("enabled",true)
end
function M.Toggle()
    return M.Set("enabled",not M.Get().enabled)
end
local events=''')
a=m.index('    if event=="PLAYER_LOGIN" and hooksecurefunc then')
b=m.index('    if event=="UI_SCALE_CHANGED"',a)
m=m[:a]+m[b:]
save("ProfessionGuide/GatheringProgress.lua",m)
c=read("ConfigUI.lua")
a=c.index("        local M=HB.GatheringProgress")
b=c.index('        label(frame,"MINI UI ADVANCED"',a)
c=c[:a]+c[b:]
a=c.index("            if M then\n                local m=M.Get()")
b=c.index('        end\n        frame:HookScript("OnShow",frame.refreshGather)',a)
c=c[:a]+c[b:]
c=sub(c,'makeWindow("GatheringMapSettings","GATHERING / PROFESSION UI",490,650)','makeWindow("GatheringMapSettings","GATHERING MAP / MINI UI",490,494)')
c=sub(c,'label(frame,"MINI UI ADVANCED",18,-460,452)','label(frame,"MINI UI ADVANCED",18,-316,452)')
c=sub(c,'local y=-486-(i-1)*32','local y=-342-(i-1)*32')
c=c.replace("GATHERING MAP & PROFESSION PROGRESS","GATHERING MAP / MINI UI").replace("XP & PROFESSION SETTINGS","XP & MINI UI SETTINGS")
save("ConfigUI.lua",c)
u=read("ProfessionGuide/UI.lua")
u=sub(u,'main=panel("HaploBoxProfessionAdvisor","JCDRbox | Profession Advisor",690,720)','main=panel("HaploBoxProfessionAdvisor","JCDRbox | Profession Advisor",690,754)')
u=sub(u,'main.status=text(main,"",12,-57,660,muted)','main.status=text(main,"",12,-57,535,muted)')
u=sub(u,'    button(main,"Scan / Sync",555,-34,120,function() PG.RequestSync() end)','''    button(main,"Scan / Sync",555,-34,120,function() PG.RequestSync() end)
    local progress=button(main,"Open Progress",555,-62,120,function()
        local m=HB.ProfessionProgress
        if m then m.Toggle() end
    end)
    local scaleText=text(main,"Progress scale: 100%",12,-92,180,muted)
    button(main,"-",190,-86,30,function()
        local m=HB.ProfessionProgress
        if m then m.Set("scale",m.Get().scale-.1) end
    end)
    button(main,"+",226,-86,30,function()
        local m=HB.ProfessionProgress
        if m then m.Set("scale",m.Get().scale+.1) end
    end)
    button(main,"Reset Progress Layout",264,-86,165,function()
        local m=HB.ProfessionProgress
        if m then m.Set("reset",true) end
    end)
    function PG.RefreshProgressControls()
        local m=HB.ProfessionProgress
        if not m then return end
        local p=m.Get()
        progress:SetText(p.enabled and "Close Progress" or "Open Progress")
        scaleText:SetText("Progress scale: "..math.floor(p.scale*100+.5).."%")
    end''')
u=sub(u,'text(main,"SECONDARY PROFESSIONS",12,-82,650,muted)','text(main,"SECONDARY PROFESSIONS",12,-116,650,muted)')
u=sub(u,'rule(main,-103,690)','rule(main,-137,690)')
u=sub(u,'text(main,"PRIMARY PROFESSIONS",12,-250,650,muted)','text(main,"PRIMARY PROFESSIONS",12,-284,650,muted)')
u=sub(u,'rule(main,-271,690)','rule(main,-305,690)')
u=sub(u,'local y=i<=3 and -109 or -277-math.floor(index/3)*139','local y=i<=3 and -143 or -311-math.floor(index/3)*139')
u=sub(u,'    if not main or not PG.db then return end\n    local team,members=PG.GetActiveTeam()','    if not main or not PG.db then return end\n    if PG.RefreshProgressControls then PG.RefreshProgressControls() end\n    local team,members=PG.GetActiveTeam()')
save("ProfessionGuide/UI.lua",u)
s=read("UISync.lua")
s=sub(s,'    assign(own(d,"gatheringProgress"),data.M,specs.M)','''    local progressPrefs=own(d,"gatheringProgress")
    for k in pairs(specs.M) do
        if k~="enabled" then progressPrefs[k]=data.M[k] end
    end''')
s=sub(s,'    run(HB.GatheringProgress.Update)','    run(HB.GatheringProgress.Update)\n    if HaploBoxProfessionGuide then run(HaploBoxProfessionGuide.RefreshProgressControls) end')
save("UISync.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Progress_Access_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_access.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"profession_progress_follower_access_and_local_visibility_mock":"PASS","prior_regressions":"PASS",
"scope":"Profession Advisor overview owns Open/Close Progress and scale/reset controls. Any character can open monitor in Main or Mini, local saved open state default closed (explicit reopen once on migration), trusted party sync or solo saved roster, untrusted fallback own skills only. UI sync transfers layout not visibility; class colors and independent consumer retained.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
