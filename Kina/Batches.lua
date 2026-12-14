-- Kina 2.5.8: craft batches and what they really earned (Taylor, Dec 8: "I need a way to track ROI
-- ... craft 25 now, sell a few, craft 25 more, sell a few. We will need to know what batch made / lost
-- money ... so that I can make the decision whether to do it again").
-- Everything comes from the Ledger's trade log (Ledger.lua): auction and vendor buys, crafts (with the
-- reagents they used), listings (with the deposit paid), sales (what the mail paid, deposit back
-- included) and expiries.
--  * A batch: the crafts of one item with less than 15 minutes between them.
--  * A batch's cost: what you paid for its reagents, oldest purchase first. A reagent Kina never saw
--    you buy (farmed, or bought before Kina was watching) counts at today's price: "est.".
--  * Sales come off the oldest batch first; a listing's deposit goes to the oldest batch with unsold
--    units, so an expired listing's lost deposit lands on the batch it came from.
--  * A crafted item used in another craft carries its cost into that batch (transformers into
--    jumper cables).
--  * The verdict counts finished sales only: profit each over everything sold, against a cushion of
--    N failed listings' deposits (Settings, default 5: undercutting is heavy).
--  * How long to list: the auction house sells the cheapest first and the newest undercut goes in
--    front, so a listing only sells while it's at the front. Fast sellers and jumpy prices: 2 hours
--    (cheap to lose); slow sellers at a steady price: longer (a 2-hour listing would just keep failing).
local _, C = ...
local B = {}
C.Batches = B

local GAP = 15 * 60
-- Forever's deposits by duration, as a share of the vendor price (measured Oct 2026; Econ.lua caps
-- its estimates at 5%, but a failed listing really costs this)
B.RATE = { [2] = 0.047, [8] = 0.188, [24] = 0.564 }
B.DURS = { 2, 8, 24 }

local function cushionN() return (C.settings and C.settings.failedDeposits) or 5 end
local function vendorOf(id)
  local v = C.VendorPrice and C.VendorPrice(id)
  if v and v > 0 then return v end
  local r = C.Item and C.Item(id)
  return r and r.vend or 0
end
local function marketNow(id)
  local mi = C.MarketItem and C.MarketItem(id)
  if mi and mi.m and mi.m > 0 then return mi.m end
  local v = C.VendorPrice and C.VendorPrice(id)
  return v and v > 0 and v or nil
end

