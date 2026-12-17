-- Exercise overlapping shop events in a fresh client, independently of the CSV fixtures.
return function(A,eq,fire,advance,objects,invited,units)
    local name="Test Visitor"
    local key=A.identity.Key(name)
    local H=A.history
    local function whisper(text)
        fire("CHAT_MSG_WHISPER",text,name)
        return A.rows[key]
    end
    local function ad() return H.ad("Trade","ad","Open") end
    local function result() fire("CHAT_MSG_SYSTEM",name..": Level 45 - Stormwind City") end
    local function click(b) b.scripts.OnClick(b,"LeftButton") end
    local function inviteClick()
        for _,o in ipairs(objects) do
            if o.inv and o.data==A.rows[key] then click(o.inv) return end
        end
        error("missing invite button")
    end
    local failures={}
    local invite=C_PartyInfo.InviteUnit
    local inGroup,inRaid=IsInGroup,IsInRaid
    local getSize,leader=GetNumGroupMembers,UnitIsGroupLeader
    local function check(label,fn)
        C_FriendList={SendWho=function() end}
        C_PartyInfo.InviteUnit=invite
        IsInGroup,IsInRaid=inGroup,inRaid
        GetNumGroupMembers,UnitIsGroupLeader=getSize,leader
        A.setOpen(false)
        A.rows,A.order,A.session={},{},{}
        A.init({})
        A.db.showPopup=false A.db.sound=false
        A.setOpen(true)
        local ok,err=pcall(fn,#invited)
        if not ok then failures[#failures+1]=label.." - "..tostring(err) end
    end

    for _,rule in ipairs({"ban","adReplyIgnore"}) do
        check(rule.." follow-up",function(n)
            A.db[rule]="no thanks"
            A.db.inviteKeywords="inv"
            ad()
            local r=whisper("inv")
            whisper("no thanks in SW")
            eq(#invited,n,"excluded whisper cannot authorize an invite")
            eq(r.zone,nil,"excluded location not retained")
            whisper("I'm in SW")
            eq(#invited,n+1,"real follow-up can confirm location")
        end)
    end
    check("ordinary ban",function(n)
        A.db.autoInvite=true A.db.ban="spam"
        whisper("Need Iron Lockbox")
        whisper("spam in SW")
        eq(#invited,n,"banned location on ordinary card")
        whisper("in SW")
        eq(#invited,n+1,"valid ordinary update")
    end)
    check("ignored keyword",function(n)
        A.db.adReplyIgnore="don't invite" A.db.inviteKeywords="invite"
        whisper("dont invite in SW")
        eq(#invited,n,"ignore uses the same apostrophe normalization as ad replies")
        A.db.autoInvite=true
        whisper("Need Iron Lockbox in SW, don't invite")
        eq(#invited,n+1,"ordinary match independent of ad reply phrases")
    end)
    for _,src in ipairs({"WHISPER","BN"}) do
        check(src.." disabled",function(n)
            A.db.inviteKeywords="inv"
            ad()
            A.hear("inv",name,src)
            A.db.channels[src]=false
            result()
            eq(#invited,n,"disabled channel blocks delayed automatic invite")
            eq(A.rows[key].zone,"Stormwind City","lookup still updates the card")
        end)
    end
    check("waiting party",function(n)
        A.db.autoInvite=true
        local group=IsInGroup
        IsInGroup=function() return true end
        GetNumGroupMembers=function() return 5 end
        A.hear("Need Iron Lockbox in SW",name,"TRADE")
        IsInGroup=group
        eq(A.rows[key].waiting,true,"full party queues first invite")
        A.db.channels.TRADE=false
        A.tick()
        eq(#invited,n,"disabled Trade cancels automatic wait")
        eq(A.rows[key].waiting,nil,"wait consumed")
    end)
    for _,reject in ipairs({false,true}) do
        check(reject and "rejected lookup race" or "grouped lookup race",function(n)
            A.db.inviteKeywords="inv"
            ad()
            local queries,attempts=0,0
            C_FriendList={SendWho=function() queries=queries+1 end}
            C_PartyInfo.InviteUnit=function(who)
                attempts=attempts+1
                if reject then return false end
                return invite(who)
            end
            local r=whisper("inv")
            inviteClick()
            whisper("in SW")
            if not reject then fire("CHAT_MSG_SYSTEM",name.." is already in a group.") end
            advance(1)
            result()
            C_PartyInfo.InviteUnit=invite
            eq(queries,1,"one click starts one lookup")
            eq(attempts,1,"late result cannot retry")
            eq(r.level,45,"player information still updated")
            inviteClick()
            eq(#invited,n+(reject and 1 or 2),"explicit retry works")
        end)
    end
    check("manual lookup",function(n)
        ad()
        whisper("inv")
        inviteClick()
        result() result()
        eq(#invited,n+1,"manual lookup still invites once")
    end)
    check("external invite during lookup",function(n)
        ad()
        whisper("inv")
        inviteClick()
        fire("CHAT_MSG_SYSTEM","You have invited "..name.." to join your group.")
        fire("CHAT_MSG_SYSTEM",name.." is already in a group.")
        result()
        eq(#invited,n,"external invite consumes pending lookup")
        inviteClick()
        eq(#invited,n+1,"manual retry after external invite")
        advance(301)
        inviteClick()
        fire("CHAT_MSG_SYSTEM","You have invited "..name.." to join your party.")
        fire("CHAT_MSG_SYSTEM",name.." is already in a group.")
        result()
        eq(#invited,n+1,"outside invite consumes a pending manual retry too")
    end)
    check("keyword boundary independent of advertisement",function(n)
        A.db.inviteKeywords="inv"
        local first=ad()
        whisper("inv")
        advance(300) ad()
        whisper("in SW")
        eq(#invited,n+1,"original keyword still eligible at five minutes")
        eq(A.rows[key].adReply,first.id,"later post cannot change credit")
    end)
    check("expired reply",function(n)
        ad() advance(110) whisper("inv")
        advance(11) ad() result()
        eq(#invited,n,"new advertisement cannot renew old reply")
    end)
    check("closed opening",function(n)
        A.db.inviteKeywords="inv"
        ad() whisper("inv")
        A.setOpen(false) advance(40) A.setOpen(true)
        ad() result()
        eq(#invited,n,"new opening cannot authorize old contact")
    end)
    check("linked correction",function()
        local r=whisper("Need 225 LP")
        whisper("|Hitem:4634|h[Iron Lockbox]|h")
        eq(r.box.need,70,"linked box on card")
        eq(r.request.need,70,"linked correction replaces numeric requirement")
        eq(#A.db.requests,1,"same request")
        eq(A.exportTable("requests"):find(",Iron Lockbox,70,",1,true)~=nil,true,"corrected skill exported")
    end)
    check("linked new detail",function()
        ad()
        local r=whisper("inv")
        whisper("|Hitem:4634|h[Iron Lockbox]|h")
        eq(r.request.need,70,"link fills missing skill")
    end)
    check("UTF-8 quantities",function()
        local r=whisper("Need 2 × Iron Lockbox and Steel Lockbox × 3")
        eq(r.request.types[1].quantity,2,"quantity before name")
        eq(r.request.types[2].quantity,3,"quantity after name")
    end)

    check("Market updates",function()
        A.Options.Toggle("stats")
        for _,o in ipairs(objects) do
            if o.txt=="Market" and o.scripts.OnClick then click(o) break end
        end
        local summary
        for _,o in ipairs(objects) do if o.txt:match("^Requests   0") then summary=o break end end
        assert(summary,"open Market")
        local r=whisper("Need Iron Lockbox in SW")
        A.tick()
        eq(summary.txt:match("^Requests   1")~=nil,true,"new request after tick")
        A.invite(r,true)
        A.tick()
        eq(summary.txt:find("Invited   1",1,true)~=nil,true,"invite after tick")
        advance(30) A.tick()
        eq(summary.txt:find("Not accepted   1",1,true)~=nil,true,"invitation timeout")
        H.noteJoin(key) A.tick()
        eq(summary.txt:find("Accepted   1",1,true)~=nil,true,"late join supersedes timeout")
        A.dismiss(key,false,"false_positive") A.tick()
        eq(summary.txt:match("^Requests   0")~=nil,true,"correction after tick")
        ad() A.tick()
        eq(summary.txt:find("My ads   1",1,true)~=nil,true,"new ad after tick")
        A.Options.Toggle()
    end)
    check("who batch",function()
        C_FriendList={GetNumWhoResults=function() return 10 end,
            GetWhoInfo=function(i) return {fullName="Visitor "..string.char(64+i),area="Ironforge"} end}
        local refresh,count=A.UI.refreshPlayerTooltip,0
        A.UI.refreshPlayerTooltip=function() count=count+1 end
        fire("WHO_LIST_UPDATE")
        A.UI.refreshPlayerTooltip=refresh
        eq(count,1,"one tooltip refresh per result batch")
        eq(A.playerInfo("Visitor J").zone,"Ironforge","last entry cached")
    end)
    check("filter snapshots",function()
        local skill,zone=A.skill,A.zone
        local skills,zones=0,0
        A.skill=function() skills=skills+1 return skill() end
        A.zone=function() zones=zones+1 return zone() end
        A.updateFilters()
        local empty=skills
        for i=1,8 do A.hear("Need Iron Lockbox in SW","Buyer "..string.char(64+i),"TRADE") end
        skills,zones=0,0
        A.updateFilters()
        A.skill,A.zone=skill,zone
        eq(empty,0,"no rank scan for empty queue")
        eq(skills,1,"one skill lookup per filter pass")
        eq(zones,1,"one zone lookup per filter pass")
    end)
    check("business periods",function()
        local now=time()
        local week=7*86400
        local first={tip=1,at=now-week-1,box={}}
        local second={tip=2,at=now-week,box={}}
        local third={tip=3,at=now}
        local fourth={tip=4,at=now,box={}}
        A.db.jobs={{key="a",name="A",trades={first,second,third},tip=6},
                   {key="b",name="B",trades={fourth},tip=4}}
        A.session[third]=true
        local original,reads=date,0
        date=function(fmt,at)
            if fmt=="%Y-%m-%d" then reads=reads+1 end
            return original(fmt,at)
        end
        local report=A.report()
        date=original
        for _,p in ipairs({{"today","Today"},{"session","This session"},{"week","Last 7 days"},{"all","All time"}}) do
            local gold,boxes,jobs=A.totals(p[1],now)
            local expected=("%s   |cfff1d58b%s|r   %d jobs   %d boxes"):format(p[2],A.money(gold),jobs,boxes)
            eq(report:find(expected,1,true)~=nil,true,"report agrees with "..p[1].." totals")
        end
        eq(reads,5,"one date per trade plus today")
    end)
    check("roster batch",function()
        for i=1,10 do A.hear("Need Iron Lockbox","Buyer "..string.char(64+i),"TRADE") end
        IsInRaid=function() return true end
        IsInGroup=IsInRaid
        UnitIsGroupLeader=function() return false end
        GetNumGroupMembers=function() return 40 end
        for i=1,40 do units["raid"..i]={"Other",string.char(65+i%25)..string.char(65+math.floor(i/25)),50} end
        local read,count=UnitFullName,0
        UnitFullName=function(u) count=count+1 return read(u) end
        fire("GROUP_ROSTER_UPDATE")
        UnitFullName=read
        eq(count,40,"single roster scan for ten unrelated cards")

        -- Two unit tokens can briefly return the same name. A repaint must
        -- use the same target as an individual lookup and never confirm a join.
        units.raid1={"Buyer","J",50}
        units.raid2={"Buyer","J",50}
        local row=A.rows[A.identity.Key("Buyer J")]
        H.noteInvite(row.key,row.request)
        A.refresh()
        local target
        for _,o in ipairs(objects) do
            if o.data==row and o.target then target=o.target:GetAttribute("unit") end
        end
        eq(target,"raid1","ordinary redraw targets the first matching unit")
        eq(row.request.acceptedAt,nil,"redrawing the board cannot accept an invite")
        fire("GROUP_ROSTER_UPDATE")
        eq(row.request.acceptedAt,time(),"roster event confirms the join")
    end)
    assert(#failures==0,table.concat(failures,"\n"))
end
