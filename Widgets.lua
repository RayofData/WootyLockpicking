-- Widgets adapted from Wooty's work. See LICENSE-Wooty.txt.
local ADDON, ns = ...
local UI = {}
ns.UI = UI
local FLAT = "Interface\\Buttons\\WHITE8x8"
local BACKDROP = { bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 }

local function rgb(r, g, b, a)
    return {r/255, g/255, b/255, a}
end
local COLOR = {
    bg = rgb(20, 19, 21, 0.97),
    panel = rgb(30, 29, 32, 1),
    header = rgb(37, 35, 38, 1),
    sidebar = rgb(15, 14, 16, 1),
    field = rgb(12, 11, 13, 1),
    fieldEdge = rgb(65, 60, 53, 1),
    edge = rgb(8, 7, 8, 1),
    rule = rgb(201, 166, 92, 0.32),
    button = rgb(73, 56, 33, 1),
    hover = rgb(112, 86, 50, 1),
    pressed = rgb(53, 40, 23, 1),
    selected = rgb(98, 73, 37, 1),
    disabled = rgb(42, 39, 36, 1),
    disabledText = rgb(156, 151, 142),
    accent = rgb(255, 245, 105),
    gold = rgb(201, 166, 92),
    ivory = rgb(242, 240, 235),
    dim = rgb(170, 166, 160),
    open = rgb(40, 102, 56, 1),
    closed = rgb(112, 45, 45, 1),
    replied = rgb(55, 47, 34, 1),
}

function UI.AccentText(text)
    return "|cfffff569" .. text .. "|r"
end
UI.TITLE = UI.AccentText("Wooty") .. " |cffffffffLockpicking|r"
UI.LOGO = "Interface\\AddOns\\WootyLockpicking\\Media\\wooty-lock.tga"

function UI.Header(frame, height)
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT")
    bg:SetPoint("TOPRIGHT")
    if height then bg:SetHeight(height) else bg:SetPoint("BOTTOMLEFT") end
    bg:SetColorTexture(unpack(COLOR.header))
    local line = frame:CreateTexture(nil, "OVERLAY")
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1.5)
    line:SetColorTexture(unpack(COLOR.accent))
end

