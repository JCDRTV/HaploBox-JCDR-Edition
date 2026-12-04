from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="607868fb8f6118b2ae4e18445b29058657c3b35f"
BASE_PATH="distribution/jcdrbox-profession-progress/output/JCDRbox_JB26.3.58_Profession_Progress_TEST.zip"
BASE_SHA="2b17aa153fc17a01ece2093e798c4b5170c74c2a51e63886bcf209444753d068"
VERSION="JB26.3.59"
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
t=sub(read("HaploBox.toc"),"## Version: JB26.3.58","## Version: "+VERSION)
save("HaploBox.toc",sub(t,"XPSettings.lua\n","XPSettings.lua\nMiniAdvanced.lua\n"))
save("MiniAdvanced.lua",(HERE/"MiniAdvanced.lua").read_text())
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.58-TEST"','PG.VERSION = "JB26.3.59-TEST"'))
x=read("XPSettings.lua")
x=sub(x,"function X.ApplyNative()","""local miniReserve=0
function X.MiniReserve()
    local s=X.Get()
    if s.immersive or not s.blizzard then return 0 end
    return miniReserve
end
function X.ApplyNative()""")
x=sub(x,"    X.detected=#bars","""    local reserve=0
    if not hidden then
        for _,entry in ipairs(bars) do
            local b,c=entry.bar,entry.container
            if (not c or call(c,"GetShownBar")==b) and call(b,"IsShown")~=false then
                local f=c or b
                local h=call(f,"GetHeight")
                if not number(h) then local _,hh=call(f,"GetSize");h=hh end
                local scale=call(f,"GetEffectiveScale") or 1
                local ui=call(UIParent,"GetEffectiveScale") or 1
                if number(h) and h>0 and number(scale) and number(ui) and ui>0 then
                    reserve=math.max(reserve,h*scale/ui+4)
                end
            end
        end
    end
    local changed=math.abs(reserve-miniReserve)>.25
    miniReserve=reserve
    X.detected=#bars""")
x=sub(x,"    applying=false\nend\nfunction X.Set","""    applying=false
    if changed and HB.db.miniHealMode and HB.UpdateMiniHealLayout then HB.UpdateMiniHealLayout() end
end
function X.Set""")
save("XPSettings.lua",x)
m=read("MiniHeal.lua")
m=sub(m,"    setMiniTooltipVisibility(isMini)\n    if locked() then","""    setMiniTooltipVisibility(isMini)
    if HB.MiniAdvanced then HB.MiniAdvanced.Attach(root,isMini) end
    if locked() then""")
m=sub(m,'        if keepMap then restoreSuppressedFrame(_G.Minimap) end\n        for _,name in ipairs(HUD_NAMES) do','''        if keepMap then restoreSuppressedFrame(_G.Minimap) end
        local keepXP=HB.MiniAdvanced and HB.MiniAdvanced.KeepXP()
        if keepXP then
            restoreSuppressedFrame(_G.StatusTrackingBarManager)
            restoreSuppressedFrame(_G.MainStatusTrackingBarContainer)
        end
        for _,name in ipairs(HUD_NAMES) do''')
m=sub(m,'            if not (keepMap and name=="Minimap") then suppressFrame(_G[name]) end','''            local xpParent=name=="StatusTrackingBarManager" or name=="MainStatusTrackingBarContainer"
            if not (keepMap and name=="Minimap") and not (keepXP and xpParent) then suppressFrame(_G[name]) end''')
m=sub(m,'    root:ClearAllPoints();root:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)','''    local xpGap=HB.MiniAdvanced and HB.MiniAdvanced.XPGap() or 0
    local castGap=HB.MiniAdvanced and HB.MiniAdvanced.CastGap() or 0
    root:ClearAllPoints();root:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,xpGap)''')
m=sub(m,'0,bh+gap)','0,bh+gap+xpGap+castGap)',2)
save("MiniHeal.lua",m)
g=read("GatheringMap.lua")
g=sub(g,"        m:SetAlpha(1)","        m:SetAlpha(HB.MiniAdvanced and HB.MiniAdvanced.MapAlpha() or 1)")
save("GatheringMap.lua",g)
c=read("ConfigUI.lua")
c=sub(c,'makeWindow("GatheringMapSettings","GATHERING / PROFESSION UI",490,487)','makeWindow("GatheringMapSettings","GATHERING / PROFESSION UI",490,650)')
c=sub(c,'        function frame.refreshGather()','''        label(frame,"MINI UI ADVANCED",18,-460,452):SetTextColor(.396,.851,1)
        local A=HB.MiniAdvanced
        local extra={}
        for i,entry in ipairs({{"xpSpace","Reserve space for Blizzard XP bar"},{"cast","Full-width Mini cast bar"},{"swing","Hunter ranged swing timer"},{"nodesOnly","Nodes Only (Forever minimap)"}}) do
            local key,text=entry[1],entry[2]
            local y=-486-(i-1)*32
            label(frame,text,18,y-6,330)
            extra[key]=button(frame,"ON",359,y,111,function()
                if A then A.Set(key,not A.Get()[key]);frame.refreshGather() end
            end)
        end
        function frame.refreshGather()''')
c=sub(c,'            iconValue:SetText(s.iconSize.." px")','''            iconValue:SetText(s.iconSize.." px")
            if A then
                local a=A.Get()
                for key,b in pairs(extra) do
                    b:SetText(a[key] and "ON" or "OFF")
                    if HB.MenuStyle then HB.MenuStyle.Button(b,a[key] and "green" or "red") end
                end
            end''')
save("ConfigUI.lua",c)
u=read("UISync.lua")
u=sub(u,' G={scale=N(0,300,0),icons=B(true),iconSize=N(32,80,52)},',' G={scale=N(0,300,0),icons=B(true),iconSize=N(32,80,52)},\n Z={xpSpace=B(true),cast=B(true),swing=B(true),nodesOnly=B(false)},')
u=sub(u,'return {B=d,A=H.db.ui,X=x,G=y,M=m,T=t,','return {B=d,A=H.db.ui,X=x,G=y,M=m,Z=HB.MiniAdvanced and HB.MiniAdvanced.Get() or {},T=t,')
u=sub(u,'if s=="M" and k=="collapsed" then result.M.collapsed=false else return nil end','if s=="M" and k=="collapsed" then result.M.collapsed=false elseif s=="Z" then result.Z[k]=fields[k].default else return nil end')
u=sub(u,'    assign(own(d,"gatheringProgress"),data.M,specs.M)','    assign(own(d,"gatheringProgress"),data.M,specs.M)\n    assign(own(d,"miniAdvanced"),data.Z,specs.Z)')
u=sub(u,'    run(HB.ApplyGatheringMiniMap)','    run(HB.ApplyGatheringMiniMap)\n    if HB.MiniAdvanced then run(HB.MiniAdvanced.Refresh) end')
save("UISync.lua",u)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Mini_UI_Advanced_TEST.zip")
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
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-profession-progress","test_professions.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","mini_cast_channel_swing_map_xp_mock":"PASS","sync_and_prior_regressions":"PASS",
"scope":"Native XP height reservation and keep manager visible in Mini; full-width local cast/channel bar using native duration object or readable timestamps, original bar fallback/restoration; Hunter native ranged PLAYER_SWING timing, no guessed wind-up; Forever-only minimap alpha zero option (native marker behavior must be verified), reversible and default OFF. New per-GUID toggles included in UI Sync. No action automation. Ingame OPEN.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
