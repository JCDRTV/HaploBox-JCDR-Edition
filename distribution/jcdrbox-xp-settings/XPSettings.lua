-- JB26.3.53: XP presentation only. No replacement XP engine or progression changes.
local HB=HaploBox
local X={}
HB.XPSettings=X
local defaults={blizzard=true,party=false,numbers=true,chat=true,immersive=false,custom=false,width=100,height=18}
local function call(obj,method,...)
    local f=obj and obj[method]
    if type(f)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(f,obj,...)
    if not ok or (issecretvalue and issecretvalue(a)) then return nil end
    return a,b,c,d,e
end
local function number(v)
    return type(v)=="number" and (not issecretvalue or not issecretvalue(v)) and v==v and v~=math.huge and v~=-math.huge
end
local function clamp(v,lo,hi,fallback)
    return number(v) and math.max(lo,math.min(hi,math.floor(v+.5))) or fallback
end
local function currentKey()
    if not UnitGUID then return nil end
    local ok,g=pcall(UnitGUID,"player")
    if ok and (not issecretvalue or not issecretvalue(g)) and type(g)=="string" and g~="" then return g end
end
function X.Get()
    local key=currentKey()
    local s=HB.db and HB.db.xpPresentation
    local own=type(s)=="table" and key and s[key]
    local result={}
    for k,v in pairs(defaults) do
        if type(v)=="boolean" then
            local given
            if type(own)=="table" then given=own[k] end
            if type(given)=="boolean" then result[k]=given else result[k]=v end
        else
            local given=type(own)=="table" and own[k]
            result[k]=clamp(given,k=="width" and 25 or 6,k=="width" and 100 or 48,v)
        end
    end
    return result
end
function X.PartyVisible()
    local s=X.Get();return s.party and not s.immersive
end
function X.NumbersVisible()
    local s=X.Get();return s.numbers and not s.immersive
end
local function locked()
    return InCombatLockdown and InCombatLockdown()
end
local queue,applying=false,false
local changedAlpha=setmetatable({},{__mode="k"})
local changedMouse=setmetatable({},{__mode="k"})
local changedGeometry=setmetatable({},{__mode="k"})
local hooked=setmetatable({},{__mode="k"})
local pending=false
local function alpha(o,desired)
    if not o then return end
    if desired~=nil then
        local before=call(o,"GetAlpha")
        if not number(before) then return end
        if changedAlpha[o]==nil then changedAlpha[o]=before end
        if before~=desired then call(o,"SetAlpha",desired) end
    elseif changedAlpha[o]~=nil then
        call(o,"SetAlpha",changedAlpha[o]);changedAlpha[o]=nil
    end
end
local function mouse(o,disable)
    if not o then return end
    if disable then
        local before=call(o,"IsMouseEnabled")
        if type(before)~="boolean" then return end
        if changedMouse[o]==nil then changedMouse[o]=before end
        if before then call(o,"EnableMouse",false) end
    elseif changedMouse[o]~=nil then
        call(o,"EnableMouse",changedMouse[o]);changedMouse[o]=nil
    end
