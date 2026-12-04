-- Presentation only: native Blizzard DamageMeter owns all combat statistics.
local HB=HaploBox
local M={}
HB.NativeDamageMeter=M
local function call(o,k,...)
    if not o or type(o[k])~="function" then return nil end
    local ok,a,b,c,d,e=pcall(o[k],o,...)
    if ok then return a,b,c,d,e end
end
local function number(v) return type(v)=="number" and (not issecretvalue or not issecretvalue(v)) and v==v and math.abs(v)<math.huge end
local function clamp(v,l,h) return math.max(l,math.min(h,v)) end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function prefs(create)
    if not HB.db or not UnitGUID then return nil end
    local g=UnitGUID("player")
    if type(g)~="string" or (issecretvalue and issecretvalue(g)) or g=="" then return nil end
    if type(HB.db.nativeDamageMeter)~="table" then if not create then return nil end;HB.db.nativeDamageMeter={} end
    local p=HB.db.nativeDamageMeter[g]
    if type(p)~="table" then if not create then return nil end;p={};HB.db.nativeDamageMeter[g]=p end
    return p
end
function M.Get()
    local p=prefs(false) or {}
    return {enabled=p.enabled==true,snap=p.snap~=false,match=p.match~=false,skin=p.skin~=false,unlocked=p.unlocked==true,
        scale=number(p.scale) and clamp(p.scale,.65,1.5) or 1,x=number(p.x) and p.x or nil,y=number(p.y) and p.y or nil}
end
local function root() return _G.DamageMeter end
local function available()
    if not C_DamageMeter or type(C_DamageMeter.IsDamageMeterAvailable)~="function" then return false end
    local ok,v=pcall(C_DamageMeter.IsDamageMeterAvailable)
    return ok and v==true
end
function M.Available() return available() and root()~=nil and type(root().GetPrimarySessionWindow)=="function" end
local function cvar()
    if C_CVar and C_CVar.GetCVar then local ok,v=pcall(C_CVar.GetCVar,"damageMeterEnabled");if ok then return v end end
    if GetCVar then local ok,v=pcall(GetCVar,"damageMeterEnabled");if ok then return v end end
end
local function setCVar(v)
    local f=C_CVar and C_CVar.SetCVar or SetCVar
    if type(f)=="function" and cvar()~=v then pcall(f,"damageMeterEnabled",v) end
end
local function ratio(f)
    local a,b=call(f,"GetEffectiveScale"),call(UIParent,"GetEffectiveScale")
    if number(a) and number(b) and a>0 and b>0 then return a/b end
end
local function snapshot(f)
    local s={scale=call(f,"GetScale"),w=call(f,"GetWidth"),h=call(f,"GetHeight"),points={}}
    for i=1,call(f,"GetNumPoints") or 0 do
        s.points[i]={f:GetPoint(i)}
    end
    return s
end
local function restore(f,s)
    if not s then return end
    if number(s.scale) then f:SetScale(s.scale) end
    if number(s.w) and number(s.h) then f:SetSize(s.w,s.h) end
    f:ClearAllPoints()
    for _,p in ipairs(s.points) do f:SetPoint(unpack(p)) end
end
local state,bar,busy,moving
local function primary(f) return call(f,"GetPrimarySessionWindow") end
local function party()
    local p=_G.HaploBoxPartyFrame
    if p and call(p,"IsShown") and call(p,"GetWidth") and p:GetWidth()>0 then return p end
end
local function savePosition()
    local f=root()
    local p=prefs(true)
    if not f or not p then return end
    local r=ratio(f)
    local x,y=call(f,"GetLeft"),call(f,"GetTop")
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if r and number(x) and number(y) and w>0 and h>0 then
        p.x=clamp(x*r/w,0,.98);p.y=clamp(y*r/h,.02,1)
    end
end
-- Replace only native texture artwork with reversible color fills.
local function skinTexture(t,col,original)
    if not t or not t.GetAtlas or not t.SetColorTexture then return end
    if not original[t] then
        local atlas=call(t,"GetAtlas")
        if type(atlas)~="string" or atlas=="" then return end
        original[t]={atlas=atlas,alpha=call(t,"GetAlpha")}
    end
    t:SetColorTexture(unpack(col))
end
local function restoreSkin()
    if not state then return end
    for t,s in pairs(state.textures) do
        call(t,"SetAtlas",s.atlas)
        if number(s.alpha) then call(t,"SetAlpha",s.alpha) end
    end
    state.textures={}
    local f=state.f
    local s=state.session
    if s and state.savedClass~=nil then call(s,"SetUseClassColor",state.savedClass) end
    if s and state.savedStyle~=nil then call(s,"SetStyle",state.savedStyle) end
    state.savedClass=nil;state.savedStyle=nil
    if state.border then state.border:Hide() end
