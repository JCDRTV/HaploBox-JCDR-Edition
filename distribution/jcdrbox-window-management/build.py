from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="8def63b34a837395077ef80f84da7644200be1ca"
BASE_PATH="distribution/jcdrbox-quick-menu/output/JCDRbox_JB26.3.31_Quick_Menu_TEST.zip"
BASE_SHA="195693c5a191efb2655fb73667c8995378485e53b9f44c2b3644b306f3a9ea92"
VERSION="JB26.3.32"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.31","## Version: "+VERSION))


save("WindowManager.lua",(HERE/"WindowManager.lua").read_text())
s=changes["HaploBox/HaploBox.toc"].decode()
save("HaploBox.toc",replace(s,"MenuStyle.lua\n","MenuStyle.lua\nWindowManager.lua\n"))
s=read("ControlBar.lua")
s=replace(s,"local activeSubmenu=nil","local activeSubmenu=nil\nlocal openSubmenus={}")
s=block(s,"function HB.PositionQuickSettings(force)","function HB.PositionMacroMenu(force)",'''function HB.PositionQuickSettings(force)
    if not (flyout and HB.db) then return end
    if InCombatLockdown and InCombatLockdown() then deferred=true;return end
    HB.WindowManager.Anchor(panel,_G.HaploBoxPartyFrame)
    HB.WindowManager.UpdateQuick(force)
end
function HB.PositionDockedSubmenu(frame,force)
    if not frame or not frame:IsShown() then return end
    if InCombatLockdown and InCombatLockdown() then deferred=true;return end
    HB.WindowManager.Open(frame)
end
''')
s=block(s,"function HB.PrepareQuickSubmenu(frame)","function HB.OpenQuickSubmenu(frame)",'''function HB.PrepareQuickSubmenu(frame)
    if not frame then return end
    activeSubmenu=frame
    openSubmenus[frame]=true
end
function HB.HideQuickSubmenus()
    for frame in pairs(openSubmenus) do
        if frame:IsShown() then frame:Hide() end
    end
    openSubmenus={}
    activeSubmenu=nil
end
''')
s=replace(s,'if frame:IsShown() then frame:Hide();activeSubmenu=nil;return end','if frame:IsShown() then frame:Hide();openSubmenus[frame]=nil;return end')
s=replace(s,'    flyout:Hide()\n    mkButton(19,','    HB.WindowManager.Fixed(flyout,"QuickMenu",quickHeader,quickLockButton,true)\n    flyout:Hide()\n    mkButton(19,')
s=replace(s,'        if not HB.db.controlsOpen and activeSubmenu then HB.HideQuickSubmenus() end','        if not HB.db.controlsOpen and next(openSubmenus) then HB.HideQuickSubmenus() end\n        HB.WindowManager.Reflow()')
# Closing via the header still closes the existing legacy submenu family, not the
# independent Loot / Profession windows. Multiple open modules remain possible.
save("ControlBar.lua",s)
s=read("ConfigUI.lua")
s=replace(s,'    frame:HookScript("OnShow",refreshLock)\n    frame:Hide()','    frame:HookScript("OnShow",refreshLock)\n    HB.WindowManager.Fixed(frame,id,head,lock)\n    frame:Hide()')
s=replace(s,'makeWindow("UILayout","UI LAYOUT",490,530)','makeWindow("UILayout","UI LAYOUT",490,616)')
s=replace(s,'    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)','''    label(frame,"WINDOW MANAGEMENT",18,-473,440):SetTextColor(.396,.851,1)
    action("Quick Menu Docking",18,-493,447,
        function() return HB.WindowManager.IsDocked("QuickMenu") and "Quick Menu Docking: ON" or "Quick Menu Docking: OFF" end,
        function() HB.WindowManager.ToggleQuickDock() end)
    label(frame,"Shift-click a window lock to toggle docking. Unlock to move or resize.",18,-534,447)
    label(frame,"Fixed-layout modules scale on grip release; native windows resize normally.",18,-565,447)
    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)''')
