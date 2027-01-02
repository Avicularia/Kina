local ADDON, C = ...



local G, GR, R = "|cffffc54a", "|cff9d9d9d", "|cffff6a50"
local function H(s) return "\n" .. G .. s .. "|r\n" end

local TOPICS = {
  { "What Kina is",

    "Kina is a gold companion for WoW Forever: it shows where the gold is, counts what you make, and helps you craft and sell it.\n\n"
    .. G .. "Hot Farms.|r The mobs worth far more per kill than anything else at their level, marked on their nameplates, with a waypoint to each.\n"
    .. G .. "Farms.|r Farms for your level, ranked by gold per hour at today's prices.\n"
    .. G .. "The widget.|r Press Start: gold, loot, kills and XP per hour. Its edge buttons open cooldowns, gathering picks, pockets and your route.\n"
    .. G .. "Prices.|r |cffffffff/kp|r lists every auction price from your scans and other Kina players' scans. Kina shows no prices until there's a scan.\n"
    .. G .. "Ledger.|r What you sold, what's in the mail, and what each craft really earned.\n"
    .. G .. "Professions and the shopping list.|r What's worth crafting, the whole chain to make it, what to buy and the most to pay, and Auto to work down the list.\n"
    .. G .. "Gathering.|r The ores and herbs you pick, on your minimap.\n"
    .. G .. "Dungeon runs and cooldowns.|r A run timer with your entries this hour, and every cooldown on every character.\n"
    .. G .. "Pickpocketing.|r What each mob carries, and a goal to work toward.\n"
    .. G .. "Farming together.|r Kina players in one farm share one log, and everyone gets credit for the group's loot.\n"
    .. G .. "You.|r Renown, rank, hot mob cards, your profile, the leaderboard and Season 1 cosmetics.\n\n"
    .. "Each one has its own topic in this list. |cffffc54aWhat's new|r shows the latest big update and |cffffc54aReplay the tour|r walks you through Kina again.\n\n"
    .. GR .. "Kina is free. It never asks for money and never sells anything.|r" },

  { "Hot mobs",
    H("The list") .. "Hot mobs are chosen by the Kina team and change as often as the market does. Hot Farms shows "
    .. "where each spawns; click one for a waypoint to the thickest spot.\n"
    .. H("HOT and kill") .. "|cffff7a1aHOT|r: the best mob in its zone by a wide margin, or one whose drop is on a price streak. "
    .. "|cffffc54akill|r: one of the top 3 in its zone, well above its level. Only these outliers are listed: a level range with "
    .. "nothing that stands out shows nothing (the Farms tab has the best for your level).\n"
    .. H("How Kina sees your kills") .. "Three ways, so none slip by: your target dying, any nameplate dying (pets and AoE "
    .. "included), and the game's |cffffffffdies, you gain N experience|r line (every kill that gives you XP: in a group, off screen, "
    .. "never targeted). One kill seen two ways is still one. A kill your group partner tagged that gave you XP counts as yours.\n"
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
    .. H("Lighting one up") .. "A hot mob's logo stays grey until you've killed it |cffffc54a30 times|r. Then it lights up, "
    .. "with your own gold per kill on its nameplate.\n"
    .. H("The archive") .. "Mobs that come off the list wait in Hot Farms > Archive with your kills, gold per kill, "
    .. "total gold and card. Cards only level up while the mob is hot. Hot Farms > Gathering lists every node you can gather and what one gather is worth. Both buttons stay where they are: click the same one again (it says Hot list) to go back.\n"
    .. H("Why it's hot") .. "The list shows the drop that pays most and its |cffffc54adrop chance|r (\"Tiger Meat: 57% drop chance\"). "
    .. "Click a mob for the full story, including |cffffc54aWhat changed|r: when it became hot, the top drop's price today "
    .. "against its average over the last two weeks (a |cffffc54aprice spike|r, or a steady price), and the recipes it's used in. A drop the built-in list leaves out counts once Kina players have looted it 3 or more times in 20+ kills, at a cautious rate. Vendor values are what a merchant really pays, not the game's item data.\n"
    .. H("The nameplate badge") .. "Hot mobs carry the Kina logo beside their name. It works with Blizzard's nameplates and with "
    .. "other nameplate addons, and finds its place again when you hover or target the mob. Turn it off in Settings." },

  { "Farms",
    "The |cffffc54aFarms|r tab answers one question: where do I make the most gold an hour right now?\n"
      .. H("Best for your level") .. "Every priced mob from 6 levels under you up to your goal's top level, ranked by gold an hour. That hour adds up the "
      .. "mobs' coin and drops, the greens they drop, and the ore and herbs that spawn around their camp (Kina carries the real node "
      .. "spawn points), less the time gathering takes. It fills itself from Hot Farms; the Gathering, Skinning, Elites and Dungeons "
      .. "toggles at the top work here too.\n"
      .. H("Best right now |cffff9f1a(BETA)|r") .. "The top of the tab suggests the best |cffffd84aconsistent|r farm, a second one for when that camp is taken, and the best "
      .. "|cffffb030jackpot|r farm (one rare drop is most of its value; its gold an hour is the average over 500 kills). It looks from a few "
      .. "levels under you to a couple above, on your continent, and never suggests dungeons, elites (unless the Elites toggle is on) or a "
      .. "mob with no known camp. Change the range, the continent rule and the sell window in Settings > Farming. Type |cffffc54a/kina goal|r "
      .. "for the same list in chat, with a waypoint.\n"
      .. H("Your goal") .. "Open any mob here or in Hot Farms and press |cffffc54aMake it my goal|r. It then sits at the top of this tab and on the widget. Each character has its own; Kina never picks one for you.\n"
      .. H("Realized |cffff9f1a(BETA)|r") .. "On Farms and Hot Farms: the gold an hour you really made, over your own timed farms, beside what Kina expects now. Hot Farms counts the mob alone (its drops, skins and coin); Farms counts the whole farm, ore, herbs and chests included "
      .. "(|cff7CFC00green|r: you beat it by 10% or more, |cffff6a50red|r: you fell short by 10% or more). It shows after 30 timed minutes alone with 10 kills or more a farm. "
      .. "Hover it for every kill you've made there and your best and slowest farm; click the mob for the list of farms.\n"
      .. H("Kina learns from your farms |cffff9f1a(BETA)|r") .. "Every farm you finish alone corrects Kina's estimate for that mob: how fast you kill it and what a kill gave you. "
      .. "Your pace also moves the estimate of every other mob, a little at first and more with every farm. A lucky drop counts only at its normal chance, so one jackpot doesn't fool it. "
      .. "A mob's page says what was learned.\n"
      .. H("Sell window") .. "An item counts at its auction price only as many as the auction house buys within the sell window "
      .. "(a day unless you change it) after a 2 hour farm; the rest counts at the vendor price. Greens count at disenchanting "
      .. "only on a character with Enchanting.\n"
      .. H("Pace") .. "How fast you kill decides the hour. Kina times your own kills of each mob, the time you spend looking for the next one included (a break of over 5 minutes, or a kill with a group, doesn't count): "
      .. "|cff7CFC00measured|r once you've made 20 kills over 10 minutes, or 10 over 15 minutes; before that it uses |cff8fd3ffKina players|r' pace on that mob, "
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
      .. H("Routes") .. "Right-click a farm, or press |cffffc54aStart route|r on its page: an arrow shows on your screen, pointing the way, "
      .. "with the yards to go and the step you're on: drag it anywhere, it stays where you put it. The widget gets a |cffffc54aRoute|r button with the yards on it: "
      .. "click it for the guide, with its own arrow, the time to go and each leg of the trip. A line of dots on the minimap leads there too. "
      .. "It takes you to the camp, or to the entrance for a dungeon. It ends when you arrive, when you walk into the dungeon, with the guide's |cffffc54aEnd route|r button, "
      .. "a right-click on the arrow, /kina route stop, or when you start another. Settings > Widget buttons can switch the loose arrow off.\n"
      .. H("Walking paths (BETA)") .. "The arrow leads along a path you can actually walk, not straight at the target: round "
      .. "hills and cliffs, through gates and down the right ramp, and the minimap dots follow that path. The yards under the "
      .. "arrow are the yards left to walk. Wander more than about 25 yards off it and Kina finds a new one from where you are. "
      .. "The walking maps load the first time a route needs them (a moment's pause, once per session). Near the target, "
      .. "inside dungeons, or where there are no maps, the arrow points straight as before. Settings > Farming > "
      .. G .. "Routes follow walking paths|r turns it off. The pathfinding is credited in Kina_Nav's CREDITS.md.\n"
      .. H("Other Kina here") .. "The Crowd column counts Kina players killing that mob right now (each Kina says so while it farms; "
      .. "after 25 quiet minutes they drop off). More players there means fewer spawns each, so the hour shrinks." },
  { "Two PCs",
    "WoW keeps each PC's saved data separately, and addons can't read files, so on its own each PC only knows what you "
      .. "did on it. Kina carries your progress across two ways:\n"
      .. H("Automatic: the Kina Sync program") .. "Install Kina Sync (on Kina's GitHub page) on both PCs and pick a cloud folder both "
      .. "already sync (Google Drive, OneDrive or Dropbox). It starts with Windows and, while WoW is closed, carries each PC's copy "
      .. "to the other. At your next login Kina merges it and says so in chat.\n"
      .. H("By hand: export and import") .. "On the PC you just played: |cffffc54a/kina export|r and copy the code. On the other PC: "
      .. "|cffffc54a/kina import|r and paste it. Carries your Renown and season, streak, farms, commendations given and kept items "
      .. "(not cards).\n"
      .. H("Everything, added up") .. "Kina Sync carries everything Kina keeps: kills and drops, cards, Renown and the season, "
      .. "the Scarlet track and milestones, farms, crafts and sales, scans and price history, picks, recipes, settings. Every number "
      .. "is the two PCs added together: each PC sends only what it counted itself, so nothing is counted twice and nothing is "
      .. "lost. Bests and levels take the higher; settings take the newest change (window spots stay per PC: different screens). "
      .. "Big data (scans, other players' prices, farms) only travels as what the other PC doesn't have yet.\n"
      .. H("Safe by design") .. "A merge never deletes anything, and a copy taken twice changes nothing. A copy that's damaged or "
      .. "older than one already taken is skipped. |cffffc54a/kina sync undo|r puts back everything the last merge changed, for an hour after it, and Kina "
      .. "Sync keeps your last 10 full Kina saves on each PC (AppData\\Roaming\\KinaSync\\backups) before it brings anything in. "
      .. "|cffffc54a/kina sync|r shows what Kina sees.\n"
      .. H("Don't share one folder") .. "Don't point both PCs' WoW folders at the same cloud folder: whichever PC saves last overwrites "
      .. "the other's progress. Each PC keeps its own; Kina Sync carries the copies." },
  { "Auto-sell",
    "Off by default: Settings > |cffffc54aAuto-sell vendor items|r.\n\nAt a merchant, Kina sells only two kinds of item: "
      .. "|cff9d9d9dgrey junk|r your junk seller left behind, and unbound weapons and armor the vendor pays clearly more for (15%) than "
      .. "anywhere else: your auction house, Booty Bay's, or disenchanting (it needs AH prices under a day old).\n"
      .. H("It never sells") .. "Trade goods, cloth, leather, herbs, ore and other materials, anything a quest of yours uses, quest items, "
      .. "soulbound gear, anything with an enchant on it (grey and white gear too), food, potions, ammo, bags, recipes, items you track, and anything you keep: /kina keep and shift-click the "
      .. "item (again to undo). Items it would sell say so in their tooltip. To check it on your own bags, carry an enchanted item and type /kina selftest: it says how many enchanted items it sees and that none would sell. The same self-test measures the widget on your screen.\n"
      .. H("After your junk seller") .. "Kina waits until your junk addon (or you) has sold the greys, then sells, 12 at most, so its items "
      .. "are the newest on the merchant's Buyback tab and every one can be bought back. Chat lists what it sold. When more are left, "
      .. "|cffffc54aSell all|r and |cffffc54aSell another 12|r buttons pop up on the merchant window.\n"
      .. H("If the game says no") .. "If WoW Forever doesn't let addons sell by themselves, a |cffffc54aSell N (Kina)|r button appears on the "
      .. "merchant window instead: one click sells them." },
  { "AH prices",
    "Kina prices every item from auction house scans: yours, your group's and guild's, and every Kina on the realm.\n\n"
    .. "- The |cffffc54afreshest scan wins|r. A new price over 3x away from the last one, from a single Kina, waits as "
    .. G .. "unconfirmed|r (the tooltip says so) until a second Kina's scan agrees: real swings arrive one scan later, "
    .. "and one tampered copy of Kina can't set a price.\n"
    .. "- |cffffc54aYour bags stay fresh|r: every few minutes Kina asks the network for newer prices of everything in your bags, "
    .. "and hovering any item whose price is over 10 minutes old asks for that one item first, ahead of everything else. Any "
    .. "Kina with a newer scan answers within seconds, and the newest price wins. (The game allows one full scan every 15 "
    .. "minutes, so the newest scan on the realm is as live as prices get: with a few Kinas online, minutes old.)\n"
    .. "- Shared scans carry the cheapest three price levels of everything that sells, so deal checks and posting advice "
    .. "see the real price ladder, not just the cheapest listing.\n"
    .. "- Scan by opening the AH and clicking the bar at the bottom of Kina. The game allows one scan every 15 minutes.\n"
    .. "- Hover the bar to see which scans Kina has and what's syncing. |cffffc54a/kina net|r shows the network: prices "
    .. "received, how many of your fresh prices came from other Kinas, requests you answered, and the last hour.\n"
    .. "- |cffffc54aOther scanning addons|r: Kina reads every full scan, whoever asks for it, and chat says which addon is "
    .. "scanning. With another auction scanner installed, Kina takes a back seat: "
    .. "one scan per click, no repeats. Settings: \"Kina scans the auction house\" off and Kina never asks for a scan itself. A full scan is every listing on the auction house: after each one chat says how many listings and items Kina read. If the download goes quiet well short of the usual size, Kina waits 15 more seconds before reading it, and gear waits for its name so an \"of the Bear\" price never lands on the plain item.\n"
    .. "- |cffffc54aSales speed|r counts listings bought between scans; listings that were about to expire don't count.\n"
    .. "- |cffffc54a\"One seller has 90%\"|r: one player holds most of that market and sets its price.\n"
    .. "- Turn off sharing in Settings: \"Share AH prices with every Kina\".\n"
    .. "- The tooltip shows the exact cheapest listing; what you keep after the AH's cut is underneath.\n"
    .. "- |cffffc54aLockboxes and junkboxes|r: open a few and the tooltip shows what one holds on average and a fair tip "
    .. "(10%) for the rogue who opens it." },

  { "Farming together",
    H("Starting") .. "Press Start on the widget. Kina users in your group get an invite: Join or No thanks. Nobody is put in a farm "
    .. "without clicking Join. A roster shows who's in, who said no and who hasn't answered. Everyone who joins shares one "
    .. "farm log. Your widget shows what you made; the group's total and what each of you looted are on the farm's page in the Ledger. Anyone in the farm can end it for everyone.\n"
    .. "- Said no? Your widget doesn't track the group's farm, and you can't start your own until it ends.\n"
    .. H("What counts") .. "- A farm counts for Renown after |cffffc54a10 minutes|r. Paused time doesn't count.\n"
    .. "- Only the minutes you're |cffffc54atogether|r count: someone from the farm in your zone and within |cffffc54a1000 yards|r of you. "
    .. "Time apart earns nothing, though the loot still counts for the farm.\n"
    .. "- If anyone in the farm is |cffff6a50under level 10|r at any point, the farm gives no progression. The gold tracking still works.\n"
    .. "- A solo farm runs until you press Stop (time logged off doesn't count). A group farm stops itself "
    .. G .. "an hour after its last kill|r, and counts as ending at that kill.\n"
    .. H("Dungeon farms |cffff9f1a(BETA)|r") .. "If your leader has not started a farm and Kina has not detected them using it, you may be asked to start one after a short wait. A farm in a dungeon or raid is over when anyone in it leaves the "
    .. "instance alive: walking out, a hearthstone or a port. Bosses don't end it, so kill them in any order. The farm counts as "
    .. "ending at its last kill or loot. Leaving as a ghost after a release doesn't count. To run out and come back (repairs, selling), "
    .. "pause the farm or type |cffffc54a/kina continue|r first. In a shared farm anyone leaving ends it for everyone. Turn it off in Settings > Farming.\n"
    .. H("Away more than 10 minutes") .. "If nobody from the farm has been in your group for 10 minutes, your part of it ends and is "
    .. "scored for your time in it. If the farm is still running when you're back in the group, Kina asks you to rejoin within a "
    .. "minute; your earlier loot stays in the shared log and your new loot is added to it.\n"
    .. H("Leaving and coming back") .. "Leave the group, reload, or disconnect mid-farm and you stay in the farm. Back in the group, "
    .. "your widget shows |cffffc54aSYNCING|r while it catches up, and nothing is lost. What you looted while "
    .. "out counts once. If you were away |cffffc54a2+ minutes|r, loot from that time isn't shared either way. If whoever started "
    .. "the farm leaves, the next player takes over and nothing is lost. If they log off or leave and you press "
    .. G .. "Stop farm|r, you leave the farm on your own, with the log as your Kina has it.\n"
    .. H("Fixing the log") .. "Right-click a partner's item on the Session page to leave it out, or to dispute its price "
    .. "(it then counts at its vendor price for everyone; disputes are logged). You can't leave out your own loot: a partner can." },

  { "Group credit",
    "Everyone in the farm gets credit for |cffffc54aeverything the group looted|r: Renown, "
    .. "gold farmed, card kills and the leaderboards all count the whole group's loot." },

  { "Commendations",
    "At the end of a qualifying farm a window asks how your partners did. It stays until you press Done; then that farm's "
    .. "commendations are closed.\n\n"
    .. "- Up to |cffffc54a2 thumbs up|r per farm. Each one gives that player |cffffc54a+10% Renown|r for that farm.\n"
    .. "- |cffff6a50Thumbs down|r for as many as deserve one. They show on the player's profile.\n"
    .. "- Never both to the same person, never to yourself or your own characters.\n"
    .. "- Only players who were in that farm with you can commend you for it." },

  { "Renown",
    "Renown come from farming with other Kinas. A farm counts only when another Kina confirmed it: "
    .. "solo farms track your gold but earn nothing.\n"
    .. H("Earning") .. "- |cffffc54a10 points a minute|r while you're active (a kill, loot or gather in the last 3 minutes) "
    .. "and together (someone from the farm in your zone and within 1000 yards).\n"
    .. "- Times your |cffffc54apace|r: the group's gold per person per hour against the usual for your level, 0.5x to 3x.\n"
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

  { "Feedback", "", feedback = true },


  { "Controller",
    "Turn on gamepad mode in the game's options and Kina's windows work with the controller too.\n\n"
    .. H("In a Kina window") .. "D-pad: move between buttons (lists and long pages scroll along).   A: press.   B: back / close.\n"
    .. "X: show what pointing the mouse at it would show.   Y: the right-click action.   LB / RB: previous / next tab.\n"
    .. "On a slider, D-pad left / right changes it.\n\n"
    .. H("Outside Kina") .. "Kina only takes the controller while one of its windows is open and you're out of combat. "
    .. "A fight starting hands every button straight back to the game.\n\n"
    .. H("Key bindings") .. "Options > Key Bindings > Kina: open / close Kina, Start / stop farm, Scan the auction house, "
    .. "Open Hot Farms, a waypoint to the nearest hot mob, and the crafting list's Auto / next batch. Put them on controller buttons.\n\n"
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
    .. G .. "10 minutes|r or more. To share Kina, press |cffffc54aShare Kina|r on the You tab (or |cffffc54a/kina share|r): the download "
    .. "link goes to party chat and a box opens with the link ready to copy (|cffffc54a/kina link|r any time). Players in your party "
    .. "without Kina show a plain rim and a Kina |cffffc54a+|r coin under the widget: click one to share Kina with them. When a new "
    .. "player's Kina first meets Kina users, it asks them |cffffc54awho showed them Kina|r: they pick from the Kina users in their "
    .. "party and those they met in the last 7 days (whoever shared the link is highlighted). Your own characters never count, "
    .. "and each new player counts once.\n"
    .. H("Tracker only") .. "Just want the gold-per-hour tracker? Turn on |cffffc54aTracker only|r in Settings. Kina still tracks "
    .. "every farm, but you don't join group farms, so you earn no Renown. Every Kina in your group "
    .. "is told.\n"
    .. H("Partners") .. "Pick one Kina user as your Partner (it takes both of you: one asks, the other accepts). Partners earn "
    .. G .. "+10% Renown|r on farms together (your partner in the farm when it ends). "
    .. "The bond grows with the |cffffc54agold you farm together|r (scaled to your level, longer farms count a bit extra), up to |cffffc54a+20%|r. Your partner's portrait shows a bond crest: Uncommon, Rare, Epic, then Legendary, with 1 to 5 gems for the level (20 levels, +0.5% each). Your bond with each person is "
    .. "kept, so going back to an old partner picks up where you left off. Kina asks when a Kina user joins your party and you have "
    .. "no partner; end it from their profile or |cffffc54a/kina partner end|r.\n\n"
    .. GR .. "Other players' Renown is what their Kina reports. If someone's Renown ever goes DOWN, their record was "
    .. "wiped or swapped, and their profile says so.|r\n"
    .. H("Seasonal Objectives |cffff9f1a(BETA)|r") .. "A Seasonal Objective is something to reach while a season runs. Reach it and its rewards are yours to keep; "
    .. "once the season ends it can't be earned any more. Season 1 has one: |cffff6a3cFather Christmas 2026|r. Reach |cffffc54aRenown rank 2|r and you get two window skins, "
    .. "|cff6fdc7aEvergreen|r and |cff8ec9ffFirst Frost|r, and the title |cffffc54aFather Christmas 2026|r. Both skins snow inside every Kina window, and now and then a critter in a "
    .. "santa hat runs along the top of a window. When you reach it Kina asks which of the two you want; with no answer First Frost goes on (after a /reload), unless you already wear a skin you picked. Change skins and pick the title under Cosmetics.\n\n"
    .. H("Cosmetics |cffff9f1a(BETA)|r") .. "The |cffffc54aCosmetics|r button under your plates (or a click on your portrait) opens your look in place of Kina's window; the red arrow brings you back. You're on the left, "
    .. "the slots in the middle (ring, window skin, title, pet, banner, gold hoard, mentor star, bond badge), and every piece for that slot on the right, yours or not. Click one to try it on; "
    .. "|cffffc54aWear this look|r puts on what you've earned, |cffffc54aPut it back|r takes the try-ons off. Renown rings always show your own rank to others; "
    .. "a new window skin goes on every Kina window after a reload. The banner, hoard, mentor star and bond badge come in levels: try any of them on, "
    .. "and show any level you have earned. Picking your best one keeps it growing as you earn more." },

  { "Your record",
    "The Record box on your profile. Hover a row for the details.\n"
    .. H("Your name") .. "Profiles and the leaderboard show full WoW Forever names, |cffffc54afirst name and surname|r. Kina learns "
    .. "yours the first time your Kina hears itself on the Kina network, and other players' from their Kina messages; until then "
    .. "it shows the first name.\n"
    .. H("Hours farmed") .. "Every farm of |cffffc54a10 minutes|r or more that Kina logged, clock time minus pauses: all time, "
    .. "and this season in brackets. Hover it for group and solo hours.\n"
    .. H("Gold per hour") .. "One number: |cffffc54ayour own share|r (what you looted and were paid) per hour, on your best farm "
    .. "of 15+ minutes this season. It's the banner's number too.\n"
    .. H("The coin hoard") .. "The pile of gold at the foot of your profile. It has 10 sizes and grows with the gold you've farmed this season; the bar on your profile shows what the next one takes.\n"
    .. H("Kina high score") .. "Your best farm ever, marked |cffffc54a(solo)|r or |cffffc54a(group)|r. Click it to open that farm.\n"
    .. H("Bonus now") .. "The Renown bonus you have right now: your streak plus +1% per track level. Hover it for the full list, "
    .. "including the bonuses a farm adds (party, campfire, your Kina Partner, commendations).\n"
    .. H("Track levels") .. "Levels reached across every track this season, out of the total (\"12 / 28\"). Every one is +1% "
    .. "Renown; all of them earns the season's |cffffc54aMaster of Coin|r title." },

  { "Professions",
    "Hover a profession on your profile to see what it has earned: all time, this season, how many farms and your best farm.\n\nKina counts what |cffffc54agathering|r brings in during your farms: mining, herbalism, skinning, fishing, lockpicking and pick pocketing, at today's prices. Crafting isn't counted yet.\n\nEach farm has its own breakdown: the |cffffc54aProfessions|r column on the Session tab, and a line per profession in the farm's log. Type a profession in the search box to find every farm it earned in.\n"
    .. H("Prices on profession windows") .. "Open any profession: beside each reagent, its cheapest price and where (|cffb9a6ffAH · SW/IF|r, |cffeaa8ffAH · BB/GZ|r or |cff8fd8ffVendor|r). Under the reagents: the cost to make one, where the finished item sells and what buying it ready costs. On each recipe line: |cff7cfc00+20c|r is the profit for one craft (a craft that makes 200 shells shows all 200), after the AH's cut, deposits and unsold listings; |cffff6a5aBuy 23c|r means buying it ready saves that much over crafting it from bought materials. A reagent you can craft is priced both ways and the cheaper one is used (crafting only with a blueprint you know; a cheaper craft you don't know yet says so). Click |cff6ab0ff[blueprint]|r for where to get one (trainer, vendor, the auction houses, or a drop or quest) and the fastest way there. Every scan updates it. Settings > |cffffc54aPrices on profession windows|r turns it off. Kina keeps these prices fresh all the time, window open or not: whenever another Kina has a scan newer than your prices, it asks the Kina network for the items in the recipes your characters know (right after your bags, which come first), once per scan. An item not listed right now shows the last price seen, tagged AH · last seen, with a ~ before its profit; one never seen on any auction house says Never listed.\nSell prices are what's listed now. Their colour says how steady that is: |cff40ff40green|r held within 15% over the last day, |cffffd000yellow|r moved more than 15%, |cffff4040red|r moved more than 50% (white: no price from a day ago yet). Click any price for its graph, where the week's average is. Booty Bay prices count only while their scan is under 30 minutes old (the same rule as tooltips); an older one is shown greyed with its age.\nSettings > Professions > |cffffc54aNeutral auction house prices|r is off by default: each character prices everything at your own auction house only. Turn it on for a character that uses the neutral auction house (each character has its own switch). Hot Farms always uses your own auction house. A scan far smaller than your own house's usual is never saved as its prices.\nSettings > |cffffc54aSell at Booty Bay|r is off by default: Kina only counts selling at your own auction house, since things sell slowly at the neutral one. Turn it on and Booty Bay counts as a place to sell when its price is better and its scan is fresh. It can still be the cheapest place to buy either way.\n"
    .. H("Price graph") .. "Left-click a reagent or the recipe's name on a profession window and its price graph opens beside it: |cffb48cffyour auction house|r and |cffff8fc8Booty Bay|r, by the |cffffc54aHour|r (48 hours), |cffffc54aDay|r (30 days) or |cffffc54aWeek|r (13 weeks), with what's listed now, the week's average, the low and high, and how many sell a day. The product's graph shows your cost to make as a dashed line. Hover the chart for any hour, day or week. Kina keeps a week of price history: a point a day for every item, and a point an hour for everything your professions make and use and everything in your bags, from your scans and the Kina network's. Click the same item again to close it.\n"
    .. H("Window skins") .. "The Pets track unlocks two skins for every Kina window, each with its own animated profile ring: |cffff6a3cScarlet Rose|r (Pets level 5: crimson and gold scrollwork; on the ring, neon light runs from the rose down the long swirls and ends in a flash) and |cffff6a3cScarlet Obsession|r (level 10: roses, a red koru band that pulses like a heartbeat, and Scarlet's necklace). Your profile > |cffffc54aCosmetics|r: |cffffc54aTry skin|r opens a demo window and |cffffc54aTry ring|r puts the ring on your portrait, earned or not. Once earned, |cffffc54aUse skin|r and |cffffc54aUse ring|r are separate, so any skin goes with any ring (the skin after a reload, which Kina offers right away). Other Kina players see the ring you chose on your portrait.\n"
    .. H("Sparkles on ore and herbs") .. "Every ore and herb you can gather within 30 yards twinkles with the game's own gathering sparkle (grey: above your skill). Settings > Gathering.\n"
    .. H("Level-up messages") .. "When you reach a new Renown rank, a season track levels up, or you unlock a title, window skin or ring, Kina says so in your chat and tells you where to see it. Settings > Sound > Chat message for level-ups and unlocks.\n"
    .. H("Pets") .. "Kina > You > |cffffc54aPets|r: every companion pet Kina knows, where it comes from (vendor, craft, drop) and what it's worth to your Pets track. Click one for the steps, its cost and its model. Pets marked |cff9d9d9dUnconfirmed|r are in the game but nobody has published where they come from on Forever yet: learn one and it still counts. Pets you already have show |cff40ff40yes|r. Every pet in your Pet Journal counts, even ones not on Kina's list (promotions, collector's editions): they show at the bottom as from your Pet Journal.\n"
    .. H("The Pets track (Scarlet track)") .. "Every pet your account has learned gives Pets XP: 100 times its weight, by how it's earned: vendor pets x1, crafted pets and holiday gifts x2, drops you can trade x3 to x6 (rarer is more), Black Market pets x3, quest pets x8, reputation and Legacy pets x10, and the bind-on-pickup rare-spawn pets (Baby Crocolisk, Condor Hatchling, Tallstrider Hatchling, Minfernal, Spawn of Grubthor, Bitter Baitling) x20. Pets bought with real money are listed but count x0. A pet nobody has a source for yet counts x1. Level 5 takes about 15 cheap vendor pets; level 10 takes most vendor pets, the quest pets and a couple of drops. 10 levels, each one +1% to all the Renown you earn this season, and a title each (choose it with the |cffffc54aTitle|r button on your profile). Level 5 and level 10 also unlock a window skin and a profile ring. Reaching a new level plays the |cffff3b3bScarlet fanfare|r (type /kina fanfare to see it). Pet XP never resets: it keeps adding up past level 10, and next season's levels are set higher, from how far Kina players got this season. A season's titles, skins and rings can only be earned during that season: what you reach is yours forever, and what you haven't reached when the season ends is gone for good. The same goes for every track with cosmetics. You > |cffffc54aPet track|r shows the ladder. Choose a pet you have with the |cffffc54aPet|r button on your profile: it sits under your title. Learning a new pet shows a short |cffffd24aAdded to collection|r moment.\n"
    .. H("Crafting total for a period") .. "The |cffffc54aLedger: ...|r button at the top picks the period for every Ledger page (Today since midnight, 7 days, 30 days, all time). On |cffffc54aCrafts|r it shows only the items with something in that period, and the line at the bottom adds up: |cffffd24asold|r N for what it brought after the AH cut, minus the |cffffd24acost|r of those units, minus |cffffd24adeposits|r paid in the period, = |cffffd24aprofit|r. Sales count on the day they sold, whichever batch they came from. |cffffd24aMade|r is what you crafted in the period and what it cost. Hover the line for what each number is.\n"
    .. H("Am I making money? (craft batches)") .. "Open Kina > Ledger > |cffffc54aCrafts|r: one line per item with how many you made, sold and still hold, the deposits, and your profit in total and each. A batch sits under its item for every crafting session. Sales come from your auction mail, including mail you take with Open All or before it finishes loading (the receipt says what it sold for). A sale mail read on both your PCs counts once. Units you listed that are no longer in your bags, bank or on the auction house, and never came back expired, sold with the mail missed: they count as sold at the price you listed them for, marked |cffffd000~|r and |cffffd000sold, mail missed (est.)|r. Kina puts them on the batch and the listing they most likely sold under. Sales whose gold is still in the mail get a green line of their own (|cff7cfc00sold, gold still in the mail|r) with what they'll pay; the verdict counts them right away, and they move to Sold once the mail is read. A sale mail counts once, however long you stand at the mailbox. Every time you craft, Kina starts a batch: how many you made and what each cost, from what you actually paid for the reagents (oldest purchase first; reagents it never saw you buy count at today's price, marked est.). Sales come off the oldest batch first, and every listing's deposit goes to the batch it came from, so expired listings show up as lost money. Ledger > |cffffc54aCrafts|r lists every batch; the profession window and tooltips show your record: |cff40ff40keep making|r, |cffffd000thin|r (profit under the deposits of " .. "5 failed listings: Settings > Crafting: failed listings to cover) or |cffff4040stop|r. It counts what has sold, gold still in the mail included, once 3 have sold. Crafts used in other crafts carry their cost into the new batch, and a batch names every unit that wasn't sold: used in other crafts, mailed away or gone. Units your characters no longer have and never listed (used, vendored, mailed away, traded) count as |cff9d9d9dnever listed: used or gone|r: not sales, so not in the profit either way; an item with unsold units and nothing sold or crafted in two weeks is |cffff8040not selling|r.\n"
    .. H("How long to list") .. "The auction house sells the cheapest first, and a new undercut goes in front of yours. So Kina suggests |cffffc54a2 hours|r for fast sellers and prices that jump (a failed 2-hour listing costs the least), and |cffffc54a8|r or |cffffc54a24 hours|r for slow sellers at a steady price (a 2-hour listing would just keep failing). The deposit rates come from your own listings once you've posted a few.\n"
    .. H("Never sell at a loss") .. "Every craft you can sell shows a |cfff5c542Never sell below|r price: what your units cost you (the materials you actually paid, farmed ones at what they were worth when you crafted), plus the AH's cut and one lost deposit. Sell at or above it and that sale makes money. If someone dumps below it, wait it out: undercutting them means selling at a loss. |cffffb030Thin|r means a 10% undercut would wipe the profit out: make only what you list. Kina suggests making two listings' worth at a time and more as they sell, so less of your gold sits in unsold stock. A listing that doesn't sell still loses its deposit; that's the only loss this can't prevent. The same price shows on the item's tooltip once you've crafted it, and if you list below it (by hand or with another auction addon), Kina says so in chat right away. When the cheapest listing is already yours, Kina prices against the next seller instead of telling you to undercut yourself.\n"
    .. H("What the Crafts page counts") .. "Materials you bought (auction, vendor, or from a player through the trade window), farmed materials at what they were worth the day you crafted, smelting and every step in between, listings, deposits, expired and cancelled auctions, and sales (auction mail, vendor, or a player through the trade window). Materials you sell as they are leave the books, oldest first. A craft of a recipe Kina hasn't seen yet is mentioned in chat: open that profession window once. Also counted: COD mails you accept (a purchase), a won bid at what you actually paid, a bid you were outbid on (taken back off), and items you mail to another player (off your books, not a sale). Auto-sell never vendors anything you craft.\n"
    .. H("The 3 scans") .. "The crafting numbers unlock after 3 of your own full auction house scans, at least 15 minutes apart (prices from other Kinas don't count). Until then every line is amber and says how many scans are left. Once unlocked, it never locks again. When a listing comes back unsold, chat says |cff7cfc00relist|r (and at what) or |cffffb030hold|r (someone is below your break-even). Ammo and other items worth less than a copper each are priced to the fraction.\n"
    .. H("One answer per craft") .. "The coloured tag on the list and the first line of the details always say the same thing, picked in this order: a loss (red); |cffffb030Requires 3 scans|r; old prices; |cffffb030No buyers|r (measured, and none sold); not measured yet; |cffffb030Not selling|r (your listed stock sat a week); |cffffb030Careful|r (your own batches of it lost money); |cffffb030Thin|r; and green |cff7cfc00Make it|r only when none of those apply. A unit that vanished from your bags counts as probably sold only if one of its listings never came back.\n"
    .. H("Sells a day, and how much of it is you") .. "Kina's buyers a day include your own sales from your mail. While you're the only seller, you get nearly every buyer, not half. If you hold units that haven't sold in 7 days, the craft shows |cffffb030Not selling|r: don't make more until they move.\n"
    .. H("BETA settings") .. "Settings marked |cffff9f1a(BETA)|r are new or still changing a lot. They work, but expect their numbers and looks to improve from patch to patch. The mark comes off once they've run without problems for a while.\n"
    .. H("Vendor prices you can trust") .. "Kina knows Forever's real vendor price for every item a profession makes, hotfixes included, so you don't have to sell one to find out. What a merchant actually paid you (or another Kina player) wins over it. For anything else it uses the game's own price when that isn't higher than the auction house (gear always counts). When the game claims a vendor pays more than the AH lists it for, Kina shows it as |cff9d9d9dunconfirmed|r and doesn't count it until it sees one sold: some items' data is simply wrong on Forever (Iron Grenades: the game says 5s, vendors pay 1s 25c). When a confirmed vendor price is above the AH's, Kina says so in yellow: buy them and vendor them.\n"
    .. H("What a craft makes") .. "For a recipe that makes a range (Iron Grenade: 2-4), the cost is per item and the window says \"each: makes 2-4\". Kina starts from the middle of the range and switches to your own average once it has seen five of your crafts.\n"
    .. H("Ore and herbs on the minimap") .. "Every spawn point of ore and herbs you can gather shows as its icon on your minimap. Thorium comes in three sizes: small veins small, rich veins bigger, and a vein that can give Heavy Thorium Ore as a large green crystal with a pulsing violet glow. Turn on Find Minerals or Find Herbs: once you're close enough for the game to show its yellow dot, Kina's icon fades, so a yellow dot there means the node is up and no dot means it isn't. A faded icon has no hover of its own, so hovering there shows the game's own dot. The icon comes back to full when you walk away. Every spawn point gets its own icon; where different ores share one spawn point (Mithril, Truesilver and Gold), the one that takes the most skill is the icon and hovering lists the rest. Forever's own nodes are in too: Heavy Thorium Vein in Hyjal (300 Mining; at a spot where a Rich Thorium Vein can also spawn you see the rich one until you reach 300), Obsidian Chunks in Silithus (305), and the extra veins and herbs in the starting zones, Hyjal and the new Forever zones. No icons show in cities or inn towns. Your skill includes the green bonus from tools, gear and racials.\n"
    .. H("Measuring the distance") .. "Type |cffffc54a/kina dot|r the moment a yellow dot appears on your minimap. After three of these, Kina dims its icons from 10% beyond the distance you measured, instead of 10% beyond 105 yards. |cffffc54a/kina dot reset|r goes back to 105. An icon only dims while the game's own tracking for it is on (Find Minerals for ores, Find Herbs for herbs): with that off there is no yellow dot, so the icon stays bright.\nHover an icon for the node, the skill it takes (orange, yellow, green, grey) and what it gives at today's prices. Only nodes your skill can gather are shown, and none inside capital cities. When you gather a node that isn't on Kina's map, Kina learns its spot and shares it with the Kina players online. A spot someone else found shows on your map once a second player has gathered there too, so nobody can put fake spots on your map. The map fills in as people play. Settings > Gathering.\n"
    .. H("Kina Gathering Nodes") .. "Choose which herbs and ores show on your minimap: Settings > Gathering > |cffffc54aHerbs...|r or |cffffc54aOres...|r, the small buttons on the widget's side, or /kina gather. Herbs and ores each have their own list. |cffffc54aAuto: level|r (the default) shows what can still raise your skill (orange, yellow, green) up to your skill, and moves with you: a node joins when your skill reaches it and leaves when it turns grey. At max skill it hands over to your own picks. |cffffc54aAuto: price|r shows the ten most valuable you can gather, at any skill. |cffffc54aManual|r shows only what you tick (ticking one switches to it; shift-click shows just that one). Each line has its price (the AH or a vendor, whichever pays more) and its skill, coloured by skill-up chance. Sort by skill or price. Click a name for its price chart, the three recipes that make the most profit from it, the three that sell for the most, and the zones with the most spots.\n"
    .. H("Kina on or off on the window") .. "The |cffffc54aKina: On|r switch at the top of the profession window hides Kina's prices on that window and brings them back. It stays the way you leave it.\n"
    .. H("Before your first prices") .. "Until it has an auction scan, Kina is switched off: the widget and the price windows are covered, Farms, Hot Farms, Ledger and the farm log say so, item tooltips and profession windows get no Kina lines, no mob is marked hot, and loot has no value. Scan the auction house yourself, or wait: a Kina with no prices asks for a scan by itself and is first in line for one.\n"
    .. H("How prices travel between Kinas") .. "After your scan, your Kina tells the Kina network it has new prices. A Kina that already holds your last scan gets only what changed since (usually a tenth of the messages); one that doesn't gets the whole scan. Between scans, Kina asks the network about your bag and recipe items only when another Kina has a scan newer than your prices, once per scan, instead of every few minutes. Your prices stay as fresh; the network carries about half the traffic.\n"
    .. H("Scan ages and other addons") .. "Under each recipe, Kina says how old your auction house scan and the Booty Bay scan are. If another addon is also writing on the profession window, Kina names it there, so you know whose numbers are whose.\n"
    .. H("Field craft or station") .. "Kina reads the window's Requires line: a recipe that needs an anvil or a forge says so (|cffffa040Needs Anvil|r); one that only needs tools you carry is a |cff40ff40field craft|r.\n"
    .. H("What materials really cost") .. "A material's price is what buying a batch's worth (20 crafts) costs, walking up the listings from the cheapest, not just the one cheapest listing.\n"
    .. H("Craft time") .. "Each recipe shows how long one takes to craft. Until you've timed a recipe yourself (two crafts), it shows |cffffffff~|r and at least what your other crafts in that profession take. When Kina has you crafting a part too, the recipe's Time line shows both times, and a grey line shows the time and profit if you buy that part instead. Kina uses the game's craft times and switches to your own once it has timed two of your crafts.\n"
    .. H("Create All timer") .. "Craft a batch (|cffffc54aCreate All|r, or a count above 1) and a timer pops up: the time left in the batch, how many are made, when it'll be done and what the batch is worth when sold. Its fuse burns down toward the item you're making, in your profession's colours. It learns the real time between your crafts as you go. Drag it anywhere; it closes itself when the batch ends. Turn it off in Settings. Under the selected recipe's icon, Kina shows how long one craft takes (your own timed crafts, or the recipe's cast time until then); point at it for the Create All total.\n"
    .. H("The whole chain |cffff9f1a(BETA)|r") .. "Under a recipe you can make from parts you also make, Kina lists every step from raw materials to the finished item: what the step adds over selling what goes into it, "
    .. "how long it takes, what that makes an hour of crafting, and how many a day sell. Then it says where to stop: the step that makes the most an hour, leaving out anything after a step that loses, anything that sells slowly, "
    .. "and anything whose sales are still a guess (~). Once you've sold 3 batches of an item, your own record counts when it's lower than today's prices. Settings > Auction house > |cffffc54aThe whole crafting chain|r.\n"
    .. H("Kina Tour on profession windows") .. "Press |cffffc54aKina Tour|r at the top right of a profession window for a walk through its prices on the recipe you have selected: the list tags, each reagent's price and where it's from, the cost to make, the Sell line and its colours, the graph, the verdict, how long to list, your own record, and a playbook for crafting for gold.\n"
    .. H("Crafting ideas in tooltips") .. "Hover a material: when a recipe you know turns it into clearly more money than selling the materials (at least 3s a craft and 30% more, and the product sells at least 3 a day), Kina says |cffffc54aOr craft|r and by how much. Open each profession window once so Kina knows your recipes. Settings > |cffffc54aCrafting ideas in tooltips|r turns it off.\n" },

  { "Leaderboard",
    "You > |cffffc54aLeaderboard|r lists every Kina player any Kina has heard of, with the last numbers seen for them: "
    .. "Renown, gold per hour, gold farmed this season and how many pets they have. Click a column's name to rank everyone by it (Pets included).\n"
    .. H("Accounts and guilds") .. "The Leaderboard shows one row per account: the character heard from most recently, with "
    .. "|cff9d9d9d+2|r for its other characters (hover the row to see them) and the guild. A profile lists every character "
    .. "Kina knows on that account. Each Kina says which characters are its own; Kinas pass that on.\n"
    .. H("Your leaderboard name") .. "Settings > |cffffc54aLeaderboard name|r: click to choose. Each character as itself (the "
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
    .. H("Who said it") .. "\"Numbers from\" says how old they are and where they came from: |cffffc54atheir Kina|r (first-hand) "
    .. "or |cffffc54avia|r another player (passed on). Passed-on numbers can't be checked.\n"
    .. H("Using it") .. "Click a column title to rank by it. Type a name or title in the search box. Click a row for "
    .. "that player's profile.\n"
    .. H("Leaving it") .. "Turn data sharing off in Settings and your Kina tells the others to hide you." },

  { "Prices",
    "The Prices window is an auction house browser that works anywhere, from every Kina's latest scan. "
    .. "Open it with the Prices button, or type |cffffc54a/kp|r. |cffffc54a/kp copper ore|r (or /kp and a shift-clicked item) "
    .. "opens it searching for that. It always opens in front of Kina's window. Gear that comes in rolls (\"of the Monkey\") shows once with how many rolls are listed; search its name and each roll has its own row and price. At the auction house, the item you search for or click gets the price that's up right now.\n\n"
    .. H("Faction or neutral") .. "The |cffffc54aFaction|r button beside Reset switches the list to the |cffffc54aNeutral|r auction house "
    .. "(Booty Bay, Gadgetzan and Everlook share one) and back. The list, counts and prices are that house's, from its newest scan "
    .. "(yours or another Kina's); the other house's cheapest price stays in its own column.\n\n"
    .. H("Price graph") .. "Click an item and Kina's price graph opens beside the window: the lowest price by hour, day and "
    .. "week on both auction houses, with purple bars along the bottom for how many were listed. Hover a point for that "
    .. "hour or day. Items you open this way get a point every hour for the next 30 days.\n\n"
    .. H("Scan |cffff9f1a(BETA)|r") .. "At an auctioneer, |cffffc54aScan|r reads the whole auction house (the game allows one every 15 minutes; the button counts down). "
    .. "Anywhere else it gets the newest scan another Kina has, if that's newer than yours.\n"
    .. H("Shift-click adds the price |cffff9f1a(BETA)|r") .. "While you're typing in chat, shift-click an item in your bags or a link in the chat window: "
    .. "its link goes into your line as always, and Kina makes it read like a shared price: |cffffffffKina: [item] 23s 86c on the auction house (scan 5m ago)|r. It works on the loot roll window too: shift-click the item there, and the chat line opens with it if it was closed. Gear with a random bonus (of the Monkey) gets the price of that exact roll. Nothing is added without a scan, for an item or roll with no listing in it, or for soulbound gear. "
    .. "Settings > |cffffc54aShift-click adds the price|r turns it off.\n"
    .. H("Share a price with your group |cffff9f1a(BETA)|r") .. "Right-click an item in Prices or on any Kina list and pick |cffffc54aShare price|r for your party or your raid "
    .. "(or press |cffffc54aShare price|r on the item's own page). Kina posts one line there: the item, "
    .. "its auction price from the last scan, and how old that scan is. It needs a scan; party and raid only show when you're in one.\n"
    .. GR .. "If another addon also uses /kp, Kina takes it over when you log in.|r" },

  { "Shopping list",
    "Your restock list, one per character: each item and how many you want to carry. "
    .. "Open it with the Shopping list button in Prices, or type |cffffc54a/kina shop|r. At the auction house a Shopping list button "
    .. "sits on the auction window's top-left corner, whichever auction window you use: the list rolls out of it into empty space "
    .. "by itself (Settings > Professions), and the button rolls it back in. With no empty space around the window it waits for your click.\n"
    .. H("At your professions |cffff9f1a(BETA)|r") .. "The same button sits on your profession window, and the list opens beside it by itself when there's something on it, ready to craft. "
    .. "Turn that off with the switch at the bottom of the list or in Settings > Professions; the button stays. When a craft needs an anvil or a forge, its Craft All button names it until you stand next to one.\n"
    .. H("Auto |cffff9f1a(BETA)|r") .. "Click |cffffc54aAuto|r above the Craft All buttons and Kina works down the whole list: it opens the profession each step needs, makes the batch, and waits while you walk to a forge or an anvil. "
    .. "A panel opens beside the list: its big box says what Auto is doing right now, with the batch's timer and the time left for the whole list, then what's next, every step, and your profit so far. Sparks run round the button while it's on; click it again (or Stop on the panel) to turn it off. The game only starts a batch on a press of yours, so when it needs one the button says |cffffc54aNext|r (or |cffffc54aOpen|r, when the next batch is in another profession): click it or the panel's box (which turns gold, with Kina's short warning sound), or give it a key in Options > Key Bindings > Kina. If a tool is missing it says |cffffc54aTool|r, names the tool, and goes on when it's in your bags. Combat or closing the profession window turns it off.\n"
    .. H("Adding") .. "In Prices, right-click an item for Add to shopping list, or click it and use + Shopping list. Then type how many "
    .. "you want to carry in its Want box. Click From your bags under the list for the consumables you carry (potions, elixirs, food, bandages, "
    .. "scrolls, ammo, reagents): set the number and + Add, or x to stop suggesting it.\n"
    .. H("At the auction house") .. "Have counts your bags and bank, and To buy is Want minus Have. Click an item to search it; for "
    .. "stackable goods the auction house's quantity box gets the number to buy. Or click |cffffc54aBuy|r: Kina asks for today's price, "
    .. "the button turns into |cffffc54aConfirm|r, and nothing is bought until you click it. Gear and other single items buy the "
    .. "cheapest listing that fits, one per Confirm. A price well above today's scan shows red. What you bought that's still in your mailbox counts too (the +N after Have), and once you have enough the button says Stocked.\n"
    .. H("To craft |cffff9f1a(BETA)|r") .. "Open a recipe and click |cffffc54a+ To craft|r at the bottom of it (or right-click an item in Prices), then type how many you want to make. Click it again to take it off. "
    .. "Kina works it back to what you have to buy, across every step you know the blueprint for: a part is made when that costs less than buying it. What's in your bags, bank and mail is taken off. "
    .. "The round arrows on a part switch it between making and buying.\n"
    .. "|cffffc54aPay up to|r is the most Kina will pay for one. Kina fills it in so that you'd keep at least 90% of today's profit even if every material cost its limit; type your own, like 1s 92c, or click the arrow beside the box to pick the limit that keeps 100%, 75%, 50% or 25% of today's profit, or |cffffc54aKina's default|r to get Kina's number back. "
    .. "Buy takes only the listings at your limit or less, even when that's fewer than you need. With none of those, the button says |cffffc54aRefresh|r: Kina looks again about every 30 seconds while the auction house is open, "
    .. "and Buy comes back when some turn up. A part from a vendor says |cffffc54aVendor|r, but only when he never runs out: click it for the way there, and at the vendor it buys what's missing.\n"
    .. "Under the materials are the crafts in the order to make them. |cffffc54aProfit|r shows what each one adds, then climbs with every one you make: a part adds what it costs to buy less what goes into it, and the end product's line has its parts' profit in it. The bottom counts everything you've made so far, out of the whole batch. |cffffc54aOpen|r opens that profession and |cffffc54aMake|r crafts as many as your bags have materials for." },

  { "Pickpocketing",
    "On a rogue, Kina records every pick: coins, items and where, and which mobs have no pockets. It's on by default; "
    .. G .. "/kina pp off|r turns it off for a character.\n"
    .. H("On the widget |cffff9f1a(BETA)|r") .. "While you farm, the |cffffc54aPockets|r button (a small bag) sits on the widget's bottom edge: click it for your picks this farm "
    .. "and what they brought in (coin plus items at AH price, vendor price when it won't sell; already part of the farm's total). "
    .. "Click it again to put the list away. Turn it off in "
    .. "Settings > Widget buttons and flyouts. Your frame rate and latency are at the bottom right inside the widget; the latency is green under "
    .. "120 ms, yellow to 300 ms and red above.\n"
    .. H("Pickpocket Goal |cffff9f1a(BETA)|r") .. "On Hot mobs, |cffffc54aPickpocket Goal|r opens a box where you tick the junkboxes, lockboxes, locked chests, gems, charms or recipes you're after "
    .. "(a box's price is what's inside it on average, at your prices). The list then shows the mobs up to 3 levels over you that carry them, best first: "
    .. "the gold a pick is worth, the chance of each of your picks, and your own picks of that mob. On the widget, your Pockets list starts with each one you picked: "
    .. "how many you got this farm and, in brackets, how often a pick of a mob that carries it gave it this farm. Under them, how many spots near you are ready and how many yards to the nearest.\n"
    .. H("On the minimap") .. "A small bag marks each spot where a mob that carries your goal is known to stand, and every spot where you picked one yourself. Spots close together share one bag: hover it to see who stands there. "
    .. "The game doesn't tell an addon where a living mob is, so a bag is where one stands, not proof it's there. A pick empties the bags around you for 10 minutes. "
    .. "A small chest marks a spot where a locked chest you picked can be (outside dungeons); they move between their spots, so not every one is up at once. Lockboxes drop from kills, so they get no marks. Turn the marks off in Settings > Widget buttons and flyouts.\n"
    .. H("Solo dungeon runs |cffff9f1a(BETA)|r") .. "In the Pickpocket Goal list, |cffffc54aSolo dungeon runs for a rogue|r lists each dungeon near your level: "
    .. "what a pick there is worth (items and boxes at your prices), the box you'll see most and how often, the mob worth picking most, and the chests to open on the way. "
    .. "Gold an hour shows once you've done a run there yourself (timed zone-in to zone-in), never a guess.\n"
    .. H("On the world map") .. "A bag marks each area where you've picked. Its rim is gold where a pick pays best on that map, silver where it pays about half as well and bronze where it pays little. Hover it for the mobs.\n"
    .. H("Picked already") .. "A mob you picked loses its badge for 10 minutes, about how long its pockets take to fill again. Its tooltip counts down. In a group, other Kinas take the badge off too.\n"
    .. H("Commands") .. G .. "/kina pp why|r says whether you can pick your target, or why not. " .. G .. "/kina pp target|r lists what's in its pockets. "
    .. G .. "/kina pp again|r starts your count over." },

  { "Dungeon runs",
    "|cffff9f1a(BETA)|r Inside a dungeon, a |cffffc54aRun|r button sits on the widget's bottom edge with the run's clock. A run goes from the moment you zone in "
    .. "to the moment you zone in again, so the walk, the reset and the vendor stop all count. Click it for the gold so far (what you looted at your prices, "
    .. "coin, less repairs and what you buy), your best run there, and your entries this hour.\n"
    .. H("Entries this hour") .. "The game only lets you into so many new instances an hour. Kina counts each character apart and starts from Classic's 5 an hour "
    .. "and 30 a day; the first time the game refuses you, it learns the real number. On the last entry the button turns amber and chat says when the next one opens. "
    .. "Going back in after dying, or without resetting, is the same instance and doesn't count.\n"
    .. H("Every run") .. "Ledger > |cffffc54aRuns|r lists each dungeon with every run: its time, gold, gold an hour, picks and the best thing you got, "
    .. "with the average run door to door. Turn the timer off in Settings > Widget buttons and flyouts." },

  { "Shared drop data",
    "Every Kina records what each mob drops for its player (kills, coin, every item, skins) and shares it with every other "
    .. "Kina: with your party and guild, and realm-wide on the |cffffc54aKina network|r. Kina adds everyone's kills together, "
    .. "and passes on what it heard, so you get data from players who were never online with you.\n"
    .. H("What it changes") .. "Once a mob has 100+ looted kills between all Kina players, the hot list uses those drop chances "
    .. "instead of the ones Kina ships with; a mob Kina ships no data for is ranked from 30.\n"
    .. H("Which drops count") .. "Materials and other drops count toward a mob's gold per kill at an |cffffc54a8%+|r drop chance. "
    .. "Recipes count at |cffffc54a2%+|r, or at 1.5%+ when the recipe is worth 10 gold or more. Gear and crates never count. "
    .. "Mobs where a recipe matters say |cffffc54arecipe|r in \"Why it's hot\".\n"
    .. H("Rare drops only a few mobs have") .. "A drop that only a handful of mobs carry (a rare formula, a hide only one beast skins) "
    .. "counts at |cffffc54aany chance|r: a 0.24% formula worth 450 gold is about 1 gold a kill. Skins use the real skinning chances "
    .. "for that mob when Kina has them.\n"
    .. H("Which price") .. "Each item counts at its cheapest auction listing, exactly as the auction house shows it, after the cut; "
    .. "with no listing, the vendor price. The price's colour says how far to trust it: |cffffc54agreen|r lots listed and a steady price, "
    .. "|cffffd24ayellow|r the price swings, |cffff5050red|r few listed or it swings a lot. The same colours are on Kina's tooltip line.\n"
    .. H("Jackpot and consistent") .. "From about level 40, a mob is a |cffffb030jackpot|r farm when most of its value is one rare drop "
    .. "worth 25 gold or more that only a few mobs have (the Crusader formula, about 1 in 420 Scarlet Spellbinders). Its value is the "
    .. "average, shown over 500 kills, so most sessions pay less and some pay a lot. Every other mob is a consistent farm.\n"
    .. GR .. "Turn data sharing off in Settings and Kina neither records nor shares your drops.|r" },

  { "Two auction houses",
    "WoW Forever has two auction houses: your faction's (Stormwind, Ironforge) and the cross-faction one in |cffffc54aBooty Bay|r "
    .. "(Gadgetzan and Everlook count as the same one). Kina keeps their prices apart: a scan goes into the book of the house "
    .. "you scanned at, and Kinas share Booty Bay scans on the Kina network too.\n"
    .. H("Which price counts") .. "While a Booty Bay scan is under |cffffc54a30 minutes|r old, an item's auction price everywhere "
    .. "(tooltips, the widget, farms) is the better of the two houses, after each house's cut. After that, your faction's house "
    .. "only. Booty Bay takes 15% (until a sale shows otherwise), so Kina counts a sale there |cffffc54a10% lower|r.\n"
    .. H("Tooltips") .. G .. "Auction price (Booty Bay)|r or |cffffc54a(Stormwind)|r: what a sale keeps at the winning house, "
    .. "after its cut and the deposit you'd lose if it doesn't sell." },

  { "My bags",
    "Prices > |cffffc54aMy bags|r lists everything in your bags with your faction's AH, Booty Bay's AH, the vendor and "
    .. "disenchanting side by side. The best one is |cffffc54agreen|r. A gold line says when an item is worth carrying to the "
    .. "other house (\"buy up to 1s 09c in SW > BB\"). The button at the top switches between one house and both.\n"
    .. H("Selling") .. "At an auctioneer, press |cffffc54aSell to Stormwind|r (or |cffffc54aSell to Booty Bay|r at Booty Bay), "
    .. "then |cffffc54aPost next|r. Kina asks the auction house for the item's lowest price right now and posts at exactly "
    .. "that, then moves down the list. Click any row to start there. Type in the box to post fewer than you have. "
    .. "2h, 8h and 24h set how long it's listed.\n"
    .. H("Safe by design") .. "Kina never posts an item for less than the vendor or disenchanting would pay; it says "
    .. "\"won't post\" and moves on. Every post is your click.\n"
    .. GR .. "If another addon also posts through the auction house window, use one or the other: Settings > Auction "
    .. "house selling turns Kina's off.|r" },


  { "The window",
    "Drag Kina's |cffffc54aright edge|r to make it wider and its |cffffc54abottom edge|r to make it taller: everything stays "
    .. "the same size and you see more (long text stops being cut off). The corner grip still scales everything together. "
    .. "Kina remembers the size.\n"
    .. H("Search") .. "The |cffffc54aSearch|r box at the top right works on every page. Lists keep only the rows that match; "
    .. "Cards keeps the matching mobs (name, zone or rarity); Help keeps the topics that mention it; Settings dims the "
    .. "options that don't match and scrolls to the first one that does. Each tab remembers its own search. "
    .. "Your character sheet has nothing to search, so the box hides there.\n"
    .. H("The farm widget") .. "Settings > Window > |cffffc54aWidget opacity|r makes the widget see-through (20% to 100%). "
    .. "It stays that way under the mouse too; at 100% it is solid. A right-click on it opens a menu: Start or Stop, Pause, the farm log and Open Kina. Click the |cffffc54aKina logo|r on the widget to open Kina. |cffffc54aStart|r is at the bottom left inside the widget; while a farm runs it becomes |cffffc54aStop|r and |cffffc54aPause|r. The widget shows gold an hour, what you looted, the time, and your frames and latency; in a group it shows YOU and PARTY. A farm timer can still be set in Settings (|cffffc54aFarm timer|r).\n"
    .. H("Buttons on the widget's edge |cffff9f1a(BETA)|r") .. "Everything that used to sit on the widget or hang under it is a button on its edge now, there only when it has something for you. "
    .. "Along the bottom, left to right: the |cffffc54aenvelope|r (the gold in your mail and on its way), |cffffc54aGoal|r, |cffffc54aParty|r (everyone's portrait and rings), "
    .. "|cffffc54aPockets|r (rogues) and |cffffc54aRoute|r (only while a Kina route leads you: the yards to go and a small arrow pointing the way, and it stretches to the end of its row). Down the left side, as icons: the developer's notice, the |cffffc54aalarm clock|r "
    .. "(green when a cooldown craft is ready on one of your characters, red while they're all cooling down), herbs and ores, and share. "
    .. "Click one and its flyout pops out; click it again and it goes back in. Only one is out at a time: clicking another puts the first away. "
    .. "Kina remembers which one you had out. Near the bottom of the screen they open upward; near the left edge the side icons move to the right. "
    .. "When the buttons don't fit on one row, they drop their words for an icon or a number first, so they stay on one row as long as they can.\n"
    .. H("Set up Kina |cffff9f1a(BETA)|r") .. "One feature on a screen, with a picture, On and Off and its options. It opens once by itself; after an update it only shows what's new. "
    .. "Open it any time with |cffffc54a/kina setup|r or Settings > Window.\n"
    .. H("Kina Addon Overlap check |cffff9f1a(BETA)|r") .. "After the setup, Kina lists the addons you have switched on that do the same job as part of Kina, and lets you pick whose you want: Kina's, theirs or both. "
    .. "|cffffc54aUse Kina's|r switches the whole other addon off for this character at the next reload; the same list switches it back on. Kina never changes another addon's settings. Run it again with |cffffc54a/kina overlap|r.\n"
    .. H("Minimalist widget |cffff9f1a(BETA)|r") .. "The small button beside the X steps the widget down: full, compact (the same widget without the party box), just the numbers with no frame (gold an hour, what you've made and the time), then a thin bar you can park along an edge of the screen (drag the knob on its bottom right corner to make it bigger or smaller; the small icon buttons before its arrow are the widget's own cooldowns, herbs, ore, notices and share buttons, and mail: green with gold waiting, red with none, its total when you point at it), and back to full. The bar cannot be dragged off the screen. "
    .. "Also in Settings > Widget buttons and flyouts. Each time the widget changes form it pulses gold once, so you can see where it went.\n"
    .. H("Your goal on the widget") .. "The |cffffc54aGoal|r button under the widget shows once you've picked a goal: what it pays right now, and a route there. "
    .. "Settings > Widget buttons and flyouts > |cffffc54aYour goal|r.\n"
    .. H("Idle time") .. "A farm's details list every stretch of 5 minutes or more with no kill, loot or gathering. It's there for you to see: Kina leaves it in your gold per hour.\n"
    .. H("A farm's details") .. "Ledger > Farms, then click a farm. |cffffc54aPrices|r lists what each item counted at when the farm ended and where that came from: the auction house's cheapest listing after its cut (with how many were listed and how long before that was seen), a vendor or disenchanting. |cffffc54aRoute|r shows a gathering farm's nodes, nodes an hour, laps (each time you're back at a spot you already gathered) and the longest stretch without a node, which stays in your gold per hour. Herbs count what you really got, your gathering bonus included.\n"
    .. H("Mail gold (BETA)") .. "The envelope under the widget shows this character's mail gold: what's in the mailbox plus what's on its way from "
    .. "auctions that sold, deposits included (each sale lands an hour after it sold). Its flyout has two boxes, MAIL and ON ITS WAY, then each character, when its mailbox "
    .. "was last read, gold mail about to run out (amber), and each sale. It updates each time you open a mailbox "
    .. "or your auctions; amounts with ~ are estimates until the mail is read. Settings > |cffffc54aWidget buttons and flyouts|r turns it "
    .. "on or off, and says whether flyouts open down or up (automatic: up when the widget "
    .. "is near the bottom of the screen). A sale that happens while you're away from the auction house is added the moment the "
    .. "game tells you a buyer was found.\n"
    .. H("Reals") .. "Tarnished Undermine Reals come once a day from each dungeon boss that gives them. The alarm clock on the widget's left edge lists them under your craft cooldowns: one line per dungeon for each character that has had a Real there, with how many bosses are ready. On a character of level 55 or higher the dungeons you have had none from yet sit behind one more line: click it to see them. Click a dungeon line for its bosses and how many Reals each gives. A boss goes on cooldown when Kina sees your Reals go up right after it. Until Kina has seen which kind of day the game uses, times are marked with ~ and count 24 hours from the drop.\n"
    .. H("Craft cooldowns (BETA)") .. "When a cooldown craft is ready on any of your characters (Mooncloth, transmutes, the Salt "
    .. "Shaker, and any other craft Kina sees cooling down), the |cffffc54aalarm clock|r on the widget's left edge glows green until it's "
    .. "made (red while they're all cooling down), with a chat line and a sound when it comes ready and again at each login. Click the clock for every character's "
    .. "cooldowns and how long each has left. The game only tells a cooldown while that profession is open, so a craft Kina hasn't "
    .. "read yet says |cffffc54aopen Tailoring|r (or whichever it is): open that window once on that character and it's tracked from then on. "
    .. "A Salt Shaker is read from your bags. |cffffc54a/kina cd|r lists them in chat. "
    .. "Settings > |cffffc54aWidget buttons and flyouts|r turns the clock, the sound and a mid-screen message on or off.\n"
    .. H("Notices from the developer") .. "When something's wrong and everyone needs to know, the Kina developer can send a short notice: a horn on your widget's left edge that breathes a soft red, slowly, while there's a notice, and it pops out by itself once (and once in chat). The x on it hides it until the next one. A notice only ever comes from the developer.\n"
    .. H("The Details panel") .. "Item names on a Details page are links: hover one for the item's tooltip, click it for "
    .. "Kina's price graph beside the panel (the same one /kp opens), |cffffc54ashift-click|r to put it in chat. A page you open "
    .. "from a button on another page (|cffffc54aMob details|r on a hot mob) has a |cffffc54aBack|r button where Close was, "
    .. "and Back goes one page at a time. The X at the top closes the panel." },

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
    .. G .. "/kina setup|r  set up Kina, one feature at a time\n"
    .. G .. "/kina overlap|r  which of your other addons do the same job as part of Kina\n"
    .. G .. "/kina tour|r  replay the welcome tour\n"
    .. G .. "/kina help|r  this page\n"
    .. G .. "/kina widget|r  show or hide the widget\n"
    .. G .. "/kina profile Name|r  someone's Kina profile\n"
    .. G .. "/kina pardon|r  the one-time pardon, if you put it off\n"
    .. G .. "/kina share|r  post Kina's download link in party chat\n"
    .. G .. "/kina partner|r  your Kina Partner (name to ask, end to stop)\n"
    .. G .. "/kina start|r, |cffffc54a/kina stop|r  start or stop a farm\n"
    .. G .. "/kina continue|r  keep a dungeon farm going when someone leaves the instance\n"
    .. G .. "/kina cd|r  every character's craft cooldowns\n|cffffc54a/kina shop|r  your shopping list\n"
    .. G .. "/kina scan|r  scan the auction house\n"
    .. G .. "/kina route stop|r  end the route arrow\n"
    .. G .. "/kina keep|r + shift-click an item  auto-sell never sells it (again to undo)\n"
    .. G .. "/kina export|r, |cffffc54a/kina import|r  carry your progress to your other PC by copy and paste\n"
    .. G .. "/kina sync|r  what Kina sees of your other PC  ·  |cffffc54a/kina sync undo|r  undo the last merge\n"
    .. G .. "/kina feedback check|r  why a feedback message is still waiting\n"
    .. G .. "/kp|r  open Prices (|cffffc54a/kp name|r to search)" },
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


  local list = CreateFrame("ScrollFrame", nil, nav)



  list:SetPoint("TOPLEFT", 0, -36); list:SetPoint("BOTTOMRIGHT", 0, 22)
  local inner = CreateFrame("Frame", nil, list); inner:SetSize(190, (#TOPICS + 2) * 26 + 8); list:SetScrollChild(inner)
  local more = K.text(nav, "GameFontDisableSmall"); more:SetPoint("BOTTOM", list, "BOTTOM", 0, -14)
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
    b:SetSize(162, 22); b:SetPoint("TOPLEFT", 14, -4 - (i - 1 + (i > 1 and 2 or 0)) * 26); b:SetText(t[1])
    b:EnableMouseWheel(true); b:SetScript("OnMouseWheel", function(_, d) list:GetScript("OnMouseWheel")(list, d) end)
    b:SetScript("OnClick", function() show(i) end)
    btns[i] = b
    if t.guide then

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
  local tour = CreateFrame("Button", nil, inner, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(tour) end
  tour:SetSize(162, 22); tour:SetPoint("TOPLEFT", 14, -4 - 2 * 26); tour:SetText("Replay the tour")
  tour:SetScript("OnClick", function() if C.Tour then C.Tour.Start() end end)

  local wn = CreateFrame("Button", nil, inner, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(wn) end
  wn:SetSize(162, 22); wn:SetPoint("TOPLEFT", 14, -4 - 1 * 26); wn:SetText("What's new")
  wn:SetScript("OnClick", function() if C.WhatsNew then C.WhatsNew.Show() end end)
  for _, b in ipairs({ wn, tour }) do
    b:EnableMouseWheel(true); b:SetScript("OnMouseWheel", function(_, d) list:GetScript("OnMouseWheel")(list, d) end)
  end
  p.wnBtn, p.tourBtn, p.helpList, p.helpBtns, p.helpInner = wn, tour, list, btns, inner
  p.refresh = function()

    if p.fbBtn and C.Net and C.Feedback then
      local unread = C.Feedback.Unread()
      p.fbBtn:SetText(unread > 0 and ("|cffff4040*|r Feedback (" .. unread .. ")")
        or (C.Net.DevOnline() and not C.Net.IAmDeveloper() and "Feedback |cff3fd03f(dev online)|r" or "Feedback"))
    end
    if C.helpWant then
      for i, t in ipairs(TOPICS) do if t[1] == C.helpWant then sel = i end end
      C.helpWant = nil
    end


    local q = C.SearchText and C.SearchText()
    local n, selOk, firstHit = 0, false, nil
    for i, t in ipairs(TOPICS) do
      local b = btns[i]
      local hit = not q or C.LooseMatch(q, tostring(t[1] or "") .. " " .. tostring(t[2] or ""))
      if hit then
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 14, -4 - n * 26); b:Show(); b.slot = n; n = n + 1
        firstHit = firstHit or i
        if i == sel then selOk = true end
      else b:Hide() end

      if i == 1 then
        for _, x in ipairs({ wn, tour }) do
          if q then x:Hide() else x:ClearAllPoints(); x:SetPoint("TOPLEFT", 14, -4 - n * 26); x:Show(); x.slot = n; n = n + 1 end
        end
      end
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
  C.helpPanel = p
end)

function C.ShowHelpTopic(name) C.helpWant = name; if C.Refresh then C.Refresh() end end
