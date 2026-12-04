from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="4d91bbd6176f321a344eb14c7c011169e2a1d031"
BASE_PATH="distribution/jcdrbox-profession-sections/output/JCDRbox_JB26.3.65_Profession_Sections_TEST.zip"
BASE_SHA="9cf7a4ded031ab284a95b9ee66dbb243514882446722f84e516bcf4c241d56a5"
VERSION="JB26.3.67"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def sub(s,old,new):
    assert s.count(old)==1,(repr(old),s.count(old))
    return s.replace(old,new)
def read(n):return original["HaploBox/"+n].decode()
def save(n,s):changes["HaploBox/"+n]=s.encode()
t=sub(read("HaploBox.toc"),"## Version: JB26.3.65","## Version: "+VERSION)
t=sub(t,"WindowManager.lua\n","WindowManager.lua\nNativeDamageMeter.lua\n")
save("HaploBox.toc",t)
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.65-TEST"','PG.VERSION = "JB26.3.67-TEST"'))
save("NativeDamageMeter.lua",(HERE/"NativeDamageMeter.lua").read_text())
m=read("MiniHeal.lua")
m=sub(m,'        for _,name in ipairs(HUD_NAMES) do\n','''        local keepDamage=HB.NativeDamageMeter and HB.NativeDamageMeter.KeepNative()
        if keepDamage then restoreSuppressedFrame(_G.DamageMeterSessionWindow1) end
        for _,name in ipairs(HUD_NAMES) do
''')
m=sub(m,'if not (keepMap and name=="Minimap") and not (keepXP and xpParent) then suppressFrame(_G[name]) end','if not (keepMap and name=="Minimap") and not (keepXP and xpParent) and not (keepDamage and name=="DamageMeterSessionWindow1") then suppressFrame(_G[name]) end')
save("MiniHeal.lua",m)
c=read("ConfigUI.lua")
c=sub(c,'makeWindow("UILayout","UI LAYOUT",490,746)','makeWindow("UILayout","UI LAYOUT",490,780)')
c=sub(c,'    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)','''    action("DAMAGE METER SETTINGS",18,-718,447,nil,function() HB.OpenNativeDamageMeterSettings() end)
    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)''')
c += '''
local damageSettingsFrame
function HB.OpenNativeDamageMeterSettings()
    local M=HB.NativeDamageMeter
    if not M then return end
    if not damageSettingsFrame then
        local f=makeWindow("NativeDamageMeterSettings","DAMAGE METER SETTINGS",490,280)
        damageSettingsFrame=f
        label(f,"Native Blizzard meter | JCDRbox presentation",18,-45,450):SetTextColor(.396,.851,1)
        local buttons={}
        for i,item in ipairs({{"enabled","Enable Damage Meter"},{"snap","Snap to Party Frame"},{"match","Match Party Frame Width"},{"skin","JCDRbox Skin"}}) do
            local k,title=item[1],item[2]
            local y=-72-(i-1)*34
            label(f,title,18,y-6,330)
            buttons[k]=button(f,"OFF",359,y,111,function()
                M.Set(k,not M.Get()[k]);f.refreshDamage()
            end)
        end
        button(f,"RESET DAMAGE METER LAYOUT",18,-214,452,function() M.Set("reset",true);f.refreshDamage() end)
        local status=label(f,"",18,-250,452)
        function f.refreshDamage()
            local d=M.Get()
            for k,b in pairs(buttons) do
                b:SetText(d[k] and "ON" or "OFF")
                HB.MenuStyle.Button(b,d[k] and "green" or "red")
            end
            status:SetText(M.Available() and "Use the meter lock to move or scale." or "Native Damage Meter unavailable.")
        end
        f:HookScript("OnShow",f.refreshDamage)
    end
    if HB.OpenQuickSubmenu then HB.OpenQuickSubmenu(damageSettingsFrame) end
end
'''
save("ConfigUI.lua",c)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Native_Damage_Meter_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_damage.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-profession-sections","test_sections.lua"),("jcdrbox-profession-sections","test_sync.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"new_files":sorted(set(changes)-set(original)),"unchanged_files":len(set(original)-set(changes)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","native_damage_meter_mock":"PASS","prior_regressions":"PASS",
"scope":"Native Blizzard primary session, JCDRbox skin/chrome, optional party snap/width, local settings, unlock-only scale slider. Native combat data, menus and other sessions unchanged. Opt-in, .65 base; .66 not included. Forever ingame OPEN.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
