local dir=arg[1]
local function read(n)local f=assert(io.open(dir.."/"..n));local s=f:read("*a");f:close();return s end
HaploBox={}
assert(loadfile(dir.."/MenuStyle.lua"))()
local S=HaploBox.MenuStyle
assert(S.OUTER_WIDTH==2 and S.OUTER_EDGE[1]==.396 and S.OUTER_EDGE[2]==.851 and S.OUTER_EDGE[3]==1)
local function mock()
  local f={textures={}}
  function f:CreateTexture(_,layer)
    local t={layer=layer,points={}}
    function t:SetPoint(...) self.points[#self.points+1]={...} end
    function t:SetHeight(v) self.height=v end
    function t:SetWidth(v) self.width=v end
    function t:SetAllPoints() end
    function t:SetColorTexture(...) self.color={...} end
    self.textures[#self.textures+1]=t
    return t
  end
  return f
end
local f=mock()
S.OuterBorder(f)
assert(#f.textures==4)
for side,e in pairs(f._hbOuterBorder) do
  assert(e.layer=="OVERLAY" and #e.points==2)
  assert((side=="TOP" or side=="BOTTOM") and e.height==2 or e.width==2)
  for i=1,4 do assert(e.color[i]==S.OUTER_EDGE[i]) end
end
S.OuterBorder(f);assert(#f.textures==4)
local w=mock()
S.Window(w,30);assert(#w.textures==6 and w._hbOuterBorder.TOP.height==2)
S.Window(w,30);assert(#w.textures==6)
local p,c=read("Party.lua"),read("ControlBar.lua")
assert(p:find("HB.MenuStyle.OuterBorder(r.combinedBorder)",1,true))
assert(c:find("HB.MenuStyle.OuterBorder(header)",1,true))
assert(c:find("HB.MenuStyle.Window(flyout,26)",1,true))
assert(p:find('r.focusDivider=solid(r.focusTile,"OVERLAY",HB.MenuStyle.OUTER_EDGE)',1,true))
assert(p:find('r.focusDivider:SetHeight(HB.MenuStyle.OUTER_WIDTH)',1,true))
assert(p:find('local iceFocus = HB.MenuStyle.OUTER_EDGE',1,true))
assert(p:find('local ice = HB.MenuStyle.OUTER_EDGE',1,true))
assert(p:find('solid(r.focusTile, "OVERLAY", iceFocus)',1,true))
assert(p:find('solid(box, "OVERLAY", ice)',1,true))
assert(not p:find('{0.71,0.56,0.27,0.98}',1,true))
local focus=assert(p:match('r%.focusTile%.edges = %{%}(.-)r%.health = bar'))
local follow=assert(p:match('box%.edge = %{%}(.-)%-%- Icon ONLY:'))
for _,block in ipairs({focus,follow}) do
  local _,h=block:gsub('SetHeight%(HB%.MenuStyle%.OUTER_WIDTH%)','')
  local _,w=block:gsub('SetWidth%(HB%.MenuStyle%.OUTER_WIDTH%)','')
  assert(h==2 and w==2)
end
print("Follow and combat tile edges + divider use shared Ice Blue 2px PASS")
print("Ice border: 2-unit shared four-edge perimeter, idempotent textures, original window backgrounds, party header/row and Quick Menu wiring PASS")
