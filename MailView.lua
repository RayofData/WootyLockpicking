-- One card per collected letter or sender. These controls only edit
-- local records. None of them send mail, use bag items or perform trades.
local _,A=...
local M,U=A.mail,A.UI
local panel,position,choice,selected,confirm
local function entries()
    local rows={}
    for _,l in ipairs(M.db.pending) do rows[#rows+1]={letter=l} end
    for _,o in ipairs(M.db.orders) do
        local nextUnit
        for _,u in ipairs(o.units) do
            if not u.returned then
                if not nextUnit or (nextUnit.picked and not u.picked) then nextUnit=u end
                if not u.picked and (u.review or u.checkPick) then nextUnit=u break end
            end
        end
        if nextUnit then rows[#rows+1]={order=o,unit=nextUnit} end
    end
    return rows
end
local function firstIssue(rows)
    for i,r in ipairs(rows) do if r.letter or (not r.unit.picked and (r.unit.review or r.unit.checkPick)) then return i end end
end
local function attach(b,title,fn)
    b:SetText(title or "")
    b:SetShown(title~=nil)
    b:SetEnabled(fn~=nil)
    b:SetScript("OnClick",fn)
end
local function change(delta)
    position=(position or 1)+delta
    choice,confirm=nil,nil
    M.redraw()
end
local function build()
    panel=U.panel("WootyLockpickingMail",390,270,"DIALOG")
    M.panel=panel
    panel:SetPoint("CENTER",UIParent,"CENTER",95,95)
    U.drag(panel)
    table.insert(UISpecialFrames,"WootyLockpickingMail")
    panel.title=U.line(panel,14,-12,335,"GameFontNormal")
    panel.playerInfo=U.playerButton(panel,12,-37,function() return panel.contact end)
    panel.person=U.line(panel,37,-40,339,"GameFontHighlight")
    panel.detail=U.line(panel,14,-64,362)
    panel.detail:SetWordWrap(true)
    panel.hint=U.line(panel,14,-134,362)
    panel.hint:SetWordWrap(true)
    panel.hint:SetTextColor(unpack(U.COLOR.dim))
    panel.primary=U.button(panel,"",14,-190,176,function() end,true)
    panel.other=U.button(panel,"",200,-190,176,function() end)
    panel.previous=U.button(panel,"Previous",14,-233,92,function() change(-1) end)
    panel.count=U.line(panel,117,-238,170)
    panel.count:SetJustifyH("CENTER")
    panel.next=U.button(panel,"Next",284,-233,92,function() change(1) end)
    panel.close=U.button(panel,"×",351,-7,26,function() panel:Hide() end)
end
local function listBoxes(units)
    local counts,order={},{}
    for _,u in ipairs(units) do
        if not counts[u.name] then order[#order+1]=u.name end
        counts[u.name]=(counts[u.name] or 0)+1
    end
    local names={}
    for i,name in ipairs(order) do
        if i>3 then names[#names+1]="+"..(#order-3).." types" break end
        names[i]=counts[name].." × "..name
    end
    return table.concat(names,", ")
end
local function settle()
    choice,confirm=nil,nil
    A.bags()
    local all=entries()
    position=firstIssue(all) or position
    if not firstIssue(all) and not M.manual then panel:Hide() else M.redraw() end
end
function M.redraw()
    if not panel or not panel:IsShown() then return end
    local all=entries()
    if #all==0 then panel:Hide() return end
    position=math.min(#all,math.max(1,position or 1))
    local entry=all[position]
    local u,o,l=entry.unit,entry.order,entry.letter
    panel.contact=l or o
    if selected~=(l or u) then selected=l or u choice,confirm=nil,nil end
    panel.count:SetText((l and "Review " or "Order ")..position.." of "..#all)
    panel.previous:SetEnabled(position>1)
    panel.next:SetEnabled(position<#all)
    if l then
        panel.title:SetText("Lockboxes received")
        panel.person:SetText("From   "..l.name)
        panel.detail:SetText(listBoxes(l.units))
        panel.hint:SetText("Gold collected   "..A.money(l.money).."\nThe bar unlocks customer boxes. You mail them back unopened.")
        attach(panel.primary,"Customer boxes",function() M.choose(l,true) settle() end)
        attach(panel.other,"My boxes",function() M.choose(l,false) settle() end)
        return
    end
    panel.title:SetText("Mail orders   ·   "..A.money(o.tip).." received")
    panel.person:SetText(o.name.."   ·   "..#o.units..(#o.units==1 and " box" or " boxes"))
    local picked,returned,locked,ready=M.counts(o)
    panel.detail:SetText(("%d unlocked   ·   %d returned   ·   %d ready to return\n%s"):format(picked,returned,ready,listBoxes(o.units)))
    attach(panel.other,nil)
    if (u.review or u.missing) and not u.picked then
        local options=M.candidates(u)
        if #options>0 then
            choice=math.min(choice or 1,#options)
            local r=options[choice]
            local loc=("Bag %d, slot %d"):format(r.bag,r.slot)
            panel.hint:SetText(u.name.."   ·   "..loc..(r.locked==false and "   ·   Unlocked" or "").."\nIs this the customer’s box? Matching boxes stay out of My boxes until resolved.")
            attach(panel.primary,"Confirm this box",function()
                if M.bind(u,r) then settle() else A.bags() end
            end)
            if #options>1 then
                attach(panel.other,"Next match",function() choice=choice%#options+1 M.redraw() end)
            end
            return
        end
    end
    if confirm then
        local returning=confirm=="return"
        panel.hint:SetText(returning and ("Confirm you already mailed "..ready..(ready==1 and " picked box" or " picked boxes").." back to "..o.name..". This only updates your records.")
            or "Confirm you already picked this lock on "..u.name..". This only updates your records.")
        attach(panel.primary,"Confirm",function()
            confirm=nil
            if returning then M.returnAll(o) else M.picked(u) end
            settle()
        end)
        attach(panel.other,"Cancel",function() confirm=nil M.redraw() end)
    else
        panel.hint:SetText(locked==0 and "Mail the unlocked boxes back to this sender. If a successful send was missed, use Already returned."
            or "Use Mail unlock on the bar for "..u.name.." (skill "..(u.need or "?").."). Personal boxes wait until all orders are returned.")
        if locked>0 then attach(panel.primary,"Already unlocked",function() confirm="pick" M.redraw() end) end
        if ready>0 then
            attach(locked>0 and panel.other or panel.primary,"Already returned",function() confirm="return" M.redraw() end)
        end
    end
end
function M.show(manual)
    local all=entries()
    local issue=firstIssue(all)
    if #all==0 then if manual then A.print("No outstanding mail orders.") end return end
    if not manual and not issue then return end
    if not panel then build() end
    position=issue or 1
    choice,confirm=nil,nil
    M.manual=manual
    panel:Show()
    M.redraw()
end
