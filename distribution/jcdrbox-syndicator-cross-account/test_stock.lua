-- Run actual packaged stock module with isolated mocked clients.
local root=assert(arg[1])
local path=root.."/ProfessionGuide/TeamStock.lua"
local tooltipPath=root.."/ProfessionGuide/TeamStockTooltip.lua"
local members={
 {guid="Player-1-0001",name="Mael",class="DRUID"},
 {guid="Player-1-0002",name="Lyra",class="DRUID"},
 {guid="Player-1-0003",name="Elya",class="DRUID"},
 {guid="Player-1-0004",name="Nyra",class="DRUID"},
 {guid="Player-1-0005",name="Ayla",class="DRUID"},
}
local queue,trace={},{}
local clients={}
local function item(id,count,bound)
    return {itemID=id,itemCount=count,isBound=bound}
end
local function newClient(i,data)
    local self=members[i].guid
    local env=setmetatable({}, {__index=_G})
    env._G=env
    local c={env=env,reads=0,callbacks={},events={},data=data}
    local pg={}
    env.HaploBoxProfessionGuide=pg
    pg.GetActiveTeam=function() return {id=c.team or "A"},c.members or members end
    env.UnitGUID=function(unit)
        if unit=="player" then return self end
        local n=tonumber(unit:match("^party(%d)$"))
        local other={}
        for _,m in ipairs(members) do if m.guid~=self then other[#other+1]=m.guid end end
        return n and other[n]
    end
    env.UnitIsConnected=function(unit)
        return not (c.offline and c.offline[env.UnitGUID(unit)])
    end
    env.GetServerTime=function() return 100 end
    env.SlashCmdList={}
    env.print=function() end
    env.CreateFrame=function()
        local f={}
        function f:RegisterEvent(event) c.events[event]=true end
        function f:SetScript(_,fn) c.onEvent=fn end
        return f
    end
    env.Syndicator={
        API={
            IsReady=function() return c.ready~=false end,
            GetCurrentCharacter=function() return "current" end,
            GetCharacter=function(key) assert(key=="current");c.reads=c.reads+1;return c.data end,
        },
        CallbackRegistry={RegisterCallback=function(_,event,fn,owner) c.callbacks[event]=function() fn(owner) end end}
    }
    pg.SendInventoryMessage=function(msg)
        assert(#msg<=250,"oversize")
        queue[#queue+1]={from=self,msg=msg};trace[#trace+1]={from=self,msg=msg}
        return true
    end
    local fn=assert(loadfile(path));setfenv(fn,env);fn()
    c.stock=pg.TeamStock;c.stock.Init()
    clients[self]=c
    return c
end
local function deliver(limit)
    local n=0
    while #queue>0 do
        n=n+1;assert(n<(limit or 2000),"unbounded transfer")
        local p=table.remove(queue,1)
        for g,c in pairs(clients) do if g~=p.from then c.stock.Receive(p.from,p.msg) end end
    end
    return n
end
local c1=newClient(1,{bags={{item(2770,5),item(2770,3,true),item(42)}},bank={{item(2770,2)}}})
local many={item(2770,7)}
for i=1,80 do many[#many+1]=item(1000+i,i) end
local c2=newClient(2,{bags={many},bank={{item(2770,4)}}})
local c3=newClient(3,{bags={{item(2770,1)}},bank={}})
local c4=newClient(4,{bags={{}},bank={{}}})
local c5=newClient(5,{bags={{item(2770,2)}},bank={{item(2770,3)}}})
local S=c1.stock
assert(#trace==0,"login not silent")
assert(S.Query(2770).rows[1].bags==8)
assert(S.Query(2770).rows[2].bags==nil and S.Query(2770).bags==nil)
assert(S.Query(42).rows[1].bags==1,"nil count means one")
assert(S.Query(0)==nil and S.Query(-1)==nil)
assert(S.Sync() and S.preview)
local afterSync=#trace
assert(afterSync==1 and trace[1].msg:match("^T|Q|"),"only first request starts")
local first=table.remove(queue,1)
assert(first.msg:find(members[2].guid,1,true))
local r=S.round
S.Receive(members[3].guid,"T|A|"..r.id.."|1|1|KK|2770,99,99")
assert(not S.remote[members[3].guid] and r.chunk==1,"unexpected sender")
S.Receive(members[2].guid,"T|A|"..r.id.."|1|2|KK|2770,7,4;2770,1,1")
assert(not r.partial and r.chunk==1,"duplicate entry")
S.Receive(members[2].guid,"T|A|"..r.id.."|1|1|KU|2770,7,4")
assert(not r.partial and r.chunk==1,"unknown column cannot have number")
queue[1]=first
deliver()
assert(not S.round,"finite round did not complete")
local q=S.Query(2770)
assert(#q.rows==5 and q.bags==18 and q.bank==nil and q.partial)
assert(q.rows[2].bags==7 and q.rows[2].bank==4 and q.rows[2].cached)
assert(q.rows[3].bank==nil and q.rows[4].bags==0 and q.rows[4].bank==0)
assert(q.rows[5].bank==3)
assert(S.Query(1080).rows[2].bags==80,"last chunk missing")
assert(S.Query(999999).bags==0 and S.Query(999999).bank==nil)
local requests=0
for _,p in ipairs(trace) do if p.msg:match("^T|Q|") then requests=requests+1 end end
assert(requests>4,"multi chunk transfer not exercised")
assert(c2.reads==2,"each remote freezes one snapshot per round")
local sent=#trace
local reads=c1.reads
for i=1,100 do S.Query(2770) end
assert(#trace==sent and c1.reads==reads,"hover lookup performs IO")
c1.data.bags={{item(2770,11)}}
c1.callbacks.BagCacheUpdate()
assert(S.Query(2770).rows[1].bags==11 and #trace==sent,"local event did not refresh silently")
c2.data.bags={{item(2770,9)}}
c2.callbacks.BagCacheUpdate()
assert(S.Query(2770).rows[2].bags==7 and S.Query(2770).rows[2].cached,"remote snapshot mislabeled/live")
assert(#trace==sent,"remote bag event sent traffic")
c1.env.TradeFrame={IsShown=function() return true end}
c1.onEvent(nil,"TRADE_SHOW")
assert(S.Query(2770).rows[1].bags==nil)
c1.env.TradeFrame=nil;c1.onEvent(nil,"TRADE_CLOSED")
assert(S.Query(2770).rows[1].bags==11)
assert(S.Sync());local cancelled=S.round.id;S.Cancel()
deliver()
assert(not S.round and not S.remote[members[2].guid],"cancelled round accepted")
assert(S.Sync());S.Skip()
deliver()
assert(not S.round and not S.remote[members[2].guid] and S.remote[members[3].guid],"skip failed")
c1.offline={[members[2].guid]=true}
assert(S.Sync());deliver()
assert(not S.remote[members[2].guid] and S.remote[members[5].guid])
assert(S.Query(2770).bags==nil,"partial total must not be complete")
c1.offline=nil
assert(S.Sync());deliver()
assert(S.Query(2770).bags==23)
c1.team="B";S.TeamChanged()
assert(S.Query(2770).rows[2].bags==nil and not S.round)
c1.team="A";S.TeamChanged()
c1.ready=false;S.RefreshLocal()
assert(S.Query(2770).rows[1].bags==nil)
c1.ready=true;S.RefreshLocal()
-- Malformed source data must not fabricate a zero.
local saved=c1.data
c1.data={bags={{item(2770,0)}},bank={{}}};S.RefreshLocal()
assert(S.Query(2770).rows[1].bags==nil and S.Query(2770).rows[1].bank==0)
c1.data=saved;S.RefreshLocal()
assert(S.Sync());deliver()
-- Use real preview renderer; it must not call tooltip Show or send anything.
local env=c1.env
local tip={lines={},hooks={}}
function tip:GetName() return "GameTooltip" end
function tip:NumLines() return #self.lines end
function tip:GetItem() return "Copper Ore","|Hitem:2770:0:0|h[Copper Ore]|h" end
function tip:HookScript(k,f) self.hooks[k]=f end
local function addfont(t,side,line)
    local f={text=t};function f:GetText() return self.text end;function f:SetText(s) self.text=s end
    env["GameTooltipText"..side..line]=f
end
function tip:AddLine(a)
    self.lines[#self.lines+1]={a};addfont(a,"Left",#self.lines)
end
function tip:AddDoubleLine(a,b)
    self.lines[#self.lines+1]={a,b};addfont(a,"Left",#self.lines);addfont(b,"Right",#self.lines)
end
function tip:Show() error("native tooltip rebuild") end
env.GameTooltip=tip
local post
env.Enum={TooltipDataType={Item=1}}
env.TooltipDataProcessor={AddTooltipPostCall=function(_,cb) post=cb end}
local f=assert(loadfile(tooltipPath));setfenv(f,env);f()
S.InstallTooltip();assert(post)
sent=#trace;reads=c1.reads
post(tip,{id=2770})
assert(tip.lines[1][1]=="Team Inventory (snapshot)" and #tip.lines==9)
assert(tip.lines[3][1]=="Mael" and tip.lines[3][2]=="11 / 2")
assert(tip.lines[4][1]=="Lyra" and tip.lines[4][2]=="9 / 4")
assert(tip.lines[5][2]=="1 / ?")
assert(tip.lines[8][1]=="Team Total" and tip.lines[8][2]=="23 / ?")
tip.hooks.OnTooltipSetItem(tip)
assert(#tip.lines==9,"duplicate section")
assert(#trace==sent and c1.reads==reads)
tip.hooks.OnTooltipCleared(tip);tip.lines={}
S.preview=false;post(tip,{id=2770});assert(#tip.lines==0)
print("Syndicator cross-account: isolated clients, bounded sequential transfer, full/unknown/zero semantics, cancellation, skip, stale/team rejection, silent hover and preview PASS")
