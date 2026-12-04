local dir=...
local function frame(w,h)
 local f={w=w or 400,h=h or 200,s=1,shown=true,points={},scripts={},movable=false}
 local methods={}
 function methods:GetWidth()return self.w end
 function methods:GetHeight()return self.h end
 function methods:SetWidth(v)self.w=v end
 function methods:SetSize(w,h)self.w=w;self.h=h end
 function methods:GetScale()return self.s end
 function methods:GetEffectiveScale()return self.s end
 function methods:SetScale(v)self.s=v end
 function methods:SetPoint(...)self.points[#self.points+1]={...} end
 function methods:ClearAllPoints()self.points={} end
 function methods:GetPoint(i)return unpack(self.points[i])end
 function methods:GetNumPoints()return #self.points end
 function methods:GetLeft()return 100 end
 function methods:GetTop()return 600 end
 function methods:IsShown()return self.shown end
 function methods:SetShown(v)self.shown=v end
 function methods:Show()self.shown=true end
 function methods:Hide()self.shown=false end
 function methods:IsMovable()return self.movable end
 function methods:SetMovable(v)self.movable=v end
 function methods:GetFrameLevel()return 1 end
 function methods:CreateTexture()return frame()end
 function methods:CreateFontString()return frame()end
 function methods:GetThumbTexture()return frame()end
 function methods:SetScript(k,v)self.scripts[k]=v end
 function methods:HookScript(k,v)self.scripts[k]=v end
 function methods:SetValue(v)self.value=v end
 function methods:SetText(v)self.text=v end
 function methods:SetAtlas(v)self.atlas=v end
 function methods:GetAtlas()return self.atlas end
 function methods:GetAlpha()return 1 end
 function methods:SetColorTexture(...)self.color={...};self.atlas=nil end
 function methods:StartMoving()self.moving=true end
 function methods:StopMovingOrSizing()self.moving=false end
 return setmetatable(f,{__index=function(_,k)return methods[k] or function()end end})
end
UIParent=frame(1920,1080)
local combat=false
function InCombatLockdown()return combat end
local guid="A";function UnitGUID()return guid end
local cvar="0";C_CVar={GetCVar=function()return cvar end,SetCVar=function(_,v)cvar=v end}
C_DamageMeter={IsDamageMeterAvailable=function()return true end}
Enum={DamageMeterStyle={Thin=3}}
HaploBox={db={},MenuStyle={colors={header={.1,.2,.3,1},bg={.02,.04,.08,1},edge={.2,.3,.4,1}}}}
for _,k in ipairs({"Window","OuterBorder","HeaderTitle","HeaderSlot","LockButton","CloseButton","Button","Tooltip"})do HaploBox.MenuStyle[k]=function()end end
function CreateFrame(_,name,parent)local f=frame();if name then _G[name]=f end;return f end
DamageMeter=frame(400,200)
DamageMeter:SetPoint("CENTER",UIParent,"CENTER",5,8)
local s=frame()
local header,bg=frame(),frame();header.atlas="header";bg.atlas="bg"
function s:GetHeader()return header end
function s:GetBackground()return bg end
local class=false;local style=1
function s:ShouldUseClassColor()return class end
function s:SetUseClassColor(v)class=v end
function s:GetStyle()return style end
function s:SetStyle(v)style=v end
function DamageMeter:GetPrimarySessionWindow()return s end
function DamageMeter:IsProtected()return false end
function DamageMeter:IsEditing()return false end
HaploBoxPartyFrame=frame(320,180);HaploBoxPartyFrame.s=.9
dofile(dir.."/NativeDamageMeter.lua")
local M=HaploBox.NativeDamageMeter
assert(not M.Get().enabled and M.Available())
assert(M.Set("enabled",true))
assert(cvar=="1" and M.KeepNative() and class and style==3)
assert(header.color[1]==.1 and bg.color[1]==.02)
assert(DamageMeter.points[1][2]==HaploBoxPartyFrame and math.abs(DamageMeter.w-288)<.01)
local bar=HaploBoxNativeDamageMeterControls
assert(bar.shown and not bar.slider.shown)
bar.lock.scripts.OnClick()
assert(M.Get().unlocked and bar.slider.shown)
bar.slider.scripts.OnValueChanged(nil,1.2)
assert(M.Get().scale==1.2 and DamageMeter.s==1.2)
assert(M.Set("snap",false))
assert(DamageMeter.points[1][2]==UIParent)
combat=true;assert(not M.Set("enabled",false));combat=false
assert(M.Set("skin",false) and header.atlas=="header" and bg.atlas=="bg" and not class and style==1)
assert(M.Set("skin",true))
HaploBoxPartyFrame:Hide();assert(M.Set("snap",true));assert(DamageMeter.points[1][2]==UIParent)
assert(M.Set("enabled",false) and cvar=="0")
assert(DamageMeter.s==1 and DamageMeter.w==400 and DamageMeter.points[1][1]=="CENTER" and not bar.shown)
guid="B";assert(not M.Get().enabled and M.Get().scale==1)
print("Native meter opt-in, party snapping, scale, lock, detachment, skin restoration, combat guard, local character settings PASS")
