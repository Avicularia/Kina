-- Kina



local _, C = ...
local GetItemInfo, GetItemInfoInstant = C.GetItemInfo, C.GetItemInfoInstant
local AH = C_AuctionHouse
local clock = debugprofilestop
local CHUNK = 1500



local HISTORY_DAYS = 7
C.HISTORY_DAYS = HISTORY_DAYS
C.ahOpen = false
local reading, ownRequest = false, false


C.scan = { phase = "idle" }
local function phase(p, done, total) local sc = C.scan; sc.phase = p; sc.done = done or 0; sc.total = total or 0; sc.t = GetTime and GetTime() or 0 end
C.ScanPhase = phase
local listeners = {}
function C.OnMarket(fn) table.insert(listeners, fn) end

local function day(t) return math.floor(t / 86400) end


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



local function units(ladder, upTo)
  local n = 0
  for _, s in ipairs(ladder or {}) do if s[1] <= upTo then n = n + s[2] end end
  return n
end






local function unitsFull(lv, upTo)
  local n = 0
  for unit, st in pairs(lv or {}) do if unit <= upTo then n = n + st[1] end end
  return n
end
local function velocity(m, items, now, acc, miss)


  if not m.gearVel then
    m.gearVel = true
    for id, v in pairs(m.vel or {}) do
      local cls = v.t == m.scanTime and not (m.items or {})[id] and GetItemInfoInstant and select(6, GetItemInfoInstant(id))
      if cls == 2 or cls == 4 then m.vel[id] = nil end
    end
  end
  local prevT = m.scanTime


  if not prevT or (now - prevT) >= 900 then m.fullScans = (m.fullScans or 0) + 1 end
  if (m.fullScans or 0) >= 3 then m.unlocked = true end
  m.omOK = true
  if not prevT then return end
  local hours = (now - prevT) / 3600
  if hours < 0.25 or hours > 30 then return end
  m.vel = m.vel or {}
  for id, prev in pairs(m.items or {}) do
    local x = prev.md or prev.m
    if x and prev.qm and not prev.t and not (miss and miss[id]) then
      local before = prev.qm
      local after = (acc and acc[id]) and unitsFull(acc[id].lv, x) or 0


      local gone = math.max(0, before - after)
      if prev.sh then gone = math.max(0, gone - prev.sh) end



      local myDrop = math.max(0, (prev.mine or 0) - ((items[id] and items[id].mine) or 0))
      gone = math.max(0, gone - myDrop)
      local obs = gone / hours
      local v = m.vel[id]
      if v then v.v = v.v * 0.7 + obs * 0.3; v.n = math.min(50, v.n + 1); v.t = now; v.f = 1
      else m.vel[id] = { v = obs, n = 1, t = now, f = 1 } end
    end
  end
  for id, v in pairs(m.vel) do if now - (v.t or 0) > 14 * 86400 then m.vel[id] = nil end end
end


