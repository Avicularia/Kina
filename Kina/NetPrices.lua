-- Kina











local _, C = ...
local NP = {}



function NP.Rows(l, q)
  local n = type(l) == "table" and #l or 0
  if n == 0 and (tonumber(q) or 0) > 0 then n = 1 end
  return n
end






function NP.Depth(l, q)
  local units, lists = 0, 0
  if type(l) == "table" then
    for _, st in ipairs(l) do
      if type(st) == "table" then units = units + (tonumber(st[2]) or 1); lists = lists + (tonumber(st[3]) or 1) end
    end
  end
  return math.max(units, tonumber(q) or 0), math.max(lists, NP.Rows(l, q))
end
C.NetPrices = NP
NP.MAX_AGE = 3 * 86400
NP.MAX_SOURCES = 8
NP.AGREE = 0.35
NP.NEED_WEIGHT = 1
NP.ASK_EVERY = 20 * 60
NP.ANSWER_MAX = 3
NP.ANSWER_WINDOW = 10 * 60
NP.NEEDY_GAP = 3 * 60
NP.NEWER_BY = 10 * 60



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


function NP.Weight(standing) return 1 end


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
  for _, mi in pairs(m.items) do if mi.m and mi.m > 0 and not mi.t then n = n + 1 end end
  if n == 0 then return end
  Net().Broadcast(string.format("PS|%s|%s|%s", b36(m.scanTime), b36(n), myStanding()))
end
if C.OnMarket then C.OnMarket(function() if C.After then C.After(5, NP.Announce) end end) end
C.On("PLAYER_LOGIN", function() if C.After then C.After(40, NP.Announce) end end)



function NP.NewestHave()
  local t = (C.market and C.market.scanTime) or 0
  if C.Share and C.Share.NewestScan then local g = C.Share.NewestScan(); if g and g > t then t = g end end
  for _, s in pairs(store()) do if (s.t or 0) > t then t = s.t end end
  return t
end


function NP.Empty() return NP.NewestHave() == 0 end
local asks = {}






NP._askFull = {}
local netNewest, askedFor, heardAsk, holdUntil = 0, {}, {}, 0
local pqHeard, began = {}, {}
local disc = { bag = { n = 0, next = 0 }, prof = { n = 0, next = 0 } }
local function gtime() return GetTime and GetTime() or 0 end
local function noteScan(t) if t and t > netNewest and t <= C.Now() + 3600 then netNewest = t end end
local function hold(secs) holdUntil = math.max(holdUntil, gtime() + (secs or 240)) end
NP._net = function() return netNewest, holdUntil end

