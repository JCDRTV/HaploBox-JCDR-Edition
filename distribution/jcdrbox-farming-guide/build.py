from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="3c0f323d2a2ca689146d2b7061f4c671d328caf7"
BASE_PATH="distribution/jcdrbox-syndicator-integration/output/JCDRbox_JB26.3.35_Syndicator_Integration_TEST.zip"
BASE_SHA="b020f318ca46e048e33addfebdc3a4c8aa4bb28f1f64a9b631cea239dac44043"
VERSION="JB26.3.36"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.35","## Version: "+VERSION))



# Preserve .35 protocol and extend only view/model code.
def lua(v):
    if isinstance(v,str):return json.dumps(v,ensure_ascii=False)
    if isinstance(v,bool):return "true" if v else "false"
    if isinstance(v,int):return str(v)
    if isinstance(v,list):return "{"+",".join(lua(x) for x in v)+"}"
    if isinstance(v,dict):return "{"+",".join("["+lua(k)+"]="+lua(x) for k,x in v.items())+"}"
    raise TypeError(v)
sources=json.loads((HERE/"sources.json").read_text())
for item,record in sources.items():
    assert record["source"].startswith("https://www.wow-professions.com/forever/")
    assert record["kind"] and record["location"]
save("ProfessionGuide/Farming.lua",replace((HERE/"Farming.lua").read_text(),"__SOURCES__",lua(sources)))
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),
    'PG.VERSION = "JB26.3.35-TEST"','PG.VERSION = "JB26.3.36-TEST"'))
toc=changes["HaploBox/HaploBox.toc"].decode()
matches=list(re.finditer(r"(?m)^([^\r\n]*ProfessionGuide[\\/]Inventory\.lua)\r?$",toc))
assert len(matches)==1
old=matches[0].group(0)
save("HaploBox.toc",replace(toc,old,old+"\n"+old.replace("Inventory.lua","Farming.lua")))
engine=read("ProfessionGuide/Materials.lua")
extra=json.loads((HERE/"recipes.json").read_text())
for item,recipe in extra["recipes"].items():
    assert recipe["output"]==1 and recipe["source"].startswith("https://www.wow-professions.com/forever/")
    assert all(isinstance(m["count"],int) and m["count"]>0 for m in recipe["ingredients"])
engine=replace(engine,'M.VERSION = "JB26.3.34"', 'M.VERSION = "JB26.3.36"\n'
    +'for name,recipe in pairs('+lua(extra["recipes"])+') do assert(not M.RECIPES[name]);M.RECIPES[name]=recipe end\n'
    +'for name in pairs('+lua({name:True for name in set(extra["raw"])|set(sources)})+') do if not M.RECIPES[name] then M.RAW[name]=true end end')
engine=replace(engine,"stockUsed = {}, stockRemaining = stock, raw = {},",
    "stockUsed = {}, carryUsed = {}, byTarget = {}, stockRemaining = stock, raw = {},")
engine=replace(engine,"            carry[item] = carry[item] - extra",
    "            add(result.carryUsed,item,extra)\n            carry[item] = carry[item] - extra")
engine=replace(engine,'''            add(result.requested, target.item, target.count)
            demand(target.item, target.count, 0)''','''            add(result.requested, target.item, target.count)
            local fields={"required","stockUsed","carryUsed","raw","unresolved","crafts"}
            local before={}
            for _,field in ipairs(fields) do
                before[field]={}
                for item,n in pairs(result[field]) do before[field][item]=n end
            end
            demand(target.item, target.count, 0)
            local targetPlan=result.byTarget[target.item] or {}
            result.byTarget[target.item]=targetPlan
            for _,field in ipairs(fields) do
                targetPlan[field]=targetPlan[field] or {}
                for item,n in pairs(result[field]) do
                    local delta=n-(before[field][item] or 0)
                    if delta>0 then add(targetPlan[field],item,delta) end
                end
            end''')
# Cached stock cannot be treated as confirmed even for a deterministic recipe.
engine=replace(engine,"plan.confirmedRawNeed = plan.complete and not plan.estimated",
    'plan.confirmedRawNeed = plan.complete and not plan.estimated and plan.stockStatus=="live"')
save("ProfessionGuide/Materials.lua",engine)
inventory=read("ProfessionGuide/Inventory.lua")
inventory=replace(inventory,"if PG.run and PG.run:IsShown() and PG.RefreshUI then PG.RefreshUI() end",
    "if ((PG.run and PG.run:IsShown()) or (PG.farm and PG.farm:IsShown())) and PG.RefreshUI then PG.RefreshUI() end")
save("ProfessionGuide/Inventory.lua",inventory)
ui=read("ProfessionGuide/UI.lua")
ui=replace(ui,"function PG.CreateUI()",(HERE/"ui.lua").read_text()+"\nfunction PG.CreateUI()")
ui=replace(ui,'run=panel("HaploBoxProfessionRun","JCDRbox | Leveling Guide",540,550)',
    'run=panel("HaploBoxProfessionRun","JCDRbox | Leveling Guide",540,620)')
# panel's ID differentiates all three windows.
ui=replace(ui,'name=="HaploBoxProfessionAdvisor" and "ProfessionOverview" or "ProfessionLeveling"',
    'name=="HaploBoxProfessionAdvisor" and "ProfessionOverview" or (name=="HaploBoxProfessionFarm" and "ProfessionFarming" or "ProfessionLeveling")')
