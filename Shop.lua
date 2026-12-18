local _,A=...
local key=A.identity.Key
local function words(s)
    return " "..s:gsub("|H.-|h",""):gsub("|h",""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):lower():gsub("[^%w\128-\255']+"," "):gsub("%s+"," ").." "
end
local function has(s,phrase) return s:find(" "..phrase.." ",1,true)~=nil end
local function listed(s,list)
    for p in (list or ""):gmatch("[^,]+") do
        local clean=p:match("^%s*(.-)%s*$"):lower()
        if clean~="" and has(s,clean) then return true end
    end
    return false
end
local function inviteKeyword(s,src)
    if not A.open or src~="WHISPER" or A.db.inviteKeywords=="" then return end
    return listed(s,A.db.inviteKeywords)
end
local directOffers={"wts","lfw","selling","my services","tips welcome","tips appreciated","can open your","can pick your",
    "open your boxes","your lockboxes","i can open","i can pick","i can unlock","i open","i pick","bring me","opening your","picking your"}
local sellers={"opening lockboxes","opening boxes","free lockpicking","lockpicking service","lockpicking services",
    "lockpicking available","rogue for hire","picking lockboxes","open boxes for tips","free box opening"}
for _,phrase in ipairs(directOffers) do sellers[#sellers+1]=phrase end
local buyers={"lf","lf1","wtb","need","looking for","anyone","any rogue","any rogues","anybody","please","pls","plz","can you","could you","can someone","my box","my boxes","will tip","need someone","unlock my","open my","pick my"}
local serviceRoots={"lockpick","lockbox","junkbox","lock pick","lock box"}
local serviceWords={"unlock","unlocked"}
local actions={"open","opening","pick"}
local containers={"box","boxes","chest"}
local recruitment={"raid","raids","raiding","guild","guilds","group","groups","grouping","recruit","recruitment","lfg"}
local function anyWord(s,list)
    for _,phrase in ipairs(list) do if has(s,phrase) then return true end end
    return false
end
-- Keep the first result for offer and request detection. The second requires
-- a container for generic wording such as "unlock".
local function serviceMatch(s)
    for _,root in ipairs(serviceRoots) do if s:find(" "..root,1,true) then return true,true end end
    local unlock=anyWord(s,serviceWords)
    local container=(unlock or anyWord(s,actions)) and anyWord(s,containers)
    return unlock or container,container
end
local function pickingContainer(s)
    return (has(s,"picking") or has(s,"unlocking")) and anyWord(s,containers)
end
-- "Opening boxes" can describe the service a customer wants.
local function askingForRogue(s)
    return (has(s,"any rogue") or has(s,"any rogues")) and not anyWord(s,directOffers)
end
A.serviceHelp="Already included: words starting with "..table.concat(serviceRoots,", ").."; "
    ..table.concat(serviceWords,", ").."; "..table.concat(actions," / ").." with "..table.concat(containers," / ")
    .."; named lockboxes, junkboxes and locked chests. Short names like Iron Box also count."
A.buyerHelp="Already included: "..table.concat(buyers,", ")
    ..". A question mark or the entire phrase ‘open box’ or ‘open boxes’ also counts. Whispers can omit buyer wording."
-- Only bind a number to an explicit skill phrase. In particular, "3 boxes"
-- is a quantity and "level 55 lockbox" names a character level.
local skillTerms={"lockpicking","lockpick","lockbox","lp","skill"}
local function unrelatedNumber(before,direct)
    return before:match("level%s*$") or before:match("lvl%s*$") or before:match("tip%s*$") or before:match("pay%s*$")
        or (direct and (before:match("%d%s*[,.:/]%s*$") or before:match("price%s*$")
            or before:match("item:%s*$") or before:match("[$#]%s*$")))
end
local function numericNeed(message,direct)
    if not message:find("%d") then return end
    local s=" "..message:gsub("|H.-|h.-|h"," "):lower():gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","").." "
    for start,digits,stop in s:gmatch("()(%d+)()") do
        local value=tonumber(digits)
        local before=s:sub(1,start-1)
        local after=s:sub(stop)
        local excluded=unrelatedNumber(before,direct) or after:match("^%s*[gsc]%f[%A]") or after:match("^%s*boxes%f[%A]")
            or after:match("^%s*gold%f[%A]") or after:match("^%s*silver%f[%A]") or after:match("^%s*copper%f[%A]")
            or after:match("^%s*lockboxes%f[%A]") or after:match("^%s*tip%f[%A]")
        if not excluded and value>=1 and value<=300 and not before:match("%w$") then
            for _,term in ipairs(skillTerms) do
                if after:match("^%+?%s*"..term.."%f[%A]") or
                   (term~="lockbox" and before:match("%f[%a]"..term.."%s*$") and after:match("^%+?[%s%p]")) then return value end
            end
            if after:match("^%+%s") and (s:find("lockpick",1,true) or s:find("lockbox",1,true)) then return value end
        end
    end
end
-- Share the padded words across classifiers. Keep the original for item
-- links, punctuation, numeric requirements and the separate ad-reply rules.
local function matchRequest(message,source,s)
    if listed(s,A.db.ban) then return false,"blocked word" end
    local asking=askingForRogue(s)
    if not asking and anyWord(s,sellers) then return false,"advert or sale" end
    if has(s,"recruiting") or has(s,"lfm") or has(s,"lf1m") then return false,"group recruitment" end
    local boxes=A.chatBoxes(message)
    local b=boxes[1]
    local direct=source=="WHISPER" or source=="BN"
    local need=numericNeed(message,direct)
    local lpContext=has(s,"lp") or message:lower():match("%d%s*lp%f[%A]")
    local lpAsk=direct and has(s,"lp") and (s==" lp " or message:find("?",1,true)
        or anyWord(s,buyers) or anyWord(s,{"doing lp","lp available","still lp"}))
    local service,explicit=serviceMatch(s)
    explicit=explicit or b or lpAsk or (asking and pickingContainer(s))
        or listed(s,A.db.extra) or (need and (lpContext or has(s,"boxes") or has(s,"box")))
    if not (service or explicit) then
        if direct or not asking then return false,"no lockpicking request" end
        -- Only the broad public fallback excludes general recruitment language.
        if anyWord(s,recruitment) or s:find(" lf[1-9]m ") or s:find(" lf[1-3]%dm ") then
            return false,"group recruitment"
        end
        return true,"customer request",nil,boxes,"unknown",false
    end
    if b and has(s,"wtb") and not (has(s,"open") or has(s,"opened") or has(s,"pick") or has(s,"picked") or s:find(" lockpick",1,true) or s:find(" unlock",1,true)) then
        return false,"buying an item"
    end
    local intent=direct or (need and (s:match("^ %d+lp $") or s:match("^ %d+ lp $"))) or listed(s,A.db.buy) or message:find("?",1,true) or s==" open box " or s==" open boxes "
    intent=intent or anyWord(s,buyers)
    if not intent then return false,"no buyer wording" end
    if b then
        -- Remember the first known requirement, but a linked item wins.
        local linked={}
        for id in message:gmatch("|Hitem:(%d+)") do linked[tonumber(id)]=true end
        for _,box in ipairs(boxes) do
            if box.need and linked[box.id] then return true,"customer request",box,boxes,"linked_item",true end
            if box.need and not b.need then b=box end
        end
        if b.need then return true,"customer request",b,boxes,"name",true end
    end
    if need then return true,"customer request",{name="Lockbox",need=need,numeric=true},boxes,"numeric",not not explicit end
    return true,"customer request",b,boxes,"unknown",not not explicit
end
function A.match(message,source)
    return matchRequest(message,source,words(message))
end
local aliases={
    stormwind={"stormwind city","stormwind","sw"},ironforge={"ironforge","if"},darnassus={"darnassus","darn"},
    orgrimmar={"orgrimmar","org","ogr"},undercity={"undercity","uc"},["thunder bluff"]={"thunder bluff","tb"},
    shattrath={"shattrath","shatt"},dalaran={"dalaran"},["booty bay"]={"booty bay","bb"},gadgetzan={"gadgetzan"}
}
local labels={stormwind="Stormwind City",ironforge="Ironforge",darnassus="Darnassus",orgrimmar="Orgrimmar",undercity="Undercity",
    ["thunder bluff"]="Thunder Bluff",shattrath="Shattrath",dalaran="Dalaran",["booty bay"]="Booty Bay",gadgetzan="Gadgetzan"}
local cityByAlias={}
for id,list in pairs(aliases) do
    for _,alias in ipairs(list) do cityByAlias[alias]=id end
end
local function cityID(z)
    if not z then return end
    local s=z:lower()
    return cityByAlias[s] or s
end
local function cityCandidates()
    local custom=A.db.cityAliases
    if not custom or custom=="" then return aliases end
    local candidates={}
    for id,list in pairs(aliases) do candidates[id]=list end
    for definition in custom:gmatch("[^,]+") do
        local short,full=definition:match("^%s*(.-)%s*=%s*(.-)%s*$")
        if short and short~="" and full~="" then
            short=short:lower()
            local canonical=cityID(full)
            local list={}
            for _,v in ipairs(candidates[canonical] or {}) do list[#list+1]=v end
            list[#list+1]=short
            list[#list+1]=full:lower()
            candidates[canonical]=list
        end
    end
    return candidates
end
local function namedCity(s)
    local found
    for id,list in pairs(cityCandidates()) do
        for _,v in ipairs(list) do
            -- "if" is also an English word. Only accept that alias in a location phrase or as a direct reply.
            if has(s,v) and (v~="if" or has(s,"in if") or has(s,"at if") or has(s,"if bank") or has(s,"if ah") or s==" if ") then
                if (found and found~=id) or has(s,"not in "..v) or has(s,"to "..v) then return nil,true end
                found=id
            end
        end
    end
    return labels[found] or found
end
-- Store readable chat without control codes, metadata or clickable player links.
local function plainChat(message,sender)
    local text=message:gsub("|Hplayer:.-|h.-|h","[player]"):gsub("|HBNplayer:.-|h.-|h","[player]")
        :gsub("|H.-|h(.-)|h","%1"):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
        :gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("|","")
    if sender then
        -- Redact a sender who includes their own name in a request.
        for _,name in ipairs({sender,sender:match("^([^%-]+)%-")}) do
            local pattern=name:gsub("(%W)","%%%1"):gsub("%a",function(v) return "["..v:lower()..v:upper().."]" end)
            text=text:gsub("%f[%w\128-\255]"..pattern.."%f[^%w\128-\255]","[player]")
        end
    end
    return text
end

local function advertisedPrice(text)
    local s=text:lower()
    if s:match("%f[%a]free%f[%A]") then return "free" end
    local amounts={}
    for number,unit in s:gmatch("(%d+%.?%d*)%s*(%a+)") do
        if unit=="gold" or unit=="silver" or unit=="copper" or unit=="g" or unit=="s" or unit=="c" then
            amounts[#amounts+1]=number..unit:sub(1,1)
        end
    end
    if #amounts>0 then return table.concat(amounts," ") end
    if s:find("tip",1,true) then return "tips" end
end

-- Only explicit lockpicking offers belong here. An item for sale, a buyer
-- and a passing mention of a rogue must never become competition records.
local sightings={}
local function isOffer(message,s,name,muted)
    if type(muted)=="table" and muted.message==plainChat(message,name) then return true end
    if askingForRogue(s) then return end
    local context=serviceMatch(s) or has(s,"pick lock") or has(s,"lp") or s:match(" %d+lp ")
        or pickingContainer(s) or (has(s,"bring me") and anyWord(s,containers))
    if not context or anyWord(s,{"wtb","recruiting","lfm","lf1m","will tip","looking for a rogue","need a rogue","lf rogue","lf lockpicking"}) then return end
    local offer=anyWord(s,{"lockpicking","lockpicking services","lock picking","lockpicker","pick lock","lp","lockpicking service"})
        or s:find(" lockpick",1,true) or s:find(" lock pick",1,true) or s:match(" %d+lp ")
    local active=anyWord(s,{"opening","picking","unlocking","can open","can pick","open your","open boxes","can unlock","bring me","i open","i pick"})
    if not (offer or active) then return end
    if (has(s,"wts") or has(s,"selling")) and not offer and not anyWord(s,{"opening","unlocking","picking"}) then return end
    local rank=numericNeed(message)
    if not rank then
        local value=message:lower():match("lock%s*pick%w*%s*[:%(%-]?%s*(%d+)%s*/%s*%d+")
            or s:match(" pick lock (%d+) ") or s:match(" (%d+) pick lock ")
            or message:lower():match("lock%s*pick%w*%s*[:%(%-]%s*(%d+)%f[%W]")
        rank=tonumber(value)
    end
    if rank and (rank<1 or rank>300) then rank=nil end
    local explicit=anyWord(s,sellers) or (offer and rank and advertisedPrice(message)~=nil) or anyWord(s,{"available","for tips","tips","tipping optional","for hire","pst","free","whisper me","tip welcome","at ah"})
    if not explicit and not (active and (has(s,"rogue") or has(s,"unlocking") or has(s,"picking boxes")))
        and not (offer and rank and has(s,"rogue")) then return end
    if anyWord(s,{"need","lf","looking for","anyone","can someone","my box","my boxes","could you","can you"})
        and not anyWord(s,{"your boxes","your lockboxes","tips welcome","tips appreciated","lfw","i can open","i can pick","i can unlock","opening boxes","opening lockboxes"}) then return end
    return true
end
-- Chat filters can run once per chat frame. Keep all accounting in A.hear.
local function filterAdvert(_,event,message,name)
    if not A.db or not A.text(message) or event=="CHAT_MSG_WHISPER" or event=="CHAT_MSG_BN_WHISPER" then return false end
    local muted=A.db.advertisers[key(name)]
    return muted and isOffer(message,words(message),name,muted) or false
end
function A.installAdvertFilters()
    local add=(ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if not add then return end
    for _,event in ipairs({"CHAT_MSG_CHANNEL","CHAT_MSG_SAY","CHAT_MSG_YELL","CHAT_MSG_GUILD"}) do
        pcall(add,event,filterAdvert)
    end
end
-- Only the city named in the offer belongs in history. A fresh lookup
-- takes precedence for the alert, and a public channel never implies a city.
local function advertLocation(s,seen)
    local zone=namedCity(s)
    local current=seen and time()-seen.at<=300 and seen.zone
    local detected=current or zone
    local here=A.zone()
    return zone,here,detected and here and cityID(detected)==cityID(here)
end
local function recordCompetition(message,s,name,src,k)
    local muted=A.db.advertisers[k]
    if not isOffer(message,s,name,muted) then return end
    local zone,_,isLocal=advertLocation(s,sightings[k])
    local text=plainChat(message)
    local rows=A.db.history.competition
    rows[#rows+1]={at=time(),name=name,channel=src,message=text,zone=zone,price=advertisedPrice(text)}
    if not muted then A.rogueAlert(isLocal) end
    if A.Options then A.Options.RefreshMarket() end
    return true
end

-- This sender cannot be a player name. Use the same parser and alert gates
-- without entering A.hear's duplicate tracking, history or customer paths.
function A.testAdvert(message)
    local sender="[WLP Test]"
    local function report(text) A.print(sender.." "..text) end
    if not A.text(message) then
        report("Usage /wlp ad test <message>  ·  Try /wlp ad test Rogue LFW lockpicking in SW")
        return
    end
    local s=words(message)
    local offer=isOffer(message,s,sender)
    local zone,here,isLocal=advertLocation(s)
    local location=isLocal and "Local" or (isLocal==false and "Remote" or "Unknown")
    local mode=A.db.rogueSound
    local targeting=mode=="all" and "All Rogues" or (mode=="local" and "Local Only" or "Off")
    report(plainChat(message))
    report("Detected zone "..(zone or "Unknown").."  ·  Your zone "..(here or "Unknown").."  ·  "..location)
    report("Targeting "..targeting.."  ·  Sound channel "..A.db.rogueChannel)
    if not offer then
        report('Suppressed (no lockpicking offer detected). Try adding "lockpicking" to the offer.')
    elseif not A.db.channels.TRADE then
        report("Suppressed (Trade listening disabled)")
    else
        report(A.rogueAlert(isLocal,false,true))
    end
end
local function knownCity(zone)
    local id=cityID(zone)
    if labels[id] then return true end
    for full in (A.db.cityAliases or ""):gmatch("=([^,]+)") do
        if cityID(full:match("^%s*(.-)%s*$"))==id then return true end
    end
    return false
end
local function location(row,zone)
    if A.text(zone) then row.zone=zone row.locAt=time() end
end
local function same(row)
    return row.zone and time()-(row.locAt or 0)<=300 and cityID(row.zone)==cityID(A.zone())
end
-- Pick a representative box the rogue can actually offer to open.
local function selectBox(row,rank)
    local unknown
    for _,box in ipairs(row.listedBoxes) do
        if box.need and rank and box.need<=rank then return box end
        if not box.need then unknown=unknown or box end
    end
    return (rank and unknown) or row.listedBoxes[1]
end
function A.updateFilter(row,rank,zone)
    if row.listedBoxes and not row.boxNumericOnly then row.box=selectBox(row,rank) end
    local high=A.db.hideHigh and rank and row.box and row.box.need and row.box.need>rank
    local here=A.db.hideAway and (zone or A.zone())
    local away=here and here~=UNKNOWN and here~=UNKNOWNOBJECT and row.zone and time()-(row.locAt or 0)<=300
        and cityID(row.zone)~=cityID(here) and knownCity(row.zone)
    local reason=high and (away and "Above skill and elsewhere" or "Above skill") or (away and "Elsewhere" or nil)
    if reason then
        if row.waiting then row.status=nil end
        row.waiting=nil
        row.request.lastFilter=reason
    end
    local changed=row.filtered~=reason
    row.filtered=reason
    return changed
end
function A.updateFilters(rank)
    if not next(A.rows) then return false end
    local changed=false
    rank=rank or A.skill()
    local zone=A.db.hideAway and A.zone()
    for _,row in pairs(A.rows) do
        if A.updateFilter(row,rank,zone) then changed=true end
    end
    return changed
end
local function groupUnits()
    local raid=IsInRaid and IsInRaid()
    local count=raid and (GetNumGroupMembers() or 0) or (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0)
    return raid and "raid" or "party",count
end
function A.inGroup(k,roster)
    if not k then return end
    if roster then return roster[k] end
    local prefix,count=groupUnits()
    for i=1,count do
        local u=prefix..i
        if key(A.identity.UnitAddress(u))==k then return u end
    end
end
-- A snapshot lasts for one redraw. Only the roster event passes a join callback here.
function A.groupRoster(onMember)
    local prefix,count=groupUnits()
    local roster,complete={},true
    for i=1,count do
        local unit=prefix..i
        local k=key(A.identity.UnitAddress(unit))
        if not k then
            complete=false
        elseif onMember then
            roster[k]=unit
            onMember(k)
        else
            -- Ordinary redraws must keep A.inGroup's first match if names repeat.
            roster[k]=roster[k] or unit
        end
    end
    return roster,complete
end
local function knownText(value)
    local text=A.text(value)
    if text and text~=UNKNOWN and text~=UNKNOWNOBJECT then return text end
end
local function classToken(value)
    local text=knownText(value)
    if text then return (text:upper():gsub("%s+","")) end
end
local function readGuild(row,value,whoResult)
    if A.IsSecret(value) then return end
    if whoResult==true and value=="" then
        row.guild=false
    else
        local name=knownText(value)
        if name then row.guild=name end
    end
end
local function readGUID(row,guid)
    if not (A.text(guid) and GetPlayerInfoByGUID) then return end
    local ok,label,class,race=pcall(GetPlayerInfoByGUID,guid)
    if ok then
        row.class=classToken(class) or classToken(label) or row.class
        row.race=knownText(race) or row.race
    end
end
function A.observe(row,unit)
    if not unit or not UnitExists(unit) or not UnitIsPlayer(unit) or key(A.identity.UnitAddress(unit))~=row.key then return end
    if UnitGUID then row.guid=A.text(UnitGUID(unit)) or row.guid end
    local lv=UnitLevel(unit)
    if not A.IsSecret(lv) and type(lv)=="number" and lv>0 then row.level=lv end
    local label,class=UnitClass(unit)
    row.class=classToken(class) or classToken(label) or row.class
    if UnitRace then row.race=knownText(UnitRace(unit)) or row.race end
    if GetGuildInfo then readGuild(row,(GetGuildInfo(unit))) end
    if (not row.class or not row.race) and UnitGUID then readGUID(row,UnitGUID(unit)) end
    if unit=="NPC" or (CheckInteractDistance and CheckInteractDistance(unit,2)) then location(row,A.zone())
    elseif C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
        local m=C_Map.GetBestMapForUnit(unit)
        local info=m and C_Map.GetMapInfo(m)
        if info then location(row,info.name) end
    end
end
-- Use only information the client already has. A trade's location comes from the
-- trade itself; a queued request can also use a recent friend, guild or /who area.
function A.primeCustomer(row,useLocation)
    local seen=sightings[row.key]
    if seen and time()-seen.at<=300 then
        A.mergeCustomer(row,seen)
        row.level=seen.level or row.level
        if useLocation and seen.zone then row.zone=seen.zone row.locAt=seen.at end
    end
    if IsInGuild and IsInGuild() and GetGuildRosterInfo and GetNumGuildMembers then
        for i=1,GetNumGuildMembers() do
            local name,_,_,level,_,zone,_,_,online,_,class=GetGuildRosterInfo(i)
            if not A.IsSecret(online) and online and key(name)==row.key then
                if not A.IsSecret(level) and type(level)=="number" and level>0 then row.level=level end
                row.class=A.text(class) or row.class
                if GetGuildInfo then readGuild(row,(GetGuildInfo("player"))) end
                if useLocation then location(row,zone) end
                break
            end
        end
    end
    local friends=C_FriendList
    if friends and friends.GetFriendInfoByIndex and friends.GetNumFriends then
        for i=1,friends.GetNumFriends() do
            local friend=friends.GetFriendInfoByIndex(i)
            if friend and not A.IsSecret(friend.connected) and friend.connected and key(friend.name)==row.key then
                if not A.IsSecret(friend.level) and type(friend.level)=="number" and friend.level>0 then row.level=friend.level end
                row.class=row.class or classToken(friend.className)
                if useLocation then location(row,friend.area) end
                break
            end
        end
    end
end
local function aboveSkill(boxes,need,rank)
    if not rank then return end
    if not boxes or #boxes==0 then
        if need then return need>rank end
        return
    end
    local unknown=false
    for _,box in ipairs(boxes) do
        if box.need and box.need<=rank then return false end
        if not box.need then unknown=true end
    end
    if not unknown then return true end
end
local function sync(row)
    if row.request then
        local r=row.request
        if row.zone and r.zone~=row.zone then A.Options.RefreshMarket() end
        r.zone=row.zone or r.zone
        if row.listedBoxes then
            if row.savedTypes~=row.listedBoxes then
                A.history.saveTypes(r,row.listedBoxes,row.privateBoxes)
                A.Options.RefreshMarket()
                row.savedTypes=row.listedBoxes
            end
            r.above=aboveSkill(row.listedBoxes,r.need,r.rank)
        end
    end
end
local pendingWho, reversePending, lastLookup
A.hiddenRows={}
-- A dismissed customer or ignored whisper is not a new, direct ad contact.
local reverseExcluded={}
local lookupStates={}
-- Reclassify the original public line, never the latest private reply.
function A.markCompetition(row)
    if not row or A.rows[row.key]~=row then return end
    local r=row.request
    if not r or r.detached or r.job or not r.message or r.source=="WHISPER" or r.source=="BN" then
        A.print("Only an unserved public or guild request can become a competition advert.")
        return
    end
    local ads=A.db.history.competition
    ads[#ads+1]={at=r.at,name=row.name,channel=r.source,message=r.message,
        zone=namedCity(words(r.message)),price=advertisedPrice(r.message)}
    A.db.advertisers[row.key]={name=row.name,message=r.message}
    if A.Options.RefreshAdvertisers then A.Options.RefreshAdvertisers() end
    if A.Options then A.Options.RefreshMarket() end
    A.dismiss(row.key,false,"competition")
    A.print("Muted ads in chat and alerts. Whispers still work. Click × in Targeting to unmute.")
end
local function cancelActions(row)
    if pendingWho and pendingWho.row==row then lookupStates[row.key]=nil pendingWho=nil end
    if reversePending==row then reversePending=nil end
    if row.waiting then row.status=nil end
    row.waiting,row.manualWait,row.keyword=nil,nil,nil
    row.reverseOpening,row.reverseQueued,row.reversing=nil,nil,nil
end
local function clearConversation(row)
    row.whispers,row.reply=nil,nil
    if row.source=="WHISPER" or row.source=="BN" then row.original=nil end
end
function A.clearRequestCards()
    for _,list in ipairs({A.rows,A.hiddenRows}) do
        for _,row in pairs(list) do
            cancelActions(row)
            clearConversation(row)
            row.request.detached=true
        end
    end
    A.rows,A.order,A.hiddenRows={},{},{}
end
function A.requestExpired(row,now)
    return now-row.at>900 and not A.inGroup(row.key) and not (A.trade and row.key==A.trade.key)
end
function A.dismiss(k,block,outcome)
    local row=A.rows[k] or A.hiddenRows[k]
    if row then
        reverseExcluded[k]=time()
        cancelActions(row)
        A.hiddenRows[k]=nil
        if not block and not outcome and not row.request.job and not row.request.detached then
            A.hiddenRows[k]=row
        else
            clearConversation(row)
            if outcome=="false_positive" or outcome=="competition" then
                A.history.falsePositive(k,row.request)
                if outcome=="false_positive" and not row.request.job and A.recentAd() then
                    local opening=A.history.opening
                    opening.suppressed=opening.suppressed or {}
                    opening.suppressed[k]=true
                end
            else A.history.endRequest(row.request,block and "ignored" or outcome) end
        end
    end
    if block then
        A.db.blocked[k]={at=time(),reason="Job board",name=row and row.name or k}
        if A.Options.RefreshBlocked then A.Options.RefreshBlocked() end
    end
    A.rows[k]=nil
    for i=#A.order,1,-1 do if A.order[i]==k then table.remove(A.order,i) end end
    A.refresh()
end
local function full()
    return IsInRaid() and GetNumGroupMembers()>=40 or not IsInRaid() and IsInGroup() and GetNumGroupMembers()>=5
end
local function eligible(row)
    local rank=A.skill()
    A.updateFilter(row,rank)
    if row.filtered or A.db.blocked[row.key] or (row.class and A.db.skipClasses[row.class]) then return false end
    return same(row) and not (row.box and row.box.need and rank and row.box.need>rank)
end
-- A single queue for the invite flow and every player info button. Do not
-- change SetWhoToUi: the player's own Who window keeps its normal routing.
function A.resetLookups()
    sightings,lookupStates,reverseExcluded={},{},{}
    pendingWho,reversePending,lastLookup=nil,nil,nil
    A.hiddenRows={}
end
local function endLookup(status)
    if not pendingWho then return end
    lookupStates[pendingWho.key]=status
    if status and reversePending then
        A.print("Cannot invite "..reversePending.name.." back. Location check failed. Use Invite to try manually.")
        reversePending=nil
    end
    pendingWho=nil
end
local function lookupBusy()
    if pendingWho and time()-pendingWho.at>=8 then endLookup("Timed out or offline") end
    return pendingWho or (lastLookup and time()-lastLookup<6)
end
function A.playerInfo(name)
    lookupBusy()
    local k=key(name)
    local data=sightings[k]
    local status=lookupStates[k]
    if not status then
        status=data and (time()-data.at<=300 and "Recently updated" or "Last known") or "Unknown"
    end
    return data,status
end
function A.locate(row,thenInvite)
    local k=key(row.name)
    if not k or row.demo then return end
    if lookupBusy() then A.print("Please wait before another location lookup.") return end
    local fn=(C_FriendList and C_FriendList.SendWho) or SendWho
    if not fn then
        lookupStates[k]="Lookup unavailable"
        A.print("Ask the customer for their city or target them nearby.")
        return
    end
    local name=row.name:match("^[^-]+")
    local query='n-"'..name..'"'
    if WHO_TAG_EXACT and C_NameUtil and C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator then
        local ok,formatted=pcall(C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator,name)
        if ok and A.text(formatted) then query=WHO_TAG_EXACT..formatted end
    end
    lastLookup=time()
    pendingWho={key=k,row=row,at=lastLookup,invite=thenInvite}
    lookupStates[k]="Checking location"
    local origin=Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Chat
    local ok,result=pcall(fn,query,origin)
    if not ok or result==false then
        endLookup("Lookup unavailable")
        A.print("Location lookup unavailable. Whisper the customer for their city.")
        return
    end
    return true
end
function A.lookupPlayer(name)
    local k=key(name)
    if k then return A.locate(A.rows[k] or {key=k,name=name},false) end
end
-- The same cooldown drives the click guard and the text on the queue card.
function A.invitePending(row,now)
    return row.lastInvite and now-row.lastInvite<A.history.inviteSeconds
end
-- A pending lookup never grants permission to invite after settings change.
local function activeKeyword(row)
    local kw=row.keyword
    if kw and A.open and A.db.channels.WHISPER and kw.list==A.db.inviteKeywords
        and kw.opening==A.history.opening and not row.request.detached and time()-kw.at<=300
        and kw.ignore==A.db.adReplyIgnore and kw.ban==A.db.ban then return kw end
end
-- Check before declining a party prompt and again at dispatch. A first
-- incoming invitation has no board entry yet. A.invite always requires one.
local function automatic(row,reverse)
    local partyFirst=reverse and row.source=="PARTY_INVITE"
    if not A.open or (not partyFirst and A.rows[row.key]~=row) or row.attempts or row.triedInvite or row.filtered
        or row.request.invited or row.request.job or row.request.detached or A.db.blocked[row.key]
        or (row.class and A.db.skipClasses[row.class])
        or A.away() or InCombatLockdown() or (IsInInstance and IsInInstance())
        or (A.trade and A.trade.key==row.key) or A.requestExpired(row,time()) then return false end
    if row.reversing or (row.reverseDone and not reverse) then return false end
    if reverse and not (A.db.autoInvite and A.db.reverseInvite) then return false end
    if row.source~="PARTY_INVITE" and not A.db.channels[row.source] then return false end
    if not activeKeyword(row) then
        if row.keywordOnly or row.adReply or row.keyword or not A.db.autoInvite then return false end
        if not partyFirst and not (row.serviceSource and A.db.channels[row.serviceSource]) then return false end
    end
    -- The card can show an unknown box when all known types are above
    -- skill. Only a known in-range alternative can satisfy that request.
    local need=(row.box and row.box.need) or row.request.need or row.previousNeed
    return not need or (A.skill() or 0)>=need
end
local function inviteLocalReply(row,heard)
    local kw=activeKeyword(row)
    if row.waiting or not (heard or kw) then return end
    if kw and not row.triedInvite and not A.db.blocked[row.key] and not A.inGroup(row.key) then
        if row.zone and time()-(row.locAt or 0)<=300 then
            local here=A.zone()
            if here and not same(row) and not kw.warned then
                kw.warned=true
                A.print("Cannot auto-invite "..row.name..". They are in "..row.zone.." and you are in "..here..".")
            end
        elseif not kw.checked and automatic(row) then
            -- Serialize lookups with manual /who. The result must pass automatic checks again.
            if lookupBusy() then kw.queued=true return end
            kw.checked=true
            A.locate(row,false)
            return
        end
    end
    if automatic(row) then A.invite(row,false) end
end
-- A location reply or an outside invitation can beat a manual /who.
-- Keep the lookup for the card, but consume its one invitation attempt.
local function consumeInviteLookup(row)
    if pendingWho and pendingWho.row==row then pendingWho.invite=nil end
end
function A.invite(row,manual)
    if A.rows[row.key]~=row or not A.open or A.inGroup(row.key) or A.db.blocked[row.key]
        or row.request.job or row.request.detached or A.requestExpired(row,time()) then return end
    if not same(row) then
        if manual then
            if row.zone and time()-(row.locAt or 0)<=300 then A.print(row.name.." is in "..row.zone..".")
            else A.locate(row,true) end
        end
        return
    end
    if not eligible(row) then if manual then A.print("Customer excluded or box above your skill.") end return end
    if not manual and not automatic(row,row.reverseReady) then return end
    if A.invitePending(row,time()) then return end
    if full() then
        if A.db.useRaid and not IsInRaid() and UnitIsGroupLeader("player") then
            local convert=(C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
            if convert then pcall(convert) end
        end
        A.updateFilters()
        local waiting=0
        for _,r in pairs(A.rows) do if r.waiting then waiting=waiting+1 end end
        if waiting<10 or row.waiting then row.waiting=true row.manualWait=manual row.status="Waiting for space" else row.status="Waiting list full" end
        A.refresh()
        return
    end
    if not manual and C_PartyInfo and C_PartyInfo.CanInvite and not C_PartyInfo.CanInvite() then return end
    local fn=(C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if not fn then A.print("Invites are unavailable.") return end
    consumeInviteLookup(row)
    row.triedInvite=true
    reverseExcluded[row.key]=time()
    local ok,result=pcall(fn,row.name)
    if not ok or result==false then A.print("The client declined the invite.") return end
    row.waiting=nil
    row.attempts=(row.attempts or 0)+1
    row.lastInvite=time()
    row.status=nil
    row.manualWait=nil
    A.history.noteInvite(row.key,row.request,not manual and activeKeyword(row) and row)
    if row.attempts==1 then A.message("invite",row) end
    A.refresh()
end
local function applyWho(name,zone,lv,class,race,guild)
    local k=key(name)
    if not k then return end
    lookupBusy()
    if pendingWho and pendingWho.key~=k then return end
    local seen={at=time(),zone=knownText(zone)}
    local previous=sightings[k]
    if previous and seen.at-previous.at<=300 then A.mergeCustomer(seen,previous) end
    seen.class=classToken(class) or seen.class
    seen.race=knownText(race) or seen.race
    if not A.IsSecret(lv) and tonumber(lv) and tonumber(lv)>0 then seen.level=tonumber(lv) end
    readGuild(seen,guild,true)
    sightings[k]=seen
    lookupStates[k]=nil
    local pending=pendingWho
    if pending then endLookup(nil) end
    if A.trade and A.trade.key==k then A.mergeCustomer(A.trade,seen) end
    local row=A.rows[k]
    if not row then return false end
    location(row,seen.zone)
    row.level=seen.level or row.level
    A.mergeCustomer(row,seen)
    sync(row)
    local rank=A.skill()
    A.updateFilter(row,rank)
    if pending and reversePending==row then
        reversePending=nil
        A.finishReverse(row)
    elseif pending and pending.row==row and pending.invite and seen.zone and not row.reversing then
        A.invite(row,true)
    end
    if pending and pending.row==row then inviteLocalReply(row) end
    return true
end
-- nil means the result was ignored, false means only player details changed.
local function refreshWho(boardChanged)
    if boardChanged==nil then return end
    A.UI.refreshPlayerTooltip()
    A.Options.RefreshMarket()
    if boardChanged then A.refresh() end
end
A.register("WHO_LIST_UPDATE",function()
    lookupBusy()
    local modern=C_FriendList and C_FriendList.GetWhoInfo
    local count=(C_FriendList and C_FriendList.GetNumWhoResults) or GetNumWhoResults
    local n=count and count()
    if A.IsSecret(n) or type(n)~="number" then return end
    local found={}
    for i=1,n do
        local name,guild,lv,race,label,zone,class
        if modern then
            local r=modern(i)
            if r and not A.IsSecret(r) then
                name,guild,lv,race,label,zone,class=r.fullName,r.fullGuildName,r.level,r.raceStr,r.classStr,r.area,r.filename
            end
        elseif GetWhoInfo then
            name,guild,lv,race,label,zone,class=GetWhoInfo(i)
        end
        local k=key(name)
        if k and (not pendingWho or pendingWho.key==k) then
            if found[k]~=nil then found[k]=false
            else found[k]={name,zone,lv,knownText(class) or label,race,guild} end
        end
    end
    if pendingWho and not found[pendingWho.key] then
        if found[pendingWho.key]==false then endLookup("Ambiguous result")
        elseif n==0 then endLookup("No result or offline") end
        return
    end
    local boardChanged
    for _,r in pairs(found) do
        if r then
            local changed=applyWho(unpack(r,1,6))
            if changed~=nil then boardChanged=boardChanged or changed end
        end
    end
    refreshWho(boardChanged)
end)
local function alreadyGrouped(row)
    row.status="Already grouped"
    row.waiting=nil
    row.lastInvite=nil
    if not row.groupWarned then
        row.groupWarned=true
        A.message("group",row)
    end
    A.refresh()
end
A.register("CHAT_MSG_SYSTEM",function(msg)
    if not A.text(msg) then return end
    local name,lv,zone=msg:match("%[([^%]]+)%].-[Ll]evel%s+(%d+).- %- (.+)$")
    if not name then name,lv,zone=msg:match("^([^:]+):%s*[Ll]evel%s+(%d+).- %- (.+)$") end
    if name then
        zone=zone and zone:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):match("^%s*(.-)%s*$")
        refreshWho(applyWho(name,zone,lv))
    end
    -- English client messages can include colored links and two-part names.
    local clean=msg:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H.-|h",""):gsub("|h","")
    local sent=clean:match("^You have invited (.-) to join your group")
        or clean:match("^You have invited (.-) to join your party")
        or clean:match("^You have invited (.-) to join your raid")
    if sent then
        local k=key((sent:gsub("^%[",""):gsub("%]$","")))
        if k and not A.db.blocked[k] then
            local r=A.rows[k] or A.hiddenRows[k]
            local recorded=A.history.noteInvite(k,r and r.request)
            if r then consumeInviteLookup(r) end
            if r and recorded and not r.triedInvite then
                r.triedInvite=true r.attempts=1 r.lastInvite=recorded.invitedAt
                r.waiting=nil r.manualWait=nil
                A.refresh()
            end
        end
    end
    local grouped=clean:match("^%[?([^%]]-)%]? is already in a group") or clean:match("^%[?([^%]]-)%]? is already in a party")
    local declined=clean:match("^%[?([^%]]-)%]? declines your group invitation")
        or clean:match("^%[?([^%]]-)%]? has declined your group invitation")
    if grouped or declined then
        local k=key(grouped or declined)
        A.history.noteInviteFailed(k)
        local r=A.rows[k]
        if grouped and r and r.lastInvite and not r.filtered then alreadyGrouped(r) end
    end
end)
function A.tick()
    A.closeIfAFK()
    A.history.prune(time())
    A.recentAd() -- Discard suppression when the current window elapses.
    for k,at in pairs(reverseExcluded) do if time()-at>300 then reverseExcluded[k]=nil end end
    A.Options.MarketTick()
    A.UI.refreshPlayerTooltip()
    lookupBusy()
    for i=#A.order,1,-1 do
        local r=A.rows[A.order[i]]
        if A.requestExpired(r,time()) then A.dismiss(r.key,false,"expired") end
    end
    for k,r in pairs(A.hiddenRows) do
        if A.requestExpired(r,time()) then A.dismiss(k,false,"expired") end
    end
    if not A.open then return end
    A.clockShop()
    A.history.interval(true)
    if A.updateFilters() then A.refresh() end
    if A.dayKey~=date("%Y-%m-%d",time()) then A.refresh() end
    for _,k in ipairs(A.order) do
        local r=A.rows[k]
        if r.reverseQueued and not lookupBusy() then A.finishReverse(r) end
        if r.keyword and r.keyword.queued and not lookupBusy() then
            r.keyword.queued=nil
            inviteLocalReply(r)
        end
        if r.waiting and not full() then
            if (r.manualWait or automatic(r)) and eligible(r) then
                A.invite(r,r.manualWait==true)
                -- A rejected or expired wait must not become a repeating timer.
                if r.waiting then r.waiting=nil r.status="Check invite" end
                break
            end
            r.waiting=nil
            r.status="Check location"
        end
    end
end
-- Only these English public channels are eligible for requests and AD.
-- The local slot is a send target and can change during the session.
local publicChannels={
    general="GENERAL",trade="TRADE",services="SERVICES",tradelocal="TRADELOCAL",
    ["trade (services)"]="SERVICES",["trade (local)"]="TRADELOCAL",["trade local"]="TRADELOCAL",
    ["trade - services"]="SERVICES",["trade - local"]="TRADELOCAL",
}
local function unnumbered(value)
    if not A.text(value) then return end
    local name=value:match("^%s*(.-)%s*$"):gsub("^%d+%.%s*","")
    if name~="" then return name end
end
local function category(name,incoming)
    local lower=name:lower()
    if publicChannels[lower] then return publicChannels[lower] end
    local base,zone=lower:match("^(.-)%s+%-%s+(.+)$")
    if not publicChannels[base] then return end
    -- Forever chat can show a language and shard instead of a city.
    if incoming and (zone=="english" or zone:match("^english %d+$")) then return publicChannels[base] end
    if zone=="city" or zone==(A.zone() or ""):lower() or knownCity(zone) then return publicChannels[base] end
end
function A.joinedChannels()
    local joined={}
    if not GetChannelList then return joined end
    local list={pcall(GetChannelList)}
    if not list[1] then return joined end
    -- Preserve list order. A disabled or contradictory entry invalidates
    -- the entire slot, even if another row for it looks usable.
    local order,slots={},{}
    for i=2,#list,3 do
        local id,raw,disabled=list[i],list[i+1],list[i+2]
        if not A.IsSecret(id) and type(id)=="number" and id>0 and id%1==0 then
            if slots[id]==nil then order[#order+1]=id end
            if A.IsSecret(raw,disabled) or disabled or (slots[id]~=nil and slots[id]~=raw) then
                slots[id]=false
            else slots[id]=raw or false end
        end
    end
    for _,id in ipairs(order) do
        local name=unnumbered(slots[id])
        local key=name and category(name)
        if key then joined[#joined+1]={id=id,name=name,key=key} end
    end
    return joined
end
local sources={WHISPER=true,BN=true}
for _,c in ipairs(A.channels) do sources[c[1]]=true end
function A.source(event,channel,base)
    if event~="CHAT_MSG_CHANNEL" then
        local src=event:gsub("^CHAT_MSG_","")
        return sources[src] and src
    end
    if (channel~=nil and type(channel)~="string") or (base~=nil and type(base)~="string") then return end
    base=unnumbered(base)
    local name=unnumbered(channel) or base
    if not name then return end
    local src=category(name,true)
    if base and base~=name then
        -- Keep the specific Trade variant when the base is just "Trade".
        if base:lower()=="trade" and (src=="SERVICES" or src=="TRADELOCAL") then return src end
        if category(base,true)~=src then return end
    end
    return src
end
function A.previewAdReply(message)
    if not A.db.channels.WHISPER then return "Whisper detection is off in this profile." end
    if not A.db.adReplies then return "Turn on “Recognize whispers after my ads” under Targeting." end
    local last=A.recentAd()
    if not last then return "No ad in this opening within "..A.replyDuration(A.db.adReplyMinutes).."." end
    if not A.text(message) then return "Try /wlp reply followed by a whisper." end
    local s=words(message)
    local _,reason,b=matchRequest(message,"WHISPER",s)
    local match,q=A.matchAdReply(message,"WHISPER",namedCity(s))
    if not match or reason=="blocked word" then return "Ignored whisper." end
    if q and b and b.numeric then b=nil end
    return "Ad reply   ·   "
        ..(b and b.name or A.estimateLabel(q)).."   ·   "..A.history.adList(last.id)
end
local function setBoxQuantities(message,boxes,direct)
    if not boxes or #boxes==0 then return end
    -- Lua pattern classes match individual bytes, so normalize the UTF-8 sign first.
    local plain=message:lower():gsub("|hitem:.-|h",""):gsub("|h",""):gsub("[%[%]]",""):gsub("×","x")
    if direct then plain=plain:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","") end
    for _,box in ipairs(boxes) do
        local term=box.name:lower():gsub("(%W)","%%%1")
        local pos,q=plain:match("()(%d+)%s*x%s*"..term)
        if not q then pos,q=plain:match("()(%d+)%s+"..term) end
        if direct and pos and unrelatedNumber(plain:sub(1,pos-1),true) then q=nil end
        if not q then q=plain:match(term.."%s*x%s*(%d+)") end
        if q and (not direct or (#q<=2 and tonumber(q)>0)) then box.quantity=tonumber(q) end
    end
end
local activitySequence=0
local function activeRow(k)
    local row=A.rows[k] or A.hiddenRows[k]
    if not row then return end
    local r=row.request
    if r.job or r.detached or r.outcome=="expired" or r.outcome=="unserved" or A.requestExpired(row,time()) then
        A.dismiss(k,false,r.job and "completed" or "expired")
        return
    end
    return row
end
local function showRow(row)
    local k=row.key
    if not A.rows[k] then
        A.hiddenRows[k]=nil
        A.rows[k]=row
        A.order[#A.order+1]=k
    end
    row.at=time()
    activitySequence=activitySequence+1
    row.sequence=activitySequence
    row.adReply=row.request.adReply
    row.quantity=row.request.quantity
end
local function rememberWhisper(row,message)
    local history=row.whispers or {}
    if #history==12 then table.remove(history,1) end
    history[#history+1]=message
    row.whispers=history
    if row.source=="WHISPER" or row.source=="BN" then row.original=message
    else row.reply=message end
end
local function updateBoxes(row,boxes,primary,detected,private,correction)
    local r=row.request
    if boxes and #boxes>0 then
        if private and row.listedBoxes and not correction then
            -- A customer may link one type at a time. Refresh repeats in place.
            local combined={}
            local index={}
            for i,b in ipairs(row.listedBoxes) do
                combined[i]=b
                index[b.id or b.name:lower()]=i
            end
            for _,b in ipairs(boxes) do
                local i=index[b.id or b.name:lower()]
                if i then b.quantity=b.quantity or combined[i].quantity end
                combined[i or #combined+1]=b
            end
            boxes=combined
        end
        row.listedBoxes=boxes
        row.privateBoxes=private
        row.boxNumericOnly=nil
        -- Keep the first known type unless a link or correction supersedes
        -- it. A known type also takes priority over a numeric estimate.
        local replace=correction or detected=="linked_item" or r.detection=="numeric"
        if not r.need or (replace and primary and primary.need) then
            r.detection=detected or "name"
            r.need=primary and primary.need
        end
    elseif primary and primary.numeric and (not r.need or r.detection=="numeric" or correction) then
        row.box=primary row.boxNumericOnly=true
        if correction then row.listedBoxes=nil r.types=nil end
        r.need=primary.need r.detection="numeric"
        r.above=aboveSkill(nil,r.need,r.rank)
    end
end
local function announce(row,reveal)
    if row.filtered or (IsInInstance and IsInInstance()) then return end
    if reveal then A.revealShop(true) end
    if row.announced then return end
    row.announced=true
    if A.db.sound then A.playAlert(A.db.soundID) end
    if A.db.showPopup and A.requestToast then A.requestToast(row) end
end
function A.hear(message,name,src,channel,guid,lineID)
    if not sources[src] or not A.db.channels[src] or not A.text(message) then return end
    local k=key(name)
    if not k or A.db.blocked[k] or k==key(A.identity.UnitAddress("player")) then return end
    if A.history.duplicate(lineID,time()) then return end
    local wording=words(message)
    local direct=src=="WHISPER" or src=="BN"
    if not direct then
        -- Muted offers still count. Muted players can still whisper a request.
        if recordCompetition(message,wording,name,src,k) then return end
        if A.db.advertisers[k] then return end
    end
    local ok,reason,primary,boxes,detected,explicit=matchRequest(message,src,wording)
    if not ok and not direct then return end
    local row=A.open and activeRow(k)
    local follow=direct and row
    local city,ambiguous=namedCity(wording)
    local adMatch,quantity,ignored=A.matchAdReply(message,src,city)
    local keyword
    if direct then
        -- Ordinary requests can qualify independently of ad detection. A ban
        -- always wins, including on a location update to an existing card.
        if reason=="blocked word" or (ignored and (not ok or (row and (row.keywordOnly or row.adReply)))) then
            if A.open then reverseExcluded[k]=time() end
            return
        end
        local ordinary=ok or reason=="no lockpicking request"
        keyword=ordinary and not ignored and inviteKeyword(wording,src)
        if not adMatch and not keyword and not ok and not (follow and ordinary) then
            if A.open and not ordinary then reverseExcluded[k]=time() end
            return
        end
        local suppressed=adMatch and A.history.opening.suppressed
        if suppressed and suppressed[k] then
            if not ok and not keyword then return end
            suppressed[k]=nil
        end
        if not ok then detected=adMatch and "ad_reply" or "keyword" end
        if quantity and primary and primary.numeric then
            primary=nil
            detected=adMatch and "ad_reply" or "unknown"
        end
        -- A question about the rogue's location is not the sender's location.
        if anyWord(wording,{"where","are you in","are u in","you in","u in","you at","u at","your location"})
            or (message:find("?",1,true) and not anyWord(wording,{"i am in","i'm in","im in","i am at","i'm at","im at"})) then
            city,ambiguous=nil,nil
        end
    end
    local here=A.zone()
    local zone=city
    if not ambiguous and not zone then
        if src=="SAY" or src=="YELL" then zone=here
        elseif src=="GENERAL" then zone=(channel or ""):match("%s%-%s(.+)$") end
    end
    setBoxQuantities(message,boxes,direct)
    local correction=direct and anyWord(wording,{"actually","instead","correction","make that"})
    if direct and boxes and #boxes==1 and (correction or not row or not row.listedBoxes
        or (#row.listedBoxes==1 and row.listedBoxes[1].name==boxes[1].name)) then
        quantity=boxes[1].quantity or quantity
    end
    local fresh=not row
    local restoring=A.hiddenRows[k]~=nil
    local rank
    if follow then
        A.history.contact(k,row.request,time(),adMatch,quantity)
        rank=A.skill()
        row.replied=time()
        if not row.waiting then row.status="Replied" end
    else
        local required=primary and primary.need
        local away
        if zone and here and knownCity(zone) then away=cityID(zone)~=cityID(here) end
        local rec=A.history.newRequest(k,src,time(),required,detected,boxes,zone,nil,away,adMatch,quantity)
        rank=rec.rank
        rec.above=aboveSkill(boxes,required,rank)
        if not direct then rec.message=plainChat(message,name) end
        if not A.open then return end
        if fresh then
            row={name=name,key=k}
            A.primeCustomer(row,true)
        else
            -- A repost gets its own history entry. Keep the last known
            -- requirement on this active card only, for invitation safety.
            row.previousNeed=row.request.need or row.previousNeed
            row.box,row.listedBoxes,row.boxNumericOnly=nil,nil,nil
            row.keyword,row.keywordOnly=nil,nil
            row.serviceSource=nil
            row.reply,row.whispered=nil,nil
        end
        row.request=rec row.source=src row.savedTypes=boxes
        if not direct then row.original=message end
    end
    showRow(row)
    -- A whisper can confirm an existing request. Conversation alone cannot
    -- grant or revoke permission, and a new public post starts afresh.
    if explicit then row.serviceSource=src end
    if direct then
        rememberWhisper(row,message)
        if adMatch or keyword or (ignored and A.recentAd()) then row.keywordOnly=true end
        if keyword and not row.triedInvite and not activeKeyword(row) then
            row.keyword={at=time(),list=A.db.inviteKeywords,opening=A.history.opening,
                ignore=A.db.adReplyIgnore,ban=A.db.ban}
        end
    end
    if src=="GUILD" and GetGuildInfo then readGuild(row,(GetGuildInfo("player"))) end
    updateBoxes(row,boxes,primary,detected,direct,correction)
    if quantity and row.listedBoxes and #row.listedBoxes==1 then
        row.listedBoxes[1].quantity=quantity
        row.savedTypes=nil
    end
    if ambiguous then row.zone=nil row.locAt=nil
    else location(row,zone) end
    if A.text(guid) and UnitTokenFromGUID then
        local unit=UnitTokenFromGUID(guid)
        if A.text(unit) then A.observe(row,unit) end
    end
    if A.text(guid) and guid:match("^Player%-") then row.guid=guid end
    readGUID(row,guid)
    A.observe(row,"mouseover")
    A.observe(row,"target")
    A.observe(row,A.inGroup(k))
    sync(row)
    if row.zone and here and knownCity(row.zone) then row.request.away=cityID(row.zone)~=cityID(here) end
    A.updateFilter(row,rank,here)
    announce(row,adMatch or keyword or restoring)
    inviteLocalReply(row,true)
    A.refresh()
end
for _,event in ipairs({"CHAT_MSG_CHANNEL","CHAT_MSG_SAY","CHAT_MSG_YELL","CHAT_MSG_WHISPER","CHAT_MSG_GUILD"}) do
    A.register(event,function(msg,name,_,channel,_,_,zoneID,slot,base,_,lineID,guid)
        if not A.IsSecret(channel,zoneID,slot,base) then
            A.hear(msg,name,A.source(event,channel,base),channel,guid,lineID)
        end
    end)
end
A.register("GROUP_ROSTER_UPDATE",function()
    -- A card may no longer exist when the invite is accepted.
    local roster,complete=A.groupRoster(A.history.noteJoin)
    for _,r in pairs(A.rows) do
        local unit=roster[r.key]
        if unit then
            A.observe(r,unit)
            sync(r)
            r.waiting=nil
            r.lastInvite=nil
            r.status=nil
        elseif complete and r.request and r.request.keywordInvite and r.request.acceptedAt then
            A.history.endRequest(r.request,"missed")
        end
    end
    A.applyMarker()
    A.refresh(roster)
end)
local function observeQueuedUnit(unit)
    if not A.text(unit) then return end
    local k=key(A.identity.UnitAddress(unit))
    if not k then return end
    -- Names may arrive after the initial roster event. A target or nameplate
    -- alone is never evidence that the buyer joined the group.
    if unit:match("^party%d+$") or unit:match("^raid%d+$") then A.history.noteJoin(k) end
    local row=A.rows[k]
    if row then A.observe(row,unit) sync(row) inviteLocalReply(row) A.refresh() end
end
A.register("NAME_PLATE_UNIT_ADDED",observeQueuedUnit)
A.register("UNIT_NAME_UPDATE",observeQueuedUnit)
A.register("UPDATE_MOUSEOVER_UNIT",function()
    local r=A.rows[key(A.identity.UnitAddress("mouseover"))]
    if r then A.observe(r,"mouseover") sync(r) inviteLocalReply(r) A.refresh() end
end)
A.register("PLAYER_TARGET_CHANGED",function()
    local k=key(A.identity.UnitAddress("target"))
    local r=k and A.rows[k]
    if r then A.observe(r,"target") sync(r) inviteLocalReply(r) end
    A.refresh()
end)
-- A normal party invite can be the first contact. Only the outgoing invite
-- needs a verified location. CanInvite can be false while the prompt is open.
local function canReverse(r)
    if r.waiting or full() or A.inGroup(r.key) or time()-r.at>300
        or not ((C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit) then return false end
    if IsInGroup() and C_PartyInfo and C_PartyInfo.CanInvite and not C_PartyInfo.CanInvite() then return false end
    A.updateFilter(r,(A.skill()))
    return automatic(r,true)
end

function A.finishReverse(r)
    r.reverseQueued=nil
    if A.rows[r.key]~=r or not r.reverseOpening or r.reverseOpening~=A.history.opening
        or not canReverse(r) then
        if A.open and r.filtered=="Elsewhere" then A.print("Cannot invite "..r.name.." back. They are in "..r.zone..".") end
        r.reverseOpening=nil
        return
    end
    if not r.zone or time()-(r.locAt or 0)>300 then
        if not r.reverseChecked then
            local busy=lookupBusy()
            if busy and not (pendingWho and pendingWho.key==r.key) then
                r.reverseQueued=true
                return
            end
            r.reverseChecked=true
            reversePending=r
            if not busy and not A.locate(r,false) then reversePending=nil end
            return
        end
        A.print("Cannot invite "..r.name.." back. Location unknown.")
        r.reverseOpening=nil
        return
    end
    r.reverseOpening=nil
    if not same(r) then
        A.print("Cannot invite "..r.name.." back. They are in "..r.zone..".")
        return
    end
    if C_PartyInfo and C_PartyInfo.CanInvite and not C_PartyInfo.CanInvite() then
        A.print("Cannot invite "..r.name.." back right now. Check your group and click Invite.")
        return
    end
    r.reverseReady=true
    A.invite(r,false)
    r.reverseReady=nil
end

local function declineParty()
    local decline=DeclineGroup or (C_PartyInfo and C_PartyInfo.DeclineInvite)
    if not decline then A.print("Decline is unavailable on this client.") return end
    local ok,result=pcall(decline)
    if not ok or result==false then A.print("The client could not decline the invitation.") return end
    if StaticPopup_Hide then pcall(StaticPopup_Hide,"PARTY_INVITE") end
    return true
end
A.register("PARTY_INVITE_REQUEST",function(name,tank,healer,damage,_,_,_,guid,quest)
    if not A.open or A.IsSecret(name,tank,healer,damage,quest) or tank or healer or damage or quest then return end
    local ad=A.recentAd()
    if not ad and not (A.db.autoInvite and A.db.reverseInvite) then return end
    local k=key(name)
    if not k or k==key(A.identity.UnitAddress("player")) or A.db.blocked[k] then return end
    local r=activeRow(k)
    if A.hiddenRows[k] or (ad and A.history.opening.suppressed and A.history.opening.suppressed[k]) then return end
    local fresh=not r
    if fresh then
        if (not ad and reverseExcluded[k]) or A.db.advertisers[k] then return end
        r={name=name,key=k,source="PARTY_INVITE",at=time(),request={}}
        A.primeCustomer(r,true)
    end
    readGUID(r,guid)
    A.observe(r,"target")
    A.observe(r,"mouseover")
    if not ad then
        if r.reverseDone or r.reversing or not canReverse(r)
            or (r.zone and time()-(r.locAt or 0)<=300 and not same(r)) then return end
        if not declineParty() then return end
    end
    if fresh then
        r.request=A.history.newRequest(k,"PARTY_INVITE",r.at,nil,ad and "ad_reply" or "party_invite",nil,r.zone,nil,false,not not ad)
        r.original="Incoming party invitation"
    elseif ad then
        A.history.contact(k,r.request,time(),true)
    end
    if fresh or ad then showRow(r) end
    if ad then
        -- The prompt itself is never permission to send a replacement.
        r.keywordOnly=true
        r.reverseOpening,r.reverseQueued=nil,nil
        if reversePending==r then reversePending=nil end
        sync(r)
        A.updateFilter(r,(A.skill()))
        announce(r,true)
        A.refresh()
        if A.db.reverseInvite and r.declinedAd~=ad.id and not A.away() and not InCombatLockdown()
            and not (IsInInstance and IsInInstance()) and not A.inGroup(k) and declineParty() then
            r.declinedAd=ad.id
        end
        return
    end
    r.reverseDone=true
    r.reversing=true
    r.reverseOpening=A.history.opening
    C_Timer.After(.2,function()
        r.reversing=nil
        A.finishReverse(r)
    end)
    if fresh then A.revealShop(true) A.refresh() end
end)

-- Realm-aware Battle.net character selection adapted from Wooty's work. See LICENSE-Wooty.txt.
local ns=A
local function plain(value, kind)
    if value == nil or ns.IsSecret(value) or type(value) ~= kind then
        return nil
    end
    return value
end

local GAME_MODE_CLASS = { [14] = "Plunderstorm", [15] = "WoWHack" } -- as FriendsFrame's CanInviteByGameMode

local function sameRealm(game)
    if C_BattleNet.IsGameAccountOnSameRealm and plain(game.gameAccountID, "number") then
        return C_BattleNet.IsGameAccountOnSameRealm(game.gameAccountID) == true
    elseif GetRealmID and plain(game.realmID, "number") then
        return game.realmID == GetRealmID()
    end
    local realm = plain(game.realmName, "string")
    return realm ~= nil and GetRealmName and realm == GetRealmName()
end

-- Forever says hasRealmInfo; clients without that field give a realmID above 0
local function hasRealm(game)
    if game.hasRealmInfo ~= nil then
        return plain(game.hasRealmInfo, "boolean") == true
    end
    return (plain(game.realmID, "number") or 0) > 0
end

local function invitable(game)
    if type(game) ~= "table" or plain(game.clientProgram, "string") ~= (BNET_CLIENT_WOW or "WoW")
        or plain(game.isOnline, "boolean") ~= true or not hasRealm(game)
        or not plain(game.characterName, "string") or game.characterName == "" or not plain(game.playerGuid, "string")
        or plain(game.isInCurrentRegion, "boolean") == false then
        return false
    end
    if WOW_PROJECT_ID and plain(game.wowProjectID, "number") ~= WOW_PROJECT_ID then
        return false
    end
    local mixed = C_PartyInfo and C_PartyInfo.CanFormCrossFactionParties and C_PartyInfo.CanFormCrossFactionParties()
        and not (C_QuestSession and C_QuestSession.Exists and C_QuestSession.Exists())
    if not mixed and plain(game.factionName, "string") ~= UnitFactionGroup("player") then
        return false
    end
    if WOW_PROJECT_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC and not sameRealm(game) then
        return false
    end
    local otherMode = GAME_MODE_CLASS[plain(game.classID, "number") or 0]
    if C_GameRules and C_GameRules.GetActiveGameMode and Enum and Enum.GameMode then
        local active = C_GameRules.GetActiveGameMode()
        if active ~= (otherMode and Enum.GameMode[otherMode] or Enum.GameMode.Standard) then
            return false
        end
    elseif otherMode then
        return false
    end
    return true
end

-- The account's game accounts: from the friends list when it's there, which
-- lists them all, otherwise the one the account reports.
local function gameAccounts(accountID)
    local list = {}
    local count = BNGetNumFriends and plain(BNGetNumFriends(), "number")
    if count and C_BattleNet.GetFriendAccountInfo and C_BattleNet.GetFriendNumGameAccounts
        and C_BattleNet.GetFriendGameAccountInfo then
        for i = 1, count do
            local account = C_BattleNet.GetFriendAccountInfo(i)
            if account and account.bnetAccountID == accountID then
                for j = 1, plain(C_BattleNet.GetFriendNumGameAccounts(i), "number") or 0 do
                    list[#list + 1] = C_BattleNet.GetFriendGameAccountInfo(i, j)
                end
                return list
            end
        end
    end
    local account = C_BattleNet.GetAccountInfoByID and C_BattleNet.GetAccountInfoByID(accountID)
    list[1] = type(account) == "table" and account.gameAccountInfo or nil
    return list
end

-- The character behind a Battle.net whisper: name, full name to invite, guid. nil if not exactly one.
local function battleNetCharacter(accountID, guid)
    local fits = {}
    for _, game in ipairs(gameAccounts(accountID)) do
        if invitable(game) then
            fits[#fits + 1] = game
        end
    end
    local chosen
    guid = plain(guid, "string")
    if guid and guid:find("^Player%-") then -- the whisper names the character: only that one
        for _, game in ipairs(fits) do
            if game.playerGuid == guid then
                chosen = game
            end
        end
    elseif #fits == 1 then
        chosen = fits[1]
    end
    if not chosen then
        return nil
    end
    local name = chosen.characterName
    if sameRealm(chosen) then
        return name, name, chosen.playerGuid
    end
    local realm = plain(chosen.realmName, "string")
    if ns.db.stripRealm or not realm or realm == "" then
        return nil -- without the realm the invite would go to someone else
    end
    return name, name .. "-" .. realm:gsub("%s", ""), chosen.playerGuid
end

A.register("CHAT_MSG_BN_WHISPER",function(msg,_,_,_,_,_,_,_,_,_,lineID,guid,id,mobile)
    if not (A.db.channels.BN and C_BattleNet) or A.IsSecret(msg,guid,id,mobile) or mobile or not id then return end
    local ok,_,address,playerGuid=pcall(battleNetCharacter,id,guid)
    if ok and address then A.hear(msg,address,"BN",nil,playerGuid,lineID) end
end)
-- Unknown is distinct from available. In particular, an empty AFK command
-- can mark an available player away, so never guess before sending one.
function A.isAFK()
    if not UnitIsAFK then return end
    local ok,afk=pcall(UnitIsAFK,"player")
    if ok and not A.IsSecret(afk) and type(afk)=="boolean" then return afk end
end
function A.away()
    return A.db.afkProtection and A.isAFK()==true
end
local wasAFK,closedByAFK,pendingAdvert
local confirmSeconds=2
local afkFailure="Unable to leave AFK. Please leave AFK manually and try again."
function A.cancelPendingAdvert()
    local request=pendingAdvert
    pendingAdvert=nil
    if request and request.timer then request.timer:Cancel() end
end
A.register("PLAYER_LEAVING_WORLD",A.cancelPendingAdvert)

-- Take the request out of circulation before opening the shop or sending chat.
local function finishAdvert(request,confirmation)
    if pendingAdvert~=request then return end
    A.cancelPendingAdvert()
    if not confirmation then A.print(afkFailure) return end
    wasAFK,closedByAFK=false,false
    request.ready(confirmation)
end
function A.prepareAdvert(ready)
    if pendingAdvert then return end
    local afk=A.isAFK()
    if afk==nil then A.print(afkFailure) return end
    wasAFK=afk
    if not afk then
        closedByAFK=false
        ready()
        return
    end
    A.dismissShopPrompt()
    -- A flag event can fire inside the command. Finish on the original click
    -- whenever the state is already confirmed as the command returns.
    local request={ready=ready,requesting=true,deadline=GetTime()+confirmSeconds}
    pendingAdvert=request
    local accepted=A.requestAFKClear()
    request.requesting=false
    if pendingAdvert~=request then return end
    if A.isAFK()==false then
        finishAdvert(request,"immediate")
    elseif not accepted then
        finishAdvert(request)
    elseif C_Timer.NewTimer then
        request.timer=C_Timer.NewTimer(confirmSeconds,function()
            if pendingAdvert==request then A.updateAFK() end
        end)
    end
end
function A.updateAFK()
    local request=pendingAdvert
    if request and request.requesting then return end
    local afk=A.isAFK()
    if request then
        local now=GetTime()
        if afk==false and now<=request.deadline then
            finishAdvert(request,"delayed")
            return false,false
        end
        if now<request.deadline then return afk,false end
        finishAdvert(request)
    end
    if afk==nil then return end
    local returned=wasAFK and not afk
    -- Consume the closure once, even outside a city.
    local offerOnReturn=returned and (closedByAFK or A.db.showShopInCities)
    if returned then closedByAFK=false end
    wasAFK=afk
    if afk then
        A.dismissShopPrompt()
        if A.open and A.db.afkProtection then
            A.setOpen(false)
            closedByAFK=true
            A.print("Shop closed because you went AFK.")
        end
    end
    return afk,offerOnReturn
end
function A.closeIfAFK(unit)
    if A.IsSecret(unit) or (unit and unit~="player") then return end
    local _,offerOnReturn=A.updateAFK()
    if offerOnReturn and not A.open then A.onAFKReturn() end
end
A.register("PLAYER_FLAGS_CHANGED",A.closeIfAFK)
function A.setOpen(on)
    if on and A.away() then A.print("Leave AFK before opening your shop.") return end
    if on and A.demo then
        A.toggleDemo()
        if A.demo then return end
    end
    if pendingAdvert then
        -- A manual decision supersedes the pending ad and its return event.
        A.cancelPendingAdvert()
        wasAFK,closedByAFK=false,false
    end
    A.dismissShopPrompt()
    if on then closedByAFK=false end
    if not on and A.open then A.clockShop() end
    if on and not A.open then A.clockAt=time() end
    if not on then A.clockAt=nil end
    A.open=on
    A.history.interval(on)
    A.applyMarker()
    if not on then
        if pendingWho then endLookup("Cancelled") end
        reversePending=nil
        for _,list in ipairs({A.rows,A.hiddenRows}) do
            for _,row in pairs(list) do cancelActions(row) clearConversation(row) end
        end
    end
    A.refresh()
end
