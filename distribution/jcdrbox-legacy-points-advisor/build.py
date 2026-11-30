from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="af7ea25850b19024fa1db699d24e1ff730115287"
BASE_PATH="distribution/jcdrbox-central-tooltip-management/output/JCDRbox_JB26.3.40_Central_Tooltip_Management_TEST.zip"
BASE_SHA="d213f7696a9e429ec7b777e00a560d550f62900e95b693395233dff359e3ecf2"
VERSION="JB26.3.41"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.40","## Version: "+VERSION))



# Independent read-only advisor. Preserve every existing model, tooltip and network path.
save("LegacyAdvisor.lua",(HERE/"LegacyAdvisor.lua").read_text())
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),
    'PG.VERSION = "JB26.3.40-TEST"','PG.VERSION = "JB26.3.41-TEST"'))
toc=changes["HaploBox/HaploBox.toc"].decode()
assert "LegacyAdvisor.lua" not in toc
save("HaploBox.toc",toc.rstrip()+"\nLegacyAdvisor.lua\n")
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Legacy_Points_Advisor_TEST.zip")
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
    stock_test=Path(d)/"test_stock.lua"
    stock_test.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-syndicator-cross-account/test_stock.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(stock_test),str(addon)],check=True)
    central_test=Path(d)/"test_central.lua"
    central_test.write_bytes(subprocess.check_output(["git","show",BASE_COMMIT+":distribution/jcdrbox-central-tooltip-management/test_central.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(central_test),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_legacy.lua"),str(addon)],check=True)
    legacy=(addon/"LegacyAdvisor.lua").read_text()
    for forbidden in ["C_Timer","OnUpdate","SendAddonMessage","SendInventoryMessage","PurchaseRank","PurchaseAllRanks","CommitConfig","RefundRank","ResetTree","SetAchievementSearchString"]:
        assert forbidden not in legacy,forbidden
    for n in ["LootHover.lua","TooltipManagement.lua","ProfessionGuide/Tooltip.lua","ProfessionGuide/TeamStockTooltip.lua"]:
        assert (addon/n).read_bytes()==original["HaploBox/"+n],n
    for n in ["ProfessionGuide/Inventory.lua","ProfessionGuide/Materials.lua","ProfessionGuide/UI.lua","ProfessionGuide/Advisor.lua","ProfessionGuide/Core.lua","ProfessionGuide/TeamStock.lua","WeaponSets.lua","PartyPawnCache.lua","LootAdvisor.lua","LootPlanner.lua"]:
        assert (addon/n).read_bytes()==original["HaploBox/"+n],n
    for n in ["TeamStock.lua","TeamStockTooltip.lua"]:
        code=(addon/"ProfessionGuide"/n).read_text()
        assert "C_Timer" not in code and "OnUpdate" not in code
    central=(addon/"TooltipManagement.lua").read_text()
    assert "C_Timer" not in central and "OnUpdate" not in central and "SendAddonMessage" not in central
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
"syndicator_mock":"PASS","team_stock_mock":"PASS","central_tooltip_mock":"PASS","legacy_advisor_mock":"PASS","legacy_policy":"native read-only currency and ranks; 48 class/craft/dungeon challenge titles; next verified active-team candidates; manual open refresh and visible events only","central_tooltip_policy":"one native GameTooltip dispatcher, local persisted section settings, no external addon settings changed; modifier-only details","team_stock_policy":"explicit sequential full snapshot for active characters; item ID cache; local Syndicator callbacks; no hover traffic",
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
