local _,A=...
local U=A.UI
local closed, panel, action, scanner
local function secretNumber(v)
    return not A.IsSecret(v) and type(v)=="number" and v or nil
end
local function spell()
    return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(1804)) or (GetSpellInfo and GetSpellInfo(1804)) or "Pick Lock"
end
local function itemAt(side,i)
    local info=side=="other" and GetTradeTargetItemInfo or GetTradePlayerItemInfo
    local link=side=="other" and GetTradeTargetItemLink or GetTradePlayerItemLink
    local name,_,_,_,e1,e2=info(i)
    return A.text(name),A.text(link and link(i)),A.text(e1) or A.text(e2)
end
local function participant()
    local unit=A.identity.UnitAddress("NPC")
    local label=TradeFrameRecipientNameText and A.text(TradeFrameRecipientNameText:GetText())
    if label==UNKNOWNOBJECT or label==UNKNOWN then label=nil end
    if label and A.identity.Key(label) then
        if not unit or (not unit:find(" ",1,true) and label:find(" ",1,true)) then return label end
    end
    if unit==UNKNOWNOBJECT or unit==UNKNOWN then unit=nil end
    return unit or label
end
local function observe(t)
    if not t.name then t.name=participant() end
    t.key=A.identity.Key(t.name)
    if not t.key then return end
    if not t.primed then
        A.primeCustomer(t,false)
        t.primed=true
    end
    local row=A.rows[t.key]
    if row then
        t.request=row.request
        A.mergeCustomer(t,row)
        t.guid=row.guid or t.guid
    end
    A.observe(t,"target")
    A.observe(t,A.inGroup(t.key))
    A.observe(t,"NPC")
    if row then
        A.mergeCustomer(row,t)

        row.level=t.level or row.level
        t.level=row.level
        t.source=row.source

    end
end
local function lockTooltip()
    if not scanner or not scanner.SetTradeTargetItem then return end
    scanner:SetOwner(UIParent,"ANCHOR_NONE")
    scanner:ClearLines()
    local ok=pcall(scanner.SetTradeTargetItem,scanner,7)
    if not ok then scanner:Hide() return end
    local loaded=false
    local locked,requirement=false,nil
    for i=2,scanner:NumLines() do
        local font=_G["WootyLockpickingSlotTipTextLeft"..i]
        local line=font and A.text(font:GetText())
        if line then
            loaded=true
            if line==(LOCKED or "Locked") or line:match("^Locked") then locked=true end
            requirement=requirement or tonumber(line:match("[Ll]ockpicking%s*%(?(%d+)"))
        end
    end
    scanner:Hide()
    if loaded then return locked,requirement end
