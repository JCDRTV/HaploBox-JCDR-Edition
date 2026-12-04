from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="0e158b6c42842a39865b7eba469d8b5cd31d16e0"
BASE_PATH="distribution/jcdrbox-profession-move/output/JCDRbox_JB26.3.64_Profession_Move_TEST.zip"
BASE_SHA="be8080b7228b8e02b7a37131bd4ed2118ce2f7ab28e496ea89fd79f2300d1708"
VERSION="JB26.3.65"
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
save("HaploBox.toc",sub(read("HaploBox.toc"),"## Version: JB26.3.64","## Version: "+VERSION))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.64-TEST"','PG.VERSION = "JB26.3.65-TEST"'))
m=read("ProfessionGuide/GatheringProgress.lua")
m=sub(m,"collapsed=d.collapsed==true,","collapsed=d.collapsed==true,secondaryCollapsed=d.secondaryCollapsed==true,")
m=sub(m,"    local out,waiting={},0\n    if not M.Eligible()","    local out,waiting={},0\n    local secondaryRows={}\n    if not M.Eligible()")
m=sub(m,'''                out[#out+1]={guid=m.guid,name=m.name,code=code,profession=prof.name,icon=prof.icon,
                    skill=s.skill,cap=s.cap,status=rec.status,color=color}''','''                local secondary=PG.SECONDARY[code]==true
                local target=secondary and secondaryRows or out
                target[#target+1]={guid=m.guid,name=m.name,code=code,profession=prof.name,icon=prof.icon,
                    skill=s.skill,cap=s.cap,status=rec.status,color=color,secondary=secondary}''')
m=sub(m,"    return out,waiting\nend\n\nlocal frame,rows","    for _,row in ipairs(secondaryRows) do out[#out+1]=row end\n    return out,waiting\nend\n\nlocal frame,rows")
m=sub(m,'''        r:Hide();rows[i]=r''','''        local section=CreateFrame("Button",nil,r,"UIPanelButtonTemplate")
        section:SetAllPoints(r)
        section:RegisterForClicks("LeftButtonUp")
        if HB.MenuStyle then HB.MenuStyle.Button(section,"neutral") end
        section:SetScript("OnClick",function()
            if r.sectionKind=="secondary" then M.Set("secondaryCollapsed",not M.Get().secondaryCollapsed) end
        end)
        section:Hide();r.section=section
        r:Hide();rows[i]=r''')
m=sub(m,'''    local n=visibleCount(#entries,d.scale)
    scrollOffset=math.max(0,math.min(scrollOffset,math.max(0,#entries-n)))''','''    local skillCount=#entries
    local primary,secondary={},{}
    for _,entry in ipairs(entries) do
        local dest=entry.secondary and secondary or primary
        dest[#dest+1]=entry
    end
    local items={{section="primary",count=#primary}}
    for _,entry in ipairs(primary) do items[#items+1]=entry end
    items[#items+1]={section="secondary",count=#secondary}
    if not d.secondaryCollapsed then
        for _,entry in ipairs(secondary) do items[#items+1]=entry end
    end
    local n=visibleCount(#items,d.scale)
    scrollOffset=math.max(0,math.min(scrollOffset,math.max(0,#items-n)))''')
m=sub(m,'''            local a=i<=n and entries[i+scrollOffset] or nil
            r.entry=a
            if a then
                r.icon:SetTexture(a.icon)''','''            local a=i<=n and items[i+scrollOffset] or nil
            r.entry=a and not a.section and a or nil
            r.sectionKind=a and a.section or nil
            if a and a.section then
                r.icon:Hide();r.bar:Hide()
                local isSecondary=a.section=="secondary"
                r.section:SetText(isSecondary and ((d.secondaryCollapsed and "+  " or "-  ").."SECONDARY PROFESSIONS ("..a.count..")") or ("PRIMARY PROFESSIONS ("..a.count..")"))
                r.section:EnableMouse(isSecondary)
                if r.section.SetMouseClickEnabled then r.section:SetMouseClickEnabled(isSecondary) end
                r.section:Show();r:Show()
            elseif a then
                r.section:Hide();r.icon:Show();r.bar:Show()
                r.icon:SetTexture(a.icon)''')
m=sub(m,'''            else r:Hide() end
        end
        f:SetHeight(62+math.max(1,math.min(n,#entries))*ROW)
        if #entries==0 then''','''            else r.section:Hide();r:Hide() end
        end
        f:SetHeight(62+math.max(1,math.min(n,#items))*ROW)
        if skillCount==0 then''')
m=sub(m,'''            if #entries>n then state=(scrollOffset+1).."-"..math.min(#entries,scrollOffset+n).."/"..#entries.." | "..state end''','''            if #items>n then state=(scrollOffset+1).."-"..math.min(#items,scrollOffset+n).."/"..#items.." | "..state end''')
m=sub(m,'''if key=="enabled" or key=="unlocked" or key=="collapsed" then''','''if key=="enabled" or key=="unlocked" or key=="collapsed" or key=="secondaryCollapsed" then''')
m=sub(m,'''        if key=="enabled" then d.open=v else d[key]=v end''','''        if key=="enabled" then d.open=v else d[key]=v end
        if key=="secondaryCollapsed" then scrollOffset=0 end''')
m=sub(m,'''d.x=nil;d.y=nil;d.scale=1;d.collapsed=false;d.unlocked=true;position()''','''d.x=nil;d.y=nil;d.scale=1;d.collapsed=false;d.secondaryCollapsed=false;d.unlocked=true;scrollOffset=0;position()''')
save("ProfessionGuide/GatheringProgress.lua",m)
s=read("UISync.lua")
s=sub(s,"M={enabled=B(true),unlocked=B(false),collapsed=B(false),","M={enabled=B(true),unlocked=B(false),collapsed=B(false),secondaryCollapsed=B(false),")
s=sub(s,'if s=="M" and k=="collapsed" then result.M.collapsed=false','if s=="M" and (k=="collapsed" or k=="secondaryCollapsed") then result.M[k]=false')
save("UISync.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Profession_Sections_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sections.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_icons.lua"),("jcdrbox-mini-visual-fix","test_advanced.lua"),("jcdrbox-mini-visual-fix","test_mask.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"profession_sections_order_collapse_mock":"PASS","prior_regressions":"PASS",
"scope":"All primary professions in team order followed by all secondary professions in team order; independent collapsible secondary heading, saved per character and included in UI layout sync, backward compatible v3 decode. Same class colors, scroll, local visibility, movement, live data subscription and whole-window collapse.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
