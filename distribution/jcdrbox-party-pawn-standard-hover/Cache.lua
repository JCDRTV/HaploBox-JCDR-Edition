-- JB26.3.38: ephemeral per-window, per-exact-item cache. No SavedVariables.
local HB=HaploBox
local C={items={},order={},limit=128}
HB.PartyPawnCache=C
function C.Clear()
    C.items={};C.order={};C.scope=nil
end
function C.Begin(scope)
    if scope==nil or C.scope~=scope then C.Clear();C.scope=scope end
end
local known={UP=true,DOWN=true,EQUAL=true,NOUP=true,NEW=true,UNUSABLE=true,FUTURE=true,OWNED=true}
function C.Known(row)
    return type(row)=="table" and known[row.code]==true
end
function C.Get(key)
    local result={}
    for name,row in pairs(C.items[key] or {}) do result[name]=row end
    return result
end
function C.Put(key,name,row)
    if not C.scope or not C.Known(row) then return end
    if not C.items[key] then
        if #C.order>=C.limit then C.items[table.remove(C.order,1)]=nil end
        C.order[#C.order+1]=key;C.items[key]={}
    end
    C.items[key][name]=row
end
function C.Invalidate(name)
    for _,rows in pairs(C.items) do rows[name]=nil end
end
