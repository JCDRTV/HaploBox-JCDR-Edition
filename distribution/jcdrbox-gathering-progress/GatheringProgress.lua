-- JB26.3.56: current leader's gathering progress, using the existing PG stream.
local HB,PG=HaploBox,HaploBoxProfessionGuide
local M={}
HB.GatheringProgress=M
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a=pcall(fn,...)
    if not ok or (issecretvalue and issecretvalue(a)) then return nil end
    return a
end
local function num(v) return type(v)=="number" and (not issecretvalue or not issecretvalue(v)) and v==v and v~=math.huge and v~=-math.huge end
local function guid() return call(UnitGUID,"player") end
local function db(create)
    if not HB.db then return nil end
    local g=guid()
    if type(g)~="string" or g=="" then return nil end
    if type(HB.db.gatheringProgress)~="table" then
        if not create then return nil end
        HB.db.gatheringProgress={}
    end
    local d=HB.db.gatheringProgress
    if type(d[g])~="table" then
        if not create then return nil end
        d[g]={}
    end
    return d[g]
end
function M.Get()
    local d=db(false) or {}
    return {enabled=d.enabled~=false,unlocked=d.unlocked==true,
        scale=num(d.scale) and math.max(.65,math.min(1.5,d.scale)) or 1,
        x=num(d.x) and d.x or nil,y=num(d.y) and d.y or nil}
end
function M.Eligible()
    if not HB.db or not PG.db or HB.db.miniHealMode or not M.Get().enabled or call(IsInRaid) then return false end
    if call(IsInGroup) then
        local u=HB.UniversalTeam
        local p=u and call(u.LiveParty)
        return p~=nil and p.leader==guid()
    end
    return type(guid())=="string"
end
local defs={{code="MIN",color={.71,.53,.27}},{code="HERB",color={.29,.68,.34}},{code="SKIN",color={.62,.39,.25}}}
function M.Rows()
    local out,waiting={},0
    if not M.Eligible() then return out,waiting end
    local _,members
    if call(IsInGroup) then _,members=PG.GetActiveTeam()
    else
        local u=HB.UniversalTeam
        if u and u.SoloProfessionTeam then _,members=u.SoloProfessionTeam() end
    end
    for _,m in ipairs(members or {}) do
        local rec=PG.GetProfessionSkills(m.guid)
        if not rec or rec.status~="live" then waiting=waiting+1 end
        for _,def in ipairs(defs) do
            local s=rec and rec.skills and rec.skills[def.code]
            if s and num(s.skill) and num(s.cap) and s.skill>=0 and s.cap>0 then
                local prof=PG.PROFESSIONS[def.code]
                out[#out+1]={guid=m.guid,name=m.name,code=def.code,profession=prof.name,icon=prof.icon,
                    skill=s.skill,cap=s.cap,status=rec.status,color=def.color}
            end
        end
    end
    return out,waiting
end
local frame,rows
local function locked() return call(InCombatLockdown)==true end
local function position()
    if not frame or locked() then return end
    local d=M.Get()
    frame:SetScale(d.scale)
    frame:ClearAllPoints()
    if d.x and d.y then
        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",d.x*UIParent:GetWidth()/d.scale,d.y*UIParent:GetHeight()/d.scale)
    else frame:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",-20,-180) end
end
local function savePosition()
    if not frame then return end
    local d=db(true)
    local l,t=frame:GetLeft(),frame:GetTop()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if d and num(l) and num(t) and num(w) and num(h) and w>0 and h>0 then
        local ratio=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
        d.x=math.max(0,math.min(.98,l*ratio/w))
        d.y=math.max(.02,math.min(1,t*ratio/h))
    end
