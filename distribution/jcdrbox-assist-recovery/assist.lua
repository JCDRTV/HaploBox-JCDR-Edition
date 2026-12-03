local function migrateFixedAssist()
    if locked() then return false end
    local name="HB Assist"
    local fixed="#showtooltip\n/assist party1"
    local current=macroBody(name)
    local idx=macroIndex(name)
    local bound=boxValue(GetBindingAction,"F3",true)=="MACRO "..name
    local list=registry()
    local entry=list and list[name]
    if not current and idx then
        -- Existing but unreadable: never create a duplicate or overwrite it.
        HB.fixedAssistPending=true
        return false
    end
    if not idx then
        -- Only recover an explicitly bound dedicated action; do not install
        -- optional macros for players who never chose this binding.
        if not bound then HB.fixedAssistPending=nil;return true end
        if entry and entry.legacyBody then
            HB.fixedAssistPending=nil
            return false
        end
        if not CreateMacro then HB.fixedAssistPending=true;return false end
        local busy=macroUpdateBusy;macroUpdateBusy=true
        local ok,id=pcall(CreateMacro,name,"INV_MISC_QUESTIONMARK",fixed,true)
        macroUpdateBusy=busy
        if not ok or not sameBody(macroBody(name),fixed) then
            HB.fixedAssistPending=true
            return false
        end
        current=macroBody(name)
    end
    local recognized=sameBody(current,fixed) or sameBody(current,"#showtooltip\n/stopmacro")
    for i=1,4 do
        if sameBody(current,"#showtooltip\n/assist party"..i) then recognized=true end
    end
    -- Blank dedicated macro is recoverable only when explicitly bound.
    if bound and (sameBody(current,"") or sameBody(current,"#showtooltip")) then recognized=true end
    if not recognized then
        HB.fixedAssistPending=nil
        return not bound -- leave any custom content untouched; report mismatch
    end
    if not sameBody(current,fixed) then
        local busy=macroUpdateBusy;macroUpdateBusy=true
        local ok=changeMacro(name,fixed)
        macroUpdateBusy=busy
        if not ok then HB.fixedAssistPending=true;return false end
    end
    if list and (bound or entry) then
        entry=entry or {}
        list[name]=entry
        entry.kind="boxassist";entry.spell=""
        entry.onBody=fixed;entry.offBody=fixed;entry.leaderBody=fixed
        entry.legacyBody=nil
    end
    HB.fixedAssistPending=nil
    return true
end
HB.EnsureFixedAssist=migrateFixedAssist
