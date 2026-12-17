-- Personal container history is separate from the customer ledger. A successful
-- pick, a verified loot source, and an item actually collected are distinct events.
local _, A = ...
local byGUID, bags, previousBags = {}, {}, {}
local expected, cast, recentOpen, window, closedWindow
local discardWindow, lastSuccess
local pending,resolveBag,reconcileBag
local function containerName(name)
    if not A.text(name) or A.excludedContainer(name) then return end
    return A.personalLabel("Bag",nil,name)
end
local function fresh(ref,seconds)
    return ref and ref.seen and GetTime()-ref.seen<=seconds
end
function A.bagContainer(bag,slot)
    local getLink=C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    local link=getLink and A.text(getLink(bag,slot))
    if not link then return end
    local name=link:match("%[(.-)%]")
    local b=A.box(name,link)
    if not b and containerName(name) and C_Container and C_Container.GetContainerItemInfo then
        local item=C_Container.GetContainerItemInfo(bag,slot)
        if item and item.hasLoot then b={name=name,id=item.itemID} end
    end
    if not b or not containerName(b.name) then return end
    local guid
    if C_Item and C_Item.GetItemGUID and ItemLocation then
        local loc=ItemLocation:CreateFromBagAndSlot(bag,slot)
        guid=A.text(C_Item.GetItemGUID(loc))
    end
    return {kind="Bag",name=b.name,id=b.id,need=b.need,guid=guid,bag=bag,slot=slot}
end
local function identity(ref)
    return ref.guid or (ref.kind=="Bag" and ref.bag and (ref.bag..":"..ref.slot))
end
local function record(ref,action)
    if ref.kind=="Bag" and A.mail.protect(ref) then
        if action=="unlock" then A.mail.unlocked(ref) end
        return
    end
    local row=ref.row or (ref.guid and byGUID[ref.guid])
    -- A world spawn may come back with the same GUID after being emptied.
    if row and row.kind=="World" and row.emptied and
       (action=="unlock" or time()-(row.last or 0)>15) then row=nil end
    if not row then
        row={index=A.history.id("container"),kind=ref.kind,name=ref.name,id=ref.id,guid=ref.guid,
             zone=A.zone(),items={},copper=0}
        table.insert(A.db.personalBoxes,row)
    end
    row.items=row.items or {}
    row.copper=row.copper or 0
    row.last=time()
    local field=action=="unlock" and "unlocked" or "opened"
    if not row[field] then
        row[field]=row.last
        row[field.."Zone"]=A.zone()
        row[field.."Level"]=A.history.playerLevel()
        row[field.."Rank"]=A.skill()
        A.Options.RefreshBoxGuide()
    end
    ref.row=row
    if ref.kind=="Bag" and not ref.guid then
        local current=bags[identity(ref)]
        if current and current.id==ref.id and current.name==ref.name then current.row=row end
    end
    if ref.guid then row.guid=ref.guid byGUID[ref.guid]=row end
    return row
end
function A.scanPersonalBags(list)
    local index={}
    for _,ref in ipairs(list) do
        local k=identity(ref)
        local old=bags[k]
        if old and old.id==ref.id and not (old.locked==false and ref.locked==true)
            and not (not ref.guid and old.row and old.row.emptied) then
            ref.row=old.row
            if old.locked==true and ref.locked==false and not A.trade then record(ref,"unlock") end
        end
        index[k]=ref
    end
    -- Older clients can omit isFromItem. Only use a missing item as
    -- corroboration if the clicked stack disappeared rather than moved.
    if fresh(pending,4) and (not pending.closed or GetTime()-pending.closed<=2) then
        local ref=pending.ref
        local key=pending.key
        local now=index[key]
        if now and (now.bag~=ref.bag or now.slot~=ref.slot) and not pending.bagRow then
            pending.conflict=true
            pending=nil
            expected=nil
        elseif bags[key] and (not now or now.id~=ref.id) then
            local function countType(t)
                local n=0
                for _,b in pairs(t) do if b.id==ref.id and b.name==ref.name then n=n+1 end end
                return n
            end
            if countType(index)<countType(bags) then
                pending.removedAt=pending.removedAt or GetTime()
            end
        end
        if pending and pending.removedAt then reconcileBag(pending) end
    end
    previousBags=bags
    bags=index