------------------------------------------------------------------ deposits you actually paid
-- your own listings teach the real rate per duration (median of deposit / vendor price / units)
function B.Rate(hours)
  local list = C.Trades and C.Trades() or {}
  local seen = {}
  for i = #list, math.max(1, #list - 600), -1 do
    local e = list[i]
    if e.kind == "post" and e.hours == hours and e.id and (e.deposit or 0) > 0 then
      local v = vendorOf(e.id)
      if v > 0 then seen[#seen + 1] = e.deposit / (v * math.max(1, e.qty or 1)) end
    end
    if #seen >= 15 then break end
  end
  if #seen >= 3 then table.sort(seen); return seen[math.ceil(#seen / 2)], true end
  return B.RATE[hours], false
end
function B.DepositEach(id, hours)
  local v = vendorOf(id)
  local r = B.Rate(hours)
  -- (Forever's minimum deposit is a little over nothing; an item with no vendor price costs 0)
  return v > 0 and math.max(1, math.floor(v * r + 0.5)) or 0
end

------------------------------------------------------------------ how long to list
-- returns hours, { [h] = { p = chance a listing sells, lose = deposits lost per sale } }, why
function B.Duration(id)
  local T = C.Transport
  local sph = T and T.SoldPerHour and T.SoldPerHour(id)
  local mi = C.MarketItem and C.MarketItem(id)
  local listed = mi and (mi.q or mi.n) or 0
  local move = C.PriceHist and C.PriceHist.DayMove and mi and mi.m and C.PriceHist.DayMove(id, "home", mi.m)
  if not sph or sph <= 0 then return nil end
  -- you get about half the buyers while you're the cheapest (Econ.lua's SHARE)
  local perHour = sph * 0.5
  -- undercutting: a jumpy price or more than a day's sales listed means a new cheaper listing goes
  -- in front of yours within about 2 hours
  local pressure = (move and move > 0.15) or listed > sph * 24
  local out, best, bestLose = {}, nil, nil
  for _, h in ipairs(B.DURS) do
    local window = pressure and math.min(h, 2) or h
    local p = 1 - math.exp(-perHour * window)
    p = math.max(0.02, math.min(0.99, p))
    local dep = B.DepositEach(id, h)
    local lose = dep * (1 - p) / p   -- failed listings before one sells, times their deposit
    out[h] = { p = p, lose = lose, dep = dep }
  end
  -- the shortest listing whose loss is within a quarter (and 5c) of the least: shorter also means
  -- your money sooner and an earlier chance to reprice
  local least
  for _, h in ipairs(B.DURS) do least = math.min(least or out[h].lose, out[h].lose) end
  for _, h in ipairs(B.DURS) do
    if out[h].lose <= least * 1.25 + 5 then best, bestLose = h, out[h].lose; break end
  end
  local why = pressure and "undercut often: a short listing costs least to lose" or
    (best == 2 and "sells fast: 2 hours is enough" or "sells slowly at a steady price: a 2-hour listing would keep failing")
  return best, out, why
end

------------------------------------------------------------------ the batches
local cache, cacheN, cacheT
function B.Build()
  local list = C.Trades and C.Trades() or {}
  local last = list[#list]
  if cache and cacheN == #list and cacheT == (last and last.t) then return cache end
  local lots = {}      -- id -> FIFO of { qty, each, est, batch }
  local byId = {}      -- id -> list of batches
  local open = {}      -- id -> the batch still being crafted
  local function push(id, qty, each, est, batch)
    if not id or not qty or qty <= 0 then return end
    lots[id] = lots[id] or {}
    table.insert(lots[id], { qty = qty, each = each or 0, est = est, batch = batch })
  end
  local function pull(id, qty)
    local cost, est = 0, false
    local q = lots[id]
    while qty > 0 and q and q[1] do
      local l = q[1]
      local take = math.min(qty, l.qty)
      cost = cost + take * l.each
      est = est or l.est
      if l.batch then l.batch.used = l.batch.used + take; l.batch.inCraft = (l.batch.inCraft or 0) + take end
      l.qty = l.qty - take; qty = qty - take
      if l.qty <= 0 then table.remove(q, 1) end
    end
    if qty > 0 then
      local p = marketNow(id)
      cost = cost + qty * (p or 0)
      est = true
    end
    return cost, est
  end
  local function unsold(b) return b.made - b.sold - b.used end
  local function oldestWith(id)
    for _, b in ipairs(byId[id] or {}) do if unsold(b) > 0 then return b end end
  end
  for _, e in ipairs(list) do
    local k, id = e.kind, e.id
    if (k == "ahbuy" or k == "vendorbuy") and id then
      local q = math.max(1, e.qty or 1)
      push(id, q, e.each or (-(e.total or 0) / q), false)
    elseif k == "craft" and id and (e.qty or 0) > 0 then
      local cost, est = 0, false
      for mat, q in pairs(e.used or {}) do local c, ce = pull(mat, q); cost = cost + c; est = est or ce end
      local b = open[id]
      if not (b and e.t - b.last <= GAP) then
        b = { id = id, t = e.t, last = e.t, made = 0, cost = 0, sold = 0, used = 0, income = 0, deposits = 0, posts = 0, expired = 0, est = false }
        byId[id] = byId[id] or {}
        table.insert(byId[id], b)
        open[id] = b
      end
      b.made = b.made + e.qty; b.cost = b.cost + cost; b.est = b.est or est; b.last = e.t
      push(id, e.qty, cost / e.qty, est, b)
    elseif k == "post" and id and byId[id] then
      local b = oldestWith(id)
      if b then b.deposits = b.deposits + (e.deposit or -(e.total or 0)); b.posts = b.posts + 1 end
    elseif k == "expired" and id and byId[id] then
      local b = oldestWith(id)
      if b then b.expired = b.expired + 1 end
    elseif (k == "ahsale" or k == "vendorsale") and id and byId[id] then
      local q = math.max(1, e.qty or 1)
      local paid = e.total or 0
      local left = q
      for _, b in ipairs(byId[id]) do
        if left <= 0 then break end
        local take = math.min(left, unsold(b))
        if take > 0 then
          b.sold = b.sold + take; b.income = b.income + paid * take / q; left = left - take
          b.lastSale = e.t
          -- the units leave the batch's lot too
          local ql = lots[id]
          local need = take
          while need > 0 and ql and ql[1] do
            local l = ql[1]; local t2 = math.min(need, l.qty)
            l.qty = l.qty - t2; need = need - t2
            if l.qty <= 0 then table.remove(ql, 1) end
          end
        end
      end
    end
  end
  -- 2.5.9 (Taylor: "A lot of these list as still selling but those are a month ago almost"): units
  -- you no longer have (used yourself, vendored, mailed away, traded) left without a sale Kina could
  -- see. What's unsold can't be more than what your characters still hold (bags and bank, as last
  -- seen) plus what you listed in the last day; the rest is "gone", oldest batch first.
  local owned = B.Owned()
  local listedRecently = {}
  -- 2.5.32 (Taylor: "I don't have any sapper charges on me, all of them were sold already", and Kina
  -- said 24 held): what's on the auction house is what the auction house last said is yours (each
  -- character's list as of its last visit, under 3 days old), plus anything listed since. Without
  -- that, as before: what you listed in the last day.
  -- 2.5.41 (Taylor: "I only have 40 grenades on the auction right now", Kina said 73 held): a
  -- listing counts only if it came AFTER that character's own last look at the auction house
  -- (the look already holds it); before, every character's posts since the OLDEST look counted
  -- on top of the newest look, twice. And sold-but-in-the-mail units are no longer "held".
  local ah = B.AHHeld()
  local floor26 = C.Now() - 26 * 3600
  for i = #list, 1, -1 do
    local e = list[i]
    if e.t < math.min(floor26, ah and ah.t or floor26) then break end
    if e.kind == "post" and e.id then
      local seen = ah and ah.at and e.char and ah.at[e.char]
      local after = seen and (e.t > seen) or (not seen and e.t >= floor26)
      if after then listedRecently[e.id] = (listedRecently[e.id] or 0) + math.max(1, e.qty or 1) end
    end
  end
  local pendingSold = {}
  if ah then
    for id, n in pairs(ah.active or ah.items) do listedRecently[id] = (listedRecently[id] or 0) + n end
    for id, n in pairs(ah.sold or {}) do pendingSold[id] = n end
  end
  for id, bs in pairs(byId) do
    local held = 0
    for _, b in ipairs(bs) do b.gone = 0; b.pending = 0; held = held + math.max(0, unsold(b)) end
    -- sold on the auction house, money still in the mail: newest batch first (what was listed last)
    local pend = pendingSold[id] or 0
    for i = #bs, 1, -1 do
      if pend <= 0 then break end
      local b = bs[i]
      local take = math.min(pend, math.max(0, unsold(b)))
      b.pending = take; b.used = b.used + take; pend = pend - take; held = held - take
    end
    if owned then
      local have = (owned[id] or 0) + (listedRecently[id] or 0)
      local gone = math.max(0, held - have)
      for _, b in ipairs(bs) do
        if gone <= 0 then break end
        -- (a batch from the last 10 minutes may still be landing in your bags)
        if C.Now() - b.last > 600 then
          local take = math.min(gone, math.max(0, unsold(b)))
          b.gone = take; b.used = b.used + take; gone = gone - take
        end
      end
    end
  end
  -- totals
  for id, bs in pairs(byId) do
    for _, b in ipairs(bs) do
      b.each = b.made > 0 and b.cost / b.made or 0
      b.held = math.max(0, unsold(b))
      b.profit = b.income - b.each * b.sold - b.deposits
      b.perUnit = b.sold > 0 and b.profit / b.sold or nil
    end
  end
  cache, cacheN, cacheT = byId, #list, last and last.t
  return byId
end
function B.Forget() cache = nil end
-- what your characters still hold, as Kina last saw their bags and bank (nil before any snapshot)
function B.Owned()
  local any, out = false, {}
  for _, ch in pairs(C.db and C.db.chars or {}) do
    local nw = type(ch) == "table" and ch.nw
    if nw and (nw.bags or nw.bank) then
      any = true
      for id, n in pairs(nw.bags or {}) do out[id] = (out[id] or 0) + n end
      for id, n in pairs(nw.bank or {}) do out[id] = (out[id] or 0) + n end
    end
  end
  return any and out or nil
end
function B.For(id) return (B.Build())[id] or {} end

-- one item over all its batches: { sold, profit, perUnit, batches, made, held }
function B.Summary(id)
  local bs = B.For(id)
  if #bs == 0 then return nil end
  local s = { batches = #bs, made = 0, sold = 0, profit = 0, held = 0, deposits = 0, income = 0, est = false }
  for _, b in ipairs(bs) do
    s.made = s.made + b.made; s.sold = s.sold + b.sold; s.profit = s.profit + b.profit
    s.held = s.held + b.held; s.deposits = s.deposits + b.deposits; s.income = s.income + b.income
    s.est = s.est or b.est; s.gone = (s.gone or 0) + (b.gone or 0)
    s.lastActive = math.max(s.lastActive or -math.huge, b.lastSale or -math.huge, b.last or -math.huge)
  end
  s.perUnit = s.sold > 0 and s.profit / s.sold or nil
  return s
end

-- the decision: keep making it, thin, or stop (finished sales only; at least 3 sold)
function B.Verdict(id)
  local s = B.Summary(id)
  if not s then return nil end
  local h = B.Duration(id) or 2
  local cushion = cushionN() * B.DepositEach(id, h)
  if s.sold < 3 then
    -- nothing left to sell: these were used, vendored or given away
    if s.held == 0 then return { kind = "done", s = s, cushion = cushion, hours = h } end
    -- unsold and nothing has happened in two weeks: stuck, not "still selling"
    if C.Now() - (s.lastActive or 0) > 14 * 86400 then return { kind = "stuck", s = s, cushion = cushion, hours = h } end
    return { kind = "wait", s = s, cushion = cushion, hours = h }
  end
  local kind = (s.perUnit <= 0) and "stop" or (s.perUnit < cushion and "thin" or "keep")
  return { kind = kind, s = s, cushion = cushion, hours = h }
end
-- one short line for the profession window and tooltips
function B.Line(id)
  local v = B.Verdict(id)
  if not v then return nil end
  local s = v.s
  local n = s.batches == 1 and "1 batch" or (s.batches .. " batches")
  if v.kind == "done" then return nil end
  if v.kind == "stuck" then
    return "|cffff8040Your record: " .. s.held .. " unsold for " .. math.floor((C.Now() - (s.lastActive or 0)) / 86400) .. " days (" .. n .. ").|r"
  end
  if v.kind == "wait" then
    return "|cff9d9d9dYour record: " .. s.sold .. " of " .. s.made .. " sold so far (" .. n .. ")|r"
  end
  local each = C.Money(math.floor(math.abs(s.perUnit) + 0.5))
  if v.kind == "stop" then return "|cffff4040Your record: lost " .. each .. " each over " .. n .. ". Stop making it.|r" end
  if v.kind == "thin" then
    return "|cffffd000Your record: +" .. each .. " each over " .. n .. ", under " .. cushionN() .. " failed listings (" .. C.Money(math.floor(v.cushion)) .. ").|r"
  end
  return "|cff40ff40Your record: +" .. each .. " each over " .. n .. ". Keep making it.|r"
end
-- "List for 2h" line
function B.ListLine(id)
  local h, d, why = B.Duration(id)
  if not h then return nil end
  local x = d[h]
  return string.format("|cff9d9d9dList for %dh: about %s in lost deposits a sale (%s)|r", h, C.Money(math.floor(x.lose + 0.5)), why)
end

------------------------------------------------------------------ the Ledger's Crafts page
-- rows for UI.lua: one per item (all batches), then one per batch under it
-- 2.5.27 (Taylor: "I need to know what made money the fastest"): seconds of crafting per finished
-- item, the parts Kina has you making included (measured times when it has them)
function B.SecsEach(id)
  local CP = C.CraftPrices
  if not (CP and CP.Recipe and C.RecipeCatalog) then return nil end
  local best
  for sp, r in pairs(C.RecipeCatalog()) do
    if r.out == id and (not best or (C.IsKnown and C.IsKnown(sp))) then best = r end
  end
  if not best then return nil end
  local ok, x = pcall(CP.Recipe, best)
  return ok and x and (x.secsAll or x.secs) or nil
end
function B.PerHour(perUnit, secs)
  if not perUnit or not secs or secs <= 0 then return nil end
  return perUnit / secs * 3600
end
-- what the auction house says has sold and is in the mail, from your own auctions list the last
-- time the auction house was open (only while that's under an hour old: the mail takes an hour)
B.owned = { t = 0, sold = {} }
function B.InMail(id)
  local o = B.owned
  if not (o and o.t and (C.Now and C.Now() or time()) - o.t < 3600) then return 0 end
  return o.sold[id] or 0
end
function B.ReadOwned()
  local AH = C_AuctionHouse
  if not (AH and AH.GetNumOwnedAuctions and AH.GetOwnedAuctionInfo) then return end
  local sold, active, soldMoney = {}, {}, {}
  for i = 1, AH.GetNumOwnedAuctions() or 0 do
    local ok, a = pcall(AH.GetOwnedAuctionInfo, i)
    if ok and type(a) == "table" and a.itemKey and a.itemKey.itemID then
      local id = a.itemKey.itemID
      if a.status == 1 then sold[id] = (sold[id] or 0) + (a.quantity or 1)
        -- (the buyout may be per unit or for the whole auction; both kept, the one nearer the
        -- market is used)
        local bo = tonumber(a.buyoutAmount) or 0
        soldMoney[id] = soldMoney[id] or { 0, 0 }
        soldMoney[id][1] = soldMoney[id][1] + bo; soldMoney[id][2] = soldMoney[id][2] + bo * (a.quantity or 1)
      else active[id] = (active[id] or 0) + (a.quantity or 1) end
    end
  end
  local now = C.Now and C.Now() or time()
  B.owned = { t = now, sold = sold }
  -- 2.5.32: kept per character (sold ones are still yours until the mail comes)
  if C.db then
    C.db.ahHeld = type(C.db.ahHeld) == "table" and C.db.ahHeld or {}
    local items = {}
    for id, n in pairs(active) do items[id] = n end
    for id, n in pairs(sold) do items[id] = (items[id] or 0) + n end
    C.db.ahHeld[C.charKey or "?"] = { t = now, items = items, sold = sold, soldMoney = soldMoney }
    B.Forget()
  end
end
-- everything the auction house holds of yours, over your characters' last looks (under 3 days old):
-- { t = the oldest of those looks, items = { [id] = count } }, or nil without one
function B.AHHeld()
  local now, out, oldest = C.Now(), {}, nil
  local sold, active, at, money = {}, {}, {}, {}
  for ck, snap in pairs(C.db and type(C.db.ahHeld) == "table" and C.db.ahHeld or {}) do
    if type(snap) == "table" and snap.t and now - snap.t < 3 * 86400 then
      oldest = (not oldest or snap.t < oldest) and snap.t or oldest
      at[ck] = snap.t
      for id, n in pairs(snap.items or {}) do
        out[id] = (out[id] or 0) + n
        local sd = snap.sold and snap.sold[id] or 0
        sold[id] = (sold[id] or 0) + sd
        local sm = snap.soldMoney and snap.soldMoney[id]
        if type(sm) == "table" then money[id] = money[id] or { 0, 0 }; money[id][1] = money[id][1] + sm[1]; money[id][2] = money[id][2] + sm[2] end
        active[id] = (active[id] or 0) + math.max(0, n - sd)
      end
    end
  end
  -- (2.5.41: items = active + sold, as before; active and sold apart; at = each character's look)
  return oldest and { t = oldest, items = out, active = active, sold = sold, soldMoney = money, at = at } or nil
end
C.On("OWNED_AUCTIONS_UPDATED", function() pcall(B.ReadOwned) end)
C.On("AUCTION_HOUSE_SHOW", function()
  if C.After and C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then
    C.After(3, function() pcall(C_AuctionHouse.QueryOwnedAuctions, {}) end)
  end
end)
function B.Rows()
  local out = {}
  local GREY, GOLD = "|cff9d9d9d", "|cffffc54a"
  local function money(v) return v and v ~= 0 and C.Money(math.floor(v + 0.5)) or (GREY .. "-|r") end
  local function signed(v)
    if not v then return GREY .. "-|r" end
    return (v >= 0 and "|cff40ff40+" or "|cffff4040-") .. C.Money(math.floor(math.abs(v) + 0.5)) .. "|r"
  end
  local items = {}
  for id, bs in pairs(B.Build()) do items[#items + 1] = { id = id, last = bs[#bs].last } end
  table.sort(items, function(a, b) return a.last > b.last end)
  for _, it in ipairs(items) do
    local s, v = B.Summary(it.id), B.Verdict(it.id)
    local r = C.Item and C.Item(it.id)
    local nm = (r and r.name) or (GetItemInfo and GetItemInfo(it.id)) or ("item " .. it.id)
    local word = v.kind == "keep" and "|cff40ff40keep making|r" or v.kind == "thin" and "|cffffd000thin|r" or v.kind == "stop" and "|cffff4040stop|r"
      or v.kind == "done" and (GREY .. "used, not sold|r") or v.kind == "stuck" and "|cffff8040not selling|r" or (GREY .. "still selling|r")
    -- 2.5.30 (Taylor: the auction house shows sales before the mail comes): sold, mail on its way.
    -- Shown beside the name only: it counts in Sold once the mail is read.
    local inMail = B.InMail(it.id)
    out[#out + 1] = { cols = { GOLD .. nm .. "|r" .. (s.est and (GREY .. " est.|r") or "") .. (inMail > 0 and ("|cff7cfc00 +" .. inMail .. " sold, in the mail|r") or ""), tostring(s.made), tostring(s.sold), tostring(s.held), "",
      money(s.deposits), signed(s.profit), signed(s.perUnit), word }, sort = { nm, s.made, s.sold, s.held, 0, s.deposits, s.profit, s.perUnit or 0, 0 }, id = it.id, group = it.id, head = true }
    local bs = B.For(it.id)
    for i = #bs, 1, -1 do
      local b = bs[i]
      local notes = {}
      if b.expired > 0 then notes[#notes + 1] = b.expired .. " expired" end
      if (b.gone or 0) > 0 then notes[#notes + 1] = b.gone .. " used or gone" end
      out[#out + 1] = { cols = { GREY .. "   " .. date("%b %d %H:%M", b.t) .. (#notes > 0 and (", " .. table.concat(notes, ", ")) or "") .. "|r",
        tostring(b.made), tostring(b.sold), tostring(b.held), money(b.each) .. (b.est and (GREY .. " est.|r") or ""), money(b.deposits), signed(b.profit), signed(b.perUnit), "" },
        sort = { nm, b.made, b.sold, b.held, b.each, b.deposits, b.profit, b.perUnit or 0, 0 }, id = it.id, group = it.id }
    end
  end
  return out
end

-- 2.5.37 (Taylor: "I want to see if my efforts are being wasted right now"): every craft batch
-- started since `since` (nil = all time): what it cost (materials and deposits), what it sold for
-- after the AH cut, and what you kept or used yourself, valued at what it cost to make.
-- total = sold + kept - spent (the same as the batches' profit added up).
function B.Period(since)
  local r = { spent = 0, sold = 0, kept = 0, total = 0, made = 0, nsold = 0, batches = 0 }
  for _, bs in pairs(B.Build()) do
    for _, b in ipairs(bs) do
      if not since or (b.t or 0) >= since then
        r.batches = r.batches + 1
        r.made = r.made + (b.made or 0); r.nsold = r.nsold + (b.sold or 0)
        -- what went into your own later crafts isn't spending or keeping: its cost moves into that
        -- craft's batch (counting it in both would only puff up the two numbers)
        local inner = (b.each or 0) * (b.inCraft or 0)
        local pend = b.pending or 0
        local pendMoney = 0
        if pend > 0 then
          local ah = B.AHHeld()
          local m, n = ah and ah.soldMoney and ah.soldMoney[b.id], ah and ah.sold and ah.sold[b.id]
          local mk = C.MarketItem and C.MarketItem(b.id) and C.MarketItem(b.id).m
          local each = mk or b.each or 0
          if type(m) == "table" and n and n > 0 and m[1] > 0 then
            local a1, a2 = m[1] / n, m[2] / n
            if mk and mk > 0 then each = (math.abs(math.log(a1 / mk)) < math.abs(math.log(a2 / mk))) and a1 or a2 else each = a1 end
          end
          pendMoney = math.floor(pend * each * 0.95)
        end
        r.spent = r.spent + (b.cost or 0) + (b.deposits or 0) - inner
        r.sold = r.sold + (b.income or 0) + pendMoney
        r.mail = (r.mail or 0) + pendMoney
        -- "gone" (left your bags without a sale Kina saw) isn't kept: shown on its own
        local gone = b.gone or 0
        r.gone = (r.gone or 0) + (b.each or 0) * gone
        r.kept = r.kept + (b.each or 0) * ((b.held or 0) + (b.used or 0) - pend - gone) - inner
      end
    end
  end
  -- units that left without a sale Kina saw (possibly sold with the sale missed, possibly used)
  -- are left out of the total both ways: what they cost isn't counted as spent here
  r.mail, r.gone = r.mail or 0, r.gone or 0
  r.spent = r.spent - r.gone
  r.total = r.sold + r.kept - r.spent
  return r
end
-- the start of a period: "today" is since local midnight
function B.Since(key)
  local now = C.Now()
  if key == "today" then
    local t = date and date("*t", time and time() or now)
    if t and time then
      local mid = time({ year = t.year, month = t.month, day = t.day, hour = 0, min = 0, sec = 0 })
      return now - ((time() or now) - mid)
    end
    return now - 86400
  elseif key == 7 or key == 30 then return now - key * 86400 end
  return nil
end

function B.Open() if C.OpenLedgerView then C.OpenLedgerView("crafts") end end

if C.OnLedger == nil then C.OnLedger = function() B.Forget() end
else local prev = C.OnLedger; C.OnLedger = function(...) B.Forget(); return prev(...) end end
