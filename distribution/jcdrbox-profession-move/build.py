from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="61605bcaa801570f3e3900b6e91a8eb1d8f89ef9"
BASE_PATH="distribution/jcdrbox-profession-progress-access/output/JCDRbox_JB26.3.63_Profession_Progress_Access_TEST.zip"
BASE_SHA="d59c0a7dfb4c2aa42343175c2d3cbce29fa700b145a703044cb65a648742156e"
VERSION="JB26.3.64"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.63","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.63-TEST"','PG.VERSION = "JB26.3.64-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
m=sub(m,'f:SetSize(WIDTH,86);f:SetFrameStrata("MEDIUM")','f:SetSize(WIDTH,86);f:SetFrameStrata("DIALOG")')
m=sub(m,'f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(false)','f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true)\n    if f.SetUserPlaced then f:SetUserPlaced(false) end')
m=sub(m,'    head:SetHeight(30);head:EnableMouse(false)','    head:SetHeight(30);head:EnableMouse(true)')
m=sub(m,'    drag:EnableMouse(false);drag:RegisterForDrag("LeftButton")','''    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    if drag.SetMouseClickEnabled then drag:SetMouseClickEnabled(true) end
    if drag.SetMouseMotionEnabled then drag:SetMouseMotionEnabled(true) end''')
m=sub(m,'            f:StartMoving();dragging=true','            if f.Raise then f:Raise() end\n            f:StartMoving();dragging=true')
m=sub(m,'        if dragging then f:StopMovingOrSizing();dragging=false;savePosition() end','''        if dragging then
            f:StopMovingOrSizing();dragging=false
            if f.SetUserPlaced then f:SetUserPlaced(false) end
            savePosition()
        end''')
m=sub(m,'    drag:SetScript("OnDragStop",stopDrag)','''    drag:SetScript("OnDragStop",stopDrag)
    drag:SetScript("OnMouseUp",function(_,button) if button=="LeftButton" then stopDrag() end end)''')
m=sub(m,'        b:EnableMouse(true)\n        b:RegisterForClicks("LeftButtonUp")','''        b:EnableMouse(true)
        if b.SetMouseClickEnabled then b:SetMouseClickEnabled(true) end
        if b.SetMouseMotionEnabled then b:SetMouseMotionEnabled(true) end
        b:RegisterForClicks("LeftButtonUp")''')
m=sub(m,'    f.drag:EnableMouse(d.unlocked and not locked())','''    -- Keep input routing alive even when locked. The drag handler enforces the lock.
    f.drag:EnableMouse(true)''')
m=sub(m,'    if d.x and d.y then\n        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",d.x*UIParent:GetWidth()/d.scale,d.y*UIParent:GetHeight()/d.scale)\n    else frame:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",-20,-180) end','''    local w,h=call(UIParent.GetWidth,UIParent),call(UIParent.GetHeight,UIParent)
    local fw,fh=call(frame.GetWidth,frame),call(frame.GetHeight,frame)
    if d.x and d.y and num(w) and num(h) and w>0 and h>0 and num(fw) and num(fh) then
        local x=math.max(0,math.min(w-fw*d.scale,d.x*w))
        local y=math.min(h,math.max(math.min(h,fh*d.scale),d.y*h))
        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/d.scale,y/d.scale)
    else frame:SetPoint("CENTER",UIParent,"CENTER",0,0) end''')
m=sub(m,'    elseif key=="reset" then d.x=nil;d.y=nil;d.scale=1;d.collapsed=false;position()','''    elseif key=="reset" then
        if frame then frame.stopDrag() end
        d.x=nil;d.y=nil;d.scale=1;d.collapsed=false;d.unlocked=true;position()
    elseif key=="move" then
        if frame then frame.stopDrag() end
        d.x=nil;d.y=nil;d.unlocked=true;d.open=true;position()''')
m=sub(m,'    M.Update()\n    if PG.RefreshProgressControls then PG.RefreshProgressControls() end','''    M.Update()
    if frame and (key=="move" or key=="reset" or (key=="enabled" and v)) and frame.Raise then frame:Raise() end
    if PG.RefreshProgressControls then PG.RefreshProgressControls() end''')
# Explicit unlock/center available even if old monitor was inaccessible; no silent failure during combat.
m=sub(m,'function M.Set(key,v)\n    if locked() then return false end','''function M.Set(key,v)
    if locked() then
        if HB.print then HB.print("Change Profession Progress layout after combat.") end
        return false
    end''')
save("ProfessionGuide/GatheringProgress.lua",m)
u=read("ProfessionGuide/UI.lua")
u=sub(u,'''    button(main,"Reset Progress Layout",264,-86,165,function()
        local m=HB.ProfessionProgress
        if m then m.Set("reset",true) end
    end)''','''    button(main,"Reset Progress Layout",264,-86,165,function()
        local m=HB.ProfessionProgress
        if m then m.Set("reset",true) end
    end)
    button(main,"Move Progress",437,-86,116,function()
        local m=HB.ProfessionProgress
        if m and m.Set("move",true) then main:Hide() end
    end)
    local lockProgress=button(main,"Unlock",559,-86,116,function()
        local m=HB.ProfessionProgress
        if m then m.Set("unlocked",not m.Get().unlocked) end
    end)''')
u=sub(u,'        progress:SetText(p.enabled and "Close Progress" or "Open Progress")','''        progress:SetText(p.enabled and "Close Progress" or "Open Progress")
        lockProgress:SetText(p.unlocked and "Lock" or "Unlock")''')
save("ProfessionGuide/UI.lua",u)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Move_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_move.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE.parent/"jcdrbox-profession-progress-access/test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"profession_progress_move_and_recovery_mock":"PASS","prior_regressions":"PASS",
"scope":"Profession Progress root/header mouse enabled, DIALOG and raise; independent button clicks and guarded title drag, normalized position clamped to screen, centered default. Advisor Move Progress opens, centers, unlocks and closes Advisor; external Lock/Unlock and reset recovery. All local layout changes remain out-of-combat. Existing class colors, access, sync retained.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
