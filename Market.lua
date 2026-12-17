-- A display limit never trims the saved Competition history or its export.
local _,A=...
local U=A.UI
local function newer(a,b)
    if a.ad.at~=b.ad.at then return a.ad.at>b.ad.at end
    return a.index>b.index
end
local function commonChannel(channels)
    local winner,best=nil,0
    for channel,total in pairs(channels) do
        if total>best or (total==best and channel<winner) then winner,best=channel,total end
    end
    return winner
end
function A.marketOffers()
    local byName,unique,channels={},{},{}
    for i,ad in ipairs(A.db.history.competition) do
        local key=A.identity.Key(ad.name) or ad.name:lower()
        local channel=ad.channel or "Unknown"
        local r=byName[key]
        if not r then
            r={key=key,count=0,channels={}}
            byName[key]=r
            unique[#unique+1]=r
        end
        r.count=r.count+1
        r.channels[channel]=(r.channels[channel] or 0)+1
        channels[channel]=(channels[channel] or 0)+1
        local entry={ad=ad,index=i,key=key}
        if not r.ad or newer(entry,r) then r.ad,r.index=ad,i end
    end
    table.sort(unique,function(a,b)
        if a.count~=b.count then return a.count>b.count end
        return a.key<b.key
    end)
    local top,latest={},{}
    for i=1,math.min(#unique,5) do
        top[i]=unique[i]
        top[i].channel=commonChannel(top[i].channels)
    end
    table.sort(unique,newer)
    for i=1,math.min(#unique,25) do latest[i]=unique[i] end
    return {top=top,latest=latest,count=#unique,channel=commonChannel(channels)}
end

-- Read landmarks from old and new ads without changing verified player data.
local landmarks={
    {"Auction House","ah","auction house","action house"},
    {"Bank","bank"},{"Steps","steps"},{"Bridge","bridge"},{"Trade District","trade district"}
}
function A.offerArea(ad)
    local s=" "..(ad.message or ""):lower():gsub("[^%w]+"," ").." "
    local places={}
    if ad.zone and ad.zone~="" then places[1]=ad.zone end
    for _,place in ipairs(landmarks) do
        for i=2,#place do
            if s:find(" "..place[i].." ",1,true) then
                places[#places+1]=place[1]
                break
            end
        end
    end
    if #places>0 then return table.concat(places,", ") end
end

local function offerTip(tip,entry)
    local ad=entry.ad
    tip:SetText(ad.name,unpack(U.COLOR.accent))
    tip:AddDoubleLine("Detected",date("%Y-%m-%d %H:%M:%S",ad.at))
    tip:AddDoubleLine("Channel",ad.channel or "Unknown")
    if entry.count then tip:AddDoubleLine("Adverts",tostring(entry.count)) end
    if entry.channel then tip:AddDoubleLine("Most used channel",entry.channel) end
    if ad.price then tip:AddDoubleLine("Advertised price",ad.price) end
    local area=A.offerArea(ad)
    if area then tip:AddDoubleLine("Offer area (unverified)",area) end
    local data=A.playerInfo(ad.name)
    if data and data.zone then tip:AddDoubleLine("Last known area",data.zone) end
    local ink=U.COLOR.ivory
    tip:AddLine((ad.message or "No message recorded"):gsub("|","||"),ink[1],ink[2],ink[3],true)
end
local function makeRow(panel)
    local r=CreateFrame("Frame",nil,panel)
    r:EnableMouse(true)
    r.info=U.playerButton(r,7,-6,function() return r.person end)
    r.name=U.line(r,35,-8,200,"GameFontNormal")
    r.meta=U.line(r,0,-8,300)
    r.meta:SetJustifyH("RIGHT")
    r.meta:SetTextColor(unpack(U.COLOR.dim))
    r.message=U.line(r,35,-28,480)
    U.Tooltip(r,function(tip) if r.entry then offerTip(tip,r.entry) end end,"ANCHOR_RIGHT")
    return r
end
local function eventText(entry,section)
    local ad=entry.ad
    if section=="top" then
        local known=A.playerInfo(ad.name)
        local area=known and known.zone
        local place=area and ("Last seen in "..area) or "Area unknown"
        return entry.count..(entry.count==1 and " ad" or " ads").."   ·   "..place.."   ·   Usually "..entry.channel
    end
    local area=A.offerArea(ad)
    return date("%b %d  %H:%M:%S",ad.at).."   ·   "..(ad.channel or "Unknown")..(area and ("   ·   Offer near "..area) or "")
end
function A.marketPanel(parent)
    local panel=CreateFrame("Frame",nil,parent)
    local sections={}
    for _,desc in ipairs({{"top","Top 5 rogues by ads   ·   All time"},{"latest","Latest offers per rogue   ·   Up to 25"}}) do
        local h=U.line(panel,0,0,540,"GameFontNormal")
        sections[#sections+1]={key=desc[1],title=desc[2],label=h,rows={}}
    end
    panel.empty=U.line(panel,0,0,540)
    panel.empty:SetText("No offers recorded yet.")
    function panel.paint(offers)
        panel.data=offers
        for _,s in ipairs(sections) do
            for i,entry in ipairs(offers[s.key]) do
                local r=s.rows[i] or makeRow(panel)
                s.rows[i]=r
                r.entry=entry
                r.person={name=entry.ad.name}
                r.detail=eventText(entry,s.key)
                r:Show()
            end
            for i=#offers[s.key]+1,#s.rows do
                local r=s.rows[i]
                r.entry=nil r.person=nil r:Hide()
            end
        end
    end
    local function anchor(f,x,y,width)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",x,-y)
        f:SetWidth(width)
    end
    function panel.measure(width)
        if not panel.data then return 0 end
        local _,h=U.Measure("GameFontNormal","Ag")
        local _,line=U.Measure("GameFontHighlightSmall","Ag")
        local upper=math.max(19,h,line)
        local y=0
        for _,s in ipairs(sections) do
            anchor(s.label,0,y,width)
            s.label:SetText(s.title)
            y=y+h+10
            if s.key=="top" then
                panel.empty:SetShown(panel.data.count==0)
                if panel.data.count==0 then anchor(panel.empty,0,y,width) y=y+line+6 end
            end
            for i=1,#panel.data[s.key] do
                local r=s.rows[i]
                anchor(r,0,y,width)
                local nameWidth=math.floor(width*.34)
                local metaWidth=width-nameWidth-56
                local stacked=U.Measure("GameFontHighlightSmall",r.detail)>metaWidth
                    or U.Measure("GameFontNormal",r.person.name)>nameWidth
                local extra=stacked and line+4 or 0
                if stacked then nameWidth,metaWidth=width-47,width-47 end
                anchor(r.name,35,8,nameWidth)
                r.meta:SetJustifyH(stacked and "LEFT" or "RIGHT")
                anchor(r.meta,stacked and 35 or 43+nameWidth,stacked and upper+10 or 8,metaWidth)
                anchor(r.message,35,upper+11+extra,width-47)
                r.name:SetText(U.clip("GameFontNormal",r.person.name,nameWidth))
                r.meta:SetText(U.clip("GameFontHighlightSmall",r.detail,metaWidth))
                r.message:SetText(U.clip("GameFontHighlightSmall",r.entry.ad.message or "No text recorded",width-47))
                local height=upper+line+20+extra
                r:SetHeight(height)
                y=y+height+4
            end
            y=y+12
        end
        return y
    end
    return panel
end
