-- Each receipt field has its own anchor. The shared bar label is single-line,
-- so a list of boxes must never rely on embedded line breaks in one label.
local _,A=...
local U=A.UI
local summary
local WIDTH,PER_PAGE=382,6
local BODY=WIDTH-24

local function thankAvailable(job)
    return job.thankedCopper==nil or job.tip>job.thankedCopper
end
function A.hideReceipt()
    if summary then summary:Hide() end
end
function A.clearReceipt()
    A.hideReceipt()
    if summary then
        summary.job=nil summary.groups=nil summary.recent=nil
    end
end
function A.thank(job)
    if not job or not thankAvailable(job) then return end
    if A.message(job.tip>0 and "tip" or "free",job) then
        job.thankedCopper=job.tip
        if summary and summary.job==job then
            summary.thank:SetText("Thanked")
            summary.thank:SetEnabled(false)
            A.hideReceipt()
        end
    end
end
function A.refreshMailReceipt(job)
    if summary and summary:IsShown() and summary.job==job then A.showSummary(job) end
end
function A.showLastJob()
    local current=A.trade and A.trade.key and A.activeJob(A.trade.key,time())
    local job=current or A.lastReceipt
    if job then A.showSummary(job) else A.print("No completed jobs yet.") end
end

-- Repeated boxes update an earlier visit, so array position is not recency.
-- Keep only the five newest jobs without sorting or mutating saved history.
local function recentJobs()
    local list={}
    for _,j in ipairs(A.db.jobs) do
        for i=1,5 do
            if A.moreRecent(j,list[i]) then
                table.insert(list,i,j)
                list[6]=nil
                break
            end
        end
    end
    return list
end
local function step(delta)
    if not summary.recent or not summary.position then return end
    local job=summary.recent[summary.position+delta]
    if job then A.showSummary(job) end
end

-- Re-evaluate the address at click time. A stale target must never
-- open a trade with the next player in line.
local function tradeAgain()
    local j=summary.job
    if not j or j~=A.lastReceipt or j.source=="mail" or A.trade or InCombatLockdown() then return end
    local function matches(unit)
        return unit and UnitIsPlayer(unit) and A.identity.Key(A.identity.UnitAddress(unit))==j.key
    end
    local unit=A.inGroup(j.key)
    if not unit and UnitTokenFromGUID and j.customerID then
        for _,c in ipairs(A.db.history.customers) do
            if c.id==j.customerID and c.guid then
                local ok,token=pcall(UnitTokenFromGUID,c.guid)
                if ok then unit=A.text(token) end
                break
            end
        end
    end
    if not matches(unit) then
        if matches("target") then unit="target"
        elseif matches("mouseover") then unit="mouseover"
        else A.print("Target "..j.name.." nearby, then click Trade again.") return end
    end
    if not InitiateTrade then A.print("Trade is unavailable.") return end
    local ok,started=pcall(InitiateTrade,unit)
    if not ok or started==false then A.print("Unable to open trade with "..j.name..".") end
end

local function field(parent,x,width,font,right)
    local f=U.line(parent,x,0,width,font)
    f:SetWordWrap(true)
    f:SetNonSpaceWrap(true)
    f:SetJustifyV("TOP")
    if right then f:SetJustifyH("RIGHT") end
    f.x=x
    return f
end
local function write(f,y,value)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",f.x,-y)
    f:SetHeight(0)
    f:SetText(tostring(value))
    local height=math.max(16,math.ceil(f:GetStringHeight()))
    f:SetHeight(height)
    return height
end
local function columns(parent)
    return {
        box=field(parent,12,234,"GameFontHighlightSmall"),
        skill=field(parent,252,61,"GameFontHighlightSmall",true),
        qty=field(parent,319,51,"GameFontHighlightSmall",true)
    }
end
local function writeRow(row,y,box,skill,qty)
    return math.max(write(row.box,y,box),write(row.skill,y,skill),write(row.qty,y,qty))
