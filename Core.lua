local _, A = ...
A.rows = {}
A.order = {}
A.events = {}
A.session = {}
A.templates = {
    {"ad", "Channel advert", "Rogue opening lockboxes at %location%. Lockpicking %skill%. Tips welcome!"},
    {"yell", "Nearby advert (Say and Yell)", "Got a locked box? Bring it to me at %location%! Lockpicking %skill%."},
    {"ask", "Ask which boxes", "Which boxes would you like opened, %name%? Link one and let me know where you are."},
    {"offer", "Offer to pick", "I can help with your %box%. Meet me at %location%."},
    {"invite", "After inviting", "Invitation sent, %name%! I'm at %location%. Put your first box in the bottom trade slot."},
    {"group", "Customer already grouped", "Looks like you're grouped, %name%. Leave your party if you'd like an invite."},
    {"high", "Box above my skill", "Your %box% takes %need% Lockpicking. My skill is %skill%."},
    {"move", "Box in the wrong slot", "Could you move your %box% to the bottom slot marked Will not be traded? That keeps it in your bags."},
    {"tip", "Thank a customer who tipped", "Thank you for the %tip% tip, %name%! Good luck with your loot!"},
    {"free", "Thank a customer without a tip", "Enjoy the loot, %name%! You're welcome back anytime."},
    {"remind", "Optional tip reminder", "Hi %name%, tips are welcome if you'd like to leave one. Thanks for stopping by!"},
}
-- Saved key, English label and first-use default for both Targeting grids.
A.channels = {
    {"GENERAL","General",true}, {"TRADE","Trade",true}, {"YELL","Yell",true},
    {"SAY","Say",false}, {"SERVICES","Services",false}, {"TRADELOCAL","TradeLocal",false},
    {"GUILD","Guild",false},
}
function A.IsSecret(...)
    if not issecretvalue then return false end
    for i=1, select("#", ...) do if issecretvalue((select(i,...))) then return true end end
    return false
end
function A.text(v)
    return not A.IsSecret(v) and type(v)=="string" and v~="" and v or nil
end
-- guild is a guild name, false for a confirmed guildless character, or nil if unknown.
function A.mergeCustomer(into,from)
    into.class=from.class or into.class
    into.race=from.race or into.race
    if from.guild~=nil then into.guild=from.guild end
