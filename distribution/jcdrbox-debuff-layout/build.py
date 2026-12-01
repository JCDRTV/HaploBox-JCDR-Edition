from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="c4cef8ce010833f930621762f52448dca1ff9234"
BASE_PATH="distribution/jcdrbox-follow-indicator-borders/output/JCDRbox_JB26.3.46_Follow_Indicator_Borders_TEST.zip"
BASE_SHA="6fb714d1eee3e13b435ed7e6db15e88dcdfccad03cb912d269fc8ad2e2275b58"
VERSION="JB26.3.47"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.46","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.46-TEST"','PG.VERSION = "JB26.3.47-TEST"'))
# Preserve native C-owned aura pipeline. Only debuff appearance and visibility.
a=read("Auras.lua")
a=replace(a,'    button:EnableMouse(kind=="normal")','''    button:EnableMouse(kind=="normal" or kind=="debuffs")
    if kind=="debuffs" then
        -- Native tooltip only. No dispel or cancellation binding.
        if button.SetTooltipAnchorPoint then pcall(button.SetTooltipAnchorPoint,button,"ANCHOR_BOTTOM") end
        if button.SetMouseClickEnabled then button:SetMouseClickEnabled(false) end
        if button.SetMouseMotionEnabled then button:SetMouseMotionEnabled(true) end
    end''')
