local dir=arg[1]
HaploBox={db={},MenuStyle={}}
local function frame(name,w,h,x,y)
    local f={name=name,w=w,h=h,x=x or 0,y=y or 0,scale=1,shown=true,hooks={}}
    function f:GetName() return self.name end
    function f:GetWidth() return self.w end;function f:GetHeight() return self.h end
    function f:GetScale() return self.scale end;function f:SetScale(s) self.scale=s end
    function f:GetEffectiveScale() return self.scale end
    function f:IsShown() return self.shown end
    function f:GetLeft() return self.x/self.scale end;function f:GetRight() return self.x/self.scale+self.w end
    function f:GetTop() return (900-self.y)/self.scale end;function f:GetBottom() return (900-self.y)/self.scale-self.h end
    function f:ClearAllPoints() end
    function f:SetPoint(_,_,_,x,y) self.x=x*self.scale;self.y=-y*self.scale end
    function f:HookScript(k,fn) self.hooks[k]=fn end
    function f:RegisterEvent() end;function f:SetScript() end
    function f:Hide() self.shown=false;if self.hooks.OnHide then self.hooks.OnHide() end end
    return f
end
UIParent=frame("screen",1800,900)
CreateFrame=function() return frame("event",1,1) end
assert(loadfile(dir.."/WindowManager.lua"))()
local W=HaploBox.WindowManager
local party=frame("party",300,300,30,0)
local q=frame("quick",390,500)
local a=frame("one",400,300)
local b=frame("two",400,300)
W.Anchor(party,party)
W.Register(q,"QuickMenu",true);W.Reflow()
assert(q.x==337 and q.y==0 and party.x==30)
W.Register(a,"A");W.Open(a);assert(a.x==734 and a.y==0)
W.Register(b,"B");W.Open(b);assert(b.x==1141 and b.y==0 and a:IsShown())
a.x=760;W.Save(a,true);assert(HaploBox.db.submenuPositions.A[1]==760/1800)
q.x=350;W.Save(q,true);W.Reflow();assert(a.x==760)
W.ToggleDock(a);assert(a.x==747)
q.x=360;W.Save(q,true);assert(a.x==757 and b.x==1141)
W.ToggleDock(b);assert(b.x==1164)
a.w=420;W.Reflow();assert(b.x==1184)
W.ToggleDock(a);assert(not W.IsDocked("A"))
a:Hide();a.shown=true;W.Open(a);assert(a.x==757)
local prev=q.x;InCombatLockdown=function() return true end
W.ToggleDock(q);assert(not W.IsDocked("QuickMenu") and q.x==prev)
local x,y=W.Geometry(960,360,400,300,{l=300,r=690,t=360,b=60})
assert(x>=4 and x+400<=956 and y>=0 and y+300<=360)
print("Window manager: default chain, independent movement, optional docking, saved position, resize reflow, narrow screen, combat PASS")
