-- The UI uses real addon buttons with test-only game APIs and synthetic names.
return function(A,eq,fire,advance,objects,chat,invites,units,tickers)
    local key=A.identity.Key
    local function reset(saved)
        A.setOpen(false)
        A.rows,A.order,A.session,A.trade={},{},{},nil
        A.init(saved or {})
        A.db.showPopup=false A.db.sound=false
        A.setOpen(true)
    end
    local function click(b) b.scripts.OnClick(b,"LeftButton") end
    local function card(name)
        for _,o in ipairs(objects) do
            if o.original and o.offer and o.data and o.data.name==name and o:IsShown() then return o end
        end
        error("missing card for "..name)
    end
    local function whisper(name,msg) fire("CHAT_MSG_WHISPER",msg,name) end
    local function has(msg,part) return msg:find(part,1,true)~=nil end
    local old="Plum Rose"
    reset({soundID=8960,rogueVolume=0,advertisers={[key(old)]=old}})
    eq(A.db.soundID,287276,"migrate Ready check to Gold looted")
    eq(A.db.rogueVolume,nil,"old volume no longer used")
    eq(A.db.advertisers[key(old)],old,"old mute remains")
    local filter,tells,alerts={},{},{}
    ChatFrameUtil={AddMessageEventFilter=function(ev,fn) filter[ev]=fn end,
        SendTell=function(name) tells[#tells+1]=name end}
    C_Sound={PlaySoundWithOptions=function(t) alerts[#alerts+1]=t return true end}
    A.installAdvertFilters()
    eq(filter.CHAT_MSG_WHISPER,nil,"never install a private chat filter")
    eq(filter.CHAT_MSG_BN_WHISPER,nil,"Battle.net whispers never filtered")
    local offer="Free lockpicking at IF bank steps, near AH. Tips welcome!"
    local event="CHAT_MSG_CHANNEL"
    local function hidden(message,name) return filter[event](nil,event,message,name) end
    eq(hidden(offer,"PLUM ROSE-Forever"),true,"hide old muted seller's advert")
    eq(hidden("Hello everyone",old),false,"keep normal conversation")
    eq(hidden(offer,"Another Rogue"),false,"other seller visible")
    eq(#A.db.history.competition,0,"multiple chat frames cannot double record")
    A.db.rogueSound="all"
    advance(6)
    fire(event,offer,old,nil,"2. Trade - City",nil,nil,2,2,"Trade")
    eq(#alerts,0,"muted seller is quiet")
    eq(#A.db.history.competition,1,"muted seller counted once")
    eq(has(A.exportTable("competition"),offer),true,"muted advert in CSV")
    eq(A.offerArea(A.db.history.competition[1]),"Ironforge, Auction House, Bank, Steps","city and common landmarks")
    eq(A.offerArea({message="action house near Bridge in Trade District"}),"Auction House, Bridge, Trade District","spelling variant")
    eq(A.offerArea({message="AUCTION HOUSE and AH"}),"Auction House","deduplicate landmarks")
    eq(A.offerArea({message="banker, footsteps, ahoy"}),nil,"landmark boundaries")
    whisper(old,"LP?")
    eq(A.rows[key(old)]~=nil,true,"muted seller can whisper a real request")
    local row=card(old)
    local count=#chat
    click(row.offer)
    eq(row.offer.txt,"Whispered","button acknowledges sending")
    eq(#chat,count+1,"only one template sent")
    A.refresh()
    click(card(old).offer)
    eq(#chat,count+1,"follow-up never sends the template again")
    eq(tells[1],old,"opens an empty whisper to intended customer")
    A.dismiss(key(old),true)
    whisper(old,"LP?")
    eq(A.rows[key(old)],nil,"blocked player suppressed")
    A.Options.Toggle("targeting")
    local unblocked=false
    for _,o in ipairs(objects) do
        if o.action and o.entry and o.entry.person.key==key(old) then
            eq(o.fill,nil,"no painted button around blocked person")
            eq(o.action.txt,"×","unblock control")
            eq(o.info.txt,"?","lookup stays")
            click(o.action)
            unblocked=true
            break
        end
    end
    eq(unblocked,true,"blocked list found")
    eq(A.db.blocked[key(old)],nil,"unblock by cross")
    eq(hidden(offer,old),true,"independent ad mute preserved")
    local manual="Need an Iron Lockbox opened in IF"
    A.hear(manual,"Cloud Lemon","TRADE")
    A.markCompetition(A.rows[key("Cloud Lemon")])
    eq(hidden(manual,"Cloud Lemon"),true,"exact repost of a manually classified advert is hidden")
    local logged=#A.db.history.competition
    A.hear(manual,"Cloud Lemon","TRADE")
    eq(#A.db.history.competition,logged+1,"manual repost still recorded")
    whisper(old,"LP?")
    eq(card(old).offer.txt,"Whisper","new contact resets button")
    eq(WootyLockpickingTrade.playerInfo,nil,"no trade-window lookup")

    reset()
    local function serve(name,tip)
        local j=A.record({name=name,key=key(name),picked=true,box=A.box("Iron Lockbox"),money=tip},time())
        A.lastReceipt=j
        return j
    end
    for i=1,26 do
        serve("Lime "..string.char(64+i),i*100)
        advance(1)
    end
    advance(301)
    local recent=serve("Lime B",2500)
    local list=A.recentCustomers("")
    eq(#list,25,"25 distinct customers")
    eq(list[1],recent,"returning buyer moves to top")
    eq(#A.recentCustomers("Lime A"),0,"oldest customer outside display limit")
    eq(#A.recentCustomers("lime b"),1,"search one unique name")
    eq(#A.db.jobs,27,"all visits preserved")
    local report,top=A.report(true)
    eq(#top,5,"five lifetime tippers")
    eq(top[1].person.name,"Lime B","combined transactions change ranking")
    eq(top[1].person.tip,2700,"sum across separate visits")
    eq(top[2].person.tip,2600,"second highest")
    eq(has(report,"Top 5 customers by lifetime tips"),true,"lifetime label")
    eq(select(2,A.exportTable("sales")),27,"all sales in CSV")
    A.showLastJob()
    local receipt=WootyLockpickingReceipt
    local targets={}
    InitiateTrade=function(unit) targets[#targets+1]=unit end
    units.mouseover=nil
    units.target={"Other","Customer",35}
    click(receipt.again)
    eq(#targets,0,"no trade with wrong target")
    units.target={"Lime","B",40}
    click(receipt.again)
    eq(targets[1],"target","trade only with newest customer")
    click(receipt.older)
    eq(receipt.again:IsShown(),false,"older job has no trade button")
    click(receipt.again)
    eq(#targets,1,"stale click ignored")
    units.target=nil
    A.showLastJob()
    units.nameplate1={"Lime","B",40}
    for _,customer in ipairs(A.db.history.customers) do
        if customer.id==recent.customerID then customer.guid="Player-4-098" end
    end
    UnitTokenFromGUID=function(guid) if guid=="Player-4-098" then return "nameplate1" end end
    click(receipt.again)
    eq(targets[2],"nameplate1","resolved nearby customer without retargeting")
    units.nameplate1={"Next","Customer",40}
    click(receipt.again)
    eq(#targets,2,"stale nameplate cannot open wrong trade")
    units.nameplate1=nil
    UnitTokenFromGUID=nil
    units.target=nil
    local tip={}
    function tip:SetOwner(b) self.owner=b end
    function tip:GetOwner() return self.owner end
    function tip:SetText(s) self.title=s end
    function tip:AddLine(s) self.last=s end
    function tip:ClearLines() self.last=nil end
    function tip:AddDoubleLine(k,v) self.name=k self.amount=v end
    function tip:Show() self.visible=true end
    function tip:Hide() self.visible=false self.owner=nil end
    function tip:IsShown() return self.visible end
    GameTooltip=tip
    A.bar.last.scripts.OnEnter(A.bar.last)
    eq(tip.name,"Lime B","last job hover ignores older displayed job")
    eq(tip.amount,"Tip   25s","visit tip excludes other visits")
    A.db.requests={{at=time(),types={{id=4634}}},{at=time(),need=225},{at=time(),types={{id=5758},{id=5759}}},{at=time()}}
    eq(has(A.marketReport(),"Most requested box level   Lockpicking 225"),true,"aggregate requests by required skill")
    local buttons={}
    MenuUtil={CreateContextMenu=function(_,fn)
        fn(nil,{CreateTitle=function() end,CreateButton=function(_,label,post)
            local b={post=post,SetEnabled=function(self,v) self.enabled=v end,SetTooltip=function(self,v) self.hover=v end}
            buttons[label]=b
            return b
        end})
    end}
    A.adMenu()
    local yell=buttons.Yell
    yell.post()
    eq(yell.enabled(),false,"used channel gray")
    tip:SetOwner(yell) tip:Show()
    yell.hover(tip)
    eq(tip.title,"Available in: 30 sec","disabled menu item shows countdown")
    eq(tip.last,nil,"no other lines during cooldown")
    advance(29) tickers[1]()
    eq(tip.title,"Available in: 1 sec","live disabled hover")
    advance(1) tickers[1]()
    eq(tip.title,"Last advertisement: 30 sec","timer complete")
    eq(yell.enabled(),true,"enabled on expiry")
    tip:Hide()
    A.setOpen(false)
    local saved=A.db.shopSeconds[date("%Y-%m-%d",time())]
    advance(10)
    A.setOpen(true)
    advance(6)
    A.bar.switch.scripts.OnEnter(A.bar.switch)
    local total=saved+6
    eq(tip.last,("Open today   %dm %02ds"):format(math.floor(total/60),total%60),"today includes prior openings and no closed time")
    eq(A.db.shopSeconds[date("%Y-%m-%d",time())],saved,"hover does not bill time")
    A.bar.switch.scripts.OnLeave(A.bar.switch)
end
