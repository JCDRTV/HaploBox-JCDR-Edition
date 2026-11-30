from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="66518f1b50e43479c67c19a8bc698389a00c5f91"
BASE_PATH="distribution/jcdrbox-farming-guide/output/JCDRbox_JB26.3.36_Farming_Guide_TEST.zip"
BASE_SHA="f43f9aac786cd20e3182952b69da7a505db7e00f93efbaae226b23c511f3efa8"
VERSION="JB26.3.37"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.36","## Version: "+VERSION))



# Preserve all .36 transport and windows. Integrate with existing cached skill updates only.
save("ProfessionGuide/Advisor.lua",(HERE/"Advisor.lua").read_text())
save("ProfessionGuide/Tooltip.lua",(HERE/"Tooltip.lua").read_text())
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),
    'PG.VERSION = "JB26.3.36-TEST"','PG.VERSION = "JB26.3.37-TEST"'))
toc=changes["HaploBox/HaploBox.toc"].decode()
matches=list(re.finditer(r"(?m)^([^\r\n]*ProfessionGuide[\\/]Farming\.lua)\r?$",toc))
assert len(matches)==1
old=matches[0].group(0)
save("HaploBox.toc",replace(toc,old,old+"\n"+old.replace("Farming.lua","Advisor.lua")+"\n"+old.replace("Farming.lua","Tooltip.lua")))
core=read("ProfessionGuide/Core.lua")
core=replace(core,"local function refresh() if PG.viewOpen and PG.RefreshUI then PG.RefreshUI() end end",
'''local function refresh()
    if PG.TooltipAdvisor then PG.TooltipAdvisor.Rebuild() end
    if PG.viewOpen and PG.RefreshUI then PG.RefreshUI() end
end''')
core=replace(core,"    PG.db.byGUID[g]={skills=data,updated=now()}",
    "    PG.db.byGUID[g]={skills=data,updated=now()}\n    if PG.TooltipAdvisor then PG.TooltipAdvisor.LocalSnapshot(data) end")
core=replace(core,"local function teamChanged()\n    lastSent=nil",
    "local function teamChanged()\n    if PG.TooltipAdvisor then PG.TooltipAdvisor.Rebuild() end\n    lastSent=nil")
core=replace(core,"        if PG.CreateUI then PG.CreateUI() end",
    "        if PG.CreateUI then PG.CreateUI() end\n        if PG.TooltipAdvisor then PG.TooltipAdvisor.RefreshLocal() end")
core=replace(core,"        teamChanged()\n    else queueScan() end",
'''        teamChanged()
        if event=="PLAYER_ENTERING_WORLD" and PG.TooltipAdvisor and not PG.viewOpen and not hasSubscribers() then
            PG.TooltipAdvisor.RefreshLocal()
        end
    else
        if PG.TooltipAdvisor and not PG.viewOpen and not hasSubscribers()
           and (event=="CHAT_MSG_SKILL" or event=="SKILL_LINES_CHANGED") then
            PG.TooltipAdvisor.RefreshLocal()
        end
        queueScan()
    end''')
save("ProfessionGuide/Core.lua",core)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Tooltip_TEST.zip")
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
    # Existing visibility assertion must include the newly independent farming window.
    old=previous_test.read_text()
    old=replace(old,"PG.SetViewOpen(main:IsShown() or run:IsShown())","PG.SetViewOpen(main:IsShown() or run:IsShown() or farm:IsShown())")
    previous_test.write_text(old+"\n"+subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-farming-guide/test_ui_append.lua"],cwd=ROOT).decode())
    subprocess.run(["lua5.1",str(previous_test),str(addon)],check=True)
    previous_material_test=Path(d)/"test_materials.lua"
    previous_material_test.write_bytes(subprocess.check_output(
        ["git","show",BASE_COMMIT+":distribution/jcdrbox-material-engine/test_materials.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(previous_material_test),str(addon)],check=True)
    inv=Path(d)/"test_inventory.lua"
    inv.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-syndicator-integration/test_inventory.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(inv),str(addon)],check=True)
    farming=Path(d)/"test_farming.lua"
    farming.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-farming-guide/test_farming.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(farming),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_advisor.lua"),str(addon)],check=True)
    for n in ["LootHover.lua","LootAdvisor.lua","ProfessionGuide/Inventory.lua","ProfessionGuide/Materials.lua","ProfessionGuide/UI.lua"]:
        assert (addon/n).read_bytes()==original["HaploBox/"+n],n
    for n in ["Advisor.lua","Tooltip.lua"]:
        code=(addon/"ProfessionGuide"/n).read_text()
        for token in ["C_Timer","OnUpdate","SendAddonMessage","SendInventoryMessage","SendTeamMessage","RequestSync(","RefreshData("]:
            assert token not in code or token=="RefreshData(" and "no RefreshData()" in code, (n,token)
    for name,commit,path,args in [
        ("test_windows.lua","60599434de2bea42857eddc53fae1ad193ec6136","distribution/jcdrbox-window-management/test_windows.lua",[str(addon)]),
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
"recipe_database":"unchanged .36 (18 intermediate recipes)",
"tooltip_advisor_mock":"PASS","party_pawn":"byte-identical .36",
"modifier_default":"CTRL; SHIFT optional; ALT reserved",
"farming_source_count":29,"farming_model_mock":"PASS",
"inventory_policy":"explicit open/manual sync; no automatic bag events; cached bank separate",
"syndicator_mock":"PASS",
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
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
