from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="7e575f758ef9f90f14f7622d7e97731b9996db83"
BASE_PATH="distribution/jcdrbox-party-bars/output/JCDRbox_JB26.3.29_Party_Bars_TEST.zip"
BASE_SHA="eadef63ef5cf605f88ff82320a445984606a87594af75452e6248fc30a273fca"
VERSION="JB26.3.30"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.29","## Version: "+VERSION))
# Original monochrome 32x32 BGRA TGA icons, alpha-antialiased using 4x sampling.
# Same 3.2px stroke and 5px exterior clearance across the set.
def segment(x,y,a,b):
    vx,vy=b[0]-a[0],b[1]-a[1]
    t=max(0,min(1,((x-a[0])*vx+(y-a[1])*vy)/(vx*vx+vy*vy)))
    return math.hypot(x-a[0]-t*vx,y-a[1]-t*vy)
def path(*p):return list(zip(p,p[1:]))
body=path((7,14),(25,14),(25,26),(7,26),(7,14))
closed=body+path((11,14),(11,10),(12,7),(15,5),(18,5),(21,8),(21,14))+path((16,19),(16,22))
opened=body+path((11,14),(11,10),(12,7),(15,5),(18,5),(21,8),(21,10))+path((16,19),(16,22))
grid=[]
for x in (6,18):
    for y in (6,18):
        grid+=path((x,y),(x+8,y),(x+8,y+8),(x,y+8),(x,y))
activegrid=grid+path((8,10),(12,10))+path((20,22),(24,22))
icons={"lock-closed":closed,"lock-open":opened,"quick-closed":grid,"quick-open":activegrid,"close":path((8,8),(24,24))+path((24,8),(8,24))}
for name,lines in icons.items():
    header=struct.pack("<BBBHHBHHHHBB",0,0,2,0,0,0,0,0,32,32,32,0x28)
    pixels=bytearray()
    for y in range(32):
        for x in range(32):
            alpha=round(255*sum(min(segment(x+(sx+.5)/4,y+(sy+.5)/4,a,b) for a,b in lines)<=1.6 for sx in range(4) for sy in range(4))/16)
            pixels.extend((255,255,255,alpha))
    changes["HaploBox/Media/jcdr-header-"+name+".tga"]=header+pixels
