-- LG-01 inactive game bridge until a trusted route/session controller attaches.
-- Use the current JB26.3.48 Core transport and TeamManagement, no new prefix.
local G={}
function G.new(HB,T,P,C,engine,route,team,routeKey,localGUID,confirmedIndex,api,changed)
    assert(type(HB)=="table" and type(api)=="table")
    local function resolve(sender)
        local tm=HB.TeamManagement
        if not tm or not tm.IsTrustedPartyMember or not tm.IsTrustedPartyMember(sender) then return nil end
        if type(HB.Norm)~="function" or type(HB.UnitIdent)~="function" then return nil end
        local normalized=HB.Norm(sender)
        if not normalized or normalized=="" then return nil end
        local found=nil
        for i=1,4 do
            local unit="party"..i
            if api.exists(unit) and HB.Norm(HB.UnitIdent(unit))==normalized then
                local guid=api.guid(unit)
                if type(guid)~="string" or guid=="" or found then return nil end
                found=guid
            end
        end
        return found
    end
    local function send(wire)
        if type(HB.SendTeamMessage)~="function" or not api.inGroup() or api.inRaid() then return false end
        local ok=pcall(HB.SendTeamMessage,wire)
        return ok
    end
    assert(localGUID==api.guid("player"),"local character identity mismatch")
    local p=P.new(engine,route,team,routeKey,localGUID,confirmedIndex)
    local t=T.new(P,C,p,send,resolve,changed)
    -- Only attach after a controller has verified route, roster, leader and term.
    -- No handlers registered, messages sent or game events started by constructor.
    return t
end
function G.attach(HB,T,t)
    assert(type(t)=="table" and type(HB)=="table")
    if HB.LevelingGuideReceive then return false end
    local handler=function(sender,wire) return T.receive(t,sender,wire) end
    HB.LevelingGuideReceive=handler
    return true
end
return G
