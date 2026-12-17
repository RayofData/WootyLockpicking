-- Visibility and prompts are independent from billing and shop state.
local _,A=...
local U=A.UI
local capitals={
    ["Stormwind City"]="Stormwind City",Stormwind="Stormwind City",Ironforge="Ironforge",
    Darnassus="Darnassus",Orgrimmar="Orgrimmar",Undercity="Undercity",["Thunder Bluff"]="Thunder Bluff"
}
local previous
function A.inCapital()
    return capitals[A.zone()]
end
local function askToClose(city)
    local panel=A.closeShopPrompt
    if not panel then
        panel=U.panel("WootyLockpickingCloseShop",330,91,"DIALOG")
        panel:SetPoint("CENTER",UIParent,"CENTER",0,135)
        panel.title=U.line(panel,12,-12,308,"GameFontNormal")
        U.line(panel,12,-34,308):SetText("Would you like to close your shop?")
        panel.close=U.button(panel,"Close shop",12,-57,146,function() A.setOpen(false) end)
        panel.stay=U.button(panel,"Keep open",169,-57,149,function() panel:Hide() end)
        table.insert(UISpecialFrames,"WootyLockpickingCloseShop")
        A.closeShopPrompt=panel
    end
    panel.title:SetText("You left "..city)
    panel:Show()
end
function A.checkCapital()
    local zone=A.zone()
    if not zone or zone==UNKNOWN or zone==UNKNOWNOBJECT then return end
    local from,here=previous,capitals[zone]
    previous=here
    if here~=from then
        if A.closeShopPrompt then A.closeShopPrompt:Hide() end
        if here then A.revealShop(false) end
        if from and A.open then askToClose(from) end
    end
    if A.open then A.history.interval(true) end
    A.refresh()
end
A.register("ZONE_CHANGED_NEW_AREA",A.checkCapital)
A.register("PLAYER_ENTERING_WORLD",A.checkCapital)

local function elapsed(seconds)
    local s=math.max(0,seconds)
    if s<60 then return s.."s" end
    if s<3600 then return ("%dm %02ds"):format(math.floor(s/60),s%60) end
    return ("%dh %02dm %02ds"):format(math.floor(s/3600),math.floor(s/60)%60,s%60)
end
function A.adAge(ad,now)
    local at=ad and ad.at
    if A.IsSecret(at) or type(at)~="number" or not (at>=0 and at<math.huge) then return end
    local seconds=math.max(0,math.floor((now or time())-at))
    if seconds<60 then return seconds.." sec" end
    local minutes=math.floor(seconds/60).." min"
    if seconds<360 then return minutes.." "..(seconds%60).." sec" end
    return minutes
end
local function addAdHistory(tip,opening)
    local now=time()
    local list={}
    for _,entry in pairs(opening.channels) do
        local age=A.adAge(entry.ad,now)
        if age then list[#list+1]={label=entry.label,age=age,id=entry.ad.id} end
    end
    table.sort(list,function(a,b) return a.id>b.id end)
    for _,entry in ipairs(list) do
        local gold=U.COLOR.gold
        tip:AddDoubleLine(entry.label..":",entry.age,gold[1],gold[2],gold[3],unpack(U.COLOR.ivory))
    end
    if #list==0 then tip:AddLine("No ads posted since opening.") end
end
local function paintAdTooltip(tip)
    local opening=A.open and A.history.opening
    tip:SetText("Advertisement History:",unpack(U.COLOR.accent))
    if opening then addAdHistory(tip,opening)
    else tip:AddLine("Posting an ad opens your shop.") end
    tip:AddLine(" ")
    tip:AddLine("Right Click to Update AD",unpack(U.COLOR.accent))
end
-- Share the bar's one-second ticker. A native menu can supply its own tooltip.
local live
local function leave(owner)
    if not live or live.owner~=owner then return end
    local tip=live.tip
    live=nil
    if tip:GetOwner()==owner then tip:Hide() end
end
local function repaint()
    local tip=live.tip
    tip:ClearLines()
    if live.paint(tip)==false then leave(live.owner) else tip:Show() end
end
function A.updateLiveTooltip()
    if not live then return end
    local owner,tip=live.owner,live.tip
    if not owner or tip:GetOwner()~=owner or not tip:IsShown() then live=nil return end
    if owner.IsVisible and not owner:IsVisible() then leave(owner) return end
    repaint()
end
function A.showLiveTooltip(tip,paint)
    live={owner=tip:GetOwner(),tip=tip,paint=paint}
    repaint()
end
function A.bindLiveTooltip(button,paint,anchor)
    local function enter(self)
        GameTooltip:SetOwner(self,anchor or "ANCHOR_TOP")
        A.showLiveTooltip(GameTooltip,paint)
    end
    button:HookScript("OnEnter",enter)
    button:HookScript("OnLeave",leave)
    button:HookScript("OnHide",leave)
    return enter,leave
end

function A.bindAdTooltip(button) A.bindLiveTooltip(button,paintAdTooltip) end
function A.bindShopTooltip(button)
    A.bindLiveTooltip(button,function(tip)
        tip:SetText(A.open and "Close Shop" or "Open Shop")
        local now=time()
        local opening=A.open and A.history.opening
        if opening then tip:AddLine("Shop open for "..elapsed(now-opening.since)) end
        local today=date("%Y-%m-%d",now)
        local total=A.db.shopSeconds[today] or 0
        if A.open and A.clockAt then
            local t=date("*t",now)
            total=total+math.min(math.max(now-A.clockAt,0),t.hour*3600+t.min*60+t.sec)
        end
        tip:AddLine("Open today   "..elapsed(total))
    end)
end
