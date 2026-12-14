local _,A=...
A.soundChoices={{"wooty","Wooty woot!"},{287276,"Gold looted"},{8959,"Raid warning"},
    {3175,"Map ping"},{5274,"Auction house bell"},{"goblin","Goblin hellos"},
    {12889,"Timer bell"},{5275,"Auction house close"},{3081,"Whisper"},{1221,"Pearl pickup"}}

-- Four individual files in the game's Gruff Goblin greetings sound kit, 5958.
local greetings={550785,550781,550778,550773}
A.soundChannels={{"Master","Master"},{"SFX","Effects"},{"Music","Music"},{"Ambience","Ambience"},{"Dialog","Dialog"}}
local nextGreeting=1
function A.playAlert(choice,preview)
    local channel=A.db.soundChannel
    local played
    if choice=="wooty" and PlaySoundFile then
        played=PlaySoundFile("Interface\\AddOns\\WootyLockpicking\\Sounds\\wooty-woot.mp3",channel)
    elseif choice=="goblin" and PlaySoundFile then
        played=PlaySoundFile(greetings[nextGreeting],channel)
        nextGreeting=nextGreeting%#greetings+1
    elseif type(choice)=="number" and PlaySound then
        -- Native files are fallbacks for the same Forever sound kits.
        played=PlaySound(choice,channel)
        if choice==287276 and played==false and PlaySoundFile then played=PlaySoundFile(567413,channel) end
        if choice==1221 and played==false and PlaySoundFile then
            played=PlaySoundFile(567568,channel)
        end
    end
    if played==false and preview then A.print("This sound could not be played on this client.") end
end

-- Both previews and detections use the chosen game channel at its normal volume.
local lastAlert
function A.rogueAlert(isLocal,preview)
    local mode=A.db.rogueSound
    if not preview then
        if not A.open or (IsInInstance and IsInInstance()) then return end
        if mode~="all" and not (mode=="local" and isLocal) then return end
        if lastAlert and time()-lastAlert<5 then return end
        lastAlert=time()
    end
    local channel=A.db.rogueChannel
    local ok,played
    if C_Sound and C_Sound.PlaySoundWithOptions then
        ok,played=pcall(C_Sound.PlaySoundWithOptions,{soundKitID=3325,uiSoundSubType=channel})
    elseif C_Sound and C_Sound.PlaySound then
        ok,played=pcall(C_Sound.PlaySound,3325,channel)
    elseif PlaySound then
        ok,played=pcall(PlaySound,3325,channel)
    end
    if preview and (not ok or played==false) then A.print("The Stealth sound could not play on this client.") end
end
