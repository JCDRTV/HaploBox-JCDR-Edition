-- Common scale UI for normal non-secure windows. Never touch secure unit frames.
function W.ScaleControl(f,lo,hi,get,set,isLocked,right)
    local slider=CreateFrame("Slider",nil,f)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(96,18);slider:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-(right or 6),5)
    slider:SetFrameLevel(f:GetFrameLevel()+40)
    slider:SetMinMaxValues(lo,hi);slider:SetValueStep(.05)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:EnableMouse(true)
    if slider.SetMouseClickEnabled then slider:SetMouseClickEnabled(true) end
    local bg=slider:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints();bg:SetColorTexture(.024,.051,.082,1)
    local track=slider:CreateTexture(nil,"ARTWORK")
    track:SetPoint("LEFT",slider,"LEFT",4,0);track:SetPoint("RIGHT",slider,"RIGHT",-4,0)
    track:SetHeight(3);track:SetColorTexture(.157,.376,.502,1)
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb=slider:GetThumbTexture()
    if thumb then thumb:SetSize(9,14);thumb:SetVertexColor(.396,.851,1,1) end
    local label=slider:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    label:SetPoint("RIGHT",slider,"LEFT",-5,0);label:SetTextColor(.396,.851,1)
    local updating=false
    local control={slider=slider,label=label}
    function control.Refresh()
        updating=true
        local v=clamp(tonumber(get()) or 1,lo,hi)
        slider:SetValue(v);label:SetText(math.floor(v*100+.5).."%")
        slider:SetShown(not isLocked() and not combat())
        updating=false
    end
    slider:SetScript("OnValueChanged",function(_,v)
        if updating or combat() or isLocked() or not valid(v) then return end
        if math.abs((tonumber(get()) or 1)-v)>.001 then set(clamp(v,lo,hi)) end
        control.Refresh()
    end)
    control.Refresh()
    return control
end
function W.SetWindowScale(f,v)
    local e=entries[f]
    if not e or combat() or not valid(v) then return false end
    local r=rect(f)
    pref(e.id).scale=clamp(v,.35,1.5)
    fit(e)
    if r then move(e,r.l,UIParent:GetHeight()-r.t) end
    W.Save(f,true)
    return true
end