end
local function rememberGeometry(o)
    if not o then return nil end
    if changedGeometry[o] then return changedGeometry[o] end
    local w,h=call(o,"GetSize")
    local count=call(o,"GetNumPoints")
    if not number(w) or not number(h) or w<=0 or h<=0 or not number(count) then return nil end
    local points={}
    for i=1,count do
        local a,b,c,d,e=call(o,"GetPoint",i)
        if not a then return nil end
        points[#points+1]={a,b,c,d,e}
    end
    local g={w=w,h=h,points=points}
    changedGeometry[o]=g
    return g
end
local function restoreGeometry(o)
    local g=changedGeometry[o]
    if not g then return end
    call(o,"ClearAllPoints")
    for _,p in ipairs(g.points) do call(o,"SetPoint",p[1],p[2],p[3],p[4],p[5]) end
    call(o,"SetSize",g.w,g.h)
    changedGeometry[o]=nil
end
local function resize(bar,s)
    local width=call(UIParent,"GetWidth")
    local uiScale=call(UIParent,"GetEffectiveScale") or 1
    local barScale=call(bar,"GetEffectiveScale") or uiScale
    if not number(width) or not number(uiScale) or not number(barScale) or barScale<=0 then return false end
    if not rememberGeometry(bar) then return false end
    local child=bar.StatusBar
    if child and child~=bar and not rememberGeometry(child) then return false end
    local ratio=uiScale/barScale
    local w,h=width*s.width/100*ratio,s.height*ratio
    local point,relative,relativePoint,x,y=call(bar,"GetPoint",1)
    if point~="BOTTOM" or relative~=UIParent or relativePoint~="BOTTOM" or x~=0 or y~=0 then
        call(bar,"ClearAllPoints")
        call(bar,"SetPoint","BOTTOM",UIParent,"BOTTOM",0,0)
    end
    local bw,bh=call(bar,"GetSize")
    if bw~=w or bh~=h then call(bar,"SetSize",w,h) end
    if child and child~=bar then
        local cw,ch=call(child,"GetSize")
        if cw~=w or ch~=h then call(child,"SetSize",w,h) end
    end
    call(bar,"UpdateTick")
    return true
end
local function request()
    if applying or queue then return end
    local s=X.Get()
    if not (s.immersive or not s.blizzard or not s.numbers or s.custom or next(changedAlpha) or next(changedGeometry)) then return end
    if locked() then pending=true;return end
    queue=true
    if C_Timer and C_Timer.After then
        C_Timer.After(0,function() queue=false;X.ApplyNative() end)
    else queue=false;X.ApplyNative() end
end
local function watch(o,method)
    if not o or type(o[method])~="function" or not hooksecurefunc then return end
    hooked[o]=hooked[o] or {}
    if hooked[o][method] then return end
    local ok=pcall(hooksecurefunc,o,method,request)
    if ok then hooked[o][method]=true end
end
local function watchScript(o,event)
    if not o or type(o.HookScript)~="function" then return end
    hooked[o]=hooked[o] or {}
    if hooked[o][event] then return end
    local ok=pcall(o.HookScript,o,event,request)
    if ok then hooked[o][event]=true end
end
local function discover()
    local out,seen={},{}
    local manager=_G.StatusTrackingBarManager
    local enum=_G.StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum
    local function add(bar,container)
        if not bar or seen[bar] or type(bar.SetAlpha)~="function" then return end
        seen[bar]=true;out[#out+1]={bar=bar,container=container}
        watchScript(bar,"OnShow");watchScript(bar,"OnHide");watchScript(bar,"OnSizeChanged")
        watch(bar,"UpdateTextVisibility")
    end
    local function inspect(c)
        if not c then return end
        if type(c.bars)=="table" then
            for index,b in pairs(c.bars) do
                if b and (b.isExpBar==true or enum and index==enum.Experience) then
                    add(b,c~=manager and c or nil)
                end
            end
        end
        local shown=call(c,"GetShownBar")
        if shown and shown.isExpBar==true then add(shown,c~=manager and c or nil) end
        watch(c,"ResizeContainerBars");watch(c,"UpdateShownState");watch(c,"UpdateDividers")
        watchScript(c,"OnSizeChanged")
    end
    if manager then
        inspect(manager);watch(manager,"UpdateBarsShown");watch(manager,"CheckForLayoutChange")
        if type(manager.barContainers)=="table" then
            for _,c in pairs(manager.barContainers) do inspect(c) end
        end
    end
    inspect(_G.MainStatusTrackingBarContainer);inspect(_G.SecondaryStatusTrackingBarContainer)
    add(_G.MainMenuExpBar);add(_G.ExperienceBar)
    return out
end
local function textObjects(bar)
    local child=bar.StatusBar
    local overlay=bar.OverlayFrame
    return {overlay and overlay.Text or false,bar.Text or false,bar.TextString or false,
        child and child.TextString or false,child and child.Text or false,
        bar==_G.MainMenuExpBar and _G.MainMenuBarExpText or false}
end
function X.ApplyNative()
    if applying then return end
    if not HB.db then return end
    if locked() then pending=true;return end
    applying=true;pending=false
    local s=X.Get()
    local hidden=s.immersive or not s.blizzard
    local hideText=hidden or not s.numbers
    local bars=discover()
    local usedAlpha,usedMouse,usedGeometry={},{},{}
    local function useAlpha(o)
        if o then usedAlpha[o]=true;alpha(o,0) end
    end
    local function useMouse(o)
        if o then usedMouse[o]=true;mouse(o,true) end
    end
    for _,entry in ipairs(bars) do
        local bar,c=entry.bar,entry.container
        if hidden then useAlpha(bar) end
        if hideText then
            for _,t in ipairs(textObjects(bar)) do if t then useAlpha(t) end end
            useMouse(bar);useMouse(bar.ExhaustionTick)
            if bar==_G.MainMenuExpBar then useMouse(_G.ExhaustionTick) end
        end
        if s.custom and not hidden then
            if resize(bar,s) then
                usedGeometry[bar]=true
                if bar.StatusBar and bar.StatusBar~=bar then usedGeometry[bar.StatusBar]=true end
            end
        end
        -- Only suppress the shared container's old border/dividers while XP
        -- occupies it. Reputation/Honor/other tracked bars stay untouched.
        if c and (hidden or s.custom) and call(c,"GetShownBar")==bar then
            useAlpha(c.BarFrameTexture)
            local pool=c.HorizontalDividersPool
            if pool and type(pool.EnumerateActive)=="function" then
                pcall(function() for divider in pool:EnumerateActive() do useAlpha(divider) end end)
            end
        end
        if bar==_G.MainMenuExpBar and hidden then useAlpha(_G.ExhaustionTick) end
    end
    for o in pairs(changedGeometry) do if not usedGeometry[o] then restoreGeometry(o) end end
    for o in pairs(changedAlpha) do if not usedAlpha[o] then alpha(o,nil) end end
    for o in pairs(changedMouse) do if not usedMouse[o] then mouse(o,false) end end
    X.detected=#bars
    X.pending=pending
    applying=false
end
function X.Set(k,v)
    if defaults[k]==nil or not HB.db or locked() then return false end
    local key=currentKey()
    if not key then return false end
    if type(defaults[k])=="boolean" then
        if type(v)~="boolean" then return false end
    else v=clamp(v,k=="width" and 25 or 6,k=="width" and 100 or 48,defaults[k]) end
    local before=X.PartyVisible()
    if type(HB.db.xpPresentation)~="table" then HB.db.xpPresentation={} end
    local db=HB.db.xpPresentation
    if type(db[key])~="table" then db[key]={} end
    db[key][k]=v
    X.ApplyNative()
    if before~=X.PartyVisible() and HB.LayoutPartyFrame then HB.LayoutPartyFrame() end
    if HB.RefreshPartyFrame then HB.RefreshPartyFrame() end
    if HaploBoxA4 and HaploBoxA4.UpdateInformationUI then HaploBoxA4.UpdateInformationUI() end
    return true
end
function X.ResetSize()
    return X.Set("custom",false)
end
-- Hide XP gain chat lines only; XP reporting and all unrelated events still run.
local function filterXP()
    local s=X.Get();return s.immersive or not s.chat
end
if ChatFrame_AddMessageEventFilter then
    pcall(ChatFrame_AddMessageEventFilter,"CHAT_MSG_COMBAT_XP_GAIN",filterXP)
end
local ev=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LEVEL_UP","PLAYER_REGEN_ENABLED",
    "DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","ADDON_LOADED","UPDATE_FACTION"}) do pcall(ev.RegisterEvent,ev,e) end
ev:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_ENABLED" then
        if pending then X.ApplyNative() end
    elseif event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" then
        X.ApplyNative()
        request()
    else request() end
end)
