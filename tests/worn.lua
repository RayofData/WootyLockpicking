-- End-to-end bar input. Fast Auto Loot may consume the contents before
-- there are any usable loot slots, source data or English chat receipts.
return function(A,eq,fire,advance)
    A.init({})
    A.open=false A.trade=nil
    local b=WootyLockpickingBags
    local bag,copper,slots,source={},8000,{},nil
    NUM_BAG_SLOTS=0
    local function link(t)
        if t and t.id then return ("|Hitem:%d:0|h[%s]|h"):format(t.id,t.name) end
    end
    C_Container={
        GetContainerNumSlots=function() return 8 end,
        GetContainerItemLink=function(_,i) return link(bag[i]) end,
        GetContainerItemInfo=function(_,i)
            local t=bag[i]
            if t then return {itemID=t.id,stackCount=t.qty or 1,hyperlink=link(t)} end
        end}
    GetMoney=function() return copper end
    C_Item={GetItemGUID=function(i) return bag[i] and bag[i].guid end}
    C_TooltipInfo={GetBagItem=function(_,i)
        return {lines={{},{leftText=bag[i].locked and "Locked" or "Container"}}}
    end}
    ItemLocation={CreateFromBagAndSlot=function(_,_,slot) return slot end}
    UnitGUID=function(u) if u=="player" then return "Player-42" end end
    GetNumLootItems=function() return #slots end
    GetLootSlotInfo=function(i)
        local r=slots[i]
        return 1,r.name,r.qty or 0,nil,nil,false,nil,nil,nil,r.coin
    end
    GetLootSlotType=function(i) return slots[i].coin and 2 or 1 end
    GetLootSlotLink=function(i) return link(slots[i]) end
    GetLootSourceInfo=function() return source,1 end
    local function powder(q) return {name="Flash Powder",id=5140,qty=q} end
    local function money() return {name="2 Silver, 15 Copper",coin=true} end
    local function click()
        b.scripts.PreClick(b,"LeftButton",true)
        b.scripts.PreClick(b,"LeftButton",false)
    end
    local function setup(id,locked)
        advance(6)
        slots={} source=nil
        bag={[2]=powder(7),[3]={name="Worn Junkbox",id=16883,guid=id,locked=locked}}
        fire("BAG_UPDATE_DELAYED")
        if locked then
            eq(b.caption.txt,"Unlock (1)","worn unlock button")
            click()
            fire("UNIT_SPELLCAST_SENT","player","Worn Junkbox","lock-worn",1804)
            fire("UNIT_SPELLCAST_SUCCEEDED","player","lock-worn",1804)
            bag[3].locked=false
            fire("BAG_UPDATE_DELAYED")
            eq(#A.db.personalBoxes,1,"worn unlocked once")
            eq(A.wasOpened(A.db.personalBoxes[1]),false,"pick alone does not imply open")
        end
        eq(b.caption.txt,"Open (1)","worn open button")
        click()
    end
    A.resetPersonalHistory()
    setup("Item-21-worn",true)
    -- The trace loses every loot notification. A stack grows, the box
    -- disappears, a new item takes its slot and money arrives last.
    bag[2]=powder(10)
    bag[3]={name="Linen Cloth",id=2589,qty=2}
    fire("BAG_UPDATE_DELAYED")
    copper=copper+215
    fire("PLAYER_MONEY")
    fire("BAG_UPDATE_DELAYED")
    local r=A.db.personalBoxes[1]
    eq(#A.db.personalBoxes,1,"unlock and open share one record")
    eq(A.wasOpened(r),true,"Worn Junkbox consumed by Auto Loot from bar")
    eq(r.copper,215,"Worn Junkbox coins after bag update")
    eq(r.items["5140"].qty,3,"counts just the increase of an existing stack")
    eq(r.items["2589"].qty,2,"counts a new stack in the former box slot")
    eq(A.personalReport():find("Worn Junkbox (Bag)   1 unlocked · 1 opened · 2s 15c looted",1,true)~=nil,true,"My Boxes summary")
    eq(A.personalReport():find("3 x Flash Powder",1,true)~=nil,true,"My Boxes item count")
    local csv,n=A.exportTable("personal_loot")
    eq(n,2,"two item stacks in personal CSV")
    eq(csv:find("Worn Junkbox,Bag,",1,true)~=nil,true,"personal CSV box")
    local _,copies=csv:gsub(",215,",",")
    eq(copies,1,"personal CSV coins appear once")
    for _,v in ipairs(A.boxGuideRows()) do
        if v.id==16883 then
            eq(v.opened,1,"guide Worn Junkbox openings")
            eq(v.coins,215,"guide Worn Junkbox money")
            eq(v.loot.total,5,"guide Worn Junkbox loot")
        end
    end
    setup("Item-22-worn",false)
    -- Auto Loot clears everything after READY. No OPENED or slot clears.
    slots={money(),powder(3)}
    fire("LOOT_READY",true)
    slots={}
    fire("LOOT_CLOSED")
    bag[3]=nil
    fire("BAG_UPDATE_DELAYED")
    r=A.db.personalBoxes[2]
    eq(r.copper,215,"READY snapshot without OPENED or slot clears")
    eq(r.items["5140"].qty,3,"READY stack without OPENED")
    setup("Item-23-worn",false)
    slots={money(),powder(3)}
    source="Item-23-worn"
    fire("LOOT_READY",true)
    fire("LOOT_OPENED",true,true)
    fire("LOOT_SLOT_CLEARED",1)
    fire("LOOT_SLOT_CLEARED",2)
    fire("LOOT_CLOSED")
    copper=copper+215
    bag[2]=powder(10) bag[3]=nil
    fire("PLAYER_MONEY") fire("BAG_UPDATE_DELAYED")
    fire("CHAT_MSG_MONEY","You loot 2 Silver, 15 Copper.")
    fire("CHAT_MSG_LOOT","You receive loot: "..link(powder(3)).."|rx3.")
    r=A.db.personalBoxes[3]
    eq(r.copper,215,"balance change and chat and cleared coin agree")
    eq(r.items["5140"].qty,3,"inventory, slot and chat count once")
    advance(6)
    copper=copper+999
    fire("PLAYER_MONEY")
    eq(r.copper,215,"unrelated later gold excluded")
    setup("Item-24-worn",false)
    bag[4]=bag[3] bag[3]=nil bag[2]=powder(11)
    copper=copper+20
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,3,"bag move and unrelated gains")
    setup("Item-25-worn",false)
    source="Creature-01-99" slots={powder(3)}
    fire("LOOT_READY",true) fire("LOOT_OPENED",true,false)
    fire("LOOT_SLOT_CLEARED",1) fire("LOOT_CLOSED")
    bag[2]=powder(10) bag[3]=nil
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,3,"creature gain and removal are not box loot")
    setup("Item-26-worn",false)
    fire("MERCHANT_SHOW")
    bag[2]=powder(9) bag[3]=nil
    copper=copper+215
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,3,"vendor interaction cancels unconfirmed fallback")
    setup("Item-27-worn",false)
    bag[3]=nil
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,3,"removal alone insufficient")
    setup("Item-28-worn",false)
    bag[3]=nil
    fire("CHAT_MSG_LOOT","You receive item: "..link(powder(1)).."|r.")
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,4,"alternate personal item receipt plus disappearance")
    eq(A.db.personalBoxes[4].items["5140"].qty,1,"alternate item message")
    setup("Item-29-worn",false)
    slots={powder(3)}
    fire("LOOT_READY",true) fire("LOOT_OPENED",true,true)
    fire("LOOT_SLOT_CLEARED",1) fire("LOOT_CLOSED")
    bag[3]={name="Unrelated gain",id=2589,qty=2}
    bag[2]=powder(10)
    copper=copper+2000
    fire("BAG_UPDATE_DELAYED")
    eq(A.db.personalBoxes[5].copper,0,"complete item-only window excludes unrelated money")
    eq(A.db.personalBoxes[5].items["2589"],nil,"complete window rejects unrelated item")
    eq(A.db.personalBoxes[5].items["5140"].qty,3,"complete item-only window remains accurate")
    setup(nil,false)
    bag[3]=nil
    bag[2]=powder(8)
    copper=copper+14
    fire("PLAYER_MONEY")
    fire("BAG_UPDATE_DELAYED")
    eq(A.db.personalBoxes[6].copper,14,"coin update before inventory without a GUID")
    eq(A.db.personalBoxes[6].items["5140"].qty,1,"bag slot fallback without GUID")
    setup("Item-30-worn",false)
    fire("UNIT_SPELLCAST_SENT","player","Worn Junkbox","broken",3365)
    fire("UNIT_SPELLCAST_FAILED_QUIET","player","broken",3365)
    bag[3]=nil bag[2]=powder(8)
    fire("BAG_UPDATE_DELAYED")
    eq(#A.db.personalBoxes,6,"ignored quiet failure")
    setup("Item-31-worn",false)
    slots={}
    fire("LOOT_READY",true)
    fire("LOOT_OPENED",true,true)
    fire("LOOT_CLOSED")
    bag[3]=nil
    copper=copper+65
    fire("BAG_UPDATE_DELAYED")
    eq(A.db.personalBoxes[7].copper,65,"confirmed empty window with delayed coin")
    eq(#A.db.jobs,0,"no customer sales")
    eq(#A.db.history.pockets,0,"no pickpocket attribution")
end
