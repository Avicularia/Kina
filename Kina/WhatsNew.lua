-- Kina




local _, C = ...
local W = {}
C.WhatsNew = W
W.AFTER = 90

local GOLD, GREY = "|cffffc54a", "|cff9d9d9d"
W.MAJOR = {
  { ver = "1.0.5", pages = {
    { "Hot Farms", "A new tab on the far left: the mobs worth far more per kill than anything else at their level. They burn on their nameplates (grey until Kina users have 30 kills of them). Click one for where it spawns and a waypoint to the thickest spot.", tab = "Hot Farms" },
    { "Hot mobs while you quest", "Following a guide? When a hot mob is close, a small line under your quest tracker says what it pays per kill, how far and which way, next to what your own last kills were worth. Click it for a waypoint. Never in combat, dungeons or cities; turn it off in Settings." },
    { "Records and high scores", "Profiles show a player's record (Renown, commendations) and their Kina high score, their best gold per hour farm. Click either one. Both players need Kina 1.0.5." },
    { "Season 1 Cosmetics", "Help > Season 1 Cosmetics: every ring, star and crest you can earn this season, what each takes, and how close you are. Each progress bar has Details with the exact rules.", help = "Season 1 Cosmetics" },
    { "A window that fits", "Make the Kina window bigger and its pages grow with it; smaller and they shrink to fit. Scrollbars can be dragged again." },
  } },
  { ver = "1.0.6", pages = {
    { "Hot mobs for everyone", "Hot mobs now show for every Kina user: a grey logo on their nameplates. Kill one 30 times and it lights up for you, with what it pays you per kill. Mobs that come off the hot list wait in Hot Farms > Archive with what they gave you.", tab = "Hot Farms" },
    { "Talk to the developer", "When the developer is online, their badge shows beside the Kina nameplate. Click it to send a bug, idea or request; you get a notice when they answer. If they're offline, it waits and sends when they're back." },
    { "Play Kina with a controller", "With gamepad mode on, Kina's windows work with the controller: D-pad moves, A presses, B goes back, X shows info, Y is right-click, LB / RB change tabs. Kina only takes the controller while its window is open and you're out of combat.", help = "Controller" },
    { "Key bindings", "Options > Key Bindings > Kina: open Kina, Start / stop farm, Scan the AH, Hot Farms and a waypoint to the nearest hot mob. Settings also has Window size buttons, so there's no corner to drag." },
  } },
  { ver = "1.0.7", pages = {
    { "AH prices from every Kina", "Kina now shares AH prices with every Kina user on the realm, not just your group or guild. A price only counts when several Kinas agree, so one bad scan can't move it. Turn it off in Settings." },
    { "Group farms ask first", "Nobody is put in a farm without clicking Join. Start shows everyone's answer: a green check, a red X or a yellow question mark. Said no? You can't start your own farm until the group's ends. Anyone in the farm can end it for everyone." },
    { "Feedback, front and center", "A Feedback button now sits on the bottom bar of every tab, and the Kina button pulses green when an answer is waiting." },
    { "Updates and scans", "When a newer Kina is out, the widget shows Update available. The scan bar now says whose AH scan is coming in, how far along it is and about how long is left." },
  } },
  { ver = "1.0.8", pages = {
    { "Dungeon farms fixed", "Walking into a dungeon mid-farm now ends the old farm properly (commendations too) before the new one starts, and your partners get into the new one." },
    { "See the Kina network", "Settings > Network log (or /kina net) shows what Kina sends and receives, who it's talking to and which AH scans came in." },
  } },
  { ver = "1.0.9", pages = {
    { "The Kina network works", "AH scans now reach every Kina on the realm, on every layer, including people who log in later. Your scan plus one other Kina is enough for a shared price. See it live: /kina net." },
  } },
  { ver = "2.0.0", pages = {
    { "Kina 2.0: Renown", "Farm with other Kinas to earn Renown: ten ranks from the Wanderer to the Everlasting, each a title in its quality color. Everyone in the farm gets credit for the whole group's loot." },
    { "Bonuses that stack", "Party, daily streak, campfire (Camp Benefits), your season track levels and +10% for every commendation all add up. Solo farms and quest gold don't count." },
    { "Your gold plate", "Your profile shows gold farmed under your portrait. Click it to switch to gold per hour." },
    { "Net worth", "Your You page shows your account's net worth: every character's gold plus the items in their bags and bank that aren't soulbound, at today's prices. Log in on each character (and open its bank once) to count it." },
    { "Commendations pay", "Each commendation adds 10% of that farm's Renown, and its toast shows how much. One that arrives before Kina has scored the farm waits for it." },
    { "Hot Farms, live", "The hot list now rebuilds from live prices near your level: a drop on a price streak (selling 1.5x its usual) makes a mob HOT. Gold per kill always shows, and a mob's page explains why: worth per kill, per hour at your pace, levelling fit, the market, and how sure Kina is. The logo and cards still light up with your own kills." },
    { "Gathering", "Hot Farms > Gathering lists every node your Mining or Herbalism can gather, each material per gather (Iron Ore: 300% = 3 a node) and what a gather is worth, with HOT when a material's price spikes." },
    { "Missed farms paid", "Farms from the 2.0 betas that never paid their Renown are scored again once, and paid." },
    { "Prices, anywhere", "The Prices button (bottom bar) or /kina prices opens an auction house browser that works away from the AH: search, level and rarity filters, categories, sortable columns, and each item's cheapest listings, from your last scan and other Kinas'. Research only." },
    { "Two big boxes", "The widget now shows Net looted (everything you gained: loot, coin and quests) and XP / hour in two big boxes, so it stays readable scaled right down (drag its corner; it now goes to 40%)." },
    { "A smaller widget", "The - button by the widget's X shrinks it to the rate, timer and four boxes (right-click it for Start, Pause, Log, Kina). The party portraits can be hidden or resized." },
    { "A stronger network", "When the Kina channel is too busy to let you in, Kina moves to a backup channel, and relays pass news between the channels, so every Kina still hears every other. /kina net shows which channel you're on." },
  } },
  { ver = "2.2.0", pages = {
    { "The Farms tab", "Where you make the most gold an hour right now: every priced mob from your level down to 6 below, ranked by mobs, greens and the ore and herbs around their camp, at your own measured pace. Below it, Kina Discoveries: vendor flips, crafts and more, with their steps." },
    { "Kina Route", "Right-click a farm, or press Start route on its page: an arrow points the way and a dotted line on the minimap leads there (to the entrance for a dungeon). It ends when you arrive, go in, right-click it or start another." },
    { "Hot mob cards", "Every mob that's been hot has a card under You > Cards. Kills while it's hot level it up: Common at 30, then Uncommon, Rare, Epic and Legendary at 1000. Others see your cards on your profile." },
    { "Accounts and guilds", "The Leaderboard now shows accounts and their guilds, and a profile lists the characters on that account." },
  } },


  { ver = "2.5.0", pages = {
    { "Prices on every profession", "Open any profession: each reagent shows its cheapest price and where to get it, and each recipe line says Sell AH (profit) or Buy AH (cheaper than crafting). Under the reagents: cost to make, where it sells best, and craft it or buy it.", help = "Professions" },
    { "The cheapest path", "A reagent you can craft is priced both ways and the cheaper one is used. Missing a blueprint? Click [blueprint] for where to get it, and Start route takes you there.", help = "Professions" },
    { "The fastest way anywhere", "Every Kina route now uses walking, the flight points this character has, your hearthstone when it's ready, and boats and zeppelins only when they're quicker. Open any flight master once so Kina knows your flight points." },
    { "Prices that keep up with you", "Kina keeps the prices of what's in your bags fresh from other Kinas, and hovering an item with an old price asks for it right away. /kina net shows the network at work.", help = "AH prices" },
    { "Hot Farms: only the outliers", "Hot Farms lists only mobs that really stand out: a spiking drop or the best in their zone by far. No filler.", tab = "Hot Farms" },
    { "Two PCs, one Kina", "Play on two computers? Kina Sync keeps one profile on both, and your streak now counts every day you log in, on either PC.", help = "Two PCs" },
    { "Commendations always arrive", "Commend someone who's already logged off and it reaches them when they're back. Leave a group farm early and your part is scored for your time in it.", help = "Commendations" },
    { "Your Leaderboard name", "Settings > Leaderboard name: show each character, pick one character to show, or hide yourself from the Leaderboard.", tab = "Settings" },
  } },
  { ver = "2.5.24", pages = {
    { "Kina Tour on every profession", "Open a profession and press Kina Tour (top right): a walk through every price on the window, and a playbook for crafting for gold.", help = "Professions" },
    { "Real auction prices", "Tooltips and profession windows show the real cheapest listing. When Kina values an item differently (a bait listing skipped, only a few listed), it says why. The average of the cheapest 20 is its own line.", help = "AH prices" },
    { "Craft time", "Each recipe line shows its profit after the AH's cut. The details show how long it takes, with the parts you make or buy.", help = "Professions" },
    { "Price graphs", "Click a recipe's name, a reagent or a price for its graph: Hour, Day and Week, up to 90 days back.", help = "Professions" },
    { "Your crafting record", "Ledger > Crafts: what each batch cost, what sold, deposits lost, and whether to keep making it. Kina now reads your auction sales from the mailbox. Open it after selling.", help = "Professions" },
    { "Create All timer", "Craft a batch and a timer shows the time left, when it's done and what it's worth. Drag it anywhere.", help = "Professions" },
  } },




  { ver = "3.0.0", pages = {
    { "Shopping list", "Add what you want to keep stocked, or press + To craft on a recipe and say how many. Kina lists every material, what's cheaper to make than to buy, and buys at the auction house up to the price you set. It opens beside your profession window too, ready to make.",
      show = function() C.Toggle("Hot Farms"); return function() return C.ui and C.ui.shopButton or C.UI and C.UI.shopButton end end },
    { "Ore and herbs on your minimap", "Every spot where ore or herbs grow shows as its icon on your minimap. The ore and herb buttons on the left edge of the widget open the list: tick the ones you want to see. Full list, at its top, opens the big window.",
      when = function() local M = C.MinimapNodes; return M and M.Skill and (M.Skill("Mining") or M.Skill("Herbalism")) and true or false end,


      show = function()
        local M = C.MinimapNodes
        local key = (M and M.Skill and M.Skill("Mining")) and "ores" or "herbs"
        if C.ShowWidget then pcall(C.ShowWidget, true) end
        if C.Fly and C.Fly.Close then pcall(C.Fly.Close) end
        return function() return C.Fly and C.Fly.Button and C.Fly.Button(key) end
      end },
    { "Pickpocket Goal", "Pick the junkboxes, gems or recipes you're after. Kina lists the mobs that carry them, marks where they stand on your minimap, and counts what you got.",
      when = function() return C.Pockets and C.Pockets.Active and C.Pockets.Active() and true or false end,
      show = function() C.Toggle("Hot Farms"); return function() return C.UI and C.UI.hotPickButton end end },
    { "Dungeon runs", "Every dungeon run is timed door to door with what it made, and Kina counts the entries you have left this hour.",
      show = function() C.UI.bookOf = nil; C.UI.ledgerView = "runs"; C.Toggle("Ledger"); return function() return C.UI and C.UI.viewBar and C.UI.viewBar.btns and C.UI.viewBar.btns.runs end end },
    { "Your whole look on one screen", "Try on every ring, window skin, title and pet, earned or not, and see what each one takes.",
      show = function() C.UI.youWho = nil; C.UI.youView = nil; C.Toggle("You"); return function() return C.ui and C.ui.cosmeticsButton or C.UI and C.UI.cosmeticsButton end end },
  } },
}

