local dir=arg[1]
local function read(n)local f=assert(io.open(dir.."/"..n));local s=f:read("*a");f:close();return s end
local box,lib=read("BoxMode.lua"),read("MacroLibrary.lua")
local reg,macros,edits={}, {},0
local HB={db={boxMode=false},GetExplicitMacroKind=function()return "assist" end}
local pre=[[
local HB,reg,macros,editsRef=...
local function locked()return false end
local function registry()return reg end
local function macroBody(name)return macros[name] end
local function sameBody(a,b)return type(a)=="string" and a==b end
local function changeMacro(name,b)macros[name]=b;editsRef.n=editsRef.n+1;return true end
local function leaderToken()return "party1" end
local function desiredProfile(enabled)return enabled and "on" or "off" end
]]
local generator=assert(box:match("(local function legacyAssistBody.-)\nlocal function desiredProfile"))
local known=assert(box:match("(local function knownBody.-)\n%-%- Fixed F3"))
local apply=assert(box:match("(local function updateMacros%(enabled%).-)\nHB.UpdateBoxMacros"))
local ensure=assert(box:match("(function HB.EnsureKnownBoxSpell.-)\n%-%- Read%-only diagnostic"))
local counter={n=0}
assert(loadstring(pre.."\nlocal function migrateFixedAssist()return true end\n"..generator.."\n"..known.."\n"..apply.."\n"..ensure.."\nreturn updateMacros"))(HB,reg,macros,counter)
local run=assert(loadstring(pre.."\nlocal function migrateFixedAssist()return true end\n"..generator.."\n"..known.."\n"..apply.."\n"..ensure.."\nreturn updateMacros"))(HB,reg,macros,counter)
local off="#showtooltip Moonfire\n/cast Moonfire"
local on="#showtooltip Moonfire\n/assist party1\n/cast Moonfire"
macros["HB Moonfire"]=off;macros["HB Wrath"]="#showtooltip Wrath\n/cast Wrath\n/say custom"
local recovery=assert(lib:match("(function HB.RecoverMissingMacroRegistry%(%)%s*.-)\nfunction HB.PickupMacroPreset"))
MAX_ACCOUNT_MACROS=120
local libSetup=[[
local HB,reg,macros=...
local function locked()return false end
local function myRegistry()return reg end
local function macroIndex(n)return ({["HB Moonfire"]=121,["HB Wrath"]=122,["HB Starfire"]=1})[n] end
local function activeSpells()return {{spell="Moonfire",name="HB Moonfire",kind="assist"},{spell="Wrath",name="HB Wrath",kind="assist"},{spell="Starfire",name="HB Starfire",kind="assist"}} end
]]
macros["HB Starfire"]="#showtooltip Starfire\n/cast Starfire"
assert(loadstring(libSetup..recovery))(HB,reg,macros)
assert(HB.RecoverMissingMacroRegistry()==1 and reg["HB Moonfire"] and not reg["HB Wrath"] and not reg["HB Starfire"])
assert(macros["HB Moonfire"]==off and counter.n==0)
assert(run(true));assert(macros["HB Moonfire"]==on and counter.n==1)
assert(HB.RecoverMissingMacroRegistry()==0)
assert(run(false));assert(macros["HB Moonfire"]==off)
assert(macros["HB Wrath"]:find("/say custom",1,true))
assert(lib:find('rows.repair=namedButton(panel,"Repair Macros"',1,true))
assert(lib:find("HB.RepairExistingMacroPresets()",1,true))
print("Macro recovery: missing ownership, canonical only, character only, ON/OFF transactional apply, custom preserved PASS")
