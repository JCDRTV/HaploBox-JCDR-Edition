from pathlib import Path
import hashlib,io,json,struct,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="d2d4a2b1619bc6ed344eb74293121712bbab7e9b"
BASE_PATH="distribution/jcdrbox-mini-advanced/output/JCDRbox_JB26.3.59_Mini_UI_Advanced_TEST.zip"
BASE_SHA="126d0a271987f64d21b2d4c469378e4aa83e1284bd860c34dbfcb32bd07ff66a"
VERSION="JB26.3.60"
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
t=sub(read("HaploBox.toc"),"## Version: JB26.3.59","## Version: "+VERSION)
save("HaploBox.toc",sub(t,"MiniAdvanced.lua\n","MiniAdvanced.lua\nMiniMapMask.lua\n"))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.59-TEST"','PG.VERSION = "JB26.3.60-TEST"'))
save("MiniMapMask.lua",(HERE/"MiniMapMask.lua").read_text())
# Original generated uncompressed 32-bit TGA: fully transparent alpha, no external art.
changes["HaploBox/Media/jcdr-transparent-minimap.tga"]=struct.pack("<BBBHHBHHHHBB",0,0,2,0,0,0,0,0,64,64,32,8)+bytes([255,255,255,0])*(64*64)
m=read("MiniAdvanced.lua")
m=sub(m,'local active=false\nlocal nativeNames=','local active=false\nlocal hooked=setmetatable({},{__mode="k"})\nlocal writing=setmetatable({},{__mode="k"})\nlocal nativeNames=')
a=m.index("local function restoreNative()")
b=m.index("local function make()",a)
m=m[:a]+'''local function setNativeAlpha(f,a)
    writing[f]=true
    local ok=pcall(f.SetAlpha,f,a)
    writing[f]=nil
    return ok
end
local function restoreNative()
    for f,alpha in pairs(muted) do
        muted[f]=nil
        if not setNativeAlpha(f,alpha) then muted[f]=alpha end
    end
end
local function muteNative(kind)
    for i,name in ipairs(nativeNames) do
        local f=_G[name]
        if f and (i<=2 or kind=="swing") and f.SetAlpha and f.GetAlpha then
            local forbidden=call(f.IsForbidden,f)
            if not forbidden then
                local alpha=call(f.GetAlpha,f)
                if number(alpha) then
                    if muted[f]==nil then muted[f]=alpha end
                    if not hooked[f] then
                        hooked[f]=true
                        local function reassert(self)
                            if muted[self]~=nil and not writing[self] and active and HB.db and HB.db.miniHealMode and A.Get().cast then
                                local v=call(self.GetAlpha,self)
                                if number(v) and v~=0 then
                                    muted[self]=v
                                    setNativeAlpha(self,0)
                                end
                            end
                        end
                        if hooksecurefunc then pcall(hooksecurefunc,f,"SetAlpha",reassert) end
                        if f.HookScript then pcall(f.HookScript,f,"OnShow",reassert) end
                    end
                    if alpha~=0 then setNativeAlpha(f,0) end
                end
            end
        end
    end
end
local function hide(restore)
    if frame then frame:Hide() end
    if restore then restoreNative() else muteNative("cast") end
end
local function eligible()
    return active and HB.db and HB.db.miniHealMode and A.Get().cast and root and root:IsShown()
end
'''+m[b:]
m=sub(m,'if not eligible() then hide();mode=nil;cast=nil;return end','if not eligible() then hide(true);mode=nil;cast=nil;return end',2)
m=sub(m,'if not eligible() then hide();return end','if not eligible() then hide(true);return end')
m=sub(m,'if not renderCast(f,c,now) then hide();mode=nil;cast=nil;return end','if not renderCast(f,c,now) then hide(true);mode=nil;cast=nil;return end')
m=sub(m,'elseif event=="PLAYER_LOGOUT" then active=false;hide();return','elseif event=="PLAYER_LOGOUT" then active=false;hide(true);return')
save("MiniAdvanced.lua",m)
g=read("GatheringMap.lua")
g=sub(g,'    local m=s.frame\n    local success=pcall(function()','    local m=s.frame\n    if HB.MiniMapMask then HB.MiniMapMask.Restore(m) end\n    local success=pcall(function()')
g=sub(g,'        m:SetAlpha(HB.MiniAdvanced and HB.MiniAdvanced.MapAlpha() or 1)','        m:SetAlpha(1)')
g=sub(g,'    if HB.GatheringPresentation then HB.GatheringPresentation.RefreshIndicators(m) end','    if HB.MiniMapMask then HB.MiniMapMask.Apply(m) end\n    if HB.GatheringPresentation then HB.GatheringPresentation.RefreshIndicators(m) end')
save("GatheringMap.lua",g)
# Keep map configuration current during existing 1-second Mini HUD pass, without repeated geometry writes.
s=read("MiniHeal.lua")
s=sub(s,'                    setHUD(true)\n                end\n            end))','                    setHUD(true)\n                    if HB.MiniMapMask and HB.WantsGatheringMiniMap and HB.WantsGatheringMiniMap() then HB.MiniMapMask.Apply(_G.Minimap) end\n                end\n            end))')
save("MiniHeal.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Mini_Visual_Fix_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_advanced.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_mask.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-profession-progress","test_professions.lua"),("jcdrbox-mini-advanced","test_sync.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","persistent_cast_mute_and_mask_restore_mock":"PASS","prior_regressions":"PASS",
"scope":"Keep native cast bar muted while Mini custom cast enabled, including idle/stop, reassert on alpha/show, restore in Main or unsupported cast. Nodes Only uses generated transparent TGA mask, minimap alpha remains 1, restore prior observed mask or native fallback, yield to competing mask hook. Existing Nodes Only toggle retained. Ingame OPEN.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
