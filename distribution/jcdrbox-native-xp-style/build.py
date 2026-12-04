from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="f4db55590037bde63bf9c4dadc46214ff696a715"
BASE_PATH="distribution/jcdrbox-gathering-map/output/JCDRbox_JB26.3.54_Gathering_Map_TEST.zip"
BASE_SHA="d079668493f5e6b781c58a6096597eb8bb91819d4ab52f5fe9246ffd650d686a"
VERSION="JB26.3.55"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.54","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.54-TEST"','PG.VERSION = "JB26.3.55-TEST"'))
x=read("XPSettings.lua")
start=x.index("local function resize(bar,s)")
end=x.index("local function request()",start)
x=x[:start]+(HERE/"NativeStyle.lua").read_text()+"\n"+x[end:]
x=sub(x,"or next(changedGeometry))","or next(changedGeometry) or next(nativeLayouts) or next(legacyLayouts))")
x=sub(x,"local usedAlpha,usedMouse,usedGeometry={},{},{}","local usedAlpha,usedMouse,usedGeometry={},{},{}\n    local usedNative,usedLegacy={},{}")
start=x.index("        if s.custom and not hidden then")
end=x.index("        if bar==_G.MainMenuExpBar and hidden",start)
x=x[:start]+'''        if s.custom and not hidden then
            if c then
                if call(c,"GetShownBar")==bar and resizeNative(c,bar,s) then usedNative[c]=true end
            elseif resizeLegacy(bar,s) then usedLegacy[bar]=true end
        end
        -- Hide native decorations ONLY when the XP bar itself is hidden.
        if c and hidden and call(c,"GetShownBar")==bar then
            useAlpha(c.BarFrameTexture)
            local pool=c.HorizontalDividersPool
            if pool and type(pool.EnumerateActive)=="function" then
                pcall(function() for divider in pool:EnumerateActive() do useAlpha(divider) end end)
            end
        end
'''+x[end:]
x=sub(x,"    for o in pairs(changedGeometry) do if not usedGeometry[o] then restoreGeometry(o) end end",'''    for c in pairs(nativeLayouts) do if not usedNative[c] then restoreNative(c) end end
    for b in pairs(legacyLayouts) do if not usedLegacy[b] then restoreLegacy(b) end end
    for o in pairs(changedGeometry) do if not usedGeometry[o] then restoreGeometry(o) end end''')
x=sub(x,'    X.detected=#bars','    X.detected=#bars\n    X.resizeSupported=next(usedNative)~=nil or next(usedLegacy)~=nil\n    X.nativeLegacy=next(usedLegacy)~=nil')
save("XPSettings.lua",x)
c=read("ConfigUI.lua")
c=sub(c,'frame.detectText:SetText((X.detected or 0)>0 and "Native Blizzard XP bar detected." or "Native XP bar not detected on this client yet.")','''frame.detectText:SetText(X.nativeLegacy and "Classic native scale: proportional size; height follows width."
                or s.custom and s.blizzard and not s.immersive and not X.resizeSupported and "Native size unavailable now; original bar retained."
                or (X.detected or 0)>0 and "Native Blizzard XP bar detected; original style retained."
                or "Native XP bar not detected on this client yet.")''')
save("ConfigUI.lua",c)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Native_XP_Style_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_native.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-gathering-map","test_gather.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"native_xp_border_divider_resize_and_restore_mock":"PASS","xp_visibility_party_renderer_regression":"PASS","prior_regressions":"PASS",
"scope":"Resize native XP container, native bar layout and dividers, preserve original border atlas and XP/rested colors, restore original container when another tracking bar shown. Legacy standalone bar proportional scale; unsupported native layout left unchanged. No new custom XP art. Ingame rendering remains unverified.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