end
local function snapshot(t,slotChanged)
    if not t or t.frozen or t.closed or t.saved then return end
    observe(t)
    t.money=secretNumber(GetTargetTradeMoney and GetTargetTradeMoney()) or 0
    t.outgoing=secretNumber(GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
    t.goods=false
    t.wrong=nil
    for i=1,6 do
        local n,l=itemAt("other",i)
        local p,pl=itemAt("mine",i)
        if n or l or p or pl then t.goods=true end
        if not t.wrong then t.wrong=A.box(n,l) end
    end
    local n,l,enchant=itemAt("other",7)
    local mine,ml=itemAt("mine",7)
    if mine or ml then t.goods=true end
    t.serviceItem=n~=nil or l~=nil
    local b=A.box(n,l)
    local identity=b and (l or b.name)
    local enchanted=enchant and enchant:lower()==spell():lower()
    local locked,required
    if b then locked,required=lockTooltip() b.need=required or b.need end
    if identity~=t.item or (slotChanged==7 and t.picked and not enchanted and locked~=false and not t.pendingSlotUpdate) then
        t.sawLock=false
        t.picked=false
        t.armed=nil
    end
    t.box,t.item=b,identity
    if locked==true then t.sawLock=true end
    if b and (enchanted or (locked==false and t.sawLock and t.armed==identity)) then t.picked=true end
    if slotChanged==7 then t.pendingSlotUpdate=nil end
end
local function showPanel()
    if not panel or InCombatLockdown() then return end
    local t=A.trade
    if not t or t.closed or t.saved or (not A.open and not t.box and not t.wrong and not (t.key and A.activeJob(t.key,time()))) then
        panel:Hide() return
    end
    panel:Show()
    local b=t.box or t.wrong
    panel.title:SetText(t.name or "Trade partner")
    panel.item:SetText(b and b.name or "Waiting for a lockbox")
    panel:SetHeight(panel.compact and 57 or 155)
    panel.item:SetShown(not panel.compact)
    panel.detail:SetShown(not panel.compact)
    panel.state:SetShown(not panel.compact)
    local rank=t.rank or A.skill()
    local tooHigh=rank~=nil and b~=nil and b.need~=nil and rank<b.need
    local showSecondaryAction=t.wrong~=nil or tooHigh
    panel.secondary:SetShown(showSecondaryAction)
    action:ClearAllPoints()
    local buttonY=panel.compact and -28 or -110
    if showSecondaryAction then
        panel.secondary:ClearAllPoints()
        panel.secondary:SetPoint("TOPLEFT",12,buttonY)
        panel.secondary:SetWidth(125)
        action:SetPoint("TOPLEFT",143,buttonY)
    else
        action:SetPoint("TOPLEFT",78,buttonY)
    end
    if panel.compact then
        panel.title:SetWidth(140)
    else
        panel.title:SetWidth(198)
    end
    local rankText=b and (A.colorNeed(b.need)..(b.need or "?").." required|r   /   ") or ""
    panel.detail:SetText(rankText.."Your Lockpicking   "..(rank or "?"))
    local tipOnly=not t.serviceItem and not t.goods and t.money>0 and t.key and A.activeJob(t.key,time())
    local ready=t.box and t.picked or tipOnly
    local canPick=t.box and not t.picked and not (rank and b.need and rank<b.need)
    local state=t.frozen and "Both accepted" or t.box and (t.picked and "Picked" or "Ready to pick") or t.wrong and "Wrong slot" or tipOnly and "Follow-up tip" or "Waiting"
    panel.state:SetText(state.."   |   Offered "..A.money(t.money))
    panel.secondary:SetText(t.wrong and "Ask to move box" or "Box above skill")
    panel.secondary:SetEnabled(showSecondaryAction and A.db.enabled[t.wrong and "move" or "high"] and t.key~=nil)
    action:SetAttribute("type1",ready and "click" or canPick and "macro" or nil)
    action:SetAttribute("clickbutton1",ready and TradeFrameTradeButton or nil)
    local target=TradeRecipientItem7ItemButton and "/click TradeRecipientItem7ItemButton" or "/run ClickTargetTradeButton(7)"
    action:SetAttribute("macrotext1",canPick and ("/cast "..spell().."\n"..target) or nil)
    action:SetEnabled(not t.frozen and not not (canPick or (ready and TradeFrameTradeButton)))
    action.caption:SetText(ready and "Complete trade" or "Unlock box")
end
local function settle(t)
    if not t or t.saved or t.canceled then return end
    local job=A.record(t,time())
    if job then
        A.dayGold=nil
        A.lastReceipt=job
        A.Options.RefreshBoxGuide()
        local row=A.rows[t.key]
        if row and row.request==t.request then A.dismiss(t.key,false,"completed") end
        A.showSummary(job)
    end
    A.refresh()
    showPanel()
end
A.register("TRADE_SHOW",function()
    closed=nil
    A.hideReceipt()
    local t={name=participant(),rank=A.skill(),zone=A.zone(),shopOpen=A.open}
    A.trade=t
    snapshot(t)
    showPanel()
    A.refresh()
end)
A.register("TRADE_TARGET_ITEM_CHANGED",function(slot) snapshot(A.trade,slot) showPanel() end)
for _,event in ipairs({"TRADE_MONEY_CHANGED","TRADE_PLAYER_ITEM_CHANGED","TRADE_UPDATE"}) do
    A.register(event,function() snapshot(A.trade) showPanel() end)
end
A.register("UNIT_SPELLCAST_SUCCEEDED",function(unit,_,id)
    local t=A.trade
    local pickSpell=id==1804 or type(id)=="number" and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)==spell()
    if unit=="player" and pickSpell and t and t.armed and t.armed==t.item and not t.closed then
        t.picked=true
        t.pendingSlotUpdate=true
        t.armed=nil
        showPanel()
    end
end)
for _,event in ipairs({"UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED"}) do
    A.register(event,function(unit,_,id)
        if unit=="player" and id==1804 and A.trade then A.trade.armed=nil end
    end)
