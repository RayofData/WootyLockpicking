-- Run on a fresh simulated login, with the real Settings, chat and AD callbacks.
return function(A,eq,fire,objects,chat,invited,advance)
    local db=A.db
    local listen,ads=db.channels,db.adChannels
    local labels={"General","Trade","Yell","Say","Services","TradeLocal","Guild"}
    eq(listen.COMMUNITIES,nil,"fresh profiles have no community listening switch")
    eq(ads.COMMUNITIES,nil,"fresh profiles have no community advertising switch")
    local function click(frame) frame.scripts.OnClick(frame,"LeftButton") end
    local function visible(text)
        for _,o in ipairs(objects) do
            if o.kind=="FontString" and o:IsVisible() and o.txt:find(text,1,true) then return o end
        end
    end
    local function grid(title,following)
        local heading=assert(visible(title)).parent
        local controls,found={},{}
        local active=false
        for _,o in ipairs(objects) do
            if o.kind=="FontString" and o.parent.parent==heading.parent then
                if o.parent==heading then active=true
                elseif active and o.point[1]=="BOTTOMLEFT" then
                    eq(o.txt,following,"next heading after "..title)
                    eq(o.parent.point[5]<controls[#controls].point[5],true,"next section below grid")
                    break
                elseif active and o.parent.scripts.OnClick then
                    found[#found+1]=o.txt
                    controls[#controls+1]=o.parent
                end
            end
        end
        eq(table.concat(found,"|"),table.concat(labels,"|"),title.." exact controls and order")
        return controls
    end
    A.Options.Toggle("targeting")
    local listenButtons=grid("Where to Listen","Where to Advertise")
    local adButtons=grid("Where to Advertise","Requests to hide")
    for i,label in ipairs(labels) do
        local key=label:upper()
        local listenButton,adButton=listenButtons[i],adButtons[i]
        eq(listen[key],i<=3,"initial listen "..label)
        eq(ads[key],i<=3,"initial advertise "..label)
        eq(listenButton.point[4],adButton.point[4],"same column "..label)
        eq(listenButton.point[5]-listenButtons[1].point[5],adButton.point[5]-adButtons[1].point[5],"same spacing "..label)
        eq(listenButton.w,adButton.w,"same width "..label)
        eq(listenButton.h,adButton.h,"same height "..label)
        click(listenButton)
        eq(listen[key],i>3,"toggle listen "..label)
        eq(ads[key],i<=3,"advertise untouched "..label)
        click(listenButton)
        click(adButton)
        eq(ads[key],i>3,"toggle advertise "..label)
        eq(listen[key],i<=3,"listen untouched "..label)
        click(adButton)
    end
    click(listenButtons[1]) click(adButtons[7])
    A.Options.Toggle()
    A.setOpen(true) A.setOpen(false)
    A.Options.Toggle("targeting")
    eq(listen.GENERAL,false,"reopen settings and shop keeps listening off")
    eq(ads.GUILD,true,"reopen settings and shop keeps advertising on")
    A.Options.Toggle("tour")
    local function nav(title)
        for _,o in ipairs(objects) do
            if o.kind=="FontString" and o.txt==title and o:IsVisible() then return click(o.parent) end
        end
        error("Missing tour button "..title)
    end
    nav("Next") nav("Next")
    eq(visible("Where to Listen").txt:find("(step 3 of 10)",1,true)~=nil,true,"tour step unchanged")
    eq(visible("incoming lockpicking requests")~=nil,true,"tour explains listening")
    eq(visible("Communities"),nil,"tour omits retired channel preference")
    eq(visible("Where to Advertise"),nil,"only listening on tour page")
    local tour=grid("Where to Listen","New request popups and sound")
    click(tour[7])
    eq(listen.GUILD,true,"tour edits listening")
    click(tour[7])
    eq(ads.GUILD,true,"tour leaves ads alone")
    nav("Next")
    eq(visible("Customers and invites").txt:find("(step 4 of 10)",1,true)~=nil,true,"next tour page")
    eq(visible("Where to Listen"),nil,"previous page hidden")
    nav("Back") nav("Skip tour")
    eq(visible("Where to Advertise")~=nil,true,"skip returns to Targeting")
    A.Options.Toggle()

    local empty="No advertisement channels selected"
    local function menu()
        local buttons,titles={},{}
        MenuUtil={CreateContextMenu=function(_,build)
            build(nil,{CreateTitle=function(_,title) titles[title]=true end,
                CreateButton=function(_,label,send)
                    assert(not buttons[label],"duplicate destination "..label)
                    buttons[label]=send
                end})
        end}
        A.adMenu()
        eq(titles["Send Advert To"],true,"AD title")
        return buttons,titles[empty]
    end
    local function receive(channel,id,player,message,event)
        local before=#db.requests
        local full=id and id..". "..channel
        fire(event or (id and "CHAT_MSG_CHANNEL" or "CHAT_MSG_"..channel:upper()),
            message or "Need Iron Lockbox in SW",player or "Sample Buyer",nil,full,nil,nil,2,id,channel)
        if #db.requests>before then return db.requests[#db.requests].source end
    end
    IsInGuild=function() return true end
    GetChannelList=function()
        return 8,"General - Stormwind City",false,5,"Trade - City",false,6,"Trade (Services) - City",false,
            2,"Trade (Local) - City",false,7,"583910",false,9,"Community:7218:5",false,10,"MyTradeClub",false,
            10,"MyTradeClub",false,11,"Muted",true,12,"Local Defense - City",false,13,"GRS",false,
            14,"LocalDefense",false,15,"LookingForGroup",false,16,"Trade - Chat",false,17,"Blue Lantern",false
    end
    -- Even old saved true values cannot opt back into removed channels.
    listen.COMMUNITIES,ads.COMMUNITIES=true,true
    listen.DEFENSE,listen.GRS,listen.LFG=true,true,true
    ads.DEFENSE,ads.GRS,ads.LFG=true,true,true
    local cases={{"General - Stormwind City",8},{"Trade - City",5},{"Yell"},{"Say"},
        {"Trade (Services) - City",6},{"Trade (Local) - City",2},{"Guild"}}
    for i,v in ipairs(cases) do
        local key=labels[i]:upper()
        local label=v[2] and v[2]..". "..v[1] or v[1]
        for _,heard in ipairs({true,false}) do
            for _,shown in ipairs({true,false}) do
                listen[key],ads[key]=heard,shown
                eq(receive(v[1],v[2]),heard and key or nil,"incoming "..key)
                eq(menu()[label]~=nil,shown,"AD "..label)
            end
        end
        listen[key],ads[key]=true,true
    end
    local all=menu()
    local count=0
    for _ in pairs(all) do count=count+1 end
    eq(count,7,"only supported destinations")
    eq(A.events.CHAT_MSG_COMMUNITIES_CHANNEL,nil,"no community event registered")
    eq(A.source("CHAT_MSG_COMMUNITIES_CHANNEL","Trade"),nil,"no community event source")
    eq(receive("Trade",9,nil,nil,"CHAT_MSG_COMMUNITIES_CHANNEL"),nil,"ignore even a familiar stream title")
    local before=#db.requests
    A.hear("Need Iron Lockbox in SW","Sample Buyer","COMMUNITIES")
    eq(#db.requests,before,"retired source remains inert with saved preferences")
    for _,v in ipairs({{"583910",7},{"Community:7218:5",9},{"MyTradeClub",10},{"Muted",11},
        {"Local Defense - City",12},{"GRS",13},{"LocalDefense",14},{"LookingForGroup",15},
        {"Trade - Chat",16},{"Blue Lantern",17},{"Unjoined",18}}) do
        eq(receive(v[1],v[2]),nil,"ignore "..v[1])
        eq(all[v[2]..". "..v[1]],nil,"omit "..v[1])
    end
    eq(receive("TradeLocal",2),"TRADELOCAL","short local name")
    eq(receive("Services",6),"SERVICES","short services name")
    eq(receive("Trade - Services",6),"SERVICES","services distinct from Trade")
    eq(receive("Trade - Local",2),"TRADELOCAL","local distinct from Trade")
    local previousZone=GetRealZoneText
    GetRealZoneText=function() return "Elwynn Forest" end
    eq(receive("General - Elwynn Forest",8),"GENERAL","current zone outside a city")
    GetRealZoneText=previousZone
    eq(receive("Whisper"),"WHISPER","whispers still detected")
    db.blocked[A.identity.Key("Blocked Buyer")]=true
    db.advertisers[A.identity.Key("Muted Buyer")]="Muted Buyer"
    eq(receive("TradeLocal",2,"Blocked Buyer"),nil,"block list")
    eq(receive("TradeLocal",2,"Muted Buyer"),nil,"muted advertiser")
    db.ban="ignoreme"
    eq(receive("TradeLocal",2,nil,"Need Iron Lockbox ignoreme"),nil,"ban words")
    A.setOpen(true)
    receive("TradeLocal",2,"Far Buyer","Need Iron Lockbox in Ironforge")
    receive("TradeLocal",2,"High Buyer","Need Thorium Lockbox in SW")
    eq(A.rows[A.identity.Key("Far Buyer")].filtered,"Elsewhere","city filter")
    eq(A.rows[A.identity.Key("High Buyer")].filtered,"Above skill","skill filter")

    -- Replay the numbered display name and the separately supplied base name.
    -- The local slot, zone channel ID and English shard number are independent.
    local offer="Opening All lockboxes Free at SW Bank Tips Welcomed!"
    local request="LF rogue to open a lockbox"
    local question="any rogues opening boxes?"
    local offers,sounds,line=db.history.competition,{},1000
    local oldSound=PlaySound
    PlaySound=function(id) sounds[#sounds+1]=id return true end
    db.rogueSound="all"
    local function incoming(source,player,text,full,zoneID,slot,base,event)
        advance(6)
        line=line+1
        local requests,records,played=#db.requests,#offers,#sounds
        fire(event or "CHAT_MSG_CHANNEL",text,player,"Common",full,"","",zoneID,slot,base,7,line,"Player-1-"..line)
        local buyer=source and text~=offer
        local seller=source and text==offer
        eq(#offers,records+(seller and 1 or 0),player.." competition")
        eq(select(2,A.exportTable("competition")),#offers,player.." competition CSV")
        eq(#db.requests,requests+(buyer and 1 or 0),player.." requests")
        local row=A.rows[A.identity.Key(player)]
        eq(row and row.source,buyer and source or nil,player.." board")
        eq(#sounds,played+(source and 1 or 0),player.." notifications")
        if seller then
            eq(offers[#offers].channel,source,player.." channel")
            eq(offers[#offers].message,offer,player.." advert")
            eq(sounds[#sounds],3325,player.." Stealth")
        elseif buyer then
            eq(row.request,db.requests[#db.requests],player.." request")
            eq(WootyLockpickingRequest.row,row,player.." popup")
            eq(sounds[#sounds],db.soundID,player.." customer sound")
        end
    end
    for _,v in ipairs({
        {"TRADE","7. Trade - English 5",2,7,"Trade"},
        {"SERVICES","2. Trade (Services) - English 5",42,2,"Services"},
        {"TRADELOCAL","4. Trade (Local) - Stormwind City",46,4,"TradeLocal"},
        {"GENERAL","8. General - Stormwind City",1,8,"General"},
    }) do
        local key,full,zoneID,slot,base=unpack(v)
        listen[key],ads[key]=false,true
        incoming(nil,key.." Silent",offer,full,zoneID,slot,base)
        incoming(nil,key.." Disabled",request,full,zoneID,slot,base)
        incoming(nil,key.." Disabled Boxes",question,full,zoneID,slot,base)
        listen[key],ads[key]=true,false
        incoming(key,key.." Seller",offer,full,zoneID,slot,base)
        incoming(key,key.." Buyer",request,full,zoneID,slot,base)
        incoming(key,key.." Boxes",question,full,zoneID,slot,base)
        incoming(key,key.." Rogue","Any rogues around?",full,zoneID,slot,base)
        ads[key]=true
    end
    for _,key in ipairs({"YELL","SAY","GUILD","WHISPER"}) do
        listen[key]=false
        incoming(nil,key.." Disabled Boxes",question,nil,nil,nil,nil,"CHAT_MSG_"..key)
        listen[key]=true
        incoming(key,key.." Boxes",question,nil,nil,nil,nil,"CHAT_MSG_"..key)
        if key~="WHISPER" then incoming(key,key.." Rogue","Any rogue?",nil,nil,nil,nil,"CHAT_MSG_"..key) end
    end
    incoming(nil,"Community Buyer",question,"9. Trade",2,9,"Trade","CHAT_MSG_COMMUNITIES_CHANNEL")
    incoming(nil,"Community Stream",question,"9. Community:7218:5",2,9,"Community:7218:5")
    incoming("TRADE","Shard Buyer","Need a rogue to open my lockboxes","9. Trade - English 31",2,9,"Trade - English 31")
    incoming("TRADE","Short Buyer","Need Iron Lockbox in SW","3. Trade",2,3,"Trade - English 5")
    GetRealZoneText=function() return "Ironforge" end
    incoming("TRADE","Remote Seller",offer,"9. Trade - English",2,9,"Trade")
    GetRealZoneText=previousZone
    incoming("SERVICES","Link Buyer","Need |Hitem:4634|h[Iron Lockbox]|h in SW","6. Services - English 5",42,6,"Services - English 5")
    eq(db.requests[#db.requests].detection,"linked_item","Services keeps linked box detection")
    incoming("SERVICES","Service Buyer",request,"2. Trade (Services) - English",42,2,"Services")
    incoming("SERVICES","Base Seller",offer,nil,nil,nil,"Trade (Services) - English 12")
    incoming("TRADE","Full Buyer",request,"5. Trade - English 12")
    incoming("TRADE","Box Question",question,"2. Trade - English 5",2,2,"Trade")
    incoming("TRADE","Trade Question","any rogues opening lockboxes?","7. Trade - English 5",2,7,"Trade")
    listen.TRADE=false
    incoming("SERVICES","Services Question","any rogue opening lockboxes?","2. Trade (Services) - City",42,2,"Trade")
    incoming("TRADELOCAL","Local Seller",offer,"4. Trade (Local) - Stormwind City",46,4,"Trade")
    listen.TRADE=true
    incoming(nil,"Missing Buyer",request,nil,2,2,nil)
    incoming(nil,"Custom Buyer",request,"2. MyTradeClub",2,2,"Trade")
    incoming(nil,"Private Buyer",request,"4. Services",42,4,"Community:7218:5")
    incoming(nil,"Unsupported Buyer",request,"7. Trade - Chat",2,7,"Trade")
    incoming(nil,"Suffix Buyer",request,"3. Services - English 5 Club",0,3,"Services")
    incoming(nil,"Conflicting Buyer",request,"2. TradeLocal",46,2,"Services")
    incoming(nil,"Invalid Buyer",request,{},2,7,"Trade")
    incoming(nil,"Invalid Seller",offer,"7. Trade",2,7,false)
    local secret="Trade - English 5"
    issecretvalue=function(v) return v==secret end
    incoming(nil,"Secret Name",offer,secret,2,7,"Trade")
    incoming(nil,"Secret Base",request,"7. Trade",2,7,secret)
    secret=2
    incoming(nil,"Secret Zone",request,"7. Trade",secret,7,"Trade")
    secret=7
    incoming(nil,"Secret Slot",offer,"7. Trade",2,secret,"Trade")
    issecretvalue=nil
    PlaySound=oldSound
    db.rogueSound="off"
    eq(#chat+#invited,0,"no automatic dispatch")

    GetChannelList=function() return 7,"Trade",false,7,"GRS",false end
    eq(menu()["7. Trade"],nil,"conflicting slot unavailable")
    GetChannelList=function() return 2,"TradeLocal",false,5,"Trade",false,9,"Services",true end
    issecretvalue=function(value) return value=="TradeLocal" end
    eq(menu()["2. TradeLocal"],nil,"restricted name omitted")
    eq(menu()["9. Services"],nil,"disabled channel omitted")
    issecretvalue=nil
    ads.YELL=false
    all.Yell()
    ads.YELL=true
    IsInGuild=function() return false end
    all.Guild()
    GetChannelList=function() return 5,"New Group",false,4,"Trade - City",false end
    all["5. Trade - City"]()
    all["6. Trade (Services) - City"]()
    eq(#chat,0,"disabled, departed and stale destinations rejected")
    eq(receive("New Group",5),nil,"custom channel cannot inherit Trade listening")
    local changed=menu()
    eq(changed.Guild,nil,"guild unavailable")
    eq(changed["5. New Group"],nil,"custom channel cannot inherit Trade advertising")
    eq(changed["6. Trade (Services) - City"],nil,"Services unavailable")
    changed["4. Trade - City"]()
    eq(chat[1][2],"CHANNEL","manual channel send")
    eq(chat[1][3],4,"reassigned slot")
    eq(db.history.ads[1].channel,"Trade - City","history name")
    click(adButtons[2]) click(adButtons[2])
    GetChannelList=function() return 3,"Trade - City",false end
    menu()["3. Trade - City"]()
    eq(#chat,1,"preferences and renumbering cannot bypass cooldown")
    eq(#db.history.ads,1,"existing history untouched")
    advance(30)
    menu()["3. Trade - City"]()
    eq(chat[2][3],3,"manual send after cooldown")
    for _,label in ipairs(labels) do ads[label:upper()]=false end
    GetChannelList=function() return 7,"Blue Lantern",false,9,"Community:7218:5",false end
    IsInGroup=function() return true end
    GetNumGroupMembers=function() return 2 end
    GetNumSubgroupMembers=function() return 1 end
    local group,notice=menu()
    eq(notice,true,"non-interactive empty notice")
    eq(group[empty],nil,"notice is not a button")
    group.Party()
    eq(chat[3][2],"PARTY","party available independently")
    IsInRaid=function() return true end
    menu().Raid()
    eq(chat[4][2],"RAID","raid available independently")
    IsInGroup=function() return false end
    GetChannelList=nil
    ads.TRADE=true
    local none,info=menu()
    eq(next(none),nil,"unavailable channels omitted")
    eq(info,true,"empty when enabled destination unavailable")
    GetChannelList=function() return 7,"Blue Lantern",false,9,"Community:7218:5",false end
    MenuUtil=nil
    A.adMenu()
    eq(visible(empty).kind,"FontString","fallback notice is plain text")
    eq(A.bar.ad:IsEnabled(),true,"AD stays enabled")
    A.bar.ad.scripts.OnClick(A.bar.ad,"RightButton")
    eq(visible("Message placeholders")~=nil,true,"right-click still edits messages")
    eq(#chat,4,"no extra sends")
    A.setOpen(false)
    A.init(WootyLockpickingProfile)
    eq(A.db.channels.GUILD,true,"reinitialize with listening saved on")
    eq(A.db.adChannels.GUILD,false,"reinitialize with advertising saved off")
    eq(A.db.adChannels.YELL,false,"reinitialize with default-on channel saved off")
    eq(#A.db.history.ads,4,"manual ad history retained")
end
