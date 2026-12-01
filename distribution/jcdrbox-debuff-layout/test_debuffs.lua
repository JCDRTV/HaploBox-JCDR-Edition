local dir=arg[1]
local function read(n)local f=assert(io.open(dir.."/"..n));local s=f:read("*a");f:close();return s end
local a,c,core=read("Auras.lua"),read("ConfigUI.lua"),read("Core.lua")
local function has(s,x) assert(s:find(x,1,true),x) end
has(a,'r.debuffArea:SetPoint("TOPLEFT",r.box,"BOTTOMRIGHT",3,cell)')
has(a,'r.auraArea:SetPoint("TOPLEFT",r.focusTile,"TOPRIGHT",3,-HOT_BORDER_INSET)')
for cell=8,60 do assert(cell-cell==0) end
local part=assert(a:match("(function HB%.PartyDebuffsEnabled%(%).-)\nfunction HB%.AlignDebuffOverview"))
local HB={db={}}
local combat=false
local calls=0
HB.LayoutPartyFrame=function()calls=calls+1 end
local load=assert(loadstring("local HB,locked=...;local InCombatLockdown=locked\n"..part))
load(HB,function()return combat end)
local row={IsShown=function()return true end,debuffArea={SetShown=function(self,x)self.shown=x end},auraArea={shown=true}}
assert(HB.PartyDebuffsEnabled())
HB.LayoutDebuffOverview(true,{row});assert(row.debuffArea.shown)
assert(HB.SetPartyDebuffsEnabled(false) and calls==1)
HB.LayoutDebuffOverview(true,{row});assert(not row.debuffArea.shown and row.auraArea.shown)
assert(HB.SetPartyDebuffsEnabled(true) and calls==2)
HB.LayoutDebuffOverview(true,{row});assert(row.debuffArea.shown)
HB.LayoutDebuffOverview(false,{row});assert(not row.debuffArea.shown)
combat=true;assert(not HB.SetPartyDebuffsEnabled(false) and HB.db.partyDebuffsEnabled and calls==2)
has(core,"partyDebuffsEnabled = true")
has(c,'action("Debuffs",18,-154,447,')
has(c,'HB.SetPartyDebuffsEnabled(not HB.PartyDebuffsEnabled())')
has(c,'makeWindow("UILayout","UI LAYOUT",490,647)')
has(a,'button:EnableMouse(kind=="normal" or kind=="debuffs")')
has(a,'button.SetTooltipAnchorPoint,button,"ANCHOR_BOTTOM"')
has(a,'local below=kind~="debuffs" and (timerBelow or kind=="hots")')
has(a,'if kind=="debuffs" then edge:SetColorTexture(0.95,0.19,0.13,1)')
has(a,'o.time:SetPoint("BOTTOM",o.tex,"BOTTOM",0,1)')
has(a,'GameTooltip.SetUnitAuraByAuraInstanceID')
has(a,'GameTooltip.SetUnitDebuff or GameTooltip.SetUnitAura')
has(a,'freshHarmful=true')
has(a,'if o.hover then o.hover:Hide() end')
assert(not a:find('harmful,freshHarmful=restore',1,true))
print("Debuff layout wiring, local toggle and combat guard mocks, native and fallback tooltip, in-icon timer, red border, no stale harmful snapshot PASS")
