-- Runs in the mock Forever client after the existing regression suite.
return function(A,eq,fire,advance,frames,chat,invites,exportDir)
    local H=A.history
    local keep=A.db
    A.rows={} A.order={} A.open=false
    A.init({})
    A.db.autoInvite=false
    A.db.showPopup=false
    local rank=180
    C_SkillInfo={GetSkillLineInfoByID=function() return {rank=rank,maxRank=300} end}
    local zone="Stormwind City"
    GetRealZoneText=function() return zone end
    local function hear(msg,name,id)
        return A.hear(msg,name or "Rue Stone","TRADE","Trade",nil,id)
    end
    local function serve(name,box,tip,attrs)
        local t={key=A.identity.Key(name),name=name,box=box,picked=box~=nil,money=tip or 0,rank=rank,zone=zone}
        for k,v in pairs(attrs or {}) do t[k]=v end
        return A.record(t,time())
    end
    for _,v in ipairs({
        {"Can anyone pick a 225 lockbox?",225},{"LF rogue with 175 lockpicking",175},{"Need 250 LP",250},
        {"Anyone open a lockbox requiring 125 skill?",125},{"LF lockpicking 300",300},
        {"Need 3 boxes opened, 225 skill",225},{"225lp",225},{"LF rogue 225+ lockpicking",225}
    }) do
        local ok,_,b,_,source=A.match(v[1],"TRADE")
        eq(ok,true,v[1]); eq(b.need,v[2],"parsed skill"); eq(source,"numeric","numeric provenance")
    end
    for _,line in ipairs({"Need 3 boxes opened","LF lockpicking 2 gold tip","Need lockpick 3 lockboxes","LF rogue to open my box, 25g tip","LF lockpicking 350",
        "Can a level 55 rogue pick my lockbox?","WTB Steel Lockbox 225g","LF healer with 225 skill"}) do
        local _,_,b=A.match(line,"TRADE")
        eq(b and b.numeric or false,false,line)
    end
    local beforeChat,beforeInvites=#chat,#invites
    hear("Need 250 LP in Ironforge",nil,9001)
    hear("Need 250 LP in Ironforge",nil,9001)
    eq(#A.db.requests,1,"duplicate chat delivery")
    local first=A.db.requests[1]
    eq(first.shopOpen,false,"observed closed"); eq(first.above,true,"skill independent of hide setting")
    eq(first.away,true,"known remote city"); eq(next(A.rows),nil,"closed shop has no queue")
    eq(#chat,beforeChat,"closed shop is silent"); eq(#invites,beforeInvites,"closed shop does not invite")
    eq(#A.db.history.customers,0,"no unserved profile")
    for _,field in ipairs({"name","guid","key","class","guild","race","original"}) do eq(first[field],nil,"no "..field.." on request") end
    eq(first.message,"Need 250 LP in Ironforge","original request text")
    advance(899)
    hear("Need 250 LP in Ironforge",nil,9002)
    eq(#A.db.requests,2,"a genuine repost has a new ID")
    advance(900)
    local iron=A.box("Iron Lockbox")
    local steel=A.box("Steel Lockbox")
    local job=serve("Rue Stone",iron,0,{level=38,guild="Rogue, Inc.",race="Human",class="ROGUE",guid="Player-1-A"})
    eq(A.db.requests[2].job,job.id,"closed contact at exactly 15 minutes from last ask")
    eq(A.db.requests[1].job,nil,"one job linked to latest genuine ask")
    serve("Rue Stone",iron,0)
    eq(A.db.requests[1].job,nil,"a second box never converts a prior repost")
    hear("Need 175 LP","Late Buyer")
    local expired=A.db.requests[#A.db.requests]
    advance(901)
    A.tick()
    serve("Late Buyer",iron,2)
    eq(expired.outcome,"unserved","expired match"); eq(expired.job,nil,"later trade has no expired link")
    A.setOpen(true)
    local session=A.db.history.active
    hear("Can anyone pick a 225 lockbox?", "Near One")
    local row=A.rows[A.identity.Key("Near One")]
    eq(row.box.numeric,true,"numeric queue"); eq(row.box.need,225,"queue skill")
    local req=row.request
    fire("CHAT_MSG_WHISPER","[Steel Lockbox]","Near One")
    eq(row.request,req,"followup is the same request"); eq(row.box.id,4637,"queue enriched without guessing")
    eq(req.need,175,"updated requirement"); eq(req.detection,"name","updated provenance")
    hear("Please open 2 Iron Lockboxes and 1 Steel Lockbox","Three Boxes")
    local three=A.db.requests[#A.db.requests]
    eq(three.types[1].quantity,2,"explicit quantity");eq(three.types[2].quantity,1,"explicit second quantity")
    zone="Ironforge"; advance(10); fire("ZONE_CHANGED_NEW_AREA")
    local h=A.db.history
    eq(h.intervals[1].reason,"location_change","split city")
    eq(h.intervals[2].session,session,"split shares session")
    A.db.spots[zone]="The bank"; advance(5); A.tick()
    eq(h.intervals[3].spot,"The bank","spot changes start new interval")
    H.ad("Trade","ad",'Rogue, "at bank"\nReady')
    local ad=h.ads[#h.ads]
    local previousMenu=MenuUtil
    local actualSend=C_ChatInfo.SendChatMessage
    local destinations={}
    MenuUtil={CreateContextMenu=function(_,builder)
        builder(nil,{CreateTitle=function() end,CreateButton=function(_,label,fn) destinations[label]=fn end})
    end}
    A.adMenu()
    eq(#h.ads,1,"opening the ad chooser is not a send")
    C_ChatInfo.SendChatMessage=function() return false end
    destinations.Yell()
    eq(#h.ads,1,"declined send has no ad record")
    C_ChatInfo.SendChatMessage=actualSend
    destinations.Yell()
    eq(#h.ads,2,"accepted send recorded once")
    eq(h.ads[2].variant,"yell","nearby template key")
    eq(h.ads[2].channel,"YELL","actual destination")
    MenuUtil=previousMenu
    advance(2)
    local mixed=serve("Three Boxes",iron,0,{level=42,guild=false})
    serve("Three Boxes",iron,0,{level=42,guild=false})
    serve("Three Boxes",steel,0,{level=43,guild="New guild"})
    serve("Three Boxes",nil,20000)
    eq(mixed.boxes,3,"payment has zero boxes"); eq(mixed.tip,20000,"receipt remains actual tip")
    local function shares()
        local out={}
        for _,r in ipairs(A.boxGuideRows()) do out[r.name]=r.tips end
        return out
    end
    eq(shares()["Iron Lockbox"],13335,"mixed iron plus unrelated 2c job")
    eq(shares()["Steel Lockbox"],6667,"mixed steel share")
    eq(mixed.adResponse,false,"Trade requests are explicitly organic")
    eq(H.attribute(mixed,true,ad),nil,"cannot mark a Trade ask as ad response")
    eq(mixed.adID,nil,"no ad ID after rejected mark")
    eq(#h.observations,3,"only first facts and changed facts create snapshots")
    eq(h.observations[#h.observations].level,43,"level change")
    eq(h.observations[#h.observations].guild,"New guild","guild change")
    eq(h.observations[#h.observations-1].guild,false,"confirmed unguilded retained")
    eq(#mixed.trades,4,"attribution does not add a trade")
    local before=H.playerLevel()
    local unitLevel=UnitLevel
    UnitLevel=function(u) if u=="player" then return before+1 end return unitLevel(u) end
    rank=185; advance(1);serve("Three Boxes",steel,0)
    eq(mixed.trades[5].rank,185,"rogue skill at event")
    eq(mixed.trades[5].rogueLevel,before+1,"rogue level at event")
    eq(shares()["Iron Lockbox"],10002,"late box recalculates all shares")
    local tie=serve("Tie Buyer",steel,1);serve("Tie Buyer",iron,0)
    eq(shares()["Iron Lockbox"],10003,"one copper tie uses stable name order")
    eq(tie.tip,1,"tie is one payment")
    eq(H.attribute(tie,true,ad),true,"manual ad link"); eq(tie.adID,ad.id,"specific send")
    H.attribute(tie,false); eq(tie.adResponse,nil,"undo attribution")
    H.attribute(tie,true); eq(tie.adID,h.ads[#h.ads].id,"manual click selects latest send")
    H.attribute(tie,true,ad)
    local oldAds=#h.ads
    local oldIntervals=#h.intervals
    A.open=false; A.init(A.db)
    eq(h.intervals[oldIntervals].reason,"interrupted","unknown close reason retained")
    eq(h.intervals[oldIntervals].closed,nil,"no fabricated close")
    local previousID=h.counters.trade
    A.init(A.db)
    eq(h.counters.trade,previousID,"repeat migration is idempotent")
    eq(#h.ads,oldAds,"dispatch history persists")
    local itemCalls=0
    C_Item.GetItemInfo=function(id)
        if id==5140 and itemCalls>0 then return "Flash Powder",nil,1,15,nil,"Reagent","Reagent",20,nil,nil,0 end
    end
    C_Item.RequestLoadItemDataByID=function() itemCalls=itemCalls+1 end
    A.rememberItem(5140,"Flash Powder"); eq(h.items[5140].sell,nil,"uncached price unknown")
    fire("GET_ITEM_INFO_RECEIVED",5140,true);eq(h.items[5140].sell,0,"known zero sell price")
    eq(h.items[5140].quality,1,"game quality")
    A.db.personalBoxes={{index=H.id("container"),kind="World",id=179489,name="Waterlogged Footlocker",
        opened=time(),fullyLooted=true,copper=203,items={["5140"]={name="Flash Powder",id=5140,qty=3}}}}
    if exportDir then
        for tableName in pairs(A.exportHeaders) do
            local f=assert(io.open(exportDir.."/"..tableName..".csv","wb"))
            f:write((A.exportTable(tableName)));f:close()
        end
    end
    local bc=#A.db.requests
    local bn=C_BattleNet
    UnitFactionGroup=function() return "Alliance" end
    C_BattleNet={GetAccountInfoByID=function()
        return {gameAccountInfo={clientProgram="WoW",isOnline=true,hasRealmInfo=true,characterName="Battle Friend",
            playerGuid="Player-1-BN",factionName="Alliance",realmName="Forever",gameAccountID=7}}
    end,IsGameAccountOnSameRealm=function() return true end}
    fire("CHAT_MSG_BN_WHISPER","Need 250 LP",nil,nil,nil,nil,nil,nil,nil,nil,nil,9911,"Player-1-BN",42,false)
    eq(#A.db.requests,bc+1,"closed Battle.net event")
    eq(A.db.requests[bc+1].source,"BN","Battle.net channel")
    fire("CHAT_MSG_BN_WHISPER","any rogues opening boxes?",nil,nil,nil,nil,nil,nil,nil,nil,nil,9912,"Player-1-BN",42,false)
    eq(#A.db.requests,bc+2,"closed Battle.net box request logged")
    eq(A.db.requests[bc+2].source,"BN","box question keeps Battle.net source")
    eq(A.rows[A.identity.Key("Battle Friend")],nil,"no closed Battle.net popup or queue")
    C_BattleNet=bn
    local dbID=h.dataset
    local priorJob=mixed.id
    local priorBoxes,priorRequests=#A.db.personalBoxes,#A.db.requests
    A.setOpen(true);hear("Need 175 LP","Keep Me")
    local kept=A.rows[A.identity.Key("Keep Me")]
    priorRequests=#A.db.requests
    A.db.messages.ad="custom"
    A.Options.Toggle("stats")
    local clearButton
    for _,o in ipairs(frames) do
        if o.kind=="FontString" and o.txt=="Clear History" and o.parent.scripts.OnClick then clearButton=o.parent end
    end
    assert(clearButton);clearButton.scripts.OnClick()
    local dialog=WootyLockpickingClear
    dialog.cancel.scripts.OnClick();eq(#A.db.jobs,4,"cancel preserves history")
    clearButton.scripts.OnClick();dialog.scripts.OnKeyDown(dialog,"ENTER")
    eq(#A.db.jobs,4,"enter defaults to cancel")
    clearButton.scripts.OnClick();dialog.scripts.OnKeyDown(dialog,"ESCAPE")
    eq(#A.db.jobs,4,"Escape is non-destructive")
    clearButton.scripts.OnClick();dialog.clear.scripts.OnClick()
    eq(#A.db.jobs,0,"confirmed reset")
    eq(#A.db.personalBoxes,priorBoxes,"personal history preserved");eq(#A.db.requests,priorRequests,"demand preserved")
    eq(h.dataset,dbID,"dataset identity retained");eq(A.db.messages.ad,"custom","settings retained")
    eq(A.rows[A.identity.Key("Keep Me")],kept,"queue survives");eq(kept.request.id~=nil,true,"keeps active request")
    eq(A.lastReceipt,nil,"receipt detached");eq(#h.customers,0,"profiles cleared")
    A.init(A.db); eq(#A.db.jobs,0,"persisted clear survives reload")
    local new=serve("Fresh Start",iron,11)
    eq(new.id>priorJob,true,"ID never reused")
    eq(new.trades[1].id>previousID,true,"trade ID high-water mark")
    eq(new.tip,11,"post-reset recording")
    A.open=false
    local archive={jobs={{id=78,name="Old Buyer",key="old buyer",first=123456,last=123457,boxes=1,tip=70,source="TRADE",
        trades={{box=iron,at=123456,tip=0},{at=123457,tip=70}}}},
        requests={{id=99,name="Legacy Visitor",at=123450,source="TRADE",job=78,box="Iron Lockbox"}},
        personalBoxes={{index=33,kind="Bag",id=4634,name="Iron Lockbox",zone="Old City",opened=123455,copper=75,
            items={["5140"]={id=5140,name="Flash Powder",qty=1}}}},shopSeconds={["2026-12-02"]=900}}
    A.init(archive)
    eq(archive.jobs[1].tip,70,"legacy money preserved");eq(archive.requests[1].job,78,"old link")
    eq(archive.personalBoxes[1].openedZone,nil,"new location stays unknown")
    eq(archive.history.legacyDaily["2026-12-02"],900,"legacy daily denominator preserved")
    eq(archive.history.items[5140].name,"Flash Powder","old catalog restored")
    eq(A.exportTable("requests"):find("Legacy Visitor",1,true),nil,"legacy export anonymous")
    A.init(archive);eq(#archive.history.customers,1,"legacy customer migration idempotent")
    A.setOpen(true);advance(15);A.setOpen(false)
    eq(archive.history.intervals[1].closed-archive.history.intervals[1].opened,15,"observed zero-tip interval")
    eq(archive.history.intervals[1].reason,"closed","normal closure")
    A.setOpen(true);advance(10);fire("PLAYER_LOGOUT")
    eq(archive.history.intervals[2].reason,"logout","known logout close")
    eq(archive.history.intervals[2].closed,time(),"actual logout timestamp")
    zone="City, with quotes"
    A.open=false
    local id=archive.jobs[1].trades[1].id; A.init(archive);eq(archive.jobs[1].trades[1].id,id,"legacy trade ID stays stable")
    -- Replay an upgrade from 0.5 with loot attached but no saved open time.
    local archived={history={schema=1},personalBoxes={
        {kind="Bag",id=16884,name="Sturdy Junkbox",unlocked=101,copper=107},
        {kind="Bag",id=16884,name="Sturdy Junkbox",unlocked=104,items={["5140"]={name="Flash Powder",id=5140,qty=3}}},
        {kind="Bag",id=16884,name="Sturdy Junkbox",unlocked=108,items={},copper=0},
    }}
    A.init(archived)
    A.init(archived)
    eq(A.personalReport():find("Sturdy Junkbox (Bag)   3 unlocked · 2 opened · 1s 7c looted",1,true)~=nil,true,"restored personal report")
    for _,r in ipairs(A.boxGuideRows()) do
        if r.name=="Sturdy Junkbox" then eq(r.opened,2,"restored guide after repeated init") end
    end
    eq(archived.history.items[5140].quality,1,"older linked loot repopulates missing quality")
    eq(archived.personalBoxes[1].opened,nil,"historical timestamps left blank")
    eq(A.exportTable("personal_loot"):find("Sturdy Junkbox,Bag,1970-01-01T00:01:41Z,,1,",1,true)~=nil,true,"personal CSV inferred opening")
    A.setOpen(true)
    serve("Hourly Test",iron,10000)
    advance(900)
    A.setOpen(false)
    eq(A.exportTable("shop"):match("([^,]+)$"),"4.0000","1g in 15 minutes equals 4g per hour")
    -- Before 0.7 a Trade customer could be manually tagged as an ad response.
    local legacy=archive.jobs[1]
    legacy.source="Walk-up"
    legacy.adResponse=true
    legacy.adID=245
    legacy.attributionAt=124000
    A.init(archive)
    A.init(archive)
    eq(legacy.adResponse,false,"linked Trade request overrides older attribution")
    eq(legacy.adID,nil,"old ad no longer credited")
    eq(legacy.previousAdAttribution.id,245,"manual annotation retained on upgrade")
    eq(H.canAttribute(legacy),false,"upgraded receipt has no ad action")
    A.init({})
    A.open=false
    local k=A.identity.Key("Closed Customer")
    H.newRequest(k,"TRADE",time())
    H.newRequest(k,"WHISPER",time())
    local closedJob=serve("Closed Customer",iron,0)
    eq(closedJob.adResponse,false,"whisper after closed-shop Trade request")
    local private=serve("Private Customer",steel,0)
    eq(H.canAttribute(private),true,"other walk-up is independent")
    serve("Closed Customer",nil,350)
    A.init(A.db)
    eq(A.lastReceipt.id,closedJob.id,"same-second tie uses the final trade ID")
    eq(A.lastReceipt.adResponse,false,"Trade decision survives follow-up and reload")
    -- A partial history can contain numbered rows without the matching counters.
    A.init({})
    A.setOpen(true)
    local prior=serve("Earlier Buyer",iron,20,{level=32})
    A.setOpen(false)
    A.db.history.counters={}
    A.init(A.db)
    A.setOpen(true)
    local later=serve("Later Buyer",steel,50,{level=45})
    A.setOpen(false)
    eq(later.customerID>prior.customerID,true,"distinct customer after counter loss")
    eq(later.observationID>prior.observationID,true,"distinct observation after counter loss")
    eq(later.trades[1].id>prior.trades[1].id,true,"distinct trade after counter loss")
    eq(later.trades[1].interval>prior.trades[1].interval,true,"distinct shop opening after counter loss")
    local hours=A.exportTable("shop")
    eq(hours:find(",1,1,20,",1,true)~=nil,true,"old opening keeps its own job and tip")
    eq(hours:find(",1,1,50,",1,true)~=nil,true,"new opening keeps its own job and tip")
    if arg[3]=="benchmark" then
        A.init({});A.open=false
        local started=os.clock()
        for i=1,10000 do
            hear("Need 225 LP in Ironforge","Benchmark Buyer",i)
            if i%100==0 then advance(901); A.tick() end
        end
        local elapsed=os.clock()-started
        local bytes=0
        for _,r in ipairs(A.db.requests) do
            local n=3
            for k,v in pairs(r) do
                local literal=type(v)=="string" and string.format("%q",v) or tostring(v)
                n=n+#k+#literal+2
            end
            bytes=bytes+n
        end
        print(("10000 closed requests: %.3f CPU seconds, %d bytes of compact Lua request rows"):format(elapsed,bytes))
        eq(#A.db.requests,10000,"synthetic history loaded")
        eq(#A.db.history.customers,0,"benchmark creates no profiles")
    end
    A.init(keep)
end
