-- Mail orders are independent of live invitations and the trade time window.
-- Persist only collected boxes, sender and collected tips. Never read a body.
local _,A=...
local M={}
A.mail=M
local db,inventory,letters,mailOpen,arrivals,departures,bindings
local staged,outgoing,confirmed,settleSend,sync
local MATCH_SECONDS=12
local SEND_SECONDS=5
-- Session-only evidence. A saved missing flag cannot establish a return.
local seenInMailbox,attachedAt
local function key(s)
    if not A.text(s) then return end
    return A.identity.Key((s:gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," ")))
end
local function slot(r) return r.bag..":"..r.slot end
local function kind(r) return r.id or r.name end
local function same(a,b) return kind(a)==kind(b) end
local function add(t,x) t[#t+1]=x end
local function indexof(list,entry)
    for i,v in ipairs(list) do if v==entry then return i end end
end
local function remove(list,entry)
    local n=indexof(list,entry)
    if n then table.remove(list,n) end
end
function M.init()
    A.db.mail=A.db.mail or {pending={},orders={}}
    db=A.db.mail
    inventory,letters,arrivals,departures,bindings={},{},{},{},{}
    mailOpen,staged,outgoing=nil,nil,nil
    seenInMailbox,attachedAt=nil,nil
    M.db=db
    confirmed=nil
    -- An older profile can have picked boxes that never made it into Sales.
    -- Reunite open orders for the same address. Keep completed visits distinct.
    local together={}
    for i=#db.orders,1,-1 do
        local o=db.orders[i]
        o.key=key(o.name) or o.key
        local prior=together[o.key]
        if prior and not (prior.jobID and o.jobID and prior.jobID~=o.jobID) then
            local seen={}
            for _,u in ipairs(prior.units) do if u.guid then seen[u.guid]=true end end
            for _,u in ipairs(o.units) do if not u.guid or not seen[u.guid] then add(prior.units,u) end end
            prior.at=math.min(prior.at or time(),o.at or time())
            prior.tip=(prior.tip or 0)+(o.tip or 0)
            prior.jobID=prior.jobID or o.jobID
            table.remove(db.orders,i)
        else together[o.key]=o end
    end
    for i=#db.orders,1,-1 do sync(db.orders[i],true) end
end
local function update()
    if A.Options and A.Options.RefreshBusiness then A.Options.RefreshBusiness() end
    if M.redraw then M.redraw() end
end
function M.counts(o)
    local picked,returned=0,0
    for _,u in ipairs(o.units) do
        if u.picked then picked=picked+1 end
        if u.returned then returned=returned+1 end
    end
    return picked,returned,#o.units-picked,picked-returned
end
function M.summary()
    local jobs,boxes,gold,active,locked,ready=0,0,0,0,0,0
    for _,j in ipairs(A.db.jobs) do
        if j.source=="mail" then
            jobs=jobs+1 boxes=boxes+j.boxes gold=gold+j.tip
            if j.mailStatus and j.mailStatus~="returned" then active=active+1 end
        end
    end
    for _,o in ipairs(db.orders) do
        local _,_,l,r=M.counts(o)
        locked=locked+l ready=ready+r
    end
    return ("\n%s\n%d jobs   ·   %d active   ·   %d returned   ·   %s tips\n%d boxes unlocked   ·   %d to unlock   ·   %d to return\n%d letters to review   ·   Average per job   %s"):format(
        A.UI.AccentText("Mail orders"),jobs,active,jobs-active,A.money(gold),boxes,locked,ready,#db.pending,A.money(jobs>0 and math.floor(gold/jobs) or 0))
end
local function orderFor(k)
    for _,j in ipairs(db.orders) do if j.key==k then return j end end
end
-- One persistent sale from first pick to final return. Store only IDs in the
-- order. SavedVariables does not preserve shared Lua table references.
sync=function(o,restoring)
    if not o or not indexof(db.orders,o) then return end
    local picked,returned,locked=M.counts(o)
    if picked==0 then return end
    local done=returned==#o.units
    for _,l in ipairs(db.pending) do if l.key==o.key then done=false end end
    local j=o.jobID and A.history.job(o.jobID)
    if not j then
        j={id=A.history.id("job"),name=o.name,key=o.key,source="mail",acquisition="mail",
            first=time(),last=0,received=o.at,zone=A.zone(),boxes=0,tip=0,trades={}}
        o.jobID=j.id
        add(A.db.jobs,j)
        A.history.mailJob(j)
    end
    local tracked={}
    for _,t in ipairs(j.trades) do tracked[t.id]=t end
    for _,u in ipairs(o.units) do
        if u.picked then
            local t=tracked[u.tradeID]
            if not t then
                t={id=A.history.id("trade"),at=u.picked,pickedAt=u.picked,rank=u.rank,
                    zone=u.pickZone or j.zone,rogueLevel=u.pickLevel,shopOpen=false,tip=0,
                    box={id=u.id,name=u.name,need=u.need}}
                add(j.trades,t)
                u.tradeID=t.id
                if not restoring then A.session[t]=true end
            end
            j.first=math.min(j.first,u.picked)
            j.last=math.max(j.last,u.returned or u.picked)
        end
    end
    j.boxes=picked j.tip=o.tip or 0
    j.trades[1].tip=j.tip
    j.mailReturned=returned j.mailTotal=#o.units
    j.mailStatus=done and "returned" or returned>0 and "partially_returned" or locked>0 and "unlocking" or "awaiting_return"
    if done then
        remove(db.orders,o)
        if not restoring then
            A.print(("Mail returned to %s. %d %s, %s in tips."):format(
                j.name,j.boxes,j.boxes==1 and "box" or "boxes",A.money(j.tip)))
        end
    end
    A.dayGold=nil
    if not restoring then
        if A.moreRecent(j,A.lastReceipt) then A.lastReceipt=j end
        A.refresh()
        A.Options.RefreshBoxGuide()
        if A.refreshMailReceipt then A.refreshMailReceipt(j) end
    end
end

-- Match a concrete instance by GUID. A manually chosen slot only lasts while
-- that item is present in this session. Never assume a bag slot survives login.
local function matches(u,r)
    if u.returned or not same(u,r) then return false end
    if u.guid then return u.guid==r.guid end
    return bindings[u]==slot(r)
end
local function assigned(r)
    for _,o in ipairs(db.orders) do
        for _,u in ipairs(o.units) do if matches(u,r) then return u,o end end
    end
end
function M.hasWork() return #db.pending>0 or #db.orders>0 end
function M.canPick(r)
    if not r or not r.locked or #db.pending>0 then return false end
    local u=assigned(r)
    return u and not u.review and not u.missing and not u.picked and not u.returned
end
function M.actionText()
    if #db.pending>0 then return "Review mail" end
    local count=0
    for _,o in ipairs(db.orders) do
        local _,_,locked,ready=M.counts(o)
        if locked>0 then return "Review mail" end
        count=count+ready
    end
    return "Return mail ("..count..")"
end
function M.candidates(u)
    local out={}
    for _,r in ipairs(inventory) do
        if same(r,u) and not assigned(r) then add(out,r) end
    end
    return out
end
function M.bind(u,r)
    if not indexof(inventory,r) or not same(u,r) or assigned(r) or u.returned then return end
    u.guid=r.guid
    bindings[u]=not r.guid and slot(r) or nil
    u.suggested=nil u.missing=nil
    u.review=nil
    if r.locked==false and not u.picked then u.checkPick=true end
    update()
    return true
end
function M.protect(r)
    if not db or not r or r.kind~="Bag" then return false end
    for _,l in ipairs(db.pending) do
        for _,u in ipairs(l.units) do if same(u,r) then return true end end
    end
    for _,o in ipairs(db.orders) do
        for _,u in ipairs(o.units) do
            if not u.returned and same(u,r) then
                if not u.guid or not r.guid or u.guid==r.guid or u.review or u.missing then return true end
            end
        end
    end
    -- A container update can arrive before the inbox update.
    for _,v in ipairs(arrivals or {}) do
        if same(v.ref,r) and GetTime()-v.seen<=MATCH_SECONDS then return true end
    end
    return false
end
function M.picked(u)
    if u and not u.picked and not u.returned then
        u.picked=time() u.rank=A.skill() u.checkPick=nil
        u.pickZone=A.zone() u.pickLevel=A.history.playerLevel()
        for _,o in ipairs(db.orders) do if indexof(o.units,u) then sync(o) break end end
        update()
    end
end
function M.unlocked(ref)
    local u=assigned(ref)
    if u then M.picked(u) end
end
function M.returnAll(o)
    if not indexof(db.orders,o) then return end
    for _,u in ipairs(o.units) do
        if u.picked and not u.returned then
            u.returned=time() bindings[u]=nil
        end
    end
    sync(o)
    update()
end
-- When every possible copy belongs to this same letter, there is no
-- personal copy to confuse with it. Otherwise require the slot confirmation.
local function bindBatch(l)
    local byType={}
    for _,u in ipairs(l.units) do
        if u.review then
            local k=kind(u)
            byType[k]=byType[k] or {}
            add(byType[k],u)
        end
    end
    for _,units in pairs(byType) do
        local options=M.candidates(units[1])
        local safe=#units==#options and #units>1
        for _,r in ipairs(options) do if not r.guid or not r.locked then safe=false end end
        if safe then
            for i,u in ipairs(units) do
                u.guid=options[i].guid
                u.review=nil u.suggested=nil
            end
        end
    end
end
local function transfer(l,o)
    for _,u in ipairs(l.units) do add(o.units,u) end
    l.units={}
    o.tip=o.tip+l.money
    l.money=0
end
function M.choose(l,customer)
    if not indexof(db.pending,l) then return end
    remove(db.pending,l)
    local o=orderFor(l.key)
    if customer then
        if not o then
            o={key=l.key,name=l.name,at=l.at,tip=0,units={}}
            add(db.orders,o)
        end
        l.choice="customer"
        bindBatch(l)
        transfer(l,o)
    else
        l.choice="personal"
        l.units={} l.money=0
    end
    if o then sync(o) end
    update()
    A.bags()
end
local function wasCollected(l)
    if l.choice=="personal" then return end
    if l.choice=="customer" then
        local o=orderFor(l.key)
        if o then transfer(l,o) sync(o) update() return end
        l.choice=nil
    end
    if #l.units>0 and not indexof(db.pending,l) then add(db.pending,l) end
    update()
end
-- A mail attachment has an item type but no dependable, client-wide instance
-- ID. Require both an attachment removal and a corresponding bag addition.
local function pair()
    for i=#departures,1,-1 do
        local e=departures[i]
        if GetTime()-e.seen>MATCH_SECONDS then table.remove(departures,i)
        else
            for n,a in ipairs(arrivals) do
                if same(a.ref,e.box) and GetTime()-a.seen<=MATCH_SECONDS then
                    table.remove(arrivals,n)
                    table.remove(departures,i)
                    local r,l=a.ref,e.letter
                    if l.choice~="personal" then
                        local copies=0
                        for _,v in ipairs(inventory) do if same(v,r) then copies=copies+1 end end
                        local unique=r.guid and copies==1 and not assigned(r)
                        local u={name=r.name,id=r.id,need=r.need,received=time(),
                            guid=unique and r.guid or nil,review=not unique or nil,
                            suggested=not unique and slot(r) or nil}
                        add(l.units,u)
                        wasCollected(l)
                        if M.show then M.show(false) end
                    end
                    break
                end
            end
        end
    end
end
local function counts(list)
    local t={}
    for _,v in ipairs(list) do
        local k=kind(v) t[k]=(t[k] or 0)+1
    end
    return t
end
function M.inventory(list)
    local old=inventory
    inventory=list
    if mailOpen or #departures>0 then
        local before,after=counts(old),counts(list)
        local known={}
        for _,r in ipairs(old) do known[r.guid or slot(r)]=kind(r) end
        for _,r in ipairs(list) do
            local k=kind(r)
            if after[k]>(before[k] or 0) and known[r.guid or slot(r)]~=k then
                after[k]=after[k]-1
                if r.locked~=false then add(arrivals,{ref=r,seen=GetTime()}) end
            end
        end
        for i=#arrivals,1,-1 do if GetTime()-arrivals[i].seen>MATCH_SECONDS then table.remove(arrivals,i) end end
        pair()
    end
    for _,o in ipairs(db.orders) do
        for _,u in ipairs(o.units) do
            if not u.returned then
                local found
                for _,r in ipairs(list) do if matches(u,r) then found=r break end end
                if seenInMailbox then
                    if found then seenInMailbox[u]=true
                    elseif seenInMailbox[u]==true then seenInMailbox[u]=GetTime() end
                end
                u.missing=not found or nil
                if not found then
                    bindings[u]=nil
                    if not u.guid then u.review=true end
                elseif not u.picked and found.locked==false then
                    for _,prior in ipairs(old) do
                        if matches(u,prior) and prior.locked==true and not A.trade then M.picked(u) break end
                    end
                end
            end
        end
    end
    if confirmed then settleSend() end
    if M.redraw then M.redraw() end
end

-- An inbox index is transient. Pair unchanged letters first so removing a
-- letter at the top does not turn every later attachment into a new pickup.
local function attachments(index)
    local out={}
    for i=1,ATTACHMENTS_MAX_RECEIVE or 16 do
        local name,id=GetInboxItem(index,i)
        if not A.IsSecret(name,id) and (name or id) then
            local link=GetInboxItemLink and A.text(GetInboxItemLink(index,i))
            local box=A.box(A.text(name),link or (type(id)=="number" and A.catalogName(id) and ("item:"..id) or nil))
            if box then add(out,box) end
        end
    end
    return out
end
local function readInbox()
    if not GetInboxNumItems or not GetInboxHeaderInfo or not GetInboxItem then return {} end
    local out={}
    for i=1,(GetInboxNumItems() or 0) do
        local _,_,name,subject,gold,cod,_,has,_,returned,_,_,gm=GetInboxHeaderInfo(i)
        if not A.IsSecret(name,subject,gold,cod,has,returned,gm) and A.text(name) and key(name)
            and not returned and not gm and (cod or 0)==0 and (has or (gold or 0)>0) then
            local boxes=has and attachments(i) or {}
            if #boxes>0 or (gold or 0)>0 then
                local sig=key(name).."\n"..(subject or "")
                local ids={}
                for _,b in ipairs(boxes) do add(ids,tostring(kind(b))) end
                table.sort(ids)
                add(out,{index=i,name=name,sig=sig,gold=gold or 0,boxes=boxes,
                    signature=sig.."\n"..(gold or 0).."/"..table.concat(ids,",")})
            end
        end
    end
    return out
end
local function newLetter(r)
    return {name=r.name,key=key(r.name),units={},at=time(),money=0}
end
local function observe(old,new)
    if not old.letter then return end
    local l=old.letter
    local left=counts(new and new.boxes or {})
    for _,b in ipairs(old.boxes) do
        local k=kind(b)
        if (left[k] or 0)>0 then left[k]=left[k]-1
        else add(departures,{box=b,letter=l,seen=GetTime()}) end
    end
    -- An attachment disappearing by itself is not evidence of a payment.
    -- Require a collect-money or collect-all action plus the inbox change.
    if old.gold>0 and (not new or new.gold==0) and old.takeGold and GetTime()-old.takeGold<12 then
        l.money=l.money+old.gold
        wasCollected(l)
    end
end
local function refreshInbox()
    if not mailOpen then return end
    local incoming=readInbox()
    local used={}
    for _,r in ipairs(incoming) do
        -- Two letters can contain the same type, subject and amount. Match
        -- a still-untouched letter before one whose money was just collected.
        local match
        for _,old in ipairs(letters) do
            if not used[old] and r.signature==old.signature then
                match=old
                if not old.takeGold then break end
            end
        end
        if match then
            used[match]=true r.matched=true r.letter=match.letter r.takeGold=match.takeGold
        end
    end
    for _,r in ipairs(incoming) do
        if not r.matched then
            for _,old in ipairs(letters) do
                if not used[old] and r.sig==old.sig and r.gold<=old.gold and #r.boxes<=#old.boxes then
                    used[old]=true r.letter=old.letter r.takeGold=old.takeGold
                    observe(old,r)
                    break
                end
            end
            if #r.boxes>0 and not r.letter then r.letter=newLetter(r) end
        end
    end
    for _,old in ipairs(letters) do if not used[old] then observe(old,nil) end end
    letters=incoming
    pair()
end
local function moneyAction(i)
    if mailOpen then
        for _,l in ipairs(letters) do if l.index==i then l.takeGold=GetTime() end end
    end
end

-- A new outgoing letter works just like a reply. Capture the destination
-- and item types before the composer clears. Commit only on send success
-- and disappearance of the corresponding picked items from inventory.
local function draft()
    local boxes={}
    for i=1,ATTACHMENTS_MAX_SEND or 12 do
        local name,id
        if GetSendMailItem then name,id=GetSendMailItem(i) end
        local link=GetSendMailItemLink and A.text(GetSendMailItemLink(i))
        if not A.IsSecret(name,id) and (name or link) then
            local b=A.box(A.text(name),link or (type(id)=="number" and A.catalogName(id) and ("item:"..id) or nil))
            if b then add(boxes,b) end
        end
    end
    return boxes
end
local function sentTo(recipient)
    local k=key(recipient)
    local o=k and mailOpen and orderFor(k)
    if not o then outgoing=nil return end
    local boxes=draft()
    if #boxes==0 then boxes=staged end
    if not boxes or #boxes==0 then
        if outgoing and outgoing.order~=o then outgoing=nil end
        return
    end
    local eligible,now={},GetTime()
    for _,u in ipairs(o.units) do
        -- Bag removal can precede the composer event, or follow send success.
        -- Keep evidence for as long as that attachment stays in the draft.
        local seen=seenInMailbox[u]
        if u.picked and not u.returned and seen and
            (seen==true or (attachedAt[kind(u)] or now)-seen<=SEND_SECONDS) then
            eligible[u]=true
        end
    end
    outgoing={order=o,counts=counts(boxes),eligible=eligible,at=now}
end
local function preSend()
    outgoing=nil
    if SendMailNameEditBox and SendMailNameEditBox.GetText then sentTo(SendMailNameEditBox:GetText()) end
end
local hookedButton
local function watchComposer()
    if SendMailMailButton and SendMailMailButton~=hookedButton and SendMailMailButton.HookScript then
        hookedButton=SendMailMailButton
        hookedButton:HookScript("PreClick",preSend)
    end
end
settleSend=function()
    local sent=confirmed
    if not sent then return end
    if GetTime()-sent.at>SEND_SECONDS or not indexof(db.orders,sent.order) then confirmed=nil return end
    local changed=false
    for _,u in ipairs(sent.order.units) do
        local k=kind(u)
        if sent.eligible[u] and (sent.counts[k] or 0)>0 and not u.returned and u.missing then
            u.returned=time() bindings[u]=nil
            sent.counts[k]=sent.counts[k]-1
            changed=true
        end
    end
    if changed then sync(sent.order) update() end
    for _,n in pairs(sent.counts) do if n>0 then return end end
    confirmed=nil
end
A.register("MAIL_SEND_INFO_UPDATE",function()
    if not mailOpen then return end
    staged=draft()
    local times={}
    for _,box in ipairs(staged) do
        local k=kind(box)
        times[k]=attachedAt[k] or GetTime()
    end
    attachedAt=times
end)
local function clearDraft() outgoing,staged,attachedAt=nil,nil,{} end
A.register("MAIL_SEND_SUCCESS",function()
    local sent=outgoing
    clearDraft()
    if not sent or GetTime()-sent.at>60 then return end
    sent.at=GetTime()
    confirmed=sent
    A.bags()
    -- Bag updates can arrive after success or even after the mailbox closes.
    if confirmed==sent and C_Timer and C_Timer.After then
        for _,delay in ipairs({.3,1.2,4}) do
            C_Timer.After(delay,function()
                if confirmed==sent then A.bags() end
            end)
        end
    end
end)
A.register("MAIL_FAILED",clearDraft)
A.register("MAIL_SEND_FAILED",clearDraft)
A.register("MAIL_SHOW",function()
    clearDraft()
    seenInMailbox={}
    A.bags()
    watchComposer()
    mailOpen=true arrivals={} departures={} letters={}
    refreshInbox()
end)
A.register("MAIL_INBOX_UPDATE",function()
    if mailOpen then refreshInbox() A.bags() end
end)
A.register("MAIL_CLOSED",function()
    seenInMailbox,attachedAt=nil,nil
    mailOpen=nil letters={} arrivals={} staged=nil
    A.bags()
end)
function M.start()
    if hooksecurefunc then
        for _,f in ipairs({"TakeInboxMoney","AutoLootMailItem"}) do
            if type(_G[f])=="function" then hooksecurefunc(f,moneyAction) end
        end
        if SendMail then hooksecurefunc("SendMail",sentTo) end
    end
    if #db.pending>0 or #db.orders>0 then
        A.print("Unfinished mail orders. Type /wlp mail to review them.")
    end
end
