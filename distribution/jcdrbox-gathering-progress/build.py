from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="5a7aa86c57e13d0890305192e1cf892c5c523607"
BASE_PATH="distribution/jcdrbox-native-xp-style/output/JCDRbox_JB26.3.55_Native_XP_Style_TEST.zip"
BASE_SHA="a489e06cc6e96c1671411e7cdec293e94a5c07919af824471285ac50eac082dd"
VERSION="JB26.3.56"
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
t=sub(read("HaploBox.toc"),"## Version: JB26.3.55","## Version: "+VERSION)
save("HaploBox.toc",sub(t,"ProfessionGuide/Core.lua\n","ProfessionGuide/Core.lua\nProfessionGuide/GatheringProgress.lua\n"))
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.55-TEST"','PG.VERSION = "JB26.3.56-TEST"'))
save("ProfessionGuide/GatheringProgress.lua",(HERE/"GatheringProgress.lua").read_text())
p=read("ProfessionGuide/Core.lua")
p=sub(p,"PG.viewOpen=false","PG.viewOpen=false\nPG.gatheringOpen=false\nfunction PG.HasSkillConsumers() return PG.viewOpen or PG.gatheringOpen end")
p=sub(p,'local status=PG.viewOpen and connected and sessionSeen[g] and "live" or "cached"','local status=PG.HasSkillConsumers() and connected and sessionSeen[g] and "live" or "cached"')
p=sub(p,"    if PG.viewOpen and PG.RefreshUI then PG.RefreshUI() end","    if PG.viewOpen and PG.RefreshUI then PG.RefreshUI() end\n    if HB.GatheringProgress then HB.GatheringProgress.Render() end")
p=sub(p,"if not PG.db or not PG.viewOpen then return end","if not PG.db or not PG.HasSkillConsumers() then return end")
a=p.index("function PG.SetViewOpen(open)")
b=p.index("local function senderGuid(sender)",a)
p=p[:a]+'''local function setConsumer(key,open)
    open=not not open
    if PG[key]==open then return end
    local before=PG.HasSkillConsumers()
    PG[key]=open
    local after=PG.HasSkillConsumers()
    if after and not before then
        sessionSeen={}
        PG.RequestSync()
    elseif before and not after then
        send("X|")
        sessionSeen={}
    end
end
function PG.SetViewOpen(open) setConsumer("viewOpen",open) end
function PG.SetGatheringOpen(open) setConsumer("gatheringOpen",open) end
'''+p[b:]
p=sub(p,"not PG.viewOpen and not hasSubscribers()","not PG.HasSkillConsumers() and not hasSubscribers()",4)
p=sub(p,"if PG.viewOpen then PG.RequestSync()","if PG.HasSkillConsumers() then PG.RequestSync()")
p=sub(p,'elseif PG.viewOpen and msg:sub(1,2)=="S|"','elseif PG.HasSkillConsumers() and msg:sub(1,2)=="S|"')
p=sub(p,"        PG.SetViewOpen(false)\n","        PG.SetViewOpen(false)\n        PG.SetGatheringOpen(false)\n")
# Existing UI state still controls only its own view and other UI consumers.
# On actual live roster / leadership changes, update the monitor subscription
# before the shared request so lost leaders do not restart a monitor session.
p=sub(p,"    lastSent=nil\n    if PG.HasSkillConsumers() then PG.RequestSync()","    lastSent=nil\n    if HB.GatheringProgress then HB.GatheringProgress.Update() end\n    if PG.HasSkillConsumers() then PG.RequestSync()")
save("ProfessionGuide/Core.lua",p)
g=read("GatheringPresentation.lua")
g=sub(g,'    return {scale=scale,icons=not(type(p)=="table" and p.icons==false)}','''    local iconSize=type(p)=="table" and p.iconSize
    if not number(iconSize) then iconSize=52 end
    iconSize=math.max(32,math.min(80,math.floor(iconSize/4+.5)*4))
    return {scale=scale,icons=not(type(p)=="table" and p.icons==false),iconSize=iconSize}''')
g=sub(g,'    elseif key=="icons" then','''    elseif key=="iconSize" then
        if not number(value) then return false end
        value=math.max(32,math.min(80,math.floor(value/4+.5)*4))
    elseif key=="icons" then''')