save("ConfigUI.lua",s)
s=read("MacroLibrary.lua")
s=replace(s,'    bindingWindow:EnableKeyboard(false)\n    tabButtons={}','    bindingWindow:EnableKeyboard(false)\n    HB.WindowManager.Fixed(panel,"MacroMenu",nil,lock)\n    HB.WindowManager.Fixed(bindingWindow,"HaploBoxKeybindings",nil,bindingLock)\n    tabButtons={}')
s=s.replace("HaploBox - JCDR Edition | Keybindings","JCDRbox | Keybindings")
save("MacroLibrary.lua",s)
s=read("ManagementUI.lua")
s=replace(s,'    frame.drag:SetScript("OnDragStart",function() if not windowPrefs.locked then frame:StartMoving() end end)','    frame.drag:SetScript("OnDragStart",function() if not windowPrefs.locked and not (InCombatLockdown and InCombatLockdown()) then HB.WindowManager.Begin(frame);frame:StartMoving() end end)')
s=replace(s,'    frame.drag:SetScript("OnDragStop",function() frame:StopMovingOrSizing();saveWindow() end)','    frame.drag:SetScript("OnDragStop",function() frame:StopMovingOrSizing();saveWindow();HB.WindowManager.Finish(frame,true) end)')
s=replace(s,'    frame.grip:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" and not windowPrefs.locked then frame:StartSizing("BOTTOMRIGHT") end end)','    frame.grip:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" and not windowPrefs.locked and not (InCombatLockdown and InCombatLockdown()) then HB.WindowManager.Begin(frame);frame:StartSizing("BOTTOMRIGHT") end end)')
s=replace(s,'    frame.grip:SetScript("OnMouseUp",function() frame:StopMovingOrSizing();saveWindow() end)','    frame.grip:SetScript("OnMouseUp",function() frame:StopMovingOrSizing();saveWindow();HB.WindowManager.Finish(frame,false) end)\n    HB.WindowManager.Native(frame,"Management",frame.lock,points[windowPrefs.point] and points[windowPrefs.relativePoint] and type(windowPrefs.x)=="number" and type(windowPrefs.y)=="number")')
save("ManagementUI.lua",s)
s=read("ProfessionGuide/UI.lua")
s=replace(s,'    f.hbMenuName="Profession Guide"','    f.hbMenuName=name=="HaploBoxProfessionAdvisor" and "ProfessionOverview" or "ProfessionLeveling"')
s=replace(s,'    f:Hide();return f','    HB.WindowManager.Fixed(f,f.hbMenuName,drag)\n    f:Hide();return f')
s=replace(s,'    run:Show();PG.RefreshUI()','    run:Show();HB.WindowManager.Open(run);PG.RefreshUI()')
s=replace(s,'if main:IsShown() then main:Hide() else main:Show();PG.RefreshUI() end','if main:IsShown() then main:Hide() else main:Show();HB.WindowManager.Open(main);PG.RefreshUI() end')
save("ProfessionGuide/UI.lua",s)
s=read("Options.lua")
s=replace(s,"'HAPLOBOX OPTIONS'","'JCDRbox | Options'")
s=replace(s,"    frame:Hide()\n    HB.OpenOptions=function()","    HB.WindowManager.Fixed(frame,'Options')\n    frame:Hide()\n    HB.OpenOptions=function()")
s=replace(s,"        frame:Show();frame:Raise()","        frame:Show();HB.WindowManager.Open(frame);frame:Raise()")
save("Options.lua",s)
s=read("TeamManagement.lua")
s=replace(s,'    frame:SetClampedToScreen(true);frame:EnableMouse(true)','    frame:SetClampedToScreen(true);frame:EnableMouse(true);frame.hbMenuName="LegacyTeamManagement"')
s=replace(s,'    HB.MenuStyle.CloseButton(button(frame,"X",610,-3,30,function() frame:Hide() end),frame)','    HB.MenuStyle.CloseButton(button(frame,"X",610,-3,30,function() frame:Hide() end),frame)\n    HB.WindowManager.Fixed(frame,frame.hbMenuName)')
save("TeamManagement.lua",s)
s=read("WeaponSets.lua")
s=replace(s,'    HB.MenuStyle.CloseButton(close,f)\n    bindRows={}','    HB.MenuStyle.CloseButton(close,f)\n    HB.WindowManager.Fixed(f,f.hbMenuName)\n    bindRows={}')
save("WeaponSets.lua",s)
s=read("LootPlanner.lua")
s=replace(s,'    frame=CreateFrame("Frame","HaploBoxLootPlannerHF26",UIParent)','    frame=CreateFrame("Frame","HaploBoxLootPlannerHF26",UIParent)\n    frame.hbMenuName="LootAdvisor"')
s=replace(s,'then frame:StartMoving() end\n    end)\n    top:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)','then HB.WindowManager.Begin(frame);frame:StartMoving() end\n    end)\n    top:SetScript("OnDragStop",function() frame:StopMovingOrSizing();HB.WindowManager.Finish(frame,true) end)')
s=replace(s,'        if HB.MenuStyle then HB.MenuStyle.LockButton(self,not HB.db.lootPlannerUnlocked) end\n    end)\n    ui.headerText=header','        if HB.MenuStyle then HB.MenuStyle.LockButton(self,not HB.db.lootPlannerUnlocked) end\n        if ui.sizeGrip then ui.sizeGrip:SetShown(HB.db.lootPlannerUnlocked==true) end\n    end)\n    ui.headerText=header')
s=replace(s,'    ui.sizeGrip:SetScript("OnDragStart",function()\n        if InCombatLockdown and InCombatLockdown() then return end','    ui.sizeGrip:SetScript("OnDragStart",function()\n        if not (HB.db and HB.db.lootPlannerUnlocked) or (InCombatLockdown and InCombatLockdown()) then return end\n        HB.WindowManager.Begin(frame)')
s=replace(s,'        ui.layout();refresh()\n    end\n    ui.sizeGrip:SetScript("OnDragStop",stopAdvisorResize)','        ui.layout();refresh();HB.WindowManager.Finish(frame,false)\n    end\n    ui.sizeGrip:SetScript("OnDragStop",stopAdvisorResize)')
s=replace(s,'    frame:SetScript("OnShow",function()\n        if HB.MenuStyle then HB.MenuStyle.LockButton(lock,not (HB.db and HB.db.lootPlannerUnlocked)) end','    HB.WindowManager.Native(frame,"LootAdvisor",lock)\n    frame:SetScript("OnShow",function()\n        ui.sizeGrip:SetShown(HB.db and HB.db.lootPlannerUnlocked==true)\n        if HB.MenuStyle then HB.MenuStyle.LockButton(lock,not (HB.db and HB.db.lootPlannerUnlocked)) end')
s=replace(s,'    if frame:IsShown() then frame:Hide() else frame:Show() end\nend\n-- HF26.20.13','    if frame:IsShown() then frame:Hide() else frame:Show();HB.WindowManager.Open(frame) end\nend\n-- HF26.20.13')
save("LootPlanner.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Window_Management_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_windows.lua"),str(addon)],check=True)
    for name,commit,path,args in [
        ("test_quick.lua",BASE_COMMIT,"distribution/jcdrbox-quick-menu/test_quick.lua",[str(addon)]),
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
        p.write_bytes(test)
        subprocess.run(["lua5.1",str(p),*args],check=True)
    for n in changes:
        if n in original and n.endswith(".lua"):
            old,new=original[n].decode(),changes[n].decode()
            for token in ["C_Timer.NewTicker","C_Timer.After",'SetAttribute("unit"',"HB.SendTeamMessage"]:
                assert new.count(token)==old.count(token),(n,token)
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),"new_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),"lua_5_1_syntax":"PASS","window_management_mock":"PASS","quick_menu_model_mock":"PASS","style_mock":"PASS","party_bars_mock":"PASS","party_header_geometry_mock":"PASS (updated header centerline assertion)","startup_mock":"PASS","macro_recovery_mock":"PASS","profession_sync_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
