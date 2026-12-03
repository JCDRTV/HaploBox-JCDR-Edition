from pathlib import Path
import hashlib,io,json,subprocess,tempfile,zipfile,re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="0f8fa7e9626444b5e6721e4ccc0e1e38874a39db"
BASE_PATH="distribution/jcdrbox-buff-classification/output/JCDRbox_JB26.3.48_Buff_Classification_TEST.zip"
BASE_SHA="bfb7c73c8baa91d17b4a261353e0611763072ba713abcfe02ce00da8eb32fc41"
VERSION="JB26.3.50"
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
toc=replace(read("HaploBox.toc"),"## Version: JB26.3.48","## Version: "+VERSION)
toc=replace(toc,"Core.lua\nDiagnostics.lua","Core.lua\nUniversalTeam.lua\nDiagnostics.lua")
save("HaploBox.toc",toc)
save("ProfessionGuide/Data.lua",replace(read("ProfessionGuide/Data.lua"),'PG.VERSION = "JB26.3.48-TEST"','PG.VERSION = "JB26.3.50-TEST"'))
save("UniversalTeam.lua",(HERE/"UniversalTeam.lua").read_text())
mini=read("MiniHeal.lua")
mini=replace(mini,"local ORANGE={1.0,0.49,0.04}","local NEUTRAL={0.65,0.68,0.72}")
mini=mini.replace("unpack(ORANGE)","unpack(NEUTRAL)").replace("ORANGE[1],ORANGE[2],ORANGE[3]","NEUTRAL[1],NEUTRAL[2],NEUTRAL[3]")
mini=replace(mini,"-- MINI-05: fixed readable HP palette; do not use class/reaction colors.\n    if f.kind==\"target\" then r,g,b=unpack(TARGET_RED) else r,g,b=unpack(NEUTRAL) end","-- Universal class colors for each actual team unit. Target/status colors remain unchanged.\n    if f.kind==\"target\" then r,g,b=unpack(TARGET_RED) else r,g,b=teamColor(unit) end")
# Honor a partial CUSTOM_CLASS_COLORS table without losing native class colors.
mini=mini.replace("local c=class and colors and colors[class]","local c=class and ((colors and colors[class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))")
save("MiniHeal.lua",mini)
pg=read("ProfessionGuide/Core.lua")
pg=replace(pg,"function PG.GetActiveTeam()\n    local team=active()","""function PG.GetActiveTeam()
    -- Live approved party is authoritative while grouped, independent of the
    -- locally selected saved team. GUID order is stable across all clients.
    if call(IsInGroup) then
        local u=HB and HB.UniversalTeam
        if not u then return nil,{} end
        return u.LiveProfessionTeam()
    end
    local team=active()""")
pg=replace(pg,"    if not team then return nil,rows end\n    local cm=catalog()","""    local own=guid("player")
    local contains=false
    for _,slot in pairs(team and team.slots or {}) do
        if slot.guid==own then contains=true end
    end
    if not contains then
        local u=HB and HB.UniversalTeam
        if u then return u.SoloProfessionTeam() end
        return nil,rows
    end
    local cm=catalog()""")
pg=replace(pg,"    return ok and res~=false\nend\nPG.SendInventoryMessage=send","""    if not ok or res==false then return false end
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    if type(res)=="number" and success~=nil then return res==success end
    return true
end
PG.SendInventoryMessage=send""")
pg=replace(pg,'"GROUP_ROSTER_UPDATE","UNIT_CONNECTION","CHAT_MSG_ADDON"','"GROUP_ROSTER_UPDATE","PARTY_LEADER_CHANGED","UNIT_CONNECTION","CHAT_MSG_ADDON"')
pg=replace(pg,'event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_ENTERING_WORLD" or event=="UNIT_CONNECTION"','event=="GROUP_ROSTER_UPDATE" or event=="PARTY_LEADER_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="UNIT_CONNECTION"')
save("ProfessionGuide/Core.lua",pg)
core=read("Core.lua")
core=replace(core,'trustedMembers      = "Mael,Lyra,Elya,Nyra,Ayla",','trustedMembers      = "",')
core=replace(core,'preferredOrder      = "Mael,Lyra,Elya,Nyra,Ayla", -- match character names or their individual name parts','preferredOrder      = "", -- optional explicit display order')
core=replace(core,'if T and T.Active and T.Active() then return T.RoleForName(name) end','if T and T.Active and T.Active() then local role=T.RoleForName(name);if role then return role end end')
core=replace(core,'if T and T.Active and T.Active() then return T.RoleForUnit("player") end','if T and T.Active and T.Active() then local role=T.RoleForUnit("player");if role then return role end end')
core=core.replace('gatheringMapEnabled = true, -- HF24: native minimap only on Lyra\'s Mini UI','gatheringMapEnabled = false, -- explicit local gathering map preference')
core=core.replace("Mael only, dynamic Rejuv/Regrowth rows","active leader, dynamic Rejuv/Regrowth rows")
core=core.replace("Mael's click-through HoT monitor","leader's click-through HoT monitor").replace("order Mael,Lyra,Elya,Nyra,Ayla","order <character names>")
core=core.replace("Lyra gathering map","Gathering map").replace("change on Lyra outside combat","change on this character outside combat").replace("on Lyra. Toggle","on this character. Toggle")
core=core.replace("Mael HoT Monitor","Leader HoT Monitor").replace("(Mael only)","(leader only)").replace("available on Mael out of combat","available on the active leader out of combat").replace("combat on Mael","combat on the active leader")
save("Core.lua",core)
tm=read("TeamManagement.lua")
tm=replace(tm,'local legacyA={mael="mael ashgrove",lyra="lyra ashgrove",elya="elya ashgrove",nyra="nyra ashgrove",ayla="ayla ashgrove"}\n','')
tm=replace(tm,'if n==key or (legacyA[n] and legacyA[n]==key) then return true end','if n==key then return true end')
tm=replace(tm,'    return type(entry)=="table" or legacyTrusted(m.name)','''    local cm=HB.CharacterManagement
    local own=cm and cm.GetCharacter and cm.GetCharacter(m.guid)
    -- Account catalog entries are explicit ownership, not arbitrary party trust.
    return type(entry)=="table" or (type(own)=="table" and own.account~=nil) or legacyTrusted(m.name)''')
