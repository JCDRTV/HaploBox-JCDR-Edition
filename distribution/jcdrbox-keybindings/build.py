from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from copy import copy
import hashlib,json,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'distribution/jcdrbox-keybindings'
# Unpublished candidate chain: validate against previous successful immutable report.
BASE=ROOT/'distribution/jcdrbox-smart-assist/output/JCDRbox_JB26.3.24_Smart_Assist_TEST.zip'
SHA='e5de928b7ca3c1671d38bfd359055a89d68b2c367c89a2fc19c8dbaeff33a007'
OUT=SRC/'output';OUT.mkdir(exist_ok=True)
TARGET=OUT/'JCDRbox_JB26.3.24a_Keybindings_TEST.zip'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
assert digest(BASE)==SHA,(digest(BASE),SHA)
def replace(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
with ZipFile(BASE) as old:
    original={n:old.read(n) for n in old.namelist()}
    assert old.testzip() is None
    toc='HaploBox/HaploBox.toc';box='HaploBox/BoxMode.lua'
    s=replace(original[toc].decode(),'## Version: JB26.3.24','## Version: JB26.3.24a')
    b=original[box].decode()
    b=replace(b,r'return profile=="on" and "#showtooltip\n/assist party1" or "#showtooltip\n/stopmacro"',r'return "#showtooltip\n/assist party1"')
    # Migrate already-owned F3 macro bodies, never custom edits.
    anchor='        else\n            local nextBody='
    assert b.count(anchor)==1
    # Override the selected body after ownership validation, including stored old profiles.
    import re
    b,n=re.subn(r'(\s+if type\(nextBody\)~="string")',lambda m:'\n            if entry.kind=="boxassist" and not entry.legacyBody then nextBody="#showtooltip\\n/assist party1" end'+m[1],b,count=1)
    assert n==1
    b=replace(b,'if not r or not accounts[r.account] or used[r.account] then return nil,"untrusted member" end','if u=="player" and (not r or not accounts[r.account]) then return nil,"untrusted player" end\n            if r and accounts[r.account] and used[r.account] then return nil,"duplicate account" end')
    b=replace(b,'seen[g]=true;used[r.account]=true;ids[#ids+1]=g','seen[g]=true;if r and accounts[r.account] then used[r.account]=true end;ids[#ids+1]=g')
    b=b.replace('BOX ON requires a party of registered own characters.','BOX ON requires a valid party and registered player.')
    mods={toc:s.encode(),box:b.encode()}
    with ZipFile(TARGET,'w',compression=ZIP_DEFLATED) as out:
        for info in old.infolist():out.writestr(copy(info),mods.get(info.filename,original[info.filename]))
with ZipFile(TARGET) as out,tempfile.TemporaryDirectory() as temp:
    assert out.testzip() is None and set(out.namelist())==set(original)
    for n,b in {**original,**mods}.items():assert out.read(n)==b,n
    for n,b in mods.items():
        if n.endswith('.lua'):
            p=Path(temp)/Path(n).name;p.write_bytes(b);subprocess.run(['luac5.1','-p',str(p)],check=True)
    names=('CharacterManagement.lua','TeamPlanner.lua','RegisterCodec.lua','RegisterSync.lua','PeerAuth.lua','RegisterPeerSync.lua','ManagementUI.lua','TeamPlannerUI.lua')
    for n in names:
        p=Path(temp)/n;p.write_bytes(out.read('HaploBox/'+n));subprocess.run(['luac5.1','-p',str(p)],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-cm/test_cm.lua'),str(Path(temp)/names[0])],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-tm/test_tm.lua'),str(Path(temp)/names[1])],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-event-register/test_sync.lua'),*[str(Path(temp)/n) for n in names[:4]]],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-event-register/test_peer.lua'),*[str(Path(temp)/n) for n in names[:6]]],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-scroll-spacing/test_ui.lua'),str(Path(temp)/'ManagementUI.lua')],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-team-invite/test_tm_ui.lua'),str(Path(temp)/'TeamPlannerUI.lua')],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-team-invite/test_invite.lua'),str(Path(temp)/'TeamPlanner.lua')],check=True)
    (Path(temp)/'Core.lua').write_bytes(out.read('HaploBox/Core.lua'))
    subprocess.run(['lua5.1',str(ROOT/'approved20a/distribution/jcdrbox-party-loot-fix/test_accept.lua'),str(Path(temp)/'CharacterManagement.lua'),str(Path(temp)/'Core.lua')],check=True)
    (Path(temp)/'ControlBar.lua').write_bytes(out.read('HaploBox/ControlBar.lua'))
    (Path(temp)/'Party.lua').write_bytes(out.read('HaploBox/Party.lua'))
    (Path(temp)/'Gameplay.lua').write_bytes(out.read('HaploBox/Gameplay.lua'))
    subprocess.run(['lua5.1',str(ROOT/'approved20a/distribution/jcdrbox-party-loot-fix/test_party_loot.lua'),str(Path(temp)/'Party.lua'),str(Path(temp)/'Gameplay.lua'),str(Path(temp)/'RegisterSync.lua'),str(Path(temp)/'ControlBar.lua')],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-auto-roles/test_roles.lua'),str(Path(temp)/'TeamPlanner.lua'),str(Path(temp)/'Core.lua'),str(Path(temp)/'Party.lua'),str(Path(temp)/'Gameplay.lua')],check=True)
    (Path(temp)/'BoxMode.lua').write_bytes(out.read('HaploBox/BoxMode.lua'))
    (Path(temp)/'Gameplay.lua').write_bytes(out.read('HaploBox/Gameplay.lua'))
    subprocess.run(['lua5.1',str(SRC/'test_box.lua'),str(Path(temp)/'BoxMode.lua'),str(Path(temp)/'Gameplay.lua')],check=True)
    (Path(temp)/'MacroLibrary.lua').write_bytes(out.read('HaploBox/MacroLibrary.lua'))
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-macro-management/test_macro.lua'),str(Path(temp)/'MacroLibrary.lua')],check=True)
    subprocess.run(['lua5.1',str(SRC/'test_assist.lua'),str(Path(temp)/'BoxMode.lua')],check=True)
report={'version':'JB26.3.24a','base':'JB26.3.24','base_sha256':SHA,'sha256':digest(TARGET),'unchanged_files':len(original)-len(mods),'modified_files':list(mods),'status':'Fixed F3 body and mixed party BOX eligibility; ingame acceptance open'}
(OUT/'build-report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
