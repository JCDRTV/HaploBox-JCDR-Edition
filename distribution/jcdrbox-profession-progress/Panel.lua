local WIDTH,ROW,MAXVISIBLE=284,25,24
local scrollOffset=0
local function visibleCount(count,scale)
    local height=UIParent:GetHeight()
    if not num(height) or height<200 then height=720 end
    return math.max(1,math.min(MAXVISIBLE,count,math.floor((height*.70/scale-62)/ROW)))
end
local function make()
    if frame then return frame end
    local f=CreateFrame("Frame","HaploBoxGatheringProgress",UIParent)
    frame=f;rows={}
    f:SetSize(WIDTH,86);f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(false)
    local style=HB.MenuStyle
    if style then style.Window(f,30) end
    local head=CreateFrame("Frame",nil,f)
    head:SetPoint("TOPLEFT",f,"TOPLEFT",0,0);head:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
    head:SetHeight(30);head:EnableMouse(false);head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart",function()if M.Get().unlocked and not locked() then f:StartMoving() end end)
    head:SetScript("OnDragStop",function()f:StopMovingOrSizing();savePosition() end)
    f.head=head
    local title=head:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    title:SetText("PROFESSION PROGRESS")
    if style then style.HeaderTitle(title,head) else title:SetPoint("LEFT",head,"LEFT",10,0) end
    local function button(slot,fn)
        local b=CreateFrame("Button",nil,head,"UIPanelButtonTemplate")
        if style then style.HeaderSlot(b,head,slot) end
        b:SetScript("OnClick",fn);return b
    end
    f.close=button(1,function()M.Set("enabled",false)end)
    f.lock=button(2,function()M.Set("unlocked",not M.Get().unlocked)end)
    f.fold=button(3,function()M.Set("collapsed",not M.Get().collapsed)end)
    if style then
        style.CloseButton(f.close,head)
        style.Button(f.fold,"neutral")
        style.Tooltip(f.fold,"Profession Progress","Collapse / expand the progress list.")
        style.Tooltip(f.lock,"Window lock","Click to lock / unlock movement.")
        style.Tooltip(f.close,"Close","Reopen in Gathering / Profession UI settings.")
    end
    local body=CreateFrame("Frame",nil,f)
    body:SetPoint("TOPLEFT",f,"TOPLEFT",0,-30);body:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",0,0)
    body:EnableMouseWheel(true)
    body:SetScript("OnMouseWheel",function(_,delta)
        if M.Get().collapsed then return end
        scrollOffset=math.max(0,scrollOffset-(delta>0 and 1 or -1)*3)
        M.Render()
    end)
    f.body=body
    f.status=body:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,7);f.status:SetTextColor(.72,.77,.82)
    for i=1,MAXVISIBLE do
        local r=CreateFrame("Frame",nil,body)
        r:SetSize(WIDTH-20,22);r:SetPoint("TOPLEFT",body,"TOPLEFT",10,-4-(i-1)*ROW);r:EnableMouse(false)
        r.icon=r:CreateTexture(nil,"ARTWORK");r.icon:SetSize(20,20);r.icon:SetPoint("LEFT",r,"LEFT",0,0)
        r.bar=CreateFrame("StatusBar",nil,r)
        r.bar:SetPoint("LEFT",r.icon,"RIGHT",4,0);r.bar:SetPoint("RIGHT",r,"RIGHT",0,0);r.bar:SetHeight(20)
        r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        local back=r.bar:CreateTexture(nil,"BACKGROUND");back:SetAllPoints();back:SetColorTexture(.12,.16,.20,.95)
        r.name=r.bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.name:SetPoint("LEFT",r.bar,"LEFT",5,0);r.name:SetWidth(154);r.name:SetJustifyH("LEFT");r.name:SetWordWrap(false)
        r.value=r.bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.value:SetPoint("RIGHT",r.bar,"RIGHT",-5,0)
        -- Actual profession name is available on hover; no extra wide column.
        r:EnableMouse(true)
        r:SetScript("OnEnter",function(self)
            if not self.entry or not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(self.entry.name.." - "..self.entry.profession)
            GameTooltip:AddLine(self.entry.skill.." / "..self.entry.cap)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide() end end)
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
    if HB.MenuStyle then HB.MenuStyle.LockButton(f.lock,not d.unlocked) end
    f.fold:SetText(d.collapsed and "+" or "-")
    local n=visibleCount(#entries,d.scale)
    scrollOffset=math.max(0,math.min(scrollOffset,math.max(0,#entries-n)))
    if d.collapsed then
        f.body:Hide()
        f:SetHeight(30)
    else
        f.body:Show()
        for i,r in ipairs(rows) do
            local a=i<=n and entries[i+scrollOffset] or nil
            r.entry=a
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
        f:SetHeight(62+math.max(1,math.min(n,#entries))*ROW)
        if #entries==0 then
            f.status:SetText(waiting>0 and "Waiting for profession sync..." or "No learned professions")
        else
            local state=waiting>0 and ("~ Cached / waiting: "..waiting) or "Live profession sync"
            if #entries>n then state=(scrollOffset+1).."-"..math.min(#entries,scrollOffset+n).."/"..#entries.." | "..state end
            f.status:SetText(state)
        end
    end
    f:Show()
    rendering=false
end
