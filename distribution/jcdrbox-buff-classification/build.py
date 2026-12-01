from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="c55a36a38dafabec39f1acf1076c302c868c4b37"
BASE_PATH="distribution/jcdrbox-debuff-layout/output/JCDRbox_JB26.3.47_Debuff_Layout_TEST.zip"
BASE_SHA="f114f51063439f4c47cfdd0ce85ae21744b2fa0193ba175cd050c68ef5651d72"
VERSION="JB26.3.48"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.47","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.47-TEST"','PG.VERSION = "JB26.3.48-TEST"'))
# Pure classification patch. Exact anchored replacement only.
a=read("Auras.lua")
a=block(a,'-- HF21: all active buffs from expected party families belong on the right,','local function isTrackingAura(a)',"-- BUF-12: classification only. Preserve the existing required-buff families,\n-- missing sector, HoTs and aura visuals. Actual self auras prove availability;\n-- party spell source/known local spell is positive evidence, not class alone.\nlocal SELF_AURAS,PARTY_AURAS={},{}\nlocal function registerAuras(map,class,names)\n    for name in names:gmatch(\"[^|]+\") do\n        local key=name:lower()\n        map[key]=map[key] or {}\n        map[key][class]=true\n    end\nend\nregisterAuras(SELF_AURAS,\"DRUID\",\"Bear Form|Dire Bear Form|Cat Form|Travel Form|Aquatic Form|Moonkin Form|Tree of Life|Prowl|Barkskin|Nature's Grasp|Nature's Swiftness|Enrage|Tiger's Fury|Dash|Frenzied Regeneration|Omen of Clarity|Clearcasting\")\nregisterAuras(SELF_AURAS,\"MAGE\",\"Frost Armor|Ice Armor|Mage Armor|Molten Armor|Mana Shield|Ice Barrier|Fire Ward|Frost Ward|Ice Block|Presence of Mind|Arcane Power|Combustion|Clearcasting|Evocation\")\nregisterAuras(SELF_AURAS,\"WARRIOR\",\"Battle Stance|Defensive Stance|Berserker Stance|Bloodrage|Berserker Rage|Shield Block|Shield Wall|Retaliation|Recklessness|Sweeping Strikes|Last Stand|Death Wish\")\nregisterAuras(SELF_AURAS,\"PALADIN\",\"Seal of Righteousness|Seal of the Crusader|Seal of Command|Seal of Justice|Seal of Light|Seal of Wisdom|Seal of Fury|Seal of Martyrdom|Divine Shield|Divine Protection|Divine Favor|Righteous Fury|Holy Shield\")\nregisterAuras(SELF_AURAS,\"HUNTER\",\"Aspect of the Hawk|Aspect of the Monkey|Aspect of the Beast|Aspect of the Cheetah|Aspect of the Falcon|Rapid Fire|Deterrence|Feign Death|Bestial Wrath\")\nregisterAuras(SELF_AURAS,\"ROGUE\",\"Stealth|Vanish|Sprint|Evasion|Slice and Dice|Cold Blood|Blade Flurry|Adrenaline Rush|Premeditation\")\nregisterAuras(SELF_AURAS,\"PRIEST\",\"Inner Fire|Inner Focus|Fade|Shadowform|Elune's Grace|Feedback|Shadowguard|Touch of Weakness\")\nregisterAuras(SELF_AURAS,\"SHAMAN\",\"Lightning Shield|Water Shield|Ghost Wolf|Elemental Mastery|Nature's Swiftness|Rage of the Farseer|Clearcasting\")\nregisterAuras(SELF_AURAS,\"WARLOCK\",\"Demon Skin|Demon Armor|Fel Armor|Shadow Ward|Demonic Sacrifice|Soul Link|Fel Domination|Amplify Curse\")\nregisterAuras(PARTY_AURAS,\"DRUID\",\"Innervate|Abolish Poison|Moonkin Aura\")\nregisterAuras(PARTY_AURAS,\"MAGE\",\"Amplify Magic|Dampen Magic|Slow Fall\")\nregisterAuras(PARTY_AURAS,\"WARRIOR\",\"Battle Shout\")\nregisterAuras(PARTY_AURAS,\"PALADIN\",\"Devotion Aura|Retribution Aura|Concentration Aura|Shadow Resistance Aura|Frost Resistance Aura|Fire Resistance Aura|Sanctity Aura|Horn of Lordaeron|Blessing of Might|Blessing of Wisdom|Blessing of Kings|Blessing of Protection|Blessing of Freedom|Blessing of Sacrifice|Blessing of Salvation|Blessing of Sanctuary|Blessing of Light|Greater Blessing of Might|Greater Blessing of Wisdom|Greater Blessing of Kings|Greater Blessing of Salvation|Greater Blessing of Sanctuary|Greater Blessing of Light\")\nregisterAuras(PARTY_AURAS,\"HUNTER\",\"Aspect of the Pack|Aspect of the Wild|Trueshot Aura|Heart of the Lion\")\nregisterAuras(PARTY_AURAS,\"PRIEST\",\"Power Word: Shield|Renew|Divine Spirit|Prayer of Spirit|Shadow Protection|Prayer of Shadow Protection|Fear Ward|Power Infusion|Abolish Disease|Levitate|Prayer of Mending\")\nregisterAuras(PARTY_AURAS,\"SHAMAN\",\"Water Walking|Water Breathing|Earth Shield|Strength of Earth|Strength of Earth Totem|Grace of Air|Grace of Air Totem|Stoneskin|Stoneskin Totem|Windfury Totem|Windwall Totem|Mana Spring|Mana Spring Totem|Mana Tide|Mana Tide Totem|Healing Stream|Healing Stream Totem|Fire Resistance Totem|Frost Resistance Totem|Nature Resistance Totem|Ancestral Fortitude\")\nregisterAuras(PARTY_AURAS,\"WARLOCK\",\"Unending Breath|Detect Lesser Invisibility|Detect Invisibility|Detect Greater Invisibility|Blood Pact|Soulstone Resurrection|Fire Shield\")\nlocal function buffClass(unit)\n    if not (safe(unit) and type(unit)==\"string\" and UnitClass) then return nil end\n    local ok,_,class=pcall(UnitClass,unit)\n    if ok and safe(class) and type(class)==\"string\" then return class end\nend\nlocal function sameBuffUnit(a,b)\n    if not (safe(a) and safe(b) and type(a)==\"string\" and type(b)==\"string\") then return false end\n    if a==b then return true end\n    if UnitIsUnit then\n        local ok,v=pcall(UnitIsUnit,a,b)\n        return ok and safe(v) and v==true\n    end\n    return false\nend\nlocal function buffContext(unit)\n    local ctx={recipient=unit,class=buffClass(unit),members={}}\n    local function add(u,pet)\n        if UnitExists and UnitExists(u) then\n            local c=buffClass(u)\n            if c then ctx.members[#ctx.members+1]={unit=u,class=c,pet=pet} end\n        end\n    end\n    add(\"player\",\"pet\")\n    if IsInGroup and IsInGroup() then\n        for i=1,4 do add(\"party\"..i,\"partypet\"..i) end\n    end\n    return ctx\nend\nlocal function knownLocalAura(a)\n    local id=a and a.id\n    if not (safe(id) and type(id)==\"number\" and id>0) then return false end\n    local function known(fn,...)\n        if type(fn)~=\"function\" then return false end\n        local ok,v=pcall(fn,...)\n        return ok and safe(v) and v==true\n    end\n    if known(IsPlayerSpell,id) or known(IsSpellKnown,id) then return true end\n    if C_SpellBook then\n        if known(C_SpellBook.IsSpellKnown,id) then return true end\n        local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player\n        if bank~=nil and known(C_SpellBook.IsSpellInSpellBook,id,bank,true) then return true end\n    end\n    return false\nend\nlocal function isPartySustainableAura(a,ctx)\n    local f=family(a)\n    -- Preserve existing required-family policy, including user-disabled families\n    -- and the familiar Druid/food/camp/XP classification. Missing logic unchanged.\n    if f then\n        -- A paladin in the group does not prove that the *particular* blessing\n        -- was learned. Exact blessing names below require actual cast/knowledge.\n        if f~=\"blessing\" then return partyStandard(f) end\n        if not partyStandard(f) then return false end\n    end\n    local name=cleanText(a and a.name)\n    local selfClasses=SELF_AURAS[name]\n    local src=a and a.source\n    if selfClasses and ctx.class and selfClasses[ctx.class] then\n        -- Only a recognized self-only aura, not a potion or arbitrary\n        -- self-originating item. Some clients omit the source on self auras.\n        if not safe(src) or sameBuffUnit(src,ctx.recipient) then return true end\n    end\n    local classes=PARTY_AURAS[name]\n    if not classes then return false end\n    for _,member in ipairs(ctx.members) do\n        if classes[member.class] then\n            if sameBuffUnit(src,member.unit) or\n                (member.pet and UnitExists(member.pet) and sameBuffUnit(src,member.pet)) then return true end\n            -- Only our own spellbook is inspectable. Do not invent a remote\n            -- teammate's learned talent/rank from the mere presence of a class.\n            if member.unit==\"player\" and knownLocalAura(a) then return true end\n        end\n    end\n    return false\nend\n")
a=replace(a,'    local ownBuffs,externalBuffs={},{}\n    for _,buff in ipairs(helpful) do','    local ownBuffs,externalBuffs={},{}\n    local context=buffContext(r.unit)\n    for _,buff in ipairs(helpful) do')
a=replace(a,'isPartySustainableAura(buff) and ownBuffs or externalBuffs','isPartySustainableAura(buff,context) and ownBuffs or externalBuffs')
save("Auras.lua",a)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Buff_Classification_TEST.zip")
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
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-debuff-layout/test_debuffs.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_buffs.lua"),str(addon)],check=True)
    for n in ["Party.lua","ControlBar.lua","MenuStyle.lua","WindowManager.lua","HotMonitor.lua","ConfigUI.lua","Core.lua","MacroLibrary.lua"]:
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
"debuff_layout_mock":"PASS","buff_classification_mock":"PASS","scope":"BUF-12 classification only: nine class self/party catalog, actual source and local learned evidence for new party buffs, existing required family and Missing Buffs unchanged; no polling, geometry or tooltip changes",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
