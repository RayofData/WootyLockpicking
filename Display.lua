local _,A=...
local U=A.UI
local bar,menu,bagButton,bagTip,collapsed,adButton
local rows,adItems={},{}
local offset=0
local toast,generation,preview
function U.panel(name,w,h,strata,headerHeight)
    local f=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    f:SetSize(w,h)
    f:SetClampedToScreen(true)
    f:SetFrameStrata(strata or "MEDIUM")
    f:EnableMouse(true)
    U.Skin(f,U.COLOR.bg)
    if headerHeight then
        U.Header(f,headerHeight)
    else
        local edge=f:CreateTexture(nil,"ARTWORK")
        edge:SetPoint("TOPLEFT",0,0) edge:SetPoint("TOPRIGHT",0,0) edge:SetHeight(1)
        edge:SetColorTexture(unpack(U.COLOR.rule))
    end
    return f
end
function U.line(parent,x,y,w,font)
    local label=U.Label(parent,font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT",x,y)
    label:SetWidth(w)
    return label
end
function U.button(parent,title,x,y,w,fn,primary)
    local b=U.CustomerButton(parent,title,primary)
    b:SetPoint("TOPLEFT",x,y) b:SetSize(w,24)
    b:SetScript("OnClick",fn)
    return b
end
function U.secure(parent,name,title,x,y,w)
    local b=CreateFrame("Button",name,parent,"SecureActionButtonTemplate,BackdropTemplate")
    b:SetPoint("TOPLEFT",x,y) b:SetSize(w,24)
    b:RegisterForClicks("AnyUp","AnyDown")
    b.caption=U.Label(b,"GameFontHighlightSmall","CENTER")
    b.caption:SetAllPoints() b.caption:SetText(title)
    U.StyleButton(b,b.caption)
    return b
end
function U.drag(f,key)
    f:SetMovable(true) f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function()
        if InCombatLockdown() or (key=="pos" and A.db.lockBar) then return end
        f.moving=true
        f:StartMoving()
    end)
    local function stop()
        if not f.moving then return end
        f.moving=nil
        f:StopMovingOrSizing()
        if key then
            local p,_,rel,x,y=f:GetPoint(1)
            A.db[key]={p,rel,x,y}
        end
    end
    f:SetScript("OnDragStop",stop)
    f:HookScript("OnHide",stop)
end
-- Joined-channel numbers can change whenever a player changes zones.
-- A stable label prevents accidental resends when the same channel moves.
local posted={}
local function remaining(item)
    local at=posted[item.destination]
    return at and math.max(0,30-(time()-at)) or 0
