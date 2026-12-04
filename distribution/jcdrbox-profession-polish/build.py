from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="4d91bbd6176f321a344eb14c7c011169e2a1d031"
BASE_PATH="distribution/jcdrbox-profession-sections/output/JCDRbox_JB26.3.65_Profession_Sections_TEST.zip"
BASE_SHA="9cf7a4ded031ab284a95b9ee66dbb243514882446722f84e516bcf4c241d56a5"
VERSION="JB26.3.66"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.65","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.65-TEST"','PG.VERSION = "JB26.3.66-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
m=sub(m,"secondaryCollapsed=d.secondaryCollapsed==true,","secondaryCollapsed=d.secondaryCollapsed==true,primaryCollapsed=d.primaryCollapsed==true,")
m=sub(m,'if r.sectionKind=="secondary" then M.Set("secondaryCollapsed",not M.Get().secondaryCollapsed) end','''if r.sectionKind=="secondary" then M.Set("secondaryCollapsed",not M.Get().secondaryCollapsed)
            elseif r.sectionKind=="primary" then M.Set("primaryCollapsed",not M.Get().primaryCollapsed) end''')
m=sub(m,'    for _,entry in ipairs(primary) do items[#items+1]=entry end','    if not d.primaryCollapsed then for _,entry in ipairs(primary) do items[#items+1]=entry end end')
m=sub(m,'''                r.section:SetText(isSecondary and ((d.secondaryCollapsed and "+  " or "-  ").."SECONDARY PROFESSIONS ("..a.count..")") or ("PRIMARY PROFESSIONS ("..a.count..")"))
                r.section:EnableMouse(isSecondary)
                if r.section.SetMouseClickEnabled then r.section:SetMouseClickEnabled(isSecondary) end''','''                local folded=isSecondary and d.secondaryCollapsed or (not isSecondary and d.primaryCollapsed)
                r.section:SetText((folded and "+  " or "-  ")..(isSecondary and "SECONDARY PROFESSIONS" or "PRIMARY PROFESSIONS").." ("..a.count..")")
                r.section:EnableMouse(true)
                if r.section.SetMouseClickEnabled then r.section:SetMouseClickEnabled(true) end''')
m=sub(m,'or key=="secondaryCollapsed" then','or key=="secondaryCollapsed" or key=="primaryCollapsed" then')
m=sub(m,'if key=="secondaryCollapsed" then scrollOffset=0 end','if key=="secondaryCollapsed" or key=="primaryCollapsed" then scrollOffset=0 end')
m=sub(m,'d.collapsed=false;d.secondaryCollapsed=false;','d.collapsed=false;d.secondaryCollapsed=false;d.primaryCollapsed=false;')
a=m.index('        r.bar=CreateFrame("StatusBar",nil,r)')
b=m.index('        -- Actual profession name is available on hover;',a)
m=m[:a]+'''        r.bar=CreateFrame("StatusBar",nil,r)
        r.bar:SetPoint("BOTTOMLEFT",r,"BOTTOMLEFT",24,0)
        r.bar:SetPoint("BOTTOMRIGHT",r,"BOTTOMRIGHT",0,0)
        r.bar:SetHeight(6)
        r.bar:SetStatusBarTexture("Interface\\\\Buttons\\\\WHITE8X8")
        local back=r.bar:CreateTexture(nil,"BACKGROUND");back:SetAllPoints();back:SetColorTexture(.12,.16,.20,.95)
        r.name=r:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.name:SetPoint("TOPLEFT",r,"TOPLEFT",24,0);r.name:SetWidth(154);r.name:SetJustifyH("LEFT");r.name:SetWordWrap(false)
        r.value=r:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.value:SetPoint("TOPRIGHT",r,"TOPRIGHT",0,0)
        for _,label in ipairs({r.name,r.value}) do
            label:SetTextColor(.94,.96,.98)
            label:SetShadowColor(0,0,0,0)
            local font,size=label:GetFont()
            if font and type(size)=="number" then label:SetFont(font,math.max(12,size),"") end
        end
'''+m[b:]
m=sub(m,'r.icon:Hide();r.bar:Hide()','r.icon:Hide();r.bar:Hide();r.name:Hide();r.value:Hide()')
m=sub(m,'r.section:Hide();r.icon:Show();r.bar:Show()','r.section:Hide();r.icon:Show();r.bar:Show();r.name:Show();r.value:Show()')
a=m.index('                local nameW=call(r.name.GetStringWidth,r.name)')
b=m.index('                r:Show()',a)
m=m[:a]+m[b:]
m=sub(m,'    f.body=body\n    f.status=', '''    f.body=body
    if HB.WindowManager and HB.WindowManager.ScaleControl then
        f.scaleControl=HB.WindowManager.ScaleControl(f,.65,1.5,function()return M.Get().scale end,
            function(v) return M.Set("scale",v) end,function()return not M.Get().unlocked end,8)
    end
    f.status=''')
m=sub(m,'    if d.collapsed then\n        f.body:Hide()\n        f:SetHeight(30)','''    local editing=d.unlocked and not locked()
    if f.scaleControl then f.scaleControl.Refresh() end
    local editHeight=editing and 24 or 0
    f.status:ClearAllPoints()
    f.status:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,7+editHeight)
    if d.collapsed then
        f.body:Hide()
        f:SetHeight(30+editHeight)''')
