-- Private beta regression checks. Exercise the actual views, mail hooks,
-- bag snapshots and order ledger with simulated client callbacks.
return function(A,eq,fire,advance,objects,chat,invites,units,resizeText)
    local function has(s,v) return s:find(v,1,true)~=nil end
    local function click(b,mouse) assert(b and b.scripts.OnClick,"missing button") b.scripts.OnClick(b,mouse or "LeftButton") end
    local function card(name)
        for _,o in ipairs(objects) do
            if o.ask and o.data and o.original and o.data.name==name and o:IsShown() then return o end
        end
    end
    local function element(text)
        for _,o in ipairs(objects) do
            if o.kind=="FontString" and o.txt==text and o.parent.scripts.OnClick and o.parent.parent:IsShown() then return o.parent end
        end
        error("Control unavailable: "..text)
    end
    local command=SlashCmdList.WOOTYLOCKPICKING
    local function visit(tab) command(tab) end
    local function clean()
        A.setOpen(false)
        A.trade=nil A.rows={} A.order={} A.session={}
        A.init({}) A.refresh()
        A.db.sound=false
    end
    GetRealZoneText=function() return "Stormwind City" end
    IsInGroup=function() return false end
    IsInRaid=function() return false end
    units.target=nil units.party1=nil
    clean()
    A.init(WootyLockpickingProfile)
    local jobTotal,requestTotal=#A.db.jobs,#A.db.requests
    local sends,inv=#chat,#invites
    local function visibleLine(words)
        for _,o in ipairs(objects) do
            if o.kind=="FontString" and has(tostring(o.txt),words) then
                local visible,parent=true,o
                while parent do
                    if not parent:IsShown() then visible=false break end
                    parent=parent.parent
                end
                if visible then return o end
            end
        end
    end
    visit("tour")
    for i=1,10 do
        local active=false
        for _,o in ipairs(objects) do
            if o.kind=="FontString" and has(tostring(o.txt),"(step "..i.." of 10)") and o.parent.parent:IsShown() then active=true end
        end
        eq(active,true,"tour step "..i)
        if i==1 then
            eq(visibleLine("most important options")~=nil,true,"setup overview")
            eq(visibleLine("pickpocketing")~=nil,true,"intro covers personal data")
        elseif i==2 then
            eq(visibleLine("Show job bar and opening prompt in cities")~=nil,true,"tour shares city setting")
            click(element("Start tour over"))
            eq(visibleLine("(step 1 of 10)")~=nil,true,"restart returns to first tour page")
            click(element("Next"))
        elseif i==3 then
            eq(visibleLine("New request popups and sound")~=nil,true,"dedicated alerts section")
            local play=PlaySound
            local preview={}
            PlaySound=function(id,channel) preview[#preview+1]={id,channel} return true end
            click(visibleLine("Auction house bell").parent)
            click(visibleLine("Ambience").parent)
            eq(#preview,2,"sound choice and volume both preview")
            eq(preview[2][1],5274,"tour Auction house bell")
            eq(preview[2][2],"Ambience","tour volume channel")
            eq(A.db.soundID,5274,"tour sound saved to profile")
            eq(A.db.soundChannel,"Ambience","tour volume saved to profile")
            PlaySound=play
        elseif i==5 then
            eq(visibleLine("Meeting spot in my current zone"),nil,"meeting excluded from tour")
            eq(visibleLine("Suggested tip per job")~=nil,true,"tour still sets price")
            for _,preset in ipairs({{"10s",1000},{"25s",2500},{"50s",5000},{"1g",10000}}) do
                click(element(preset[1]))
                eq(A.db.price,preset[2],"preset in copper "..preset[1])
            end
            eq(A.parsePrice("10000"),10000,"raw copper input")
        elseif i==7 then
            for _,phrase in ipairs({"Respond to a customer","Invite","Whisper","Target","Manage the list","Try the board"}) do
                eq(visibleLine(phrase)~=nil,true,"board guidance "..phrase)
            end
        elseif i==8 then
            for _,phrase in ipairs({"When a trade opens","Ask to move box","Unlock box","Complete trade","receipt pops up after each"}) do
                eq(visibleLine(phrase)~=nil,true,"trade tour "..phrase)
            end
        elseif i==9 then
            for _,label in ipairs({"Business","Market","My Boxes","Pickpocketing"}) do
                eq(visibleLine(label)~=nil,true,"stats tour "..label)
            end
        elseif i==10 then
            eq(visibleLine("Find more WootyWoot WoW Forever Addons at https://wootywoot.com/addons")~=nil,true,"tour website")
            for _,service in ipairs({"Discord","YouTube","WootyWoot addons"}) do
                click(element(service))
                local copy=WootyLockpickingExport
                eq(copy.title.txt,service,"correct link selected")
                eq(copy.box.multi,false,"single line link")
                eq(copy.box:GetHeight(),30,"one-line edit height")
                eq(copy:GetHeight()<150,true,"compact copy dialog")
                eq(copy.box.txt:sub(1,8),"https://","copyable URL")
                if service=="WootyWoot addons" then eq(copy.box.txt,"https://wootywoot.com/addons","website URL") end
                if service=="YouTube" then eq(copy.box.txt,"https://www.youtube.com/@itswootywoot","channel URL") end
                copy:Hide()
            end
        end
        if i==7 then
            click(element("Show sample customers"))
            eq(#A.demo,3,"three sample cards")
            eq(#A.order,0,"no live demo requests")
            eq(WootyLockpickingOptions:IsShown(),false,"bar visible for demo")
            local sample=card("Mira Sample")
            sample.data.original=string.rep("lockbox ",8)
            A.refresh()
            local width=A.bar:GetWidth()
            resizeText(9)
            eq(A.bar.gold:GetWidth()>=A.bar.gold:GetStringWidth(),true,"larger text fits tips")
            eq(sample.original:GetHeight()>=sample.original:GetStringHeight(),true,"job text reflows with header")
            resizeText(6)
            eq(A.bar:GetWidth(),width,"restoring font restores bar width")
            for _,d in ipairs(A.demo) do
                local row=card(d.name)
                eq(row.target:GetAttribute("type1"),nil,"no protected demo action")
                eq(row.ask.enabled,false,"no demo question")
                eq(row.offer.enabled,false,"no demo whisper")
                eq(row.inv.enabled,false,"no demo invitation")
                click(row.inv) click(row.offer) click(row.ask)
            end
            click(A.bar.queue)
            eq(A.demo,nil,"clear demo")
            eq(WootyLockpickingOptions:IsShown(),true,"return to tour")
        end
        if i==8 then click(element("Back")) click(element("Next")) end
        click(element(i<10 and "Next" or "Finish"))
    end
    eq(A.db.tourDone,true,"tour completed")
    eq(WootyLockpickingOptions:IsShown(),true,"finish keeps settings open")
    eq(visibleLine("Requests to hide")~=nil,true,"finish opens targeting")
    visit("stats")
    click(element("Sales CSV"))
    eq(WootyLockpickingExport.box.multi,true,"return from link to CSV")
    eq(WootyLockpickingExport:GetHeight()>=380,true,"CSV size restored after link")
    WootyLockpickingExport:Hide()
    visit("messages")
    eq(visibleLine("Meeting spot in my current zone")~=nil,true,"meeting setting remains in Messages")
    visit("general")
    eq(visibleLine("Enable the Mark myself button")~=nil,true,"marker remains in General")
    eq(visibleLine("Find more WootyWoot WoW Forever Addons at https://wootywoot.com/addons")~=nil,true,"general website")
    click(element("Show sample customers"))
    click(card("Mira Sample").remove)
    eq(A.demo,nil,"clear sample with x")
    eq(#A.db.requests,requestTotal,"demo makes no records")
    eq(#A.db.jobs,jobTotal,"demo makes no sales")
    eq(#chat,sends,"no demo chat")
    eq(#invites,inv,"no demo invites")
    Minimap=CreateFrame("Frame")
    A.buildMinimap()
    local icon
    for _,o in ipairs(objects) do
        if o.parent==A.mini and o.kind=="Texture" and o.w==20 then icon=o end
    end
    local path
    icon.SetTexture=function(_,p) path=p end
    A.updateMinimap()
    eq(has(path,"Spell_Nature_MoonKey"),true,"default rogue icon")
    click(element("Wooty"))
    eq(has(path,"WootyLockpicking\\Media\\wooty-lock.tga"),true,"new W lock art")
    visit("targeting")
    local ex,following
    for _,o in ipairs(objects) do
        if o.kind=="FontString" and o.txt==A.replyHelp then ex=o end
        if o.kind=="FontString" and o.txt=="Advertisement response window" and o.parent.parent:IsShown() then following=o.parent end
    end
    eq(has(ex.txt,"keyword"),true,"ad help explains keyword requirement")
    local height=45
    ex.GetStringHeight=function() return height end
    fire("UI_SCALE_CHANGED")
    height=13
    for _,tab in ipairs({"messages","boxes","stats","activity","general","tour"}) do
        visit(tab) visit("targeting")
        eq(ex.parent.h>=45,true,"stale wrap after "..tab)
        eq(-following.point[5]+ex.parent.point[5]-ex.parent.h>=8,true,"gap after "..tab)
    end
    ex.GetStringHeight=nil
    fire("UI_SCALE_CHANGED")
    clean()
    eq(A.parsePrice("1g 02s 3c"),10203,"parse suggested price")
    eq(A.parsePrice("1g garbage"),nil,"invalid price")
    eq(A.parsePrice("0c"),0,"zero allowed")
    A.db.shortCityNames=true A.db.price=10000
    A.db.messages.ad="%zone% / %location% / %price%"
    A.db.messages.yell=A.db.messages.ad A.db.messages.offer=A.db.messages.ad
    for _,city in ipairs({{"Stormwind City","SW"},{"Orgrimmar","ORG"},{"Thunder Bluff","TB"},{"Undercity","UC"},{"Ironforge","IF"},{"Darnassus","DARN"}}) do
        GetRealZoneText=function() return city[1] end
        A.db.spots[city[1]]="Bank"
        eq(A.expand("ad"),city[2].." / Bank, "..city[2].." / 1g","city in ad")
        eq(A.expand("yell"),A.expand("ad"),"say and yell share short names")
        for _,channel in ipairs({"PARTY","RAID","WHISPER"}) do
            eq(A.expand("ad",nil,channel),A.expand("offer"),"short city in "..channel)
        end
        eq(A.expand("offer"),city[2].." / Bank, "..city[2].." / 1g","private short city")
    end
    GetRealZoneText=function() return "Stormwind City" end
    local lookup=A.inGroup
    A.inGroup=function() return "party1" end
    for _,k in ipairs({"invite","group","offer"}) do
        A.db.route[k]="group" A.message(k,{key="test",name="Mira Sample"})
        eq(chat[#chat][2],k=="offer" and "PARTY" or "WHISPER","route "..k)
    end
    A.inGroup=lookup
    A.setOpen(true)
    eq(A.bar.switch.caption.txt,"Close Shop","open label")
    A.toggleDemo() eq(A.demo,nil,"demo blocked in real shop")
    local originalAFK=UnitIsAFK
    UnitIsAFK=function() return true end
    fire("PLAYER_FLAGS_CHANGED","party1")
    eq(A.open,true,"ignore other players")
    fire("PLAYER_FLAGS_CHANGED","player")
    eq(A.open,false,"AFK closes")
    A.setOpen(true)
    eq(A.open,false,"AFK cannot reopen")
    eq(A.bar.switch.caption.txt,"Open Shop","closed label")
    UnitIsAFK=function() return false end
    fire("PLAYER_FLAGS_CHANGED","player")
    eq(A.open,false,"no auto-reopen")
    A.setOpen(true)
    A.db.afkProtection=false
    UnitIsAFK=function() return true end
    fire("PLAYER_FLAGS_CHANGED","player")
    eq(A.open,true,"AFK switch off")
    UnitIsAFK=originalAFK
    fire("PLAYER_FLAGS_CHANGED","player")
    local line="Is your lock resisting reality? Hire a 230-skill Rogue to whisper non-Euclidean truths to your boxes until they weep open."
    A.hear(line,"Seller Sample","TRADE","Trade")
    local row=card("Seller Sample")
    eq(row.target.caption.txt,"Target","default target")
    units.target={"Seller","Sample",42}
    fire("PLAYER_TARGET_CHANGED")
    eq(row.target.caption.txt,"Open trade","existing target")
    eq(has(row.target.attr.macrotext1,"/trade"),true,"trade action")
    units.target=nil
    row.target.scripts.PreClick(row.target,"LeftButton",false)
    eq(row.target.attr.type1,nil,"stale trade disarmed")
    fire("PLAYER_TARGET_CHANGED")
    eq(row.target.caption.txt,"Target","lost target")
    local old=row.data
    IsShiftKeyDown=function() return true end
    click(row.remove,"RightButton")
    IsShiftKeyDown=function() return false end
    eq(#A.db.requests,0,"reclassification removes demand")
    eq(A.db.history.competition[1].message,line,"original advert retained")
    eq(A.db.history.competition[1].rank,nil,"no competition rank")
    eq(A.db.blocked[old.key],nil,"seller not blocked")
    A.markCompetition(old)
    eq(#A.db.history.competition,1,"no duplicate")
    A.hear("I need to hire a rogue to open my boxes","Buyer Sample","TRADE","Trade")
    eq(#A.db.requests,1,"hire is not a seller keyword")
    local direct="Need lockpicking please"
    A.hear(direct,"Private Sample","WHISPER")
    A.markCompetition(A.rows[A.identity.Key("Private Sample")])
    eq(#A.db.history.competition,1,"private messages stay private")
    clean()

    local bag,inbox,out={}, {}, {}
    local hooks={}
    hooksecurefunc=function(name,fn) hooks[name]=fn end
    AutoLootMailItem=function() end
    TakeInboxMoney=function() end
    SendMail=function() error("No mail may be sent by addon") end
    NUM_BAG_SLOTS=0
    C_Container={GetContainerNumSlots=function() return #bag end,
        GetContainerItemLink=function(_,i)
            local r=bag[i] if r then return ("|Hitem:%d|h[%s]|h"):format(r.id,r.name) end
        end}
    C_Item={GetItemGUID=function(i) return bag[i] and bag[i].guid end}
    ItemLocation={CreateFromBagAndSlot=function(_,b,i) return i end}
    C_TooltipInfo={GetBagItem=function(_,i) return {lines={{},{leftText=bag[i].locked and "Locked" or "Container"}}} end}
    GetInboxNumItems=function() return #inbox end
    GetInboxHeaderInfo=function(i)
        local l=inbox[i]
        return nil,nil,l.from,l.subject or "Boxes",l.money or 0,l.cod or 0,15,#l.boxes,false,l.returned
    end
    GetInboxItem=function(i,n)
        local b=inbox[i].boxes[n] if b then return b.name,b.id end
    end
    GetSendMailItem=function(i) if out[i] then return out[i].name,out[i].id end end
    local function box(id,guid) return {id=id,name=A.catalogName(id),guid=guid,locked=true} end
    local sender="Guild Friend"
    local function take(reverse)
        hooks.AutoLootMailItem(1)
        local l=table.remove(inbox,1)
        for _,u in ipairs(l.boxes) do bag[#bag+1]=u end
        if reverse then fire("BAG_UPDATE_DELAYED") end
        fire("MAIL_INBOX_UPDATE") fire("BAG_UPDATE_DELAYED") fire("MAIL_INBOX_UPDATE")
    end
    local M=A.mail
    M.start()
    local mine=box(4634,"Item-personal")
    local iron=box(4634,"Item-iron")
    local steel=box(4637,"Item-steel")
    bag={mine}
    inbox={{from=sender,boxes={iron},money=10000},{from=sender,boxes={steel},money=2500},
        {from=sender,boxes={},subject="Gold only",money=90000}}
    fire("MAIL_SHOW")
    take(true)
    eq(#A.db.mail.pending,1,"one classification per collected letter")
    eq(WootyLockpickingBags.nextBox,nil,"hold duplicate types")
    eq(M.panel:IsShown(),true,"prompt shown")
    click(M.panel.primary)
    local order=A.db.mail.orders[1]
    eq(order.units[1].review,true,"ambiguous box needs confirmation")
    eq(M.panel:IsShown(),true,"explicit confirmation required")
    click(M.panel.other)
    click(M.panel.primary)
    eq(order.units[1].guid,"Item-iron","selected customer instance")
    eq(WootyLockpickingBags.nextBox.guid,"Item-iron","mail takes priority over personal")
    advance(660)
    take(false)
    click(M.panel.primary)
    eq(#A.db.mail.orders,1,"same sender beyond five minutes")
    eq(#order.units,2,"two letters one order")
    eq(order.tip,12500,"two attached tips recorded once")
    take(false)
    eq(order.tip,12500,"unrelated gold excluded")
    fire("MAIL_CLOSED")
    A.init(A.db) A.bags()
    eq(#A.db.mail.orders,1,"unfinished order survives init")
    iron.locked=false steel.locked=false
    fire("BAG_UPDATE_DELAYED")
    eq(order.units[1].picked~=nil,true,"manual iron pick")
    eq(order.units[2].picked~=nil,true,"manual steel pick")
    eq(#A.db.personalBoxes,0,"no personal loot or picks")
    eq(A.mail.protect(A.bagContainer(0,2)),true,"protected after unlock")
    fire("MAIL_SHOW")
    bag={mine,steel}
    out={iron}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_SEND_INFO_UPDATE")
    hooks.SendMail("Unrelated Rogue") fire("MAIL_SEND_SUCCESS")
    eq(order.units[1].returned,nil,"unrelated recipient")
    hooks.SendMail(sender) fire("MAIL_FAILED") fire("MAIL_SEND_SUCCESS")
    eq(order.units[1].returned,nil,"failed send")
    hooks.SendMail(sender) fire("MAIL_SEND_SUCCESS")
    eq(#A.db.jobs,1,"active mail is a sale")
    eq(A.db.jobs[1].mailStatus,"partially_returned","partial mail return")
    eq(order.units[1].returned~=nil,true,"first return")
    bag={mine} out={steel}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_SEND_INFO_UPDATE")
    hooks.SendMail(sender) fire("MAIL_SEND_SUCCESS") fire("MAIL_SEND_SUCCESS")
    eq(#A.db.jobs,1,"return closes one job once")
    eq(#A.db.mail.orders,0,"nothing left to return")
    eq(A.db.jobs[1].tip,12500,"mail tip")
    eq(A.db.jobs[1].boxes,2,"mail box count")
    A.showLastJob()
    local receipt=WootyLockpickingReceipt
    eq(receipt.total.txt,"2 boxes returned","no fabricated trades on mail receipt")
    eq(has(receipt.note.txt,"All boxes are returned"),true,"mail receipt rule")
    eq(receipt.ad:IsShown(),false,"no ad control on mail receipt")
    A.hideReceipt()
    eq(A.activeJob(order.key,time()),nil,"mail does not extend trade grouping")
    eq(A.history.canAttribute(A.db.jobs[1]),false,"mail never gets ad credit")
    eq(A.db.jobs[1].trades[1].shopOpen,false,"no shop-hour income")
    eq(has(A.exportTable("sales"),",12500,mail,"),true,"existing sales export")
    eq(has(A.exportTable("personal_loot"),"Iron Lockbox"),false,"personal loot unaffected")
    eq(has(A.report(),"Mail orders"),true,"mail subtotal")
    eq(A.totals("all",time()),12500,"money once")
    fire("MAIL_CLOSED")
    local alt=box(16884,"Item-alt")
    inbox={{from="My Alt",boxes={alt},money=1000}}
    fire("MAIL_SHOW") take(false)
    click(M.panel.other)
    eq(#M.db.orders,0,"personal mail excluded")
    alt.locked=false
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,1,"alt's item credited to personal history")
    eq(A.totals("all",time()),12500,"personal gold excluded")
    fire("MAIL_CLOSED")
    local unknown=box(4637,nil)
    inbox={{from=sender,boxes={unknown}}}
    fire("MAIL_SHOW") take(false)
    click(M.panel.primary)
    eq(M.db.orders[1].units[1].review,true,"missing GUID requires choice")
    click(M.panel.primary)
    unknown.locked=false
    fire("BAG_UPDATE_DELAYED")
    eq(M.protect(A.bagContainer(0,3)),true,"no GUID never bulk open customer")
    eq(M.db.orders[1].units[1].picked~=nil,true,"manual no-GUID pick")
    M.show(true)
    click(M.panel.primary) click(M.panel.primary)
    eq(#A.db.jobs,2,"manual return confirmation")
    eq(#A.db.personalBoxes,1,"manual mail excluded from personal")
    fire("MAIL_CLOSED")
    clean()
    bag={}
    inbox={{from=sender,boxes={box(4637,"Item-partial")},money=2300}}
    fire("MAIL_SHOW")
    local letter=inbox[1]
    bag={table.remove(letter.boxes,1)}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_INBOX_UPDATE")
    click(M.panel.primary)
    local pending=A.db.mail.orders[1]
    eq(pending.tip,0,"uncollected gold excluded")
    hooks.TakeInboxMoney(1) inbox={} fire("MAIL_INBOX_UPDATE") fire("MAIL_INBOX_UPDATE")
    eq(pending.tip,2300,"gold after attachment counted once")
    fire("MAIL_CLOSED")
    bag={box(4637,"Item-changed")}
    fire("BAG_UPDATE_DELAYED")
    eq(M.protect(A.bagContainer(0,1)),true,"missing original reserves possible replacements")
    clean()
    bag={}
    inbox={{from=sender,boxes={box(4637,"Item-later")},money=9100}}
    fire("MAIL_SHOW")
    hooks.TakeInboxMoney(1) inbox[1].money=0
    fire("MAIL_INBOX_UPDATE")
    eq(#M.db.pending,0,"money before attachment waits")
    take(false)
    click(M.panel.primary)
    eq(M.db.orders[1].tip,9100,"attachment picked up after money")
    fire("MAIL_CLOSED")
    clean()
    bag={}
    inbox={{from=sender,boxes={box(4637,"Item-first")},money=500},
        {from=sender,boxes={box(4637,"Item-second")},money=500}}
    fire("MAIL_SHOW")
    take(false)
    click(M.panel.primary)
    eq(M.db.orders[1].tip,500,"identical letter one")
    take(true)
    click(M.panel.primary)
    fire("MAIL_INBOX_UPDATE")
    eq(#M.db.orders,1,"single order for identical letters")
    eq(M.db.orders[1].tip,1000,"identical letter two")
    eq(#M.db.orders[1].units,2,"exact two units")
    fire("MAIL_CLOSED")

    -- A bodyless and tip-free letter. Four identical boxes on a new message,
    -- including a successful send that arrives before the final bag update.
    clean()
    local button=WootyLockpickingBags
    local myBox=box(4634,"Item-mine")
    local more=box(4634,"Item-more")
    more.locked=false
    bag={myBox,more}
    local batch={}
    for n=1,4 do batch[n]=box(4637,"Item-customer-"..n) end
    inbox={{from=sender,subject="",boxes=batch,money=0}}
    SendMailMailButton=CreateFrame("Button")
    SendMailNameEditBox=CreateFrame("EditBox")
    fire("MAIL_SHOW")
    take(false)
    eq(#M.db.pending,1,"one letter asks once")
    click(M.panel.primary)
    eq(#M.db.orders,1,"one customer order")
    eq(#A.db.jobs,0,"no sale before the first pick")
    eq(button.caption.txt,"Mail unlock (4)","customer priority")
    fire("MAIL_CLOSED")
    for i=1,4 do
        local ref=button.nextBox
        eq(ref.id,4637,"never choose the personal item")
        eq(ref.locked,true,"never open a customer's box")
        button.scripts.PreClick(button,"LeftButton",false)
        eq(button.attr.type1,"macro","real mail pick is permitted")
        eq(has(button.attr.macrotext1,"/cast "),true,"always pick, never bare use")
        fire("UNIT_SPELLCAST_SENT","player",ref.name,"pick-mail"..i,1804)
        fire("UNIT_SPELLCAST_SUCCEEDED","player","pick-mail"..i,1804)
        bag[ref.slot].locked=false
        fire("BAG_UPDATE_DELAYED")
        eq(#A.db.jobs,1,"one job from first pick")
        eq(A.db.jobs[1].boxes,i,"increment picked count")
        eq(#A.db.personalBoxes,0,"mail unlock is not a personal pick")
        eq(A.db.jobs[1].tip,0,"no tip required")
        local csv,n=A.exportTable("sales")
        eq(n,1,"active sale appears in CSV")
        eq(has(csv,i<4 and "unlocking" or "awaiting_return"),true,"sale state in CSV")
        if i==2 then A.init(A.db) A.bags() end
    end
    eq(button.caption.txt,"Return mail (4)","all customer boxes picked")
    eq(button.nextBox,nil,"no access to personal or customer loot")
    eq(button.attr.macrotext1,nil,"no stale use macro")
    click(M.panel.close)
    button.scripts.PostClick(button,"LeftButton",false)
    eq(M.panel.count.txt,"Order 1 of 1","one order card per sender")
    eq(has(M.panel.detail.txt,"4 unlocked"),true,"combined details")
    local jobID=A.db.jobs[1].id
    A.history.clear("business")
    eq(A.db.jobs[1].id,jobID,"clearing business retains incomplete order")
    out=batch
    fire("MAIL_SHOW")
    fire("MAIL_SEND_INFO_UPDATE")
    SendMailNameEditBox:SetText("  GUILD FRIEND-Forever  ")
    SendMailMailButton.scripts.PreClick(SendMailMailButton,"LeftButton",false)
    out={}
    fire("MAIL_SEND_INFO_UPDATE")
    hooks.SendMail(sender,"Steel Lockbox","")
    fire("MAIL_SEND_SUCCESS")
    eq(#M.db.orders,1,"items still in bags wait for removal")
    fire("MAIL_CLOSED")
    bag={myBox,more}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_SEND_SUCCESS")
    eq(#M.db.orders,0,"late bag update completes new mail")
    eq(#A.db.jobs,1,"one sale after return")
    eq(A.db.jobs[1].id,jobID,"sale ID never changes")
    eq(A.db.jobs[1].mailReturned,4,"all four returned")
    eq(A.db.jobs[1].mailStatus,"returned","no longer awaiting return")
    eq(has(A.exportTable("sales"),"4 x Steel Lockbox,0,mail,"),true,"one tip-free four-box CSV sale")
    eq(has(A.exportTable("sales"),",returned"),true,"return state in sales")
    eq(button.caption.txt,"Unlock (1)","personal button released")
    eq(button.nextBox.guid,myBox.guid,"personal locked box comes first")
    myBox.locked=false fire("BAG_UPDATE_DELAYED")
    eq(button.caption.txt,"Open (2)","two eligible personal boxes")
    A.init(A.db)
    eq(#A.db.jobs,1,"returned sale does not duplicate on reload")
    -- Upgrade a pre-0.8.1 stuck order, split in two and previously unreported.
    clean()
    local function legacy(offset)
        local o={key=A.identity.Key(sender),name=sender,tip=0,at=time()-200,units={}}
        for i=1,2 do
            local unit=box(4637,"Item-old"..(i+offset))
            unit.picked=time()-180
            o.units[i]=unit
        end
        return o
    end
    A.db.mail.orders={legacy(0),legacy(2)}
    A.init(A.db) A.bags()
    eq(#M.db.orders,1,"rejoin old unfinished orders")
    eq(#A.db.jobs,1,"recover missing legacy sale")
    eq(A.db.jobs[1].boxes,4,"all four historical unlocks")
    A.init(A.db) A.bags()
    eq(#A.db.jobs[1].trades,4,"upgrade is idempotent")
    M.show(true)
    click(M.panel.primary)
    eq(#M.db.orders,1,"manual return asks for confirmation")
    click(M.panel.other)
    eq(#M.db.orders,1,"cancel leaves all four waiting")
    click(M.panel.primary) click(M.panel.primary)
    eq(#M.db.orders,0,"confirm all four at once")
    eq(A.db.jobs[1].mailStatus,"returned","manual return finalizes sale")
    eq(M.panel:IsShown(),false,"no stuck awaiting-return message")

    -- The inbox can lag the bag update for the entire matching window.
    clean()
    local delayed=box(4634,"Item-delayed")
    bag={} out={} inbox={{from=sender,boxes={delayed}}}
    fire("MAIL_SHOW")
    bag={delayed}
    fire("BAG_UPDATE_DELAYED")
    for _,seconds in ipairs({7,1,1,3}) do
        advance(seconds)
        fire("BAG_UPDATE_DELAYED")
        eq(button.nextBox,nil,"pending arrival protected through second 12")
        eq(button.attr.macrotext1,nil,"no personal macro during arrival matching")
    end
    inbox={}
    fire("MAIL_INBOX_UPDATE")
    eq(#M.db.pending,1,"attachment still matches at second 12")
    M.choose(M.db.pending[1],true)
    eq(button.nextBox.guid,delayed.guid,"classified box available for mail unlock")
    fire("MAIL_CLOSED")
    delayed.locked=false
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,0,"delayed arrival never counted as personal")

    -- A box missing before this visit cannot be the one just sent.
    local copy=box(4634,"Item-copy")
    copy.locked=false
    bag={copy}
    fire("BAG_UPDATE_DELAYED")
    advance(600)
    fire("MAIL_SHOW")
    out={copy} bag={}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_SEND_INFO_UPDATE")
    hooks.SendMail(sender) fire("MAIL_SEND_SUCCESS")
    eq(#M.db.orders,1,"sending another copy does not settle a pre-missing order")
    eq(A.db.jobs[1].mailStatus,"awaiting_return","original remains outstanding")
    bag={delayed} out={}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_SEND_INFO_UPDATE")
    bag={} out={delayed}
    fire("BAG_UPDATE_DELAYED") fire("MAIL_SEND_INFO_UPDATE")
    advance(90)
    hooks.SendMail(sender) fire("MAIL_SEND_SUCCESS")
    eq(#M.db.orders,0,"original returned even after composing a long letter")
    fire("MAIL_CLOSED")
    clean()
    bag={} out={} inbox={}
    fire("MAIL_SHOW")
    bag={box(4634,"Item-unrelated")}
    fire("BAG_UPDATE_DELAYED")
    advance(13) fire("BAG_UPDATE_DELAYED")
    eq(button.nextBox.guid,bag[1].guid,"unmatched arrival released after window")
    fire("MAIL_CLOSED")
end
