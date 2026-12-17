-- Replays the shop, invite, dismissal and report paths from the 0.7.3 update.
return function(A,eq,fire,advance,frames,invites,units,trade,pick,finish,tick)
    local H=A.history
    local function click(b,which) b.scripts.OnClick(b,which or "LeftButton") end
    local function has(s,part) return s:find(part,1,true)~=nil end
    local function reset()
        A.setOpen(false)
        A.rows,A.order,A.session={},{},{}
        A.trade=nil
        A.init({})
        A.db.sound=false
        A.showBar(true)
        A.refresh()
    end
    local function whisper(name,text)
        fire("CHAT_MSG_WHISPER",text,name)
        return A.rows[A.identity.Key(name)]
    end
    local function card(name)
        for _,f in ipairs(frames) do
            if f.ask and f.original and f.data and f:IsShown() and f.data.name==name then return f end
        end
    end
    local function channel(name,text)
        fire("CHAT_MSG_CHANNEL",text,name,nil,"2. Trade - City",nil,nil,2,2,"Trade")
    end
    local zone="Elwynn Forest"
    GetRealZoneText=function() return zone end
    local function go(to)
        zone=to
        fire("ZONE_CHANGED_NEW_AREA")
    end
    local shift=false
    IsShiftKeyDown=function() return shift end
    local function group(first,last)
        units.party1=first and {first,last,40} or nil
        GetNumSubgroupMembers=function() return first and 1 or 0 end
        GetNumGroupMembers=function() return first and 2 or 0 end
        IsInGroup=function() return first~=nil end
        fire("GROUP_ROSTER_UPDATE")
    end
    local function prompted() return A.closeShopPrompt and A.closeShopPrompt:IsShown() or false end
    reset()
    group()
    go("Elwynn Forest")
    for _,city in ipairs({"Stormwind City","Orgrimmar","Thunder Bluff","Ironforge","Undercity","Darnassus"}) do
        A.showBar(false)
        go("Booty Bay")
        eq(A.bar:IsShown(),false,"non-capital does not reveal bar")
        go(city)
        eq(A.bar:IsShown(),true,"entering "..city)
        eq(A.open,false,"arrival does not start billing")
        A.showBar(false)
        fire("PLAYER_ENTERING_WORLD")
        eq(A.bar:IsShown(),false,"duplicate event respects manual hide")
        go("Elwynn Forest")
        eq(prompted(),false,"closed shop never prompts")
    end
    local inCombat=true
    InCombatLockdown=function() return inCombat end
    go("Stormwind City")
    eq(A.bar:IsShown(),false,"secure bar waits until combat ends")
    inCombat=false
    fire("PLAYER_REGEN_ENABLED")
    eq(A.bar:IsShown(),true,"deferred show")
    local destinations={}
    A.db.adChannels.SAY=true
    GetChannelList=function() return 1,"General - Stormwind City",false,2,"Trade - City",false end
    MenuUtil={CreateContextMenu=function(_,build)
        build(nil,{CreateTitle=function() end,CreateButton=function(_,label,fn) destinations[label]=fn end})
    end}
    click(A.bar.ad)
    eq(A.open,false,"menu does not open shop")
    local send=C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage=function() return false end
    destinations.Say()
    eq(A.open,false,"failed post remains closed")
    eq(#A.db.history.ads,0,"failed post not timed")
    C_ChatInfo.SendChatMessage=send
    A.db.enabled.yell=false
    destinations.Say()
    eq(A.open,false,"disabled advert leaves shop closed")
    A.db.enabled.yell=true
    local first=time()
    destinations["1. General - Stormwind City"]()
    eq(A.open,true,"successful ad opens shop")
    eq(A.db.history.intervals[1].opened,first,"ad starts session")
    eq(A.db.history.ads[1].interval,A.db.history.active,"first ad associated with opening")
    advance(65)
    destinations.Say()
    advance(1)
    destinations.Say()
    local tip={lines={},channels={}}
    function tip:SetOwner(b) self.owner=b end
    function tip:GetOwner() return self.owner end
    function tip:SetText(s) self.title=s end
    function tip:ClearLines() self.channels={} self.lines={} end
    function tip:AddLine(s) self.lines[#self.lines+1]=s end
    function tip:AddDoubleLine(k,v) self.channels[#self.channels+1]=k self.channels[k]=v end
    function tip:Show() self.visible=true end
    function tip:Hide() self.visible=false end
    function tip:IsShown() return self.visible end
    local oldTip=GameTooltip
    GameTooltip=tip
    local ad=A.bar.ad
    ad.scripts.OnEnter(ad)
    eq(#tip.channels,2,"only used channels, one timer each")
    eq(tip.channels["Say:"],"1 sec","blocked repeat does not reset cooldown")
    eq(tip.channels["General:"],"1 min 6 sec","independent channel timers")
    eq(table.concat(tip.lines,"|")," |Right Click to Update AD","only edit hint below AD history, no shop clock")
    eq(H.opening.since,first,"opening clock not reset by second ad")
    advance(1)
    tick()
    eq(tip.channels["Say:"],"2 sec","live hover timer")
    ad.scripts.OnLeave(ad)
    eq(ad.scripts.OnUpdate,nil,"timer stops off hover")
    local toggle=A.bar.switch
    toggle.scripts.OnEnter(toggle)
    eq(tip.lines[1],"Shop open for 1m 07s","shop clock stays on shop button")
    eq(tip.lines[2],"Open today   1m 07s","today includes unclocked seconds")
    toggle.scripts.OnLeave(toggle)
    go("Elwynn Forest")
    eq(prompted(),true,"leaving an open capital prompts")
    eq(A.open,true,"waiting for user choice")
    click(A.closeShopPrompt.stay)
    fire("ZONE_CHANGED_NEW_AREA")
    eq(prompted(),false,"no duplicate prompts")
    eq(A.open,true,"keep open")
    eq(H.opening.since,first,"shop timers survive zone splits")
    go("Ironforge")
    eq(A.open,true,"arrival preserves open shop")
    go("Dun Morogh")
    click(A.closeShopPrompt.close)
    eq(prompted(),false,"close hides confirmation")
    eq(A.open,false,"close choice honored")
    eq(A.bar:IsShown(),true,"close retains visible bar")
    eq(H.opening,nil,"timers reset")
    local count=#invites
    local total=#A.db.requests
    whisper("Closed One","inv")
    whisper("Closed Two","I got 5")
    whisper("Closed Two","where are you?")
    eq(#A.db.requests,total,"generic DMs after closing ignored")
    advance(1200)
    whisper("Late Ask","Still doing LP?")
    local missed=A.db.requests[#A.db.requests]
    eq(H.outcome(missed),"missed","explicit LP after leaving")
    eq(#invites,count,"no invite while closed")
    eq(next(A.rows),nil,"no closed-shop queue")
    eq(has(A.exportTable("requests"),",None,missed,none,"),true,"missed request in export")
    eq(has(A.exportTable("requests"),"Still doing LP?"),false,"closed whisper private")
    eq(has(A.marketReport(),"Missed whispers   1"),true,"missed in Market")
    A.setOpen(true)
    ad.scripts.OnEnter(ad)
    eq(#tip.channels,0,"reopening shows no prior channels")
    ad.scripts.OnLeave(ad)
    GameTooltip=oldTip
    eq(whisper("Later Ask","inv"),nil,"opening again does not revive previous ads")
    go("Ironforge")
    destinations["2. Trade - City"]()
    A.showBar(false)
    if has(A.bar.queue.txt,"Hide Jobs") then click(A.bar.queue) end
    local friend=whisper("Guild Mate","Want to run ZF?")
    eq(A.bar:IsShown(),true,"personal DM opens board in response window")
    click(card(friend.name).remove,"RightButton")
    A.showBar(false)
    local row=whisper("New Ask","I got 5")
    eq(A.bar:IsShown(),true,"ad reply reveals hidden board")
    local entry=card("New Ask")
    eq(entry.ask:IsShown(),true,"quantity-only card shows Ask boxes")
    eq(row.quantity,5,"estimated quantity")
    eq(entry.targetEdge:GetWidth()>=1,true,"four-button arrangement has a right edge")
    local four=entry.target.point[4]
    local id=row.request.id
    local before=#A.db.requests
    click(entry.remove,"RightButton")
    eq(A.rows[row.key],nil,"false positive gone")
    eq(#A.db.requests,before-1,"false positive removed from history")
    eq(has(A.exportTable("requests"),"I got 5"),false,"false positive excluded from CSV")
    eq(has(A.marketReport(),"Requests   "..(before-1)),true,"false positive excluded from demand")
    eq(A.db.blocked[row.key],nil,"no block on false positive")
    advance(1)
    destinations.Say()
    local fresh=whisper("New Ask","where are you?")
    eq(fresh.request.id>id,true,"same customer gets a new request")
    eq(fresh.quantity,nil,"no stale quantity")
    eq(fresh.adReply,H.opening.last.id,"no false-positive ad attribution retained")
    click(card("New Ask").remove)
    eq(H.outcome(fresh.request),"pending","left click retains active request")
    eq(select(2,A.exportTable("requests")),before,"left click keeps request in CSV")
    eq(has(A.exportTable("requests"),"where are you?"),false,"hidden private text excluded")
    local blocker=whisper("Spam Person","inv")
    shift=true
    click(card("Spam Person").remove)
    shift=false
    eq(A.db.blocked[blocker.key]~=nil,true,"shift-click block")
    eq(whisper("Spam Person","inv"),nil,"blocked whisper not re-added")
    A.db.scale=0.95
    channel("Tifa Locknload","LF rogue to open [Thorium Lockbox] x2 in IF, will tip :)")
    eq(card("Tifa Locknload"),nil,"new default hides Thorium from a 180 rogue")
    A.db.hideHigh=false A.refresh()
    entry=card("Tifa Locknload")
    eq(entry.ask:IsShown(),false,"named box card has three buttons")
    eq(entry.target.point[4]<four,true,"three-button target moved left")
    for _,scale in ipairs({.70,.85,.95,1,1.25}) do
        entry.target.GetEffectiveScale=function() return scale end
        A.refresh()
        eq(entry.targetEdge:GetWidth()*scale>=.999,true,"one physical pixel or more at "..scale)
        eq(entry.targetEdge.point[1],"BOTTOMRIGHT","edge anchored to button")
    end
    reset()
    A.setOpen(true)
    local buyer="Mae Berry"
    local request=whisper(buyer,"Iron Lockbox in IF").request
    local current=card(buyer)
    click(current.inv)
    eq(H.inviteStatus(request),"pending","sent invite pending")
    click(current.remove)
    eq(H.outcome(request),"invited","dismissal preserves invitation")
    group("Mae","Hill")
    eq(H.inviteStatus(request),"pending","no surname collision")
    group("Mae","Berry")
    eq(H.inviteStatus(request),"accepted","join after dismissal")
    eq(has(A.exportTable("requests"),",None,invited,accepted,"),true,"CSV shows accepted invite")
    group()
    trade("Mae","Berry");pick();finish(false)
    eq(H.outcome(request),"completed","late trade replaces invited outcome")
    eq(H.inviteStatus(request),"accepted","accepted retained on completion")
    eq(has(A.exportTable("requests"),",None,completed,accepted,"),true,"completed request retains acceptance")
    eq(has(WootyLockpickingReceipt.title.txt,"#"),false,"receipt has no job number")
    local manual=whisper("Manual Buyer","LP?").request
    click(card("Manual Buyer").remove)
    fire("CHAT_MSG_SYSTEM","You have invited |Hplayer:Manual Buyer|h[Manual Buyer]|h to join your group.")
    eq(H.outcome(manual),"invited","manual invitation after dismissal")
    units.target={"Manual","Buyer",40}
    fire("UNIT_NAME_UPDATE","target")
    eq(H.inviteStatus(manual),"pending","targeting a customer is not a group join")
    units.target=nil
    group("Unknown","Member")
    units.party1={"Manual","Buyer",40}
    fire("UNIT_NAME_UPDATE","party1")
    eq(H.inviteStatus(manual),"accepted","late party name after dismissal")
    group()
    local silent=whisper("Slow Buyer","Iron Lockbox in IF").request
    click(card("Slow Buyer").inv)
    click(card("Slow Buyer").remove)
    count=#invites
    advance(31)
    A.tick()
    eq(#invites,count,"no auto reinvites")
    eq(H.inviteStatus(silent),"not_accepted","no observed join")
    eq(has(A.exportTable("requests"),",invited,not_accepted,"),true,"not accepted in CSV")
    local reject=whisper("Other Party","Iron Lockbox in IF").request
    click(card("Other Party").inv)
    fire("CHAT_MSG_SYSTEM","Other Party is already in a party.")
    eq(H.inviteStatus(reject),"not_accepted","already grouped")
    A.db.hideHigh=true
    local high=whisper("Sky High","Heavy Junkbox in IF").request
    eq(H.outcome(high),"filtered","hidden outcome")
    eq(high.lastFilter,"Above skill","filter reason retained")
    eq(has(A.exportTable("requests"),"Above skill,filtered"),true,"filter reason in CSV")
    local old=H.inviteStatus({invited=true})
    eq(old,"unknown","never invent old acceptance")
    local job=A.db.jobs[1]
    A.init(A.db)
    eq(H.outcome(request),"completed","visit survives reload")
    eq(H.inviteStatus(request),"accepted","acceptance survives reload")
    eq(job.requestID,request.id,"relationships retained internally")
    for _,header in pairs(A.exportHeaders) do eq(has(header,"_id"),false,"no export IDs") end

    reset()
    A.setOpen(true)
    A.db.inviteKeywords="sunflower"
    local lead=whisper("Petal Rose","sunflower in IF").request
    group("Petal","Rose")
    eq(H.inviteStatus(lead),"accepted","keyword customer joined")
    eq(H.outcome(lead),"invited","group membership alone is not a trade")
    units.party1=nil
    fire("GROUP_ROSTER_UPDATE")
    eq(H.outcome(lead),"invited","missing roster name is not a departure")
    group()
    eq(H.outcome(lead),"missed","left group before trading")
    eq(H.inviteStatus(lead),"accepted","a missed customer can have accepted")
    eq(#A.db.jobs,0,"no job for departing customer")
    trade("Petal","Rose");pick();finish(false)
    eq(H.outcome(lead),"completed","late trade replaces a missed keyword invite")
    eq(#A.db.history.customers,1,"one customer after late trade")
    eq(has(A.marketReport(),"Missed whispers   0"),true,"late trade clears missed count")
    whisper("Lily Moss","sunflower in IF")
    channel("Lily Moss","LF rogue to open Iron Lockbox in IF")
    trade("Lily","Moss");pick();finish(false)
    eq(has(A.marketReport(),"Missed whispers   0"),true,"later Trade post cannot make a served customer missed")
    local declined=whisper("Rose Bud","sunflower in IF").request
    fire("CHAT_MSG_SYSTEM","Rose Bud declines your group invitation.")
    eq(H.outcome(declined),"missed","declined keyword invitation")
    A.init(A.db)
    eq(A.db.inviteKeywords,"sunflower","keywords persist")
    eq(H.outcome(declined),"missed","missed outcome persists")
    eq(has(A.marketReport(),"Missed whispers   1"),true,"only declined customer missed after reload")
end
