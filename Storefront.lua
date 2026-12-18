-- Visibility and prompts are independent from billing and shop state.
local _,A=...
local U=A.UI
local capitals={
    ["Stormwind City"]="Stormwind City",Stormwind="Stormwind City",Ironforge="Ironforge",
    Darnassus="Darnassus",Orgrimmar="Orgrimmar",Undercity="Undercity",["Thunder Bluff"]="Thunder Bluff"
}
-- The zone text fallback can be a district while the real zone is loading.
local function knownZone()
    local zone
    if GetRealZoneText then zone=A.text(GetRealZoneText()) else zone=A.zone() end
    if not zone or zone==UNKNOWN or zone==UNKNOWNOBJECT or zone=="Unknown" or not zone:find("%S") then return end
    return zone
end
function A.inCapital()
    return capitals[knownZone()]
end

local previous,active,pendingReturn
local function stopPrompt(panel)
    active=nil
    panel:SetScript("OnUpdate",nil)
    panel.escape:Hide()
end
function A.dismissShopPrompt(source)
    if not source then pendingReturn=nil end
    if not active or (source and source~=active.source) then return end
    local panel=active
    stopPrompt(panel)
    panel:Hide()
end

local function decide(panel,accept)
    if active~=panel then return end
    A.dismissShopPrompt()
    if not accept or A.demo or A.isAFK()~=false then return end
    local zone=knownZone()
    if not zone then return end
    if panel.source=="close" then
        if A.open and capitals[zone]~=panel.city then A.setOpen(false) end
    elseif not A.open and capitals[zone]==panel.city and (panel.source=="afk" or A.db.showShopInCities) then
        A.setOpen(true)
        if A.open then A.revealShop(false) end
    end
end

local function countdown(panel)
    if active~=panel then return end
    local left=math.ceil(panel.deadline-GetTime())
    if left<=0 then decide(panel,panel.source=="close") return end
    if left==panel.seconds then return end
    panel.seconds=left
    local action=panel.source=="close" and "closing" or "staying closed"
    panel.countdown:SetText("Automatically "..action.." in "..left..(left==1 and " second." or " seconds."))
end

local openQuestion="Would you like to open your lockpicking shop?"
local function fitPrompt(panel)
    local question=U.Measure("GameFontHighlightSmall",openQuestion)
    local timer=U.Measure("GameFontHighlightSmall","Automatically staying closed in 15 seconds.")
    local width=math.max(306,question,timer)
    panel:SetWidth(width+24)
    panel.title:SetWidth(width)
    panel.question:SetWidth(width)
    panel.countdown:SetWidth(width)
    local buttonWidth=math.floor((width-10)/2)
    local action=panel.open or panel.close
    action:SetWidth(buttonWidth)
    panel.stay:SetWidth(buttonWidth)
end
U.OnFontsChanged(function()
    if active then fitPrompt(active) end
end)

local function buildPrompt(closing)
    local name=closing and "WootyLockpickingCloseShop" or "WootyLockpickingOpenShop"
    local panel=U.panel(name,330,112,"FULLSCREEN_DIALOG")
    panel:SetPoint("CENTER",UIParent,"CENTER",0,135)
    panel.title=U.line(panel,12,-12,306,"GameFontNormal")
    panel.question=U.line(panel,12,-34,306)
    panel.question:SetText(closing and "Would you like to close your shop?" or openQuestion)
    panel.countdown=U.line(panel,12,-55,306)
    local action=U.button(panel,closing and "Close Shop" or "Open Shop",12,-78,148,function() decide(panel,true) end)
    if closing then panel.close=action else panel.open=action end
    panel.stay=U.button(panel,closing and "Keep Open" or "Stay Closed",170,-78,148,function() decide(panel,false) end)
    panel.stay:ClearAllPoints()
    panel.stay:SetPoint("TOPRIGHT",-12,-78)
    -- Let WoW handle Escape without capturing keyboard input in combat.
    -- Only a direct hide of this child while the prompt is visible counts.
    panel.escape=CreateFrame("Frame",name.."Escape",panel)
    panel.escape:SetAllPoints()
    table.insert(UISpecialFrames,name.."Escape")
    panel.escape:SetScript("OnHide",function(self)
        if active==panel and not self:IsShown() and panel:IsVisible() then decide(panel,closing) end
    end)
    panel:SetScript("OnHide",function(self)
        if active==self and not self:IsShown() then stopPrompt(self) end
    end)
    return panel
end

local function prompt(city,source)
    A.dismissShopPrompt()
    local key=source=="close" and "closeShopPrompt" or "openShopPrompt"
    local panel=A[key] or buildPrompt(source=="close")
    A[key]=panel
    active=panel
    panel.source,panel.city=source,city
    panel.title:SetText((source=="close" and "You left " or "You are in ")..city..".")
    fitPrompt(panel)
    panel.deadline,panel.seconds=GetTime()+15,nil
    countdown(panel)
    panel:SetScript("OnUpdate",countdown)
    panel.escape:Show()
    panel:Show()
end

local function updateCapital(afk,offerOnReturn)
    -- A flag event can arrive before the loading screen supplies a zone.
    if offerOnReturn and not A.open then pendingReturn=true end
    local zone=knownZone()
    if not zone then return end
    local from,here=previous,capitals[zone]
    previous=here
    local returning=pendingReturn
    pendingReturn=nil
    if here~=from then
        -- A stop outside on the way to another city doesn't reset the
        -- original close deadline. A new departure can supersede it.
        if active and (active.source~="close" or here==active.city) then
            A.dismissShopPrompt()
        elseif from and A.open and afk==false then
            prompt(from,"close")
        end
    end
    if here and not A.demo and (returning or (here~=from and A.db.showShopInCities)) then
        local source=returning and "afk" or "city"
        A.revealShop(false,source)
        if not A.open and afk==false then prompt(here,source) end
    end
    if A.open then A.history.interval(true) end
    A.refresh()
end
function A.checkCapital()
    updateCapital(A.updateAFK())
end
function A.onAFKReturn()
    updateCapital(false,true)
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