s=read("MenuStyle.lua")
s=replace(s,"local function paint(texture,c)","Style.HEADER_HEIGHT=30\nStyle.HEADER_BUTTON=24\nStyle.HEADER_GAP=6\nStyle.HEADER_INSET=6\nStyle.titleColor={.396,.851,1}\nlocal function paint(texture,c)")
s=replace(s,"head:SetHeight(headerHeight or 30);paint(head,Style.colors.header)","head:SetHeight(headerHeight==1 and 1 or Style.HEADER_HEIGHT);paint(head,Style.colors.header)")
s=block(s,"function Style.LockButton(button,locked)","function Style.Tooltip(button,title,body)",'''local iconRoot="Interface\\\\AddOns\\\\HaploBox\\\\Media\\\\jcdr-header-"
function Style.HeaderTitle(label,parent)
    if not label then return end
    label:ClearAllPoints()
    label:SetPoint("LEFT",parent,"TOPLEFT",12,-Style.HEADER_HEIGHT/2)
    label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE")
    if STANDARD_TEXT_FONT then label:SetFont(STANDARD_TEXT_FONT,11,"OUTLINE") end
    label:SetTextColor(unpack(Style.titleColor))
end
function Style.HeaderSlot(button,parent,slot)
    button:ClearAllPoints()
    button:SetSize(Style.HEADER_BUTTON,Style.HEADER_BUTTON)
    button:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-Style.HEADER_INSET-(slot-1)*(Style.HEADER_BUTTON+Style.HEADER_GAP),-3)
end
local function refreshIcon(button)
    local icon=button._hbHeaderIcon
    local state=button._hbHeaderState
    if not icon or not state then return end
    if button.IsEnabled and not button:IsEnabled() then icon:SetVertexColor(.42,.48,.54,1)
    elseif button._hbHeaderHover then icon:SetVertexColor(1,1,1,1)
    elseif state.active then icon:SetVertexColor(.396,.851,1,1)
    else icon:SetVertexColor(.863,.910,.945,1) end
end
function Style.HeaderIcon(button,name,active)
    if not button then return end
    if not button._hbHeaderIcon then
        local icon=button:CreateTexture(nil,"ARTWORK")
        icon:SetSize(18,18);icon:SetPoint("CENTER")
        button._hbHeaderIcon=icon
        if button.HookScript then
            button:HookScript("OnEnter",function(self) self._hbHeaderHover=true;refreshIcon(self) end)
            button:HookScript("OnLeave",function(self) self._hbHeaderHover=false;refreshIcon(self) end)
            button:HookScript("OnEnable",refreshIcon)
            button:HookScript("OnDisable",refreshIcon)
        end
        if button.SetText then button:SetText("") end
        Style.Button(button,"neutral")
    end
    local old=button._hbHeaderState
    if not old or old.name~=name or old.active~=not not active then
        button._hbHeaderState={name=name,active=not not active}
        button._hbHeaderIcon:SetTexture(iconRoot..name..".tga")
        refreshIcon(button)
    end
end
function Style.LockButton(button,locked)
    Style.HeaderIcon(button,locked and "lock-closed" or "lock-open",not locked)
end
function Style.CloseButton(button,parent)
    Style.HeaderIcon(button,"close",false)
    if parent then Style.HeaderSlot(button,parent,1) end
end
function Style.QuickButton(button,open)
    Style.HeaderIcon(button,open and "quick-open" or "quick-closed",open)
end
''')
save("MenuStyle.lua",s)
s=read("ManagementUI.lua")
s=replace(s,'    text(frame,"JCDRbox | Management",12,-9,500,accent)','    local title=text(frame,"JCDRbox | Management",12,-9,500,accent)\n    HB.MenuStyle.HeaderTitle(title,frame)')
s=replace(s,'    frame.close=button(frame,"X",650,-3,30,function() frame:Hide() end)','    frame.close=button(frame,"X",650,-3,30,function() frame:Hide() end)\n    HB.MenuStyle.CloseButton(frame.close,frame)')
s=replace(s,'        frame.lock:SetText(locked and "Unlock" or "Lock")','        HB.MenuStyle.LockButton(frame.lock,locked)')
s=replace(s,'    if frame.SetResizeBounds then','    HB.MenuStyle.HeaderSlot(frame.lock,frame,2)\n    if frame.SetResizeBounds then')
s=replace(s,'        place(frame.close,frame,w-40,-3);place(frame.lock,frame,w-116,-3)','        HB.MenuStyle.HeaderSlot(frame.close,frame,1);HB.MenuStyle.HeaderSlot(frame.lock,frame,2)')
save("ManagementUI.lua",s)
s=read("ProfessionGuide/UI.lua")
s=replace(s,'    text(f,title,12,-9,w-60,accent)\n    button(f,"X",w-40,-3,30,function() f:Hide() end)','    HB.MenuStyle.HeaderTitle(text(f,title,12,-9,w-60,accent),f)\n    HB.MenuStyle.CloseButton(button(f,"X",w-40,-3,30,function() f:Hide() end),f)')
save("ProfessionGuide/UI.lua",s)
s=read("TeamManagement.lua")
s=replace(s,'    font(frame,"TEAM MANAGEMENT",14,-9,500):SetTextColor(0.396,0.851,1)\n    button(frame,"X",610,-3,30,function() frame:Hide() end)','    HB.MenuStyle.HeaderTitle(font(frame,"TEAM MANAGEMENT",14,-9,500),frame)\n    HB.MenuStyle.CloseButton(button(frame,"X",610,-3,30,function() frame:Hide() end),frame)')
save("TeamManagement.lua",s)
s=read("ConfigUI.lua")
s=replace(s,'    head:SetHeight(29);head:EnableMouse(true)','    head:SetHeight(HB.MenuStyle.HEADER_HEIGHT);head:EnableMouse(true)')
s=replace(s,'    heading:SetTextColor(0.396,0.851,1)','    HB.MenuStyle.HeaderTitle(heading,head)')
s=replace(s,'    close:SetSize(28,20)','    HB.MenuStyle.CloseButton(close,head)')
s=replace(s,'    lock:SetSize(27,20)','    HB.MenuStyle.HeaderSlot(lock,head,2)')
save("ConfigUI.lua",s)
s=read("Options.lua")
s=replace(s,'    title:SetTextColor(0.396,0.851,1)','    HB.MenuStyle.HeaderTitle(title,frame)')
s=replace(s,"    if HB.MenuStyle then HB.MenuStyle.Button(close,'blue') end","    HB.MenuStyle.CloseButton(close,frame)")
save("Options.lua",s)
s=read("MacroLibrary.lua")
s=replace(s,'    heading:SetTextColor(0.396,0.851,1)','    HB.MenuStyle.HeaderTitle(heading,panel)')
s=replace(s,'    panel.closeButton=close','    HB.MenuStyle.CloseButton(close,panel)\n    panel.closeButton=close')
s=replace(s,'    panel:HookScript("OnShow",function()','    HB.MenuStyle.HeaderSlot(lock,panel,2)\n    panel:HookScript("OnShow",function()')
s=replace(s,'    bindingHeading:SetTextColor(0.396,0.851,1)\n    namedButton(bindingWindow,"X",634,-7,30,22,function() bindingWindow:Hide() end)','    HB.MenuStyle.HeaderTitle(bindingHeading,bindingWindow)\n    HB.MenuStyle.CloseButton(namedButton(bindingWindow,"X",634,-7,30,22,function() bindingWindow:Hide() end),bindingWindow)')
s=replace(s,'    bindingWindow:HookScript("OnShow",function()','    HB.MenuStyle.HeaderSlot(bindingLock,bindingWindow,2)\n    bindingWindow:HookScript("OnShow",function()')
# Preserve repair action and give it room before the two header icons.
save("MacroLibrary.lua",s)
s=read("LootPlanner.lua")
s=replace(s,'    top:SetPoint("TOPLEFT");top:SetPoint("TOPRIGHT");top:SetHeight(29)','    top:SetPoint("TOPLEFT");top:SetPoint("TOPRIGHT");top:SetHeight(HB.MenuStyle.HEADER_HEIGHT)')
s=replace(s,'    header:SetTextColor(0.396,0.851,1)\n    local close=button(top,"X",1140,-4,27,21,function() frame:Hide() end)','    HB.MenuStyle.HeaderTitle(header,top)\n    local close=button(top,"X",1140,-4,27,21,function() frame:Hide() end)\n    HB.MenuStyle.CloseButton(close,top)')
s=replace(s,'    ui.closeButton=close;ui.lockButton=lock','    HB.MenuStyle.HeaderSlot(lock,top,2)\n    ui.closeButton=close;ui.lockButton=lock')
s=replace(s,'        ui.closeButton:ClearAllPoints()\n        ui.closeButton:SetPoint("TOPRIGHT",top,"TOPRIGHT",-8,-4)\n        ui.lockButton:ClearAllPoints()\n        ui.lockButton:SetPoint("TOPRIGHT",top,"TOPRIGHT",-40,-4)','        HB.MenuStyle.HeaderSlot(ui.closeButton,top,1)\n        HB.MenuStyle.HeaderSlot(ui.lockButton,top,2)')
# Run header contains timer / pause / collapse; keep all existing action anchors.
s=replace(s,'    titleBar:SetPoint("TOPLEFT");titleBar:SetPoint("TOPRIGHT");titleBar:SetHeight(32)','    titleBar:SetPoint("TOPLEFT");titleBar:SetPoint("TOPRIGHT");titleBar:SetHeight(HB.MenuStyle.HEADER_HEIGHT)')
s=replace(s,'    runHeaderText=label(titleBar,"DUNGEON RUN",9,-9,165,true)','    runHeaderText=label(titleBar,"DUNGEON RUN",9,-9,165,true)\n    HB.MenuStyle.HeaderTitle(runHeaderText,titleBar)')
s=replace(s,'    runRows.closeButton=button(titleBar,"X",516,-4,24,23,function() runFrame:Hide() end)','    runRows.closeButton=button(titleBar,"X",516,-4,24,23,function() runFrame:Hide() end)\n    HB.MenuStyle.HeaderIcon(runRows.closeButton,"close",false)')
save("LootPlanner.lua",s)
s=read("WeaponSets.lua")
s=replace(s,'    title:SetTextColor(0.396,0.851,1)\n    local close=CreateFrame','    HB.MenuStyle.HeaderTitle(title,f)\n    local close=CreateFrame')
s=replace(s,'    close:SetText("X");close:SetScript("OnClick",function()f:Hide()end)','    close:SetText("X");close:SetScript("OnClick",function()f:Hide()end)\n    HB.MenuStyle.CloseButton(close,f)')
save("WeaponSets.lua",s)
s=read("ControlBar.lua")
s=replace(s,'local gear,headline,quickBadges,menuSectionLabels,quickHeader,quickLockButton,quickRows','local gear,headline,quickBadges,menuSectionLabels,quickHeader,quickLockButton,quickRows\nlocal partyLockButton')
s=replace(s,'    header:SetHeight(24)','    header:SetHeight(HB.MenuStyle.HEADER_HEIGHT)')
s=replace(s,'    header.label:SetPoint("LEFT",header,"LEFT",6,0)','    HB.MenuStyle.HeaderTitle(header.label,header)')
s=block(s,'    gear:SetSize(26,24)','    gear:SetScript("OnClick",function()', '''    gear:SetFrameLevel(panel:GetFrameLevel()+25)
    gear:EnableMouse(true)
    HB.MenuStyle.HeaderSlot(gear,panel,2)
    HB.MenuStyle.QuickButton(gear,HB.db.controlsOpen)
    partyLockButton=CreateFrame("Button",nil,panel)
    partyLockButton:SetFrameLevel(panel:GetFrameLevel()+25)
    HB.MenuStyle.HeaderSlot(partyLockButton,panel,1)
    HB.MenuStyle.LockButton(partyLockButton,HB.db.teamLocked)
    partyLockButton:SetScript("OnClick",function()
        if InCombatLockdown and InCombatLockdown() then return end
        if HB.SetTeamFrameLocked then HB.SetTeamFrameLocked(not HB.db.teamLocked) end
        HB.MenuStyle.LockButton(partyLockButton,HB.db.teamLocked)
    end)
    HB.MenuStyle.Tooltip(partyLockButton,"Party Frame lock","Lock or unlock the existing drag and resize controls.")
''')
s=replace(s,'    quickHeader:SetHeight(26)','    quickHeader:SetHeight(HB.MenuStyle.HEADER_HEIGHT)')
s=replace(s,'    quickLockButton:SetSize(24,20)\n    quickLockButton:SetPoint("RIGHT",quickHeader,"RIGHT",-34,0)','    HB.MenuStyle.HeaderSlot(quickLockButton,quickHeader,2)')
s=replace(s,'    optionsGear:SetSize(24,20)\n    optionsGear:SetPoint("RIGHT",quickHeader,"RIGHT",-64,0)','    HB.MenuStyle.HeaderSlot(optionsGear,quickHeader,3)')
s=replace(s,'    close:SetSize(24,20);close:SetPoint("TOPRIGHT",quickHeader,"TOPRIGHT",-6,-3)\n    close:SetText("X")\n    if HB.MenuStyle then HB.MenuStyle.Button(close,"blue") end','    HB.MenuStyle.CloseButton(close,quickHeader)')
s=replace(s,'    panel:SetSize(headerW,24) -- slightly taller, fixed across menu toggles','    panel:SetSize(headerW,HB.MenuStyle.HEADER_HEIGHT) -- uniform titlebar')
s=replace(s,'b:SetPoint("RIGHT",panel,"RIGHT",-(24+(5-i)*23),0)','b:SetPoint("RIGHT",panel,"RIGHT",-(66+(5-i)*23),0)')
s=replace(s,'headline:SetPoint("TOPLEFT",flyout,"TOPLEFT",10,-8)','HB.MenuStyle.HeaderTitle(headline,flyout)')
s=replace(s,'    gear.icon:SetVertexColor(HB.db.controlsOpen and 0.4 or 0.9,\n        HB.db.controlsOpen and 0.95 or 0.9,0.48)','    HB.MenuStyle.QuickButton(gear,HB.db.controlsOpen)\n    HB.MenuStyle.LockButton(partyLockButton,HB.db.teamLocked)')
s=replace(s,'HB.LayoutPartyResourceColumns(header,summaryGold,summaryBags,summaryBagIcon,width,-12)','HB.LayoutPartyResourceColumns(header,summaryGold,summaryBags,summaryBagIcon,width,-HB.MenuStyle.HEADER_HEIGHT/2)')
# Keep header separator aligned to its new height, no docking or panel movement change.
s=replace(s,'trim:SetPoint("TOPLEFT",flyout,"TOPLEFT",4,-26)','trim:SetPoint("TOPLEFT",flyout,"TOPLEFT",4,-HB.MenuStyle.HEADER_HEIGHT)')
s=replace(s,'trim:SetPoint("TOPRIGHT",flyout,"TOPRIGHT",-4,-26)','trim:SetPoint("TOPRIGHT",flyout,"TOPRIGHT",-4,-HB.MenuStyle.HEADER_HEIGHT)')
save("ControlBar.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Management_Style_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_style.lua"),str(addon)],check=True)
    for n in icons:
        data=z.read("HaploBox/Media/jcdr-header-"+n+".tga")
        assert len(data)==18+32*32*4 and struct.unpack("<HHBB",data[12:18])==(32,32,32,0x28)
        a=data[21::4];assert 0 in a and 255 in a and any(0<x<255 for x in a)
    assert len({z.read("HaploBox/Media/jcdr-header-"+n+".tga") for n in icons})==5
    for name,commit,path,args in [
        ("test_bars.lua",BASE_COMMIT,"distribution/jcdrbox-party-bars/test_bars.lua",[str(addon)]),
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
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),"new_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),"lua_5_1_syntax":"PASS","style_mock":"PASS","tga_alpha_format":"PASS","party_bars_mock":"PASS","party_header_geometry_mock":"PASS (updated header centerline assertion)","startup_mock":"PASS","macro_recovery_mock":"PASS","profession_sync_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
