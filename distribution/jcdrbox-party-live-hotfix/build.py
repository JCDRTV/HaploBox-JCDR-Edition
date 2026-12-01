from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="eba6945250dfe4c825e5017c0de4fec587f08512"
BASE_PATH="distribution/jcdrbox-legacy-points-advisor/output/JCDRbox_JB26.3.41_Legacy_Points_Advisor_TEST.zip"
BASE_SHA="ce774e9af37a878cc78b17b07ee49a74b10591e9a8b5c2547bfd80973e5b7f84"
VERSION="JB26.3.42"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.41","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.41-TEST"','PG.VERSION = "JB26.3.42-TEST"'))
p=read("Party.lua")
for a,b in [
    ("HB.CURRENCY_MIN_SPAN=105","HB.CURRENCY_MIN_SPAN=129"),
    ("HB.PARTY_BAG_MIN=27","HB.PARTY_BAG_MIN=33"),
    ("math.max(minimum,digits)*8+3","math.max(minimum,digits)*10+3"),
    ("return 78+digitWidth(math.floor(copper/10000),3)","return 96+digitWidth(math.floor(copper/10000),3)"),
    ('cells.c=number(12,19)','cells.c=number(12,26)'),
    ('cells.sIcon=coin("Silver",33)','cells.sIcon=coin("Silver",42)'),
    ('cells.s=number(45,19)','cells.s=number(54,26)'),
    ('cells.gIcon=coin("Gold",66)','cells.gIcon=coin("Gold",84)'),
    ('cells.g=number(78,27)','cells.g=number(96,33)'),
    ('cells.g:SetWidth(math.max(27,(span or HB.CURRENCY_MIN_SPAN)-78))','cells.g:SetWidth(math.max(33,(span or HB.CURRENCY_MIN_SPAN)-96))'),
    ('local tickH,xpH=0,12','local tickH,xpH=0,0'),
    ('local square=hpH+manaH+castH+xpH+5','local square=hpH+manaH+castH+3'),
    ('    r.xpTrack:SetSize(barW, xpH)\n',''),
    (' updatePower(r) updateXP(r) updateStatus(r)',' updatePower(r) updateStatus(r)'),
    ('function HB.OnXPChanged()\n\tfor _, r in ipairs(rows) do if r:IsShown() then updateXP(r) end end\nend','function HB.OnXPChanged() end -- XP data retained; no Party Frame XP renderer.')
]:
    p=replace(p,a,b)
p=block(p,'\t-- XP track: dark background, blue rested area, purple earned XP on top.','\tlocal box = CreateFrame("Button", nil, r)','\t-- JB26.3.42: no XP/Rested XP widgets in Party Frame.\n')
p=block(p,'local function updateXP(r)','local function updateStatus(r)','')
p=replace(p,'local function updateHealth(r)', '''-- Secret numbers must be rendered by the native FontString, never converted
-- or concatenated in addon Lua. On clients rejecting native formatting,
-- pass the current value straight to SetText; do not fabricate health.
function HB.SetPartyHealthText(label,h,m)
    local current,total=readableHP(h),readableHP(m)
    if current and total then
        label:SetText("HP "..current.." / "..total)
        return
    end
    if label.SetFormattedText and pcall(label.SetFormattedText,label,"HP %.0f / %.0f",h,m) then return end
    if label.SetFormattedText and pcall(label.SetFormattedText,label,"HP %.0f",h) then return end
    if h~=nil and pcall(label.SetText,label,h) then return end
    label:SetText("HP")
end
local function updateHealth(r)''')
# Never compare the secret value, even to nil.
p=replace(p,'if h~=nil and pcall(label.SetText,label,h) then return end','if type(h)=="number" and pcall(label.SetText,label,h) then return end')
p=block(p,'    local current,total=readableHP(h),readableHP(m)\n    -- Secret values cannot be coerced to text by addon code.','    if r.incomingHeal and HB.UpdateIncomingHealBar then','    HB.SetPartyHealthText(r.hpIndexText,h,m)\n')
save("Party.lua",p)
c=read("ControlBar.lua")
c=replace(c,'local partyLockButton\n','')
c=replace(c,'HB.MenuStyle.HeaderSlot(gear,panel,2)','HB.MenuStyle.HeaderSlot(gear,panel,1)')
c=block(c,'    partyLockButton=CreateFrame("Button",nil,panel)','    gear:SetScript("OnClick",function()','    -- Only the Quick Menu launcher belongs in the Party header. Lock is in QM Layout.\n')
c=replace(c,'    HB.MenuStyle.LockButton(partyLockButton,HB.db.teamLocked)\n','')
c=replace(c,'local headerW=math.max(w+55,parentW,320,HB.PartyHeaderWidth()+140)','local headerW=parentW -- actual Party Frame including right status tiles')
# Prevent a stale saved docking position when opening the menu afresh.
c=replace(c,'    activeSubmenu=frame\n    openSubmenus[frame]=true','''    for other in pairs(openSubmenus) do
        if other~=frame then
            if other:IsShown() then other:Hide() end
            openSubmenus[other]=nil
        end
    end
    activeSubmenu=frame
    openSubmenus[frame]=true''')
