-- Options.lua: the settings window. A flat dark panel with a sidebar, drawn
-- with its own small widget set so it matches the shop bar.
local ADDON, ns = ...
local Options = {}
ns.Options = Options

local UI = ns.UI
local C, skin, tooltip = UI.COLOR, UI.Skin, UI.Tooltip
local measure = UI.Measure

local WIDTH, HEIGHT = 784, 624
local SIDEBAR, TITLE, PAD = 156, 34, 18
local PAGE_WIDTH = WIDTH - SIDEBAR - PAD * 2 - 8
local FIELD = C.field
local HOVER = {0.33, 0.24, 0.15, 1}

local window, scrollFrame, scrollThumb
local pages, navButtons = {}, {}
local currentTab = "targeting"
local layoutTicket = 0
-- A hidden scroll child can momentarily report one line when revisited.
-- Remember a valid measurement only while text, width and font scale agree.
local heights = setmetatable({}, {__mode="k"})
local function wrappedHeight(fs)
    local value=fs:GetText() or ""
    local width=fs:GetWidth() or 0
    local line=fs.GetLineHeight and fs:GetLineHeight() or 0
    local spacing=fs.GetSpacing and fs:GetSpacing() or 0
    local lines=fs.GetNumLines and fs:GetNumLines() or 0
    local height=math.max(fs:GetStringHeight() or 0, fs:GetHeight() or 0)
    if lines>1 and line>0 then
        height=math.max(height,lines*line+(lines-1)*spacing)
    end
    local last=heights[fs]
    if last and last.width==width and last.value==value and last.spacing==spacing
        and (last.line==line or line==0 or last.line==0) then
        if line>0 then last.line=line end
        last.height=math.max(last.height,math.ceil(height))
        return last.height
    end
    local row={value=value,width=width,line=line,spacing=spacing,height=math.ceil(height)}
    heights[fs]=row
    return row.height
end

---------------------------------------------------------------------------
-- Layout: widgets are placed left to right and wrap like words in a line.
---------------------------------------------------------------------------
local function newPage(parent)
    local frame = CreateFrame("Frame", nil, parent or scrollFrame)
    frame:SetSize(PAGE_WIDTH, 10)
    return { frame = frame, width = PAGE_WIDTH, x = 0, y = 0, rowHeight = 0, refreshers = {}, layout = {} }
end

local function advance(page, gap)
    if page.x > 0 then
        page.y = page.y + page.rowHeight + (gap or 8)
        page.x, page.rowHeight = 0, 0
    end
end

local function newLine(page, gap)
    page.layout[#page.layout + 1] = { gap = gap or 8 }
    advance(page, gap)
end

local function columnWidth(page, fraction)
    return math.floor(page.width * (fraction or 1)) - 8
end

local function position(page, item)
    local frame, fraction = item.frame, item.fraction
    local span = math.floor(page.width * fraction)
    if frame.minWidth and frame.minWidth() > span - 8 then span = page.width end
    if page.x + span > page.width + 1 then advance(page) end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", page.frame, "TOPLEFT", page.x, -page.y)
    frame:SetWidth(span - 8)
    local height = math.ceil(frame.measure and frame.measure(span - 8) or item.height)
    frame:SetHeight(height)
    page.x = page.x + span
    page.rowHeight = math.max(page.rowHeight, height)
end

local function place(page, frame, fraction, height)
    local item = { frame = frame, fraction = fraction or 1, height = height }
    page.layout[#page.layout + 1] = item
    position(page, item)
end

local function reflow(page)
    if not page.frame:IsShown() or not window:IsShown() then return end
    page.x, page.y, page.rowHeight = 0, 0, 0
    for _, item in ipairs(page.layout) do
        if item.section and item.section~=page.section then
            item.frame:Hide()
        elseif item.frame then
            if item.section then item.frame:Show() end
            position(page, item)
        elseif item.space then page.y = page.y + item.space
        else advance(page, item.gap) end
    end
    advance(page)
    page.frame:SetHeight(page.y + (page.extra or 24))
end

local function finish(page, extra)
    page.extra = extra
    newLine(page)
    reflow(page)
end

local function onRefresh(page, fn)
    page.refreshers[#page.refreshers + 1] = fn
    fn()
end

local function text(parent, font, r, g, b)
    local fontString = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fontString:SetJustifyH("LEFT")
    fontString:SetJustifyV("TOP")
    fontString:SetNonSpaceWrap(true)
    fontString:SetTextColor(unpack(C.ivory))
    if r then
        fontString:SetTextColor(r, g, b)
    end
    return fontString
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
local function heading(page, title)
    newLine(page)
    if page.y > 0 then
        page.layout[#page.layout + 1] = { space = 14 }
        page.y = page.y + 14 -- breathing room above every section but the first
    end
    local frame = CreateFrame("Frame", nil, page.frame)
    local label = text(frame, "GameFontNormal", C.accent[1], C.accent[2], C.accent[3])
    label:SetPoint("BOTTOMLEFT", 0, 7)
    label:SetText(title)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", 0, 0)
    line:SetHeight(1)
    line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.3)
    label:SetWordWrap(true)
    frame.measure = function(width)
        label:SetWidth(width)
        return math.max(24, wrappedHeight(label) + 7)
    end
    place(page, frame, 1, 24)
    newLine(page, 10)
end

local function note(page, body, dim)
    newLine(page, 6)
    local frame = CreateFrame("Frame", nil, page.frame)
    local label = text(frame, "GameFontHighlightSmall")
    if dim then
        label:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
    end
    label:SetPoint("TOPLEFT")
    label:SetWidth(page.width - 8)
    label:SetWordWrap(true)
    label:SetSpacing(2)
    label:SetText(body)
    frame.measure = function(width)
        label:SetWidth(width)
        -- A second, independent width check covers the first frame, when
        -- the client can still report one line for a newly wrapped note.
        local bodyText=label:GetText() or ""
        local natural=measure("GameFontHighlightSmall",bodyText)
        local _,wrapped=measure("GameFontHighlightSmall",bodyText,width)
        local _,one=measure("GameFontHighlightSmall","Ag",width)
        local minimum=math.max(1,math.ceil(natural/math.max(1,width-2)))
        return math.max(12,wrapped,wrappedHeight(label),minimum*one+(minimum-1)*2)
    end
    place(page, frame, 1, 12)
    newLine(page, 8)
    return label, frame
end

-- A checkbox bound to tbl[key]. fraction is the share of the row it takes.
local function check(page, title, tbl, key, fraction, hint, onChange)
    local width = columnWidth(page, fraction)
    local frame = CreateFrame("Button", nil, page.frame)

    local box = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    box:SetSize(14, 14)
    box:SetPoint("TOPLEFT", 0, -3)
    skin(box, FIELD)
    local fill = box:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", -3, 3)
    fill:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("TOPLEFT", 22, -2)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:Hide()

    local label = text(frame, "GameFontHighlight")
    label:SetPoint("TOPLEFT", 22, -3)
    label:SetWidth(width - 24)
    label:SetWordWrap(true)
    label:SetText(title)

    local height = 20
    local hintText
    if hint then
        hintText = text(frame, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
        hintText:SetPoint("TOPLEFT", 22, -21)
        hintText:SetWidth(width - 24)
        hintText:SetWordWrap(true)
        hintText:SetSpacing(2)
        hintText:SetText(hint)
        height = 24 + wrappedHeight(hintText)
    end

    local disabled = false
    local function update()
        fill:SetShown(tbl[key] and true or false)
        local shade = disabled and 0.45 or 1
        label:SetTextColor(shade, shade, shade)
    end
    frame:SetScript("OnClick", function()
        if disabled then
            return
        end
        tbl[key] = not tbl[key]
        update()
        if onChange then
            onChange(tbl[key])
        end
    end)
    frame:SetScript("OnEnter", function()
        if not disabled then
            box:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
        end
    end)
    frame:SetScript("OnLeave", function()
        box:SetBackdropBorderColor(unpack(C.edge))
    end)

    function frame.SetDisabled(_, value)
        disabled = value and true or false
        update()
    end
    frame.refreshCheck=update
    local hasIcon = false
    function frame.SetIcon(_, texture)
        hasIcon = true
        icon:SetTexture(texture)
        icon:Show()
        label:SetPoint("TOPLEFT", 44, -3)
        label:SetWidth(width - 46)
    end

    frame.measure = function(width)
        local inset = hasIcon and 44 or 22
        label:SetWidth(width - inset - 2)
        local h = math.max(20, wrappedHeight(label) + 6)
        if hintText then
            hintText:ClearAllPoints()
            hintText:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)
            hintText:SetWidth(width - inset - 2)
            h = h + 5 + wrappedHeight(hintText)
        end
        return h
    end
    place(page, frame, fraction, height)
    onRefresh(page, update)
    return frame
end

local function slider(page, title, tbl, key, low, high, step, fraction, onChange)
    local frame = CreateFrame("Frame", nil, page.frame)
    local label = text(frame, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(title)
    local value = text(frame, "GameFontHighlightSmall", C.gold[1], C.gold[2], C.gold[3])
    value:SetPoint("TOPRIGHT", -2, 0)

    local bar = CreateFrame("Slider", nil, frame, "BackdropTemplate")
    bar:SetOrientation("HORIZONTAL")
    bar:SetPoint("BOTTOMLEFT", 0, 4)
    bar:SetPoint("BOTTOMRIGHT", -2, 4)
    bar:SetHeight(10)
    skin(bar, FIELD)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    thumb:SetSize(10, 14)
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(low, high)
    bar:SetValueStep(step)
    if bar.SetObeyStepOnDrag then
        bar:SetObeyStepOnDrag(true)
    end

    local pattern = step < 1 and "%.2f" or "%d"
    local loading = false
    bar:SetScript("OnValueChanged", function(_, raw)
        local snapped = math.floor(raw / step + 0.5) * step
        value:SetText(string.format(pattern, snapped))
        if loading or tbl[key] == snapped then
            return
        end
        tbl[key] = snapped
        if onChange then
            onChange(snapped)
        end
    end)

    label:SetWordWrap(true)
    frame.minWidth = function() return measure("GameFontHighlightSmall", title) + measure("GameFontHighlightSmall", string.format(pattern, high)) + 14 end
    frame.measure = function(width)
        local valueWidth, valueHeight = measure("GameFontHighlightSmall", string.format(pattern, high))
        label:SetWidth(math.max(20, width - valueWidth - 12))
        return math.max(36, math.max(wrappedHeight(label), valueHeight) + 22)
    end
    place(page, frame, fraction or 0.5, 36)
    onRefresh(page, function()
        loading = true
        bar:SetValue(tbl[key] or low)
        value:SetText(string.format(pattern, tbl[key] or low))
        loading = false
    end)
    return frame
end

-- A one-line text field. read() supplies the text to show; write(text, box)
-- runs as the user types (live) or when they press Enter.
local function field(page, title, fraction, read, write, live)
    local frame = CreateFrame("Frame", nil, page.frame)
    local label = text(frame, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(title)

    local box = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
    box:SetPoint("BOTTOMLEFT", 0, 0)
    box:SetPoint("BOTTOMRIGHT", -2, 0)
    box:SetHeight(24)
    box:SetTextInsets(7, 7, 0, 0)
    UI.StyleEditBox(box)
    box:SetScript("OnTextChanged", function(self, userInput)
        if live and userInput then
            write(self:GetText(), self)
        end
    end)
    box:SetScript("OnEnterPressed", function(self)
        if not live then
            write(self:GetText(), self)
        end
        self:ClearFocus()
    end)

    label:SetWordWrap(true)
    frame.measure = function(width)
        label:SetWidth(width)
        local _, inputHeight = measure("ChatFontNormal")
        box:SetHeight(math.max(24, inputHeight + 10))
        return wrappedHeight(label) + 6 + math.max(24, inputHeight + 10)
    end
    place(page, frame, fraction, 42)
    onRefresh(page, function()
        box:SetText(read() or "")
        box:SetCursorPosition(0)
    end)
    return box
end

-- A taller field for chat messages (255 characters, no line breaks).
local function messageField(page, key)
    newLine(page, 4)
    local frame = CreateFrame("Frame", nil, page.frame, "BackdropTemplate")
    skin(frame, FIELD)
    frame:EnableMouse(true)

    local box = CreateFrame("EditBox", nil, frame)
    box:SetPoint("TOPLEFT", 7, -6)
    box:SetPoint("BOTTOMRIGHT", -7, 6)
    box:SetMultiLine(true)
    box:SetMaxLetters(255)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEditFocusGained", function()
        frame:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
    end)
    box:SetScript("OnEditFocusLost", function()
        frame:SetBackdropBorderColor(unpack(C.edge))
    end)
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            ns.db.messages[key] = (self:GetText():gsub("[\r\n]+", " "))
            reflow(page)
        end
    end)
    frame:SetScript("OnMouseDown", function()
        box:SetFocus()
    end)

    frame.measure = function(width)
        local _, h = measure("ChatFontNormal", box:GetText() or ns.db.messages[key] or "", width - 14)
        return math.max(46, h + 16)
    end
    place(page, frame, 1, 46)
    newLine(page, 12)
    onRefresh(page, function()
        box:SetText(ns.db.messages[key] or "")
    end)
    return box
end

local function button(page, title, width, onClick)
    local frame = CreateFrame("Button", nil, page.frame, "BackdropTemplate")
    skin(frame, C.panel)
    local label = text(frame, "GameFontHighlightSmall")
    label:SetPoint("CENTER")
    label:SetText(title)
    frame:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(HOVER))
    end)
    frame:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(C.panel))
    end)
    frame:SetScript("OnClick", onClick)
    frame.label=label
    label:SetWordWrap(true)
    frame.minWidth = function() return measure("GameFontHighlightSmall", label:GetText()) + 16 end
    frame.measure = function(available)
        label:SetWidth(available - 12)
        return math.max(24, wrappedHeight(label) + 10)
    end
    place(page, frame, (width + 8) / page.width, 24)
    return frame
