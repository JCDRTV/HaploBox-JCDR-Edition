from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="eceb1ae0275b52278c8a77c2361b51f5592d9d63"
BASE_PATH="distribution/jcdrbox-material-engine/output/JCDRbox_JB26.3.34_Material_Engine_TEST.zip"
BASE_SHA="8f814c4abc14fc4ca42ef160c9a3f76a74846e60beb124383e8189a65f3d036c"
VERSION="JB26.3.35"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.34","## Version: "+VERSION))



# Reuse the exact .34 ZIP. Syndicator is a read-only optional dependency.
save("ProfessionGuide/Inventory.lua",(HERE/"Inventory.lua").read_text())
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),
    'PG.VERSION = "JB26.3.34-TEST"','PG.VERSION = "JB26.3.35-TEST"'))
toc=changes["HaploBox/HaploBox.toc"].decode()
matches=list(re.finditer(r"(?m)^([^\r\n]*ProfessionGuide[\\/]Materials\.lua)\r?$",toc))
assert len(matches)==1
old=matches[0].group(0)
toc=replace(toc,old,old+"\n"+old.replace("Materials.lua","Inventory.lua"))
deps=list(re.finditer(r"(?mi)^## OptionalDeps:[^\r\n]*",toc))
if deps:
    assert len(deps)==1
    old=deps[0].group(0)
    if "Syndicator" not in old: toc=replace(toc,old,old+", Syndicator")
else:
    toc=replace(toc,"## Version: "+VERSION,"## Version: "+VERSION+"\n## OptionalDeps: Syndicator")
save("HaploBox.toc",toc)
core=read("ProfessionGuide/Core.lua")
core=replace(core,"local lastSent\n","PG.SendInventoryMessage=send\nlocal lastSent\n")
core=replace(core,'        if msg=="R|" then',
    '        if msg:sub(1,2)=="I|" then\n'
    '            if PG.Inventory then PG.Inventory.Receive(g,msg) end\n'
    '            return\n'
    '        end\n'
    '        if msg=="R|" then')
save("ProfessionGuide/Core.lua",core)
engine=read("ProfessionGuide/Materials.lua")
engine=replace(engine,'''    local plan, err = M.PlanStep(step, skill, goal, {
        manualBrowse = manualIndex ~= nil
    })''','''    local stock,stockStatus,inventoryDetail
    if PG.Inventory and PG.Inventory.open then
        stock,stockStatus,inventoryDetail=PG.Inventory.Stock(step)
    end
    local plan, err = M.PlanStep(step, skill, goal, {
        manualBrowse = manualIndex ~= nil, stock=stock, stockStatus=stockStatus
    })''')
engine=replace(engine,"    plan.profession = code","    plan.inventoryDetail=inventoryDetail\n    plan.profession = code")
save("ProfessionGuide/Materials.lua",engine)
ui=read("ProfessionGuide/UI.lua")
ui=replace(ui,'    text(run,"Craft counts are estimates, not bag/bank inventory totals.",12,-524,512,muted)',
'''    run.stockLabel=text(run,"Stock: Unknown",12,-524,390,muted)
    button(run,"Sync Stock",415,-518,112,function()
        if PG.Inventory then PG.Inventory.Sync(run.inventoryStep);PG.RefreshUI() end
    end)''')
ui=replace(ui,"    local function visibility()\n",
    "    local function visibility()\n"
    "        if PG.Inventory and not run:IsShown() then PG.Inventory.Close() end\n")
ui=replace(ui,'''    if PG.Materials and PG.Materials.Recalculate then
        PG.Materials.Recalculate(code,row,s,objective,manualIndex)
    end''','''    run.inventoryStep=(manualIndex or objective.state=="step") and s or nil
    if PG.Materials and PG.Materials.Recalculate then
        PG.Materials.Recalculate(code,row,run.inventoryStep,objective,manualIndex)
    end
    if run.stockLabel and PG.Inventory then
        run.stockLabel:SetText(PG.Inventory.Label(run.inventoryStep))
    end''')
ui=replace(ui,"    run:Show();HB.WindowManager.Open(run);PG.RefreshUI()",
'''    if PG.Inventory then PG.Inventory.Close() end
    run:Show();HB.WindowManager.Open(run);PG.RefreshUI()
    if PG.Inventory then PG.Inventory.Open(run.inventoryStep);PG.RefreshUI() end''')
save("ProfessionGuide/UI.lua",ui)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Syndicator_Integration_TEST.zip")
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
    previous_material_test=Path(d)/"test_materials.lua"
    previous_material_test.write_bytes(subprocess.check_output(
        ["git","show",BASE_COMMIT+":distribution/jcdrbox-material-engine/test_materials.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(previous_material_test),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_inventory.lua"),str(addon)],check=True)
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
"recipe_database":"unchanged .34 (11 seed recipes)",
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
