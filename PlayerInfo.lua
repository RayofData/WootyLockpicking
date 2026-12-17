-- All panels use the shop's session-only lookup cache and the same /who throttle.
local _,A=...
local U=A.UI

-- Clip at measured font widths, without cutting UTF-8 characters or executing
-- chat formatting in an offer. The original stays available on hover.
function U.clip(font,s,width)
    local value=tostring(s or ""):gsub("[\r\n]+"," "):gsub("|","||")
    if U.Measure(font,value)<=width then return value end
    local lo,hi=0,#value
    while lo<hi do
        local mid=math.ceil((lo+hi)/2)
        local n=mid
        while n>0 and value:byte(n+1) and value:byte(n+1)>=128 and value:byte(n+1)<192 do n=n-1 end
        if U.Measure(font,value:sub(1,n).."…")<=width then lo=mid else hi=mid-1 end
    end
    while lo>0 and value:byte(lo+1) and value:byte(lo+1)>=128 and value:byte(lo+1)<192 do lo=lo-1 end
    return value:sub(1,lo):gsub("|+$","").."…"
end

local function colorFor(token)
    if not token then return end
    if RAID_CLASS_COLORS and RAID_CLASS_COLORS[token] then return RAID_CLASS_COLORS[token] end
    if C_ClassColor and C_ClassColor.GetClassColor then
        local ok,c=pcall(C_ClassColor.GetClassColor,token)
        if ok then return c end
    end
end
function U.refreshPlayerTooltip()
    local owner=GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()
    if owner and owner.wlpPaint and owner:IsShown() then
        GameTooltip:ClearLines()
        owner.wlpPaint(GameTooltip)
        GameTooltip:Show()
    end
end
function U.playerButton(parent,x,y,read)
    local function paint(tip)
        local person=read()
        if not person or not person.name then tip:SetText("Player unavailable") return end
        if person.demo then tip:SetText("Sample customer") return end
        local data,status=A.playerInfo(person.name)
        data=data or {}
        local class=data.class or person.class
        local c=colorFor(class)
        if c then tip:SetText(person.name,c.r,c.g,c.b)
        else tip:SetText(person.name,unpack(U.COLOR.accent)) end
        tip:AddDoubleLine("Level",tostring(data.level or person.level or "Unknown"))
        local label=class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
        tip:AddDoubleLine("Class",label or class or "Unknown")
        tip:AddDoubleLine("Last known area",data.zone or person.zone or "Unknown")
        tip:AddDoubleLine("Last lookup",data.at and date("%b %d %H:%M:%S",data.at) or "None")
        local gold,dim=U.COLOR.gold,U.COLOR.dim
        tip:AddLine(status,gold[1],gold[2],gold[3],true)
        tip:AddLine("Click to check /who.",dim[1],dim[2],dim[3],true)
    end
    local b=U.button(parent,"?",x,y,20,function(self)
        local person=read()
        if person and person.name and not person.demo then A.lookupPlayer(person.name) end
        if GameTooltip and GameTooltip:GetOwner()==self then
            GameTooltip:ClearLines() paint(GameTooltip) GameTooltip:Show()
        end
    end)
    b:SetSize(20,19)
    b.wlpPaint=paint
    U.Tooltip(b,paint,"ANCHOR_RIGHT")
    return b
end

-- Shared, reusable rows for customer activity and management lists.
function U.playerList(parent,action,callback)
    local panel=CreateFrame("Frame",nil,parent)
    local rows={}
    local empty=U.line(panel,0,0,520)
    local count=0
    local function createRow()
        local row=CreateFrame("Frame",nil,panel)
        row.info=U.playerButton(row,6,-5,function() return row.entry and row.entry.person end)
        row.title=U.line(row,34,-8,400,"GameFontHighlight")
        row.detail=U.line(row,34,-27,410)
        row.detail:SetTextColor(unpack(U.COLOR.dim))
        if action then
            row.action=U.button(row,"×",0,0,25,function() if row.entry then callback(row.entry.person) end end)
            U.Tooltip(row.action,function(tip) tip:SetText(action) end)
            row.action:ClearAllPoints()
            row.action:SetPoint("TOPRIGHT",-4,-3)
        end
        return row
    end
    function panel.paint(entries,none)
        count=#entries
        empty:SetText(none or "")
        empty:SetShown(count==0 and none~=nil)
        for i,entry in ipairs(entries) do
            local row=rows[i] or createRow()
            rows[i]=row
            row.entry=entry
            row:Show()
        end
        for i=count+1,#rows do rows[i]:Hide() rows[i].entry=nil end
    end
    function panel.measure(width)
        if count==0 then return empty:IsShown() and 21 or 1 end
        local _,line=U.Measure("GameFontHighlight","Ag")
        local _,sub=U.Measure("GameFontHighlightSmall","Ag")
        local y=0
        for i=1,count do
            local r=rows[i]
            local w=width-(action and 75 or 44)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT",0,-y)
            r:SetWidth(width)
            r.title:SetWidth(w)
            r.title:SetText(U.clip("GameFontHighlight",r.entry.title,w))
            local h=math.max(30,line+14)
            r.detail:SetShown(r.entry.detail~=nil)
            if r.entry.detail then
                r.detail:ClearAllPoints()
                r.detail:SetPoint("TOPLEFT",34,-h)
                r.detail:SetWidth(width-44)
                r.detail:SetText(U.clip("GameFontHighlightSmall",r.entry.detail,width-44))
                h=h+sub+8
            end
            r:SetHeight(h)
            y=y+h+4
        end
        return y
    end
    return panel
end
