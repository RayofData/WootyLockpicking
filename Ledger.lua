local _, A = ...
local function within(job,at)
    return job and at>=job.last and at-job.last<=300
end
function A.activeJob(key,at)
    local job=A.recent[key]
    if within(job,at) then return job end
end
-- The receipt and the spreadsheet share the same first-seen order.
-- A payment-only trade contributes to the tip but never to box quantity.
function A.jobBoxGroups(trades)
    local byName,groups={},{}
    for _,t in ipairs(trades or {}) do
        local b=t.box
        if b then
            local name=A.containerLabel("Bag",b.id,b.name) or "Unknown box"
            local group=byName[name]
            if not group then
                local catalog=A.box(name)
                group={name=name,quantity=0,need=catalog and catalog.need}
                byName[name]=group
                groups[#groups+1]=group
            end
            group.quantity=group.quantity+1
            group.need=b.need or group.need
        end
    end
    return groups
end
function A.tradeTip(t)
    if t.goods or (t.outgoing or 0)~=0 then return 0 end
    return t.money or 0
end
-- Called once for a server-confirmed trade. A copper-only follow-up can extend
-- an existing visit. Other goods and outgoing money are never classified as tips.
function A.record(t,at)
    if t.saved or not t.key or not t.name then return end
    t.saved=true
    if t.box and A.excludedContainer(t.box.name) then return end
    local job=A.activeJob(t.key,at)
    local box=t.picked and t.box or nil
    local tip=A.tradeTip(t)
    if not box and (not job or tip<=0 or t.serviceItem) then return end
    if not job then
        job={id=A.history.id("job"),key=t.key,name=t.name,first=at,last=at,boxes=0,tip=0,trades={},source=t.source or "Walk-up"}
        table.insert(A.db.jobs,job)
        A.recent[t.key]=job
    end
    A.mergeCustomer(job,t)
    A.history.link(job,t,at)
    job.level=t.level or job.level
    job.zone=t.zone or job.zone
    job.last=at
    job.tip=job.tip+tip
    job.boxes=job.boxes+(box and 1 or 0)
    if A.open then A.history.interval(true) end
    local trade={id=A.history.id("trade"),at=at,tip=tip,box=box,rank=t.rank,zone=t.zone,shopOpen=A.open==true,
        interval=A.db.history.active,rogueLevel=A.history.playerLevel()}
    table.insert(job.trades,trade)
    A.session[trade]=true
    local row=A.rows[t.key] or A.hiddenRows[t.key]
    if row and row.request.job==job.id then A.dismiss(t.key,false,"completed") end
    return job
end
local function day(at) return date("%Y-%m-%d",at) end
function A.clockShop()
    local now=time()
    local since=A.clockAt
    A.clockAt=now
    if not since or now<=since then return end
    local function add(d,seconds)
        A.db.shopSeconds[d]=(A.db.shopSeconds[d] or 0)+seconds
    end
    if day(since)==day(now) then add(day(now),now-since) return end
    local midnight=date("*t",now)
    midnight.hour,midnight.min,midnight.sec=0,0,0
    local split=time(midnight)
    add(day(since),math.max(0,split-since))
    add(day(now),now-split)
end
A.register("PLAYER_LOGOUT",function() if A.open then A.clockShop() end end)
local function period(title)
    return {title=title,gold=0,boxes=0,jobs=0}
end
-- Trades from a single job can span a day, week or login boundary.
local function addTrade(p,job,trade)
    if p.last~=job then p.jobs=p.jobs+1 p.last=job end
    p.gold=p.gold+trade.tip
    if trade.box then p.boxes=p.boxes+1 end
end
function A.totals(when,now)
    local p=period()
    local current=when=="today" and day(now)
    for _,j in ipairs(A.db.jobs) do
        for _,t in ipairs(j.trades) do
            if when=="all" or when=="today" and day(t.at)==current or when=="week" and t.at>=now-7*86400 or when=="session" and A.session[t] then
                addTrade(p,j,t)
            end
        end
    end
    return p.gold,p.boxes,p.jobs
end
local function top(map)
    local best,score
    for k,v in pairs(map) do if not score or v>score or v==score and k<best then best,score=k,v end end
    return best,score
end
local function customerKey(job)
    return A.identity.Key(job.name) or job.key or job.name
end
function A.recentCustomers(search)
    local latest,out={},{}
    for _,j in ipairs(A.db.jobs) do
        local k=customerKey(j)
        if A.moreRecent(j,latest[k]) then latest[k]=j end
    end
    for _,j in pairs(latest) do out[#out+1]=j end
    table.sort(out,A.moreRecent)
    local rows={}
    for i=1,math.min(25,#out) do
        local j=out[i]
        if not search or j.name:lower():find(search,1,true) then rows[#rows+1]=j end
    end
    return rows
end

function A.report(separateCustomer)
    local lines={}
    local now=time()
    local current,cutoff=day(now),now-7*86400
    local today,session,week,lifetime=period("Today"),period("This session"),period("Last 7 days"),period("All time")
    local customers,days={},{}
    local paid,all,shopGold=0,0,0
    for _,j in ipairs(A.db.jobs) do
        if j.tip>0 then paid=paid+1 end
        all=all+j.tip
        local k=customerKey(j)
        local row=customers[k] or {key=k,name=j.name,tip=0}
        row.tip=row.tip+j.tip
        customers[k]=row
        for _,t in ipairs(j.trades) do
            local d=day(t.at)
            if d==current then addTrade(today,j,t) end
            if A.session[t] then addTrade(session,j,t) end
            if t.at>=cutoff then addTrade(week,j,t) end
            addTrade(lifetime,j,t)
            days[d]=(days[d] or 0)+t.tip
            if t.shopOpen then shopGold=shopGold+t.tip end
        end
    end
    for _,p in ipairs({today,session,week,lifetime}) do
        lines[#lines+1]=("%s   |cfff1d58b%s|r   %d jobs   %d boxes"):format(p.title,A.money(p.gold),p.jobs,p.boxes)
    end
    local openSeconds=0
    for _,s in pairs(A.db.shopSeconds) do openSeconds=openSeconds+s end
    local hours=openSeconds/3600
    lines[#lines+1]=("Shop open   %.2f h     Earnings/hour   %s"):format(hours,hours>0 and A.money(math.floor(shopGold/hours)) or "Pending")
    lines[#lines+1]="\nTipped jobs   "..paid.." / "..#A.db.jobs
    lines[#lines+1]="Average tip per paying job   "..A.money(paid>0 and math.floor(all/paid) or 0)
    local ranked,unique={},0
    for _,customer in pairs(customers) do
        unique=unique+1
        if customer.tip>0 then ranked[#ranked+1]=customer end
    end
    table.sort(ranked,function(a,b)
        if a.tip~=b.tip then return a.tip>b.tip end
        return a.key<b.key
    end)
    local best,total=top(days)
    if best then lines[#lines+1]="Best day   "..best.."   "..A.money(total) end
    lines[#lines+1]="Customers served   "..unique
    lines[#lines+1]=A.mail.summary()
    local leaders={}
    lines[#lines+1]="\n"..A.UI.AccentText("Top 5 customers by lifetime tips")
    for i=1,math.min(5,#ranked) do
        local c=ranked[i]
        leaders[i]={person=c,title=c.name.."   ·   "..A.money(c.tip)}
        if not separateCustomer then lines[#lines+1]=leaders[i].title end
    end
    if #leaders==0 then lines[#lines+1]="No tips recorded yet." end
    if separateCustomer then return table.concat(lines,"\n"),leaders end
    return table.concat(lines,"\n")
end

function A.marketReport(offers)
    local lines={}
    local cities,hours,weekdays,levels={},{},{},{}
    local invited,converted,closed,high,overlap=0,0,0,0,0
    local accepted,unaccepted,missed,adRequests=0,0,0,0
    local now=time()
    local nextTimeout
    for _,r in ipairs(A.db.requests) do
        local zone=r.zone or "Unknown"
        cities[zone]=(cities[zone] or 0)+1
        local hour,weekday=date("%H:00",r.at),date("%A",r.at)
        hours[hour]=(hours[hour] or 0)+1
        weekdays[weekday]=(weekdays[weekday] or 0)+1
        local seen={}
        for _,b in ipairs(A.history.requested(r)) do
            local box=A.box(A.catalogName(b.id) or b.name)
            local level=tonumber(b.need or (box and box.need))
            if level then seen[level]=true end
        end
        if not next(seen) and tonumber(r.need) then seen[tonumber(r.need)]=true end
        for level in pairs(seen) do levels[level]=(levels[level] or 0)+1 end
        if r.shopOpen==false then closed=closed+1 end
        if r.adReply then adRequests=adRequests+1 end
        if r.above then high=high+1 end
        if r.shopOpen==false and r.above then overlap=overlap+1 end
        if r.invited then
            invited=invited+1
            local status=A.history.inviteStatus(r,now)
            if status=="accepted" then accepted=accepted+1 end
            if status=="not_accepted" then unaccepted=unaccepted+1 end
            if status=="pending" then
                local deadline=r.invitedAt+A.history.inviteSeconds
                if not nextTimeout or deadline<nextTimeout then nextTimeout=deadline end
            end
        end
        if A.history.outcome(r)=="missed" then missed=missed+1 end
        if r.job then converted=converted+1 end
    end
    lines[#lines+1]="Requests   "..#A.db.requests.."     Invited   "..invited.."     Served   "..converted
    lines[#lines+1]=("Accepted   %d     Not accepted   %d     Missed whispers   %d"):format(accepted,unaccepted,missed)
    lines[#lines+1]=("Observed while closed   %d     Above skill   %d     Both   %d"):format(closed,high,overlap)
    local level=top(levels)
    lines[#lines+1]="Most requested box level   "..(level and ("Lockpicking "..level) or "Unknown")
    if #A.db.requests>=5 then
        lines[#lines+1]="Most requests   "..top(cities).."   /   "..top(weekdays).."   /   "..top(hours)
    end
    local h=A.db.history
    offers=offers or A.marketOffers()
    local seen=offers.count
    local replies,earned=0,0
    for _,job in ipairs(A.db.jobs) do
        if job.adResponse then replies=replies+1 earned=earned+job.tip end
    end
    lines[#lines+1]="\nMy ads   "..#h.ads.."     Jobs marked as responses   "..replies
    lines[#lines+1]="Ad reply requests   "..adRequests.."     Tips from ad responses   "..A.money(earned)
    lines[#lines+1]="\nOther lockpicking ads   "..#h.competition.."     Advertisers   "..seen
    if seen>0 then lines[#lines+1]="Top channel   "..offers.channel end
    return table.concat(lines,"\n"),nextTimeout
end
