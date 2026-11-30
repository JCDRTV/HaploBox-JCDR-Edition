from pathlib import Path
import hashlib, io, json, subprocess, tempfile, zipfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="e3457ff9bc1e5a1774e6a46146edfd27506e8c08"
BASE_PATH="distribution/jcdrbox-party-header/output/JCDRbox_JB26.3.28_Party_Header_TEST.zip"
BASE_SHA="de091f5acf4107bbdd6a5d94058e1572149945c36ef9cf83b0b27eeb06443782"
VERSION="JB26.3.29"
base=subprocess.check_output(["git","show",BASE_COMMIT+":"+BASE_PATH],cwd=ROOT)
assert hashlib.sha256(base).hexdigest()==BASE_SHA
with zipfile.ZipFile(io.BytesIO(base)) as z:
    assert z.testzip() is None
    original={n:z.read(n) for n in z.namelist()}
changes={}
def replace(s,old,new):
    assert s.count(old)==1, repr(old)
    return s.replace(old,new,1)
def block(s,start,end,new):
    assert s.count(start)==1 and s.count(end)==1,(start,end)
    a=s.index(start);b=s.index(end,a)
    return s[:a]+new+s[b:]
def read(n): return original["HaploBox/"+n].decode()
def save(n,s): changes["HaploBox/"+n]=s.encode()
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.28","## Version: "+VERSION))
s=read("Party.lua")
s=replace(s,'''	r.health:SetStatusBarColor(cr, cg, cb)
	r.health.back:SetColorTexture(cr * 0.28, cg * 0.28, cb * 0.28, 0.9)''','''    -- Retain the existing configurable color for partial/secret HP.
    -- updateHealth selects orange only when full health is readable.
    r.hpBaseR,r.hpBaseG,r.hpBaseB=cr,cg,cb
    r.health:SetStatusBarColor(cr,cg,cb)
    r.health.back:SetColorTexture(cr * 0.28, cg * 0.28, cb * 0.28, 0.9)''')
s=replace(s,'''    local tickH, xpH = 3, 15
    local square = hpH + manaH + castH + tickH + xpH + 6''','''    -- Reclaim the old 3px 5SR track, its 1px gap and 3px from XP.
    -- The total row/tile/aura geometry is exactly unchanged.
    local tickH,xpH=0,12
    hpH=hpH+7
    local square=hpH+manaH+castH+xpH+5''')
s=replace(s,'''    if r.hpIndexText then r.hpIndexText:SetWidth(math.max(56,barW-76)) end
    r.power:SetSize(barW, manaH)
    r.fiveSR:SetSize(barW, tickH)''','''    if r.hpIndexText then r.hpIndexText:SetSize(math.max(56,barW-76),hpH) end
    r.power:SetSize(barW, manaH)
    if r.fiveSR then
        r.fiveSR:SetSize(5,math.max(1,manaH-4))
    end''')
s=replace(s,'''    r.hpIndexText:SetTextColor(1,1,0.98,1)''','''    r.hpIndexText:SetTextColor(1,1,1,1)''')
s=replace(s,'''	r.pctText:SetJustifyH("RIGHT")
	r.pctText:SetShadowOffset(1, -1)''','''	r.pctText:SetJustifyH("RIGHT")
    r.pctText:SetJustifyV("MIDDLE")
    r.pctText:SetTextColor(1,1,1,1)
	r.pctText:SetShadowOffset(1, -1)''')
s=block(s,'''    -- Party-wide 5-second-rule timer. Full muted track is the ready state;''','''    -- Always-visible casting track, activated on observed casts/channels.''','''    -- Decorative 5SR marker INSIDE the mana bar, not a second track.
    -- Existing 20Hz local refresh drives it; no scripts/timers/messages added.
    r.fiveSR=r.power:CreateTexture(nil,"OVERLAY")
    r.fiveSR:SetColorTexture(0.20,0.96,0.87,1)
    r.fiveSR:SetSize(5,math.max(1,r.power:GetHeight()-4))
    r.fiveSR:SetPoint("LEFT",r.power,"LEFT",2,0)
    r.fiveSR:Hide()
''')
s=replace(s,'r.castBar:SetPoint("TOPLEFT",r.fiveSR,"BOTTOMLEFT",0,-1)','r.castBar:SetPoint("TOPLEFT",r.power,"BOTTOMLEFT",0,-1)')
s=replace(s,'''	r.xpLeft:SetJustifyH("LEFT")
	r.xpLeft:SetShadowOffset(1, -1)''','''	r.xpLeft:SetJustifyH("LEFT")
    r.xpLeft:SetJustifyV("MIDDLE")
    r.xpLeft:SetTextColor(1,1,1,1)
	r.xpLeft:SetShadowOffset(1, -1)''')
