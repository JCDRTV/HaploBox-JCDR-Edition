from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="ff161e281dbc008181ad7232f2b21f6b23bb1f31"
BASE_PATH="distribution/jcdrbox-universal-menu-access/output/JCDRbox_JB26.3.52_Universal_Menu_Access_TEST.zip"
BASE_SHA="f71898165066d73db8621c21eaa619c608c6a1aa3534c6903647fbfdbd4e86dd"
VERSION="JB26.3.53"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
old_path="distribution/jcdrbox-legacy-points-advisor/output/JCDRbox_JB26.3.41_Legacy_Points_Advisor_TEST.zip"
with zipfile.ZipFile(io.BytesIO(subprocess.check_output(["git","show",BASE_COMMIT+":"+old_path],cwd=ROOT))) as z:
    assert z.testzip() is None
    old_party=z.read("HaploBox/Party.lua").decode()
changes={}
def sub(s,old,new,count=1):
    assert s.count(old)==count,(repr(old),s.count(old))
    return s.replace(old,new)
def read(n):return original["HaploBox/"+n].decode()
def save(n,s):changes["HaploBox/"+n]=s.encode()
t=sub(read("HaploBox.toc"),"## Version: JB26.3.52","## Version: "+VERSION)
save("HaploBox.toc",sub(t,"XP.lua\n","XP.lua\nXPSettings.lua\n"))
save("XPSettings.lua",(HERE/"XPSettings.lua").read_text())
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.52-TEST"','PG.VERSION = "JB26.3.53-TEST"'))
# Recover the exact pre-removal widgets and percent renderer, not an
# approximate redesign. Gate geometry/rendering by the local preference.
p=read("Party.lua")
p=sub(p,"local tickH,xpH=0,0","local tickH,xpH=0,(HB.XPSettings and HB.XPSettings.PartyVisible() and 12 or 0)")
p=sub(p,"local square=hpH+manaH+castH+3","local square=hpH+manaH+castH+3+(xpH>0 and xpH+2 or 0)")
p=sub(p,"    r.castBar:SetSize(barW, castH)\n","    r.castBar:SetSize(barW, castH)\n    r.xpTrack:SetSize(barW, math.max(1,xpH))\n    r.xpTrack:SetShown(xpH>0)\n")
old_start="\t-- XP track: dark background, blue rested area, purple earned XP on top."
old_end='\tlocal box = CreateFrame("Button", nil, r)'
widgets=old_party[old_party.index(old_start):old_party.index(old_end)]
p=sub(p,"\t-- JB26.3.42: no XP/Rested XP widgets in Party Frame.\n",widgets+"    r.xpTrack:Hide()\n")
old_start="local function updateXP(r)"
old_end="local function updateStatus(r)"
renderer=old_party[old_party.index(old_start):old_party.index(old_end)]
renderer=sub(renderer,"local function updateXP(r)\n","local function updateXP(r)\n    if not HB.XPSettings or not HB.XPSettings.PartyVisible() then return end\n    local show=HB.XPSettings.NumbersVisible()\n    r.xpLeft:SetShown(show);r.restRight:SetShown(show)\n")
p=sub(p,"local function updateStatus(r)",renderer+"local function updateStatus(r)")
p=sub(p," updatePower(r) updateStatus(r)"," updatePower(r) updateXP(r) updateStatus(r)")
p=sub(p,"function HB.OnXPChanged() end -- XP data retained; no Party Frame XP renderer.","function HB.OnXPChanged()\n    if not HB.XPSettings or not HB.XPSettings.PartyVisible() then return end\n    for _,r in ipairs(rows) do if r:IsShown() then updateXP(r) end end\nend")
save("Party.lua",p)
a=read("Alpha4/Information.lua")
a=sub(a,"    if H.db.ui.showKTL then","    if H.db.ui.showKTL and (not HaploBox or not HaploBox.XPSettings or HaploBox.XPSettings.NumbersVisible()) then")
save("Alpha4/Information.lua",a)
c=read("ConfigUI.lua")
c=sub(c,'local frame=makeWindow("UILayout","UI LAYOUT",490,647)','local frame=makeWindow("UILayout","UI LAYOUT",490,712)')
c=sub(c,'    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)','''    label(frame,"XP",18,-632,440):SetTextColor(.396,.851,1)
    action("OPEN XP SETTINGS",18,-654,447,nil,function() HB.OpenXPSettings() end)
    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)''')
c=sub(c,"function HB.OpenUILayout()\n", (HERE/"XPMenu.lua").read_text()+"\nfunction HB.OpenUILayout()\n")
save("ConfigUI.lua",c)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_XP_Settings_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_xp.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-assist-recovery/test_assist.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-universal-core/test_universal.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-universal-menu-access/test_menu.lua"),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","xp_settings_and_native_frame_mock":"PASS","old_party_renderer_mock":"PASS","assist_regression":"PASS","universal_core_mock":"PASS","menu_access_mock":"PASS",
"scope":"Local GUID settings via Quick Menu > UI Layout > XP Settings. Native Blizzard XP resize width 25-100%, height 6-48 UI units, bottom center, full width, restore; per-character visibility, native number/hover suppression, chat XP filter, immersive override, recovered original .41 party XP/rested renderer default OFF. Native client world-space floating XP and quest-reward XP are not guaranteed suppressible and not changed. No changes to XP gain, default party geometry, or XP transport.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
