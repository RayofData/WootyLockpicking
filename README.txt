WOOTY LOCKPICKING 0.8.5
Beta for rogues on the English WoW Forever client, interface 16001.

INSTALL OR UPDATE FROM 0.8.x
1. Exit WoW and back up your current addon and WTF folders.
2. Replace Interface/AddOns/WootyLockpicking with the folder in the ZIP.
   Check for Interface/AddOns/WootyLockpicking/WootyLockpicking.toc.
3. Log in on your rogue. Use /wlp tour to replay the ten-step setup.
   Finish opens Targeting. See BETA-CHECKLIST.txt for the beta test plan.

Keep your SavedVariables file. The update uses the same per-character profile,
WootyLockpickingProfile, for settings, messages, sales, loot and pending orders.
Old 0.7.3 data stays inactive in WootyLockpickingDB. A first install starts
with the tour and empty history.

Already mailed back an order that Beta 2 still shows as outstanding? Open
/wlp mail, check the sender and number of unlocked boxes, then click Already
returned and Confirm. This records all picked boxes still due to that sender.
Only confirm if you sent all of them. There is no need to mail anything again.

WHAT'S NEW
Upgrading from 0.8.4? Look for 0.8.5 in /wlp news. Check Targeting before
opening. With both invitation switches enabled, ordinary party invitations
can now be declined even without a preceding ad or whisper. See below.
Use Start tour over on steps 2 through 10 to return to the beginning.
You will see the latest changes once per rogue.
Click Show all versions to read earlier notes. Click Got it or press Escape
to close. A new character gets the setup tour first. If you log in during
combat, the update window or tour waits until combat ends.

Use /wlp news for the latest changes. Use /wlp versions or General > Version
history for older notes. Reading these notes leaves your shop and data alone.

BETA FEEDBACK
Tell the person who shared this build which version you used, how to repeat
the problem, what you expected and what happened. Include any Lua error.
Remove character names and private chats from screenshots. Keep your WTF
folder and CSVs private.

FIRST STEPS
/wlp opens settings. On tour step 2 or under General > Minimap button icon,
choose Pick Lock (default) or Wooty (the yellow lock with a W). Click the
minimap button for the shop bar. Right-click it for settings.
Tour step 7 and General both offer Show sample customers. With the shop closed
and board empty, preview three cards. The sample buttons cannot contact anyone,
start a trade or log a job. Choose Clear demo, click any sample × or type
/wlp demo to clear. The trade walkthrough is text only.

Click the red Open Shop button to start. Green Close Shop means you're open.
General > Close the shop if I look AFK starts on. An AFK flag, including /afk,
closes the shop. Open it again yourself when you return. Type /wlp help for
commands. Copy the WootyWoot Discord, YouTube and addons website links from
the title bar, General or the last page of the tour.

MAIL ORDERS
Collect a customer's locked attachments normally. Choose Customer boxes when
prompted. Use My boxes for your own alt. Review pending letters and active
orders with /wlp mail or Stats > Business > Mail orders, below the mail totals.
If two boxes could be the same item, check the bag and slot, use Next match
if needed and click Confirm this box. Closing the question leaves it pending.

While a mail order is active the bar can only unlock identified customer
boxes within your skill. Mail unlock (n) shows how many are eligible. A letter
or box that needs your attention can change the button to Review mail.
After the last pick, Return mail (n) opens the order details. Your own picks
and openings resume when all the orders are returned and reviews resolved.
These protections apply to the addon button and binding. Keep mail separate
if you also use the normal bag interface or another addon.

One sender has one active job, even if the customer sent no note or money.
The first unlock creates the sale. Later unlocks, tips and partial returns
update the same sale across logins. Mail has no five-minute limit. The tip
is split over the picked boxes in the Lockboxes guide. Mail contributes to
Business totals without adding shop-hour earnings, ad credit or personal loot.

Leave the contents inside. Attach the picked boxes to a new letter or reply,
verify the original sender and attachments, and click Send yourself. Automatic
return tracking looks for a successful send to the same character, matching
attachments and the picked boxes leaving your bags. Sending only some of them
leaves the rest pending. Use Already unlocked to correct a missed pick or
Already returned if every remaining picked box for that sender was mailed
back. Both require confirmation and only change your local records.

