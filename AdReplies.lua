-- Quantity is an estimate. It never determines whether a whisper qualifies.
local _,A=...
local function normalize(s)
    return s:lower():gsub("’","'"):gsub("'",""):gsub("[^%w\128-\255]+"," "):match("^%s*(.-)%s*$")
end
local function listed(text,phrases)
    local padded=" "..text.." "
    for raw in (phrases or ""):gmatch("[^,]+") do
        local phrase=normalize(raw)
        if phrase~="" and padded:find(" "..phrase.." ",1,true) then return true end
    end
    return false
end
local counts={}
for n,word in ipairs({"one","two","three","four","five","six","seven","eight","nine","ten",
    "eleven","twelve","thirteen","fourteen","fifteen","sixteen","seventeen","eighteen","nineteen","twenty"}) do
    counts[word]=n
end
local suffixes={[""]=true,here=true,["for you"]=true,["to open"]=true,["to pick"]=true,
    ["to unlock"]=true,["can you open them"]=true,["can you open"]=true,["can you pick them"]=true,
    ["need opened"]=true,["need opening"]=true,["to be opened"]=true,["need picked"]=true}
local function clean(s)
    return (s:gsub("^hey ",""):gsub("^hi ",""):gsub("^hello ",""):gsub("^please ",""):gsub("^pls ","")
        :gsub("^plz ",""):gsub(" please$",""):gsub(" pls$",""):gsub(" plz$",""):gsub(" thanks$",""))
end
local function quantity(s)
    local rest=s:gsub("^actually ",""):gsub("^make that ",""):gsub("^correction ","")
        :gsub("^i have got ",""):gsub("^ive got ",""):gsub("^i got ","")
        :gsub("^i have ",""):gsub("^ive ",""):gsub("^have ",""):gsub("^got ","")
    local num,tail=rest:match("^(%w+)%s*(.*)$")
    -- Skip a stray article only before "one" with a request ending checked below.
    if num=="a" then num,tail=tail:match("^(one) (need .+)$") end
    if not num then return end
    local n=counts[num] or (num:match("^%d%d?$") and tonumber(num))
    if not n or n<1 then return end
    tail=(tail.." "):gsub("^lock ?boxes ",""):gsub("^junkboxes ","")
        :gsub("^boxes ",""):gsub("^box ",""):gsub("^lock ?box ","")
        :gsub("^junkbox ",""):match("^%s*(.-)%s*$")
    if suffixes[tail] then return n end
end
A.replyHelp="Even “hey” or “?” counts. “I got 5” adds an estimate. Only a configured whisper keyword can trigger an automatic invite for an ad reply."
function A.replyDuration(minutes)
    return minutes..(minutes==1 and " minute" or " minutes")
end
function A.recentAd()
    local ad=A.open and A.history.openingAd()
    if ad then
        local age=time()-ad.at
        if age>=0 and age<A.db.adReplyMinutes*60 then
            if A.db.adReplies then return ad end
        else
            A.history.opening.suppressed=nil
        end
    end
end
-- Return the ignore decision even without a recent ad. Keyword invites and
-- location follow-ups must use the same punctuation and phrase rules.
function A.matchAdReply(message,src,city)
    if src~="WHISPER" and src~="BN" then return end
    local text=normalize(message)
    if listed(text,A.db.adReplyIgnore) then return nil,nil,true end
    -- Parse estimates on follow-ups too, even after the window ends.
    local s=clean(text)
    if city then
        s=s:gsub(" in [%a ]+$",""):gsub(" at [%a ]+$","")
        s=clean(s)
    end
    local n
    if not message:find("[$#%-]%s*%d") then n=quantity(s) end
    return A.recentAd()~=nil,n
end
function A.estimateLabel(q)
    if q then return q..(q==1 and " box" or " boxes").." · Type unknown" end
    return "Box unknown"
end
