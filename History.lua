local _, A = ...
local H = {}
A.history = H
H.schema = 4
H.inviteSeconds=30
local pending, delivered, byIdentity, jobsByID = {}, {}, {}, {}
-- Invitation tracking also survives dismissing the card in this session.
local watching={}
local function isWhisper(r)
    return r.source=="WHISPER" or r.source=="BN"
end
local function missed(r)
    return r.shopOpen==false and isWhisper(r) and r.detection~="ad_reply"
end
-- Keep invitation evidence independent of whether a keyword customer traded.
local function missKeyword(r,at)
    if r.keywordInvite and r.outcome=="invited" and not r.job then
        r.outcome="missed"
        r.outcomeAt=at or time()
        A.Options.RefreshMarket()
    end
end
function H.outcome(r)
    if r.job then return "completed" end
    if r.keywordInvite and r.outcome=="missed" then return "missed" end
    if r.invited then return "invited" end
    if missed(r) then return "missed" end
    if r.lastFilter and (r.outcome=="pending" or r.outcome=="expired" or r.outcome=="unserved") then return "filtered" end
    return r.outcome or "unknown"
end
function H.inviteStatus(r,now)
    if not r.invited then return "none" end
    if r.acceptedAt then return "accepted" end
    if r.failedAt then return "not_accepted" end
    if not r.invitedAt or r.inviteUnknown then return "unknown" end
    if (now or time())-r.invitedAt>=H.inviteSeconds then return "not_accepted" end
    return "pending"
end

function H.id(kind)
    local counters=A.db.history.counters
    counters[kind]=(counters[kind] or 0)+1
    return counters[kind]
end

local function adopt(kind,number)
    local counters=A.db.history.counters
    counters[kind]=math.max(counters[kind] or 0,number or 0)
end

local function level()
    local v=UnitLevel and UnitLevel("player")
    if not A.IsSecret(v) and type(v)=="number" and v>0 then return v end
end
H.playerLevel=level

