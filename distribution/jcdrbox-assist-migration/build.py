from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from copy import copy
import hashlib,json,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'distribution/jcdrbox-assist-migration'
# Unpublished candidate chain: validate against previous successful immutable report.
BASE=ROOT/'distribution/jcdrbox-keybindings/output/JCDRbox_JB26.3.24a_Keybindings_TEST.zip'
SHA='65e5a3c4a53d6b7418385656af80dffb6890f665b4116b89f72337aa91a03571'
OUT=SRC/'output';OUT.mkdir(exist_ok=True)
TARGET=OUT/'JCDRbox_JB26.3.24b_Assist_Migration_TEST.zip'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
assert digest(BASE)==SHA,(digest(BASE),SHA)
def replace(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
with ZipFile(BASE) as old:
    original={n:old.read(n) for n in old.namelist()}
    assert old.testzip() is None
    toc='HaploBox/HaploBox.toc';box='HaploBox/BoxMode.lua'
    s=replace(original[toc].decode(),'## Version: JB26.3.24a','## Version: JB26.3.24b')
    b=original[box].decode()
    b=replace(b,'local function updateMacros(enabled)',r'''-- Fixed F3 is not governed by the character's old profile registry.
local function migrateFixedAssist()
    if locked() then return false end
    local name="HB Assist"
    local current=macroBody(name)
    if not current then return true end
    local fixed="#showtooltip\n/assist party1"
    local recognized=sameBody(current,fixed) or sameBody(current,"#showtooltip\n/stopmacro")
    for i=1,4 do
        if sameBody(current,"#showtooltip\n/assist party"..i) then recognized=true end
    end
    if not recognized then return true end
    if not sameBody(current,fixed) and not changeMacro(name,fixed) then return false end
    local list=registry()
    if list then
        local entry=list[name]
        if entry then
            entry.kind="boxassist";entry.spell=""
            entry.onBody=fixed;entry.offBody=fixed;entry.leaderBody=fixed
            entry.legacyBody=nil
        end
    end
    return true
end
local function updateMacros(enabled)
    if not migrateFixedAssist() then return false,"Fixed HB Assist migration pending" end''')
    # Also run on roster/combat reconciliation before any cached-profile early return.
    b=replace(b,'function HB.AutoBoxReconcile(force)\n    if not HB.db then return false end','function HB.AutoBoxReconcile(force)\n    if not HB.db then return false end\n    if not locked() and not migrateFixedAssist() then return false end')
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
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-keybindings/test_box.lua'),str(Path(temp)/'BoxMode.lua'),str(Path(temp)/'Gameplay.lua')],check=True)
    (Path(temp)/'MacroLibrary.lua').write_bytes(out.read('HaploBox/MacroLibrary.lua'))
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-macro-management/test_macro.lua'),str(Path(temp)/'MacroLibrary.lua')],check=True)
    subprocess.run(['lua5.1',str(ROOT/'distribution/jcdrbox-keybindings/test_assist.lua'),str(Path(temp)/'BoxMode.lua')],check=True)
    subprocess.run(['lua5.1',str(SRC/'test_migration.lua'),str(Path(temp)/'BoxMode.lua')],check=True)
report={'version':'JB26.3.24b','base':'JB26.3.24a','base_sha256':SHA,'sha256':digest(TARGET),'unchanged_files':len(original)-len(mods),'modified_files':list(mods),'status':'Explicit existing HB Assist migration; ingame acceptance open'}
(OUT/'build-report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
