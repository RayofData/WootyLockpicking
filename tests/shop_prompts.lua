-- Start with a city entry. Advance the frame clock without real waits.
return function(A,eq,fire,advance,objects,chat,resizeText)
    local db,bar=A.db,A.bar
    local zone,afk,combat="Stormwind City",false,false
    GetRealZoneText=function() return zone end
    UnitIsAFK=function() return afk end
    InCombatLockdown=function() return combat end
    local function go(to) zone=to fire("ZONE_CHANGED_NEW_AREA") end
    local function flags(value) afk=value fire("PLAYER_FLAGS_CHANGED","player") end
    local function click(b) b.scripts.OnClick(b,"LeftButton") end
    -- Mirror the client's UISpecialFrames dispatch. Mock Hide doesn't fire scripts.
    local function escape(p)
        local count=0
        for _,name in ipairs(UISpecialFrames) do
            local frame=_G[name]
            if frame.parent==p then
                count=count+1
                if frame:IsShown() then frame:Hide() frame.scripts.OnHide(frame) end
            end
        end
        eq(count,1,"single Escape registration")
    end
    local function step(p,seconds)
        advance(seconds)
        if p.scripts.OnUpdate then p.scripts.OnUpdate(p,seconds) end
    end
    local function control(text)
        local found
        for _,o in ipairs(objects) do
            if o.txt==text and o:IsVisible() then
                assert(not found,"duplicate "..text)
                found=o.parent
            end
        end
        return assert(found,text)
    end
    go("Elwynn Forest")
    go("Stormwind City")
    local setting=control("Show job bar and opening prompt in cities")
    local protection=control("Close the shop if I look AFK")
    for _,width in ipairs({9,6}) do
        resizeText(width)
        eq(protection.point[5]-protection.h>setting.point[5],true,"city setting below AFK hint")
        eq(setting.point[5]-setting.h>control("Shop bar").point[5],true,"city hint fits before next section")
        local timer=A.openShopPrompt.countdown
        eq(timer:GetStringWidth()<=timer:GetWidth(),true,"countdown fits the prompt")
    end
    local opening=A.openShopPrompt
    eq(opening.title.txt,"You are in Stormwind City.","arrival city")
    eq(opening.countdown.txt,"Automatically staying closed in 15 seconds.","opening countdown")
    step(opening,7)
    fire("PLAYER_ENTERING_WORLD",true,false)
    go("Stormwind")
    flags(false)
    step(opening,7)
    eq(opening.countdown.txt,"Automatically staying closed in 1 second.","no restart on alias, flags or world entry")
    step(opening,1)
    eq(opening:IsShown() or A.open,false,"opening timeout")
    go("Stormwind City")
    eq(opening:IsShown(),false,"timeout consumed")
    for _,dismiss in ipairs({function(p) click(p.stay) end,escape}) do
        go("Elwynn Forest") go("Stormwind")
        eq(opening:IsShown(),true,"fresh arrival")
        dismiss(opening)
        fire("PLAYER_ENTERING_WORLD")
        eq(opening:IsShown() or A.open,false,"dismissal consumed")
    end
    go("Ironforge")
    eq(opening.title.txt,"You are in Ironforge.","direct closed transfer")
    click(setting)
    eq(opening:IsShown(),false,"disable cancels city offer")
    eq(db.showPopup and db.afkProtection and bar:IsShown(),true,"other preferences and visible bar untouched")
    A.showBar(false)
    go("Stormwind")
    eq(opening:IsShown() or bar:IsShown(),false,"disabled entry stays hidden")
    eq(db.barHidden,true,"saved hidden preference")
    click(setting)
    fire("PLAYER_ENTERING_WORLD")
    eq(opening:IsShown() or bar:IsShown(),false,"enable does not count as arrival")
    go("Ironforge")
    A.showBar(false)
    click(opening.open)
    eq(A.open and bar:IsShown(),true,"open choice reveals")
    eq(#chat,0,"opening does not advertise")
    A.setOpen(false)
    go("Ironforge")
    eq(opening:IsShown(),false,"manual closure consumes offer")
    go("Stormwind")
    click(opening.stay)
    go("Ironforge")
    SlashCmdList.WOOTYLOCKPICKING("open")
    eq(opening:IsShown(),false,"manual opening cancels offer")
    click(setting)
    A.showBar(false)
    UNKNOWN,UNKNOWNOBJECT="Unknown","Unknown Object"
    for _,name in ipairs({"",UNKNOWN,UNKNOWNOBJECT,"   "}) do go(name) end
    go(nil)
    eq(A.closeShopPrompt and A.closeShopPrompt:IsShown() or false,false,"loading is not a departure")
    go("Stormwind")
    local closing=A.closeShopPrompt
    eq(closing.title.txt,"You left Ironforge.","direct transfer while hidden")
    eq(closing.countdown.txt,"Automatically closing in 15 seconds.","closing deadline")
    click(setting) click(setting)
    eq(closing:IsShown(),true,"setting never cancels close")
    go("Ironforge")
    eq(closing:IsShown() or not A.open,false,"return cancels without closing")
    go("Dun Morogh")
    step(closing,8)
    go("Elwynn Forest") go("Stormwind")
    fire("PLAYER_ENTERING_WORLD")
    step(closing,6)
    eq(closing.countdown.txt,"Automatically closing in 1 second.","retain original decision across travel")
    eq(A.open,true,"still open before deadline")
    local calls,setOpen=0,A.setOpen
    A.setOpen=function(on) calls=calls+1 setOpen(on) end
    local stale=closing.scripts.OnUpdate
    step(closing,1)
    stale(closing,1)
    eq(calls,1,"timeout exactly once")
    eq(A.open or closing:IsShown(),false,"timeout closes and hides")
    A.setOpen=setOpen
    flags(true) flags(false)
    eq(opening:IsShown() or bar:IsShown(),false,"countdown closure is not AFK protection")
    local function depart()
        go("Stormwind")
        A.setOpen(true)
        go("Elwynn Forest")
        eq(closing:IsShown(),true,"leaving with open shop")
    end
    for _,dismiss in ipairs({function(p) click(p.close) end,escape}) do
        depart()
        dismiss(closing)
        eq(A.open or closing:IsShown(),false,"close choice or Escape")
    end
    depart()
    click(closing.stay)
    go("Westfall")
    step(closing,16)
    eq(A.open and not closing:IsShown(),true,"keep operating outside")
    depart()
    closing:Hide()
    closing.scripts.OnHide(closing)
    eq(A.open and not closing.scripts.OnUpdate,true,"a programmatic hide never acts like Escape")
    depart()
    A.setOpen(false) A.setOpen(true)
    advance(16)
    stale(closing,16)
    eq(A.open,true,"old deadline cannot close a reopened shop")
    go("Stormwind")
    go("Ironforge")
    go("Undercity")
    eq(closing.title.txt,"You left Ironforge.","new departure supersedes old city")
    click(closing.close)
    click(setting)
    go("Undercity")
    eq(opening:IsShown(),false,"no immediate reopening after closing decision")

    go("Stormwind")
    flags(true)
    eq(opening:IsShown(),false,"AFK cancels opening")
    click(setting)
    A.showBar(false)
    afk=false
    fire("PLAYER_FLAGS_CHANGED","party1")
    eq(opening:IsShown(),false,"unrelated flags ignored")
    A.tick()
    eq(opening:IsShown() or bar:IsShown(),false,"disabled city offers preserve a hidden bar")
    A.showBar(true)
    flags(true) flags(false)
    eq(bar:IsShown() and not opening:IsShown(),true,"disabled city offers preserve a visible bar")
    click(setting)
    A.showBar(false)
    flags(true) flags(false)
    eq(opening:IsShown() and bar:IsShown(),true,"already closed with city offers enabled")
    for _,enabled in ipairs({true,false}) do
        if db.showShopInCities~=enabled then click(setting) end
        A.setOpen(true)
        A.showBar(false)
        flags(true) flags(true) A.tick()
        eq(A.open,false,"protection closes the shop")
        afk=false
        A.tick()
        eq(opening:IsShown() and bar:IsShown() and not A.open,true,"offer after protection, cities "..tostring(enabled))
    end
    click(setting) click(setting)
    eq(opening:IsShown(),true,"setting preserves AFK offer")
    escape(opening)
    flags(false) A.tick()
    eq(opening:IsShown(),false,"return consumed once")
    A.showBar(false)
    flags(true) flags(false)
    eq(opening:IsShown() or bar:IsShown(),false,"next AFK period cannot reuse a closure")
    A.setOpen(true) A.setOpen(false)
    flags(true) flags(false)
    eq(opening:IsShown() or bar:IsShown(),false,"manual closure is not AFK protection")
    A.setOpen(true) flags(true)
    afk=false
    A.setOpen(true) A.setOpen(false)
    flags(false)
    eq(opening:IsShown(),false,"manual reopening consumes the closure before a late flag event")
    depart()
    db.afkProtection=false
    flags(true)
    step(closing,16)
    eq(A.open and not closing:IsShown(),true,"unprotected AFK cancels countdown only")
    go("Stormwind")
    flags(false)
    eq(opening:IsShown(),false,"open shop needs no prompt")
    go("Elwynn Forest")
    db.afkProtection=true
    A.showBar(false)
    flags(true)
    eq(A.open or closing:IsShown(),false,"AFK closes and cancels timer")
    flags(false)
    eq(opening:IsShown() or bar:IsShown(),false,"outside return")
    flags(true) go("Stormwind")
    eq(opening:IsShown(),false,"no offer while AFK")
    flags(false)
    eq(opening:IsShown() or bar:IsShown(),false,"outside return consumed the closure")
    A.setOpen(true)
    flags(true)
    db.afkProtection=false
    go(nil)
    flags(false)
    go("Stormwind City")
    eq(opening:IsShown(),true,"actual closure survives a loading screen and protection toggle")
    go("Elwynn Forest")
    eq(opening:IsShown(),false,"departure cancels return offer")

    click(setting)
    for _,source in ipairs({"city","customer","return","manual"}) do
        A.showBar(false)
        combat=true
        go("Stormwind")
        if source=="customer" then
            A.setOpen(true)
            db.channels.WHISPER,db.inviteKeywords,db.sound=true,"inv",false
            fire("CHAT_MSG_WHISPER","inv","Sample Buyer")
            eq(WootyLockpickingRequest.row.name,"Sample Buyer","customer popup independent of city offers")
        end
        if source=="return" then flags(true) flags(false) end
        if source=="manual" then click(opening.open) end
        click(setting)
        if source=="city" then click(setting) end
        combat=false
        fire("PLAYER_REGEN_ENABLED")
        eq(bar:IsShown(),source~="city","deferred reveal for "..source)
        A.setOpen(false)
        go("Elwynn Forest")
        if not db.showShopInCities then click(setting) end
    end
    click(setting)
    A.init(WootyLockpickingProfile)
    eq(A.db.showShopInCities,false,"explicit checkbox choice survives profile initialization")
end
