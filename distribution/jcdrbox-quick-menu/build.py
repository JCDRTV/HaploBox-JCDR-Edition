from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,struct,math,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="657d747771fff73eca4284adc3a45ba9d8d0fd62"
BASE_PATH="distribution/jcdrbox-management-style/output/JCDRbox_JB26.3.30_Management_Style_TEST.zip"
BASE_SHA="c51763437e8e5451355fea3a958e986c7477a53473c3e4a6c2d36119d48a0230"
VERSION="JB26.3.31"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.30","## Version: "+VERSION))

# Seven independent category icons in the established transparent 32px format.
def segment(x,y,a,b):
    vx,vy=b[0]-a[0],b[1]-a[1]
    t=max(0,min(1,((x-a[0])*vx+(y-a[1])*vy)/(vx*vx+vy*vy)))
    return math.hypot(x-a[0]-t*vx,y-a[1]-t*vy)
def path(*p):return list(zip(p,p[1:]))
icons={
 "play":path((8,5),(26,16),(8,27),(8,5)),
 "team":path((7,25),(7,19),(11,16),(21,16),(25,19),(25,25))+path((12,10),(12,6),(16,4),(20,6),(20,10),(16,13),(12,10)),
 "pawn":path((16,4),(26,8),(25,18),(22,24),(16,28),(10,24),(7,18),(6,8),(16,4)),
 "loot":path((5,11),(16,5),(27,11),(27,23),(16,28),(5,23),(5,11))+path((5,11),(16,17),(27,11))+path((16,17),(16,28)),
 "profession":path((6,26),(18,14),(13,9),(18,4),(28,14),(23,19),(18,14)),
 "macro":path((5,8),(27,8),(27,24),(5,24),(5,8))+path((10,13),(12,13))+path((16,13),(18,13))+path((22,13),(24,13))+path((10,19),(22,19)),
 "layout":path((5,5),(27,5),(27,27),(5,27),(5,5))+path((5,12),(27,12))+path((15,12),(15,27)),
}
for name,lines in icons.items():
    header=struct.pack("<BBBHHBHHHHBB",0,0,2,0,0,0,0,0,32,32,32,0x28)
    pixels=bytearray()
    for y in range(32):
        for x in range(32):
            alpha=round(255*sum(min(segment(x+(sx+.5)/4,y+(sy+.5)/4,a,b) for a,b in lines)<=1.6 for sx in range(4) for sy in range(4))/16)
            pixels.extend((255,255,255,alpha))
    changes["HaploBox/Media/jcdr-menu-"+name+".tga"]=header+pixels
s=read("ControlBar.lua")
s=replace(s,"local partyLockButton","local partyLockButton\nlocal quickScroll,quickBody")
s=replace(s,"local function screenCoords()",'''-- Quick menu model; stable keys keep category choices across sessions.
local menuSections={
    {"play","PLAY MODES",{{"Box Mode",{19}},{"Follow Mode",{1,2}}}},
    {"team","TEAM MANAGEMENT",{{"Management",{33}},{"Party",{7,8}},{"Loot Mode",{5}},{"Quest Sharing",{4}},{"Auto Repair",{10}},{"Auto Sell",{11}},{"Forward Whispers",{35}},{"Team Taxi",{36}}}},
    {"pawn","PARTY PAWN",{{"Pawn",{34}},{"Weapon Sets",{31}}}},
    {"loot","LOOT ADVISOR",{{"Dungeon Advisor",{30}},{"Crafting Advisor",{37}},{"Quest Advisor",{38}},{"Faction Advisor",{39}}}},
    {"profession","PROFESSION ADVISOR",{{"Overview",{32}}}},
    {"macro","MACROS & KEYBINDS",{{"Macro Spell Book",{21}},{"Keybindings",{23}}}},
    {"layout","UI LAYOUT",{{"UI Config",{24}}}},
}
local function collapsed(key)
    local choices=HB.db.quickMenuCollapsed
    if type(choices)=="table" and choices[key]~=nil then return choices[key]==true end
    return key~="play" and key~="team"
end
local function toggleCategory(key)
    local old=collapsed(key)
    if type(HB.db.quickMenuCollapsed)~="table" then HB.db.quickMenuCollapsed={} end
    HB.db.quickMenuCollapsed[key]=not old
end
-- Use Pawn's own registered /pawn command, never an equipment scanner.
local function pawnCommand()
    if type(SlashCmdList)~="table" then return end
    for key,fn in pairs(SlashCmdList) do
        if type(fn)=="function" then
            for i=1,20 do
                local alias=_G["SLASH_"..key..i]
                if not alias then break end
                if type(alias)=="string" and alias:lower()=="/pawn" then return fn end
            end
        end
    end
end
local function screenCoords()''')
s=replace(s,'    mkButton(1,"DIRECT",function() HB.SetFollowMode("direct") end)', '''    mkButton(34,"Pawn",function()
        local command=pawnCommand()
        if command then command("") end
    end)
    mkButton(35,"Forward Whispers",function()
        local a4=HaploBoxA4
        if a4 and a4.db then
            a4.db.whisperForward=not a4.db.whisperForward
            HB.RefreshControls()
        end
    end)
    for _,idx in ipairs({36,37,38,39}) do
        mkButton(idx,"PLANNED",function() end):Disable()
        HB.MenuStyle.Tooltip(buttons[idx],"Planned","This module is not implemented yet.")
    end
    buttons[34]:SetEnabled(false)
    HB.MenuStyle.Tooltip(buttons[34],"Pawn","Opens Pawn through its own /pawn command when loaded.")
    HB.MenuStyle.Tooltip(buttons[35],"Forward Whispers","Opt-in: forward private incoming whispers using the existing trusted-leader feature.")
    mkButton(1,"DIRECT",function() HB.SetFollowMode("direct") end)''')
