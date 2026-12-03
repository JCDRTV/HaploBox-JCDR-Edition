"""LG-01 staged integration probe, not a release builder."""
from pathlib import Path
import hashlib, io, json, subprocess, sys, tempfile, zipfile
from regression_suite import run as full_regression

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BASE = "0f8fa7e9626444b5e6721e4ccc0e1e38874a39db"
ZIP = "distribution/jcdrbox-buff-classification/output/JCDRbox_JB26.3.48_Buff_Classification_TEST.zip"
SHA = "bfb7c73c8baa91d17b4a261353e0611763072ba713abcfe02ce00da8eb32fc41"
MODULES = ("StepEngine","SyncProtocol","WireCodec","Transport","GameBridge","Recovery","SessionController","TeamContext","SessionHandshake","RouteControl","LiveRuntime","QuestState","LiveEvents","PilotRoute","PilotUI")
ANCHOR = '''function handlers.CHAT_MSG_ADDON(prefix, msg, _, sender)
\tif prefix ~= PREFIX or secret(msg) or secret(sender) then return end
\tif HB.Norm(sender) == HB.Norm(HB.UnitIdent("player")) then return end
\tlocal kind, code, arg = strsplit("|", msg)'''
DISPATCH = '''    if type(msg)=="string" and msg:sub(1,4)=="LG1|" then
        local tm=HB.TeamManagement
        if type(HB.LevelingGuideReceive)=="function" and tm
            and type(tm.IsTrustedPartyMember)=="function" and tm.IsTrustedPartyMember(sender) then
            HB.LevelingGuideReceive(sender,msg)
        end
        return
    end
'''
base = subprocess.check_output(["git","show",BASE+":"+ZIP],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==SHA, "base ZIP SHA mismatch"
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}

