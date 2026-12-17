-- Replay complete contacts, including callbacks and clicks, in the simulated client.
return function(A,eq,fire,advance,objects,invited)
    local H,key=A.history,A.identity.Key
    local name="Clover Mist"
    local function reset(saved)
        A.setOpen(false)
        A.rows,A.order,A.session,A.trade={},{},{},nil
        A.init(saved or {})
        A.db.showPopup=false A.db.sound=false
        A.setOpen(true)
        C_FriendList={}
        IsInGroup=function() return false end
        IsInRaid=IsInGroup
        InCombatLockdown=IsInGroup
        IsInInstance=IsInGroup
        GetNumSubgroupMembers=function() return 0 end
    end
    local function ad(channel) return H.ad(channel or "TRADE","ad","Opening boxes") end
    local function whisper(msg,who)
        fire("CHAT_MSG_WHISPER",msg,who or name)
        return A.rows[key(who or name)]
    end
    local function card(row)
        for _,o in ipairs(objects) do
            if o.remove and o.data==row and o:IsShown() then return o end
        end
        error("Expected a visible job card")
    end
    IsShiftKeyDown=function() return false end
    local function remove(row,right)
        local b=card(row).remove
        b.scripts.OnClick(b,right and "RightButton" or "LeftButton")
    end
    local function count() return select(2,A.exportTable("requests")) end
    local function result() fire("CHAT_MSG_SYSTEM",name..": Level 45 - Stormwind City") end
    local function snapshot(v)
        if type(v)~="table" then return tostring(v) end
        local out={}
        for k,value in pairs(v) do out[#out+1]=snapshot(k).."="..snapshot(value) end
        return "{"..table.concat(out,",").."}"
    end
    local failures={}
    local function check(label,fn)
        reset()
        local ok,err=pcall(fn,#invited)
        if not ok then failures[#failures+1]=label.." - "..tostring(err) end
    end
    check("profiles",function()
        eq(A.db.adReplyMinutes,2,"default duration")
        for _,v in ipairs({{1,1},{7,7},{10,10},{11,10},{-1,1},{"4",4},{2.7,3},{false,2},{"oops",2},{0/0,2}}) do
            reset({adReplyMinutes=v[1],adReplyIgnore="keep",adReplyExtra="old",adReplyInvite=true})
            eq(A.db.adReplyMinutes,v[2],"normalized duration")
            eq(A.db.adReplyIgnore,"keep","unrelated preferences preserved")
            eq(A.db.adReplyExtra,nil,"no phrase gate")
            eq(A.db.adReplyInvite,nil,"no ad invite switch")
        end
    end)
    check("window",function()
        local first=ad()
        advance(119)
        eq(whisper("hey").adReply,first.id,"last second")
        advance(1)
        eq(whisper("?","New Buyer"),nil,"expiration exclusive")
        A.db.adReplyMinutes=3
        eq(whisper("?","New Buyer").adReply,first.id,"live duration change")
        advance(60)
        eq(A.recentAd(),nil,"original timestamp retained")
        local second=ad("SAY")
        eq(whisper("!","Another Buyer").adReply,second.id,"different channel restarts window")
        advance(120)
        local third=ad("SAY")
        advance(60)
        eq(A.recentAd(),third,"same channel restarts window")
        A.db.adReplies=false
        eq(whisper("!","Disabled Buyer"),nil,"master switch")
        A.db.adReplies=true
        A.setOpen(false)
        eq(A.recentAd(),nil,"closed")
        A.setOpen(true)
        eq(whisper("hey","Cold Buyer"),nil,"no prior opening")
    end)
    check("independent whispers",function(n)
        local first=ad()
        A.db.autoInvite=true
        for i,v in ipairs({{"hey"},{"?"},{"!"},{"3",3},{"I got 5",5},{"where are you"},
            {"I've got a one need picked",1},{"how was your day?"},{"3 boxes",3},{"3 here",3},
            {"I have two",2},{"inv in SW"},{"Steel Lockbox in SW"},{"level 42"},{"20, 43"},{"I got 4 gold"},{"$3"}}) do
            local row=whisper(v[1],"Fresh "..string.char(64+i))
            eq(row.adReply,first.id,"ad reply for "..v[1])
            eq(row.quantity,v[2],"estimate for "..v[1])
            eq(card(row).data,row,"visible card")
            eq(count(),i,"independent request")
        end
        eq(#invited,n,"no keyword, no invitation")
        eq(whisper("hey","Clover Mist-Away")~=whisper("hey","Clover Mist-Forever"),true,"different realms")
        eq(whisper("hey","CLOVER MIST"),A.rows[key("Clover Mist-Forever")],"same realm and name")
    end)
    check("conversation",function(n)
        A.db.autoInvite=true
        local first=ad()
        local r=whisper("hey")
        local rec=r.request
        local at=rec.at
        advance(1)
        whisper("I got 5")
        local link="|cff00ff00|Hitem:4637:0|h[Steel Lockbox]|h|r"
        whisper(link)
        whisper("Where are you in SW?")
        eq(r.zone,nil,"asking about rogue")
        whisper("I'm at SW bank")
        ad("YELL")
        advance(121)
        eq(whisper("thanks"),r,"follow up after expiry")
        eq(r.request,rec,"original request")
        eq(rec.at,at,"first contact")
        eq(rec.adReply,first.id,"credit frozen")
        eq(rec.need,175,"skill retained")
        eq(rec.types[1].id,4637,"link retained")
        eq(rec.quantity,5,"quantity retained")
        eq(rec.zone,"Stormwind City","location retained")
        eq(card(r).original.txt,"thanks","latest private text")
        local old=GameTooltip
        local lines={}
        GameTooltip=CreateFrame("GameTooltip")
        GameTooltip.AddLine=function(_,line) lines[#lines+1]=line end
        local area=card(r).messages
        area.scripts.OnEnter(area)
        GameTooltip=old
        eq(#lines,6,"complete short conversation")
        eq(lines[1],"hey","oldest first")
        eq(lines[3],link,"formatted link")
        eq(lines[6]:find("Latest",1,true)~=nil and lines[6]:find("thanks",1,true)~=nil,true,"marked latest")
        whisper("actually 3")
        whisper("Can you open my Steel Lockbox?")
        for i=1,20 do whisper("?") end
        eq(#r.whispers<=12,true,"bounded history")
        eq(rec.quantity,3,"explicit correction")
        eq(count(),1,"one CSV row")
        eq(A.marketReport():find("Ad reply requests   1 ",1,true)~=nil,true,"one reply in Market")
        eq(#invited,n,"no ordinary invite fallback")
        eq(#A.db.jobs,0,"estimates are never trades")
    end)
    check("privacy",function()
        local private="UniquePrivateCanary"
        ad()
        A.db.inviteKeywords="silver fox"
        local r=whisper("silver fox in SW "..private)
        eq(card(r).original.txt:find(private,1,true)~=nil,true,"private text visible")
        whisper("["..private.." Lockbox]")
        A.hear("Need LP "..private,"Other Name","BN")
        A.hear("LF rogue to open boxes","Public Buyer","TRADE")
        local public=A.rows[key("Public Buyer")]
        eq(whisper(private,"Public Buyer"),public,"public contact reused")
        eq(public.adReply,nil,"Trade stays organic")
        eq(count(),3,"three contacts")
        eq(A.exportTable("requests"):find("LF rogue to open boxes",1,true)~=nil,true,"public text retained")
        local j=A.record({key=r.key,name=r.name,request=r.request,source=r.source,box=A.box("Iron Lockbox"),picked=true,money=42},time())
        eq(j.boxes,1,"real pick only")
        A.setOpen(false)
        whisper("Need LP "..private,"Missed Buyer")
        eq(snapshot(A.db):find(private,1,true),nil,"serialized profile is private")
        eq(public.reply,nil,"closed shop clears reply")
        eq(public.whispers,nil,"closed shop clears conversation")
        for _,src in ipairs({"WHISPER","BN"}) do
            table.insert(A.db.requests,{at=time(),source=src,message=private})
        end
        for _,view in ipairs(A.quickExports) do
            eq(A.exportTable(view[1]):find(private,1,true),nil,"private text absent from "..view[1])
        end
        eq(A.db.requests[#A.db.requests].message,private,"old data left intact")
    end)
    check("hide and restore",function(n)
        A.db.inviteKeywords="inv"
        ad()
        local row=whisper("inv in SW")
        whisper("I got 5")
        local original=row.request
        remove(row)
        eq(A.rows[row.key],nil,"hidden")
        eq(#A.order,0,"off board")
        eq(count(),1,"history retained")
        advance(31)
        A.tick()
        eq(whisper("inv"),row,"restore same card")
        eq(row.request,original,"same request")
        eq(row.quantity,5,"estimate retained")
        eq(row.whispers[1],"inv in SW","conversation retained")
        eq(count(),1,"no duplicate")
        eq(#invited,n+1,"no automatic retry")
        A.invite(row,true)
        eq(#invited,n+2,"manual retry")
        remove(row)
        local j=A.record({name=name,key=row.key,box=A.box("Iron Lockbox"),picked=true,money=77},time())
        eq(original.job,j.id,"hidden request linked")
        eq(row.whispers,nil,"completed history cleared")
        local nextRow=whisper("inv in SW")
        eq(#invited,n+3,"new request eligible")
        remove(nextRow,true)
        eq(count(),1,"prior request safe")
        eq(original.job,j.id,"old link safe")
        eq(j.tip,77,"tip safe")
        eq(j.boxes,1,"boxes safe")
        eq(j.adID,original.adReply,"credit safe")
    end)
    check("suppression",function()
        A.db.inviteKeywords="sunflower"
        ad()
        local r=whisper("how was your day?")
        remove(r,true)
        eq(r.whispers,nil,"false positive discarded")
        eq(count(),0,"request removed")
        eq(A.marketReport():find("Ad reply requests   0 ",1,true)~=nil,true,"removed from reply totals")
        eq(whisper("hey"),nil,"suppressed")
        local explicit=whisper("Please open my Iron Lockbox")
        eq(explicit.request.id>r.request.id,true,"explicit request bypass")
        remove(explicit,true)
        local kw=whisper("sunflower")
        eq(kw~=nil,true,"keyword bypass")
        remove(kw,true)
        eq(whisper("!"),nil,"suppressed again")
        local nextAd=ad()
        local again=whisper("!")
        eq(again.adReply,nextAd.id,"new ad resets suppression")
        remove(again,true)
        advance(120) A.tick()
        A.db.adReplyMinutes=4
        eq(whisper("!")~=nil,true,"expiration clears suppression")
    end)
    check("lookup order and cancellation",function(n)
        A.db.inviteKeywords="inv"
        local visible=false
        C_FriendList.SendWho=function() visible=card(A.rows[key(name)]).data~=nil end
        local row=whisper("inv")
        eq(visible,true,"card before lookup")
        remove(row)
        result()
        eq(A.rows[row.key],nil,"late result leaves hidden")
        eq(#invited,n,"no invite while hidden")
        eq(whisper("?"),row,"follow up after hiding outside window")
        result()
        eq(#invited,n,"hidden lookup stays canceled")
        remove(row,true)
        result()
        eq(A.rows[row.key],nil,"no resurrection")
        eq(#invited,n,"no removed customer invite")
    end)
    check("explicit corrections",function()
        ad()
        local r=whisper("I have 4")
        whisper("level 42 [Iron Lockbox]")
        eq(r.request.types[1].quantity,nil,"level beside item")
        whisper("at 10, 35 [Steel Lockbox]")
        eq(r.request.types[2].quantity,nil,"coordinate beside item")
        eq(#r.listedBoxes,2,"multiple links preserved")
        eq(r.quantity,4,"unrelated numbers leave estimate alone")
        whisper("Actually 3 x Steel Lockbox")
        eq(#r.listedBoxes,1,"explicit type correction")
        eq(r.quantity,3,"revised estimate with box")
        eq(r.request.need,175,"corrected skill")
        whisper("make that 2")
        eq(r.quantity,2,"revised count")
        eq(A.exportTable("requests"):find("2 x Steel Lockbox",1,true)~=nil,true,"updated export quantity")
        local s=whisper("at 10, 35 lockbox","Another Buyer")
        eq(s.request.need,nil,"coordinate is not skill")
        eq(s.quantity,nil,"coordinate is not quantity")
    end)
    check("delayed safety checks",function(n)
        for _,disable in ipairs({
            function() A.db.adReplyIgnore="inv" end,
            function() A.db.ban="inv" end,
            function() A.db.blocked[key(name)]=true end,
            function() InCombatLockdown=function() return true end end,
            function() IsInInstance=function() return true end end,
            function() A.trade={key=key(name)} end,
            function() whisper("Mithril Lockbox") end,
            function() A.setOpen(false) A.setOpen(true) end,
            function() A.dismiss(key(name),false,"false_positive") end,
            function() A.record({key=key(name),name=name,picked=true,box=A.box("Iron Lockbox")},time()) end
        }) do
            reset()
            A.db.autoInvite=true A.db.inviteKeywords="inv"
            local queries=0
            C_FriendList.SendWho=function() queries=queries+1 end
            ad()
            local r=whisper("inv")
            eq(queries,1,"verification started")
            disable()
            result()
            eq(#invited,n,"delayed verification rechecks eligibility")
            eq(r.request.invited,nil,"no invitation recorded")
        end
    end)
    check("invited false positive",function(n)
        A.db.inviteKeywords="inv"
        ad()
        local r=whisper("inv in SW")
        eq(#invited,n+1,"one invitation")
        fire("CHAT_MSG_SYSTEM",name.." declines your group invitation.")
        ad()
        advance(31) A.tick()
        whisper("inv in SW")
        eq(#invited,n+1,"decline consumes automatic attempt")
        remove(r,true)
        eq(count(),0,"no phantom invitation")
        eq(#A.db.history.customers,0,"no orphan customer")
        eq(#A.db.history.observations,0,"no orphan observation")
    end)
    check("prior contacts",function()
        A.setOpen(false)
        whisper("Need LP")
        local old=A.db.requests[1]
        A.setOpen(true)
        local first=ad()
        local r=whisper("I got 5")
        eq(r.adReply,first.id,"old missed request never owns a fresh reply")
        remove(r,true)
        eq(A.db.requests[1],old,"independent older contact retained")
        eq(H.outcome(old),"missed","previous outcome intact")
        advance(120)
        A.db.inviteKeywords="inv"
        local newer=whisper("inv in SW")
        eq(newer.adReply,nil,"expired ad cannot own keyword")
        eq(newer.quantity,nil,"no inherited estimate")
        eq(count(),2,"old and new records independent")
    end)
    check("expiry",function()
        ad()
        local r=whisper("3")
        advance(890)
        whisper("I have two")
        advance(11) A.tick()
        eq(H.outcome(r.request),"pending","history follows activity")
        remove(r)
        advance(901) A.tick()
        eq(whisper("?"),nil,"hidden request expired")
        eq(r.whispers,nil,"expired history erased")
        eq(H.outcome(r.request),"expired","expired request")
        ad()
        local nextRow=whisper("hey")
        eq(nextRow.quantity,nil,"no stale estimate")
        H.clear("market")
        eq(nextRow.whispers,nil,"clearing market clears runtime text")
        eq(whisper("?").request.id~=nil,true,"detached request cannot absorb contact")
    end)
    assert(#failures==0,table.concat(failures,"\n"))
end