end
local function applySkin(f,s)
    if not state or not HB.MenuStyle then return end
    if state.savedClass==nil then state.savedClass=call(s,"ShouldUseClassColor") end
    if state.savedStyle==nil then state.savedStyle=call(s,"GetStyle") end
    if state.savedClass~=nil then call(s,"SetUseClassColor",true) end
    if state.savedStyle~=nil and Enum and Enum.DamageMeterStyle and Enum.DamageMeterStyle.Thin then
        call(s,"SetStyle",Enum.DamageMeterStyle.Thin)
    end
    skinTexture(call(s,"GetHeader"),HB.MenuStyle.colors.header,state.textures)
    skinTexture(call(s,"GetBackground"),HB.MenuStyle.colors.bg,state.textures)
    if not state.border then
        local edge=CreateFrame("Frame",nil,f)
        edge:SetAllPoints(f);edge:EnableMouse(false);edge:SetFrameLevel(f:GetFrameLevel()+15)
        HB.MenuStyle.OuterBorder(edge);state.border=edge
    end
    state.border:Show()
end
local function geometry(f,d)
    if moving or not state then return end
    local p=d.snap and party()
    local s=d.scale
    local parentRatio=ratio(f)/(call(f,"GetScale") or 1)
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local w,h=state.native.w,state.native.h
    if not number(w) or not number(h) or not parentRatio or sw<=0 or sh<=0 then return end
    s=math.min(s,(sw-12)/(w*parentRatio),(sh-46)/(h*parentRatio))
    if s<=0 then return end
    if math.abs(f:GetScale()-s)>.001 then f:SetScale(s) end
    local eff=ratio(f)
    if p and d.match then
        local pw=call(p,"GetWidth")
        local pr=ratio(p)
        if number(pw) and pr and eff then w=clamp(pw*pr/eff,160,(sw-12)/eff) end
    end
    if math.abs(f:GetWidth()-w)>.1 then f:SetWidth(w) end
    f:ClearAllPoints()
    if p then
        -- Anchor to the actual party container, never parent to secure unit frames.
        f:SetPoint("TOPLEFT",p,"BOTTOMLEFT",0,-36/eff)
    else
        local x=d.x and d.x*sw or sw-w*eff-12
        local y=d.y and d.y*sh or sh*.65
        x=clamp(x,4,math.max(4,sw-w*eff-4))
        y=clamp(y,h*eff+4,math.max(h*eff+4,sh-34*eff-4))
        f:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/eff,y/eff)
    end
end
local function stopDrag()
    if not moving then return end
    local f=root()
    moving=false
    if f then f:StopMovingOrSizing();if f.SetUserPlaced then f:SetUserPlaced(false) end;savePosition() end
end
local function makeBar(f)
    if bar then return bar end
    local st=HB.MenuStyle
    local b=CreateFrame("Frame","HaploBoxNativeDamageMeterControls",UIParent)
    b:SetSize(284,30);b:SetFrameStrata("DIALOG");b:SetClampedToScreen(true);b:EnableMouse(true)
    st.Window(b,30)
    local title=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    title:SetText("DAMAGE METER");st.HeaderTitle(title,b)
    local function button(slot,fn)
        local k=CreateFrame("Button",nil,b,"UIPanelButtonTemplate")
        st.HeaderSlot(k,b,slot);k:SetFrameLevel(b:GetFrameLevel()+5)
        k:EnableMouse(true);k:RegisterForClicks("LeftButtonUp")
        k:SetScript("OnClick",fn);return k
    end
    b.close=button(1,function() M.Set("enabled",false) end);st.CloseButton(b.close,b)
    b.lock=button(2,function() M.Set("unlocked",not M.Get().unlocked) end)
    b.snap=button(3,function() M.Set("snap",not M.Get().snap) end)
    st.Tooltip(b.snap,"Snap to Party Frame","Click to attach/detach the meter.")
    local drag=CreateFrame("Frame",nil,b)
    drag:SetPoint("TOPLEFT",b,"TOPLEFT",0,0);drag:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-96,0)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function()
        if combat() or not M.Get().unlocked or not state then return end
        local p=prefs(true);if not p then return end
        savePosition();p.snap=false
        moving=true;state.f:SetMovable(true);state.f:StartMoving()
    end)
    drag:SetScript("OnDragStop",function() stopDrag();M.Refresh() end)
    drag:SetScript("OnMouseUp",function(_,key) if key=="LeftButton" and moving then stopDrag();M.Refresh() end end)
    local slider=CreateFrame("Slider",nil,b)
    slider:SetSize(100,18);slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(.65,1.5);slider:SetValueStep(.05)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local bg=slider:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(unpack(st.colors.bg))
    local line=slider:CreateTexture(nil,"ARTWORK")
    line:SetPoint("LEFT",slider,"LEFT",4,0);line:SetPoint("RIGHT",slider,"RIGHT",-4,0)
    line:SetHeight(3);line:SetColorTexture(unpack(st.colors.edge))
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb=slider:GetThumbTexture();if thumb then thumb:SetSize(9,14);thumb:SetVertexColor(.396,.851,1,1) end
    slider:EnableMouse(true);slider:SetFrameLevel(b:GetFrameLevel()+10)
    local label=slider:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    label:SetPoint("RIGHT",slider,"LEFT",-5,0);label:SetTextColor(.396,.851,1)
    slider:SetScript("OnValueChanged",function(_,v)
        if busy or combat() or not M.Get().unlocked then return end
        M.Set("scale",v)
    end)
    b.slider=slider;b.scaleLabel=label;b.drag=drag
    b:Hide();bar=b;return b