end

-- A row of buttons where exactly one is selected.
local function choice(page, title, options, tbl, key, fraction, itemWidth, onChange)
    itemWidth = itemWidth or 64
    local frame = CreateFrame("Frame", nil, page.frame)
    local label = text(frame, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(title)

    local buttons = {}
    local function update()
        for _, option in ipairs(buttons) do
            local selected = tbl[key] == option.value
            option:SetBackdropColor(unpack(selected and C.selected or C.panel))
            option.label:SetTextColor(selected and 1 or 0.7, selected and 1 or 0.7, selected and 1 or 0.7)
        end
    end
    for index, option in ipairs(options) do
        local item = CreateFrame("Button", nil, frame, "BackdropTemplate")
        item:SetSize(itemWidth, 24)
        item:SetPoint("BOTTOMLEFT", (index - 1) * (itemWidth - 1), 0)
        skin(item, C.panel)
        item.value = option[1]
        item.label = text(item, "GameFontHighlightSmall")
        item.label:SetPoint("CENTER")
        item.label:SetText(option[2])
        item:SetScript("OnClick", function()
            tbl[key] = option[1]
            update()
            if onChange then
                onChange(option[1])
            end
        end)
        buttons[index] = item
    end

    label:SetWordWrap(true)
    frame.measure = function(width)
        label:SetWidth(width)
        local x, y, rowHeight = 0, wrappedHeight(label) + 6, 0
        for _, item in ipairs(buttons) do
            local natural = measure("GameFontHighlightSmall", item.label:GetText()) + 16
            local w = math.min(width, math.max(itemWidth, natural))
            item.label:SetWidth(w - 12)
            item.label:SetWordWrap(true)
            local h = math.max(24, wrappedHeight(item.label) + 10)
            if x > 0 and x + w > width then y, x, rowHeight = y + rowHeight + 4, 0, 0 end
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", x, -y)
            item:SetSize(w, h)
            x, rowHeight = x + w + 4, math.max(rowHeight, h)
        end
        return y + rowHeight
    end
    place(page, frame, fraction, 42)
    onRefresh(page, update)
end

local function markerChoices(page)
    local names={"Star","Circle","Diamond","Triangle","Moon","Square","Cross","Skull"}
    local controls={}
    local function paint()
        for value,radio in pairs(controls) do radio:SetChecked(ns.db.raidMark==value) end
    end
    for i,name in ipairs(names) do
        local value=i
        local cell=CreateFrame("Button",nil,page.frame)
        local radio=CreateFrame("CheckButton",nil,cell,"UIRadioButtonTemplate")
        radio:SetSize(18,18)
        radio:SetPoint("LEFT")
        controls[value]=radio
        local label=text(cell,"GameFontHighlightSmall")
        label:SetPoint("LEFT",value==0 and 23 or 45,0)
        label:SetText(name)
        if value>0 then
            local icon=cell:CreateTexture(nil,"ARTWORK")
            icon:SetSize(18,18)
            icon:SetPoint("LEFT",22,0)
            icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_"..value)
        end
        local function selectMarker()
            ns.db.raidMark=value
            paint()
            ns.applyMarker()
        end
        cell:SetScript("OnClick",selectMarker)
        radio:SetScript("OnClick",selectMarker)
        place(page,cell,.25,22)
    end
    newLine(page)
    onRefresh(page,paint)
end

local function textPage(page, render, buttons)
    for _, entry in ipairs(buttons) do
        button(page, entry[1], entry[2], entry[3])
    end
    newLine(page, 14)
    local holder = CreateFrame("Frame", nil, page.frame)
    local label = text(holder, "GameFontHighlight")
    label:SetPoint("TOPLEFT")
    label:SetWidth(page.width - 8)
    label:SetWordWrap(true)
    label:SetSpacing(4)
    holder.measure = function(width)
        label:SetWidth(width)
        return wrappedHeight(label)
    end
    place(page, holder, 1, 12)
    onRefresh(page, function()
        label:SetText(render())
        reflow(page)
    end)
    return label
end

-- A box of text to copy out of the game (addons can't write files themselves).
local exportFrame
-- A nil row count is reserved for community links. CSV reports
-- always return their row count, including zero for a header-only export.
local function showExport(title, body, count)
    if not exportFrame then
        local frame = CreateFrame("Frame", "WootyLockpickingExport", UIParent, "BackdropTemplate")
        frame:SetSize(560, 380)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:EnableMouse(true)
        frame:SetMovable(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        skin(frame, C.bg)

        frame.title = text(frame, "GameFontNormal")
        frame.title:SetPoint("TOPLEFT", 12, -10)
        frame.hint = text(frame, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
        frame.hint:SetPoint("TOPLEFT", 12, -30)

        local close = CreateFrame("Button", nil, frame)
        close:SetSize(20, 20)
        close:SetPoint("TOPRIGHT", -6, -6)
        local x = text(close, "GameFontNormal")
        x:SetPoint("CENTER")
        x:SetText("x")
        close:SetScript("OnClick", function()
            frame:Hide()
        end)

        local scroll = CreateFrame("ScrollFrame", nil, frame, "BackdropTemplate")
        scroll:SetPoint("TOPLEFT", 12, -52)
        scroll:SetPoint("BOTTOMRIGHT", -12, 12)
        skin(scroll, FIELD)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local limit = math.max(0, self:GetVerticalScrollRange() or 0)
            self:SetVerticalScroll(math.min(limit, math.max(0, (self:GetVerticalScroll() or 0) - delta * 40)))
        end)

        local box = CreateFrame("EditBox", nil, scroll)
        box:SetAutoFocus(false)
        box:SetFontObject(ChatFontNormal)
        box:SetWidth(520)
        box:SetTextInsets(6, 6, 6, 6)
        box:SetScript("OnEscapePressed", function()
            frame:Hide()
        end)
        -- typing would only spoil the export, so put the text back
        box:SetScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(frame.body or "")
                self:HighlightText()
            end
        end)
        scroll:SetScrollChild(box)
        scroll:SetScript("OnMouseDown", function()
            box:SetFocus()
            box:HighlightText()
        end)
        frame.box = box
        frame.Reflow = function()
            local titleW = measure("GameFontNormal", frame.title:GetText())
            local width = math.max(560, titleW + 70)
            local closeSize = math.max(20, select(2, measure("GameFontNormal")) + 8)
            close:SetSize(closeSize, closeSize)
            frame:SetWidth(width)
            frame.title:SetWidth(width - closeSize - 36)
            frame.title:SetWordWrap(true)
            frame.hint:ClearAllPoints()
            frame.hint:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -8)
            frame.hint:SetWidth(width - 24)
            frame.hint:SetWordWrap(true)
            local top = 10 + wrappedHeight(frame.title) + 8 + wrappedHeight(frame.hint) + 12
            scroll:ClearAllPoints()
            scroll:SetPoint("TOPLEFT", 12, -top)
            scroll:SetPoint("BOTTOMRIGHT", -12, 12)
            box:SetWidth(width - 40)
            if frame.linkOnly then
                local _,lineH=measure("ChatFontNormal","Ag",width-52)
                local height=math.max(30,lineH+12)
                box:SetHeight(height)
                frame:SetHeight(top+height+12)
            else
                local _,bodyH=measure("ChatFontNormal", frame.body or "", width - 52)
                box:SetHeight(math.max(30, bodyH + 12))
                frame:SetHeight(math.max(380, top + 120))
            end
            scroll:SetVerticalScroll(0)
        end
        exportFrame = frame
    end
    exportFrame.linkOnly = count == nil
    exportFrame.box:SetText("")
    exportFrame.box:SetMultiLine(not exportFrame.linkOnly)
    exportFrame.body = body
    exportFrame.title:SetText(title)
    exportFrame.hint:SetText(count
        and count .. " rows, all selected. Press Ctrl+C (Cmd+C on a Mac) to copy, then paste into a spreadsheet or a .csv file."
        or "Press Ctrl+C (Cmd+C on a Mac) to copy this link.")
    exportFrame.box:SetText(body)
    exportFrame.Reflow()
    exportFrame:Show()
    exportFrame.box:SetFocus()
    exportFrame.box:HighlightText()
end

local function buildTargeting(page)
    local db=ns.db
    heading(page,"Where to listen")
    for _,v in ipairs(ns.channels) do check(page,v[2],db.channels,v[1],.33) end
    heading(page,"Requests to hide")
    check(page,"Hide requests above my Lockpicking skill",db,"hideHigh",1,
        "Hides a request when every named box is known to require more skill than you have.",ns.refresh)
    check(page,"Ignore customers known to be in another city",db,"hideAway",1,
        "Uses a recent location. Customers with an unknown location stay on the board.",ns.refresh)
    note(page,"Hidden requests stay in demand statistics and Requests CSV. They do not trigger a popup, sound or invite.",true)
    local function cancelWaits(adOnly)
        return function(enabled)
            if enabled then return end
            for _,row in pairs(ns.rows) do
                if row.waiting and not row.manualWait and (row.adReply~=nil)==adOnly then
                    row.waiting=nil row.status=nil
                end
            end
            ns.refresh()
        end
    end
    heading(page,"Advertisement Replies")
    check(page,"Recognize whispers after my ads",db,"adReplies",1,
        "For five minutes after posting an ad, matching whispers open the job board. When closed, the shop silently counts direct lockpicking requests as missed.",cancelWaits(true))
    note(page,ns.replyHelp,true)
    check(page,"Automatically invite local ad replies",db,"adReplyInvite",1,
        "Send one invite when the customer’s location matches yours, even if you don’t know the box type. This works independently of ordinary invites.",cancelWaits(true))
    note(page,"Separate phrases with commas and press Enter. Ignored phrases take priority for ad matching.",true)
    field(page,"Extra reply phrases",1,function() return db.adReplyExtra end,function(s) db.adReplyExtra=s end)
    field(page,"Ignore in ad replies",1,function() return db.adReplyIgnore end,function(s) db.adReplyIgnore=s end)
    note(page,"After posting, test with /wlp reply I got 5. Right-click × to remove a false match from your statistics.",true)
    heading(page,"Invites and the waiting list")
    field(page,"Auto-invite keywords",1,function() return db.inviteKeywords end,function(s) db.inviteKeywords=s end)
    note(page,"Separate entries with commas and press Enter. Leave blank to disable. Each whole word or phrase matches anywhere in a regular whisper, ignoring case. For example, ‘inv’ matches ‘INV please’ but skips ‘inventory’.",true)
    note(page,"|cffff6961Warning! Common words can spam people with unwanted invites.|r Use a distinctive phrase. With the shop open and Whispers on, keywords work independently of ads and other invite switches. An unknown location triggers a lookup. Only local customers get an invite.")
    check(page,"Automatically send the first invite",db,"autoInvite",1,
        "For ordinary requests, only local customers with a known box within your skill qualify. Ad replies have their own switch above. No automatic retries.",cancelWaits(false))
    check(page,"Decline a customer’s invite and send my own first invite",db,"reverseInvite",1,
        "With the shop open and automatic first invites on, this can decline ordinary party invites even without a whisper or AD. This includes friends. If the location is unknown, it checks after declining. Only local players get an invite back.")
    check(page,"Convert a full party to a raid when I lead it",db,"useRaid",1,
        "|cffff6961Warning! Most quests cannot be completed in a raid. Group messages will go to raid chat. Only the party leader can convert the group.|r")
    note(page,"Invited lasts 30 seconds. Click Invite again yourself to retry. Up to ten customers can wait when the party is full. Invites require a recent matching city or zone.",true)
    heading(page,"Classes to skip")
    for _,class in ipairs({"Warrior","Paladin","Hunter","Rogue","Priest","Shaman","Mage","Warlock","Druid"}) do
        check(page,class,db.skipClasses,class:upper(),.33)
    end
    heading(page,"Your keywords")
    note(page,"Separate phrases with commas. Press Enter to save. Test a line with /wlp test followed by the message.",true)
    field(page,"Extra lockpicking terms",1,function() return db.extra end,function(s) db.extra=s end)
    note(page,"These words describe the service or item. "..ns.serviceHelp,true)
    field(page,"Extra buyer terms",1,function() return db.buy end,function(s) db.buy=s end)
    note(page,"These words tell you someone wants help. For example, in ‘LF lockpicking’, LF is the buyer term and lockpicking is the service term. "..ns.buyerHelp,true)
    field(page,"Ban words",1,function() return db.ban end,function(s) db.ban=s end)
    field(page,"Extra city aliases (example: sh = Stormwind City)",1,function() return db.cityAliases or "" end,function(s) db.cityAliases=s end)
    heading(page,"Muted advertisers")
    note(page,"Shift-right-click × on a public job to mute the advertiser. Their ads stay in Market and CSVs but are hidden in WoW chat and silent. Whispers still work. Click × below to unmute.",true)
    local muted
    local function refreshMuted()
        local entries={}
        for _,saved in pairs(ns.db.advertisers) do
            local name=type(saved)=="table" and saved.name or saved
            entries[#entries+1]={person={name=name},title=name}
        end
        table.sort(entries,function(a,b) return a.title<b.title end)
        muted.paint(entries,"No muted advertisers.")
    end
    muted=UI.playerList(page.frame,"Unmute advertiser",function(person)
        ns.db.advertisers[ns.identity.Key(person.name)]=nil
        refreshMuted()
        reflow(page)
    end)
    place(page,muted,1,0)
    onRefresh(page,refreshMuted)
    function Options.RefreshAdvertisers()
        if currentTab=="targeting" and window:IsShown() then refreshMuted() reflow(page) end
    end
    heading(page,"Block list")
    note(page,"Shift-left-click × on a job to block requests, popups and invites from that player. WoW chat and your ignore list are unchanged. Click × below to unblock.",true)
    local blocked
    local function refreshBlocked()
        local entries={}
        for name,meta in pairs(ns.db.blocked) do
            local detail=type(meta)=="table" and meta.at and (date("%Y-%m-%d",meta.at).."   "..(meta.reason or ""))
            local display=type(meta)=="table" and meta.name or name
            entries[#entries+1]={person={name=display,key=name},title=display,detail=detail or nil}
        end
        table.sort(entries,function(a,b) return a.title<b.title end)
        blocked.paint(entries,"No blocked customers.")
    end
    blocked=UI.playerList(page.frame,"Unblock customer",function(person)
        ns.db.blocked[person.key]=nil
        refreshBlocked()
        reflow(page)
    end)
    place(page,blocked,1,0)
    onRefresh(page,refreshBlocked)
    function Options.RefreshBlocked()
        if currentTab=="targeting" and window:IsShown() then refreshBlocked() reflow(page) end
    end
    finish(page)
end
-- The tour edits the same fields as Settings. Each page is built once.
local discord="https://discord.gg/kUDCVyyY2u"
local youtube="https://www.youtube.com/@itswootywoot"
local website="https://wootywoot.com/addons"
local function links(page)
    note(page,"Share feedback on the WootyWoot Discord, watch guides on YouTube or browse WootyWoot addons. Select a link and press Ctrl+C to copy it.",true)
    button(page,"Discord",112,function() showExport("Discord",discord) end)
    button(page,"YouTube",112,function() showExport("YouTube",youtube) end)
    button(page,"WootyWoot addons",158,function() showExport("WootyWoot addons",website) end)
end
local function socialIcons(parent)
    for i,item in ipairs({{"Discord",discord},{"YouTube",youtube},{"WootyWoot addons",website}}) do
        local info=item
        local b=CreateFrame("Button",nil,parent)
        b:SetSize(26,24)
        b:SetPoint("RIGHT",parent,"RIGHT",-46-(3-i)*34,0)
        local icon=b:CreateTexture(nil,"ARTWORK")
        icon:SetAllPoints()
        if i==3 then
            b:SetSize(24,24)
            icon:SetTexture("Interface\\AddOns\\WootyLockpicking\\Media\\wootywoot.tga")
        elseif i==2 then
            icon:SetTexture("Interface\\AddOns\\WootyLockpicking\\Media\\video-play.tga")
        elseif icon.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("UI-ChatIcon-Discord") then
            icon:SetAtlas("UI-ChatIcon-Discord")
        else
            local initial=text(b,"GameFontNormalLarge")
            initial:SetPoint("CENTER") initial:SetText("|cff999dffD|r")
        end
        b:SetScript("OnClick",function() showExport(info[1],info[2]) end)
        tooltip(b,function(t) t:AddLine("Copy the "..info[1].." link") end)
    end
end
local demoButtons={}
local returnToSettings
function Options.RefreshDemo()
    for _,b in ipairs(demoButtons) do b.label:SetText(ns.demo and "Clear demo" or "Show sample customers") end
    if returnToSettings and not ns.demo then
        returnToSettings=nil
        if not window:IsShown() then window:Show() Options.Select(currentTab,true) end
    end
end
local function demoButton(page)
    local b=button(page,"Show sample customers",184,function()
        ns.toggleDemo()
        if ns.demo then returnToSettings=true window:Hide() end
    end)
    demoButtons[#demoButtons+1]=b
    onRefresh(page,function() b.label:SetText(ns.demo and "Clear demo" or "Show sample customers") end)
    note(page,"With the shop closed and the board empty, preview three sample requests. Click Clear demo or any × to return. No messages, invites, trades or records.",true)
end
local function markerControls(page)
    check(page,"Enable the Mark myself button",ns.db,"markInParty",1,
        "Click Mark myself while grouped. Opening the shop and unlocking boxes never place a marker.",ns.applyMarker)
    markerChoices(page)
end
local function priceControl(page)
    field(page,"Suggested tip per job in copper (press Enter)",.59,function() return tostring(ns.db.price) end,
        function(s,b)
            local amount=ns.parsePrice(s)
            if amount then ns.db.price=amount
            else ns.print("Enter copper, such as 2500, or use 25s.") end
            b:SetText(tostring(ns.db.price))
            Options.Select(currentTab,true)
        end)
    newLine(page,6)
    for _,pair in ipairs({{"10s",1000},{"25s",2500},{"50s",5000},{"1g",10000}}) do
        local coins=pair[2]
        local preset=button(page,pair[1],71,function()
            ns.db.price=coins
            Options.Select(currentTab,true)
        end)
        tooltip(preset,function(t) t:AddLine(coins.." copper") end)
    end
    note(page,"Customers choose their tip. Use %price% in a message to show this amount. Only money received counts toward earnings.",true)
end
local function shortCities(page)
    check(page,"Short city names in all messages",ns.db,"shortCityNames",1,
        "Use ORG, UC, TB, SW, IF and DARN for %zone% and %location% in adverts, whispers and group messages.",
        function() Options.Select(currentTab,true) end)
end
local function meeting(page)
    field(page,"Meeting spot in my current zone (press Enter)",1,function() return ns.db.spots[ns.zone() or ""] end,
        function(s)
            local zone=ns.zone()
            if zone then ns.db.spots[zone]=s if ns.open then ns.history.interval(true) end end
            Options.Select(currentTab,true)
        end)
end
local function messageEditor(page,k)
    local edit=messageField(page,k)
    local sample={name="Mira Stone",level=44,box={name="Steel Lockbox",need=175},boxes=2,tip=10000}
    local preview=note(page,"",true)
    local function paint() preview:SetText("|cffffdc83Preview:|r   "..ns.expand(k,sample)) end
    onRefresh(page,paint)
    edit:HookScript("OnTextChanged",function() paint() reflow(page) end)
end
local function afkControl(page)
    check(page,"Close the shop if I look AFK",ns.db,"afkProtection",1,
        "Close when WoW marks me AFK, including /afk. I’ll open the shop myself when I return.",function() ns.closeIfAFK() end)
end
local function soundControls(page)
    check(page,"Play a sound for new requests outside instances",ns.db,"sound",1)
    choice(page,"Alert sound",ns.soundChoices,ns.db,"soundID",1,94,function(v) ns.playAlert(v,true) end)
    choice(page,"Follow game volume",ns.soundChannels,ns.db,"soundChannel",1,80,function() ns.playAlert(ns.db.soundID,true) end)
    note(page,"Changing the volume channel previews the selected alert at that channel's current game volume.",true)
end
local tourIndex,tourPages=1,{}
local tourSteps={
    {"Welcome",function(page)
        note(page,"Wooty Lockpicking helps you find customers and makes it easier to unlock their boxes and open your own. Track your tips, the boxes you open and the loot you collect from boxes and pickpocketing.")
        note(page,"This quick setup covers the most important options for your rogue. You can fine-tune everything in Settings later.")
        note(page,"Use Next and Back. Changes save as you go. You can skip the tour and return with /wlp tour.",true)
    end},
    {"Your shop bar",function(page)
        note(page,"Click Open shop to start. The green Close shop button means you’re open. Click the cog for settings or right-click it to hide the bar. /wlp bar brings it back.")
        afkControl(page)
        check(page,"Show minimap button",ns.db,"minimap",1,nil,function(v) if ns.mini then ns.mini:SetShown(v) end end)
        choice(page,"Minimap button icon",{{"rogue","Pick Lock"},{"wooty","Wooty"}},ns.db,"minimapIcon",1,94,function() if ns.updateMinimap then ns.updateMinimap() end end)
    end},
    {"Where to listen",function(page)
        note(page,"Select the channels you want to watch for requests.")
        for _,v in ipairs(ns.channels) do check(page,v[2],ns.db.channels,v[1],.33) end
        heading(page,"New request popups and sound")
        check(page,"Show a new-request popup outside instances",ns.db,"showPopup",1)
        soundControls(page)
    end},
    {"Customers and invites",function(page)
        check(page,"Hide requests above my Lockpicking skill",ns.db,"hideHigh",1,nil,ns.refresh)
        check(page,"Ignore customers known to be in another city",ns.db,"hideAway",1,nil,ns.refresh)
        check(page,"Recognize whispers after my ads",ns.db,"adReplies",1)
        check(page,"Automatically invite local ad replies",ns.db,"adReplyInvite",1,
            "A local reply like “I got 5” can receive one invite within five minutes of your advert.")
        check(page,"Automatically send the first invite",ns.db,"autoInvite",1,
            "For ordinary requests with a known local customer and a box within your skill. No automatic retries.")
    end},
    {"Starting price and adverts",function(page)
        priceControl(page)
        shortCities(page)
        note(page,"Choose a channel from AD to post. A successful advert opens your shop. Say and Yell share a separate message.")
        messageEditor(page,"ad")
    end},
    {"Customer messages",function(page)
        note(page,"After inviting   ·   Always whispered")
        messageEditor(page,"invite")
        note(page,"Thank a customer who tipped")
        messageEditor(page,"tip")
        note(page,"Customize the rest of your replies and their chat destinations in Messages.",true)
    end},
    {"The job board",function(page)
        note(page,"The newest requests appear first. Each card shows the customer’s message, how long they’ve waited and any known level, location and box details.")
        heading(page,"Respond to a customer")
        note(page,"|cffffdc83Ask boxes|r   Ask what they have. This appears only when you don’t know the box type or required skill.")
        note(page,"|cffffdc83Whisper|r   Send your offer once. Click Whispered to type a follow-up.")
        note(page,"|cffffdc83Invite|r   Send a group invitation. If the city is unknown, the addon checks their location first. Invited means you’ve already sent one.")
        note(page,"|cffffdc83Target|r   Select a nearby customer. Once targeted, click Open trade to start a trade in range.")
        heading(page,"Manage the list")
        note(page,"Click × to dismiss. Right-click × to remove a false match. Shift-left-click blocks the customer. Shift-right-click moves a public or guild advert to Competition.")
        heading(page,"Try the board")
        demoButton(page)
    end},
    {"Unlocking boxes",function(page)
        note(page,"When a trade opens, a panel pops up next to the trade window. Its buttons change as you work through the trade.")
        note(page,"|cffffdc83Ask to move box|r   If the customer uses the wrong slot, click this to ask them to move the box to the bottom “Will not be traded” slot.")
        note(page,"|cffffdc83Unlock box|r   Click to pick the lock. Once the box is unlocked, the button changes to |cffffdc83Complete trade|r. Check the offer and click to accept your side.")
        note(page,"A receipt pops up after each completed lockpicking trade. It lists the boxes, their required skill and the total tip. Trades with the same customer within five minutes update the same job. Click Thank customer when you’re done.")
        note(page,"For mail, choose Customer boxes, then use Mail unlock on the bar. Mail the unopened boxes back to the sender yourself. Return mail shows what’s outstanding. Your own boxes wait until all returns are confirmed.",true)
    end},
    {"Stats and personal loot",function(page)
        note(page,"Click Tips Today to open Stats. Each tab has its own CSV exports and Clear History button.")
        heading(page,"Business")
        note(page,"Customer jobs, boxes, tips, your five top tippers, shop hours and your adverts. Mail orders appear after the first unlock. Check Mail orders to see what still needs to go back.")
        heading(page,"Market")
        note(page,"Requests, missed whispers, invitations and other rogues’ adverts. See the five most frequent advertisers and the latest offers from up to 25 rogues.")
        heading(page,"My Boxes")
        note(page,"Today’s and all-time unlocks, openings and coins from bags and world containers. See totals by box type and the 25 highest item quantities.")
        heading(page,"Pickpocketing")
        note(page,"Pockets looted, coins and item value today and all time. Review recent targets and the 25 highest item quantities.")
    end},
    {"Ready to open shop",function(page)
        note(page,"Click Finish to review Targeting. When you’re ready to take requests, click Open shop on the bar.")
        heading(page,"Join the WootyWoot community")
        links(page)
        heading(page,"Useful commands")
        note(page,"/wlp tour   Replay this tour\n/wlp bar   Show the bar\n/wlp mail   Review mail orders\n/wlp help   Show commands",true)
    end}
}
local function moveTour(index)
    if pages.tour then
        pages.tour.frame:Hide()
        tourPages[tourIndex]=pages.tour
    end
    tourIndex=index
    pages.tour=tourPages[index]
    Options.Select("tour")
end
local function finishTour()
    ns.db.tourDone=true
    tourIndex=1
    if pages.tour then pages.tour.frame:Hide() end
    pages.tour=tourPages[1]
    Options.Select("targeting")
end
local function tour(page)
    local step=tourSteps[tourIndex]
    tourPages[tourIndex]=page
    heading(page,step[1].."   |cffceba9e(step "..tourIndex.." of "..#tourSteps..")|r")
    step[2](page)
    newLine(page,14)
    if tourIndex>1 then
        button(page,"Start tour over",135,function() moveTour(1) end)
        button(page,"Back",88,function() moveTour(tourIndex-1) end)
    end
    if tourIndex<#tourSteps then
        button(page,"Next",88,function() moveTour(tourIndex+1) end)
        button(page,"Skip tour",100,finishTour)
    else button(page,"Finish",100,finishTour) end
    finish(page)
end

local function buildMessages(page)
    local db=ns.db
    heading(page,"Where I'm standing")
    meeting(page)
    shortCities(page)
    heading(page,"Starting price")
    priceControl(page)
    heading(page,"Message placeholders")
    note(page,"%name%   %level%   %box%   %boxes%   %need%   %skill%   %tip%   %zone%   %location%   %price%")
    note(page,"Each preview uses an example customer with two Steel Lockboxes and a 1g tip. Edits save as you type.",true)
    for _,v in ipairs(ns.templates) do
        local k=v[1]
        heading(page,v[2])
        check(page,"Enabled",db.enabled,k,.4)
        if k=="invite" or k=="group" then
            note(page,"Always whispered.",true)
        elseif k~="ad" and k~="yell" then
            choice(page,"When this customer is in my group",{{"whisper","Whisper"},{"group","Party / raid"}},db.route,k,1,92)
            note(page,"Otherwise, always whisper.",true)
        end
        messageEditor(page,k)
    end
    finish(page)
end
local confirmation
local function confirmClear(section)
    if not confirmation then
        confirmation=UI.panel("WootyLockpickingClear",368,121,"FULLSCREEN_DIALOG")
        confirmation:SetPoint("CENTER")
        local prompt=UI.line(confirmation,14,-12,340,"GameFontHighlight")
        prompt:SetWordWrap(true)
        confirmation.prompt=prompt
        confirmation.cancel=UI.button(confirmation,"Cancel",14,-79,145,function() confirmation:Hide() end,true)
        confirmation.clear=UI.button(confirmation,"Clear History",201,-79,150,function()
            confirmation:Hide()
            if exportFrame then
                exportFrame:Hide()
                exportFrame.body=""
                exportFrame.box:SetText("")
            end
            ns.history.clear(confirmation.section)
            Options.Select("stats",true)
        end)
        confirmation:EnableKeyboard(true)
        confirmation:SetScript("OnKeyDown",function(self,key)
            if key=="ESCAPE" or key=="ENTER" or key=="NUMPADENTER" then
                if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
                self:Hide()
            elseif self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
        end)
        table.insert(UISpecialFrames,"WootyLockpickingClear")
    end
    confirmation.section=section[1]
    local keep=section[1]=="business" and " Open mail orders stay protected." or ""
    confirmation.prompt:SetText("Clear only "..section[2].." history and its CSV records?"..keep.." This cannot be undone.")
    confirmation:Show()
end
local sections={
    {"business","Business",ns.report,"Trades within five minutes with one customer count as one job. Mail counts from the first unlock through the final return."},
    {"market","Market",ns.marketReport,"Each post counts. Requests omit the sender. Offers are inferred from lockpicking ads on enabled public and guild channels."},
    {"boxes","My Boxes",ns.personalReport,"Lockboxes, junkboxes, footlockers and fishing chests. Unlocking and opening count separately."},
    {"pockets","Pickpocketing",ns.pocketReport,"Only collected loot from Pick Pocket counts. Vendor values exclude items whose prices are unknown."},
}
local dirtyMarket
function Options.RefreshMarket()
    if currentTab=="stats" and window and window:IsShown() and pages.stats and pages.stats.section=="market" then
        dirtyMarket=true
    end
end
function Options.MarketTick()
    if currentTab~="stats" or not window or not window:IsShown() then return end
    local page=pages.stats
    if not page or page.section~="market" then return end
    if dirtyMarket then page.refreshResults() end
end
local function stats(page)
    local tabs,selected={},sections[1]
    page.section=selected[1]
    for _,section in ipairs(sections) do
        local item=section
        local tab=UI.CustomerButton(page.frame,item[2],false,C.selected)
        tab:SetScript("OnClick",function()
            selected=item
            page.section=item[1]
            Options.Select("stats")
        end)
        tabs[item[1]]=tab
        place(page,tab,0.25,29)
    end
    newLine(page,14)
    local hint=note(page,"",true)
    for _,view in ipairs(ns.quickExports) do
        local key,title,section,description=unpack(view)
        local b=button(page,title,184,function() showExport(title,ns.exportTable(key)) end)
        page.layout[#page.layout].section=section
        tooltip(b,function(t) t:AddLine(description) end)
    end
    newLine(page,14)
    onRefresh(page,function()
        for id,tab in pairs(tabs) do tab:SetSelected(id==page.section) end
        hint:SetText(selected[4])
    end)
    local market=ns.marketPanel(page.frame)
    page.market=market
    local best=UI.playerList(page.frame)
    local function summary()
        if page.section=="business" then
            local report,leaders=ns.report(true)
            best.paint(leaders)
            return report
        end
        if page.section~="market" then return selected[3]() end
        dirtyMarket=nil
        local offers=ns.marketOffers()
        market.paint(offers)
        return ns.marketReport(offers)
    end
    page.summary=textPage(page,summary,
        {{"Refresh",88,function() Options.Select("stats",true) end}})
    newLine(page,12)
    place(page,best,1,0)
    page.layout[#page.layout].section="business"
    place(page,market,1,0)
    page.layout[#page.layout].section="market"
    button(page,"Mail orders",136,function() ns.mail.show(true) end)
    page.layout[#page.layout].section="business"
    page.refreshResults=function()
        page.summary:SetText(summary())
        reflow(page)
    end
    function Options.RefreshBusiness()
        if currentTab=="stats" and window:IsShown() and page.section=="business" then page.refreshResults() end
    end
    page.selectBusiness=function() selected=sections[1] page.section=selected[1] end
    heading(page,"History")
    button(page,"Clear History",128,function() confirmClear(selected) end)
    finish(page)
end
local function activity(page)
    heading(page,"Recent customers   ·   Last 25")
    local search=""
    local listing=UI.playerList(page.frame)
    local function renderJobs()
        local out,recent={},ns.recentCustomers(search)
        for i=1,#recent do
            local j=recent[i]
            out[i]={person=j,title=("%s   Lv %s   %s"):format(j.name,j.level or "?",j.zone or "?"),
                detail=("%s   ·   %d boxes   ·   %s"):format(date("%b %d %H:%M",j.last),j.boxes,j.tip>0 and ("Tip "..ns.money(j.tip)) or "No tip")}
        end
        listing.paint(out,search~="" and "No customer jobs match that name." or "Your first completed job will appear here.")
        reflow(page)
    end
    field(page,"Search activity by customer name",1,function() return search end,function(value)
        search=value:lower()
        renderJobs()
    end,true)
    button(page,"Refresh",88,renderJobs)
    newLine(page,12)
    place(page,listing,1,0)
    onRefresh(page,renderJobs)
    finish(page)
end
local function guideColumns(parent)
    local skill=text(parent,"GameFontHighlightSmall")
    skill:SetPoint("TOPRIGHT",-88,-6)
    skill:SetWidth(76)
    skill:SetJustifyH("RIGHT")
    local count=text(parent,"GameFontHighlightSmall")
    count:SetPoint("TOPRIGHT",-8,-6)
    count:SetWidth(74)
    count:SetJustifyH("RIGHT")
    return skill,count
end

local function guideHeader(parent,title)
    local header=CreateFrame("Frame",nil,parent)
    local name=text(header,"GameFontNormal",unpack(C.accent))
    name:SetPoint("TOPLEFT",0,-6)
    name:SetText(title)
    local skill,count=guideColumns(header)
    skill:SetText("Skill")
    count:SetText("Unlocked")
    header.measure=function(width)
        name:SetWidth(width-174)
        return math.max(wrappedHeight(name),wrappedHeight(skill),wrappedHeight(count))+12
    end
    return header
end

local function guideRow(parent)
    local row=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    row:EnableMouse(true)
    skin(row,C.field)
    local icon=row:CreateTexture(nil,"ARTWORK")
    icon:SetSize(20,20)
    icon:SetPoint("LEFT",6,0)
    local name=text(row,"GameFontHighlight")
    name:SetPoint("TOPLEFT",33,-6)
    name:SetWordWrap(false)
    local level=text(row,"GameFontHighlightSmall",unpack(C.dim))
    level:SetWordWrap(false)
    local skill,count=guideColumns(row)
    row.paint=function(data)
        row.data=data
        name:SetText(data.name)
        level:SetText(data.levels and ((data.fishing and "Zone Lv " or "Source Lv ")..data.levels) or "")
        local required=data.skill
        if type(required)=="number" then
            skill:SetText(ns.colorNeed(required)..required.."|r")
        elseif type(required)=="string" and required:match("^%d+–%d+$") then
            local low,high=required:match("^(%d+)–(%d+)$")
            skill:SetText(ns.colorNeed(tonumber(low))..low.."|r–"..ns.colorNeed(tonumber(high))..high.."|r")
        else
            skill:SetText(required or "–")
        end
        count:SetText(tostring(data.unlocked))
        local getIcon=(C_Item and C_Item.GetItemIconByID) or GetItemIcon
        icon:SetTexture((data.id and getIcon and getIcon(data.id)) or "Interface\\Icons\\INV_Box_01")
    end
    row.measure=function(width)
        local available=width-204
        local nw=measure("GameFontHighlight",name:GetText())
        local lw=row.data.levels and measure("GameFontHighlightSmall",level:GetText()) or 0
        -- Keep the level together, even with unusually large game fonts.
        local stacked=lw>0 and nw+lw+16>available
        name:SetWidth(stacked and available or math.max(1,available-lw-10))
        level:SetWidth(math.max(1,lw+2))
        level:ClearAllPoints()
        local h=wrappedHeight(name)
        if stacked then
            level:SetPoint("TOPLEFT",33,-8-h)
            h=h+wrappedHeight(level)+2
        else
            level:SetPoint("TOPLEFT",33+math.min(available-lw-2,math.max(220,nw+10)),-7)
            h=math.max(h,wrappedHeight(level)+1)
        end
        return math.max(27,h+12,wrappedHeight(skill)+12,wrappedHeight(count)+12)
    end
    tooltip(row,function(tip)
        local data=row.data
        local getIcon=(C_Item and C_Item.GetItemIconByID) or GetItemIcon
        local texture=(data.id and getIcon and getIcon(data.id)) or "Interface\\Icons\\INV_Box_01"
        tip:AddLine("|T"..texture..":16|t "..data.name,unpack(C.gold))
        tip:AddLine("Lockpicking   "..(data.skill or "Unknown"))
        tip:AddLine((data.fishing and "Zone level   " or "Observed source level   ")..(data.levels or "Unknown"))
        if data.fishing then
            tip:AddLine("Fishing in this zone band   "..data.fishing)
            for _,water in ipairs(ns.additionalWaters[data.id] or {}) do
                tip:AddLine("Zone Lv "..water[1].."   ·   Fishing "..water[2])
            end
        end
        tip:AddLine("Total unlocked   "..data.unlocked)
        tip:AddLine("Personally opened   "..data.opened)
        tip:AddLine("Coins looted   "..ns.money(data.coins))
        tip:AddLine("Customer tips   "..ns.money(data.tips))
        local loot=data.loot or {}
        tip:AddLine("Items collected   "..(loot.total or 0),unpack(C.gold))
        for i,label in ipairs(ns.rarityNames) do
            local n=loot[i-1]
            if n and n>0 then
                local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[i-1]
                if color then tip:AddLine(label.."   "..n,color.r,color.g,color.b)
                else tip:AddLine(label.."   "..n) end
            end
        end
        if (loot.unknown or 0)>0 then tip:AddLine("Unknown quality   "..loot.unknown) end
        tip:AddLine("Recipes included   "..(loot.recipes or 0))
    end,"ANCHOR_RIGHT")
    return row
end

local function boxes(page)
    heading(page,"Lockbox guide")
    local rankLine=note(page,"")
    note(page,"Unlocked includes personal and customer picks. Hover for openings, loot and tips per box. Source Lv shows an example level range.",true)
    local grid=CreateFrame("Frame",nil,page.frame)
    local rows,headers,layout={},{},{}
    grid.measure=function(width)
        local height=0
        for _,widget in ipairs(layout) do
            widget:ClearAllPoints()
            widget:SetPoint("TOPLEFT",grid,"TOPLEFT",0,-height)
            widget:SetWidth(width)
            local h=widget.measure(width)
            widget:SetHeight(h)
            height=height+h+2
        end
        return height
    end
    place(page,grid,1,0)
    local function paint()
        local rank,cap=ns.skill()
        rankLine:SetText("Your Lockpicking   "..(rank or "?")..(cap and ("/"..cap) or ""))
        local data=ns.boxGuideRows()
        local last
        layout={}
        for _,header in pairs(headers) do header:Hide() end
        for i,entry in ipairs(data) do
            if entry.group~=last then
                local header=headers[entry.group] or guideHeader(grid,entry.group)
                headers[entry.group]=header
                header:Show()
                layout[#layout+1]=header
                last=entry.group
            end
            local row=rows[i] or guideRow(grid)
            rows[i]=row
            row.paint(entry)
            row:Show()
            layout[#layout+1]=row
        end
        for i=#data+1,#rows do rows[i]:Hide() end
    end
    onRefresh(page,paint)
    page.refreshGuide=paint
    heading(page,"Skill settings")
    field(page,"Fallback skill if the client hides my rank (0 clears it)",1,function() return tostring(ns.db.manualRank) end,
        function(s) ns.db.manualRank=math.min(300,math.max(0,math.floor(tonumber(s) or 0))) ns.refresh() ns.bags() Options.Select("boxes",true) end)
    finish(page)
end
function Options.RefreshBoxGuide()
    local page=pages[currentTab]
    if not (window and window:IsShown() and page) then return end
    if currentTab=="boxes" and page.refreshGuide then
        page.refreshGuide()
        reflow(page)
    elseif currentTab=="stats" and page.refreshResults and (page.section=="boxes" or page.section=="pockets") then
        page.refreshResults()
    end
end
ns.register("SKILL_LINES_CHANGED",Options.RefreshBoxGuide)

local function general(page)
    heading(page,"Wooty Lockpicking   v"..ns.VERSION)
    button(page,"What's new",120,function() ns.showNews(false) end)
    button(page,"Version history",145,function() ns.showNews(true) end)
    heading(page,"Shop")
    afkControl(page)
    heading(page,"Shop bar")
    check(page,"Lock the bar in place",ns.db,"lockBar",1)
    slider(page,"Bar size",ns.db,"scale",.70,1.40,.05,1,function(v)
        if not InCombatLockdown() then ns.bar:SetScale(v) ns.refresh() end
    end)
    local toggle=button(page,"Show bar",100,function() ns.showBar(not ns.bar:IsShown()) end)
    function Options.RefreshBarButton()
        toggle.label:SetText(ns.bar:IsShown() and "Hide bar" or "Show bar")
    end
    onRefresh(page,Options.RefreshBarButton)
    button(page,"Reset position",128,ns.resetBar)
    check(page,"Show minimap button",ns.db,"minimap",1,nil,function(v) if ns.mini then ns.mini:SetShown(v) end end)
    choice(page,"Minimap button icon",{{"rogue","Pick Lock"},{"wooty","Wooty"}},ns.db,"minimapIcon",1,92,function() if ns.updateMinimap then ns.updateMinimap() end end)
    demoButton(page)
    heading(page,"New requests")
    check(page,"Show a new-request popup outside instances",ns.db,"showPopup",1)
    button(page,"Move popup",126,ns.movePopup)
    button(page,"Reset popup",126,ns.resetPopup)
    note(page,"Drag the preview or a live request. The popup remembers its own position.",true)
    heading(page,"Alerts")
    soundControls(page)
    heading(page,"Rogue advert alerts")
    choice(page,"Play Stealth for other rogues",{{"off","Off"},{"local","Local Only"},{"all","All Rogues"}},ns.db,"rogueSound",1,116,
        function(v) if v~="off" then ns.rogueAlert(false,true) end end)
    choice(page,"Advert sound channel",ns.soundChannels,ns.db,"rogueChannel",1,88,function() ns.rogueAlert(false,true) end)
    note(page,"While the shop is open outside instances, hear at most one alert every five seconds. Local Only uses a recent lookup or a city named in the offer. Channel alone never counts.",true)
    heading(page,"My raid marker")
    markerControls(page)
    heading(page,"Join the community")
    links(page)
    heading(page,"Commands")
    note(page,"/wlp open   ·   /wlp close   ·   /wlp ad   ·   /wlp stats   ·   /wlp last\n/wlp test <chat line>   ·   /wlp block <name>   ·   /wlp unblock <name>\n/wlp mail   ·   /wlp tour   ·   /wlp help   ·   /wlp reply <whisper>")
    finish(page)
end
local TABS={{"tour","Tour",tour},{"targeting","Targeting",buildTargeting},{"messages","Messages",buildMessages},{"boxes","Lockboxes",boxes},
    {"stats","Stats",stats},{"activity","Activity",activity},{"general","General",general}}
local function updateScrollThumb()
    local range = scrollFrame:GetVerticalScrollRange() or 0
    local view = scrollFrame:GetHeight() or 0
    if range <= 0 or view <= 0 then
        scrollThumb:Hide()
        return
    end
    local height = math.max(24, view * view / (view + range))
    scrollThumb:SetHeight(height)
    scrollThumb:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", 8, -(view - height) * (scrollFrame:GetVerticalScroll() / range))
    scrollThumb:Show()
end

local function create()
    local windowName = "WootyLockpickingOptions"
    local tabs = TABS
    window = CreateFrame("Frame", windowName, UIParent, "BackdropTemplate")
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    skin(window, { C.bg[1], C.bg[2], C.bg[3], 0.97 })
    window:EnableMouse(true)
    window:SetMovable(true)
    window:Hide()
    tinsert(UISpecialFrames, windowName)
    window:HookScript("OnHide",ns.hidePopupPreview)

    -- title bar, which is also the drag handle
    local titleBar = CreateFrame("Frame", nil, window)
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(TITLE)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        window:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
    end)
    local titleBg = titleBar:CreateTexture(nil, "BACKGROUND")
    titleBg:SetAllPoints()
    titleBg:SetColorTexture(C.panel[1], C.panel[2], C.panel[3], 1)
    local accent = titleBar:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT")
    accent:SetPoint("TOPRIGHT")
    accent:SetHeight(2)
    accent:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    local logo=titleBar:CreateTexture(nil,"ARTWORK")
    logo:SetSize(25,25)
    logo:SetPoint("LEFT",10,-1)
    logo:SetTexture("Interface\\AddOns\\WootyLockpicking\\Media\\wooty-lock.tga")
    local title = text(titleBar, "GameFontNormalLarge")
    title:SetPoint("LEFT",logo,"RIGHT",7,0)
    title:SetText("|cfff3d992Wooty|r Lockpicking")
    local version = text(titleBar, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
    version:SetPoint("LEFT", title, "RIGHT", 8, -1)
    version:SetText("v" .. ns.VERSION)

    socialIcons(titleBar)
    local close = CreateFrame("Button", nil, titleBar)
    close:SetSize(TITLE, TITLE)
    close:SetPoint("RIGHT")
    local closeText = text(close, "GameFontNormalLarge", 0.7, 0.7, 0.7)
    closeText:SetPoint("CENTER", 0, 1)
    closeText:SetText("x")
    close:SetScript("OnEnter", function()
        closeText:SetTextColor(1, 0.4, 0.4)
    end)
    close:SetScript("OnLeave", function()
        closeText:SetTextColor(0.7, 0.7, 0.7)
    end)
    close:SetScript("OnClick", function()
        window:Hide()
    end)

    -- sidebar
    local sidebar = CreateFrame("Frame", nil, window)
    sidebar:SetPoint("TOPLEFT", 1, -(TITLE + 1))
    sidebar:SetPoint("BOTTOMLEFT", 1, 1)
    sidebar:SetWidth(SIDEBAR)
    local sidebarBg = sidebar:CreateTexture(nil, "BACKGROUND")
    sidebarBg:SetAllPoints()
    sidebarBg:SetColorTexture(0, 0, 0, 0.28)

    for index, tab in ipairs(tabs) do
        local nav = CreateFrame("Button", nil, sidebar)
        nav:SetPoint("TOPLEFT", 0, -10 - (index - 1) * 32)
        nav:SetSize(SIDEBAR, 30)
        nav.bg = nav:CreateTexture(nil, "BACKGROUND")
        nav.bg:SetAllPoints()
        nav.stripe = nav:CreateTexture(nil, "ARTWORK")
        nav.stripe:SetPoint("TOPLEFT")
        nav.stripe:SetPoint("BOTTOMLEFT")
        nav.stripe:SetWidth(3)
        nav.stripe:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
        nav.label = text(nav, "GameFontHighlight")
        nav.label:SetPoint("LEFT", PAD, 0)
        nav.label:SetText(tab[2])
        nav:SetScript("OnEnter", function(self)
            if currentTab ~= tab[1] then
                self.bg:SetColorTexture(1, 1, 1, 0.04)
            end
        end)
        nav:SetScript("OnLeave", function(self)
            if currentTab ~= tab[1] then
                self.bg:SetColorTexture(0, 0, 0, 0)
            end
        end)
        nav:SetScript("OnClick", function()
            Options.Select(tab[1])
        end)
        navButtons[tab[1]] = nav
    end

    local hint = text(sidebar, "GameFontHighlightSmall", C.dim[1], C.dim[2], C.dim[3])
    hint:SetPoint("BOTTOMLEFT", PAD, 12)
    hint:SetText("/wlp to open settings")

    -- scrolling content area
    scrollFrame = CreateFrame("ScrollFrame", nil, window)
    scrollFrame:SetPoint("TOPLEFT", SIDEBAR + PAD + 1, -(TITLE + PAD))
    scrollFrame:SetPoint("BOTTOMRIGHT", -(PAD), PAD)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        local target = math.max(0, math.min(range, self:GetVerticalScroll() - delta * 48))
        self:SetVerticalScroll(target)
        updateScrollThumb()
    end)
    scrollFrame:SetScript("OnScrollRangeChanged", function()
        updateScrollThumb()
    end)
    scrollThumb = window:CreateTexture(nil, "OVERLAY")
    scrollThumb:SetWidth(3)
    scrollThumb:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.6)
    scrollThumb:Hide()
    function window.Reflow()
        local sideWidth = SIDEBAR
        local navHeight = 30
        for _, nav in pairs(navButtons) do
            sideWidth = math.max(sideWidth, measure("GameFontHighlight", nav.label:GetText()) + PAD * 2)
            navHeight = math.max(navHeight, wrappedHeight(nav.label) + 12)
        end
        local _, titleHeight = measure("GameFontNormalLarge")
        local titleH = math.max(TITLE, titleHeight + 18)
        local winWidth = math.max(WIDTH, sideWidth + PAGE_WIDTH + PAD * 2 + 8)
        window:SetSize(winWidth, math.max(HEIGHT, titleH + #tabs * (navHeight + 2) + 110))
        titleBar:SetHeight(titleH)
        close:SetSize(titleH, titleH)
        sidebar:ClearAllPoints()
        sidebar:SetPoint("TOPLEFT", 1, -(titleH + 1))
        sidebar:SetPoint("BOTTOMLEFT", 1, 1)
        sidebar:SetWidth(sideWidth)
        for index, tab in ipairs(tabs) do
            local nav = navButtons[tab[1]]
            nav:ClearAllPoints()
            nav:SetPoint("TOPLEFT", 0, -10 - (index - 1) * (navHeight + 2))
            nav:SetSize(sideWidth, navHeight)
        end
        hint:SetWidth(sideWidth - PAD * 2)
        hint:SetWordWrap(true)
        scrollFrame:ClearAllPoints()
        scrollFrame:SetPoint("TOPLEFT", sideWidth + PAD + 1, -(titleH + PAD))
        scrollFrame:SetPoint("BOTTOMRIGHT", -PAD, PAD)
        -- Never remeasure a detached tab. It refreshes on its next visit.
        local active=pages[currentTab]
        if active then reflow(active) end
        updateScrollThumb()
    end
    window.Reflow()
end

-- Run once after the scroll child has settled. A rapid tab switch must
-- cancel the old callback, and this pass must not reset a user's scroll.
local function settle(page)
    layoutTicket=layoutTicket+1
    local ticket=layoutTicket
    if not page or not C_Timer or not C_Timer.After then return end
    C_Timer.After(0,function()
        if ticket~=layoutTicket or pages[currentTab]~=page or not window:IsShown() then return end
        reflow(page)
        updateScrollThumb()
    end)
end
local function fontsChanged()
    heights=setmetatable({}, {__mode="k"})
    if window then
        window.Reflow()
        settle(pages[currentTab])
    end
    if exportFrame then exportFrame.Reflow() end
end
UI.OnFontsChanged(fontsChanged)
ns.register("UI_SCALE_CHANGED",fontsChanged)
ns.register("DISPLAY_SIZE_CHANGED",fontsChanged)

-- Shows a tab, building it the first time and refreshing its values every time.
-- A page whose stale() says its layout is out of date is built again.
-- keepScroll: stay where the page was scrolled to (a change made on the page itself).
function Options.Select(name, keepScroll)
    if not window then
        create()
    end
    name = name or currentTab
    if name=="tour" then ns.db.tourDone=true end
    if name~="general" then ns.hidePopupPreview() end
    local scroll = keepScroll and name == currentTab and scrollFrame:GetVerticalScroll() or 0
    currentTab = name

    for _, tab in ipairs(TABS) do
        local key, _, build, rebuild = tab[1], tab[2], tab[3], tab[4]
        local nav = navButtons[key]
        local selected = key == name
        nav.stripe:SetShown(selected)
        nav.bg:SetColorTexture(1, 1, 1, selected and 0.07 or 0)
        nav.label:SetTextColor(selected and 1 or 0.72, selected and 1 or 0.72, selected and 1 or 0.72)

        if selected then
            local page=pages[key]
            if page and (rebuild or (page.stale and page.stale())) then
                page.frame:Hide()
                page.frame:SetParent(nil)
                page=nil
            end
            local fresh=not page
            if fresh then page=newPage() pages[key]=page end
            -- Attach before measuring. The old order measured one tab with
            -- another tab still installed as the scroll child.
            scrollFrame:SetScrollChild(page.frame)
            page.frame:Show()
            if fresh then
                build(page)
            else
                for _,refresh in ipairs(page.refreshers) do refresh() end
            end
        elseif pages[key] then
            pages[key].frame:Hide()
        end
    end

    local page=pages[name]
    window.Reflow()
    settle(page)
    scrollFrame:SetVerticalScroll(scroll)
    updateScrollThumb()
end

function Options.Toggle(name)
    if window and window:IsShown() and not name then
        window:Hide()
        return
    end
    if not window then
        create()
    end
    window:Show()
    if name=="stats" and pages.stats then pages.stats.selectBusiness() end
    Options.Select(name or currentTab)
end
