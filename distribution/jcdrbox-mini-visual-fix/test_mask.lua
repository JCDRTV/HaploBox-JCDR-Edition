local root=assert(arg[1])
local nodes,mini,inCombat=true,true,false
function InCombatLockdown()return inCombat end
local hooks={}
function hooksecurefunc(f,k,fn)
    local old=f[k]
    f[k]=function(self,v)old(self,v);fn(self,v)end
end
local m={mask="Original",alpha=1,calls=0}
function m:SetMaskTexture(v) self.mask=v;self.calls=self.calls+1 end
function m:GetMaskTexture()return self.mask end
Minimap=m
HaploBox={WantsGatheringMiniMap=function()return mini end,MiniAdvanced={MapAlpha=function()return nodes and 0 or 1 end}}
dofile(root.."/MiniMapMask.lua")
local M=HaploBox.MiniMapMask
assert(M.Apply(m) and m.mask:find("jcdr-transparent-minimap",1,true) and m.alpha==1)
local n=m.calls;assert(M.Apply(m) and m.calls==n)
nodes=false;assert(M.Apply(m) and m.mask=="Original")
m:SetMaskTexture("External")
nodes=true;assert(M.Apply(m));inCombat=true;assert(not M.Restore(m));inCombat=false
mini=false;assert(M.Restore(m) and m.mask=="External")
local fallback={SetMaskTexture=function(self,v)self.mask=v end}
mini=true;assert(M.Apply(fallback));assert(M.Restore(fallback) and fallback.mask=="ui-hud-minimap-frame-generic-mask")
print("Terrain-only mask, unchanged map alpha, idempotence, external mask restore, combat deferral, native fallback PASS")
