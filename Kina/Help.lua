local ADDON, C = ...
-- Kina: the Help tab, "How Kina works" (0.9.1). Topics down the left, the words on the
-- right. Plain data: edit TOPICS to change, add or remove a topic. The numbers match
-- Rep.lua / Payout.lua / Vouch.lua / Rules.lua: change them here too if a rule changes.
local G, GR, R = "|cffffc54a", "|cff9d9d9d", "|cffff6a50"
local function H(s) return "\n" .. G .. s .. "|r\n" end

local TOPICS = {
  { "What Kina is",
    "Kina is a gold companion for WoW Forever. It does four things:\n\n"
    .. G .. "Hot mobs.|r The Hot Farms tab lists the mobs worth far more per kill than anything else at their level. "
    .. "They carry a grey logo on their nameplates that lights up for you at 30 kills, with what they pay you.\n\n"
    .. G .. "Your gold per hour.|r Press Start and the widget tracks gold, loot, kills and XP per hour, "
    .. "every item at its best price, with AH prices shared by every Kina on the realm.\n\n"
    .. G .. "Farming with friends.|r Kina users who join a farm share one log, and everyone gets credit for the whole "
    .. "group's loot. Kina shows each player's fair share.\n\n"
    .. G .. "Your name.|r Your " .. G .. "Renown|r and rank grow as you farm with other "
    .. "Kinas. They're on your profile, with your title and the cosmetics you've earned.\n\n"
    .. GR .. "Kina is free. It never asks for money and never sells anything.|r" },

  { "Hot mobs",
    H("The list") .. "Hot mobs are chosen by the Kina team and change as often as the market does. Hot Farms shows "
    .. "where each spawns; click one for a waypoint to the thickest spot.\n"
    .. H("HOT and kill") .. "|cffff7a1aHOT|r: the best mob in its zone by a wide margin, or one whose drop is on a price streak. "
    .. "|cffffc54akill|r: one of the top 3 in its zone, well above its level. Only these outliers are listed: a level range with "
    .. "nothing that stands out shows nothing (the Farms tab has the best for your level).\n"
    .. H("Hot mob cards") .. "Every mob that's ever been on Hot Farms has a card (You > |cffffc54aCards|r). Hover a hot mob: the top right of its tooltip shows its Kina logo (grey until it lights up for you, on fire after) and your card kills toward the next level, like 14/30 or 31/100. Earn it with 30 kills made while it's hot (kills while it's off the list don't count), then it climbs: "
    .. "|cffffffffCommon|r 30, |cff1eff00Uncommon|r 100, |cff0070ddRare|r 250, |cffa335eeEpic|r 500, |cffff8000Legendary|r 1,000 kills. "
    .. "Sort by rarity, level, kills, name or zone; click a card for its Hot Farms details. Anyone can see your cards on your profile.\n"
    .. H("Per hour") .. "A mob's page works out an hour there: kills an hour from your own kills of that mob (the time "
    .. "between kills less than 2 minutes apart, so breaks don't count), or other Kina players' pace, or yours on mobs like it; "
    .. "capped by how many spawn there and shared with other Kina players farming it. Then its drops, greens you've seen it drop, "
    .. "and the herbs and ore around it you can gather. It says |cff7CFC00measured|r or |cff9d9d9destimated|r.\n"
    .. H("Nameplates") .. "Every mob on Hot Farms gets the Kina logo above its nameplate, with its gold per kill in green beside it.\n"
    .. H("Your zone") .. "On Hot Farms, mobs in the zone you're in are white; the rest are grey.\n"
    .. H("Dungeons and elites") .. "Dungeon and elite mobs are hidden until you turn on |cffffc54aDungeons|r or |cffffc54aElites|r "
    .. "at the top of Hot Farms. They're tagged (dungeon) or (elite) in the list, and the nameplate logo follows the same toggles.\n"
    .. H("Skinning") .. "With |cffffc54aSkinning|r on (it starts on if you have the profession), skins count toward a mob's worth: "
    .. "your own skinning results once you've skinned it 5 times, otherwise the usual leather for its level (marked est.).\n"
    .. H("Lighting one up") .. "A hot mob's logo stays grey until you've killed it " .. G .. "30 times|r. Then it lights up, "
    .. "with your own gold per kill on its nameplate.\n"
    .. H("The archive") .. "Mobs that come off the list wait in Hot Farms > Archive with your kills, gold per kill, "
    .. "total gold and card. Cards only level up while the mob is hot.\n"
    .. H("Why it's hot") .. "The list shows the drop that pays most and its " .. G .. "drop chance|r (\"Tiger Meat: 57% drop chance\"). "
    .. "Click a mob for the full story, including " .. G .. "What changed|r: when it became hot, the top drop's price today "
    .. "against its usual price over the last two weeks (a " .. G .. "price spike|r, or a steady price), and the recipes it's used in.\n"
    .. H("The nameplate badge") .. "Hot mobs carry the Kina logo beside their name. It works with Blizzard's nameplates and with "
    .. "nameplate addons such as Threat Plates, and finds its place again when you hover or target the mob. Turn it off in Settings." },

  { "Farms",
    "The |cffffc54aFarms|r tab answers one question: where do I make the most gold an hour right now?\n"
      .. H("Best for your level") .. "Every priced mob from your level down to 6 below, ranked by gold an hour. That hour adds up the "
      .. "mobs' coin and drops, the greens they drop, and the ore and herbs that spawn around their camp (Kina carries the real node "
      .. "spawn points), less the time gathering takes. It fills itself from Hot Farms; the Gathering, Skinning, Elites and Dungeons "
      .. "toggles at the top work here too.\n"
      .. H("Pace") .. "How fast you kill decides the hour. Kina times your own kills of each mob (gaps over 2 minutes don't count): "
      .. "|cff7CFC00measured|r once you've made 20 kills over 10 minutes; before that it uses |cff8fd3ffKina players|r' pace on that mob, "
      .. "then your pace on mobs like it, then a typical pace (lower for elites and mobs above you). A camp only has so many spawns, "
      .. "so the pace is capped, and shared when other Kina players farm there too (the Crowd column).\n"
      .. H("Kina Discoveries") .. "Farms that take more than killing: buying from a vendor to sell on the AH, the two auction houses, "
      .. "crafting chains, mining loops and more. Kina works these out each week and lists them with their steps and what you need. "
      .. "Click one for the steps; right-click, or Start route, to head for the first stop.\n"
      .. "Kina finds some in your own scans too (marked |cff7CFC00your scans|r), including crafts: one that sells to a vendor "
      .. "counts at how fast you can craft it, one that sells on the AH only as many as really sell. A craft is listed only when it "
      .. "beats your best hot mob.\n"
      .. "Every discovery is checked against your prices now, the same way the profession window and tooltips price things: "
      .. "a two-auction-house trip shows only while the Booty Bay prices are under 30 minutes old, and nothing is listed unless Kina "
      .. "has watched it sell where you'd sell it. Discoveries is |cffff9f1a(BETA)|r: its numbers are still being tuned.\n"
      .. H("Fastest route") .. "Every route takes the quickest way: walking or riding, the flight points this character has, "
      .. "your hearthstone when it's ready and helps, and boats, zeppelins and trams. Chat lists the steps and the arrow takes "
      .. "you through them one at a time. Open any flight master once so Kina knows your flight points; flight times become "
      .. "exact as you fly them.\n"
      .. H("Routes") .. "Right-click a farm, or press |cffffc54aStart route|r on its page: an arrow points the way (yards and time to go "
      .. "underneath) and a line of dots on the minimap leads there. It takes you to the camp, or to the entrance for a dungeon. "
      .. "It ends when you arrive, when you walk into the dungeon, when you click its X or right-click it, with /kina route stop, "
      .. "or when you start another. Shift-drag the arrow to move it.\n"
      .. H("Other Kina here") .. "The Crowd column counts Kina players killing that mob right now (each Kina says so while it farms; "
      .. "after 25 quiet minutes they drop off). More players there means fewer spawns each, so the hour shrinks." },
  { "Two PCs",
    "WoW keeps each PC's saved data separately, and addons can't read files, so on its own each PC only knows what you "
      .. "did on it. Kina carries your progress across two ways:\n"
      .. H("Automatic: the Kina Sync program") .. "Install Kina Sync (on Kina's GitHub page) on both PCs and pick a cloud folder both "
      .. "already sync (Google Drive, OneDrive or Dropbox). It starts with Windows and, while WoW is closed, carries each PC's copy "
      .. "to the other. At your next login Kina merges it and says so in chat. Cards come along too.\n"
      .. H("By hand: export and import") .. "On the PC you just played: |cffffc54a/kina export|r and copy the code. On the other PC: "
      .. "|cffffc54a/kina import|r and paste it. Carries your Renown and season, streak, farms, commendations given and kept items "
      .. "(not cards).\n"
      .. H("Safe by design") .. "A merge only ever raises numbers and adds what's missing: the higher Renown, Kina XP, gold and kill "
      .. "counts, every farm and commendation from both PCs, the streak from both PCs joined into one. Nothing is deleted. A copy that's damaged "
      .. "or edited is skipped. |cffffc54a/kina sync undo|r puts back what you had before the last merge, and |cffffc54a/kina sync|r "
      .. "shows what Kina sees.\n"
      .. H("Don't share one folder") .. "Don't point both PCs' WoW folders at the same cloud folder: whichever PC saves last overwrites "
      .. "the other's progress. Each PC keeps its own; Kina Sync carries the copies." },
  { "Auto-sell",
    "Off by default: Settings > |cffffc54aAuto-sell vendor items|r.\n\nAt a merchant, Kina sells only two kinds of item: "
      .. "|cff9d9d9dgrey junk|r your junk seller left behind, and unbound weapons and armor the vendor pays clearly more for (15%) than "
      .. "anywhere else: your auction house, Booty Bay's, or disenchanting (it needs AH prices under a day old).\n"
      .. H("It never sells") .. "Trade goods, cloth, leather, herbs, ore and other materials, anything a quest of yours uses, quest items, "
      .. "soulbound gear, food, potions, ammo, bags, recipes, items you track, and anything you keep: /kina keep and shift-click the "
      .. "item (again to undo). Items it would sell say so in their tooltip.\n"
      .. H("After your junk seller") .. "Kina waits until your junk addon (or you) has sold the greys, then sells, 12 at most, so its items "
      .. "are the newest on the merchant's Buyback tab and every one can be bought back. Chat lists what it sold. When more are left, "
      .. "|cffffc54aSell all|r and |cffffc54aSell another 12|r buttons pop up on the merchant window.\n"
      .. H("If the game says no") .. "If WoW Forever doesn't let addons sell by themselves, a |cffffc54aSell N (Kina)|r button appears on the "
      .. "merchant window instead: one click sells them." },
  { "AH prices",
    "Kina prices every item from auction house scans: yours, your group's and guild's, and every Kina on the realm.\n\n"
    .. "- The " .. G .. "freshest scan wins|r. A new price over 3x away from the last one, from a single Kina, waits as "
    .. G .. "unconfirmed|r (the tooltip says so) until a second Kina's scan agrees: real swings arrive one scan later, "
    .. "and one tampered copy of Kina can't set a price.\n"
    .. "- " .. G .. "Your bags stay fresh|r: every few minutes Kina asks the network for newer prices of everything in your bags, "
    .. "and hovering any item whose price is over 10 minutes old asks for that one item first, ahead of everything else. Any "
    .. "Kina with a newer scan answers within seconds, and the newest price wins. (The game allows one full scan every 15 "
    .. "minutes, so the newest scan on the realm is as live as prices get: with a few Kinas online, minutes old.)\n"
    .. "- Shared scans carry the cheapest three price levels of everything that sells, so deal checks and posting advice "
    .. "see the real price ladder, not just the cheapest listing.\n"
    .. "- Scan by opening the AH and clicking the bar at the bottom of Kina. The game allows one scan every 15 minutes.\n"
    .. "- Hover the bar to see which scans Kina has and what's syncing. " .. G .. "/kina net|r shows the network: prices "
    .. "received, how many of your fresh prices came from other Kinas, requests you answered, and the last hour.\n"
    .. "- " .. G .. "Other scanning addons|r: Kina reads every full scan, whoever asks for it, and chat says which addon is "
    .. "scanning. With Crafter's Journal, ForeverForge's auction module or Auctionator installed, Kina takes a back seat: "
    .. "one scan per click, no repeats. Settings: \"Kina scans the auction house\" off and Kina never asks for a scan itself.\n"
    .. "- " .. G .. "Sales speed|r counts listings bought between scans; listings that were about to expire don't count.\n"
    .. "- " .. G .. "\"One seller has 90%\"|r: one player holds most of that market and sets its price.\n"
    .. "- Turn off sharing in Settings: \"Share AH prices with every Kina\".\n"
    .. "- The tooltip shows the exact cheapest listing; what you keep after the AH's cut is underneath.\n"
    .. "- " .. G .. "Lockboxes and junkboxes|r: open a few and the tooltip shows what one holds on average and a fair tip "
    .. "(10%) for the rogue who opens it." },

  { "Farming together",
    H("Starting") .. "Press Start on the widget. Kina users in your group get an invite: Join or No thanks. Nobody is put in a farm "
    .. "without clicking Join. A roster shows who's in, who said no and who hasn't answered. Everyone who joins shares one "
    .. "farm log, so every widget shows the same numbers. Anyone in the farm can end it for everyone.\n"
    .. "- Said no? Your widget doesn't track the group's farm, and you can't start your own until it ends.\n"
    .. H("What counts") .. "- A farm counts for Renown after " .. G .. "15 minutes|r. Paused time doesn't count.\n"
    .. "- If anyone in the farm is " .. R .. "under level 10|r at any point, the farm gives no progression. The split still works.\n"
    .. "- A solo farm runs until you press Stop (time logged off doesn't count). A group farm stops itself "
    .. G .. "an hour after its last kill|r, and counts as ending at that kill.\n"
    .. H("Leaving and coming back") .. "Leave the group, reload, or disconnect mid-farm and you stay in the farm. Back in the group, "
    .. "your widget shows " .. G .. "SYNCING|r while it catches up, then the same numbers as everyone else. What you looted while "
    .. "out counts once. If you were away " .. G .. "2+ minutes|r, loot from that time isn't shared either way. If whoever started "
    .. "the farm leaves, the next player takes over and nothing is lost. If they log off or leave and you press "
    .. G .. "Stop farm|r, you leave the farm on your own and your split uses the log as your Kina has it.\n"
    .. H("Fixing the log") .. "Right-click a partner's item on the Session page to leave it out, or to dispute its price "
    .. "(it then counts at its vendor price for everyone; disputes are logged). You can't leave out your own loot: a partner can." },

  { "The split",
    "When a group farm ends, Kina shows each player's fair share of what the group looted, so you can split it however "
    .. "you like. Nobody owes anybody: Kina doesn't keep debts.\n\n"
    .. "Each item counts at its best price: auction house, vendor or disenchant. Coin isn't part of it: the game already "
    .. "splits coin.\n"
    .. H("Your credit") .. "Everyone in the farm gets credit for " .. G .. "everything the group looted|r: Renown, "
    .. "gold farmed, card kills and the leaderboards all count the whole group's loot." },

  { "Commendations",
    "At the end of a qualifying farm a window asks how your partners did. It stays until you press Done; then that farm's "
    .. "commendations are closed.\n\n"
    .. "- Up to " .. G .. "2 thumbs up|r per farm. Each one gives that player " .. G .. "+10% Renown|r for that farm.\n"
    .. "- " .. R .. "Thumbs down|r for as many as deserve one. They show on the player's profile.\n"
    .. "- Never both to the same person, never to yourself or your own characters.\n"
    .. "- Only players who were in that farm with you can commend you for it." },

  { "Renown",
    "Renown come from farming with other Kinas. A farm counts only when another Kina confirmed it: "
    .. "solo farms track your gold but earn nothing.\n"
    .. H("Earning") .. "- " .. G .. "10 points a minute|r while you're active (a kill, loot or gather in the last 3 minutes).\n"
    .. "- Times your " .. G .. "pace|r: the group's gold per person per hour against the usual for your level, 0.5x to 3x.\n"
    .. "- Plus your bonuses, which all add up: party (+5% per other Kina, up to +20%), streak (+2% for each day in a row you log in, up to "
    .. "+20%), campfire (+10% while Camp Benefits is on you), +1% for every track level this season, and +10% for each "
    .. "commendation for that farm.\n"
    .. "- Quest gold, quest XP and quest items never count.\n"
    .. H("Streak") .. "Every day you log in counts, on either PC. Away more than 24 hours and it's halved; more than 48 hours "
    .. "and it's gone. Two days in a row at half brings it back. "
    .. "Your streak carries into every new season: a season never resets it.\n"
    .. H("Ranks") .. "Ten ranks from the Wanderer to the Everlasting, each a title in its quality color. Each season starts "
    .. "every track and its bonus over; your cosmetics and titles stay." },

  { "Season 1 Cosmetics", "", guide = true },
  -- 1.0.6: write to the developer (Feedback.lua builds the page)
  { "Feedback", "", feedback = true },

  -- 1.0.6
  { "Controller",
    "Turn on gamepad mode in the game's options and Kina's windows work with the controller too.\n\n"
    .. H("In a Kina window") .. "D-pad: move between buttons (lists and long pages scroll along).   A: press.   B: back / close.\n"
    .. "X: show what pointing the mouse at it would show.   Y: the right-click action.   LB / RB: previous / next tab.\n"
    .. "On a slider, D-pad left / right changes it.\n\n"
    .. H("Outside Kina") .. "Kina only takes the controller while one of its windows is open and you're out of combat. "
    .. "A fight starting hands every button straight back to the game.\n\n"
    .. H("Key bindings") .. "Options > Key Bindings > Kina: open / close Kina, Start / stop farm, Scan the auction house, "
    .. "Open Hot Farms, and a waypoint to the nearest hot mob. Put them on controller buttons.\n\n"
    .. H("Window size") .. "Settings has Window size buttons, so you never have to drag the corner. "
    .. "Turn the controller part off in Settings if you use another controller addon." },

  { "Your rank",
    "Your rank is your Renown rank, 1 to 10: it's the number on the plate under your portrait ring and the title after your name. "
    .. "Renown never goes down and comes from farms another Kina confirmed: 10 a minute while you're active, "
    .. "times your pace for your level, plus your bonuses. See Renown for the details." },

  { "Profiles",
    "Your profile (the You tab) shows your portrait in your ring (its number is your Renown rank), your rank title, the gold plate "
    .. "and your farming record. Commendations and Farm stats show who you farm with most.\n\n"
    .. "Click a party portrait under the widget, or any name, for that player's profile: the same layout, with "
    .. "what their Kina last told yours.\n\n"
    .. H("One profile per realm") .. "Each realm is its own community, so each has its own Kina profile: Renown, rank "
    .. "and record. All your characters on a realm share it. On a new realm you start fresh; your other realm's profile "
    .. "is kept and comes back when you play there.\n"
    .. H("Installs shared") .. "When a new player installs Kina because of you, it counts on your profile and earns you a "
    .. G .. "mentor star|r (1, 5, 10, 20 and 50 installs). It counts once their Kina has done its first farm of "
    .. G .. "15 minutes|r or more. To share Kina, press " .. G .. "Share Kina|r on the You tab (or " .. G .. "/kina share|r): the download "
    .. "link goes to party chat and a box opens with the link ready to copy (" .. G .. "/kina link|r any time). Players in your party "
    .. "without Kina show a plain rim and a Kina " .. G .. "+|r coin under the widget: click one to share Kina with them. When a new "
    .. "player's Kina first meets Kina users, it asks them " .. G .. "who showed them Kina|r: they pick from the Kina users in their "
    .. "party and those they met in the last 7 days (whoever shared the link is highlighted). Your own characters never count, "
    .. "and each new player counts once.\n"
    .. H("Tracker only") .. "Just want the gold-per-hour tracker? Turn on " .. G .. "Tracker only|r in Settings. Kina still tracks "
    .. "every farm, but you don't join group farms, so you earn no Renown. Every Kina in your group "
    .. "is told.\n"
    .. H("Partners") .. "Pick one Kina user as your Partner (it takes both of you: one asks, the other accepts). Partners earn "
    .. G .. "+10% Renown|r on farms together (your partner in the farm when it ends). "
    .. "The bond grows with the " .. G .. "gold you farm together|r (scaled to your level, longer farms count a bit extra), up to " .. G .. "+20%|r. Your partner's portrait shows a bond crest: Uncommon, Rare, Epic, then Legendary, with 1 to 5 gems for the level (20 levels, +0.5% each). Your bond with each person is "
    .. "kept, so going back to an old partner picks up where you left off. Kina asks when a Kina user joins your party and you have "
    .. "no partner; end it from their profile or " .. G .. "/kina partner end|r.\n\n"
    .. GR .. "Other players' Renown is what their Kina reports. If someone's Renown ever goes DOWN, their record was "
    .. "wiped or swapped, and their profile says so.|r" },

  { "Your record",
    "The Record box on your profile. Hover a row for the details.\n"
    .. H("Your name") .. "Profiles and the leaderboard show full WoW Forever names, " .. G .. "first name and surname|r. Kina learns "
    .. "yours the first time your Kina hears itself on the Kina network, and other players' from their Kina messages; until then "
    .. "it shows the first name.\n"
    .. H("Hours farmed") .. "Every farm of " .. G .. "15 minutes|r or more that Kina logged, clock time minus pauses: all time, "
    .. "and this season in brackets. Hover it for group and solo hours.\n"
    .. H("Gold per hour") .. "One number: " .. G .. "your own share|r (what you looted and were paid) per hour, on your best farm "
    .. "of 15+ minutes this season. It's the banner's number too.\n"
    .. H("Kina high score") .. "Your best farm ever, marked " .. G .. "(solo)|r or " .. G .. "(group)|r. Click it to open that farm.\n"
    .. H("Bonus now") .. "The Renown bonus you have right now: your streak plus +1% per track level. Hover it for the full list, "
    .. "including the bonuses a farm adds (party, campfire, your Kina Partner, commendations).\n"
    .. H("Track levels") .. "Levels reached across every track this season, out of the total (\"12 / 28\"). Every one is +1% "
    .. "Renown; all of them earns the season's " .. G .. "Master of Coin|r title." },

  { "Professions",
    "Hover a profession on your profile to see what it has earned: all time, this season, how many farms and your best farm.\n\n"
    .. "Kina counts what " .. G .. "gathering|r brings in during your farms: mining, herbalism, skinning, fishing, lockpicking "
    .. "and pick pocketing, at today's prices. Crafting isn't counted yet.\n\n"
    .. "Each farm has its own split: the " .. G .. "Professions|r column on the Session tab, and a line per profession in "
    .. "the farm's log. Type a profession in the search box to find every farm it earned in.\n"
    .. H("Prices on profession windows") .. "Open any profession: beside each reagent, its cheapest price and where (|cffb9a6ffAH · SW/IF|r, "
    .. "|cffeaa8ffAH · BB/GZ|r or |cff8fd8ffVendor|r). Under the reagents: the cost to make one, where the finished item sells "
    .. "and what buying it ready costs. On each recipe line: |cff7cfc00+20c|r is the profit for each one you make, after the AH's cut, "
    .. "deposits and unsold listings; |cffff6a5aBuy 23c|r means buying it ready saves that much over crafting "
    .. "it from bought materials. A reagent you can craft is priced both ways and the cheaper one is used (crafting only "
    .. "with a blueprint you know; a cheaper craft you don't know yet says so). Click |cff6ab0ff[blueprint]|r for where to get "
    .. "one (trainer, vendor, the auction houses, or a drop or quest) and the fastest way there. "
    .. "Every scan updates it. Settings > |cffffc54aPrices on profession windows|r turns it off. Kina keeps these prices fresh all the time, window open or not: every 3 minutes it asks the Kina network for every item in the recipes your characters know that's older than 10 minutes (right after your bags, which come first), and every minute while a profession window is open. An item not listed right now shows the last price seen, tagged AH · last seen, with a ~ before its profit; one never seen on any auction house says Never listed.\n"
    .. "Sell prices are what's listed now. Their colour says how steady that is: |cff40ff40green|r held within 15% over the last day, "
    .. "|cffffd000yellow|r moved more than 15%, |cffff4040red|r moved more than 50% (white: no price from a day ago yet). "
    .. "Click any price for its graph, where the week's typical price is. Booty Bay prices count only while their scan is under "
    .. "30 minutes old (the same rule as tooltips); an older one is shown greyed with its age.\n"
    .. "Settings > |cffffc54aBooty Bay prices on this character|r off: this character prices everything at your own auction "
    .. "house only (each character has its own switch).\n"
    .. "Settings > |cffffc54aSell at Booty Bay|r is off by default: Kina only counts selling at your own auction house, since things "
    .. "sell slowly at the neutral one. Turn it on and Booty Bay counts as a place to sell when its price is better and its scan is fresh. "
    .. "It can still be the cheapest place to buy either way.\n"
    .. H("Price graph") .. "Left-click a reagent or the recipe's name on a profession window and its price graph opens beside it: "
    .. "|cffb48cffyour auction house|r and |cffff8fc8Booty Bay|r, by the |cffffc54aHour|r (48 hours), |cffffc54aDay|r (30 days) or "
    .. "|cffffc54aWeek|r (13 weeks), with what's listed now, the week's typical price, the low and high, and how many sell a day. "
    .. "The product's graph shows your cost to make as a dashed line. Hover the chart for any hour, day or week. "
    .. "Kina keeps an hour-by-hour history for 7 days and a daily one for 90 days for everything your professions make and use and "
    .. "everything in your bags, from your scans and the Kina network's. Click the same item again to close it.\n"
    .. H("Window skins") .. "The Pets track unlocks two skins for every Kina window, each with its own animated profile ring: |cffff6a3cScarlet Rose|r "
    .. "(Pets level 5: crimson and gold scrollwork; on the ring, neon light runs from the rose down the long swirls and ends in a flash) and |cffff6a3cScarlet Obsession|r (level 10: roses, "
    .. "a red koru band that pulses like a heartbeat, and Scarlet's necklace). Your profile > |cffffc54aCosmetics|r: |cffffc54aTry skin|r opens a demo window and "
    .. "|cffffc54aTry ring|r puts the ring on your portrait, earned or not. Once earned, |cffffc54aUse skin|r and |cffffc54aUse ring|r are separate, so any skin goes with any ring (the skin after a reload, which Kina offers right away). Other Kina players see the ring you chose on your portrait.\n"
    .. H("Sparkles on ore and herbs") .. "Every ore and herb you can gather within 30 yards twinkles with the game's own gathering sparkle "
    .. "(grey: above your skill). On the minimap, spawn spots near you turn into rings in the ore's color, so the game's yellow tracking dot shows "
    .. "inside them; a spot whose node Kina sees up right now lights up and pulses. Settings > Gathering.\n"
    .. H("Level-up messages") .. "When you reach a new Renown rank, a season track levels up, or you unlock a title, window skin or ring, "
    .. "Kina says so in your chat and tells you where to see it. Settings > Sound > Chat message for level-ups and unlocks.\n"
    .. H("Pets") .. "Kina > You > |cffffc54aPets|r: every companion pet Kina knows, where it comes from (vendor, craft, drop) and what it's worth to "
    .. "your Pets track. Click one for the steps, its cost and its model. Pets marked |cff9d9d9dUnconfirmed|r are in the game but nobody has "
    .. "published where they come from on Forever yet: learn one and it still counts. Pets you already have show |cff40ff40yes|r. Every pet in your Pet Journal counts, even ones not on Kina's list (promotions, collector's editions): they show at the bottom as from your Pet Journal.\n"
    .. H("The Pets track (Scarlet track)") .. "Every pet your account has learned gives Pets XP: 100 times its weight, by how it's earned: "
    .. "vendor pets x1, crafted pets and holiday gifts x2, drops you can trade x3 to x6 (rarer is more), Black Market pets x3, quest pets x8, "
    .. "reputation and Legacy pets x10, and the bind-on-pickup rare-spawn pets (Baby Crocolisk, Condor Hatchling, Tallstrider Hatchling, "
    .. "Minfernal, Spawn of Grubthor, Bitter Baitling) x20. Pets bought with real money are listed but count x0. A pet nobody has a source "
    .. "for yet counts x1. Level 5 takes about 15 cheap vendor pets; level 10 takes most vendor pets, the quest pets and a couple of drops. "
    .. "10 levels, each one +1% to all the Renown you earn this season, and a title each (choose it with the |cffffc54aTitle|r "
    .. "button on your profile). Level 5 and level 10 also unlock a window skin and a profile ring. Reaching a new level plays the "
    .. "|cffff3b3bScarlet fanfare|r (type /kina fanfare to see it). Pet XP never resets: it keeps adding up past level 10, and next season's "
    .. "levels are set higher, from how far Kina players got this season. A season's titles, skins and rings can only be earned during that "
    .. "season: what you reach is yours forever, and what you haven't reached when the season ends is gone for good. The same goes for "
    .. "every track with cosmetics. You > |cffffc54aPet track|r shows the ladder. Choose a pet you have with the |cffffc54aPet|r button on your "
    .. "profile: it sits under your title. Learning a new pet shows a short |cffffd24aAdded to collection|r moment.\n"
    .. H("Crafting total for a period") .. "At the bottom of Ledger > |cffffc54aCrafts|r: every batch you started in the period you pick "
    .. "(All time, 30 days, 7 days, or Today since midnight): what you |cffffd24aspent|r (materials and deposits), what it |cffffd24asold|r for after the "
    .. "AH cut, and what you |cffffd24akept or used|r yourself, counted at what it cost to make. |cffffd24aTotal|r = sold + kept - spent: "
    .. "green means those crafts are paying, red means they've cost you so far (unsold stock sitting on the AH counts as kept until it sells or expires).\n"
    .. H("Am I making money? (craft batches)") .. "Open Kina > Ledger > |cffffc54aCrafts|r: one line per item with how many you "
    .. "made, sold and still hold, the deposits, and your profit in total and each. A batch sits under its item for every crafting session. "
    .. "Sales come from your auction mail, including mail you take with Open All. Sales the auction house shows before the mail arrives "
    .. "appear beside the item in green (|cff7cfc00+3 sold, in the mail|r) and count once the mail is read. Every time you craft, Kina starts a batch: how many you made and what each cost, from what you "
    .. "actually paid for the reagents (oldest purchase first; reagents it never saw you buy count at today's price, marked est.). "
    .. "Sales come off the oldest batch first, and every listing's deposit goes to the batch it came from, so expired listings "
    .. "show up as lost money. Ledger > |cffffc54aCrafts|r lists every batch; the profession window and tooltips show your record: "
    .. "|cff40ff40keep making|r, |cffffd000thin|r (profit under the deposits of " .. "5 failed listings: Settings > Crafting: failed "
    .. "listings to cover) or |cffff4040stop|r. It counts finished sales only, once 3 have sold. Crafts used in other crafts carry "
    .. "their cost into the new batch. Units your characters no longer have (used, vendored, mailed away, traded) count as "
    .. "|cff9d9d9dused or gone|r, not unsold; an item with unsold units and nothing sold or crafted in two weeks is |cffff8040not selling|r.\n"
    .. H("How long to list") .. "The auction house sells the cheapest first, and a new undercut goes in front of yours. So Kina "
    .. "suggests |cffffc54a2 hours|r for fast sellers and prices that jump (a failed 2-hour listing costs the least), and |cffffc54a8|r or "
    .. "|cffffc54a24 hours|r for slow sellers at a steady price (a 2-hour listing would just keep failing). The deposit rates come from your "
    .. "own listings once you've posted a few.\n"
    .. H("BETA settings") .. "Settings marked |cffff9f1a(BETA)|r are new or still changing a lot. They work, but expect their numbers "
    .. "and looks to improve from patch to patch. The mark comes off once they've run without problems for a while.\n"
    .. H("Vendor prices you can trust") .. "Kina knows Forever's real vendor price for every item a profession makes, hotfixes "
    .. "included, so you don't have to sell one to find out. What a merchant actually paid you (or another Kina player) wins over it. "
    .. "For anything else it uses the game's own price when that isn't higher than the auction house (gear always counts). When the game "
    .. "claims a vendor pays more than the AH lists it for, Kina shows it as |cff9d9d9dunconfirmed|r and doesn't count it until it "
    .. "sees one sold: some items' data is simply wrong on Forever (Iron Grenades: the game says 5s, vendors pay 1s 25c). When a "
    .. "confirmed vendor price is above the AH's, Kina says so in yellow: buy them and vendor them.\n"
    .. H("What a craft makes") .. "For a recipe that makes a range (Iron Grenade: 2-4), the cost is per item and the window says "
    .. "\"each: makes 2-4\". Kina starts from the middle of the range and switches to your own average once it has seen five of your crafts.\n"
    .. H("Ore and herbs on the minimap") .. "Every spawn point of ore and herbs you can gather shows as a faint icon on your minimap. "
    .. "Turn on Find Minerals or Find Herbs: when the yellow dot appears under an icon, that node is up. Hover an icon for the node, the "
    .. "skill it takes (orange, yellow, green, grey) and what it gives at today's prices. Only nodes your skill can gather are shown, "
    .. "and none inside capital cities. When you gather a node that isn't on Kina's map, Kina learns its spot and shares it with the "
    .. "Kina players online. A spot someone else found shows on your map once a second player has gathered there too, so nobody "
    .. "can put fake spots on your map. The map fills in as people play. Settings > Gathering.\n"
    .. H("Kina Gathering Nodes") .. "Choose which herbs and ores show on your minimap: Settings > Gathering > |cffffc54aHerbs...|r or "
    .. "|cffffc54aOres...|r, the small buttons on the widget's side, or /kina gather. Herbs and ores each have their own list. "
    .. "|cffffc54aAuto: level|r (the default) shows what can still raise your skill (orange, yellow, green) up to your skill, and moves "
    .. "with you: a node joins when your skill reaches it and leaves when it turns grey. At max skill it hands over to your own picks. "
    .. "|cffffc54aAuto: price|r shows the ten most valuable you can gather, at any skill. |cffffc54aManual|r shows only what you tick "
    .. "(ticking one switches to it; shift-click shows just that one). Each line has its price (the AH or a vendor, whichever pays "
    .. "more) and its skill, coloured by skill-up chance. Sort by skill or price. Click a name for its price chart, the three recipes "
    .. "that make the most profit from it, the three that sell for the most, and the zones with the most spots.\n"
    .. H("Kina on or off on the window") .. "The |cffffc54aKina: On|r switch at the top of the profession window hides Kina's prices on "
    .. "that window and brings them back. It stays the way you leave it.\n"
    .. H("Scan ages and other addons") .. "Under each recipe, Kina says how old your auction house scan and the Booty Bay scan are. If another "
    .. "addon is also writing on the profession window, Kina names it there, so you know whose numbers are whose.\n"
    .. H("Field craft or station") .. "Kina reads the window's Requires line: a recipe that needs an anvil or a forge says so (|cffffa040Needs Anvil|r); "
    .. "one that only needs tools you carry is a |cff40ff40field craft|r.\n"
    .. H("What materials really cost") .. "A material's price is what buying a batch's worth (20 crafts) costs, walking up the listings from "
    .. "the cheapest, not just the one cheapest listing.\n"
    .. H("Craft time") .. "Each recipe shows how long one takes to craft. Until you've timed a recipe yourself (two crafts), it shows "
    .. "|cffffffff~|r and at least what your other crafts in that profession take. When Kina has you crafting a part too, the recipe's Time line "
    .. "shows both times, and a grey line shows the time and profit if you buy that part instead. Kina uses the game's craft times and switches to your own "
    .. "once it has timed two of your crafts.\n"
    .. H("Create All timer") .. "Craft a batch (|cffffc54aCreate All|r, or a count above 1) and a timer pops up: the time left in the batch, "
    .. "how many are made, when it'll be done and what the batch is worth when sold. Its fuse burns down toward the item you're making, "
    .. "in your profession's colours. It learns the real time between your crafts as you go. Drag it anywhere; it closes itself when "
    .. "the batch ends. Turn it off in Settings.\n"
    .. H("Kina Tour on profession windows") .. "Press |cffffc54aKina Tour|r at the top right of a profession window for a walk through "
    .. "its prices on the recipe you have selected: the list tags, each reagent's price and where it's from, the cost to make, the "
    .. "Sell line and its colours, the graph, the verdict, how long to list, your own record, and a playbook for crafting for gold.\n"
    .. H("Crafting ideas in tooltips") .. "Hover a material: when a recipe you know turns it into clearly more money than selling the "
    .. "materials (at least 3s a craft and 30% more, and the product sells at least 3 a day), Kina says |cffffc54aOr craft|r and by how much. "
    .. "Open each profession window once so Kina knows your recipes. Settings > |cffffc54aCrafting ideas in tooltips|r turns it off.\n" },

  { "Leaderboard",
    "You > " .. G .. "Leaderboard|r lists every Kina player any Kina has heard of, with the last numbers seen for them: "
    .. "Renown, gold per hour, gold farmed this season and how many pets they have. Click a column's name to rank everyone by it (Pets included).\n"
    .. H("Accounts and guilds") .. "The Leaderboard shows one row per account: the character heard from most recently, with "
    .. "|cff9d9d9d+2|r for its other characters (hover the row to see them) and the guild. A profile lists every character "
    .. "Kina knows on that account. Each Kina says which characters are its own; Kinas pass that on.\n"
    .. H("Your leaderboard name") .. "Settings > " .. G .. "Leaderboard name|r: click to choose. Each character as itself (the "
    .. "default), one character you pick, or hidden. A picked character hides your other characters, your guild and the "
    .. "\"same account\" list. Hidden takes you off the Leaderboard entirely until you change it back. "
    .. "Other players' Kinas update within about 10 minutes.\n"
    .. H("Feedback that won't send") .. "Each message you send shows where it is: waiting for the developer to come online, sent and "
    .. "waiting for their Kina to confirm, or delivered. Type |cffffc54a/kina feedback check|r to see why something is waiting. "
    .. "You and the developer don't need to be online at the same time: other Kinas on the network carry your message "
    .. "(and the answer) until it's delivered, then drop it. Don't put anything private in feedback.\n"
    .. H("Resolving feedback") .. "Open a thread and press |cffffc54aMark resolved|r when it's dealt with. It gets a green |cff3fd03f+|r, "
    .. "moves to the bottom and hides until you press |cffffc54aShow resolved|r under the list. |cffffc54aReopen|r brings it back, and any "
    .. "new message in it reopens it by itself. Resolving is yours only: the other side isn't told. Kina Sync carries it to your other PC.\n"
    .. H("Kina logo in chat") .. "A small Kina logo starts the messages of players Kina has seen running Kina in the last 30 days, "
    .. "in say, guild, party, raid, whispers and channels. Settings > |cffffc54aKina logo in chat|r turns it off.\n"
    .. H("How it fills in") .. "Every Kina says its own numbers on the Kina network every 10 minutes, and passes on a few "
    .. "it knows about others. So players you've never met still show up, and the newest numbers always win.\n"
    .. H("Who said it") .. "\"Numbers from\" says how old they are and where they came from: " .. G .. "their Kina|r (first-hand) "
    .. "or " .. G .. "via|r another player (passed on). Passed-on numbers can't be checked.\n"
    .. H("Using it") .. "Click a column title to rank by it. Type a name or title in the search box. Click a row for "
    .. "that player's profile.\n"
    .. H("Leaving it") .. "Turn data sharing off in Settings and your Kina tells the others to hide you." },

  { "Prices",
    "The Prices window is an auction house browser that works anywhere, from every Kina's latest scan. "
    .. "Open it with the Prices button, or type " .. G .. "/kp|r. " .. G .. "/kp copper ore|r (or /kp and a shift-clicked item) "
    .. "opens it searching for that. It always opens in front of Kina's window.\n\n"
    .. GR .. "Kaydee's Pockets also uses /kp. Kina takes it over when you log in; Kaydee's Pockets keeps /pockets.|r" },

  { "Shared drop data",
    "Every Kina records what each mob drops for its player (kills, coin, every item, skins) and shares it with every other "
    .. "Kina: with your party and guild, and realm-wide on the " .. G .. "Kina network|r. Kina adds everyone's kills together, "
    .. "and passes on what it heard, so you get data from players who were never online with you.\n"
    .. H("What it changes") .. "Once a mob has 100+ looted kills between all Kina players, the hot list uses those drop chances "
    .. "instead of Wowhead's; a mob with no Wowhead data is ranked from 30.\n"
    .. H("Which drops count") .. "Materials and other drops count toward a mob's gold per kill at an " .. G .. "8%+|r drop chance. "
    .. "Recipes count at " .. G .. "2%+|r, or at 1.5%+ when the recipe is worth 10 gold or more. Gear and crates never count. "
    .. "Mobs where a recipe matters say " .. G .. "recipe|r in \"Why it's hot\".\n"
    .. GR .. "Turn data sharing off in Settings and Kina neither records nor shares your drops.|r" },

  { "Two auction houses",
    "WoW Forever has two auction houses: your faction's (Stormwind, Ironforge) and the cross-faction one in " .. G .. "Booty Bay|r "
    .. "(Gadgetzan and Everlook count as the same one). Kina keeps their prices apart: a scan goes into the book of the house "
    .. "you scanned at, and Kinas share Booty Bay scans on the Kina network too.\n"
    .. H("Which price counts") .. "While a Booty Bay scan is under " .. G .. "30 minutes|r old, an item's auction price everywhere "
    .. "(tooltips, the widget, farms) is the better of the two houses, after each house's cut. After that, your faction's house "
    .. "only. Booty Bay takes 15% (until a sale shows otherwise), so Kina counts a sale there " .. G .. "10% lower|r.\n"
    .. H("Tooltips") .. G .. "Auction price (Booty Bay)|r or " .. G .. "(Stormwind)|r: what a sale keeps at the winning house, "
    .. "after its cut and the deposit you'd lose if it doesn't sell." },

  { "My bags",
    "Prices > " .. G .. "My bags|r lists everything in your bags with your faction's AH, Booty Bay's AH, the vendor and "
    .. "disenchanting side by side. The best one is " .. G .. "green|r. A gold line says when an item is worth carrying to the "
    .. "other house (\"buy up to 1s 09c in SW > BB\"). The button at the top switches between one house and both.\n"
    .. H("Selling") .. "At an auctioneer, press " .. G .. "Sell to Stormwind|r (or " .. G .. "Sell to Booty Bay|r at Booty Bay), "
    .. "then " .. G .. "Post next|r. Kina asks the auction house for the item's lowest price right now and posts at exactly "
    .. "that, then moves down the list. Click any row to start there. Type in the box to post fewer than you have. "
    .. "2h, 8h and 24h set how long it's listed.\n"
    .. H("Safe by design") .. "Kina never posts an item for less than the vendor or disenchanting would pay; it says "
    .. "\"won't post\" and moves on. Every post is your click.\n"
    .. GR .. "ForeverForge Auction also posts through the auction house window, so use one or the other: Settings > Auction "
    .. "house selling turns Kina's off.|r" },

  -- 2.5.22 (Taylor: "the transport tab is basically worthless"): taken out until it gets a QA pass
  { "The window",
    "Drag Kina's " .. G .. "right edge|r to make it wider and its " .. G .. "bottom edge|r to make it taller: everything stays "
    .. "the same size and you see more (long text stops being cut off). The corner grip still scales everything together. "
    .. "Kina remembers the size.\n"
    .. H("Search") .. "The " .. G .. "Search|r box at the top right works on every page. Lists keep only the rows that match; "
    .. "Cards keeps the matching mobs (name, zone or rarity); Help keeps the topics that mention it; Settings dims the "
    .. "options that don't match and scrolls to the first one that does. Each tab remembers its own search. "
    .. "Your character sheet has nothing to search, so the box hides there.\n"
    .. H("The farm widget") .. "Settings > Window > " .. G .. "Widget opacity|r makes the widget see-through (20% to 100%). "
    .. "It turns solid while your mouse is over it." },

  { "Staying up to date",
    "When a newer Kina is on CurseForge, one line in chat says so when you log in. Update it in the CurseForge app, then fully restart WoW.\n\n"
    .. "When someone in your group runs a newer Kina, yours stops earning XP and Renown until you update "
    .. "and /reload. It never happens in the middle of a farm.\n\n"
    .. "To update: update Kina in the CurseForge app (or download it from CurseForge and replace the Kina folder in "
    .. "Interface\\AddOns), then /reload." },

  { "Fair play",
    "Kina only believes what it can check:\n"
    .. "- A commendation only counts from someone who was in that farm with you.\n"
    .. "- Only the farm leader can re-price a farm.\n"
    .. "- A farm only earns Renown when another Kina confirmed it.\n"
    .. "- Shared auction prices that are far from your own scan are ignored.\n"
    .. "- An edited or damaged Kina file starts back at the first rank.\n\n"
    .. GR .. "No add-on can be completely cheat-proof. Renown on other players' profiles is what their Kina reports.|r" },

  { "Commands",
    G .. "/kina|r  open or close Kina\n"
    .. G .. "/kina tour|r  replay the welcome tour\n"
    .. G .. "/kina help|r  this page\n"
    .. G .. "/kina widget|r  show or hide the widget\n"
    .. G .. "/kina profile Name|r  someone's Kina profile\n"
    .. G .. "/kina pardon|r  the one-time pardon, if you put it off\n"
    .. G .. "/kina share|r  post Kina's download link in party chat\n"
    .. G .. "/kina partner|r  your Kina Partner (name to ask, end to stop)\n"
    .. G .. "/kina start|r, " .. G .. "/kina stop|r  start or stop a farm\n"
    .. G .. "/kina scan|r  scan the auction house\n"
    .. G .. "/kina route stop|r  end the route arrow\n"
    .. G .. "/kina keep|r + shift-click an item  auto-sell never sells it (again to undo)\n"
    .. G .. "/kina export|r, " .. G .. "/kina import|r  carry your progress to your other PC by copy and paste\n"
    .. G .. "/kina sync|r  what Kina sees of your other PC  ·  " .. G .. "/kina sync undo|r  undo the last merge\n"
    .. G .. "/kina feedback check|r  why a feedback message is still waiting\n"
    .. G .. "/kp|r  open Prices (" .. G .. "/kp name|r to search)" },
}
C.HelpTopics = TOPICS