end
function A.expectBag(ref,fromBar)
    if not ref or A.trade then return end
    ref.seen=GetTime()
    expected=ref
    closedWindow=nil
    -- The secure button and the UseContainerItem hook can observe one click.
    if ref.locked~=false then pending=nil return end
    if fresh(pending,.15) and not pending.closed and pending.ref==ref then return end
    pending={ref=ref,key=identity(ref),seen=GetTime(),slots={},records={},maxSlot=0}
    if fromBar then
        local s=pending
        s.before=A.beginBagCheck(ref)
        -- The delayed bag event may be coalesced or earlier than the final
        -- stack changes. Only revisit the click that scheduled this check.
        if s.before and C_Timer and C_Timer.After then
            local function check()
                if pending==s and not s.conflict and fresh(s,4) and not A.trade then A.bags() end
            end
            C_Timer.After(.25,check)
            C_Timer.After(1,check)
        end
    end
end
local function activeBag(name)
    if fresh(expected,10) and expected.kind=="Bag" and (not name or expected.name==name) then return expected end
    if name then
        local match
        for _,ref in pairs(bags) do
            if ref.name==name then
                if match then return nil end
                match=ref
            end
        end
        return match
    end
end
local function worldRef(name,guid)
    local objectID=guid and tonumber(guid:match("^GameObject%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)"))
    if A.excludedContainer(name) then return end
    name=A.personalLabel("World",objectID,name)
    if not containerName(name) then return end
    return {kind="World",name=name,guid=guid,id=objectID}
end
local function unitGuid(token)
    return UnitGUID and A.text(UnitGUID(token))
end
local function worldTooltip()
    if C_TooltipInfo and C_TooltipInfo.GetWorldCursor then
        local data=C_TooltipInfo.GetWorldCursor()
        if not A.IsSecret(data) and data and not A.IsSecret(data.lines) and data.lines then
            local line=data.lines[1]
            if line and not A.IsSecret(line) then
                local name=A.text(line.leftText)
                if containerName(name) then return name,A.text(data.guid) end
            end
        end
    end
    if not GameTooltip or not GameTooltip:IsShown() or not WorldFrame or GameTooltip:GetOwner()~=WorldFrame then return end
    if GameTooltip.GetUnit then local _,unit=GameTooltip:GetUnit() if unit then return end end
    return GameTooltipTextLeft1 and A.text(GameTooltipTextLeft1:GetText())
end
local function worldTarget(name)
    local hovered,tooltipGUID=worldTooltip()
    for _,unit in ipairs({"npc","mouseover"}) do
        local guid=unitGuid(unit)
        if guid and guid:match("^GameObject%-") then
            return worldRef(name or A.text(UnitName(unit)) or hovered,guid)
        end
    end
    if tooltipGUID and not tooltipGUID:match("^GameObject%-") then return end
    return worldRef(name or hovered,tooltipGUID)
end
local function isOpenSpell(id)
    if type(id)~="number" then return false end
    if id==3365 or id==6247 then return true end
    local spell=C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or GetSpellInfo and GetSpellInfo(id)
    return spell and (spell=="Opening" or spell=="Open" or spell:match("^Opening "))
