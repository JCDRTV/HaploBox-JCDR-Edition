-- Dedicated local XP presentation page. Uses the existing window manager.
local xpSettingsFrame
function HB.OpenXPSettings()
    if not HB.XPSettings then return end
    if not xpSettingsFrame then
        local X=HB.XPSettings
        local frame=makeWindow("XPSettings","XP SETTINGS",490,459)
        xpSettingsFrame=frame
        local controls={}
        local function refresh()
            local s=X.Get()
            for k,b in pairs(controls) do
                local effective=s[k] and (k=="immersive" or not s.immersive)
                if k=="immersive" or k=="custom" then effective=s[k] end
                b:SetText(effective and "ON" or "OFF")
                if HB.MenuStyle then HB.MenuStyle.Button(b,effective and "green" or "red") end
                if k~="immersive" then b:SetEnabled(not s.immersive) end
            end
            frame.widthText:SetText(s.width.."%")
            frame.heightText:SetText(s.height.." UI px")
            local adjustable=s.custom and not s.immersive
            for _,b in ipairs(frame.sizeButtons) do b:SetEnabled(adjustable) end
            frame.detectText:SetText((X.detected or 0)>0 and "Native Blizzard XP bar detected." or "Native XP bar not detected on this client yet.")
        end
        local function change(k,v)
            if lockedCombat() then HB.print("Change XP settings after combat.");return end
            if not X.Set(k,v) then HB.print("XP setting unavailable on this character.");return end
            refresh()
        end
        local function toggle(k,title,y)
            label(frame,title,18,y-5,320)
            controls[k]=button(frame,"OFF",359,y,111,function() change(k,not X.Get()[k]) end)
        end
        label(frame,"VISIBILITY  /  PER CHARACTER",18,-42,452):SetTextColor(.396,.851,1)
        toggle("immersive","Immersive Leveling (hide XP)",-64)
        toggle("blizzard","Blizzard XP Bar",-96)
        toggle("party","Party Frame XP / Rested Bars",-128)
        toggle("numbers","Allow XP Numbers / Hover Text",-160)
        toggle("chat","XP Gain Messages in Chat",-192)
        label(frame,"BLIZZARD XP BAR SIZE",18,-231,452):SetTextColor(.396,.851,1)
        toggle("custom","Custom Size / Bottom of Screen",-252)
        frame.sizeButtons={}
        local function dimension(k,title,y,step)
            label(frame,title,18,y-5,190)
            local value=label(frame,"",270,y-5,75)
            local minus=button(frame,"-",226,y,33,function() change(k,X.Get()[k]-step) end)
            local plus=button(frame,"+",351,y,33,function() change(k,X.Get()[k]+step) end)
            frame.sizeButtons[#frame.sizeButtons+1]=minus
            frame.sizeButtons[#frame.sizeButtons+1]=plus
            return value
        end
        frame.widthText=dimension("width","Width (% screen)",-284,5)
        frame.heightText=dimension("height","Height (6 - 48)",-316,2)
        button(frame,"FULL WIDTH",18,-353,211,function()
            if lockedCombat() then HB.print("Change XP settings after combat.");return end
            change("width",100);change("custom",true)
        end)
        button(frame,"RESET ORIGINAL SIZE",239,-353,231,function()
            if lockedCombat() then HB.print("Change XP settings after combat.");return end
            X.ResetSize();refresh()
        end)
        frame.detectText=label(frame,"",18,-391,452)
        label(frame,"World-space floating XP and quest reward text are client-controlled.",18,-417,452)
        frame:HookScript("OnShow",function() X.ApplyNative();refresh() end)
    end
    if HB.OpenQuickSubmenu then HB.OpenQuickSubmenu(xpSettingsFrame) end
end