end
local hooked=setmetatable({},{__mode="k"})
local function bind(f,s)
    if hooked[f] then return end
    hooked[f]=true
    if hooksecurefunc then
        for _,k in ipairs({"RefreshLayout","SetIsEditing","UpdateShownState"}) do
            if type(f[k])=="function" then hooksecurefunc(f,k,function() M.Refresh() end) end
        end
    end
    f:HookScript("OnShow",function() M.Refresh() end)
    f:HookScript("OnHide",function() if bar then bar:Hide() end end)
end
function M.KeepNative()
    return M.Get().enabled and M.Available()
end
function M.Refresh()
    if busy or combat() or not HB.db then return end
    busy=true
    local f=root()
    local d=M.Get()
    local s=primary(f)
    if not d.enabled or not available() or not f or not s or call(f,"IsProtected")==true then
        if state then
            restoreSkin();restore(state.f,state.native)
            if state.movable~=nil then call(state.f,"SetMovable",state.movable) end
            state=nil
        end
        if bar then bar:Hide() end
        busy=false;return
    end
    if call(f,"IsEditing")==true then
        if state then restoreSkin();restore(f,state.native);state=nil end
        if bar then bar:Hide() end
        busy=false;return
    end
    if not state then state={f=f,session=s,native=snapshot(f),movable=call(f,"IsMovable"),textures={}} end
    if state.session~=s then restoreSkin();state.session=s end
    bind(f,s)
    if d.skin then applySkin(f,s) else restoreSkin() end
    geometry(f,d)
    local b=makeBar(f)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT",f,"TOPLEFT",0,2);b:SetPoint("BOTTOMRIGHT",f,"TOPRIGHT",0,2)
    b:SetScale(f:GetScale())
    HB.MenuStyle.LockButton(b.lock,not d.unlocked)
    b.snap:SetText(d.snap and "S" or "-");HB.MenuStyle.Button(b.snap,d.snap and "green" or "neutral")
    b.slider:ClearAllPoints();b.slider:SetPoint("TOPRIGHT",f,"BOTTOMRIGHT",0,-3)
    b.slider:SetValue(d.scale);b.scaleLabel:SetText(math.floor(d.scale*100+.5).."%")
    b.slider:SetShown(d.unlocked)
    b:SetShown(call(f,"IsShown")==true)
    busy=false
end
function M.Set(k,v)
    if combat() then return false end
    local p=prefs(true)
    if not p then return false end
    if k=="enabled" then
        if type(v)~="boolean" then return false end
        if v and not M.Available() then if HB.print then HB.print("Native Blizzard Damage Meter is unavailable on this client.") end;return false end
        p.enabled=v
        setCVar(v and "1" or "0")
    elseif k=="snap" or k=="match" or k=="skin" or k=="unlocked" then
        if type(v)~="boolean" then return false end
        if k=="snap" and not v then savePosition() end
        if k=="unlocked" and not v then stopDrag() end
        p[k]=v
    elseif k=="scale" and number(v) then
        if not M.Get().snap then savePosition() end
        p.scale=clamp(v,.65,1.5)
    elseif k=="reset" then p.x=nil;p.y=nil;p.scale=1;p.snap=true
    else return false end
    M.Refresh();return true
end
local ev=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","ADDON_LOADED","PLAYER_REGEN_ENABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","GROUP_ROSTER_UPDATE"}) do pcall(ev.RegisterEvent,ev,e) end
ev:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_LOADED" and name~="Blizzard_DamageMeter" then return end
    if event=="PLAYER_LOGIN" and hooksecurefunc then
        for _,k in ipairs({"LayoutPartyFrame","UpdateMiniHealLayout","SavePartyPosition","ApplyPartyPosition"}) do
            if type(HB[k])=="function" then hooksecurefunc(HB,k,M.Refresh) end
        end
    end
    M.Refresh()
end)
