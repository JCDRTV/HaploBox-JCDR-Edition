-- JB26.3.32: optional docking for normal addon windows. No timers or secure mutations.
local HB=HaploBox
local W={}
HB.WindowManager=W
local entries,order={},{}
local quick,anchor,party
local busy=false
local function combat() return InCombatLockdown and InCombatLockdown() end
local function valid(n) return type(n)=="number" and n==n and not (issecretvalue and issecretvalue(n)) end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function prefs()
    if type(HB.db.windowManagement)~="table" then HB.db.windowManagement={} end
    return HB.db.windowManagement
end
local function pref(id)
    local p=prefs()
    if type(p[id])~="table" then p[id]={} end
    return p[id]
end
local function factor(f)
    return (f:GetEffectiveScale() or 1)/(UIParent:GetEffectiveScale() or 1)
end
local function rect(f)
    if not f or not f:IsShown() then return end
    local l,r,t,b=f:GetLeft(),f:GetRight(),f:GetTop(),f:GetBottom()
    if not (valid(l) and valid(r) and valid(t) and valid(b)) then return end
    local s=factor(f)
    return {l=l*s,r=r*s,t=t*s,b=b*s}
end
function W.Geometry(sw,sh,w,h,ref,avoid)
    local x,y=8,8
    if ref then
        x,y=ref.r+7,sh-ref.t
        if x+w>sw-4 then
            if ref.l-w-7>=4 then x=ref.l-w-7
            elseif sh-ref.b+7+h<=sh-4 then x,y=ref.l,sh-ref.b+7
            else x=sw-w-4 end
        end
    end
    x=clamp(x,4,math.max(4,sw-w-4))
    y=clamp(y,0,math.max(0,sh-h-4))
    -- If the chain cannot physically fit, prefer the right edge to covering party bars.
    if avoid and x<avoid.r and x+w>avoid.l and sh-y>avoid.b and sh-y-h<avoid.t
       and avoid.r+4+w<=sw-4 then x=avoid.r+4 end
    return x,y
end
local function getSaved(e)
    if e.id=="QuickMenu" then return HB.db.quickMenuPos end
    return HB.db.submenuPositions and HB.db.submenuPositions[e.id]
end
local function setSaved(e,x,y)
    local pos={clamp(x/UIParent:GetWidth(),0,.99),clamp(y/UIParent:GetHeight(),0,.99)}
    if e.id=="QuickMenu" then HB.db.quickMenuPos=pos
    else
        HB.db.submenuPositions=HB.db.submenuPositions or {}
        HB.db.submenuPositions[e.id]=pos
    end
end
local function screen()
    return UIParent:GetWidth(),UIParent:GetHeight()
end
local function move(e,x,y)
    local sw,sh=screen()
    local s=factor(e.f)
    local w,h=e.f:GetWidth()*s,e.f:GetHeight()*s
    x=clamp(x,4,math.max(4,sw-w-4));y=clamp(y,0,math.max(0,sh-h-4))
    local r=rect(e.f)
    if r and math.abs(r.l-x)<.25 and math.abs(sh-r.t-y)<.25 then return end
    e.f:ClearAllPoints()
    e.f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x/s,-y/s)
end
local function fit(e)
    local sw,sh=screen()
    local p=pref(e.id)
    local target=valid(p.scale) and clamp(p.scale,.35,1.5) or 1
    local parentFactor=factor(e.f)/(e.f:GetScale() or 1)
    local cap=math.min((sw-8)/(e.f:GetWidth()*parentFactor),(sh-8)/(e.f:GetHeight()*parentFactor))
    local s=math.max(.15,math.min(target,cap))
    if math.abs(e.f:GetScale()-s)>.002 then e.f:SetScale(s) end
end
local function partyRect()
    local a,b=rect(anchor),rect(party)
    if a and b then return {l=math.min(a.l,b.l),r=math.max(a.r,b.r),t=a.t,b=math.min(a.b,b.b)} end
    return a or b