end
A.register("TRADE_ACCEPT_UPDATE",function(me,them)
    local t=A.trade
    if not t or t.saved then return end
    local both=(me==true or me==1) and (them==true or them==1)
    if not both then
        t.frozen=false
        snapshot(t)
    elseif not t.frozen then
        -- The final update can arrive while the native slots are already empty.
        -- Prefer the last offer snapshot; offer-change events keep that copy current.
        t.frozen=true
    end
    showPanel()
end)
A.register("TRADE_REQUEST_CANCEL",function() if A.trade then A.trade.canceled=true end end)
A.register("TRADE_CLOSED",function()
    local t=A.trade
    if not t then return end
    t.closed=true
    t.closedAt=GetTime()
    closed=t
    A.trade=nil
    showPanel()
    A.refresh()
end)
A.register("UI_INFO_MESSAGE",function(a,b)
    if not ERR_TRADE_COMPLETE or A.IsSecret(a,b) or (b~=ERR_TRADE_COMPLETE and a~=ERR_TRADE_COMPLETE) then return end
    local t=A.trade or (closed and GetTime()-closed.closedAt<4 and closed)
    settle(t)
end)
function A.resetTradeHistory()
    closed=nil
    if A.trade then A.trade.request=nil end
    A.clearReceipt()
end
function A.buildTrade()
    scanner=CreateFrame("GameTooltip","WootyLockpickingSlotTip",UIParent,"GameTooltipTemplate")
    panel=U.panel("WootyLockpickingTrade",284,155,"DIALOG")
    panel:SetPoint("CENTER",UIParent,"CENTER",260,0)
    panel.title=U.line(panel,12,-12,228,"GameFontNormal")
    panel.item=U.line(panel,12,-38,260)
    panel.detail=U.line(panel,12,-59,260)
    panel.state=U.line(panel,12,-78,260)
    panel.secondary=U.button(panel,"Ask to move box",12,-110,125,function()
        local t=A.trade
        if not t then return end
        if t.wrong then
            A.message("move",{key=t.key,name=t.name,box=t.wrong})
        elseif t.box then
            A.message("high",{key=t.key,name=t.name,box=t.box})
        end
    end)
    action=U.secure(panel,"WootyLockpickingPick","Unlock box",143,-110,128)
    action:SetScript("PreClick",function()
        local t=A.trade
        if t and t.box and not t.picked then t.armed=t.item end
    end)
    panel.compact=A.db.compactTrade
    U.button(panel,"±",245,-5,31,function()
        panel.compact=not panel.compact
        A.db.compactTrade=panel.compact
        showPanel()
    end)
    U.drag(panel)
    panel:Hide()
    C_Timer.NewTicker(.5,function()
        if A.trade and not A.trade.frozen and not A.trade.saved and TradeFrame and TradeFrame:IsShown() and not InCombatLockdown() then
            snapshot(A.trade)
            showPanel()
        end
    end)
    A.buildReceipt()
end
A.register("TRADE_SHOW",function()
    if panel and TradeFrame and not InCombatLockdown() then
        panel:ClearAllPoints() panel:SetPoint("BOTTOMLEFT",TradeFrame,"BOTTOMRIGHT",4,0)
    end
end)
A.register("PLAYER_REGEN_ENABLED",showPanel)
