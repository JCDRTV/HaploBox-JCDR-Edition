from pathlib import Path
import hashlib, io, json, subprocess, tempfile, zipfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="e4c5f5d8ee750fbbc7499f24ea4778fceadf8624"
BASE_PATH="distribution/jcdrbox-quality-performance/output/JCDRbox_JB26.3.26_Quality_Performance_TEST.zip"
BASE_SHA="6b318c434294aa46561b6e655fda6048c31dc60f7e1673d31775354dbb127ff9"
VERSION="JB26.3.27"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def replace(s,old,new):
    assert s.count(old)==1, repr(old)
    return s.replace(old,new,1)
def read(n): return original["HaploBox/"+n].decode()
def save(n,s): changes["HaploBox/"+n]=s.encode()
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.26","## Version: "+VERSION))
s=read("BoxMode.lua")
s=replace(s,"local validatedMode, validatedProfile = nil, nil",'''local validatedMode, validatedProfile = nil, nil
-- During login only, an unavailable macro is not proof of deletion.
-- Retain ownership until its body is readable; never create a macro.
local startupMacroPending, macroUpdateBusy = nil, false''')
s=replace(s,"    for _,name in ipairs(stale) do list[name]=nil end",'''    if startupMacroPending then
        local missing={}
        for _,name in ipairs(stale) do missing[name]=true end
        startupMacroPending=next(missing) and missing or nil
    else
        for _,name in ipairs(stale) do list[name]=nil end
    end''')
s=replace(s,"    local ok,err=updateMacros(enabled)\n    if not ok then",'''    macroUpdateBusy=true
    local ok,err=updateMacros(enabled)
    macroUpdateBusy=false
    if not ok then''')
s=replace(s,'local e=CreateFrame("Frame")', '''-- Recheck only when a previously unavailable managed macro becomes readable.
-- No polling; consume the notification before applying to avoid reentry.
local function retryStartupMacros()
    if macroUpdateBusy or not startupMacroPending or locked() then return false end
    local ready=false
    for name in pairs(startupMacroPending) do
        if macroBody(name) then startupMacroPending[name]=nil;ready=true end
    end
    if ready then return HB.AutoBoxReconcile(true) end
    return false
end

local e=CreateFrame("Frame")''')
s=replace(s,'"PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","PLAYER_ROLES_ASSIGNED","PARTY_LEADER_CHANGED","UNIT_CONNECTION"}) do','"PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","PLAYER_ROLES_ASSIGNED","PARTY_LEADER_CHANGED","UNIT_CONNECTION","UPDATE_MACROS"}) do')
s=replace(s,"        local ok,err=updateMacros(false)",'''        startupMacroPending={}
        macroUpdateBusy=true
        local ok,err=updateMacros(false)
        macroUpdateBusy=false''')
s=replace(s,'    elseif event=="PLAYER_REGEN_ENABLED" then','''    elseif event=="UPDATE_MACROS" then
        retryStartupMacros()
    elseif event=="PLAYER_REGEN_ENABLED" then''')
s=replace(s,'    notify("Macro profile="..profileKey(HB.db and HB.db.boxMode)..\n        " | registered="..count.." | assist="..assist)', '''    local waiting=0
    for _ in pairs(startupMacroPending or {}) do waiting=waiting+1 end
    notify("Macro profile="..profileKey(HB.db and HB.db.boxMode)..
        " | registered="..count.." | assist="..assist.." | startup pending="..waiting)''')
save("BoxMode.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Macro_Startup_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items(): z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d)
    addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"): subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_startup.lua"),str(addon)],check=True)
    for name,commit,path,args in [
        ("test_macro.lua",BASE_COMMIT,"distribution/jcdrbox-quality-performance/test_macro.lua",[str(addon)]),
        ("test_sync.lua",BASE_COMMIT,"distribution/jcdrbox-quality-performance/test_sync.lua",[str(addon)]),
        ("test_box.lua","cf3969c36f676d642301b63fddf2745b6d9297e4","distribution/jcdrbox-assist-migration/test_box.lua",[str(addon/"BoxMode.lua"),str(addon/"Gameplay.lua")])]:
        p=Path(d)/name
        p.write_bytes(subprocess.check_output(["git","show",commit+":"+path],cwd=ROOT))
        subprocess.run(["lua5.1",str(p),*args],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","startup_mock":"PASS","macro_recovery_mock":"PASS","profession_sync_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
