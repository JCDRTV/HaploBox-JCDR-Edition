-- JB26.3.40 | One native GameTooltip item dispatcher for the three JCDRbox sections.
-- Provider add-ons and their settings are never modified.
local HB=assert(HaploBox)
local PG=assert(HaploBoxProfessionGuide)
local C={VERSION="JB26.3.40"}
HB.TooltipManagement=C
local defaults={pawn=true,stock=true,keep=true,details=true}
local transient={}
local function config()
    if not PG.db then return transient end
    if type(PG.db.tooltipManagement)~="table" then PG.db.tooltipManagement={} end
    return PG.db.tooltipManagement
end
function C.Enabled(key)
    local value=config()[key]
    if type(value)=="boolean" then return value end
    return defaults[key]==true
end
local function call(f,...)
    if type(f)~="function" then return nil end
    local ok,a,b=pcall(f,...)
    if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return a,b end
end
local function provider()
    return HB.PartyPawnTooltip,PG.TeamStock,PG.TooltipAdvisor
end
local running=false
local errors={}
local function invoke(key,fn,...)
    if type(fn)~="function" then return end
    local ok=pcall(fn,...)
    if not ok then errors[key]=(errors[key] or 0)+1 end
end
local function resolve(tip,data)
    local id,link
    if type(data)=="table" then
        id=data.id;link=data.hyperlink
        if issecretvalue and (issecretvalue(id) or issecretvalue(link)) then return nil end
    end
    if type(id)~="number" or id<1 or id>3000000 or id~=math.floor(id) then id=nil end
    if type(link)~="string" or not link:match("item:%d+") then link=nil end
    local linkID=link and tonumber(link:match("item:(%d+)"))
    if linkID and id and linkID~=id then return nil end
    local _,shown=call(tip.GetItem,tip)
    if not link and type(shown)=="string" then
        local n=tonumber(shown:match("item:(%d+)"))
        if n and (not id or id==n) then link=shown;id=n end
    end
    id=id or linkID
    if not id then return nil end
    return {id=id,hyperlink=link}
end
-- Native item data is authoritative; legacy/OnShow use actual GetItem only.
-- The Pawn adapter retains its existing guarded Baganator/profession output fallback.
function C.OnItem(tip,data)
    if tip~=GameTooltip or running then return end
    running=true
    local item=resolve(tip,data)
    local pawn,stock,prof=provider()
    if C.Enabled("pawn") and pawn then
        if item then invoke("pawn",pawn.OnItem,tip,item)
        elseif data==nil then invoke("pawn",pawn.OnItem,tip,nil) end
    end
    if item then
        if C.Enabled("stock") and stock then invoke("stock",stock.OnItem,tip,item) end
        if (C.Enabled("keep") or C.Enabled("details")) and prof then invoke("profession",prof.OnItem,tip,item) end
    end
    running=false
end
function C.Clear(tip,kind)
    if tip~=GameTooltip then return end
    local pawn,stock,prof=provider()
    if pawn then invoke("pawnClear",pawn.OnClear,tip,kind) end
    if stock then invoke("stockClear",stock.ClearTooltip,tip) end
    if prof then invoke("professionClear",prof.ClearTooltip) end
end
local installed=false
function C.Install()
    if installed or not GameTooltip then return end
    installed=true
    local tip=GameTooltip
    local processor=TooltipDataProcessor
    local types=Enum and Enum.TooltipDataType
    if processor and type(processor.AddTooltipPostCall)=="function" and types and types.Item~=nil then
        pcall(processor.AddTooltipPostCall,types.Item,C.OnItem)
        for _,k in ipairs({"Unit","Spell"}) do
            if types[k]~=nil then
                pcall(processor.AddTooltipPostCall,types[k],function(self) C.Clear(self,"nonitem") end)
            end
        end
    end
    if type(tip.HookScript)=="function" then
        pcall(tip.HookScript,tip,"OnTooltipSetItem",function(self) C.OnItem(self) end)
        pcall(tip.HookScript,tip,"OnShow",function(self)
            C.OnItem(self)
            local _,_,prof=provider()
            if prof then invoke("details",prof.UpdateDetails) end
        end)
        pcall(tip.HookScript,tip,"OnTooltipCleared",function(self) C.Clear(self,"clear") end)
        pcall(tip.HookScript,tip,"OnHide",function(self) C.Clear(self,"hide") end)
    end
end
function C.Set(key,value)
    if defaults[key]==nil or type(value)~="boolean" then return false end
    config()[key]=value
    -- Apply on next hover, never force a native tooltip rebuild or network request.
    return true
end
function C.Status()
    local state={}
    for _,key in ipairs({"pawn","stock","keep","details"}) do state[#state+1]=key..": "..(C.Enabled(key) and "ON" or "OFF") end
    return table.concat(state," | ")
end
function C.Command(msg)
    msg=(msg or ""):lower():match("^%s*(.-)%s*$")
    if msg=="sync" then
        if PG.TeamStock then PG.TeamStock.Sync() end
        return
    elseif msg=="reset" then
        local db=config()
        for key in pairs(defaults) do db[key]=nil end
        print("JCDRbox tooltip defaults restored; next hover")
        return
    elseif msg=="status" or msg=="" then
        print("JCDRbox Tooltip | "..C.Status())
        print("/hbtooltip pawn|stock|keep|details on|off; modifier ctrl|shift; sync; reset")
        if next(errors) then
            local list={}
            for key,count in pairs(errors) do list[#list+1]=key..":"..count end
            table.sort(list);print("Tooltip adapter errors: "..table.concat(list,", "))
        end
        return
    end
    local key,value=msg:match("^(%a+)%s+(%a+)$")
    if key=="modifier" and (value=="ctrl" or value=="shift") then
        if PG.TooltipAdvisor and PG.TooltipAdvisor.SetModifier(value:upper()) then
            print("JCDRbox tooltip modifier: "..value:upper())
        end
    elseif (value=="on" or value=="off") and C.Set(key,value=="on") then
        print("JCDRbox tooltip "..key.." "..value.."; next hover")
    else print("JCDRbox: /hbtooltip status") end
end
if SlashCmdList then
    SLASH_JCDRTOOLTIP1="/hbtooltip"
    SlashCmdList.JCDRTOOLTIP=C.Command
end