Pickup tracking needs an inbox change and a matching bag addition. Check
/wlp mail if the prompt is missing. Handle unrecognized items manually.
Collect tips and boxes during the same mailbox visit. A separate gold-only
letter, COD or a missed collection event cannot be attributed reliably.
The addon never reads the body, sends mail or opens customer boxes for you.

ADVERTS AND THE JOB BOARD
AD opens the shop after the game accepts a post. Opening the menu alone
leaves the shop closed. Hover over AD for time open and the time since your
most recent post to each channel used this opening. Changing your meeting
spot or visiting another zone preserves these clocks. Closing resets them.
Once a post goes out, that destination is unavailable for 30 seconds.
Closing and reopening the shop does not bypass this pause. Other channels
stay available. Each send still needs your click. Hover over a greyed-out
channel in the menu for the remaining cooldown. The bar's AD tooltip
shows elapsed time only. Hover over Close Shop for this opening and the
total time open today, including earlier openings.

Arriving in Stormwind, Ironforge, Darnassus, Orgrimmar, Undercity or Thunder
Bluff shows the bar and preserves your open or closed state. Leaving one of
these capitals while open offers Close shop and Keep open. Closing keeps
the bar visible. If the bar is locked by combat, it can appear after combat.

On a customer card, left-click × to hide it. The next eligible whisper
restores the same active request, including its estimates and invitation
status. Right-click × to remove a false positive from Requests CSV, Market
and Shop Hours. Generic whispers from that player stay off the board until
the current window ends or you post again. An explicit lockpicking request
or a configured invitation keyword can start a new request immediately.
Shift-left-click × to block the sender's requests, popups and invitations
in this addon. This leaves ordinary WoW chat and your ignore list alone.
Use Targeting > Block list > × to unblock someone.

Shift-right-click × to move a public or guild advert to Competition and
mute the advertiser. The false request is removed. Recognized offers from
that seller are hidden in WoW chat and silent. Enabled channels still
record offers for Market and Competition CSV. Their public posts do not
trigger jobs, but direct whispers still work. Use Targeting > Muted
advertisers > × to unmute. This is separate from your block list.
A hidden invitation stays linked to the customer for up to
15 minutes in this session. A qualifying trade then updates the same request
to completed. Their invitation status is retained separately.

ADVERTISEMENT REPLIES
In Targeting, Recognize whispers after my ads starts a shared response
window after each successful AD send, whichever channel you use. The default
is two minutes. Choose 1 to 10 minutes with the slider. Changing it measures
from the original send. Closing the shop ends the window.

Every eligible whisper, even "hey" or "?", creates or updates a customer
card during this window. This includes Battle.net whispers that resolve
to one eligible character. Use Ignore in ad replies for phrases to skip.
Separate them with commas and press Enter. Ordinary requests still work
independently. Try /wlp reply I got 5 to preview detection and the ad list
without adding a request. /wlp test still checks a public request.

Replies from an active customer keep updating one card after the window
ends. The board remembers estimates such as "I got 5" or "I have two",
linked boxes and known locations. A question about your location does
not establish theirs. Only confirmed trades add to box and tip totals.
Ask boxes stays available until you know the type or required skill.

Hover over the latest whisper to read up to 12 incoming messages in order.
This conversation stays in memory until the request ends or the shop
closes. Hiding the card keeps the conversation. An eligible reply reveals
the board, including a collapsed board. Instance restrictions still apply.

Only a configured Auto-invite keyword can trigger an automatic invitation
for an ad reply, even with a known box and a verified local customer.
You can always use Invite yourself once the normal checks pass.

On the first completed pick, an ad response credits the last eligible
advert before contact. The Sales CSV lists this send and others up to
15 seconds earlier, including the boundary. Trade comes first, then other
channels, then Say and Yell. Within a group the newest comes first.
Mark ad response changes to Undo ad response. The receipt stays compact.
For message details use My Ads CSV. A later post stays off this job.
Public Trade requests stay organic, even if the customer whispers later.

For an unmarked job, Mark ad response uses the same rule in one click.
Without a recorded whisper, it uses the last send before the first trade.
Manual marking can refer to an older ad outside the detection window.
If no previous send was recorded the ad fields stay blank. Only ads sent through
this addon's AD menu are recorded. Existing jobs keep their previous marks.