if not C.RegisterPanel then return end
C.RegisterPanel("help", function(p)
  local K = C.SheetKit
  local nav = K.box(p); nav:SetPoint("TOPLEFT", 0, 0); nav:SetPoint("BOTTOMLEFT", 0, 0); nav:SetWidth(190)
  local page = K.box(p); page:SetPoint("TOPLEFT", nav, "TOPRIGHT", 10, 0); page:SetPoint("BOTTOMRIGHT", 0, 0)
  local head = K.text(nav, "GameFontNormal"); head:SetPoint("TOPLEFT", 14, -12)
  if C.Cos and C.Cos.Font then C.Cos.Font(head, 15, "") end
  head:SetTextColor(1, 0.78, 0.34); head:SetText("How Kina works")
  local sel = 1
  local btns = {}
  local title = K.heading(page, "")
  title:SetPoint("TOPLEFT", 16, -14)
  local sf = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 16, -48); sf:SetPoint("BOTTOMRIGHT", -30, 12)
  local child = CreateFrame("Frame", nil, sf); child:SetSize(400, 400); sf:SetScrollChild(child)
  local body = C.Text(child, "OVERLAY", "GameFontHighlight"); body:SetPoint("TOPLEFT", 0, 0)
  body:SetJustifyH("LEFT"); body:SetJustifyV("TOP"); if body.SetSpacing then body:SetSpacing(3) end
  if body.SetWordWrap then body:SetWordWrap(true) end
  local function show(i)
    sel = i
    for j, b in ipairs(btns) do if j == i then b:LockHighlight() else b:UnlockHighlight() end end
    title:SetText(TOPICS[i][1])
    local w = math.max(300, (page:GetWidth() or 560) - 60)
    child:SetWidth(w); body:SetWidth(w)
    if not TOPICS[i].feedback and C.Feedback then C.Feedback.Hide() end
    if TOPICS[i].feedback and C.Feedback then
      if C.SeasonGuide then C.SeasonGuide.Hide() end
      body:SetText(""); body:Hide()
      local ok, h = pcall(C.Feedback.Show, child, w)
      child:SetHeight((ok and h or 300) + 20)
    elseif TOPICS[i].guide and C.SeasonGuide then
      body:SetText(""); body:Hide()
      local ok, h = pcall(C.SeasonGuide.Show, child, w)
      child:SetHeight((ok and h or 300) + 20)
    else
      if C.SeasonGuide then C.SeasonGuide.Hide() end
      body:Show(); body:SetText(TOPICS[i][2])
      child:SetHeight((body:GetStringHeight() or 300) + 20)
    end
    if sf.SetVerticalScroll then sf:SetVerticalScroll(0) end
  end
  -- 2.1.10 (Taylor: "the tabs go off the window"): the topics scroll inside their column,
  -- above What's new and Replay the tour, with the mouse wheel
  local list = CreateFrame("ScrollFrame", nil, nav)
  list:SetPoint("TOPLEFT", 0, -36); list:SetPoint("BOTTOMRIGHT", 0, 80)
  local inner = CreateFrame("Frame", nil, list); inner:SetSize(190, #TOPICS * 26 + 8); list:SetScrollChild(inner)
  local more = K.text(nav, "GameFontDisableSmall"); more:SetPoint("BOTTOM", list, "BOTTOM", 0, -12)
  local function moreHint()
    local maxS = math.max(0, inner:GetHeight() - (list:GetHeight() or 0))
    local at = list:GetVerticalScroll() or 0
    more:SetText(maxS > 1 and (at < maxS - 1 and "scroll for more  v" or "^  top") or "")
  end
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, d)
    local maxS = math.max(0, inner:GetHeight() - (self:GetHeight() or 0))
    self:SetVerticalScroll(math.max(0, math.min(maxS, (self:GetVerticalScroll() or 0) - d * 52)))
    moreHint()
  end)
  list:SetScript("OnSizeChanged", function() moreHint() end)
  for i, t in ipairs(TOPICS) do
    local b = CreateFrame("Button", nil, inner, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(b) end
    b:SetSize(162, 22); b:SetPoint("TOPLEFT", 14, -4 - (i - 1) * 26); b:SetText(t[1])
    b:EnableMouseWheel(true); b:SetScript("OnMouseWheel", function(_, d) list:GetScript("OnMouseWheel")(list, d) end)
    b:SetScript("OnClick", function() show(i) end)
    btns[i] = b
    if t.guide then
      -- 1.0.8 (Taylor: the same glow the Exalted ring has): a warm gold halo that breathes
      local P = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
      local h1 = inner:CreateTexture(nil, "BACKGROUND"); h1:SetTexture(P .. "fx_halo"); h1:SetBlendMode("ADD")
      h1:SetVertexColor(1, 0.76, 0.30, 0.75); h1:SetPoint("CENTER", b, "CENTER"); h1:SetSize(162 * 1.35, 22 * 2.6)
      local h2 = inner:CreateTexture(nil, "BACKGROUND"); h2:SetTexture(P .. "fx_halo2"); h2:SetBlendMode("ADD")
      h2:SetVertexColor(1, 0.95, 0.78, 0.5); h2:SetPoint("CENTER", b, "CENTER"); h2:SetSize(162 * 1.15, 22 * 1.7)
      local tk = 0
      b:HookScript("OnUpdate", function(_, el)
        tk = tk + el
        local a = 0.75 + 0.25 * math.sin(tk * 2 * math.pi / 2.4)
        h1:SetAlpha(a); h2:SetAlpha(a)
      end)
    end
    if t.feedback then p.fbBtn = b end
  end
  local tour = CreateFrame("Button", nil, nav, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(tour) end
  tour:SetSize(162, 26); tour:SetPoint("BOTTOMLEFT", 14, 14); tour:SetText("Replay the tour")
  tour:SetScript("OnClick", function() if C.Tour then C.Tour.Start() end end)
  -- 1.0.5: what's new in the latest big update, any time
  local wn = CreateFrame("Button", nil, nav, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(wn) end
  wn:SetSize(162, 26); wn:SetPoint("BOTTOMLEFT", tour, "TOPLEFT", 0, 6); wn:SetText("What's new")
  wn:SetScript("OnClick", function() if C.WhatsNew then C.WhatsNew.Show() end end)
  p.refresh = function()
    -- 1.0.6: the Feedback button says when the developer is online, or that an answer waits
    if p.fbBtn and C.Net and C.Feedback then
      local unread = C.Feedback.Unread()
      p.fbBtn:SetText(unread > 0 and ("|cffff4040*|r Feedback (" .. unread .. ")")
        or (C.Net.DevOnline() and not C.Net.IAmDeveloper() and "Feedback |cff3fd03f(dev online)|r" or "Feedback"))
    end
    if C.helpWant then
      for i, t in ipairs(TOPICS) do if t[1] == C.helpWant then sel = i end end
      C.helpWant = nil
    end
    -- 2.2.3 (Taylor: the search bar works on every page): only the topics that mention
    -- what you typed stay in the list, and the first one opens
    local q = C.SearchText and C.SearchText()
    local n, selOk, firstHit = 0, false, nil
    for i, t in ipairs(TOPICS) do
      local b = btns[i]
      local hit = not q or C.LooseMatch(q, tostring(t[1] or "") .. " " .. tostring(t[2] or ""))
      if hit then
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 14, -4 - n * 26); b:Show(); n = n + 1
        firstHit = firstHit or i
        if i == sel then selOk = true end
      else b:Hide() end
    end
    inner:SetHeight(n * 26 + 8)
    if list.SetVerticalScroll then list:SetVerticalScroll(0) end
    moreHint()
    if q ~= p.lastQ then p.lastQ = q; if not selOk and firstHit then sel = firstHit end end
    if q and not firstHit then
      title:SetText("No help topic mentions \"" .. q .. "\"")
      if C.Feedback then C.Feedback.Hide() end
      if C.SeasonGuide then C.SeasonGuide.Hide() end
      body:Show(); body:SetText("Try fewer or different words, or clear the search box to see every topic.")
      for _, b in ipairs(btns) do b:UnlockHighlight() end
      return
    end
    show(sel)
  end
  p.show = show
end)
-- open Help at a topic by its title
function C.ShowHelpTopic(name) C.helpWant = name; if C.Refresh then C.Refresh() end end
