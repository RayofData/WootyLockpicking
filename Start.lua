local addon,A=...
local bus=CreateFrame("Frame")
bus:RegisterEvent("PLAYER_LOGIN")
local initialized=false
local function leaveLegacyChannel()
    if not A.db.leaveLegacyChannel then return end
    local leave=LeaveChannelByName or (C_ChatInfo and C_ChatInfo.LeaveChannelByName)
    if leave and pcall(leave,"WootyLockpicking") then A.db.leaveLegacyChannel=nil end
end
local function command(s)
    local cmd,arg=s:match("^%s*(%S*)%s*(.-)%s*$")
    cmd=cmd:lower()
    if cmd=="open" or cmd=="close" then A.setOpen(cmd=="open")
    elseif cmd=="news" or cmd=="versions" then A.showNews(cmd=="versions")
    elseif cmd=="tour" then A.Options.Toggle("tour")
    elseif cmd=="demo" then A.toggleDemo()
    elseif cmd=="mail" then A.mail.show(true)
    elseif cmd=="help" then
        A.print("/wlp tour, news, versions, demo, mail, open, close, bar, ad, last, targeting, messages, boxes, stats, activity, general")
        A.print("/wlp ad test <message>   Test a Trade offer locally")
    elseif cmd=="bar" then A.showBar(true)
    elseif cmd=="ad" then
        local action,message=arg:match("^(%S*)%s*(.*)$")
        if action:lower()=="test" then A.testAdvert(message) else A.adMenu() end
    elseif cmd=="last" then A.showLastJob()
    elseif cmd=="stats" or cmd=="activity" or cmd=="messages" or cmd=="boxes" or cmd=="general" or cmd=="targeting" then A.Options.Toggle(cmd)
    elseif cmd=="block" or cmd=="unblock" then
        local k=A.identity.Key(arg)
        if not k then A.print("Enter the customer's full character name.") return end
        if cmd=="block" then
            A.dismiss(k,true)
            A.db.blocked[k]={name=arg,at=time(),reason="Slash command"}
        else A.db.blocked[k]=nil end
        if A.Options.RefreshBlocked then A.Options.RefreshBlocked() end
        A.print(cmd.."   "..arg)
    elseif cmd=="reply" then A.print(A.previewAdReply(arg))
    elseif cmd=="test" then
        local ok,why,b=A.match(arg,"TRADE")
        A.print((ok and "Match" or "Skipped").."   "..why..(b and ("   "..b.name.." ("..(b.need or "?")..")") or ""))
    else A.Options.Toggle() end
end
bus:SetScript("OnEvent",function(_,event,...)
    if event=="PLAYER_LOGIN" then
        if initialized or select(2,UnitClass("player"))~="ROGUE" then return end
        -- The previous saved variable is retained for rollback only. Never
        -- import it or reset an existing beta profile on login or /reload.
        if WootyLockpickingProfile==nil then WootyLockpickingProfile={} end
        local problem=A.profileProblem(WootyLockpickingProfile)
        if problem then
            A.print("Invalid saved data in "..problem..". Addon disabled. Your profile was left unchanged.")
            return
        end
        initialized=true
        A.init(WootyLockpickingProfile)
        A.open=false
        A.installAdvertFilters()
        A.startPersonal()
        A.buildUI()
        A.buildMinimap()
        A.buildTrade()
        A.checkCapital()
        A.applyMarker()
        A.mail.start()
        for ev in pairs(A.events) do pcall(bus.RegisterEvent,bus,ev) end
        leaveLegacyChannel()
        SLASH_WOOTYLOCKPICKING1="/wlp"
        SLASH_WOOTYLOCKPICKING2="/wootylockpicking"
        SlashCmdList.WOOTYLOCKPICKING=command
        C_Timer.NewTicker(2,A.tick)
        A.print("Click Open shop to start. /wlp opens settings.")
        A.welcome()
    elseif initialized then
        for _,fn in ipairs(A.events[event] or {}) do fn(...) end
    end
end)
A.register("SKILL_LINES_CHANGED",function() A.refresh() A.bags() end)
BINDING_HEADER_WOOTYLOCKPICKING="Wooty Lockpicking"
_G["BINDING_NAME_CLICK WootyLockpickingPick:LeftButton"]="Unlock box / complete trade"
_G["BINDING_NAME_CLICK WootyLockpickingBags:LeftButton"]="Pick or open my next box"
BINDING_NAME_WOOTYLOCKPICKING_AD="Choose advert channel"
WootyLockpicking_OpenAd=function() if initialized then A.adMenu() end end
