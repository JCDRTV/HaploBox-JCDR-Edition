-- JB26.3.35 - optional read-only Syndicator adapter.
-- API: https://github.com/TheMouseNest/Syndicator/wiki/GetByCharacterFullName-API-Documentation
-- Item format: https://github.com/TheMouseNest/Syndicator/wiki/Item-format
local PG=assert(HaploBoxProfessionGuide)
local I={VERSION="JB26.3.35"}
PG.Inventory=I
local serial=0
local served={}
local function now() return type(GetServerTime)=="function" and GetServerTime() or 0 end
local function call(f,...)
    if type(f)~="function" then return nil end
    local ok,a=pcall(f,...)
    if ok and not (issecretvalue and issecretvalue(a)) then return a end
end
local function count(v) return type(v)=="number" and v>=0 and v<=10000000 and v==math.floor(v) end
local function player() return call(UnitGUID,"player") end
local function teamKey()
    local team,rows=PG.GetActiveTeam()
    local keys={tostring(team and (team.id or team.name) or "")}
    for _,r in ipairs(rows or {}) do keys[#keys+1]=r.guid end
    return table.concat(keys,"/"),rows or {}
end
local function knownName(s)
    return type(s)=="string" and #s>0 and #s<=100 and not s:find("[|;%c]")
end
local function itemName(item)
    local link=item.itemLink
    local name=type(link)=="string" and link:match("|h%[(.-)%]|h")
    if name and #name>0 then return name end
    if item.itemID then return call(GetItemInfo,item.itemID) end
end
-- Walk only the stored records returned by Syndicator, not Blizzard bag slots.
local function readContainers(containers)
    if type(containers)~="table" or not next(containers) then return nil,false end
    local totals,complete={},true
    for _,slots in pairs(containers) do
        if type(slots)~="table" then complete=false
        else
            for _,item in pairs(slots) do
                if type(item)=="table" and (item.itemID or item.itemLink) then
                    local name=itemName(item)
                    local qty=item.itemCount==nil and 1 or item.itemCount
                    if not knownName(name) or not count(qty) then complete=false
                    elseif item.isBound~=true then
                        totals[name]=(totals[name] or 0)+qty
                    end
                end
            end
        end
    end
    return totals,complete
end
function I.ReadLocal()
    if TradeFrame and call(TradeFrame.IsShown,TradeFrame) then return {bagStatus="unknown",bankStatus="unknown"} end
    local api=Syndicator and Syndicator.API
    if not api or call(api.IsReady)~=true then return {bagStatus="unknown",bankStatus="unknown"} end
    local key=call(api.GetCurrentCharacter)
    if type(key)~="string" or key=="" then return {bagStatus="unknown",bankStatus="unknown"} end
    local data=call(api.GetCharacter or api.GetByCharacterFullName,key)
    if type(data)~="table" then return {bagStatus="unknown",bankStatus="unknown"} end
    local bags,bok=readContainers(data.bags)
    local bank,kok=readContainers(data.bank)
    return {bags=bags,bank=bank,bagStatus=bok and "live" or "unknown",
        bankStatus=kok and "cached" or "unknown",updated=now()}
end
-- Gather only the selected step's direct inputs and known recursive dependencies.
function I.Names(step)
    local list,seen={},{}
    local function walk(name)
        if not knownName(name) or seen[name] then return end
        seen[name]=true;list[#list+1]=name
        local r=PG.Materials and PG.Materials.RECIPES[name]
        for _,m in ipairs(r and r.ingredients or {}) do walk(m.item) end
    end
    for _,m in ipairs(step and step.materials or {}) do walk(m.item) end
    table.sort(list)
    return list
end
local function groups(names)
    local out,current={},{}
    local n=0
    for _,name in ipairs(names) do
        if #current>=8 or n+#name+1>140 then out[#out+1]=current;current={};n=0 end
        current[#current+1]=name;n=n+#name+1
    end
    if #current>0 then out[#out+1]=current end
    return out
end
local function refresh()
    if PG.run and PG.run:IsShown() and PG.RefreshUI then PG.RefreshUI() end
end
local function cache()
    if not PG.db then return {} end
    if type(PG.db.inventoryByGUID)~="table" then PG.db.inventoryByGUID={} end
    return PG.db.inventoryByGUID
end
local function save(g,name,b,k,bstate,kstate)
    local all=cache()
    all[g]=type(all[g])=="table" and all[g] or {}
    all[g][name]={bags=b,bank=k,bagStatus=bstate,bankStatus=kstate,updated=now()}
end
local function value(snapshot,name,field,state)
    if snapshot[state]=="unknown" then return nil end
    return (snapshot[field] or {})[name] or 0
end
local function collect(round,g,index,snapshot)
    if not round.expected[g] or round.received[g][index] then return false end
    local entries=round.received[g]
    entries[index]={}
    for _,name in ipairs(round.groups[index]) do
        local b=value(snapshot,name,"bags","bagStatus")
        local k=value(snapshot,name,"bank","bankStatus")
        entries[index][name]={bags=b,bank=k,bagStatus=snapshot.bagStatus,bankStatus=snapshot.bankStatus}
        save(g,name,b,k,snapshot.bagStatus,snapshot.bankStatus)
    end
    return true
end
function I.Close()
    if I.round then I.round.closed=true end
    I.open=false;I.round=nil;served={}
end
function I.Sync(step)
    if not I.open or not PG.db then return false end
    local key,rows=teamKey()
    local g=player()
    local names=I.Names(step)
    local expected,received={},{}
    for _,r in ipairs(rows) do expected[r.guid]=true;received[r.guid]={} end
    if not g or not expected[g] or #names==0 then I.round=nil;return false end
    serial=serial+1
    local id=g:gsub("[^%w%-]","").."-"..now().."-"..serial
    local round={id=id,key=key,groups=groups(names),expected=expected,received=received,names={}}
    for _,name in ipairs(names) do round.names[name]=true end
    I.round=round
    local snapshot=I.ReadLocal()
    for i,chunk in ipairs(round.groups) do
        collect(round,g,i,snapshot)
        if #rows>1 and PG.SendInventoryMessage then
            PG.SendInventoryMessage("I|Q|"..id.."|"..i.."|"..table.concat(chunk,";"))
        end
    end
    return true
end
function I.Open(step)
    if I.open then return false end
    I.open=true
    return I.Sync(step)
end
local function parts(payload)
    local names,seen={},{}
    for name in (payload..";"):gmatch("(.-);") do
        if not knownName(name) or seen[name] or #names>=8 then return nil end
        seen[name]=true;names[#names+1]=name
    end
    return #names>0 and names or nil
end
local function codeStatus(v,bank)
    if v=="unknown" then return "U" end
    return bank and "C" or "L"
end
local function parseNumber(v,state)
    if state=="U" and v=="-" then return nil,true end
    if state=="U" or not v:match("^%d+$") then return nil,false end
    local n=tonumber(v)
    return n,count(n)
end
-- Core validates the sender's full identity, active team and actual party first.
function I.Receive(g,msg)
    if type(g)~="string" or type(msg)~="string" or #msg>250 then return end
    local kind,id,index,payload=msg:match("^I|([QA])|([%w%-]+)|(%d+)|(.+)$")
    index=tonumber(index)
    if not index or index<1 or index>64 or #id>90 then return end
    if kind=="Q" then
        local names=parts(payload)
        local key=teamKey()
        if not names or #payload>140 or id:sub(1,#g+1)~=g.."-" then return end
        -- Only one Syndicator read per requester and round, no background events.
        local old=served[g]
        if not old or old.id~=id or old.key~=key then old={id=id,key=key,snapshot=I.ReadLocal(),done={}};served[g]=old end
        if old.done[index] then return end
        old.done[index]=true
        local s=old.snapshot
        local bs,ks=codeStatus(s.bagStatus),codeStatus(s.bankStatus,true)
        local fields={}
        for _,name in ipairs(names) do
            local b=value(s,name,"bags","bagStatus")
            local k=value(s,name,"bank","bankStatus")
            fields[#fields+1]=(b or "-")..","..(k or "-")
        end
        if PG.SendInventoryMessage then
            PG.SendInventoryMessage("I|A|"..id.."|"..index.."|"..bs..ks..";"..table.concat(fields,";"))
        end
        return
    end
    local r=I.round
    local key=teamKey()
    if not I.open or not r or r.closed or r.key~=key or r.id~=id
        or not r.expected[g] or not r.groups[index] or r.received[g][index] then return end
    local bs,ks,values=payload:match("^([LU])([CU]);(.+)$")
    if not bs then return end
    local s={bags={},bank={},bagStatus=bs=="L" and "live" or "unknown",
        bankStatus=ks=="C" and "cached" or "unknown"}
    local i=0
    for pair in (values..";"):gmatch("(.-);") do
        i=i+1
        local a,b=pair:match("^([%d%-]+),([%d%-]+)$")
        local name=r.groups[index][i]
        if not a or not name then return end
        local x,xok=parseNumber(a,bs)
        local y,yok=parseNumber(b,ks)
        if not xok or not yok then return end
        s.bags[name]=x;s.bank[name]=y
    end
    if i~=#r.groups[index] then return end
    if collect(r,g,index,s) then refresh() end
end
function I.Character(g,name)
    local key=teamKey()
    local r=I.round
    if r and r.key==key and r.expected[g] then
        for _,chunk in pairs(r.received[g]) do
            if chunk[name] then return chunk[name] end
        end
    end
    local all=PG.db and PG.db.inventoryByGUID
    local old=type(all)=="table" and type(all[g])=="table" and all[g][name]
    if type(old)=="table" then
        return {bags=old.bags,bank=old.bank,bagStatus=old.bags~=nil and "cached" or "unknown",
            bankStatus=old.bank~=nil and "cached" or "unknown",updated=old.updated}
    end
    return {bagStatus="unknown",bankStatus="unknown"}
end
-- No cached cross-round amounts are added to fresh totals. Only a complete
-- same-round sample can be deducted; cached bank is explicitly a provisional
-- display value and is excluded from automatic deductions to avoid stale moves.
function I.Stock(step)
    local key,rows=teamKey()
    local r=I.round
    local names=I.Names(step)
    if #names==0 then return nil,"unknown",{} end
    if not I.open or not r or r.key~=key or #rows==0 then return nil,"unknown",{} end
    local totals,detail={},{}
    local allBags=true
    for _,name in ipairs(names) do
        local bags,bank,bankKnown=0,0,true
        if not r.names[name] then return nil,"unknown",{} end
        for _,member in ipairs(rows) do
            local found
            for _,chunk in pairs(r.received[member.guid] or {}) do
                if chunk[name] then found=chunk[name];break end
            end
            if not found or found.bags==nil or found.bagStatus~="live" then allBags=false
            else bags=bags+found.bags end
            if not found or found.bank==nil then bankKnown=false
            else bank=bank+found.bank end
        end
        detail[name]={bags=allBags and bags or nil,bank=bankKnown and bank or nil,bankStatus=bankKnown and "cached" or "unknown"}
        totals[name]=bags
    end
    if not allBags then return nil,"unknown",{} end
    return totals,"cached",detail
end
function I.Label(step)
    local names=I.Names(step)
    if #names==0 then return "Inventory: no crafting materials" end
    local stock,status=I.Stock(step)
    if not stock then return "Stock: Unknown / incomplete | Sync Stock" end
    return "Stock: sampled bags | bank cached | resync after trades"
end
