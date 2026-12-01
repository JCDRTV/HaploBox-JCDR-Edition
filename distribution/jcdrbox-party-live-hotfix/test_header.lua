local dir=arg[1]
local function read(n)local f=assert(io.open(dir.."/"..n));local s=f:read("*a");f:close();return s end
local p,c=read("Party.lua"),read("ControlBar.lua")
local HB={}
local body=assert(p:match("(HB.CURRENCY_MIN_SPAN=129.-)\nlocal C ="))
assert(loadstring("local HB=...;local secret=function(v)return v==SECRET end\n"..body))(HB)
local names=assert(p:match("(local function displayName%(name%).-)\n%-%- %-%-%-%-%-"))
local display,measure=assert(loadstring("local secret=function()return false end\n"..names.."\nreturn displayName,headerNameWidth"))()
assert(display("Nyra JCDR TV-Realm")=="Nyra")
assert(display("Verylonggnomename Surname")=="Verylonggnomename")
assert(display("Ayla-Realm")=="Ayla")
local mockName={GetText=function()return "Verylonggnomename" end,GetUnboundedStringWidth=function()return 126.2 end}
assert(measure(mockName)==129)
local coins=HB.CurrencySpanForCopper(999999999999)
local bags=HB.PartyBagSpan(12345)
assert(coins>HB.CURRENCY_MIN_SPAN and bags>HB.PARTY_BAG_MIN)
assert(HB.CurrencySpanForCopper(0)==129 and HB.PartyBagSpan(0)==33)
assert(HB.CurrencySpanForCopper(nil)==129)
assert(HB.PartyHeaderMinWidth(129,coins,bags)>=62+129+16+8+12+coins+8+bags+2+14)
HB.currencySpanWidth,HB.partyBagWidth=coins,bags
local function widget()
    local t={}
    function t:ClearAllPoints()end
    function t:SetPoint(a,rel,b,x,y)self.point={a,b,x,y};self.rel=rel end
    function t:SetSize(w,h)self.w,self.h=w,h end
    function t:SetWidth(w)self.w=w end
    function t:SetText(v)self.text=v end
    function t:SetShown(v)self.visible=v end
    function t:SetJustifyH()end;function t:SetJustifyV()end
    function t:SetWordWrap()end;function t:SetTextColor()end
    function t:SetShadowOffset()end;function t:SetTexture()end
    return t
end
local function parent()
    return {CreateFontString=function()return widget() end,CreateTexture=function()return widget() end}
end
local W=HB.PartyHeaderMinWidth(129,coins,bags)
local row,total=parent(),parent()
local gold,bag,icon=widget(),widget(),widget()
local sg,sb,si=widget(),widget(),widget()
HB.LayoutPartyResourceColumns(row,gold,bag,icon,W,-14)
HB.LayoutPartyResourceColumns(total,sg,sb,si,W,-12)
for _,pair in ipairs({{gold,sg},{bag,sb},{icon,si}}) do
    assert(pair[1].point[3]==pair[2].point[3] and pair[1].w==pair[2].w)
end
local money=HB.CreateCurrencyCells(row,gold)
local totalMoney=HB.CreateCurrencyCells(total,sg)
HB.SetCurrencyCells(money,1234567,coins)
HB.SetCurrencyCells(totalMoney,999999999999,coins)
for _,k in ipairs({"g","s","c","gIcon","sIcon","cIcon"}) do
    assert(money[k].w==totalMoney[k].w and money[k].point[3]==totalMoney[k].point[3])
end
assert(money.s.w>=26 and money.c.w>=26 and money.g.w>=33)
HB.SetCurrencyCells(money,nil,coins)
assert(not money.g.visible)
assert(p:find('r.nameText:SetPoint("LEFT",r.blizzardRoleIcon,"RIGHT",4,0)',1,true))
assert(p:find('r.leaderCrown:SetPoint("LEFT",r.nameText,"RIGHT",3,0)',1,true))
assert(p:find('r:SetAttribute("unit", r.unit)',1,true))
assert(c:find("HB.LayoutPartyResourceColumns(header,summaryGold,summaryBags,summaryBagIcon,width,-HB.MenuStyle.HEADER_HEIGHT/2)",1,true))
assert(c:find('header.label:SetText("Team Total")',1,true))
print("Party header: full first names, measured name/crown reserve, shared bags/coins and totals, unknown data hidden PASS")
