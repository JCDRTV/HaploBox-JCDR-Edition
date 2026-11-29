#!/usr/bin/env python3
"""Build a test candidate from the exact published JB26.3.24b ZIP; never edit a manifest."""
from pathlib import Path
import hashlib, json, shutil, subprocess, zipfile, re
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent.parent
BASE_COMMIT="cf3969c36f676d642301b63fddf2745b6d9297e4"
BASE_PATH="distribution/jcdrbox-assist-migration/output/JCDRbox_JB26.3.24b_Assist_Migration_TEST.zip"
BASE_SHA="476080f4af9d8c478f675cc8c07a9c26ce444d325937227a97c7044b17c6a7a8"
VERSION="JB26.3.25"
out=HERE/"output";out.mkdir(exist_ok=True)
work=HERE/"work"
if work.exists(): shutil.rmtree(work)
work.mkdir()
base=subprocess.check_output(["git","show",f"{BASE_COMMIT}:{BASE_PATH}"],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA,"Base checksum mismatch"
import io
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    for member in z.infolist():
        assert Path(member.filename).parts[0]=="HaploBox" and ".." not in Path(member.filename).parts
    z.extractall(work)
addon=work/"HaploBox"
data=addon/"ProfessionGuide/Data.lua"
s=data.read_text()
old='PG.ORDER = {"BS", "LW", "ENG", "TAIL", "ALCH", "ENCH", "MIN", "HERB", "SKIN"}'
assert s.count(old)==1
s=s.replace(old,'PG.ORDER = {"FISH", "COOK", "FA", "BS", "LW", "ENG", "TAIL", "ALCH", "ENCH", "MIN", "HERB", "SKIN"}\nPG.SECONDARY = {FISH=true, COOK=true, FA=true}')
s=s.replace('PG.PREFIX = "HBPG1"','PG.PREFIX = "HBPG2"')
s=s.replace('PG.VERSION = "HF26.PG.1-TEST"','PG.VERSION = "JB26.3.25-TEST"')
s=s.replace('PG.PROFESSIONS = {','PG.PROFESSIONS = {\n    FISH={name="Fishing",id=356,icon="Interface\\\\Icons\\\\Trade_Fishing"},\n    COOK={name="Cooking",id=185,icon="Interface\\\\Icons\\\\INV_Misc_Food_15"},\n    FA={name="First Aid",id=129,icon="Interface\\\\Icons\\\\Spell_Holy_Heal"},')
s=s.replace('PG.BY_NAME = {','PG.BY_NAME = {\n    ["fishing"]="FISH", ["cooking"]="COOK", ["first aid"]="FA",')
data.write_text(s)
core=addon/"ProfessionGuide/Core.lua"
s=core.read_text()
assert s.count("function PG.GetRoster()")==1
scanner=s.split("function PG.GetRoster()",1)[0]
scanner=scanner.replace("if not old or newSkill > old.skill then","if not old or newSkill > old.skill or (newSkill == old.skill and (tonumber(info.maxSkillLevel) or 0)>old.cap) then")
core.write_text(scanner+(HERE/"CoreTail.lua").read_text())
ui=addon/"ProfessionGuide/UI.lua";ui.write_text((HERE/"UI.lua").read_text())
toc=addon/"HaploBox.toc"
s=toc.read_text()
assert s.count("## Version: JB26.3.24b")==1
toc.write_text(s.replace("## Version: JB26.3.24b","## Version: "+VERSION))
for lua in addon.rglob("*.lua"):
    subprocess.run(["luac5.1","-p",str(lua)],check=True)
subprocess.run(["lua5.1",str(HERE/"test_core.lua"),str(addon)],check=True)
zip_path=out/("JCDRbox_"+VERSION+"_Profession_Core_TEST.zip")
with zipfile.ZipFile(zip_path,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for p in sorted(addon.rglob("*")):
        if p.is_file(): z.write(p,p.relative_to(work).as_posix())
with zipfile.ZipFile(zip_path) as z: assert z.testzip() is None
report={"version":VERSION,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(zip_path.read_bytes()).hexdigest(),"lua_5_1_syntax":"PASS","core_mock_tests":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