local latest={}
local function customer(record, observed, at)
    local data=A.db.history
    local key=record.key or observed.key
    local guid=A.text(observed.guid)
    if guid and not guid:match("^Player%-") then guid=nil end
    local c=(guid and byIdentity[guid]) or byIdentity[key]
    if c and guid and c.guid and c.guid~=guid then c=nil end
    local created=not c
    if not c then
        c={id=H.id("customer"),key=key,name=record.name or observed.name}
        data.customers[#data.customers+1]=c
    end
    if guid then c.guid=guid byIdentity[guid]=c end
    byIdentity[key]=c
    c.class=observed.class or c.class
    c.race=observed.race or c.race
    record.customerID=c.id
    local prior=latest[c.id]
    local lv=observed.level or (prior and prior.level)
    local guild=observed.guild
    if guild==nil and prior then guild=prior.guild end
    if (lv or guild~=nil) and (not prior or lv~=prior.level or guild~=prior.guild) then
        prior={id=H.id("observation"),customer=c.id,at=at,level=lv,guild=guild}
        data.observations[#data.observations+1]=prior
        latest[c.id]=prior
    end
    local hasVisitEvidence=observed.level~=nil or observed.guild~=nil
    if not record.observationID and prior and ((at==nil and hasVisitEvidence) or at==record.first) then
        record.observationID=prior.id
    end
    if created then return c end
end

-- An ad ID captures send order even when a whisper and multiple sends
-- have identical second-resolution timestamps. Zero means no preceding ad.
local adIndex={}
function H.openingAd(id)
    local opening=H.opening
    if not opening then return end
    if not id then return opening.last end
    -- An older contact keeps its original send, even across a repost or reopen.
    if opening.firstAdID and id>=opening.firstAdID then return A.db.history.ads[adIndex[id]] end
end
function H.lastAd(at)
    local ads=A.db.history.ads
    for i=#ads,1,-1 do
        if ads[i].at<=at then return ads[i] end
    end
end
local function channelPriority(ad)
    local c=ad.channel:lower():gsub("^%d+%.%s*","")
    if c=="trade" or c:match("^trade%s*%-") then return 1 end
    if c=="say" or c=="yell" then return 3 end
    return 2
end
function H.adGroup(anchor)
    local out,seen={},{}
    local ads=A.db.history.ads
    local last=adIndex[anchor]
    if not last or not ads[last] then return out end
    for i=last,1,-1 do
        local ad=ads[i]
        local age=ads[last].at-ad.at
        if age>15 then break end
        if age>=0 and not seen[ad.id] then
            seen[ad.id]=true
            out[#out+1]=ad
        end
    end
    table.sort(out,function(a,b)
        local x,y=channelPriority(a),channelPriority(b)
        if x~=y then return x<y end
        if a.at~=b.at then return a.at>b.at end
        return a.id>b.id
    end)
    return out
end
function H.adLabel(ad,utc)
    return ad.channel.." ("..date(utc and "!%H:%M:%S UTC" or "%H:%M:%S",ad.at)..")"
end
function H.adList(anchor,utc)
    local names={}
    for _,a in ipairs(H.adGroup(anchor)) do names[#names+1]=H.adLabel(a,utc) end
    return table.concat(names,"; ")
end
local function anchorAt(at)
    local ad=at and H.lastAd(at)
    return ad and ad.id or 0
end
function H.jobAds(j)
    if not H.canAttribute(j) then return {} end
    if j.adAnchor==nil then j.adAnchor=anchorAt(j.firstWhisper or j.first) end
    local options=H.adGroup(j.adAnchor)
    -- Keep a previously chosen older send visible on upgraded receipts.
    if j.adID and adIndex[j.adID] then
        for _,ad in ipairs(options) do if ad.id==j.adID then return options end end
        options[#options+1]=A.db.history.ads[adIndex[j.adID]]
    end
    return options
end

-- A customer's public Trade request takes precedence over an ad mark.
-- Store it on the job because later boxes often arrive without a queue card.
local function tradeSource(source)
    return type(source)=="string" and source:upper()=="TRADE"
end
function H.canAttribute(job)
    return job and job.source~="mail" and not job.tradeRequest and not tradeSource(job.source)
end
local function markTradeRequest(job)
    if job.adResponse or job.adID then
        -- Preserve a previous manual annotation for older saves.
        job.previousAdAttribution={id=job.adID,at=job.attributionAt,marked=job.adResponse}
    end
    job.adAnchor=0
    job.tradeRequest=true
    job.adResponse=false
    job.adID=nil
    job.attributionAt=nil
    job.acquisition="organic_request"
end

local historyTables={"customers","observations","ads","intervals","counters","items","competition","pockets"}
function H.profileProblem(h)
    if h==nil then return end
    if type(h)~="table" then return "history" end
    for _,k in ipairs(historyTables) do
        if h[k]~=nil and type(h[k])~="table" then return "history."..k end
    end
end
function H.init()
    local db=A.db
    db.history=db.history or {}
    local h=db.history
    for _,k in ipairs(historyTables) do h[k]=h[k] or {} end
    if not h.dataset then
        local guid=UnitGUID and A.text(UnitGUID("player"))
        h.dataset=table.concat({guid or A.identity.Key(A.identity.UnitAddress("player")) or "rogue",time(),math.random(1,999999999)},"/")
    end
    pending,delivered,byIdentity,jobsByID={},{},{},{}
    watching={}
    adIndex={}
    H.opening=nil
    for i,ad in ipairs(h.ads) do
        adIndex[ad.id]=i
        adopt("ad",ad.id)
    end
    for _,interval in ipairs(h.intervals) do adopt("interval",interval.id) end
    for _,c in ipairs(h.customers) do
        adopt("customer",c.id)
        byIdentity[c.key]=c
        if c.guid then byIdentity[c.guid]=c end
    end
    latest={}
    for _,o in ipairs(h.observations) do
        adopt("observation",o.id)
        latest[o.customer]=o
    end
    -- Reserve all saved IDs before numbering older trades. A later job may
    -- already own the next ID if the saved counter is missing or behind.
    local unnumbered={}
    for _,j in ipairs(db.jobs) do
        adopt("job",j.id)
        jobsByID[j.id]=j
        if j.source~="mail" and not H.canAttribute(j) then markTradeRequest(j) end
        if not j.customerID then customer(j,j,nil) end
        for _,t in ipairs(j.trades or {}) do
            if t.id then adopt("trade",t.id)
            else unnumbered[#unnumbered+1]=t end
        end
    end
    for _,t in ipairs(unnumbered) do t.id=H.id("trade") end
    for _,r in ipairs(db.requests) do
        adopt("request",r.id)
        if r.outcome=="pending" then r.outcome="unserved" end
        if H.inviteStatus(r)=="pending" then r.inviteUnknown=true end
        if r.job and jobsByID[r.job] then
            local j=jobsByID[r.job]
            j.requestID=r.id
            if not j.adAnchor and not j.firstWhisper and (r.source=="WHISPER" or r.source=="BN") then
                j.firstWhisper=r.at
            end
            if tradeSource(r.source) then markTradeRequest(j) end
            j.acquisition=j.acquisition or "organic_request"
        end
    end
    for _,r in ipairs(db.personalBoxes) do adopt("container",r.index) end
    for _,r in ipairs(db.personalBoxes) do
        if not r.index then r.index=H.id("container") end
        for _,v in pairs(r.items or {}) do
            if v.id and not h.items[v.id] then A.rememberItem(v.id,v.name) end
        end
    end
    for _,r in ipairs(h.pockets) do
        adopt("pocket",r.index)
        for _,v in pairs(r.items or {}) do
            if v.id and not h.items[v.id] then A.rememberItem(v.id,v.name) end
        end
    end
    if not h.schema then
        for _,r in ipairs(db.personalBoxes) do
            r.legacyLocation=r.zone
            if r.opened then r.lootCoverageUnknown=true end
        end
        h.legacyDaily={}
        for d,n in pairs(db.shopSeconds) do h.legacyDaily[d]=n end
    end
    h.schema=H.schema
    if h.active then
        local last=h.intervals[#h.intervals]
        if last and last.id==h.active and not last.closed then last.reason="interrupted" end
    end
    h.active=nil
end

function H.job(id) return jobsByID[id] end

local function expire(p,at,served)
    for _,r in ipairs(p.requests) do
        -- A later post can own the sale. The original invite still reached a served customer.
        if served and r.keywordInvite and not r.job then
            r.outcome="invited"
            r.outcomeAt=at
        else
            missKeyword(r,at)
        end
        if r.outcome=="pending" then
            r.outcome=(r.shopOpen and at>=p.untilTime) and "expired" or "unserved"
            r.outcomeAt=at
        end
    end
end
function H.prune(now)
    for key,p in pairs(pending) do
        if now>p.untilTime then
            local row=A.rows[key] or A.hiddenRows[key]
            if not row or A.requestExpired(row,now) then
                expire(p,p.untilTime)
                pending[key]=nil
            end
        end
    end
    for key,r in pairs(watching) do if now-r.invitedAt>900 then watching[key]=nil end end
    for id,untilTime in pairs(delivered) do if now>untilTime then delivered[id]=nil end end
end
function H.duplicate(id,now)
    if A.IsSecret(id) or type(id)~="number" or id<=0 then return false end
    if delivered[id] and delivered[id]>=now then return true end
    delivered[id]=now+30
    return false
end

function H.saveTypes(r,boxes,private)
    if not boxes or #boxes==0 then return end
    local types={}
    for _,b in ipairs(boxes) do
        local record={id=b.id,quantity=b.quantity}
        -- Bracketed whisper text can look like an unknown item name.
        if not private and not A.catalogName(b.id) then record.name=b.name record.need=b.need end
        types[#types+1]=record
    end
    r.types=types
end
function H.requested(r)
    if r.types then return r.types end
    local out={}
    for name in (r.listedBoxes or r.box or ""):gmatch("[^;]+") do
        name=name:match("^%s*(.-)%s*$")
        if name~="" and name~="Lockbox" then out[#out+1]=A.box(name) or {name=name} end
    end
    return out
end

-- A reply enriches the same pending contact, including a public-first request.
-- Keep the first send snapshot separate from the last activity deadline.
function H.contact(key,r,at,reply,quantity)
    local p=pending[key]
    if not p or p.requests[#p.requests]~=r then return end
    if not p.firstWhisper then
        p.firstWhisper=at
        local ad=reply and H.openingAd()
        p.anchor=ad and ad.id or anchorAt(at)
        p.reply=reply and p.anchor~=0 or false
        if p.reply then A.Options.RefreshMarket() end
    end
    p.quantity=quantity or p.quantity
    p.untilTime=at+900
    r.quantity=p.quantity
    r.adReply=(not p.tradeRequest and p.reply) and p.anchor or nil
    r.firstWhisper=p.firstWhisper
    r.adAnchor=p.anchor
end

function H.newRequest(key,source,at,need,detected,boxes,zone,above,away,reply,quantity)
    if A.open then H.interval(true) end
    local h=A.db.history
    local r={id=H.id("request"),source=source,at=at,shopOpen=A.open==true,rank=A.skill(),
        rogueLevel=level(),interval=h.active,need=need,detection=detected,zone=zone,
        above=above,away=away,outcome="pending"}
    if missed(r) then r.outcome="missed" end
    H.saveTypes(r,boxes,isWhisper(r))
    A.db.requests[#A.db.requests+1]=r
    A.Options.RefreshMarket()
    local p=pending[key]
    if p and at>p.untilTime then expire(p,p.untilTime) p=nil end
    if not p then p={requests={}} pending[key]=p end
    if A.open and not A.rows[key] and not A.hiddenRows[key] then
        -- A missed or ended request can still be in the matching history.
        -- Never inherit its estimate or first contact on a new board entry.
        p.firstWhisper,p.anchor,p.reply,p.quantity=nil,nil,nil,nil
    end
    if tradeSource(source) then p.tradeRequest=true end
    p.untilTime=at+900
    p.requests[#p.requests+1]=r
    if isWhisper(r) or source=="PARTY_INVITE" or p.firstWhisper then
        H.contact(key,r,at,reply,quantity)
    end
    return r
end

-- Resolve the most recent live contact for a manual invitation, even if
-- its board entry has been dismissed. Sending an invite never counts as joining.
function H.noteInvite(key,r,keywordCustomer)
    local now=time()
    local p=pending[key]
    if not r and p and p.untilTime>=now then r=p.requests[#p.requests] end
    if not r or not r.id or r.detached or r.job or r.outcome=="ignored" or r.outcome=="expired" then return end
    if r.acceptedAt then return end
    if r.invitedAt and now-r.invitedAt<=2 and not r.failedAt then return r end
    r.invited=true
    r.invitedAt=now
    r.failedAt=nil
    r.inviteUnknown=nil
    r.outcome="invited"
    r.outcomeAt=now
    if keywordCustomer then
        r.keywordInvite=true
        local created=customer(r,keywordCustomer,now)
        if created and p then p.newCustomer=created end
    end
    watching[key]=r
    A.Options.RefreshMarket()
    if p then p.untilTime=math.max(p.untilTime,now+900) end
    return r
end
function H.noteJoin(key)
    local r=watching[key]
    if not r then return end
    if time()-r.invitedAt<=900 then r.acceptedAt=time() end
    watching[key]=nil
    A.Options.RefreshMarket()
end
function H.noteInviteFailed(key)
    local r=watching[key]
    if r then
        r.failedAt=time()
        missKeyword(r,r.failedAt)
        watching[key]=nil
        A.Options.RefreshMarket()
    end
end
-- A keyword invite may have created a profile before the first sale.
-- Remove it only if this pending contact created it and nobody else uses it.
local function removeUnusedCustomer(c)
    for _,j in ipairs(A.db.jobs) do if j.customerID==c.id then return end end
    for _,r in ipairs(A.db.requests) do if r.customerID==c.id then return end end
    local h=A.db.history
    for i=#h.observations,1,-1 do
        if h.observations[i].customer==c.id then table.remove(h.observations,i) end
    end
    latest[c.id]=nil
    for k,v in pairs(byIdentity) do if v==c then byIdentity[k]=nil end end
    for i=#h.customers,1,-1 do
        if h.customers[i]==c then table.remove(h.customers,i) break end
    end
end
-- Remove only the selected request. Other requests and completed sales
-- are independent, even for a repeat customer with the same name.
function H.falsePositive(key,r)
    if not r or not r.id or r.detached or r.job then return end
    r.detached=true
    local function sameRequest(other)
        return other and not other.job and other.id==r.id
    end
    if sameRequest(watching[key]) then watching[key]=nil end
    local rows=A.db.requests
    for i=#rows,1,-1 do
        if sameRequest(rows[i]) then table.remove(rows,i) end
    end
    A.Options.RefreshMarket()
    local p=pending[key]
    if not p then return end
    local found=false
    for i=#p.requests,1,-1 do
        if sameRequest(p.requests[i]) then table.remove(p.requests,i) found=true end
    end
    if not found then return end
    if p.newCustomer and p.newCustomer.id==r.customerID then removeUnusedCustomer(p.newCustomer) end
    local last=p.requests[#p.requests]
    if not last then pending[key]=nil return end
    p.firstWhisper=last.firstWhisper
    p.anchor=last.adAnchor
    p.reply=last.adReply~=nil
    p.quantity=last.quantity
    p.untilTime=last.at+900
    p.tradeRequest=nil
    for _,other in ipairs(p.requests) do
        if tradeSource(other.source) then p.tradeRequest=true end
        if other.invitedAt then p.untilTime=math.max(p.untilTime,other.invitedAt+900) end
    end
end
function H.endRequest(r,outcome)
    if r and outcome~="completed" then missKeyword(r) end
    if r and r.id and r.outcome=="pending" then r.outcome=outcome r.outcomeAt=time() end
end
function H.link(job,t,at)
    A.Options.RefreshMarket()
    jobsByID[job.id]=job
    customer(job,t,at)
    if not (t.picked and t.box) then return end
    if tradeSource(t.source) and not (t.request and t.request.detached) then markTradeRequest(job) end
    local p=pending[t.key]
    local r=t.request
    if r and (r.detached or r.outcome=="unserved" or r.outcome=="expired") then r=nil end
    if r and r.job and r.job~=job.id then r=nil end
    if p and at<=p.untilTime then
        for i=#p.requests,1,-1 do
            local candidate=p.requests[i]
            local live=candidate.outcome=="pending" or candidate.outcome=="invited" or candidate.outcome=="missed"
            if live and (not r or not r.id or candidate.at>=r.at) then r=candidate break end
        end
    end
    -- Freeze credit on the first completed box. No later tip, box, whisper,
    -- correction or reload may reassign that visit automatically.
    if #job.trades==0 and H.canAttribute(job) then
        job.firstWhisper=r and r.firstWhisper
        job.adAnchor=(r and r.adAnchor) or anchorAt(job.first)
        if r and r.adReply and adIndex[r.adReply] and not (p and p.tradeRequest) then
            job.adResponse=true
            job.adID=r.adReply
            job.attributionAt=at
        end
    end
    if r and r.id and not r.job then
        r.job=job.id r.outcome="completed" r.outcomeAt=at
        if tradeSource(r.source) or (p and p.tradeRequest and at<=p.untilTime) then
            markTradeRequest(job)
        end
        job.requestID=r.id
        job.acquisition=job.acquisition or "organic_request"
        -- Reposts are distinct observations. A second box must never convert
        -- a second copy of the same conversation into another completed ask.
        if p then
            expire(p,at,true)
            pending[t.key]=nil
        end
    end
end

function H.interval(on,reason)
    local h=A.db.history
    local old=h.active and h.intervals[#h.intervals]
    local zone=A.zone()
    local spot=zone and A.db.spots[zone]
    local now=time()
    if old and on and old.zone==zone and old.spot==spot then old.seen=now return end
    if old then old.closed=now old.seen=now old.reason=reason or (on and "location_change" or "closed") end
    h.active=nil
    -- A zone/spot change splits the CSV interval, but never restarts the
    -- shop clock or erases earlier channels in this opening.
    if not on then H.opening=nil
    elseif not old or not H.opening then H.opening={since=now,channels={}} end
    if on then
        local id=H.id("interval")
        local r={id=id,session=old and old.session or id,opened=now,seen=now,
            zone=zone,spot=spot,level=level(),rank=A.skill()}
        h.intervals[#h.intervals+1]=r
        h.active=id
    end
end
function H.ad(channel,variant,message,destination,label)
    if A.open then H.interval(true) end
    local h=A.db.history
    local zone=A.zone()
    local ad={id=H.id("ad"),at=time(),channel=channel,variant=variant,message=message,
        zone=zone,spot=zone and A.db.spots[zone],interval=h.active,level=level(),rank=A.skill()}
    h.ads[#h.ads+1]=ad
    A.Options.RefreshMarket()
    adIndex[ad.id]=#h.ads
    if A.open and H.opening then
        -- Match the cooldown's stable destination, keeping display names out of saved ads.
        local name=(label or channel):gsub("^%d+%.%s*",""):gsub("%s+%-.*$","")
        H.opening.channels[destination or name]={label=name,ad=ad}
        H.opening.firstAdID=H.opening.firstAdID or ad.id
        H.opening.last=ad
        H.opening.suppressed=nil
    end
    return ad
end
function H.attribute(job,marked,ad)
    if not H.canAttribute(job) or jobsByID[job.id]~=job then return end
    if marked then
        local available=H.jobAds(job)
        if ad then
            local valid=false
            for _,item in ipairs(available) do if item==ad then valid=true break end end
            if not valid then return end
        else
            local index=adIndex[job.adAnchor]
            ad=index and A.db.history.ads[index]
        end
    end
    job.adResponse=marked or nil
    job.adID=marked and ad and ad.id or nil
    job.attributionAt=time()
    A.Options.RefreshMarket()
    return true
end

function H.mailJob(j)
    customer(j,j,j.first)
    jobsByID[j.id]=j
end

-- Clearing one tab never resets the shared ID sequence or deletes item
-- metadata still used by the other loot report.
function H.clear(section)
    local db=A.db
    local h=db.history
    if section=="business" then
        local retained={}
        for _,o in ipairs(db.mail.orders) do
            local j=o.jobID and H.job(o.jobID)
            if j then retained[#retained+1]=j end
        end
        db.jobs=retained db.shopSeconds={}
        h.customers,h.observations,h.intervals,h.ads,h.legacyDaily={},{},{},{},{}
        for _,r in ipairs(db.requests) do r.customerID=nil end
        latest,adIndex,byIdentity,jobsByID={},{},{},{}
        h.active=nil H.opening=nil
        A.recent,A.session={},{}
        A.lastReceipt,A.dayGold=nil,nil
        for _,j in ipairs(retained) do
            j.customerID=nil j.observationID=nil
            H.mailJob(j)
            if A.moreRecent(j,A.lastReceipt) then A.lastReceipt=j end
        end
        if A.resetTradeHistory then A.resetTradeHistory() end
        if A.open then A.clockAt=time() H.interval(true) end
    elseif section=="market" then
        -- Preserve historical request totals for Business > Shop Hours
        -- while deleting the individual request rows and their text.
        local intervals={}
        for _,v in ipairs(h.intervals) do intervals[v.id]=v end
        for _,r in ipairs(db.requests) do
            local v=intervals[r.interval]
            if v then v.clearedRequests=(v.clearedRequests or 0)+1 end
        end
        db.requests={} h.competition={}
        pending,delivered,watching={},{},{}
        A.clearRequestCards()
        if A.trade then A.trade.request=nil end
    elseif section=="boxes" then
        db.personalBoxes={}
        A.resetPersonalHistory()
    elseif section=="pockets" then
        h.pockets={}
        A.resetPocketWindow()
    else return end
    if section=="boxes" or section=="pockets" then
        local keep={}
        for _,list in ipairs({db.personalBoxes,h.pockets}) do
            for _,r in ipairs(list) do
                for _,v in pairs(r.items or {}) do if v.id then keep[v.id]=h.items[v.id] end end
            end
        end
        h.items=keep
    end
    if A.refresh then A.refresh() end
    if A.Options then A.Options.RefreshBoxGuide() A.Options.RefreshMarket() end
end
A.register("PLAYER_LOGOUT",function()
    H.interval(false,"logout")
    for _,r in pairs(watching) do
        if H.inviteStatus(r)=="pending" then r.inviteUnknown=true end
    end
    for _,p in pairs(pending) do expire(p,time()) end
end)
