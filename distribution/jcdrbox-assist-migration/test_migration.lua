local f=assert(io.open(arg[1]));local s=f:read("*a");f:close()
local code=assert(s:match("(local function migrateFixedAssist%(%).-)\nlocal function updateMacros"))
local setup=[[
local state=...
local function locked()return state.combat end
local function macroBody(name)assert(name=="HB Assist");return state.body end
local function sameBody(a,b)return a==b end
local function changeMacro(name,body)assert(name=="HB Assist");if state.fail then return false end;state.body=body;state.edits=state.edits+1;return true end
local function registry()return state.list end
]]
local state={body="#showtooltip\n/stopmacro",edits=0,list={}}
local migrate=assert(loadstring(setup..code.."\nreturn migrateFixedAssist"))(state)
assert(migrate() and state.body=="#showtooltip\n/assist party1" and state.edits==1)
assert(migrate() and state.edits==1)
state.body="#showtooltip\n/stopmacro";state.list["HB Assist"]={kind="legacy",legacyBody=state.body}
assert(migrate());local e=state.list["HB Assist"];assert(e.kind=="boxassist" and e.offBody==state.body and e.onBody==state.body and e.leaderBody==state.body and not e.legacyBody)
state.body="#showtooltip\n/stopmacro\n/say custom";assert(migrate() and state.body:find("custom"))
state.body="#showtooltip\n/stopmacro";state.combat=true;assert(not migrate() and state.body:find("stopmacro"))
state.combat=false;state.fail=true;assert(not migrate());state.fail=false;assert(migrate())
assert(s:find('if not migrateFixedAssist() then return false,"Fixed HB Assist migration pending" end',1,true))
assert(s:find('if not locked() and not migrateFixedAssist() then return false end',1,true))
print("Existing HB Assist migration: missing registry, stale profile, idempotence, custom protection, combat and edit failure passed.")