end
A.register("UNIT_SPELLCAST_SENT",function(unit,target,castID,spellID)
    if unit~="player" or A.IsSecret(target,castID,spellID) then return end
    cast=nil
    if A.trade or (spellID~=1804 and not isOpenSpell(spellID)) then
        expected=nil recentOpen=nil
        return
    end
    local name=A.text(target)
    if A.excludedContainer(name) then
        expected=nil recentOpen=nil pending=nil
        cast={id=castID}
        return
    end
    local ref=activeBag(name)
    if not ref and (not name or not A.box(name) or name==worldTooltip()) then ref=worldTarget(name) end
    cast={id=castID,ref=ref}
end)
A.register("UNIT_SPELLCAST_SUCCEEDED",function(unit,castID,spellID)
    if A.IsSecret(unit,castID,spellID) or unit~="player" or A.trade then return end
    if spellID~=1804 and not isOpenSpell(spellID) then return end
    if castID and lastSuccess==castID then return end
    lastSuccess=castID
    local ref
    if cast and cast.id==castID then ref=cast.ref
    else ref=fresh(expected,8) and expected or worldTarget() end
    if not ref then return end
    if spellID==1804 then record(ref,"unlock") end
    ref.seen=GetTime()
    recentOpen=ref
    expected=nil
    cast=nil
end)
for _,ev in ipairs({"UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_FAILED_QUIET"}) do
    A.register(ev,function(unit,id)
        if unit=="player" and cast and cast.id==id then
            cast=nil expected=nil pending=nil
        end
    end)
end
local function asRef(guid,hint)
    if not guid then return end
    if guid:match("^Item%-") then
        local ref=bags[guid] or previousBags[guid]
        if not ref and hint and hint.kind=="Bag" and (not hint.guid or hint.guid==guid) then ref=hint end
        if ref then ref.guid=guid return ref end
    elseif guid:match("^GameObject%-") then
        local matching=hint and hint.kind=="World" and (not hint.guid or hint.guid==guid) and hint
        local ref=worldRef(matching and matching.name or nil,guid)
        if ref and matching and matching.row then ref.row=matching.row end
        return ref
    end
end
local function money(text)
    local s=(text or ""):lower():gsub(",","")
    s=s:gsub("|t[^|]-moneyframe[^|]-gold[^|]-|t"," gold ")
       :gsub("|t[^|]-moneyframe[^|]-silver[^|]-|t"," silver ")
       :gsub("|t[^|]-moneyframe[^|]-copper[^|]-|t"," copper ")
    return (tonumber(s:match("(%d+)%s*gold")) or 0)*10000
        +(tonumber(s:match("(%d+)%s*silver")) or 0)*100
        +(tonumber(s:match("(%d+)%s*copper")) or 0)
end
A.lootMoney=money
-- A stack can be reported by chat, cleared slots and the bag comparison.
-- Keep the streams separate and book a collected stack only once.
local function credit(row,slot,n)
    if n<=0 then return end
    if slot.coin then
        local today=date("%Y-%m-%d",time())
        if row.coinDay~=today then
            row.dayCopper=(not row.coinDay and row.opened and date("%Y-%m-%d",row.opened)==today) and row.copper or 0
            row.coinDay=today
        end
        row.dayCopper=row.dayCopper+n
        row.copper=row.copper+n
    else
        local k=tostring(slot.id or slot.name)
        local item=row.items[k] or {id=slot.id,name=slot.name,qty=0}
        item.qty=item.qty+n
        row.items[k]=item
        if slot.id then A.rememberItem(slot.id,slot.name) end
    end
    A.Options.RefreshBoxGuide()
end
local function receipt(s,slot,n,method)
    local key=slot.coin and "money" or tostring(slot.id or slot.name)
    s.totals=s.totals or {}
    local v=s.totals[key] or {chat=0,cleared=0,booked=0,slot=slot}
    s.totals[key]=v
    if method=="observed" then
        -- Inventory changes are absolute differences from the same snapshot.
        v.observed=math.max(v.observed or 0,n)
    else
        v[method]=v[method]+n
    end
    if s.bagRow then
        local amount=math.max(v.chat,v.cleared,v.observed or 0)
        credit(s.bagRow,v.slot,amount-v.booked)
        v.booked=amount
    end
end
local function cleared(s,slot)
    for _,e in ipairs(slot.entries) do
        -- In a party another player can clear a world slot.
        if e.row.kind=="Bag" or not IsInGroup() then
            if e.row==s.bagRow then receipt(s,slot,e.amount,"cleared")
            else credit(e.row,slot,e.amount) end
            e.amount=0
        end
    end
