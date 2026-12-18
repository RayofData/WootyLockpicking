-- Run through the real PLAYER_LOGIN entry point once per Lua process.
return function(A,eq,fire,objects,chat,invites,mode)
    if mode=="malformed" then
        local notices=0
        local original=A.print
        A.print=function() notices=notices+1 end
        local profiles={
            {channels="invalid"},
            {adChannels="invalid"},
            {mail={pending={}}},
            {jobs={{id=1,name="No key",trades={}}}},
            {history={ads="invalid"}},
            {mail={pending={},orders={{name="Test",units=false}}}},
            {mail={pending={{name="Test",key="test",units=false}},orders={}}},
            {mail={pending={},orders={{name="Test",units={false}}}}},
        }
        for i,profile in ipairs(profiles) do
            WootyLockpickingProfile=profile
            fire("PLAYER_LOGIN")
            eq(notices,i,"invalid profile reported once")
            eq(WootyLockpickingProfile,profile,"original profile preserved")
            eq(profile.messages,nil,"no partial initialization")
            eq(A.db,nil,"no active profile")
            eq(SlashCmdList.WOOTYLOCKPICKING,nil,"commands inactive")
        end
        A.print=original
        return
    end
    if mode=="nonrogue" then
        UnitClass=function() return "Mage","MAGE" end
        fire("PLAYER_LOGIN")
        WootyLockpicking_OpenAd()
        eq(WootyLockpickingProfile,nil,"no profile created for another class")
        eq(SlashCmdList.WOOTYLOCKPICKING,nil,"no slash command for another class")
        eq(WootyLockpickingBar,nil,"no shop for another class")
        eq(A.openShopPrompt,nil,"no prompt for another class")
        eq(WootyLockpickingPick,nil,"no trade action for another class")
        eq(WootyLockpickingBags,nil,"no bag action for another class")
        eq(#chat+#invites,0,"non-rogue binding is silent")
        return
    end
    local current = A.VERSION
    local fresh = mode=="fresh" or mode=="fresh-combat"
    local busy = mode=="combat" or mode=="fresh-combat"
    local seen
    if mode=="upgrade" then seen="0.8.4" end
    if mode=="reload" then seen=current end
    if mode=="skip" then seen="0.7.3" end
    if mode=="unknown" then seen="0.6.8" end
    if not fresh then
        WootyLockpickingProfile={tourDone=true,lastSeenVersion=seen,price=1234,
            channels={GENERAL=false,TRADE=false,GUILD=true,SAY=true,WHISPER=false,BN=false,DEFENSE=true,GRS=true,SERVICE=true},
            messages={ad="custom ad"},minimapIcon="wooty",soundID=8959,soundChannel="Dialog",
            blocked={test=true},personalBoxes={{kind="Bag",id=16883,guid="test-box",
            name="Worn Junkbox",unlocked=1,items={},copper=0}},
            jobs={{id=4,key="test-forever",name="Test",first=time()-500,last=time()-500,
            tip=200,boxes=1,trades={{id=4,at=time()-500,tip=200,box={name="Steel Lockbox",id=4637}}}}},
            mail={orders={{name="Test",key="test-forever",tip=2,units={{name="Iron Lockbox",id=4634,guid="test-mail"}}}},pending={}}}
        if mode=="reload" then WootyLockpickingProfile.adChannels={YELL=false,SERVICES=true} end
        if mode=="skip" or mode=="unknown" then WootyLockpickingProfile.showShopInCities=false end
        WootyLockpickingProfile.barHidden=mode=="skip" or mode=="upgrade"
    end
    local combat=busy
    InCombatLockdown=function() return combat end
    fire("PLAYER_LOGIN")
    if busy then
        eq(WootyLockpickingNews,nil,"no combat popup")
        eq(WootyLockpickingOptions,nil,"no combat tour")
        eq(A.db.lastSeenVersion,nil,"unread during combat")
        combat=false
        fire("PLAYER_REGEN_ENABLED")
    end
    eq(A.db.lastSeenVersion,current,"records displayed version")
    local cities=mode~="skip" and mode~="unknown"
    eq(A.db.showShopInCities,cities,"city default preserves saved false")
    eq(A.bar:IsShown(),mode~="skip","city login respects saved visibility")
    if mode~="reload" then
        eq(A.openShopPrompt and A.openShopPrompt:IsShown() or false,cities,"opening offer at login")
    end
    eq(A.db.tourDone,true,"tour offered once")
    eq(WootyLockpickingOptions~=nil and WootyLockpickingOptions:IsShown() or false,fresh,"tour only on fresh install")
    eq(WootyLockpickingNews~=nil,not fresh and mode~="reload","news on upgrade alone")
    if not fresh then
        local listen,ads=A.db.channels,A.db.adChannels
        eq(listen.GENERAL,false,"saved General off")
        eq(listen.TRADE,false,"saved Trade off")
        eq(listen.GUILD,true,"saved Guild on")
        eq(listen.SAY,true,"saved Say on")
        eq(listen.YELL,true,"missing Yell")
        eq(listen.SERVICES,false,"retired service switch is unrelated")
        eq(listen.SERVICE,true,"legacy field retained")
        eq(listen.WHISPER,false,"preserve disabled whispers")
        eq(listen.BN,false,"preserve disabled Battle.net whispers")
        eq(ads.TRADE,true,"missing ad preference independent of listening")
        eq(ads.GUILD,false,"no copy of enabled Guild")
        eq(ads.YELL,mode~="reload","preserve false ad preference")
        eq(ads.SERVICES,mode=="reload","preserve true ad preference")
        eq(A.db.messages.ad,"custom ad","keeps custom messages")
        eq(A.db.minimapIcon,"wooty","keeps icon")
        eq(A.db.price,1234,"keeps price")
        eq(A.db.blocked.test,true,"keeps block list")
        eq(A.db.soundID,8959,"keeps alert")
        eq(A.db.soundChannel,"Dialog","keeps channel")
        eq(#A.db.mail.orders,1,"keeps mail")
        eq(A.wasOpened(A.db.personalBoxes[1]),false,"keeps unlock")
        eq(A.db.jobs[1].tip,200,"keeps sale")
    end
    local command=SlashCmdList.WOOTYLOCKPICKING
    local function click(o) o.scripts.OnClick(o,"LeftButton") end
    local f=WootyLockpickingNews
    if f then
        eq(f:IsShown(),true,"upgrade visible")
        eq(f.body.txt:find(current,1,true)~=nil,true,"latest shown")
        eq(f.body.txt:find("0.8.0",1,true)~=nil,mode=="skip","show missed updates")
        eq(f.body.txt:find("0.7.3",1,true),nil,"stop at version seen")
        click(f.done)
        eq(f:IsShown(),false,"Got it closes")
        fire("PLAYER_REGEN_ENABLED")
        eq(f:IsShown(),false,"later combat does not reopen")
    end
    command("versions")
    f=WootyLockpickingNews
    eq(f.all,true,"history command")
    eq(f.body.txt:find("0.1.0",1,true)~=nil,true,"earliest version")
    eq(f.down.enabled,true,"long history scrolls")
    click(f.down)
    eq(f.scroll.scroll>0,true,"page down")
    click(f.up)
    eq(f.scroll.scroll,0,"page up")
    f.scroll.scripts.OnMouseWheel(f.scroll,-1)
    eq(f.scroll.scroll>0,true,"mouse wheel")
    click(f.toggle)
    eq(f.all,false,"return to latest")
    eq(f.scroll.scroll,0,"new view starts at top")
    click(f.toggle)
    eq(f.all,true,"show all versions")
    click(f.done)
    local n=#objects
    for i=1,25 do command("news") click(f.toggle) click(f.done) end
    eq(#objects,n,"reopening news creates no additional widgets")
    command("general")
    for _,text in ipairs({"Version history","What's new"}) do
        local b
        for _,o in ipairs(objects) do
            if o.kind=="Button" and o.label and o.label.txt==text then b=o end
        end
        click(assert(b,text))
        eq(f:IsShown(),true,"General shortcut opens")
        eq(f.all,text=="Version history","right view")
        click(f.done)
    end
    eq(#chat+#invites,0,"news is silent")
    eq(A.open,false,"shop stays closed")
    eq(#A.db.jobs,fresh and 0 or 1,"no new sales")
end
