local dir=arg[1]
local f=assert(io.open(dir.."/ControlBar.lua"));local s=f:read("*a");f:close()
HaploBox={db={}}
local a=assert(s:find("local menuSections=",1,true))
local b=assert(s:find("local function screenCoords()",a,true))
local model=assert(loadstring("local HB=HaploBox\n"..s:sub(a,b-1).."\nreturn menuSections,collapsed,toggleCategory,pawnCommand"))
local sections,collapsed,toggle,pawn=model()
assert(#sections==7)
assert(sections[1][1]=="play" and sections[2][1]=="team" and sections[7][1]=="layout")
local n=0;local ids={}
for _,sec in ipairs(sections) do
 for _,row in ipairs(sec[3]) do
  n=n+1
  for _,id in ipairs(row[2]) do assert(not ids[id]);ids[id]=true end
 end
end
assert(n==20)
assert(not collapsed("play") and not collapsed("team") and collapsed("loot"))
toggle("play");assert(collapsed("play"));toggle("play");assert(not collapsed("play"))
toggle("loot");assert(not collapsed("loot"))
assert(HaploBox.db.quickMenuCollapsed.loot==false)
assert(not pawn())
local called=false
SlashCmdList={PAWN=function(msg)assert(msg=="");called=true end}
SLASH_PAWN1="/pawn"
assert(pawn()==SlashCmdList.PAWN);pawn()("");assert(called)
assert(s:find("buttons[11]:Disable()",1,true))
assert(s:find("a4.db.whisperForward=not a4.db.whisperForward",1,true))
assert(s:find("quickScroll:SetScrollChild(quickBody)",1,true))
print("Quick menu: exact seven categories / 20 rows, saved collapse toggles, Pawn slash registration, locked Auto Sell, existing whisper opt-in PASS")
