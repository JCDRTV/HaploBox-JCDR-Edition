-- Compact pilot window; closing it never disables synchronization.
local U={}
function U.attach(HB,M,api,createFrame,parent,slash,globals)
    if type(slash)~="table" or type(globals)~="table" or slash.JCDRLEVELINGGUIDE then return false end
    local guide=HB.LevelingGuide
    local frame,stepText,body,status,start,resync,opened
    local function update()
        if not frame then return end
        local state,index=guide.Current()
        local step=guide.CurrentStep()
        local done,total,offline,unknown=guide.Summary()
        if step then
            stepText:SetText("Step "..index.." / "..#M.PilotRoute.route.." - "..step.title)
            body:SetText(step.instruction or "")
            local localDone=M.QuestState.evaluate(step,api)
            local label=localDone==true and "Local: ready" or localDone==false and "Local: working" or "Local: unknown"
            if total then label=label.."   Team: "..done.."/"..total.." ready" end
            if offline and offline>0 then label=label.."   Offline: "..offline end
            if unknown and unknown>0 then label=label.."   Unknown: "..unknown end
            status:SetText(label)
        else
            stepText:SetText(state=="COMPLETE" and "Pilot complete" or "Coldridge Valley pilot")
            local hints={PLAYER_GUID_PENDING="Player GUID unavailable. Try /reload.",
                SERVER_NAME_PENDING="Realm name unavailable. Check Character Management.",
                NO_TEAM="Select the active team in Team Planner.",
                PARTY_PENDING="Join the planned party and wait for roster data.",
                OUTSIDE_TEAM="Player or leader is not in the planned team.",
                UNTRUSTED_OR_DUPLICATE="Check trusted members in Team Management.",
                CHARACTER_PENDING="Character registry data is missing.",
                NO_ROUTE="Leader: start the pilot."}
            body:SetText(state=="COMPLETE" and "All required characters completed the route." or "Status: "..tostring(state).."\n"..(hints[state] or ""))
            status:SetText("Manual quest accept / turn-in in this pilot.")
        end
        start:SetEnabled(guide.IsLeader() and state~="ACTIVE" and state~="COMPLETE")
        local style=HB.MenuStyle
        if style and style.Button then style.Button(start,"green");style.Button(resync,"neutral") end
    end
    local function ensure()
        if frame then return end
        frame=createFrame("Frame",nil,parent)
        frame:SetSize(350,180);frame:SetPoint("CENTER",parent,"CENTER",0,160)
        frame:SetClampedToScreen(true);frame:SetMovable(true);frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton");frame:SetScript("OnDragStart",frame.StartMoving)
        frame:SetScript("OnDragStop",frame.StopMovingOrSizing)
        local style=HB.MenuStyle
        if style and style.Window then style.Window(frame) end
        local title=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
        title:SetText("JCDR Leveling Guide - TEST")
        if style and style.HeaderTitle then style.HeaderTitle(title,frame) else title:SetPoint("TOPLEFT",12,-8) end
        local close=createFrame("Button",nil,frame,"UIPanelButtonTemplate")
        close:SetSize(24,24);close:SetPoint("TOPRIGHT",-6,-3);close:SetText("X")
        if style and style.CloseButton then style.CloseButton(close,frame) end
        close:SetScript("OnClick",function()frame:Hide()end)
        local function label(y,font)
            local l=frame:CreateFontString(nil,"OVERLAY",font)
            l:SetPoint("TOPLEFT",frame,"TOPLEFT",12,y);l:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-12,y)
            l:SetJustifyH("LEFT");l:SetJustifyV("TOP")
            return l
        end
        stepText=label(-39,"GameFontNormal");body=label(-67,"GameFontHighlightSmall")
        status=label(-112,"GameFontHighlightSmall")
        start=createFrame("Button",nil,frame,"UIPanelButtonTemplate")
        start:SetSize(158,24);start:SetPoint("BOTTOMLEFT",12,12);start:SetText("Start CRV pilot")
        start:SetScript("OnClick",function()if guide.IsLeader() then guide.SelectRoute(M.PilotRoute.revision,true) end;update()end)
        resync=createFrame("Button",nil,frame,"UIPanelButtonTemplate")
        resync:SetSize(112,24);resync:SetPoint("BOTTOMRIGHT",-12,12);resync:SetText("Resync")
        resync:SetScript("OnClick",function()if not guide.Resync() then guide.Discover() end;update()end)
        frame:Hide()
    end
    local function open()
        ensure();opened=true;guide.Refresh();update();frame:Show()
    end
    globals.SLASH_JCDRLEVELINGGUIDE1="/jcdrguide"
    slash.JCDRLEVELINGGUIDE=open
    local previous=guide.OnDisplayChanged
    guide.OnDisplayChanged=function()
        if previous then pcall(previous) end
        local state=guide.Current()
        if not opened and (state=="ACTIVE" or state=="COMPLETE") then open()
        elseif frame and frame:IsShown() then update() end
    end
    return true
end
return U
