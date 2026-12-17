local _,A=...
local H=A.history
-- Each report can be read on its own. No raw table chooser or manifest.
A.quickExports={
    {"sales","Sales CSV","business","One row per job. Mail starts at the first unlock and updates until returned."},
    {"shop","Shop Hours CSV","business","Open intervals, location, earnings and gold per hour."},
    {"advertisements","My Ads CSV","business","Each advert you sent, including its text and channel."},
    {"requests","Requests CSV","market","Includes the filter, outcome and invitation status. None means no filter applied."},
    {"competition","Competition CSV","market","Observed offers from other lockpickers."},
    {"personal_loot","Personal Loot CSV","boxes","Your boxes and footlockers, coin receipts and items."},
    {"pickpocketing","Pickpocketing CSV","pockets","Pick Pocket loot with enemy, zone, quality and vendor values."},
}
local headers={
    sales="sold_utc,customer,customer_level,class,race,guild,location,boxes,box_types,tip_copper,source,ad_sent_utc,ad_channel,rogue,rogue_level,lockpicking,ad_candidates,mail_status",
    shop="opened_utc,closed_utc,status,zone,meeting_spot,open_seconds,requests,ads,jobs_started,boxes,tip_copper,gold_per_hour",
    advertisements="sent_utc,channel,zone,lockpicking,message",
    requests="requested_utc,channel,shop_open,location,boxes,skill_needed,filter,outcome,invite_status,message",
    competition="seen_utc,advertiser,channel,location,price,message",
    personal_loot="container,source,unlocked_utc,opened_utc,opened,location,coin_copper,item,quantity,rarity,unit_sell_copper,stack_sell_copper",
    pickpocketing="picks,picked_utc,enemy,enemy_level,zone,coin_copper,item,quantity,rarity,unit_sell_copper,stack_sell_copper",
}
A.exportHeaders=headers
local rarity=A.rarityNames
local awaiting={}
function A.rememberItem(id,name)
    local items=A.db.history.items
    local row=items[id] or {name=name}
    items[id]=row
    if row.quality~=nil and row.sell~=nil and row.class then return end
    local get=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return end
    local itemName,_,quality,ilvl,_,class,sub,_,_,_,sell,classID=get(id)
    if A.text(itemName) then
        row.name=itemName
        if not A.IsSecret(quality,ilvl,class,sub,sell,classID) then
            row.classID=classID
            row.quality,row.ilvl,row.class,row.sub,row.sell=quality,ilvl,class,sub,sell
        end
    elseif not awaiting[id] and C_Item and C_Item.RequestLoadItemDataByID then
        awaiting[id]=true C_Item.RequestLoadItemDataByID(id)
    end
