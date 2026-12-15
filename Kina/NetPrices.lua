-- Kina: AH prices from every Kina on the realm (1.0.7, Taylor). Over the Kina network
-- (Net.lua), not only the guild or group:
--  * after your AH scan, your Kina posts one short line: "I have prices from <time>"
--  * a Kina whose prices are older asks one Kina with newer ones, and gets the scan as
--    invisible addon messages (only prices: no gold, no debts, no loot)
--  * a price from the network only counts when several Kinas agree on it: at least two
--    different players, within 35% of each other, weighted by their standing (a negative
--    standing counts for nothing, Unproven for half). One made-up scan can't move a price.
--  * your own scan and your guild's still count as before; the 3x check against your own
--    scan still applies; the freshest agreed price wins
-- Messages (prefix KinaNet): PS|time|count|standing (channel), PQ|time (to one),
--   PZB|time|parts|standing, PZ|time|packed items, PZE|time|parts (in the Kina room)
local _, C = ...
local NP = {}
C.NetPrices = NP
NP.MAX_AGE = 3 * 86400      -- network scans older than this aren't used
NP.MAX_SOURCES = 8          -- the newest few players' scans are kept
NP.AGREE = 0.35             -- within 35% of the middle price
NP.NEED_WEIGHT = 1          -- 2.2.3: one fresh scan is enough (the freshest price wins)
NP.ASK_EVERY = 20 * 60      -- ask someone for prices at most this often
NP.ANSWER_MAX = 3           -- answer at most this many askers...
NP.ANSWER_WINDOW = 10 * 60  -- ...per 10 minutes
NP.NEWER_BY = 10 * 60       -- only ask for a scan at least this much newer than what you have

