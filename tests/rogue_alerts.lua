-- Run against the loaded addon and its registered slash command. No live audio.
return function(A,eq,fire,advance,chat,invites)
    local oldZone,oldInstance,oldPrint=GetRealZoneText,IsInInstance,A.print
    local oldSound,oldPlay,oldFile=C_Sound,PlaySound,PlaySoundFile
    local oldWho,oldDecline,oldSet,oldCVar=C_FriendList,DeclineGroup,SetCVar,C_CVar
    local here="Stormwind City"
    GetRealZoneText=function() return here end
    A.setOpen(false)
    A.rows,A.order,A.session,A.trade={},{},{},nil
    A.init({})
    A.setOpen(true)
    advance(6)
    local db=A.db
    db.rogueChannel="Dialog"
    local sounds,output={},{}
    A.print=function(s) output[#output+1]=s end
    local function record(options)
        sounds[#sounds+1]=options
        return true,17
    end
    C_Sound={PlaySoundWithOptions=record}
    local function checkSound(level)
        local o=sounds[#sounds]
        eq(o and o.soundKitID,3325,"original Stealth kit")
        eq(o.uiSoundSubType,"Dialog","selected advert channel")
        eq(o.volumeOverride,level,"Stealth volume override")
    end
    local sw,iforge,unknown="Rogue LFW lockpicking in SW","Rogue LFW lockpicking in IF","Rogue LFW lockpicking"
    local function offer(message,id)
        A.hear(message,"Maple Leaf","TRADE","Trade",nil,id)
    end
    local function heard(message,level)
        advance(5)
        local count=#sounds
        offer(message)
        eq(#sounds,count+1,message.." real playback")
        checkSound(level)
    end
    offer(sw)
    eq(#sounds,0,"off")
    db.rogueSound="local"
    offer(iforge) offer(unknown)
    eq(#sounds,0,"local excludes remote and unknown")
    heard(sw,nil)
    db.rogueSound="all"
    heard(iforge,0.5)
    heard(iforge,0.5)
    heard(unknown,0.5)
    heard(sw,nil)
    A.rogueAlert(false,true)
    checkSound(nil)

    local slash=SlashCmdList.WOOTYLOCKPICKING
    local function run(command,plays,...)
        output={}
        local count=#sounds
        slash(command)
        eq(#sounds-count,plays,command.." playback count")
        local text=table.concat(output," ")
        for _,part in ipairs({...}) do
            eq(text:find(part,1,true)~=nil,true,command.." expected "..part.." in "..text)
        end
    end
    local function test(message,plays,...)
        run("ad test "..message,plays,"[WLP Test]",message,...)
    end
    local menu,menus=A.adMenu,0
    A.adMenu=function() menus=menus+1 end
    run("ad",0)
    run("ad test",0,"/wlp ad test <message>")
    run("AD TEST   ",0,"/wlp ad test <message>")
    run("help",0,"/wlp ad test <message>")
    run("test Need a rogue to open my lockbox",0,"Match")
    eq(menus,1,"only plain ad opens the menu")
    A.adMenu=menu

    local writes=0
    local function unexpected() writes=writes+1 end
    C_FriendList={SendWho=unexpected}
    DeclineGroup,SetCVar,C_CVar=unexpected,unexpected,{SetCVar=unexpected}
    local sent,invited=#chat,#invites
    local ad=A.history.ad("Trade","ad","Synthetic offer")
    local rows=#db.history.competition
    local function snapshot(value)
        if type(value)~="table" then return type(value)..":"..tostring(value) end
        local parts={}
        for k,v in pairs(value) do parts[#parts+1]=snapshot(k).."="..snapshot(v) end
        table.sort(parts)
        return "{"..table.concat(parts,",").."}"
    end
    local before=snapshot(db)
    test("Rogue LFW in SW",0,"Suppressed",'Try adding "lockpicking"')
    test("WTS linen cloth",0,"Suppressed")
    test("Need a rogue to open my lockbox",0,"Suppressed")
    test(iforge,1,"Ironforge","Stormwind City","Remote","All Rogues","Quiet","Dialog","accepted")
    checkSound(0.5)
    test(iforge,1,"Remote","Quiet")
    checkSound(0.5)
    test(sw,1,"Local","Normal")
    checkSound(nil)
    test(unknown,1,"Unknown","Quiet")
    checkSound(0.5)
    test("Free lockpicking in Org",1,"Orgrimmar","Remote","Quiet")
    test("Free lockpicking in SW or Ironforge",1,"Unknown","Quiet")
    eq(snapshot(db)==before,true,"no saved data or history changes")
    eq(A.recentAd(),ad,"original reply window retained")
    eq(next(A.rows),nil,"no customer cards")
    eq(#chat,sent,"no chat sent")
    eq(#invites,invited,"no invitations")
    eq(writes,0,"no lookups, declines or CVar writes")
    advance(4)
    test(iforge,1,"Quiet")
    local count=#sounds
    offer(iforge,601)
    eq(#sounds,count,"real cooldown still active at four seconds")
    test(sw,1,"Normal")
    advance(1)
    offer(iforge,601)
    eq(#db.history.competition,rows+1,"real duplicate still suppressed")
    offer(sw,602)
    eq(#sounds,count+2,"tests did not restart real cooldown")
    checkSound(nil)
    here="Ironforge"
    test(sw,1,"Remote","Quiet")
    db.cityAliases="forge=Ironforge"
    test("Free lockpicking in Forge",1,"Ironforge","Local","Normal")
    fire("CHAT_MSG_SYSTEM","[Maple Leaf] Level 52 - Ironforge")
    heard(sw,nil)
    eq(db.history.competition[#db.history.competition].zone,"Stormwind City","history retains advertised city")
    test(sw,1,"Remote","Quiet") -- cannot borrow the real sender's sighting
    advance(300)
    heard(sw,0.5)
    db.rogueSound="local"
    test(sw,0,"Local Only","Suppressed")
    test(unknown,0,"Unknown","Suppressed")
    test(iforge,1,"Local","Normal")
    db.rogueSound="off"
    test(iforge,0,"Off","Suppressed")
    db.rogueSound="all"
    db.channels.TRADE=false
    test(iforge,0,"Suppressed","Trade")
    db.channels.TRADE=true
    A.setOpen(false)
    test(iforge,0,"Suppressed","closed")
    A.setOpen(true)
    IsInInstance=function() return true end
    test(iforge,0,"Suppressed","instance")
    IsInInstance=oldInstance

    C_Sound.PlaySoundWithOptions=function(o)
        if o.volumeOverride then error("unsupported option") end
        return record(o)
    end
    test(sw,1,"Normal","Quiet","error","unsupported option")
    checkSound(nil)
    C_Sound.PlaySoundWithOptions=function(o)
        if o.volumeOverride then return false end
        return record(o)
    end
    test(sw,1,"Normal","Quiet","declined")
    C_Sound.PlaySoundWithOptions=function(o) record(o) end
    test(sw,1,"Quiet","requested")
    C_Sound.PlaySoundWithOptions=function() return false end
    test(iforge,0,"Normal","Failed","declined")
    C_Sound.PlaySoundWithOptions=function() error("mock sound failure") end
    test(iforge,0,"Normal","Failed","mock sound failure")
    local function strict(id,channel,...)
        assert(select("#",...)==0,"expected original two arguments")
        return record({soundKitID=id,uiSoundSubType=channel})
    end
    C_Sound={PlaySound=strict}
    test(sw,1,"Quiet","unavailable","Normal")
    test(iforge,1,"Normal")
    C_Sound,PlaySound,PlaySoundFile=nil,strict,strict
    test(sw,1,"Normal","accepted")
    checkSound(nil)
    A.playAlert(5274)
    eq(sounds[#sounds].soundKitID,5274,"customer sound unchanged")
    eq(sounds[#sounds].uiSoundSubType,db.soundChannel,"separate customer channel")
    A.playAlert("wooty")
    eq(sounds[#sounds].soundKitID,"Interface\\AddOns\\WootyLockpicking\\Sounds\\wooty-woot.mp3","original MP3 path")
    PlaySound=nil
    test(iforge,0,"Failed","unavailable")
    GetRealZoneText,A.print=oldZone,oldPrint
    C_Sound,PlaySound,PlaySoundFile=oldSound,oldPlay,oldFile
    C_FriendList,DeclineGroup,SetCVar,C_CVar=oldWho,oldDecline,oldSet,oldCVar
end