a=replace(a,'    local below=timerBelow or kind=="hots"','    local below=kind~="debuffs" and (timerBelow or kind=="hots")')
a=replace(a,'    timer:SetSize(size+8,below and 12 or 10)','    timer:SetSize(kind=="debuffs" and size or size+8,below and 12 or 10)')
a=replace(a,'    if timerBelow then timer:SetTextColor(1,0.83,0.49,1) end','    if kind=="debuffs" then timer:SetTextColor(1,1,1,1) elseif timerBelow then timer:SetTextColor(1,0.83,0.49,1) end')
a=block(a,'    if kind=="debuffs" and button.SetAuraBorder then','    for side=1,4 do\n','    -- A uniform red debuff perimeter; no dispel-type overlay or click action.\n')
a=replace(a,'        edge:SetColorTexture(0.52,0.57,0.64,0.9)','        if kind=="debuffs" then edge:SetColorTexture(0.95,0.19,0.13,1) else edge:SetColorTexture(0.52,0.57,0.64,0.9) end')
a=replace(a,'r.debuffNativeCell=hotCell\n    r.nativeDebuffs=makeNativeAura(r.debuffArea,"debuffs","HARMFUL",MAX_UNIT_AURA_INDEX,hotCell,{},true,false,16)','r.debuffNativeCell=hotCell\n    r.nativeDebuffs=makeNativeAura(r.debuffArea,"debuffs","HARMFUL",MAX_UNIT_AURA_INDEX,hotCell,{},false,false,16)')
a=replace(a,'function HB.LayoutDebuffOverview(active,visibleRows)','''function HB.PartyDebuffsEnabled()
    return not HB.db or HB.db.partyDebuffsEnabled~=false
end
function HB.SetPartyDebuffsEnabled(enabled)
    if not HB.db or (InCombatLockdown and InCombatLockdown()) then return false end
    HB.db.partyDebuffsEnabled=not not enabled
    if HB.LayoutPartyFrame then HB.LayoutPartyFrame() end
    return true
end
function HB.LayoutDebuffOverview(active,visibleRows)''')
a=replace(a,'r.debuffArea:SetShown(not not (active and r:IsShown()))','r.debuffArea:SetShown(not not (active and r:IsShown() and HB.PartyDebuffsEnabled()))')
a=replace(a,'    local flowerBottom=(r.box:GetHeight()+r.box.icon:GetHeight())/2\n    r.debuffArea:SetPoint("TOPLEFT",r.box,"TOPRIGHT",3,-flowerBottom)','    r.debuffArea:SetPoint("TOPLEFT",r.box,"BOTTOMRIGHT",3,cell)')
a=replace(a,'    local debuffRowH=cell+15','    local debuffRowH=cell+5')
# Legacy tooltip is a non-action frame on the icon only. Validate live aura identity
# before index fallback, because legacy sort order and cached indices can differ.
a=replace(a,'function HB.CreateAuraWidgets(r)','''local function hideDebuffTooltip(button)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
local function ensureDebuffHover(r,o)
    if o.hover then return end
    local button=CreateFrame("Frame",nil,r.debuffArea)
    button:SetAllPoints(o.tex)
    button:EnableMouse(true)
    if button.SetMouseClickEnabled then button:SetMouseClickEnabled(false) end
    if button.SetMouseMotionEnabled then button:SetMouseMotionEnabled(true) end
    o.hover=button
    button:SetScript("OnEnter",function()
        local a=o.aura
        if not (a and r.unit and GameTooltip and HB.PartyDebuffsEnabled()) then return end
        GameTooltip:SetOwner(button,"ANCHOR_BOTTOM")
        local ok=false
        if safe(a.auraInstanceID) and GameTooltip.SetUnitAuraByAuraInstanceID then
            ok=pcall(GameTooltip.SetUnitAuraByAuraInstanceID,GameTooltip,r.unit,a.auraInstanceID)
        end
        if not ok and safe(a.index) and safe(a.name) then
            local current=aura(r.unit,a.index,"HARMFUL")
            if current and safe(current.name) and current.name==a.name and
                (not safe(a.id) or (safe(current.id) and current.id==a.id)) then
                local fn=GameTooltip.SetUnitDebuff or GameTooltip.SetUnitAura
                if fn then ok=pcall(fn,GameTooltip,r.unit,a.index,"HARMFUL") end
            end
        end
        if ok then GameTooltip:Show() else hideDebuffTooltip(button) end
    end)
    button:SetScript("OnLeave",hideDebuffTooltip)
    button:SetScript("OnHide",hideDebuffTooltip)
    button:Hide()
end
local function sizeDebuffIcon(o,cell)
    setSize(o,cell)
    o.isNormalBuff=false
    o.time:ClearAllPoints()
    o.time:SetPoint("BOTTOM",o.tex,"BOTTOM",0,1)
    o.time:SetSize(cell,10)
    o.time:SetTextColor(1,1,1,1)
    o.timerFontSize=math.max(8,math.min(10,math.floor(cell*0.30)))
    if STANDARD_TEXT_FONT then o.time:SetFont(STANDARD_TEXT_FONT,o.timerFontSize,"THICKOUTLINE") end
end
local function setDebuffIcon(r,o,a)
    setIcon(o,a)
    if a and o.tex:IsShown() then
        sides(o,{0.95,0.19,0.13,1})
        ensureDebuffHover(r,o)
        o.hover:Show()
    elseif o.hover then o.hover:Hide() end
    updateTime(o)
end
function HB.CreateAuraWidgets(r)''')
a=replace(a,'''        setSize(o,cell)
        o.isNormalBuff=false -- identical HoT timer fitting, not 11pt buff font
        o.time:ClearAllPoints()
        o.time:SetPoint("TOP",o.tex,"BOTTOM",0,-1)
        o.time:SetHeight(10)
        o.timerFontSize=math.max(8,math.min(10,math.floor(cell*0.30)))
        if STANDARD_TEXT_FONT then o.time:SetFont(STANDARD_TEXT_FONT,o.timerFontSize,"THICKOUTLINE") end''','        sizeDebuffIcon(o,cell)')
a=replace(a,'''                setSize(o,dCell)
                o.isNormalBuff=false
                o.time:ClearAllPoints()
                o.time:SetPoint("TOP",o.tex,"BOTTOM",0,-1)
                o.timerFontSize=math.max(8,math.min(10,math.floor(dCell*0.30)))
                if STANDARD_TEXT_FONT then o.time:SetFont(STANDARD_TEXT_FONT,o.timerFontSize,"THICKOUTLINE") end''','                sizeDebuffIcon(o,dCell)')
