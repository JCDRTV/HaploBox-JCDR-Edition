-- JB26.3.39 | Read-only Syndicator cross-account snapshots, no hover transport.
local PG=assert(HaploBoxProfessionGuide)
local S={VERSION="JB26.3.39",MAX_CHUNKS=128,MAX_ITEMS=1024,MAX_PAYLOAD=140}
PG.TeamStock=S
local serial=0
local served={}
local function call(f,...)
    if type(f)~="function" then return nil end
    local ok,a=pcall(f,...)
    if ok and not (issecretvalue and issecretvalue(a)) then return a end
end
local function int(n,max) return type(n)=="number" and n>=0 and n<=max and n==math.floor(n) end
local function itemID(n) return int(n,3000000) and n>0 end
local function me() return call(UnitGUID,"player") end
local function now() return call(GetServerTime) or 0 end
local function keyOK(s) return type(s)=="string" and #s<=90 and s:match("^[%w%-]+$")~=nil end
local function unknown() return {bags=nil,bank=nil,updated=now()} end
-- Official Syndicator character API: nested bags and bank item arrays.
-- Include bound items: this is ownership, not the transferable profession stock.
-- A malformed or unobserved container is unknown, never a zero.
local function readContainers(containers)
    if type(containers)~="table" or not next(containers) then return nil end
    local out,n={},0
    for _,slots in pairs(containers) do
        if type(slots)~="table" then return nil end
        for _,item in pairs(slots) do
            if type(item)~="table" then return nil end
            if item.itemID~=nil or item.itemLink~=nil then
                local id=item.itemID
                if not itemID(id) and type(item.itemLink)=="string" then id=tonumber(item.itemLink:match("item:(%d+)")) end
                local qty=item.itemCount==nil and 1 or item.itemCount
                if not itemID(id) or not int(qty,10000000) or qty<1 then return nil end
                if not out[id] then n=n+1 end
                if n>S.MAX_ITEMS then return nil end
                out[id]=(out[id] or 0)+qty
                if out[id]>10000000 then return nil end
            end
        end
    end
    return out
end
function S.ReadLocal()
    if TradeFrame and call(TradeFrame.IsShown,TradeFrame) then return unknown() end
    local api=Syndicator and Syndicator.API
    if not api or call(api.IsReady)~=true then return unknown() end
    local name=call(api.GetCurrentCharacter)
    if type(name)~="string" or name=="" then return unknown() end
    local rec=call(api.GetCharacter or api.GetByCharacterFullName,name)
    if type(rec)~="table" then return unknown() end
    return {bags=readContainers(rec.bags),bank=readContainers(rec.bank),updated=now()}
end
function S.RefreshLocal()
    S.localSnapshot=S.ReadLocal()
