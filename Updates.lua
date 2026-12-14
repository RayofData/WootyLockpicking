-- Newest first. Add one entry per release and match the version in the TOC.
-- Keep the text here. A character only saves the last version displayed.
local _, A = ...
local U = A.UI
local releases = {
    {"0.8.5", "Shop controls, invites and statistics",
        "Decline-and-invite can now act without a previous whisper or AD. With both invite switches on, even a friend’s party invitation can be declined while open. Only local players get an invite back.",
        "Click Whisper once to send the offer. Click Whispered to type a reply. Trade again is on the newest in-person receipt. Only Mark myself places a marker.",
        "Hover over a disabled AD channel for the countdown, Close shop for today’s hours and Last Job for the customer and tip.",
        "Muted ads stay in Market and CSVs. They disappear from chat and alerts. Whispers still work. Use × in Targeting to unmute or unblock.",
        "Business shows your top five tippers. Market lists the latest offer per rogue. Activity shows 25 customers. Both loot lists now show total quantities.",
        "Try Gold looted in General. Selecting a Stealth alert mode or channel plays a preview. Short city names now apply to all messages."},
    {"0.8.4", "Market, whispers and invites",
        "Stats > Market now shows the top five advertisers, the last ten offers and the latest offers from up to 25 rogues. Hover for details or click ? to check a player. My Boxes ranks items by quantity.",
        "Short replies like “ive got a one need picked” count as one box. Targeting adds optional whisper keywords and tracks missed keyword customers. Test decline-and-invite after an ad or whisper. There are no automatic retries.",
        "AD has a 30-second wait per destination. Receipts group the last eligible ad with sends up to 15 seconds before it, Trade first. Shift-right-click × to mute an advertiser. Restore alerts in Targeting.",
        "General adds optional Stealth alerts for other rogues. Test sound and invitation behavior on your client."},
    {"0.8.2", "What's new",
        "After an update, this window shows the changes since your last version. Click Show all versions to look back.",
        "Find these notes again in General > Version history or type /wlp versions. New rogues still start with the setup tour.",
        "The player download is smaller. The developer project keeps the test suite and CSV checks."},
    {"0.8.1", "Mail orders and loot totals",
        "Your first unlock starts one sale per mail order, even without a note or tip. Send unopened boxes back to the same customer. Your own boxes wait until all returns are recorded.",
        "Check the bar for box counts. Stats shows daily totals, all-time drops and the five most frequent advertisers. Clear History affects the selected tab."},
    {"0.8.0 Beta 2", "Personal loot",
        "Improved junkbox tracking with Auto Loot, clarified trade instructions and added separate copy fields for community links."},
    {"0.8.0", "Getting started",
        "Added the setup tour, sample customers, mail orders and suggested tips. Target changes to Open trade when you select the customer."},
    {"0.7.3", "Shop and request controls",
        "Posting an advert opens the shop. Hover over AD for channel timers. Right-click a request’s × to remove a false match."},
    {"0.7.2", "Advert replies",
        "Short whispers such as “I got 5” can appear on the board for five minutes after an advert."},
    {"0.7.1", "Invites and reports",
        "Removed automatic reinvites. Added recent job browsing and grouped seven CSV reports by topic."},
    {"0.7.0", "Shop shortcuts",
        "Click your skill to open Lockboxes or your earnings to see Stats. Last Job lists each box type and required skill."},
    {"0.6.0", "Settings and Auto Loot",
        "Expanded settings, added popup positioning and improved tracking when opening personal boxes."},
    {"0.5.0", "CSV reports",
        "Expanded customer, job and loot records for spreadsheet analysis."},
    {"0.4.0", "Lockbox guide",
        "Added skill requirements and personal opening counts to the guide."},
    {"0.3.0", "Request filters",
        "Added filters for skill and location. Ask boxes disappears when a customer names a recognized box."},
    {"0.2.0", "Personal containers",
        "Added personal box tracking and more shop bar controls."},
    {"0.1.0", "First prototype",
        "Introduced the rogue job board, customer replies, trade helper and tip tracking."},
}
A.VERSION = releases[1][1]

local frame, pending
local function scrollTo(y)
    local range = math.max(0, frame.content:GetHeight() - frame.scroll:GetHeight())
    y = math.max(0, math.min(y, range))
    frame.scroll:SetVerticalScroll(y)
    frame.up:SetEnabled(y > 0)
    frame.down:SetEnabled(y < range)
end

local function render(all, count)
    local lines = {}
    for i = 1, (all and #releases or count) do
        local entry = releases[i]
        lines[#lines+1] = "|cfff3d992" .. entry[1] .. "    " .. entry[2] .. "|r"
        for n = 3, #entry do lines[#lines+1] = entry[n] end
    end
    frame.body:SetText(table.concat(lines, "\n\n"))
    frame.content:SetHeight(math.ceil(frame.body:GetStringHeight()) + 6)
    frame.all = all
    frame.toggle:SetText(all and "Latest changes" or "Show all versions")
    scrollTo(0)
end

-- Use the existing shop widgets and reuse one scroll child for all versions.
local function build()
    local name = "WootyLockpickingNews"
    local f = U.panel(name, 472, 386, "DIALOG")
    f:SetPoint("CENTER")
    U.drag(f)
    table.insert(UISpecialFrames, name)
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24,24)
    icon:SetPoint("TOPLEFT",14,-10)
    icon:SetTexture("Interface\\AddOns\\WootyLockpicking\\Media\\wooty-lock.tga")
    U.line(f,46,-14,372,"GameFontNormalLarge"):SetText("|cfff3d992Wooty|r Lockpicking   v"..A.VERSION)
    local function close() f:Hide() end
    U.button(f,"×",432,-10,26,close)
    local s = CreateFrame("ScrollFrame",nil,f)
    s:SetPoint("TOPLEFT",17,-51)
    s:SetSize(438,274)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel",function(self,delta) scrollTo(self:GetVerticalScroll()-delta*42) end)
    f.scroll = s
    local child = CreateFrame("Frame",nil,s)
    child:SetSize(438,1)
    s:SetScrollChild(child)
    f.content = child
    f.body = U.line(child,0,0,432,"GameFontHighlight")
    f.body:SetWordWrap(true)
    f.body:SetJustifyV("TOP")
    f.done = U.button(f,"Got it",16,-346,86,close,true)
    f.toggle = U.button(f,"Show all versions",110,-346,161,function() render(not f.all,1) end)
    f.up = U.button(f,"Up",332,-346,53,function() scrollTo(s:GetVerticalScroll()-200) end)
    f.down = U.button(f,"Down",392,-346,64,function() scrollTo(s:GetVerticalScroll()+200) end)
    return f
end

function A.showNews(all, count)
    if not frame then frame = build() end
    frame:Show()
    render(all, count or 1)
    A.db.lastSeenVersion = A.VERSION
end

-- Fresh profiles get the tour alone. Older betas have tourDone but no
-- lastSeenVersion, so don't guess which release they came from.
function A.welcome()
    pending = InCombatLockdown()
    if pending then return end
    if not A.db.tourDone then
        A.db.lastSeenVersion = A.VERSION
        A.Options.Toggle("tour")
    elseif A.db.lastSeenVersion ~= A.VERSION then
        local count = 1
        for i, entry in ipairs(releases) do
            if entry[1] == A.db.lastSeenVersion then count = i-1 break end
        end
        A.showNews(false, count)
    end
end
A.register("PLAYER_REGEN_ENABLED",function() if pending then A.welcome() end end)