end
local function showRow(row,visible)
    row.box:SetShown(visible)
    row.skill:SetShown(visible)
    row.qty:SetShown(visible)
end
local function place(b,x,y)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",x,-y)
end
local function paint(page)
    local j=summary.job
    local groups=summary.groups
    local pages=math.max(1,math.ceil(#groups/PER_PAGE))
    page=math.max(1,math.min(pages,page))
    summary.page=page
    local y=12
    y=y+write(summary.title,y,(j.source=="mail" and "Mail job   ·   " or "Job   ·   ")..j.name)+6
    local show=summary.position~=nil and #summary.recent>1
    summary.older:SetShown(show)
    summary.newer:SetShown(show)
    summary.visit:SetShown(show)
    if show then
        place(summary.older,12,y)
        place(summary.newer,276,y)
        summary.older:SetEnabled(summary.position<#summary.recent)
        summary.newer:SetEnabled(summary.position>1)
        y=y+math.max(30,write(summary.visit,y+5,"Recent  "..summary.position.." / "..#summary.recent)+10)
    end
    y=y+write(summary.customer,y,"Level "..(j.level or "?").."   ·   "..(j.zone or "Location unknown"))+4
    local last=j.last or j.first
    local stamp=last and date("%b %d, %Y   %I:%M %p",last):gsub("   0","   ") or "Time unknown"
    y=y+write(summary.stamp,y,stamp)+11
    y=y+writeRow(summary.header,y,"Box","Skill","Qty")+5
    summary.rule:ClearAllPoints()
    summary.rule:SetPoint("TOPLEFT",12,-y)
    y=y+6
    for i,row in ipairs(summary.rows) do
        local g=groups[(page-1)*PER_PAGE+i]
        showRow(row,g~=nil)
        if g then
            y=y+writeRow(row,y,g.name,g.need or "?",g.quantity)+5
        end
    end
    summary.missing:SetShown(#groups==0)
    if #groups==0 then y=y+write(summary.missing,y,"Box details unavailable for this job.")+5 end
    summary.prev:SetShown(pages>1)
    summary.next:SetShown(pages>1)
    summary.pageLabel:SetShown(pages>1)
    if pages>1 then
        place(summary.prev,12,y)
        place(summary.next,290,y)
        summary.prev:SetEnabled(page>1)
        summary.next:SetEnabled(page<pages)
        write(summary.pageLabel,y+4,page.." / "..pages)
        y=y+30
    end
    local n=#(j.trades or {})
    local total=("%d %s"):format(j.boxes,j.boxes==1 and "box" or "boxes")
    local note
    if j.source=="mail" then
        if j.mailStatus and j.mailStatus~="returned" then
            total=total.." unlocked"
            note=("Mail order in progress. %d of %d boxes returned. Use /wlp mail to review."):format(j.mailReturned or 0,j.mailTotal or j.boxes)
        else
            total=total.." returned"
            note="Mail order complete. All boxes are returned to the sender."
        end
    else
        total=total..("   ·   %d %s"):format(n,n==1 and "trade" or "trades")
        note="Trades with this customer within 5 minutes count as one job."
    end
    local tip=j.tip>0 and "Tip  "..A.money(j.tip) or "No tip received"
    y=y+6
    y=y+math.max(write(summary.total,y,total),write(summary.tip,y,tip))+7
    y=y+write(summary.note,y,note)+10

    local allowAd=A.history.canAttribute(j)
    summary.ad:SetShown(allowAd)
    local canTrade=j==A.lastReceipt and j.source~="mail" and j.key~=nil
    summary.again:SetShown(canTrade)
    if allowAd then
        summary.ad:SetText(j.adResponse and "Undo ad response" or "Mark ad response")
        place(summary.ad,12,y)
    end
    if canTrade then place(summary.again,209,y) end
    if canTrade or allowAd then y=y+29 end
    local canThank=thankAvailable(j)
    summary.thank:SetText(canThank and "Thank customer" or "Thanked")
    summary.thank:SetEnabled(canThank and A.db.enabled[j.tip>0 and "tip" or "free"])
    summary.remind:SetShown(A.db.enabled.remind and j.tip==0 and not j.reminded)
    place(summary.thank,12,y)
    place(summary.remind,164,y)
    place(summary.close,296,y)
    summary:SetHeight(y+36)
end
function A.showSummary(job)
    if not summary or not job then return end
    summary.job=job
    summary.recent=recentJobs()
    summary.position=nil
    for i,j in ipairs(summary.recent) do if j==job then summary.position=i break end end
    summary.groups=A.jobBoxGroups(job.trades)
    paint(1)
    summary:Show()
end

function A.buildReceipt()
    summary=U.panel("WootyLockpickingReceipt",WIDTH,220,"DIALOG")
    summary:SetPoint("CENTER",UIParent,"CENTER",0,-100)
    U.drag(summary)
    summary.playerInfo=U.playerButton(summary,10,-9,function() return summary.job end)
    summary.title=field(summary,35,BODY-56,"GameFontNormal")
    summary.older=U.button(summary,"< Older",0,0,94,function() step(1) end)
    summary.newer=U.button(summary,"Newer >",0,0,94,function() step(-1) end)
    summary.visit=field(summary,111,160,"GameFontHighlightSmall")
    summary.visit:SetJustifyH("CENTER")
    summary.customer=field(summary,12,BODY,"GameFontHighlight")
    summary.stamp=field(summary,12,BODY)
    summary.stamp:SetTextColor(unpack(U.COLOR.dim))
    summary.header=columns(summary)
    for _,label in pairs(summary.header) do label:SetTextColor(unpack(U.COLOR.accent)) end
    summary.rule=summary:CreateTexture(nil,"ARTWORK")
    summary.rule:SetSize(BODY,1)
    summary.rule:SetColorTexture(unpack(U.COLOR.edge))
    summary.rows={}
    for i=1,PER_PAGE do summary.rows[i]=columns(summary) end
    summary.missing=field(summary,12,BODY)
    summary.prev=U.button(summary,"Previous",0,0,80,function() paint(summary.page-1) end)
    summary.next=U.button(summary,"Next",0,0,80,function() paint(summary.page+1) end)
    summary.pageLabel=field(summary,100,182)
    summary.pageLabel:SetJustifyH("CENTER")
    summary.total=field(summary,12,190,"GameFontHighlight")
    summary.tip=field(summary,206,164,"GameFontHighlight",true)
    summary.tip:SetTextColor(unpack(U.COLOR.gold))
    summary.note=field(summary,12,BODY)
    summary.note:SetTextColor(unpack(U.COLOR.dim))
    summary.ad=U.button(summary,"Mark ad response",0,0,180,function()
        local j=summary.job
        if A.history.attribute(j,not j.adResponse) then A.showSummary(j) end
    end)
    summary.again=U.button(summary,"Trade again",0,0,161,tradeAgain)
    U.Tooltip(summary.again,function(tip)
        tip:AddLine("Open trade with the latest customer. Target them first if they are outside your group.")
    end)
    summary.thank=U.button(summary,"Thank customer",0,0,146,function() A.thank(summary.job) end,true)
    summary.remind=U.button(summary,"Tip reminder",0,0,125,function()
        local j=summary.job
        if not j.reminded and j.tip==0 and A.message("remind",j) then j.reminded=true paint(summary.page) end
    end)
    summary.close=U.button(summary,"Close",0,0,74,A.hideReceipt)
    U.button(summary,"x",WIDTH-34,-6,27,A.hideReceipt)
    summary:Hide()
    table.insert(UISpecialFrames,"WootyLockpickingReceipt")
    U.OnFontsChanged(function() if summary:IsShown() and summary.job then paint(summary.page) end end)
end