end
A.register("GET_ITEM_INFO_RECEIVED",function(id,success)
    if awaiting[id] then
        awaiting[id]=nil
        if success and A.db.history.items[id] then
            A.rememberItem(id,A.db.history.items[id].name)
            A.Options.RefreshBoxGuide()
        end
    end
end)
local function utc(t) return t and date("!%Y-%m-%dT%H:%M:%SZ",t) end
local function flag(v) if v~=nil then return v and 1 or 0 end end
local function keys(t)
    local list={}
    for k in pairs(t) do list[#list+1]=k end
    table.sort(list,function(a,b) return tostring(a)<tostring(b) end)
    return list
end
local emitters={}
local function acquisition(j)
    return j.adResponse and "advertisement_response" or j.acquisition or (j.source=="Walk-up" and "walk_up" or "unknown")
end
local function indexByID(rows)
    local index={}
    for _,row in ipairs(rows) do index[row.id]=row end
    return index
end
local function boxList(types)
    local labels={}
    for _,b in ipairs(types) do
        local label=A.containerLabel("Bag",b.id,b.name) or "Unknown box"
        labels[#labels+1]=b.quantity and (b.quantity.." x "..label) or label
    end
    return table.concat(labels,"; ")
end
function emitters.sales(emit,db,h)
    local customers,observations=indexByID(h.customers),indexByID(h.observations)
    local ads=indexByID(h.ads)
    local rogue=A.identity.UnitAddress("player")
    for _,j in ipairs(db.jobs) do
        local c=customers[j.customerID] or {}
        local o=observations[j.observationID] or {}
        local ad=ads[j.adID] or {}
        local first=j.trades[1] or {}
        local guild=j.guild
        if guild==nil then guild=o.guild end
        if guild==false then guild="Unguilded" end
        emit(utc(j.first),j.name or c.name,j.level or o.level,j.class or c.class,j.race or c.race,guild,
            first.zone or j.zone,j.boxes,boxList(A.jobBoxGroups(j.trades)),j.tip,acquisition(j),
            utc(ad.at),ad.channel,rogue,first.rogueLevel,first.rank,
            j.adResponse and H.adList(j.adAnchor,true) or "",j.source=="mail" and (j.mailStatus or "returned") or "")
    end
end
function emitters.requests(emit,db)
    local now=time()
    for _,r in ipairs(db.requests) do
        local wanted=boxList(H.requested(r))
        if wanted=="" and r.quantity then wanted=A.estimateLabel(r.quantity) end
        -- Older profiles may still have a private message on the original record.
        local message=r.source~="WHISPER" and r.source~="BN" and r.message or ""
        emit(utc(r.at),r.source,flag(r.shopOpen),r.zone,wanted,r.need,r.lastFilter or "None",
            H.outcome(r),H.inviteStatus(r,now),message)
    end
end
function emitters.advertisements(emit,db,h)
    for _,a in ipairs(h.ads) do emit(utc(a.at),a.channel,a.zone,a.rank,a.message) end
end
function emitters.competition(emit,db,h)
    for _,a in ipairs(h.competition) do emit(utc(a.at),a.name,a.channel,a.zone,a.price,a.message) end
end
function emitters.shop(emit,db,h)
    local stats={}
    for _,r in ipairs(h.intervals) do
        stats[r.id]={requests=r.clearedRequests or 0,ads=0,jobs=0,boxes=0,tip=0}
    end
    for _,r in ipairs(db.requests) do
        local s=stats[r.interval]
        if s then s.requests=s.requests+1 end
    end
    for _,a in ipairs(h.ads) do
        local s=stats[a.interval]
        if s then s.ads=s.ads+1 end
    end
    for _,j in ipairs(db.jobs) do
        for i,t in ipairs(j.trades) do
            local s=stats[t.interval]
            if s then
                if i==1 then s.jobs=s.jobs+1 end
                s.boxes=s.boxes+(t.box and 1 or 0)
                s.tip=s.tip+(t.tip or 0)
            end
        end
    end
    for _,r in ipairs(h.intervals) do
        local s=stats[r.id]
        local endAt=r.closed or (h.active==r.id and time() or nil)
        local sec=endAt and r.opened and math.max(0,endAt-r.opened)
        local rate=sec and sec>0 and string.format("%.4f",s.tip*3600/10000/sec) or nil
        emit(utc(r.opened),utc(r.closed),r.reason or "open",r.zone,r.spot,sec,s.requests,s.ads,s.jobs,s.boxes,s.tip,rate)
    end
end

-- A source with multiple stacks owns its coin amount exactly once. A source
-- without items still has one row (including a box that was only unlocked).
local function lootRows(r,emit)
    local copper=r.copper or 0
    local items=r.items or {}
    if not next(items) then emit(copper,nil,nil,nil,nil,nil) return end
    for _,k in ipairs(keys(items)) do
        local v=items[k]
        if v.id then A.rememberItem(v.id,v.name) end
        local info=A.db.history.items[v.id] or {}
        local quality=info.quality
        if quality==nil then quality=v.quality end
        local quantity=v.qty or 0
        emit(copper,info.name or v.name,quantity,quality and rarity[quality+1],
            info.sell,info.sell and info.sell*quantity)
        copper=nil
    end
end
function emitters.personal_loot(emit,db)
    for _,r in ipairs(db.personalBoxes) do
        local label=A.personalLabel(r.kind,r.id,r.name)
        if label then
            local opened=flag(A.wasOpened(r))
            lootRows(r,function(...)
                emit(label,r.kind,utc(r.unlocked),utc(r.opened),opened,
                    r.openedZone or r.unlockedZone or r.legacyLocation or r.zone,...)
                opened=nil -- Sum this column to count boxes across multiple stacks.
            end)
        end
    end
end
function emitters.pickpocketing(emit,db,h)
    for _,r in ipairs(h.pockets) do
        local picks=1
        lootRows(r,function(...)
            emit(picks,utc(r.at),r.name,r.level,r.zone,...)
            picks=nil
        end)
    end
end
local function csvRow(...)
    local fields={}
    -- Count arguments explicitly so missing values keep their columns, even at the end.
    for i=1,select("#",...) do
        local value=select(i,...)
        -- Untrusted chat text should be treated as text by spreadsheets.
        if type(value)=="string" and value:match("^%s*[=+@%-]") then value="'"..value end
        local s=value==nil and "" or tostring(value)
        if s:find('["\r\n,]') then s='"'..s:gsub('"','""')..'"' end
        fields[i]=s
    end
    return table.concat(fields,",")
end
function A.exportTable(name)
    local rows={assert(headers[name])}
    emitters[name](function(...)
        rows[#rows+1]=csvRow(...)
    end,A.db,A.db.history)
    return table.concat(rows,"\r\n"),#rows-1
end
