# Kina 3.0.0

This one is mostly the widget. I rebuilt it to take up less of the screen and still show everything I look at.

- **Rebuilt widget:** a small square with gold per hour, what you looted and the clock. In a group, YOU and PARTY side by side.
- **Four sizes, one arrow:** full, compact, numbers only, or a thin bar for the edge of your screen.
- **Plan a batch, run a batch (BETA):** + To craft lists every material and the order to make it in. The Shopping list buys what you're short of, up to the price you set. Auto works through it with you and shows the profit so far.
- **Shift-click adds the price (BETA):** link an item in chat and its auction price goes with it. Gear with a random bonus gets the price of its exact roll.
- **Dungeon runs (BETA):** every run timed from the door, with what it made and the entries you have left this hour.
- **Pickpocket Goal (BETA):** pick what you're after and Kina marks the mobs that carry it.
- **Ore and herbs on your minimap:** every spawn point, and you choose which ones show.
- **Craft cooldowns (BETA):** every character's cooldowns in one list. The clock on the widget turns green when one is ready.
- **Cosmetics screen:** try on every ring, skin, title and pet before you've earned it. Two new window skins: Evergreen and First Frost.

# Kina 2.5.54

- **Kina Gathering Nodes:** choose which herbs and ores show on your minimap, from Settings > Gathering, two small new buttons on the widget's side, or /kina gather. Herbs and ores each have their own list, in every skin.
  - **Auto: level** (the default) shows only what can still raise your skill, up to your skill, and moves with you as you level. At max skill it hands over to your own picks.
  - **Auto: price** shows the ten most valuable nodes you can gather.
  - **Manual** shows only what you tick.
- Every herb and ore shows its price (AH or vendor, whichever pays more) and its skill, coloured by skill-up chance. Sort by skill or by price.
- Click a herb or ore for its price chart, the top 3 recipes by profit and by sale price that use it, and the zones with the most spots.
- The minimap setting is now called "Kina Gathering nodes on minimap", and one switch turns both herbs and ores on.
- Herb and ore prices are kept fresh from the Kina network, right after your bag items and your recipes.

# Kina 2.5.53

- **Scarlet track rebuilt.** Every WoW Forever pet is now weighted by how it's earned: vendor pets ×1, crafted pets and holiday gifts ×2, tradeable drops ×3 to ×6 (rarer is more), Black Market pets ×3, quest pets ×8, reputation and Legacy pets ×10, and the bind-on-pickup rare-spawn pets ×20. Pets bought with real money still show in your list but count ×0. Level 5 now takes about 15 cheap vendor pets; level 10 takes most vendor pets, the quest pets and a couple of drops.
- Your Scarlet track level, titles, rings and skins are recounted on the new weights: if the new count puts you below a cosmetic's level, it waits until you reach that level again.
- Pets your Pet Journal names differently (like "Bombay" for "Bombay Cat") no longer count twice, and renaming a pet doesn't count it again.
- Pet XP never resets and keeps adding up past level 10. Next season's levels will be set from how far Kina players got this season.
- **Season cosmetics:** a season's titles, skins and rings can only be earned during that season. What you reach is yours forever; what you haven't reached when the season ends is gone for good.
- **Scarlet fanfare:** reaching a new Scarlet track level plays a fanfare in the Scarlet look. Type /kina fanfare to see it.
- The Pets tab says how to get every quest, reputation, rare-spawn and Black Market pet.
- **Scarlet Obsession skin:** the roses on the window borders, headers, tabs, buttons and tiles now match the roses on the profile ring, on a rose vine with real leaves.
- **Scarlet Obsession ring:** the animation runs at half speed, and the necklace's emeralds glint after the last flash.
- The Kina logo now shows at the start of your own chat lines too.

# Kina 2.5.52

- **Skins:** choosing **Use skin** now offers to reload right away, so the skin goes on every Kina window straight away.
- **Rings for everyone:** other Kina players now see the ring you chose on your portrait, on their widget and on your profile.
- **Pets on the Leaderboard** come through for everyone you meet on the Kina network.
- **Hot mob tooltips:** hover a hot mob and the top right of its tooltip shows its Kina logo (grey until it lights up for you, on fire after) and your card kills toward the next level, like 14/30 or 31/100.
- Darker, higher-contrast backgrounds for the Scarlet Rose and Scarlet Obsession skins (Scarlet Obsession darker and calmer still, so text reads easily).
- **Clean lines between rows** on the Ledger and every other table, with a clearer stripe on every other row.
- **Gathering map:** no more ore and herb spots inside capital cities. When you gather a node that isn't on Kina's map, Kina learns its spot and shares it with the Kina players online; a spot someone else found shows once a second player has gathered there too, so nobody can put fake spots on your map. Only nodes your skill can gather are shown, and Grave Moss spots now show too.
- Settings has new **Professions** and **Gathering** sections: profession-window prices, the Create All timer, the minimap ore and herb spots and the sparkles can all be switched on or off.
- Settings fits any text size: rows grow with the text, long labels wrap instead of being cut off, and at large sizes the page flows into fewer columns. The page waits until you let go of the slider (and until combat ends) before it lays itself out again.
- Level-up lines in chat never repeat a level you already reached this season.

# Kina 2.5.51

**New: the Pets track**
- Kina > You > **Pets** lists every companion pet, where it comes from (vendor, craft, drop) and what it's worth to your Pets track. Click one for how to get it.
- Every pet in your Pet Journal counts, promotions and collector's editions included. Rarer pets give more Pets XP.
- 10 levels, each giving **+1% to all Renown you earn**, and 10 new titles. Titles stay yours forever: pick yours from **Cosmetics** on your profile.
- Learning a new pet gets a short "Added to collection" celebration.
- Mobs that can drop a pet show a pet badge over their nameplate.
- Choose a pet to stand under your title on your profile.

