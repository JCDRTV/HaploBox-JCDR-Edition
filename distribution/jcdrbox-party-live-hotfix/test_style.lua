local dir=arg[1]
local function read(n)local f=assert(io.open(dir.."/"..n));local s=f:read("*a");f:close();return s end
HaploBox={}
local style=assert(loadfile(dir.."/MenuStyle.lua"));style()
local S=HaploBox.MenuStyle
assert(S.HEADER_HEIGHT==30 and S.HEADER_BUTTON==24)
local function widget()
    local t={scripts={},enabled=true,created=0}
    function t:SetSize(w,h)self.w,self.h=w,h end
    function t:SetPoint(...)self.point={...}end
    function t:ClearAllPoints()self.point=nil end
    function t:SetAllPoints()end
    function t:SetText(v)self.text=v end
    function t:SetTexture(v)self.texture=v end
    function t:SetVertexColor(...)self.color={...}end
    function t:SetColorTexture(...)self.paint={...}end
    function t:SetTextColor(...)self.textColor={...}end
    function t:SetJustifyH()end;function t:SetJustifyV()end
    function t:CreateTexture()self.created=self.created+1;return widget()end
    function t:HookScript(k,f)self.scripts[k]=f end
    function t:IsEnabled()return self.enabled end
    return t
end
local parent,b,close=widget(),widget(),widget()
S.HeaderSlot(b,parent,2)
assert(b.w==24 and b.h==24 and b.point[4]==-36 and b.point[5]==-3)
local click=function()end;b.scripts.OnClick=click
S.LockButton(b,true)
assert(b._hbHeaderIcon.texture:find("lock-closed",1,true))
local n=b.created;S.LockButton(b,false)
assert(b.created==n and b._hbHeaderIcon.texture:find("lock-open",1,true) and b.scripts.OnClick==click)
b.scripts.OnEnter(b);assert(b._hbHeaderIcon.color[1]==1)
b.scripts.OnLeave(b);assert(b._hbHeaderIcon.color[1]==.396)
b.enabled=false;b.scripts.OnDisable(b);assert(b._hbHeaderIcon.color[1]==.42)
S.CloseButton(close,parent);assert(close.point[4]==-6)
S.QuickButton(b,true);assert(b._hbHeaderIcon.texture:find("quick-open",1,true))
S.QuickButton(b,false);assert(b._hbHeaderIcon.texture:find("quick-closed",1,true))
S.HeaderTitle(close,parent);assert(close.point[4]==12 and close.point[5]==-15)
local c=read("ControlBar.lua")
assert(c:find("HB.MenuStyle.HeaderSlot(gear,panel,1)",1,true))
assert(not c:find("partyLockButton",1,true))
assert(c:find("local headerW=parentW",1,true))
assert(c:find("HB.SetTeamFrameLocked(not HB.db.teamLocked)",1,true))
assert(c:find("HB.ToggleQuickSettings()",1,true))
assert(c:find("HB.MenuStyle.QuickButton(gear,HB.db.controlsOpen)",1,true))
for _,n in ipairs({"ManagementUI.lua","TeamManagement.lua","ProfessionGuide/UI.lua","ConfigUI.lua","MacroLibrary.lua","Options.lua","LootPlanner.lua","WeaponSets.lua"}) do
    local x=read(n)
    assert(x:find("HB.MenuStyle.HeaderTitle",1,true),n)
    assert(x:find("HB.MenuStyle.CloseButton",1,true),n)
end
print("Style: shared title and slots; original icon states, hover/disabled, existing click retained; main window wiring PASS")
