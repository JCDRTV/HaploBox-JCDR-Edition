-- JB26.3.37 | GameTooltip KEEP + modifier-only adjacent details.
-- Do not rebuild GameTooltip: its existing Party Pawn hooks can send requests.
local PG=assert(HaploBoxProfessionGuide)
local T=assert(PG.TooltipAdvisor)
local tip,detail,item,rows,appended
local function call(f,...)
    if type(f)~="function" then return nil end
    local ok,a,b=pcall(f,...)
    if not ok or (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return nil end
    return a,b
end
local function clear()
    item,rows,appended=nil,nil,nil
    if detail then detail:Hide() end
end
local function rgb(class)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r,c.g,c.b end
    return .86,.91,.95
end
local function makeDetail()
    if detail then return detail end
    local template=BackdropTemplateMixin and "BackdropTemplate" or nil
    detail=CreateFrame("Frame",nil,UIParent,template)
    detail:SetFrameStrata("TOOLTIP")
    detail:EnableMouse(false)
    detail:SetClampedToScreen(true)
    if detail.SetBackdrop then
        detail:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,
            insets={left=3,right=3,top=3,bottom=3}})
        detail:SetBackdropColor(.04,.07,.10,.98)
        detail:SetBackdropBorderColor(.36,.45,.53,1)
    end
    local heading=detail:CreateFontString(nil,"OVERLAY","GameTooltipText")
    heading:SetPoint("TOPLEFT",detail,"TOPLEFT",9,-8)
    heading:SetText("Profession Advisor");heading:SetTextColor(.396,.851,1)
    detail.lines={}
    detail:Hide()
    return detail
end
function T.UpdateDetails()
    if not tip or not tip:IsShown() or not rows or #rows==0 or not T.ModifierDown() then
        if detail then detail:Hide() end
        return
    end
    local f=makeDetail()
    local width=math.max(200,math.min(400,tip:GetWidth() or 200))
    f:SetWidth(width)
    local height=28
    -- At most one row per trained profession per team member. No extra calculations.
    for i,r in ipairs(rows) do
        local line=f.lines[i]
        if not line then
            line=f:CreateFontString(nil,"OVERLAY","GameTooltipTextSmall")
            line:SetJustifyH("LEFT")
            line:SetJustifyV("TOP")
            f.lines[i]=line
        end
        local red,green,blue=rgb(r.class)
        local hex=("%02x%02x%02x"):format(math.floor(red*255+.5),math.floor(green*255+.5),math.floor(blue*255+.5))
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT",f,"TOPLEFT",9,-height)
        line:SetWidth(width-18)
        line:SetText("|cff"..hex..r.name.."|r - "..r.profession.."  |cffb9c3cf"..T.RangeText(r.ranges).."|r")
        line:Show()
        height=height+math.max(14,line:GetStringHeight() or 14)+2
    end
    for i=#rows+1,#f.lines do f.lines[i]:Hide() end
    f:SetHeight(height+7)
    f:ClearAllPoints()
    local bottom=call(tip.GetBottom,tip)
    if type(bottom)=="number" and bottom<height+10 then
        f:SetPoint("BOTTOMLEFT",tip,"TOPLEFT",0,2)
    else f:SetPoint("TOPLEFT",tip,"BOTTOMLEFT",0,-2) end
    f:Show()
end
local function nameFrom(tooltip,data)
    local name,link=call(tooltip.GetItem,tooltip)
    if type(link)=="string" then
        local value=link:match("|h%[(.-)%]|h")
        if value and value~="" then return value end
        if type(name)=="string" and name~="" then return name end
    end
    local id=type(data)=="table" and data.id
    if type(id)=="number" and id>0 and not (issecretvalue and issecretvalue(id)) then
        return call(C_Item and C_Item.GetItemNameByID,id)
            or call(GetItemInfo,id)
    end
end
local KEEP="|cff33ff66KEEP|r"
local function containsKeep(tooltip)
    local n=call(tooltip.NumLines,tooltip)
    local name=call(tooltip.GetName,tooltip)
    if type(n)~="number" or type(name)~="string" then return appended==true end
    for i=1,n do
        local line=_G[name.."TextLeft"..i]
        if line and call(line.GetText,line)==KEEP then return true end
    end
    return false
end
function T.OnItem(tooltip,data)
    if tooltip~=tip then return end
    local name=nameFrom(tooltip,data)
    if name~=item then clear() end
    item=name
    rows=name and T.Query(name) or nil
    if not rows then
        if detail then detail:Hide() end
        return
    end
    if not containsKeep(tooltip) then
        tooltip:AddLine(KEEP)
        appended=true
    end
    -- No tooltip:Show(), no RefreshData(), no Pawn request.
    T.UpdateDetails()
end
local installed=false
function T.Install()
    if installed or not GameTooltip then return end
    tip=GameTooltip
    local legacy=false
    if type(tip.HookScript)=="function" then
        legacy=pcall(tip.HookScript,tip,"OnTooltipSetItem",function(self) T.OnItem(self) end)
        pcall(tip.HookScript,tip,"OnTooltipCleared",clear)
        pcall(tip.HookScript,tip,"OnHide",clear)
        pcall(tip.HookScript,tip,"OnShow",function() T.UpdateDetails() end)
    end
    local processor=TooltipDataProcessor
    local types=Enum and Enum.TooltipDataType
    if processor and type(processor.AddTooltipPostCall)=="function" and types and types.Item~=nil then
        pcall(processor.AddTooltipPostCall,types.Item,function(self,data) T.OnItem(self,data) end)
        -- Clear our attached panel on any non-item data rebuild, if the client exposes it.
        if types.Unit~=nil then pcall(processor.AddTooltipPostCall,types.Unit,function(self) if self==tip then clear() end end) end
        if types.Spell~=nil then pcall(processor.AddTooltipPostCall,types.Spell,function(self) if self==tip then clear() end end) end
    end
    installed=true
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("MODIFIER_STATE_CHANGED")
events:SetScript("OnEvent",function(_,event,key)
    if event=="PLAYER_LOGIN" then T.Install()
    elseif key=="LCTRL" or key=="RCTRL" or key=="LSHIFT" or key=="RSHIFT" or key=="LALT" or key=="RALT" then
        if item then rows=T.Query(item) end
        T.UpdateDetails()
    end
end)
T.events=events
if SlashCmdList then
    SLASH_JCDRPROFTOOLTIP1="/hbprofkey"
    SlashCmdList.JCDRPROFTOOLTIP=function(msg)
        local key=(msg or ""):upper():match("^%s*(%a+)%s*$")
        if key and T.SetModifier(key) then
            print("JCDRbox Profession Advisor modifier: "..key)
        else print("JCDRbox: /hbprofkey CTRL or SHIFT (ALT is used by Party Pawn)") end
    end
end