s=block(s,'    local bw=math.floor((menuW-14)/2)','    HB.PositionQuickSettings(false)\nend\nfunction HB.RefreshControls()', '''    -- Layout only: never reposition the Party Frame or reset a saved position.
    if not headline then
        headline=font(quickHeader,"JCDRbox | Quick Menu")
        HB.MenuStyle.HeaderTitle(headline,quickHeader)
        headline:SetWidth(menuW-110)
        quickScroll=CreateFrame("ScrollFrame",nil,flyout)
        quickScroll:SetPoint("TOPLEFT",flyout,"TOPLEFT",4,-HB.MenuStyle.HEADER_HEIGHT-4)
        quickScroll:SetPoint("BOTTOMRIGHT",flyout,"BOTTOMRIGHT",-4,4)
        quickScroll:EnableMouseWheel(true)
        quickBody=CreateFrame("Frame",nil,quickScroll)
        quickScroll:SetScrollChild(quickBody)
        quickScroll:SetScript("OnMouseWheel",function(self,delta)
            self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*46)))
        end)
        menuSectionLabels={}
        for index,section in ipairs(menuSections) do
            local key=section[1]
            local h=CreateFrame("Button",nil,quickBody)
            h.surface=h:CreateTexture(nil,"BACKGROUND");h.surface:SetAllPoints()
            h.surface:SetColorTexture(.08,.19,.27,.98)
            local icon=h:CreateTexture(nil,"ARTWORK")
            icon:SetSize(16,16);icon:SetPoint("LEFT",h,"LEFT",8,0)
            icon:SetTexture(media.."jcdr-menu-"..key..".tga")
            icon:SetVertexColor(.396,.851,1)
            local title=font(h,section[2]);title:SetPoint("LEFT",icon,"RIGHT",7,0)
            title:SetTextColor(.396,.851,1)
            local arrow=font(h,"");arrow:SetPoint("RIGHT",h,"RIGHT",-9,0)
            h:SetHighlightTexture("Interface\\\\Buttons\\\\UI-Listbox-Highlight2","ADD")
            h:SetScript("OnClick",function()
                if InCombatLockdown and InCombatLockdown() then return end
                toggleCategory(key)
                HB.UpdateControlSize(nativeParent)
            end)
            menuSectionLabels[index]={button=h,arrow=arrow}
        end
    end
    local bodyW=menuW-8
    headline:SetWidth(menuW-110)
    local neededRows=0
    for _,section in ipairs(menuSections) do
        if not collapsed(section[1]) then neededRows=neededRows+#section[3] end
    end
    quickRows=quickRows or {}
    for i=#quickRows+1,neededRows do
        local bg=quickBody:CreateTexture(nil,"BACKGROUND")
        bg:SetColorTexture(.063,.137,.196,(i%2==0) and .92 or .75)
        local rowLabel=font(quickBody,"")
        rowLabel:SetTextColor(.863,.910,.945)
        if STANDARD_TEXT_FONT then rowLabel:SetFont(STANDARD_TEXT_FONT,11,"OUTLINE") end
        quickRows[i]={bg=bg,label=rowLabel}
    end
    for i,row in ipairs(quickRows) do
        row.bg:SetShown(i<=neededRows);row.label:SetShown(i<=neededRows)
    end
    for _,b in pairs(buttons) do
        b:Hide()
        if b.glyph then b.glyph:Hide() end
        if b.glyph2 then b.glyph2:Hide() end
    end
    local y,rowN=0,0
    local actionWidth=144
    local actionLeft=bodyW-actionWidth-8
    for secN,section in ipairs(menuSections) do
        local ui=menuSectionLabels[secN]
        ui.button:ClearAllPoints()
        ui.button:SetPoint("TOPLEFT",quickBody,"TOPLEFT",3,-y)
        ui.button:SetSize(bodyW-6,23)
        local closed=collapsed(section[1])
        ui.arrow:SetText(closed and "+" or "-")
        y=y+25
        if not closed then
            for _,def in ipairs(section[3]) do
                rowN=rowN+1
                local row=quickRows[rowN]
                row.bg:ClearAllPoints()
                row.bg:SetPoint("TOPLEFT",quickBody,"TOPLEFT",3,-y)
                row.bg:SetSize(bodyW-6,22)
                row.label:SetText(def[1]);row.label:ClearAllPoints()
                row.label:SetPoint("LEFT",quickBody,"TOPLEFT",12,-y-11)
                row.label:SetWidth(actionLeft-20)
                for n,idx in ipairs(def[2]) do
                    local b=buttons[idx]
                    b:SetParent(quickBody)
                    local half=#def[2]==2
                    local width=half and (actionWidth-4)/2 or actionWidth
                    local x=actionLeft+(n-1)*(width+4)
                    b:SetSize(width,20);b:ClearAllPoints()
                    b:SetPoint("TOPLEFT",quickBody,"TOPLEFT",x,-y-1)
                    b.label:ClearAllPoints();b.label:SetPoint("CENTER")
                    b.label:SetWidth(width-8);b.label:SetJustifyH("CENTER")
                    b:Show()
                end
                y=y+24
            end
        end
        y=y+3
    end
    quickBody:SetSize(bodyW,math.max(1,y))
    local maxH=math.max(120,UIParent:GetHeight()-36)
    flyout:SetSize(menuW,math.min(y+HB.MenuStyle.HEADER_HEIGHT+8,maxH))
    quickScroll:SetVerticalScroll(math.max(0,math.min(quickScroll:GetVerticalScroll(),math.max(0,y-(flyout:GetHeight()-HB.MenuStyle.HEADER_HEIGHT-8)))))
''')
s=replace(s,'    for _,idx in ipairs({21,23,24,32}) do stateButton(idx,"OPEN",BLUE) end','''    for _,idx in ipairs({21,23,24,30,31,32,33}) do stateButton(idx,"OPEN",BLUE) end
    local pawn=pawnCommand()
    buttons[34]:SetEnabled(pawn~=nil)
    stateButton(34,pawn and "OPEN" or "NOT LOADED",pawn and BLUE or OFF)
    buttons[34].label:SetTextColor(pawn and 1 or .5,pawn and 1 or .5,pawn and 1 or .5)
    buttons[11]:Disable()
    stateButton(11,"LOCKED",OFF)
    buttons[11].label:SetTextColor(.55,.61,.66)
    local a4=HaploBoxA4
    local whisperReady=a4 and a4.db
    buttons[35]:SetEnabled(not not whisperReady)
    stateButton(35,whisperReady and (a4.db.whisperForward and "ON" or "OFF") or "UNAVAILABLE",whisperReady and (a4.db.whisperForward and GREEN or RED) or OFF)
    for _,idx in ipairs({36,37,38,39}) do
        stateButton(idx,"PLANNED",OFF)
        buttons[idx].label:SetTextColor(.55,.61,.66)
    end''')
