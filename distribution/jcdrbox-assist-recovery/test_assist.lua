local root=assert(arg[1])
local f=assert(io.open(root.."/BoxMode.lua"));local source=f:read("*a");f:close()
local code=assert(source:match("(local function migrateFixedAssist%(%).-)\nlocal function updateMacros"))
local state={idx=nil,body=nil,binding="MACRO HB Assist",list={},creates=0,edits=0}
local pre=[[
local state=...
local HB={}
local macroUpdateBusy
local function locked()return state.combat end
local function macroIndex()return state.idx end
local function macroBody()return state.body end
local function sameBody(a,b)return type(a)=="string" and a==b end
local function boxValue(fn,...)return fn and fn(...) end
local function GetBindingAction(key,override)assert(key=="F3" and override==true);return state.binding end
local function registry()return state.list end
local function CreateMacro(name,icon,body,perCharacter)
    assert(name=="HB Assist" and perCharacter==true and macroUpdateBusy)
    state.creates=state.creates+1
    if state.fail then return nil end
    state.idx=121;state.body=body;return 121
end
local function changeMacro(name,body)
    assert(name=="HB Assist" and macroUpdateBusy)
    state.edits=state.edits+1
    if state.fail then return false end
    state.body=body;return true
end
]]
local migrate,HB=assert(loadstring(pre..code.."\nreturn migrateFixedAssist,HB"))(state)
local fixed="#showtooltip\n/assist party1"
assert(migrate() and state.body==fixed and state.creates==1)
assert(state.list["HB Assist"].kind=="boxassist" and state.list["HB Assist"].onBody==fixed)
assert(migrate() and state.creates==1 and state.edits==0)
state.body="";assert(migrate() and state.body==fixed and state.edits==1)
state.body="#showtooltip";assert(migrate() and state.body==fixed)
state.body="#showtooltip\n/stopmacro";assert(migrate() and state.body==fixed)
state.body="#showtooltip\n/assist party4";assert(migrate() and state.body==fixed)
state.body=fixed.."\n/say custom";assert(not migrate() and state.body:find("custom"))
state.binding="JUMP";assert(migrate() and state.body:find("custom"))
state.idx=nil;state.body=nil;assert(migrate() and state.creates==1)
state.binding="MACRO HB Assist";state.combat=true;assert(not migrate() and state.creates==1)
state.combat=false;state.fail=true;assert(not migrate() and HB.fixedAssistPending and state.creates==2)
state.fail=false;assert(migrate() and state.body==fixed and not HB.fixedAssistPending and state.creates==3)
state.body=nil;assert(not migrate() and HB.fixedAssistPending and state.creates==3)
state.body=fixed;assert(migrate() and not HB.fixedAssistPending)
assert(source:find("HB.fixedAssistPending and not macroUpdateBusy",1,true))
assert(source:find('notify("HB Assist: "..assistState',1,true))
assert(source:find('boxValue(GetBindingAction,"F3",true)',1,true))
print("Bound missing, empty, legacy, unreadable, custom, unbound, combat, full macro slots, idempotence and registry recovery PASS")
