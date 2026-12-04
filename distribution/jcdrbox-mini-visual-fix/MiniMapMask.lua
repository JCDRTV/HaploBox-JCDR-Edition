-- JB26.3.60: hide only minimap terrain with a transparent mask.
local HB=HaploBox
local M={}
HB.MiniMapMask=M
local transparent="Interface\\AddOns\\HaploBox\\Media\\jcdr-transparent-minimap.tga"
local states=setmetatable({},{__mode="k"})
local function combat() return InCombatLockdown and InCombatLockdown() end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end
local function fallback()
    local shape=call(GetMinimapShape)
    if shape=="SQUARE" then return "Interface\\ChatFrame\\ChatFrameBackground" end
    return "ui-hud-minimap-frame-generic-mask"
end
local function asset(v)
    return (type(v)=="string" and v~="") or (type(v)=="number" and v>0)
end
local function wanted()
    return HB.WantsGatheringMiniMap and HB.WantsGatheringMiniMap() and HB.MiniAdvanced and HB.MiniAdvanced.MapAlpha()==0
end
local function write(m,s,value)
    s.writing=true;s.target=value
    local ok=pcall(m.SetMaskTexture,m,value)
    s.writing=false;s.target=nil
    return ok and not s.contested
end
local function setup(m)
    if states[m] then return states[m] end
    if type(m.SetMaskTexture)~="function" then return nil end
    local original=call(m.GetMaskTexture,m)
    local s={original=asset(original) and original or nil}
    states[m]=s
    if hooksecurefunc then
        pcall(hooksecurefunc,m,"SetMaskTexture",function(_,v)
            if not asset(v) or v==transparent then return end
            if s.writing then
                if s.target==transparent then s.contested=true;s.original=v;s.applied=false end
                return
            end
            s.original=v
            if not s.applied then return end
            s.applied=false
            -- A native configuration update may reset the mask. Reapply once
            -- after it finishes; never fight another addon's recursive hook.
            if wanted() and not s.contested and not s.queued and C_Timer and C_Timer.After then
                s.queued=true
                C_Timer.After(0,function()
                    s.queued=false
                    if wanted() and not combat() then M.Apply(m) end
                end)
            end
        end)
    end
    return s
end
function M.Restore(m)
    local s=m and states[m]
    if not s or not s.applied then return true end
    if combat() then return false end
    s.applied=false
    local ok=write(m,s,s.original or fallback())
    if not ok and not s.contested then s.applied=true end
    return ok
end
function M.Apply(m)
    if not m or combat() then return false end
    if not wanted() then return M.Restore(m) end
    local s=setup(m)
    if not s or s.contested then return false end
    if s.applied then return true end
    local original=call(m.GetMaskTexture,m)
    if asset(original) and original~=transparent then s.original=original end
    s.original=s.original or fallback()
    s.applied=write(m,s,transparent)
    return s.applied
end
-- Observe the native mask from addon load onward where available.
if Minimap then setup(Minimap) end