function C.NoteRolls(id, rolls)
  local it = C.market.items and C.market.items[id]
  if not (it and type(rolls) == "table") then return end
  it.sxn, it.sxt = it.sxn or {}, it.sxt or {}
  local keep = {}
  for _, e in ipairs(it.sl or {}) do if not (e[4] and rolls[e[4]]) then keep[#keep + 1] = e end end
  for suf, v in pairs(rolls) do
    it.sxn[suf] = { v[1], v[2] }; it.sxt[suf] = C.Now()
    keep[#keep + 1] = { v[1], v[2], 1, suf }
  end
  table.sort(keep, function(x, y) return x[1] < y[1] end)
  for i = 9, #keep do keep[i] = nil end
  it.sl = keep
  local lowest, n = it.m, 0
  for _, v in pairs(it.sxn) do n = n + (v[2] or 0); if not lowest or v[1] < lowest then lowest = v[1] end end
  it.any, it.sxq = lowest, n
  if C.Prices and C.Prices.Redraw then pcall(C.Prices.Redraw) end
end

function C.Listed()
  local items = C.market.items or {}
  return function(_, k)
    local v
    repeat k, v = next(items, k) until k == nil or not v.t
    return k, v
  end
end



function C.ScanBook()
  if C.ahNeutral and C.Transport and C.Transport.Book then return C.Transport.Book() end
  return C.market
end








C.SCAN_MIN_SHARE = 0.35

function C.FactionRows(skipT)
  local t = {}
  for _, e in ipairs(type(C.db.scanLog) == "table" and C.db.scanLog or {}) do
    if type(e) == "table" and not e.nb and (tonumber(e.rows) or 0) > 0 and e.t ~= skipT then t[#t + 1] = tonumber(e.rows) end
  end
  if #t < 3 then return nil end
  table.sort(t)
  return t[math.ceil(#t / 2)]
end

function C.ScanHouse(n)
  local bk = C.ScanBook()
  if bk ~= C.market or not (C.Transport and C.Transport.Book) then return bk end
  local usual = C.FactionRows()
  if usual and n < usual * C.SCAN_MIN_SHARE then
    return C.Transport.Book(), string.format("this scan has %d listings; your faction's auction house usually has about %d. "
      .. "It isn't your faction's house (or the scan came through cut short), so Kina filed it with the neutral auction house's "
      .. "prices and kept yours as they were.", n, usual)
  end
  return bk
end






function C.RepairMisfiled()
  local m = C.market
  if not (m and m.scanTime and type(m.items) == "table" and next(m.items) and (tonumber(m.rows) or 0) > 0) then return false end
  local bad = m.scanTime
  local usual = C.FactionRows(bad)
  if not usual or m.rows >= usual * C.SCAN_MIN_SHARE then return false end
  local nb = C.Transport and C.Transport.Book and C.Transport.Book()
  if not nb then return false end
  local today, yday, hr = day(bad), day(bad) - 1, math.floor(bad / 3600)
  m.history = m.history or {}
  if (nb.scanTime or 0) < bad then
    nb.items, nb.scanTime, nb.rows, nb.sig, nb.family = m.items, bad, m.rows, m.sig, m.family
    nb.soldRows, nb.soldBy = m.soldRows, m.soldBy
    for id in pairs(m.items) do
      local p = m.history[id] and m.history[id][today]
      if p then nb.history[id] = nb.history[id] or {}; nb.history[id][today] = p end
    end
  end
  local gone = 0
  for id, v in pairs(m.vel or {}) do
    if type(v) == "table" and v.t == bad then
      local it = m.items[id]
      local p = m.history[id] and m.history[id][yday]
      local before = p and tonumber(p[3])

      if not it or not before or (it.q or 0) < before * 0.5 then m.vel[id] = nil; gone = gone + 1 end
    end
  end
  for id, it in pairs(m.items) do
    local h = m.history[id]
    if h and type(h[today]) == "table" and h[today][1] == it.m then h[today] = nil end
    local hh = m.hourly and m.hourly[id]
    if hh and type(hh[hr]) == "table" and hh[hr][1] == math.floor(it.m or -1) then hh[hr] = nil end
    if m.seen and m.seen[id] then m.seen[id] = math.max(0, m.seen[id] - 1) end
  end
  for id, t in pairs(m.ticks or {}) do
    for i = #t, 1, -1 do if type(t[i]) == "table" and t[i][1] == bad then table.remove(t, i) end end
    if #t == 0 then m.ticks[id] = nil end
  end
  local prev = 0
  for _, e in ipairs(C.db.scanLog or {}) do
    if type(e) == "table" then
      if e.t == bad then e.nb = true
      elseif not e.nb and (e.t or 0) < bad and (e.t or 0) > prev then prev = e.t end
    end
  end
  local rows = m.rows
  m.items, m.rows, m.sig, m.soldRows, m.soldBy = {}, nil, nil, nil, nil
  m.scanTime = prev > 0 and prev or nil
  m.fullScans = math.max(0, (m.fullScans or 1) - 1)
  C.repairedScan = { t = bad, rows = rows, usual = usual, vel = gone }
  return true
end
local function commit(acc, rows, after, book, miss)
  local m = book or C.ScanBook()

  local now = C.stampOverride or C.Now()
  C.stampOverride = nil
  local today = day(now)
  local items, ids = {}, {}
  local function one(id, a)

    local anyMin
    for unit in pairs(a.lv) do if not anyMin or unit < anyMin then anyMin = unit end end
    for unit in pairs(a.sx) do if not anyMin or unit < anyMin then anyMin = unit end end
    local sxLadder = {}
    for unit, st in pairs(a.sx) do sxLadder[#sxLadder + 1] = { unit, st[1], st[2], st[3] } end
    table.sort(sxLadder, function(x, y) return x[1] < y[1] end)
    for i = 9, #sxLadder do sxLadder[i] = nil end
    if not next(a.lv) then
      items[id] = { q = 0, n = 0, l = {}, any = anyMin, sxq = a.sxq, sl = sxLadder, sxn = a.sxn }
      ids[#ids + 1] = id
    else




    local us, nu = {}, 0
    local lvs = a.lv
    for unit in pairs(lvs) do nu = nu + 1; us[nu] = unit end
    table.sort(us)
    local keep = {}
    for k = 1, math.min(8, nu) do local unit = us[k]; local st = lvs[unit]; keep[k] = { unit, st[1], st[2] } end
    local med, medUnits
    do

      local half, run = a.qty / 2, 0
      for k = 1, nu do run = run + lvs[us[k]][1]; if run >= half then med = us[k]; medUnits = run; break end end
    end
    local d20
    do
      local got, cost = 0, 0
      for k = 1, nu do
        local unit = us[k]
        local take = math.min(lvs[unit][1], 20 - got)
        cost = cost + take * unit; got = got + take
        if got >= 20 then break end
      end
      if got > 0 then d20 = math.floor(cost / got + 0.5) end
    end
    items[id] = { m = us[1], d = d20, md = med,
      q = a.qty, n = a.rows, l = keep, any = anyMin, sxq = a.sxq, sl = (#sxLadder > 0) and sxLadder or nil, sxn = a.sxn, mine = a.mine, om = a.om and math.floor(a.om + 0.5),
      qm = medUnits }



    if a.own and (a.ownQ or 0) > 0 then
      local top, sellers = 0, 0
      for _, q in pairs(a.own) do sellers = sellers + 1; if q > top then top = q end end
      items[id].ow = math.floor(top * 100 / a.ownQ + 0.5)
      items[id].sel = sellers
    end
    if a.short then
      local cut, sh = med or us[1] or 0, 0
      for unit, q in pairs(a.short) do if unit <= cut then sh = sh + q end end
      if sh > 0 then items[id].sh = sh end
    end
    ids[#ids + 1] = id
    if a.quality and a.quality >= 0 then
      local r = C.db.items[id] or {}
      if r.q == nil then r.q = a.quality; C.db.items[id] = r end
    end

    local h = m.history[id]
    if not h then h = {}; m.history[id] = h end
    h[today] = { items[id].m, med, a.qty }

    local keep = C.PriceHist and C.PriceHist.KeepDays(id, HISTORY_DAYS) or HISTORY_DAYS
    for d in pairs(h) do if d < today - keep then h[d] = nil end end
    if C.PriceHist then C.PriceHist.Note(m, id, items[id].m, med, a.qty, now) end
    end
  end
  local function finish()
  velocity(m, items, now, acc, miss)


  for id in pairs(miss or {}) do
    local old = m.items and m.items[id]
    if old and not items[id] and m.scanTime then
      old.t = old.t or m.scanTime
      if now - old.t < 86400 then items[id] = old end
    end
  end

  m.seen = m.seen or {}
  for id, it in pairs(items) do if not it.t then m.seen[id] = (m.seen[id] or 0) + 1 end end



  if not m.tickLow then m.ticks = {}; m.tickLow = true end
  m.ticks = m.ticks or {}
  for id, it in pairs(items) do
    local p = it.m
    if p and p > 0 and not it.t then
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



  local function secs(a, b) return (a and b and b >= a) and (b - a) or nil end
  for _, fn in ipairs(listeners) do pcall(fn) end
  phase("done", #ids, #ids); C.scan.items = #ids; C.scan.rows = rows
  local ready = GetTime and GetTime() or 0


  C.db.scanLog = type(C.db.scanLog) == "table" and C.db.scanLog or {}
  local entry = { t = now, rows = rows, items = #ids, nb = (m ~= C.market) or nil, answer = secs(tm.asked, tm.readStart), read = secs(tm.readStart, tm.itemsStart),
    own = tm.asked and true or false, left = tm.left, wait = tm.wait, miss = tm.miss }
  table.insert(C.db.scanLog, 1, entry)
  while #C.db.scanLog > 10 do table.remove(C.db.scanLog) end
  local function f(v) return v and string.format("%.0fs", v) or "?" end
  C.Print(string.format("prices ready (the AH answered in %s, reading %s). /kina opens the window.", f(entry.answer), f(entry.read)))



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
    if C.Prices and C.Prices.Invalidate then pcall(C.Prices.Invalidate) end
    if Hm and Hm.RequestRebuild then pcall(Hm.RequestRebuild) end
  end
  C.scan.loadingItems = true
  C.LoadItems(ids, function()
    C.scan.loadingItems = nil
    entry.info = secs(ready, GetTime and GetTime() or 0)
    if C.Prices and C.Prices.Invalidate then pcall(C.Prices.Invalidate) end
    askHot()
    if C.Refresh then pcall(C.Refresh) end
  end, function(i) C.scan.done = i end)
  if after then after() end
  end
  local key
  return function()
    local t0 = clock and clock() or 0
    local k = 0
    while true do
      local id, a2 = next(acc, key)
      if id == nil then finish(); return true end
      key = id
      one(id, a2)
      k = k + 1
      if clock and (k % 40) == 0 and clock() - t0 > C.FrameBudget() then return false end
    end
  end
end

local function comma(n)
  local s = tostring(math.floor(n or 0))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end
local function readAll()
  if reading or not AH or not AH.GetNumReplicateItems then return end
  local n = AH.GetNumReplicateItems() or 0
  if n <= 0 then return end


  local sig = { n }
  for k = 0, n - 1, math.max(1, math.floor(n / 25)) do
    local _, _, cnt, _, _, _, _, _, _, bo, _, _, _, _, _, _, iid = AH.GetReplicateItemInfo(k)
    sig[#sig + 1] = tostring(iid) .. ":" .. tostring(bo) .. ":" .. tostring(cnt)
  end
  sig = table.concat(sig, ",")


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
  local saving
  local soldRows, soldBy = 0, {}

  local mineSet = {}
  for key in pairs(C.db.chars or {}) do local s = type(key) == "string" and key:match("^([^%-]+)"); if s then mineSet[s:lower()] = true end end


  local dbItems = C.db.items
  local ownerMine = {}
  local getInfo, getTL = AH.GetReplicateItemInfo, AH.GetReplicateItemTimeLeft




  local lateBy, pend, lateN, unnamed, missed, miss = {}, {}, 0, 0, 0, nil
  local sweep, nextSweep, waitAt, gotAt, askAt = 1, 0, nil, nil, nil
  local function askName(id) if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end end
  local gearOf = {}
  local function isGear(id)
    local g = gearOf[id]
    if g == nil then
      local cls = GetItemInfoInstant and select(6, GetItemInfoInstant(id))
      g = (cls == 2 or cls == 4); gearOf[id] = g
    end
    return g
  end

  local function take(idx, name, count, quality, buyout, owner, saleStatus, id)
    count = count or 1


    if id and saleStatus == 1 then soldRows = soldRows + 1; soldBy[id] = (soldBy[id] or 0) + (count or 1) end
    if id and count > 0 and buyout and buyout > 0 and saleStatus ~= 1 then
      local a = acc[id]
      if not a then
        local rec = dbItems[id]

        a = { qty = 0, rows = 0, lv = {}, sx = {}, quality = quality, base = rec and rec.name or (isGear(id) and GetItemInfo and GetItemInfo(id)) or nil }; acc[id] = a
      end

      local unit = buyout / count


      local base = a.base
      local lv = (base and name ~= base and type(name) == "string" and name ~= "") and a.sx or a.lv
      if lv == a.lv then a.qty = a.qty + count; a.rows = a.rows + 1; if base and name == base then a.plain = (a.plain or 0) + 1 end
      else a.sxq = (a.sxq or 0) + count end
      local st = lv[unit]
      if not st then st = { 0, 0 }; lv[unit] = st end

      if lv == a.sx and not st[3] and base and name:sub(1, #base) == base then st[3] = name:sub(#base + 2) end

      if lv == a.sx and base and name:sub(1, #base) == base then
        local suf = name:sub(#base + 2)
        a.sxn = a.sxn or {}
        local r = a.sxn[suf]
        if not r then a.sxn[suf] = { unit, count } else r[1] = math.min(r[1], unit); r[2] = r[2] + count end
      end
      st[1] = st[1] + count; st[2] = st[2] + 1

      local named = type(owner) == "string" and owner ~= ""
      local isMine = false
      if named then
        isMine = ownerMine[owner]
        if isMine == nil then
          isMine = mineSet[((owner:match("^([^%-]+)")) or owner):lower()] and true or false
          ownerMine[owner] = isMine
        end
      end
      if isMine then
        a.mine = (a.mine or 0) + count
      elseif not a.om or unit < a.om then a.om = unit end
      if lv == a.lv then
        if named then
          local own = a.own
          if not own then own = {}; a.own = own end
          own[owner] = (own[owner] or 0) + count; a.ownQ = (a.ownQ or 0) + count
        end

        local tl = getTL and getTL(idx)
        if tl and tl <= 1 then a.short = a.short or {}; a.short[unit] = (a.short[unit] or 0) + count end
      end
    end
  end
  phase("read", 0, n)
  C.Job(function()

    if saving then
      if saving() then reading = false; return true end
      return
    end
    if not C.ahOpen and i < n then reading = false; phase("stopped"); C.Print("read stopped: auction house closed."); return true end
    local stop = math.min(i + CHUNK, n)
    local t0 = clock and clock() or 0
    while i < stop do
      local name, _, count, quality, _, _, _, _, _, buyout, _, _, _, owner, _, saleStatus, id = getInfo(i)


      if id and (name == nil or name == "") and saleStatus ~= 1 and isGear(id) and not (dbItems[id] and dbItems[id].ro == 2) then
        local l = lateBy[id]
        if not l then l = {}; lateBy[id] = l; pend[#pend + 1] = id; lateN = lateN + 1; askName(id) end
        l[#l + 1] = i
      else
        take(i, name, count, quality, buyout, owner, saleStatus, id)
      end
      i = i + 1


      if clock and (i % 100) == 0 and clock() - t0 > C.FrameBudget() then break end
    end
    C.scan.done = i
    if i >= n and #pend > 0 then
      local t = GetTime and GetTime() or 0
      waitAt, gotAt, askAt = waitAt or t, gotAt or t, askAt or t + 4
      if sweep == 1 and t < nextSweep then return end
      local function rows(id, as)
        local l, left = lateBy[id], {}
        for _, idx in ipairs(l) do
          local name, _, count, quality, _, _, _, _, _, buyout, _, _, _, owner, _, saleStatus = getInfo(idx)
          if name == nil or name == "" then name = as end
          if name then take(idx, name, count, quality, buyout, owner, saleStatus, id) else left[#left + 1] = idx end
        end
        lateBy[id] = left
        return #left < #l, #left == 0
      end
      while sweep <= #pend do
        local id = pend[sweep]
        local name = getInfo(lateBy[id][1])
        local some, all = false, false
        if name and name ~= "" then some, all = rows(id) end
        if some then gotAt = t end
        if all then pend[sweep] = pend[#pend]; pend[#pend] = nil else sweep = sweep + 1 end
        if clock and clock() - t0 > C.FrameBudget() then return end
      end
      sweep, nextSweep = 1, t + 0.25
      if #pend > 0 and C.ahOpen and t - gotAt < 8 and t - waitAt < 40 then
        phase("names", lateN - #pend, lateN)
        if t >= askAt then askAt = t + 4; for _, id in ipairs(pend) do askName(id) end end
        return
      end
      for _, id in ipairs(pend) do
        local rec = dbItems[id]

        if rec and rec.ro == 1 and rec.name then rows(id, "?")
        else unnamed = unnamed + #lateBy[id]; missed = missed + 1; miss = miss or {}; miss[id] = #lateBy[id] end
      end
      pend = {}
    end
    if i >= n then
      if not next(acc) then reading = false; return true end
      local bk, why = C.ScanHouse(n)
      if why then C.Print(why) end
      C.scanTiming.left = unnamed > 0 and unnamed or nil
      C.scanTiming.miss = miss and C.Net and C.Net.IAmDeveloper and C.Net.IAmDeveloper() and miss or nil
      C.scanTiming.wait = waitAt and math.floor((GetTime and GetTime() or 0) - waitAt + 0.5) or nil
      saving = commit(acc, n, function()
        bk.sig = sig
        bk.soldRows, bk.soldBy = soldRows, soldBy
        local items = 0
        for id, a in pairs(acc) do
          items = items + 1
          if isGear(id) then
            local rec = C.db.items[id] or {}; C.db.items[id] = rec
            if next(a.sx) then rec.ro = 1 elseif (a.plain or 0) >= 3 and rec.ro ~= 1 then rec.ro = 2 end
          end
        end
        local usual = bk == C.market and C.FactionRows and C.FactionRows()
        C.Print(string.format("scan read: %s listings of %s items%s%s%s%s.", comma(n), comma(items), unnamed == 0 and ", every listing read" or "",
          soldRows > 0 and string.format(", %d marked SOLD (real sales data)", soldRows) or "",
          unnamed > 0 and string.format(", except %s listings of %s weapons and armor the game was still loading. Those keep their last price and are read on the next scan", comma(unnamed), comma(missed)) or "",
          (usual and n < usual * 0.85) and string.format(" (fewer listed than usual: about %s)", comma(usual)) or ""))
      end, bk, miss)
      if saving() then reading = false; return true end
    end
  end, true)
end





local visit = 0
C.scanLoop = false
local function loopTick(mine)
  if mine ~= visit or not C.ahOpen or not C.scanLoop then return end
  local left = C.ScanCooldown()
  if left <= 0 and not reading then C.Scan(true) end

  C.After(math.max(5, math.min(30, (C.ScanCooldown() > 0) and C.ScanCooldown() + 3 or 30)), function() loopTick(mine) end)
end



function C.OtherScanner()
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if not loaded then return nil end
  for _, name in ipairs(C.Setup and C.Setup.AUCTION.scan or {}) do
    local ok, yes = pcall(loaded, name)
    if ok and yes then return name end
  end
end
local NICE = setmetatable({}, { __index = function() return "another addon" end })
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


local waiter = CreateFrame("Frame")
waiter:Hide()
C.GuardScript(waiter, "OnUpdate", "Market:244", function(self)
  local now = GetTime and GetTime() or 0
  local n = (AH and AH.GetNumReplicateItems and AH.GetNumReplicateItems()) or 0

  if n ~= self.lastN then self.lastN, self.stableAt = n, now end
  if not C.ahOpen then self:Hide(); return end


  local usual = n > 0 and not C.ahNeutral and C.FactionRows and C.FactionRows()
  local short = usual and n < usual * 0.85
  if n > 0 and now - self.stableAt >= (short and 15 or 2) then self:Hide(); readAll()
  elseif now - self.stableAt > 180 then
    self:Hide(); phase("noreply")
    C.Print("the auction house sent no listings for that scan.")
  end
end)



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
  if C.Now() - last < 60 then return end
  C.scanReply = C.Now()
  C.Print(C.ScanByText(mine))
  C.scanBy, C.scanByT = nil, nil
  C.db.lastSnapshotSeen = C.Now()

  C.db.lastReplicate = math.max(C.db.lastReplicate or 0, C.Now())
  waiter.lastN, waiter.stableAt, waiter.started = -1, GetTime and GetTime() or 0, GetTime and GetTime() or 0
  phase("request")
  waiter:Show()
end)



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


function C.Scan(auto)
  if not C.ahOpen then C.Print("open the auction house first."); return end


  if C.settings.kinaScans == false then
    if not auto then C.Print("Kina's own scans are off (Settings). Kina still reads the scans your other addons make.") end
    return
  end
  local left = C.ScanCooldown()
  if left > 0 then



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

  C.db.lastReplicate = C.Now()
  phase("request")



  local asked = C.Now()
  C.After(45, function()
    if (C.scanReply or 0) >= asked or reading then return end


    local have = AH.GetNumReplicateItems and AH.GetNumReplicateItems() or 0
    if have > 0 and C.ahOpen then
      C.scanReply = C.Now()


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


function C.MarketItem(id) return C.market.items[id] end


function C.HasPrices()
  if C.market and C.market.scanTime then return true end
  local NP = C.NetPrices
  local ok, t = pcall(function() return NP and NP.NewestHave and NP.NewestHave() or 0 end)
  return ok and (t or 0) > 0 or false
end

C.NO_PRICE_WINDOWS = { "KinaWidget", "KinaWidgetBare", "KinaWidgetBar", "KinaShopping", "KinaPrices", "KinaDetail", "KinaPickGoal", "KinaGatherPicker", "KinaFarmRecap" }
local coverWas
function C.CoverNoPrices()
  local none = not C.HasPrices()
  if not none and coverWas == false then return none end
  local U = C.Rules
  if not (U and U.Cover) then return none end
  for _, name in ipairs(C.NO_PRICE_WINDOWS) do
    local f = _G[name]
    if type(f) == "table" and f.GetWidth then
      local small = (f:GetHeight() or 100) < 60 or (f:GetWidth() or 200) < 200
      pcall(U.Cover, f, none, small and "No prices yet" or "No auction prices yet.\nScan the auction house.", true)
    end
  end
  if coverWas == true and not none and C.Refresh then pcall(C.Refresh) end
  coverWas = none
  return none
end
C.On("PLAYER_LOGIN", function()
  local f = CreateFrame("Frame"); local acc = 0
  C.GuardScript(f, "OnUpdate", "Market:noPrices", function(_, el)
    acc = acc + (el or 0); if acc < 1 then return end; acc = 0
    C.CoverNoPrices()
  end)
end)
C.NO_PRICES = "|cffffc54aNo auction prices yet.|r Scan the auction house, or wait for a scan from other Kina players."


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




C.SHARE_PRICE = "Share price with group (BETA)"


function C.SharePriceTail(id, mi, t, neutralHouse)
  if not (C.HasPrices and C.HasPrices()) then return nil, "no auction scan yet: scan the auction house first." end
  mi = mi or (C.MarketItem and C.MarketItem(id))
  local price = type(mi) == "table" and tonumber(mi.m) or nil
  if not price or price <= 0 then return nil, "no auction price for that item in the last scan." end
  t = t or (C.market and C.market.scanTime)
  local age = ""
  if t then
    local m = math.max(0, math.floor((C.Now() - t) / 60))
    age = m < 60 and string.format(" (scan %dm ago)", m) or m < 2880 and string.format(" (scan %dh ago)", math.floor(m / 60)) or string.format(" (scan %dd ago)", math.floor(m / 1440))
  end
  return string.format(" %s on the %sauction house%s", C.MoneyFull and C.MoneyFull(price) or C.Money(price), neutralHouse and "neutral " or "", age)
end
function C.SharePriceLine(id, mi, t, neutralHouse)
  local tail, why = C.SharePriceTail(id, mi, t, neutralHouse)
  if not tail then return nil, why end
  local link = (C.ItemLink and C.ItemLink(id)) or (C.Item and C.Item(id) and C.Item(id).name and ("[" .. C.Item(id).name .. "]")) or ("item " .. tostring(id))
  return C.SHARE_PRICE_LEAD .. link .. tail
end
C.SHARE_PRICE_LEAD = "Kina: "





function C.LinkPriceText(link)
  if C.settings and C.settings.linkPrice == false then return nil end
  local id = tonumber(tostring(link or ""):match("|Hitem:(%d+)"))
  if not id then return nil end
  if not (C.HasPrices and C.HasPrices()) then return nil end






  local sfx = C.SuffixOf and C.SuffixOf(id, link)
  local tail
  if sfx then
    local mi = C.MarketItem and C.MarketItem(id)
    local r = type(mi) == "table" and type(mi.sxn) == "table" and mi.sxn[sfx]
    local p = type(r) == "table" and tonumber(r[1])
    if not (p and p > 0) then return nil, id, "no listing of that roll (" .. sfx .. ") in the last scan" end
    tail = C.SharePriceTail(id, { m = p })
  else
    tail = C.SharePriceTail(id)
  end
  if not tail then return nil, id, "no auction price in the last scan" end
  return tail, id
end






function C.ActiveChatBox()
  local U = ChatFrameUtil
  local ok, box
  if type(U) == "table" and U.GetActiveWindow then ok, box = pcall(U.GetActiveWindow) end
  if not (ok and box) and ChatEdit_GetActiveWindow then ok, box = pcall(ChatEdit_GetActiveWindow) end
  if ok and box then return box end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local e = _G["ChatFrame" .. i .. "EditBox"]
    if e and e.IsShown and e:IsShown() and (not e.HasFocus or e:HasFocus()) then return e end
  end
end
function C.LinkPriceInsert(link, box)

  C.linkStats = C.linkStats or { priced = 0, noPrice = 0, noBox = 0 }
  local LS = C.linkStats
  local text, _, why = C.LinkPriceText(link)
  LS.last = tostring(tostring(link):match("|h(%[.-%])|h") or "?") .. ": " .. (text and "priced" or tostring(why or "no price"))
  if not text then LS.noPrice = LS.noPrice + 1; return false end
  box = box or C.ActiveChatBox()
  if not (box and box.Insert and box.GetText) then LS.noBox = LS.noBox + 1; return false end
  if box.IsShown and not box:IsShown() then LS.noBox = LS.noBox + 1; return false end
  local name = tostring(link):match("|h(%[.-%])|h")
  local now = tostring(box:GetText() or "")
  if not name or not now:find(name, 1, true) then return false end
  if now:find(text, 1, true) and (now:find(tostring(link) .. text, 1, true) or now:sub(-#text) == text) then return false end


  local lead = C.SHARE_PRICE_LEAD
  local a, b = now:find(tostring(link), 1, true)
  if a and box.SetText then
    local has = a > #lead and now:sub(a - #lead, a - 1) == lead
    local new = now:sub(1, a - 1) .. (has and "" or lead) .. tostring(link) .. text .. now:sub(b + 1)
    box:SetText(new)
    if box.SetCursorPosition then pcall(box.SetCursorPosition, box, #new) end
    LS.priced = LS.priced + 1
    return true
  end
  box:Insert(text)
  LS.priced = LS.priced + 1
  return true
end
C.linkPriceHooks = {}
function C.LinkPriceHook()
  if not hooksecurefunc then return end
  local H = C.linkPriceHooks
  local function heard(link) if type(link) == "string" then pcall(C.LinkPriceInsert, link) end end

  local function held() return (IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown()) or false end
  if not H["ChatFrameUtil.InsertLink"] and type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink then
    hooksecurefunc(ChatFrameUtil, "InsertLink", heard); H["ChatFrameUtil.InsertLink"] = true
  end
  if not H.ChatEdit_InsertLink and ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", heard); H.ChatEdit_InsertLink = true end
  if not H.HandleModifiedItemClick and HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link) if held() then heard(link); pcall(C.LinkWhenChatClosed, link) end end); H.HandleModifiedItemClick = true
  end
  if not H.SetItemRef and SetItemRef then
    hooksecurefunc("SetItemRef", function(_, text) if held() then heard(text) end end); H.SetItemRef = true
  end
end
C.LinkPriceHook()




function C.LinkToChat(link, plain)
  if type(link) ~= "string" or not link:find("|Hitem:", 1, true) then return false end
  local name = link:match("|h(%[.-%])|h")
  local box = C.ActiveChatBox()
  if box and (not box.IsShown or box:IsShown()) then
    local now = tostring(box.GetText and box:GetText() or "")
    if (plain or not (name and now:find(name, 1, true))) and box.Insert then C.linkPlain = plain; box:Insert(link); C.linkPlain = nil end
  else
    local U = ChatFrameUtil
    if type(U) == "table" and U.OpenChat then pcall(U.OpenChat, link)
    elseif ChatFrame_OpenChat then pcall(ChatFrame_OpenChat, link) end
    box = C.ActiveChatBox()
  end
  if not box then return false end
  if not plain then C.LinkPriceInsert(link, box) end
  return true
end





C.chatBoxHooked = {}
function C.HookChatBoxes()
  if not hooksecurefunc then return end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local e = _G["ChatFrame" .. i .. "EditBox"]
    if e and not C.chatBoxHooked[e] and e.Insert then
      C.chatBoxHooked[e] = true
      pcall(hooksecurefunc, e, "Insert", function(self, text)
        if C.linkPlain or C.linkBusy then return end
        if type(text) ~= "string" or not text:find("|Hitem:", 1, true) then return end
        if not ((IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown())) then return end
        C.linkBusy = true
        pcall(C.LinkPriceInsert, text:match("(|c%x+|Hitem:.-|h%[.-%]|h|r)") or text, self)
        C.linkBusy = nil
      end)
    end
  end
end
C.On("PLAYER_LOGIN", function() pcall(C.HookChatBoxes) end)



function C.LinkWhenChatClosed(link)
  if type(link) ~= "string" or not link:find("|Hitem:", 1, true) then return false end
  if C.settings and C.settings.linkPrice == false then return false end
  local box = C.ActiveChatBox()
  if box and (not box.IsShown or box:IsShown()) then return false end
  if C.linkWait then return false end
  C.linkWait = true
  local function go()
    C.linkWait = nil
    local b2 = C.ActiveChatBox()
    if b2 and (not b2.IsShown or b2:IsShown()) then return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
    if StackSplitFrame and StackSplitFrame.IsShown and StackSplitFrame:IsShown() then return end
    if C.ahOpen or (MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown()) then return end
    if (BankFrame and BankFrame.IsShown and BankFrame:IsShown()) or (TradeFrame and TradeFrame.IsShown and TradeFrame:IsShown())
      or (MailFrame and MailFrame.IsShown and MailFrame:IsShown()) then return end
    if not C.LinkPriceText(link) then return end
    C.LinkToChat(link)
  end
  if C.After then C.After(0, go) else go() end
  return true
end

C.rollHooked = {}
function C.HookRollFrames()
  for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
    local f = _G["GroupLootFrame" .. i]
    if f and not C.rollHooked[f] and f.HookScript then
      C.rollHooked[f] = true
      local function shift(_, btn)
        if btn and btn ~= "LeftButton" then return end
        if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
        local id = f.rollID
        local link = id and GetLootRollItemLink and GetLootRollItemLink(id)
        if link then pcall(C.LinkToChat, link) end
      end
      local icon = f.IconFrame or _G["GroupLootFrame" .. i .. "IconFrame"]
      if icon and icon.HookScript then pcall(icon.HookScript, icon, "OnClick", shift) end
      pcall(f.HookScript, f, "OnMouseUp", shift)
    end
  end
end
C.On("PLAYER_LOGIN", function() pcall(C.HookRollFrames) end)
C.On("START_LOOT_ROLL", function() pcall(C.HookRollFrames) end)






function C.SharePrice(id, mi, t, neutralHouse, where)
  local inRaid, inParty = IsInRaid and IsInRaid(), IsInGroup and IsInGroup()
  local chan, target
  if where == "raid" then
    if not inRaid then C.Print("you're not in a raid.") return false end
    chan = "RAID"
  elseif where == "party" then
    if not inParty then C.Print("you're not in a party.") return false end
    chan = "PARTY"
  else
    if not (inRaid or inParty) then C.Print("you're not in a party or raid.") return false end
    chan = inRaid and "RAID" or "PARTY"
  end
  local line, why = C.SharePriceLine(id, mi, t, neutralHouse)
  if not line then C.Print(why) return false end
  if not C.SafeChat(line, chan, target) then C.Print("the game didn't let that line through just now.") return false end
  return true
end

function C.SharePriceItems(id, mi, t, neutralHouse)
  local out = {}
  local inRaid, inParty = IsInRaid and IsInRaid(), IsInGroup and IsInGroup()
  if inParty then out[#out + 1] = { "Share price: party (BETA)", function() C.SharePrice(id, mi, t, neutralHouse, "party") end } end
  if inRaid then out[#out + 1] = { "Share price: raid (BETA)", function() C.SharePrice(id, mi, t, neutralHouse, "raid") end } end
  if #out == 0 then out[1] = { C.SHARE_PRICE, function() C.SharePrice(id, mi, t, neutralHouse) end } end
  return out
end

function C.ScanAgeMinutes()
  local t = C.market.scanTime
  return t and math.floor((C.Now() - t) / 60) or nil
end


function C.Trend(id, days)
  local h = C.market.history[id]
  if not h then return nil end
  days = days or 5
  local today = day(C.Now())
  local xs, ys = {}, {}
  for d = today - days, today do
    local p = h[d]
    local v = p and p[1]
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



function C.WeekAvg(id, book)
  local h = ((book or C.market).history or {})[id]
  if not h then return nil end
  local today, sum, n = day(C.Now()), 0, 0
  for d = today - 7, today do
    local p = h[d]; local v = p and p[1]
    if v and v > 0 then sum, n = sum + v, n + 1 end
  end
  if n == 0 then return nil end
  return math.floor(sum / n + 0.5)
end









function C.TrimSaved(now)
  local d = C.db
  if not d then return 0, 0, 0 end
  now = now or C.Now()
  local today, cut = day(now), day(now) - HISTORY_DAYS
  local pts, scans, undo = 0, 0, 0
  for _, m in pairs(type(d.markets) == "table" and d.markets or {}) do
    if type(m) == "table" and type(m.history) == "table" then
      for id, h in pairs(m.history) do
        if type(h) == "table" then
          local newest
          for dd in pairs(h) do if type(dd) == "number" and (not newest or dd > newest) then newest = dd end end
          for dd in pairs(h) do
            if type(dd) == "number" and dd < cut and dd ~= newest then h[dd] = nil; pts = pts + 1 end
          end
          if next(h) == nil then m.history[id] = nil end
        end
      end
    end
  end
  local NP = C.NetPrices
  local np = d.netPrices
  if type(np) == "table" then
    local age = (NP and NP.MAX_AGE) or 3 * 86400
    local live = {}
    for who, sc in pairs(np) do
      if type(sc) == "table" and type(sc.items) == "table" then
        if now - (tonumber(sc.t) or 0) > age then np[who] = nil; scans = scans + 1 else live[#live + 1] = { who, tonumber(sc.t) or 0 } end
      end
    end
    table.sort(live, function(a, b) return a[2] > b[2] end)
    for i = (C.NET_SCANS_KEPT or 4) + 1, #live do np[live[i][1]] = nil; scans = scans + 1 end
    if scans > 0 and NP and NP.Invalidate then pcall(NP.Invalidate) end
  end
  local u = d.syncUndo
  if type(u) == "table" and now - (tonumber(u.t) or 0) > C.UNDO_KEEP then d.syncUndo = nil; undo = 1 end
  return pts, scans, undo
end




C.NET_SCANS_KEPT = 1
C.UNDO_KEEP = 3600
C.On("PLAYER_LOGIN", function() if C.After then C.After(25, function() pcall(C.TrimSaved) end) end end)
C.On("PLAYER_LOGOUT", function() pcall(C.TrimSaved) end)
