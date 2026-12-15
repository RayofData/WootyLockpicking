-- Short replies are useful only in direct messages after one of our own ads.
-- Their quantities are estimates, never completed trade counts or skill ranks.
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
local phrases={
    "inv","invite","inv me","invite me","send invite","can i get an invite","can i get an inv","can you invite me","inv please","can i get inv",
    "where are you","where are u","where you at","where are you at","where u at","where r u",
    "where","location","whereabouts","still available","are you still available","you still available",
    "still there","available","are you available","still avail","how much","how much per","how much per box","how much do you charge","price","how much each"
}
local short={}
for _,phrase in ipairs(phrases) do short[phrase]=true end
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
    local rest=s:gsub("^i have got ",""):gsub("^ive got ",""):gsub("^i got ","")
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
    if suffixes[tail] or short[tail] then return n end
end
A.replyHelp="Examples: “I got 5”, “I have two”, “3 here”, “inv”, “where are you?”, “still available?” and “how much?”"
function A.recentAd(id)
    local ad=A.open and A.history.openingAd(id)
    if ad then
        local age=time()-ad.at
        if age>=0 and age<=300 then return ad end
    end
end
-- Return the ignore decision even without a recent ad. Keyword invites and
-- location follow-ups must use the same punctuation and phrase rules.
function A.matchAdReply(message,src,normal,reason,city)
    if src~="WHISPER" and src~="BN" then return end
    local text
    if A.db.adReplyIgnore~="" then
        text=normalize(message)
        if listed(text,A.db.adReplyIgnore) then return nil,nil,true end
    end
    if not A.db.adReplies or not A.recentAd() then return end
    if not normal and reason~="no lockpicking request" and reason~="no buyer wording" then return end
    text=text or normalize(message)
    if text=="" then return end
    -- Strip a recognized location suffix for matching only. Shop.lua still
    -- checks the original message and the player's actual zone before inviting.
    local s=clean(text)
    if city then
        s=s:gsub(" in [%a ]+$",""):gsub(" at [%a ]+$","")
        s=clean(s)
    end
    local n=quantity(s)
    if normal or n or short[s] or listed(text,A.db.adReplyExtra) then return true,n end
end
function A.estimateLabel(q)
    if q then return q..(q==1 and " box" or " boxes").." · Type unknown" end
    return "Box unknown"
end