end
local function roster()
    local team,rows=PG.GetActiveTeam()
    local ids,byGUID={},{}
    for _,r in ipairs(team and rows or {}) do
        if keyOK(r.guid) and not byGUID[r.guid] then
            ids[#ids+1]=r.guid;byGUID[r.guid]=r
        end
    end
    return tostring(team and (team.id or team.name) or "").."/"..table.concat(ids,"/"),ids,byGUID
end
function S.TeamChanged()
    local key,ids,members=roster()
    if key~=S.teamKey then
        S.round=nil;S.remote={};served={}
        S.teamKey=key
    end
    S.ids,S.members=ids,members
end
function S.Reset()
    S.round=nil;S.remote={};served={}
    S.TeamChanged()
end
local function online(g)
    if g==me() then return true end
    for i=1,4 do
        local unit="party"..i
        if call(UnitGUID,unit)==g then
            return not UnitIsConnected or call(UnitIsConnected,unit)==true
        end
    end
    return false
end
local function send(msg)
    if #msg>250 or not PG.SendInventoryMessage then return false end
    return PG.SendInventoryMessage(msg)==true
end
local function encode(snapshot)
    local ids,seen={},{}
    for _,map in ipairs({snapshot.bags or {},snapshot.bank or {}}) do
        for id in pairs(map) do
            if not seen[id] then seen[id]=true;ids[#ids+1]=id end
        end
    end
    if #ids>S.MAX_ITEMS then return {"-"},"UU" end
    table.sort(ids)
    local chunks,chunk={},""
    for _,id in ipairs(ids) do
        local entry=id..","..(snapshot.bags and (snapshot.bags[id] or 0) or "-")..","..(snapshot.bank and (snapshot.bank[id] or 0) or "-")
        if #chunk+#entry+1>S.MAX_PAYLOAD then chunks[#chunks+1]=chunk;chunk="" end
        chunk=chunk=="" and entry or chunk..";"..entry
    end
    if chunk~="" then chunks[#chunks+1]=chunk end
    if #chunks==0 then chunks[1]="-" end
    if #chunks>S.MAX_CHUNKS then return {"-"},"UU" end
    return chunks,(snapshot.bags and "K" or "U")..(snapshot.bank and "K" or "U")
end
local function announce(msg)
    if S.OnStatus then S.OnStatus(msg) end
end
local function advance(r)
    if S.round~=r then return end
    r.index=r.index+1;r.chunk=1;r.partial=nil
    local g=r.targets[r.index]
    if not g then S.round=nil;announce("Team Inventory: snapshot complete");return end
    if not online(g) then advance(r);return end
    if not send("T|Q|"..r.id.."|"..g.."|1") then
        S.round=nil;announce("Team Inventory: request failed; /hbteamstock")
    end
end
function S.Sync()
    S.TeamChanged()
    local g=me()
    if not g or not S.members[g] then return false end
    S.RefreshLocal()
    S.remote={};S.preview=true;serial=serial+1
    local r={id=g.."-"..now().."-"..serial,teamKey=S.teamKey,targets={},index=0}
    for _,id in ipairs(S.ids) do if id~=g and online(id) then r.targets[#r.targets+1]=id end end
    S.round=r
    announce("Team Inventory: sampling connected team members")
    advance(r)
    return true
end
function S.Skip()
    if S.round then advance(S.round);return true end
    return false
end
function S.Cancel() S.round=nil end
local function parseCount(s,known)
    if not known then return nil,s=="-" end
    if not s:match("^%d+$") then return nil,false end
    local n=tonumber(s)
    return n,int(n,10000000)
end
-- Core verifies the full sender GUID, actual party membership, and active team.
function S.Receive(g,msg)
    if not keyOK(g) or type(msg)~="string" or #msg>250 then return end
    S.TeamChanged()
    local self=me()
    if not S.members[self] or not S.members[g] or g==self or not online(g) then return end
    local rid,target,index=msg:match("^T|Q|([%w%-]+)|([%w%-]+)|(%d+)$")
    if rid then
        index=tonumber(index)
        if target~=self or not keyOK(rid) or rid:sub(1,#g+1)~=g.."-" or not int(index,S.MAX_CHUNKS) or index<1 then return end
        local old=served[g]
        if index==1 and (not old or old.id~=rid) then
            local chunks,status=encode(S.ReadLocal())
            old={id=rid,chunks=chunks,status=status,next=1};served[g]=old
        end
        if not old or old.id~=rid or old.next~=index or not old.chunks[index] then return end
        local message="T|A|"..rid.."|"..index.."|"..#old.chunks.."|"..old.status.."|"..old.chunks[index]
        if send(message) then old.next=index+1 end
        return
    end
    local total,status,payload
    rid,index,total,status,payload=msg:match("^T|A|([%w%-]+)|(%d+)|(%d+)|([KU][KU])|(.+)$")
    index,total=tonumber(index),tonumber(total)
    local r=S.round
    if not r or r.teamKey~=S.teamKey or rid~=r.id or g~=r.targets[r.index]
       or index~=r.chunk or not int(total,S.MAX_CHUNKS) or total<index
       or not payload or #payload>S.MAX_PAYLOAD then return end
    local p=r.partial
    if not p then p={total=total,status=status,bags={},bank={},seen={},n=0} end
    if p.total~=total or p.status~=status then return end
    local bk,kk=status:sub(1,1)=="K",status:sub(2,2)=="K"
    local entries,seen={},{}
    if payload=="-" then
        if total~=1 or index~=1 then return end
    else
        if not bk and not kk then return end
        for entry in (payload..";"):gmatch("(.-);") do
            local a,b,k=entry:match("^(%d+),([%d%-]+),([%d%-]+)$")
            local id=tonumber(a)
            if not itemID(id) or p.seen[id] or seen[id] then return end
            local bv,bo=parseCount(b,bk);local kv,ko=parseCount(k,kk)
            if not bo or not ko or (bv or 0)+(kv or 0)==0 then return end
            seen[id]=true;entries[#entries+1]={id=id,b=bv,k=kv}
        end
        if #entries==0 or p.n+#entries>S.MAX_ITEMS then return end
    end
    for _,e in ipairs(entries) do
        p.seen[e.id]=true;p.n=p.n+1;p.bags[e.id]=e.b;p.bank[e.id]=e.k
    end
    r.partial=p
    if index==total then
        S.remote[g]={bags=bk and p.bags or nil,bank=kk and p.bank or nil,updated=now()}
        advance(r)
    else
        r.chunk=index+1
        if not send("T|Q|"..r.id.."|"..g.."|"..r.chunk) then
            S.round=nil;announce("Team Inventory: interrupted; /hbteamstock")
        end
    end
end
-- Pure item-ID lookup; never calls Syndicator, scans a bag, or sends a message.
function S.Query(id)
    if not itemID(id) or not S.members or not S.members[me()] then return nil end
    local rows,bagTotal,bankTotal={},0,0
    local allBags,allBank=true,true
    for _,g in ipairs(S.ids) do
        local rec=g==me() and S.localSnapshot or S.remote and S.remote[g]
        local member=S.members[g]
        local row={guid=g,name=member.name,class=member.class,
            bags=rec and rec.bags and (rec.bags[id] or 0),
            bank=rec and rec.bank and (rec.bank[id] or 0),
            cached=g~=me(),updated=rec and rec.updated}
        if row.bags==nil then allBags=false else bagTotal=bagTotal+row.bags end
        if row.bank==nil then allBank=false else bankTotal=bankTotal+row.bank end
        rows[#rows+1]=row
    end
    return {rows=rows,bags=allBags and bagTotal or nil,bank=allBank and bankTotal or nil,
        partial=not allBags or not allBank}
end
local installed={}
function S.InstallCallbacks()
    local reg=Syndicator and Syndicator.CallbackRegistry
    if not reg or type(reg.RegisterCallback)~="function" then return end
    for _,e in ipairs({"Ready","BagCacheUpdate","CharacterDeleted"}) do
        if not installed[e] then
            local ok=pcall(reg.RegisterCallback,reg,e,function() S.RefreshLocal() end,S)
            if ok then installed[e]=true end
        end
    end
end
function S.Init()
    S.TeamChanged();S.InstallCallbacks();S.RefreshLocal()
    if S.InstallTooltip then S.InstallTooltip() end
end
local events=CreateFrame("Frame")
for _,e in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","TRADE_SHOW","TRADE_CLOSED"}) do pcall(events.RegisterEvent,events,e) end
events:SetScript("OnEvent",function(_,event,addon)
    if event=="ADDON_LOADED" then
        if addon=="Syndicator" then S.InstallCallbacks();S.RefreshLocal() end
    elseif event=="TRADE_SHOW" then S.localSnapshot=unknown()
    else S.RefreshLocal() end
end)
S.events=events
if SlashCmdList then
    SLASH_JCDRTEAMSTOCK1="/hbteamstock"
    SlashCmdList.JCDRTEAMSTOCK=function(msg)
        msg=(msg or ""):lower():match("^%s*(.-)%s*$")
        if msg=="cancel" then S.Cancel();print("Team Inventory: cancelled")
        elseif msg=="skip" then S.Skip()
        elseif msg=="hide" then S.preview=false;print("Team Inventory: preview hidden")
        elseif msg=="show" then S.preview=true
        elseif msg=="status" then print("Team Inventory: "..(S.round and "sampling member "..S.round.index.."/"..#S.round.targets..", chunk "..S.round.chunk or "idle").."; cached snapshots")
        else S.Sync() end
    end
    S.OnStatus=function(msg) print(msg) end
end