-- 2.5.0 (from Advanced Market Tool's network monitor): what the network has done for you this
-- session, for the dashboard on the network log. Counts only: never who.
NP.stats = { got = 0, answered = 0, answerSecs = 0, given = 0, perMin = {}, sharers = {}, asked = 0, itemAnswers = 0 }
local function minute() return math.floor((GetTime and GetTime() or 0) / 60) end
local function countGot(n)
  NP.stats.got = NP.stats.got + n
  local m = minute()
  NP.stats.perMin[m] = (NP.stats.perMin[m] or 0) + n
  for k in pairs(NP.stats.perMin) do if k < m - 60 then NP.stats.perMin[k] = nil end end
end
NP._countGot = countGot
local function sharer(from) NP.stats.sharers[tostring(from):lower()] = C.Now() end
-- of the prices you'd use right now that are under an hour old, how many came from other Kinas
local freshCache, freshAt = nil, -999
function NP.FreshShare()
  local now = GetTime and GetTime() or 0
  if freshCache and now - freshAt < 10 then return freshCache end
  freshAt = now
  local seen, fresh, theirs = {}, 0, 0
  local function look(id)
    if seen[id] then return end
    seen[id] = true
    local mi, who, t = C.MarketItem(id)
    if mi and t and C.Now() - t < 3600 then fresh = fresh + 1; if who then theirs = theirs + 1 end end
  end
  for id in pairs((C.market and C.market.items) or {}) do look(id) end
  local c = NP.Snapshot and NP.Snapshot()
  for id in pairs(c and c.items or {}) do look(id) end
  freshCache = fresh > 0 and math.floor(theirs * 100 / fresh + 0.5) or nil
  return freshCache
end
-- Kinas that offered or sent prices in the last 15 minutes
function NP.Sharers()
  local n = 0
  for _, t in pairs(NP.stats.sharers) do if C.Now() - t < 900 then n = n + 1 end end
  return n
end

local function b36(n) return C.Share and C.Share._b36 and C.Share._b36(n) or tostring(n) end
local function n36(s, max) return C.Share and C.Share._n36 and C.Share._n36(s, max) or tonumber(s) end
local function Net() return C.Net end
function NP.Enabled() return not (C.settings and C.settings.netPricesOff) and Net() and Net().Enabled() end
local function store()
  C.db.netPrices = type(C.db.netPrices) == "table" and C.db.netPrices or {}
  return C.db.netPrices
end
-- 1.0.9: standing is gone with debts, so every Kina counts the same; the protection is
-- that at least two different Kinas (your own scan included) must agree within 35%
function NP.Weight(standing) return 1 end

------------------------------------------------------------------ announcing your scan
local function myStanding()
  local m = C.Rep and C.Rep.Mine and C.Rep.Mine()
  return m and m.standing or "Unproven"
end
function NP.Announce()
  if not NP.Enabled() then return end
  local m = C.market
  if not (m and m.scanTime and m.items) then return end
  if C.Now() - m.scanTime > NP.MAX_AGE then return end
  local n = 0
  for _, mi in pairs(m.items) do if mi.m and mi.m > 0 then n = n + 1 end end
  if n == 0 then return end
  Net().Broadcast(string.format("PS|%s|%s|%s", b36(m.scanTime), b36(n), myStanding()))
end
if C.OnMarket then C.OnMarket(function() if C.After then C.After(5, NP.Announce) end end) end
C.On("PLAYER_LOGIN", function() if C.After then C.After(40, NP.Announce) end end)

------------------------------------------------------------------ asking
-- the newest prices you already have (your scan, your guild's, or the network's)
function NP.NewestHave()
  local t = (C.market and C.market.scanTime) or 0
  if C.Share and C.Share.NewestScan then local g = C.Share.NewestScan(); if g and g > t then t = g end end
  for _, s in pairs(store()) do if (s.t or 0) > t then t = s.t end end
  return t
end
local asks = {}       -- when we asked, this window (up to 3 different players)
local function onScanOffer(from, f)
  if not NP.Enabled() then return end
  sharer(from)
  local t, n, st = n36(f[2]), n36(f[3], 100000), f[4]
  if not (t and n and n > 0) then return end
  if C.Now() - t > NP.MAX_AGE or t > C.Now() + 3600 then return end
  if NP.Weight(st) <= 0 then return end -- a negative standing: not worth asking
  -- newer than your own scan (agreement needs a few players, so other network scans
  -- don't stop it), and not someone already asked
  local own = math.max((C.market and C.market.scanTime) or 0, (C.Share and C.Share.NewestScan and C.Share.NewestScan()) or 0)
  if t < own + NP.NEWER_BY then return end
  local have = store()[from:lower()]
  if have and (have.t or 0) >= t then return end
  local now = C.Now()
  for i = #asks, 1, -1 do if now - asks[i] > NP.ASK_EVERY then table.remove(asks, i) end end
  if #asks >= 3 then return end
  asks[#asks + 1] = now
  -- 1.0.9: asked on the channel, addressed by name (a direct message can't reach someone on
  -- a connected realm when the game doesn't say which realm they're on)
  Net().Broadcast("PQ|" .. b36(t) .. "|" .. ((from:match("^(%S+)") or from):lower()))
end
NP._offer = onScanOffer

------------------------------------------------------------------ packing a scan small
-- 1.0.7 (Taylor: "much smaller packages"): about 4 letters an item instead of ~15.
--  * 92 safe letters (printable, no "|" or "\\")
--  * items in number order; each item is the gap from the one before (1 letter; letter 0
--    then 3 letters is a jump to an exact number)
--  * the price as a step on a scale accurate to 0.3% (2 letters), the number listed
--    roughly (1 letter)
-- Every message starts fresh, so a lost message only loses its own ~60 items.
local ALPHA = {}
for c = 33, 126 do if c ~= 124 and c ~= 92 then ALPHA[#ALPHA + 1] = string.char(c) end end
local B = #ALPHA -- 92
local VAL = {}
for i, ch in ipairs(ALPHA) do VAL[ch] = i - 1 end
local LNMAX = math.log(1e11)        -- prices up to 10 million gold
local PSTEPS = B * B - 1
local QMAX = math.log(100000)
NP.Codec = {}
local function enc(n, width)
  local t = {}
  for i = width, 1, -1 do local d = n % B; t[i] = ALPHA[d + 1]; n = (n - d) / B end
  return table.concat(t)
end
local function dec(s, pos, width)
  local n = 0
  for i = pos, pos + width - 1 do
    local v = VAL[s:sub(i, i)]
    if not v then return nil end
    n = n * B + v
  end
  return n
end
function NP.Codec.Price(p)
  if p < 1 then p = 1 end
  return math.min(PSTEPS, math.floor(math.log(p) / LNMAX * PSTEPS + 0.5))
end
function NP.Codec.UnPrice(c) return math.floor(math.exp(c / PSTEPS * LNMAX) + 0.5) end
function NP.Codec.Qty(q)
  if not q or q <= 0 then return 0 end
  return math.min(B - 1, 1 + math.floor(math.log(q) / QMAX * (B - 2) + 0.5))
end
function NP.Codec.UnQty(c) if c == 0 then return 0 end; return math.floor(math.exp((c - 1) / (B - 2) * QMAX) + 0.5) end
-- rows: sorted { {id, price, qty} } -> list of payload strings (each <= maxLen)
function NP.Codec.Pack(rows, maxLen)
  local out, cur, prev = {}, {}, nil
  local len = 0
  for _, r in ipairs(rows) do
    local gap = prev and (r[1] - prev) or nil
    local head
    if gap and gap >= 1 and gap < B then head = ALPHA[gap + 1] else head = ALPHA[1] .. enc(r[1], 3) end
    local piece = head .. enc(NP.Codec.Price(r[2]), 2) .. ALPHA[NP.Codec.Qty(r[3]) + 1]
    if len + #piece > maxLen then
      out[#out + 1] = table.concat(cur); cur, len = {}, 0
      head = ALPHA[1] .. enc(r[1], 3) -- every message starts fresh
      piece = head .. enc(NP.Codec.Price(r[2]), 2) .. ALPHA[NP.Codec.Qty(r[3]) + 1]
    end
    cur[#cur + 1] = piece; len = len + #piece; prev = r[1]
  end
  if #cur > 0 then out[#out + 1] = table.concat(cur) end
  return out
end
-- price levels 2 and 3 (the cheapest is in the scan itself): per item the id (gap or jump), then
-- up to two levels of price (2 letters) and how many (1 letter); "!" (letter 0) ends an item early
function NP.Codec.PackLevels(rows, items, maxLen)
  local out, cur, prev, len = {}, {}, nil, 0
  for _, r in ipairs(rows) do
    local l = items[r[1]] and items[r[1]].l
    if type(l) == "table" and l[2] then
      local body = ""
      for k = 2, 3 do
        local st = l[k]
        if st and st[1] then body = body .. enc(NP.Codec.Price(st[1]), 2) .. ALPHA[NP.Codec.Qty(st[2] or 1) + 1] end
      end
      if not l[3] then body = body .. ALPHA[1] .. ALPHA[1] .. ALPHA[1] end -- (one level only: padded)
      local gap = prev and (r[1] - prev) or nil
      local head = (gap and gap >= 1 and gap < B) and ALPHA[gap + 1] or (ALPHA[1] .. enc(r[1], 3))
      local piece = head .. body
      if len + #piece > maxLen then
        out[#out + 1] = table.concat(cur); cur, len = {}, 0
        piece = ALPHA[1] .. enc(r[1], 3) .. body
      end
      cur[#cur + 1] = piece; len = len + #piece; prev = r[1]
    end
  end
  if #cur > 0 then out[#out + 1] = table.concat(cur) end
  return out
end
-- into[id].l = { {price, qty} x up to 3 } (level 1 from the row the scan already gave)
function NP.Codec.UnpackLevels(s, into)
  local pos, prev, n = 1, nil, 0
  while pos <= #s do
    local g = VAL[s:sub(pos, pos)]
    if g == nil then return n end
    local id
    if g == 0 then id = dec(s, pos + 1, 3); pos = pos + 4
    else if not prev then return n end; id = prev + g; pos = pos + 1 end
    if not id then return n end
    local lv = {}
    for k = 1, 2 do
      local pc, qc = dec(s, pos, 2), dec(s, pos + 2, 1)
      if not (pc and qc) then return n end
      pos = pos + 3
      if not (pc == 0 and qc == 0) then lv[#lv + 1] = { NP.Codec.UnPrice(pc), NP.Codec.UnQty(qc) } end
    end
    local row = into[id]
    if row and #lv > 0 then
      row.l = { { row.m, row.q or 1 } }
      for _, st in ipairs(lv) do row.l[#row.l + 1] = st end
      n = n + 1
    end
    prev = id
  end
  return n
end
function NP.Codec.Unpack(s, into)
  local pos, prev, n = 1, nil, 0
  while pos <= #s do
    local g = VAL[s:sub(pos, pos)]
    if g == nil then return n end
    local id
    if g == 0 then id = dec(s, pos + 1, 3); pos = pos + 4
    else if not prev then return n end; id = prev + g; pos = pos + 1 end
    local pc, qc = dec(s, pos, 2), dec(s, pos + 2, 1)
    if not (id and pc and qc) then return n end
    pos = pos + 3
    local price = NP.Codec.UnPrice(pc)
    into[id] = { m = price, d = price, q = NP.Codec.UnQty(qc) }
    prev = id; n = n + 1
  end
  return n
end

------------------------------------------------------------------ sending: once, to everyone
-- An ask makes the holder send its scan once in the Kina room (not to each asker): every
-- Kina that wants newer prices takes it from the same messages. At most once per 30
-- minutes per scan. Items that sell go first, then the rest of the scan.
NP.RESEND_GAP = 30 * 60
local lastSent = { t = 0, at = 0 }
local MAXP = 255 - 50 -- 2.0: room for a relay to wrap it (W|who|...)
function NP.SendScan()
  local m = C.market
  if not (NP.Enabled() and m and m.scanTime and m.items) then return false end
  if lastSent.t == m.scanTime and C.Now() - lastSent.at < NP.RESEND_GAP then return false end
  lastSent.t, lastSent.at = m.scanTime, C.Now()
  local vel = m.vel or {}
  local selling, rest = {}, {}
  for id, mi in pairs(m.items) do
    if mi.m and mi.m > 0 then
      local row = { id, mi.m, mi.q or 0 }
      if vel[id] and (vel[id].v or 0) > 0 then selling[#selling + 1] = row else rest[#rest + 1] = row end
    end
  end
  local function byId(a, b) return a[1] < b[1] end
  table.sort(selling, byId); table.sort(rest, byId)
  local parts = NP.Codec.Pack(selling, MAXP)
  for _, p in ipairs(NP.Codec.Pack(rest, MAXP)) do parts[#parts + 1] = p end
  local tt = b36(m.scanTime)
  Net().Broadcast(string.format("PZB|%s|%s|%s", tt, b36(#parts), myStanding()))
  for k, p in ipairs(parts) do Net().BroadcastBulk("PZ|" .. tt .. "|" .. p) end
  -- 2.5.0 (from Advanced Market Tool, which sends each item's cheapest 10-15 price levels): the
  -- next two price levels of every item that sells, in their own messages ("PL"). Older Kinas
  -- skip them; the cheapest price still arrives in the parts above.
  local lv = NP.Codec.PackLevels(selling, m.items, MAXP)
  for _, p in ipairs(lv) do Net().BroadcastBulk("PL|" .. tt .. "|" .. p) end
  Net().BroadcastBulk("PZE|" .. tt .. "|" .. b36(#parts))
  if C.NetNote then pcall(C.NetNote, string.format("sent your AH scan to every Kina: %d items in %d messages (about %d s)", #selling + #rest, #parts + 2, #parts + 2)) end
  return true
end
local answered = {}
local function onAsk(from, f)
  if not NP.Enabled() then return end
  local m = C.market
  local t = n36(f[2])
  -- an ask on the channel names who it's for (first name); a direct ask (older Kinas) doesn't
  local to = f[3]
  if to and to ~= "" then
    local me = ((UnitName and UnitName("player") or ""):match("^(%S+)") or ""):lower()
    if to ~= me then return end
  end
  if not (m and m.scanTime and t == m.scanTime) then return end
  local now = C.Now()
  for i = #answered, 1, -1 do if now - answered[i] >= NP.ANSWER_WINDOW then table.remove(answered, i) end end
  if #answered >= NP.ANSWER_MAX then return end
  answered[#answered + 1] = now
  if NP.SendScan() then NP.stats.answered = NP.stats.answered + 1 end
end

------------------------------------------------------------------ receiving (anyone listening)
local incoming = {}
local function wantsFrom(from, t)
  if not NP.Enabled() then return false end
  if C.Now() - t > NP.MAX_AGE or t > C.Now() + 3600 then return false end
  local own = math.max((C.market and C.market.scanTime) or 0, (C.Share and C.Share.NewestScan and C.Share.NewestScan()) or 0)
  if t < own + NP.NEWER_BY then return false end
  local have = store()[from:lower()]
  return not (have and (have.t or 0) >= t)
end
local function onBegin(from, f)
  sharer(from)
  local t, n, st = n36(f[2]), n36(f[3], 5000), f[4]
  if not (t and n) or NP.Weight(st) <= 0 or not wantsFrom(from, t) then return end
  incoming[from:lower()] = { t = t, st = st, rows = {}, parts = 0, want = n }
end
local function onPart(from, f, raw)
  local p = incoming[from:lower()]
  local t = n36(f[2])
  if not (p and t == p.t) then return end
  -- the payload is everything after the second "|" (its letters never include "|")
  local payload = raw:match("^PZ|[^|]*|(.*)$") or ""
  NP.Codec.Unpack(payload, p.rows)
  p.parts = p.parts + 1
end
local function onLevels(from, f, raw)
  local p = incoming[from:lower()]
  local t = n36(f[2])
  if not (p and t == p.t) then return end
  NP.Codec.UnpackLevels(raw:match("^PL|[^|]*|(.*)$") or "", p.rows)
end
local function onFinish(from, f)
  local key = from:lower()
  local p = incoming[key]
  local t = n36(f[2])
  if not (p and t == p.t) then return end
  incoming[key] = nil
  local count = 0
  for _ in pairs(p.rows) do count = count + 1 end
  if count == 0 then return end
  countGot(count)
  local s = store()
  s[key] = { name = from, t = p.t, st = p.st, items = p.rows, got = C.Now(), mkey = C.MarketKey and C.MarketKey() }
  local list = {}
  for k, v in pairs(s) do list[#list + 1] = { k = k, t = v.t or 0 } end
  table.sort(list, function(a, b) return a.t > b.t end)
  for i = NP.MAX_SOURCES + 1, #list do s[list[i].k] = nil end
  NP.Invalidate()
  if C.Share and C.Share.InvalidateMarket then C.Share.InvalidateMarket() end
  if C.NetNote then pcall(C.NetNote, string.format("got an AH scan on the Kina network: %d items from a Kina user", count)) end
  -- 2.5.0 (Taylor: "their name should not be included"): never who sent it
  C.Print(string.format("got AH prices from the Kina network (%d items from a Kina user). The freshest prices win.", count))
end

------------------------------------------------------------------ agreeing
-- One snapshot built from every network scan: per item, the middle price of the scans,
-- kept only where scans from at least two players (weighted by standing) agree within 35%.
local cons
function NP.Invalidate() cons = nil end
function NP.Snapshot()
  if not NP.Enabled() then return nil end
  if cons ~= nil then return cons or nil end
  local now, mk = C.Now(), C.MarketKey and C.MarketKey()
  local by = {}
  local newest = 0
  -- 1.0.9: your own scan is one of the voices (with one other Kina, two can agree)
  local m = C.market
  if m and m.items and m.scanTime and now - m.scanTime < NP.MAX_AGE then
    for id, mi in pairs(m.items) do
      if mi.m and mi.m > 0 then
        by[id] = by[id] or {}
        table.insert(by[id], { m = mi.m, row = mi, w = 1, t = m.scanTime, who = "(you)" })
      end
    end
  end
  for _, s in pairs(store()) do
    if s.items and now - (s.t or 0) < NP.MAX_AGE and (not mk or not s.mkey or s.mkey == mk) then
      local w = NP.Weight(s.st)
      if w > 0 then
        for id, mi in pairs(s.items) do
          by[id] = by[id] or {}
          table.insert(by[id], { m = mi.m, row = mi, w = w, t = s.t, who = s.name })
        end
      end
    end
  end
  -- 2.2.3 (Taylor, Dec 5: "open up the scans to no double confirmation"): the freshest scan of an
  -- item wins, even from one Kina. Two had to agree within 35% before, so a real price move over
  -- 35% was thrown out and an old price stayed. One guard stays: a price over 10x away from what
  -- two or more other scans say is ignored (a made-up scan can't move a price that far).
  local items = {}
  local count = 0
  for id, list in pairs(by) do
    table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
    local pick
    for k, e in ipairs(list) do
      local others = {}
      for k2, o in ipairs(list) do if k2 ~= k and o.who ~= e.who then others[#others + 1] = o.m end end
      local ok = true
      if #others >= 2 then
        table.sort(others)
        local mid = others[math.ceil(#others / 2)]
        if mid > 0 and (e.m > mid * 10 or e.m < mid / 10) then ok = false end
      end
      if ok then pick = e; break end
    end
    -- 2.5.0 (from Advanced Market Tool: a shared price over 3x off "is ignored until another
    -- player sends a similar price"): a new price over 3x away from the last one Kina had, from
    -- another Kina, waits as "unconfirmed" until a second Kina's scan backs it up (within 35%).
    -- Real swings still come through, one confirming scan later; one edited Kina can't set them.
    local pending
    if pick and pick.who ~= "(you)" then
      local prevE
      for _, e in ipairs(list) do if e ~= pick and e.who ~= pick.who then prevE = e; break end end
      if prevE and prevE.m > 0 and (pick.m > prevE.m * 3 or pick.m < prevE.m / 3) then
        local backed = false
        for _, e in ipairs(list) do
          if e ~= pick and e.who ~= pick.who and math.abs(e.m - pick.m) <= pick.m * NP.AGREE then backed = true; break end
        end
        if not backed then pending, pick = pick.m, prevE end
      end
    end
    if pick then
      local people = {}
      for _, e in ipairs(list) do people[e.who or "?"] = true end
      local n = 0
      for _ in pairs(people) do n = n + 1 end
      items[id] = { m = pick.m, d = pick.row.d or pick.m, q = pick.row.q or 0, n = pick.row.n or 0, net = n, t = pick.t,
        l = type(pick.row.l) == "table" and pick.row.l or nil, pending = pending }
      if pick.t > newest then newest = pick.t end
      count = count + 1
    end
  end
  -- 2.5.0: single items other Kinas answered for you (NP.Want) are the freshest of all
  for id, r in pairs(NP.ItemStore()) do
    if type(r) == "table" and r.m and (r.t or 0) > 0 and now - (r.t or 0) < NP.MAX_AGE and (not mk or not r.mkey or r.mkey == mk) then
      local have = items[id]
      if not have or (r.t or 0) > (have.t or 0) then
        items[id] = { m = r.m, d = r.m, q = r.q or 0, n = 0, net = r.net or 1, t = r.t, l = r.l }
        if not have then count = count + 1 end
        if r.t > newest then newest = r.t end
      end
    end
  end
  if count == 0 then cons = false; return nil end
  cons = { t = newest, items = items, name = "the Kina network", net = true }
  return cons
end

------------------------------------------------------------------ one item, now
-- 2.5.0 (from Advanced Market Tool: "if you look up a specific item, the addon asks for that one
-- directly and gets an answer in seconds"). Hovering an item whose price is over 30 minutes old
-- (or unknown) asks the network for that one item ("PI|item|the time of the price you have").
-- Any Kina with a newer scan of it answers after a short random wait, unless someone answers
-- first ("PA|item|scan time|levels"): one answer for everyone listening.
NP.WANT_OLDER = 10 * 60
local wantAt, askTimes = {}, {}
function NP.ItemStore()
  C.db.netItemPrices = type(C.db.netItemPrices) == "table" and C.db.netItemPrices or {}
  return C.db.netItemPrices
end
function NP.Want(id)
  id = tonumber(id)
  if not (id and NP.Enabled()) then return false end
  if IsInInstance and IsInInstance() then return false end
  local _, _, t = C.MarketItem(id)
  if t and C.Now() - t < NP.WANT_OLDER then return false end
  local now = GetTime and GetTime() or 0
  if wantAt[id] and now - wantAt[id] < 600 then return false end -- (once per item per 10 min)
  for i = #askTimes, 1, -1 do if now - askTimes[i] > 600 then table.remove(askTimes, i) end end
  if #askTimes >= 20 or (askTimes[#askTimes] and now - askTimes[#askTimes] < 3) then return false end
  wantAt[id] = now; askTimes[#askTimes + 1] = now
  NP.stats.asked = NP.stats.asked + 1
  Net().Broadcast("PI|" .. b36(id) .. "|" .. b36(t or 0))
  return true
end
local pendingAnswer = {}
local function packOne(mi)
  local l = type(mi.l) == "table" and mi.l or { { mi.m, mi.q or 1 } }
  local body = ""
  for k = 1, math.min(3, #l) do
    local st = l[k]
    if st and st[1] then body = body .. enc(NP.Codec.Price(st[1]), 2) .. ALPHA[NP.Codec.Qty(st[2] or 1) + 1] end
  end
  return body
end
local function onItemAsk(from, f)
  if not NP.Enabled() or (IsInInstance and IsInInstance()) then return end
  local id, have = n36(f[2], 9999999), n36(f[3]) or 0
  local m = C.market
  local mi = id and m and m.items and m.items[id]
  if not (mi and mi.m and m.scanTime) then return end
  if m.scanTime < have + 300 or C.Now() - m.scanTime > NP.MAX_AGE then return end
  if pendingAnswer[id] then return end
  local asked = GetTime and GetTime() or 0
  pendingAnswer[id] = true
  local function go()
    if not pendingAnswer[id] then return end -- (someone answered first)
    pendingAnswer[id] = nil
    Net().Broadcast("PA|" .. b36(id) .. "|" .. b36(m.scanTime) .. "|" .. packOne(mi))
    NP.stats.answered = NP.stats.answered + 1
    NP.stats.given = NP.stats.given + 1
    NP.stats.answerSecs = NP.stats.answerSecs + ((GetTime and GetTime() or 0) - asked)
  end
  if C.After then C.After(0.3 + math.random() * 1.7, go) else go() end
end
local function onItemAnswer(from, f, raw)
  sharer(from)
  local id, t = n36(f[2], 9999999), n36(f[3])
  if not (id and t) then return end
  pendingAnswer[id] = nil -- (answered: nobody else needs to)
  if not NP.Enabled() or C.Now() - t > NP.MAX_AGE or t > C.Now() + 3600 then return end
  local body = raw:match("^PA|[^|]*|[^|]*|(.*)$") or ""
  local l, pos = {}, 1
  while pos + 2 <= #body and #l < 3 do
    local pc, qc = dec(body, pos, 2), dec(body, pos + 2, 1)
    if not (pc and qc) then break end
    l[#l + 1] = { NP.Codec.UnPrice(pc), NP.Codec.UnQty(qc) }
    pos = pos + 3
  end
  if not l[1] then return end
  if NP.StoreItem(id, l, t, from) then NP.stats.itemAnswers = NP.stats.itemAnswers + 1 end
end
-- one item's fresh price into the store, and straight into the prices in use. The agreed prices
-- are patched in place, not rebuilt, so every price lookup (tooltips, Kina prices searches) stays
-- instant however many answers arrive.
local storeCount = 0
function NP.StoreItem(id, l, t, from)
  local st = NP.ItemStore()
  local have = st[id]
  if have and (have.t or 0) >= t then return false end
  -- adversarial review: an answer over 3x away from the price Kina already uses waits for a
  -- second Kina (another answer within 35%), like shared scans do: one tampered Kina answering
  -- everyone's asks can't set a price
  local cur = C.MarketItem and C.MarketItem(id)
  local m = l[1][1]
  -- net: how many Kinas stand behind this price (2 = a second one agreed); it carries over
  -- while the price stays near one that was already backed
  local net = 1
  if cur and cur.m and cur.m > 0 and (m > cur.m * 3 or m < cur.m / 3) then
    local pend = have and have.pend
    local who = tostring(from or "?"):lower()
    if not (pend and pend.who ~= who and math.abs(pend.m - m) <= m * NP.AGREE) then
      st[id] = st[id] or { m = cur.m, q = cur.q, t = 0, got = C.Now() }
      st[id].pend = { m = m, who = who, t = t }
      if cons and cons.items and cons.items[id] then cons.items[id].pending = m end
      return false
    end
    net = 2
  elseif cur and (cur.net or 0) >= 2 then net = 2 end
  if not have then storeCount = storeCount + 1 end
  st[id] = { m = l[1][1], q = l[1][2], l = l, t = t, got = C.Now(), mkey = C.MarketKey and C.MarketKey(), net = net }
  -- 2.5.5: a network price is a point on the item's price graph too
  if C.PriceHist then pcall(C.PriceHist.NoteNet, id, l[1][1], l[1][2], t) end
  -- (at most 800: the oldest go, checked now and then rather than on every answer)
  if storeCount > 820 then
    local list = {}
    for k, v in pairs(st) do list[#list + 1] = { k = k, g = v.got or 0 } end
    table.sort(list, function(x, y) return x.g > y.g end)
    for i = 801, #list do st[list[i].k] = nil end
    storeCount = math.min(#list, 800)
  end
  countGot(1)
  if cons and cons.items then
    local cur = cons.items[id]
    if not cur or (cur.t or 0) < t then
      cons.items[id] = { m = l[1][1], d = l[1][1], q = l[1][2] or 0, n = 0, net = net, t = t, l = l }
      if t > (cons.t or 0) then cons.t = t end
    end
  elseif cons == false then
    NP.Invalidate() -- (there were no network prices at all: build them once)
    if C.Share and C.Share.InvalidateMarket then C.Share.InvalidateMarket() end
  end
  return true
end
NP._itemAsk, NP._itemAnswer = onItemAsk, onItemAnswer

------------------------------------------------------------------ your bags, kept fresh
-- 2.5.0 (Taylor: "Make sure the network is asking for updated prices regularly on any item in
-- the inventory, prioritize these over any other scan price. These should be as close to live
-- prices as possible"; "Prioritize live-tooltip prices above all other scan items"):
--  * every 3 minutes (out of combat, outside instances) Kina asks for the items in your bags
--    whose price is over 10 minutes old: "PB|ask id|time of the newest of those prices|items"
--  * any Kina whose scan is newer answers them all in one go ("PR|scan time|ask id|items with
--    their cheapest three price levels"), after a short random wait, unless someone answers first
--  * what comes back is the freshest price for those items and wins over every older scan
--  * the game allows one full scan every 15 minutes per account, so "live" is the newest scan
--    any Kina on the realm has made: with a handful of Kinas online, minutes old
--  * a tooltip ask (PI) goes out at the front of the queue; bag asks wait their turn behind it
NP.BAG_EVERY = 180
NP.BAG_OLDER = 10 * 60
NP.BAG_MAX = 40          -- items per ask
local function bagWanted()
  local out = {}
  local items = C.BagItems and C.BagItems() or {}
  local newest = 0
  for id, e in pairs(items) do
    if not e.bound then
      local r = C.Item and C.Item(id)
      if not (r and (r.bind == 1 or r.bind == 4)) then
        local _, _, t = C.MarketItem(id)
        if not t or C.Now() - t > NP.BAG_OLDER then
          out[#out + 1] = id
          if t and t > newest then newest = t end
        end
      end
    end
  end
  table.sort(out)
  return out, newest
end
NP._bagWanted = bagWanted
local bagAsk, lastBag = 0, 0
function NP.AskBags(force)
  if not NP.Enabled() then return false end
  if IsInInstance and IsInInstance() then return false end
  if InCombatLockdown and InCombatLockdown() then return false end
  local now = GetTime and GetTime() or 0
  if not force and now - lastBag < NP.BAG_EVERY then return false end
  lastBag = now
  local ids, newest = bagWanted()
  if #ids == 0 then return false end
  bagAsk = (bagAsk % 1295) + 1
  local tag = b36(bagAsk + math.random(0, 1295) * 1296)
  for i = 1, #ids, NP.BAG_MAX do
    local part = {}
    for k = i, math.min(#ids, i + NP.BAG_MAX - 1) do part[#part + 1] = b36(ids[k]) end
    Net().BroadcastBulk("PB|" .. tag .. "|" .. b36(newest) .. "|" .. table.concat(part, ","))
  end
  NP.stats.asked = NP.stats.asked + #ids
  return true
end
-- items with levels: per item the id (gap or jump), how many levels (1 letter), then each level
function NP.Codec.PackItems(list, maxLen)
  local out, cur, prev, len = {}, {}, nil, 0
  for _, it in ipairs(list) do
    local l = it.l
    local n = math.min(3, #l)
    local body = ALPHA[n + 1]
    for k = 1, n do body = body .. enc(NP.Codec.Price(l[k][1]), 2) .. ALPHA[NP.Codec.Qty(l[k][2] or 1) + 1] end
    local gap = prev and (it.id - prev) or nil
    local piece = ((gap and gap >= 1 and gap < B) and ALPHA[gap + 1] or (ALPHA[1] .. enc(it.id, 3))) .. body
    if len + #piece > maxLen then
      out[#out + 1] = table.concat(cur); cur, len = {}, 0
      piece = ALPHA[1] .. enc(it.id, 3) .. body
    end
    cur[#cur + 1] = piece; len = len + #piece; prev = it.id
  end
  if #cur > 0 then out[#out + 1] = table.concat(cur) end
  return out
end
function NP.Codec.UnpackItems(s)
  local out, pos, prev = {}, 1, nil
  while pos <= #s do
    local g = VAL[s:sub(pos, pos)]
    if g == nil then break end
    local id
    if g == 0 then id = dec(s, pos + 1, 3); pos = pos + 4
    else if not prev then break end; id = prev + g; pos = pos + 1 end
    local n = VAL[s:sub(pos, pos)]
    if not (id and n and n >= 1 and n <= 3) then break end
    pos = pos + 1
    local l = {}
    for _ = 1, n do
      local pc, qc = dec(s, pos, 2), dec(s, pos + 2, 1)
      if not (pc and qc) then return out end
      l[#l + 1] = { NP.Codec.UnPrice(pc), NP.Codec.UnQty(qc) }
      pos = pos + 3
    end
    out[#out + 1] = { id = id, l = l }
    prev = id
  end
  return out
end
-- 2.5.48 (Taylor: "I need my professions pages prices to always be up to date, these should be
-- second priority after inventory prices, and both should always, always remain updated"):
-- while a profession window is open, every item it shows (finished items and reagents) whose price
-- is over 10 minutes old, or that has no price at all, goes out the same way as the bags, right
-- behind them: on opening, then every minute. Items never seen listed are asked for too.
-- 2.5.48b (Taylor: "Profession window prices need to be kept fresh at all times whether the
-- window is open or not"): every recipe any of your characters knows (what it makes and what
-- goes into it) is kept fresh the same way all the time, every 3 minutes, behind the bags;
-- while a profession window is open its items go every minute.
NP.PROF_EVERY = 60
NP.PROF_IDLE = 180
local knownSet, knownAt = nil, 0
function NP.ResetKnown() knownSet = nil end
function NP.KnownCraftItems()
  local now = GetTime and GetTime() or 0
  if knownSet and now - knownAt < 600 then return knownSet end
  local set = {}
  local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
  local mine = {}
  for spell in pairs(C.char and C.char.known or {}) do mine[spell] = true end
  for spell, r in pairs(C.db and C.db.recipes or {}) do
    if type(r) == "table" and type(r.owners) == "table" and next(r.owners) then mine[spell] = true end
  end
  for spell in pairs(mine) do
    local r = cat[spell]
    if r and r.out then
      set[r.out] = true
      for rid in pairs(r.reagents or {}) do set[rid] = true end
    end
  end
  knownSet, knownAt = set, now
  return set
end
local profWanted, lastProf = {}, 0
function NP.WantProf(id)
  id = tonumber(id)
  if id and id > 0 and id < 10000000 and id == math.floor(id) then profWanted[id] = true end
end
local function profIds()
  local out, newest = {}, 0
  local seen = {}
  local function add(id)
    if seen[id] then return end
    seen[id] = true
    local r = C.Item and C.Item(id)
    if r and (r.bind == 1 or r.bind == 4) then return end
    local _, _, t = C.MarketItem(id)
    if not t or C.Now() - t > NP.BAG_OLDER then
      out[#out + 1] = id
      if t and t > newest then newest = t end
    end
  end
  local cp = C.CraftPrices
  for id in pairs(cp and cp.shownIds or {}) do add(id) end
  for id in pairs(profWanted) do add(id) end
  for id in pairs(NP.KnownCraftItems()) do add(id) end
  table.sort(out)
  -- 2.5.54 (Taylor: the gathering list's prices "should be the third priority"): after your bag
  -- items and your recipes, every herb or ore for the gathering professions this character has
  local M = C.MinimapNodes
  if M and M.ItemsOf and M.Skill then
    for _, prof in ipairs({ "Herbalism", "Mining" }) do
      if M.Skill(prof) then for _, it in ipairs(M.ItemsOf(prof)) do add(it.item) end end
    end
  end
  return out, newest
end
NP._profIds = profIds
function NP.AskProf(force)
  if not NP.Enabled() then return false end
  if IsInInstance and IsInInstance() then return false end
  if InCombatLockdown and InCombatLockdown() then return false end
  local cp = C.CraftPrices
  local open = cp and cp.Shown and cp.Shown() > 0
  local now = GetTime and GetTime() or 0
  if not force and now - lastProf < (open and NP.PROF_EVERY or NP.PROF_IDLE) then return false end
  if now - lastBag < 2 then return false end -- (the bag ask goes first; this one follows)
  lastProf = now
  local ids, newest = profIds()
  profWanted = {}
  if #ids == 0 then return false end
  bagAsk = (bagAsk % 1295) + 1
  local tag = b36(bagAsk + math.random(0, 1295) * 1296)
  for i = 1, #ids, NP.BAG_MAX do
    local part = {}
    for k = i, math.min(#ids, i + NP.BAG_MAX - 1) do part[#part + 1] = b36(ids[k]) end
    Net().BroadcastBulk("PB|" .. tag .. "|" .. b36(newest) .. "|" .. table.concat(part, ","))
  end
  NP.stats.asked = NP.stats.asked + #ids
  return true
end
local pendingBag = {}
local function onBagAsk(from, f)
  if not NP.Enabled() or (IsInInstance and IsInInstance()) then return end
  local tag, have = f[2], n36(f[3]) or 0
  local m = C.market
  if not (tag and m and m.items and m.scanTime) then return end
  if m.scanTime < have + 300 or C.Now() - m.scanTime > NP.MAX_AGE then return end
  local list = {}
  for piece in tostring(f[4] or ""):gmatch("[^,]+") do
    local id = n36(piece, 9999999)
    local mi = id and m.items[id]
    if mi and mi.m then list[#list + 1] = { id = id, l = type(mi.l) == "table" and mi.l or { { mi.m, mi.q or 1 } } } end
    if #list >= NP.BAG_MAX then break end
  end
  if #list == 0 or pendingBag[tag] then return end
  table.sort(list, function(x, y) return x.id < y.id end)
  pendingBag[tag] = true
  local asked = GetTime and GetTime() or 0
  local function go()
    if not pendingBag[tag] then return end
    pendingBag[tag] = nil
    for _, p in ipairs(NP.Codec.PackItems(list, MAXP - 20)) do Net().BroadcastBulk("PR|" .. b36(m.scanTime) .. "|" .. tag .. "|" .. p) end
    NP.stats.answered = NP.stats.answered + 1
    NP.stats.given = NP.stats.given + 1
    NP.stats.answerSecs = NP.stats.answerSecs + ((GetTime and GetTime() or 0) - asked)
  end
  if C.After then C.After(0.5 + math.random() * 2.5, go) else go() end
end
local function onBagAnswer(from, f, raw)
  sharer(from)
  local t, tag = n36(f[2]), f[3]
  if tag then pendingBag[tag] = nil end -- (answered: nobody else needs to)
  if not (t and NP.Enabled()) or C.Now() - t > NP.MAX_AGE or t > C.Now() + 3600 then return end
  local body = raw:match("^PR|[^|]*|[^|]*|(.*)$") or ""
  for _, it in ipairs(NP.Codec.UnpackItems(body)) do NP.StoreItem(it.id, it.l, t, from) end
end
NP._bagAsk, NP._bagAnswer = onBagAsk, onBagAnswer
-- the clock: a look every 30 seconds, an ask at most every 3 minutes
if C.After then
  local function tick() pcall(NP.AskBags); C.After(30, tick) end
  C.After(60, tick)
  -- the profession window's ask: checked every 10 seconds, sent at most once a minute (and as
  -- soon as a profession window opens)
  local wasOpen = false
  local function ptick()
    local cp = C.CraftPrices
    local open = cp and cp.Shown and cp.Shown() > 0
    pcall(NP.AskProf, open and not wasOpen)
    wasOpen = open
    C.After(10, ptick)
  end
  C.After(15, ptick)
end

------------------------------------------------------------------ start
if C.After then
  C.After(0, function()
    local N = Net()
    if not N then return end
    N.On("PS", onScanOffer)
    N.On("PQ", onAsk)
    N.On("PZB", onBegin)
    N.On("PZ", onPart)
    N.On("PZE", onFinish)
    N.On("PL", onLevels)
    N.On("PI", onItemAsk)
    N.On("PA", onItemAnswer)
    N.On("PB", onBagAsk)
    N.On("PR", onBagAnswer)
  end)
end

-- for the scan bar: when the network's agreed prices are the freshest
function NP.Freshest()
  local c = NP.Snapshot()
  if not (c and c.t) then return nil end
  local who = {}
  for _, st in pairs(store()) do if st.t and C.Now() - st.t < NP.MAX_AGE then who[#who + 1] = st end end
  return c.t, #who
end
