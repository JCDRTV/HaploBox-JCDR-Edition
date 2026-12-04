-- JB26.3.59: non-secure Mini presentation; no cast/attack automation.
local HB=HaploBox
local A={}
HB.MiniAdvanced=A
local defaults={xpSpace=true,cast=true,swing=true,nodesOnly=false}
local function plain(v) return not (issecretvalue and issecretvalue(v)) end
local function number(v) return type(v)=="number" and plain(v) and v==v and v~=math.huge and v~=-math.huge end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local function guid()
    local g=call(UnitGUID,"player")
    if plain(g) and type(g)=="string" and g~="" then return g end
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function prefs(create)
    if not HB.db then return nil end
    local g=guid()
    if not g then return nil end
    if type(HB.db.miniAdvanced)~="table" then
        if not create then return nil end
        HB.db.miniAdvanced={}
    end
    local db=HB.db.miniAdvanced
    if type(db[g])~="table" then
        if not create then return nil end
        db[g]={}
    end
    return db[g]
end
function A.Get()
    local p=prefs(false) or {}
    local r={}
    for k,d in pairs(defaults) do
        if type(p[k])=="boolean" then r[k]=p[k] else r[k]=d end
    end
    return r
end
function A.Set(k,v)
    if defaults[k]==nil or type(v)~="boolean" or combat() then return false end
    local p=prefs(true)
    if not p then return false end
    p[k]=v
    A.Refresh()
    return true
end
function A.Refresh()
    if HB.UpdateMiniHealLayout then HB.UpdateMiniHealLayout() end
    if HB.ApplyGatheringMiniMap then HB.ApplyGatheringMiniMap() end
end
-- Interface number is also checked for Forever builds without the project constant.
function A.MapAlpha()
    local _,_,_,interface=call(GetBuildInfo)
    local forever=(WOW_PROJECT_CAMELOT~=nil and WOW_PROJECT_ID==WOW_PROJECT_CAMELOT)
        or (number(interface) and interface>=16000 and interface<17000)
    if A.Get().nodesOnly and forever then return 0 end
    return 1
end
function A.XPGap()
    if not A.Get().xpSpace or not HB.XPSettings then return 0 end
    return HB.XPSettings.MiniReserve and HB.XPSettings.MiniReserve() or 0
end
function A.KeepXP()
    return A.XPGap()>0
end
function A.CastGap()
    return A.Get().cast and 30 or 0
end
local frame,root
local muted=setmetatable({},{__mode="k"})
local active=false
local nativeNames={"CastingBarFrame","PlayerCastingBarFrame","SwingTimerRangedFrame","RangedSwingTimerFrame"}
local function restoreNative()
    for f,alpha in pairs(muted) do
        if pcall(f.SetAlpha,f,alpha) then muted[f]=nil end
    end
end
local function muteNative(kind)
    for i,name in ipairs(nativeNames) do
        local f=_G[name]
        if f and (i<=2 or kind=="swing") and f.SetAlpha and f.GetAlpha then
            local forbidden=call(f.IsForbidden,f)
            if not forbidden then
                local alpha=call(f.GetAlpha,f)
                if number(alpha) then
                    if muted[f]==nil then muted[f]=alpha end
                    if alpha~=0 then pcall(f.SetAlpha,f,0) end
                end
            end
        end
    end
end
local function hide()
    if frame then frame:Hide() end
    restoreNative()
end
local function eligible()
    return active and HB.db and HB.db.miniHealMode and A.Get().cast and root and root:IsShown()
end
local function make()
    if frame then return frame end
    local f=CreateFrame("Frame","HaploBoxMiniCastBar",UIParent)
    frame=f
    f:SetFrameStrata("MEDIUM");f:EnableMouse(false);f:SetHeight(26)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints();bg:SetColorTexture(.063,.137,.196,.95)
    local bar=CreateFrame("StatusBar",nil,f)
    bar:SetPoint("TOPLEFT",f,"TOPLEFT",2,-2);bar:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-2,2)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:EnableMouse(false)
    f.bar=bar
    if HB.MenuStyle then HB.MenuStyle.OuterBorder(f) end
    local icon=f:CreateTexture(nil,"OVERLAY")
    icon:SetSize(22,22);icon:SetPoint("LEFT",f,"LEFT",3,0);f.icon=icon
    local text=bar:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    text:SetPoint("CENTER",bar,"CENTER",0,0);f.text=text
    local remaining=bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    remaining:SetPoint("RIGHT",bar,"RIGHT",-8,0);f.remaining=remaining
    f:Hide()
    return f
end
local function setText(label,v,fallback)
    if (not plain(v) or v~=nil) and pcall(label.SetText,label,v) then return end
    label:SetText(fallback or "")
end
local function setIcon(f,v)
    if (not plain(v) or v~=nil) and pcall(f.icon.SetTexture,f.icon,v) then f.icon:Show() else f.icon:Hide() end
end
local function setRemaining(f,seconds)
    if number(seconds) then f.remaining:SetText(string.format("%.1fs",math.max(0,seconds)))
    elseif (not plain(seconds) or seconds~=nil) and f.remaining.SetFormattedText then
        if not pcall(f.remaining.SetFormattedText,f.remaining,"%.1fs",seconds) then f.remaining:SetText("") end
    else f.remaining:SetText("") end
end
local function clearTimer(bar)
    -- Clear the duration binding before returning to ordinary values.
    if bar.SetTimerDuration then pcall(bar.SetTimerDuration,bar,nil) end