INVITATIONS AND JOB HISTORY
Ordinary first invitations default to manual. To enable them, use
Targeting > Automatically send the first invite. Local customers who clearly
request lockpicking can qualify before they name a box. A public question
like "Any rogue?" creates a card for manual follow-up. A later whisper like
"I have 3 lockboxes" can qualify the same customer for an automatic invite.
Ad replies still require a configured keyword. There are no automatic reinvites.
When the game reports that someone is already grouped, their card displays
Already grouped. The enabled group message is whispered once per queue card.
The Invite button becomes available for a manual retry. A normal pending
invitation still displays Invited for 30 seconds.

During the ad response window, an ordinary incoming party invitation can
create a card without a whisper. Decline incoming customer invitations
controls whether the addon declines the prompt. Neither choice sends an
invitation back. A later whisper with a matching keyword can still qualify.

Outside the window, enable both Decline incoming customer invitations
and Automatically send the first invite to decline a party invitation and
invite an eligible local player back. This can include friends even without
an ad or whisper. Turn off automatic decline to accept invitations yourself.

Known distant players, blocked customers, full groups, combat, role and
quest-session prompts and previous invitation attempts are excluded.
When a location is unknown, the addon declines first, then checks /who.
A return invite requires a recent matching city or zone. If the lookup
fails or the client blocks the outgoing invitation, use Invite manually
after verifying the player. The addon does not automatically retry.

Targeting > Auto-invite keywords starts blank. Enter a comma-separated list
such as "inv, silver fox" and press Enter. Clear the field to turn it off.
Each whole word or phrase can appear anywhere in a regular whisper. Case
doesn't matter. "inv" matches "INV please" and skips "inventory". Common
words can spam unrelated players with invites. Choose a distinctive phrase.

With the shop open and Whispers enabled, keywords work without an ad and
independently of either automatic invite checkbox. Blocked customers, ban
words, ignored reply phrases, class and skill restrictions still apply.
The card appears before the location check. An unknown location triggers
a /who lookup. A different city gives you a local chat notice. Only a
matching location within five minutes of the keyword can trigger the
invite. Repeated keywords reuse the same card.

Sending a keyword invite saves the customer in Business history even before
a trade. A decline, group departure or 15 minutes without service
counts as missed in Market. A qualifying trade during the same contact can
still change the outcome to completed. Only actual trades add boxes or tips.

Hover over Last Job for the latest customer's name and visit tip. Older
and Newer let you review five visits. Only the latest receipt can show
Trade again, and only for an in-person job. Stand nearby. If the game
cannot find them, target the customer and click again. The name is checked
before requesting trade. You still handle the trade yourself.

Business shows the top five customers by lifetime tips. Activity shows
the latest visit per customer for up to 25 distinct customers. The search
filters that list. Older records remain in Business and Sales CSV.

BAR SHORTCUTS
Click your Lockpicking rank to open Settings > Lockboxes. Click today's gold to
open Stats. Use Show Jobs (n) or Hide Jobs (n) to toggle the list while open.
Last Job and /wlp last show the current customer's receipt during a return
trade, or the latest completed job. Viewing an older job leaves that choice
intact. The receipt uses separate fields for each box, skill and quantity.

SETTINGS AND POSITIONS
The settings panel is 784 by 624. Lockbox names and level bands have separate
space. At high text scaling a full level band can move under its box name.
In General, Hide bar changes to Show bar when the bar is hidden. Right-click
the cog to hide the bar. Type /wlp bar to bring it back.
Move popup opens a draggable sample of a new request. Release to save, then
click Done. You can also drag a live request. Reset popup returns it to the
top center. The bar and popup remember their positions independently.

