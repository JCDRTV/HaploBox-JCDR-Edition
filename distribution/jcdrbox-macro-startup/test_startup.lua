local dir=arg[1]
local f=assert(io.open(dir.."/BoxMode.lua"))
local box=f:read("*a");f:close()
local reg,macros,edits={}, {},0
local HB={db={boxMode=false},GetExplicitMacroKind=function()return "assist" end}
local pre=[[
local HB,reg,macros,editsRef=...
local startupMacroPending,macroUpdateBusy
local function locked()return editsRef.combat end
local function registry()return reg end
local function macroBody(name)return macros[name] end
local function sameBody(a,b)return type(a)=="string" and a==b end
local function changeMacro(name,b)macros[name]=b;editsRef.n=editsRef.n+1;return true end
local function leaderToken()return "party1" end
local function desiredProfile(enabled)return enabled and "on" or "off" end
local function migrateFixedAssist()return true end
]]
local generator=assert(box:match("(local function legacyAssistBody.-)\nlocal function desiredProfile"))
local known=assert(box:match("(local function knownBody.-)\n%-%- Fixed F3"))
local apply=assert(box:match("(local function updateMacros%(enabled%).-)\nHB.UpdateBoxMacros"))
local retry=assert(box:match("(local function retryStartupMacros%(%)%s*.-)\n\nlocal e=CreateFrame"))
local counter={n=0,calls=0}
local tail=[[
local function start() startupMacroPending={} end
local function pending(name) return startupMacroPending and startupMacroPending[name] end
local function busy(v) macroUpdateBusy=v end
HB.AutoBoxReconcile=function(force)
    assert(force);editsRef.calls=editsRef.calls+1
    return updateMacros(true)
end
return updateMacros,start,pending,busy,retryStartupMacros
]]
local run,start,pending,busy,recheck=assert(loadstring(pre.."\n"..generator.."\n"..known.."\n"..apply.."\n"..retry.."\n"..tail))(HB,reg,macros,counter)
local off="#showtooltip Moonfire\n/cast Moonfire"
local on="#showtooltip Moonfire\n/assist party1\n/cast Moonfire"
reg["HB Moonfire"]={spell="Moonfire",kind="assist",offBody=off,onBody=on,leaderBody=off}
start()
assert(run(false) and reg["HB Moonfire"] and pending("HB Moonfire"),"login must retain temporarily unreadable ownership")
assert(run(true) and reg["HB Moonfire"] and pending("HB Moonfire"),"first BOX ON must not discard ownership")
assert(not recheck() and counter.calls==0)
macros["HB Moonfire"]=off
counter.combat=true;assert(not recheck() and counter.calls==0)
counter.combat=false;busy(true);assert(not recheck() and counter.calls==0);busy(false)
assert(recheck() and counter.calls==1 and macros["HB Moonfire"]==on and not pending("HB Moonfire"))
assert(not recheck() and counter.calls==1)
assert(run(false) and macros["HB Moonfire"]==off)
-- A truly deleted macro after startup retains the previous stale cleanup behavior.
macros["HB Moonfire"]=nil;assert(run(false) and not reg["HB Moonfire"])
-- If a now-readable macro is custom, never overwrite it.
reg["HB Moonfire"]={spell="Moonfire",kind="assist",offBody=off,onBody=on,leaderBody=off}
start();assert(run(false) and pending("HB Moonfire"))
local custom=off.."\n/say personal"
macros["HB Moonfire"]=custom
assert(not recheck() and macros["HB Moonfire"]==custom and reg["HB Moonfire"])
assert(not recheck())
assert(box:find('elseif event=="UPDATE_MACROS" then',1,true))
assert(box:find("startupMacroPending={}",1,true))
print("Startup: retain unreadable registration, retry on readiness, combat/reentry protection, custom macro preserved, ordinary stale cleanup PASS")
