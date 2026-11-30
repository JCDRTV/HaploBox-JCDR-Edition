def patch_hover(s):
    def r(a,b):
        nonlocal s
        s=replace(s,a,b)
    def b(a,z,new):
        nonlocal s
        s=block(s,a,z,new)
    r('local PREFIX="HBHV15"','local PREFIX="JBPWN38"\nlocal Cache=assert(HB.PartyPawnCache)')
    r('local INLINE_TITLE="HAPLO LOOT  |  PARTY PAWN"','local INLINE_TITLE="Party Pawn"')
    r('local function alt() return type(IsAltKeyDown)=="function" and IsAltKeyDown() end', '''local function activeRows()
    local pg=HaploBoxProfessionGuide
    if not pg or not pg.GetActiveTeam then return {} end
    local team,rows=pg.GetActiveTeam()
    return team and rows or {}
end
local function activeName(g)
    if type(g)~="string" then return nil end
    for _,row in ipairs(activeRows()) do
        if row.guid==g then return who(row.name) end
    end
end
local function eligible()
    local g=type(UnitGUID)=="function" and UnitGUID("player")
    if not (TEAM[me()] and activeName(g)==me()) then return false end
    local seen={}
    for _,row in ipairs(activeRows()) do
        local name=who(row.name)
        if not name or seen[name] then return false end
        seen[name]=true
    end
    return true
end
local function trustedSender(sender)
    local tm=HB.TeamManagement
    local r=tm and tm.ResolvePartyMember and tm.ResolvePartyMember(sender)
    if type(r)~="table" or not r.guid then return nil end
    local name=activeName(r.guid)
    if not name or name~=who(sender) then return nil end
    for i=1,4 do
        if UnitGUID("party"..i)==r.guid then return name end
    end
end
local function connectedNames()
    local names={}
    for i=1,4 do
        local u="party"..i
        local n=activeName(UnitGUID(u))
        if n and (not UnitIsConnected or UnitIsConnected(u)) then names[n]=true end
    end
    return names
end
local function equipment(id)
    local f=C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
    if type(f)~="function" then return false end
    local ok,_,_,_,loc=pcall(f,id)
    if not ok or type(loc)~="string" then return false end
    return loc:match("^INVTYPE_") and loc~="INVTYPE_NON_EQUIP_IGNORE" and loc~="INVTYPE_BAG"
        and loc~="INVTYPE_QUIVER" and loc~="INVTYPE_TABARD" and loc~="INVTYPE_BODY"
end''')
    r('    if type(LE_PARTY_CATEGORY_INSTANCE)=="number" and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end\n    if IsInRaid and IsInRaid() then return "RAID" end',
'''    if IsInRaid and IsInRaid() then return nil end
    if type(LE_PARTY_CATEGORY_INSTANCE)=="number" and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end''')
    r('value=GREEN.."+"..tostring(round(pct)).."%"..RESET','value=GREEN..string.format("+%.1f%%",pct)..RESET')
    r('    elseif code=="NOUP" then value=GREY.."NO UPGRADE"..RESET','''    elseif code=="DOWN" and type(pct)=="number" and pct<0 and pct>=-100 then
        value=RED..string.format("%.1f%%",pct)..RESET
    elseif code=="EQUAL" then value=GREY.."0.0%"..RESET
    elseif code=="NOUP" then value=GREY.."NO UPGRADE"..RESET''')
    r('        elseif code~="NOUP" and code~="UNUSABLE" and code~="FUTURE"','        elseif code~="NOUP" and code~="DOWN" and code~="EQUAL" and code~="UNUSABLE" and code~="FUTURE"')
    r('value=GREY.."WAITING"..RESET','value=GREY.."-"..RESET')
    r('footer="5/5 READY  |  ALT + hover"','footer="5/5 READY"')
    r('            footer="SOLO - other Druids unavailable"','            footer="SOLO - other team members unavailable"')
    r('            footer=tostring(done).."/5 REPLIED  |  awaiting replies"','            footer=tostring(done).."/5 REPLIED"')
    # Preserve the existing native Pawn art, ownership suffixes and Need recipient.
    # No extra tooltip frame. Do not refresh geometry on every response.
    b('local function stop()','-- Baganator uses pooled', '''local scopeOf
local servedSinceChange=false
local attachments=setmetatable({}, {__mode="k"})
local function stop()
    if session then
        hideIcons(session.anchor)
        attachments[session.anchor]=session
    end
    session=nil
    if not Cache.scope then Cache.Clear() end
end
local function put(s,name,code,pct,req,lvl,why,owned)
    local entry={code=code,pct=pct,req=req,lvl=lvl,why=why,owned=owned}
    s.results[name]=entry
    Cache.Put(s.itemString,name,entry)
end
local function requestMissing(s)
    if not s or not eligible() then return end
    local myself=me()
    if not s.results[myself] then
        put(s,myself,eval(s.id,s.itemString))
    end
    local names=connectedNames()
    local targets={}
    for _,name in ipairs(ALL) do
        if name~=myself and names[name] and not Cache.Known(s.results[name]) then
            targets[#targets+1]=name
        end
    end
    serial=serial+1;s.seq=serial;s.requested={}
    for _,name in ipairs(targets) do s.requested[name]=true end
    s.grouped=channel()~=nil
    if s.grouped and #targets>0 then
        s.sent=send("Q|"..serial.."|"..s.id.."|"..s.itemString.."|"..table.concat(targets,","))
    else s.sent=s.grouped end
end
local function reset()
    if session then
        session.results={}
        if stillAttached(session) and session.anchor:IsShown() then redraw() end
    end
    stop()
    Cache.Clear()
end
local function invalidate(name)
    if not name then return end
    Cache.Invalidate(name)
    local s=session
    if s then
        s.results[name]=nil
        if s.anchor and s.anchor:IsShown() and eligible() and not s.drawing then
            requestMissing(s);redraw()
        else stop() end
    end
end
local function invalidateLocal()
    -- A single notification invalidates all previously served scores on peers.
    -- No message for idle clients that have not provided a cached evaluation.
    pending={}
    if servedSinceChange and eligible() and channel() then
        if send("I|") then servedSinceChange=false end
    else servedSinceChange=false end
    invalidate(me())
end
HB.PartyPawnInvalidate=invalidateLocal
HB.PartyPawnReset=reset
local function begin(id,anchor,source,link)
    if not eligible() then return end
    id=tonumber(id)
    if not id or id<1 or id>3000000 or not equipment(id) then return end
    if not anchor or not anchor.IsShown or not anchor:IsShown() then return end
    local itemString=exactItemString(link,id)
    if session and session.id==id and session.itemString==itemString then
        if session.anchor~=anchor then
            stop()
        else
            session.source=source
            redraw();return
        end
    end
    if session then stop() end
    local scope=scopeOf and itemString~="item:"..id and scopeOf(anchor,id) or nil
    Cache.Begin(scope)
    local old=attachments[anchor]
    local s={id=id,itemString=itemString,source=source,anchor=anchor,results=Cache.Get(itemString)}
    if old and stillAttached(old) then
        s.added=old.added;s.rows=old.rows;s.headerFont=old.headerFont
        s.footerFont=old.footerFont;s.endLine=old.endLine;s.initialShowDone=true
    end
    session=s
    attachments[anchor]=s
    requestMissing(s)
    redraw()
end
''')
    # Confirm a real item-owned bag root before retaining a session between hovers.
    r('local function professionOrigin(tip)', '''local roots=setmetatable({}, {__mode="k"})
scopeOf=function(tip,id)
    local owner=safeCall(tip.GetOwner,tip)
    local bagID=fromBagButton(owner)
    if bagID~=id then
        owner=currentFocus()
        bagID=fromBagButton(owner)
    end
    if bagID~=id then return nil end
    local root
    for i=1,24 do
        if not owner or owner==UIParent then break end
        local name=safeCall(owner.GetName,owner)
        if type(name)=="string" and (name:match("^ContainerFrame%d+$")
           or name=="ContainerFrameCombinedBags" or
           (name:lower():find("baganator",1,true) and
            (name:lower():find("backpack",1,true) or name:lower():find("bag",1,true)))) then
            if type(owner.HookScript)=="function" and isShown(owner) then root=owner end
        end
        local p=safeCall(owner.GetParent,owner)
        if not p or p==owner then break end
        owner=p
    end
    if not root then return nil end
    if not roots[root] then
        local ok=pcall(root.HookScript,root,"OnHide",function(self)
            if Cache.scope==self then reset() end
        end)
        if not ok then return nil end
        roots[root]=true
    end
    return root
end
local function professionOrigin(tip)''')
    r('    if not (alt() or inProfession) then return false end\n','')
    # Prefer the exact tooltip hyperlink over a bare modern item ID if available.
    r('    if not id then\n        local num=tonumber(hintID)',
'''    if not id and type(tooltip.GetItem)=="function" then
        local ok,_,candidate=pcall(tooltip.GetItem,tooltip)
        local actual,full=safeItemLink(candidate)
        if ok and actual and (not hintID or tonumber(hintID)==actual) then id,link=actual,full end
    end
    if not id then
        local num=tonumber(hintID)''')
    # A non-item tooltip must not get an equipment score from unrelated focus.
    r('    id,link=fromBagButton(currentFocus())\n    if id then tooltipLastDetection="BAG_FOCUS";begin(id,tooltip,"BAG_FOCUS",link);return true end\n','')
    b('local altResyncToken=0','local function hookGameTooltip()', '')
    r('            if alt() or professionOrigin(self) then fromTooltip(self) end','            fromTooltip(self)')
    r('                if not alt() then stop() end','                if not session.drawing then stop() end')
    r('        showHooked=shown and hidden','''        pcall(GameTooltip.HookScript,GameTooltip,"OnTooltipCleared",function(self)
            if session and session.anchor==self and not session.drawing then stop() end
            attachments[self]=nil
        end)
        showHooked=shown and hidden''')
    r('            if tip~=GameTooltip or (not alt() and not professionOrigin(tip)) then return end','            if tip~=GameTooltip then return end')
    # Clear previous active item state on any modern unit/spell rebuild.
    r('            if tip.IsShown and tip:IsShown() then fromTooltip(tip,link,id) end\n        end)\n    end','''            if tip.IsShown and tip:IsShown() then fromTooltip(tip,link,id) end
        end)
        for _,kind in ipairs({"Unit","Spell"}) do
            local typ=Enum.TooltipDataType[kind]
            if typ~=nil then pcall(processor.AddTooltipPostCall,typ,function(tip)
                if session and session.anchor==tip then stop() end
                attachments[tip]=nil
            end) end
        end
    end''')
    b('local function mouseItem()','SLASH_HAPLOHOVERDIAG1=', '')
    r('HF26.20.12 original professions tooltip + five-client Party Pawn','JB26.3.38 standard hover + session cache')
    # Item-load callbacks are bounded and event-driven; remove old ALT and timer retries.
    b('local retryDelay={','local events=CreateFrame("Frame")','''local function refreshPending(p)
    if pending[p.key]~=p then return end
    pending[p.key]=nil
    if not eligible() or not connectedNames()[p.requester] then return end
    local code,pct,req,lvl,why,owned=eval(p.id,p.itemString)
    if reply(p.requester,p.seq,p.id,code,pct,req,lvl,why,owned) then servedSinceChange=true end
end
local hooks={}
local function installInvalidationHooks()
    if type(hooksecurefunc)~="function" then return end
    for _,name in ipairs({"CloseAllBags","CloseBackpack","CloseBag",
        "PawnSetStatValue","PawnSetScaleVisible","PawnSetShowUpgradesForWeapons",
        "PawnSetScaleNormalizationFactor","PawnDeleteScale","PawnAddScale","PawnResetProviderScales"}) do
        if not hooks[name] and type(_G[name])=="function" then
            local cb=name:sub(1,5)=="Close" and reset or invalidateLocal
            local ok=pcall(hooksecurefunc,name,cb)
            if ok then hooks[name]=true end
        end
    end
    local f=_G.PawnUIFrame
    if f and not hooks.PawnUIFrame and type(f.HookScript)=="function" then
        local ok=pcall(f.HookScript,f,"OnHide",invalidateLocal)
        if ok then hooks.PawnUIFrame=true end
    end
    local t=HB.TeamPlanner
    if t then
        for _,name in ipairs({"Select","Save","Delete"}) do
            local k="TeamPlanner."..name
            if not hooks[k] and type(t[name])=="function" then
                local ok=pcall(hooksecurefunc,t,name,reset)
                if ok then hooks[k]=true end
            end
        end
    end
end
''')
    r('events:RegisterEvent("MODIFIER_STATE_CHANGED")','''for _,e in ipairs({"PLAYER_EQUIPMENT_CHANGED","BAG_UPDATE_DELAYED","PLAYER_LEVEL_UP",
    "PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED","GROUP_ROSTER_UPDATE",
    "UNIT_CONNECTION","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","BANKFRAME_CLOSED"}) do
    pcall(events.RegisterEvent,events,e)
end''')
    r('if p.id==itemID then refreshPending(p,false) end','if p.id==itemID then refreshPending(p) end')
    r('            if TEAM[me()] and session and session.id==itemID then','            if eligible() and session and session.id==itemID then')
    r('                    session.results[me()]={code=code,pct=pct,req=req,lvl=lvl,why=why,owned=owned}','                    put(session,me(),code,pct,req,lvl,why,owned)')
    b('    if event=="PLAYER_LOGIN" then','    local prefix,msg,ch,sender=...', '''    if event=="PLAYER_LOGIN" or event=="ADDON_LOADED" then
        if event=="PLAYER_LOGIN" then register() end
        hookGameTooltip();hookAtlas();installInvalidationHooks()
        return
    elseif event=="GROUP_ROSTER_UPDATE" or event=="UNIT_CONNECTION" or event=="PLAYER_ENTERING_WORLD"
        or event=="PLAYER_LOGOUT" or event=="BANKFRAME_CLOSED" then
        reset()
        if event~="BANKFRAME_CLOSED" then pending={};servedSinceChange=false end
        return
    elseif event=="PLAYER_EQUIPMENT_CHANGED" or event=="BAG_UPDATE_DELAYED"
        or event=="PLAYER_LEVEL_UP" or event=="PLAYER_SPECIALIZATION_CHANGED"
        or event=="ACTIVE_TALENT_GROUP_CHANGED" then
        invalidateLocal();return
    end
''')
    r('    if prefix~=PREFIX or type(msg)~="string" then return end','    if prefix~=PREFIX or type(msg)~="string" or #msg>250 or not eligible() then return end')
    r('    if ch~="PARTY" and ch~="RAID" and ch~="INSTANCE_CHAT" then return end\n    local from=who(sender)','    if ch~="PARTY" and ch~="INSTANCE_CHAT" then return end\n    local from=trustedSender(sender)')
    r('    if kind=="Q|" and from~=me() then\n        local seq,id,itemString=msg:match("^Q|(%d+)|(%d+)|(item:[%d:%-]+)$")','''    if msg=="I|" and from~=me() then
        invalidate(from);return
    elseif kind=="Q|" and from~=me() then
        local seq,id,itemString,targets=msg:match("^Q|(%d+)|(%d+)|(item:[%d:%-]+)|([A-Za-z,]+)$")
        if not targets or not (","..targets..","):find(","..me()..",",1,true) then return end''')
    r('            or #itemString>150 or itemIDFromLink(itemString)~=id then','            or #itemString>150 or itemIDFromLink(itemString)~=id or not equipment(id) then')
    r('        if reply(from,seq,id,code,pct,req,lvl,why,owned) then counters.replied=counters.replied+1 end','        if reply(from,seq,id,code,pct,req,lvl,why,owned) then counters.replied=counters.replied+1;servedSinceChange=true end')
    r('            scheduleRetry(p)\n','')
    r('or pct~=pct or pct>100000 or pct< -1 then','or pct~=pct or pct>100000 or pct< -100 or (code=="DOWN" and pct>=0) then')
    r('        if session and session.seq==seq and session.id==id\n            and (alt() or session.source=="PROFESSION") then\n            session.results[from]={code=code,pct=pct,req=req,lvl=lvl,why=why,owned=owned}','''        if session and session.seq==seq and session.id==id and session.requested[from] then
            put(session,from,code,pct,req,lvl,why,owned)''')
    # Never accept a stale result after bag closure. Never persist data.
    assert "alt()" not in s and "C_Timer.After" not in s
    return s