a=replace(a,'if not r.nativeAurasReady then for i,o in ipairs(r.debuffs) do setIcon(o,harmful[i]);updateTime(o) end end','if not r.nativeAurasReady then for i,o in ipairs(r.debuffs) do setDebuffIcon(r,o,harmful[i]) end end')
a=replace(a,'        for _,o in ipairs(group) do setIcon(o,nil) end','        for _,o in ipairs(group) do setIcon(o,nil);if o.hover then o.hover:Hide() end end')
# Empty harmful snapshots should clear immediately out of combat; only native
# combat handling is authoritative. Never replay a cleared debuff.
a=replace(a,'    harmful,freshHarmful=restore(harmful,r.lastHarmful,r.harmfulSeenAt)','    freshHarmful=true -- a readable empty harmful list clears the previous snapshot')
a=replace(a,'    -- HF23: keep the HoT\'s X-column, but align the TOP of the debuff rail\n    -- with the BOTTOM of the centered Flower/Follow glyph. This moves with\n    -- party tile resizing; never hardcode a -13px vertical offset.','    -- First debuff row bottom equals the Follow tile bottom; same HoT X and size.')
save("Auras.lua",a)
c=read("Core.lua")
c=replace(c,'    debuffOverviewEnabled = false, -- legacy saved field ignored; old pane retired HF12','    debuffOverviewEnabled = false, -- legacy saved field ignored; old pane retired HF12\n    partyDebuffsEnabled = true, -- integrated party debuffs, local layout setting')
save("Core.lua",c)
c=read("ConfigUI.lua")
# New control in existing UI Layout's PARTY FRAMES section. Preserve the rest
# of the menu geometry by shifting the subsequent layout blocks down 31 units.
c=replace(c,'makeWindow("UILayout","UI LAYOUT",490,616)','makeWindow("UILayout","UI LAYOUT",490,647)')
start=c.index('    label(frame,"BUFF OVERVIEW"')
end=c.index('    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)',start)
tail=c[start:end]
tail=re.sub(r',-(\d+)(?=,)',lambda m:','+str(-int(m.group(1))-31),tail)
c=c[:start]+'''    action("Debuffs",18,-154,447,
        function() return HB.PartyDebuffsEnabled() and "Debuffs: ON" or "Debuffs: OFF" end,
        function() HB.SetPartyDebuffsEnabled(not HB.PartyDebuffsEnabled()) end)
'''+tail+c[end:]
save("ConfigUI.lua",c)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Debuff_Layout_TEST.zip")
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
            test=((HERE.parent/"jcdrbox-party-polish" if name=="test_windows.lua" else HERE.parent/"jcdrbox-party-live-hotfix")/name).read_bytes()
        p.write_bytes(test)
        subprocess.run(["lua5.1",str(p),*args],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-party-polish/test_hp.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-follow-indicator-borders/test_borders.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-quick-menu-stacks/test_stacks.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_debuffs.lua"),str(addon)],check=True)
    for n in ["Party.lua","ControlBar.lua","MenuStyle.lua","WindowManager.lua","HotMonitor.lua"]:
        assert (addon/n).read_bytes()==original["HaploBox/"+n],n
    for n in changes:
        if n in original and n.endswith(".lua"):
            old,new=original[n].decode(),changes[n].decode()
            for token in ["C_Timer.NewTicker","C_Timer.After",'SetAttribute("unit"',"HB.SendTeamMessage"]:
                assert new.count(token)<=old.count(token),(n,token)

report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"stacked_action_geometry_mock":"PASS","ice_border_mock":"PASS","party_header_geometry_mock":"PASS","party_bars_5sr_mock":"PASS","native_hp_formatter_mock":"PASS",
"window_management_mock":"PASS","style_mock":"PASS","quick_menu_model_mock":"PASS",
"legacy_advisor_mock":"PASS","profession_models_mock":"PASS","tooltip_models_mock":"PASS","startup_macro_sync_box_regressions":"PASS",
"debuff_layout_mock":"PASS","scope":"Debuffs: first-row bottom aligned to Follow; red border, timer inside, native tooltip and legacy hover, independent local UI Layout toggle; no dispel actions, no extra tickers; Party.lua unchanged",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
