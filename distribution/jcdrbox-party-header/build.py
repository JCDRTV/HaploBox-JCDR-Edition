from pathlib import Path
import hashlib, io, json, subprocess, tempfile, zipfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BASE_COMMIT="f4241451c9bfc5f2de26389f3f3da506784fff35"
BASE_PATH="distribution/jcdrbox-macro-startup/output/JCDRbox_JB26.3.27_Macro_Startup_TEST.zip"
BASE_SHA="c00f68fe9ec1d6e34c929c94fd586e8ae9ee33e592801fdd7b892d43a2058714"
VERSION="JB26.3.28"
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
save("HaploBox.toc",replace(read("HaploBox.toc"),"## Version: JB26.3.27","## Version: "+VERSION))
s=read("Party.lua")
s=block(s,"HB.CURRENCY_MIN_SPAN=128","local C = {",'''-- JB26.3.28: one geometry for all player rows and Team Total.
HB.CURRENCY_MIN_SPAN=105
HB.PARTY_BAG_MIN=27
local function resourceNumber(n)
    return type(n)=="number" and not secret(n) and n>=0 and n==n and n<math.huge
end
local function digitWidth(n,minimum)
    local digits=resourceNumber(n) and #string.format("%.0f",math.floor(n)) or minimum
    return math.max(minimum,digits)*8+3
end
function HB.CurrencySpanForCopper(copper)
    if not resourceNumber(copper) then return HB.CURRENCY_MIN_SPAN end
    return 78+digitWidth(math.floor(copper/10000),3)
end
function HB.PartyBagSpan(bags)
    return digitWidth(bags,3)
end
function HB.PartyHeaderMinWidth(nameW,coins,bags)
    -- 62 = left padding + level + role + gaps. Crown and its clearance
    -- are reserved on every row; bag/coin columns are shared.
    return math.ceil(62+math.max(35,nameW)+16+8+12+coins+8+bags+2+14)
end
function HB.CreateCurrencyCells(parent,anchor)
    local cells={}
    local function number(offset,width)
        local f=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        f:SetJustifyH("RIGHT");f:SetJustifyV("MIDDLE")
        f:SetWordWrap(false)
        f:SetSize(width,21)
        f:SetPoint("RIGHT",anchor,"RIGHT",-offset,0)
        f:SetTextColor(1,0.89,0.67,1)
        if STANDARD_TEXT_FONT then f:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE") end
        f:SetShadowOffset(1,-1)
        return f
    end
    local function coin(name,offset)
        local icon=parent:CreateTexture(nil,"OVERLAY")
        icon:SetTexture("Interface\\\\MoneyFrame\\\\UI-"..name.."Icon")
        icon:SetSize(10,10)
        icon:SetPoint("RIGHT",anchor,"RIGHT",-offset,0)
        return icon
    end
    cells.cIcon=coin("Copper",0)
    cells.c=number(12,19)
    cells.sIcon=coin("Silver",33)
    cells.s=number(45,19)
    cells.gIcon=coin("Gold",66)
    cells.g=number(78,27)
    for _,cell in pairs(cells) do cell:SetShown(false) end
    return cells
end
function HB.SetCurrencyCells(cells,copper,span)
    if not cells then return end
    local valid=resourceNumber(copper)
    for _,cell in pairs(cells) do cell:SetShown(valid) end
    if not valid then return end
    local gold=math.floor(copper/10000)
    cells.g:SetWidth(math.max(27,(span or HB.CURRENCY_MIN_SPAN)-78))
    cells.g:SetText(string.format("%.0f",gold))
    cells.s:SetText(tostring(math.floor(copper%10000/100)))
    cells.c:SetText(tostring(math.floor(copper%100)))
end
function HB.LayoutPartyResourceColumns(parent,anchor,bag,icon,width,y)
    anchor:ClearAllPoints()
    anchor:SetPoint("RIGHT",parent,"TOPLEFT",width-12,y)
    anchor:SetSize(HB.currencySpanWidth or HB.CURRENCY_MIN_SPAN,21)
    bag:ClearAllPoints()
    bag:SetPoint("RIGHT",anchor,"LEFT",-8,0)
    bag:SetSize(HB.partyBagWidth or HB.PARTY_BAG_MIN,21)
    icon:ClearAllPoints()
    icon:SetPoint("RIGHT",bag,"LEFT",-2,0)
    icon:SetSize(14,14)
end

''')
s=replace(s,"local pendingLayout = false\nlocal displayPrefix         -- shared first word of all team names, hidden in the rows","local pendingLayout = false\nlocal sizeContainer -- resource events can request an out-of-combat reflow")
s=block(s,"local function sharedPrefix(names)","-- ---------------------------------------------------------------- sizes",'''local function displayName(name)
    -- Keep the complete identity on r.name; only the visible label changes.
    if type(name)~="string" or secret(name) then return "?" end
    return name:match("^([^%s%-]+)") or name
end
local function headerNameWidth(label)
    local text=label:GetText() or ""
    if secret(text) then return 35 end
    local method=label.GetUnboundedStringWidth
    local ok,w=false,nil
    if method then ok,w=pcall(method,label) end
    if ok and type(w)=="number" and not secret(w) and w>0 then
        return math.max(1,math.ceil(w)+2)
    end
    -- Conservative fallback for clients without unbounded text measurement.
    return math.max(1,#text*14+2)
end

''')
s=replace(s,"local function rowW() return math.min(MAX_W, math.max(MIN_W, HB.db.teamW or 250)) end",'''local function rowW()
    return math.max(HB.partyHeaderMinWidth or MIN_W,math.min(MAX_W,math.max(MIN_W,HB.db.teamW or 250)))
end
HB.PartyHeaderWidth=rowW''')
s=replace(s,'''	if HB.db.teamClassColors then
		r.nameText:SetTextColor(math.min(1, cr * 1.1 + 0.08), math.min(1, cg * 1.1 + 0.08), math.min(1, cb * 1.1 + 0.08))
	else
		r.nameText:SetTextColor(C.name[1], C.name[2], C.name[3])
	end''','''    local nr,ng,nb=classColor(classFileFor(r))
    if nr then r.nameText:SetTextColor(nr,ng,nb)
    else r.nameText:SetTextColor(C.name[1],C.name[2],C.name[3]) end''')