end
local function attach(s,slot,ref,amount)
    local row=record(ref,"open")
    if not row then s.conflict=true return end
    s.records[row]=true
    slot.entries[#slot.entries+1]={row=row,amount=amount}
    if row.kind=="Bag" and not slot.ambiguous and not s.conflict then
        if s.bagRow and s.bagRow~=row then s.conflict=true else s.bagRow=row end
    end
end
resolveBag=function(s)
    if not s.ref or s.conflict or s.fromItem==false or A.trade then return end
    -- An open click is only intent. Require an item loot window, the exact
    -- source, or disappearance plus a loot event for clients missing the flag.
    if not (s.bagRow or s.fromItem or (s.removedAt and (s.sawLoot or s.totals))) then return end
    if not s.bagRow then
        s.bagRow=record(s.ref,"open")
        if not s.bagRow then s.conflict=true return end
        s.records[s.bagRow]=true
    end
    local allSeen=s.maxSlot>0
    for i=1,s.maxSlot do
        local slot=s.slots[i]
        if not slot then allSeen=false
        elseif #slot.entries==0 and not slot.ambiguous then
            attach(s,slot,s.ref,slot.amount)
            if slot.cleared then cleared(s,slot) end
        end
        -- READY can be the only event with slot data. A consumed box and
        -- its snapshot suffice when OPENED is absent and no source conflicts.
        if slot and s.autoLoot and s.removedAt and not slot.cleared then
            slot.cleared=true
            cleared(s,slot)
        end
        if slot and not slot.cleared then allSeen=false end
    end
    if s.closed and allSeen and not s.bagRow.lootCoverageUnknown then
        s.bagRow.fullyLooted=true
        s.bagRow.emptied=true
    end
    for _,v in pairs(s.totals or {}) do receipt(s,v.slot,0,"chat") end
end

-- A complete slot list limits the snapshot fallback to items in that box.
-- A later bag update may include another item or a separate payment.
local function mayBeLoot(s,v)
    if s.maxSlot==0 then return true end
    for i=1,s.maxSlot do
        local slot=s.slots[i]
        if not slot then return true end
        if v.coin and slot.coin then return true end
        if not v.coin and not slot.coin and (slot.id==v.id or slot.name==v.name) then return true end
    end
    return false
end
reconcileBag=function(s)
    resolveBag(s)
    if not s.before or s.conflict then return end
    local gains=A.checkBagChanges(s)
    if not gains then return end
    for _,v in ipairs(gains) do
        local key=v.coin and "money" or tostring(v.id)
        local totals=s.totals or {}
        local known=totals[key] or (v.name and totals[v.name])
        -- Normal loot receipts are preferable to the fallback. A second
        -- observation can complete a split bag update but never count it twice.
        if mayBeLoot(s,v) and (not known or (known.chat==0 and known.cleared==0)) then
            receipt(s,v,v.amount,"observed")
        end
    end
    resolveBag(s)
end
A.register("PLAYER_MONEY",function()
    if pending and pending.removedAt and pending.before then reconcileBag(pending) end
end)
for _,event in ipairs({"MERCHANT_SHOW","MAIL_SHOW","BANKFRAME_OPENED","GUILDBANKFRAME_OPENED",
        "AUCTION_HOUSE_SHOW","QUEST_TURNED_IN","PLAYER_ENTERING_WORLD"}) do
    A.register(event,function()
        if pending then pending.before=nil end
    end)
end

local function lootNPC(s)
    local npc=unitGuid("npc")
    if s.ref and npc and npc==unitGuid("player") then return end
    return npc
end
local function sourcesFor(i,s)
    local src=GetLootSourceInfo and {GetLootSourceInfo(i)} or {}
    if not A.text(src[1]) or (s.ref and #src<=2 and src[1]==unitGuid("player")) then
        local npc=lootNPC(s)
        src=npc and {npc,1} or {}
    end
    return src
end
local function openLoot(confirmed,autoLoot,fromItem)
    if discardWindow or A.trade or not GetNumLootItems or not GetLootSlotInfo then return end
    if not window then
        window=(fresh(pending,4) and not pending.closed and pending) or {slots={},records={},maxSlot=0}
        window.hint=window.ref or fresh(expected,4) and expected or fresh(recentOpen,4) and recentOpen or cast and cast.ref or worldTarget()
        closedWindow=nil
    end
    local s=window
    s.sawLoot=true
    if not A.IsSecret(autoLoot) and autoLoot~=nil then s.autoLoot=autoLoot end
    if confirmed and not A.IsSecret(fromItem) then s.fromItem=fromItem end
    if s.fromItem==false and s.ref then s.conflict=true end
    local n=GetNumLootItems()
    s.maxSlot=math.max(s.maxSlot,n)
    for i=1,n do
        local slot=s.slots[i]
        -- READY may have no GUID, then OPENED can supply it. Keep the original
        -- description if Auto Loot has already emptied this slot.
        if not slot or #slot.entries==0 then
            local _,raw,qty,_,_,_,_,_,_,coin=GetLootSlotInfo(i)
            local name=A.text(raw)
            local kind=GetLootSlotType and GetLootSlotType(i)
            local cash=coin==true or kind==2
            local link=GetLootSlotLink and A.text(GetLootSlotLink(i))
            local itemID=link and tonumber(link:match("item:(%d+)"))
            if name and (cash or itemID or kind==1) then
                slot=slot or {entries={}}
                slot.name,slot.id,slot.coin=name,itemID or slot.id,cash
                slot.amount=cash and money(name) or (qty or 1)
                s.slots[i]=slot
                local sources=sourcesFor(i,s)
                slot.ambiguous=#sources>2
                for j=1,#sources,2 do
                    local guid=A.text(sources[j])
                    local ref=asRef(guid,s.hint)
                    if not ref or slot.ambiguous or (s.ref and
                        (ref.kind~="Bag" or identity(ref)~=identity(s.ref))) then
                        s.conflict=true
                    end
                    if ref then
                        -- One money source uses the native coin text. Never
                        -- divide an ambiguous stack of coins between sources.
                        local amount=slot.amount
                        if slot.ambiguous then amount=cash and 0 or math.min(amount,tonumber(sources[j+1]) or 0) end
                        attach(s,slot,ref,amount)
                    end
                end
                if slot.cleared then cleared(s,slot) end
            end
        end
    end
    if confirmed and n==0 and not next(s.records) then
        local npc=lootNPC(s)
        local ref=asRef(npc,s.hint)
        if npc and s.ref and (not ref or ref.kind~="Bag" or identity(ref)~=identity(s.ref)) then s.conflict=true end
        if ref then
            local row=record(ref,"open")
            if not row then s.conflict=true return end
            s.records[row]=true
            if row.kind=="Bag" then s.bagRow=row end
        end
    end
    resolveBag(s)
end
A.register("LOOT_READY",function(autoLoot) openLoot(false,autoLoot) end)
A.register("LOOT_OPENED",function(autoLoot,fromItem) openLoot(true,autoLoot,fromItem) end)
A.register("LOOT_SLOT_CLEARED",function(i)
    local slot=window and window.slots[i]
    if not slot or slot.cleared then return end
    slot.cleared=true
    cleared(window,slot)
end)
local function personalLoot(itemID,count,cash,name,lineID)
    if A.trade or discardWindow or count<=0 then return end
    local session=window or (closedWindow and GetTime()-closedWindow.closed<1 and closedWindow)
        or (fresh(pending,4) and not pending.closed and pending)
    if not session then return end
    if session==pending and not window and session.removedAt and GetTime()-session.removedAt>=1 then return end
    if not A.IsSecret(lineID) and lineID and lineID~=0 then
        session.lines=session.lines or {}
        if session.lines[lineID] then return end
        session.lines[lineID]=true
    end
    if (session.ref or session.bagRow) and not session.conflict then
        if cash and name=="group" then session.sharedMoney=true return end
        local slot={id=itemID,name=name,coin=cash}
        if not cash then
            for _,v in pairs(session.slots) do
                if not v.id and not v.coin and v.name==name then
                    -- The item link can reach chat after its slot is cleared.
                    -- Keep the same receipt and enrich it with the real ID.
                    local totals=session.totals
                    if totals and totals[name] and not totals[tostring(itemID)] then
                        totals[tostring(itemID)],totals[name]=totals[name],nil
                        local items=session.bagRow and session.bagRow.items
                        if items and items[name] then
                            local k=tostring(itemID)
                            local item=items[k] or {id=itemID,name=name,qty=0}
                            item.qty=item.qty+items[name].qty
                            items[k],items[name]=item,nil
                            A.rememberItem(itemID,name)
                            A.Options.RefreshBoxGuide()
                        end
                    end
                    v.id=itemID
                end
            end
        end
        receipt(session,slot,count,"chat")
        resolveBag(session)
        return
    end
    if not IsInGroup() then return end
    -- Group chat reports who received loot but cannot identify which source
    -- supplied identical items from several corpses or containers.
    local origin
    for _,slot in pairs(session.slots) do
        if slot.coin==cash and (cash or slot.id==itemID) then
            if slot.ambiguous or #slot.entries~=1 then return end
            local row=slot.entries[1].row
            if origin and origin~=row then return end
            origin=row
        end
    end
    for i=1,session.maxSlot do
        local slot=session.slots[i]
        if count<=0 then break end
        if slot and slot.coin==cash and (cash or itemID==slot.id) then
            for _,e in ipairs(slot.entries) do
                if e.row.kind=="World" and e.amount>0 then
                    local n=math.min(count,e.amount)
                    credit(e.row,slot,n) e.amount=e.amount-n count=count-n
                end
            end
        end
    end
end
A.register("CHAT_MSG_LOOT",function(msg,...)
    if not A.text(msg) then return end
    msg=msg:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    if not (msg:match("^You receive loot:") or msg:match("^You receive item:")) then return end
    local id=tonumber(msg:match("item:(%d+)"))
    if id then
        local name=msg:match("%[(.-)%]") or ("Item "..id)
        personalLoot(id,tonumber(msg:match("x%s*(%d+)%.?%s*$")) or 1,false,name,select(10,...))
    end
end)
A.register("CHAT_MSG_MONEY",function(msg,...)
    if not A.text(msg) then return end
    msg=msg:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    if msg:match("^You loot") or msg:match("^Your share") then
        personalLoot(nil,money(msg),true,msg:match("^Your share") and "group" or nil,select(10,...))
    end
end)
A.register("LOOT_CLOSED",function()
    if window then
        local source,complete,covered=nil,true,window.maxSlot>0
        for i=1,window.maxSlot do
            local slot=window.slots[i]
            if not slot or #slot.entries~=1 or slot.ambiguous then covered=false
            else
                local row=slot.entries[1].row
                if source and source~=row then covered=false end
                source=row
                if not slot.cleared then complete=false end
            end
        end
        if covered and source and complete then source.emptied=true end
        for row in pairs(window.records) do
            if not covered or (row.kind=="World" and IsInGroup()) then
                row.lootCoverageUnknown=true
                row.fullyLooted=nil
            elseif not row.lootCoverageUnknown then
                row.fullyLooted=complete
            end
        end
        window.closed=GetTime()
        closedWindow=window
    end
    discardWindow=nil
    window=nil expected=nil recentOpen=nil cast=nil
end)
A.register("TRADE_SHOW",function() pending=nil expected=nil recentOpen=nil cast=nil closedWindow=nil end)

function A.resetPersonalHistory()
    discardWindow=window~=nil
    pending=nil
    byGUID,bags,previousBags={},{},{}
    expected,cast,recentOpen,window,closedWindow=nil,nil,nil,nil,nil
    if A.bags then A.bags() end
end
function A.startPersonal()
    for _,row in ipairs(A.db.personalBoxes) do if row.guid then byGUID[row.guid]=row end end
    -- Retry item metadata that was still loading when the player logged out.
    for id,item in pairs(A.db.history.items) do
        if item.quality==nil or not item.class then A.rememberItem(id,item.name) end
    end
    if hooksecurefunc then
        local function used(bag,slot)
            if type(bag)~="number" or type(slot)~="number" or bag<0 or bag>(NUM_BAG_SLOTS or 4) then return end
            -- This post-hook runs after /use. Auto Loot may already have
            -- emptied the slot captured by our secure button's PreClick.
            if fresh(pending,.15) and pending.ref.bag==bag and pending.ref.slot==slot then return end
            local ref=A.bagContainer(bag,slot)
            if ref then A.expectBag(bags[identity(ref)] or ref) else expected=nil pending=nil closedWindow=nil end
        end
        if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container,"UseContainerItem",used)
        elseif UseContainerItem then hooksecurefunc("UseContainerItem",used) end
    end
end
-- Both item lists rank by total quantity, independently of the source count.
function A.countDrops(counts,row)
    for _,item in pairs(row.items or {}) do
        local meta=A.db.history.items[item.id]
        local name=meta and meta.name or item.name or "Unknown item"
        if (item.qty or 0)>0 then counts[name]=(counts[name] or 0)+item.qty end
    end
end
function A.showDrops(lines,counts)
    local names={}
    for name in pairs(counts) do names[#names+1]=name end
    if #names==0 then return end
    table.sort(names,function(a,b)
        if counts[a]~=counts[b] then return counts[a]>counts[b] end
        return a<b
    end)
    lines[#lines+1]="\n"..A.UI.AccentText("Top 25 items   ·   All time")
    for i=1,math.min(25,#names) do
        local name=names[i]
        lines[#lines+1]=counts[name].." x "..name
    end
end
function A.personalReport()
    local today=date("%Y-%m-%d",time())
    local function sameDay(at) return type(at)=="number" and date("%Y-%m-%d",at)==today end
    local function totals() return {Bag={0,0,0},World={0,0,0}} end
    local day,all=totals(),totals()
    local items,containers,feet={},{},{}
    for _,box in ipairs(A.footlockers) do feet[box.name]={0,0,0} end
    for _,r in ipairs(A.db.personalBoxes) do
        local name=A.personalLabel(r.kind,r.id,r.name)
        if name and all[r.kind] then
            local foot=r.kind=="World" and name:lower():find("footlocker",1,true)
            local bucket=foot and feet or containers
            local label=foot and name or name.." ("..r.kind..")"
            local c=bucket[label] or {0,0,0}
            bucket[label]=c
            local t,d=all[r.kind],day[r.kind]
            if r.unlocked then t[1]=t[1]+1 c[1]=c[1]+1 end
            if A.wasOpened(r) then t[2]=t[2]+1 c[2]=c[2]+1 end
            local copper=r.copper or 0
            t[3]=t[3]+copper c[3]=c[3]+copper
            if sameDay(r.unlocked) then d[1]=d[1]+1 end
            if sameDay(r.opened) then d[2]=d[2]+1 end
            if r.coinDay==today then d[3]=d[3]+(r.dayCopper or 0)
            elseif not r.coinDay and sameDay(r.opened) then d[3]=d[3]+copper end
            A.countDrops(items,r)
        end
    end
    local lines={}
    local function row(label,x)
        lines[#lines+1]=("%s   %d unlocked · %d opened · %s looted"):format(label,x[1],x[2],A.money(x[3]))
    end
    local function summary(label,t)
        lines[#lines+1]=A.UI.AccentText(label)
        local b,w=t.Bag,t.World
        row("Total",{b[1]+w[1],b[2]+w[2],b[3]+w[3]})
        row("Bag containers",b)
        row("World containers",w)
    end
    summary("Today",day)
    summary("\nAll time",all)
    local function details(title,group)
        local names={}
        for name in pairs(group) do names[#names+1]=name end
        if #names==0 then return end
        table.sort(names)
        lines[#lines+1]="\n"..title.."   ·   All time"
        for _,name in ipairs(names) do row(name,group[name]) end
    end
    details("World footlockers",feet)
    details("By container",containers)
    A.showDrops(lines,items)
    return table.concat(lines,"\n")
end
