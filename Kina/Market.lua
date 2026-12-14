-- Kina: auction house reader.
-- Requests a full scan by itself when the auction house opens (one try per visit,
-- only after the 15-minute limit; /kina autoscan turns it off). Whenever ANY addon
-- pulls a full snapshot, Kina also reads the same rows.
local _, C = ...
local AH = C_AuctionHouse
local clock = debugprofilestop
local CHUNK = 1500 -- (2.0.5: the runner now limits each frame to 6 ms)
local HISTORY_DAYS = 30
C.ahOpen = false
local reading, ownRequest = false, false
-- what the scan is doing right now, for the progress bar:
-- phase = idle | request | read | items | done | noreply | stopped; done/total = progress
C.scan = { phase = "idle" }
local function phase(p, done, total) local sc = C.scan; sc.phase = p; sc.done = done or 0; sc.total = total or 0; sc.t = GetTime and GetTime() or 0 end
C.ScanPhase = phase
local listeners = {}
function C.OnMarket(fn) table.insert(listeners, fn) end

local function day(t) return math.floor(t / 86400) end

-- depth price: average unit price of the cheapest `want` units on the book
local function depthPrice(ladder, want)
  local got, cost = 0, 0
  for _, step in ipairs(ladder) do
    local take = math.min(step[2], want - got)
    cost = cost + take * step[1]; got = got + take
    if got >= want then break end
  end
  if got == 0 then return nil end
  return math.floor(cost / got + 0.5)
end
C.DepthPrice = depthPrice

-- Sell-through: listings at or under the previous scan's median that are gone in
-- this one were (mostly) bought. Units per hour, smoothed over scans.
local function units(ladder, upTo)
  local n = 0
  for _, s in ipairs(ladder or {}) do if s[1] <= upTo then n = n + s[2] end end
  return n
