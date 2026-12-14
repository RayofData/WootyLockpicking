-- Pick Pocket (921) has its own short-lived loot window. Do not infer coin
-- receipts from player wealth, which can change during a sale or a trade.
local _,A=...
local SPELL=921
local attempt,lastCast
local function creature(unit)
    local guid=UnitGUID and A.text(UnitGUID(unit))
    if not guid or not guid:match("^Creature%-") then return end
    return guid
end
local function alive(unit)
    local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)
    return not A.IsSecret(dead) and not dead
end
local function capture(cast,name)
    local p={cast=cast,started=GetTime(),at=time(),zone=A.zone(),name=A.text(name),
        slots={},lines={},totals={}}
    for _,unit in ipairs({"target","mouseover","focus"}) do
        local guid=creature(unit)
        if guid and alive(unit) then
            local label=A.text(UnitName(unit))
            if not p.name or p.name==label then
                p.guid,p.name=guid,label or p.name
                local level=UnitLevel(unit)
                if not A.IsSecret(level) and level and level>0 then p.level=level end
                break
            end
        end
    end
    return p
end
function A.resetPocketWindow() attempt=nil end
A.register("TRADE_SHOW",A.resetPocketWindow)
A.register("UNIT_SPELLCAST_SENT",function(unit,target,cast,id)
    if A.IsSecret(unit,target,cast,id) or unit~="player" then return end
    if id==SPELL and not A.trade then attempt=capture(cast,target)
    elseif id==1804 or id==3365 or id==6247 then attempt=nil end
end)
local function flush(p)
    if not p.success or not p.bound then return end
    local changed=false
    for _,t in pairs(p.totals) do
        -- Money and item chat and slot clears can describe the very same loot.
        local confirmed=math.max(t.chat,t.cleared)
        local n=confirmed-t.booked
        if n>0 then
            if not p.row then
                p.row={index=A.history.id("pocket"),at=p.at,name=p.name,level=p.level,zone=p.zone,items={},copper=0}
                local list=A.db.history.pockets
                list[#list+1]=p.row
            end
            if t.coin then
                p.row.copper=p.row.copper+n
            else
                local key=tostring(t.id or t.name)
                local item=p.row.items[key] or {id=t.id,name=t.name,quality=t.quality,qty=0}
                item.qty=item.qty+n
                p.row.items[key]=item
                if t.id then A.rememberItem(t.id,t.name) end
            end
            t.booked=confirmed
            changed=true
        end
    end
    if changed and A.Options then A.Options.RefreshBoxGuide() end
end
A.register("UNIT_SPELLCAST_SUCCEEDED",function(unit,cast,id)
    if A.IsSecret(unit,id,cast) or unit~="player" or id~=SPELL or A.trade then return end
    if cast and lastCast==cast then return end
    lastCast=cast
    if not attempt or attempt.cast~=cast then attempt=capture(cast) end
    if GetTime()-attempt.started>3 then attempt=nil return end
    attempt.success=true
    flush(attempt)
end)
for _,event in ipairs({"UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_FAILED_QUIET"}) do
    A.register(event,function(unit,cast)
        if not A.IsSecret(unit,cast) and unit=="player" and attempt and attempt.cast==cast then attempt=nil end
    end)
end
local function current()
    local p=attempt
    if not p then return end
    if A.trade or (not p.bound and GetTime()-p.started>2.5) or (p.closed and GetTime()-p.closed>0.8) then
        attempt=nil
        return
    end
    return p
end
local function matchSource(p,guid)
    if guid and not guid:match("^Creature%-") then return false end
    if guid and p.guid and p.guid~=guid then return false end
    local expected=p.guid or guid
    if not expected then return false end
    local live=false
    for _,unit in ipairs({"npc","target","mouseover","focus"}) do
        if creature(unit)==expected then
            if not alive(unit) then return false end
            local label=A.text(UnitName(unit))
            if p.name and label and p.name~=label then return false end
            p.name=p.name or label
            local level=UnitLevel(unit)
            if not A.IsSecret(level) and level and level>0 then p.level=level end
            live=true
        end
    end
    if not live and not (guid and guid==p.guid) then return false end
    p.guid=expected
    return true
end
local function inspect(fromItem)
    local p=current()
    if not p then return end
    if p.closed or A.IsSecret(fromItem) or fromItem or not GetNumLootItems or not GetLootSlotInfo then
        attempt=nil return
    end
    local n=GetNumLootItems()
    if A.IsSecret(n) or not n then return end
    if n==0 then
        -- Fast Auto Loot can leave no slots by LOOT_OPENED. Require a matching
        -- NPC or living target and personal loot chat in that case.
        if not p.bound and matchSource(p,UnitGUID and A.text(UnitGUID("npc"))) then
            p.bound=true
            p.empty=true
        end
        return
    end
    p.empty=nil
    local matched=false
    for i=1,n do
        local src=GetLootSourceInfo and {GetLootSourceInfo(i)} or {}
        if #src>2 or A.IsSecret(src[1]) then attempt=nil return end
        local guid=A.text(src[1]) or (UnitGUID and A.text(UnitGUID("npc")))
        if not matchSource(p,guid) then
            if guid then attempt=nil end
            return
        end
        matched=true
        local _,raw,qty,_,quality,_,_,_,_,coin=GetLootSlotInfo(i)
        local name=A.text(raw)
        local link=GetLootSlotLink and A.text(GetLootSlotLink(i))
        local kind=GetLootSlotType and GetLootSlotType(i)
        if name and not A.IsSecret(qty,quality,kind,coin) then
            local cash=coin==true or kind==2
            local id=link and tonumber(link:match("item:(%d+)"))
            if not p.slots[i] and (cash or kind==1 or id) then
                local key=cash and "money" or name
                local total=p.totals[key] or {coin=cash,name=name,id=id,quality=quality,chat=0,cleared=0,booked=0}
                p.totals[key]=total
                p.slots[i]={total=total,amount=cash and A.lootMoney(name) or (qty or 1)}
            end
        end
    end
    if matched then p.bound=true end
    flush(p)
end
A.register("LOOT_READY",function() inspect() end)
A.register("LOOT_OPENED",function(_,fromItem) inspect(fromItem) end)
A.register("LOOT_SLOT_CLEARED",function(i)
    local p=current()
    if not p or not p.bound or p.closed or A.IsSecret(i) then return end
    local slot=p.slots[i]
    if not slot or slot.done then return end
    slot.done=true
    slot.total.cleared=slot.total.cleared+slot.amount
    flush(p)
end)
local function received(key,id,n,lineID)
    local p=current()
    if not p or not p.bound or not key or not n or n<=0 then return end
    local total=p.totals[key]
    if not total and p.empty then
        total={coin=key=="money",name=key,id=id,chat=0,cleared=0,booked=0}
        p.totals[key]=total
    end
    if not total or (id and total.id and total.id~=id) then return end
    if not A.IsSecret(lineID) and lineID and lineID~=0 then
        if p.lines[lineID] then return end
        p.lines[lineID]=true
    end
    if id and not total.id then
        if p.row and p.row.items[key] then
            local item=p.row.items[key]
            item.id=id
            p.row.items[tostring(id)],p.row.items[key]=item,nil
            A.rememberItem(id,key)
        end
        total.id=id
    end
    total.chat=total.chat+n
    flush(p)
end
A.register("CHAT_MSG_LOOT",function(msg,...)
    if not attempt or not A.text(msg) or not msg:match("^You receive loot:") then return end
    local id=tonumber(msg:match("item:(%d+)"))
    if id then received(msg:match("%[(.-)%]"),id,tonumber(msg:match("x(%d+)%.?$")) or 1,select(10,...)) end
end)
A.register("CHAT_MSG_MONEY",function(msg,...)
    if attempt and A.text(msg) and msg:match("^You loot") then received("money",nil,A.lootMoney(msg),select(10,...)) end
end)
A.register("LOOT_CLOSED",function()
    if attempt then
        if attempt.bound then attempt.closed=GetTime() else attempt=nil end
    end
end)
function A.pocketReport()
    local h=A.db.history
    local today=date("%Y-%m-%d",time())
    local function totals() return {picks=0,coins=0,items=0,vendor=0,unknown=0} end
    local all,day,drops=totals(),totals(),{}
    local function add(t,r)
        t.picks=t.picks+1 t.coins=t.coins+(r.copper or 0)
        for _,v in pairs(r.items) do
            local meta=h.items[v.id] or {}
            t.items=t.items+v.qty
            if meta.sell then t.vendor=t.vendor+meta.sell*v.qty else t.unknown=t.unknown+v.qty end
        end
    end
    for _,r in ipairs(h.pockets) do
        add(all,r)
        if r.at and date("%Y-%m-%d",r.at)==today then add(day,r) end
        A.countDrops(drops,r)
    end
    local out={}
    local function summary(title,t)
        out[#out+1]="|cfff3d992"..title.."|r"
        out[#out+1]="Pockets looted   "..t.picks.."     Items   "..t.items.."     Coins collected   "..A.money(t.coins)
        out[#out+1]="Known item vendor value   "..A.money(t.vendor)
        if t.unknown>0 then out[#out+1]="Items with unknown value   "..t.unknown end
    end
    summary("Today",day)
    summary("\nAll time",all)
    if #h.pockets>0 then
        out[#out+1]="\nRecent pockets"
        for i=#h.pockets,math.max(1,#h.pockets-4),-1 do
            local r=h.pockets[i]
            out[#out+1]=date("%b %d %H:%M",r.at).."   "..(r.name or "Unknown").."   Lv "..(r.level or "?")..
                "   "..(r.zone or "?").."   "..A.money(r.copper)
        end
    end
    A.showDrops(out,drops)
    return table.concat(out,"\n")
end
