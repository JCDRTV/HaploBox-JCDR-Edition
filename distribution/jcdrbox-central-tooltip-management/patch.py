def patch_pawn(s):
    s=replace(s,'local function begin(id,anchor,source,link)\n    if not eligible() then return end',
'''local function begin(id,anchor,source,link)
    if HB.TooltipManagement and not HB.TooltipManagement.Enabled("pawn") then return end
    if not eligible() then return end''')
    s=replace(s,'local function hookGameTooltip()\n    if gameHooked or not GameTooltip then return end',
'''HB.PartyPawnTooltip={
    OnItem=function(tip,data)
        if data then fromTooltip(tip,data.hyperlink,data.id) else fromTooltip(tip) end
    end,
    OnClear=function(tip,kind)
        if session and session.anchor==tip then
            hideIcons(tip)
            if not session.drawing then stop() end
        end
        if kind~="hide" then attachments[tip]=nil end
    end
}
local function hookGameTooltip()
    if gameHooked or not GameTooltip then return end
    if HB.TooltipManagement then
        HB.TooltipManagement.Install()
        gameHooked=true
        return
    end''')
    # Preserve the evaluator, targeted transport, ownership and Need winner exactly.
    return s

def patch_prof(s):
    s=replace(s,'local PG=assert(HaploBoxProfessionGuide)','local PG=assert(HaploBoxProfessionGuide)\nlocal function manager() return HaploBox and HaploBox.TooltipManagement end')
    s=replace(s,'    if not tip or not tip:IsShown() or not rows or #rows==0 or not T.ModifierDown() then',
    '    if (manager() and not manager().Enabled("details")) or not tip or not tip:IsShown() or not rows or #rows==0 or not T.ModifierDown() then')
    s=replace(s,'    local name,link=call(tooltip.GetItem,tooltip)\n    if type(link)=="string" then',
'''    local name,link=call(tooltip.GetItem,tooltip)
    if type(data)=="table" then
        if type(data.hyperlink)=="string" then
            link=data.hyperlink
            name=nil
        elseif type(data.id)=="number" and type(link)=="string" and tonumber(link:match("item:(%d+)"))~=data.id then
            name,link=nil,nil
        end
    end
    if type(link)=="string" then''')
    s=replace(s,'    if not containsKeep(tooltip) then','    if (not manager() or manager().Enabled("keep")) and not containsKeep(tooltip) then')
    s=replace(s,'local installed=false\nfunction T.Install()','T.ClearTooltip=clear\nlocal installed=false\nfunction T.Install()')
    s=replace(s,'    tip=GameTooltip\n    local legacy=false','''    tip=GameTooltip
    if manager() then
        manager().Install()
        installed=true
        return
    end
    local legacy=false''')
    s=replace(s,' (ALT is used by Party Pawn)','')
    return s

def patch_stock(s):
    s=replace(s,'local installed=false\nfunction S.InstallTooltip()',
    'function S.ClearTooltip(tip) attached[tip]=nil end\nlocal installed=false\nfunction S.InstallTooltip()')
    s=replace(s,'    local tip=GameTooltip\n    if type(tip.HookScript)=="function" then',
'''    local tip=GameTooltip
    if HaploBox and HaploBox.TooltipManagement then
        HaploBox.TooltipManagement.Install()
        installed=true
        return
    end
    if type(tip.HookScript)=="function" then''')
    return s