s=replace(s,'''	r.restRight:SetJustifyH("RIGHT")
	r.restRight:SetShadowOffset(1, -1)''','''	r.restRight:SetJustifyH("RIGHT")
    r.restRight:SetJustifyV("MIDDLE")
    r.restRight:SetTextColor(1,1,1,1)
	r.restRight:SetShadowOffset(1, -1)''')
s=replace(s,'''    local current,total=readableHP(h),readableHP(m)''','''    -- Never compare secret HP; native StatusBar and prediction stay in charge.
    if type(h)=="number" and type(m)=="number" and not secret(h) and not secret(m) and m>0 and h>=m then
        r.health:SetStatusBarColor(1.0,0.49,0.12)
    else
        r.health:SetStatusBarColor(r.hpBaseR or C.health[1],r.hpBaseG or C.health[2],r.hpBaseB or C.health[3])
    end
    local current,total=readableHP(h),readableHP(m)''')
s=replace(s,'''r.hpIndexText:SetText(current and total and (current.." / "..total) or "HP ?")''','''r.hpIndexText:SetText(current and total and ("HP "..current.." / "..total) or "HP ?")''')
s=replace(s,'''	if not maximum or maximum <= 0 then
		r.xpLeft:SetText("--") r.restRight:SetText("")''','''	if not maximum or maximum <= 0 then
        r.xp:SetMinMaxValues(0,1) r.xp:SetValue(0)
        r.xpRested:SetMinMaxValues(0,1) r.xpRested:SetValue(0)
		r.xpLeft:SetText("--") r.restRight:SetText("")''')
s=block(s,"local function updateFiveSR(r)","function HB.ReceivePulse(sender,code,arg)",'''-- 5SR describes the existing spend timer, not the natural regen tick.
-- No spend/no valid unit/expired timer = no marker.
local function fiveSRPosition(started,now,width,markerWidth)
    if type(started)~="number" or type(now)~="number" then return nil end
    local elapsed=now-started
    if elapsed<0 or elapsed>=5 then return nil end
    return 2+math.max(0,width-markerWidth-4)*elapsed/5
end
local function updateFiveSR(r)
    if not r.fiveSR then return end
    local key=r.name and HB.Norm(r.name)
    local started=key and fiveSRAt[key]
    if not started then r.fiveSR:Hide();return end
    local u=r.unit
    if not u or not UnitExists(u) or safe(UnitIsConnected,u)==false or safe(UnitIsDeadOrGhost,u) then
        r.fiveSR:Hide()
        if key then fiveSRAt[key]=nil end
        return
    end
    local x=fiveSRPosition(started,GetTime(),r.power:GetWidth(),r.fiveSR:GetWidth())
    if not x then
        r.fiveSR:Hide()
        if key then fiveSRAt[key]=nil end
        return
    end
    r.fiveSR:ClearAllPoints()
    r.fiveSR:SetPoint("LEFT",r.power,"LEFT",x,0)
    r.fiveSR:Show()
end
''')
save("Party.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Party_Bars_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items(): z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d)
    addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"): subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_bars.lua"),str(addon)],check=True)
    for name,commit,path,args in [
        ("test_header.lua",BASE_COMMIT,"distribution/jcdrbox-party-header/test_header.lua",[str(addon)]),
        ("test_startup.lua","f4241451c9bfc5f2de26389f3f3da506784fff35","distribution/jcdrbox-macro-startup/test_startup.lua",[str(addon)]),
        ("test_macro.lua","e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_macro.lua",[str(addon)]),
        ("test_sync.lua","e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_sync.lua",[str(addon)]),
        ("test_box.lua","cf3969c36f676d642301b63fddf2745b6d9297e4","distribution/jcdrbox-assist-migration/test_box.lua",[str(addon/"BoxMode.lua"),str(addon/"Gameplay.lua")])]:
        p=Path(d)/name
        p.write_bytes(subprocess.check_output(["git","show",commit+":"+path],cwd=ROOT))
        subprocess.run(["lua5.1",str(p),*args],check=True)
    old=original["HaploBox/Party.lua"].decode()
    new=changes["HaploBox/Party.lua"].decode()
    for a,b in [("function HB.ReceivePulse(sender,code,arg)","-- ---------------------------------------------------------------- handle"),("local function updateCast(r)","local function updateFiveSR(r)")]:
        oldblock=old[old.index(a):old.index(b,old.index(a))]
        newblock=new[new.index(a):new.index(b,new.index(a))]
        if a=="local function updateCast(r)": newblock=newblock.split("-- 5SR describes")[0]
        assert oldblock==newblock
    for token in ["C_Timer.NewTicker","C_Timer.After",'SetAttribute("unit"',"HB.SendTeamMessage"]:
        assert new.count(token)==old.count(token)
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","party_bars_mock":"PASS","party_header_geometry_mock":"PASS","startup_mock":"PASS","macro_recovery_mock":"PASS","profession_sync_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