end
local swingStart,swingDuration
local function hunter()
    local _,class=call(UnitClass,"player")
    return plain(class) and class=="HUNTER"
end
local function rangedType()
    return Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.Ranged or 2
end
local function castData()
    local name,display,tex,startMS,endMS=call(UnitCastingInfo,"player")
    local channel=false
    if plain(name) and name==nil then
        name,display,tex,startMS,endMS=call(UnitChannelInfo,"player")
        channel=true
    end
    if name==nil then return nil end
    local duration=call(channel and UnitChannelDuration or UnitCastingDuration,"player")
    return {name=name,texture=tex,startMS=startMS,endMS=endMS,duration=duration,channel=channel}
end
function A.ReadSwing(now)
    if not A.Get().swing or not hunter() or not number(swingStart) or not number(swingDuration) then return nil end
    local elapsed=math.max(0,now-swingStart)
    if elapsed>=swingDuration then return nil end
    return {elapsed=elapsed,duration=swingDuration,remaining=swingDuration-elapsed}
end
local mode,cast
local function renderCast(f,c,now)
    local b=f.bar
    local ok=false
    if c.duration~=nil and type(b.SetTimerDuration)=="function" then
        local direction=Enum and Enum.StatusBarTimerDirection
        direction=direction and (c.channel and direction.RemainingTime or direction.ElapsedTime)
        local interpolation=Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate
        ok=pcall(b.SetTimerDuration,b,c.duration,interpolation,direction)
        if ok then mode="duration";cast=c end
    end
    if not ok and number(c.startMS) and number(c.endMS) and c.endMS>c.startMS then
        clearTimer(b)
        local start,finish=c.startMS/1000,c.endMS/1000
        if finish<=now then return false end
        b:SetMinMaxValues(0,finish-start)
        b:SetValue(c.channel and finish-now or math.max(0,now-start))
        mode="plain";cast=c;ok=true
    end
    if not ok then return false end
    b:SetStatusBarColor(c.channel and .16 or .68,c.channel and .56 or .46,c.channel and .68 or .15)
    setText(f.text,c.name,"Casting")
    setIcon(f,c.texture)
    return true
end
local function renderSwing(f,now)
    local s=A.ReadSwing(now)
    if not s then return false end
    if mode~="swing" then clearTimer(f.bar) end
    mode="swing";cast=nil
    f.bar:SetMinMaxValues(0,s.duration);f.bar:SetValue(s.elapsed)
    f.bar:SetStatusBarColor(.24,.63,.30)
    f.text:SetText("Auto Shot")
    setIcon(f,"Interface\\Icons\\Ability_Hunter_AutoShot")
    setRemaining(f,s.remaining)
    return true
end
local function updateTime()
    if not eligible() then hide();mode=nil;cast=nil;return end
    if not frame or not frame:IsShown() then return end
    local now=GetTime and GetTime() or 0
    if mode=="duration" and cast then
        local remaining=call(cast.duration.GetRemainingDuration,cast.duration)
        setRemaining(frame,remaining)
        if number(remaining) and remaining<=0 then hide();mode=nil;cast=nil end
    elseif mode=="plain" and cast then
        local start,finish=cast.startMS/1000,cast.endMS/1000
        if now>=finish then hide();mode=nil;cast=nil;return end
        frame.bar:SetValue(cast.channel and finish-now or math.max(0,now-start))
        setRemaining(frame,finish-now)
    elseif mode=="swing" then
        if not renderSwing(frame,now) then hide();mode=nil end
    end
end
function A.UpdateCast()
    if not eligible() then hide();mode=nil;cast=nil;return end
    local f=frame
    if not f then return end
    local now=GetTime and GetTime() or 0
    local c=castData()
    if c then
        -- If native secret duration cannot be displayed, keep original Blizzard bar.
        if not renderCast(f,c,now) then hide();mode=nil;cast=nil;return end
        f:Show();muteNative("cast");updateTime()
    elseif renderSwing(f,now) then f:Show();muteNative("swing")
    else hide();mode=nil;cast=nil end
end
function A.Attach(r,on)
    active=not not on
    root=r or root
    if not eligible() then hide();return end
    if not combat() then
        local f=make()
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT",root,"TOPLEFT",0,2)
        f:SetPoint("BOTTOMRIGHT",root,"TOPRIGHT",0,2)
        f:SetScript("OnUpdate",function()updateTime()end)
    end
    A.UpdateCast()
end
local ev=CreateFrame("Frame")
for _,e in ipairs({"UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_UPDATE","UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_SUCCEEDED","PLAYER_SWING","START_AUTOREPEAT_SPELL","STOP_AUTOREPEAT_SPELL",
    "PLAYER_TARGET_CHANGED","PLAYER_ENTERING_WORLD","PLAYER_DEAD","PLAYER_LOGOUT"}) do pcall(ev.RegisterEvent,ev,e) end
ev:SetScript("OnEvent",function(_,event,a,b)
    if event=="PLAYER_SWING" then
        if hunter() and plain(b) and b==rangedType() and number(a) and a>0 and a<=60 then
            swingStart=GetTime();swingDuration=a
        else return end
    elseif event=="STOP_AUTOREPEAT_SPELL" or event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_DEAD" or event=="PLAYER_ENTERING_WORLD" then
        swingStart=nil;swingDuration=nil
    elseif event=="PLAYER_LOGOUT" then active=false;hide();return
    elseif event=="START_AUTOREPEAT_SPELL" then
        -- Wait for the first native ranged swing; never guess an initial duration.
    elseif a~="player" then return end
    A.UpdateCast()
end)