end
local function destinations()
    local enabled=A.db.adChannels
    local items,seen={},{}
    local function add(label,kind)
        items[#items+1]={label=label,kind=kind,destination=kind}
    end
    if enabled.SAY then add("Say","SAY") end
    if enabled.YELL then add("Yell","YELL") end
    local grouped=IsInGroup()
    if grouped then
        if IsInRaid() then add("Raid","RAID") else add("Party","PARTY") end
    end
    if enabled.GUILD and IsInGuild and IsInGuild() then add("Guild","GUILD") end
    for _,entry in ipairs(A.joinedChannels()) do
        local key=entry.name:lower()
        if enabled[entry.key] and not seen[key] then
            seen[key]=true
            items[#items+1]={label=entry.id..". "..entry.name,kind="CHANNEL",
                id=entry.id,name=entry.name,
                destination="CHANNEL:"..(entry.key=="TRADE" and "trade" or key)}
        end
    end
    return items,#items==(grouped and 1 or 0)
end
-- A menu can outlive a preference, membership or slot assignment.
local function currentDestination(item)
    for _,now in ipairs(destinations()) do
        if now.kind==item.kind and now.id==item.id and now.name==item.name then return true end
    end
end
local function openForAdvert()
    if A.open then A.dismissShopPrompt() else A.setOpen(true) end
    A.revealShop(false)
end
-- A delayed flag event has no hardware click. Numbered channels and outdoor
-- Say/Yell need one, and some Forever clients also restrict delayed Guild chat.
local function canSendAfterClick(kind)
    if kind=="PARTY" or kind=="RAID" then return true end
    if (kind=="SAY" or kind=="YELL") and IsInInstance then
        local ok,inside=pcall(IsInInstance)
        return ok and not A.IsSecret(inside) and inside==true
    end
    return false
end
local function chooseChannelAgain()
    if not InCombatLockdown() and adButton:IsVisible() and not menu:IsShown() then
        pcall(A.adMenu)
    end
    A.print("AFK cleared. Select a channel to advertise.")
end
local function post(item)
    local kind=item.kind
    if remaining(item)>0 then return end
    if not currentDestination(item) then A.print("Channels changed. Open AD again.") return end
    local template=(kind=="SAY" or kind=="YELL") and "yell" or "ad"
    if A.demo then return end
    if not A.db.enabled[template] then A.print("This advert is switched off in Messages.") return end
    local line=A.expand(template)
    if not A.validMessage(line) then return end
    A.prepareAdvert(function(confirmation)
        if A.demo then return end
        if confirmation then
            openForAdvert()
            if not A.open then return end
            if remaining(item)>0 or not currentDestination(item) or not A.db.enabled[template]
                or A.expand(template)~=line or (confirmation=="delayed" and not canSendAfterClick(kind)) then
                chooseChannelAgain()
                return
            end
        end
        if A.send(line,kind,item.id,confirmation~=nil) then
            posted[item.destination]=time()
            if not confirmation then openForAdvert() end
            A.history.ad(item.name or kind,template,line,item.destination,item.label)
        elseif confirmation then
            chooseChannelAgain()
        end
    end)
end
-- The wait survives closing the shop, but the displayed age never does.
local function channelTip(tip,item)
    local left=remaining(item)
    if left>0 then
        tip:SetText("Available in: "..left.." sec",unpack(U.COLOR.accent))
        return
    end
    local opening=A.open and A.history.opening
    local entry=opening and opening.channels[item.destination]
    local age=entry and A.adAge(entry.ad)
    if not age then return false end
    tip:SetText("Last advertisement: "..age,unpack(U.COLOR.accent))
end
-- Use a row-scoped region that the menu releases with this entry. Leave
-- Blizzard's pooled highlight, text and disabled states alone.
local function styleChannel(row)
    if not row.AttachTexture then return end
    local fill=row:AttachTexture()
    fill:SetDrawLayer("BACKGROUND")
    fill:SetPoint("TOPLEFT",1,-1)
    fill:SetPoint("BOTTOMRIGHT",-1,1)
    fill:SetColorTexture(unpack(U.COLOR.button))
end
local function bindChannelTip(option,item)
    local function paint(tip) return channelTip(tip,item) end
    -- SetTooltip can unconditionally show an empty frame after its callback.
    if option.SetOnEnter then
        option:SetOnEnter(function(owner)
            local tip=option.GetTooltipFrame and option:GetTooltipFrame() or GameTooltip
            tip:SetOwner(owner,"ANCHOR_RIGHT")
            A.showLiveTooltip(tip,paint)
        end)
    elseif option.SetTooltip then
        option:SetTooltip(function(tip) A.showLiveTooltip(tip,paint) end)
    end
end
local function bindFallbackTip(b)
    local enter,leave=A.bindLiveTooltip(b,function(tip) return channelTip(tip,b.item) end,"ANCHOR_RIGHT")
    if b.SetMotionScriptsWhileDisabled then
        b:SetMotionScriptsWhileDisabled(true)
        return
    end
    -- Older buttons cannot receive mouse motion while disabled. Keep the
    -- button as tooltip owner when the hover frame disappears at expiry.
    local hover=CreateFrame("Frame",nil,b)
    hover:SetAllPoints(b)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter",function() enter(b) end)
    hover:SetScript("OnLeave",function()
        if not b:IsEnabled() then leave(b) end
    end)
    b.cooldownHover=hover
end
local function refreshAdItems()
    for _,b in ipairs(adItems) do
        if b:IsShown() then
            local left=remaining(b.item)
            b:SetEnabled(left==0)
            if b.cooldownHover then b.cooldownHover:SetShown(left>0) end
        end
    end
end
local emptyText="No advertisement channels selected"
local emptyLabel
function A.adMenu()
    if not bar or A.demo then return end
    local items,empty=destinations()
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(adButton,function(_,root)
            root:CreateTitle("Send Advert To")
            if empty then root:CreateTitle(emptyText) end
            for _,item in ipairs(items) do
                local option=root:CreateButton(item.label,function(_,input)
                    if input and input.buttonName=="RightButton" then return end
                    post(item)
                end)
                if option and option.AddInitializer then option:AddInitializer(styleChannel) end
                if option and option.SetEnabled then
                    -- Blizzard_Menu polls a function predicate while open.
                    option:SetEnabled(function() return remaining(item)==0 end)
                    bindChannelTip(option,item)
                end
            end
        end)
        return
    end
    if menu:IsShown() then menu:Hide() return end
    for _,b in ipairs(adItems) do b:Hide() end
    if not emptyLabel then
        emptyLabel=U.Label(menu,"GameFontHighlightSmall")
        emptyLabel:SetPoint("TOPLEFT",8,-9)
        emptyLabel:SetText(emptyText)
    end
    emptyLabel:SetShown(empty)
    local offset=empty and 25 or 0
    local width=empty and math.max(194,emptyLabel:GetStringWidth()+16) or 194
    for _,item in ipairs(items) do
        width=math.max(width,U.Measure(U.CustomerFont("GameFontHighlight"),item.label)+24)
    end
    menu:SetWidth(width)
    for i,item in ipairs(items) do
        local b=adItems[i]
        if not b then
            b=U.button(menu,"",4,-4,186,function(self,which)
                if which=="RightButton" then return end
                menu:Hide()
                post(self.item)
            end)
            bindFallbackTip(b)
            adItems[i]=b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",4,-4-offset-(i-1)*25)
        b:SetWidth(width-8)
        b.item=item b:SetText(item.label) b:Show()
    end
    menu:SetHeight(8+offset+#items*25) menu:Show()
    refreshAdItems()
end
local function bagLock(bag,slot)
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local data=C_TooltipInfo.GetBagItem(bag,slot)
        if not A.IsSecret(data) and data and not A.IsSecret(data.lines) and data.lines then
            local read=false
            for i=2,#data.lines do
                local line=data.lines[i]
                local text=line and not A.IsSecret(line) and A.text(line.leftText)
                if text then
                    read=true
                    text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
                    if text==(LOCKED or "Locked") or text:match("^Locked[%s%(]") then return true end
                end
            end
            if read then return false end
        end
    end
    bagTip:SetOwner(UIParent,"ANCHOR_NONE")
    bagTip:ClearLines()
    bagTip:SetBagItem(bag,slot)
    local read,locked=false,false
    for i=2,bagTip:NumLines() do
        local font=_G["WootyLockpickingBagTipTextLeft"..i]
        local text=font and A.text(font:GetText())
        if text then
            read=true
            text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            if text==(LOCKED or "Locked") or text:match("^Locked[%s%(]") then locked=true break end
        end
    end
    bagTip:Hide()
    if locked or read then return locked end
end
function A.bags()
    if not bagButton or InCombatLockdown() then return end
    local slots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    if not slots then return end
    local pick,open
    local inventory={}
    local rank=A.skill()
    for bag=0,NUM_BAG_SLOTS or 4 do
        for slot=1,slots(bag) do
            local ref=A.bagContainer(bag,slot)
            if ref then
                ref.locked=bagLock(bag,slot)
                inventory[#inventory+1]=ref

            end
        end
    end
    A.mail.inventory(inventory)
    A.scanPersonalBags(inventory)
    local mail=A.mail.hasWork()
    local locked,opened=0,0
    for _,ref in ipairs(inventory) do
        local eligible=mail and A.mail.canPick(ref) or (not mail and not A.mail.protect(ref))
        if eligible and ref.locked and (not ref.need or not rank or ref.need<=rank) then
            locked=locked+1
            pick=pick or ref
        elseif not mail and eligible and ref.locked==false then
            opened=opened+1
            open=open or ref
        end
    end
    local box=pick or open
    if A.demo then box=nil end
    bagButton.nextBox=box
    bagButton.mailPick=mail and box~=nil
    bagButton.reviewMail=not A.demo and mail and not box
    bagButton:SetEnabled(box~=nil or bagButton.reviewMail)
    local macro
    if box then
        macro=(pick and ("/cast "..A.pickLockName().."\n") or "").."/use "..box.bag.." "..box.slot
    end
    bagButton:SetAttribute("type1",box and "macro" or nil)
    bagButton:SetAttribute("macrotext1",macro)
    local title=pick and ((mail and "Mail unlock" or "Unlock").." ("..locked..")")
        or open and ("Open ("..opened..")") or mail and A.mail.actionText() or "My boxes"
    bagButton.caption:SetText(title)
    if mail then
        bagButton.tip=pick and ("Unlock customer mail only. Next box is "..pick.name..".")
            or "Review mail orders. Return all customer boxes before using your own."
    else bagButton.tip=box and box.name or "No eligible box in your bags." end
end

local UNKNOWN_ICON="Interface\\Icons\\INV_Misc_QuestionMark"
local function ageText(seconds)
    seconds=math.max(0,seconds)
    return seconds<60 and seconds.."s" or math.floor(seconds/60).."m"
end
local function isTarget(d)
    if not d or d.demo or not d.key or not UnitIsPlayer("target") then return false end
    return d.key==A.identity.Key(A.identity.UnitAddress("target"))
end
local function rowWidget()
    local r=CreateFrame("Frame",nil,bar,"BackdropTemplate")
    U.Skin(r,U.COLOR.panel)
    r:SetWidth(468)
    r.icon=r:CreateTexture(nil,"ARTWORK")
    r.icon:SetPoint("TOPLEFT",8,-10) r.icon:SetSize(32,32) r.icon:SetTexCoord(.07,.93,.07,.93)
    r.playerInfo=U.playerButton(r,46,-4,function() return r.data end)
    r.who=U.line(r,70,-7,329,"GameFontHighlight")
    r.age=U.Label(r,"GameFontHighlightSmall","RIGHT")
    r.age:SetPoint("TOPRIGHT",-9,-8)
    r.age:SetWidth(55)
    r.age:SetTextColor(unpack(U.COLOR.dim))
    r.info=U.line(r,47,-25,411)
    r.original=U.line(r,47,-44,410)
    r.original:SetTextColor(unpack(U.COLOR.dim))
    r.reply=U.line(r,47,-60,410)
    for _,f in ipairs({r.original,r.reply}) do
        f:SetWordWrap(true) f:SetNonSpaceWrap(true) f:SetJustifyV("TOP")
    end
    r.messages=CreateFrame("Frame",nil,r)
    r.messages:EnableMouse(true)
    r.messages:SetPoint("TOPLEFT",47,-44)
    r.messages:SetPoint("TOPRIGHT",-11,-44)
    U.Tooltip(r.messages,function(tip)
        local history=r.data and r.data.whispers
        if not history then return end
        tip:SetText("Recent whispers",unpack(U.COLOR.accent))
        for i,line in ipairs(history) do
            local latest=i==#history
            local c=latest and U.COLOR.ivory or U.COLOR.dim
            tip:AddLine((latest and U.AccentText("Latest").."  " or "")..line,c[1],c[2],c[3],true)
        end
    end,"ANCHOR_RIGHT")
    r.ask=U.button(r,"Ask boxes",0,0,85,function() if r.data and not r.data.demo then A.message("ask",r.data) end end)
    r.offer=U.button(r,"Whisper",0,0,94,function()
        local d=r.data
        if not d or d.demo then return end
        local rank=A.skill()
        local high=d.box and d.box.need and rank and d.box.need>rank
        if d.whispered then
            local tell=(ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
            if tell then tell(d.name) else A.print("Whisper "..d.name.." using /w.") end
        elseif A.message(high and "high" or "offer",d) then
            d.whispered=true
            r.offer:SetText("Whispered")
        end
    end,true)
    r.inv=U.button(r,"Invite",0,0,75,function() if r.data and not r.data.demo then A.invite(r.data,true) end end)
    r.target=U.secure(r,nil,"Target",0,0,99)
    -- Do not start a trade on the target click itself. Recheck identity
    -- on a separate release, even if the bar has not repainted yet.
    r.target:SetScript("PreClick",function(self,_,down)
        if down or InCombatLockdown() then return end
        if r.trading and not isTarget(r.data) then self:SetAttribute("type1",nil) end
    end)
    -- A backdrop edge one UI unit wide can round to zero pixels when
    -- the short button row lands on a fractional screen position.
    local edge=r.target:CreateTexture(nil,"OVERLAY")
    edge:SetColorTexture(unpack(U.COLOR.edge))
    edge:SetPoint("TOPRIGHT",r.target,"TOPRIGHT",0,0)
    edge:SetPoint("BOTTOMRIGHT",r.target,"BOTTOMRIGHT",0,0)
    r.targetEdge=edge
    r.remove=U.button(r,"×",0,0,25,function(_,which)
        if not r.data then return end
        if r.data.demo then A.toggleDemo() return end
        if which=="RightButton" and IsShiftKeyDown() then A.markCompetition(r.data)
        elseif which=="RightButton" then A.dismiss(r.data.key,false,"false_positive")
        else A.dismiss(r.data.key,IsShiftKeyDown()) end
    end)
    r.remove:RegisterForClicks("LeftButtonUp","RightButtonUp")
    r.remove:ClearAllPoints()
    r.remove:SetPoint("BOTTOMRIGHT",r,"BOTTOMRIGHT",-7,5)
    U.Tooltip(r.remove,function(tip)
        if r.data and r.data.demo then tip:AddLine("Clear all sample customers.") return end
        tip:AddLine("Left-click to hide. The next whisper restores this request.")
        tip:AddLine("Right-click to remove this false positive from statistics.")
        tip:AddLine("Shift-right-click to mute public ads in chat and alerts. Offers stay in Competition and whispers still work.")
        tip:AddLine("Shift-left-click to block this customer.")
    end)
    return r
end
local function rowTime(r,now)
    local d=r.data
    if not d then return end
    r.age:SetText(ageText(now-d.request.at))
    local status=r.partyLabel or (d.demo and d.lastInvite and "Invited") or (d.waiting and "Waiting") or (A.invitePending(d,now) and "Invited")
    r.inv:SetText(status or "Invite")
    r.inv:SetEnabled(not d.demo and not status)
    r:SetBackdropColor(unpack(d.replied and now-d.replied<30 and U.COLOR.replied or U.COLOR.panel))
end
local function paintRow(r,d,top,rank,roster)
    r.data=d
    r:ClearAllPoints() r:SetPoint("TOPLEFT",bar,"TOPLEFT",6,-top)
    r.who:SetText(("%s    |cffeed49eLv %s|r    %s"):format(d.name,d.level or "?",d.zone or "Location unknown"))
    local b=d.box
    local iconFn=(C_Item and C_Item.GetItemIconByID) or GetItemIcon
    local texture=b and b.id and iconFn and iconFn(b.id)
    r.icon:SetTexture(texture or UNKNOWN_ICON)
    local state=A.trade and d.key==A.trade.key and "In trade" or d.status or d.source
    if d.adReply then state="Ad reply  ·  "..state end
    local boxText=b and (A.colorNeed(b.need,rank)..b.name.."  ·  "..(b.need or "?").." skill|r") or A.estimateLabel(d.quantity)
    if b and d.quantity then boxText="~"..d.quantity.." × "..boxText end
    if d.listedBoxes and #d.listedBoxes>1 then boxText=boxText.."  +"..(#d.listedBoxes-1) end
    r.info:SetText(boxText.."    |cffdcc69c"..state.."|r")
    r.original:SetHeight(0)
    r.original:SetText(d.original or "")
    local h=math.max(14,r.original:GetStringHeight())
    local _,line=U.Measure("GameFontHighlightSmall","Ag")
    if d.whispers then h=math.min(h,3*line) end
    r.original:SetHeight(h)
    r.reply:SetShown(d.reply~=nil)
    if d.reply then
        r.reply:ClearAllPoints() r.reply:SetPoint("TOPLEFT",47,-48-h)
        r.reply:SetHeight(0)
        r.reply:SetText(U.AccentText("Reply").."  "..d.reply)
        local rh=math.min(3*line,math.max(14,r.reply:GetStringHeight()))
        r.reply:SetHeight(rh)
        h=h+rh+4
    else r.reply:SetText("") end
    r.messages:SetHeight(h)
    r.messages:SetShown(d.whispers~=nil)
    r:SetHeight(80+h)
    r.ask:SetShown(b==nil)
    r.ask:SetEnabled(not d.demo and A.db.enabled.ask)
    r.offer:SetText(d.whispered and "Whispered" or "Whisper")
    r.offer:SetEnabled(not d.demo)
    r.target:SetEnabled(not d.demo)
    local x=47
    for _,button in ipairs({r.ask,r.offer,r.inv,r.target}) do
        if button~=r.ask or not b then
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT",r,"BOTTOMLEFT",x,5)
            x=x+button:GetWidth()+4
        end
    end
    local scale=r.target.GetEffectiveScale and r.target:GetEffectiveScale() or A.db.scale
    r.targetEdge:SetWidth(math.max(1,1/math.max(0.1,scale)))
    local unit=not d.demo and A.inGroup(d.key,roster)
    r.partyLabel=unit and (IsInRaid() and "In Raid" or "In Party")
    r.target:SetAttribute("useOnKeyDown",false)
    r.trading=isTarget(d)
    r.target.caption:SetText(r.trading and "Open trade" or "Target")
    local macro
    if r.trading then macro="/stopmacro [combat][noexists][harm][dead]\n/trade"
    elseif not unit and not d.demo then macro="/targetexact [nocombat] "..d.name end
    r.target:SetAttribute("unit",not r.trading and unit or nil)
    r.target:SetAttribute("type1",not d.demo and (macro and "macro" or "target") or nil)
    r.target:SetAttribute("macrotext1",macro)
    rowTime(r,time())
    r:Show()
    return r:GetHeight()
end
function A.showBar(on)
    if InCombatLockdown() then A.print("The bar can be moved or hidden after combat.") return end
    A.db.barHidden=not on
    bar:SetShown(on)
    if A.Options.RefreshBarButton then A.Options.RefreshBarButton() end
    if not on and menu then menu:Hide() end
end
local pendingReveal,expandOnReveal
function A.cityPreferenceChanged(enabled)
    if enabled then return end
    if pendingReveal=="city" then pendingReveal=nil end
    A.dismissShopPrompt("city")
end
function A.revealShop(expand,source)
    if InCombatLockdown() then
        -- A customer, manual action or AFK return takes priority over city entry.
        if not pendingReveal or source~="city" then pendingReveal=source or "shop" end
        expandOnReveal=expandOnReveal or expand
        return
    end
    if expand then collapsed=false offset=0 end
    if not bar:IsShown() then A.showBar(true) end
    A.refresh()
end
local function visibleRows()
    local result={}
    for _,key in ipairs(A.order) do
        local row=A.rows[key]
        if not row.filtered then result[#result+1]=row end
    end
    return result
end
-- Samples never enter the live queue, request records or invite list.
local restoreHidden
function A.toggleDemo()
    if InCombatLockdown() then A.print("Try the demo after combat.") return end
    if A.demo then
        A.demo=nil
        if restoreHidden and not A.open then bar:Hide() end
        restoreHidden=nil
    else
        if A.open or A.trade or next(A.rows) then
            A.print("Close the shop and finish any real requests first.") return
        end
        A.cancelPendingAdvert()
        A.dismissShopPrompt()
        local now=time()
        local zone=A.zone()
        local function sample(n,name,level,source,age,line,box)
            return {demo=true,name=name,level=level,source=source,sequence=n,zone=zone,
                original=line,box=box,request={at=now-age},at=now-age}
        end
        A.demo={
            sample(3,"Mira Sample",42,"TRADE",8,"Can you open my Steel Lockbox?",A.box("Steel Lockbox")),
            sample(2,"Bram Example",36,"WHISPER",41,"I got 5, where are you?"),
            sample(1,"Cora Demo",39,"GENERAL",83,"Looking for a rogue to open an Iron Lockbox.",A.box("Iron Lockbox")),
        }
        A.demo[2].adReply=true A.demo[2].quantity=5
        A.demo[3].lastInvite=now
        restoreHidden=not bar:IsShown()
        bar:Show() menu:Hide()
        offset=0
    end
    A.bags()
    A.refresh()
    if A.Options.RefreshDemo then A.Options.RefreshDemo() end
    if A.Options.RefreshBarButton then A.Options.RefreshBarButton() end
end
local function paintToast()
    local row=toast.row
    toast.title:SetText(row.name.."   ·   Lv "..(row.level or "?"))
    toast.detail:SetText((row.box and row.box.name or A.estimateLabel(row.quantity)).." · "..(row.zone or "Location unknown"))
    toast.ask:SetShown(row.box==nil)
    toast.ask:SetEnabled(A.db.enabled.ask)
    toast.queue:ClearAllPoints()
    toast.queue:SetPoint("TOPLEFT",row.box and 8 or 99,-57)
end
-- Size for both shop labels so toggling never moves the click targets.
-- The usual 480 units include all spare space in the tips button.
local function placeHeaderButton(button,x,w)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT",x,-4)
    button:SetWidth(w)
end
local function layoutHeader()
    if not bar or InCombatLockdown() then return end
    local tips="Today's Tips: |cfff1d58b"..A.money(A.dayGold).."|r"
    local font=U.CustomerFont("GameFontHighlight")
    local titleWidth=U.Measure("GameFontNormal",U.TITLE)+1
    local tipsX=34+titleWidth+6
    local shopWidth=math.max(72,U.Measure("GameFontHighlightSmall","Open Shop")+12,
        U.Measure("GameFontHighlightSmall","Close Shop")+12)
    local adWidth=math.max(40,U.Measure(font,"AD")+28)
    local adInset=8+bar.gear:GetWidth()+4+adWidth
    local right=adInset+4+shopWidth+4
    local width=math.max(480,tipsX+U.Measure(font,tips)+8+right)
    bar.gold:SetText(tips)
    local resize=bar.displayedTips==nil or width~=bar:GetWidth()
    bar.displayedTips=A.dayGold
    if not resize then return end
    bar:SetWidth(width)
    bar.title:SetWidth(titleWidth)
    placeHeaderButton(bar.gold,tipsX,width-right-tipsX)
    placeHeaderButton(bar.switch,width-right+4,shopWidth)
    placeHeaderButton(bar.ad,width-adInset,adWidth)
    local extra=width-480
    bar.queue:SetWidth(121+extra)
    for _,row in ipairs(rows) do
        row:SetWidth(width-12)
        row.who:SetWidth(329+extra)
        row.info:SetWidth(411+extra)
        row.original:SetWidth(410+extra)
        row.reply:SetWidth(410+extra)
    end
end
U.OnFontsChanged(function()
    if not bar then return end
    bar.displayedTips=nil
    -- A wider header also changes the available wrapping width on job cards.
    -- During combat the regular PLAYER_REGEN_ENABLED refresh handles both.
    if not InCombatLockdown() then A.refresh() end
end)

function A.refresh(roster)
    -- Settings checkboxes also use refresh as their boolean change callback.
    if type(roster)~="table" then roster=nil end
    local rank,cap=A.skill()
    A.updateFilters(rank)
    if toast and toast:IsShown() then
        if A.open and A.rows[toast.row.key]==toast.row and not toast.row.filtered then paintToast() else toast:Hide() end
    end
    if not bar or InCombatLockdown() then return end
    local now=time()
    local day=date("%Y-%m-%d",now)
    if not A.dayGold or A.dayKey~=day then A.dayGold=A.totals("today",now) A.dayKey=day end
    if A.dayGold~=bar.displayedTips then layoutHeader() end
    bar.switch.caption:SetText(A.open and "Close Shop" or "Open Shop")
    bar.ad:SetEnabled(not A.demo)
    bar.switch:SetEnabled(not A.demo)
    bar.switch:SetStatusColor(A.open and U.COLOR.open or U.COLOR.closed)
    bar.skill:SetText("Lockpicking  |cfff1d58b"..(rank or "?")..(cap and ("/"..cap) or "").."|r")
    local display=A.demo or visibleRows()
    bar.queue:SetText(((collapsed or not A.open) and "Show Jobs (" or "Hide Jobs (")..#display..")")
    if A.demo then bar.queue:SetText("Clear demo") end
    bar.queue:SetEnabled(A.open==true or A.demo~=nil)
    local total=#display
    offset=math.min(offset,math.floor(math.max(0,total-1)/#rows)*#rows)
    local count=(A.demo or (A.open and not collapsed)) and math.min(#rows,total-offset) or 0
    if count>0 then table.sort(display,function(a,b) return a.sequence>b.sequence end) end
    if count>1 and not A.demo and not roster then roster=A.groupRoster() end
    local top=65
    for i,r in ipairs(rows) do
        local data=i<=count and display[offset+i]
        if data then top=top+paintRow(r,data,top,rank,roster)+3
        else
            r.data=nil
            r.original:SetText("")
            r.reply:SetText("")
            r:Hide()
        end
    end
    local pages=count>0 and total>#rows
    bar.prev:SetShown(pages) bar.next:SetShown(pages)
    bar.prev:SetEnabled(offset>0) bar.next:SetEnabled(offset+count<total)
    bar:SetHeight(top+(pages and 27 or 0))
end
function A.resetBar()
    if InCombatLockdown() or not bar then return end
    A.db.pos=nil
    bar:ClearAllPoints() bar:SetPoint("TOPLEFT",UIParent,"TOPLEFT",42,-140)
end
function A.buildUI()
    bar=U.panel("WootyLockpickingBar",480,65,nil,30)
    U.drag(bar,"pos")
    local pos=A.db.pos
    if pos then bar:SetPoint(pos[1],UIParent,pos[2],pos[3],pos[4]) else A.resetBar() end
    bar:SetScale(A.db.scale)
    bar.logo=U.HeaderLogo(bar)
    bar.logo:SetPoint("TOPLEFT",6,-5)
    bar.title=U.Label(bar,"GameFontNormal")
    bar.title:SetPoint("LEFT",bar,"TOPLEFT",34,-16)
    bar.title:SetText(U.TITLE)
    bar.gold=U.button(bar,"",150,-4,150,function() A.Options.Toggle("stats") end)
    U.Tooltip(bar.gold,function(t) t:AddLine("Tips earned today. Click for Stats.") end)
    A.buildMarkerControls(bar)
    adButton=U.button(bar,"AD",391,-4,54,function(_,which)
        if which=="RightButton" then
            menu:Hide()
            A.Options.Toggle("messages")
        else
            A.adMenu()
        end
    end)
    adButton:RegisterForClicks("LeftButtonUp","RightButtonUp")
    bar.ad=adButton
    -- Draw a small menu arrow instead of relying on a missing font glyph.
    for i=0,2 do
        local strip=adButton:CreateTexture(nil,"ARTWORK")
        strip:SetColorTexture(unpack(U.COLOR.accent))
        strip:SetPoint("RIGHT",adButton,"RIGHT",-5-i,1-i*1.5)
        strip:SetSize(7-i*2,1.5)
    end
    A.bindAdTooltip(adButton)
    local gear=CreateFrame("Button",nil,bar)
    gear:SetPoint("TOPRIGHT",-8,-5) gear:SetSize(23,23)
    local cog="Interface\\Buttons\\UI-OptionsButton"
    gear:SetNormalTexture(cog)
    local hover=gear:CreateTexture(nil,"HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetTexture(cog)
    hover:SetVertexColor(unpack(U.COLOR.gold))
    gear:SetHighlightTexture(hover,"BLEND")
    gear:RegisterForClicks("LeftButtonUp","RightButtonUp")
    gear:SetScript("OnClick",function(_,which)
        if which=="RightButton" then A.showBar(false) else A.Options.Toggle() end
    end)
    U.Tooltip(gear,function(t)
        t:AddLine("Settings"); t:AddLine("Right-click to hide. Use /wlp bar to show it again.")
    end)
    bar.gear=gear
    bagButton=U.secure(bar,"WootyLockpickingBags","My boxes",5,-33,101)
    bagButton:SetAttribute("useOnKeyDown",false)
    bagButton:HookScript("PreClick",function(self,_,down)
        if self.nextBox and not down and not InCombatLockdown() then
            local old=self.nextBox
            local live=A.bagContainer(old.bag,old.slot)
            if live then live.locked=bagLock(old.bag,old.slot) end
            local safe=live and ((self.mailPick and A.mail.canPick(live)) or
                (not self.mailPick and not A.mail.hasWork() and not A.mail.protect(live)))
            if not safe or old.id~=live.id or old.guid~=live.guid or live.locked~=old.locked then
                self:SetAttribute("type1",nil)
                C_Timer.After(.1,A.bags)
                return
            end
            A.expectBag(old,true)
        end
    end)
    bagButton:HookScript("PostClick",function(self,mouse,down)
        if not down and mouse=="LeftButton" and self.reviewMail and not InCombatLockdown() then
            A.mail.show(true)
        end
    end)
    U.Tooltip(bagButton,function(t) t:AddLine(bagButton.tip or "My boxes") end)
    bagTip=CreateFrame("GameTooltip","WootyLockpickingBagTip",UIParent,"GameTooltipTemplate")
    bar.skill=U.button(bar,"Lockpicking",112,-33,150,function() A.Options.Toggle("boxes") end)
    U.Tooltip(bar.skill,function(t) t:AddLine("Open Lockboxes in settings.") end)
    bar.queue=U.button(bar,"Show Jobs (0)",268,-33,121,function() if A.demo then A.toggleDemo() return end collapsed=not collapsed A.refresh() end)
    U.Tooltip(bar.queue,function(t)
        if A.demo then t:AddLine("Clear the three sample customers.") return end
        t:AddLine(A.open and "Show or hide the request list." or "Open your shop to show the request list.")
    end)
    bar.last=U.button(bar,"Last Job",395,-33,79,A.showLastJob)
    bar.last:ClearAllPoints()
    bar.last:SetPoint("TOPRIGHT",-6,-33)
    U.Tooltip(bar.last,function(tip)
        local j=A.lastReceipt
        tip:SetText("Last Job")
        if j then tip:AddDoubleLine(j.name,"Tip   "..A.money(j.tip))
        else tip:AddLine("No completed jobs yet.") end
    end)
    for i=1,3 do rows[i]=rowWidget() end
    bar.prev=U.button(bar,"Previous",5,0,77,function() offset=math.max(0,offset-#rows) A.refresh() end)
    bar.next=U.button(bar,"Next",87,0,70,function() offset=offset+#rows A.refresh() end)
    for i,b in ipairs({bar.prev,bar.next}) do b:ClearAllPoints() b:SetPoint("BOTTOMLEFT",i==1 and 8 or 89,3) end
    menu=U.panel(nil,194,110,"DIALOG")
    menu:SetPoint("TOPLEFT",adButton,"BOTTOMLEFT",0,-1) menu:Hide()
    A.bar=bar
    bar:SetShown(not A.db.barHidden)
    C_Timer.NewTicker(1,function()
        if bar:IsShown() then for _,r in ipairs(rows) do rowTime(r,time()) end end
        if menu:IsShown() then refreshAdItems() end
        A.updateLiveTooltip()
    end)
    A.refresh() A.bags()
end
A.register("BAG_UPDATE_DELAYED",A.bags)
A.register("UNIT_SPELLCAST_SUCCEEDED",function(unit,_,spell)
    if unit=="player" and spell==1804 and not A.trade then C_Timer.After(.2,A.bags) end
end)
A.register("PLAYER_REGEN_ENABLED",function()
    if pendingReveal=="city" then
        if A.db.showShopInCities and A.inCapital() then A.revealShop(false) end
    elseif pendingReveal and (A.open or A.inCapital()) then A.revealShop(expandOnReveal) end
    pendingReveal,expandOnReveal=nil,nil
    A.refresh() A.bags()
end)

local function positionPopup(frame)
    local pos=A.db.popupPos or {"TOP","TOP",0,-92}
    frame:ClearAllPoints()
    frame:SetPoint(pos[1],UIParent,pos[2],pos[3],pos[4])
end
function A.resetPopup()
    A.db.popupPos=nil
    if toast then positionPopup(toast) end
    if preview then positionPopup(preview) end
end
function A.hidePopupPreview()
    if preview then preview:Hide() end
end
function A.movePopup()
    if toast and toast:IsShown() then toast:Hide() end
    if not preview then
        preview=U.panel("WootyLockpickingRequestPreview",306,91,"DIALOG")
        U.drag(preview,"popupPos")
        U.line(preview,10,-10,280,"GameFontNormal"):SetText("New request preview")
        U.line(preview,10,-32,280):SetText("Drag to move. Release to save the position.")
        U.button(preview,"Done",210,-57,86,A.hidePopupPreview)
    end
    positionPopup(preview)
    preview:Show()
end

function A.requestToast(row)
    A.hidePopupPreview()
    if not toast then
        toast=U.panel("WootyLockpickingRequest",306,91,"HIGH")
        U.drag(toast,"popupPos")
        toast.playerInfo=U.playerButton(toast,8,-6,function() return toast.row end)
        toast.title=U.line(toast,33,-10,252,"GameFontNormal")
        toast.detail=U.line(toast,10,-32,280)
        toast.ask=U.button(toast,"Ask boxes",8,-57,87,function() A.message("ask",toast.row) end)
        toast.queue=U.button(toast,"Show queue",99,-57,107,function()
            collapsed=false offset=0
            if not InCombatLockdown() then A.showBar(true) end
            A.refresh() toast:Hide()
        end)
        U.button(toast,"Dismiss",210,-57,86,function() toast:Hide() end)
    end
    positionPopup(toast)
    toast.row=row
    paintToast()
    toast:Show()
    generation=(generation or 0)+1
    local shown=generation
    local function dismiss()
        if generation~=shown then return end
        if toast.moving then C_Timer.After(1,dismiss) else toast:Hide() end
    end
    C_Timer.After(8,dismiss)
end
function A.buildMinimap()
    if not Minimap then return end
    local b=CreateFrame("Button","WootyLockpickingMinimap",Minimap)
    b:SetSize(30,30) b:SetPoint("BOTTOMLEFT",Minimap,"BOTTOMLEFT",3,3)
    b:SetFrameStrata("MEDIUM")
    local icon=b:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("CENTER") icon:SetSize(20,20) icon:SetTexture("Interface\\Icons\\Spell_Nature_MoonKey")
    local border=b:CreateTexture(nil,"OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(52,52) border:SetPoint("TOPLEFT")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(_,which)
        if which=="RightButton" then A.Options.Toggle() elseif not InCombatLockdown() then A.showBar(not A.bar:IsShown()) end
    end)
    U.Tooltip(b,function(t)
        t:AddLine(U.TITLE)
        t:AddLine(#visibleRows().." waiting   ·   "..(A.open and "Open" or "Closed"))
        t:AddLine("Click for the bar. Right-click for settings.",unpack(U.COLOR.dim))
    end)
    b:SetShown(A.db.minimap) A.mini=b
    function A.updateMinimap()
        local pickIcon=C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(1804)
        icon:SetTexture(A.db.minimapIcon=="wooty" and U.LOGO
            or pickIcon or "Interface\\Icons\\Spell_Nature_MoonKey")
    end
    A.updateMinimap()
end
