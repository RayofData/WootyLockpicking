local A={}
local tests=arg[0]:gsub("\\","/"):match("^(.*[/])") or "./"
local base=arg[1] or (tests.."../")
unpack=table.unpack or unpack
tinsert=table.insert
local at=os.time({year=2026,month=12,day=10,hour=12})
local function advance(seconds) at=at+seconds end
time=function(t) return t and os.time(t) or at end
GetTime=time
date=os.date
GetNormalizedRealmName=function() return "Forever" end
GetBuildInfo=function() return nil,nil,nil,16001 end
local objects,frames={},{}
local glyphWidth=6
EventRegistry={RegisterCallback=function(self,name,fn) self[name]=fn end}
local function resizeText(width)
    glyphWidth=width
    EventRegistry["TextSizeManager.OnTextScaleUpdated"]()
end
local methods={}
local mt={__index=function(_,k)
    if methods[k] then return methods[k] end
    if k:match("^Set") or k:match("^Register") or k:match("^Clear") or k:match("^EnableMouse") or k:match("^Start") or k:match("^Stop") or k=="HighlightText" then return function() end end
end}
function CreateFrame(kind,name,parent)
    local o=setmetatable({kind=kind,parent=parent,name=name,scripts={},attr={},events={},shown=true,enabled=true,txt="",w=40,h=20,scroll=0},mt)
    objects[#objects+1]=o
    if name then _G[name]=o end
    return o
end
function methods:RegisterEvent(name) self.events[name]=true frames[name]=self end
function methods:RegisterForClicks(...) self.clicks={...} end
function methods:CreateFontString(...) return CreateFrame("FontString",nil,self) end
function methods:CreateTexture(...) return CreateFrame("Texture",nil,self) end
function methods:SetScript(k,fn) self.scripts[k]=fn end
function methods:GetScript(k) return self.scripts[k] end
function methods:HookScript(k,fn)
    local old=self.scripts[k]
    self.scripts[k]=function(...) if old then old(...) end fn(...) end
end
function methods:SetChecked(v) self.checked=v end
function methods:SetText(s) self.txt=s or "" end
function methods:SetWordWrap(wrap) self.wrap=wrap end
function methods:SetMultiLine(value) self.multi=value end
function methods:SetBackdropColor(...) self.fill={...} end
function methods:SetScrollChild(child) self.child=child end
function methods:GetText() return self.txt end
function methods:GetStringWidth()
    local shown=tostring(self.txt):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    return #shown*glyphWidth
end
function methods:GetStringHeight() return 13*math.ceil(math.max(1,self:GetStringWidth()/math.max(1,self.w))) end
function methods:SetHeight(n) self.h=n end
function methods:SetMinMaxValues(low,high) self.low,self.high=low,high end
function methods:SetValueStep(step) self.step=step end
function methods:SetWidth(n) self.w=n end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:SetSize(w,h) self.w=w self.h=h end
function methods:EnableKeyboard() end
function methods:SetEnabled(v) self.enabled=v end
function methods:IsEnabled() return self.enabled end
function methods:SetMotionScriptsWhileDisabled(v) self.motionWhileDisabled=v end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetShown(v) self.shown=v end
function methods:SetAttribute(k,v) self.attr[k]=v end
function methods:GetAttribute(k) return self.attr[k] end
function methods:GetVerticalScrollRange() return 12 end
function methods:GetVerticalScroll() return self.scroll end
function methods:SetVerticalScroll(n) self.scroll=n end
function methods:SetFocus() self.focused=true end
function methods:SetPoint(...) self.point={...} end
function methods:GetPoint() return unpack(self.point) end
function methods:GetName() return self.name end
function methods:NumLines() return 0 end
UIParent=CreateFrame("Frame","UIParent")
UISpecialFrames={}
SlashCmdList={}
local tickers={}
C_Timer={NewTicker=function(seconds,fn) tickers[seconds]=fn return {fn=fn} end,After=function(_,fn) fn() end}
local invited,chat={},{}
C_PartyInfo={InviteUnit=function(n) invited[#invited+1]=n end}
C_ChatInfo={SendChatMessage=function(s,kind,_,n) chat[#chat+1]={s,kind,n} end}
local units={player={"Joy","Keys",36}}
UnitFullName=function(u) local v=units[u] if v then return v[1],v[2] end end
UnitName=UnitFullName
UnitClass=function(u) return "Rogue","ROGUE" end
UnitIsAFK=function() return false end
UnitLevel=function(u) return units[u] and units[u][3] end
UnitExists=function(u) return units[u]~=nil end
UnitIsPlayer=UnitExists
CheckInteractDistance=function() return true end
IsInRaid=function() return false end
IsInGroup=function() return false end
IsInGuild=IsInGroup
GetZoneText=function() return "Stormwind City" end
GetRealZoneText=GetZoneText
GetNumSkillLines=function() return 1 end
GetSkillLineInfo=function() return "Lockpicking",false,nil,180,nil,nil,180 end
InCombatLockdown=function() return false end
IsInInstance=InCombatLockdown
GetChannelList=function() return 1,"General",false,2,"Trade",false end
local target,mine,copper,out={}, {}, 0, 0
local function info(list,i) local b=list[i] if b then return b[1],nil,1,nil,nil,b[3] end end
GetTradeTargetItemInfo=function(i) return info(target,i) end
GetTradeTargetItemLink=function(i) return target[i] and target[i][2] end
GetTradePlayerItemInfo=function(i) return info(mine,i) end
GetTradePlayerItemLink=function(i) return mine[i] and mine[i][2] end
GetTargetTradeMoney=function() return copper end
GetPlayerTradeMoney=function() return out end
TradeFrame=CreateFrame("Frame","TradeFrame")
TradeFrameTradeButton=CreateFrame("Button","TradeFrameTradeButton")
TradeRecipientItem7ItemButton=CreateFrame("Button","TradeRecipientItem7ItemButton")
ERR_TRADE_COMPLETE="Trade complete."
for l in io.lines(base.."WootyLockpicking.toc") do
    if l:match("%.lua$") then assert(loadfile(base..l))("WootyLockpicking",A) end
end
local function fire(ev,...) local obj=frames[ev] if obj then obj.scripts.OnEvent(obj,ev,...) end end
local checks=0
local function eq(a,b,msg) assert(a==b,("%s: got %s expected %s"):format(msg,tostring(a),tostring(b))) checks=checks+1 end
local function runSuite(file,...)
    local chunk=assert(loadfile(tests..file))
    local suite=chunk()
    suite(A,eq,...)
end
local function rogueAlerts()
    runSuite("rogue_alerts.lua",fire,advance,chat,invited)
end
if arg[3]=="rogue-alerts" then
    fire("PLAYER_LOGIN")
    rogueAlerts()
    print(checks.." total rogue alert checks passed")
    return
end
local function adTooltips()
    runSuite("ad_tooltips.lua",advance,objects,chat,tickers[1])
end
if arg[3]=="ad-tooltips" then
    fire("PLAYER_LOGIN")
    adTooltips()
    print(checks.." total advertisement tooltip checks passed")
    return
end
if arg[3]=="cleanup" then
    fire("PLAYER_LOGIN")
    runSuite("cleanup.lua",fire,advance,objects,invited,units)
    runSuite("ad_whispers.lua",fire,advance,objects,invited)
    runSuite("customer_requests.lua",fire,advance,invited,units)
    print(checks.." total cleanup checks passed")
    return
end
if arg[3] and arg[3]:match("^login:") then
    local mode=arg[3]:sub(7)
    runSuite("updates.lua",fire,objects,chat,invited,mode)
    if mode=="fresh" then
        runSuite("channels.lua",fire,objects,chat,invited,advance)
    elseif mode=="reload" then
        runSuite("shop_prompts.lua",fire,advance,objects,chat,resizeText)
    elseif mode=="skip" then
        runSuite("afk_ads.lua",fire,advance,objects,chat)
    end
    print(mode.." login checks passed ("..checks..")")
    return
end
-- Start with the two custom adverts and channel settings from a 0.2 installation.
WootyLockpickingDB={autoInvite=true,retries=5,joinChannel=true,channels={OTHER=true,SERVICE=true},raidMark=4,
    messages={ad="Channel ad at %location%",yell="Nearby ad at %location%"},enabled={yell=false}}
WootyLockpickingDB.jobs={{name="Prior Customer"}}
fire("PLAYER_LOGIN")
eq(A.db,WootyLockpickingProfile,"new per-character profile")
eq(A.db~=WootyLockpickingDB,true,"fresh profile is independent")
eq(WootyLockpickingDB.jobs[1].name,"Prior Customer","prior file remains recoverable")
eq(#A.db.jobs,0,"no previous jobs carried over")
eq(A.db.messages.ad==WootyLockpickingDB.messages.ad,false,"clean advert defaults")
eq(A.db.raidMark,1,"initial star")
eq(A.db.markInParty,false,"marker off by default")
eq(A.db.hideHigh,true,"skill filter on by default")
eq(A.db.hideAway,true,"city filter on by default")
eq(A.db.adReplyMinutes,2,"default ad reply window")
eq(A.db.adReplyInvite,nil,"old ad invite setting removed")
eq(A.db.tourDone,true,"first login offered tour")
eq(A.db.afkProtection,true,"AFK enabled")
eq(A.db.soundID,5274,"new profiles default to Auction house bell")
-- Exercise the unfiltered paths below before testing the two toggles.
A.db.hideHigh=false
A.db.hideAway=false
eq(A.db.soundChannel,"Master","existing sound volume route retained")
A.db.enabled.yell=true
eq(A.open,false,"closed at login")
eq(A.db.autoInvite,false,"old profiles require opt-in")
eq(A.db.retries,nil,"old retry setting retired")
A.db.autoInvite=true
for _,tab in ipairs({"targeting","messages","boxes","stats","activity","general"}) do A.Options.Toggle(tab) end
local editFound=false
for _,o in ipairs(objects) do if o.kind=="EditBox" and o.txt==A.db.messages.ask then
    o:SetText("Which boxes, %name%?") o.scripts.OnTextChanged(o,true)
    eq(A.db.messages.ask,o.txt,"live edit") editFound=true
end end
eq(editFound,true,"message editor built")
local c=SlashCmdList.WOOTYLOCKPICKING
c("open")
local function hear(line,name) fire("CHAT_MSG_CHANNEL",line,name,nil,"2. Trade - City",nil,nil,2,2,"Trade") end
hear("LFW opening boxes, tips welcome","Sell Er") hear("LF rogue for ZF","Raid Lead") hear("WTS Steel Lockbox","Box Seller")
eq(#A.order,0,"sales and recruitment excluded")
hear("LF someone to open my [Steel Lockbox]","Mira Stone")
local k=A.identity.Key("Mira Stone")
eq(A.rows[k].box.need,175,"required skill")
eq(#invited,0,"unknown location")
fire("CHAT_MSG_WHISPER","In Ironforge","Mira Stone")
A.invite(A.rows[k],true)
eq(#invited,0,"another city blocked")
fire("CHAT_MSG_WHISPER","In SW","Mira Stone")
eq(invited[1],"Mira Stone","eligible same-city invite")
units.target={"Mira","Stone",42}
fire("PLAYER_TARGET_CHANGED")
eq(A.rows[k].level,42,"known customer level")
local cast=WootyLockpickingPick
local steel={"Steel Lockbox","|Hitem:4637|h[Steel Lockbox]|h"}
local function trade(who,surname)
    target={} mine={} copper=0 out=0
    units.NPC={who or "Mira",surname or "Stone",42}
    fire("TRADE_SHOW")
end
local function pick(box)
    target[7]=box or steel fire("TRADE_TARGET_ITEM_CHANGED",7)
    eq(cast.attr.type1,"macro","pick action ready")
    cast.scripts.PreClick(cast)
    fire("UNIT_SPELLCAST_SUCCEEDED","player","cast1",1804)
    eq(cast.attr.clickbutton1,TradeFrameTradeButton,"second click accepts")
    eq(cast.caption.txt,"Complete trade","right button becomes Complete trade after unlock")
end
local function finish(reverse)
    fire("TRADE_ACCEPT_UPDATE",1,1)
    if reverse then fire("TRADE_CLOSED") end
    fire("UI_INFO_MESSAGE",123,ERR_TRADE_COMPLETE)
    if not reverse then fire("TRADE_CLOSED") end
    fire("UI_INFO_MESSAGE",123,ERR_TRADE_COMPLETE)
end
trade()
eq(WootyLockpickingTrade.point[1],"BOTTOMLEFT","trade helper anchors by the trade window's bottom")
eq(WootyLockpickingTrade.point[3],"BOTTOMRIGHT","trade helper sits alongside trade window bottom")
target[1]=steel fire("TRADE_TARGET_ITEM_CHANGED",1)
eq(cast.enabled,false,"wrong slot disables pick")
local wrong
for _,f in ipairs(objects) do if f.txt=="Ask to move box" then wrong=f end end
eq(wrong:IsShown(),true,"move button appears for a box in the wrong slot")
wrong.scripts.OnClick(wrong)
eq(chat[#chat][3],"Mira Stone","wrong-slot whisper recipient")
target[1]=nil
pick()
eq(wrong:IsShown(),false,"move button hides when no correction is needed")
fire("TRADE_CLOSED")
eq(#A.db.jobs,0,"cancellation after cast")
trade("Hazel")
target[7]={"Mithril Lockbox","|Hitem:5758|h[Mithril Lockbox]|h"} fire("TRADE_TARGET_ITEM_CHANGED",7)
eq(wrong:IsShown(),true,"secondary button appears for a box above skill")
eq(wrong.txt,"Box above skill","high-skill button is clearly labeled")
eq(cast.enabled,false,"over-level box cannot be unlocked")
wrong.scripts.OnClick(wrong)
eq(chat[#chat][3],"Hazel Stone","high-skill message goes to customer")
fire("TRADE_CLOSED")
trade() pick() copper=120 fire("TRADE_MONEY_CHANGED") finish(false)
eq(#A.db.jobs,1,"new job recorded once")
eq(A.db.jobs[1].tip,120,"tip in copper")
eq(A.db.jobs[1].boxes,1,"one box")
eq(A.db.jobs[1].level,42,"recorded customer level")
at=at+290 trade() pick() finish(true)
eq(A.db.jobs[1].boxes,2,"second box within five minutes")
at=at+300 trade() copper=10000 fire("TRADE_MONEY_CHANGED") finish(true)
eq(A.db.jobs[1].tip,10120,"follow-up tip on rolling exact boundary")
eq(#A.db.jobs[1].trades,3,"three trades, one job")
local n=#chat
A.thank(A.db.jobs[1]) A.thank(A.db.jobs[1])
eq(#chat,n+1,"one manual thank-you")
trade("Other") copper=5000 fire("TRADE_MONEY_CHANGED") finish(true)
eq(#A.db.jobs,1,"other customer's money excluded")
trade() target[1]={"Linen Cloth","item:2589"} copper=500 fire("TRADE_TARGET_ITEM_CHANGED",1) finish(false)
eq(A.db.jobs[1].tip,10120,"crafting sale excluded")
at=at+301 trade() copper=500 fire("TRADE_MONEY_CHANGED") finish(false)
eq(A.db.jobs[1].tip,10120,"late tip outside window")
trade() pick() finish(true)
eq(#A.db.jobs,2,"new visit after five minutes")
local first=A.db.jobs[1]
eq(first.trades[2].box.need,175,"box requirements saved for each trade")
local csv,rows=A.exportTable("sales") eq(rows,2,"one sales row per visit")
eq(#first.trades+#A.db.jobs[2].trades,4,"all underlying trades retained")
assert(csv:find("tip_copper",1,true) and csv:find("Steel Lockbox",1,true)); checks=checks+1
local saved=A.db
A.session={} A.init(saved)
local today,b,j=A.totals("today",at)
eq(today,10120,"today survives reload") eq(j,2,"today counts visits") eq(b,3,"daily box count")
eq(A.totals("session",at),0,"session resets")
at=at+86400
eq(A.totals("today",at),0,"calendar rollover")
eq(A.totals("all",at),10120,"lifetime history")
local options={}
MenuUtil={CreateContextMenu=function(_,builder)
    builder(nil,{CreateTitle=function() end,CreateButton=function(_,name,fn) options[name]=fn end})
end}
local before=#chat
A.adMenu() eq(#chat,before,"AD opens menu without sending")
options["2. Trade"]() eq(chat[#chat][2],"CHANNEL","Trade destination") eq(chat[#chat][3],2,"Trade channel number")
options.Yell() eq(chat[#chat][2],"YELL","Yell destination")
assert(chat[#chat][1]~=chat[#chat-1][1]); checks=checks+1
print(checks.." behavior checks passed; six options pages opened")
local beforeEdge=checks
-- Identity/ordering, known vs unknown rank, buyer vs seller, and exact city.
for _,m in ipairs({"I can open boxes in Stormwind","WTS [Steel Lockbox]","WTB [Steel Lockbox]","LF rogue for ZF","Rogue for hire, opening your boxes"}) do
    eq(A.match(m,"TRADE"),false,m)
end
for _,m in ipairs({"WTB someone to unlock my Mithril Lockbox","Can you pick my box?","LF rogue to open 3 boxes","open box","any unlockers for my lockbox?"}) do
    eq(A.match(m,"TRADE"),true,m)
end
A.db.extra="safecracking" A.db.buy="any takers"
eq(A.match("safecracking, any takers","TRADE"),true,"custom keywords")
A.db.ban="guild run" eq(A.match("guild run needs a lockpick?","TRADE"),false,"ban words")
A.db.extra="" A.db.buy="" A.db.ban=""
local count=#invited
hear("Need Mithril Lockbox opened in SW","Mira Iron")
eq(#invited,count,"box above skill blocks invite")
eq(A.rows[A.identity.Key("Mira Iron")].box.need,225,"225 requirement")
hear("Need Steel Lockbox opened in Ironforge","Mira Slate")
eq(#invited,count,"remote customer blocked")
c("block Mira Slate")
eq(A.rows[A.identity.Key("Mira Slate")],nil,"removed by block")
fire("CHAT_MSG_WHISPER","Steel Lockbox in SW","Mira Slate")
eq(A.rows[A.identity.Key("Mira Slate")],nil,"blocked whisper ignored")
c("unblock Mira Slate")
-- Recover a full name and level through a click-initiated WHO lookup.
hear("LF rogue to open my box","Arden Moss")
local ar=A.rows[A.identity.Key("Arden Moss")]
local whoCalls=0
C_FriendList={SendWho=function(query) assert(query:find("Arden Moss")) whoCalls=whoCalls+1 end,
    GetNumWhoResults=function() return 1 end,
    GetWhoInfo=function() return {fullName="Arden Moss",level=54,area="Stormwind City",filename="MAGE"} end}
A.invite(ar,true)
eq(whoCalls,1,"manual lookup for unknown city")
fire("WHO_LIST_UPDATE") eq(ar.level,54,"who-list level")
eq(invited[#invited],"Arden Moss","same city lookup invites")
local ticketCount=#invited
do
    local sent=#chat
    fire("CHAT_MSG_SYSTEM","Arden Moss is already in a group.")
    fire("CHAT_MSG_SYSTEM","Arden Moss is already in a party.")
    eq(ar.status,"Already grouped","group status")
    eq(#chat,sent+1,"one group whisper")
    eq(chat[#chat][2],"WHISPER","group message kept private")
    at=at+29 A.tick() eq(#invited,ticketCount,"no resend at 29s")
    at=at+1 A.tick() eq(#invited,ticketCount,"no resend at 30s")
    at=at+31 A.tick() eq(#invited,ticketCount,"no resend after 60s")
end
-- The job can survive a reload, and two same-first-name customers remain distinct.
at=at+400
trade("Elin") pick() finish(false)
local id=A.db.jobs[#A.db.jobs].id
A.init(A.db) A.session={}
at=at+42 trade("Elin") copper=200 fire("TRADE_MONEY_CHANGED") finish(true)
eq(A.db.jobs[id].tip,200,"late tip after reload")
trade("Elin") pick() copper=100 target[3]={"Linen Cloth","item:2589"} fire("TRADE_MONEY_CHANGED") finish(false)
eq(A.db.jobs[id].tip,200,"mixed goods excluded from gold") eq(A.db.jobs[id].boxes,2,"mixed trade still counts the picked box")
trade("Elin") target[7]={"Sword","item:111"} copper=100 fire("TRADE_TARGET_ITEM_CHANGED",7) finish(false)
eq(A.db.jobs[id].tip,200,"non-box service excluded")
trade("Elin")
copper=1 fire("TRADE_MONEY_CHANGED")
eq(cast.attr.clickbutton1,TradeFrameTradeButton,"incoming money-only tip ready")
out=50000 fire("TRADE_MONEY_CHANGED")
eq(cast.attr.clickbutton1,nil,"outgoing money disarms the tip action")
eq(cast.enabled,false,"exchange cannot be accepted as a follow-up tip")
eq(WootyLockpickingTrade.state.txt:find("Follow-up tip",1,true),nil,"no misleading tip label")
finish(false)
eq(A.db.jobs[id].tip,200,"exchange stays out of the ledger")
do
    local oldSpell,calls=C_Spell,0
    C_Spell={GetSpellName=function() calls=calls+1 return "Other" end}
    for i=1,100 do fire("UNIT_SPELLCAST_SUCCEEDED","party1","unrelated",1234) end
    eq(calls,0,"unrelated party casts need no spell lookups")
    C_Spell=oldSpell
end
trade("Elin") target[7]=steel fire("TRADE_TARGET_ITEM_CHANGED",7)
cast.scripts.PreClick(cast)
fire("UNIT_SPELLCAST_INTERRUPTED","player","failed",1804)
eq(A.trade.armed,nil,"interrupted pick disarmed")
target[7]=nil fire("TRADE_TARGET_ITEM_CHANGED",7) fire("TRADE_CLOSED")
-- Visit spans midnight. Each date gets its own actual trade/tip amounts.
at=os.time({year=2026,month=12,day=14,hour=23,min=59,sec=50})
trade("Mira") pick() copper=10 fire("TRADE_MONEY_CHANGED") finish(false)
at=at+20 trade("Mira") copper=50 fire("TRADE_MONEY_CHANGED") finish(false)
local todayMoney,todayBoxes,todayJobs=A.totals("today",at)
eq(todayMoney,50,"only today's received money")
eq(todayBoxes,0,"yesterday's box stays on yesterday")
eq(todayJobs,1,"ongoing visit touched today")
-- A later tip unlocks the richer thank-you, still exactly once for this amount.
local receipt=A.lastReceipt
local sends=#chat
A.thank(receipt)
at=at+5 trade("Mira") copper=123 fire("TRADE_MONEY_CHANGED") finish(false)
A.thank(receipt) A.thank(receipt)
eq(#chat,sends+2,"one new thank after added tip")
-- Replacing the customer's box erases proof of the previous pick.
trade("Mira") pick() target[7]={"Iron Lockbox","item:4634"} fire("TRADE_TARGET_ITEM_CHANGED",7)
eq(cast.attr.type1,"macro","replacement must be picked again")
eq(A.trade.picked,false,"replacement clears prior pick")
fire("TRADE_CLOSED")
-- Two simultaneous customers have independent rolling windows.
at=at+500
trade("Pine") pick() finish(true)
local pine=A.lastReceipt
trade("Oak") pick() finish(false)
local oak=A.lastReceipt
at=at+180 trade("Pine") copper=111 fire("TRADE_MONEY_CHANGED") finish(true)
eq(A.lastReceipt.id,pine.id,"tip attached to earlier customer's open job")
eq(oak.tip,0,"other customer's total unaffected")
A.init(A.db) eq(A.lastReceipt.id,pine.id,"last receipt after interleaved jobs and reload")
-- FIFO waitlist and removal of the retired service channel.
for k in pairs(A.rows) do A.dismiss(k) end
A.db.autoInvite=true
local grouped=true
IsInGroup=function() return grouped end
GetNumGroupMembers=function() return grouped and 5 or 0 end
GetNumSubgroupMembers=function() return 0 end
local nInvited=#invited
hear("LF rogue to open my Iron Lockbox in SW","Cedar Field")
hear("LF rogue to open my Iron Lockbox in SW","Willow Field")
eq(A.rows[A.identity.Key("Cedar Field")].waiting,true,"party-full waitlist")
eq(#invited,nInvited,"no invite during full party")
grouped=false
A.tick() eq(invited[#invited],"Cedar Field","oldest waiting customer first")
A.tick() eq(invited[#invited],"Willow Field","second waiting customer next")
A.db.cityAliases="sh = Stormwind City"
hear("LF rogue to open my Iron Lockbox in SH","Misty Field")
eq(invited[#invited],"Misty Field","custom city alias")
eq(A.source("CHAT_MSG_CHANNEL","WootyLockpicking",0),nil,"retired service channel ignored")
do
-- 0.2 client integration: board rendering, modern skill API, and personal loot.
local initialChecks=checks
local timers={}
C_Timer.NewTicker=function(seconds,fn) timers[seconds]=fn return {fn=fn} end
function methods:SetTexture(t) self.texture=t end
function methods:SetShown(v) self.shown=v end
C_Item={GetItemIconByID=function(id) return id+100 end}
for customer in pairs(A.rows) do A.dismiss(customer) end
A.setOpen(true)
A.db.autoInvite=false
local soundEvents={}
PlaySound=function(id) soundEvents[#soundEvents+1]=id return true end
PlaySoundFile=PlaySound
local function boardRows()
    local list={}
    for _,o in ipairs(objects) do
        if o.original and o:IsShown() and o.data then list[#list+1]=o end
    end
    return list
end
hear("Please open my Steel Lockbox","Older One")
at=at+1
hear("Please open my Iron Lockbox","Newer Two")
local board=boardRows()
eq(board[1].data.name,"Newer Two","newest request card first")
eq(board[1].icon.texture,4734,"linked box uses actual item icon")
local start=A.rows[A.identity.Key("Older One")].request.at
fire("CHAT_MSG_WHISPER","Meet me by the bank","Older One")
board=boardRows()
eq(board[1].data.name,"Older One","reply moves existing card to top")
eq(board[1].original.txt,"Please open my Steel Lockbox","original text on row")
assert(board[1].reply.txt:find("Meet me by the bank",1,true)); checks=checks+1
eq(#soundEvents,2,"reply produces no extra request sound")
at=start+59; A.refresh(); eq(board[1].age.txt,"59s","first minute in seconds")
at=start+60; A.refresh(); eq(board[1].age.txt,"1m","minutes from original request")
WootyLockpickingBar.gear.scripts.OnClick(nil,"RightButton")
eq(WootyLockpickingBar:IsShown(),false,"gear hides bar")
eq(A.open,true,"hidden bar keeps listening")
c("bar"); eq(WootyLockpickingBar:IsShown(),true,"slash command restores bar")
local rank=191
C_SkillInfo={GetSkillLineInfoByID=function(id) if id==633 then return {rank=rank,maxRank=225} end end}
eq(A.skill(),191,"Forever skill API wins over classic globals")
rank=192; fire("SKILL_LINES_CHANGED")
assert(A.bar.skill.txt:find("192/225",1,true)); checks=checks+1
local pane
ToggleCharacter=function(name) pane=name end
local selected
local toggle=A.Options.Toggle
A.Options.Toggle=function(tab) selected=tab; toggle(tab) end
A.bar.skill.scripts.OnClick()
eq(pane,nil,"no character Skills panel")
eq(selected,"boxes","skill opens Lockboxes")
eq(WootyLockpickingOptions:IsShown(),true,"settings visible after skill click")
A.bar.gold.scripts.OnClick()
eq(selected,"stats","gold opens Stats")
eq(WootyLockpickingOptions:IsShown(),true,"settings remains visible between direct clicks")
A.Options.Toggle=toggle
soundEvents={}; for _=1,5 do A.playAlert("goblin",true) end
eq(table.concat(soundEvents,","),"550785,550781,550778,550773,550785","greetings cycle deterministically")
A.playAlert(12889,true); eq(soundEvents[#soundEvents],12889,"timer bell preview")
A.playAlert(3081,true); eq(soundEvents[#soundEvents],3081,"whisper preview")
A.playAlert("wooty",true); assert(soundEvents[#soundEvents]:find("wooty%-woot%.mp3")); checks=checks+1

local baglist={
    {name="Iron Lockbox",id=4634,guid="Item-1-1",locked=false},
    {name="Steel Lockbox",id=4637,guid="Item-1-2",locked=true},
    {name="Mithril Lockbox",id=5758,guid="Item-1-3",locked=true}}
NUM_BAG_SLOTS=0
C_Container={
    GetContainerNumSlots=function() return #baglist end,
    GetContainerItemLink=function(_,slot)
        local b=baglist[slot]
        return ("|Hitem:%d|h[%s]|h"):format(b.id,b.name)
    end}
ItemLocation={CreateFromBagAndSlot=function(_,_,s) return s end}
C_Item.GetItemGUID=function(s) return baglist[s].guid end
function methods:SetBagItem(_,s) self.slot=s end
function methods:NumLines() return self.slot and 3 or 0 end
WootyLockpickingBagTipTextLeft2={GetText=function()
    return baglist[WootyLockpickingBagTip.slot].locked and "Locked" or "Container"
end}
A.bags()
local bagButton=WootyLockpickingBags
eq(bagButton.nextBox.slot,2,"skip already-open box to pick eligible later slot")
eq(bagButton.caption.txt,"Unlock (1)","first phase")
bagButton.scripts.PreClick(bagButton,"LeftButton",false)
fire("UNIT_SPELLCAST_SENT","player","Steel Lockbox","bagcast",1804)
fire("UNIT_SPELLCAST_SUCCEEDED","player","bagcast",1804)
baglist[2].locked=false
fire("BAG_UPDATE_DELAYED")
eq(#A.db.personalBoxes,1,"spell success plus changed bag state count one unlock")
eq(A.db.personalBoxes[1].opened,nil,"unlock does not imply open")
eq(bagButton.caption.txt,"Open (2)","switch after all eligible locks")
eq(bagButton.nextBox.slot,1,"higher rank box does not block opening")
local loot={}
local function part(i) return loot[i] end
GetNumLootItems=function() return #loot end
GetLootSlotInfo=function(i) local l=part(i); return 1,l.name,l.qty,nil,nil,false,nil,nil,nil,l.coin==true end
GetLootSlotType=function(i) return part(i).coin and 2 or 1 end
GetLootSourceInfo=function(i) return part(i).guid,part(i).qty end
GetLootSlotLink=function(i) local l=part(i); return l.id and ("item:"..l.id) end
local guid
UnitGUID=function(u) if u=="npc" then return guid end end
local function clearAll()
    for i=1,#loot do fire("LOOT_SLOT_CLEARED",i) end
    fire("LOOT_CLOSED")
end
local function lootOpen()
    fire("LOOT_READY"); fire("LOOT_OPENED")
end
local function item(name,id,qty,source)
    return {name=name,id=id,qty=qty,guid=source}
end
loot={item("Flash Powder",5140,3,"Item-1-2"),item("Linen Cloth",2589,2,"Item-1-2"),
    {name="1 Gold\n2 Silver\n5 Copper",coin=true,qty=0,guid="Item-1-2"}}
local customerJobs=#A.db.jobs
lootOpen(); fire("LOOT_SLOT_CLEARED",1); fire("LOOT_SLOT_CLEARED",1); fire("LOOT_CLOSED")
local own=A.db.personalBoxes[1]
eq(own.items["5140"].qty,3,"only cleared bag loot credited once")
eq(own.items["2589"],nil,"uncollected item left out")
eq(own.copper,0,"uncollected coin left out")
eq(own.fullyLooted,false,"observed partial loot state")
loot={loot[2],loot[3]}; lootOpen(); clearAll()
eq(#A.db.personalBoxes,1,"partial bag reopened, one container")
eq(own.items["2589"].qty,2,"non-rogue item kept")
eq(own.copper,10205,"bag money is actual copper")
eq(own.fullyLooted,true,"complete after reopening a partial bag")
guid="GameObject-0-1-2-3-179492-abc"
fire("UNIT_SPELLCAST_SENT","player","Dented Footlocker","worldcast",1804)
fire("UNIT_SPELLCAST_SUCCEEDED","player","worldcast",1804)
loot={item("Healing Potion",929,1,guid)}
lootOpen(); clearAll()
local world=A.db.personalBoxes[2]
eq(world.kind,"World","world container type")
eq(world.name,"Dented Footlocker","world name from object ID")
assert(world.opened and world.unlocked); checks=checks+1
eq(world.items["929"].qty,1,"world container actual loot")
eq(#A.db.jobs,customerJobs,"own boxes leave customer jobs alone")
guid=nil
for _,name in ipairs({"Practice Lockbox","Locked Door"}) do
    fire("UNIT_SPELLCAST_SENT","player",name,name,1804)
    fire("UNIT_SPELLCAST_SUCCEEDED","player",name,1804)
    loot={item("Junk",99,1,"Creature-0-1-2-3-100-abc")}; lootOpen(); clearAll()
end
eq(#A.db.personalBoxes,2,"practice, doors and corpses excluded")

-- A stale hovered footlocker cannot turn an explicit door cast into a personal pick.
guid="GameObject-0-1-2-3-179489-water"
local beforeWater=#A.db.personalBoxes
fire("UNIT_SPELLCAST_SENT","player","Locked Door","doorNearBox",1804)
fire("UNIT_SPELLCAST_SUCCEEDED","player","doorNearBox",1804)
eq(#A.db.personalBoxes,beforeWater,"door ignored with nearby footlocker GUID")
A.Options.Toggle("stats")
for _,btn in ipairs(objects) do if btn.kind=="Button" and btn.txt=="My Boxes" then btn.scripts.OnClick(btn) end end
fire("UNIT_SPELLCAST_SENT","player","Waterlogged Footlocker","waterPick",1804)
fire("UNIT_SPELLCAST_SUCCEEDED","player","waterPick",1804)
loot={{name="1 Gold 2 Silver",coin=true,qty=0,guid=guid}}
lootOpen(); clearAll()
eq(#A.db.personalBoxes,beforeWater+1,"world cast and loot have one Waterlogged record")
local water=A.db.personalBoxes[#A.db.personalBoxes]
eq(water.name,"Waterlogged Footlocker","observed Waterlogged variant")
eq(water.copper,10200,"confirmed footlocker money")
local displayed=false
for _,widget in ipairs(objects) do
    if widget.kind=="FontString" and widget.txt:find("Waterlogged Footlocker   1 unlocked · 1 opened · 1g 2s looted",1,true) then displayed=true end
end
eq(displayed,true,"My boxes updates on the actual coin event")
-- World group loot must belong to this player.
IsInGroup=function() return true end
guid="GameObject-0-1-2-3-179498-second"
loot={item("Flash Powder",5140,4,guid),{name="20 Silver",coin=true,qty=0,guid=guid}}
lootOpen(); fire("CHAT_MSG_LOOT","Friend receives loot: |Hitem:5140|h[Flash Powder]|hx4.")
fire("LOOT_SLOT_CLEARED",1)
local groupedRow=A.db.personalBoxes[#A.db.personalBoxes]
eq(groupedRow.items["5140"],nil,"other player's loot excluded")
fire("CHAT_MSG_MONEY","Your share of the loot is 10 Silver.")
fire("LOOT_SLOT_CLEARED",2); fire("LOOT_CLOSED")
eq(groupedRow.copper,1000,"group share, not whole group's money")
eq(groupedRow.fullyLooted,nil,"group completion is uncertain")
local pcsv,n=A.exportTable("personal_loot")
eq(n,5,"five item stacks or coin-only boxes")
assert(pcsv:find("Linen Cloth",1,true) and pcsv:find("Dented Footlocker",1,true)); checks=checks+1
A.Options.Toggle("stats")
local nBefore=#A.db.personalBoxes; A.init(A.db)
eq(#A.db.personalBoxes,nBefore,"history survives upgrade/reload")
IsInGroup=function() return false end
-- A fished chest and a partially looted footlocker remain personal across
-- repeated loot notifications. Missing source data never inherits a prior box.
do
    local before=#A.db.personalBoxes
    guid="GameObject-0-1-2-3-179491-reopened"
    fire("UNIT_SPELLCAST_SENT","player","Waterlogged Footlocker","reopened",1804)
    fire("UNIT_SPELLCAST_SUCCEEDED","player","reopened",1804)
    fire("UNIT_SPELLCAST_SUCCEEDED","player","reopened",1804)
    loot={item("Flash Powder",5140,2,guid),{name="20 Copper",coin=true,qty=0,guid=guid}}
    lootOpen(); fire("LOOT_SLOT_CLEARED",1);fire("LOOT_CLOSED")
    local foot=A.db.personalBoxes[before+1]
    eq(foot.fullyLooted,false,"partial footlocker")
    loot={loot[2]};lootOpen();clearAll()
    eq(#A.db.personalBoxes,before+1,"footlocker reopened once")
    eq(foot.copper,20,"remaining coin once")
    eq(foot.fullyLooted,true,"reopened footlocker now complete")
    guid=nil
    baglist[4]={name="Sturdy Locked Chest",id=6355,guid="Item-1-fish",locked=true}
    A.bags()
    fire("UNIT_SPELLCAST_SENT","player","Sturdy Locked Chest","fishCast",1804)
    fire("UNIT_SPELLCAST_SUCCEEDED","player","fishCast",1804)
    baglist[4].locked=false
    A.bags()
    loot={item("Linen Cloth",2589,1,"Item-1-fish")};lootOpen();clearAll()
    eq(#A.db.personalBoxes,before+2,"one fishing chest")
    local fish=A.db.personalBoxes[before+2]
    eq(fish.id,6355,"fishing chest kept as bag item")
    eq(fish.unlocked~=nil and fish.opened~=nil,true,"fish chest both actions")
    local oldSource=GetLootSourceInfo
    GetLootSourceInfo=function() end
    loot={{name="1 Gold",qty=0,coin=true}}
    lootOpen();clearAll()
    eq(fish.copper,0,"unidentified coin ignored")
    GetLootSourceInfo=oldSource
    baglist[4]=nil
end
do
    local oldBags,oldGUID,oldLoot=baglist,guid,loot
    guid=nil
    runSuite("bag_open.lua",fire,bagButton,
        function(t) baglist=t end,function(t) loot=t end)
    baglist,guid,loot=oldBags,oldGUID,oldLoot
    A.bags()
end
-- Thank hides the receipt while the five-minute session continues.
trade("Maple"); pick(); finish(true)
local j=A.lastReceipt
eq(WootyLockpickingReceipt:IsShown(),true,"confirmed job opens a receipt")
A.thank(j)
eq(WootyLockpickingReceipt:IsShown(),false,"Thank hides the receipt")
A.bar.last.scripts.OnClick()
eq(WootyLockpickingReceipt:IsShown(),true,"Last Job restores the receipt")
eq(WootyLockpickingReceipt.thank.txt,"Thanked","successful thank-you changes its label")
eq(WootyLockpickingReceipt.thank.enabled,false,"successful thank-you disables its button")
at=at+300; trade("Maple"); copper=335; fire("TRADE_MONEY_CHANGED"); finish(false)
eq(A.lastReceipt.id,j.id,"tip merges exactly five minutes after Thank")
eq(j.tip,335,"later tip retained")
local x
for _,o in ipairs(objects) do if o.parent==WootyLockpickingReceipt and o.txt=="x" then x=o end end
local speech=#chat
x.scripts.OnClick()
eq(#chat,speech,"X does not send a message")
eq(WootyLockpickingReceipt:IsShown(),false,"X dismisses receipt")
at=at+300; trade("Maple"); pick(); finish(false)
eq(A.lastReceipt.id,j.id,"X leaves job open for five-minute continuation")
eq(A.lastReceipt.boxes,2,"correct box count after both dismissal modes")
-- Regular loot without a recognized container does not open a personal record.
local before=#A.db.personalBoxes
guid=nil
loot={item("Copper Ore",2770,2,"GameObject-0-1-2-3-1731-node")}
lootOpen(); clearAll()
eq(#A.db.personalBoxes,before,"ore vein not a box")
assert(A.personalReport():find("Steel Lockbox %(Bag%)") and A.personalReport():find("By container")); checks=checks+1
-- Verify the passive friend path without a blocking /who.
C_FriendList.GetNumFriends=function() return 1 end
C_FriendList.GetFriendInfoByIndex=function() return {name="Rook Vale",area="Ironforge",level=52,connected=true} end
hear("LF someone to open my lockbox","Rook Vale")
local r=A.rows[A.identity.Key("Rook Vale")]
eq(r.level,52,"known friend's level filled on arrival")
eq(r.zone,"Ironforge","known friend's city filled on arrival")

print((checks-initialChecks).." version 0.2 assertions passed")
end
-- 0.3: exercise the UI and the same event handlers the client uses.
do
local function findLabel(text)
    for _,o in ipairs(objects) do
        if o.kind=="FontString" and o.txt==text and o.parent.scripts.OnClick then return o end
    end
    error("Missing label: "..text)
end
local function clickSetting(text)
    local button=findLabel(text).parent
    button.scripts.OnClick(button)
end
local function clearBoard()
    for key in pairs(A.rows) do A.dismiss(key) end
end
local function card(name)
    for _,o in ipairs(objects) do
        if o.ask and o.original and o.data and o:IsShown() and o.data.name==name then return o end
    end
end
local function visibleCount(n) eq(A.bar.queue.txt,"Hide Jobs ("..n..")","visible queued requests") end
local rank=180
C_SkillInfo={GetSkillLineInfoByID=function() if rank then return {rank=rank,maxRank=225} end end}
GetNumSkillLines=function() return 0 end
C_FriendList={}
units.target=nil
units.mouseover=nil
IsInGuild=function() return true end
IsInGroup=function() return false end
GetChannelList=function() return 2,"Trade",false,3,"WootyLockpicking",false,4,"WootyPortals",false end
A.setOpen(true)
A.db.autoInvite=true
clearBoard()
C_Timer.After=function() end -- keep the current toast on screen for these checks
local sounds={}
PlaySound=function(id,channel) sounds[#sounds+1]={id,channel}; return true end
PlaySoundFile=PlaySound
A.Options.Toggle("general")
runSuite("settings.lua",clickSetting,findLabel,objects)
clickSetting("Gold looted")
eq(A.db.soundID,287276,"saved Forever large coin sound")
eq(sounds[#sounds][1],287276,"gold looted preview")
do
    local channel,note
    for _,o in ipairs(objects) do
        if o.txt=="Advert sound channel" then channel=o.parent end
        if o.txt=="When All Rogues is selected, rogues outside your current zone play at approximately 50% of the selected volume." then note=o end
    end
    eq(note and note.wrap,true,"rogue volume note wraps")
    eq(note.parent.point[5],channel.point[5]-channel.h-6,"volume note directly below channel")
    eq(note.parent.measure(260)>note.parent.measure(channel.w),true,"space for wrapped text")
    local before=#sounds
    clickSetting("Local Only")
    eq(note:IsVisible(),true,"volume note visible for Local Only")
    eq(#sounds,before+1,"local detection previews sound")
    eq(sounds[#sounds][1],3325,"Stealth preview")
    clickSetting("All Rogues")
    eq(note:IsVisible(),true,"volume note visible for All Rogues")
    eq(#sounds,before+2,"all rogues preview")
    for _,o in ipairs(objects) do
        if o.value=="Master" and o.parent==channel then o.scripts.OnClick(o) end
    end
    eq(#sounds,before+3,"advert channel click plays once")
    eq(sounds[#sounds][2],"Master","new advert channel used")
    for _,o in ipairs(objects) do
        if o.value=="off" and o.label and o.label.txt=="Off" then o.scripts.OnClick(o) end
    end
    eq(#sounds,before+3,"off does not preview")
    eq(A.db.rogueSound,"off","advert alerts off")
    eq(note:IsVisible(),true,"volume note visible when off")
end
clickSetting("Pearl pickup")
eq(A.db.soundID,1221,"saves Pearl pickup")
eq(sounds[#sounds][1],1221,"Forever PickUpGems preview")
eq(sounds[#sounds][2],A.db.soundChannel,"pickup sound follows selected mixer")
local originalPlay=PlaySound
PlaySound=function() return false end
A.playAlert(1221,true)
eq(sounds[#sounds][1],567568,"native pearl file fallback for missing kit")
eq(sounds[#sounds][2],A.db.soundChannel,"fallback volume channel")
PlaySound=originalPlay
-- Several pages have labels named Whisper. Select the actual alert by its value.
for _,o in ipairs(objects) do if o.value==3081 then o.scripts.OnClick(o) end end
for _,option in ipairs(A.soundChannels) do
    local before=#sounds
    clickSetting(option[2])
    eq(#sounds,before+1,"changing volume previews one alert")
    eq(sounds[#sounds][1],3081,"preview uses current alert")
    eq(sounds[#sounds][2],option[1],"preview goes to selected game channel")
end
A.playAlert("wooty",true); eq(sounds[#sounds][2],"Dialog","MP3 routed to Dialog")
A.playAlert("goblin",true); eq(sounds[#sounds][2],"Dialog","goblin file routed to Dialog")
local mark=0
GetRaidTargetIndex=function() return mark end
SetRaidTarget=function() error("The client protects this API") end
-- Only the mock client executes a native marker, after a click.
local function clickMarker(button)
    button.scripts.PreClick(button,"LeftButton",false)
    eq(button.attr.type1,"raidtarget","secure action")
    eq(button.attr.unit,"player","only self")
    if button.attr.action=="set" then mark=button.attr.marker
    elseif button.attr.action=="clear" then mark=0 end
    button.scripts.PostClick(button,"LeftButton",false)
    fire("RAID_TARGET_UPDATE")
end
IsInGroup=function() return true end
clickSetting("Enable the Mark myself button")
clickSetting("Skull")
eq(mark,0,"selecting icon only prepares mark")
eq(A.bar.marker:IsShown(),true,"show pending marker")
clickMarker(A.bar.marker)
eq(mark,8,"native click places skull")
eq(A.bar.marker:IsShown(),false,"confirmation restores title")
local function checkedMarkerCount()
    local n=0
    for _,o in ipairs(objects) do if o.kind=="CheckButton" and o.checked then n=n+1 end end
    return n
end
eq(checkedMarkerCount(),1,"marker choices are mutually exclusive")
clickSetting("Enable the Mark myself button")
eq(A.bar.clearMarker:IsShown(),true,"can clear own marker")
clickMarker(A.bar.clearMarker)
eq(mark,0,"clear marker clicked")
mark=2; A.applyMarker(); eq(mark,2,"unrelated marker preserved")
mark=0
A.setOpen(false)
clickSetting("Star");eq(mark,0,"party marking opt-in")
clickSetting("Enable the Mark myself button")
clickMarker(A.bar.marker)
eq(mark,1,"party marking with shop closed")
mark=0;fire("GROUP_ROSTER_UPDATE")
eq(mark,0,"party transition prepares click")
clickMarker(A.bar.marker)
eq(mark,1,"join party can apply selected icon")
clickSetting("Enable the Mark myself button")
clickMarker(A.bar.clearMarker)
eq(mark,0,"can clear after disabling setting")
A.setOpen(true)
IsInGroup=function() return false end
A.Options.Toggle("targeting")
clickSetting("Guild")
fire("CHAT_MSG_GUILD","LF someone to open my box","Guild Buyer")
eq(card("Guild Buyer").data.source,"GUILD","real guild chat enters board")
clickSetting("Guild")
fire("CHAT_MSG_GUILD","LF someone to open my box","Another Buyer")
eq(card("Another Buyer"),nil,"guild listening switches off")
eq(A.source("CHAT_MSG_CHANNEL","MyTradeClub",0),nil,"unrelated channel ignored")
A.db.adChannels.SAY=true
A.db.adChannels.GUILD=true
options={}; A.adMenu()
local n=#chat
options.Say(); options.Yell(); options.Guild()
eq(chat[n+1][1],chat[n+2][1],"Say and Yell use identical template")
eq(chat[n+1][2],"SAY","Say still posts to Say")
eq(chat[n+3][1],A.expand("ad"),"Guild uses channel advert")
eq(options["3. WootyLockpicking"],nil,"retired channel absent from ad menu")
eq(options["4. WootyPortals"],nil,"portal channel absent from ad menu")
A.db.enabled.yell=false; n=#chat; options.Say(); options.Yell()
eq(#chat,n,"one nearby switch disables Say and Yell")
A.db.enabled.yell=true
clearBoard()
clickSetting("Hide requests above my Lockpicking skill")
clickSetting("Ignore customers known to be in another city")
local startRequests=#A.db.requests
local alerts,invites=#sounds,#invited
hear("LF rogue to open Reinforced Steel Lockbox in SW","High Customer")
hear("Please pick my Iron Lockbox in Ironforge","Away Customer")
visibleCount(0)
eq(#sounds,alerts,"filtered requests are silent")
eq(#invited,invites,"filtered requests are never invited")
eq(WootyLockpickingRequest:IsShown(),false,"filtered requests have no popup")
eq(#A.db.requests,startRequests+2,"both filtered requests preserved in demand")
local exported=A.exportTable("requests")
assert(not exported:find("High Customer",1,true) and exported:find("Above skill",1,true) and exported:find("Elsewhere",1,true)); checks=checks+1
hear("Please open my 3 boxes","Unknown Customer")
visibleCount(1)
eq(card("Unknown Customer").ask:IsShown(),true,"quantity by itself still offers Ask boxes")
eq(WootyLockpickingRequest.ask:IsShown(),true,"unnamed box can be asked about from popup")
fire("CHAT_MSG_WHISPER","[Iron Lockbox] and [Heavy Junkbox]","Unknown Customer")
eq(card("Unknown Customer").ask:IsShown(),false,"box list in reply hides Ask boxes on existing card")
eq(WootyLockpickingRequest.ask:IsShown(),false,"existing popup updates on reply")
eq(#sounds,alerts+1,"adding box details does not replay the alert")
fire("CHAT_MSG_WHISPER","In Ironforge","Unknown Customer"); visibleCount(0)
eq(WootyLockpickingRequest:IsShown(),false,"newly confirmed remote city dismisses open popup")
rank=225; fire("SKILL_LINES_CHANGED"); visibleCount(1)
eq(card("High Customer").ask:IsShown(),false,"skill gain restores named request")
rank=nil; fire("SKILL_LINES_CHANGED")
hear("LF help picking my Heavy Junkbox","Unknown Rank")
eq(card("Unknown Rank")~=nil,true,"unknown player skill never hides a box")
rank=180; fire("SKILL_LINES_CHANGED"); visibleCount(0)
hear("LF rogue for Reinforced Steel Lockbox and Iron Lockbox in SW","Mixed Customer")
eq(card("Mixed Customer").data.box.need,70,"choose a serviceable box on a mixed request")
eq(#card("Mixed Customer").data.listedBoxes,2,"nested names do not add an extra Steel Lockbox")
eq(invited[#invited],"Mixed Customer","mixed in-range request gets normal local invite")
eq(card("Mixed Customer").inv.txt,"Invited","auto-invite updates button too")
hear("LF rogue for Heavy Junkbox and |Hitem:99123:0|h[Strange Lockbox]|h in SW","Mystery Customer")
eq(card("Mystery Customer").data.box.name,"Strange Lockbox","unknown requirement keeps request visible")
eq(card("Mystery Customer").ask:IsShown(),false,"linked named box with unknown skill hides Ask boxes")
eq(A.chatBoxes("Can you open two Mithril boxes?")[1].name,"Mithril Lockbox","common short box name")
eq(A.source("CHAT_MSG_CHANNEL","WootyLockpicking",2),nil,"retired channel ignored even with a Trade-like number")
eq(#A.chatBoxes("Strong Iron Lockbox, Iron Lockbox and [Strong Iron Lockbox]"),2,"distinct box names without duplicates")
clickSetting("Hide requests above my Lockpicking skill"); visibleCount(4)
clickSetting("Ignore customers known to be in another city"); visibleCount(6)
eq(#A.db.requests,startRequests+6,"changing filters doesn't duplicate demand")
eq(A.money(20000),"2g","exact gold")
eq(A.money(20005),"2g 5c","skips interior zero denomination")
eq(A.money(240),"2s 40c","retains silver and copper")
eq(A.money(400),"4s","exact silver")
eq(A.money(0),"0c","zero tip formatter")
A.db.messages.tip="Thanks for %tip%, %name%!"
A.message("tip",{name="Pine Stone",tip=20000})
eq(chat[#chat][1],"Thanks for 2g, Pine Stone!","customer receives compact tip text")
local receipt={id=98,name="Pine Stone",level=42,boxes=3,tip=20000,
    trades={{box={name="Iron Lockbox",need=70}},{box={name="Steel Lockbox",need=175}},
           {box={name="Iron Lockbox",need=70}},{tip=20000}}}
A.showSummary(receipt)
local shown=WootyLockpickingReceipt
eq(shown.title.txt:find("Pine Stone",1,true)~=nil,true,"customer on receipt")
eq(shown.customer.txt:find("Level 42",1,true)~=nil,true,"customer level")
eq(shown.total.txt,"3 boxes   ·   4 trades","payment-only trade contributes no box")
eq(shown.tip.txt,"Tip  2g","compact tip on receipt")
eq(shown.rows[1].box.txt,"Iron Lockbox","first type")
eq(shown.rows[1].skill.txt,"70","Iron specific skill")
eq(shown.rows[1].qty.txt,"2","Iron quantity")
eq(shown.rows[2].box.txt,"Steel Lockbox","second type")
eq(shown.rows[2].skill.txt,"175","Steel specific skill")
eq(shown.rows[2].qty.txt,"1","Steel quantity")
receipt.tip=0; A.showSummary(receipt)
eq(shown.tip.txt,"No tip received","untipped receipt")
clearBoard()
runSuite("receipt.lua",fire,advance,trade,pick,finish,
    function(n) copper=n fire("TRADE_MONEY_CHANGED") end,hear,units,card,invited,tickers[1],objects)
end
-- CSV-only customer attributes follow the request into the same completed visit.
do
for key in pairs(A.rows) do A.dismiss(key) end
local unitGuild,unitRace,unitClass
GetGuildInfo=function(unit)
    if unit=="NPC" then return unitGuild end
    if unit=="player" then return "Bank Guild" end
    if unit=="target" then return "Wrong Guild" end
end
UnitRace=function(unit) if unit=="NPC" then return unitRace end end
UnitClass=function(unit)
    if unit=="NPC" then return unitClass,unitClass end
    return "Rogue","ROGUE"
end
GetPlayerInfoByGUID=function(guid)
    if guid=="Player-1-Scribe" then return "Mage","MAGE","Night Elf","NightElf" end
end
local function contains(tableName,value)
    return A.exportTable(tableName):find(value,1,true)~=nil
end
at=at+1000
A.db.autoInvite=false
A.db.hideAway=true
units.target={"Different","Stone",35}
fire("CHAT_MSG_CHANNEL","Please open my Iron Lockbox in Ironforge","Scribe Stone",nil,"Trade",nil,nil,2,2,"Trade",nil,nil,"Player-1-Scribe")
local request=A.db.requests[#A.db.requests]
eq(A.rows[A.identity.Key("Scribe Stone")].class,"MAGE","chat GUID supplies class on a filtered request")
eq(A.rows[A.identity.Key("Scribe Stone")].race,"Night Elf","chat GUID supplies display race")
eq(request.lastFilter,"Elsewhere","filtered demand recorded with customer attributes")
eq(request.guild,nil,"other target cannot supply this customer's guild")
eq(contains("requests","Scribe Stone"),false,"unserved request remains anonymous")
local nRequests,nJobs=#A.db.requests,#A.db.jobs
trade("Scribe"); pick(); finish(false)
local job=A.lastReceipt
eq(#A.db.requests,nRequests,"one request after first box completes")
eq(#A.db.jobs,nJobs+1,"one new customer job")
eq(request.job,job.id,"filtered request joins its completed job")
eq(job.race,"Night Elf","chat race persists when trade lacks race")
eq(job.guild,nil,"missing guild API data stays unknown")
-- Reload between the first and second trade, then learn the guild at tipping.
A.init(A.db)
at=at+300
unitGuild='Loot, "Again"'
trade("Scribe"); copper=20000; fire("TRADE_MONEY_CHANGED"); finish(true)
eq(A.lastReceipt.id,job.id,"tip joins same job at inclusive boundary")
eq(job.tip,20000,"one combined tip")
eq(request.guild,nil,"late guild is kept in observations")
eq(contains("sales",'"Loot, ""Again"""'),true,"CSV quotes guild names")
eq(contains("sales","Night Elf"),true,"served customer stores race")
local receipt=""
for _,widget in ipairs(objects) do
    if widget.parent==WootyLockpickingReceipt and widget.kind=="FontString" and widget:IsShown() then
        receipt=receipt.." "..widget.txt
    end
end
for _,value in ipairs({unitGuild,"MAGE","Night Elf"}) do
    eq(receipt:find(value,1,true),nil,"customer attribute stays out of receipt")
end
-- An unrelated walk-up must have its own data and no invented chat request.
at=at+1
unitClass="Priest"; unitRace="Dwarf"; unitGuild="Lamp Lighters"
trade("Walkup"); pick(); finish(false)
local walk=A.lastReceipt
eq(walk.source,"Walk-up","walk-up has an independent job")
eq(#A.db.requests,nRequests,"walk-up does not inflate chat demand")
eq(contains("sales","Lamp Lighters"),true,"walk-up guild, class and race")
eq(contains("sales","PRIEST,Dwarf"),true,"walk-up trade CSV")
-- Activity search filters the 25 most recent distinct customers by name.
A.Options.Toggle("activity")
local searchBox
for _,o in ipairs(objects) do
    if o.kind=="EditBox" and o.scripts.OnTextChanged then
        for _,label in ipairs(objects) do
            if label.kind=="FontString" and label.parent==o.parent and label.txt=="Search activity by customer name" then
                searchBox=o
                break
            end
        end
    end
end
assert(searchBox,"activity customer search field is built"); checks=checks+1
searchBox:SetText("WALKUP")
searchBox.scripts.OnTextChanged(searchBox,true)
local filtered
for _,o in ipairs(objects) do
    if o.kind=="FontString" and not o.txt:find("#",1,true) and o.txt:find("Walkup Stone   Lv",1,true) then
        filtered=o.txt
    end
end
assert(filtered and not filtered:find("Scribe Stone",1,true),"activity search shows matching customer jobs"); checks=checks+1
at=at+301; unitGuild="New Crew"; unitRace="Night Elf"; unitClass="MAGE"
trade("Scribe"); pick(); finish(false)
eq(job.guild,'Loot, "Again"',"new visit does not rewrite historical guild")
eq(A.lastReceipt.guild,"New Crew","new visit records observed guild")
eq(request.guild,nil,"request export retains minimal grain")
-- Read an explicit no-guild result, and keep it through a partial /who update.
C_FriendList={GetNumWhoResults=function() return 1 end,
    GetWhoInfo=function() return {fullName="Free Agent",area="Ironforge",level=30,classStr="Paladin",raceStr="Human",fullGuildName=""} end}
fire("WHO_LIST_UPDATE")
fire("CHAT_MSG_SYSTEM","Free Agent: Level 30 - Ironforge")
hear("Please open my boxes in Ironforge","Free Agent")
eq(A.rows[A.identity.Key("Free Agent")].guild==false,true,"confirmed unguilded differs from unknown")
A.db.channels.GUILD=true
fire("CHAT_MSG_GUILD","Please open my Strong Iron Lockbox","Guild Member")
eq(A.rows[A.identity.Key("Guild Member")].guild,"Bank Guild","guild chat confirms own guild")
-- Legacy /who results supply the same columns on a pre-existing request.
hear("Please open my Iron Lockbox","Legacy Member")
C_FriendList={}
GetNumWhoResults=function() return 1 end
GetWhoInfo=function() return "Legacy Member","Old Guard",45,"Gnome","Warrior","Ironforge","WARRIOR" end
fire("WHO_LIST_UPDATE")
eq(A.rows[A.identity.Key("Legacy Member")].guild=="Old Guard",true,"legacy who after request")
-- An old record in SavedVariables exports cleanly without invented history.
local legacy={id=#A.db.requests+1,at=at,name="Past Buyer",source="SAY"}
A.db.requests[#A.db.requests+1]=legacy
A.init(A.db)
eq(not contains("requests","Past Buyer"),true,"historical request with no fields")
end
-- Box-type totals are re-derived from both ledgers, including after upgrade.
do
local personal,jobs=A.db.personalBoxes,A.db.jobs
A.db.personalBoxes={
    {kind="Bag",id=4637,name="Steel Lockbox",unlocked=1},
    {kind="Bag",id=4637,name="Steel Lockbox",opened=2,unlocked=1,copper=10023},
    {kind="Bag",name="Steel Lockbox",opened=3},
    {kind="World",id=4637,name="Dented Footlocker",opened=4},
    {kind="World",id=179487,unlocked=5,opened=6,copper=22},
    {kind="World",id=179489,name="Waterlogged Footlocker",unlocked=8},
    {kind="World",name="Waterlogged Footlocker",opened=9,copper=8},
    {kind="World",id=179496,unlocked=10},
    {kind="World",id=179497,opened=11},
    {kind="Bag",name="Old Sealed Coffer",opened=12},
    {kind="World",name="Locked Door",unlocked=13,opened=13,copper=9999},
}
local function service(id,name) return {box={id=id,name=name}} end
A.db.jobs={
    {tip=20000,boxes=2,trades={service(4637,"Steel Lockbox"),service(nil,"Steel Lockbox"),{tip=20000}}},
    {tip=31000,boxes=2,trades={service(4637,"Steel Lockbox"),service(4634,"Iron Lockbox"),{tip=31000}}},
    {tip=100,boxes=2,trades={service(4634,"Iron Lockbox"),service(98765,"A Strange Lockbox")}},
    {tip=5000,boxes=2,trades={service(4634,"Iron Lockbox")}},
    {tip=7000,boxes=1,trades={service(nil,"Chest Door")}},
}
local function byName()
    local map={}
    for _,row in ipairs(A.boxGuideRows()) do map[row.name]=row end
    return map
end
local counts=byName()
eq(counts["Steel Lockbox"].unlocked,5,"two personal picks and three customer box trades")
eq(counts["Steel Lockbox"].opened,2,"owned openings include a box already unlocked")
eq(counts["Steel Lockbox"].coins,10023,"actual personal copper")
eq(counts["Steel Lockbox"].tips,35500,"mixed and single-type shares")
eq(counts["Iron Lockbox"].tips,15550,"typed share on mixed job")
eq(counts["A Strange Lockbox"].unlocked,1,"new box type counted")
eq(counts["Waterlogged Footlocker"].unlocked,2,"variants share one row")
eq(counts["Waterlogged Footlocker"].opened,2,"older named world records count")
eq(counts["Waterlogged Footlocker"].coins,30,"footlocker copper combines variants")
eq(counts["Dented Footlocker"].unlocked,1,"additional Dented object ID recognized")
eq(counts["Dented Footlocker"].opened,1,"world and bag IDs do not collide")
eq(counts["Mossy Footlocker"].opened,1,"additional Mossy object ID recognized")
eq(counts["Old Sealed Coffer"],nil,"other treasure omitted from guide")
eq(A.db.personalBoxes[10].opened,12,"old coffer record retained")
eq(counts["Locked Door"],nil,"old door record excluded")
eq(counts["Chest Door"],nil,"door excluded from service type totals")
eq(byName()["Steel Lockbox"].tips,35500,"repeat view does not duplicate a tip")
A.Options.Toggle("boxes")
local function guideRow(name)
    for _,widget in ipairs(objects) do
        if widget.data and widget.data.name==name and widget.kind=="Frame" and widget.scripts.OnEnter then return widget end
    end
    error("Missing guide row for "..name)
end
local function rowText(row)
    local out={}
    for _,widget in ipairs(objects) do
        if widget.parent==row and widget.kind=="FontString" and widget:IsShown() then out[#out+1]=widget.txt end
    end
    return table.concat(out,"|")
end
for _,box in ipairs(A.catalog) do eq(guideRow(box[3]).scripts.OnClick,nil,"hover-only bag row") end
for _,box in ipairs(A.footlockers) do eq(guideRow(box.name).scripts.OnClick,nil,"hover-only world row") end
local steel=guideRow("Steel Lockbox")
eq(rowText(steel):find("Lv 42–47",1,true)~=nil,true,"retains level by the name")
eq(rowText(steel):find("Searing Gorge",1,true),nil,"farm location removed")
local reinforced=guideRow("Reinforced Steel Lockbox")
eq(rowText(reinforced):find("Reinforced Steel Lockbox|Source Lv 44–47",1,true)~=nil,true,"level separate from name")
eq(reinforced:GetHeight()<35,true,"long name fits one row at standard settings")
A.db.history.items[999001]={quality=3,classID=9}
A.db.history.items[999002]={quality=2,class="Reagent"}
A.db.personalBoxes[2].items={
    recipe={id=999001,name="A blue recipe",qty=1}, mat={id=999002,name="A green reagent",qty=4},
    missing={name="Still loading",qty=2}}
A.Options.RefreshBoxGuide()
local tip={}
GameTooltip=CreateFrame("GameTooltip")
GameTooltip.AddLine=function(_,line) tip[#tip+1]=line end
steel.scripts.OnEnter(steel)
for _,s in ipairs({"Items collected   7","Uncommon   4","Rare   1","Unknown quality   2","Recipes included   1"}) do
    eq(table.concat(tip,"|"):find(s,1,true)~=nil,true,"hover counts "..s)
end
eq(table.concat(tip,"|"):find("A blue recipe",1,true),nil,"tooltip summarizes items")
assert(table.concat(tip,"|"):find("Total unlocked   5|Personally opened   2|Coins looted   1g 23c|Customer tips   3g 55s",1,true)); checks=checks+1
for _,v in ipairs({{"Small Locked Chest","20–30",55},{"Sturdy Locked Chest","30–50",130},
    {"Ironbound Locked Chest","40–50",205},{"Reinforced Locked Chest","42–55",330}}) do
    local label=rowText(guideRow(v[1]))
    eq(label:find("Zone Lv "..v[2],1,true)~=nil,true,"zone level on row")
    tip={} guideRow(v[1]).scripts.OnEnter(guideRow(v[1]))
    eq(table.concat(tip,"|"):find("Fishing in this zone band   "..v[3],1,true)~=nil,true,"Fishing skill on hover")
end
local report=A.personalReport()
eq(report:find("Waterlogged Footlocker   2 unlocked · 2 opened · 30c looted",1,true)~=nil,true,"Stats footlocker amounts")
eq(report:find("Scarlet Footlocker   0 unlocked · 0 opened",1,true)~=nil,true,"unseen type visible in My boxes")
eq(report:find("Door",1,true),nil,"no doors in stats")
local csv=A.exportTable("personal_loot")
eq(csv:find("Waterlogged Footlocker",1,true)~=nil,true,"CSV resolves named and numeric footlockers")
eq(csv:find("Locked Door",1,true),nil,"no historical doors in CSV")
-- A job that was single-type becomes mixed if a different box is added later.
A.db.jobs[1].trades[4]=service(4634,"Iron Lockbox")
A.db.jobs[1].boxes=3
A.Options.RefreshBoxGuide()
eq(steel.data.tips,28833,"late box recalculates prior allocation")
A.db.personalBoxes,A.db.jobs=personal,jobs
end
runSuite("analytics.lua",fire,advance,objects,chat,invited,arg[2])
runSuite("upgrade.lua",fire,advance,objects,chat,invited,arg[2])
runSuite("replies.lua",fire,advance,objects,chat,invited)
runSuite("shop073.lua",fire,advance,objects,invited,units,trade,pick,finish,tickers[1])
runSuite("beta.lua",fire,advance,objects,chat,invited,units,resizeText)
runSuite("worn.lua",fire,advance)
runSuite("reports081.lua",objects)
runSuite("release084.lua",fire,advance,objects,chat,invited)
runSuite("market084.lua",fire,advance,objects,chat,invited)
runSuite("release085.lua",fire,advance,objects,chat,invited,units,tickers)
adTooltips()
rogueAlerts()
-- Recheck the class gate when the startup module is loaded again.
local savedCommand=SlashCmdList.WOOTYLOCKPICKING
UnitClass=function() return "Mage","MAGE" end
SlashCmdList.WOOTYLOCKPICKING=nil
assert(loadfile(base.."Start.lua"))("WootyLockpicking",A)
fire("PLAYER_LOGIN") eq(SlashCmdList.WOOTYLOCKPICKING,nil,"no customer interface")
SlashCmdList.WOOTYLOCKPICKING=savedCommand
print((checks-beforeEdge).." additional edge checks passed; "..checks.." total")