RUN A JOB
1. A request shows a name, character level, location and box requirement.
   A question mark means the client has not supplied that information.
   The newest request or reply is on top. Each card shows the latest
   whisper, any original public request, a box icon and the time since
   first contact (59s, then 1m). Hover over the message for earlier whispers.
   Ask boxes is visible on the card and popup until the customer names or links
   a recognized box or gives an explicit skill requirement. A quantity alone keeps the button available.
   Click Whisper to send your configured offer. After a successful send,
   click Whispered to open a private reply box. Type and send it yourself.
   The board uses nearby units, group, friends, guild and recent /who data.
   If the city is unknown, clicking Invite requests a /who check first.
   Target selects a nearby or grouped customer the client can resolve.
   When that player is your target, click Open trade to request a trade.
   Changing targets restores Target. The customer must be in range.
   Invites require a recent matching city or zone. If requirements are
   known, at least one box must be within your skill for an automatic invite.
   A sent invitation changes Invite to Invited. After 30 seconds, Invite is
   available again. Joining changes it to In Party or In Raid. A failed
   attempt stays available. Only your own click can retry an invite.
   Lockboxes includes a manual rank fallback if the Skills API has no value.
2. The trade panel appears alongside the bottom of the regular trade window.
   For a wrong-slot box, click Ask to move box. The customer keeps the item in
   their bottom "Will not be traded" slot. If the box is above your skill, the
   left button instead offers the high-skill message. Otherwise that button
   stays hidden. Unlock box applies Pick Lock. After it is picked, the right
   button becomes Complete trade. Click it to accept your side. The other
   player still accepts their side. The small ± button switches panel size.
   Walk-up lockbox trades also work when the chat shop is closed.
3. A completed trade shows the customer's cumulative receipt. Subsequent
   qualifying trades up to and including 300 seconds after the last qualifying
   trade with that customer share one job. Each customer has a separate clock.
   A money-only follow-up adds to that job's tip. Outgoing money, other goods,
   unrelated services, and canceled trades do not add tip income.
4. The receipt shows the name, level, location, local date and time of the
   latest trade, box count and combined tip. Identical boxes share a row
   with required Lockpicking skill and quantity. Use Previous and Next for
   more than six distinct types. A tip-only trade changes no box counts.
   Thank customer sends the configured message and hides the receipt on
   success. Close and X hide it silently. The next qualifying trade reopens
   the updated job. Thanked prevents duplicate messages until the tip rises.
   Use Older and Newer to change jobs. Previous and Next page through box types.

FINDING CUSTOMERS
In Targeting, Where to Listen controls incoming request detection. Where to
Advertise separately controls the available channels in the AD menu. Both
start with General, Trade and Yell enabled. Say, Services, TradeLocal and
Guild are opt-in.
Reopen AD after changing channels. If a destination changes while the menu
is open, choose it again from the refreshed menu.

The built-in terms are listed under each field. In "LF lockpicking", lockpicking
identifies the service and LF signals that the speaker wants to buy it.
Both request filters start enabled. One hides a request when every
named box has a known requirement above your current skill. The other hides a
customer recently located in a different known city. Requests with missing
information stay visible unless the other filter independently applies.
Matching requests still count in demand and Requests CSV. Enabling a filter
suppresses the board row, new-request popup, sound and invitation. Disabling a
filter restores matching unexpired rows without a retrospective notification.

MESSAGES AND ADS
Open /wlp messages. Each message has its own enable switch, editor and sample
preview. After inviting and Already grouped are always whispered. Choose
Whisper or Party / raid for other replies when the customer is in your group.
Outside the group, the addon whispers the customer.
The meeting spot is saved for each zone. Tokens are case-insensitive.
%name%, %level%, %box%, %boxes%, %need%, %skill%, %tip%, %zone%, %location%, %price%.
Enter a suggested tip per job in copper and press Enter. The preset buttons
save 10s (1000), 25s (2500), 50s (5000) or 1g (10000). You can also type 50s
or 1g 25s. Use %price% to display the amount. Suggestions start at 0c
and never count as income. With Short city names in all messages enabled,
%zone% and %location% use ORG, UC, TB, SW, IF and DARN in announcements,
adverts, whispers, party and raid messages. Typed custom text stays intact.
Click AD and choose a destination to post once. Say and Yell use Nearby
advert. Other destinations use Channel advert. %tip% drops zero
denominations, so a two-gold tip appears in the thank-you as 2g.
AD is on the shop bar. You can also bind the advert menu, the trade action,
and the action for boxes in your own bags in the game key bindings.

