from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="5b56b7706d61f96fdecb98c27a2f8b3340a1f263"
BASE_PATH="distribution/jcdrbox-complete-ui-sync/output/JCDRbox_JB26.3.57_Complete_UI_Sync_TEST.zip"
BASE_SHA="5b7a1895e6684a000a3a590c8f853b2f2edb03429e9a3b2b73a8d6d87db1b8de"
VERSION="JB26.3.58"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.57","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.57-TEST"','PG.VERSION = "JB26.3.58-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
m=sub(m,"-- JB26.3.56: current leader's gathering progress, using the existing PG stream.","-- JB26.3.58: all learned professions in Team Management display order.")
m=sub(m,"HB.GatheringProgress=M","HB.GatheringProgress=M -- compatibility alias for existing callers and saved settings\nHB.ProfessionProgress=M")
m=sub(m,"return {enabled=d.enabled~=false,unlocked=d.unlocked==true,","return {enabled=d.enabled~=false,unlocked=d.unlocked==true,collapsed=d.collapsed==true,")
a=m.index("local defs=")
b=m.index("local frame,rows",a)
m=m[:a]+(HERE/"Rows.lua").read_text()+"\n"+m[b:]
a=m.index("local function make()")
b=m.index("function M.ApplyLayout()",a)
m=m[:a]+(HERE/"Panel.lua").read_text()+"\n"+m[b:]
m=sub(m,'if key=="enabled" or key=="unlocked" then','if key=="enabled" or key=="unlocked" or key=="collapsed" then')
m=sub(m,'elseif key=="reset" then d.x=nil;d.y=nil;d.scale=1;position()','elseif key=="reset" then d.x=nil;d.y=nil;d.scale=1;d.collapsed=false;position()')
save("ProfessionGuide/GatheringProgress.lua",m)
c=read("ConfigUI.lua")
c=sub(c,'label(frame,"Gathering Progress Monitor (Main UI)"','label(frame,"Profession Progress Monitor (Main UI)"')
c=sub(c,'label(frame,"XP & GATHERING SETTINGS"','label(frame,"XP & PROFESSION SETTINGS"')
c=sub(c,'action("OPEN GATHERING MAP SETTINGS"','action("GATHERING MAP & PROFESSION PROGRESS"')
c=sub(c,'makeWindow("GatheringMapSettings","GATHERING MAP SETTINGS",490,487)','makeWindow("GatheringMapSettings","GATHERING / PROFESSION UI",490,487)')
save("ConfigUI.lua",c)
u=read("UISync.lua")
u=sub(u,'M={enabled=B(true),unlocked=B(false),scale=N(.65,1.5,1),','M={enabled=B(true),unlocked=B(false),collapsed=B(false),scale=N(.65,1.5,1),')
# Version remains v3; accept older v3 packets missing only the new field.
u=sub(u,'if not seen[s.."."..k] then return nil end','if not seen[s.."."..k] then if s=="M" and k=="collapsed" then result.M.collapsed=false else return nil end end')
save("UISync.lua",u)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Progress_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_professions.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"all_professions_team_order_collapse_style_sync_mock":"PASS","prior_regressions":"PASS",
"scope":"Replaces gathering monitor in place; all learned professions in PG catalog (primary then secondary per member); TeamManagement.GetDisplayMembers order filtered to trusted live roster. Header-only collapse, adaptive mousewheel list, original JCDRbox header assets, position/scale saved and collapse synced; old v3 incoming snapshots accepted. Ingame OPEN.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
