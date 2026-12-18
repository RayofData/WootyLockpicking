-- Fresh client state with synthetic Forever first names and surnames only.
return function(A,eq,fire,advance,objects,chat,invites)
    local H,key=A.history,A.identity.Key
    local function reset()
        A.setOpen(false)
        A.rows,A.order,A.session,A.trade={},{},{},nil
        A.init({})
        A.db.showPopup=false A.db.sound=false
        A.setOpen(true)
    end
    IsInGroup=function() return false end
    IsInGuild=IsInGroup
    IsInRaid=IsInGroup
    IsInInstance=IsInGroup
    InCombatLockdown=IsInGroup
    GetNumSubgroupMembers=function() return 0 end
    GetNumGroupMembers=GetNumSubgroupMembers
    GetRealZoneText=function() return "Ironforge" end
    C_SkillInfo={GetSkillLineInfoByID=function() return {rank=180,maxRank=300} end}
    local function whisper(n,s) fire("CHAT_MSG_WHISPER",s,n) return A.rows[key(n)] end
    local function incoming(n) fire("PARTY_INVITE_REQUEST",n,false,false,false,true,false,false,"Player-4-77",false) end
    local declined,base=0,#invites
    local after=C_Timer.After
    local later={}
    C_Timer.After=function(delay,fn) later[#later+1]=fn end
    local function flush()
        local callbacks=later later={}
        for _,fn in ipairs(callbacks) do fn() end
    end
    C_PartyInfo.DeclineInvite=nil
    DeclineGroup=function() declined=declined+1 end
    C_FriendList={GetNumFriends=function() return 1 end,GetFriendInfoByIndex=function()
        return {name="Cora Ash",connected=true,area="Ironforge",className="Mage"} end}
    reset()
    H.ad("Trade","ad","Open")
    A.db.autoInvite=true
    incoming("Cora Ash")
    eq(declined,0,"reverse switch off")
    local party=A.rows[key("Cora Ash")]
    eq(party.source,"PARTY_INVITE","card without decline")
    eq(#invites,base,"no outgoing invitation")
    A.db.autoInvite=false
    A.db.reverseInvite=true
    incoming("Cora Ash")
    eq(declined,1,"direct local incoming invite after ad declined")
    incoming("Cora Ash")
    eq(declined,1,"no duplicate decline")
    eq(#invites,base,"decline independent of ordinary invites")
    flush()
    eq(#invites,base,"no reversal after an ad")
    eq(whisper("Cora Ash","hi"),party,"first whisper keeps party card")
    eq(#A.db.requests,1,"one party request")
    A.db.inviteKeywords="silver fox"
    whisper("Cora Ash","Silver fox")
    eq(invites[base+1],"Cora Ash","later keyword authorizes invite")
    incoming("Cora Ash") flush()
    eq(#invites,base+1,"no reverse invite loop")
    eq(A.rows[key("Cora Ash")].request.adReply,H.opening.last.id,"direct invitation linked to ad")
    A.db.autoInvite=true
    local first=whisper("Frost Leaf","Iron Lockbox in IF")
    incoming("Frost Leaf") flush()
    eq(declined,2,"whisper first, decline once")
    eq(A.rows[first.key],first,"whisper first retains card")
    eq(#A.db.requests,2,"one request per sender")
    eq(#invites,base+1,"neither route invites")
    local decline=DeclineGroup
    DeclineGroup=function() return false end
    incoming("Autumn Leaf") flush()
    eq(A.rows[key("Autumn Leaf")].source,"PARTY_INVITE","failed decline retains card")
    eq(#invites,base+1,"failed decline never reverses")
    DeclineGroup=decline
    reset()
    A.db.autoInvite=true A.db.reverseInvite=true
    -- A local LP request now qualifies on its own. Simulate a pending
    -- prompt so the first possible send is still the deferred return invite.
    C_PartyInfo.CanInvite=function() return false end
    whisper("Lena Elm","LP? I'm in IF")
    incoming("Lena Elm")
    C_PartyInfo.CanInvite=nil
    eq(#invites,base+1,"wait for the prompt to close")
    flush()
    eq(invites[base+2],"Lena Elm","incoming invite after local whisper without named box")
    whisper("Nia Moss","Iron Lockbox in IF")
    eq(invites[base+3],"Nia Moss","standard invite unchanged")
    incoming("Nia Moss") flush()
    eq(#invites,base+3,"already sent stays sent")
    C_PartyInfo.CanInvite=function() return false end
    whisper("Luna Ivy","LP? I'm in IF")
    incoming("Luna Ivy")
    C_PartyInfo.CanInvite=nil
    A.db.blocked[key("Luna Ivy")]={}
    flush()
    eq(#invites,base+3,"recheck block during deferral")
    local d=declined
    whisper("Far Rose","LP? I'm in SW") incoming("Far Rose")
    whisper("Sky Reed","Mithril Lockbox in IF") incoming("Sky Reed")
    A.db.reverseInvite=false
    incoming("No Contact")
    A.db.reverseInvite=true
    H.ad("Trade","ad","Open")
    A.db.blocked[key("Cora Ash")]={}
    incoming("Cora Ash")
    fire("PARTY_INVITE_REQUEST","Party Role",true)
    flush()
    eq(declined,d,"remote, above-skill, cold, blocked and role invitations pass through")
    reset()
    A.db.autoInvite=true A.db.reverseInvite=true
    A.db.adReplies=false A.db.channels.WHISPER=false
    C_PartyInfo.CanInvite=function() return false end -- game may still have an incoming prompt
    incoming("Cora Ash")
    eq(declined,d+1,"direct invite declined without ad, whisper or recognition switches")
    C_PartyInfo.CanInvite=function() return true end
    flush()
    eq(invites[base+4],"Cora Ash","only one deferred invite for direct caller")
    eq(A.rows[key("Cora Ash")].request.adReply,nil,"no invented ad credit")
    A.dismiss(key("Cora Ash"))
    incoming("Cora Ash") flush()
    eq(#invites,base+4,"no reverse retry after dismissal")
    local who,found={},{}
    C_FriendList={SendWho=function(q) who[#who+1]=q end,
        GetNumWhoResults=function() return #found end,GetWhoInfo=function(i) return found[i] end}
    local function result(name,area)
        found={{fullName=name,area=area or "Ironforge",level=41,filename="MAGE"}}
        fire("WHO_LIST_UPDATE")
    end
    incoming("Pear Lake")
    eq(declined,d+2,"unknown direct caller declined before lookup")
    flush()
    eq(#who,1,"check the unknown caller after decline")
    result("Different Name")
    eq(#invites,base+4,"no location no invitation")
    result("Pear Lake") flush()
    eq(invites[base+5],"Pear Lake","matching local result allows return invite")
    advance(6)
    incoming("Lark View") flush()
    result("Lark View","Stormwind City") flush()
    eq(#invites,base+5,"no distant invite back")
    advance(6)
    A.db.channels.WHISPER=true
    A.db.inviteKeywords="silver fox"
    whisper("Star Seeker","Silver fox please")
    incoming("Star Seeker")
    eq(#who,3,"reuse keyword lookup")
    result("Star Seeker")
    eq(declined,d+4,"decline once for shared lookup")
    eq(#invites,base+5,"same-key lookup cannot bypass deferral")
    flush()
    eq(invites[base+6],"Star Seeker","keyword and reverse invite only once")
    eq(A.rows[key("Star Seeker")].request.keywordInvite,true,"customer tracked")
    A.db.adReplyIgnore="no thanks"
    whisper("June View","no thanks")
    incoming("June View") flush()
    eq(declined,d+4,"ignored reply cannot turn into a direct invite")
    advance(6)
    incoming("Cedar Dove") flush()
    A.db.reverseInvite=false
    result("Cedar Dove") flush()
    eq(#invites,base+6,"disabling while looking up cancels invite back")
    A.db.reverseInvite=true A.db.autoInvite=false
    incoming("Ruby Spring")
    A.setOpen(false) A.db.autoInvite=true
    incoming("Ruby Spring")
    eq(declined,d+5,"closed or either switch disabled leaves invitations alone")
    C_PartyInfo.CanInvite=nil
    C_Timer.After=after
end