SHOP BAR
Left-click the brass cog for settings. Right-click it to hide the bar while
listening continues. /wlp bar restores it, as does clicking the minimap icon.
Tour step 3 and General > Alerts offer the same sound and game volume choices.
New profiles use Auction house bell. Existing profiles keep their saved alert.
The sound setting applies to new requests outside instances. Click a choice
in Settings > General to preview it. Follow game volume offers Master, Effects,
Music, Ambience and Dialog. Selecting a channel plays your current alert there.
Pearl pickup uses the built-in PickUpGems sound kit 1221 (file 567568).
https://www.wowhead.com/forever/sound=1221/pickupgems
Goblin hellos cycles through four lines. Gold looted uses the large coin
sound. It replaces Ready check, including the previous saved choice.

General > Play Stealth for other rogues starts Off. With the shop open
outside instances, All Rogues alerts you to other rogues' offers. Local Only
uses a recent lookup or a city mentioned in the offer. An ad's channel alone
does not place the seller. At most one alert sounds every five seconds.
Every detected offer still counts. Selecting Local Only, All Rogues or
an advert sound channel plays a preview. Selecting Off is silent.
Previews and local alerts use the normal channel volume. With All Rogues,
other zones and unknown locations use about half volume. If the client
rejects quiet playback, the addon tries normal volume. Muted ads stay silent.

Use /wlp ad test <message> to check a Trade offer locally. Open the shop,
enable Trade under Where to Listen and choose a Stealth alert mode.
Try /wlp ad test Rogue LFW lockpicking in SW and change SW to IF or Org.
Omit the location to test an unknown zone. The parser checks your exact
message, so "Rogue LFW" alone does not count as a lockpicking offer.
The test prints both zones and the playback result. Client acceptance
cannot confirm what you hear. Repeat freely. Tests never post an advert,
record a customer or affect the five-second cooldown on real offers.

PLAYER INFORMATION
Hover over ? beside a name for available level, class, area and lookup time.
Click to check /who. Only one search runs at a time. Allow six seconds
between searches or eight seconds for a timeout. A missing result does
not prove that someone is offline. Successful searches become last known
after five minutes. Reloading clears the lookup cache. Browsing Market
does not start searches. The game may display results in chat.

SELF MARKER
In General, enable Mark myself and choose an icon. After grouping, click
the icon in place of the lock logo. Opening shop and unlocking boxes never apply
markers. Use /wlp bar if necessary. Raid marking needs the shop open and
leader or assistant permission. If you disable the option, use Clear
marker when offered. Change marker settings outside combat.

LOCKBOX GUIDE
Open /wlp and choose Lockboxes. Skill is required Lockpicking. Ranges on
footlockers cover different variants of the same type. Unlocked combines
personal picks (bags and world) and confirmed customer picks. Opening an
already-unlocked box increases Personally opened only. Doors and practice locks are excluded.
Hover to see the number personally opened, actual coins looted, and customer
tips allocated to that type. The tooltip also summarizes personal item quantities
by rarity. Recipes are included in the rarity counts. Uncached quality is shown
as unknown. Only identified recipes count. The total job tip is shared equally per confirmed
box. For two Iron and one Steel with a 2g tip, Iron gets 1g 33s 33c and Steel
gets 66s 67c. Largest fractional remainders receive the leftover copper. Equal
remainders use canonical box-name order. A follow-up box or payment recalculates
that job. Incomplete historical box counts appear as Unallocated tip. The rows have no click action. Saved history is read as recorded.

Lv on a lockbox or junkbox retains the earlier guide's example enemy level.
Fishing rows show a representative zone’s character levels. Hover for minimum
effective Fishing (including bonuses) and additional documented pairs. These examples
are Wetlands 20–30 / 55, Stranglethorn's main coast 30–50 / 130, Tanaris
40–50 / 205, and Azshara's Bay of Storms 42–55 / 330. Other waters can
differ. Fishing skill is distinct from the Lockpicking needed to open a box.
Reference: https://www.wowhead.com/forever/guide/professions/fishing/overview-leveling
Chest zone levels: https://www.wowhead.com/forever/item=6354/ and items 6355, 13875, 13918.
Footlocker variants: https://wow4ever.quest/en/articles/ganzua-picaro-wow-forever

