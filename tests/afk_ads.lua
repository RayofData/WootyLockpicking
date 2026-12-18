-- A hidden bar and city offers disabled. Only a real menu selection may clear AFK.
return function(A,eq,fire,advance,objects,chat)
    local db,ads=A.db,A.db.history.ads
    local afk,zone,mode=true,"Stormwind City","immediate"
    local clears,sends,offers=0,0,0
    local function flags(value) afk=value fire("PLAYER_FLAGS_CHANGED","player") end
    local function go(to) zone=to fire("ZONE_CHANGED_NEW_AREA") end
    local function status() return afk end
    UnitIsAFK=status
    GetRealZoneText=function() return zone end
    local function send(line,kind,_,id)
        if kind=="AFK" then
            clears=clears+1
            assert(afk==true and line=="","only clear confirmed AFK")
            if mode=="denied" then return false end
            if mode=="blocked" then error("restricted") end
            if mode=="delayed" then return end
            flags(false)
            flags(false)
            if A.openShopPrompt and A.openShopPrompt:IsShown() then offers=offers+1 end
        else
            sends=sends+1
            assert(afk==false and #line>0,"send only after confirmation")
            if mode=="failed" then return false end
            chat[#chat+1]={line,kind,id}
        end
    end
    C_ChatInfo.SendChatMessage=send
    local menu,menus={},0
    MenuUtil={CreateContextMenu=function(_,build)
        menus=menus+1
        build(nil,{CreateTitle=function() end,CreateButton=function(_,label,fn) menu[label]=fn end})
    end}
    flags(true)
    local ad=A.bar.ad
    ad.scripts.OnClick(ad,"LeftButton")
    ad.scripts.OnClick(ad,"RightButton")
    WootyLockpicking_OpenAd()
    SlashCmdList.WOOTYLOCKPICKING("ad")
    SlashCmdList.WOOTYLOCKPICKING("ad test Rogue LFW lockpicking in SW")
    fire("CHAT_MSG_WHISPER","Can you open a box?","Sample Buyer")
    fire("CHAT_MSG_YELL","LFW lockpicking tips welcome","Sample Seller")
    A.refresh()
    local post=assert(menu.Yell)
    post(nil,{buttonName="RightButton"})
    db.enabled.yell=false post() db.enabled.yell=true
    db.adChannels.YELL=false post() db.adChannels.YELL=true
    local template=db.messages.yell
    for _,bad in ipairs({"","   ",string.rep("a",250).."%zone%"}) do db.messages.yell=bad post() end
    db.messages.yell=template
    GetChannelList=function() return 2,"General",false end
    menu["2. Trade"]()
    A.toggleDemo() post() A.toggleDemo()
    eq(clears+sends+#ads,0,"navigation, demo and invalid choices are inert")
    eq(A.open,false,"validation leaves closed")
    eq(A.send("","YELL"),false,"ordinary send still rejects empty input")
    UnitIsAFK=nil post()
    UnitIsAFK=function() error("restricted") end post()
    local secret={}
    issecretvalue=function(v) return v==secret end
    afk=secret UnitIsAFK=status post()
    issecretvalue=nil afk=true
    C_ChatInfo.SendChatMessage=nil post()
    C_ChatInfo.SendChatMessage=send
    C_PvP={IsInRatedMatchWithDeserterPenalty=function() return true end}
    post()
    C_PvP=nil
    eq(clears+sends,0,"unavailable or restricted APIs fail safely")
    local failed="Unable to leave AFK. Please leave AFK manually and try again."
    local choose="AFK cleared. Select a channel to advertise."
    local originalPrint,notices,timer=A.print,{}
    A.print=function(message) notices[#notices+1]=message end
    C_Timer.NewTimer=function(seconds,callback)
        timer={seconds=seconds,fire=callback,Cancel=function(self) self.cancelled=true end}
        return timer
    end
    for i,behavior in ipairs({"denied","blocked","delayed"}) do
        notices={}
        mode=behavior
        post()
        eq(clears,i,"one AFK attempt for "..mode)
        eq(sends+#ads,0,"unconfirmed AFK never posts")
        eq(A.open,false,"unconfirmed AFK stays closed")
        eq(table.concat(notices," | "),mode=="delayed" and "" or failed,"only definitive failures report an error")
    end
    -- Forever can leave UnitIsAFK true until a later player flag event.
    local before=menus
    post()
    flags(true)
    eq(clears,3,"do not toggle again while awaiting confirmation")
    eq(#notices,0,"wait silently for the client")
    local obsolete=timer
    flags(false) flags(false)
    eq(obsolete.cancelled,true,"confirmation cancels timeout")
    obsolete.fire()
    eq(table.concat(notices," | "),choose,"one delayed Yell selection, one outcome")
    eq(A.open and A.bar:IsShown(),true,"delayed Yell opens and reveals")
    eq(A.openShopPrompt and A.openShopPrompt:IsShown() or false,false,"no return offer for delayed Yell")
    eq(menus,before+1,"reopen AD once")
    eq(sends+#ads,0,"outdoor Yell needs a fresh click")
    eq(A.recentAd(),nil,"fallback starts no reply window")
    flags(true)
    notices={}
    post()
    obsolete.fire()
    eq(#notices,0,"old callback cannot complete the new request")
    advance(timer.seconds)
    timer.fire()
    timer.fire()
    eq(table.concat(notices," | "),failed,"one timeout message")
    eq(A.open,false,"timeout leaves the shop closed")
    advance(30)
    flags(false)
    eq(A.openShopPrompt:IsShown(),true,"unrelated return still prompts")
    eq(sends,0,"expired action cannot send")
    flags(true)
    mode="failed"
    notices={}
    post()
    eq(not afk and A.open,true,"confirmed AFK removal opens even if chat declines the ad")
    eq(table.concat(notices," | "),choose,"declined ad after clearing AFK gives one instruction")
    eq(sends,1,"failed post attempted once")
    eq(#ads,0,"no history for failed post")
    eq(A.recentAd(),nil,"no reply window")
    A.setOpen(false)
    post()
    eq(A.open,false,"ordinary declined ad still leaves the shop closed")
    mode="immediate"
    A.setOpen(true)
    A.showBar(false)
    flags(true)
    notices={}
    post()
    eq(#notices,0,"immediate AFK confirmation succeeds silently")
    eq(A.open and A.bar:IsShown(),true,"AFK click opens and reveals in city")
    eq(A.openShopPrompt:IsShown(),false,"advertising consumes the AFK reopening offer")
    eq(#ads,1,"failed post did not consume cooldown")
    eq(A.recentAd(),ads[1],"successful send starts normal reply window")
    eq(offers,0,"no opening flash during synchronous flag events")
    db.afkProtection=false
    flags(true)
    local attempts=clears
    post()
    eq(clears,attempts,"cooldown before AFK removal")
    advance(30)
    go("Elwynn Forest")
    SendChatMessage=send
    C_ChatInfo.SendChatMessage=nil
    MenuUtil=nil
    A.adMenu()
    local fallback
    for _,o in ipairs(objects) do if o.item and o.item.kind=="YELL" then fallback=o end end
    fallback.scripts.OnClick(fallback,"RightButton")
    eq(clears,attempts,"fallback right-click ignored")
    fallback.scripts.OnClick(fallback,"LeftButton")
    flags(false) flags(false) A.tick()
    eq(clears,attempts+1,"legacy AFK command despite disabled protection")
    eq(#chat,2,"one ad per successful selection")
    eq(#ads,2,"single record per ad")
    eq(A.recentAd(),ads[2],"second reply window")
    eq(A.open,true,"already-open shop stays open outside")
    A.setOpen(false)
    advance(30)
    flags(true)
    A.showBar(false)
    post()
    eq(A.open and A.bar:IsShown(),true,"AFK ad opens outside")
    eq(#ads,3,"one outside ad")
    advance(30)
    go("Stormwind") go("Elwynn Forest")
    local closing=A.closeShopPrompt
    mode="failed" post()
    eq(A.open and closing:IsShown(),true,"failed send preserves closing decision")
    eq(A.recentAd(),ads[3],"failure preserves previous reply window")
    mode="immediate" post()
    eq(closing:IsShown(),false,"success means Keep Open")
    advance(30)
    if closing.scripts.OnUpdate then closing.scripts.OnUpdate(closing,30) end
    eq(A.open,true,"no obsolete close after ad")
    db.afkProtection=true
    go("Stormwind")
    flags(true) flags(false)
    eq(A.openShopPrompt:IsShown(),true,"return offer before ordinary send")
    post()
    eq(A.open and not A.openShopPrompt:IsShown(),true,"available ad replaces opening offer")
    eq(#ads,5,"available ads open or keep open exactly once")
    eq(#chat,5,"AFK command never counted as ad")
    eq(clears,8,"only confirmed AFK selections attempt a clear")
    eq(offers,0,"no offer during any AFK clear")

    -- Party can be sent after the click. Check the original destination again.
    local grouped=true
    IsInGroup=function() return grouped end
    mode="delayed"
    flags(true)
    A.showBar(false)
    A.adMenu()
    local party
    for _,o in ipairs(objects) do if o.item and o.item.kind=="PARTY" then party=o end end
    notices={}
    party.scripts.OnClick(party,"LeftButton")
    flags(false) flags(false) A.tick()
    timer.fire()
    eq(#notices,0,"delayed party confirmation is silent")
    eq(A.open and A.bar:IsShown(),true,"delayed party opens and reveals")
    eq(A.openShopPrompt:IsShown(),false,"no AFK reopening prompt on delayed confirmation")
    eq(#chat,6,"party sent only once")
    eq(chat[6][2],"PARTY","original destination")
    eq(#ads,6,"party recorded once")
    eq(A.recentAd(),ads[6],"party reply window")
    party.scripts.OnClick(party,"LeftButton")
    eq(#chat,6,"party cooldown applies after confirmation")
    advance(30)
    flags(true)
    A.adMenu()
    party.scripts.OnClick(party,"LeftButton")
    grouped=false
    flags(false)
    eq(#chat,6,"departed group cannot receive the pending ad")
    eq(#ads,6,"invalidated selection creates no ad history")

    -- The fallback menu also needs to stay open until the player clicks again.
    flags(true)
    A.showBar(false)
    A.adMenu()
    notices={}
    fallback.scripts.OnClick(fallback,"LeftButton")
    afk=false
    advance(timer.seconds)
    timer.fire()
    eq(table.concat(notices," | "),choose,"final status check can confirm without a flags event")
    eq(fallback.parent:IsShown(),true,"fallback dropdown reopened")
    eq(A.open and A.bar:IsShown(),true,"fallback reveals despite disabled city setting")
    eq(A.recentAd(),nil,"no reply window before second click")
    fallback.scripts.OnClick(fallback,"LeftButton")
    flags(false) timer.fire()
    eq(#ads,7,"one record after the second click")
    eq(chat[7][2],"YELL","second click sends Yell")
    eq(A.recentAd(),ads[7],"reply window starts on actual send")
    advance(30)
    flags(true)
    notices={}
    post()
    A.setOpen(false)
    flags(false) timer.fire()
    eq(A.open,false,"manual close cancels the pending opening")
    eq(A.openShopPrompt:IsShown(),false,"late confirmation cannot undo a manual close with a prompt")
    eq(#notices,0,"no stale message after cancellation")
    eq(#ads,7,"no ad after cancellation")
    A.print=originalPrint
end