with tempfile.TemporaryDirectory() as d:
    p=Path(d)
    with zipfile.ZipFile(io.BytesIO(base)) as z:
        z.extractall(p)
    addon=p/"HaploBox"
    for file,tokens in {"TeamPlanner.lua":["function T.Active()","id=t.id","r.slots[i]"],"TeamManagement.lua":["function T.GetActiveTeam()","function T.ResolvePartyMember(name)","function T.IsTrustedPartyMember("],"CharacterManagement.lua":["function CM.GetCharacter(guid)"],"Core.lua":["HB.db = HaploBoxDB"]}.items():
        data=(addon/file).read_text()
        for token in tokens: assert token in data,(file,token)
    core=addon/"Core.lua"
    source=core.read_bytes().decode("utf-8")
    assert source.count(ANCHOR)==1, "Core dispatch anchor drift"
    updated=ANCHOR.replace('\tlocal kind, code, arg',DISPATCH+'\tlocal kind, code, arg')
    core.write_bytes(source.replace(ANCHOR,updated,1).encode("utf-8"))
    toc=addon/"HaploBox.toc"
    old=toc.read_bytes()
    assert b"## Version: JB26.3.48" in old
    folder=addon/"LevelingGuide"
    folder.mkdir()
    for name in MODULES:
        src=(HERE/(name+".lua")).read_text()
        wrapped=('local HB = HaploBox\n'
                 'HB.LevelingGuideModules = HB.LevelingGuideModules or {}\n'
                 'local function module()\n'+src+'\nend\n'
                 'HB.LevelingGuideModules.'+name+' = module()\n')
        (folder/(name+".lua")).write_text(wrapped)
    (folder/"Bootstrap.lua").write_bytes((HERE/"Bootstrap.lua").read_bytes())
    toc.write_bytes(old.rstrip(b"\n")+b"\n\n"+b"".join(
        ("LevelingGuide/"+n+".lua\n").encode() for n in MODULES)+b"LevelingGuide/Bootstrap.lua\n")
    subprocess.run(["lua5.1",str(HERE/"test_pilot_e2e.lua"),str(addon)],check=True)
    for f in addon.rglob("*.lua"):
        subprocess.run(["luac5.1","-p",str(f)],check=True)
    for name,data in original.items():
        if name.endswith("/") or name in {"HaploBox/Core.lua","HaploBox/HaploBox.toc"}:
            continue
        assert (p/name).read_bytes()==data, name
    # Existing sync regression from the same commit used in the .48 build script.
    sync=p/"test_sync.lua"
    sync.write_bytes(subprocess.check_output(["git","show",
        "e4c5f5d8ee750fbbc7499f24ea4778fceadf8624:distribution/jcdrbox-quality-performance/test_sync.lua"],cwd=ROOT))
    subprocess.run(["lua5.1",str(sync),str(addon)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_staged_modules.lua"),str(addon)],check=True)
    # Execute only the exact newly injected dispatch with mock trust and routing.
    dispatch_test=p/"test_dispatch.lua"
    dispatch_test.write_text('local HB={}\nlocal calls=0\nlocal function receive(msg,sender)\n'+DISPATCH+
        'return "legacy"\nend\n'
        'assert(receive("LG1|probe","trusted")==nil)\n'
        'HB.TeamManagement={IsTrustedPartyMember=function(s)return s=="trusted" end}\n'
        'HB.LevelingGuideReceive=function(s,m) assert(s=="trusted" and m=="LG1|probe");calls=calls+1 end\n'
        'assert(receive("LG1|probe","outsider")==nil and calls==0)\n'
        'assert(receive("LG1|probe","trusted")==nil and calls==1)\n'
        'assert(receive("TM|legacy","trusted")=="legacy" and calls==1)\n'
        'print("LG-01 staged dispatch PASS")\n')
    subprocess.run(["lua5.1",str(dispatch_test)],check=True)
    if "--candidate" in sys.argv:
        version="JB26.3.51"
        # Bump only version metadata; preserve the .48 implementation.
        tocData=toc.read_bytes()
        assert tocData.count(b"## Version: JB26.3.48")==1
        toc.write_bytes(tocData.replace(b"## Version: JB26.3.48",b"## Version: JB26.3.51",1))
        data=addon/"ProfessionGuide/Data.lua"
        oldData=data.read_bytes()
        assert oldData.count(b'PG.VERSION = "JB26.3.48-TEST"')==1
        data.write_bytes(oldData.replace(b'PG.VERSION = "JB26.3.48-TEST"',b'PG.VERSION = "JB26.3.51-TEST"',1))
        full_regression(addon,d,original)
        for f in addon.rglob("*.lua"):
            subprocess.run(["luac5.1","-p",str(f)],check=True)
        changed={"HaploBox/Core.lua","HaploBox/HaploBox.toc","HaploBox/ProfessionGuide/Data.lua"}
        for n,b in original.items():
            if not n.endswith("/") and n not in changed:
                assert (p/n).read_bytes()==b,n
        out=HERE/"output";out.mkdir(exist_ok=True)
        target=out/"JCDRbox_JB26.3.51_Leveling_Guide_PILOT_TEST.zip"
        extra={str(f.relative_to(p)).replace("\\\\","/"):f.read_bytes() for f in (addon/"LevelingGuide").glob("*.lua")}
        with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
            for n,b in original.items():
                z.writestr(n,(p/n).read_bytes() if n in changed else b)
            for n,b in sorted(extra.items()): z.writestr(n,b)
        with zipfile.ZipFile(target) as z:
            assert z.testzip() is None
            assert set(z.namelist())==set(original)|set(extra)
            assert all(z.read(n)==b for n,b in original.items() if n not in changed)
        report={"version":version,"base_commit":BASE,"base_sha256":SHA,
            "sha256":hashlib.sha256(target.read_bytes()).hexdigest(),
            "modified":sorted(changed),"added":sorted(extra),
            "unchanged":len(original)-len(changed),"syntax":"PASS","zip_crc":"PASS",
            "model_and_pilot_e2e":"PASS","existing_regressions":"PASS","ingame":"OPEN",
            "scope":"Two-quest read-only pilot; leader selection, event-driven sync/advance; manual quest accept/turn-in; no TomTom or full route",
            "active_test_manifest":"NOT UPDATED","stable":"UNTOUCHED"}
        (out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
        print(json.dumps(report,indent=2))

print("LG-01 staged .48 integration probe PASS (no release ZIP or manifest changes)")
