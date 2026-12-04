-- Resolve the character's class, never the profession, name or account slot.
local function classToken(v)
    return type(v)=="string" and not (issecretvalue and issecretvalue(v)) and v~="" and v or nil
end
local function readClass(m)
    -- UniversalTeam already provides the live class with a GUID-backed registry fallback.
    -- Prefer a fresh native lookup when the unit still belongs to this exact GUID.
    if m.unit and call(UnitGUID,m.unit)==m.guid and type(UnitClass)=="function" then
        local ok,_,file=pcall(UnitClass,m.unit)
        if ok and classToken(file) then return file end
    end
    local file=classToken(m.class)
    if file then return file end
    local cm=HB.CharacterManagement
    local record=cm and call(cm.GetCharacter,m.guid)
    return type(record)=="table" and classToken(record.class) or nil
end
local function rgb(c)
    if c and not (issecretvalue and issecretvalue(c)) then
        local ok,r,g,b=pcall(function() return c.r,c.g,c.b end)
        if ok and num(r) and num(g) and num(b) and r>=0 and r<=1 and g>=0 and g<=1 and b>=0 and b<=1 then
            return {r,g,b}
        end
    end
end
local function memberColor(m)
    local file=readClass(m)
    if file then
        -- Same lookup precedence as Party.lua, with safe fallback for custom or future classes.
        local c=C_ClassColor and call(C_ClassColor.GetClassColor,file)
        local result=rgb(c) or rgb(CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[file])
            or rgb(RAID_CLASS_COLORS and RAID_CLASS_COLORS[file])
        if result then return result end
    end
    return {.4,.59,.69}
end