save("ControlBar.lua",s)
s=read("ConfigUI.lua")
s=replace(s,'makeWindow("UILayout","UI LAYOUT",490,467)','makeWindow("UILayout","UI LAYOUT",490,530)')
s=replace(s,'    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)','''    label(frame,"GATHERING MAP & ADVANCED CONFIG",18,-380,440):SetTextColor(.396,.851,1)
    action("Gathering Map",18,-402,212,
        function()
            if not (HB.IsLyraGatheringMapClient and HB.IsLyraGatheringMapClient()) then return "Gathering Map: LYRA" end
            return HB.db.gatheringMapEnabled==false and "Gathering Map: OFF" or "Gathering Map: ON"
        end,
        function()
            if HB.IsLyraGatheringMapClient and HB.IsLyraGatheringMapClient() and HB.SetGatheringMapEnabled then
                HB.SetGatheringMapEnabled(HB.db.gatheringMapEnabled==false)
            end
        end)
    action("Team Config",239,-402,226,nil,function() HB.OpenCategoryConfig("team") end)
    action("Play Modes Config",18,-433,212,nil,function() HB.OpenCategoryConfig("play") end)
    action("Menus Config",239,-433,226,nil,function() HB.OpenCategoryConfig("menus") end)
    frame:HookScript("OnShow",function() refreshLayoutButtons(frame) end)''')