s=block(s,"    -- Level | Name ... free slots | Gold: all inside one short header.","    r.health:ClearAllPoints()",'''    -- Same center line and resource columns for every row.
    local centerY=-math.floor(headerH/2)
    r.levelText:ClearAllPoints()
    r.levelText:SetPoint("LEFT",r,"TOPLEFT",7,centerY)
    r.levelText:SetSize(34,21)
    r.levelText:SetJustifyV("MIDDLE")
    r.blizzardRoleIcon:ClearAllPoints()
    r.blizzardRoleIcon:SetPoint("LEFT",r.levelText,"RIGHT",3,0)
    r.blizzardRoleFallback:ClearAllPoints()
    r.blizzardRoleFallback:SetPoint("LEFT",r.levelText,"RIGHT",3,0)
    r.healerMark:ClearAllPoints()
    r.healerMark:SetPoint("CENTER",r.blizzardRoleIcon,"CENTER",0,0)
    r.nameText:ClearAllPoints()
    r.nameText:SetPoint("LEFT",r.blizzardRoleIcon,"RIGHT",4,0)
    r.nameText:SetHeight(21)
    r.nameText:SetJustifyV("MIDDLE")
    r.nameText:SetWordWrap(false)
    r.nameText:SetWidth(headerNameWidth(r.nameText))
    r.leaderCrown:ClearAllPoints()
    r.leaderCrown:SetPoint("LEFT",r.nameText,"RIGHT",3,0)
    HB.LayoutPartyResourceColumns(r,r.goldText,r.bagText,r.bagIcon,W,centerY)

''')
s=replace(s,'if STANDARD_TEXT_FONT then r.bagText:SetFont(STANDARD_TEXT_FONT,11,"OUTLINE") end','if STANDARD_TEXT_FONT then r.bagText:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE") end')
s=replace(s,'r.bagIcon:SetSize(18,18)','r.bagIcon:SetSize(14,14)')
s=replace(s,"    local entries,span,teamMoney={},HB.CURRENCY_MIN_SPAN,0","    local entries,span,teamMoney={},HB.CURRENCY_MIN_SPAN,0\n    local bagSpan,teamBags,nameW=HB.PARTY_BAG_MIN,0,35")
s=replace(s,'''            entries[#entries+1]={row=r,data=d}
            if d and type(d.gold)=="number" and not secret(d.gold) and d.gold>=0 then''','''            entries[#entries+1]={row=r,data=d}
            nameW=math.max(nameW,headerNameWidth(r.nameText))
            if d and resourceNumber(d.bags) then
                bagSpan=math.max(bagSpan,HB.PartyBagSpan(d.bags))
                teamBags=teamBags+d.bags
            end
            if d and resourceNumber(d.gold) then''')
