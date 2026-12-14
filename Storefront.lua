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
local function paintAdTooltip(tip)
    local opening=A.open and A.history.opening
    tip:ClearLines()
    tip:SetText("Advertisement history")
    if not opening then
        tip:AddLine("Posting an ad opens your shop.")
        return
    end
    local now=time()
    tip:AddLine("Shop open for "..elapsed(now-opening.since))
    local list={}
    for label,ad in pairs(opening.channels) do
        list[#list+1]={label=label,at=ad.at,id=ad.id}
    end
    table.sort(list,function(a,b) return a.id>b.id end)
    for _,entry in ipairs(list) do
        local age=now-entry.at
        tip:AddDoubleLine(entry.label,elapsed(age).." ago",1,.92,.7,1,1,1)
    end
    if #list==0 then tip:AddLine("No ads posted since opening.") end
end
local function liveTooltip(button,paint)
    local last
    local function update(self)
        if GameTooltip:GetOwner()~=self then self:SetScript("OnUpdate",nil) return end
        if last==time() then return end
        last=time()
        paint(GameTooltip)
        GameTooltip:Show()
    end
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        last=nil
        update(self)
        self:SetScript("OnUpdate",update)
    end)
    local function leave(self)
        self:SetScript("OnUpdate",nil)
        if GameTooltip and GameTooltip:GetOwner()==self then GameTooltip:Hide() end
    end
    button:SetScript("OnLeave",leave)
    button:HookScript("OnHide",leave)
end

function A.bindAdTooltip(button) liveTooltip(button,paintAdTooltip) end
function A.bindShopTooltip(button)
    liveTooltip(button,function(tip)
        tip:ClearLines()
        tip:SetText(A.open and "Close shop" or "Open shop")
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