s=replace(s,'Every Quick Menu category has its own Config button.','Advanced category configuration is accessible from UI Layout.')
save("ConfigUI.lua",s)
s=read("LootPlanner.lua")
s=replace(s,'    local header=label(top,"HAPLO LOOT  |cffd9b66eDUNGEON ADVISOR / BIS|r",14,-8,760,true)','''    local header=label(top,"JCDRbox | Loot Advisor",14,-8,200,true)
    -- Dungeon is the existing live view. Reserve the other tabs without inventing data.
    for i,caption in ipairs({"Dungeon","Crafting","Quest","Faction"}) do
        local tab=button(top,caption,225+(i-1)*100,-4,96,22,function() end)
        if HB.MenuStyle then HB.MenuStyle.Button(tab,i==1 and "blue" or "neutral") end
        tab:Disable()
        if HB.MenuStyle then HB.MenuStyle.Tooltip(tab,caption,i==1 and "Current Dungeon Advisor view." or "Planned advisor; not implemented.") end
    end''')
s=replace(s,'ui.headerText:SetWidth(math.max(290,width-125))','ui.headerText:SetWidth(200)')
s=s.replace("Haplo Loot:|r","Loot Advisor:|r").replace("Open Haplo Loot on Mael (team leader).","Open Loot Advisor on Mael (team leader).").replace("Haplo Loot selected=","Loot Advisor selected=")
save("LootPlanner.lua",s)
s=read("Core.lua").replace("open Haplo Loot shared wishlist","open Loot Advisor shared wishlist").replace("Haplo Loot not loaded","Loot Advisor not loaded")
save("Core.lua",s)
s=read("LootHover.lua").replace("Haplo Loot Hover:|r","Loot Advisor Hover:|r")
save("LootHover.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Quick_Menu_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_quick.lua"),str(addon)],check=True)
    for n in icons:
        data=z.read("HaploBox/Media/jcdr-menu-"+n+".tga")
        assert len(data)==18+32*32*4 and struct.unpack("<HHBB",data[12:18])==(32,32,32,0x28)
        a=data[21::4];assert 0 in a and 255 in a and any(0<x<255 for x in a)
    assert len({z.read("HaploBox/Media/jcdr-header-"+n+".tga") for n in icons})==7
    for name,commit,path,args in [
        ("test_style.lua",BASE_COMMIT,"distribution/jcdrbox-management-style/test_style.lua",[str(addon)]),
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
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),"new_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),"lua_5_1_syntax":"PASS","quick_menu_model_mock":"PASS","style_mock":"PASS","tga_alpha_format":"PASS","party_bars_mock":"PASS","party_header_geometry_mock":"PASS (updated header centerline assertion)","startup_mock":"PASS","macro_recovery_mock":"PASS","profession_sync_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