s=replace(s,'''    span=math.max(span,HB.CurrencySpanForCopper(teamMoney))
    HB.currencySpanWidth=span''','''    span=math.max(span,HB.CurrencySpanForCopper(teamMoney))
    bagSpan=math.max(bagSpan,HB.PartyBagSpan(teamBags))
    local minimum=HB.PartyHeaderMinWidth(nameW,span,bagSpan)
    local geometryChanged=span~=HB.currencySpanWidth or bagSpan~=HB.partyBagWidth or minimum~=HB.partyHeaderMinWidth
    if geometryChanged and InCombatLockdown and InCombatLockdown() then
        pendingLayout=true
        return
    end
    HB.currencySpanWidth,HB.partyBagWidth,HB.partyHeaderMinWidth=span,bagSpan,minimum
    if geometryChanged and container and container:IsShown() and sizeContainer then sizeContainer() end''')
s=replace(s,'        r.bagText:SetSize(31,21)','        r.bagText:SetSize(bagSpan,21)')
s=block(s,"        if r.levelText and r.nameText then\n            local w=r:GetWidth()","    if HB.RefreshResourceSummary then HB.RefreshResourceSummary() end",'''    end
''')
s=replace(s,'''		r.healerMark:ClearAllPoints()
		if isLeader then r.healerMark:SetPoint("LEFT", r.leaderCrown, "RIGHT", 3, 0)
		else r.healerMark:SetPoint("LEFT", r.nameText, "RIGHT", 4, 0) end''','''        -- Role geometry is fixed by sizeRow; do not move icons in combat.''')
s=replace(s,'local fallback=plannedLabel and (not roleVisible or assigned~=(planned=="dps" and "DAMAGER" or planned:upper()))','local fallback=plannedLabel and not roleVisible')
s=block(s,"            local anchor=isLeader and r.leaderCrown or r.nameText","            if fallback then","")
s=replace(s,"local function sizeContainer()","sizeContainer=function()")
s=replace(s,"\tdisplayPrefix = sharedPrefix(names)\n","")
save("Party.lua",s)
s=read("ControlBar.lua")
s=replace(s,'summaryGold:SetJustifyH("LEFT") -- shown only when team data is unknown','summaryGold:SetJustifyH("RIGHT") -- shown only when team data is unknown')
s=replace(s,'if STANDARD_TEXT_FONT then summaryGold:SetFont(STANDARD_TEXT_FONT,13,"OUTLINE") end','if STANDARD_TEXT_FONT then summaryGold:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE") end')
s=block(s,"    -- Team totals: larger display than the individual character headers.","    summaryBags=font(header,","")
s=replace(s,'if STANDARD_TEXT_FONT then summaryBags:SetFont(STANDARD_TEXT_FONT,13,"OUTLINE") end','if STANDARD_TEXT_FONT then summaryBags:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE") end')
s=replace(s,'summaryBagIcon:SetSize(18,18)','summaryBagIcon:SetSize(14,14)')
s=replace(s,'local headerW=math.max(w+55,parentW,320)','local headerW=math.max(w+55,parentW,320,HB.PartyHeaderWidth()+140)')
s=replace(s,'    header.label:SetWidth(math.max(65,headerW-132))','    header.label:SetWidth(math.max(65,HB.PartyHeaderWidth()-((HB.currencySpanWidth or HB.CURRENCY_MIN_SPAN)+(HB.partyBagWidth or HB.PARTY_BAG_MIN)+48)))')
s=replace(s,'    local complete=count>=1 and fresh','''    local complete=count>=1 and fresh
    -- The resource event owns the shared geometry. Avoid drawing a new total
    -- in an old, narrower column before that event has reflowed the rows.
    if complete and (HB.CurrencySpanForCopper(money)>(HB.currencySpanWidth or HB.CURRENCY_MIN_SPAN)
        or HB.PartyBagSpan(free)>(HB.partyBagWidth or HB.PARTY_BAG_MIN)) then
        complete=false
    end''')
