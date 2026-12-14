-- Widgets adapted from Wooty Portals 2.1.0. See LICENSE-Wooty.txt.
local ADDON, ns = ...
local UI = {}
ns.UI = UI
local FLAT = "Interface\\Buttons\\WHITE8x8"
local BACKDROP = { bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 }

local COLOR = {
    bg = {0.105, 0.072, 0.050, 0.97},
    panel = {0.205, 0.142, 0.095, 1},
    field = {0.125, 0.084, 0.055, 1},
    edge = {0.49, 0.38, 0.21, 1},
    accent = {0.96, 0.86, 0.60},
    open = {0.09, 0.42, 0.17, 1},
    gold = {0.99, 0.88, 0.59},
    dim = {0.79, 0.71, 0.59},
    ivory = {0.97, 0.93, 0.83},
    replied = {0.29, 0.20, 0.115, 1},
}

local function skin(frame, color)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(unpack(color))
    frame:SetBackdropBorderColor(unpack(COLOR.edge))
end

local function label(parent, font, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    text:SetTextColor(unpack(font and font:find("Normal") and COLOR.accent or COLOR.ivory))
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    return text
end

local function tooltip(frame, build, anchor)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
        build(GameTooltip)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end
-- shared with the settings window so both look the same
UI.COLOR, UI.Skin, UI.Label, UI.Tooltip = COLOR, skin, label, tooltip

function UI.StyleEditBox(box)
    skin(box, COLOR.field)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(COLOR.accent)) end)
    box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(COLOR.edge)) end)
end

local function tint(f)
    return { COLOR.accent[1] * f, COLOR.accent[2] * f, COLOR.accent[3] * f, 1 }
end

COLOR.selected = tint(0.45)
local primaryFill = COLOR.selected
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
    local fill = primary and primaryFill or COLOR.panel
    skin(button, fill)
    local normal = UI.CustomerFont("GameFontHighlight")
    local caption = label(button, normal, "CENTER")
    caption:SetAllPoints()
    button:SetFontString(caption)
    button:SetNormalFontObject(normal)
    button:SetDisabledFontObject(UI.CustomerFont("GameFontDisable"))
    button:SetText(title)
    button:SetPushedTextOffset(0, -1)

    -- Native highlight keeps working when a tooltip sets the mouse scripts.
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.10)
    button:SetHighlightTexture(highlight)

    local selected = false
    local function update()
        local color = button:IsEnabled() and (selected and (selectionColor or COLOR.open) or fill) or COLOR.panel
        button:SetBackdropColor(unpack(color))
    end
    function button:SetSelected(value)
        selected = value
        update()
    end
    button:SetScript("OnEnable", update)
    button:SetScript("OnDisable", update)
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