PERSONAL CONTAINERS
Unlock (n) shows how many locked boxes you can pick across your bags.
The button becomes Open (n) when all eligible boxes are unlocked. A box
above your current rank can stay in your bags while you open the others.
Each click operates on one box. Personal tracking works while the shop is closed.
Stats > My boxes counts unlocks and openings separately by source and
container name. Its World footlockers section includes Waterlogged, Battered,
Dented, Mossy, Scarlet and Syndicate footlockers, including types with zero
observations. Each line shows personal picks, openings and looted coins.
Items and coins enter the log as you collect them. Reopening
a partially looted container with a known identity retains its original record.
The Personal Loot CSV includes both observed actions, stacks and coins.
The addon uses item or object GUIDs,
recognized container names and observed bag actions. An unidentified source can
be missed. In a group it uses your own English loot or money message for world
loot. Doors, creature loot, and other players' picks are excluded.

CHECKING AUTO LOOT
Use Unlock on a Worn Junkbox. That action counts one successful pick.
Then click Open. Compare Stats > My Boxes, the Worn Junkbox tooltip and
Personal Loot CSV. Each should reflect one additional opening and the loot
you actually received.

When Auto Loot leaves no usable slot or chat receipt, the bar checks for
the clicked box disappearing and compares item quantities before and after.
The comparison uses total counts across bags, including an increase in an
existing stack. Coin changes need evidence of a box opening. A balance change
alone cannot establish that a box was opened. These temporary comparisons
are discarded after use. Chat, slots and bag counts can describe the same
stack, which should count once. No extra data is added to the CSV schema.

Overlapping loot or money changes can make attribution uncertain. Keep the
first test separate from other looting, mail or trades. Unmatched events may
still leave gaps. Moving or unlocking a box alone never counts as opening it.

STATS AND SEVEN REPORTS
Type /wlp stats. Click a tab, then its CSV button. Press Ctrl+C to copy
the selected text. Save as a UTF-8 CSV or import into a spreadsheet.
Timestamps ending in _utc use UTC. Onscreen dates use local time. Blank
means unavailable. Currency columns ending in _copper use whole copper.
One gold is 10,000 copper. Boolean columns use 1 or 0.

Business
  Sales           One row per job. Includes class, race, guild, location,
                  customer and rogue details, box names, total tip and source.
                  ad_sent_utc and ad_channel identify the credited send.
                  ad_candidates lists channel and UTC time for each send
                  in the 15-second group, in channel priority order.
                  See My Ads for original text and destination details.
                  A channel and timestamp can repeat within one second.
                  Use Sales directly for totals to avoid counting tips twice.
                  For source mail, the final mail_status column shows
                  unlocking, awaiting_return, partially_returned or returned.
                  It is empty for in-person sales. A 0c mail job is included.
                  Export again after returns to get the latest status.
  Shop Hours      One row per open period at a location. Moving or updating
                  your spot starts another interval. Interrupted intervals
                  have no invented close time. Only open-shop trades count here.
  My Ads          Each advert successfully submitted, with destination,
                  location, skill, timestamp and text.

Market
  Requests        Channel, shop status, box needs, location, filter, outcome,
                  invite_status and message. The filter shows the last reason
                  the card was hidden, such as Above skill or Elsewhere.
                  None means no filter was applied. Sender and job identifiers
                  are omitted. Private message fields stay blank, including
                  for older records. Public text masks player links and direct
                  sender-name matches. Review it before sharing.
  Competition     Advertiser, text, channel, time, price and location
                  when recognized. The wording indicates an offer. The actual class
                  and price charged may differ. The verbatim advert can mention
                  skill. The export has no separate skill column.

Enabled channels are monitored while closed. The shop remains silent and
does not invite. A direct lockpicking request such as “Still doing LP?”
counts as missed even long after you leave town. While closed, short generic
messages like “inv” stay out of the report. Public requests remain in the
closed-shop observations. See Market for the missed whisper count.

The Requests outcome changes from invited to completed after service.
invite_status can be none, pending, accepted, not_accepted or unknown.
Accepted means the character was observed joining your party or raid.
An explicit decline, an already-grouped reply or 30 seconds without a join
shows not_accepted. A later observed join can still update the record.
An invitation outside the addon can be matched if the client supplies its
English invitation confirmation. Older invitations with no acceptance data
or interrupted pending invitations show unknown. Pending matches end on
reload. Saved keyword customers and their invitation history remain.