def patch_planner(s):
    # Existing evaluator and dungeon return values remain unchanged except for hover-only optional signed output.
    match=re.search(r"local function evaluate\(([^)\n]+)\)",s)
    assert match and len(match.group(1).split(","))==3, match
    s=replace(s,match.group(0),"""local function signedHoverNoUp(enabled,candidate,base)
    if enabled and type(candidate)=="number" and type(base)=="number"
        and candidate>=0 and base>0 and candidate<=base then
        local pct=(candidate-base)/base*100
        if pct<-.01 then return "DOWN",pct end
        return "EQUAL",0
    end
    return "NOUP",0
end
"""+match.group(0)[:-1]+",signedHover)")
    s=replace(s,'            return "NOUP",0,group,required,lvl,n,compare.other,compare.why,compare.base',
'''            local code,pct="NOUP",0
            if signedHover and type(compare.pct)=="number" then
                if compare.pct<-.01 and compare.pct>=-100 then code,pct="DOWN",compare.pct
                elseif math.abs(compare.pct)<=.01 then code,pct="EQUAL",0 end
            end
            return code,pct,group,required,lvl,n,compare.other,compare.why,compare.base''')
    old='return "NOUP",0,group,required,lvl,n,equippedWeaponSet,"PAWN_UI",base'
    assert s.count(old)==2
    s=s.replace(old,'''local code,pct=signedHoverNoUp(signedHover,n,base)
            return code,pct,group,required,lvl,n,equippedWeaponSet,"PAWN_UI",base''')
    s=replace(s,'    if n<=base then return "NOUP",0,group,required,lvl,n,equippedWeaponSet,"NONE",base end',
'''    if n<=base then
        local code,pct=signedHoverNoUp(signedHover,n,base)
        return code,pct,group,required,lvl,n,equippedWeaponSet,"NONE",base
    end''')
    # For fully resolved carried weapon pairs, retain the actual complete-set comparison.
    s=replace(s,"local function bagSetResult(candidate,baseline,s,partnerKind,group,required,lvl)",
        "local function bagSetResult(candidate,baseline,s,partnerKind,group,required,lvl,signedHover)")
    s=replace(s,'    if complete<=baseline then return "NOUP",0,group,required,lvl,candidate,baseline,"BAG_PAIR",baseline end',
'''    if complete<=baseline then
        local code,pct="NOUP",0
        if signedHover and not unresolved and baseline>0 and complete>=0 then
            pct=(complete-baseline)/baseline*100
            code=pct<-.01 and "DOWN" or "EQUAL"
            if code=="EQUAL" then pct=0 end
        end
        return code,pct,group,required,lvl,candidate,baseline,"BAG_PAIR",baseline
    end''')
    for args in ["n,compare.base,s,partnerKind,group,required,lvl","n,equippedWeaponSet,s,\\"OFF\\",group,required,lvl","n,equippedWeaponSet,s,\\"MAIN\\",group,required,lvl"]:
        args=args.replace('\\\\"','"')
        s=replace(s,"return bagSetResult("+args+")","return bagSetResult("+args+",signedHover)")
    s=replace(s,"return evaluate(id,exactItemString,true)","return evaluate(id,exactItemString,true,true)")
    return s