tm=block(tm,'-- Preserve the existing Team A order after the leader; other teams sort by name.','function T.GetDisplayMembers()',"""-- Saved positions, if present, are presentation only. No fixed characters.
local function sortDisplay(members,leader)
    local ranks={}
    local planner=HB.TeamPlanner
    local plan=planner and planner.Active and planner.Active()
    for i,slot in pairs(plan and plan.slots or {}) do
        if slot.guid then ranks[slot.guid]=i end
    end
    table.sort(members,function(a,b)
        if a.guid==b.guid then return false end
        if leader and a.guid==leader.guid then return true end
        if leader and b.guid==leader.guid then return false end
        local ar,br=ranks[a.guid] or 99,ranks[b.guid] or 99
        if ar~=br then return ar<br end
        local an,bn=norm(a.name) or a.name,norm(b.name) or b.name
        if an==bn then return a.guid<b.guid end
        return an<bn
    end)
    return members
end
""")
save("TeamManagement.lua",tm)
a4=read("Alpha4/Core.lua")
a4=block(a4,'HB4.Known = function(name)','HB4.Trusted = function(name)',"""HB4.Known = function(name)
    local tm=HaploBox and HaploBox.TeamManagement
    if tm and tm.IsTrustedName then return tm.IsTrustedName(name) end
    local key=HB4.Norm(name)
    if not key then return false end
    local team=HaploBoxTeam
    for _,n in ipairs(team and team.order or {}) do
        if HB4.Norm(n)==key then return true end
    end
    return false
end
""")
save("Alpha4/Core.lua",a4)
save("Alpha4/Information.lua",replace(read("Alpha4/Information.lua"),'if not team or #team == 0 then team={"Mael","Lyra","Elya","Nyra","Ayla"} end','if not team or #team == 0 then team=HaploBox and HaploBox.TeamOrder and HaploBox.TeamOrder() or {} end'))
save("Alpha4/TotalSync.lua",replace(read("Alpha4/TotalSync.lua"),"open on Mael, as party leader.","open on the current party leader."))
g=read("GatheringMap.lua")
g=block(g,"function HB.IsLyraGatheringMapClient()","local function frameReady()",'''function HB.IsGatheringMapClient()
    local guid=UnitGUID and UnitGUID("player")
    return type(guid)=="string" and not (issecretvalue and issecretvalue(guid)) and guid~=""
end
function HB.GatheringMapEnabled()
    if not HB.db or not HB.IsGatheringMapClient() then return false end
    local settings=HB.db.gatheringMapByGUID
    return type(settings)=="table" and settings[UnitGUID("player")]==true
end
function HB.WantsGatheringMiniMap()
    return HB.db and HB.db.miniHealMode and HB.GatheringMapEnabled()
end
''')
g=replace(g,'if locked() or not HB.db or not HB.IsLyraGatheringMapClient() then return false end\n    HB.db.gatheringMapEnabled=not not on','''if locked() or not HB.db or not HB.IsGatheringMapClient() then return false end
    HB.db.gatheringMapByGUID=type(HB.db.gatheringMapByGUID)=="table" and HB.db.gatheringMapByGUID or {}
    HB.db.gatheringMapByGUID[UnitGUID("player")]=not not on''')
