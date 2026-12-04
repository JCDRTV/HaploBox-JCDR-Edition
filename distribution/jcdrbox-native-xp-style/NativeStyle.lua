-- Preserve the actual Blizzard container and its own decoration pool.
-- Shared containers are only resized while they display player XP.
local nativeLayouts=setmetatable({},{__mode="k"})
local legacyLayouts=setmetatable({},{__mode="k"})
local function size(o)
    local w,h=call(o,"GetSize")
    if number(w) and number(h) and w>0 and h>0 then return w,h end
end
local function setSize(o,w,h)
    local ow,oh=size(o)
    if ow and (math.abs(ow-w)>.01 or math.abs(oh-h)>.01) then
        call(o,"SetSize",w,h)
    end
end
local function geometry(o)
    local w,h=size(o)
    local n=call(o,"GetNumPoints")
    if not w or not number(n) then return nil end
    local points={}
    for i=1,n do
        local a,b,c,d,e=call(o,"GetPoint",i)
        if not a then return nil end
        points[#points+1]={a,b,c,d,e}
    end
    return {w=w,h=h,points=points}
end
local function restoreLayout(o,g)
    if not o or not g then return end
    call(o,"ClearAllPoints")
    for _,p in ipairs(g.points) do call(o,"SetPoint",p[1],p[2],p[3],p[4],p[5]) end
    setSize(o,g.w,g.h)
end
local function bottom(o)
    local a,b,c,x,y=call(o,"GetPoint",1)
    if a~="BOTTOM" or b~=UIParent or c~="BOTTOM" or x~=0 or y~=0 then
        call(o,"ClearAllPoints");call(o,"SetPoint","BOTTOM",UIParent,"BOTTOM",0,0)
    end
end
local function targetSize(o,s)
    local width=call(UIParent,"GetWidth")
    local uiScale=call(UIParent,"GetEffectiveScale") or 1
    local scale=call(o,"GetEffectiveScale") or uiScale
    if not number(width) or not number(uiScale) or not number(scale) or width<=0 or scale<=0 then return nil end
    return width*s.width/100*uiScale/scale,s.height*uiScale/scale
end
local function activeDividers(c,fn)
    local pool=c.HorizontalDividersPool
    if pool and type(pool.EnumerateActive)=="function" then
        pcall(function() for d in pool:EnumerateActive() do fn(d) end end)
    end
end
local function restoreDividers(g)
    for d,dh in pairs(g.dividers) do setSize(d,dh.w,dh.h) end
end
local function restoreNative(c)
    local g=nativeLayouts[c]
    if not g then return end
    restoreDividers(g)
    restoreLayout(c,g)
    if g.border then setSize(c.BarFrameTexture,g.border.w,g.border.h) end
    call(c,"ResizeContainerBars")
    call(c,"UpdateDividers",call(c,"GetExpectedSegments") or g.segments)
    -- Native layouts can have a different bar inset/height on another client.
    for b,old in pairs(g.bars) do
        setSize(b,old.w,old.h)
        if old.child and b.StatusBar then setSize(b.StatusBar,old.child.w,old.child.h) end
        call(b,"UpdateTick")
    end
    nativeLayouts[c]=nil
end
local function resizeNative(c,bar,s)
    if type(c.ResizeContainerBars)~="function" or type(c.UpdateDividers)~="function"
        or type(c.GetExpectedSegments)~="function" or not c.BarFrameTexture then return false end
    local segments=call(c,"GetExpectedSegments")
    local w,h=targetSize(c,s)
    if not w or not number(segments) or segments<1 or segments>100 then return false end
    local g=nativeLayouts[c]
    if not g then
        g=geometry(c)
        local bw,bh=size(c.BarFrameTexture)
        local xw,xh=size(bar)
        if not g or not bw or not xw then return false end
        g.border={w=bw,h=bh}
        g.xw,g.xh=xw,xh
        g.segments=segments
        g.dividers=setmetatable({},{__mode="k"})
        g.bars={}
        for _,b in pairs(c.bars or {}) do
            local bw0,bh0=size(b)
            if bw0 then
                local old={w=bw0,h=bh0}
                local cw,ch=size(b.StatusBar)
                if cw then old.child={w=cw,h=ch} end
                g.bars[b]=old
            end
        end
        nativeLayouts[c]=g
    end
    -- User height/width refer to the XP fill; keep Blizzard's original inset.
    local outerW,outerH=w+g.w-g.xw,h+g.h-g.xh
    local cw,ch=size(c)
    if not cw or outerW<=0 or outerH<=0 then return false end
    local changed=math.abs(cw-outerW)>.01 or math.abs(ch-outerH)>.01 or g.currentSegments~=segments
    bottom(c)
    if changed then
        restoreDividers(g)
        setSize(c,outerW,outerH)
        call(c,"ResizeContainerBars")
        call(c,"UpdateDividers",segments)
        g.currentSegments=segments
    end
    -- Do not hide, replace, tint or re-create any native frame art.
    setSize(c.BarFrameTexture,g.border.w*outerW/g.w,g.border.h*outerH/g.h)
    activeDividers(c,function(d)
        local original=g.dividers[d]
        if not original then
            local dw,dh=size(d)
            if dw then original={w=dw,h=dh};g.dividers[d]=original end
        end
        if original then setSize(d,original.w,original.h*outerH/g.h) end
    end)
    call(bar,"UpdateTick")
    return true
end
local function restoreLegacy(bar)
    local g=legacyLayouts[bar]
    if not g then return end
    call(bar,"SetScale",g.scale)
    restoreLayout(bar,g)
    legacyLayouts[bar]=nil
end
local function resizeLegacy(bar,s)
    -- Standalone classic XP bars have baked-in art and divisions. Uniform
    -- frame scaling retains these rather than stretching only the fill.
    if type(bar.SetScale)~="function" then return false end
    local g=legacyLayouts[bar]
    if not g then
        g=geometry(bar)
        local scale=call(bar,"GetScale")
        if not g or not number(scale) or scale<=0 then return false end
        g.scale=scale
        legacyLayouts[bar]=g
    end
    local w=targetSize(bar,s)
    local current=call(bar,"GetScale")
    if not w or not number(current) or current<=0 then return false end
    local target=current*w/g.w
    if not number(target) or target<=0 then return false end
    if math.abs(target-current)>.001 then call(bar,"SetScale",target) end
    bottom(bar)
    return true
end
