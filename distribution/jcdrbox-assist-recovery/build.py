from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="19c65c43ed19a9f15e9dcb8f004a5c82d70e65c1"
BASE_PATH="distribution/jcdrbox-universal-core/output/JCDRbox_JB26.3.50_Universal_Core_TEST.zip"
BASE_SHA="84d11d6823110cf012c81e92bd98df7bc05304f0c71c320bf9d28ab50603d778"
VERSION="JB26.3.51"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def replace(s,old,new):
    assert s.count(old)==1,repr(old)
    return s.replace(old,new,1)
def read(n):return original["HaploBox/"+n].decode()
def save(n,s):changes["HaploBox/"+n]=s.encode()
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.50","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.50-TEST"','PG.VERSION = "JB26.3.51-TEST"'))
b=read("BoxMode.lua")
start="local function migrateFixedAssist()"
end="local function updateMacros(enabled)"
assert b.count(start)==1 and b.count(end)==1
b=b[:b.index(start)]+(HERE/"assist.lua").read_text()+"\n"+b[b.index(end):]
# Numeric macro index is the supported EditMacro identifier. Limit change to
# the already-resolved dedicated Assist path; preserve other spell behavior.
b=replace(b,'local ok=pcall(EditMacro,name,nil,nil,body)','local ok=pcall(EditMacro,name=="HB Assist" and macroIndex(name) or name,nil,nil,body)')
b=replace(b,'    if not locked() and not migrateFixedAssist() then return false end','''    if not locked() and not migrateFixedAssist() then
        HB.boxSyncError=true
        lastSyncReason="HB Assist not verified"
        refresh()
        return false
    end''')
b=replace(b,'    elseif event=="UPDATE_MACROS" then\n        retryStartupMacros()','''    elseif event=="UPDATE_MACROS" then
        if HB.fixedAssistPending and not macroUpdateBusy and not locked() then
            HB.AutoBoxReconcile(true)
        else
            retryStartupMacros()
        end''')
b=replace(b,'    notify("Trust source: Character Management; mode verified locally. Manual OFF lasts for the same roster.")','''    local assistBody=macroBody("HB Assist")
    local assistState=not macroIndex("HB Assist") and "MISSING" or
        not assistBody and "UNREADABLE" or
        sameBody(assistBody,"#showtooltip\\n/assist party1") and "READY" or "MISMATCH"
    notify("HB Assist: "..assistState.." | "..tostring(assistBody or "(missing)"):gsub("\\n"," | "))
    if GetBindingAction then notify("F3 binding: "..tostring(boxValue(GetBindingAction,"F3",true) or "(unbound)")) end
    notify("Trust source: Character Management; mode verified locally. Manual OFF lasts for the same roster.")''')
save("BoxMode.lua",b)
m=read("MacroLibrary.lua")
m=replace(m,'    say("Macro repair: "..n.." existing presets verified; "..failed.." protected/failed. No new macros.")','''    if HB.EnsureFixedAssist then
        if HB.EnsureFixedAssist() then
            if GetBindingAction and GetBindingAction("F3",true)=="MACRO HB Assist" then
                say("F3 / HB Assist verified.")
            end
        else
            failed=failed+1;say("HB Assist not verified; check macro limits or custom content.")
        end
    end
    say("Macro repair: "..n.." existing presets verified; "..failed.." protected/failed. Only bound HB Assist may be recreated.")''')
save("MacroLibrary.lua",m)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Assist_Recovery_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_assist.lua"),str(addon)],check=True)
    for commit,path in [
        ("f4241451c9bfc5f2de26389f3f3da506784fff35","distribution/jcdrbox-macro-startup/test_startup.lua"),
        ("e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_macro.lua")]:
        p=Path(d)/Path(path).name
        p.write_bytes(subprocess.check_output(["git","show",commit+":"+path],cwd=ROOT))
        subprocess.run(["lua5.1",str(p),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-universal-core/test_universal.lua"),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"assist_missing_blank_custom_combat_mock":"PASS","startup_and_macro_regressions":"PASS","universal_core_mock":"PASS",
"scope":"Recover missing/blank HB Assist only with explicit F3 binding; no binding changes; preserve custom macros, retry unavailable macro, report read-back status. Existing party1 assist policy preserved.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