**New: Scarlet Rose and Scarlet Obsession**
- Two window skins and animated portrait rings, unlocked at Pets level 5 and 10.
- **Scarlet Rose:** crimson and gold scrollwork; neon light runs from the rose down the long swirls and ends in a flash.
- **Scarlet Obsession:** roses, gold thorns, a red koru band that pulses like a heartbeat, and a carved necklace with greenstone drops.
- Try any skin or ring before you earn it. Skins and rings are used separately, so any skin goes with any ring.

**Profession windows: prices always fresh**
- Prices for everything your recipes make and use are kept fresh all the time, window open or not.
- "No price yet" is gone: an item that isn't listed right now shows the last price seen, marked "last seen" (and a ~ before its profit). Only an item never seen on any auction house says "Never listed".
- Random-bonus greens are valued at their own suffix's price.
- No gold-per-hour estimates on crafting anywhere: an hour of crafting isn't an hour of selling.

**Ledger**
- Crafts page: a profit/loss line for crafted items over today, 7 days, 30 days or all time.
- Items you posted that left without a sale Kina saw are shown apart and not counted.
- Farms view: what you farmed, and what your whole party farmed together.

**Leaderboard**
- Players drop off after 7 days without being seen on the Kina network.
- New **Pets** column: click it to rank everyone by pets.
- The titles players choose show on the board.

**Gathering (BETA)**
- Ore and herb spawn spots on your minimap, with what each node is worth and its rare drops. Near you, a spot turns into a ring in the ore's colour so the game's tracking dot shows inside it.
- Ore and herbs you can gather within 30 yards sparkle in the world. Settings > Sparkles on ore and herbs.

**And**
- Kina posts a line in chat when you reach a new Renown rank, a season track levels up, or you unlock a title, skin or ring (Settings > Sound).
- Fixed an error that could appear on some profession windows.

# Kina 2.5.27

**Crafts page: gold an hour**
- Ledger > Crafts has a new **Gold/hr** column: your real profit per hour of crafting each item, counting the parts you craft for it, timed on your own crafts. Sort by it to find your fastest money.
- Sorting the Crafts page by any column keeps every batch under its own item.

**Auction sales you can trust**
- Auction sales are now counted correctly, so Ledger > Crafts shows how many you really sold and what you made on them.
- Sales collected with Open All are recorded too.
- Sales you'd already collected are repaired once after you update.

**Vendor prices you can trust**
- Kina now knows Forever's real vendor price for every item a profession makes, hotfixes included, without anyone having to sell one first.
- A vendor price Kina can't confirm is marked "unconfirmed" and never drives a verdict.
- When something on the auction house is listed below what a vendor pays, the profession window tells you to buy it and vendor it.

**What a craft makes**
- Recipes that make a random number of items now learn your real average, and cost and craft time are shown for each item made.
- Your crafting record counts everything each craft makes (200 Thorium Shells per craft, not 1).

# Kina 2.5.24

**Craft for gold an hour**
- Each recipe that makes money shows its profit and the gold an hour of crafting it: **+13s 70c · 10g/hr**.
- The recipe details show how long one takes, with the parts you craft yourself, and the gold an hour if you buy those parts instead.
- Kina starts from the game's craft times and switches to your own once it has timed a couple of your crafts.

**New: Create All timer**
- Craft a batch and a timer pops up: time left, how many are made, when it'll be done and what the batch is worth when sold. Its fuse burns down toward the item, in your profession's colours.
- Drag it anywhere; it closes itself when the batch ends. Settings > Create All timer.

**Profession windows**
- One grey **Loss** tag for anything that loses money to craft and sell. "Buy it" stays in the recipe details for when you want one yourself.
- The Kina logo now marks Kina's lines on profession windows, the price graph, the Create All timer and the tour cards.
- Closing a profession window now ends its Kina Tour.

**Crafting ideas**
- Crafting ideas in tooltips now use real craft times when working out how many you can make in an hour.

**What's New**
- A short tour of the new profession features shows once after you update.

# Kina 2.5.22

**New: Kina Tour on profession windows**
- Press **Kina Tour** at the top right of any profession window for a walk through Kina's prices on the recipe you have selected: the recipe list tags, each reagent's price and where it comes from, the cost to make, the Sell line and its colours, the price graph, the verdict, how long to list, your own crafting record, and a step-by-step playbook for crafting for gold.

**Profession windows**
- Prices no longer vanish while you scroll the recipe list, and recipes you've just learned get priced right away.
- The recipe list updates smoothly as you click through.
- Every recipe line uses one format: green **+profit** after the AH's cut, red **Buy** when buying it ready is cheaper, grey for a loss or no price yet.
- The recipe details are tidied into aligned columns and fit above the Create buttons. Long lines wrap instead of being cut off.
- The Sell line shows the current auction price, coloured by its move over the last day: green for steady, yellow for over 15%, red for over 50%.
- Recipes named after their item (for example "Goblin Rocket Fuel Recipe") now get prices.
- Recipes that make a variable number of items now count the average.

**New: price graphs**
- Click a recipe's title, a reagent or a price to open its price graph, with Hour, Day and Week views and up to 90 days of history.

**New: craft batches**
- Ledger > Crafts tracks each batch you craft: what each one cost, what sold, deposits lost on unsold listings, and whether to keep making it.
- Kina recommends a listing length (2h, 8h or 24h) from how fast the item sells and how often it's undercut.
- "Craft it" turns yellow when the profit wouldn't cover a few failed listings. You set how many in Settings; the default is 5.

