-- Public detection, private follow-ups and the last check before an invitation.
return function(A,eq,fire,advance,invites,units)
    local name="Fern Lake"
    local key=A.identity.Key(name)
    local failures={}
    local here,full,declines,lookups
    GetRealZoneText=function() return here end
    IsInGroup=function() return full end
    GetNumGroupMembers=function() return full and 5 or 0 end
    DeclineGroup=function() declines=declines+1 end
    C_FriendList={SendWho=function() lookups=lookups+1 end}
    local function check(label,fn)
        here,full,declines,lookups="Stormwind City",false,0,0
        units.target,units.mouseover=nil,nil
        A.setOpen(false)
        A.rows,A.order,A.session,A.trade={},{},{},nil
        A.init({})
        A.db.autoInvite=true
        A.db.sound,A.db.showPopup=false,false
        A.setOpen(true)
        local ok,err=pcall(fn,#invites)
        if not ok then failures[#failures+1]=label.." - "..tostring(err) end
    end
    local function hear(text,source)
        A.hear(text,name,source or "YELL")
        return A.rows[key]
    end
    local function whisper(text) return hear(text,"WHISPER") end
    local function result() fire("CHAT_MSG_SYSTEM",name..": Level 45 - Stormwind City") end
    local function incoming() fire("PARTY_INVITE_REQUEST",name) end

    for _,text in ipairs({"any rogue","any rogues","Any Rogue?","ANY ROGUES!!!","any   rogues",
        "any rogue online?","any rogues around?","any rogue in SW?","are there any rogues in IF?",
        "any rogue to open a portal?","any rogue to pick pockets?","any rogue to unlock a mount?",
        "need to unlock a mount","any rogue for a raidleader?","LF40M any rogues"}) do
        check(text,function(n)
            if text:find("in IF") then here="Ironforge" end
            local row=hear(text)
            eq(#A.order,1,"one card")
            eq(row.zone,here,"local")
            eq(row.box or row.quantity or row.request.need,nil,"no guessed details")
            eq(#invites,n,"manual only")
            eq(#A.db.history.competition,0,"no advert")
        end)
    end
    for _,text in ipairs({"any rogues opening boxes?","any rogues opening lockboxes?",
        "any rogue picking boxes?","any rogue unlocking boxes?","need lockpicking",
        "LF rogue to open [Steel Lockbox]","any rogues in guild opening boxes?",
        "need to unlock my chest","need a Worn Junkbox opened","need a Small Locked Chest opened",
        "need 175 LP","need |Hitem:4637|h[Steel Lockbox]|h","need [Strange Lockbox]"}) do
        check(text,function(n)
            local row=hear(text)
            eq(#A.order,1,"one card")
            eq(#invites,n+1,"one local invitation")
            eq(row.request.invited,true,"invitation recorded")
            eq(#A.db.history.competition,0,"no advert")
        end)
    end
    for _,text in ipairs({"any rogue for raid?","any rogues for raids?","any rogues raiding tonight?",
        "any rogues looking for a guild?","any rogue need a group?","any rogues grouping up?",
        "recruiting any rogues","LFG any rogue","LFM any rogues","LF1M any rogue","LF2M any rogues",
        "LF39M any rogues","any rogue for guilds","any rogue for groups","recruit any rogue",
        "any rogue recruitment","LF1M any rogue opening boxes?","many rogues","any rogueish players?"}) do
        check(text,function(n)
            hear(text)
            eq(#A.order+#A.db.requests+#A.db.history.competition,0,"ignored")
            eq(#invites,n,"no invite")
        end)
    end
    check("follow-up",function(n)
        local row=hear("Any rogue?")
        eq(#A.order,1,"initial card")
        local rec=row.request
        eq(whisper("Where are you?"),row,"same contact")
        whisper("I'm in SW")
        whisper("I have 2")
        eq(#invites,n,"conversation, city and count are insufficient")
        eq(whisper("I have 3 lockboxes"),row,"same card")
        eq(row.request,rec,"same history")
        eq(rec.message,"Any rogue?","original request")
        eq(row.quantity,3,"estimate")
        eq(rec.need,nil,"no invented skill")
        eq(#invites,n+1,"upgraded request")
        advance(31) A.tick()
        whisper("Steel Lockbox")
        eq(#A.db.requests,1,"one request")
        eq(#invites,n+1,"never retry")
    end)
    check("location after service",function(n)
        hear("Any rogues around?","TRADE")
        whisper("I have 3 lockboxes")
        whisper("Where are you?")
        eq(#invites,n,"unknown city")
        whisper("I'm in SW")
        eq(#invites,n+1,"later location completes the request")
    end)
    check("expiry",function(n)
        hear("Need lockpicking","TRADE")
        advance(901) A.tick()
        hear("Any rogue?")
        whisper("I'm in SW")
        eq(#A.db.requests,2,"new request")
        eq(#invites,n,"no inherited eligibility")
    end)
    check("manual and observations",function(n)
        local row=hear("Any rogue?","TRADE")
        eq(#A.order,1,"initial card")
        A.lookupPlayer(name)
        result()
        units.target={"Fern","Lake",45}
        units.mouseover=units.target
        fire("PLAYER_TARGET_CHANGED") fire("UPDATE_MOUSEOVER_UNIT")
        eq(#invites,n,"location is not service evidence")
        A.invite(row,true)
        eq(#invites,n+1,"manual invite allowed")
    end)
    check("custom phrases",function(n)
        A.db.buy="seeking help"
        A.db.extra="crack safes, magic key"
        eq(hear("Crack safes"),nil,"service needs buyer intent")
        hear("Any rogue? Seeking help")
        eq(#invites,n,"buyer only")
        hear("Seeking help, CRACK  SAFES!")
        eq(#invites,n+1,"configured service with buyer intent")
    end)
    check("settings",function(n)
        A.db.channels.YELL=false
        eq(hear("Any rogue?"),nil,"channel off")
        A.db.channels.YELL=true
        A.db.blocked[key]=true
        eq(hear("Need lockpicking"),nil,"blocked")
        A.db.blocked[key]=nil
        A.setOpen(false)
        eq(hear("Need lockpicking"),nil,"closed")
        A.setOpen(true)
        A.db.autoInvite=false
        hear("Need lockpicking")
        A.db.autoInvite=true
        A.db.hideAway=false
        hear("Need lockpicking in IF")
        eq(#invites,n,"settings and distance")
    end)
    check("unknown and known requirements",function(n)
        A.db.hideHigh=false
        hear("Need lockpicking","TRADE")
        whisper("Heavy Junkbox")
        whisper("[Strange Lockbox] in SW")
        eq(#invites,n,"unknown type cannot mask above-skill box")
        whisper("|Hitem:4634|h[Iron Lockbox]|h")
        eq(#invites,n+1,"one known box within skill")
    end)
    check("linked priority",function(n)
        local row=hear("Need |Hitem:16885|h[Heavy Junkbox]|h opened","TRADE")
        whisper("Iron Lockbox in SW")
        eq(row.request.need,250,"preserve linked requirement in history")
        eq(row.request.detection,"linked_item","preserve link identification")
        eq(#invites,n+1,"the named alternative is in range")
    end)
    check("numeric requirement",function(n)
        local row=hear("Need 225 LP","TRADE")
        whisper("[Strange Lockbox] in SW")
        eq(row.request.need,225,"unknown box retains known requirement")
        eq(#invites,n,"still above skill")
    end)
    check("known requirement after unknown type",function(n)
        hear("Need [Strange Lockbox]","TRADE")
        whisper("Need 225 LP in SW")
        eq(#invites,n,"numeric skill still applies")
    end)
    check("revised requirement",function(n)
        hear("Need 125 LP","TRADE")
        whisper("[Strange Lockbox]")
        whisper("Need 225 LP in SW")
        eq(#invites,n,"unknown type cannot hide a new requirement")
    end)
    check("public repost on active card",function(n)
        local row=hear("Need Heavy Junkbox opened","TRADE")
        eq(hear("Need lockpicking in SW","TRADE"),row,"same active customer")
        eq(row.request.need,nil,"no invented skill in repost history")
        eq(#invites,n,"unnamed repost cannot clear skill protection")
        advance(901) A.tick()
        hear("Need lockpicking in SW","TRADE")
        eq(#invites,n+1,"old requirement expires with card")
    end)
    check("unknown rank",function(n)
        local skill=A.skill
        A.skill=function() end
        hear("Need Steel Lockbox")
        A.skill=skill
        eq(#invites,n,"measured rank required for known box")
    end)
    check("delayed keyword",function(n)
        A.db.inviteKeywords="silver fox"
        A.db.hideHigh=false
        whisper("silver fox")
        eq(lookups,1,"verify city")
        whisper("Mithril Lockbox and [Strange Lockbox]")
        result()
        eq(#invites,n,"recheck current requirements")
    end)
    check("waiting",function(n)
        full=true
        local row=hear("Any rogue?")
        eq(#A.order,1,"initial card")
        eq(row.waiting,nil,"ambiguous request stays off list")
        whisper("I have 3 lockboxes")
        eq(row.waiting,true,"eligible request queued")
        A.db.channels.WHISPER=false
        full=false A.tick()
        eq(#invites,n,"evidence channel disabled before space opened")
    end)
    check("waiting for space",function(n)
        full=true
        local row=hear("Need lockpicking")
        eq(row.waiting,true,"clear service queued")
        A.db.hideHigh=false
        whisper("Need 225 LP")
        full=false A.tick()
        eq(#invites,n,"recheck skill at send")
    end)
    check("keyword override",function(n)
        eq(whisper("silver fox in SW"),nil,"blank setting")
        eq(whisper("Any rogue?"),nil,"broad fallback is public only")
        A.db.inviteKeywords="silver fox"
        hear("Any rogue? Silver fox")
        eq(#invites,n,"public keyword ignored")
        A.db.autoInvite=false
        whisper("Silver fox")
        eq(#invites,n+1,"whisper keyword independent of ordinary switch")
    end)
    check("public customer replying to ad",function(n)
        local row=hear("Any rogue?")
        A.history.ad("TRADE","ad","Opening boxes")
        whisper("I have 3 lockboxes")
        eq(row.quantity,3,"estimate on existing card")
        eq(#invites,n,"service cannot bypass ad rules")
        A.db.inviteKeywords="silver fox"
        whisper("silver fox")
        eq(#invites,n+1,"keyword in response window")
    end)
    check("ad and incoming party",function(n)
        A.db.reverseInvite=true
        A.history.ad("TRADE","ad","Opening boxes")
        whisper("Need lockpicking in SW")
        incoming()
        eq(declines,1,"ad prompt declined")
        advance(121)
        whisper("Iron Lockbox")
        incoming()
        eq(declines,1,"no later decline for a keyword-only request")
        eq(#invites,n,"no ad reply bypass")
        A.db.inviteKeywords="silver fox"
        whisper("silver fox")
        eq(#invites,n+1,"explicit keyword")
    end)
    check("reverse invite",function(n)
        A.db.reverseInvite=true
        hear("Any rogue?")
        incoming()
        eq(declines,0,"leave ambiguous prompt alone")
        eq(#invites,n,"no replacement")
    end)
    check("request changes during reverse lookup",function(n)
        A.db.reverseInvite=true
        local row=hear("Need lockpicking","TRADE")
        incoming()
        eq(lookups,1,"verify the caller before inviting back")
        eq(hear("Any rogue?","TRADE"),row,"repost on the same card")
        result()
        eq(row.zone,here,"lookup still updates the card")
        eq(#invites,n,"new post needs its own evidence")
    end)
    check("weak ordinary whisper",function(n)
        A.db.reverseInvite=true
        whisper("Can you unlock a mount?")
        incoming()
        eq(declines,0,"no decline without service evidence")
        result()
        eq(#invites,n,"no delayed replacement")
    end)
    check("first party contact",function(n)
        A.db.reverseInvite=true
        incoming()
        result()
        eq(declines,1,"independent decline")
        eq(#invites,n+1,"verified first contact")
    end)
    assert(#failures==0,table.concat(failures,"\n"))
end
