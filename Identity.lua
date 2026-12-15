-- Name and realm handling adapted from Wooty's work. See LICENSE-Wooty.txt.
local _, ns = ...
local T = {}
ns.identity = T
function ns.UnitName(unit)
    local first, second
    if UnitFullName then
        first, second = UnitFullName(unit)
    end
    if first == nil then
        first = UnitName(unit)
    end
    if ns.IsSecret(first, second) or type(first) ~= "string" or first == "" then
        return nil
    end
    if type(second) == "string" and second ~= "" and not first:find(" ", 1, true) then
        local squashed = second:gsub("%s", "")
        local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
        if squashed ~= (realm or ""):gsub("%s", "") then
            return first .. " " .. second
        end
    end
    return first
end
-- Player names can have a surname on Forever. Use the supplied realm when
-- present. A bare sender in a WoW chat event belongs to the local realm.
-- Only accept complete UTF-8 sequences, excluding controls and format marks.
local function safeText(s, max)
    if type(s) ~= "string" or #s > max or s:find("[%z\1-\31\127]") then return false end
    local i = 1
    while i <= #s do
        local b = s:byte(i)
        if b < 128 then
            i = i + 1
        else
            local length, cp
            if b >= 194 and b <= 223 then length, cp = 2, b - 192
            elseif b >= 224 and b <= 239 then length, cp = 3, b - 224
            elseif b >= 240 and b <= 244 then length, cp = 4, b - 240
            else return false end
            for j = 1, length - 1 do
                local part = s:byte(i + j)
                if not part or part < 128 or part > 191 then return false end
                cp = cp * 64 + part - 128
            end
            if cp < 160 or (length == 3 and cp < 2048) or (length == 4 and cp < 65536)
                or (cp >= 0xD800 and cp <= 0xDFFF) or cp > 0x10FFFF
                or cp == 0x00AD or cp == 0x061C or (cp >= 0x2000 and cp <= 0x206F and cp ~= 0x2019)
                or cp == 0xFEFF or (cp >= 0xFFF9 and cp <= 0xFFFF) or cp >= 0xE0000 then return false end
            i = i + length
        end
    end
    return true
end

local function localRealm()
    local realm
    if GetNormalizedRealmName then realm = GetNormalizedRealmName() end
    if not ns.IsSecret(realm) and type(realm) == "string" and realm ~= "" then return realm end
    if GetRealmName then
        local display = GetRealmName()
        if ns.IsSecret(display) or (display and display ~= "") then return display end
    end
    return realm
end

function T.Identity(name)
    if ns.IsSecret(name) then return nil, "secret name" end
    if type(name) ~= "string" or name == "" then return nil, "name missing" end
    if #name > 128 then return nil, "name too long" end
    if not safeText(name, 128) then return nil, "unsafe name text" end
    local player, realm = name:match("^([^%-]+)%-(.+)$")
    if not player then player = name end
    if not player:match("^[%a\128-\255][%a\128-\255 ']*$") or player:find("  ", 1, true)
        or player:sub(-1) == " " then return nil, "name pattern" end
    if not realm then
        realm = localRealm()
        if not ns.IsSecret(realm) and (realm == nil or realm == "") then
            -- Forever supplies full first name + surname without any realm.
            -- Keep the actual whisper/invite address, including its space.
            return player
        end
    end
    if ns.IsSecret(realm) then return nil, "secret realm" end
    if not safeText(realm, 80) then return nil, "unsafe or overlong realm" end
    if not realm:match("^[%w\128-\255][%w\128-\255 '%-]*$") or realm:sub(-1) == " " then
        return nil, "realm pattern"
    end
    local full = player .. "-" .. realm
    if #full > 128 then return nil, "address too long" end
    return full
end

function T.Key(name)
    local full = T.Identity(name)
    if not full then return nil end
    local player, realm = full:match("^([^%-]+)%-(.+)$")
    local lower = strlower or string.lower
    return lower(realm and (player .. "-" .. realm:gsub(" ", "")) or full)
end
function T.UnitAddress(unit)
    -- On Forever the second UnitFullName result can be a surname. Elsewhere
    -- it is the realm, including a remote party member's realm.
    if WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
        or GetBuildInfo and select(4, GetBuildInfo()) == 16001 then
        local name = ns.UnitName(unit)
        -- GetUnitName(unit, true) can supply the realm separately from the
        -- surname. Keep both when the client exposes a qualified address.
        local address = name and GetUnitName and GetUnitName(unit, true)
        if not ns.IsSecret(address) and type(address) == "string" and not name:find("-", 1, true) then
            local first, realm = address:match("^([^%-]+)%-(.+)$")
            if first and (first == name or first == name:match("^%S+")) then
                return name .. "-" .. realm
            end
            -- Some Forever unit APIs return only the first name, while the
            -- display API supplies the surname. Preserve it for matching.
            if (first or address):match("^([^ ]+) ") == name then return address end
        end
        return name
    end
    local first, realm
    if UnitFullName then first, realm = UnitFullName(unit) end
    if ns.IsSecret(first, realm) then return nil end
    if not first and UnitName then first, realm = UnitName(unit) end
    if ns.IsSecret(first, realm) or type(first) ~= "string" or first == "" then return nil end
    if realm and realm ~= "" and not first:find("-", 1, true) then first = first .. "-" .. realm end
    return first
end