end
local function make()
    if frame then return frame end
    local f=CreateFrame("Frame","HaploBoxGatheringProgress",UIParent)
    frame=f;rows={}
    f:SetSize(284,86);f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(false)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints();bg:SetColorTexture(.025,.05,.08,.91)
    if HB.MenuStyle and HB.MenuStyle.Window then HB.MenuStyle.Window(f,30) end
    local head=CreateFrame("Frame",nil,f)
    head:SetPoint("TOPLEFT",f,"TOPLEFT",0,0);head:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
    head:SetHeight(30);head:EnableMouse(false);head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart",function()if M.Get().unlocked and not locked() then f:StartMoving() end end)
    head:SetScript("OnDragStop",function()f:StopMovingOrSizing();savePosition() end)
    f.head=head
    local title=head:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    title:SetPoint("LEFT",head,"LEFT",10,0);title:SetText("GATHERING PROGRESS");title:SetTextColor(.396,.851,1)
    local function button(text,x,fn)
        local b=CreateFrame("Button",nil,head,"UIPanelButtonTemplate")
        b:SetSize(24,22);b:SetPoint("RIGHT",head,"RIGHT",x,0);b:SetText(text)
        b:SetScript("OnClick",fn);return b
    end
    f.lock=button("L",-30,function()M.Set("unlocked",not M.Get().unlocked)end)
    f.close=button("X",-4,function()M.Set("enabled",false)end)
    f.status=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,7);f.status:SetTextColor(.72,.77,.82)
    for i=1,10 do
        local r=CreateFrame("Frame",nil,f)
        r:SetSize(264,22);r:SetPoint("TOPLEFT",f,"TOPLEFT",10,-34-(i-1)*25);r:EnableMouse(false)
        r.icon=r:CreateTexture(nil,"ARTWORK");r.icon:SetSize(20,20);r.icon:SetPoint("LEFT",r,"LEFT",0,0)
        r.bar=CreateFrame("StatusBar",nil,r)
        r.bar:SetPoint("LEFT",r.icon,"RIGHT",4,0);r.bar:SetPoint("RIGHT",r,"RIGHT",0,0);r.bar:SetHeight(20)
        r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        local back=r.bar:CreateTexture(nil,"BACKGROUND");back:SetAllPoints();back:SetColorTexture(.12,.16,.20,.95)
        r.name=r.bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.name:SetPoint("LEFT",r.bar,"LEFT",5,0);r.name:SetWidth(154);r.name:SetJustifyH("LEFT");r.name:SetWordWrap(false)
        r.value=r.bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.value:SetPoint("RIGHT",r.bar,"RIGHT",-5,0)
        r:Hide();rows[i]=r
    end
    f:Hide();position()
    return f
end
local rendering=false
function M.Render()
    if rendering then return end
    if not M.Eligible() then if frame then frame:Hide() end;return end
    rendering=true
    local entries,waiting=M.Rows()
    if not frame and locked() then rendering=false;return end
    local f=make()
    local d=M.Get()
    f.head:EnableMouse(d.unlocked)
    f.lock:SetText(d.unlocked and "U" or "L")
    for i,r in ipairs(rows) do
        local a=entries[i]
        if a then
            r.icon:SetTexture(a.icon)
            r.bar:SetMinMaxValues(0,a.cap);r.bar:SetValue(math.min(a.skill,a.cap))
            local c=a.color
            r.bar:SetStatusBarColor(c[1],c[2],c[3],a.status=="live" and 1 or .45)
            r.name:SetText((a.status=="live" and "" or "~ ")..a.name)
            r.value:SetText(a.skill.." / "..a.cap)
            r:Show()
        else r:Hide() end
    end
    local n=math.min(10,#entries)
    f:SetHeight(62+math.max(1,n)*25)
    if n==0 then
        f.status:SetText(waiting>0 and "Waiting for profession sync..." or "No gathering professions")
    elseif waiting>0 then f.status:SetText("~ Cached / waiting: "..waiting.." member(s)")
    else f.status:SetText("Live profession sync") end
    f:Show()
    rendering=false
end
function M.Update()
    if not PG.db then return end
    PG.SetGatheringOpen(M.Eligible())
    M.Render()
end
function M.Set(key,v)
    if locked() then return false end
    local d=db(true)
    if not d then return false end
    if key=="enabled" or key=="unlocked" then
        if type(v)~="boolean" then return false end
        d[key]=v
    elseif key=="scale" then
        if not num(v) then return false end
        d.scale=math.max(.65,math.min(1.5,v));position()
    elseif key=="reset" then d.x=nil;d.y=nil;d.scale=1;position()
    else return false end
    M.Update();return true
end
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","PARTY_LEADER_CHANGED","UNIT_CONNECTION","PLAYER_REGEN_ENABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do pcall(events.RegisterEvent,events,e) end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" and hooksecurefunc then
        if type(HB.UpdateMiniHealLayout)=="function" then hooksecurefunc(HB,"UpdateMiniHealLayout",M.Update) end
        if type(HB.SetMiniHealMode)=="function" then hooksecurefunc(HB,"SetMiniHealMode",M.Update) end
    end
    if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then position() end
    M.Update()
end)
