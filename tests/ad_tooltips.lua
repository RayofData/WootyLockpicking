-- Exercise the real send callbacks and the bar's one-second ticker.
return function(A,eq,advance,objects,chat,tick)
    local oldTip,oldMenu,oldChannels=GameTooltip,MenuUtil,GetChannelList
    local tip={lines={},paints=0,shown=false}
    function tip:SetOwner(owner) self.owner=owner end
    function tip:GetOwner() return self.owner end
    function tip:ClearLines() self.lines={} end
    function tip:SetText(text) self.lines={text} self.paints=self.paints+1 end
    function tip:AddLine(text) self.lines[#self.lines+1]=text end
    function tip:AddDoubleLine(k,v) self:AddLine(k.." "..v) end
    function tip:Show() self.shown=true end
    function tip:Hide() self.shown=false end -- retain owner to catch accidental reshow
    function tip:IsShown() return self.shown end
    local function expect(text,why)
        eq(tip.shown and table.concat(tip.lines,"|") or nil,text,why)
    end
    local function expectAd(history,why)
        expect("Advertisement History:|"..history.."| |Right Click to Update AD",why)
    end
    local function step(n) advance(n) tick() end
    local function enter(b)
        if b:IsEnabled() or b.motionWhileDisabled then b.scripts.OnEnter(b) end
    end
    local function leave(b) b.scripts.OnLeave(b) end
    local ad=A.bar.ad
    local function openMessages()
        local sent,ads,last=#chat,#A.db.history.ads,A.history.opening and A.history.opening.last
        ad.scripts.OnClick(ad,"RightButton")
        local visible=false
        for _,o in ipairs(objects) do
            if o.txt=="Message placeholders" and o:IsVisible() then visible=true end
        end
        eq(visible,true,"AD right-click opens Messages")
        eq(#chat,sent,"navigation sends nothing")
        eq(#A.db.history.ads,ads,"navigation preserves saved history")
        eq(A.history.opening and A.history.opening.last,last,"navigation preserves live history")
    end
    local function menu()
        local entries={}
        MenuUtil={CreateContextMenu=function(_,build)
            build(nil,{CreateTitle=function() end,CreateButton=function(_,label,post)
                local b=CreateFrame("Button")
                function b:SetEnabled(fn) self.ready=fn end
                function b:SetOnEnter(fn) self.scripts.OnEnter=fn end
                function b:SetOnLeave(fn) self.scripts.OnLeave=fn end
                function b:GetTooltipFrame() return tip end
                function b:SetTooltip(fn)
                    self:SetOnEnter(function(self) tip:SetOwner(self) fn(tip) tip:Show() end)
                end
                b.post=post
                entries[label]=b
                return b
            end})
        end}
        ad.scripts.OnClick(ad,"LeftButton")
        return entries
    end
    A.setOpen(false)
    A.rows,A.order,A.session,A.trade={},{},{},nil
    A.init({})
    A.db.adChannels.SAY=true
    A.db.adChannels.SERVICES=true
    A.showBar(true)
    advance(31)
    GameTooltip=tip
    GetChannelList=function() return 2,"Trade - City",false,3,"General",false,4,"Services",true end
    eq(table.concat(ad.clicks or {},","),"LeftButtonUp,RightButtonUp","AD accepts both clicks")
    WootyLockpickingOptions:Hide()
    openMessages()
    eq(A.open,false,"navigation leaves shop closed")
    local preset
    for _,o in ipairs(objects) do
        if o.label and o.label.txt=="10s" and o:IsVisible() then preset=o break end
    end
    local idle=table.concat(assert(preset,"visible tip preset").fill,",")
    enter(preset)
    expect("1000 copper","preset still shows its tooltip while highlighted")
    eq(table.concat(preset.fill,",")~=idle,true,"tooltip preserves button hover")
    enter(ad)
    leave(preset)
    eq(table.concat(preset.fill,","),idle,"preset restores its resting state")
    expectAd("Posting an ad opens your shop.","leaving preset preserves new tooltip owner")
    leave(ad)
    WootyLockpickingOptions:Hide()
    local switch=A.bar.switch
    local closed=table.concat(switch.fill,",")
    enter(switch)
    eq(table.concat(switch.fill,","),closed,"hover preserves closed shop indicator")
    leave(switch)
    enter(ad)
    expectAd("Posting an ad opens your shop.","closed shop hint")
    leave(ad)
    A.setOpen(true)
    local opened=table.concat(switch.fill,",")
    enter(switch)
    eq(table.concat(switch.fill,","),opened,"hover preserves open shop indicator")
    leave(switch)
    eq(table.concat(switch.fill,","),opened,"leaving restores open shop")
    local sent=#chat
    local choices=menu()
    local trade,general=choices["2. Trade - City"],choices["3. General"]
    eq(#chat,sent,"AD left-click only opens menu")
    eq(trade.ready(),true,"navigation did not start cooldown")
    eq(choices["4. Services"],nil,"unavailable channel stays excluded")
    trade.post(nil,{buttonName="RightButton"})
    eq(#chat,sent,"native channel right-click sends nothing")
    eq(WootyLockpickingOptions:IsShown(),false,"native channel right-click ignores settings")
    enter(general)
    expect(nil,"unused enabled channel has no popup")
    local send=C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage=function() return false end
    general.post()
    C_ChatInfo.SendChatMessage=send
    eq(general.ready(),true,"failed send has no wait")
    enter(ad)
    expectAd("No ads posted since opening.","failed send leaves empty history")
    leave(ad)

    trade.post(nil,{buttonName="LeftButton"})
    trade.post()
    eq(#chat,sent+1,"cooldown guards repeated callbacks")
    enter(trade)
    for left=30,1,-1 do
        if left==15 then
            enter(ad)
            expectAd("Trade: 15 sec","main hint during cooldown")
            A.Options.Toggle("general")
            openMessages()
            WootyLockpickingOptions:Hide()
            enter(trade)
        end
        eq(trade.ready(),false,"disabled while cooling down")
        expect("Available in: "..left.." sec","only remaining wait")
        step(1)
    end
    eq(trade.ready(),true,"automatically enabled at expiry")
    expect("Last advertisement: 30 sec","switch in place at expiry")
    step(29)
    expect("Last advertisement: 59 sec","still hovering")
    step(1)
    expect("Last advertisement: 1 min 0 sec","enabled hover crosses minute")
    enter(general)
    expect(nil,"no stale Trade tip on unused General")
    general.post()
    enter(general)
    expect("Available in: 30 sec","second channel has its own wait")
    enter(trade)
    expect("Last advertisement: 1 min 0 sec","switch back to eligible channel")
    trade.post()
    enter(ad)
    expectAd("Trade: 0 sec|General: 0 sec","repeat moves to top, even within one second")
    step(1)
    A.setOpen(false)
    A.setOpen(true)
    step(1)
    expectAd("No ads posted since opening.","opening clears live history")
    leave(ad)
    enter(trade)
    expect("Available in: 28 sec","reopening preserves actual wait")
    step(30)
    expect(nil,"late tick after expiry has no previous-opening age")
    enter(trade)
    expect(nil,"previous opening never shown on reentry")

    trade.post()
    enter(ad)
    local elapsed=0
    for _,case in ipairs({
        {0,"0 sec"},{15,"15 sec"},{59,"59 sec"},{60,"1 min 0 sec"},{61,"1 min 1 sec"},
        {125,"2 min 5 sec"},{300,"5 min 0 sec"},{359,"5 min 59 sec"},{360,"6 min"},
        {419,"6 min"},{420,"7 min"},{3600,"60 min"},{7319,"121 min"},
    }) do
        step(case[1]-elapsed)
        elapsed=case[1]
        expectAd("Trade: "..case[2],"live AD history at "..elapsed)
    end
    local last=A.history.opening.last
    local sentAt=last.at
    last.at=time()+10
    step(1)
    expectAd("Trade: 0 sec","clock skew clamps negative age")
    for _,invalid in ipairs({false,"bad",0/0,math.huge,-1}) do
        last.at=invalid or nil
        step(1)
        expectAd("No ads posted since opening.","ignore missing or invalid timestamp")
    end
    tip:Hide()
    local paints=tip.paints
    step(1)
    eq(tip.paints,paints,"hidden history stays stopped with same owner")
    enter(trade)
    expect(nil,"invalid timestamp cannot become a channel age")
    last.at=sentAt
    trade.post()
    enter(trade)
    expect("Available in: 30 sec","new wait")
    tip:SetOwner(UIParent)
    tip:SetText("Other tooltip")
    step(1)
    expect("Other tooltip","ticker respects change of owner")
    enter(trade)
    trade:Hide()
    step(1)
    expect(nil,"native row hidden stops hover")

    MenuUtil=nil
    local function button(label)
        for _,o in ipairs(objects) do
            if o.kind=="Button" and o.txt==label and o:IsVisible() then return o end
        end
        error("missing channel button "..label)
    end
    A.adMenu()
    local row=button("2. Trade - City")
    eq(row:IsEnabled(),false,"fallback row disabled")
    enter(row)
    expect("Available in: 28 sec","fallback hover countdown")
    step(28)
    eq(row:IsEnabled(),true,"fallback row re-enabled")
    expect("Last advertisement: 30 sec","fallback hover at expiry")
    sent=#chat
    row.scripts.OnClick(row,"RightButton")
    eq(#chat,sent,"fallback channel right-click sends nothing")
    eq(WootyLockpickingOptions:IsShown(),false,"fallback channel right-click ignores settings")
    openMessages()
    eq(row:IsVisible(),false,"fallback menu closes before editing")
    WootyLockpickingOptions:Hide()
    paints=tip.paints
    step(1)
    eq(tip.paints,paints,"closing fallback stops refresh")
    expect(nil,"closing fallback clears tooltip")

    -- Force a new row on a client without disabled-button motion scripts.
    trade.post()
    GetChannelList=function() return 2,"Services",false,3,"General",false,5,"TRADE - City",false end
    local create=A.UI.button
    A.UI.button=function(...)
        local b=create(...)
        b.SetMotionScriptsWhileDisabled=false
        return b
    end
    A.adMenu()
    A.UI.button=create
    enter(button("2. Services"))
    expect(nil,"reused number does not inherit history")
    row=button("5. TRADE - City")
    eq(row:IsEnabled(),false,"renumbered Trade still disabled")
    local hover
    for _,o in ipairs(objects) do
        if o.parent==row and o.scripts.OnEnter and o:IsVisible() then hover=o end
    end
    eq(hover~=nil,true,"disabled row has a hover target on older clients")
    enter(hover)
    expect("Available in: 30 sec","legacy disabled hover")
    step(31)
    eq(hover:IsVisible(),false,"enabled row can receive clicks")
    expect("Last advertisement: 31 sec","late tick restores age without moving")
    leave(row)
    expect(nil,"leaving the re-enabled row clears its tip")
    row.scripts.OnClick(row,"LeftButton")
    enter(ad)
    expectAd("TRADE: 0 sec","renamed destination updates the existing entry")
    leave(ad)
    A.setOpen(false)
    GameTooltip,MenuUtil,GetChannelList=oldTip,oldMenu,oldChannels
end