g=g.replace("Lyra-only native Blizzard Minimap in her OWN Mini UI.","Optional native Blizzard Minimap in any character's own Mini UI.").replace("from Mael, an addon message","from the leader, an addon message").replace("original map placement on Mael or any other client","original map placement on other clients")
save("GatheringMap.lua",g)
h=read("HotMonitor.lua")
h=block(h,"local function localMael()","local function clamp(",'''local function localLeader()
    if not (IsInGroup and IsInGroup()) then return true end
    return HB.IAmLeader and HB.IAmLeader() or false
end
''')
h=h.replace("localMael()","localLeader()").replace("Mael-only, click-through","Leader-only, click-through")
h=replace(h,'    frame:SetShown(HB.db and HB.db.hotMonitorEnabled~=false and true or false)\n    local unlocked=HB.db and HB.db.hotMonitorEnabled~=false and HB.db.hotMonitorUnlocked==true','''    local show=localLeader() and HB.db and HB.db.hotMonitorEnabled~=false
    frame:SetShown(not not show)
    local unlocked=show and HB.db.hotMonitorUnlocked==true''')
h=replace(h,'"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","UNIT_AURA"','"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","PARTY_LEADER_CHANGED","PLAYER_REGEN_ENABLED","UNIT_AURA"')
save("HotMonitor.lua",h)
cfg=read("ConfigUI.lua")
cfg=cfg.replace("MAEL MINI HOT MONITOR","LEADER HOT MONITOR").replace("Sync Mael's shared UI","Sync the leader's shared UI").replace("SOURCE: CURRENT PARTY LEADER (MAEL)","SOURCE: CURRENT PARTY LEADER")
cfg=replace(cfg,'if not (HB.IsLyraGatheringMapClient and HB.IsLyraGatheringMapClient()) then return "Gathering Map: LYRA" end\n            return HB.db.gatheringMapEnabled==false and "Gathering Map: OFF" or "Gathering Map: ON"','return HB.GatheringMapEnabled and HB.GatheringMapEnabled() and "Gathering Map: ON" or "Gathering Map: OFF"')
cfg=replace(cfg,'if HB.IsLyraGatheringMapClient and HB.IsLyraGatheringMapClient() and HB.SetGatheringMapEnabled then\n                HB.SetGatheringMapEnabled(HB.db.gatheringMapEnabled==false)','if HB.SetGatheringMapEnabled and HB.GatheringMapEnabled then\n                HB.SetGatheringMapEnabled(not HB.GatheringMapEnabled())')
save("ConfigUI.lua",cfg)
cb=read("ControlBar.lua")
cb=replace(cb,'local gather=HB.IsLyraGatheringMapClient and HB.IsLyraGatheringMapClient()\n    stateButton(29,gather and (HB.db.gatheringMapEnabled==false and "OFF" or "ON") or "LYRA",\n        gather and (HB.db.gatheringMapEnabled==false and RED or GREEN) or OFF)','local gather=HB.GatheringMapEnabled and HB.GatheringMapEnabled()\n    stateButton(29,gather and "ON" or "OFF",gather and GREEN or RED)')
cb=cb.replace('Lyra-only Blizzard gathering minimap inside her own Mini UI.','Optional Blizzard gathering minimap in the local Mini UI.')
cb=replace(cb,'local on=HB.db and HB.db.gatheringMapEnabled~=false','local on=HB.GatheringMapEnabled and HB.GatheringMapEnabled()')
save("ControlBar.lua",cb)
# Loot functionality is not promoted by this core-only stage. Druid-specific
# equipment/scale/role logic requires its own mixed-class validation.
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Universal_Core_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items():z.writestr(n,changes.get(n,data))
    for n,data in changes.items():
        if n not in original:z.writestr(n,data)
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)|set(changes)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)&set(original)
    z.extractall(d);addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"):subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_universal.lua"),str(addon)],check=True)
    assert "HB.db.gatheringMapEnabled" not in (addon/"ControlBar.lua").read_text()
    assert "HB.SetGatheringMapEnabled(not on)" in (addon/"ControlBar.lua").read_text()
    for folder,test in [
        ("jcdrbox-material-engine","test_materials.lua"),("jcdrbox-syndicator-integration","test_inventory.lua"),
        ("jcdrbox-farming-guide","test_farming.lua"),("jcdrbox-profession-tooltip","test_advisor.lua"),
        ("jcdrbox-syndicator-cross-account","test_stock.lua"),("jcdrbox-buff-classification","test_buffs.lua"),
        ("jcdrbox-debuff-layout","test_debuffs.lua"),("jcdrbox-follow-indicator-borders","test_borders.lua")]:
        p=HERE.parent/folder/test
        subprocess.run(["lua5.1",str(p),str(addon)],check=True)
report={"version":VERSION,"base":BASE_COMMIT,"base_zip":BASE_PATH,"base_sha256":BASE_SHA,
"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),
"unchanged_files":len(original)-len(set(changes)&set(original)),"lua_5_1_syntax":"PASS","zip_crc":"PASS",
"universal_roster_class_colors_mock":"PASS","profession_inventory_buff_regressions":"PASS",
"scope":"Core phase only: dynamic Mini UI class colors, live approved GUID roster profession and inventory sync, account catalog trust, generic leader UI labels, per-character opt-in gathering map, active leader HoT monitor.",
"remaining":"LootPlanner, LootAdvisor, LootHover and other legacy name/role-specific workflows require separate mixed-class refactor and validation.",
"ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
