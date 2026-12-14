-- Secondary evidence for a personal box opened from the shop bar. Compare
-- stack totals across all bags so sorting and merging stacks are neutral.
-- These short-lived snapshots never go into SavedVariables.
local _,A=...
local function contents(bag,slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local v=C_Container.GetContainerItemInfo(bag,slot)
        if A.IsSecret(v) then return false end
        if v then return v.itemID,v.stackCount,v.hyperlink end
    elseif GetContainerItemInfo then
        local icon,n,_,_,_,_,link,_,_,id=GetContainerItemInfo(bag,slot)
        if icon then return id,n,link end
    end
end
local function balance()
    local v=GetMoney and GetMoney()
    if not A.IsSecret(v) and type(v)=="number" then return v end
end
local function snapshot()
    local size=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    if not size or not (C_Container and C_Container.GetContainerItemInfo or GetContainerItemInfo) then return end
    local t={counts={},names={},copper=balance()}
    for bag=0,NUM_BAG_SLOTS or 4 do
        local n=size(bag)
        if A.IsSecret(n) or type(n)~="number" then return end
        for slot=1,n do
            local id,q,link=contents(bag,slot)
            if A.IsSecret(id,q,link) or id==false then return end
            if id or q or link then
                link=A.text(link)
                id=id or (link and tonumber(link:match("item:(%d+)")))
                if type(id)~="number" or type(q)~="number" or q<1 then return end
                t.counts[id]=(t.counts[id] or 0)+q
                if link then t.names[id]=link:match("%[(.-)%]") end
            end
        end
    end
    return t
end
local function blocked()
    for _,name in ipairs({"MailFrame","MerchantFrame","BankFrame","GuildBankFrame","AuctionHouseFrame","AuctionFrame"}) do
        local f=_G[name]
        if f and f.IsShown and f:IsShown() then return true end
    end
end
function A.beginBagCheck(ref)
    if not ref.id or A.trade or A.mail.protect(ref) or blocked() then return end
    local before=snapshot()
    if before and before.counts[ref.id] then return before end
end
function A.checkBagChanges(s)
    local before=s.before
    if not before or not s.removedAt or s.conflict or s.fromItem==false or s.autoLoot==false
        or A.trade or A.mail.protect(s.ref) or blocked() then return end
    local now=GetTime()
    if now-s.seen>4 or now-s.removedAt>1 then return end
    local after=snapshot()
    if not after then return end
    local id=s.ref.id
    if (after.counts[id] or 0)~=before.counts[id]-1 then return end
    -- A simultaneous transfer, sale or second item use makes the result
    -- ambiguous. Prefer an incomplete record to an invented one.
    for k,n in pairs(before.counts) do
        if k~=id and (after.counts[k] or 0)<n then s.before=nil return end
    end
    local gains={}
    for k,n in pairs(after.counts) do
        local increase=n-(before.counts[k] or 0)
        if increase>0 then
            local name=after.names[k] or before.names[k] or ("Item "..k)
            gains[#gains+1]={id=k,name=name,amount=increase}
        end
    end
    -- A change to the wallet alone doesn't establish a box opening. Require
    -- a positive item change, an item loot window or a matching receipt.
    if #gains==0 and not (s.fromItem or s.bagRow or s.totals or (s.sawLoot and s.maxSlot>0)) then return end
    if before.copper and after.copper and after.copper>before.copper and not s.sharedMoney then
        gains[#gains+1]={coin=true,amount=after.copper-before.copper}
    end
    return gains
end