function UI.HeaderLogo(parent)
    local logo = CreateFrame("Frame", nil, parent)
    logo:SetSize(22, 22)
    local icon = logo:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(UI.LOGO)
    -- The TGA is opaque. Soften just the four outer corners against the header.
    for _,point in ipairs({"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}) do
        local corner = logo:CreateTexture(nil, "OVERLAY")
        corner:SetPoint(point)
        corner:SetSize(1.5, 1.5)
        corner:SetColorTexture(unpack(COLOR.header))
    end
    return logo
end

local function skin(frame, color)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(unpack(color))
    frame:SetBackdropBorderColor(unpack(color == COLOR.field and COLOR.fieldEdge or COLOR.edge))
end

local function label(parent, font, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    text:SetTextColor(unpack(font and font:find("Normal") and COLOR.accent or COLOR.ivory))
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    return text
end

local function hideTooltip(self)
    if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end
local function tooltip(frame, build, anchor)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
        build(GameTooltip)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", hideTooltip)
    frame:HookScript("OnHide", hideTooltip)
end
-- shared with the settings window so both look the same
UI.COLOR, UI.Skin, UI.Label, UI.Tooltip = COLOR, skin, label, tooltip

function UI.StyleEditBox(box, frame)
    frame = frame or box
    skin(frame, COLOR.field)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetTextColor(unpack(COLOR.ivory))
    if box.SetHighlightColor then box:SetHighlightColor(unpack(COLOR.hover)) end
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEditFocusGained", function() frame:SetBackdropBorderColor(unpack(COLOR.gold)) end)
    box:SetScript("OnEditFocusLost", function() frame:SetBackdropBorderColor(unpack(COLOR.fieldEdge)) end)
end

-- Use native press handling even for secure actions. Tooltip hooks can share
-- the mouse events without replacing the hover or selection state.
function UI.StyleButton(button, caption, primary, selectionColor)
    local fill = primary and COLOR.selected or COLOR.button
    skin(button, fill)
    caption:SetTextColor(unpack(COLOR.ivory))
    local pressed = button:CreateTexture(nil, "ARTWORK")
    pressed:SetPoint("TOPLEFT", 1, -1)
    pressed:SetPoint("BOTTOMRIGHT", -1, 1)
    pressed:SetColorTexture(unpack(COLOR.pressed))
    button:SetPushedTexture(pressed)

    local selected, status, hovered
    local function update()
        local enabled = button:IsEnabled()
        local color = status or (hovered and COLOR.hover) or selected or fill
        local edge = selected and COLOR.gold or (hovered and COLOR.rule) or COLOR.edge
        if status and hovered then edge = COLOR.gold end
        button:SetBackdropColor(unpack(enabled and color or COLOR.disabled))
        button:SetBackdropBorderColor(unpack(enabled and edge or COLOR.edge))
        caption:SetTextColor(unpack(enabled and COLOR.ivory or COLOR.disabledText))
    end
    function button:SetSelected(value)
        selected = value and (selectionColor or COLOR.selected)
        update()
    end
    function button:SetStatusColor(color)
        if status == color then return end
        status = color
        -- Darken the shop state on press without covering its red or green.
        if color then pressed:SetColorTexture(0, 0, 0, 0.3)
        else pressed:SetColorTexture(unpack(COLOR.pressed)) end
        update()
    end
    local function leave()
        hovered = false
        update()
    end
    button:HookScript("OnEnter", function()
        hovered = true
        update()
    end)
    button:HookScript("OnLeave", leave)
    button:HookScript("OnHide", function() if hovered then leave() end end)
    button:HookScript("OnEnable", update)
    button:HookScript("OnDisable", leave)
end

-- Forever's text-size manager changes these font objects independently of
-- their base fonts. Older clients expose only the base names.
local customerFonts = {
    GameFontHighlight = "UserScaledFontGameHighlight",
    GameFontHighlightSmall = "UserScaledFontGameHighlightSmall",
    GameFontDisable = "UserScaledFontGameDisable",
    GameFontNormal = "UserScaledFontGameNormal",
    GameFontNormalLarge = "UserScaledFontGameNormalLarge",
}
function UI.CustomerFont(base)
    local scaled = customerFonts[base]
    return scaled and _G[scaled] and scaled or base
end

function UI.CustomerButton(parent, title, primary, selectionColor)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    local normal = UI.CustomerFont("GameFontHighlight")
    local caption = label(button, normal, "CENTER")
    caption:SetAllPoints()
    button:SetFontString(caption)
    button:SetNormalFontObject(normal)
    button:SetDisabledFontObject(UI.CustomerFont("GameFontDisable"))
    button:SetText(title)
    button:SetPushedTextOffset(0, -1)

    UI.StyleButton(button, caption, primary, selectionColor)
    return button
end

-- Measure inherited fonts, never replace their size. Separate probes avoid
-- disturbing visible wrapping or edit focus when a layout is measured again.
local measures, fontListeners = {}, {}
local measureFrame = CreateFrame("Frame", nil, UIParent)
measureFrame:Hide()
local function measure(font, words, width)
    local probe = measures[font]
    if not probe then
        probe = measureFrame:CreateFontString(nil, "OVERLAY", font)
        probe:SetNonSpaceWrap(true)
        measures[font] = probe
    end
    probe:SetWidth(width or 0)
    probe:SetWordWrap(width ~= nil)
    probe:SetText(words or "Ag")
    return math.ceil(probe:GetStringWidth()), math.ceil(probe:GetStringHeight())
end
UI.Measure = measure
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("TextSizeManager.OnTextScaleUpdated",function()
        for _,fn in ipairs(fontListeners) do fn() end
    end,UI)
end
function UI.OnFontsChanged(fn)
    fontListeners[#fontListeners + 1] = fn
end
