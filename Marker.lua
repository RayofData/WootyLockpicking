-- Forever protects SetRaidTarget. Events only prepare buttons. A real
-- player click runs the native secure "raidtarget" action. Never toggle.
local _,A=...
local U=A.UI
local bar,pending,pendingAt
local function allowed()
    return IsInGroup() and (not IsInRaid() or UnitIsGroupLeader("player")
        or (UnitIsGroupAssistant and UnitIsGroupAssistant("player")))
end
local function desired(open)
    if not A.db.markInParty or A.db.raidMark==0 or not allowed() then return end
    if open or (A.db.markInParty and not IsInRaid()) then return A.db.raidMark end
end
local function current()
    if not GetRaidTargetIndex then return end
    local index=GetRaidTargetIndex("player")
    if not A.IsSecret(index) then return index or 0 end
end
local function prepare(button,icon,action)
    button:SetAttribute("type1",icon and "raidtarget" or nil)
    button:SetAttribute("marker",icon)
    button:SetAttribute("action",action)
    if icon and button.icon then
        button.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_"..icon)
    end
end
local function paint()
    if not bar or InCombatLockdown() then return end
    local index=current()
    local want=desired(A.open)
    if not IsInGroup() then
        A.db.managedMarker=nil
        pending=nil
    elseif index~=nil then
        if index==pending then A.db.managedMarker=pending pending=nil end
        if index~=A.db.managedMarker then A.db.managedMarker=nil end
        if pending and GetTime()-pendingAt>=3 then pending=nil end
    end
    local set=want and index~=want and want or nil
    local clear=not want and allowed() and index and index>0 and A.db.managedMarker==index and index or nil
    prepare(bar.marker,set,"set")
    prepare(bar.clearMarker,clear,"clear")
    bar.marker:SetShown(set~=nil)
    bar.clearMarker:SetShown(clear~=nil)
    bar.logo:SetShown(not set and not clear)
end
local generation=0
function A.applyMarker()
    generation=generation+1
    local version=generation
    paint()
    if (not A.db.markInParty or A.db.raidMark==0) and not A.db.managedMarker and not pending then return end
    -- The first roster event can precede the availability of party units.
    for _,delay in ipairs({0.35,1.2,3}) do
        C_Timer.After(delay,function() if generation==version then paint() end end)
    end
end
local function setup(button,mode)
    button:RegisterForClicks("LeftButtonUp")
    button:SetAttribute("unit","player")
    button:SetAttribute("useOnKeyDown",false)
    button:SetScript("PreClick",function(self)
        if InCombatLockdown() then return end
        paint()
        if mode~="clear" and self:GetAttribute("type1") then
            pending=self:GetAttribute("marker")
            pendingAt=GetTime()
        end
    end)
    button:SetScript("PostClick",function(_,mouse,down)
        if mouse~="LeftButton" or down then return end
        A.applyMarker()
    end)
end
function A.buildMarkerControls(parent)
    bar=parent
    bar.switch=U.secure(parent,nil,"Open Shop",304,-4,83)
    bar.switch:SetStatusColor(U.COLOR.closed)
    bar.switch:RegisterForClicks("LeftButtonUp")
    bar.switch:SetScript("PostClick",function(_,mouse,down)
        if mouse=="LeftButton" and not down and not A.demo then A.setOpen(not A.open) end
    end)
    A.bindShopTooltip(bar.switch)
    local function make(name,text,mode)
        local b=U.secure(parent,name,text,5,-4,24)
        b.caption:Hide()
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetSize(16,16)
        b.icon:SetPoint("CENTER")
        if mode=="clear" then
            local clear=U.Label(b,"GameFontHighlight")
            clear:SetPoint("BOTTOMRIGHT",0,0)
            clear:SetText("|cffff6961×|r")
        end
        U.Tooltip(b,function(tip) tip:AddLine(text) end)
        setup(b,mode)
        b:Hide()
        return b
    end
    bar.marker=make("WootyLockpickingSelfMarker","Mark myself","set")
    bar.clearMarker=make(nil,"Clear marker","clear")
end
A.register("RAID_TARGET_UPDATE",paint)
for _,ev in ipairs({"GROUP_JOINED","GROUP_LEFT","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PARTY_LEADER_CHANGED"}) do
    A.register(ev,A.applyMarker)
end
