from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="f3d2005b21f5f7be77a4bca78c7689c550b0112d"
BASE_PATH="distribution/jcdrbox-mini-visual-fix/output/JCDRbox_JB26.3.60_Mini_Visual_Fix_TEST.zip"
BASE_SHA="5ceabe7013cfd8da59e421ac01a60c9f34311313ae8eee0546fc2d063d346e7a"
VERSION="JB26.3.61"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def sub(s,old,new,count=1):
    assert s.count(old)==count,(repr(old),s.count(old))
    return s.replace(old,new)
def read(n):return original["HaploBox/"+n].decode()
def save(n,s):changes["HaploBox/"+n]=s.encode()
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.60","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.60-TEST"','PG.VERSION = "JB26.3.61-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
a=m.index("local colors=")
b=m.index("local function displayMembers",a)
m=m[:a]+(HERE/"ClassColors.lua").read_text()+"\n"+m[b:]
m=sub(m,"        local rec=PG.GetProfessionSkills(m.guid)","        local color=memberColor(m)\n        local rec=PG.GetProfessionSkills(m.guid)")
m=sub(m,"color=colors[code] or {.4,.59,.69}","color=color")
# Preserve contrast on white Priest and other bright class fills.
m=sub(m,'        -- Actual profession name is available on hover; no extra wide column.','''        for _,label in ipairs({r.name,r.value}) do
            label:SetTextColor(1,1,1)
            label:SetShadowColor(0,0,0,1)
            label:SetShadowOffset(1,-1)
            local font,size=label:GetFont()
            if font and type(size)=="number" then label:SetFont(font,size,"OUTLINE") end
        end
        -- Actual profession name is available on hover; no extra wide column.''')
save("ProfessionGuide/GatheringProgress.lua",m)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Class_Colors_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_class_colors.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-profession-progress","test_professions.lua"),("jcdrbox-mini-advanced","test_sync.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"dynamic_character_class_colors_mock":"PASS","prior_regressions":"PASS",
"scope":"Profession Progress fill uses actual character class, native C_ClassColor then custom/RAID class colors, GUID-checked live identity and registered fallback, neutral unknown, outlined white labels. No changes to order, skill data, settings, combat bars or sync.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