**Auction prices you can trust**
- Tooltips always show the real cheapest listing. When Kina values an item differently, a note under the price says so and why (a bait listing skipped, or too few listed). The average of the cheapest 20 is a separate line at the bottom.
- Items with only a few listed are priced from their usual price, instead of showing a false loss against the vendor.
- Kina now records your auction sales and expired auctions from the mailbox. Before this, sales were never recorded.
- Your own relisted auctions no longer count as items selling.
- Booty Bay prices are only used from a recent scan, and a few odd high listings can't inflate them.
- New per-character switch: "Booty Bay prices on this character", for characters that won't be going there.

**Discoveries**
- Crafting and trade ideas now use current prices and only show ideas that check out against real sales.

**Hot mobs**
- The hot mobs notice attaches under the Kina widget, or can be dragged anywhere when the widget is hidden.
- Mobs down to 3 levels below you now make the hot list.
- The hot badge on nameplates only shows on mobs near your level.

**Farming**
- New option: post a farm start message to group chat, alongside the end-of-farm stats.

**Feedback**
- Replies to your feedback now show on all your PCs through Kina Sync.
- Feedback threads can be marked resolved. Resolved threads move to the bottom and hide until you press Show resolved. A new message reopens a thread.

**Settings**
- Long setting names wrap onto two lines, and hovering any setting shows its full text.
- Newer settings that are still changing are marked **(BETA)**.

**Removed**
- The Transport tab is gone for now while it's reworked.

# Kina 2.5.0

**Kina network: faster, deeper, safer prices**
- Your bags stay fresh: every few minutes Kina asks the network for newer prices of what you're carrying, and hovering an item with a price over 10 minutes old asks for it first. Any Kina with a newer scan answers within seconds, and the newest price wins.
- Shared scans now carry the cheapest three price levels of everything that sells, not just the cheapest listing.
- A new price over 3x away from the last one, from a single Kina, waits as "unconfirmed" until a second Kina's scan agrees. Real swings arrive one scan later; one tampered copy can't set a price.
- /kina net has a dashboard: prices from other Kinas this session, how many of your fresh prices came from the network, requests you answered, Kinas sharing now, and the last hour.

**Group farms: coming and going**
- Commendations wait for the player who earned them: given while they're offline, they arrive (and count toward that farm's Renown) as soon as they're back online, anywhere on the realm.
- Left the group mid-farm, or logged back on after the group broke up? Ten minutes on, your part of the farm ends at the moment you left and is scored for your time in it. Back within ten minutes: you carry on.
- A farm that ended while you were offline shows its summary a few seconds after you log back on.

**What's New is back**
- A short tour of everything since 2.2 opens shortly after you log in.

**Privacy**
- Scans from other players no longer show their names anywhere ("7179 items from a Kina user").
- New setting: Leaderboard name. Show each character as itself (as before), pick one character to show (your other characters, guild and "same account" list stay private), or hide yourself from the Leaderboard entirely.

**Profession prices: the cheapest path**
- A reagent you can craft is priced both ways (buy it, or craft it from its own materials) and the cheaper one is used for the cost to make.
- Each recipe says whether you know its blueprint. Click [blueprint] for where to get it: trainer, vendor (with location), the auction houses, or a drop or quest, plus the fastest way there and a Start route button.
- Profession prices find the profession window more reliably and say so in chat if something goes wrong. New: /kina craftcheck.

**Fastest route, everywhere**
- Every Kina route (farms, dungeons, discoveries, blueprints) takes the quickest way: walking or riding, the flight points this character has, your hearthstone when it's ready, and boats, zeppelins and trams.
- Chat lists the steps; the arrow takes you through them one at a time.
- Open any flight master once so Kina knows your flight points. Flight times become exact as you fly them.
- A route picks up where it was after a /reload.
- The blueprint box routes you to whichever trainer or vendor is quickest to reach.

# Kina 2.4.2

**Prices on every profession window**
- Beside each reagent: its cheapest price and where (your faction's AH, Booty Bay/Gadgetzan's AH, or a vendor).
- Under the reagents: the cost to make one, where the finished item sells and what you keep, and what buying it ready costs.
- On each recipe line: green "Sell AH 23c (20c)" is the profit over the cost to make, before and after the AH's cut and deposits; red "Buy AH 23c" means buying it ready saves that much over crafting it.
- Updates with every scan. Settings: "Prices on profession windows".

**Crafting on the Farms page**
- Crafts you know show up when they beat your best hot mob: vendor crafts at how fast you can craft them, AH crafts only as many as really sell.

**Streak counts logins**
- Every day you log in counts, on either PC. Away more than 24 hours: halved. More than 48 hours: gone. Two days in a row at half brings it back.
- Your streak is rebuilt once from your saved farms if that gives a longer one.

**Also**
- What's New is back: a short tour of everything since 2.2, shortly after you log in.
- Cards: old cards from earlier, looser Hot Farms lists that you never killed while hot are cleared once.
- The Kina prices window has Kina's iron frame.

# Kina 2.4.1

- Help explains the new "Kina scans the auction house" setting.

# Kina 2.4.0

**Discoveries are worked out live**
- Every crafting and vendor discovery on the Farms tab is checked against your current auction prices each time you look. One that stopped making money drops off the list.
- Each row shows what one craft or one item makes and how many sell a day.

