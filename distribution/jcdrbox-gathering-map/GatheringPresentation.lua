-- JB26.3.54: local gathering presentation, using native map scale and tracking.
local HB=HaploBox
local G={}
HB.GatheringPresentation=G
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...)
    if not ok or (issecretvalue and issecretvalue(a)) then return nil end
    return a,b,c,d,e
end
local function number(v) return type(v)=="number" and (not issecretvalue or not issecretvalue(v)) and v==v and v~=math.huge and v~=-math.huge end
local function stringValue(v) return type(v)=="string" and (not issecretvalue or not issecretvalue(v)) and v~="" end
local function locked() return InCombatLockdown and InCombatLockdown() end
local function own()
    local g=call(UnitGUID,"player")
    if stringValue(g) then return g end
end
function G.Get()
    local db=HB.db and HB.db.gatheringPresentation
    local guid=own()
    local p=type(db)=="table" and guid and db[guid]
    local scale=type(p)=="table" and p.scale
    if not number(scale) then scale=0 end
    if scale~=0 then scale=math.max(100,math.min(300,math.floor(scale/25+.5)*25)) end
    return {scale=scale,icons=not(type(p)=="table" and p.icons==false)}
end
function G.MapScale(size)
    local s=G.Get().scale
    -- Fixed 140-unit native map geometry (as used in minimap scaling addons).
    -- SetScale, rather than stretching only SetSize, magnifies native blips.
    if s==0 then return math.max(1,math.min(3,size/140)) end
    return s/100
end
function G.Set(key,value)
    if locked() or not HB.db then return false end
    local guid=own()
    if not guid then return false end
    if key=="scale" then
        if not number(value) or value<0 then return false end
        if value~=0 then value=math.max(100,math.min(300,math.floor(value/25+.5)*25)) end
    elseif key=="icons" then
        if type(value)~="boolean" then return false end
    else return false end
    if type(HB.db.gatheringPresentation)~="table" then HB.db.gatheringPresentation={} end
    local db=HB.db.gatheringPresentation
    if type(db[guid])~="table" then db[guid]={} end
    db[guid][key]=value
    if HB.WantsGatheringMiniMap and HB.WantsGatheringMiniMap() and HB.ApplyGatheringMiniMap then HB.ApplyGatheringMiniMap() end
    return true
end
local function localizedSpell(id)
    local name=call(C_Spell and C_Spell.GetSpellName,id)
    if not stringValue(name) then name=call(GetSpellInfo,id) end
    return stringValue(name) and name or nil
end
local function matching(name,id,target,localized,english)
    if number(id) and id==target then return true end
    if not stringValue(name) then return false end
    return name==localized or name:lower()==english
end
function G.ReadTracking()
    local found={MIN=false,HERB=false}
    local mini=C_Minimap
    local count=call(mini and mini.GetNumTrackingTypes)
    local get=mini and mini.GetTrackingInfo
    if not number(count) or type(get)~="function" then
        count=call(GetNumTrackingTypes)
        get=GetTrackingInfo
    end
    if not number(count) or type(get)~="function" then return found,false end
    local mineral,herb=localizedSpell(2580),localizedSpell(2383)
    for i=1,math.min(200,math.max(0,math.floor(count))) do
        local first,_,active,_,spell=call(get,i)
        local name=first
        if type(first)=="table" then
            name,active,spell=first.name,first.active,first.spellID
        end
        if not (issecretvalue and issecretvalue(active)) and (active==true or active==1) then
            if matching(name,spell,2580,mineral,"find minerals") then found.MIN=true end
            if matching(name,spell,2383,herb,"find herbs") then found.HERB=true end
        end
    end
    return found,true
end
local skinning,skillDirty,skillOwner=false,true,nil
function G.ReadSkinning()
    local pg=HaploBoxProfessionGuide
    local data=call(pg and pg.ReadMySkills)
    local skin=type(data)=="table" and data.SKIN
    return type(skin)=="table" and ((number(skin.skill) and skin.skill>0) or (number(skin.cap) and skin.cap>0)) and true or false
end
function G.InvalidateSkills() skillDirty=true end
local overlay,icons
local defs={
    {code="MIN",texture="Interface\\Icons\\Trade_Mining"},
    {code="HERB",texture="Interface\\Icons\\Trade_Herbalism"},
    {code="SKIN",texture="Interface\\Icons\\INV_Weapon_ShortBlade_01"},
}
local function makeOverlay()
    if overlay then return overlay end
    overlay=CreateFrame("Frame",nil,UIParent)
    overlay:SetFrameStrata("MEDIUM")
    overlay:SetFrameLevel(45)
    overlay:EnableMouse(false)
    overlay:SetSize(92,30)
    icons={}
    for i,def in ipairs(defs) do
        local frame=CreateFrame("Frame",nil,overlay)
        frame:SetSize(26,26)
        frame:EnableMouse(false)
        local bg=frame:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.04,.04,.05,.92)
        local art=frame:CreateTexture(nil,"ARTWORK")
        art:SetPoint("TOPLEFT",frame,"TOPLEFT",1,-1)
        art:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-1,1)
        art:SetTexture(def.texture)
        art:SetTexCoord(.07,.93,.07,.93)
        frame:Hide()
        icons[i]=frame
    end
    overlay:Hide()
    return overlay
end
function G.HideIndicators()
    if overlay then overlay:Hide() end
end
function G.RefreshIndicators(map)
    if locked() then return end
    if not map or not G.Get().icons or not (HB.WantsGatheringMiniMap and HB.WantsGatheringMiniMap()) then
        G.HideIndicators();return
    end
    local guid=own()
    if guid~=skillOwner then skillOwner=guid;skillDirty=true;skinning=false end
    if skillDirty then skinning=G.ReadSkinning();skillDirty=false end
    local active=G.ReadTracking()
    active.SKIN=skinning
    local o=makeOverlay()
    o:ClearAllPoints()
    o:SetPoint("TOPLEFT",map,"TOPLEFT",3,-3)
    local slot=0
    for i,def in ipairs(defs) do
        local icon=icons[i]
        if active[def.code] then
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT",o,"TOPLEFT",slot*29,0)
            icon:Show()
            slot=slot+1
        else icon:Hide() end
    end
    o:SetShown(slot>0)
end
local ev=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","MINIMAP_UPDATE_TRACKING",
    "SKILL_LINES_CHANGED","CHAT_MSG_SKILL","SPELLS_CHANGED","TRADE_SKILL_UPDATE",
    "NEW_RECIPE_LEARNED","PLAYER_REGEN_ENABLED"}) do pcall(ev.RegisterEvent,ev,e) end
ev:SetScript("OnEvent",function(_,event)
    if event~="MINIMAP_UPDATE_TRACKING" and event~="PLAYER_REGEN_ENABLED" then G.InvalidateSkills() end
    if locked() then return end
    if HB.WantsGatheringMiniMap and HB.WantsGatheringMiniMap() then
        -- Mini UI owns actual map placement. Only refresh indicators here.
        G.RefreshIndicators(_G.Minimap)
    else G.HideIndicators() end
end)
