local dir=arg[1]
local f=assert(io.open(dir.."/Auras.lua"));local a=f:read("*a");f:close()
local chunk=assert(a:match("(local SELF_AURAS,PARTY_AURAS=.-)\nlocal function isTrackingAura"))
local units,known={},{}
local disabled={}
local function family(a)
    local n=a.name:lower()
    if n=="mark of the wild" or n=="gift of the wild" then return "mark" end
    if n=="thorns" then return "thorns" end
    if n=="arcane intellect" then return "intellect" end
    if n=="power word: fortitude" then return "fortitude" end
    if n:find("blessing of ",1,true) then return "blessing" end
    if n=="well-rested" then return "xp" end
    if n=="camp benefits" then return "camp" end
    if n=="well fed" then return "food" end
end
local classBy={mark="DRUID",thorns="DRUID",intellect="MAGE",fortitude="PRIEST",blessing="PALADIN"}
local function standard(f)
    if disabled[f] then return false end
    if not classBy[f] then return true end
    for _,v in pairs(units) do if v==classBy[f] then return true end end
    return false
end
local prefix=[[
local units,known,family,partyStandard=...
local function safe(v)return v~=nil end
local function cleanText(v)return type(v)=="string" and v:lower() or "" end
local function UnitExists(u)return units[u]~=nil end
local function UnitClass(u)return units[u],units[u] end
local function IsInGroup()return true end
local function UnitIsUnit(a,b)return a==b end
local function IsPlayerSpell(id)return known[id]==true end
]]
local ctx,classify=assert(loadstring(prefix.."\n"..chunk.."\nreturn buffContext,isPartySustainableAura"))(units,known,family,standard)
local function set(t)
    for k in pairs(units) do units[k]=nil end
    for k,v in pairs(t) do units[k]=v end
end
local function check(want,name,recipient,src,id)
    local actual=classify({name=name,source=src,id=id},ctx(recipient))
    assert(actual==want,name.." "..tostring(actual).." expected "..tostring(want))
end
for _,pair in ipairs({
    {"DRUID","Barkskin"},{"MAGE","Mana Shield"},{"WARRIOR","Shield Block"},
    {"PALADIN","Seal of Righteousness"},{"HUNTER","Aspect of the Hawk"},
    {"ROGUE","Slice and Dice"},{"PRIEST","Inner Fire"},{"SHAMAN","Lightning Shield"},{"WARLOCK","Demon Armor"}
}) do
    set({player=pair[1],party1=pair[1]})
    check(true,pair[2],"player","player")
    check(true,pair[2],"party1","party1")
    check(true,pair[2],"party1",nil)
    check(false,pair[2],"party1","player")
    check(false,"Elixir of Fortitude","player","player")
end
set({player="MAGE",party1="MAGE"})
check(true,"Frost Armor","party1","party1")
check(true,"Arcane Intellect","player","party1")
check(false,"Blessing of Kings","player","target",20217)
check(false,"Mana Shield","player","target")
check(false,"Mana Shield","player","party1")
set({player="DRUID",party1="MAGE",party2="PALADIN",party3="PRIEST",party4="WARRIOR"})
check(true,"Mark of the Wild","party1","player")
check(true,"Thorns","party1","player")
check(true,"Well Fed","player",nil)
check(true,"Well-Rested","player",nil)
check(true,"Camp Benefits","player",nil)
check(true,"Blessing of Kings","player","party2",20217)
check(false,"Blessing of Kings","player","target",20217)
check(true,"Power Word: Shield","party1","party3")
check(true,"Battle Shout","player","party4")
check(false,"Power Word: Shield","player","target")
disabled.mark=true;check(false,"Mark of the Wild","player","player");disabled.mark=nil
set({player="PALADIN",party1="MAGE"})
check(false,"Blessing of Kings","party1","target",20217)
known[20217]=true;check(true,"Blessing of Kings","party1","target",20217)
check(false,"Blessing of Wisdom","party1","target",19742)
known[20217]=nil
set({player="WARLOCK",pet="WARRIOR",party1="ROGUE"})
check(true,"Blood Pact","party1","pet")
set({player="SHAMAN",party1="PRIEST"})
check(true,"Water Breathing","party1","player")
check(false,"Frost Armor","player","player")
assert(a:find("local context=buffContext(r.unit)",1,true))
assert(a:find("isPartySustainableAura(buff,context)",1,true))
assert(a:find('if partyStandard(f) and not found[f] then',1,true))
print("BUF-12: all nine class self auras, mixed team sources, Mage, outsider Kings, local learned spell, unknown external/consumable, Druid/required-family regressions PASS")
