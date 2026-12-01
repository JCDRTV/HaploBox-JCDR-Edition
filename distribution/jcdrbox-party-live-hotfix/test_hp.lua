local dir=arg[1]
local f=assert(io.open(dir.."/Party.lua"));local p=f:read("*a");f:close()
local code=assert(p:match("(local function readableHP.-)\nlocal function updateHealth"))
local HB={}
assert(loadstring("local HB=...;local secret=function(v)return v==1234 or v==2345 end\n"..code))(HB)
local label={}
function label:SetText(s) self.text=s end
function label:SetFormattedText(fmt,...) self.text=string.format(fmt,...) end
HB.SetPartyHealthText(label,800,1000);assert(label.text=="HP 800 / 1.000")
HB.SetPartyHealthText(label,1234,2345);assert(label.text=="HP 1234 / 2345")
function label:SetFormattedText(fmt,h,m) if m then error("native two-value unavailable") end self.text=string.format(fmt,h) end
HB.SetPartyHealthText(label,1234,2345);assert(label.text=="HP 1234")
function label:SetFormattedText() error("native formatter unavailable") end
HB.SetPartyHealthText(label,1234,2345);assert(label.text==1234)
function label:SetText(x) if type(x)=="number" then error("native value unavailable") end self.text=x end
HB.SetPartyHealthText(label,1234,2345);assert(label.text=="HP")
print("HP: readable numeric, native two-value, single-value and safe fallback PASS (real secret API remains live test)")
