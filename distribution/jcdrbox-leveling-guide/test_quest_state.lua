local Q=dofile(arg[1])
local status,active,ready=false,false,false
local api={completed=function()return status end,active=function()return active end,
    ready=function()return ready end,level=function()return 12 end}
local s={questID=7,kind="ACCEPT"}
assert(Q.evaluate(s,api)==false)
active=true;assert(Q.evaluate(s,api)==true)
s.kind="OBJECTIVE";assert(Q.evaluate(s,api)==false)
ready=true;assert(Q.evaluate(s,api)==true)
s.kind="TURNIN";assert(Q.evaluate(s,api)==false)
status=true;assert(Q.evaluate(s,api)==true)
active=false;s.kind="ACCEPT";assert(Q.evaluate(s,api)==true)
s.kind="LEVEL";s.level=13;assert(Q.evaluate(s,api)==false);s.level=12;assert(Q.evaluate(s,api)==true)
s.kind="OBJECTIVE";status=false;active=true;api.ready=nil;assert(Q.evaluate(s,api)==nil)
api.completed=function()error("unavailable")end;s.kind="TURNIN";assert(Q.evaluate(s,api)==nil)
s.questID=nil;assert(Q.evaluate(s,api)==nil)
print("LG quest state read-only evaluation PASS")