save("ControlBar.lua",c)
w=read("WindowManager.lua")
for a,b in [
    ("x,y=ref.r+7,sh-ref.t","x,y=ref.r,sh-ref.t"),
    ("if ref.l-w-7>=4 then x=ref.l-w-7","if ref.l-w>=4 then x=ref.l-w"),
    ("elseif sh-ref.b+7+h<=sh-4 then x,y=ref.l,sh-ref.b+7","elseif sh-ref.b+h<=sh-4 then x,y=ref.l,sh-ref.b"),
    ("    entries[f]=e\n    if isQuick","    entries[f]=e\n    if pref(id).docked==nil then pref(id).docked=true end\n    if isQuick"),
    ("    e.placed=false\n    W.Reflow()\nend\nfunction W.UpdateQuick","    pref(e.id).docked=true -- every explicit opening starts docked\n    e.placed=false\n    W.Reflow()\nend\nfunction W.UpdateQuick"),
    ("    if force and quick.f:IsShown() and not quick.placed then\n        place(quick,partyRect(),true)\n    end","    if force then\n        pref(quick.id).docked=true\n        quick.placed=false\n        if quick.f:IsShown() then place(quick,partyRect(),true) end\n    end"),
]:
    w=replace(w,a,b)
save("WindowManager.lua",w)
# Ensure removal of XP UI did not alter mana/ticker logic or existing XP source.
assert p[p.index("local function fiveSRPosition"):p.index("function HB.ReceivePulse")]==read("Party.lua")[read("Party.lua").index("local function fiveSRPosition"):read("Party.lua").index("function HB.ReceivePulse")]
assert "partyLockButton" not in c and "r.xpTrack" not in p and "updateXP(r)" not in p
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Party_Live_Hotfix_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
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
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-legacy-points-advisor/test_legacy.lua"),str(addon)],check=True)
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
        if name in ("test_header.lua","test_bars.lua","test_style.lua","test_windows.lua"):
            test=(HERE/name).read_bytes()
        p.write_bytes(test)
        subprocess.run(["lua5.1",str(p),*args],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_hp.lua"),str(addon)],check=True)
    for n in changes:
        if n in original and n.endswith(".lua"):
            old,new=original[n].decode(),changes[n].decode()
            for token in ["C_Timer.NewTicker","C_Timer.After",'SetAttribute("unit"',"HB.SendTeamMessage"]:
                assert new.count(token)<=old.count(token),(n,token)

report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"party_header_geometry_mock":"PASS","party_bars_5sr_mock":"PASS","native_hp_formatter_mock":"PASS",
"window_management_mock":"PASS","style_mock":"PASS","quick_menu_model_mock":"PASS",
"legacy_advisor_mock":"PASS","profession_models_mock":"PASS","tooltip_models_mock":"PASS","startup_macro_sync_box_regressions":"PASS",
"scope":"Party header only Quick Menu; exact width; shared wider currency columns; no XP UI; flush docking on open; native HP rendering; 5SR unchanged",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
