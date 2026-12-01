local dir=arg[1]
local f=assert(io.open(dir.."/ControlBar.lua"));local c=f:read("*a");f:close()
local start=assert(c:find("local menuSections=",1,true))
local finish=assert(c:find("local function collapsed(key)",start,true))
local sections,geometry=assert(loadstring(c:sub(start,finish-1).."\nreturn menuSections,actionGeometry"))()
local count=0
for _,section in ipairs(sections) do
 for _,def in ipairs(section[3]) do
   local stack=def[3]==true
   if stack then
      count=count+1
      assert((def[1]=="Follow Mode" and def[2][1]==1 and def[2][2]==2) or
        (def[1]=="Party" and def[2][1]==7 and def[2][2]==8))
      local w,x,y,h=geometry(def,144,1)
      assert(w==144 and x==0 and y==0 and h==46)
      w,x,y,h=geometry(def,144,2)
      assert(w==144 and x==0 and y==24 and h==46 and 1+y+20<=h)
   else
      assert(#def[2]==1)
      local w,x,y,h=geometry(def,144,1)
      assert(w==144 and x==0 and y==0 and h==22)
   end
 end
end
assert(count==2)
for _,s in ipairs({
 'row.bg:SetSize(bodyW-6,rowHeight)','b:SetPoint("TOPLEFT",quickBody,"TOPLEFT",x,-y-1-dy)','y=y+rowHeight+2',
 'mkButton(1,"DIRECT",function() HB.SetFollowMode("direct") end)',
 'mkButton(2,"DUNGEON",function() HB.SetFollowMode("dungeon") end)',
 'mkButton(7,"INVITE PARTY",function() HB.InviteTeam() end)',
 'mkButton(8,"LEAVE PARTY",function() HB.LeaveTeam() end)',
 'buttons[8]:SetEnabled(not not inGroup)',
 'stateButton(1,"DIRECT",mode=="direct" and GOLD or OFF)',
 'stateButton(2,"DUNGEON",mode=="dungeon" and GOLD or OFF)',
 'stateButton(7,"INVITE",BLUE)','stateButton(8,"LEAVE",BLUE)'
}) do assert(c:find(s,1,true),s) end
print("QM stack geometry: two full width pairs, 24-unit vertical pitch, no overlap, single rows unchanged, original handlers and status colors PASS")