end
local function place(e,ref,force)
    if not e or not e.f:IsShown() then return end
    if e.moving then return end
    local sw,sh=screen()
    if sw<=8 or sh<=8 then return end
    local p=pref(e.id)
    if not e.placed or force then fit(e) end
    if e.placed and not p.docked and not force then return end
    local x,y
    local saved=getSaved(e)
    if not p.docked and type(saved)=="table" and valid(saved[1]) and valid(saved[2]) then
        x,y=saved[1]*sw,saved[2]*sh
    elseif not p.docked and e.adopt and not e.placed then
        local r=rect(e.f)
        if r then x,y=r.l,sh-r.t;setSaved(e,x,y) end
    elseif not p.docked and e.placed then
        local r=rect(e.f)
        if r then x,y=r.l,sh-r.t end
    end
    if not x then
        local s=factor(e.f)
        x,y=W.Geometry(sw,sh,e.f:GetWidth()*s,e.f:GetHeight()*s,ref,partyRect())
    end
    move(e,x,y);e.placed=true
end
function W.Reflow()
    if busy or combat() or not HB.db then return end
    busy=true
    local ref=partyRect()
    if quick and quick.f:IsShown() then
        place(quick,ref,false);ref=rect(quick.f) or ref
    end
    for _,e in ipairs(order) do
        if e.f:IsShown() then
            place(e,ref,false)
            ref=rect(e.f) or ref
        end
    end
    busy=false
end
function W.Anchor(a,b) anchor,party=a,b end
function W.Save(f,detach)
    local e=entries[f];if not e or combat() then return end
    local r=rect(f);if not r then return end
    if detach then pref(e.id).docked=false end
    setSaved(e,r.l,UIParent:GetHeight()-r.t)
    e.placed=true
    W.Reflow()
end
function W.IsDocked(id) return pref(id).docked==true end
function W.ToggleDock(f)
    local e=entries[f];if not e or combat() then return end
    local p=pref(e.id)
    if p.docked then p.docked=false;W.Save(f,false)
    else p.docked=true;W.Reflow() end
    if HB.print then HB.print(e.id..": docking "..(p.docked and "ON" or "OFF")) end
end
function W.ToggleQuickDock()
    if quick then W.ToggleDock(quick.f) end
