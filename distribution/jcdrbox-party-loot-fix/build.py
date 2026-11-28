from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from copy import copy
import hashlib,json,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'distribution/jcdrbox-party-loot-fix'
BASE=ROOT/'distribution/jcdrbox-party-loot/output/JCDRbox_JB26.3.20_Party_Loot_TEST.zip'
SHA='e736374406c113b04fa09fa7a8f7a5dabee19bef2d778c290f72300de76a573f'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
assert digest(BASE)==SHA
OUT=SRC/'output';OUT.mkdir(exist_ok=True)
TARGET=OUT/'JCDRbox_JB26.3.20a_Party_Loot_Fix_TEST.zip'
def replace(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
with ZipFile(BASE) as old:
    original={n:old.read(n) for n in old.namelist()}
    assert old.testzip() is None
    toc='HaploBox/HaploBox.toc';core='HaploBox/Core.lua';game='HaploBox/Gameplay.lua'
    s=replace(original[toc].decode(),'## Version: JB26.3.20','## Version: JB26.3.20a')
    v=original[core].decode()
    v=replace(v,'''    C_Timer.After(0.1,function()
        if IsInGroup() then
            StaticPopup_Hide("PARTY_INVITE")
            StaticPopup_Hide("PARTY_INVITE_XREALM")
        end
    end)''','''    local function cleanup()
        if not IsInGroup() then return end
        for i=1,4 do
            local u="party"..i
            if UnitExists(u) and HB.Norm(HB.UnitIdent(u))==HB.Norm(inviter) then
                StaticPopup_Hide("PARTY_INVITE")
                StaticPopup_Hide("PARTY_INVITE_XREALM")
                return
            end
        end
    end
    for _,delay in ipairs({0.1,0.5,1.5,3}) do C_Timer.After(delay,cleanup) end''')
    g=original[game].decode()
    g=replace(g,'lootValue(IsInGroup)~=true or lootValue(IsInRaid)~=false','not lootValue(IsInGroup) or lootValue(IsInRaid)')
    g=replace(g,'if lootValue(InCombatLockdown)~=false then return end','if lootValue(InCombatLockdown) then return end')
    g=replace(g,'if lootValue(UnitExists,u)==true then','if lootValue(UnitExists,u) then')
    g=replace(g,'''            if type(g)~="string" or g=="" or seen[g] then return end
            seen[g]=true;ids[#ids+1]=g
            local r=CM.GetCharacter(g)
            if not r or not accounts[r.account] or used[r.account] then outsider=true
            else used[r.account]=true end''','''            if type(g)~="string" or g=="" or seen[g] then
                outsider=true;ids[#ids+1]="unknown:"..u
            else
                seen[g]=true;ids[#ids+1]=g
                local r=CM.GetCharacter(g)
                if not r or not accounts[r.account] or used[r.account] then outsider=true
                else used[r.account]=true end
            end''')
    g=replace(g,'if #ids~=n then return end','if #ids~=n then outsider=true end')
    g=replace(g,'''    local set=C_PartyInfo and C_PartyInfo.SetLootMethod or SetLootMethod
    if type(set)~="function" then return end
    local ok,result=pcall(set,goal)
    if not ok or result==false then
        local value=Enum and Enum.LootMethod and (goal=="group" and Enum.LootMethod.Group or Enum.LootMethod.Freeforall)
        if value~=nil then ok,result=pcall(set,value) end
    end
    if not ok or result==false then notice("Could not set loot to "..goal) end''','''    -- Prefer the legacy Classic API; verify actual state before another API attempt.
    local ok,result=false,nil
    if type(SetLootMethod)=="function" then ok,result=pcall(SetLootMethod,goal) end
    if not ok or result==false then
        local set=C_PartyInfo and C_PartyInfo.SetLootMethod
        if type(set)=="function" then
            local value=Enum and Enum.LootMethod and (goal=="group" and Enum.LootMethod.Group or Enum.LootMethod.Freeforall)
            if value~=nil then ok,result=pcall(set,value)
            else ok,result=pcall(set,goal) end
        end
    end
    if not ok or result==false then notice("Could not set loot to "..goal) end''')
    g=replace(g,'C_Timer.After(1.4, function() HB.CheckAutoLoot() end)','for _,delay in ipairs({0.2,1.4,4.5}) do C_Timer.After(delay,function() HB.CheckAutoLoot() end) end')
    mods={toc:s.encode(),core:v.encode(),game:g.encode()}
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
    subprocess.run(['lua5.1',str(SRC/'test_accept.lua'),str(Path(temp)/'CharacterManagement.lua'),str(Path(temp)/'Core.lua')],check=True)
    for name in ('Party.lua','Gameplay.lua','RegisterSync.lua','ControlBar.lua'):
        (Path(temp)/name).write_bytes(out.read('HaploBox/'+name))
    subprocess.run(['lua5.1',str(SRC/'test_party_loot.lua'),str(Path(temp)/'Party.lua'),str(Path(temp)/'Gameplay.lua'),str(Path(temp)/'RegisterSync.lua'),str(Path(temp)/'ControlBar.lua')],check=True)

report={'version':'JB26.3.20a','base':'JB26.3.20','base_sha256':SHA,'sha256':digest(TARGET),'modified_files':list(mods),'unchanged_files':len(original)-len(mods)}
(OUT/'build-report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
