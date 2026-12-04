from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="bbd2f744340ad50e3b0e112f5753873ddc9ac51c"
BASE_PATH="distribution/jcdrbox-xp-settings/output/JCDRbox_JB26.3.53_XP_Settings_TEST.zip"
BASE_SHA="e8573f8c373a385a4d29888c987601b20dd223aab3c27728b93f51044c2d1185"
VERSION="JB26.3.54"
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
t=sub(read("HaploBox.toc"),"## Version: JB26.3.53","## Version: "+VERSION)
save("HaploBox.toc",sub(t,"GatheringMap.lua\n","GatheringPresentation.lua\nGatheringMap.lua\n"))
save("GatheringPresentation.lua",(HERE/"GatheringPresentation.lua").read_text())
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.53-TEST"','PG.VERSION = "JB26.3.54-TEST"'))
g=read("GatheringMap.lua")
g=sub(g,"-- Find Herbs dots come directly from Lyra's real minimap tracking, not","-- Gathering dots come directly from the local player's native minimap tracking, not")
g=sub(g,"local function restore()\n    if not snapshot or locked() then return false end","local function restore()\n    if HB.GatheringPresentation then HB.GatheringPresentation.HideIndicators() end\n    if not snapshot or locked() then return false end")
g=sub(g,"        m:SetScale(1)\n        m:SetSize(size,size)\n        m:ClearAllPoints()\n        m:SetPoint(\"TOPLEFT\",UIParent,\"TOPLEFT\",8,-8)",'''        local scale=HB.GatheringPresentation and HB.GatheringPresentation.MapScale(size) or 1
        -- Native scale magnifies the rendered blips. Inverse logical size and
        -- scaled offsets preserve the existing physical footprint and anchor.
        m:SetScale(scale)
        m:SetSize(size/scale,size/scale)
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT",UIParent,"TOPLEFT",8/scale,-8/scale)''')
g=sub(g,"    return true\nend\nfunction HB.SetGatheringMapEnabled(on)","    if HB.GatheringPresentation then HB.GatheringPresentation.RefreshIndicators(m) end\n    return true\nend\nfunction HB.SetGatheringMapEnabled(on)")
save("GatheringMap.lua",g)
c=read("ConfigUI.lua")
c=sub(c,'local frame=makeWindow("UILayout","UI LAYOUT",490,712)','local frame=makeWindow("UILayout","UI LAYOUT",490,746)')
c=sub(c,'    label(frame,"XP",18,-632,440):SetTextColor(.396,.851,1)\n    action("OPEN XP SETTINGS",18,-654,447,nil,function() HB.OpenXPSettings() end)','''    label(frame,"XP & GATHERING SETTINGS",18,-632,440):SetTextColor(.396,.851,1)
    action("OPEN XP SETTINGS",18,-654,447,nil,function() HB.OpenXPSettings() end)
    action("OPEN GATHERING MAP SETTINGS",18,-686,447,nil,function() HB.OpenGatheringMapSettings() end)''')
c=sub(c,"function HB.OpenUILayout()\n",(HERE/"GatheringMenu.lua").read_text()+"\nfunction HB.OpenUILayout()\n")
save("ConfigUI.lua",c)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Gathering_Map_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_gather.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-xp-settings","test_xp.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","native_map_scale_and_restore_mock":"PASS","tracking_and_profession_indicator_mock":"PASS","character_and_combat_guard_mock":"PASS",
"prior_xp_menu_assist_universal_regressions":"PASS",
"scope":"Native minimap SetScale plus inverse logical size; AUTO or 100-300% scale; local active Find Minerals/Find Herbs icons and learned Skinning icon, no scanner role. Per-GUID settings, no tracking changes or node database. Native rendered blip size and real-client icon API compatibility require ingame verification.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
