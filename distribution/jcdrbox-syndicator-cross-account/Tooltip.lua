-- JB26.3.39 preview: one compact inline section, no refresh/rebuild of GameTooltip.
local PG=assert(HaploBoxProfessionGuide)
local S=assert(PG.TeamStock)
local attached=setmetatable({}, {__mode="k"})
local title="Team Inventory (snapshot)"
local function call(f,...)
    if type(f)~="function" then return nil end
    local ok,a,b=pcall(f,...)
    if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return a,b end
end
local function itemID(tip,data)
    local id=type(data)=="table" and data.id
    if type(id)=="number" and not (issecretvalue and issecretvalue(id)) and id>0 then return id end
    local _,link=call(tip.GetItem,tip)
    return type(link)=="string" and tonumber(link:match("item:(%d+)")) or nil
end
local function short(name)
    return type(name)=="string" and name:match("^([^%s%-]+)") or "Unknown"
end
local function amount(v) return v==nil and "?" or tostring(v) end
function S.RowText(row)
    return amount(row.bags).." / "..amount(row.bank)
end
local function font(tip,side,line)
    local name=call(tip.GetName,tip)
    return type(name)=="string" and _G[name.."Text"..side..line] or nil
end
local function current(tip,rec)
    return rec and rec.header and call(rec.header.GetText,rec.header)==title
        and (call(tip.NumLines,tip) or 0)>=rec.last
end
function S.OnItem(tip,data)
    if not S.preview or tip~=GameTooltip then return end
    local id=itemID(tip,data)
    if not id then return end
    local stock=S.Query(id)
    if not stock or #stock.rows==0 then return end
    local old=attached[tip]
    if current(tip,old) then
        -- Dual legacy/modern callbacks must not add another section.
        if old.id==id then return end
        -- Item changed without a normal tooltip clear: fail closed rather than show stale values.
        for _,f in ipairs(old.fonts) do if f and f.SetText then f:SetText("") end end
        attached[tip]=nil
    end
    if type(tip.AddLine)~="function" or type(tip.AddDoubleLine)~="function" or type(tip.NumLines)~="function" then return end
    tip:AddLine(title,.396,.851,1)
    local rec={id=id,header=font(tip,"Left",tip:NumLines()),fonts={}}
    if rec.header then rec.fonts[#rec.fonts+1]=rec.header end
    tip:AddDoubleLine("Character","Bags / Bank",.67,.73,.8,.67,.73,.8)
    local function remember()
        for _,side in ipairs({"Left","Right"}) do
            local f=font(tip,side,tip:NumLines())
            if f then rec.fonts[#rec.fonts+1]=f end
        end
    end
    remember()
    for _,row in ipairs(stock.rows) do
        local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[row.class] or {r=.86,g=.91,b=.95}
        tip:AddDoubleLine(short(row.name),S.RowText(row),c.r,c.g,c.b,.8,.84,.9)
        remember()
    end
    tip:AddDoubleLine("Team Total",amount(stock.bags).." / "..amount(stock.bank),1,1,1,1,1,1)
    remember()
    tip:AddLine("Other accounts & bank: cached | ? unknown",.63,.69,.76)
    local footer=font(tip,"Left",tip:NumLines())
    if footer then rec.fonts[#rec.fonts+1]=footer end
    rec.last=tip:NumLines();attached[tip]=rec
end
local installed=false
function S.InstallTooltip()
    if installed or not GameTooltip then return end
    local tip=GameTooltip
    if type(tip.HookScript)=="function" then
        pcall(tip.HookScript,tip,"OnTooltipSetItem",function(self) S.OnItem(self) end)
        pcall(tip.HookScript,tip,"OnTooltipCleared",function(self) attached[self]=nil end)
        pcall(tip.HookScript,tip,"OnHide",function(self) attached[self]=nil end)
    end
    local processor=TooltipDataProcessor
    local types=Enum and Enum.TooltipDataType
    if processor and type(processor.AddTooltipPostCall)=="function" and types and types.Item~=nil then
        pcall(processor.AddTooltipPostCall,types.Item,function(self,data) S.OnItem(self,data) end)
    end
    installed=true
end