m=sub(m,'f:SetHeight(62+math.max(1,math.min(n,#items))*ROW)','f:SetHeight(62+math.max(1,math.min(n,#items))*ROW+editHeight)')
m=sub(m,'    local n=visibleCount(#items,d.scale)','    local n=visibleCount(#items+(d.unlocked and 1 or 0),d.scale)\n    if d.unlocked then n=math.max(1,n-1) end')
# Keep mouse routing explicit and apply saved position after scale/resize, except while dragging.
m=sub(m,'            f:StartMoving();dragging=true','            f:StartMoving();dragging=true;f.hbDragging=true')
m=sub(m,'f:StopMovingOrSizing();dragging=false','f:StopMovingOrSizing();dragging=false;f.hbDragging=false')
m=sub(m,'        d.scale=math.max(.65,math.min(1.5,v));position()','        if frame then savePosition() end\n        d.scale=math.max(.65,math.min(1.5,v));position()')
m=sub(m,'    f:Show()\n    rendering=false','    f:Show()\n    rendering=false')
# Remove redundant move command, retain reset as an emergency layout reset.
a=m.index('    elseif key=="move" then')
b=m.index('    else return false end',a)
m=m[:a]+m[b:]
m=sub(m,'key=="move" or key=="reset"','key=="reset"')
m=sub(m,'if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then position() end','if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then position() end')
save("ProfessionGuide/GatheringProgress.lua",m)
u=read("ProfessionGuide/UI.lua")
a=u.index('    local scaleText=text(main,"Progress scale:')
b=u.index('    function PG.RefreshProgressControls()',a)
u=u[:a]+'''    button(main,"Reset Progress Layout",12,-86,165,function()
        local m=HB.ProfessionProgress
        if m then m.Set("reset",true) end
    end)
'''+u[b:]
u=sub(u,'        lockProgress:SetText(p.unlocked and "Lock" or "Unlock")\n','')
u=sub(u,'        scaleText:SetText("Progress scale: "..math.floor(p.scale*100+.5).."%")\n','')
save("ProfessionGuide/UI.lua",u)
s=read("UISync.lua")
s=sub(s,"secondaryCollapsed=B(false),","secondaryCollapsed=B(false),primaryCollapsed=B(false),")
s=sub(s,'k=="collapsed" or k=="secondaryCollapsed"','k=="collapsed" or k=="secondaryCollapsed" or k=="primaryCollapsed"')
save("UISync.lua",s)
w=read("WindowManager.lua")
a=w.index('local function tooltip(button,title,body)')
w=w[:a]+(HERE/"ScaleControl.lua").read_text()+"\n"+w[a:]
a=w.index('    local grip=CreateFrame("Button",nil,f)',w.index('function W.Fixed'))
b=w.index('    local function refresh()',a)
w=w[:a]+'''    local control=W.ScaleControl(f,.35,1.5,function() return pref(id).scale or f:GetScale() end,
        function(v) return W.SetWindowScale(f,v) end,function() return isLocked(e) end,6)
'''+w[b:]
w=sub(w,'        grip:SetShown(not locked)','        control.Refresh()')
w=sub(w,'    tooltip(grip,"Window scale","Drag and release to resize the entire fixed-layout window.")\n','')
w=sub(w,'    f:HookScript("OnShow",refresh)\n    refresh()','    e.refresh=refresh\n    f:HookScript("OnShow",refresh)\n    refresh()')
w=sub(w,'    pref(e.id).docked=true -- every explicit opening starts docked','    -- Preserve an explicitly detached window and its saved position.')
w=sub(w,'    f:SetMovable(true)\n    drag:RegisterForDrag("LeftButton")','''    f:SetMovable(true);f:EnableMouse(true)
    drag:EnableMouse(true)
    if drag.SetMouseClickEnabled then drag:SetMouseClickEnabled(true) end
    lock=lock or nil
    drag:RegisterForDrag("LeftButton")''')
w=sub(w,'    local control=W.ScaleControl(f,.35,1.5','    lock:EnableMouse(true)\n    if lock.SetMouseClickEnabled then lock:SetMouseClickEnabled(true) end\n    lock:RegisterForClicks("LeftButtonUp")\n    local control=W.ScaleControl(f,.35,1.5')
w=sub(w,'    local old=lock:GetScript("OnClick")','''    local function nativeLocked()
        local s=lock._hbHeaderState
        return not (s and s.name=="lock-open")
    end
    local control=W.ScaleControl(f,.35,1.5,function() return pref(id).scale or f:GetScale() end,
        function(v) return W.SetWindowScale(f,v) end,nativeLocked,25)
    e.refresh=control.Refresh
    f:HookScript("OnShow",control.Refresh)
    local old=lock:GetScript("OnClick")''')
w=sub(w,'        if old then old(self,...) end','        if old then old(self,...) end\n        control.Refresh()')
w=sub(w,'    return e\nend\nfunction W.Begin(f)','    control.Refresh()\n    return e\nend\nfunction W.Begin(f)')
w=sub(w,'    W.Reflow()\nend\nlocal function isLocked(e)','    W.Reflow()\n    for _,entry in pairs(entries) do if entry.refresh then entry.refresh() end end\nend\nlocal function isLocked(e)')
w=sub(w,'if event=="PLAYER_REGEN_ENABLED" then W.Reflow() else W.RefreshViewport() end','if event=="PLAYER_REGEN_ENABLED" then W.Reflow();for _,e in pairs(entries) do if e.refresh then e.refresh() end end else W.RefreshViewport() end')
save("WindowManager.lua",w)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Polish_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_polish.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"profession_sections_scale_shared_window_mock":"PASS","prior_regressions":"PASS",
"scope":"Both profession sections independently collapsible; clean text above class-colored progress fill; shared unlock-only scale slider for Profession Progress, WindowManager.Fixed and Native windows, native resize handles preserved. Remove redundant Advisor move/unlock/scale controls; retain reset. Detached window position retained. Combat guarded; independent HUD overlays not modified.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