end
local function velocity(m, items, now)
  local prevT = m.scanTime
  if not prevT then return end
  local hours = (now - prevT) / 3600
  if hours < 0.2 or hours > 30 then return end
  m.vel = m.vel or {}
  for id, prev in pairs(m.items or {}) do
    local x = prev.md or prev.m
    -- only listings at a real price count as sales: a bot buying its partner's
    -- 2000g listing is a gold transfer, not demand
    if x and prev.l and prev.l[1] then x = math.min(x, prev.l[math.min(3, #prev.l)][1] * 10) end
    if x and prev.l then
      local before = units(prev.l, x)
      local after = items[id] and units(items[id].l, x) or 0
      -- 2.4.0: units that were within 2 hours of expiring last scan may simply have
      -- expired: they're not counted as sales (ammo and other churn read as huge demand)
      local gone = math.max(0, before - after)
      if prev.sh then gone = math.max(0, gone - prev.sh) end
      -- 2.5.17 (Taylor: "~240 sell a day" on Truesilver Transformers he was the only seller of):
      -- your own listings coming down (cancelled, relisted, expired or sold) aren't the market's
      -- demand; your own sales come from your mail
      local myDrop = math.max(0, (prev.mine or 0) - ((items[id] and items[id].mine) or 0))
      gone = math.max(0, gone - myDrop)
      local obs = gone / hours
      local v = m.vel[id]
      if v then v.v = v.v * 0.7 + obs * 0.3; v.n = math.min(50, v.n + 1); v.t = now
      else m.vel[id] = { v = obs, n = 1, t = now } end
    end
  end
  for id, v in pairs(m.vel) do if now - (v.t or 0) > 14 * 86400 then m.vel[id] = nil end end
end

-- 2.1.0 (Taylor: Booty Bay's cross-faction auction house): a scan goes into the price book
-- of the house it was made at. Your own faction's book (C.market) is what Kina values things
-- with; the cross-faction book is kept apart (Transport.lua decides when it counts).
function C.ScanBook()
  if C.ahNeutral and C.Transport and C.Transport.Book then return C.Transport.Book() end
  return C.market
end
local function commit(acc, rows)
  local m = C.ScanBook()
  -- a scan read without a reply of our own is only as new as the last snapshot event seen
  local now = C.stampOverride or C.Now()
  C.stampOverride = nil
  local today = day(now)
  local items, ids = {}, {}
  for id, a in pairs(acc) do
    -- cheapest of ANY suffix: what a disenchanter pays
    local anyMin
    for unit in pairs(a.lv) do if not anyMin or unit < anyMin then anyMin = unit end end
    for unit in pairs(a.sx) do if not anyMin or unit < anyMin then anyMin = unit end end
    local sxLadder = {}
    for unit, st in pairs(a.sx) do sxLadder[#sxLadder + 1] = { unit, st[1], st[2], st[3] } end
    table.sort(sxLadder, function(x, y) return x[1] < y[1] end)
    for i = 9, #sxLadder do sxLadder[i] = nil end
    if not next(a.lv) then -- only suffixed versions listed: no plain price, but keep the DE view
      items[id] = { q = 0, n = 0, l = {}, any = anyMin, sxq = a.sxq, sl = sxLadder, sxn = a.sxn }
      ids[#ids + 1] = id
    else
    local ladder = {}
    for unit, st in pairs(a.lv) do ladder[#ladder + 1] = { unit, st[1], st[2] } end
    table.sort(ladder, function(x, y) return x[1] < y[1] end)
    local keep = {}
    for i = 1, math.min(8, #ladder) do keep[i] = ladder[i] end
    local med
    do -- quantity-weighted median of the whole book
      local half, run = a.qty / 2, 0
      for _, s in ipairs(ladder) do run = run + s[2]; if run >= half then med = s[1]; break end end
    end
    items[id] = { m = ladder[1] and ladder[1][1], d = depthPrice(ladder, 20), md = med,
      q = a.qty, n = a.rows, l = keep, any = anyMin, sxq = a.sxq, sl = (#sxLadder > 0) and sxLadder or nil, sxn = a.sxn, mine = a.mine }
    -- 2.4.0: how much of the market the biggest seller holds (2+ listings' worth only),
    -- and how many units at or under the going rate expire within 2 hours (those vanish
    -- without being bought: the sales speed leaves them out)
    if a.own and (a.ownQ or 0) > 0 then
      local top, sellers = 0, 0
      for _, q in pairs(a.own) do sellers = sellers + 1; if q > top then top = q end end
      items[id].ow = math.floor(top * 100 / a.ownQ + 0.5)
      items[id].sel = sellers
    end
    if a.short then
      local cut, sh = med or (ladder[1] and ladder[1][1]) or 0, 0
      for unit, q in pairs(a.short) do if unit <= cut then sh = sh + q end end
      if sh > 0 then items[id].sh = sh end
    end
    ids[#ids + 1] = id
    if a.quality and a.quality >= 0 then
      local r = C.db.items[id] or {}
      if r.q == nil then r.q = a.quality; C.db.items[id] = r end
    end
    -- daily history (one point per day, latest scan of the day wins)
    local h = m.history[id]
    if not h then h = {}; m.history[id] = h end
    h[today] = { items[id].m, med, a.qty }
    -- 2.5.5: the items you care about keep 90 days and a point an hour (PriceHist.lua)
    local keep = C.PriceHist and C.PriceHist.KeepDays(id, HISTORY_DAYS) or HISTORY_DAYS
    for d in pairs(h) do if d < today - keep then h[d] = nil end end
    if C.PriceHist then C.PriceHist.Note(m, id, items[id].m, med, a.qty, now) end
    end
  end
  velocity(m, items, now)
  -- how many scans have seen each item (Investments need history)
  m.seen = m.seen or {}
  for id in pairs(items) do m.seen[id] = (m.seen[id] or 0) + 1 end
  -- last 10 scan prices per item (going rate = median of the book), for volatility
  m.ticks = m.ticks or {}
  for id, it in pairs(items) do
    local p = it.md or it.m
    if p and p > 0 then
      local t = m.ticks[id]
      if not t then t = {}; m.ticks[id] = t end
      local last = t[#t]
      if last and now - last[1] < 600 then t[#t] = { now, p } else t[#t + 1] = { now, p } end
      while #t > 10 do table.remove(t, 1) end
    end
  end
  for id, t in pairs(m.ticks) do if not items[id] and t[#t] and now - t[#t][1] > 7 * 86400 then m.ticks[id] = nil end end
  m.items = items
  m.scanTime = now
  m.family = C.VersionFamily()
  m.rows = rows
  C.Print(string.format("market updated: %d items, %d listings. Loading item data...", #ids, rows))
  phase("items", 0, #ids)
  local tm = C.scanTiming or {}
  tm.itemsStart = GetTime and GetTime() or 0
  -- 2.0.8 (Taylor: "the scan needs to be significantly faster"): the prices are ready the
  -- moment the book is read, so they go out to the rest of Kina (and to other Kinas) now;
  -- item names and levels keep loading in the background (up to 10 s) and only redraw
  local function secs(a, b) return (a and b and b >= a) and (b - a) or nil end
  for _, fn in ipairs(listeners) do pcall(fn) end
  phase("done", #ids, #ids); C.scan.items = #ids; C.scan.rows = rows
  local ready = GetTime and GetTime() or 0
  -- where the time went, kept for the last 10 scans (read from the saved file to find
  -- the slow part): asked -> the AH's answer -> read -> prices ready -> item info
  C.db.scanLog = type(C.db.scanLog) == "table" and C.db.scanLog or {}
  local entry = { t = now, rows = rows, items = #ids, answer = secs(tm.asked, tm.readStart), read = secs(tm.readStart, tm.itemsStart),
    own = tm.asked and true or false }
  table.insert(C.db.scanLog, 1, entry)
  while #C.db.scanLog > 10 do table.remove(C.db.scanLog) end
  local function f(v) return v and string.format("%.0fs", v) or "?" end
  C.Print(string.format("prices ready (the AH answered in %s, reading %s). /kina opens the window.", f(entry.answer), f(entry.read)))
  -- 2.1.7 (Taylor: "new scans might want to start with the hot mobs data"): the items that
  -- make a hot mob worth farming load first. 2.1.9: the hot list rebuilds once, right
  -- when the scan completes (askHot in the done callback)
  local Hm = C.Hot
  local hotIds = Hm and Hm.DropItems and Hm.DropItems() or {}
  local nHot = 0
  for _, id in ipairs(ids) do if hotIds[id] then nHot = nHot + 1 end end
  if nHot > 0 then
    table.sort(ids, function(x, y)
      local hx, hy = hotIds[x] and 1 or 0, hotIds[y] and 1 or 0
      if hx ~= hy then return hx > hy end
      return x < y
    end)
  end
  local hotAsked = false
  local function askHot()
    if hotAsked then return end
    hotAsked = true
    if C.Prices and C.Prices.Invalidate then pcall(C.Prices.Invalidate) end -- (today's prices first)
    if Hm and Hm.RequestRebuild then pcall(Hm.RequestRebuild) end
  end
  C.scan.loadingItems = true
  C.LoadItems(ids, function()
    C.scan.loadingItems = nil
    entry.info = secs(ready, GetTime and GetTime() or 0)
    if C.Prices and C.Prices.Invalidate then pcall(C.Prices.Invalidate) end
    askHot()
    if C.Refresh then pcall(C.Refresh) end
  end, function(i) C.scan.done = i end) -- 2.1.9 (Taylor: "right when the scan completes"): no mid-scan rebuild
end

local function readAll()
  if reading or not AH or not AH.GetNumReplicateItems then return end
  local n = AH.GetNumReplicateItems() or 0
  if n <= 0 then return end
  -- the game keeps the last scan in memory: if it's the one Kina already read, it is
  -- old data, not a new scan (never stamp it as fresh)
  local sig = { n }
  for k = 0, n - 1, math.max(1, math.floor(n / 25)) do
    local _, _, cnt, _, _, _, _, _, _, bo, _, _, _, _, _, _, iid = AH.GetReplicateItemInfo(k)
    sig[#sig + 1] = tostring(iid) .. ":" .. tostring(bo) .. ":" .. tostring(cnt)
  end
  sig = table.concat(sig, ",")
  -- (2.1.0: either house's last read: the game keeps the last scan in memory, so a Booty Bay
  -- scan must never be read again at Stormwind as Stormwind's prices, or the other way round)
  local nb = C.Transport and C.Transport.Book and C.Transport.Book()
  if C.ScanBook().sig == sig or C.market.sig == sig or (nb and nb.sig == sig) then
    phase("noreply")
    C.Print("the auction house only has the scan Kina already read: no new prices yet.")
    return
  end
  reading = true
  C.scanTiming = C.scanTiming or {}
  C.scanTiming.readStart = GetTime and GetTime() or 0
  local i, acc = 0, {}
  local soldRows, soldBy = 0, {}
  -- 2.5.17: your own characters, to leave your listings out of the sales speed
  local mineSet = {}
  for key in pairs(C.db.chars or {}) do local s = type(key) == "string" and key:match("^([^%-]+)"); if s then mineSet[s:lower()] = true end end
  phase("read", 0, n)
  C.Job(function()
    if not C.ahOpen then reading = false; phase("stopped"); C.Print("read stopped: auction house closed."); return true end
    local stop = math.min(i + CHUNK, n)
    local t0 = clock and clock() or 0
    while i < stop do
      local name, _, count, quality, _, _, _, _, _, buyout, _, _, _, owner, _, saleStatus, id = AH.GetReplicateItemInfo(i)
      -- 2.4.0: time left (0 = under 30 min, 1 = under 2 h, 2 = under 8 h, 3 = longer)
      local tl = AH.GetReplicateItemTimeLeft and AH.GetReplicateItemTimeLeft(i)
      i = i + 1
      count = count or 1
      -- saleStatus 1 = already sold (waiting for the seller's mail): not buyable, so not a
      -- price, but counted: if the server lists them, they are real sales
      if id and saleStatus == 1 then soldRows = soldRows + 1; soldBy[id] = (soldBy[id] or 0) + (count or 1) end
      if id and count > 0 and buyout and buyout > 0 and saleStatus ~= 1 then
        local a = acc[id]
        if not a then a = { qty = 0, rows = 0, lv = {}, sx = {}, quality = quality }; acc[id] = a end
        -- exact price per item (a 50c stack of 200 is 0.25c each, not free)
        local unit = buyout / count
        -- random-suffix gear ("... of the Bear") shares the item ID but not the price:
        -- those rows are kept apart (they still count for disenchanting)
        local base = C.db.items[id] and C.db.items[id].name
        local lv = (base and type(name) == "string" and name ~= "" and name ~= base) and a.sx or a.lv
        if lv == a.lv then a.qty = a.qty + count; a.rows = a.rows + 1 else a.sxq = (a.sxq or 0) + count end
        local st = lv[unit]
        if not st then st = { 0, 0 }; lv[unit] = st end
        -- remember which roll it was ("of the Monkey") for the details panel
        if lv == a.sx and not st[3] and base and name:sub(1, #base) == base then st[3] = name:sub(#base + 2) end
        -- each roll's own cheapest price and count ("of the Eagle" = { cheapest, count })
        if lv == a.sx and base and name:sub(1, #base) == base then
          local suf = name:sub(#base + 2)
          a.sxn = a.sxn or {}
          local r = a.sxn[suf]
          if not r then a.sxn[suf] = { unit, count } else r[1] = math.min(r[1], unit); r[2] = r[2] + count end
        end
        st[1] = st[1] + count; st[2] = st[2] + 1
        -- 2.4.0 (from Crafter's Journal's scan): who sells it, and what's about to expire
        if type(owner) == "string" and owner ~= "" and mineSet[((owner:match("^([^%-]+)")) or owner):lower()] then
          a.mine = (a.mine or 0) + count
        end
        if lv == a.lv then
          if type(owner) == "string" and owner ~= "" then
            a.own = a.own or {}; a.own[owner] = (a.own[owner] or 0) + count; a.ownQ = (a.ownQ or 0) + count
          end
          if tl and tl <= 1 then a.short = a.short or {}; a.short[unit] = (a.short[unit] or 0) + count end
        end
      end
      -- 2.4.0: Kina, ForeverForge and Crafter's Journal may all read this scan at once:
      -- stop for this frame once its share is used, so the game doesn't stutter
      if clock and (i % 100) == 0 and clock() - t0 > C.FrameBudget() then break end
    end
    C.scan.done = i
    if i >= n then
      reading = false
      if next(acc) then
        local bk = C.ScanBook()
        commit(acc, n)
        bk.sig = sig
        bk.soldRows, bk.soldBy = soldRows, soldBy
        C.Print(string.format("scan read: %d listings%s.", n, soldRows > 0 and string.format(", %d marked SOLD (real sales data)", soldRows) or ", none marked sold"))
      end
      return true
    end
  end, true)
end

-- Scanning: nothing happens when the AH opens. Click Scan once and Kina keeps a full
-- scan going every 15 minutes (the game's limit) for as long as the AH stays open.
-- Closing the AH stops it; the next visit waits for your click again.
-- Settings "Keep scanning every 15 minutes" off = one scan per click.
local visit = 0
C.scanLoop = false
local function loopTick(mine)
  if mine ~= visit or not C.ahOpen or not C.scanLoop then return end
  local left = C.ScanCooldown()
  if left <= 0 and not reading then C.Scan(true) end
  -- check again when the limit runs out (and every 30s in case a scan was refused)
  C.After(math.max(5, math.min(30, (C.ScanCooldown() > 0) and C.ScanCooldown() + 3 or 30)), function() loopTick(mine) end)
end
-- 2.4.0 (Taylor: "make it automatic so it doesn't override other scans"): with another
-- scanning addon installed, Kina takes a back seat: no repeating scans, one scan only when you
-- click, and it reads every scan the other addon makes.
C.SCANNERS = { "CraftersJournal", "ForeverForge_Auction", "Auctionator" }
function C.OtherScanner()
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if not loaded then return nil end
  for _, name in ipairs(C.SCANNERS) do
    local ok, yes = pcall(loaded, name)
    if ok and yes then return name end
  end
end
local NICE = { CraftersJournal = "Crafter's Journal", ForeverForge_Auction = "ForeverForge", Auctionator = "Auctionator" }
function C.StartScanLoop()
  if not C.ahOpen then C.Print("open the auction house first."); return end
  if C.settings.autoScan == false then C.Scan(); return end
  local other = C.OtherScanner()
  if other then
    if not C.backseatSaid then
      C.backseatSaid = true
      C.Print(string.format("%s scans here too, so Kina takes a back seat: one scan per click, no repeats, and it reads every scan %s makes.",
        NICE[other] or other, NICE[other] or other))
    end
    C.Scan(); return
  end
  if C.scanLoop then C.Scan(); return end
  C.scanLoop = true
  local left = C.ScanCooldown()
  if left > 0 then
    C.Print(string.format("auto-scan on: first scan in %d:%02d (the game allows one per 15 minutes), then every 15 minutes while the AH is open.",
      math.floor(left / 60), left % 60))
  else
    C.Print("auto-scan on: scanning now, then every 15 minutes while the AH is open.")
  end
  loopTick(visit)
end
C.On("AUCTION_HOUSE_SHOW", function()
  C.ahOpen = true
  visit = visit + 1
  C.scanLoop = false
end)
C.On("AUCTION_HOUSE_CLOSED", function() C.ahOpen = false; C.scanLoop = false; visit = visit + 1 end)
-- The snapshot arrives in pieces: wait until its size has been steady for 2 seconds
-- (same rule as ForeverForge) so a half-delivered scan is never read as the market.
local waiter = CreateFrame("Frame")
waiter:Hide()
C.GuardScript(waiter, "OnUpdate", "Market:244", function(self)
  local now = GetTime and GetTime() or 0
  local n = (AH and AH.GetNumReplicateItems and AH.GetNumReplicateItems()) or 0
  -- still growing = still arriving: keep waiting (up to 3 minutes of no change)
  if n ~= self.lastN then self.lastN, self.stableAt = n, now end
  if not C.ahOpen then self:Hide(); return end
  if n > 0 and now - self.stableAt >= 2 then self:Hide(); readAll()
  elseif now - self.stableAt > 180 then
    self:Hide(); phase("noreply")
    C.Print("the auction house sent no listings for that scan.")
  end
end)
-- 2.4.0 (Taylor: "a text chat message stating which addon is in charge of scanning when a
-- scan is being completed"): whoever asks the game for a full scan is noted (the addon's
-- folder, from the call stack), and named in chat when the scan arrives.
local function whoAsked()
  local st = (debugstack and debugstack(3, 12, 0)) or ""
  for name in st:gmatch("[Aa]dd[Oo]ns[/\\]([^/\\]+)[/\\]") do
    if name ~= "Kina" and name ~= "Blizzard_AuctionHouseUI" then return name end
  end
end
local hooked
function C.HookScanRequests()
  if not (AH and AH.ReplicateItems and hooksecurefunc) or AH.ReplicateItems == hooked then return end
  hooksecurefunc(AH, "ReplicateItems", function()
    if ownRequest then C.scanBy = "Kina"
    else
      local who = whoAsked()
      C.scanBy = (who and (NICE[who] or who)) or "another addon"
    end
    C.scanByT = C.Now()
  end)
  hooked = AH.ReplicateItems
end
pcall(C.HookScanRequests)
-- (another addon may swap the function in later: hook the current one when the AH opens)
C.On("AUCTION_HOUSE_SHOW", function() pcall(C.HookScanRequests) end)
function C.ScanByText(mine)
  local by = (mine and "Kina") or ((C.scanByT and C.Now() - C.scanByT < 300) and C.scanBy) or "another addon"
  if by == "Kina" then return "Kina is scanning the auction house (it's Kina's turn of the 15-minute limit)." end
  return by .. " is scanning the auction house: Kina is reading the same scan."
end
C.On("REPLICATE_ITEM_LIST_UPDATE", function()
  local last = C.ScanBook().scanTime or 0
  local mine = ownRequest
  ownRequest = false
  if reading or waiter:IsShown() then return end
  if C.Now() - last < 60 then return end -- same snapshot already read
  C.scanReply = C.Now()
  C.Print(C.ScanByText(mine))
  C.scanBy, C.scanByT = nil, nil
  C.db.lastSnapshotSeen = C.Now()
  -- a fresh snapshot, whoever asked for it, starts the shared 15-minute limit
  C.db.lastReplicate = math.max(C.db.lastReplicate or 0, C.Now())
  waiter.lastN, waiter.stableAt, waiter.started = -1, GetTime and GetTime() or 0, GetTime and GetTime() or 0
  phase("request")
  waiter:Show()
end)

-- 2.4.0: "one seller has 85% of these": they set the price and can undercut you (or are
-- walling it). Only for a real market (10+ listed) where one seller holds 60% or more.
function C.SellerWarning(id)
  local mi = C.market and C.market.items and C.market.items[id]
  if not (mi and mi.ow and (mi.q or 0) >= 10 and mi.ow >= 60) then return nil end
  if (mi.sel or 0) <= 1 then return string.format("|cffff8060one seller has all %d listed: they set the price|r", mi.q) end
  return string.format("|cffff8060one seller has %d%% of the %d listed: they set the price|r", mi.ow, mi.q)
end
function C.ScanCooldown()
  local left = 900 - (C.Now() - (C.db.lastReplicate or 0))
  return left > 0 and left or 0
end

-- Own full scan. Note: shares the client's 15-minute limit with other scanners.
function C.Scan(auto)
  if not C.ahOpen then C.Print("open the auction house first."); return end
  -- 2.4.0 (Taylor: "a toggle into settings that turns off kina scans"): Kina never asks the
  -- game for a scan; it still reads every scan another addon makes
  if C.settings.kinaScans == false then
    if not auto then C.Print("Kina's own scans are off (Settings). Kina still reads the scans your other addons make.") end
    return
  end
  local left = C.ScanCooldown()
  if left > 0 then
    -- 2.0.8 (Scàrlet: "no scan yet" but a 15-minute wait): the wait is the game's, and it
    -- starts with ANY full scan on the account (another addon's too). Say so, and that
    -- Kina reads that scan or the next one by itself
    if not C.market.scanTime then
      C.Print(string.format("the game's 15-minute full-scan limit is in use (another addon or character scanned): %d min left. Kina reads the next scan by itself, and other Kinas' prices arrive meanwhile.", math.ceil(left / 60)))
    else C.Print(string.format("full scan cooldown: %d min left.", math.ceil(left / 60))) end
    return
  end
  if not (AH and AH.ReplicateItems) then C.Print("this client has no full-scan API."); return end
  ownRequest = true
  C.scanTiming = { asked = GetTime and GetTime() or 0 }
  local ok = pcall(AH.ReplicateItems)
  if not ok then ownRequest = false; phase("noreply"); C.Print("the auction house refused the scan request."); return end
  -- count the request now: a refused or silent request still uses the 15 minutes
  C.db.lastReplicate = C.Now()
  phase("request")
  -- no reply within 45s: the account's 15-minute scan was already used (another
  -- character, ForeverForge, ...). Say so, and let auto-scan retry in a minute
  -- instead of waiting a full 15 minutes on a scan that never came.
  local asked = C.Now()
  C.After(45, function()
    if (C.scanReply or 0) >= asked or reading then return end
    -- the game keeps the last full scan in memory for every addon: if another addon
    -- (ForeverForge, Auctionator) used the 15-minute limit, read the scan it made
    local have = AH.GetNumReplicateItems and AH.GetNumReplicateItems() or 0
    if have > 0 and C.ahOpen then
      C.scanReply = C.Now()
      -- how old is it? as old as the last snapshot this client was seen to receive
      -- (unknown: keep the age of Kina's own last scan, never "just now")
      C.stampOverride = C.db.lastSnapshotSeen or C.ScanBook().scanTime or 0
      waiter.lastN, waiter.stableAt, waiter.started = -1, GetTime and GetTime() or 0, GetTime and GetTime() or 0
      phase("request"); waiter:Show()
      C.Print("another addon used the 15-minute scan: reading the scan it made instead.")
      return
    end
    phase("noreply")
    C.Print("no scan came back: the game's 15-minute full-scan limit was probably used by another addon or character on your account. Trying again in a minute.")
    C.db.lastReplicate = C.Now() - 900 + 60
  end)
  C.Print(auto and "auto-scan: full scan requested (reading arrives in a few seconds)..." or "full scan requested...")
end

-- Price helpers ---------------------------------------------------------------
function C.MarketItem(id) return C.market.items[id] end
-- 2.5.48 (Taylor: '"no price yet" should not be a thing with Kina'): the last price any scan of
-- yours ever saw for an item that isn't listed right now, and when (the daily history keeps it)
function C.LastKnown(id)
  local h = C.market and C.market.history and C.market.history[id]
  if not h then return nil end
  local bd
  for d, pt in pairs(h) do
    local v = type(pt) == "table" and tonumber(pt[1])
    if type(d) == "number" and v and v == v and v > 0 and v < 1e10 and (not bd or d > bd) then bd = d end
  end
  if not bd then return nil end
  return h[bd][1], bd * 86400 + 43200
end

function C.ScanAgeMinutes()
  local t = C.market.scanTime
  return t and math.floor((C.Now() - t) / 60) or nil
end

-- Daily trend over the last `days` days: fractional change per day (log slope).
function C.Trend(id, days)
  local h = C.market.history[id]
  if not h then return nil end
  days = days or 5
  local today = day(C.Now())
  local xs, ys = {}, {}
  for d = today - days, today do
    local p = h[d]
    local v = p and (p[2] or p[1])
    if v and v > 0 then xs[#xs + 1] = d; ys[#ys + 1] = math.log(v) end
  end
  if #xs < 2 then return nil, #xs end
  local mx, my = 0, 0
  for k = 1, #xs do mx = mx + xs[k]; my = my + ys[k] end
  mx, my = mx / #xs, my / #xs
  local num, den = 0, 0
  for k = 1, #xs do num = num + (xs[k] - mx) * (ys[k] - my); den = den + (xs[k] - mx) ^ 2 end
  if den == 0 then return nil, #xs end
  return math.exp(num / den) - 1, #xs
end

-- 7-day median of daily medians (or nil)
function C.WeekMedian(id)
  local h = C.market.history[id]
  if not h then return nil end
  local today, vals = day(C.Now()), {}
  for d = today - 7, today do
    local p = h[d]; local v = p and (p[2] or p[1])
    if v then vals[#vals + 1] = v end
  end
  if #vals == 0 then return nil end
  table.sort(vals)
  return vals[math.ceil(#vals / 2)]
end