end
function A.print(s) print(A.UI.TITLE.."  "..s) end
function A.moreRecent(j,prior)
    if not prior then return true end
    if j.last~=prior.last then return j.last>prior.last end
    local a,b=j.trades or {},prior.trades or {}
    local x,y=a[#a] and a[#a].id or j.id,b[#b] and b[#b].id or prior.id
    if x~=y then return x>y end
    return j.id>prior.id
end
local profileTables={"messages","enabled","route","channels","adChannels","blocked","advertisers","jobs","requests","spots","skipClasses","shopSeconds","personalBoxes"}
local function validMailUnits(entry)
    if type(entry)~="table" or type(entry.units)~="table" then return false end
    for _,unit in ipairs(entry.units) do
        if type(unit)~="table" then return false end
    end
    return true
end
-- Check structures used during login before defaults or history updates touch
-- the saved table. An incomplete mailbox must never look like an empty one.
function A.profileProblem(saved)
    if type(saved)~="table" then return "profile" end
    for _,k in ipairs(profileTables) do
        if saved[k]~=nil and type(saved[k])~="table" then return k end
    end
    local mail=saved.mail
    if mail~=nil then
        if type(mail)~="table" or type(mail.pending)~="table" or type(mail.orders)~="table" then return "mail" end
        for _,letter in ipairs(mail.pending) do
            if not validMailUnits(letter) then return "pending mail" end
        end
        for _,order in ipairs(mail.orders) do
            if not validMailUnits(order) or not (A.text(order.key) or A.identity.Key(order.name)) then return "mail orders" end
        end
    end
    for _,job in ipairs(saved.jobs or {}) do
        if type(job)~="table" or not A.text(job.key) or type(job.id)~="number" or type(job.trades)~="table" then
            return "jobs"
        end
    end
    return A.history.profileProblem(saved.history)
end
function A.init(saved)
    A.db=saved
    for _,k in ipairs(profileTables) do
        saved[k]=saved[k] or {}
    end
    for _,t in ipairs(A.templates) do
        saved.route[t[1]]=saved.route[t[1]] or "whisper"
        if saved.messages[t[1]]==nil then saved.messages[t[1]]=t[3] end
        if saved.enabled[t[1]]==nil then saved.enabled[t[1]]=t[1]~="remind" end
    end
    for _,c in ipairs(A.channels) do
        local key,default=c[1],c[3]
        if saved.channels[key]==nil then saved.channels[key]=default end
        if saved.adChannels[key]==nil then saved.adChannels[key]=default end
    end
    -- Direct messages retain their own saved switches outside the channel grids.
    if saved.channels.WHISPER==nil then saved.channels.WHISPER=true end
    if saved.channels.BN==nil then saved.channels.BN=true end
    if saved.joinChannel then saved.leaveLegacyChannel=true end
    saved.joinChannel=nil
    -- A pre-0.7.1 profile could be on by default. Require a fresh opt-in once.
    if not saved.singleInvitePolicy then
        saved.autoInvite=false
        saved.singleInvitePolicy=true
    end
    saved.retries=nil
    local defaults={adReplies=true,adReplyIgnore="",showShopInCities=true,
        autoInvite=false,inviteKeywords="",rogueSound="off",rogueChannel="SFX",sound=true,scale=1,ban="",extra="",buy="",useRaid=false,
        showPopup=true,minimap=true,minimapIcon="rogue",afkProtection=true,shortCityNames=false,price=0,soundID=5274,lockBar=false,markInParty=false,soundChannel="Master",hideHigh=true,hideAway=true,reverseInvite=false,raidMark=1,manualRank=0}
    for k,v in pairs(defaults) do if saved[k]==nil then saved[k]=v end end
    local minutes=tonumber(saved.adReplyMinutes)
    if not minutes or minutes~=minutes then minutes=2 end
    saved.adReplyMinutes=math.max(1,math.min(10,math.floor(minutes+.5)))
    saved.adReplyInvite=nil
    saved.adReplyExtra=nil
    if saved.soundID==8820 or saved.soundID==8960 then saved.soundID=287276 end
    saved.rogueVolume=nil -- advert playback follows the selected game channel
    if A.resetLookups then A.resetLookups() end
    A.history.init()
    A.mail.init()
    A.recent={}
    A.lastReceipt=nil
    for _,j in ipairs(saved.jobs) do
        if j.source~="mail" and A.moreRecent(j,A.recent[j.key]) then A.recent[j.key]=j end
        if A.moreRecent(j,A.lastReceipt) then A.lastReceipt=j end
    end
end
local catalog={
    {4632,1,"Ornate Bronze Lockbox"},{4633,25,"Heavy Bronze Lockbox"},{4634,70,"Iron Lockbox"},
    {4636,125,"Strong Iron Lockbox"},{4637,175,"Steel Lockbox"},{4638,225,"Reinforced Steel Lockbox"},
    {5758,225,"Mithril Lockbox"},{5759,225,"Thorium Lockbox"},{5760,225,"Eternium Lockbox"},
    {16882,1,"Battered Junkbox"},{16883,70,"Worn Junkbox"},{16884,175,"Sturdy Junkbox"},{16885,250,"Heavy Junkbox"},
    {6354,1,"Small Locked Chest"},{6355,70,"Sturdy Locked Chest"},{13875,175,"Ironbound Locked Chest"},{13918,250,"Reinforced Locked Chest"}
}
A.catalog=catalog
local byID,byName,phrases={},{},{}
for _,r in ipairs(catalog) do
    local name=r[3]:lower()
    byID[r[1]],byName[name]=r,r
    phrases[#phrases+1]={r,name}
    local short,count=name:gsub(" lockbox$"," box")
    if count>0 then phrases[#phrases+1]={r,short} end
end
function A.catalogName(id,name)
    local row=byID[id] or (name and byName[name:lower()])
    return row and row[3]
end
function A.box(name,link)
    if A.excludedContainer(name) then return end
    local id=link and tonumber(link:match("item:(%d+)"))
    local lower=name and name:lower()
    local r=byID[id] or byName[lower]
    if r then return {id=r[1],need=r[2],name=name or r[3]} end
    if lower and (lower:find("lockbox",1,true) or lower:find("junkbox",1,true) or lower:find("locked chest",1,true)) then
        return {id=id,name=name}
    end
end
-- Match linked items, bracketed names and catalog names in ordinary chat.
-- Longer names win when one box name contains another (e.g. Strong Iron).
function A.chatBoxes(message)
    local text=message:gsub("|Hitem:(%d+)[^|]*|h(%[[^%]]+%])|h", function(id,label)
        return label.."#"..id.."#"
    end)
    local matches={}
    for left,name,right in text:gmatch("()%[([^%]]+)%]()") do
        local id=text:sub(right):match("^#(%d+)#")
        local box=A.box(name,id and "item:"..id)
        local generic=name:lower()
        if box and (box.id or (generic~="lockbox" and generic~="junkbox" and generic~="locked chest")) then
            matches[#matches+1]={left,right-1,box}
        end
    end
    local lower=text:lower()
    local function matchName(entry,phrase)
        local start=1
        while true do
            local left,right=lower:find(phrase,start,true)
            if not left then break end
            if left==1 or not lower:sub(left-1,left-1):match("%w") then
                matches[#matches+1]={left,right,A.box(entry[3])}
            end
            start=right+1
        end
    end
    for _,p in ipairs(phrases) do matchName(p[1],p[2]) end
    if #matches==0 then return matches end
    table.sort(matches,function(a,b) return a[1]<b[1] or a[1]==b[1] and a[2]>b[2] end)
    local boxes,seen,last={}, {},0
    for _,match in ipairs(matches) do
        if match[1]>last then
            local box=match[3]
            local key=box.id or box.name:lower()
            if not seen[key] then boxes[#boxes+1]=box; seen[key]=true end
            last=match[2]
        end
    end
    return boxes
end
function A.pickLockName()
    return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(1804))
        or (GetSpellInfo and GetSpellInfo(1804)) or "Pick Lock"
end
function A.skill()
    if C_SkillInfo then
        local lookup=C_SkillInfo.GetSkillLineInfoByID
        local info=lookup and lookup(633)
        if info and type(info.rank)=="number" then return info.rank,info.maxRank end
        if C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
            for index=1,C_SkillInfo.GetNumSkillLines() do
                info=C_SkillInfo.GetSkillLineInfo(index)
                if info and not info.isHeader and (info.skillID==633 or info.name=="Lockpicking") and type(info.rank)=="number" then
                    return info.rank,info.maxRank
                end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i=1,GetNumSkillLines() do
            local name,header,_,rank,_,_,cap=GetSkillLineInfo(i)
            if not header and name=="Lockpicking" then return rank,cap end
        end
    end
    if GetProfessions and GetProfessionInfo then
        for _,idx in pairs({GetProfessions()}) do
            local name,_,rank,cap,_,_,line=GetProfessionInfo(idx)
            if line==633 or name=="Lockpicking" then return rank,cap end
        end
    end
    local manual=A.db and A.db.manualRank
    if manual and manual>0 then return manual end
end
function A.colorNeed(need,rank)
    rank=rank or A.skill()
    if not rank or not need then return "|cffaaaaaa" end
    local gap=rank-need
    if gap<0 then return "|cffff6565" end
    if gap<25 then return "|cffffa040" end
    if gap<50 then return "|cffffdc45" end
    if gap<100 then return "|cff68db80" end
    return "|cffaaaaaa"
end
function A.zone() return A.text(GetRealZoneText and GetRealZoneText()) or A.text(GetZoneText and GetZoneText()) end
function A.money(c)
    c=c or 0
    local parts={}
    local gold,silver,copper=math.floor(c/10000),math.floor(c/100)%100,c%100
    if gold>0 then parts[#parts+1]=gold.."g" end
    if silver>0 then parts[#parts+1]=silver.."s" end
    if copper>0 or #parts==0 then parts[#parts+1]=copper.."c" end
    return table.concat(parts," ")
end
-- Price is a suggested amount per job, never an amount to bill.
function A.parsePrice(value)
    local s=value:lower():gsub("%s","")
    if s=="" or s=="0" then return 0 end
    if s:match("^%d+$") then s=s.."c" end
    local amount=0
    for _,unit in ipairs({{"g",10000},{"s",100},{"c",1}}) do
        local digits,rest=s:match("^(%d+)"..unit[1].."(.*)$")
        if digits then
            amount=amount+tonumber(digits)*unit[2]
            s=rest
        end
    end
    if s=="" and amount<=2147483647 then return amount end
end
local initials={["Stormwind City"]="SW",Stormwind="SW",Ironforge="IF",Darnassus="DARN",
    Orgrimmar="ORG",Undercity="UC",["Thunder Bluff"]="TB"}
function A.expand(key,row)
    row=row or {}
    local zone=A.zone() or "location unknown"
    local spot=A.db.spots[zone]
    if A.db.shortCityNames then zone=initials[zone] or zone end
    local b=row.box or {}
    local vars={price=A.money(A.db.price),name=row.name or "friend",level=row.level or "?",zone=zone,location=spot and spot~="" and (spot..", "..zone) or zone,
        skill=A.skill() or "?",box=b.name or "lockbox",need=b.need or "?",tip=A.money(row.tip),boxes=row.boxes or 0}
    return (A.db.messages[key] or ""):gsub("%%([%a]+)%%",function(k) return tostring(vars[k:lower()] or ("%"..k.."%")) end)
end
local function sendChat(...)
    local send=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send then return false end
    local ok,result=pcall(send,...)
    return ok and not A.IsSecret(result) and (result==nil or result==0 or result==true)
end
-- Only the manual advert path can request this empty chat command.
function A.requestAFKClear()
    -- Forever's /afk handler uses a separate leave confirmation in rated matches.
    if C_PvP and C_PvP.IsInRatedMatchWithDeserterPenalty then
        local ok,penalty=pcall(C_PvP.IsInRatedMatchWithDeserterPenalty)
        if not ok or A.IsSecret(penalty) or penalty~=false then return false end
    end
    return A.isAFK()==true and sendChat("","AFK")
end
function A.validMessage(line)
    if not A.text(line) or not line:find("%S") then return false end
    if #line>255 then A.print("Message exceeds the chat limit after filling its placeholders.") return false end
    return true
end
function A.send(line,kind,target,quiet)
    if not A.validMessage(line) then return false end
    if not sendChat(line,kind,nil,target) then
        if not quiet then A.print("The client declined the message.") end
        return false
    end
    return true
end
function A.message(key,row)
    if not A.db.enabled[key] or not row or not row.name then return false end
    local kind="WHISPER"
    if key~="invite" and key~="group" and A.db.route[key]=="group" and A.inGroup and A.inGroup(row.key) then kind=IsInRaid() and "RAID" or "PARTY" end
    return A.send(A.expand(key,row),kind,kind=="WHISPER" and row.name or nil)
end
function A.register(event,fn)
    A.events[event]=A.events[event] or {}
    table.insert(A.events[event],fn)
end
