local _, A = ...
-- Preserve the published enemy-level examples from 0.4. Fishing records pair a
-- representative zone's character levels with the minimum effective Fishing skill
-- for those waters (Wetlands, Stranglethorn coast, Tanaris, Bay of Storms).
local levels={
    [4632]="24–26",[4633]="28–31",[4634]="31–35",[4636]="34–40",[4637]="42–47",
    [4638]="44–47",[5758]="50–55",[5759]="55–59",[5760]="58–62",
    [16882]="24",[16883]="35–36",[16884]="43–44",[16885]="58–59",
    [6354]="20–30",[6355]="30–50",[13875]="40–50",[13918]="42–55",
}
local fishing={[6354]=55,[6355]=130,[13875]=205,[13918]=330}
A.footlockers={
    {name="Battered Footlocker",skill="70–150",ids={179486,179488,179490}},
    {name="Waterlogged Footlocker",skill="70–150",ids={179487,179489,179491}},
    {name="Dented Footlocker",skill="175–225",ids={179492,179494,179496}},
    {name="Mossy Footlocker",skill="175–225",ids={179493,179497}},
    {name="Scarlet Footlocker",skill=250,ids={179498}},
    {name="Syndicate Footlocker",ids={656157}},
}
local footNameByID,footNameByText={},{}
for _,box in ipairs(A.footlockers) do
    footNameByText[box.name:lower()]=box.name
    for _,id in ipairs(box.ids) do footNameByID[id]=box.name end
end
local itemNameByID,itemNameByText={},{}
for _,box in ipairs(A.catalog) do
    itemNameByID[box[1]]=box[3]
    itemNameByText[box[3]:lower()]=box[3]
end

A.objectSkill={[179486]=70,[179487]=70,[179491]=150,[179498]=250}
A.guideLevels=levels
A.fishingSkills=fishing
-- Additional documented zone bands for the same item. The first pair for each
-- type is the representative value displayed in the compact guide and catalog.
A.additionalWaters={
    [6354]={{"19–30",55},{"20–31",55}},
    [6355]={{"40–50",205}},
    [13875]={{"30–50",130},{"41–56",205},{"41–60",205},{"42–55",205}},
}
function A.excludedContainer(name)
    if type(name)~="string" then return false end
    local lower=name:lower()
    return lower:find("door",1,true) or lower:find("practice",1,true) or lower:find("training",1,true)
end
function A.containerLabel(kind,id,name)
    if A.excludedContainer(name) then return end
    id=tonumber(id)
    if kind=="World" then return footNameByID[id] or (name and footNameByText[name:lower()]) or name end
    if kind=="Bag" then return itemNameByID[id] or (name and itemNameByText[name:lower()]) or name end
end

-- Limit personal collection to the requested box families. Older unrelated
-- records stay intact in saved history but do not affect the new totals.
function A.personalLabel(kind,id,name)
    local label=A.containerLabel(kind,id,name)
    if not label then return end
    local s=label:lower()
    if s:find("footlocker",1,true) or s:find("junkbox",1,true) or s:find("lockbox",1,true)
        or fishing[tonumber(id)] or itemNameByText[s] then return label end
end

-- Older records can have receipts but lack a time. Never turn a pick alone
-- into an opening, or invent an opening time for an old receipt.
function A.wasOpened(r)
    return not not (r.opened or (r.copper or 0)>0 or next(r.items or {}) or r.fullyLooted==true)
end

A.rarityNames={"Poor","Common","Uncommon","Rare","Epic","Legendary","Artifact","Heirloom"}
function A.lootCounts(r,t)
    t=t or {total=0,recipes=0,unknown=0}
    for _,item in pairs(r.items or {}) do
        local meta=A.db.history.items[item.id] or {}
        local qty=item.qty or 0
        local quality=meta.quality
        local band=quality and A.rarityNames[quality+1] and quality or "unknown"
        t.total=t.total+qty
        t[band]=(t[band] or 0)+qty
        -- Recipe is a class. A recipe is also counted in its quality band.
        if meta.classID==9 or meta.class=="Recipe" then t.recipes=t.recipes+qty end
    end
    return t
end

-- Derive the guide from the original ledgers; a reload does not accumulate
-- counters. Keep item IDs and world-object IDs in separate namespaces.
function A.boxGuideRows()
    local rows,byKey,extra={},{},{}
    local function entry(kind,name,group)
        local key=kind..":"..name:lower()
        local row=byKey[key]
        if not row then
            row={name=name,group=group or "Other recorded containers",unlocked=0,opened=0,coins=0,tips=0}
            byKey[key]=row
            local list=group and rows or extra
            list[#list+1]=row
        end
        return row
    end
    for _,box in ipairs(A.catalog) do
        local id,skill,name=unpack(box)
        local group=fishing[id] and "Fishing chests" or name:find("Junkbox",1,true) and "Junkboxes" or "Lockboxes"
        local row=entry("Bag",name,group)
        row.id,row.skill,row.levels,row.fishing=id,skill,levels[id],fishing[id]
    end
    for _,box in ipairs(A.footlockers) do
        entry("World",box.name,"World footlockers").skill=box.skill
    end
    for _,r in ipairs(A.db.personalBoxes) do
        local name=A.personalLabel(r.kind,r.id,r.name)
        if name then
            local row=entry(r.kind,name)
            if r.unlocked then row.unlocked=row.unlocked+1 end
            if A.wasOpened(r) then row.opened=row.opened+1 end
            row.loot=A.lootCounts(r,row.loot)
            row.coins=row.coins+(r.copper or 0)
        end
    end
    for _,job in ipairs(A.db.jobs) do
        local quantities={}
        local verified,tradeTips=0,0
        for _,trade in ipairs(job.trades or {}) do
            tradeTips=tradeTips+(trade.tip or 0)
            local box=trade.box
            if box then
                local name=A.containerLabel("Bag",box.id,box.name)
                if not box.id and name and (name:lower()=="lockbox" or name:lower()=="junkbox" or name:lower()=="locked chest") then name="Unknown box" end
                if name then
                    local row=entry("Bag",name)
                    row.unlocked=row.unlocked+1
                    verified=verified+1
                    quantities[name]=(quantities[name] or 0)+1
                elseif not A.excludedContainer(box.name) then
                    local unknown=entry("Bag","Unknown box")
                    unknown.unlocked=unknown.unlocked+1
                    quantities[unknown.name]=(quantities[unknown.name] or 0)+1
                    verified=verified+1
                end
            end
        end
        local tip=job.tip or tradeTips
        if tip>0 then
            if verified==0 or (job.boxes and job.boxes~=verified) then
                local row=entry("Bag","Unallocated tip")
                row.tips=row.tips+tip
            else
                local shares={}
                local left=tip
                for name,quantity in pairs(quantities) do
                    local amount=math.floor(tip*quantity/verified)
                    left=left-amount
                    shares[#shares+1]={row=entry("Bag",name),amount=amount,remainder=(tip*quantity)%verified}
                end
                -- Largest remainders preserve the receipt total to the last copper.
                table.sort(shares,function(a,b)
                    if a.remainder~=b.remainder then return a.remainder>b.remainder end
                    return a.row.name<b.row.name
                end)
                for i,share in ipairs(shares) do
                    share.row.tips=share.row.tips+share.amount+(i<=left and 1 or 0)
                end
            end
        end
    end
    table.sort(extra,function(a,b) return a.name<b.name end)
    for _,row in ipairs(extra) do rows[#rows+1]=row end
    return rows
end
