    run.member=text(run,"",12,-62,512,silver)
    run.selectors={}
    for i=1,5 do
        local index=i
        local x=12+((i-1)%3)*173
        local y=-80-math.floor((i-1)/3)*27
        run.selectors[i]=button(run,"",x,y,166,function() selectMember(index) end)
    end
    run.skill=text(run,"",12,-140,512,silver)
    run.rank=text(run,"",12,-160,512,muted)
    rule(run,-187,540)
    run.step=text(run,"",12,-200,512,accent)
    run.detail=text(run,"",12,-225,512,silver);run.detail:SetJustifyV("TOP")
    run.nextStep=text(run,"",12,-421,512,accent)
    run.source=text(run,"",12,-462,512,muted)
    button(run,"Previous",12,-490,120,function()
        if code then
            local steps=PG.GUIDES[code] or {}
            local index=manualIndex or run.currentIndex or (run.completed and (#steps+1) or 1)
            manualIndex=math.max(1,index-1);PG.RefreshUI()
        end
    end)
    button(run,"Current step",139,-490,120,function() manualIndex=nil;PG.RefreshUI() end)
    button(run,"Next",266,-490,120,function()
        if code then manualIndex=math.min(math.max(1,#(PG.GUIDES[code] or {})),(manualIndex or run.currentIndex or (run.completed and #(PG.GUIDES[code] or {}) or 0))+1);PG.RefreshUI() end
    end)
    button(run,"Back",393,-490,134,function() main:Show();HB.WindowManager.Open(main);run:Hide();PG.RefreshUI() end)
    text(run,"Craft counts are estimates, not bag/bank inventory totals.",12,-524,512,muted)
