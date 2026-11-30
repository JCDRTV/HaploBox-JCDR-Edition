from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="aa0ecae2749b0ecdca56e356bd400499245ba1a7"
BASE_PATH="distribution/jcdrbox-profession-guide/output/JCDRbox_JB26.3.33_Profession_Guide_TEST.zip"
BASE_SHA="559883c199643654a42d2e2efd2d33daf0d7eade4d8e1c2d346d80f5335dd4b9"
VERSION="JB26.3.34"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def replace(s,old,new):
    assert s.count(old)==1,repr(old)
    return s.replace(old,new,1)
def block(s,start,end,new):
    assert s.count(start)==1 and s.count(end)==1,(start,end)
    a=s.index(start);b=s.index(end,a)
    return s[:a]+new+s[b:]
def read(n):return original["HaploBox/"+n].decode()
def save(n,s):changes["HaploBox/"+n]=s.encode()
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.33","## Version: "+VERSION))



# The packaged .33 ZIP, not the repository's root addon, is the sole binary base.
db=json.loads((HERE/"recipes.json").read_text())
assert db["version"]==VERSION and len(db["recipes"])>0
def lua(v):
    if isinstance(v,str):return json.dumps(v,ensure_ascii=False)
    if isinstance(v,bool):return "true" if v else "false"
    if isinstance(v,(int,float)):return str(v)
    if isinstance(v,list):return "{"+",".join(lua(x) for x in v)+"}"
    if isinstance(v,dict):return "{"+",".join("["+lua(k)+"]="+lua(x) for k,x in v.items())+"}"
    raise TypeError(v)
known={}
for k,v in db["recipes"].items():
    assert isinstance(k,str) and k and isinstance(v["output"],int) and v["output"]>0
    assert v["source"].startswith("https://www.wow-professions.com/forever/")
    assert len(v["ingredients"])>0
    known[k]={"output":v["output"],"ingredients":v["ingredients"],
              "source":v["source"],"note":v.get("note","")}
    for item in v["ingredients"]:
        assert isinstance(item["item"],str) and item["item"]
        assert isinstance(item["count"],int) and item["count"]>0
raw={name:True for name in db["raw"]}
assert set(raw).isdisjoint(known)
engine=(HERE/"MaterialEngine.lua").read_text()
assert engine.count("__JCDR_RECIPES__")==1 and engine.count("__JCDR_RAW__")==1
engine=engine.replace("__JCDR_RECIPES__",lua(known)).replace("__JCDR_RAW__",lua(raw))
save("ProfessionGuide/Materials.lua",engine)
data=replace(read("ProfessionGuide/Data.lua"),
             'PG.VERSION = "JB26.3.33-TEST"','PG.VERSION = "JB26.3.34-TEST"')
save("ProfessionGuide/Data.lua",data)
toc=changes["HaploBox/HaploBox.toc"].decode()
matches=list(re.finditer(r"(?m)^([^\\r\\n]*ProfessionGuide[\\\\/]Data\\.lua)\\r?$",toc))
assert len(matches)==1,"could not identify unique TOC guide module entry"
old=matches[0].group(0)
new=old+"\\n"+old.replace("Data.lua","Materials.lua")
toc=replace(toc,old,new)
save("HaploBox.toc",toc)
ui=read("ProfessionGuide/UI.lua")
anchor='    else run.nextStep:SetText("") end\\nend'
assert ui.count(anchor)==1,"guide refresh anchor changed"
ui=replace(ui,anchor,'    else run.nextStep:SetText("") end\\n'
    '    if PG.Materials and PG.Materials.Recalculate then\\n'
    '        PG.Materials.Recalculate(code,row,s,objective,manualIndex)\\n'
    '    end\\nend')
save("ProfessionGuide/UI.lua",ui)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Material_Engine_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    previous_test=Path(d)/"test_guide.lua"
    previous_test.write_bytes(subprocess.check_output(
        ["git","show",BASE_COMMIT+":distribution/jcdrbox-profession-guide/test_guide.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(previous_test),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_materials.lua"),str(addon)],check=True)
    for name,commit,path,args in [
        ("test_windows.lua",BASE_COMMIT,"distribution/jcdrbox-window-management/test_windows.lua",[str(addon)]),
        ("test_quick.lua","8def63b34a837395077ef80f84da7644200be1ca","distribution/jcdrbox-quick-menu/test_quick.lua",[str(addon)]),
        ("test_style.lua","657d747771fff73eca4284adc3a45ba9d8d0fd62","distribution/jcdrbox-management-style/test_style.lua",[str(addon)]),
        ("test_bars.lua","7e575f758ef9f90f14f7622d7e97731b9996db83","distribution/jcdrbox-party-bars/test_bars.lua",[str(addon)]),
        ("test_header.lua","e3457ff9bc1e5a1774e6a46146edfd27506e8c08","distribution/jcdrbox-party-header/test_header.lua",[str(addon)]),
        ("test_startup.lua","f4241451c9bfc5f2de26389f3f3da506784fff35","distribution/jcdrbox-macro-startup/test_startup.lua",[str(addon)]),
        ("test_macro.lua","e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_macro.lua",[str(addon)]),
        ("test_sync.lua","e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_sync.lua",[str(addon)]),
        ("test_box.lua","cf3969c36f676d642301b63fddf2745b6d9297e4","distribution/jcdrbox-assist-migration/test_box.lua",[str(addon/"BoxMode.lua"),str(addon/"Gameplay.lua")])]:
        p=Path(d)/name
        test=subprocess.check_output(["git","show",commit+":"+path],cwd=ROOT)
        if name=="test_header.lua":
            # Expected centerline changed 24px -> 30px, same horizontal alignment.
            old=b"HB.LayoutPartyResourceColumns(header,summaryGold,summaryBags,summaryBagIcon,width,-12)"
            assert test.count(old)==1
            test=test.replace(old,b"HB.LayoutPartyResourceColumns(header,summaryGold,summaryBags,summaryBagIcon,width,-HB.MenuStyle.HEADER_HEIGHT/2)")
        p.write_bytes(test)
        subprocess.run(["lua5.1",str(p),*args],check=True)
    for n in changes:
        if n in original and n.endswith(".lua"):
            old,new=original[n].decode(),changes[n].decode()
            for token in ["C_Timer.NewTicker","C_Timer.After",'SetAttribute("unit"',"HB.SendTeamMessage"]:
                assert new.count(token)==old.count(token),(n,token)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,
"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),
"verified_recipe_count":len(known),"missing_recipe_policy":"unresolved, not raw",
"modified_files":sorted(set(changes)&set(original)),
"new_files":sorted(set(changes)-set(original)),
"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","material_engine_mock":"PASS",
"leveling_guide_mock":"PASS","window_management_mock":"PASS",
"quick_menu_model_mock":"PASS","style_mock":"PASS","party_bars_mock":"PASS",
"party_header_geometry_mock":"PASS","startup_mock":"PASS",
"macro_recovery_mock":"PASS","profession_sync_mock":"PASS",
"existing_box_regression":"PASS","zip_crc":"PASS",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\\n")
print(json.dumps(report,indent=2))
