-- Ad detection, invitation and attribution share the same conversation, but
-- reporting must only count real trades. Run after the other client fixtures.
return function(A,eq,fire,advance,objects,chat,invites)
    local H=A.history
    local panel=WootyLockpickingReceipt
    local function click(b) b.scripts.OnClick(b) end
    local function contains(s,part) return s:find(part,1,true)~=nil end
    local function reset()
        A.open=false
        A.rows,A.order,A.session={},{},{}
        A.trade=nil
        A.init({})
        A.db.sound=false
        A.setOpen(true)
    end
    local function whisper(name,msg)
        fire("CHAT_MSG_WHISPER",msg,name)
        return A.rows[A.identity.Key(name)]
    end
    local function serve(name,amount)
        local k=A.identity.Key(name)
        local r=A.rows[k]
        local j=A.record({key=k,name=name,box=A.box("Iron Lockbox"),picked=true,
            request=r and r.request,source=r and r.source,zone=A.zone(),money=amount},time())
        if r then A.dismiss(k,false,"completed") end
        A.showSummary(j)
        return j
    end
    IsInInstance=function() return false end
    IsInGroup=function() return false end
    IsInGuild=function() return false end
    C_FriendList={}
    reset()
    eq(A.db.adReplies,true,"enabled when upgraded")
    eq(A.db.adReplyMinutes,2,"default response window")
    eq(A.db.adReplyInvite,nil,"no automatic local ad invites")
    eq(A.db.autoInvite,false,"ordinary invites remain manual")
    eq(whisper("Cold Caller","I got 5"),nil,"no prior ad")
    local count=#invites
    local outside=H.ad("Guild","ad","Too early")
    advance(1)
    local trade=H.ad("Trade","ad","Channel one")
    advance(13)
    local nearby=H.ad("SAY","yell","Nearby")
    advance(2)
    local general=H.ad("General","ad","Channel two")
    eq(H.adList(general.id),H.adLabel(trade).."; "..H.adLabel(general).."; "..H.adLabel(nearby),"15 seconds inclusive, Trade first")
    eq(contains(A.previewAdReply("I got 5"),"5 boxes · Type unknown"),true,"preview quantity")
    eq(#A.db.requests,0,"preview is read-only")
    local after=C_Timer.After
    local function holdPopup() end
    C_Timer.After=holdPopup
    local buyer="Ash Willow"
    local row=whisper(buyer,"I got 5")
    local popup=WootyLockpickingRequest
    eq(popup:IsShown(),true,"new ad reply popup")
    eq(popup.row,row,"popup belongs to new request")
    eq(popup.ask:IsShown(),true,"ask button on popup")
    eq(contains(popup.detail.txt,"5 boxes · Type unknown"),true,"quantity on popup")
    C_Timer.After=after
    eq(row.quantity,5,"quantity parsed")
    eq(row.box,nil,"quantity is not a skill")
    eq(row.request.need,nil,"no invented skill")
    eq(row.adReply,general.id,"latest own ad chosen")
    eq(#invites,count,"no invitation with unknown location")
    eq(contains(A.exportTable("requests"),"5 boxes · Type unknown"),true,"request estimate exported")
    local later=H.ad("YELL","yell","After the whisper")
    whisper(buyer,"I'm in SW")
    eq(#invites,count,"confirmed location alone cannot invite an ad reply")
    A.db.inviteKeywords="inv"
    whisper(buyer,"inv")
    eq(#invites,count+1,"keyword invites confirmed customer once without a type")
    eq(invites[#invites],buyer,"right recipient")
    local messages=#chat
    fire("CHAT_MSG_SYSTEM",buyer.." is already in a group.")
    advance(31)
    A.tick()
    whisper(buyer,"I got 5")
    eq(#invites,count+1,"no reinvite after 30 seconds")
    eq(#chat,messages+1,"one group warning")
    eq(row.adReply,general.id,"reposted whisper does not reset snapshot")
    whisper(buyer,"Can you open my Iron Lockbox?")
    eq(row.box.need,70,"named box follow-up")
    eq(row.adReply,general.id,"later question keeps ad snapshot")
    eq(popup.ask:IsShown(),false,"follow-up removes Ask boxes")
    local job=serve(buyer,10000)
    eq(job.adResponse,true,"automatically marked")
    eq(job.adID,general.id,"first whisper controls credit")
    eq(job.boxes,1,"estimate never counts as a sale")
    local ads=H.jobAds(job)
    eq(#ads,3,"exact candidate count")
    eq(ads[1],trade,"Trade first")
    eq(ads[2],general,"nonlocal second")
    eq(ads[3],nearby,"local last")
    eq(panel.ad.txt,"Undo ad response","only Undo shown on the receipt")
    eq(H.attribute(job,true,later),nil,"later ad rejected")
    eq(H.attribute(job,true,outside),nil,"outside group rejected")
    eq(panel.adChoices,nil,"no list or ad picker")
    eq(job.adID,general.id,"latest remains credited")
    advance(5)
    eq(serve(buyer,0),job,"same job")
    eq(job.adID,general.id,"second trade retains attribution")
    eq(job.boxes,2,"actual boxes counted")
    eq(job.tip,10000,"tip counted once")
    local csv,n=A.exportTable("sales")
    eq(n,1,"single sale row")
    eq(contains(csv,H.adList(general.id,true)),true,"candidate group on sale")
    eq(contains(csv,"advertisement_response"),true,"ad source")
    eq(contains(A.marketReport(),"Jobs marked as responses   1"),true,"one response in market stats")
    click(panel.ad)
    eq(job.adResponse,nil,"undo")
    eq(job.adID,nil,"credit cleared")
    eq(panel.ad.txt,"Mark ad response","undo restores mark button")
    H.ad("Party","ad","Later")
    whisper(buyer,"how much?")
    serve(buyer,0)
    eq(job.adID,nil,"undo retained on later box")
    click(panel.ad)
    eq(job.adID,general.id,"mark uses original latest without picker")
    A.init(A.db)
    A.showSummary(job)
    eq(H.jobAds(job)[2],general,"snapshot stable after reload")
    eq(#H.jobAds(job),3,"group stable after reload")

    -- Exercise incoming whispers independently of the slash-command preview.
    reset()
    local picked="ive got a one need picked"
    local estimate="1 box · Type unknown"
    eq(A.db.adReplyExtra,nil,"no phrase setting")
    eq(A.db.showPopup,true,"new request popups enabled")
    count,messages=#invites,#chat
    C_Timer.After=holdPopup
    local function rejected(name,msg)
        local before=#A.db.requests
        eq(whisper(name,msg or picked),nil,"no card for "..name)
        eq(#A.db.requests,before,"no request for "..name)
        eq(popup:IsShown(),false,"no popup for "..name)
    end
    rejected("Before Advert")
    H.ad("General","ad","Earlier")
    advance(1)
    local latest=H.ad("Trade","ad","Latest")
    local function checkReply(name,msg,quantity)
        quantity=quantity or 1
        local label=quantity==1 and estimate or quantity.." boxes · Type unknown"
        local requests,cards=#A.db.requests,#A.order
        local r=whisper(name,msg)
        eq(r~=nil,true,"new ad reply card for "..msg)
        eq(#A.db.requests,requests+1,"one new request")
        eq(#A.order,cards+1,"one new board entry")
        eq(r.adReply,latest.id,"latest eligible advert")
        eq(r.quantity,quantity,"estimated box count")
        eq(r.request.quantity,quantity,"box count on the request")
        eq(r.box,nil,"unknown box type")
        eq(r.request.need,nil,"no skill inferred")
        eq(r.zone,nil,"unknown customer location")
        local card
        for _,f in ipairs(objects) do
            if f.data==r and f.original and f:IsShown() then card=f break end
        end
        eq(card~=nil,true,"visible job card")
        eq(card.original.txt,msg,"original wording on card")
        eq(contains(card.info.txt,label),true,"card estimate")
        eq(card.ask:IsShown(),true,"Ask boxes on card")
        eq(popup:IsShown(),true,"new request popup")
        eq(popup.row,r,"popup for this customer")
        eq(contains(popup.detail.txt,label),true,"popup estimate")
        eq(popup.ask:IsShown(),true,"Ask boxes on popup")
        popup:Hide()
    end
    checkReply("Original Buyer","ive got one need picked")
    checkReply("Article Buyer",picked)
    checkReply("Punctuated Buyer","I've got a one need picked!")
    local originalPrint,preview=A.print,""
    A.print=function(s) preview=s end
    SlashCmdList.WOOTYLOCKPICKING("reply "..picked)
    A.print=originalPrint
    eq(contains(preview,estimate),true,"slash preview shows one box")
    eq(#A.db.requests,3,"preview creates no request")
    eq(#A.order,3,"preview creates no card")
    eq(popup:IsShown(),false,"preview shows no popup")
    fire("CHAT_MSG_CHANNEL",picked,"Trade Visitor",nil,"2. Trade - City",nil,nil,2,2,"Trade")
    eq(A.rows[A.identity.Key("Trade Visitor")],nil,"no public ad reply")
    eq(#A.db.requests,3,"Trade creates no request")
    for i,msg in ipairs({"ive got a one minute wait","I got a 5","I got 5 gold","I got a friend",
        "I got a","I got a need picked","I got a 5 need picked","I got a one need help"}) do
        local r=whisper("Nonbuyer "..string.char(64+i),msg)
        eq(r.adReply,latest.id,"nonbuyer still captured")
        eq(r.quantity,nil,"no invalid estimate")
        eq(r.request.need,nil,"no invalid skill")
        popup:Hide()
    end
    A.db.channels.WHISPER=false
    rejected("Whispers Off")
    A.db.channels.WHISPER=true
    A.db.adReplies=false
    rejected("Replies Off")
    A.db.adReplies=true
    A.db.adReplyIgnore="need picked"
    rejected("Ignored Phrase")
    A.db.adReplyIgnore=""
    A.db.blocked[A.identity.Key("Blocked Visitor")]={}
    rejected("Blocked Visitor")
    checkReply("Several Boxes","have 4 boxes",4)
    advance(119)
    checkReply("Boundary Buyer",picked)
    advance(1)
    rejected("Expired Advert")
    H.ad("Trade","ad","Before closing")
    A.setOpen(false)
    rejected("Closed Shop")
    C_Timer.After=after
    eq(#invites,count,"no automatic invite without a location")
    eq(#chat,messages,"no outgoing messages")
    eq(#A.db.jobs,0,"no jobs recorded from replies")
    local tips,boxes,sales=A.totals("all",time())
    eq(tips,0,"no tips from replies")
    eq(boxes,0,"no completed boxes from replies")
    eq(sales,0,"no sales from replies")

    -- Keywords are opt-in regular whispers. They do not need an ad or a known box.
    reset()
    count,messages=#invites,#chat
    C_Timer.After=holdPopup
    local lookups,notices={},{}
    C_FriendList.SendWho=function(query) lookups[#lookups+1]=query end
    local defaults=A.db.inviteKeywords
    rejected("No Keywords","inv please")
    A.db.inviteKeywords="  InV,  silver fox, , "
    A.db.adReplies=false
    local visitor=whisper("Fox Visitor","inv please")
    eq(visitor~=nil,true,"keyword creates a customer card without an ad")
    eq(defaults,"","keyword invites off by default")
    eq(visitor.original,"inv please","keyword keeps original wording")
    eq(visitor.adReply,nil,"no invented advert")
    eq(popup.row,visitor,"keyword popup belongs to sender")
    eq(popup:IsShown(),true,"keyword popup shown")
    popup:Hide()
    eq(lookups[1],'n-"Fox Visitor"',"check unknown location using full name")
    eq(#invites,count,"wait for location")
    eq(#chat,messages,"no outgoing location whisper")
    A.db.ban="spam"
    A.db.adReplyIgnore="no thanks"
    whisper("Fox Visitor","spam in SW")
    whisper("Fox Visitor","no thanks in SW")
    eq(#invites,count,"excluded follow-ups cannot supply a location")
    eq(whisper("Fox Visitor","hey INV please!"),visitor,"repeat uses same card")
    eq(#lookups,1,"no repeated lookup")
    eq(#A.db.requests,1,"one request for repeated keyword")
    fire("CHAT_MSG_SYSTEM","Other Visitor: Level 40 - Stormwind City")
    eq(#invites,count,"wrong sender cannot confirm location")
    fire("CHAT_MSG_SYSTEM","Fox Visitor: Level 40 - Stormwind City")
    eq(invites[count+1],"Fox Visitor","invite after matching lookup")
    eq(H.outcome(visitor.request),"invited","keyword invite tracked")
    eq(#A.db.history.customers,1,"invited character tracked before trade")
    eq(visitor.request.customerID,A.db.history.customers[1].id,"request links to customer")
    eq(#A.db.jobs,0,"no sale from a keyword")
    fire("CHAT_MSG_SYSTEM","Fox Visitor: Level 40 - Stormwind City")
    whisper("Fox Visitor","inv please")
    eq(#invites,count+1,"only one auto-invite")
    eq(#A.db.requests,1,"no duplicate on later keyword")
    local foxJob=serve("Fox Visitor",0)
    eq(foxJob.customerID,visitor.request.customerID,"trade shares the original customer")
    eq(H.outcome(visitor.request),"completed","actual service completes request")

    rejected("Substring Buyer","inventory in SW")
    rejected("Partial Phrase","silver in SW")
    rejected("Recruit Buyer","lfm inv in SW")
    rejected("Advert Buyer","WTS inv in SW")
    rejected("Banned Buyer","inv spam in SW")
    rejected("Ignored Buyer","inv no thanks in SW")
    A.db.blocked[A.identity.Key("Blocked Fox")]={}
    rejected("Blocked Fox","inv in SW")
    A.db.channels.WHISPER=false
    rejected("Disabled Fox","inv in SW")
    A.db.channels.WHISPER=true
    A.setOpen(false)
    rejected("Closed Fox","inv in SW")
    A.setOpen(true)
    A.hear("inv in SW","Public Fox","TRADE")
    A.hear("inv in SW","Battle Fox","BN")
    eq(#A.db.requests,1,"no keyword request from other channels")
    whisper("High Fox","inv Mithril Lockbox in SW")
    eq(#invites,count+1,"filters still apply")
    A.print=function(text) notices[#notices+1]=text end
    messages=#chat
    whisper("Far Fox","please SILVER FOX in IF")
    eq(contains(notices[1] or "","Far Fox"),true,"local warning names distant customer")
    eq(contains(notices[1],"Ironforge"),true,"warning explains different city")
    advance(6) -- shared /who throttle
    whisper("Question Fox","inv, are you in SW?")
    eq(#lookups,2,"question about rogue is not a location")
    fire("CHAT_MSG_SYSTEM","Question Fox: Level 32 - Ironforge")
    fire("CHAT_MSG_SYSTEM","Question Fox: Level 32 - Ironforge")
    eq(#notices,2,"one local warning per distant customer")
    eq(#invites,count+1,"no remote invite")
    eq(#chat,messages,"no warning sent to customer")
    A.print=originalPrint

    local idle=whisper("Local Fox","please SILVER fox! I'm in SW")
    eq(invites[count+2],"Local Fox","whole phrase anywhere, case independent")
    eq(#lookups,2,"known location skips lookup")
    advance(901)
    A.tick()
    eq(H.outcome(idle.request),"missed","no trade within customer window")
    eq(H.inviteStatus(idle.request),"not_accepted","invitation status retained")
    eq(contains(A.exportTable("requests"),",missed,not_accepted,"),true,"missed in Requests")
    eq(contains(A.marketReport(),"Missed whispers   1"),true,"missed in Market")
    eq(H.outcome(visitor.request),"completed","completed request stays completed")
    eq(#A.db.jobs,1,"missed request creates no sale")
    reset()
    count=#invites
    A.db.inviteKeywords="inv"
    local ad=H.ad("Trade","ad","Whisper inv")
    local first=whisper("First Lookup","inv please")
    local second=whisper("Second Lookup","inv")
    eq(first.adReply,ad.id,"keyword retains normal ad credit")
    eq(#lookups,3,"only one active lookup")
    local result={fullName=first.name,area="Stormwind City",filename="MAGE"}
    C_FriendList.GetNumWhoResults=function() return 1 end
    C_FriendList.GetWhoInfo=function() return result end
    A.db.skipClasses.MAGE=true
    fire("WHO_LIST_UPDATE")
    eq(#invites,count,"class learned by lookup still blocks invite")
    advance(6) -- shared /who throttle
    A.tick()
    eq(lookups[4],'n-"Second Lookup"',"queued lookup uses next sender")
    result={fullName=second.name,area="Stormwind City",filename="PRIEST"}
    fire("WHO_LIST_UPDATE")
    eq(invites[count+1],second.name,"matching who-list result invites once")
    whisper(second.name,"I need an Iron Lockbox opened")
    eq(#A.db.requests,2,"box details stay on the keyword request")
    eq(second.box.need,70,"follow-up still updates box")
    eq(serve(second.name,0).adID,ad.id,"keyword trade retains ad credit")
    eq(#invites,count+1,"ad and keyword cannot both invite")
    advance(6) -- shared /who throttle
    local disabled=whisper("Disabled Lookup","inv")
    A.db.channels.WHISPER=false
    fire("CHAT_MSG_SYSTEM","Disabled Lookup: Level 40 - Stormwind City")
    eq(disabled.request.invited,nil,"disabling Whispers cancels pending auto-invite")
    A.db.channels.WHISPER=true
    A.db.adReplies=false
    advance(6) -- shared /who throttle
    local cleared=whisper("Cleared Lookup","inv")
    A.db.inviteKeywords=""
    fire("CHAT_MSG_SYSTEM","Cleared Lookup: Level 40 - Stormwind City")
    eq(cleared.request.invited,nil,"clearing keywords cancels pending auto-invite")
    A.db.inviteKeywords="inv"
    advance(6) -- shared /who throttle
    local stale=whisper("Late Lookup","inv")
    advance(301)
    fire("CHAT_MSG_SYSTEM","Late Lookup: Level 40 - Stormwind City")
    eq(stale.request.invited,nil,"no stale automatic invite")
    local closed=whisper("Closed Lookup","inv")
    A.setOpen(false)
    A.setOpen(true)
    fire("CHAT_MSG_SYSTEM","Closed Lookup: Level 40 - Stormwind City")
    eq(closed.request.invited,nil,"pending keyword does not survive closing")
    C_FriendList={}
    C_Timer.After=after

    reset()
    local current=H.ad("Trade","ad","Here")
    count=#invites
    for i,v in ipairs({{"I have two",2},{"3 here",3},{"I've got 6!",6},{"hey i got 9 pls",9},
        {"20 boxes",20},{"1",1},{"two here",2},{"got five for you",5},{"I have 10 to unlock",10}}) do
        local r=whisper("Test "..string.char(64+i),v[1])
        eq(r.quantity,v[2],"quantity in "..v[1])
    end
    for i,msg in ipairs({"where are you?","Still available?","inv","how much?","invite me pls","where r u?"}) do
        local r=whisper("Ask "..string.char(64+i),msg)
        eq(r.adReply,current.id,"short question "..msg)
        eq(r.quantity,nil,"no invented count")
    end
    for _,msg in ipairs({"hey","I got 5 gold","5g","meet at 5","I got 5 minutes","level 5","inv for Deadmines",
        "WTS Iron Lockbox","lfm inv","I have 0","100","5:30","hi there","I got 5 kills","I have two friends"}) do
        local r=whisper("Not Buyer",msg)
        eq(r.adReply,current.id,"generic ad whisper "..msg)
        eq(r.quantity,nil,"unrelated number ignored "..msg)
    end
    for _,src in ipairs({"GUILD","SAY","TRADE","GENERAL","LFG","YELL"}) do
        A.hear("I got 5","Public Buyer",src)
        eq(A.rows[A.identity.Key("Public Buyer")],nil,"no short replies in "..src)
    end
    A.hear("I got 5","Battle Friend","BN")
    eq(A.rows[A.identity.Key("Battle Friend")].quantity,5,"resolved Battle.net DM")
    local singular=whisper("One Customer","I got 1 lockbox")
    eq(singular.quantity,1,"singular quantity")
    eq(singular.request.need,nil,"singular box count is not rank")
    eq(singular.box,nil,"unknown singular type retains Ask boxes")
    local where=whisper("Visitor Question","Where are you in SW?")
    eq(where.zone,nil,"asking about our location is not proof of theirs")
    whisper("Visitor Question","Are you in SW?")
    eq(where.zone,nil,"follow-up question still cannot confirm location")
    eq(#invites,count,"ambiguous or unknown city never invited")
    local away=whisper("Away Buyer","I got 5 in Ironforge")
    eq(away.zone,"Ironforge","remote location recognized")
    eq(#invites,count,"out-of-town reply not invited")
    local tooHigh=whisper("High Buyer","Mithril Lockbox in SW")
    eq(tooHigh.box.need,225,"skill known")
    eq(#invites,count,"insufficient skill not invited")
    A.db.hideAway=true
    eq(whisper("Far Buyer","I got two in Ironforge").filtered,"Elsewhere","hide wrong city")
    eq(#invites,count,"hidden ad response not invited")
    A.db.blocked[A.identity.Key("Blocked Buyer")]={}
    eq(whisper("Blocked Buyer","inv"),nil,"blocked player")
    A.db.channels.WHISPER=false
    eq(whisper("Skip Buyer","inv"),nil,"whisper listener off")
    A.db.channels.WHISPER=true
    eq(whisper("Custom Buyer","Can we meet up?").adReply,current.id,"no phrase list needed")
    A.db.adReplyIgnore="meet up, invite"
    eq(whisper("Skip Buyer","Can we meet up?"),nil,"ignore applies to generic whisper")
    eq(whisper("Skip Buyer","invite"),nil,"ignore beats default")
    A.db.ban="inv"
    eq(whisper("Skip Buyer","inv"),nil,"ban still applies")
    A.db.ban=""
    whisper("Local Buyer","I got 5 in SW")
    eq(#invites,count,"ad reply manual")
    A.db.autoInvite=true
    whisper("Another Local","I got 5 in SW")
    eq(#invites,count,"ordinary switch cannot auto-invite ad reply")
    A.db.autoInvite=false
    A.db.adReplies=false
    eq(whisper("Skip Buyer","I got 5"),nil,"replies disabled")
    eq(whisper("Ordinary Buyer","Iron Lockbox in SW").adReply,nil,"normal matcher independent")
    eq(#invites,count,"manual ordinary request")
    A.db.adReplies=true
    advance(119)
    eq(whisper("End Buyer","3 here").adReply,current.id,"before two minutes")
    advance(1)
    eq(whisper("Late Buyer","I got 5"),nil,"at two minutes")
    A.db.adReplyMinutes=6
    eq(whisper("Late Buyer","I got 5").adReply,current.id,"slider can extend reply interval")
    A.setOpen(false)
    local total=#A.db.requests
    eq(whisper("Closed Buyer","I got 5 in SW"),nil,"closed shop stays quiet")
    eq(#A.db.requests,total,"closed shop ignores ambiguous short replies")
    whisper("Closed Buyer","I need LP")
    eq(#A.db.requests,total+1,"explicit closed shop request still logs")
    eq(#invites,count,"closed shop sends no invite")
    reset()
    H.ad("Trade","ad","Now open")
    local pending=whisper("New Visitor","3 here")
    count=#invites
    fire("CHAT_MSG_SYSTEM","New Visitor: Level 45 - Stormwind City")
    eq(pending.level,45,"location supplied by client")
    eq(#invites,count,"client confirmation alone cannot invite")
    fire("CHAT_MSG_SYSTEM","New Visitor: Level 45 - Stormwind City")
    eq(#invites,count,"repeated confirmation ignored")
    whisper("Slow Visitor","4 here")
    advance(301)
    whisper("Slow Visitor","I'm in SW")
    eq(#invites,count,"stale ad lead cannot trigger a late automatic invite")
    local custom=A.db
    custom.adReplyInvite=false
    custom.adReplyMinutes=11
    custom.adReplyExtra="my custom reply"
    A.init(custom)
    eq(A.db.adReplyInvite,nil,"obsolete invitation preference removed")
    eq(A.db.adReplyMinutes,10,"window clamped")
    eq(A.db.adReplyExtra,nil,"obsolete reply phrases removed")
    reset()
    H.ad("Trade","ad","Ad in Trade")
    A.hear("LF rogue to open Iron Lockbox","Public Buyer","TRADE","Trade")
    whisper("Public Buyer","I got 5")
    local organic=serve("Public Buyer",500)
    eq(organic.adResponse,false,"Trade buyer remains organic")
    eq(panel.ad:IsShown(),false,"no ad button on Trade request")
    eq(panel.adChoices,nil,"no ad choices on Trade request")
    whisper("Reversed Buyer","I have two")
    A.hear("LF rogue for lockpicking","Reversed Buyer","TRADE","Trade")
    eq(serve("Reversed Buyer",0).adResponse,false,"Trade after whisper overrides suggestion")
    reset()
    local walk=serve("Walk Up",0)
    H.ad("SAY","yell","Posted later")
    click(panel.ad)
    eq(walk.adID,nil,"no future ad backfill")
    eq(panel.ad.txt,"Undo ad response","untracked mark still reversible")
    for i=1,5 do H.ad("Channel "..i,"ad","Same second") end
    local many=serve("Another Customer",0)
    click(panel.ad)
    eq(many.adID,6,"last send wins ties")
    eq(#H.jobAds(many),6,"all sends included")
    eq(H.jobAds(many)[6].id,1,"oldest still saved")
    eq(many.adID,6,"latest credit")
    eq(H.jobAds(many)[1].id,6,"newest still first")
    eq(panel.adNext,nil,"no ad pagination")
    H.clear("business")
    eq(H.lastAd(time()),nil,"clear removes ad history")
    eq(whisper("Another Name","I got 5"),nil,"no stale ad after clear")
end
