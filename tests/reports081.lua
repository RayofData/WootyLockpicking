-- Report semantics and per-section deletion, with a deterministic local day.
return function(A,eq,objects)
    local function has(body,s) return body:find(s,1,true)~=nil end
    local now=time()
    local yesterday=now-86400
    A.init({})
    local db,h=A.db,A.db.history
    local function ad(name,t,text)
        h.competition[#h.competition+1]={name=name,at=t,channel="TRADE",message=text}
    end
    for i=1,7 do
        local name=string.char(64+i).." Rogue"
        for n=1,9-i do
            ad(name,yesterday+n,"Older offer "..name)
        end
    end
    ad("A Rogue",now-90,"Most frequent latest")
    ad("A Rogue-Forever",now-200,"Older alias")
    ad("G Rogue",now,"Newest distinct")
    ad("G Rogue",now,"Updated newest")
    local offers=A.marketOffers()
    eq(#offers.top,5,"top five limit")
    eq(offers.top[1].count,10,"all-time count with realm alias")
    eq(offers.top[1].ad.message,"Most frequent latest","newest timestamp, not insertion order")
    eq(offers.top[5].ad.name,"E Rogue","fifth rogue")
    eq(offers.recent,nil,"removed duplicate offers section")
    eq(#offers.latest,7,"one per distinct advertiser outside top five too")
    eq(offers.latest[1].ad.message,"Updated newest","latest per rogue has the newest message")
    eq(offers.latest[2].ad.message,"Most frequent latest","latest list omits repeated poster")
    local _,rows=A.exportTable("competition")
    eq(rows,#h.competition,"CSV retains reposts")
    local function item(id,name,n) return {id=id,name=name,qty=n} end
    local function items(first)
        local t={a=item(1,"Small stack",1)}
        if first then
            t.b=item(2,"Big stack",72)
            for i=3,31 do t[i]=item(i,("Test %02d"):format(i),1) end
        end
        return t
    end
    db.personalBoxes={
        {kind="Bag",name="Worn Junkbox",id=16883,opened=now,unlocked=yesterday,copper=110,items=items(true)},
        {kind="World",name="Waterlogged Footlocker",opened=yesterday,unlocked=yesterday,copper=3,items=items(false)},
        {kind="World",name="Waterlogged Footlocker",opened=now,unlocked=now,copper=5,items={}},
    }
    h.items[1]={name="Small stack",sell=2}
    h.pockets={{at=now,copper=7,items=items(true)},{at=yesterday,copper=11,items=items(false)}}
    local personal=A.personalReport()
    eq(has(personal,"Total   1 unlocked · 2 opened · 1s 15c looted"),true,"today, opening on a later day")
    eq(has(personal,"Total   3 unlocked · 3 opened · 1s 18c looted"),true,"all time including world")
    eq(has(personal,"World containers   1 unlocked · 1 opened · 5c looted"),true,"today world totals")
    eq(has(personal,"World containers   2 unlocked · 2 opened · 8c looted"),true,"all-time world totals")
    local pockets=A.pocketReport()
    eq(has(pockets,"Pockets looted   1     Items   102     Coins collected   7c"),true,"daily pockets")
    eq(has(pockets,"Pockets looted   2     Items   103     Coins collected   18c"),true,"all-time pockets")
    eq(has(personal,"72 x Big stack\n2 x Small stack\n1 x Test 03"),true,"container quantities, deterministic ties")
    eq(has(personal,"1 x Test 25"),true,"25th item")
    eq(has(personal,"1 x Test 26"),false,"26th item omitted")
    eq(has(personal,"1. Big stack"),false,"no rank numbers")
    eq(has(pockets,"72 x Big stack\n2 x Small stack\n1 x Test 03"),true,"stack counts in full")
    eq(has(pockets,"1 x Test 25"),true,"top 25 included")
    eq(has(pockets,"1 x Test 26"),false,"top 25 cutoff")
    eq(has(pockets,"1. Big stack"),false,"no rank prefix")
    eq(has(A.exportTable("personal_loot"),"Test 31"),true,"full personal CSV")
    eq(has(A.exportTable("pickpocketing"),"Test 31"),true,"full pocket CSV")
    A.setOpen(true)
    A.history.ad("TRADE","ad","My test advert")
    local key=A.identity.Key("Friend Rogue")
    A.record({key=key,name="Friend Rogue",picked=true,money=99,box=A.box("Iron Lockbox")},now)
    db.requests={{at=now,source="TRADE",id=999,interval=h.active,outcome="completed",job=db.jobs[1].id}}
    local sales=A.exportTable("sales")
    local hours=A.exportTable("shop")
    local function click(name)
        for _,o in ipairs(objects) do
            if o.kind=="Button" and o.txt==name and o.scripts.OnClick then
                o.scripts.OnClick(o) return
            end
        end
        error("Missing tab "..name)
    end
    A.Options.Toggle("stats")
    local clear
    for _,o in ipairs(objects) do
        if o.kind=="FontString" and o.txt=="Clear History" and o.parent.scripts.OnClick then clear=o.parent end
    end
    local function erase(label)
        click(label)
        clear.scripts.OnClick(clear)
        local dialog=WootyLockpickingClear
        eq(has(dialog.prompt.txt,label),true,"clear names "..label)
        dialog.clear.scripts.OnClick()
    end
    erase("Market")
    eq(#db.requests,0,"market clears requests")
    eq(#h.competition,0,"market clears ads from others")
    eq(#h.ads,1,"market retains own ads")
    eq(A.exportTable("sales"),sales,"market keeps sales exactly")
    eq(A.exportTable("shop"),hours,"market keeps shop hours including aggregate request count")
    eq(#h.pockets,2,"market retains pockets")
    eq(#db.personalBoxes,3,"market retains personal boxes")
    ad("New Rogue",now,"Fresh ad")
    erase("My Boxes")
    eq(#db.personalBoxes,0,"boxes cleared")
    eq(#h.pockets,2,"boxes keep pockets")
    eq(h.items[1].sell,2,"other tab retains item metadata")
    eq(#db.jobs,1,"personal history keeps sales")
    erase("Pickpocketing")
    eq(#h.pockets,0,"pockets cleared")
    eq(#h.competition,1,"pockets keep Market")
    eq(#db.jobs,1,"pockets keep sales")
    erase("Business")
    eq(#db.jobs,0,"business clears sales")
    eq(#h.ads,0,"business clears own adverts")
    eq(#h.competition,1,"business retains market")
    A.setOpen(false)
end
