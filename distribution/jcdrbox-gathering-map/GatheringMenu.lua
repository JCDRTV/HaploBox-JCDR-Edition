-- Dedicated gathering settings; original Quick Menu toggle is unchanged.
local gatherSettingsFrame
function HB.OpenGatheringMapSettings()
    local G=HB.GatheringPresentation
    if not G then return end
    if not gatherSettingsFrame then
        local frame=makeWindow("GatheringMapSettings","GATHERING MAP SETTINGS",490,292)
        gatherSettingsFrame=frame
        label(frame,"MINI UI / LOCAL CHARACTER",18,-43,452):SetTextColor(.396,.851,1)
        local indicator=button(frame,"ON",359,-67,111,function()
            if lockedCombat() then HB.print("Change Gathering Map after combat.");return end
            G.Set("icons",not G.Get().icons)
            frame.refreshGather()
        end)
        label(frame,"Mining / Herbalism / Skinning icons",18,-73,325)
        label(frame,"Native minimap / blip scale",18,-108,320)
        local value=label(frame,"AUTO",270,-108,100)
        local function adjust(delta)
            if lockedCombat() then HB.print("Change Gathering Map after combat.");return end
            local s=G.Get().scale
            if s==0 then s=200 end
            G.Set("scale",math.max(100,math.min(300,s+delta)))
            frame.refreshGather()
        end
        button(frame,"-",226,-102,33,function() adjust(-25) end)
        button(frame,"+",373,-102,33,function() adjust(25) end)
        button(frame,"AUTO SCALE",18,-145,212,function()
            if lockedCombat() then HB.print("Change Gathering Map after combat.");return end
            G.Set("scale",0);frame.refreshGather()
        end)
        button(frame,"300% SCALE",239,-145,231,function()
            if lockedCombat() then HB.print("Change Gathering Map after combat.");return end
            G.Set("scale",300);frame.refreshGather()
        end)
        label(frame,"Map footprint stays fixed; native tracking blips scale with the map.",18,-186,452)
        label(frame,"Mining / herbs require active tracking. Skinning requires the profession.",18,-216,452)
        label(frame,"No tracking changes, map database or automatic gathering.",18,-246,452)
        function frame.refreshGather()
            local s=G.Get()
            indicator:SetText(s.icons and "ON" or "OFF")
            if HB.MenuStyle then HB.MenuStyle.Button(indicator,s.icons and "green" or "red") end
            value:SetText(s.scale==0 and "AUTO" or s.scale.."%")
        end
        frame:HookScript("OnShow",frame.refreshGather)
    end
    if HB.OpenQuickSubmenu then HB.OpenQuickSubmenu(gatherSettingsFrame) end
end