function W.Pages(m)
  local out = {}
  for _, p in ipairs(m and m.pages or {}) do
    local ok, yes = true, true
    if p.when then ok, yes = pcall(p.when) end
    if ok and yes then out[#out + 1] = p end
  end
  return out
end

local function verNum(v) local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.?(%d*)"); return a and (tonumber(a) * 10000 + tonumber(b) * 100 + (tonumber(c) or 0)) or 0 end

function W.Pending()
  local st = C.settings
  if not st then return nil end
  local seen = verNum(st.whatsNewSeen)
  local cur = verNum(C.version)
  local best
  for _, m in ipairs(W.MAJOR) do
    local v = verNum(m.ver)
    if v > seen and v <= cur and (not best or v > verNum(best.ver)) then best = m end
  end
  return best
end
local function markSeen() if C.settings then C.settings.whatsNewSeen = C.version end end


local f, page, cur, pages



local had, hadTab
local SIDE = { "KinaShopping", "KinaSkinDemo", "KinaHotOptions", "KinaPetFlyout", "KinaProfile", "KinaGuideFlyout" }


local function box(w)
  local l, r, t, b = w:GetLeft(), w:GetRight(), w:GetTop(), w:GetBottom()
  if not (l and r and t and b) then return nil end
  local k = (w:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  return l * k, r * k, t * k, b * k
end
local function dodge()
  if not (f and f:IsShown() and C.KinaStack) then return end
  if f.userPlaced then return end
  local names = C.KinaStack()
  local w
  for i = #names, 1, -1 do if names[i] ~= "KinaWhatsNew" then w = _G[names[i]]; break end end
  if not w then return end
  local l, r, t, b = box(f)
  local wl, wr, wt, wb = box(w)
  if not (l and wl) or r <= wl or l >= wr or t <= wb or b >= wt then return end
  local sw, sh = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
  local bw, bh, gap = r - l, t - b, 10
  local top = math.max(bh + 4, math.min(wt, sh - 4))
  local x, y
  if wr + gap + bw <= sw then x, y = wr + gap, top
  elseif wl - gap - bw >= 0 then x, y = wl - gap - bw, top
  elseif wb - gap - bh >= 0 then x, y = math.max(0, math.min(wl, sw - bw)), wb - gap
  elseif wt + gap + bh <= sh then x, y = math.max(0, math.min(wl, sw - bw)), wt + gap + bh
  else return end
  local k = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * k, y * k)
end
W.Dodge = dodge





local seen = {}
local function watch()
  if not (f and f:IsShown()) then return end
  local now, new = {}, false
  for _, n in ipairs(C.KinaStack and C.KinaStack() or {}) do
    if n ~= "KinaWhatsNew" then now[n] = true; if not seen[n] then new = true end end
  end
  seen = now
  if new then dodge() end
  if C.After then C.After(0.4, watch) end
end
W._watch = function() local g = C.After; C.After = nil; watch(); C.After = g end
local function tidy(done)
  if not had then return end
  for _, k in ipairs(C.OpenWindows and C.OpenWindows() or {}) do
    if k == _G.KinaFrame and C.CloseKina then C.CloseKina() else k:Hide() end
  end
  for _, n in ipairs(SIDE) do local k = _G[n]; if k and not had[n] and k.IsShown and k:IsShown() then k:Hide() end end
  if not done then return end
  local list, tab = had, hadTab
  had, hadTab = nil, nil
  for _, k in ipairs(list) do
    if k == _G.KinaFrame then C.Toggle(tab); if C.SolidKina then C.SolidKina() end
    else k:Show(); if C.RaiseKina then C.RaiseKina(k) end end
  end
end
local function clearStage()
  if not had then
    had, hadTab = C.OpenWindows and C.OpenWindows() or {}, C.ui and C.ui.tab
    for _, n in ipairs(SIDE) do local k = _G[n]; if k and k.IsShown and k:IsShown() then had[n] = true end end
  end
  tidy()
end
local BOX = 440
local function draw()
  local p = pages and pages[page]
  if not p then return end
  f.title:SetText(GOLD .. p[1] .. "|r")
  if C.Shrink then C.Shrink(f.title, BOX - 36) end
  f.body:SetText(p[2])
  f.count:SetText(GREY .. page .. " / " .. #pages .. "|r")
  f.back:SetShown(page > 1)
  f.next:SetText(page < #pages and "Next" or "Done")
  f.show:SetShown(p.tab ~= nil or p.help ~= nil or p.show ~= nil)

  local h = (f.body.GetStringHeight and f.body:GetStringHeight()) or 0
  f:SetHeight(math.max(230, h + 140))
  if C.CheckTextSoon then C.CheckTextSoon() end
end
local function build()
  if f then return f end
  f = CreateFrame("Frame", "KinaWhatsNew", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(BOX, 230); f:SetFrameStrata("FULLSCREEN_DIALOG"); if f.SetToplevel then f:SetToplevel(true) end; f:SetFrameLevel(120); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", function(self) self.userPlaced = true; self:StartMoving() end); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if C.Skin and C.Skin.Panel then C.Skin.Panel(f) elseif f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.07, 0.055, 0.04, 0.97); f:SetBackdropBorderColor(0.6, 0.45, 0.2)
  end
  local logo = f:CreateTexture(nil, "ARTWORK"); logo:SetSize(34, 34); logo:SetPoint("TOPLEFT", 16, -14)
  logo:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  f.head = C.Text(f, "OVERLAY", "GameFontNormal"); f.head:SetPoint("LEFT", logo, "RIGHT", 10, 8)
  f.title = C.Text(f, "OVERLAY", "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -10)
  if C.Cos and C.Cos.Font then C.Cos.Font(f.title, 20, "") end
  f.body = C.Text(f, "OVERLAY", "GameFontHighlight"); f.body:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)


  f.body:SetWidth(BOX - 36)
  f.body:SetJustifyH("LEFT"); if f.body.SetWordWrap then f.body:SetWordWrap(true) end
  f.count = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.count:SetPoint("BOTTOMLEFT", 18, 18)
  local function btn(label, w)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); if C.Skin and C.Skin.Button then C.Skin.Button(b) end
    b:SetSize(w, 22); b:SetText(label); return b
  end
  f.next = btn("Next", 80); f.next:SetPoint("BOTTOMRIGHT", -16, 14)
  f.back = btn("Back", 70); f.back:SetPoint("RIGHT", f.next, "LEFT", -6, 0)
  f.show = btn("Show me", 90); f.show:SetPoint("RIGHT", f.back, "LEFT", -6, 0)
  f.next:SetScript("OnClick", function() if C.SpotlightOff then C.SpotlightOff() end; if pages and page < #pages then tidy(); page = page + 1; draw() else f:Hide() end end)
  f.back:SetScript("OnClick", function() if C.SpotlightOff then C.SpotlightOff() end; tidy(); if page > 1 then page = page - 1; draw() end end)
  f.show:SetScript("OnClick", function()
    local p = pages and pages[page]
    if not p then return end
    if C.SpotlightOff then C.SpotlightOff() end
    clearStage()


    if p.show then
      local ok, target = pcall(p.show)
      if ok and C.Spotlight then C.Spotlight(target, f) end
    elseif p.tab and C.Toggle then C.Toggle(p.tab)
    elseif p.help and C.Toggle then
      C.Toggle("Help")
      if C.ShowHelpTopic then pcall(C.ShowHelpTopic, p.help) end
    end
  end)
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  tinsert(UISpecialFrames, "KinaWhatsNew")
  f:HookScript("OnHide", function() if C.SpotlightOff then C.SpotlightOff() end; tidy(true) end)
  f:Hide()
  return f
end

function W.Show(m)
  m = m or W.Pending() or W.MAJOR[#W.MAJOR]
  if not m then return false end
  if InCombatLockdown and InCombatLockdown() then W.waiting = true; return false end
  build()
  cur, page, pages = m, 1, W.Pages(m)
  if #pages == 0 then markSeen(); return false end
  f.head:SetText(GOLD .. "What's new in Kina " .. m.ver .. "|r")
  draw()
  f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  f.userPlaced = nil
  f:Show(); if C.RaiseKina then C.RaiseKina(f) else f:Raise() end
  seen = {}; for _, n in ipairs(C.KinaStack and C.KinaStack() or {}) do seen[n] = true end
  if C.After then C.After(0.4, watch) end
  draw()
  if C.After then C.After(0.05, function() if f:IsShown() then draw() end end) end
  markSeen()
  return true
end


local played, armed = 0, false
local function trigger()
  if not armed then return end
  local m = W.Pending()
  if not m then armed = false; return end
  if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then W.waiting = true; return end
  armed = false
  W.Show(m)
end
W.Trigger = trigger
local clock = CreateFrame("Frame")
C.GuardScript(clock, "OnUpdate", "WhatsNew:179", function(_, el)
  if not armed then return end
  played = played + el
  if played >= W.AFTER then pcall(trigger) end
end)
C.On("PLAYER_LOGIN", function()
  local st = C.settings
  if not st then return end

  if not st.tourSeen and not st.whatsNewSeen and not (C.db and C.db.sessions and #C.db.sessions > 0) then markSeen(); return end
  armed = W.Pending() ~= nil
end)
C.On("PLAYER_REGEN_ENABLED", function() if W.waiting then W.waiting = nil; if C.After then C.After(2, function() if armed then trigger() end end) end end end)

do
  local start = C.StartSession
  if type(start) == "function" then
    C.StartSession = function(...)
      local a, b, c = start(...)
      if armed and C.After then C.After(3, function() pcall(trigger) end) end
      return a, b, c
    end
  end
end
