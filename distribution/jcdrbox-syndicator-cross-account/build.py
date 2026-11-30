from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="47bb81e74850de1655393a35f224a4f6688951fc"
BASE_PATH="distribution/jcdrbox-party-pawn-standard-hover/output/JCDRbox_JB26.3.38_Party_Pawn_Standard_Hover_TEST.zip"
BASE_SHA="865da2d048d2a1ae7d61157ce5f9ea9602ef039a9663b363b2312e15713604f0"
VERSION="JB26.3.39"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.38","## Version: "+VERSION))



# New independent snapshot layer. Existing scoped profession stock and Pawn are unchanged.
save("ProfessionGuide/TeamStock.lua",(HERE/"TeamStock.lua").read_text())
save("ProfessionGuide/TeamStockTooltip.lua",(HERE/"Tooltip.lua").read_text())
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),
    'PG.VERSION = "JB26.3.38-TEST"','PG.VERSION = "JB26.3.39-TEST"'))
toc=changes["HaploBox/HaploBox.toc"].decode()
matches=list(re.finditer(r"(?m)^([^\r\n]*ProfessionGuide[\\/]Tooltip\.lua)\r?$",toc))
assert len(matches)==1
old=matches[0].group(0)
save("HaploBox.toc",replace(toc,old,old+"\n"+old.replace("Tooltip.lua","TeamStock.lua")+"\n"+old.replace("Tooltip.lua","TeamStockTooltip.lua")))
core=read("ProfessionGuide/Core.lua")
core=replace(core,"local function teamChanged()\n    if PG.TooltipAdvisor then PG.TooltipAdvisor.Rebuild() end",
    "local function teamChanged()\n    if PG.TeamStock then PG.TeamStock.TeamChanged() end\n    if PG.TooltipAdvisor then PG.TooltipAdvisor.Rebuild() end")
core=replace(core,"        if PG.TooltipAdvisor then PG.TooltipAdvisor.RefreshLocal() end\n    elseif not PG.db then return",
    "        if PG.TooltipAdvisor then PG.TooltipAdvisor.RefreshLocal() end\n        if PG.TeamStock then PG.TeamStock.Init() end\n    elseif not PG.db then return")
core=replace(core,'        if msg:sub(1,2)=="I|" then',
'''        if msg:sub(1,2)=="T|" then
            if PG.TeamStock then PG.TeamStock.Receive(g,msg) end
            return
        end
        if msg:sub(1,2)=="I|" then''')
core=replace(core,'    elseif event=="PLAYER_LOGOUT" then\n        PG.SetViewOpen(false)',
    '    elseif event=="PLAYER_LOGOUT" then\n        if PG.TeamStock then PG.TeamStock.Reset() end\n        PG.SetViewOpen(false)')
core=replace(core,'        -- Old sessions are explicitly stale when the party composition changes.',
    '        if PG.TeamStock and event~="UNIT_CONNECTION" then PG.TeamStock.Reset() end\n        -- Old sessions are explicitly stale when the party composition changes.')
save("ProfessionGuide/Core.lua",core)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Syndicator_Cross_Account_TEST.zip")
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
    advisor_test=Path(d)/"test_advisor.lua"
    advisor_test.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-profession-tooltip/test_advisor.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(advisor_test),str(addon)],check=True)
    hover_test=Path(d)/"test_hover.lua"
    hover_test.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-party-pawn-standard-hover/test_hover.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(hover_test),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_stock.lua"),str(addon)],check=True)
    for n in ["ProfessionGuide/Inventory.lua","ProfessionGuide/Materials.lua","ProfessionGuide/UI.lua","ProfessionGuide/Advisor.lua","ProfessionGuide/Tooltip.lua","WeaponSets.lua","PartyPawnCache.lua","LootHover.lua","LootAdvisor.lua","LootPlanner.lua"]:
        assert (addon/n).read_bytes()==original["HaploBox/"+n],n
    for n in ["TeamStock.lua","TeamStockTooltip.lua"]:
        code=(addon/"ProfessionGuide"/n).read_text()
        assert "C_Timer" not in code and "OnUpdate" not in code
    hover=(addon/"LootHover.lua").read_text()
    assert "C_Timer.After" not in hover and "C_Timer.NewTicker" not in hover and "OnUpdate" not in hover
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
                assert new.count(token)<=old.count(token),(n,token)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,
"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),
"recipe_database":"unchanged .36 (18 intermediate recipes)",
"tooltip_advisor_mock":"PASS","party_pawn_hover_mock":"PASS","party_pawn":"standard equipment hover; scoped cache; targeted invalidation; existing Need rule and ownership",
"modifier_default":"CTRL; SHIFT optional; ALT reserved",
"farming_source_count":29,"farming_model_mock":"PASS",
"inventory_policy":"explicit open/manual sync; no automatic bag events; cached bank separate",
"syndicator_mock":"PASS","team_stock_mock":"PASS","team_stock_policy":"explicit sequential full snapshot for active characters; item ID cache; local Syndicator callbacks; no hover traffic",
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