end
function W.Register(f,id,isQuick,adopt)
    if entries[f] then return entries[f] end
    local e={f=f,id=id,adopt=adopt}
    entries[f]=e
    if isQuick then quick=e else order[#order+1]=e end
    f:HookScript("OnHide",function()
        e.moving=false;e.placed=false
        if not busy then W.Reflow() end
    end)
    return e
end
function W.Open(f)
    local e=entries[f]
    if not e then e=W.Register(f,f.hbMenuName or f:GetName()) end
    -- Reopening appends to the active chain, without moving independent windows.
    if e~=quick then
        for i,v in ipairs(order) do if v==e then table.remove(order,i);break end end
        order[#order+1]=e
    end
    e.placed=false
    W.Reflow()
end
function W.UpdateQuick(force)
    if not quick or combat() then return end
    if force and quick.f:IsShown() and not quick.placed then
        place(quick,partyRect(),true)
    end
    W.Reflow()
end
function W.RefreshViewport()
    if combat() then return end
    if quick and quick.f:IsShown() then place(quick,partyRect(),true) end
    local ref=quick and rect(quick.f) or partyRect()
    for _,e in ipairs(order) do
        if e.f:IsShown() then place(e,ref,true);ref=rect(e.f) or ref end
    end
    W.Reflow()
end
local function isLocked(e)
    if e.id=="QuickMenu" then return HB.db.quickMenuLocked~=false end
    return not (HB.db.submenuLocks and HB.db.submenuLocks[e.id]==false)
end
local function setLocked(e,on)
    if e.id=="QuickMenu" then HB.db.quickMenuLocked=on
    else HB.db.submenuLocks=HB.db.submenuLocks or {};HB.db.submenuLocks[e.id]=on end
end
local function tooltip(button,title,body)
    HB.MenuStyle.Tooltip(button,title,body)
end
-- Fixed-layout windows scale as a unit (no clipped text / broken child anchors).
-- The grip applies its change on mouse release; no OnUpdate/ticker is required.
function W.Fixed(f,id,drag,lock,isQuick)
    local e=W.Register(f,id,isQuick)
    if not drag then
        drag=CreateFrame("Frame",nil,f)
        drag:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
        drag:SetSize(math.min(200,f:GetWidth()-110),HB.MenuStyle.HEADER_HEIGHT)
        drag:EnableMouse(true)
    end
    f:SetMovable(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function()
        if combat() or isLocked(e) then return end
        e.moving=true;f:StartMoving()
    end)
    drag:SetScript("OnDragStop",function()
        if not e.moving then return end
        f:StopMovingOrSizing();e.moving=false;W.Save(f,true)
    end)
    if not lock then
        lock=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
        HB.MenuStyle.HeaderSlot(lock,f,2)
    end
    local grip=CreateFrame("Button",nil,f)
    grip:SetSize(17,17);grip:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-3,3)
    grip:SetFrameLevel(f:GetFrameLevel()+30)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    local startX,startY,startScale
    grip:SetScript("OnMouseDown",function(_,key)
        if key~="LeftButton" or combat() or isLocked(e) then return end
        startX,startY=GetCursorPosition();startScale=f:GetScale()
        e.moving=true
    end)
    grip:SetScript("OnMouseUp",function(_,key)
        if key~="LeftButton" or not startX then return end
        local x,y=GetCursorPosition()
        local r=rect(f)
        e.moving=false
        if not combat() and not isLocked(e) then
            local u=UIParent:GetEffectiveScale() or 1
            local delta=((x-startX)-(y-startY))/(u*(f:GetWidth()+f:GetHeight()))
            pref(id).scale=clamp(startScale+delta,.35,1.5)
            fit(e)
            if r then move(e,r.l,UIParent:GetHeight()-r.t) end
            W.Save(f,false)
        end
        startX,startY,startScale=nil,nil,nil
    end)
    f:HookScript("OnHide",function() startX,startY,startScale=nil,nil,nil end)
    local function refresh()
        local locked=isLocked(e)
        HB.MenuStyle.LockButton(lock,locked)
        grip:SetShown(not locked)
    end
    lock:SetScript("OnClick",function()
        if combat() then return end
        if IsShiftKeyDown and IsShiftKeyDown() then W.ToggleDock(f);return end
        setLocked(e,not isLocked(e));refresh()
    end)
    tooltip(lock,"Window lock","Click to lock/unlock. Shift-click to toggle optional docking.")
    tooltip(grip,"Window scale","Drag and release to resize the entire fixed-layout window.")
    f:HookScript("OnShow",refresh)
    refresh()
    return e
end
-- Native resizable windows retain their original bounds, content reflow and locks.
function W.Native(f,id,lock,adopt)
    local e=W.Register(f,id,false,adopt)
    local old=lock:GetScript("OnClick")
    lock:SetScript("OnClick",function(self,...)
        if combat() then return end
        if IsShiftKeyDown and IsShiftKeyDown() then W.ToggleDock(f);return end
        if old then old(self,...) end
    end)
    tooltip(lock,"Window lock","Click to lock/unlock. Shift-click to toggle optional docking.")
    return e
end
function W.Begin(f)
    local e=entries[f];if e then e.moving=true end
end
function W.Finish(f,detach)
    local e=entries[f];if e and e.moving then e.moving=false;W.Save(f,detach) end
end
local events=CreateFrame("Frame")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent",function(_,event)
    if not HB.db then return end
    if event=="PLAYER_REGEN_ENABLED" then W.Reflow() else W.RefreshViewport() end
end)