g=sub(g,'    overlay:SetSize(92,30)','    overlay:SetSize(160,56)')
g=sub(g,'        frame:SetSize(26,26)','        frame:SetSize(52,52)')
g=sub(g,'    local slot=0\n    for i,def in ipairs(defs) do','''    local iconSize=G.Get().iconSize
    local mapW=call(map.GetWidth,map)
    local mapScale=call(map.GetScale,map)
    local physical=number(mapW) and number(mapScale) and mapW*mapScale or 160
    local columns=math.max(1,math.min(3,math.floor((physical-6)/(iconSize+4))))
    o:SetSize(columns*(iconSize+4),math.ceil(3/columns)*(iconSize+4))
    local slot=0
    for i,def in ipairs(defs) do''')
g=sub(g,'            icon:SetPoint("TOPLEFT",o,"TOPLEFT",slot*29,0)','''            icon:SetSize(iconSize,iconSize)
            icon:SetPoint("TOPLEFT",o,"TOPLEFT",(slot%columns)*(iconSize+4),-math.floor(slot/columns)*(iconSize+4))''')
save("GatheringPresentation.lua",g)
c=read("ConfigUI.lua")
c=sub(c,'local frame=makeWindow("GatheringMapSettings","GATHERING MAP SETTINGS",490,292)','local frame=makeWindow("GatheringMapSettings","GATHERING MAP SETTINGS",490,487)')
c=sub(c,'        function frame.refreshGather()','''        label(frame,"Profession icon size (Mini UI)",18,-281,240)
        local iconValue=label(frame,"52",270,-281,100)
        local function iconAdjust(delta)
            if lockedCombat() then HB.print("Change Gathering Map after combat.");return end
            G.Set("iconSize",G.Get().iconSize+delta);frame.refreshGather()
        end
        button(frame,"-",226,-275,33,function() iconAdjust(-4) end)
        button(frame,"+",373,-275,33,function() iconAdjust(4) end)
        local M=HB.GatheringProgress
        local monitorToggle=button(frame,"ON",359,-319,111,function()
            if M then M.Set("enabled",not M.Get().enabled);frame.refreshGather() end
        end)
        label(frame,"Gathering Progress Monitor (Main UI)",18,-325,335)
        local lockToggle=button(frame,"LOCKED",359,-351,111,function()
            if M then M.Set("unlocked",not M.Get().unlocked);frame.refreshGather() end
        end)
        label(frame,"Monitor position",18,-357,280)
        local monitorScale=label(frame,"100%",270,-389,100)
        label(frame,"Monitor scale",18,-389,220)
        button(frame,"-",226,-383,33,function() if M then M.Set("scale",M.Get().scale-.1);frame.refreshGather() end end)
        button(frame,"+",373,-383,33,function() if M then M.Set("scale",M.Get().scale+.1);frame.refreshGather() end end)
        button(frame,"RESET MONITOR LAYOUT",18,-419,452,function() if M then M.Set("reset",true);frame.refreshGather() end end)
        function frame.refreshGather()''')
c=sub(c,'            value:SetText(s.scale==0 and "AUTO" or s.scale.."%")','''            value:SetText(s.scale==0 and "AUTO" or s.scale.."%")
            iconValue:SetText(s.iconSize.." px")
            if M then
                local m=M.Get()
                monitorToggle:SetText(m.enabled and "ON" or "OFF")
                lockToggle:SetText(m.unlocked and "UNLOCKED" or "LOCKED")
                monitorScale:SetText(math.floor(m.scale*100+.5).."%")
                if HB.MenuStyle then HB.MenuStyle.Button(monitorToggle,m.enabled and "green" or "red") end
            end''')
save("ConfigUI.lua",c)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Gathering_Progress_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_progress.lua"),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_icons.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","gathering_monitor_sync_and_leader_mock":"PASS","icon_size_and_gathering_map_mock":"PASS","prior_regressions":"PASS",
"scope":"Main UI gathering monitor for trusted current party leader or solo, default ON, per-GUID layout and scale; existing skill sync has independent monitor and profession-view consumers, cached rows marked. Larger Mini UI profession icons default 52, adjustable 32-80 UI units, wrap on narrow maps. No change to native node scaling or XP behavior.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