Market shows up to five rogues by total ads. Ties use name order.
Each row includes the latest text, a last-known area if available, and
the most used channel. Channel ties use alphabetical order. Hover over
the row for the full stored offer and time. Ad wording is unverified.
Latest offers per rogue shows one ad per seller, newest first, up to 25.
Offer areas can include the bank, steps, auction house, bridge and Trade
District from the text. They are clues, separate from a /who location.
The Competition CSV keeps all recorded ads. Most requested box level uses
the Lockpicking skill needed. It counts each known level once per request
and excludes unknown levels. Ties use the lower skill.

Competition uses public or guild messages. Your own posts,
plain item sales and private messages are excluded from Competition.
Each genuine repost counts, even when its wording is identical. Duplicate
delivery of the same chat line ID counts once. Ordinary follow-up replies
can add box details to an existing ask. A closed-shop request can match a
sale for up to 15 minutes in the same session. Trade requests are always
organic. Use Mark ad response on an eligible receipt to link the group of
prior sends automatically. Previously unsaved chat text stays blank.

My Boxes and Pickpocketing show today and all-time totals. Each lists up
to 25 items by all-time quantity, with equal totals in name order. A stack
of four adds four. Both CSVs keep all recorded items and quantities.

My Boxes
  Personal Loot   Only lockboxes, junkboxes, fishing chests and footlockers.
                  One row per item stack or one row if nothing is recorded.
                  Sum opened to count opened boxes across multiple stacks.

Pickpocketing
  Pickpocketing   Sum picks to count pockets. Includes time, enemy, level,
                  zone, items, quantities, rarity and vendor value when known.

Both loot reports record coins and counts once on the first row. Sum
coin_copper directly. Sum stack_sell_copper for potential vendor value.
The addon compares cleared slots against personal chat receipts and never
uses a character's money balance as a pickpocket receipt. It requires a
successful Pick Pocket and matching loot evidence. Missing target, source
or event data can leave gaps. Empty and failed attempts are omitted.
A junkbox obtained by Pick Pocket appears in that report. Opening the
junkbox later puts its contents in Personal Loot.
https://www.wowhead.com/forever/spell=921/pick-pocket
https://warcraft.wiki.gg/wiki/API_GetLootSlotInfo

Clear History names the selected Stats tab and asks for confirmation.
Business clears finished sales, your adverts and shop hours. Market clears
requests and competitor ads. My Boxes and Pickpocketing each clear their own
loot history. Totals derived from those records will change. The other tabs'
records, settings, unresolved letters and unfinished mail orders are preserved.
Review names and chat text before sharing a report.
No CSV is uploaded or sent to other people.

SOURCE CREDITS
The UI widgets, settings layout, message editor, export dialog and name
handling were adapted from Wooty's MIT-licensed work. Wooty also provided
the Wooty woot! sound, community links, video button artwork and a reference
for the setup tour. See LICENSE-Wooty.txt for the copyright and MIT notice.
The yellow W lock was supplied for this project by its author. The purple
website icon comes from WootyWoot at https://wootywoot.com/icon.svg
https://wootywoot.com/addons
https://www.youtube.com/@itswootywoot
https://discord.gg/kUDCVyyY2u
The rogue workflow was independently implemented using Deadbolt 1.0.4 and
Enchanting4Ever 0.34.1 as behavior references. Box requirements were checked
against the following WoW Forever lockpicking references.
https://forg.gg/en/forever/tips/lockpicking
https://wowforever.kickegg.net/articles/forever-rogue-lockpicking-guide?lang=en

These sources cover fishing zone bands and water difficulty.
https://www.wowhead.com/forever/item=6354
https://www.wowhead.com/forever/item=6355
https://www.wowhead.com/forever/item=13875
https://www.wowhead.com/forever/item=13918
https://thesaltybobber.com/classic/skill-calculator/
Classic-reference object ranks should be confirmed on Forever.
https://legacyofwarcraft.com/db/classic/object/179486.html
https://legacyofwarcraft.com/db/classic/object/179487.html