local function gate(ids, kind)
  local now = gtime()
  if now < holdUntil then return {} end
  if netNewest == 0 then
    if now < disc[kind].next then return {} end
    return ids, true
  end
  local out = {}
  for _, id in ipairs(ids) do
    local _, _, t = C.MarketItem(id)
    if (t or 0) < netNewest - 300 and askedFor[id] ~= netNewest and not (heardAsk[id] and now - heardAsk[id] < 20) then out[#out + 1] = id end
  end
  return out
end
local function markAsked(ids, kind, discovering)
  if discovering then
    local d = disc[kind]
    d.n = d.n + 1; d.next = gtime() + math.min(1800, 180 * 2 ^ (d.n - 1))
  else
    for _, id in ipairs(ids) do askedFor[id] = netNewest end
  end
end
local function onScanOffer(from, f)
  if not NP.Enabled() then return end
  sharer(from)
  local t, n, st = n36(f[2]), n36(f[3], 100000), f[4]
  if not (t and n and n > 0) then return end
  if C.Now() - t > NP.MAX_AGE or t > C.Now() + 3600 then return end
  noteScan(t)
  NP._heard(from, t, f)
  if NP.Weight(st) <= 0 then return end




  local own = NP.NewestHave()
  if t < own + NP.NEWER_BY then return end
  local have = store()[from:lower()]
  if have and (have.t or 0) >= t then return end



  local function go()
    local mine = have and have.whole and have.t or nil
    local heard = pqHeard[t]

    if began[t] or heard == true or (heard and heard == mine) then return end
    local now = C.Now()
    local empty = NP.Empty()
    for i = #asks, 1, -1 do if now - asks[i] > NP.ASK_EVERY then table.remove(asks, i) end end
    if #asks >= 3 and not empty then return end
    asks[#asks + 1] = now
    hold()


    Net().Broadcast("PQ|" .. b36(t) .. "|" .. ((from:match("^(%S+)") or from):lower()) .. (mine and ("|d|" .. b36(mine)) or (empty and "|f|n" or "|f")))
  end
  NP._askFull[from:lower()] = function() have = nil; pqHeard[t] = nil; go() end

  if C.After then C.After(NP.Empty() and (0.2 + math.random() * 0.3) or (0.5 + math.random() * 5.5), go) else go() end
end
NP._offer = onScanOffer


local seekN = 0
function NP.Seek()
  if not NP.Enabled() or not NP.Empty() then seekN = 0; return false end
  local sent = false
  if not (NP.Incoming and NP.Incoming()) then
    for i = #asks, 1, -1 do asks[i] = nil end
    Net().Broadcast("PW|" .. b36(0) .. "|n")
    sent = true
  end
  seekN = seekN + 1
  if C.After then C.After(math.min(900, 60 * 2 ^ (seekN - 1)), NP.Seek) end
  return sent
end
C.On("PLAYER_LOGIN", function() if C.After then C.After(45, NP.Seek) end end)




local offers = {}
function NP._heard(from, t, f) offers[from] = { t = t, f = f } end
local wantAt, lastTold = -999, -999
NP.WANT_EVERY = 30
function NP.FetchNewest()
  if not NP.Enabled() then return "off" end
  local own, best = NP.NewestHave(), nil
  for from, o in pairs(offers) do if o.t >= own + NP.NEWER_BY and C.Now() - o.t < NP.MAX_AGE and (not best or o.t > best.o.t) then best = { from = from, o = o } end end
  if gtime() - wantAt < NP.WANT_EVERY then return "asking" end
  wantAt = gtime()
  for i = #asks, 1, -1 do asks[i] = nil end
  if best then onScanOffer(best.from, best.o.f) end
  Net().Broadcast("PW|" .. b36(own))
  return "asking"
end
local function onWant(_, f)
  if not NP.Enabled() then return end
  local t, m = n36(f[2]), C.market
  local needy = f[3] == "n"
  if not (t and m and m.scanTime and m.scanTime >= t + NP.NEWER_BY) or gtime() - lastTold < (needy and 15 or 60) then return end
  lastTold = gtime()
  local newest = netNewest
  local function tell() if netNewest <= math.max(newest, m.scanTime) then NP.Announce() end end
  if C.After then C.After(0.3 + math.random() * 2.5, tell) else tell() end
end
NP._onWant = onWant

function NP.FetchState()
  if gtime() - wantAt > 90 then return nil end
  local pct = NP.Incoming and NP.Incoming()
  if pct then return pct end
  return gtime() - wantAt < 12 and "asking" or (NP.NewestHave() + 15 * 60 < C.Now() and "none" or nil)
end









local ALPHA = {}
for c = 33, 126 do if c ~= 124 and c ~= 92 then ALPHA[#ALPHA + 1] = string.char(c) end end
local B = #ALPHA
local VAL = {}
for i, ch in ipairs(ALPHA) do VAL[ch] = i - 1 end
local LNMAX = math.log(1e11)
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
      head = ALPHA[1] .. enc(r[1], 3)
      piece = head .. enc(NP.Codec.Price(r[2]), 2) .. ALPHA[NP.Codec.Qty(r[3]) + 1]
    end
    cur[#cur + 1] = piece; len = len + #piece; prev = r[1]
  end
  if #cur > 0 then out[#out + 1] = table.concat(cur) end
  return out
end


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
      if not l[3] then body = body .. ALPHA[1] .. ALPHA[1] .. ALPHA[1] end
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





NP.RESEND_GAP = 30 * 60
local lastSent = { t = 0, at = 0 }
local MAXP = 255 - 50





local lastCast
local lastDelta = { t = 0 }
local function levelsBody(mi)
  local l = mi and mi.l
  if type(l) ~= "table" or not l[2] then return "" end
  local body = ""
  for k = 2, 3 do
    local st = l[k]
    if st and st[1] then body = body .. enc(NP.Codec.Price(st[1]), 2) .. ALPHA[NP.Codec.Qty(st[2] or 1) + 1] end
  end
  return body
end
function NP.SendScan(base, needy)
  local m = C.market
  if not (NP.Enabled() and m and m.scanTime and m.items) then return false end
  local vel = m.vel or {}
  local selling, rest, codes, older = {}, {}, {}, {}
  for id, mi in pairs(m.items) do
    if mi.t then older[id] = true
    elseif mi.m and mi.m > 0 then
      local row = { id, mi.m, mi.q or 0 }
      local sells = vel[id] and (vel[id].v or 0) > 0
      if sells then selling[#selling + 1] = row else rest[#rest + 1] = row end
      codes[id] = enc(NP.Codec.Price(mi.m), 2) .. ALPHA[NP.Codec.Qty(mi.q or 0) + 1] .. (sells and levelsBody(mi) or "")
    end
  end
  local function byId(a, b) return a[1] < b[1] end
  local tt = b36(m.scanTime)

  if base and lastDelta.t == m.scanTime and lastDelta.base == base then return false end

  if base and lastCast and lastCast.t == base and base ~= m.scanTime and (lastCast.n or 0) < 8 then
    if lastDelta.t == m.scanTime then return false end
    local cs, cr, gone, total = {}, {}, {}, 0
    for id in pairs(older) do codes[id] = lastCast.codes[id] end
    for _, row in ipairs(selling) do total = total + 1; if lastCast.codes[row[1]] ~= codes[row[1]] then cs[#cs + 1] = row end end
    for _, row in ipairs(rest) do total = total + 1; if lastCast.codes[row[1]] ~= codes[row[1]] then cr[#cr + 1] = row end end
    for id in pairs(lastCast.codes) do if not codes[id] then gone[#gone + 1] = { id, 1, 0 } end end
    if #cs + #cr + #gone <= total * 0.5 then
      table.sort(cs, byId); table.sort(cr, byId); table.sort(gone, byId)
      local parts = NP.Codec.Pack(cs, MAXP)
      for _, p in ipairs(NP.Codec.Pack(cr, MAXP)) do parts[#parts + 1] = p end
      local px = NP.Codec.Pack(gone, MAXP)
      local count = b36(#parts + #px)
      Net().Broadcast(string.format("PDB|%s|%s|%s|%s", tt, b36(base), count, myStanding()))
      for _, p in ipairs(parts) do Net().BroadcastBulk("PD|" .. tt .. "|" .. p) end
      for _, p in ipairs(px) do Net().BroadcastBulk("PX|" .. tt .. "|" .. p) end
      for _, p in ipairs(NP.Codec.PackLevels(cs, m.items, MAXP)) do Net().BroadcastBulk("PL|" .. tt .. "|" .. p) end
      Net().BroadcastBulk("PDE|" .. tt .. "|" .. count)
      lastDelta.t, lastDelta.base = m.scanTime, base
      lastCast = { t = m.scanTime, codes = codes, n = (lastCast.n or 0) + 1 }
      if C.NetNote then pcall(C.NetNote, string.format("sent what changed in your AH scan to every Kina: %d of %d items in %d messages", #cs + #cr + #gone, total, #parts + #px + 2)) end
      return true
    end
  end
  if lastSent.t == m.scanTime and C.Now() - lastSent.at < (needy and NP.NEEDY_GAP or NP.RESEND_GAP) then return false end
  lastSent.t, lastSent.at = m.scanTime, C.Now()
  table.sort(selling, byId); table.sort(rest, byId)
  local parts = NP.Codec.Pack(selling, MAXP)
  for _, p in ipairs(NP.Codec.Pack(rest, MAXP)) do parts[#parts + 1] = p end
  Net().Broadcast(string.format("PZB|%s|%s|%s", tt, b36(#parts), myStanding()))
  for k, p in ipairs(parts) do Net().BroadcastBulk("PZ|" .. tt .. "|" .. p, needy) end


  local lv = NP.Codec.PackLevels(selling, m.items, MAXP)
  for _, p in ipairs(lv) do Net().BroadcastBulk("PL|" .. tt .. "|" .. p, needy) end
  Net().BroadcastBulk("PZE|" .. tt .. "|" .. b36(#parts), needy)
  lastCast = { t = m.scanTime, codes = codes, n = 0 }
  if C.NetNote then pcall(C.NetNote, string.format("sent your AH scan to every Kina: %d items in %d messages (about %d s)", #selling + #rest, #parts + 2, #parts + 2)) end
  return true
end
local answered = {}
local function onAsk(from, f)
  if not NP.Enabled() then return end
  local m = C.market
  local t = n36(f[2])

  local askBase = (f[4] == "d") and n36(f[5]) or nil
  if t then pqHeard[t] = askBase or true; if not (m and m.scanTime == t) then hold() end end

  local to = f[3]
  if to and to ~= "" then
    local me = ((UnitName and UnitName("player") or ""):match("^(%S+)") or ""):lower()
    if to ~= me then return end
  end
  if not (m and m.scanTime and t == m.scanTime) then return end
  local now = C.Now()
  for i = #answered, 1, -1 do if now - answered[i] >= NP.ANSWER_WINDOW then table.remove(answered, i) end end
  local needy = f[4] == "f" and f[5] == "n"
  if #answered >= NP.ANSWER_MAX and not needy then return end


  if NP.SendScan(askBase, needy) then answered[#answered + 1] = now; NP.stats.answered = NP.stats.answered + 1 end
end


local incoming = {}

function NP.Incoming()
  local best
  for _, p in pairs(incoming) do
    if (p.want or 0) > 0 and gtime() - (p.at or 0) < 60 then best = math.max(best or 0, math.min(99, math.floor((p.parts or 0) * 100 / p.want))) end
  end
  return best
end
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
  if t and C.Now() - t <= NP.MAX_AGE and t <= C.Now() + 3600 then noteScan(t); began[t] = true; hold() end
  if not (t and n) or NP.Weight(st) <= 0 or not wantsFrom(from, t) then return end
  incoming[from:lower()] = { t = t, st = st, rows = {}, parts = 0, want = n, at = gtime() }
end
local function onPart(from, f, raw)
  local p = incoming[from:lower()]
  local t = n36(f[2])
  if not (p and t == p.t) or p.delta then return end

  local payload = raw:match("^PZ|[^|]*|(.*)$") or ""
  NP.Codec.Unpack(payload, p.rows)
  p.parts = p.parts + 1; p.at = gtime()
end
local function onLevels(from, f, raw)
  local p = incoming[from:lower()]
  local t = n36(f[2])
  if not (p and t == p.t) then return end
  NP.Codec.UnpackLevels(raw:match("^PL|[^|]*|(.*)$") or "", p.rows)
end
local function keep(key, from, p, items, whole)
  local count = 0
  for _ in pairs(p.rows) do count = count + 1 end
  countGot(count)
  local s = store()
  s[key] = { name = from, t = p.t, st = p.st, items = items, got = C.Now(), mkey = C.MarketKey and C.MarketKey(), whole = whole or nil }
  local list = {}
  for k, v in pairs(s) do list[#list + 1] = { k = k, t = v.t or 0 } end
  table.sort(list, function(a, b) return a.t > b.t end)
  for i = NP.MAX_SOURCES + 1, #list do s[list[i].k] = nil end
  NP.Invalidate()
  if C.Share and C.Share.InvalidateMarket then C.Share.InvalidateMarket() end
  return count
end
local function onFinish(from, f)
  local key = from:lower()
  local p = incoming[key]
  local t = n36(f[2])
  holdUntil = 0
  if not (p and t == p.t) or p.delta then return end
  incoming[key] = nil
  if not next(p.rows) then return end
  local count = keep(key, from, p, p.rows, p.parts >= p.want)
  if C.NetNote then pcall(C.NetNote, string.format("got an AH scan on the Kina network: %d items from a Kina user", count)) end

  C.Print(string.format("got AH prices from the Kina network (%d items from a Kina user). The freshest prices win.", count))
end

local function wholeInstead(from)
  local fn = NP._askFull[from:lower()]
  if fn and C.After then C.After(0.5 + math.random() * 3.5, function() pcall(fn) end) end
end
local function onDeltaBegin(from, f)
  sharer(from)
  local t, base, n, st = n36(f[2]), n36(f[3]), n36(f[4], 5000), f[5]
  if not (t and base and n) then return end
  if C.Now() - t <= NP.MAX_AGE and t <= C.Now() + 3600 then noteScan(t); hold() end
  if NP.Weight(st) <= 0 or not wantsFrom(from, t) then return end
  local src = store()[from:lower()]
  if not (src and src.whole and src.t == base and type(src.items) == "table") then wholeInstead(from); return end
  incoming[from:lower()] = { t = t, st = st, rows = {}, gone = {}, parts = 0, want = n, delta = true, base = base, at = gtime() }
end
local function onDeltaPart(from, f, raw)
  local p = incoming[from:lower()]
  local t = n36(f[2])
  if not (p and p.delta and t == p.t) then return end
  if f[1] == "PX" then
    local ids = {}
    NP.Codec.Unpack(raw:match("^PX|[^|]*|(.*)$") or "", ids)
    for id in pairs(ids) do p.gone[id] = true end
  else
    NP.Codec.Unpack(raw:match("^PD|[^|]*|(.*)$") or "", p.rows)
  end
  p.parts = p.parts + 1; p.at = gtime()
end
local function onDeltaFinish(from, f)
  local key = from:lower()
  local p = incoming[key]
  local t = n36(f[2])
  holdUntil = 0
  if not (p and p.delta and t == p.t) then return end
  incoming[key] = nil
  local src = store()[key]

  if p.parts ~= p.want or not (src and src.t == p.base and type(src.items) == "table") then wholeInstead(from); return end
  local items = {}
  for id, row in pairs(src.items) do if not p.gone[id] then items[id] = row end end
  for id, row in pairs(p.rows) do items[id] = row end
  keep(key, from, p, items, true)
  local changed = 0
  for _ in pairs(p.rows) do changed = changed + 1 end
  if C.NetNote then pcall(C.NetNote, string.format("got what changed in an AH scan on the Kina network: %d items from a Kina user", changed)) end
end




local cons
function NP.Invalidate() cons = nil end
function NP.Snapshot()
  if not NP.Enabled() then return nil end
  if cons ~= nil then return cons or nil end
  local now, mk = C.Now(), C.MarketKey and C.MarketKey()
  local by = {}
  local newest = 0

  local m = C.market
  if m and m.items and m.scanTime and now - m.scanTime < NP.MAX_AGE then
    for id, mi in pairs(m.items) do
      if mi.m and mi.m > 0 then
        by[id] = by[id] or {}
        table.insert(by[id], { m = mi.m, row = mi, w = 1, t = mi.t or m.scanTime, who = "(you)" })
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

  for id, r in pairs(NP.ItemStore()) do
    if type(r) == "table" and r.m and (r.t or 0) > 0 and now - (r.t or 0) < NP.MAX_AGE and (not mk or not r.mkey or r.mkey == mk) then
      local have = items[id]
      if not have or (r.t or 0) > (have.t or 0) then
        local units, lists = NP.Depth(r.l, r.q)
        items[id] = { m = r.m, d = r.m, q = units, n = lists, net = r.net or 1, t = r.t, l = r.l }
        if not have then count = count + 1 end
        if r.t > newest then newest = r.t end
      end
    end
  end
  if count == 0 then cons = false; return nil end
  cons = { t = newest, items = items, name = "the Kina network", net = true }
  return cons
end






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
  if wantAt[id] and now - wantAt[id] < 600 then return false end
  for i = #askTimes, 1, -1 do if now - askTimes[i] > 600 then table.remove(askTimes, i) end end
  if #askTimes >= 20 or (askTimes[#askTimes] and now - askTimes[#askTimes] < 3) then return false end

  if netNewest > 0 and (t or 0) >= netNewest - 300 then return false end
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
  if not (mi and mi.m and m.scanTime) or mi.t then return end
  if m.scanTime < have + 300 or C.Now() - m.scanTime > NP.MAX_AGE then return end
  if pendingAnswer[id] then return end
  local asked = GetTime and GetTime() or 0
  pendingAnswer[id] = true
  local function go()
    if not pendingAnswer[id] then return end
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
  pendingAnswer[id] = nil
  if t and C.Now() - t <= NP.MAX_AGE and t <= C.Now() + 3600 then noteScan(t) end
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



local storeCount = 0


function NP.StoreLive(id, l)
  if not (id and type(l) == "table" and l[1] and tonumber(l[1][1]) and l[1][1] > 0) then return false end
  local st = NP.ItemStore()
  local t = C.Now()
  if not st[id] then storeCount = storeCount + 1 end
  local units, lists = NP.Depth(l)
  st[id] = { m = l[1][1], q = units, l = l, t = t, got = t, mkey = C.MarketKey and C.MarketKey(), net = 2, live = true }
  if C.PriceHist then pcall(C.PriceHist.NoteNet, id, l[1][1], units, t) end
  if cons and cons.items then
    cons.items[id] = { m = l[1][1], d = l[1][1], q = units, n = lists, net = 2, t = t, l = l, live = true }
    if t > (cons.t or 0) then cons.t = t end
  else
    cons = nil
  end
  if C.Share and C.Share.InvalidateMarket then pcall(C.Share.InvalidateMarket) end

  if C.Prices and C.Prices.Redraw then pcall(C.Prices.Redraw) end
  return true
end
function NP.StoreItem(id, l, t, from)
  local st = NP.ItemStore()
  local have = st[id]
  if have and (have.t or 0) >= t then return false end



  local cur = C.MarketItem and C.MarketItem(id)
  local m = l[1][1]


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
  local units, lists = NP.Depth(l)
  st[id] = { m = l[1][1], q = units, l = l, t = t, got = C.Now(), mkey = C.MarketKey and C.MarketKey(), net = net }

  if C.PriceHist then pcall(C.PriceHist.NoteNet, id, l[1][1], units, t) end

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
      cons.items[id] = { m = l[1][1], d = l[1][1], q = units, n = lists, net = net, t = t, l = l }
      if t > (cons.t or 0) then cons.t = t end
    end
  elseif cons == false then
    NP.Invalidate()
    if C.Share and C.Share.InvalidateMarket then C.Share.InvalidateMarket() end
  end
  return true
end
NP._itemAsk, NP._itemAnswer = onItemAsk, onItemAnswer













NP.BAG_EVERY = 180
NP.BAG_OLDER = 10 * 60
NP.BAG_MAX = 40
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
  local discovering
  ids, discovering = gate(ids, "bag")
  if #ids == 0 then return false end
  markAsked(ids, "bag", discovering)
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
  if now - lastBag < 2 then return false end
  lastProf = now
  local ids, newest = profIds()
  profWanted = {}
  local discovering
  ids, discovering = gate(ids, "prof")
  if #ids == 0 then return false end
  markAsked(ids, "prof", discovering)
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

  do
    local nowG = gtime()
    for piece in tostring(f[4] or ""):gmatch("[^,]+") do local id = n36(piece, 9999999); if id then heardAsk[id] = nowG end end
  end
  if not (tag and m and m.items and m.scanTime) then return end
  if m.scanTime < have + 300 or C.Now() - m.scanTime > NP.MAX_AGE then return end
  local list = {}
  for piece in tostring(f[4] or ""):gmatch("[^,]+") do
    local id = n36(piece, 9999999)
    local mi = id and m.items[id]
    if mi and mi.m and not mi.t then list[#list + 1] = { id = id, l = type(mi.l) == "table" and mi.l or { { mi.m, mi.q or 1 } } } end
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
  if tag then pendingBag[tag] = nil end
  if t and C.Now() - t <= NP.MAX_AGE and t <= C.Now() + 3600 then noteScan(t) end
  if not (t and NP.Enabled()) or C.Now() - t > NP.MAX_AGE or t > C.Now() + 3600 then return end
  local body = raw:match("^PR|[^|]*|[^|]*|(.*)$") or ""
  for _, it in ipairs(NP.Codec.UnpackItems(body)) do NP.StoreItem(it.id, it.l, t, from) end
end
NP._bagAsk, NP._bagAnswer = onBagAsk, onBagAnswer

if C.After then
  local function tick() pcall(NP.AskBags); C.After(30, tick) end
  C.After(60, tick)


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


if C.After then
  C.After(0, function()
    local N = Net()
    if not N then return end
    N.On("PS", onScanOffer)
    N.On("PQ", onAsk)
    N.On("PW", NP._onWant)
    N.On("PZB", onBegin)
    N.On("PZ", onPart)
    N.On("PZE", onFinish)
    N.On("PDB", onDeltaBegin)
    N.On("PD", onDeltaPart)
    N.On("PX", onDeltaPart)
    N.On("PDE", onDeltaFinish)
    N.On("PL", onLevels)
    N.On("PI", onItemAsk)
    N.On("PA", onItemAnswer)
    N.On("PB", onBagAsk)
    N.On("PR", onBagAnswer)
  end)
end


function NP.Freshest()
  local c = NP.Snapshot()
  if not (c and c.t) then return nil end
  local who = {}
  for _, st in pairs(store()) do if st.t and C.Now() - st.t < NP.MAX_AGE then who[#who + 1] = st end end
  return c.t, #who
end