**Hot Farms: only the outliers**
- Hot Farms lists only HOT mobs (best in their zone by a wide margin, or a drop that's spiking) and kill-on-sight mobs. No more fillers: a level range with nothing that stands out shows nothing. The Farms tab still has the best for your level.

**Auction house scans**
- Chat says which addon is scanning: "Crafter's Journal is scanning the auction house: Kina is reading the same scan."
- With Crafter's Journal, ForeverForge's auction module or Auctionator installed, Kina takes a back seat: one scan per click, no repeats, and it reads every scan they make.
- New setting: "Kina scans the auction house". Off, Kina never asks for a scan of its own.
- Sales speed no longer counts listings that were about to expire as sales (ammo and other churn read as huge demand).
- New warning: "one seller has 90% of the 100 listed: they set the price".
- Kina reads scans more gently (a quarter of each frame), so the game doesn't stutter when several addons read the same scan.

**Cards**
- Mob models load reliably: cards reload their mob when shown again, retry while the game fetches a model, and start each mob with a fresh camera.
- Cards you haven't earned show a dark silhouette instead of the full mob.
- A mob whose level isn't known shows "Lvl ?" instead of "Lvl 1".

**Two PCs**
- Your streak now joins up across both PCs instead of the newest PC's streak winning.

# Kina 2.3.0

**Play on two PCs**
- Kina now carries your progress between your PCs: Renown and the rest of your season, your streak, farm history, cards, the commendations you gave and the items you keep.
- Automatic: install the free **Kina Sync** program on both PCs (on Kina's GitHub page, under Releases) and pick a cloud folder both already sync (Google Drive, OneDrive or Dropbox). It starts with Windows and, while WoW is closed, carries each PC's copy to the other. At your next login Kina merges it and tells you what came over.
- By hand: `/kina export` on the PC you just played, copy the code; `/kina import` on the other PC and paste it.
- Safe by design: a merge only ever raises numbers and adds what's missing, nothing is deleted, damaged or edited copies are skipped, and `/kina sync undo` puts back what you had. `/kina sync` shows what Kina sees.
- Kina's download now has a second small folder, **Kina_Sync**: keep it next to Kina.
- Don't point both PCs' WoW folders at one shared cloud folder: whichever saves last overwrites the other. Help > Two PCs explains.

# Kina 2.2.3

**Search works on every page**
- The search box now works on Cards, Help, Settings, Commendations, Farm stats, Debts and Collections, not just the plain lists.
- Cards: find mobs by name, zone, level or rarity. Help: only the topics that mention what you typed. Settings: fades what doesn't match and jumps to the first option that does.
- When nothing matches, the page says so. Each tab remembers its own search. Your character sheet has nothing to search, so the box hides there.

**Details panel**
- Long pages scroll instead of running under the buttons, wrapped lines keep their indent, and the price chart scrolls with the text.

**More honest numbers**
- Gold per hour: when a mob drops more of an item than the auction house buys in an hour, the extra counts at the vendor price, and the page says so.
- Shared AH prices come from the freshest scan on the realm. A scan wildly out of line with everyone else's is still ignored.
- Fixed: cheap vendor items with joke AH listings (one Rhapsody Malt counted as a 155g loss) could turn your gold per hour negative. Kina never values an item above what a merchant with unlimited stock sells it for.

**Renown never goes down**
- A lower Renown report from an older saved copy (two PCs, a restored backup) no longer replaces the higher one on anyone's leaderboard, and your Kina takes your higher numbers back when the network has them.
- Fixed: a profile opened from the leaderboard showed ring I next to a higher title. The ring now shows the rank of the Renown shown.

**Auto-sell: only junk and gear**
- Auto-sell now sells only grey junk your junk seller left behind and unbound weapons and armor the vendor pays clearly more for. Materials, anything a quest asks for, quest items and soulbound gear are never sold.

**Feedback**
- The conversation stays where you scrolled; it only jumps to the newest message when one arrives.
- Messages are labelled with the sender's name; only the developer is called the developer.

# Kina 2.2.2

**Fixes**
- Feedback: a long conversation now scrolls in its own area above the reply box instead of running underneath it, and opens at the newest message.
- Feedback: thread names stay inside their buttons (hover for the full first line), and the top line no longer hides under the Mute and Ban buttons.
- Feedback: messages that arrive out of order now read in the order they were written.
- Unread feedback makes the glow around the Kina logo pulse red; click the logo to read it.
- Hot mob cards: gold earned and best drop now fit inside the card as two centered lines.

# Kina 2.2.1

**Fixes from QA of 2.2.0**
- Fixed: /kina stop stops your farm again (2.2.0 sent it to the route arrow instead).
- Auto-sell never sells consumables (food, potions, scrolls), ammo, bags, recipes or reagents, even when the vendor pays a copper more.
- Kina Route uses WoW Forever's own dungeon entrance list: every new Forever dungeon and wing, and corrected Ragefire Chasm and Stockade entrances.
- Kina Discoveries only list things that really sell (measured sales, nothing Bind on Pickup) and size each batch to what sells in a day. A few 2.2.0 entries overstated their gold.
- Less network chatter: who's on which account and guild is shared every 30 minutes instead of every 5 (about 40% less traffic per Kina), leaving more room for prices and mob data.

# Kina 2.2.0

**The Farms tab**
- New tab: where you make the most gold an hour right now. Every priced mob from your level down to 6 below, ranked by gold an hour: its coin and drops, the greens it drops, and the ore and herbs that spawn around its camp, at your own measured pace (or other Kina players' pace until you have your own). The Gathering, Skinning, Elites and Dungeons toggles work here too.
- Kina Discoveries: farms that take more than killing (vendor to AH flips, crafts you can make for profit, the two auction houses), with their steps and what you need. Kina finds some in your own scans too.
- Crowd: counts Kina players killing that mob right now. Each Kina says so with one tiny note every 10 minutes while it farms, at the lowest priority on the Kina channel.

**Kina Route**
- Right-click a farm, or press Start route on its page: an arrow points the way, with yards and time to go, and a dotted line on the minimap leads there. Dungeon mobs take you to the dungeon's entrance.
- It ends when you arrive, when you walk into the dungeon, when you click its X or right-click it, with /kina route stop, or when you start another. Shift-drag to move it.

**Auto-sell (off by default)**
- Settings > "Auto-sell vendor items": at a merchant, Kina sells what the vendor pays clearly more for (15%) than your AH, Booty Bay's or disenchanting. It needs AH prices under a day old and an AH price for the item.
- Works alongside junk sellers: Kina never sells grey items, and waits until your junk addon is done, so its items land on top of the Buyback tab. 12 at most on its own, so every one can be bought back; when more are left, "Sell all" and "Sell another 12" buttons pop up. Chat lists what sold.
- Never sells gear, quest items, materials for your recipes, tracked items, or anything you keep (/kina keep and shift-click the item). Items it would sell say so in their tooltip.
- If WoW Forever doesn't let addons sell on their own, a "Sell N (Kina)" button appears on the merchant window instead.

**Hot mob cards**
- New: every mob that's ever been on Hot Farms has a card (You > Cards). Earn it with 30 kills made while the mob is hot, then climb Common, Uncommon (100), Rare (250), Epic (500) and Legendary (1,000).
- Each card shows the mob's live 3D model, with the rarity's ring art as its border. Sort by rarity, level, kills, name or zone, and click a card for its Hot Farms details.
- Anyone can see your cards on your profile (Profile > Cards).

**Hot Farms**
- A mob's page now works out an hour there properly: your real pace on that mob (from the time between your kills), or other Kina players' pace, capped by how many spawn there and shared with other Kina players farming it; plus greens it drops and the herbs and ore around it you can gather. It says whether that's measured or estimated.
- Gold per kill in green beside the Kina logo above every Hot Farms mob's nameplate.
- Mobs in your current zone are white; the rest are grey.
- Every mob on the list now gets the Kina logo on its nameplate, not only the HOT ones.
- Fixed: the Dungeons, Elites and Skinning buttons cut off their text.

**Leaderboard and profiles**
- Fresher numbers: Kinas share them twice as often (every 5 minutes), the newest first, and right after a farm ends. Opening the Leaderboard asks every Kina online for its latest.
- One row per account: alts are grouped, with "+2" for other characters (hover to see them).
- New Guild column, and search finds alts and guilds.
- Profiles list the account's characters and their guild.

**Crafting**
- New: hover a material and Kina tells you when a recipe you know turns it into clearly more money than selling the materials ("Or craft: Repair Bot, +3g 20s"). It only speaks up when the margin is at least 3s and 30%, and the product sells at least 3 a day. Toggle: Settings > "Crafting ideas in tooltips".

**Farms**
- Removed the "Price the loot" popup at the end of a group farm. It was left over from debts: nobody owes anything now, so a farm keeps the prices it has.

**Other**
- Fixed: vendor flips no longer list gear. A merchant's plain Giant Mace looked like a 104g flip because the AH's random-enchant ones share its item number.
- The Kina theme at the end of a farm now plays its final big note instead of fading out just before it.
- The party message and update links point to Kina's new CurseForge page: curseforge.com/wow/addons/kina-gph-hot-mobs-widget

**Feedback**
- Fixed: feedback never arrived from players on a different realm than the developer. Messages to one character don't cross realms on Forever; feedback now travels on the Kina network instead.
- Fixed: notes waiting for the network channel no longer hold up everything else Kina sends.
- Feedback no longer needs you and the developer online at the same time, or to ever meet: other Kinas on the network carry your message (and the answer) until it's delivered, then drop their copy.
- When the developer is in your group, it also goes straight through the group.
- Each message says exactly where it is: waiting for the developer, sent and waiting to be confirmed, or delivered.
- New: /kina feedback check explains why something is waiting.

# Kina 2.1.13

**Hot Farms**
- The burning Kina logo now replaces the HOT, kill and best text on every row, next to the mob's name. It's grey and still until you have 30 kills of that mob, then it lights up and animates.
- While the Hot Farms tab is open, the logo burns above the KINA plate and next to the Hot Farms tab.
- New **Skinning** toggle next to Dungeons and Elites. With it on, a mob's value includes its skins: your own skinning records once you have 5, otherwise an estimate for beasts. It's on by default if you have Skinning.
- Price streaks now say "today" instead of "this week" and update with every AH scan.
- Easier to read: item drops are light blue, the "why" text is shorter so it fits on its row, and long lines on a mob's page wrap instead of ending in "...".
- A mob's page explains its market in plain words ("sells fast: under 4 hours' sales listed") and how many kills until its logo lights up. Fixed: it said "lit" at 0 kills.

**Prices**
- Tooltips show the exact auction price, the same as Auctionator. A grey line underneath shows what you keep after the AH cut.
- Best looks at the whole stack. When the market already has more than a day's sales listed and the vendor pays nearly as much, Best says Vendor and explains why.
- **Lockboxes:** the tooltip shows the average value inside, the Lockpicking skill needed, and a fair tip for the rogue (10% of the average). Best says "Open it" when the contents are worth more than the box.
- Kina Prices has a new **Cross-faction** column next to your faction's price, with the cheaper house in green. Click an item to compare both houses, including what you keep after each house's cut.
- Fixed: Booty Bay and Gadgetzan scans were filed as your faction's prices. Kina now recognizes the cross-faction auction houses, and it says in chat which house you're scanning when you open the AH.

**Partners**
- Picking a new partner while you have one now shows a big flashing red warning first: "This will end your partnership with [name]."
- Fixed: a bond could reset after an accidental partner switch.

**Feedback**
- Feedback sent from Kina reaches the developer right away when they're online. If the Kina network can't connect you, it still goes through while you're grouped with the developer.
- When a message arrives for the developer, a red bubble with the unread count shows on the developer portrait, and a sound plays.

**Out-of-date Kina**
- An out-of-date Kina still records your XP and Renown, and credits all of it once you update.
- The out-of-date notice shows your version and the newest version.

**Other**
- New: a small Kina logo starts the chat messages of players who run Kina, in say, guild, party, raid, whispers and channels. Settings > "Kina logo in chat" turns it off.
- `/k` opens Kina.
- The widget no longer overlaps when your whole party is in the farm.
- The help topic list scrolls instead of running off the window.
- The tour is updated, including how to minimize the widget and the Hot Farms changes.
- Fixed: a flood of Lua errors from nameplates on some setups.
- Fixed: a Lua error when clicking the trade window's money boxes.

# Kina 2.1.9

**Hot Farms**
- Every level now has something to farm. When no mob stands out as HOT, Hot Farms lists the 3 best mobs for each level, tagged "best."
- New **Dungeons** and **Elites** toggles at the top of Hot Farms. Both are off by default, so dungeon bosses and elites no longer crowd the list. Turn them on to see those mobs, tagged "(dungeon)" or "(elite)." The nameplate logo follows the same toggles.
- Fixed: the game hitched every few minutes while the hot list rebuilt. The list now rebuilds once, right after an AH scan completes, and once during the loading screen. It never rebuilds while you're out in the world.
- Fixed: the hot logo flickered on and off when you hovered a mob with some nameplate add-ons.
- Mobs with no name or zone in the data are no longer listed.

**Group farms**
- Fixed: if the farm leader logged off or left the group without stopping the farm, nobody else could stop it. Stop farm now always works. If the leader can't be reached, you leave the farm on your own, and your split uses the farm log as your Kina has it.
- Fixed: a group farm that ended while everyone was offline showed a false gold per hour after login, like 2g in "0 min" becoming 9,222g an hour. It now keeps its real length. Farms already saved with this bug are repaired the next time you log in.
- The widget shows "--" instead of a gold per hour for a farm under a minute.

**Other**
- Search forgives small typos: "warg" finds Twilight Worg, and "jagaur" finds Swamp Jaguar.
- Fixed: text overlapped on the Farm Complete window. The bonus line now lists only the bonuses you got and fits in two lines.
- Wording: "Kina level" is now "Renown" everywhere, and the tour and season guide no longer mention standing rings, which were removed in 2.0.

# Kina 2.1.4

- Fixed: since Nov 20 WoW Forever reports a blank realm name, which split your Kina data and showed 0 Renown. Kina now finds your realm and folds that data back in.
- Group farms: leave the group, reload or disconnect mid-farm and you stay in it. Catching up after a rejoin takes seconds, the SYNCING chip only shows when you're really behind, and every loot counts exactly once.
- Two auction houses: Booty Bay is scanned and priced separately. Prices has a My bags tab (sell to the Alliance or Booty Bay AH, post at the live lowest price) and a Transport tab for items worth carrying between them.
- Hot mobs: far more mobs, levels 25 to 60. Drops count at 8%+ (recipes at 2%+, or 1.5%+ when worth 10g or more), shown as "drop chance", with why a mob is hot.
- Kina players share what drops from what, so drop chances keep improving.
- Profile: full names with surnames, one gold per hour (your share on your best farm), hours farmed, bonus breakdown, profession income per session.
- New: Leaderboard of every Kina player seen this season.
- /kp opens Kina prices. Widget opacity setting. The main window resizes from its edges.
- The commend prompt opens with the farm-complete window. Your daily streak now carries across seasons.

# Kina 2.0.8

Kina 2.0: farming with other Kinas now earns Renown, Kina XP and a whole season of cosmetics.

- New: Renown and Kina XP, earned by farming with at least one other Kina. Ten ranks, from the Wanderer to the Everlasting. Everyone in the farm gets credit for the whole group's loot.
- Bonuses that stack: party, daily streak, campfire, season track levels, and +10% for every commendation you receive.
- Hot Farms, live: the list rebuilds near your level from live AH prices and Kina players' kills. A drop selling at 1.5x its usual price makes its mob HOT while the streak lasts.
- Every hot mob's page explains why: worth per kill, gold per hour at your own pace, whether it still gives you XP, how full the market is, and how sure Kina is. Gold per kill always shows; the logo still lights up at 30 of your kills.
- New: Gathering on Hot Farms: every Mining and Herbalism node you can gather, what each gather gives ("Iron Ore: 300%" = 3 a node) and what it's worth, with HOT when a material spikes.
- Skins count toward a mob's value once your Skinning is high enough.
- New: Prices, anywhere: an auction house browser that works away from the AH, with Blizzard's own categories (/kina prices).
- New: account net worth on the You page: every character's gold plus unsoulbound bags and bank.
- Prices: a busy market (20+ listed) is valued at today's price, so a material that jumps counts the day it happens.
- AH scans: prices are ready the moment the book is read; item names finish loading in the background.
- Scans shared with your group arrive up to 8 times faster.
- The widget: two big boxes (Net looted and XP / hour), a compact mode, and a party strip you can hide or resize. It scales down to 40%.
- Kina network: a busy channel no longer cuts you off (backup channels and relays), and add-on messages are registered so every Kina hears every other.
- Party post fixed: with no other Kina in the group, the 15-minute post shows your own gold per hour.
- Debts, Oathbreaker and the negative tiers are gone. A thumbs down never costs anything.

# Kina 1.0.9

- Kina network fixed: scans now reach every Kina, on every realm and layer.
- Kinas say hello every 5 minutes, so a newer scan reaches people who logged in later.
- Your scan plus one other Kina is enough for a shared price.
- Kina keeps trying to join the network until it's in, and holds messages until then.
- The scan bar shows when prices come from the Kina network.
- Network log: full names, versions and who's online, with correct labels.
- Debts are gone: splits now just show each player's fair share. Nobody owes anybody.

# Kina 1.0.8

- Fix: walking into a dungeon mid-farm now ends the old farm properly (split, commendations) before the new one starts.
- Fix: your partner gets into the new dungeon farm.
- New: Network log (/kina net or Settings): what Kina sends and receives, and who it's talking to.
- Fix: What's new, Feedback and other windows open on top of Kina, not behind it.
- Fix: the progress bars on Season 1 Cosmetics fill.
- Fix: buttons no longer overlap the scan bar or each other.
- Help: new Hot mobs and AH prices topics; What Kina is rewritten.
- Fix: "you were in different zones" only counts the people in the farm, not the whole group.
- AH scans shared by any Kina on the realm count toward "no new scan needed".
- The farm roster says "Cancel farm" until someone else has joined.
- Settings cleaned up: sharing switches together, fewer redundant buttons.
- Season 1 Cosmetics: a glowing menu button, a new Legendary crest glow, clearer crest levels.

# Kina 1.0.7

- New: AH prices from every Kina on the realm, not just your guild.
- A network price only counts where several Kinas agree; one bad scan can't move it.
- New: Settings switch "Share AH prices with every Kina".
- Network prices are packed small and sent once to everyone: a full scan in about 2 minutes.
- New: "Update available" on the widget (or a window) when a newer Kina is out.
- New: a Feedback button on the bottom bar of every tab, with a green dot when the developer is online.
- The Kina button pulses green when a feedback answer is waiting.
- Group farms: nobody is put in a farm without clicking Join.
- New: a farm roster shows who's in, who said no and who hasn't answered.
- Said no to the group's farm? You can't start your own until it ends.
- Anyone in the farm can end it for everyone.
- Scan bar: shows whose scan is coming in, how far along, and about how long is left.

# Kina 1.0.6

- New: hot mobs for everyone: a grey logo that lights up for you at 30 of your kills.
- A lit hot mob shows your own gold per kill on its nameplate.
- New: Hot Farms > Archive keeps hot mobs taken off the list, with what they gave you.
- New: a "developer online" badge; click it to send feedback and get a notice when answered.
- New: Help > Feedback (or /kina feedback).
- New: controller support in Kina's windows (D-pad, A, B, X, Y, LB / RB).
- New: key bindings for Kina, Start / stop farm, Scan AH, Hot Farms and a hot mob waypoint.
- New: Window size buttons in Settings.
- New: /kina pad checks controller support.

# Kina 1.0.5

- New: Hot Farms tab: the mobs worth the most per kill near your level, with a waypoint to their thickest spawn.
- New: hot mobs burn on their nameplates (grey until Kina users have 30 kills).
- New: a "hot mob nearby" line under your quest tracker while you quest (off switch in Settings).
- New: profiles show a player's record and Kina high score.
- New: Help > Season 1 Cosmetics, with your progress toward each unlock.
- New: a short "What's new" tour after big updates.
- Disputes pop up as Confirm / Decline on the other player's Kina, on any of their characters.
- Undelivered disputes travel through guildmates' Kinas or your mailbox.
- Guild data sharing updates every 2 minutes and catches up at login.
- Pages scale with the window size.
- Fix: disputes did nothing when the other player had sharing off.
- Fix: mailing a player with a surname failed.
- Fix: scrollbars and the text-size slider can be dragged.
- Fix: TomTom waypoints now pin on the minimap and world map.
- Fix: profile Record line no longer says "asking their Kina..." forever.
- The Kina level and standing bars no longer have frames.
- The end-of-farm song ends at its first fade-out.

# Kina 1.0.4 (hotfix)

- Fix: "Kina has been blocked from an action only available to the Blizzard UI" when pressing Escape, opening Kina or closing other windows. Kina's questions now use its own dialog box instead of the game's popup.
- Fix: the Dispute button now shows on lapsed debts in Ledger > Collections.
- Disputes now work even when the other player's Kina has no record of that farm (it asks them).
- New: /kina blocked lists any action the game blocked, to help track down problems.

# Kina 1.0.3

- New: bond crest on your partner's portrait, Uncommon to Legendary with 1-5 gems (20 levels, +10.5% to +20%).
- The partner bond now grows with gold farmed together, scaled to your level (about 20 hours to max).
- New: Dispute a debt that was already paid or forgiven; the person owed can clear it.
- A lapsed debt that gets forgiven or cleared gives back the standing it took.
- New: farm-end line in party chat with time, gold/h, XP/h, kills, best drop and the split.
- The 15-minute chat line shows how many Kina users are in the group.
- Hover an item link in chat to see its tooltip.
- Late joiners only share loot from after they joined; members away 2+ minutes are out of the split until back.
- No AH scan question if anyone scanned in the last 15 minutes; a new farm counts as "skip" for the last one.
- Fix: forgiveness now always lands, even while a farm waits on the AH scan question.
- Fix: no more floating grey boxes at merchants with bag add-ons.
- Fix: Farms table columns no longer overlap.
- Fix: "Who showed you Kina?" only shows once.
- Fix: AH scans are shared with guild members again.
- Needs a full WoW restart once (new art).

# Kina 1.0.2

- Kina only ever exchanges its data with players who are online in your group or whose Kina just spoke to yours. No more "No player named..." lines.
- Group chat stats line: posts every 15 minutes on the dot, shows the same gold per hour as your widget, adds character XP per hour, kills and farm time. The CurseForge tail is gone.
- Fair rewards: paying and being paid earn the same Kina XP and standing, and owing several people no longer earns several times more.
- Ledger: farm details open with "Why you owe" and your biggest drops, plus the farm's top drops and who looted them.
- Item tooltips: a big VENDOR, AUCTION HOUSE or DISENCHANT call above the tooltip.
- At a merchant, bag items that shouldn't be vendored are greyed out (the game's own bags).
- New setting: "This character disenchants". Off means Kina never suggests disenchanting there.
- Widget: Net Looted and Net Gained (with quest reward gold), plus FPS and latency.
- Joining a group that already has a Kina farm running: your widget says so and Start becomes Join.
- Fix: items no merchant buys no longer show a vendor price; trade goods no longer show a disenchant value.
- Fix: paying or asking by mail no longer fails with "enter a character's full name".
- Fix: the Kina theme plays at the end of a farm again (on unless you turn it off).

# Kina 1.0.1

- Fix: closing "Who showed you Kina?" no longer brings it back every few minutes (/kina mentor reopens it).
- Fix: the mentor star reaches the mentor on any of their characters, not only the one they were picked on.

# Kina 1.0.0

- Kina is out of beta.
- Consumables are your own stat; they're no longer part of any split.
- The tour can't be clicked through to Kina's windows, and the data notice waits until it ends.
- The volume slider plays its sound once, after you let go.
- Your Kina Partner is a row in Your record (no more overlapping text).
- "/h" after the gold per hour on the widget.
- The farm stats line posts to party chat for any farm, not only shared ones.

# Kina 0.9.23 (beta)

- The widget shows your character's XP per hour, with kills underneath.
- XP tracking is safe in dungeons.
- The nameplate glow fades out softly instead of ending in a flat line.
- Dungeon safety: no part of Kina can flood errors or slow your game; a failing piece switches itself off.
- Party icons show who has Kina; click someone without it to share Kina in party chat.
- A copy box for Kina's link (/kina link).
- Kina's links now point to its CurseForge page.
- Test builds never freeze other players or announce an update they can't get.
- The Kina Founder laurel for the Kina team.
- New players pick who showed them Kina, with animated rings; that player earns the mentor star.

# Kina 0.9.20 (beta)

- Tracker only (Settings or /kina tracker): track your farms with no splits, debts or Kina XP; your group is told.
- Partners are account to account: any of your characters with any of theirs.
- The bond grows on whichever characters you play together.
- Kina remembers which characters belong to each Kina user.
- Fix: a farm stays with the character that started it; logging in on an alt no longer picks it up.
- The Try preview buttons are off by default.

# Kina 0.9.18 (beta)

- Kina Partners: +10% XP and standing on farms and payments together.
- Partner bonus grows +1% every 5 farms together, up to +20%.
- The partner popup is back: partnering takes both players.
- End a partnership from their profile or /kina partner end.

# Kina 0.9.17 (beta)

- Share Kina: posts the download link in party chat; the first sharer gets the install.
- Other players' profiles show their XP progress.
- Dishonoured portraits keep the moving 3D model, greyed out.
- Fix: "Only Kina" tooltips no longer show double on loot rolls.

# Kina 0.9.16 (beta)

- The widget wears the new nameplate too.
- Stronger banner gold across the interface: tabs, buttons, headings and text.

# Kina 0.9.15 (beta)

- New Kina coin logo and a new nameplate on the Kina window.
- The interface's gold and glows match the new logo.
- 3D portraits use the game's own portrait camera, framed on the face for every race.

# Kina 0.9.14 (beta)

- Solo farms run until you press Stop (time logged off doesn't count).
- No more "farming partner?" popup when a Kina user joins your group.

# Kina 0.9.13 (beta)

- Dishonour breaks your portrait: cracked, then shattered, then snapped in two.
- Kina level sits on a curved nameplate in your ring's colour.
- 3D portraits sit higher in the frame; an empty Ledger welcomes new players.
- Fixes: a long pause no longer ends the farm on resume; Pay pays whoever asked.

# Kina 0.9.12 (beta)

- Profile portraits show your character's live 3D model, sharp at full size.

# Kina 0.9.11 (beta)

- Each realm now has its own Kina profile. A new realm starts fresh; your old realm's profile is kept.

# Kina 0.9.10 (beta)

- Installs shared: new players name who told them about Kina; it counts toward the mentor star after their first 15-minute farm.
- The profile portrait sits lower, clear of the tabs.

# Kina 0.9.9 (beta)

- Fixed the flood of errors in dungeons.
- "Only Kina" item tooltips no longer flicker.
- New gem-set mentor stars to match the rings.

# Kina 0.9.1 (beta)

- Welcome tour on first install: every feature, lit up one at a time, with its rules. `/kina tour` replays it.
- New Help tab: how Kina works, every rule in plain words.
- Security: commendations, re-pricing, debt clocks and the out-of-date lock only accept messages from the right players; leaving out or disputing your own loot no longer lowers what you owe; a quick accept-and-cancel no longer counts as an offered payment; edited save files can't improve standing; wiped files keep a negative standing on that character.
- Kina remembers up to 100 other Kina users, plus anyone notable (negative standing, the Blacklisted mark, or a Kina level that went down).
- Standing is worked out at most every 30 seconds instead of constantly.
