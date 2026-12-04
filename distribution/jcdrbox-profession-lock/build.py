from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="ff19da43c6f606e391b5bc7b95b143df8a1a4f04"
BASE_PATH="distribution/jcdrbox-profession-class-colors/output/JCDRbox_JB26.3.61_Profession_Lock_Readability_TEST.zip"
BASE_SHA="c413377a6a155f755f0a40e5a2700c39623511986350470ea61635388fc2b224"
VERSION="JB26.3.62"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.61","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.61-TEST"','PG.VERSION = "JB26.3.62-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
m=sub(m,'''    head:SetHeight(30);head:EnableMouse(false);head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart",function()if M.Get().unlocked and not locked() then f:StartMoving() end end)
    head:SetScript("OnDragStop",function()f:StopMovingOrSizing();savePosition() end)
    f.head=head''','''    head:SetHeight(30);head:EnableMouse(false)
    f.head=head
    -- Drag zone and header actions are independent, with no overlap.
    local drag=CreateFrame("Frame",nil,f)
    drag:SetPoint("TOPLEFT",head,"TOPLEFT",0,0)
    drag:SetPoint("BOTTOMRIGHT",head,"BOTTOMRIGHT",-96,0)
    drag:SetFrameLevel((head:GetFrameLevel() or 0)+1)
    drag:EnableMouse(false);drag:RegisterForDrag("LeftButton")
    local dragging=false
    drag:SetScript("OnDragStart",function()
        if M.Get().unlocked and not locked() then
            f:StartMoving();dragging=true
        end
    end)
    local function stopDrag()
        if dragging then f:StopMovingOrSizing();dragging=false;savePosition() end
    end
    drag:SetScript("OnDragStop",stopDrag)
    f:HookScript("OnHide",stopDrag)
    f.drag=drag
    f.stopDrag=stopDrag''')
m=sub(m,'''        local b=CreateFrame("Button",nil,head,"UIPanelButtonTemplate")
        if style then style.HeaderSlot(b,head,slot) end
        b:SetScript("OnClick",fn);return b''','''        local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
        b:SetFrameLevel((head:GetFrameLevel() or 0)+2)
        b:EnableMouse(true)
        b:RegisterForClicks("LeftButtonUp")
        if style then style.HeaderSlot(b,head,slot) end
        b:SetScript("OnClick",fn);return b''')
m=sub(m,'''    f.head:EnableMouse(d.unlocked)
    if HB.MenuStyle then HB.MenuStyle.LockButton(f.lock,not d.unlocked) end''','''    if not d.unlocked or locked() then f.stopDrag() end
    f.drag:EnableMouse(d.unlocked and not locked())
    if HB.MenuStyle then HB.MenuStyle.LockButton(f.lock,not d.unlocked) end''')
m=sub(m,'''        for _,label in ipairs({r.name,r.value}) do
            label:SetTextColor(1,1,1)
            label:SetShadowColor(0,0,0,1)
            label:SetShadowOffset(1,-1)
            local font,size=label:GetFont()
            if font and type(size)=="number" then label:SetFont(font,size,"OUTLINE") end
        end''','''        -- Bright class colors remain intact; text rests on small, dark scrims.
        -- Overlay sublevel -1 keeps the scrim above the fill but below the labels.
        for _,label in ipairs({r.name,r.value}) do
            label:SetTextColor(1,1,1)
            label:SetShadowColor(0,0,0,1)
            label:SetShadowOffset(1,-1)
            local font,size=label:GetFont()
            if font and type(size)=="number" then label:SetFont(font,math.max(12,size),"OUTLINE") end
        end
        r.namePlate=r.bar:CreateTexture(nil,"OVERLAY",nil,-1)
        r.namePlate:SetColorTexture(.025,.045,.065,.82)
        r.namePlate:SetPoint("LEFT",r.name,"LEFT",-3,0)
        r.namePlate:SetHeight(16);r.namePlate:SetWidth(158)
        r.valuePlate=r.bar:CreateTexture(nil,"OVERLAY",nil,-1)
        r.valuePlate:SetColorTexture(.025,.045,.065,.82)
        r.valuePlate:SetPoint("RIGHT",r.value,"RIGHT",3,0)
        r.valuePlate:SetHeight(16);r.valuePlate:SetWidth(74)''')
m=sub(m,'''                r.value:SetText(a.skill.." / "..a.cap)
                r:Show()''','''                r.value:SetText(a.skill.." / "..a.cap)
                local nameW=call(r.name.GetStringWidth,r.name)
                local valueW=call(r.value.GetStringWidth,r.value)
                if num(nameW) then r.namePlate:SetWidth(math.max(8,math.min(158,nameW+6))) end
                if num(valueW) then r.valuePlate:SetWidth(math.max(8,math.min(78,valueW+6))) end
                r:Show()''')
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
    subprocess.run(["lua5.1",str(HERE/"test_lock.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-profession-class-colors","test_class_colors.lua"),("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-profession-progress","test_professions.lua"),("jcdrbox-mini-advanced","test_sync.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"profession_header_click_drag_lock_and_contrast_mock":"PASS","prior_regressions":"PASS",
"scope":"Separate title drag region from lock/collapse/close buttons; explicit click registration and frame levels. Dark local text scrims and font at least 12 preserve actual class fill. Original combat deferral, positions, ordering, data and sync retained.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