s=block(s,"    -- TB19.1g: money columns are content-sized","end\nfunction HB.ResetControlPosition()",'''    header.label:SetText("Team Total")
    if InCombatLockdown and InCombatLockdown() then deferred=true;return end
    -- Both parents start at the party's left edge; the controls/status area
    -- to the right of the player bars is not part of the currency grid.
    local width=first and first:GetWidth() or HB.PartyHeaderWidth()
    HB.LayoutPartyResourceColumns(header,summaryGold,summaryBags,summaryBagIcon,width,-12)
''')
save("ControlBar.lua",s)
out=HERE/"output";out.mkdir(exist_ok=True)
target=out/("JCDRbox_"+VERSION+"_Party_Header_TEST.zip")
with zipfile.ZipFile(target,"w",compression=zipfile.ZIP_DEFLATED) as z:
    for n,data in original.items(): z.writestr(n,changes.get(n,data))
with tempfile.TemporaryDirectory() as d,zipfile.ZipFile(target) as z:
    assert z.testzip() is None and set(z.namelist())==set(original)
    assert {n for n in original if z.read(n)!=original[n]}==set(changes)
    z.extractall(d)
    addon=Path(d)/"HaploBox"
    for p in addon.rglob("*.lua"): subprocess.run(["luac5.1","-p",str(p)],check=True)
    subprocess.run(["lua5.1",str(HERE/"test_header.lua"),str(addon)],check=True)
    for name,commit,path,args in [
        ("test_startup.lua","f4241451c9bfc5f2de26389f3f3da506784fff35","distribution/jcdrbox-macro-startup/test_startup.lua",[str(addon)]),
        ("test_macro.lua","e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_macro.lua",[str(addon)]),
        ("test_sync.lua","e4c5f5d8ee750fbbc7499f24ea4778fceadf8624","distribution/jcdrbox-quality-performance/test_sync.lua",[str(addon)]),
        ("test_box.lua","cf3969c36f676d642301b63fddf2745b6d9297e4","distribution/jcdrbox-assist-migration/test_box.lua",[str(addon/"BoxMode.lua"),str(addon/"Gameplay.lua")])]:
        p=Path(d)/name
        p.write_bytes(subprocess.check_output(["git","show",commit+":"+path],cwd=ROOT))
        subprocess.run(["lua5.1",str(p),*args],check=True)
    old=original["HaploBox/Party.lua"].decode()
    new=changes["HaploBox/Party.lua"].decode()
    for a,b in [("local function geometry()","local function sizeRow("),("    r.health:ClearAllPoints()","-- ----------------------------------------------------------------"),("local remoteCasts, fiveSRAt","-- ---------------------------------------------------------------- handle")]:
        if a=="    r.health:ClearAllPoints()": continue
        assert old[old.index(a):old.index(b,old.index(a))]==new[new.index(a):new.index(b,new.index(a))]
    assert new.count("C_Timer.NewTicker")==old.count("C_Timer.NewTicker")
    assert new.count('SetAttribute("unit"')==old.count('SetAttribute("unit"')
report={"version":VERSION,"base":BASE_COMMIT,"base_sha256":BASE_SHA,"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"modified_files":sorted(changes),"unchanged_files":len(original)-len(changes),"lua_5_1_syntax":"PASS","party_header_geometry_mock":"PASS","startup_mock":"PASS","macro_recovery_mock":"PASS","profession_sync_mock":"PASS","existing_box_regression":"PASS","zip_crc":"PASS","ingame":"OPEN","manifest":"NOT UPDATED"}
(out/"build-report.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
