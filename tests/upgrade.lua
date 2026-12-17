-- Regression checks for the 0.7.1 upgrade.
return function(A,eq,fire,advance,frames,chat,invites,exportDir)
    local function has(s,piece) return s:find(piece,1,true)~=nil end
    local function click(b) b.scripts.OnClick(b) end
    local function labelButton(name)
        for _,o in ipairs(frames) do
            if o.kind=="FontString" and o.txt==name and o.parent.scripts.OnClick then return o.parent end
        end
    end
    local function reset()
        A.open=false
        A.rows,A.order,A.session={},{},{}
        A.init({})
        A.resetPocketWindow()
        A.db.showPopup=false
        A.db.sound=false
    end
    A.Options.Toggle("activity")
    for _,o in ipairs(frames) do
        assert(not has(o.txt or "","Open job summary by job number") and o.txt~="Show advanced CSVs")
    end
    reset()
    IsInGroup=function() return false end
    IsInRaid=function() return false end
    GetNumGroupMembers=function() return 0 end
    GetNumSubgroupMembers=function() return 0 end
    C_SkillInfo={GetSkillLineInfoByID=function() return {rank=191,maxRank=210} end}
    GetRealZoneText=function() return "Stormwind City" end
    eq(A.db.autoInvite,false,"new profile manual")
    A.setOpen(true)
    local msg="Need Iron Lockbox opened in SW"
    local buyer="Sam Smith"
    local function ask() A.hear(msg,buyer,"TRADE","Trade") end
    local base=#invites
    ask()
    A.db.reverseInvite=true
    local declined=0
    C_PartyInfo.DeclineInvite=function() declined=declined+1 end
    fire("PARTY_INVITE_REQUEST",buyer)
    eq(#invites,base,"no sends with automatic invitations off")
    eq(declined,0,"no automatic decline either")
    local row=A.rows[A.identity.Key(buyer)]
    A.invite(row,true)
    eq(#invites,base+1,"manual invitation")
    local whispers=#chat
    fire("CHAT_MSG_SYSTEM","|Hplayer:Sam Smith|h[Sam Smith]|h is already in a group.")
    eq(row.status,"Already grouped","hyperlinked full name")
    eq(#chat,whispers+1,"one followup")
    A.db.autoInvite=true
    for i=1,8 do
        advance(30)
        A.tick()
        ask()
        fire("PARTY_INVITE_REQUEST",buyer)
    end
    eq(#invites,base+1,"no timer or repost invitation")
    eq(declined,0,"no reverse retry")
    eq(#chat,whispers+1,"no repeated message")
    eq(#A.db.requests,9,"all distinct posts retained")
    A.invite(row,true)
    eq(#invites,base+2,"may retry by hand")
    fire("CHAT_MSG_SYSTEM","Sam Smith is already in a party.")
    eq(row.status,"Already grouped","second manual attempt still shows grouped")
    eq(#chat,whispers+1,"one warning per customer card")
    buyer="Another Buyer"
    ask()
    eq(#invites,base+3,"opt-in sends one invite")
    fire("CHAT_MSG_SYSTEM",buyer.." is already in a group.")
    advance(31)
    A.tick()
    eq(#invites,base+3,"opt-in also has no retry")
    A.init(A.db)
    eq(A.db.autoInvite,true,"explicit opt-in survives reload")
    local bar=A.bar
    eq(bar.gold.txt:match("^Today's Tips: ")~=nil,true,"tips caption")
    local function checkHeader(first)
        local right=0
        for _,widget in ipairs({first,bar.title,bar.gold,bar.switch,bar.ad,bar.gear}) do
            local anchor,offset,_,x=widget:GetPoint()
            local left=x or offset
            if anchor=="TOPRIGHT" then left=bar:GetWidth()+left-widget:GetWidth() end
            assert(left>=right,"header controls must stay in order without overlap")
            right=left+widget:GetWidth()
        end
        eq(right<=bar:GetWidth(),true,"header stays inside bar")
        eq(bar.gold:GetWidth()>=bar.gold:GetStringWidth(),true,"tips fit their button")
    end
    checkHeader(bar.logo)
    local originalGold=A.dayGold
    local originalWidth=bar:GetWidth()
    A.dayGold=12345678910
    A.refresh()
    eq(has(bar.gold.txt,A.money(A.dayGold)),true,"large tip keeps every denomination")
    checkHeader(bar.logo)
    local n=#frames
    A.refresh()
    eq(#frames,n,"refresh reuses header widgets")
    A.dayGold=originalGold
    A.refresh()
    eq(bar:GetWidth(),originalWidth,"bar recovers its usual width")
    reset()

    -- Simulate a delayed party transition. Events must never attempt the
    -- protected marker API even if the group takes time to become visible.
    local original=C_Timer.After
    local callbacks={}
    C_Timer.After=function(delay,fn) callbacks[#callbacks+1]=fn end
    local inParty,mark,calls=false,0,0
    IsInGroup=function() return inParty end
    GetRaidTargetIndex=function() return mark end
    SetRaidTarget=function() calls=calls+1 end
    A.db.markInParty=true
    A.db.raidMark=6
    fire("GROUP_JOINED")
    eq(A.bar.marker:IsShown(),false,"no marker while solo")
    eq(bar.logo:IsShown(),true,"normal logo while solo")
    inParty=true
    callbacks[1]()
    eq(A.bar.marker:IsShown(),true,"party visible after delayed roster")
    eq(bar.logo:IsShown(),false,"marker takes the logo slot")
    eq(bar.title:IsShown(),true,"marker leaves title visible")
    checkHeader(bar.marker)
    eq(A.bar.marker.attr.marker,6,"selected square prepared")
    eq(A.db.managedMarker,nil,"unconfirmed mark stays unowned")
    callbacks[2]()
    callbacks[3]()
    eq(calls,0,"no direct protected calls")
    eq(A.markerMacro,nil,"unlock has no marker macro")
    callbacks={}
    fire("GROUP_ROSTER_UPDATE")
    eq(A.bar.marker.attr.action,"set","do not toggle off on repeated clicks")
    A.db.markInParty=false
    A.applyMarker()
    for _,fn in ipairs(callbacks) do fn() end
    eq(A.bar.marker:IsShown(),false,"no stale button")
    eq(bar.logo:IsShown(),true,"turning off marker restores logo")
    eq(A.bar.switch.attr.marker,nil,"disabled marker cannot be applied")
    A.db.markInParty=true
    A.applyMarker()
    eq(A.bar.switch.attr.marker,nil,"opening cannot mark")
    local switch=A.bar.switch
    local closed=table.concat(switch.fill,",")
    switch.scripts.PostClick(switch,"LeftButton",false)
    eq(A.open,true,"marker-enabled shop switch opens")
    eq(table.concat(switch.fill,",")~=closed,true,"open shop has a distinct state")
    eq(A.db.managedMarker,nil,"opening did not claim an icon")
    A.bar.marker.scripts.PreClick(A.bar.marker,"LeftButton",false)
    mark=6
    fire("RAID_TARGET_UPDATE")
    eq(A.db.managedMarker,6,"server event confirms icon")
    eq(bar.logo:IsShown(),true,"confirmed marker restores logo")
    eq(A.bar.switch.attr.type1,nil,"no marker on shop button")
    switch.scripts.PostClick(switch,"LeftButton",false)
    eq(A.open,false,"shop switch closes")
    eq(table.concat(switch.fill,","),closed,"close restores the closed state")
    A.db.markInParty=false
    A.applyMarker()
    eq(A.bar.clearMarker:IsShown(),true,"owned mark can be removed")
    eq(bar.logo:IsShown(),false,"clear action takes the same slot")
    eq(bar.title:IsShown(),true,"clear action leaves title visible")
    checkHeader(bar.clearMarker)
    mark=2
    fire("RAID_TARGET_UPDATE")
    eq(A.bar.clearMarker:IsShown(),false,"other mark cannot be cleared")
    eq(bar.logo:IsShown(),true,"logo returns when clear is no longer available")
    mark=0
    A.db.markInParty=true
    A.db.raidMark=8
    IsInRaid=function() return true end
    UnitIsGroupLeader=function() return false end
    UnitIsGroupAssistant=function() return false end
    A.setOpen(true)
    eq(A.bar.marker:IsShown(),false,"raid without permissions")
    eq(calls,0,"no protected calls on group events")
    IsInRaid=function() return false end
    fire("GROUP_JOINED")
    eq(bar.marker:IsShown(),true,"party permits marker again")
    inParty=false
    fire("GROUP_LEFT")
    eq(bar.marker:IsShown(),false,"leaving party hides marker action")
    eq(bar.logo:IsShown(),true,"leaving party restores logo")
    C_Timer.After=original
    reset()

    local jobs={}
    local function serve(name,money)
        return A.record({name=name,key=A.identity.Key(name),box=A.box("Iron Lockbox"),
            money=money or 0,picked=true,level=41,zone=A.zone()},time())
    end
    for i=1,7 do
        jobs[i]=serve("Customer "..string.char(64+i))
        advance(3)
    end
    local returned=serve(jobs[1].name,10000)
    eq(returned,jobs[1],"first visit becomes most recent again")
    A.init(A.db)
    A.showLastJob()
    local panel=WootyLockpickingReceipt
    eq(panel.job.id,jobs[1].id,"recent order survives reload")
    eq(panel.newer.enabled,false,"newest boundary")
    eq(panel.again:IsShown(),true,"latest receipt has trade again")
    local order={7,6,5,4}
    for pos,index in ipairs(order) do
        click(panel.older)
        eq(panel.job.id,jobs[index].id,"older receipt "..pos)
        eq(panel.position,pos+1,"job position")
        eq(panel.again:IsShown(),false,"older receipts cannot trade again")
    end
    eq(panel.older.enabled,false,"only five most recent jobs")
    click(panel.older)
    eq(panel.job.id,jobs[4].id,"no wraparound")
    click(panel.newer)
    eq(panel.job.id,jobs[5].id,"newer receipt")
    click(panel.thank)
    eq(chat[#chat][3],jobs[5].name,"thank the displayed customer")
    A.showLastJob()
    eq(panel.job.id,jobs[1].id,"browsing does not replace Last Job")
    A.history.clear("business")
    eq(panel.recent,nil,"clear removes receipt history")
    reset()

    local ad='LFW Rogue opening lockboxes at SW bank, Lockpicking 225, 1g 25s each'
    local name="Other Rogue"
    local function post(msg,id,who) A.hear(msg,who or name,"TRADE","Trade",nil,id) end
    post(ad,101)
    post(ad,101)
    post(ad,102)
    post(ad,103,"Joy Keys")
    post("WTS [Steel Lockbox] 23s",104)
    post("LFW tailoring or enchanting, tips welcome",105)
    post("LFM Rogue for SM",106)
    local offers=A.db.history.competition
    eq(#offers,2,"count reposts, exclude own ads and non-services")
    eq(offers[1].rank,nil,"no stored competitor skill")
    eq(offers[1].price,"1g 25s","advertised price")
    eq(offers[1].zone,"Stormwind City","advertised zone")
    post("Free lockpicking, rogue at IF bank! Tips welcome",107)
    eq(offers[3].price,"free","free ad")
    eq(offers[3].zone,"Ironforge","IF with a location cue")
    eq(#A.db.requests,0,"offers stay out of requests")
    A.setOpen(true)
    post("Rogue opening lockboxes, lockpicking 180. Tips welcome!",108)
    eq(#A.order,0,"ads do not queue")
    post("Need Iron Lockbox opened by bank, /w Sam Smith",109,"Sam Smith")
    post("Need Iron Lockbox opened by bank, /w Sam Smith",110,"Sam Smith")
    eq(#A.db.requests,2,"buyer repeats retained")
    local report=A.exportTable("requests")
    eq(has(report,"Sam Smith"),false,"sender explicitly mentioned in request redacted")
    eq(has(report,"[player]"),true,"redaction visible")
    eq(has(A.marketReport(),"Other lockpicking ads   4"),true,"competition stats")
    post("=1+2 need Iron Lockbox opened in SW",111,"Formula Tester")
    eq(has(A.exportTable("requests"),"'=1+2"),true,"CSV formula neutralized")
    local before=#A.db.requests
    for _,id in ipairs({141,142}) do
        A.hear("open boxes","Whisper Buyer","WHISPER",nil,nil,id)
    end
    eq(#A.db.requests,before+1,"a repeated whisper updates one active request")
    A.setOpen(false)
    A.init(A.db)
    eq(#A.db.history.competition,4,"competition retained on reload")
    eq(A.personalLabel("World",2855,"Solid Chest"),nil,"ordinary chests excluded")
    eq(A.personalLabel("Bag",6354,"Small Locked Chest"),"Small Locked Chest","fishing container retained")

    -- Live loot is replayed through the same spell and loot events as the addon.
    local guid="Creature-0-1-2-3-12345-X"
    local dead=false
    local oldName,oldLevel=UnitName,UnitLevel
    UnitName=function(u) if u=="target" then return "Dock Thief" end return oldName(u) end
    UnitLevel=function(u) if u=="target" then return 43 end return oldLevel(u) end
    UnitGUID=function(u) if u=="target" then return guid end end
    UnitIsDeadOrGhost=function() return dead end
    local source=guid
    GetLootSourceInfo=function(i) return source,1 end
    local slots={
        {"1 Silver 5 Copper",0,nil,nil},
        {"Flash Powder",2,5140,1},
        {"Sturdy Junkbox",1,16884,1},
    }
    GetNumLootItems=function() return #slots end
    GetLootSlotInfo=function(i) local v=slots[i] return 1,v[1],v[2],nil,v[4] end
    GetLootSlotType=function(i) return slots[i][3] and 1 or 2 end
    GetLootSlotLink=function(i) return slots[i][3] and "item:"..slots[i][3] end
    C_Item.GetItemInfo=function(id)
        if id==5140 then return "Flash Powder",nil,1,15,nil,"Reagent","Reagent",20,nil,nil,7 end
        if id==16884 then return "Sturdy Junkbox",nil,1,43,nil,"Junk","Junk",1,nil,nil,0 end
    end
    local function cast(id,success)
        fire("UNIT_SPELLCAST_SENT","player","Dock Thief",id,921)
        if success then fire("UNIT_SPELLCAST_SUCCEEDED","player",id,921) end
    end
    local function take()
        fire("LOOT_READY",true)
        fire("LOOT_OPENED",true,false)
        for i=1,3 do fire("LOOT_SLOT_CLEARED",i) end
        fire("LOOT_CLOSED")
    end
    local h=A.db.history
    take()
    eq(#h.pockets,0,"normal NPC loot excluded")
    cast("interrupted")
    fire("UNIT_SPELLCAST_FAILED","player","interrupted",921)
    take()
    eq(#h.pockets,0,"failed spell excluded")
    cast("stale",true)
    advance(4)
    take()
    eq(#h.pockets,0,"stale pick excluded")
    cast("wrong",true)
    source="Creature-0-1-2-3-12345-Y"
    take()
    eq(#h.pockets,0,"other enemy excluded")
    source=guid
    cast("corpse",true)
    dead=true
    take()
    eq(#h.pockets,0,"corpse excluded")
    dead=false
    cast("success")
    fire("LOOT_READY",true)
    fire("LOOT_SLOT_CLEARED",1)
    eq(#h.pockets,0,"no credit before success")
    fire("UNIT_SPELLCAST_SUCCEEDED","player","success",921)
    fire("LOOT_OPENED",true,false)
    fire("CHAT_MSG_MONEY","You loot 1 Silver, 5 Copper.")
    fire("CHAT_MSG_LOOT","You receive loot: |Hitem:5140|h[Flash Powder]|hx2.")
    fire("LOOT_SLOT_CLEARED",2)
    fire("LOOT_SLOT_CLEARED",2)
    fire("LOOT_SLOT_CLEARED",3)
    fire("LOOT_CLOSED")
    fire("CHAT_MSG_LOOT","You receive loot: |Hitem:16884|h[Sturdy Junkbox]|h.")
    eq(#h.pockets,1,"one pocket")
    eq(h.pockets[1].copper,105,"money credited once")
    eq(h.pockets[1].items["5140"].qty,2,"items credited once")
    eq(h.pockets[1].items["16884"].qty,1,"junkbox counted as loot")
    eq(h.pockets[1].name,"Dock Thief","enemy name")
    eq(h.pockets[1].level,43,"enemy level")
    eq(h.pockets[1].zone,"Stormwind City","enemy zone")
    eq(#A.db.personalBoxes,0,"looted junkbox has not been opened")
    eq(#A.db.jobs,0,"pickpocket never a sale")
    eq(has(A.pocketReport(),"14c"),true,"vendor total")
    A.init(A.db)
    eq(#h.pockets,1,"pickpocket history survives reload")
    if exportDir then
        for _,key in ipairs({"competition","pickpocketing"}) do
            local file=assert(io.open(exportDir.."/"..key..".csv","wb"))
            file:write((A.exportTable(key)))
            file:close()
        end
    end
    cast("fast",true)
    slots={}
    fire("LOOT_OPENED",true,false)
    fire("LOOT_CLOSED")
    fire("CHAT_MSG_MONEY","You loot 2 Silver.")
    eq(#h.pockets,2,"fast auto loot uses personal receipts")
    eq(h.pockets[2].copper,200,"late coin receipt")
    A.history.clear("pockets")
    A.history.clear("market")
    eq(#h.pockets,0,"pockets cleared")
    eq(#h.competition,0,"ads cleared")
end
