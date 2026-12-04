from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="f8187ba8defe238e95bf39b32898527102ea3234"
BASE_PATH="distribution/jcdrbox-gathering-progress/output/JCDRbox_JB26.3.56_Gathering_Progress_TEST.zip"
BASE_SHA="944a9fd26b972d850fd6e0f6c32f247f42a78f5f0f08a9ae84f4277544db84d9"
VERSION="JB26.3.57"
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
t=sub(read("HaploBox.toc"),"## Version: JB26.3.56","## Version: "+VERSION)
save("HaploBox.toc",t.rstrip()+"\nUISync.lua\n")
save("UISync.lua",(HERE/"UISync.lua").read_text())
save("ProfessionGuide/Data.lua",sub(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.56-TEST"','PG.VERSION = "JB26.3.57-TEST"'))
s=read("Alpha4/Sync.lua")
a=s.index("function H.ShareUI()")
b=s.index("local pendingLayout",a)
s=s[:a]+'''function H.ShareUI()
    if not H.db or not H.AmLeader() then H.Print("Only actual party leader can SHARE UI.");return false end
    if not H.CanEditUI() then H.Print("Run UI Sync after combat.");return false end
    if not H.SendFullConfig then return false end
    return H.SendFullConfig()>0
end
'''+s[b:]
a=s.index("local function configSnapshot()")
b=s.index("local function checkValue",a)
s=s[:a]+'''local function configSnapshot()
    return HaploBox and HaploBox.UISync and HaploBox.UISync.Encode()
end
'''+s[b:]
# Retire old v2 writer/reader for full UI transactions. Old clients are not silently partially updated.
a=s.index("local CONFIG_FIELDS=")
b=s.index("local pendingComplete=nil",a)
s=s[:a]+'''local function configSnapshot()
    return HaploBox and HaploBox.UISync and HaploBox.UISync.Encode()
end
'''+s[b:]
a=s.index("local function applyCompleteSnapshot(payload)")
b=s.index("local sessionCounter",a)
s=s[:a]+'''local function applyCompleteSnapshot(payload)
    if not (HaploBox and HaploBox.UISync) then return "BAD" end
    return HaploBox.UISync.Apply(payload)
end
'''+s[b:]
s=sub(s,"    if #data>13000 then","    if type(data)~=\"string\" or #data>13000 then")
s=sub(s,'FULL config v2 queued','FULL UI v3 queued')
s=sub(s,'    if attempt>3 then','    if not H.AmLeader() or not H.Trusted(target) then outgoing[key]=nil;return end\n    if attempt>3 then')
s=sub(s,'if outgoing[key]==job and not job.ack then\n                H.SendTo(target,"CFG"','if outgoing[key]==job and not job.ack and H.AmLeader() and H.Trusted(target) then\n                H.SendTo(target,"CFG"')
s=sub(s,'        local status=applyCompleteSnapshot(v.text)','        if not H.Trusted(v.sender) or not H.LeaderName() or H.Norm(v.sender)~=H.Norm(H.LeaderName()) then return end\n        local status=applyCompleteSnapshot(v.text)')
s=sub(s,'elseif status=="BAD" then\n                    H.Print','elseif status=="BAD" then\n                    outgoing[H.Norm(sender)]=nil\n                    H.Print')
s=sub(s,'Share UI to Party config rejected by ','UI Sync rejected (update all clients to .57) by ')
save("Alpha4/Sync.lua",s)
s=read("Alpha4/TotalSync.lua")
s=sub(s,'    H.ShareUI()\n    if includeBlizzard==true then','    if not H.ShareUI() then return false end\n    if includeBlizzard==true then')
s=sub(s,'HaploBox shared settings + anchors via existing ACK/CRC sender.','JCDRbox UI v3: XP, gathering, party, aura, tooltip and saved window layout via ACK/CRC sender.')
save("Alpha4/TotalSync.lua",s)
s=read("HotMonitor.lua")
s=sub(s,'function HB.ResetHotMonitorPosition()','function HB.RefreshHotMonitorPosition()\n    if inCombat() or not localLeader() then return false end\n    create()\n    local saved=HB.db and HB.db.hotMonitorPos\n    position(type(saved)=="table" and saved[1],type(saved)=="table" and saved[2])\n    return true\nend\nfunction HB.ResetHotMonitorPosition()')
save("HotMonitor.lua",s)
s=read("ProfessionGuide/GatheringProgress.lua")
s=sub(s,'function M.Update()','function M.ApplyLayout() position() end\nfunction M.Update()')
save("ProfessionGuide/GatheringProgress.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Complete_UI_Sync_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for q in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(q)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_sync.lua"),str(addon)],check=True)
    for folder,test in [("jcdrbox-assist-recovery","test_assist.lua"),("jcdrbox-universal-core","test_universal.lua"),("jcdrbox-universal-menu-access","test_menu.lua"),("jcdrbox-native-xp-style","test_native.lua"),("jcdrbox-gathering-progress","test_progress.lua"),("jcdrbox-gathering-progress","test_icons.lua")]:
        subprocess.run(["lua5.1",str(HERE.parent/folder/test),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(set(changes)&set(original)),
"added_files":sorted(set(changes)-set(original)),"unchanged_files":len(original)-len(set(changes)&set(original)),
"lua_5_1_syntax":"PASS","zip_crc":"PASS","ui_snapshot_receiver_guid_and_transport_mock":"PASS","prior_regressions":"PASS",
"scope":"UI-only v3 snapshot with strict typed fields, per-character XP/gathering presentation/monitor remapping, party/aura/hot/tooltip settings, positions and saved window preferences. Main/Mini mode, gathering map activation, roles, bindings and gameplay data kept local. Already-created native resizable windows may require reload. All clients need .57; old full config v2 rejected. Ingame OPEN.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