ui=replace(ui,'    run.detail=text(run,"",12,-225,512,silver);run.detail:SetJustifyV("TOP")',
'''    run.craft=text(run,"",12,-225,512,accent)
    run.detail=text(run,"",12,-247,512,silver);run.detail:SetJustifyV("TOP")
    text(run,"REQUIRED MATERIALS                    NEED / STOCK / MISSING",12,-325,512,muted)
    run.materialRows={}
    for i=1,5 do
        local b
        b=rowButton(run,-344-(i-1)*23,function()
            if b.item then selectedMaterial=b.item;farm.page=1;openFarm() end
        end)
        run.materialRows[i]=b
    end
    button(run,"<",12,-462,42,function() run.materialPage=math.max(1,(run.materialPage or 1)-5);PG.RefreshUI() end)
    button(run,">",60,-462,42,function() run.materialPage=(run.materialPage or 1)+5;PG.RefreshUI() end)
    run.materialCount=text(run,"",112,-465,180,muted)
    button(run,"Farming Guide",365,-462,162,openFarm)''')
ui=replace(ui,'run.nextStep=text(run,"",12,-421,512,accent)','run.nextStep=text(run,"",12,-490,512,accent)')
ui=replace(ui,'run.source=text(run,"",12,-462,512,muted)','run.source=text(run,"",12,-518,512,muted)')
ui=ui.replace(',-490,120,function()',',-542,120,function()').replace(',-490,134,function()',',-542,134,function()')
ui=replace(ui,'    run.stockLabel=text(run,"Stock: Unknown",12,-524,390,muted)','    run.stockLabel=text(run,"Stock: Unknown",12,-580,390,muted)')
ui=replace(ui,'''    button(run,"Sync Stock",415,-518,112,function()
        if PG.Inventory then PG.Inventory.Sync(run.inventoryStep);PG.RefreshUI() end
    end)''','''    button(run,"Sync Stock",415,-574,112,syncStock)
    createFarming()''')
ui=replace(ui,'        if PG.Inventory and not run:IsShown() then PG.Inventory.Close() end',
    '        if PG.Inventory and not run:IsShown() and not farm:IsShown() then PG.Inventory.Close() end')
ui=replace(ui,'PG.SetViewOpen(main:IsShown() or run:IsShown())','PG.SetViewOpen(main:IsShown() or run:IsShown() or farm:IsShown())')
ui=replace(ui,'    run:HookScript("OnShow",visibility);run:HookScript("OnHide",visibility)',
    '    run:HookScript("OnShow",visibility);run:HookScript("OnHide",visibility)\n    farm:HookScript("OnShow",visibility);farm:HookScript("OnHide",visibility)')
ui=replace(ui,'    if not code or not run:IsShown() then return end','    if not code or (not run:IsShown() and not farm:IsShown()) then return end')
# Shorten detail for crafting steps; preserve gathering route and old test.
ui=ui.replace('run.detail:SetText(PG.GuideDetail(s))','run.detail:SetText(s.crafts>0 and s.note or PG.GuideDetail(s))')
ui=replace(ui,'''    if PG.Materials and PG.Materials.Recalculate then
        PG.Materials.Recalculate(code,row,run.inventoryStep,objective,manualIndex)
    end''','''    local plan
    if PG.Materials and PG.Materials.Recalculate then
        plan=PG.Materials.Recalculate(code,row,run.inventoryStep,objective,manualIndex)
    end
    refreshFarming(plan,run.inventoryStep,row)''')
# Reopening the leveling guide while the farm is shown is an explicit new guide request.
# Opening farming for the first time does not create another stock request.
save("ProfessionGuide/UI.lua",ui)
wm=read("WindowManager.lua")
wm=replace(wm,"        x,y=W.Geometry(sw,sh,e.f:GetWidth()*s,e.f:GetHeight()*s,ref,partyRect())",
'''        local parent
        if e.id=="ProfessionFarming" then
            for _,other in ipairs(order) do
                if other.id=="ProfessionLeveling" then parent=rect(other.f);break end
            end
        end
        if parent then
            x,y=parent.l,sh-parent.b+7
            if y+e.f:GetHeight()*s>sh-4 then
                x,y=W.Geometry(sw,sh,e.f:GetWidth()*s,e.f:GetHeight()*s,parent,partyRect())
            end
        else
            x,y=W.Geometry(sw,sh,e.f:GetWidth()*s,e.f:GetHeight()*s,ref,partyRect())
        end''')
save("WindowManager.lua",wm)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Farming_Guide_TEST.zip")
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
    previous_test.write_text(old+"\n"+(HERE/"test_ui_append.lua").read_text())
    subprocess.run(["lua5.1",str(previous_test),str(addon)],check=True)
    previous_material_test=Path(d)/"test_materials.lua"
    previous_material_test.write_bytes(subprocess.check_output(
        ["git","show",BASE_COMMIT+":distribution/jcdrbox-material-engine/test_materials.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(previous_material_test),str(addon)],check=True)
    inv=Path(d)/"test_inventory.lua"
    inv.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-syndicator-integration/test_inventory.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(inv),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_farming.lua"),str(addon)],check=True)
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
"recipe_database":"11 prior + "+str(len(extra["recipes"]))+" source-supported intermediate recipes",
"farming_source_count":len(sources),"farming_model_mock":"PASS",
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
