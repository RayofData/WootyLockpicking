return function(A,eq,fire,advance,objects,chat,invites)
    local H,key=A.history,A.identity.Key
    local function has(text,part) return text:find(part,1,true)~=nil end
    local function reset()
        A.setOpen(false)
        A.rows,A.order,A.session,A.trade={},{},{},nil
        A.init({})
        A.db.showPopup=false A.db.sound=false
        A.setOpen(true)
    end
    local function click(b) b.scripts.OnClick(b,"LeftButton") end
    local function button(label)
        for _,f in ipairs(objects) do if f.kind=="Button" and f.txt==label and f:IsShown() then return f end end
        error("Button missing: "..label)
    end
    reset()
    -- Open the actual AD menu. A stale callback cannot post to a reused slot.
    advance(40)
    local oldMenu=MenuUtil
    local function destinations()
        local actions={}
        MenuUtil={CreateContextMenu=function(_,builder)
            builder(nil,{CreateTitle=function() end, CreateButton=function(_,label,fn)
                local entry={post=fn,SetEnabled=function(self,enabled) self.ready=enabled end}
                actions[label]=entry return entry
            end})
        end}
        A.adMenu()
        return actions
    end
    GetChannelList=function() return 2,"Trade - City",false,3,"General - Ironforge",false end
    A.db.adChannels.SAY=true
    local choices=destinations()
    local trade=choices["2. Trade - City"]
    local n=#chat
    eq(trade.ready(),true,"eligible at start")
    trade.post() trade.post()
    eq(#chat,n+1,"double click only sends once")
    eq(#A.db.history.ads,1,"blocked send has no record")
    eq(trade.ready(),false,"disabled after sending")
    choices.Say.post()
    eq(#chat,n+2,"independent Say channel")
    advance(29)
    trade.post()
    eq(#chat,n+2,"blocked at 29 seconds")
    eq(trade.ready(),false,"button disabled at 29")
    GetChannelList=function() return 5,"Trade - City",false,2,"General - Ironforge",false end
    local nextMenu=destinations()
    eq(nextMenu["5. Trade - City"].ready(),false,"renumbering retains Trade cooldown")
    eq(nextMenu["2. General - Ironforge"].ready(),true,"reused ID isn't the same channel")
    advance(1)
    eq(trade.ready(),true,"button re-enabled at 30 seconds")
    trade.post()
    eq(#chat,n+2,"stale channel id rejected")
    nextMenu["5. Trade - City"].post()
    eq(#chat,n+3,"sends at 30")
    eq(chat[#chat][3],5,"new destination used")
    local originalSend=C_ChatInfo.SendChatMessage
    local last=A.recentAd()
    advance(1)
    C_ChatInfo.SendChatMessage=function() return false end
    choices.Yell.post()
    eq(A.recentAd(),last,"declined send preserves original window")
    eq(choices.Yell.ready(),true,"rejected dispatch has no cooldown")
    C_ChatInfo.SendChatMessage=originalSend
    choices.Yell.post()
    eq(A.recentAd().channel,"YELL","actual Yell starts a new window")
    eq(choices.Yell.ready(),false,"successful retry starts cooldown")
    MenuUtil=nil
    A.adMenu()
    local fallback=button("Yell")
    eq(fallback:IsEnabled(),false,"fallback visibly disabled")
    click(fallback)
    eq(#chat,n+4,"fallback guard")
    MenuUtil=oldMenu

    -- Attribute by send order before the reply, independently of display priority.
    reset()
    local outside=H.ad("Guild","ad","outside")
    advance(1)
    local edge=H.ad("Trade","ad",'A, "quoted" line')
    advance(1)
    local early=H.ad("General","ad","early")
    advance(14)
    local tied=H.ad("Trade - City","ad","trade")
    local ref=H.ad("SAY","yell","last before contact")
    fire("CHAT_MSG_WHISPER","inv","Amber Dawn")
    local after=H.ad("YELL","yell","later send")
    local group=H.adGroup(ref.id)
    eq(#group,4,"ages 0, 0, 14 and 15 accepted, 16 and later excluded")
    for i,v in ipairs({tied,edge,early,ref}) do eq(group[i],v,"priority "..i) end
    eq(#H.adGroup(55555),0,"missing anchor")
    local row=A.rows[key("Amber Dawn")]
    local j=A.record({name=row.name,key=row.key,request=row.request,source=row.source,
        picked=true,box=A.box("Iron Lockbox"),money=401},time())
    eq(j.adID,ref.id,"credited latest rather than first displayed")
    H.attribute(j,false) H.attribute(j,true)
    eq(j.adID,ref.id,"automatic one-click mark")
    eq(H.attribute(j,true,outside),nil,"reject out-of-window choice")
    eq(H.attribute(j,true,after),nil,"reject future send")
    local csv,count=A.exportTable("sales")
    eq(count,1,"one job per sale")
    eq(has(csv,H.adList(ref.id,true)),true,"all grouped channels and UTC times in CSV")
    eq(has(csv,"YELL ("),false,"future send excluded")
    eq(has(A.exportTable("advertisements"),'""quoted""'),true,"quoted original preserved")
    eq(j.tip,401,"no duplicate tip")
    local saved=A.db
    local ads=saved.history.ads
    table.insert(ads,4,ads[3])
    A.init(saved)
    eq(#H.adGroup(ref.id),4,"duplicate send ID included once")

    reset()
    local manual=A.record({name="First Snow",key=key("First Snow"),source="WHISPER",
        picked=true,box=A.box("Iron Lockbox"),money=0},time())
    eq(H.attribute(manual,true),true,"manual mark with no previous ad")
    eq(manual.adID,nil,"no invented earlier send")
    eq(#H.jobAds(manual),0,"no candidates before first send")
    H.ad("SAY","yell","later")
    H.attribute(manual,false) H.attribute(manual,true)
    eq(manual.adID,nil,"same second send after the sale excluded")

    -- /wlp test previews the buyer matcher. Public chat checks competition first.
    reset()
    local oldPrint,oldPlay,oldSound=A.print,PlaySound,C_Sound
    local preview,alerts=nil,{}
    A.print=function(text) preview=text end
    C_Sound=nil
    PlaySound=function(id) alerts[#alerts+1]=id return true end
    A.db.sound,A.db.rogueSound=true,"all"
    local competition=A.db.history.competition
    local question="any rogues opening boxes?"
    local sent,invited=#chat,#invites
    for i,v in ipairs({
        {question,"buyer"},
        {"any rogue opening boxes?","buyer"},
        {"any rogues opening lockboxes?","buyer"},
        {"Any rogues opening lockboxes?","buyer"},
        {"Any rogue opening lockboxes?","buyer"},
        {"ANY ROGUES OPENING LOCKBOXES?","buyer"},
        {"ANY ROGUES OPENING BOXES?","buyer"},
        {"any rogue opening boxes","buyer"},
        {"Any rogues opening boxes in SW?","buyer","Elsewhere"},
        {"Any rogue opening lockboxes in IF?","buyer"},
        {"Are there any rogues opening boxes?","buyer"},
        {"Any rogues opening boxes for tips?","buyer"},
        {"Hey, any   rogues... opening   boxes at IF bank!","buyer"},
        {"Any rogues picking lockboxes?","buyer"},
        {"Any rogues picking boxes?","buyer"},
        {"Any rogue unlocking boxes in IF?","buyer"},
        {"Any rogue available to open my boxes?","buyer"},
        {"Any rogues doing lockpicking?","buyer"},
        {"Any rogue opening boxes like [Thorium Lockbox]?","buyer","Above skill"},
        {"LF rogue to open a lockbox","buyer"},
        {"Can someone open my lockboxes?","buyer"},
        {"Opening boxes for tips!","seller"},
        {"Rogue opening boxes for tips!","seller"},
        {"Opening All lockboxes Free at SW Bank Tips Welcomed!","seller"},
        {"Rogue LFW lockpicking in SW","seller"},
        {"I can open your lockboxes, tips welcome","seller"},
        {"Opening boxes at IF bank for tips","seller"},
        {"Opening lockboxes for tips!","seller"},
        {"Rogue opening lockboxes at SW Bank","seller"},
        {"Need your lockboxes opened? I can open them for tips!","seller"},
        {"Free lockpicking! Tips appreciated!","seller"},
        {"Opening boxes in IF, tips welcome!","seller"},
        {"Can't find any rogues opening boxes? I can open them for tips!","seller"},
        {"Can't find any rogue? I pick lockboxes for tips!","seller"},
        {"Many rogues opening boxes for tips!","seller"},
        {"Any rogues using daggers?","buyer"},
        {"Any rogue looking for a dungeon?","buyer"},
        {"Any rogues online?","buyer"},
        {"Any rogue?","buyer"},
        {"LFM rogue for SM"},
        {"WTS [Steel Lockbox]"},
    }) do
        advance(6)
        local text,buyer,seller,filtered=v[1],v[2]=="buyer",v[2]=="seller",v[3]
        local player="Sample "..string.char(65+math.floor((i-1)/26),65+(i-1)%26)
        local requests,records,played,queued=#A.db.requests,#competition,#alerts,#A.order
        preview=nil
        SlashCmdList.WOOTYLOCKPICKING("test "..text)
        local expected=buyer and "Match   customer request" or "Skipped"
        eq(preview:sub(1,#expected),expected,"preview "..text)
        eq(#A.db.requests,requests,"preview keeps request history")
        eq(#competition,records,"preview keeps competition history")
        eq(#A.order,queued,"preview keeps board")
        eq(#alerts,played,"preview is silent")
        eq(#chat,sent,"preview sends no chat")
        eq(#invites,invited,"preview sends no invitations")
        eq(#A.db.jobs,0,"preview records no sales")
        fire("CHAT_MSG_YELL",text,player,"Common","","","",0,0,"",7,2000+i,"Player-2-"..i)
        eq(#competition,records+(seller and 1 or 0),"competition "..text)
        eq(select(2,A.exportTable("competition")),#competition,"export "..text)
        eq(#A.db.requests,requests+(buyer and 1 or 0),"requests "..text)
        eq(#A.db.jobs,0,"chat alone never completes a trade")
        local row=A.rows[key(player)]
        eq(row and row.source,buyer and "YELL" or nil,"board "..text)
        eq(row and row.filtered,filtered,"filter "..text)
        if buyer then eq(A.playerInfo(player),nil,"no rogue sighting "..text) end
        local sound=buyer and not filtered and A.db.soundID or seller and 3325 or nil
        eq(#alerts,played+(sound and 1 or 0),"alerts "..text)
        eq(alerts[played+1],sound,"sound "..text)
    end
    local requests,records,played,queued=#A.db.requests,#competition,#alerts,#A.order
    A.db.sound=false
    fire("CHAT_MSG_YELL",question,"Quiet Buyer")
    fire("CHAT_MSG_YELL","Any rogue opening boxes in IF?","Quiet Buyer")
    eq(#A.db.requests,requests+2,"both requests retained")
    eq(#A.order,queued+1,"same customer keeps one card")
    eq(A.rows[key("Quiet Buyer")].request,A.db.requests[#A.db.requests],"card uses latest request")
    eq(#alerts,played,"customer sound disabled")
    A.db.sound=true
    requests=#A.db.requests
    A.db.blocked[key("Blocked Buyer")]=true
    A.db.advertisers[key("Muted Buyer")]="Muted Buyer"
    for _,text in ipairs({question,"any rogues opening lockboxes?"}) do
        fire("CHAT_MSG_YELL",text,"Blocked Buyer")
        fire("CHAT_MSG_YELL",text,"Muted Buyer")
        A.db.ban="any rogues"
        eq(select(2,A.match(text,"YELL")),"blocked word","ban before buyer wording")
        fire("CHAT_MSG_YELL",text,"Ignored Buyer")
        A.db.ban=""
    end
    eq(#A.db.requests,requests,"blocked and ignored buyers stay out")
    eq(#competition,records,"ignored questions are not ads")
    eq(#alerts,played,"ignored questions are silent")
    eq(#chat+#invites,sent+invited,"no dispatch")
    A.print,PlaySound,C_Sound=oldPrint,oldPlay,oldSound

    reset()
    local sounds={}
    C_Sound={PlaySoundWithOptions=function(o) sounds[#sounds+1]=o return true end}
    local function post(name,text,src)
        A.hear(text or "Rogue opening lockboxes in IF, tips welcome",name,src or "TRADE","Trade")
    end
    local offers=A.db.history.competition
    eq(A.db.rogueSound,"off","safe default")
    post("Juniper Oak")
    eq(#sounds,0,"off is silent")
    A.db.rogueVolume=35 A.db.rogueChannel="Master"
    A.db.rogueSound="local"
    post("Distant Pine","Free lockpicking in SW")
    A.db.channels.SAY=true
    post("Mist Pine","Free lockpicking","SAY")
    eq(#sounds,0,"remote or unknown location stays quiet")
    eq(offers[3].zone,nil,"Say alone does not establish position")
    post("Juniper Oak")
    eq(#sounds,1,"local ad audible")
    eq(sounds[1].soundKitID,3325,"Stealth kit")
    eq(sounds[1].uiSoundSubType,"Master","independent routing")
    eq(sounds[1].volumeOverride,nil,"game controls volume")
    advance(4)
    A.db.rogueSound="all"
    post("Frost Fern","Free lockpicking in SW")
    eq(#sounds,1,"global four-second suppression")
    eq(#offers,5,"sound suppression keeps reports")
    advance(1)
    post("Frost Fern","Free lockpicking in SW")
    eq(#sounds,2,"all rogues, five-second boundary")
    A.rogueAlert(true,true)
    eq(#sounds,3,"user preview independent of detection timer")
    advance(6)
    post(A.identity.UnitAddress("player"))
    eq(#sounds,3,"self does not alert")
    eq(#offers,6,"own advert excluded")
    A.setOpen(false)
    A.rogueAlert(true)
    A.setOpen(true)
    local instance=IsInInstance
    IsInInstance=function() return true end
    A.rogueAlert(true)
    IsInInstance=instance
    eq(#sounds,3,"quiet when closed and in instances")
    A.db.rogueSound="off"
    local seller="Birch Willow"
    post(seller,"Need a rogue to open Iron Lockbox in IF")
    A.markCompetition(A.rows[key(seller)])
    eq(A.db.advertisers[key(seller)].name,seller,"muted immediately")
    post(seller,"Need an Iron Lockbox opened in IF")
    eq(A.rows[key(seller)],nil,"no future jobs")
    local state=A.db
    A.init(state) A.setOpen(true)
    post("BIRCH WILLOW-Forever","Need an Iron Lockbox opened in IF")
    eq(A.rows[key(seller)],nil,"normalized name after reload")
    post(seller)
    eq(#offers,8,"classified rogue still contributes adverts")
    eq(A.db.blocked[key(seller)],nil,"no block created")
    A.Options.Toggle("targeting")
    for _,o in ipairs(objects) do
        if o.action and o.entry and o.entry.person and o.entry.person.name==seller and o:IsShown() then
            eq(o.action.txt,"×","remove muted ad by cross")
            click(o.action)
            break
        end
    end
    eq(A.db.advertisers[key(seller)],nil,"one-click restore")
    post(seller,"Need an Iron Lockbox opened in IF")
    eq(A.rows[key(seller)]~=nil,true,"restored customer's alert")
    eq(#offers,8,"restoration keeps history")

    reset()
    local log=A.db.history.competition
    local function ad(name,channel,age,message)
        log[#log+1]={name=name,at=time()-age,channel=channel,message=message or ("Offer from "..name)}
    end
    for i=1,28 do ad("Leaf "..string.char(65+math.floor((i-1)/10))..string.char(65+i%10),"TRADE",35-i) end
    local longName="Ellowyn Reallylongfamilyname"
    local msg=string.rep("Any lockbox in town? ",10).."Final words"
    ad(longName,"YELL",3)
    ad(longName,"TRADE",2)
    ad(longName,"YELL",0)
    ad(longName,"TRADE",0,msg)
    local entries=A.marketOffers()
    eq(entries.count,29,"unique name count")
    eq(entries.top[1].channel,"TRADE","most common channel tie is alphabetical")
    eq(entries.top[1].count,4,"top advertiser count")
    eq(entries.recent,nil,"recent offers section removed")
    eq(#entries.latest,25,"cap of 25 different players")
    eq(entries.latest[1].ad.message,msg,"latest offer replaces previous one")
    local unique={}
    for _,e in ipairs(entries.latest) do eq(unique[e.key],nil,"one row per person") unique[e.key]=true end
    eq(select(2,A.exportTable("competition")),32,"display never truncates CSV")
    local queries,results={},{}
    C_FriendList={
        SendWho=function(q) queries[#queries+1]=q end,
        GetNumWhoResults=function() return #results end,
        GetWhoInfo=function(i) return results[i] end}
    A.Options.Toggle("stats")
    click(button("Market"))
    local first,total=nil,0
    for _,o in ipairs(objects) do
        if o:IsShown() and o.entry and o.entry.ad and o.info and o.message then
            if o.entry.ad.message==msg then first=o end
            total=total+1
        end
    end
    eq(total,30,"five and twenty-five rows")
    eq(#queries,0,"no automatic lookups when browsing ads")
    eq(first.name.txt,longName,"stacked layout keeps long name readable")
    eq(first.fill,nil,"Market row has no button fill")
    eq(has(first.message.txt,"…"),true,"message shortened")
    eq(has(first.meta.txt,date("%H:%M:%S",time())),true,"actual detection time")
    local tip={lines={}}
    function tip:SetOwner(owner) self.owner=owner end
    function tip:GetOwner() return self.owner end
    function tip:ClearLines() self.lines={} end
    function tip:SetText(s,r,g,b) self.title=s self.red=r end
    function tip:AddLine(s) self.lines[#self.lines+1]=s end
    function tip:AddDoubleLine(a,b) self.lines[a]=b end
    function tip:Show() end
    function tip:Hide() self.owner=nil end
    GameTooltip=tip
    first.scripts.OnEnter(first)
    eq(tip.lines[1],msg,"complete advert tooltip")
    eq(tip.lines.Channel,"TRADE","offer channel")
    RAID_CLASS_COLORS={MAGE={r=.25,g=.5,b=1}}
    first.info.scripts.OnEnter(first.info)
    eq(tip.lines["Last known area"],"Unknown","no city guessed from channel")
    click(first.info) click(first.info)
    eq(#queries,1,"double click throttled")
    eq(select(2,A.playerInfo(longName)),"Checking location","pending state")
    results={{fullName="Different Rogue",area="Stormwind City",level=12}}
    fire("WHO_LIST_UPDATE")
    eq(A.playerInfo(longName),nil,"unrelated response ignored")
    local match={fullName=longName.."-Forever",area="Ironforge",level=52,filename="MAGE"}
    results={match}
    fire("WHO_LIST_UPDATE")
    eq(tip.red,.25,"name uses client class color")
    eq(tip.lines["Last known area"],"Ironforge","hover refreshes without re-entry")
    eq(tip.lines.Level,"52","real level")
    eq(A.playerInfo(longName).at,time(),"successful lookup time")
    eq(select(2,A.playerInfo(longName)),"Recently updated","fresh info status")
    click(first.info)
    eq(#queries,1,"post-result throttle")
    advance(6)
    click(first.info)
    results={match,match}
    fire("WHO_LIST_UPDATE")
    eq(select(2,A.playerInfo(longName)),"Ambiguous result","reject duplicates")
    eq(A.playerInfo(longName).at,time()-6,"last success retained")
    advance(6) click(first.info)
    results={} fire("WHO_LIST_UPDATE")
    eq(select(2,A.playerInfo(longName)),"No result or offline","empty reply")
    advance(6) click(first.info)
    advance(8) A.tick()
    eq(select(2,A.playerInfo(longName)),"Timed out or offline","timeout")
    C_FriendList.SendWho=function() return false end
    click(first.info)
    eq(select(2,A.playerInfo(longName)),"Lookup unavailable","failed request")
    first.info.scripts.OnLeave(first.info)
    A.init(A.db)
    eq(A.playerInfo(longName),nil,"session cache does not survive reload")
    eq(A.db.history.sightings,nil,"no persisted who cache")
    eq(#A.db.history.competition,32,"no history loss")
end
