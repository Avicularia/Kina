-- Kina

















local _, C = ...
local GetItemInfo = C.GetItemInfo
local B = {}
C.Batches = B

local GAP = 15 * 60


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
  if v and v > 0 then return v end

  local lk = C.LastKnown and C.LastKnown(id)
  return lk and lk > 0 and lk or nil
end


local function priceOn(id, t)
  local h = t and C.market and C.market.history and C.market.history[id]
  if type(h) ~= "table" then return nil end
  local d = math.floor(t / 86400)
  for back = 0, 7 do
    local pt = h[d - back]
    local v = type(pt) == "table" and tonumber(pt[1])
    if v and v > 0 and v < 1e10 then return v end
  end
end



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

  return v > 0 and math.max(1, math.floor(v * r + 0.5)) or 0
end



function B.Duration(id, sphIn, shareIn)
  local T = C.Transport

  local sph = sphIn or (T and T.SoldPerHour and T.SoldPerHour(id))
  local mi = C.MarketItem and C.MarketItem(id)

  local listed = math.max(0, (mi and (mi.q or mi.n) or 0) - ((mi and mi.mine) or 0))
  local move = C.PriceHist and C.PriceHist.DayMove and mi and mi.m and C.PriceHist.DayMove(id, "home", mi.m)
  if not sph or sph <= 0 then return nil end

  local perHour = sph * (shareIn or 0.5)


  local pressure = (move and move > 0.15) or listed > sph * 24
  local out, best, bestLose = {}, nil, nil
  for _, h in ipairs(B.DURS) do
    local window = pressure and math.min(h, 2) or h
    local p = 1 - math.exp(-perHour * window)
    p = math.max(0.02, math.min(0.99, p))
    local dep = B.DepositEach(id, h)
    local lose = dep * (1 - p) / p
    out[h] = { p = p, lose = lose, dep = dep }
  end


  local least
  for _, h in ipairs(B.DURS) do least = math.min(least or out[h].lose, out[h].lose) end
  for _, h in ipairs(B.DURS) do
    if out[h].lose <= least * 1.25 + 5 then best, bestLose = h, out[h].lose; break end
  end
  local why = pressure and "undercut often: a short listing costs least to lose" or
    (best == 2 and "sells fast: 2 hours is enough" or "sells slowly at a steady price: a 2-hour listing would keep failing")
  return best, out, why
end


local cache, cacheN, cacheT



function B.PendingSold(list)
  local out, now = {}, C.Now()
  local box = C.db and type(C.db.mailbox) == "table" and C.db.mailbox or {}
  for ck, snap in pairs(C.db and type(C.db.ahHeld) == "table" and C.db.ahHeld or {}) do
    if type(snap) == "table" and snap.t and now - snap.t < 3 * 86400 and type(snap.sold) == "table" and next(snap.sold) then
      local since = {}
      for i = #list, 1, -1 do
        local e = list[i]
        if (tonumber(e.t) or 0) < snap.t then break end
        if e.kind == "ahsale" and e.id and (e.char == nil or e.char == ck) then since[e.id] = (since[e.id] or 0) + math.max(1, e.qty or 1) end
      end
      local read = type(box[ck]) == "table" and tonumber(box[ck].t) or 0
      for id, n in pairs(snap.sold) do
        local at = type(snap.arrive) == "table" and tonumber(snap.arrive[id]) or (snap.t + 3600)
        local left = (tonumber(n) or 0) - (since[id] or 0)
        if left > 0 and not (at <= now and read > at) then out[id] = (out[id] or 0) + left end
      end
    end
  end
  return out
end






function B.EventsOf(ids, list)
  local out = {}
  for id in pairs(ids) do out[id] = {} end
  for _, e in ipairs(list) do
    local o = out[e.id]
    if o then o[#o + 1] = e end
    if e.kind == "craft" and type(e.used) == "table" then
      for mat in pairs(e.used) do local m = mat ~= e.id and out[mat]; if m then m[#m + 1] = e end end
    end
  end
  return out
end
function B.MissedSales(id, n, list, evs)
  local waves, net = {}, 0
  for _, e in ipairs(evs or B.EventsOf({ [id] = true }, list)[id]) do
    local q = math.max(1, tonumber(e.qty) or 1)
    if e.kind == "craft" then
      if e.id == id then net = net + (tonumber(e.qty) or 0) end
      local u = type(e.used) == "table" and tonumber(e.used[id])
      if u then net = net - u end
    elseif e.id == id then
      if e.kind == "ahbuy" or e.kind == "vendorbuy" then net = net + math.max(0, tonumber(e.qty) or 1)
      elseif e.kind == "mailout" or e.kind == "vendorsale" or e.kind == "outbid" then net = net - q
      elseif e.kind == "ahsale" then
        net = net - q
        local pe = (tonumber(e.gross) or 0) / q
        for i = #waves, 1, -1 do
          local hit = false
          for _, p in ipairs(waves[i].posts) do if math.abs(p.each - pe) <= math.max(1, pe * 0.0005) then hit = true; break end end
          if hit then waves[i].seen = waves[i].seen + q; break end
        end
      elseif e.kind == "post" and (tonumber(e.each) or 0) > 0 then
        local w = waves[#waves]
        if not (w and e.t - w.last <= 600) then w = { t = e.t, max = 0, sum = 0, val = 0, dep = 0, seen = 0, posts = {} }; waves[#waves + 1] = w end
        w.last = e.t; w.max = math.max(w.max, q); w.sum = w.sum + q
        w.val = w.val + e.each * q; w.dep = w.dep + (tonumber(e.deposit) or 0)
        w.posts[#w.posts + 1] = { each = e.each }
        w.room, w.had = net - w.max, net
      end
    end
  end
  if #waves == 0 then return {} end

  for i = #waves - 1, 1, -1 do waves[i].room = math.min(waves[i].room, waves[i + 1].room) end
  local out, placed = {}, 0
  for i, w in ipairs(waves) do
    local lim = waves[i + 1] and math.max(0, math.min(n, waves[i + 1].room)) or n

    local take = math.min(lim, w.had) - placed
    if waves[i + 1] then take = math.min(take, math.max(0, w.sum - w.seen)) end
    if take > 0 then
      out[#out + 1] = { t = w.last + 1, qty = take, each = w.val / w.sum, dep = w.dep / w.sum }
      placed = placed + take
    end
  end
  return out
end
local function build(list)
  local lots = {}
  local postsOf = {}
  local byId = {}
  local open = {}
  local function push(id, qty, each, est, batch)
    if not id or not qty or qty <= 0 then return end
    lots[id] = lots[id] or {}
    table.insert(lots[id], { qty = qty, each = each or 0, est = est, batch = batch })
  end
  local function pull(id, qty, fixed, when)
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


      local p = (fixed and tonumber(fixed[id])) or priceOn(id, when) or marketNow(id)
      cost = cost + qty * (p or 0)
      est = true
    end
    return cost, est
  end
  local function unsold(b) return b.made - b.sold - b.used end
  local postedU, postedN, expiredN, soldAH = {}, {}, {}, {}
  local flips = {}
  local function oldestWith(id)
    for _, b in ipairs(byId[id] or {}) do if unsold(b) > 0 then return b end end
  end
  local cutNow = (C.settings and C.settings.ahCut) or 0.05
  for _, e in ipairs(list) do
    local k, id = e.kind, e.id
    if (k == "ahbuy" or k == "vendorbuy") and id then

      local q = tonumber(e.qty) or 1
      if q > 0 then push(id, q, e.each or (-(e.total or 0) / q), false) end
    elseif k == "craft" and id and (e.qty or 0) > 0 then
      local cost, est = 0, false
      for mat, q in pairs(e.used or {}) do local c, ce = pull(mat, q, e.pr, e.t); cost = cost + c; est = est or ce end
      local b = open[id]
      if not (b and e.t - b.last <= GAP) then
        b = { id = id, t = e.t, last = e.t, made = 0, cost = 0, sold = 0, used = 0, income = 0, deposits = 0, posts = 0, expired = 0, est = false, sales = {}, deps = {} }
        byId[id] = byId[id] or {}
        table.insert(byId[id], b)
        open[id] = b
      end
      b.made = b.made + e.qty; b.cost = b.cost + cost; b.est = b.est or est; b.last = e.t
      push(id, e.qty, cost / e.qty, est, b)
    elseif k == "post" and id and byId[id] then
      local b = oldestWith(id)
      postedU[id] = (postedU[id] or 0) + math.max(1, e.qty or 1); postedN[id] = (postedN[id] or 0) + 1
      local dep = (e.deposit or -(e.total or 0))
      if b then b.deposits = b.deposits + dep; b.posts = b.posts + 1; b.deps[#b.deps + 1] = { e.t, dep } end

      postsOf[id] = postsOf[id] or {}
      local q = math.max(1, e.qty or 1)
      local each = tonumber(e.each) or 0
      if each > 0 then table.insert(postsOf[id], { t = e.t, each = each, q = q, dep = (tonumber(e.deposit) or 0) / q }) end
    elseif k == "expired" and id and byId[id] then
      local b = oldestWith(id)
      expiredN[id] = (expiredN[id] or 0) + 1
      if b then b.expired = b.expired + 1 end
    elseif k == "outbid" and id and lots[id] then

      local ql, need = lots[id], math.max(1, e.qty or 1)
      for i = #ql, 1, -1 do
        if need <= 0 then break end
        local l = ql[i]
        if not l.batch and math.abs((l.each or 0) - (tonumber(e.each) or 0)) <= 1 then
          local t2 = math.min(need, l.qty); l.qty = l.qty - t2; need = need - t2
          if l.qty <= 0 then table.remove(ql, i) end
        end
      end
    elseif k == "mailout" and id then


      local ql, left = lots[id], math.max(1, e.qty or 1)
      while left > 0 and ql and ql[1] do
        local l = ql[1]; local t2 = math.min(left, l.qty)
        if l.batch then l.batch.used = l.batch.used + t2; l.batch.given = (l.batch.given or 0) + t2 end
        l.qty = l.qty - t2; left = left - t2
        if l.qty <= 0 then table.remove(ql, 1) end
      end
      for _, b in ipairs(byId[id] or {}) do
        if left <= 0 then break end
        local take = math.min(left, unsold(b))
        if take > 0 then b.used = b.used + take; b.given = (b.given or 0) + take; left = left - take end
      end
    elseif (k == "ahsale" or k == "vendorsale") and id and not byId[id] and lots[id] then


      local need = math.max(1, e.qty or 1)
      local ql = lots[id]
      while need > 0 and ql[1] do
        local l = ql[1]; local t2 = math.min(need, l.qty)
        l.qty = l.qty - t2; need = need - t2
        if l.qty <= 0 then table.remove(ql, 1) end
      end
    elseif (k == "ahsale" or k == "vendorsale") and id and byId[id] then
      local q = math.max(1, e.qty or 1)
      local paid = e.total or 0
      local left = q
      if k == "ahsale" and e.via ~= "trade" then soldAH[id] = (soldAH[id] or 0) + q end
      local function credit(b, take)
        b.sold = b.sold + take; b.income = b.income + paid * take / q
        b.lastSale = e.t
        b.sales[#b.sales + 1] = { e.t, take, paid * take / q }
      end




      local ql = lots[id]
      local per, order = {}, {}
      while left > 0 and ql and ql[1] do
        local l = ql[1]; local t2 = math.min(left, l.qty)
        if l.batch then
          if not per[l.batch] then per[l.batch] = 0; order[#order + 1] = l.batch end
          per[l.batch] = per[l.batch] + t2
        else
          flips[id] = flips[id] or {}
          table.insert(flips[id], { e.t, t2, paid * t2 / q })
        end
        l.qty = l.qty - t2; left = left - t2
        if l.qty <= 0 then table.remove(ql, 1) end
      end
      for _, b in ipairs(order) do credit(b, per[b]) end
      for _, b in ipairs(byId[id]) do
        if left <= 0 then break end
        local take = math.min(left, unsold(b))
        if take > 0 then credit(b, take); left = left - take end
      end
    end
  end




  local owned = B.Owned()
  local listedRecently = {}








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
  local pendingSold = ah and B.PendingSold(list) or {}
  if ah then
    for id, n in pairs(ah.active or ah.items) do listedRecently[id] = (listedRecently[id] or 0) + n end
  end
  local lost = {}
  for id, bs in pairs(byId) do
    local held = 0
    for _, b in ipairs(bs) do b.gone = 0; b.pending = 0; b.pendIncome = 0; held = held + math.max(0, unsold(b)) end



    local estCap = math.huge
    if (postedN[id] or 0) > 0 then
      local avg = postedU[id] / postedN[id]
      estCap = math.max(0, math.floor(postedU[id] - (expiredN[id] or 0) * avg - (soldAH[id] or 0) + 0.5))
    end

    local pend = pendingSold[id] or 0
    local pendEach
    if pend > 0 then

      local lp = postsOf[id] and postsOf[id][#postsOf[id]]
      local pe = B.SoldEach(id, ah.soldMoney and ah.soldMoney[id], ah.sold and ah.sold[id], lp and lp.each)
      pendEach = (pe or 0) * (1 - cutNow) + (lp and lp.dep or 0)
    end
    for i = #bs, 1, -1 do
      if pend <= 0 then break end
      local b = bs[i]
      local take = math.min(pend, math.max(0, unsold(b)))
      b.pending = take; b.pendIncome = take * pendEach
      b.used = b.used + take; pend = pend - take; held = held - take
    end
    if owned then
      local have = (owned[id] or 0) + (listedRecently[id] or 0)
      local gone = math.max(0, held - have)
      for _, b in ipairs(bs) do
        if gone <= 0 then break end

        if C.Now() - b.last > 600 then
          local take = math.min(gone, math.max(0, unsold(b)))
          b.used = b.used + take; gone = gone - take






          local after = false
          for _, p in ipairs(postsOf[id] or {}) do if p.t >= b.t then after = true; break end end
          if after then
            local estTake = math.min(take, estCap)
            estCap = estCap - estTake
            if estTake > 0 then lost[id] = (lost[id] or 0) + estTake; b.lost = estTake end
            take = take - estTake
          end
          b.gone = (b.gone or 0) + take
        end
      end
    end
  end




  if next(lost) then
    local evs = B.EventsOf(lost, list)
    for id, n in pairs(lost) do
      local bs, chunks = byId[id], {}
      for _, b in ipairs(bs) do for _, sl in ipairs(b.sales) do chunks[#chunks + 1] = { t = sl[1], q = sl[2], g = sl[3] } end end
      local left = n
      for _, f in ipairs(flips[id] or {}) do
        if left <= 0 then break end
        if f[1] >= bs[1].t then
          local take = math.min(left, f[2])
          chunks[#chunks + 1] = { t = f[1], q = take, g = f[3] * take / f[2] }; left = left - take
        end
      end
      if left > 0 then
        local ms = B.MissedSales(id, left, list, evs[id])
        for i, m in ipairs(ms) do

          local q = i == #ms and left or math.min(left, m.qty)
          chunks[#chunks + 1] = { t = m.t, q = q, g = q * (m.each * (1 - cutNow) + m.dep), est = true }; left = left - q
          if left <= 0 then break end
        end
      end
      for i, c in ipairs(chunks) do c.i = i end
      table.sort(chunks, function(x, y) if x.t ~= y.t then return x.t < y.t end return x.i < y.i end)
      local ci = 1
      for _, b in ipairs(bs) do
        local room = b.sold + (b.lost or 0)
        b.used = b.used + b.sold
        b.sold, b.income, b.sales, b.lastSale, b.estSold, b.estIncome = 0, 0, {}, nil, 0, 0
        while room > 0 and chunks[ci] do
          local c = chunks[ci]
          local take = math.min(room, c.q)
          local g = c.g * take / c.q
          if c.est then b.estSold = b.estSold + take; b.estIncome = b.estIncome + g; b.estT = c.t
          else b.sold = b.sold + take; b.used = b.used - take; b.income = b.income + g; b.lastSale = c.t; b.sales[#b.sales + 1] = { c.t, take, g } end
          c.g = c.g - g; c.q = c.q - take; room = room - take
          if c.q <= 0 then ci = ci + 1 end
        end
      end
    end
  end

  for id, bs in pairs(byId) do
    for _, b in ipairs(bs) do
      b.each = b.made > 0 and b.cost / b.made or 0
      b.held = math.max(0, unsold(b))
      b.estSold, b.estIncome = b.estSold or 0, b.estIncome or 0
      b.gone = b.gone or 0


      local nsold = b.sold + b.estSold
      b.profit = b.income + b.estIncome - b.each * nsold - b.deposits
      b.perUnit = nsold > 0 and b.profit / nsold or nil
    end
  end
  return byId
end
function B.Build()
  local list = C.Trades and C.Trades() or {}
  local last = list[#list]
  if cache and cacheN == #list and cacheT == (last and last.t) then return cache end
  local byId = build(list)
  cache, cacheN, cacheT = byId, #list, last and last.t
  return byId
end



local redrawSoon, redrawing
function B.Forget()
  cache = nil
  if redrawSoon or redrawing or not (C.After and C.ui and C.ui.frame and C.ui.frame:IsShown() and C.ui.tab == "Ledger") then return end
  redrawSoon = true
  C.After(0.5, function()
    redrawSoon = nil
    if not (C.Refresh and C.ui and C.ui.tab == "Ledger") then return end
    redrawing = true; pcall(C.Refresh); redrawing = nil
  end)
end
B.PriceNow = marketNow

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


function B.Summary(id)
  local bs = B.For(id)
  if #bs == 0 then return nil end
  local s = { batches = #bs, made = 0, sold = 0, profit = 0, held = 0, deposits = 0, income = 0, est = false, estSold = 0, mailN = 0, mailProfit = 0, inCraft = 0, given = 0 }
  for _, b in ipairs(bs) do
    s.mailN = s.mailN + (b.pending or 0); s.mailProfit = s.mailProfit + (b.pendIncome or 0) - (b.each or 0) * (b.pending or 0)
    s.inCraft = s.inCraft + (b.inCraft or 0); s.given = s.given + (b.given or 0)
    s.made = s.made + b.made; s.sold = s.sold + b.sold + (b.estSold or 0); s.profit = s.profit + b.profit
    s.estSold = s.estSold + (b.estSold or 0)
    s.held = s.held + b.held; s.deposits = s.deposits + b.deposits; s.income = s.income + b.income
    s.est = s.est or b.est; s.gone = (s.gone or 0) + (b.gone or 0)
    s.lastActive = math.max(s.lastActive or -math.huge, b.lastSale or -math.huge, b.last or -math.huge)
  end
  s.perUnit = s.sold > 0 and s.profit / s.sold or nil


  s.soldAll = s.sold + s.mailN
  s.perAll = s.soldAll > 0 and (s.profit + s.mailProfit) / s.soldAll or nil
  return s
end



function B.Verdict(id)
  local s = B.Summary(id)
  if not s then return nil end
  local h = B.Duration(id) or 2
  local cushion = cushionN() * B.DepositEach(id, h)
  if s.soldAll < 3 then

    if s.held == 0 and s.mailN == 0 then return { kind = "done", s = s, cushion = cushion, hours = h } end

    if C.Now() - (s.lastActive or 0) > 14 * 86400 then return { kind = "stuck", s = s, cushion = cushion, hours = h } end
    return { kind = "wait", s = s, cushion = cushion, hours = h }
  end
  local kind = (s.perAll <= 0) and "stop" or (s.perAll < cushion and "thin" or "keep")
  return { kind = kind, s = s, cushion = cushion, hours = h }
end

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
    return "|cff9d9d9dYour record: " .. s.soldAll .. " of " .. s.made .. " sold so far (" .. n .. ")|r"
  end
  local each = C.Money(math.floor(math.abs(s.perAll) + 0.5))
  if v.kind == "stop" then return "|cffff4040Your record: lost " .. each .. " each over " .. n .. ". Stop making it.|r" end
  if v.kind == "thin" then
    return "|cffffd000Your record: +" .. each .. " each over " .. n .. ", under " .. cushionN() .. " failed listings (" .. C.Money(math.floor(v.cushion)) .. ").|r"
  end
  return "|cff40ff40Your record: +" .. each .. " each over " .. n .. ". Keep making it.|r"
end

function B.ListLine(id, sph, share)
  local h, d, why = B.Duration(id, sph, share)
  if not h then return nil end
  local x = d[h]
  return string.format("|cff9d9d9dList for %dh: about %s in lost deposits a sale (%s)|r", h, C.Money(math.floor(x.lose + 0.5)), why)
end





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


B.owned = { t = 0, sold = {} }
function B.InMail(id)
  local o = B.owned
  if not (o and o.t and (C.Now and C.Now() or time()) - o.t < 3600) then return 0 end
  return o.sold[id] or 0
end


function B.SoldEach(id, m, n, each)
  local mi = C.MarketItem and C.MarketItem(id)
  local mk = mi and mi.m
  local pe = mk or each
  if type(m) == "table" and n and n > 0 and (m[1] or 0) > 0 then
    local a1, a2 = m[1] / n, (m[2] or m[1]) / n
    if mk and mk > 0 then pe = (math.abs(math.log(a1 / mk)) < math.abs(math.log(a2 / mk))) and a1 or a2 else pe = a1 end
  end
  return pe
end






function B.SalesOf(snap)
  if type(snap) ~= "table" then return {} end
  if type(snap.sales) == "table" then return snap.sales end
  local out = {}
  for id, n in pairs(type(snap.sold) == "table" and snap.sold or {}) do
    n = tonumber(n) or 0
    if n > 0 then
      local m = type(snap.soldMoney) == "table" and snap.soldMoney[id]
      out[#out + 1] = { id = id, n = n, bo = type(m) == "table" and m[1] or 0, bon = type(m) == "table" and m[2] or nil,
        at = type(snap.arrive) == "table" and tonumber(snap.arrive[id]) or ((tonumber(snap.t) or 0) + 3600) }
    end
  end
  return out
end

local depBack, depBackN = {}, -1
function B.DepositBack(id, ck)
  local tr = C.db and C.db.ledger and C.db.ledger.trades or {}
  if depBackN ~= #tr then depBack, depBackN = {}, #tr end
  local key = tostring(ck) .. ":" .. id
  local v = depBack[key]
  if v == nil then
    v = 0
    for i = #tr, math.max(1, #tr - 4000), -1 do
      local e = tr[i]
      if e.kind == "post" and e.id == id and (tonumber(e.qty) or 0) > 0 and (not ck or not e.char or e.char == ck) then v = (tonumber(e.deposit) or 0) / e.qty; break end
    end
    depBack[key] = v
  end
  return v
end
function B.ReadOwned()
  local AH = C_AuctionHouse
  if not (AH and AH.GetNumOwnedAuctions and AH.GetOwnedAuctionInfo) then return end
  local sold, active, soldMoney, arrive, live = {}, {}, {}, {}, {}
  local now0 = C.Now and C.Now() or time()


  local prev = C.db and type(C.db.ahHeld) == "table" and C.db.ahHeld[C.charKey or "?"]
  local was, used, sales = B.SalesOf(prev), {}, {}
  local function before(id, n, bo)
    for i, s in ipairs(was) do if not used[i] and s.id == id and s.n == n and (s.bo or 0) == bo then used[i] = true; return tonumber(s.at) end end
  end
  for i = 1, AH.GetNumOwnedAuctions() or 0 do
    local ok, a = pcall(AH.GetOwnedAuctionInfo, i)
    if ok and type(a) == "table" and a.itemKey and a.itemKey.itemID then
      local id = a.itemKey.itemID
      if a.status == 1 then sold[id] = (sold[id] or 0) + (a.quantity or 1)
        local left = tonumber(a.timeLeftSeconds)
        local n, bo1 = a.quantity or 1, tonumber(a.buyoutAmount) or 0
        local seen = before(id, n, bo1)
        local at = (left and left >= 0 and left <= 3600) and (now0 + left) or math.min(now0 + 3600, seen or now0 + 3600)
        sales[#sales + 1] = { id = id, n = n, bo = bo1, at = at }
        arrive[id] = math.min(arrive[id] or at, at)


        local bo = tonumber(a.buyoutAmount) or 0
        soldMoney[id] = soldMoney[id] or { 0, 0 }
        soldMoney[id][1] = soldMoney[id][1] + bo; soldMoney[id][2] = soldMoney[id][2] + bo * (a.quantity or 1)
      else
        active[id] = (active[id] or 0) + (a.quantity or 1)

        local nm = type(a.itemLink) == "string" and a.itemLink:match("%[(.-)%]") or nil
        if not nm then local r = C.Item and C.Item(id); nm = r and r.name end
        if not nm and GetItemInfo then nm = GetItemInfo(id) end


        local bid, tl = tonumber(a.bidAmount) or 0, tonumber(a.timeLeftSeconds)
        live[#live + 1] = { id = id, q = a.quantity or 1, bo = tonumber(a.buyoutAmount) or 0, name = nm,
          bid = bid > 0 and bid or nil, ends = (bid > 0 and tl and tl >= 0) and (now0 + tl) or nil }
      end
    end
  end

  local mb = C.db and type(C.db.mailbox) == "table" and C.db.mailbox[C.charKey or "?"]
  local read = type(mb) == "table" and tonumber(mb.t) or (C.db and tonumber(C.db.mailSince)) or now0
  for i, s in ipairs(was) do
    local at = tonumber(s.at) or 0
    if not used[i] and at <= now0 and at > read then sales[#sales + 1] = s end
  end
  local now = C.Now and C.Now() or time()
  B.owned = { t = now, sold = sold }

  if C.db then
    C.db.ahHeld = type(C.db.ahHeld) == "table" and C.db.ahHeld or {}
    local items = {}
    for id, n in pairs(active) do items[id] = n end
    for id, n in pairs(sold) do items[id] = (items[id] or 0) + n end
    C.db.ahHeld[C.charKey or "?"] = { t = now, items = items, sold = sold, soldMoney = soldMoney, arrive = arrive, live = live, sales = sales }
    B.Forget()
  end
end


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

  return oldest and { t = oldest, items = out, active = active, sold = sold, soldMoney = money, at = at } or nil
end





local soldPat
local function soldPattern()
  if not soldPat then
    local s0 = type(ERR_AUCTION_SOLD_S) == "string" and ERR_AUCTION_SOLD_S or "A buyer has been found for your auction of %s."
    s0 = s0:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
    s0 = s0:gsub("%%s", "(.+)")
    soldPat = "^" .. s0 .. "$"
  end
  return soldPat
end
local function idByName(name)
  local low = name:lower()
  for id, r in pairs(C.db and C.db.items or {}) do
    if type(r) == "table" and type(r.name) == "string" and r.name:lower() == low then return id end
  end
  if GetItemInfo then
    local _, link = GetItemInfo(name)
    local id = C.ItemIDFromLink and C.ItemIDFromLink(link)
    if id then return id end
  end
  return nil
end
function B.OnSoldMessage(msg)
  if type(msg) ~= "string" or not (C.db and C.charKey) then return false end
  local name = msg:match(soldPattern())


  if msg:lower():find("auction", 1, true) then
    C.db.ahMsgs = type(C.db.ahMsgs) == "table" and C.db.ahMsgs or {}
    table.insert(C.db.ahMsgs, { t = C.Now(), m = msg:sub(1, 160), ok = name and true or false })
    while #C.db.ahMsgs > 12 do table.remove(C.db.ahMsgs, 1) end
  end
  if not name then return false end

  name = (name:match("|h%[(.-)%]|h") or name:match("^%[(.-)%]$") or name):gsub("^%s+", ""):gsub("%s+$", "")
  C.db.ahHeld = type(C.db.ahHeld) == "table" and C.db.ahHeld or {}
  local now = C.Now()
  local snap = C.db.ahHeld[C.charKey]
  if type(snap) ~= "table" then snap = { t = now }; C.db.ahHeld[C.charKey] = snap end
  for _, k in ipairs({ "items", "sold", "soldMoney", "arrive", "live" }) do if type(snap[k]) ~= "table" then snap[k] = {} end end
  local low, pick, pickI = name:lower(), nil, nil
  for i, a in ipairs(snap.live) do
    if type(a) == "table" and type(a.name) == "string" and a.name:lower() == low then
      local each = (tonumber(a.bo) or 0) / math.max(1, tonumber(a.q) or 1)
      if not pick or each < pick.each then pick, pickI = { id = a.id, q = tonumber(a.q) or 1, bo = tonumber(a.bo) or 0, each = each }, i end
    end
  end
  local id = pick and pick.id or idByName(name)
  if not id then return false end
  local q = pick and pick.q or 1
  if pickI then table.remove(snap.live, pickI) end
  snap.sales = B.SalesOf(snap)
  snap.sales[#snap.sales + 1] = { id = id, n = q, bo = pick and pick.bo or 0, at = now + 3600 }

  if (tonumber(snap.arrive[id]) or 0) <= now then snap.sold[id] = 0; snap.soldMoney[id] = nil end
  snap.sold[id] = (snap.sold[id] or 0) + q
  snap.items[id] = math.max(snap.items[id] or 0, snap.sold[id])
  if pick and pick.bo > 0 then
    snap.soldMoney[id] = snap.soldMoney[id] or { 0, 0 }
    snap.soldMoney[id][1] = snap.soldMoney[id][1] + pick.bo
    snap.soldMoney[id][2] = snap.soldMoney[id][2] + pick.bo * q
  end
  local at = now + 3600
  if (tonumber(snap.arrive[id]) or 0) <= now then snap.arrive[id] = at else snap.arrive[id] = math.min(snap.arrive[id], at) end
  if B.owned and B.owned.sold then B.owned.sold[id] = (B.owned.sold[id] or 0) + q end
  B.Forget()
  return true, id, q
end
C.On("CHAT_MSG_SYSTEM", function(_, msg)
  local ok, did = pcall(B.OnSoldMessage, msg)
  if ok and did and C.Widget and C.Widget.RefreshMail then pcall(C.Widget.RefreshMail) end
end)
C.On("OWNED_AUCTIONS_UPDATED", function()
  pcall(B.ReadOwned)
  if C.Widget and C.Widget.RefreshMail then pcall(C.Widget.RefreshMail) end
end)
C.On("AUCTION_HOUSE_SHOW", function()
  if C.After and C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then
    C.After(3, function() pcall(C_AuctionHouse.QueryOwnedAuctions, {}) end)
  end
end)
function B.Rows(since)
  local out = {}
  local GREY, GOLD = "|cff9d9d9d", "|cffffc54a"
  local function money(v) return v and v ~= 0 and C.Money(math.floor(v + 0.5)) or (GREY .. "-|r") end
  local function signed(v)
    if not v then return GREY .. "-|r" end
    return (v >= 0 and "|cff40ff40+" or "|cffff4040-") .. C.Money(math.floor(math.abs(v) + 0.5)) .. "|r"
  end
  local items = {}
  for id, bs in pairs(B.Build()) do
    local any = false
    for _, b in ipairs(bs) do if B.InPeriod(b, since) then any = true; break end end
    if any then items[#items + 1] = { id = id, last = bs[#bs].last } end
  end
  table.sort(items, function(a, b) return a.last > b.last end)
  for _, it in ipairs(items) do
    local s, v = B.Summary(it.id), B.Verdict(it.id)




    local p = since and B.ItemPeriod(it.id, since)
    local r = C.Item and C.Item(it.id)
    local nm = (r and r.name) or (GetItemInfo and GetItemInfo(it.id)) or ("item " .. it.id)
    local word = v.kind == "keep" and "|cff40ff40keep making|r" or v.kind == "thin" and "|cffffd000thin|r" or v.kind == "stop" and "|cffff4040stop|r"
      or v.kind == "done" and (GREY .. "used, not sold|r") or v.kind == "stuck" and "|cffff8040not selling|r" or (GREY .. "still selling|r")



    local inMail = s.mailN or 0


    local bs = B.For(it.id)
    local allCost = 0
    for _, b in ipairs(bs) do allCost = allCost + (tonumber(b.each) or 0) * (tonumber(b.made) or 0) end
    if p then
      local held = 0
      for _, b in ipairs(bs) do held = held + (b.held or 0) end
      local perU = p.nsold > 0 and (p.profit / p.nsold) or nil
      out[#out + 1] = { cols = { GOLD .. nm .. "|r", tostring(p.made), tostring(p.nsold), tostring(held), p.made > 0 and money(p.madeCost / p.made) or "",
        p.madeCost > 0 and money(math.floor(p.madeCost + 0.5)) or "", money(p.deposits), signed(p.profit), perU and signed(perU) or (GREY .. "-|r"), word },
        sort = { nm, p.made, p.nsold, held, p.made > 0 and p.madeCost / p.made or 0, p.madeCost, p.deposits, p.profit, perU or 0, 0 }, id = it.id, head = true, group = it.id }
    else
    out[#out + 1] = { cols = { GOLD .. nm .. "|r" .. (s.est and (GREY .. " est.|r") or ""), tostring(s.made), tostring(s.sold) .. ((s.estSold or 0) > 0 and "|cffffd000~|r" or ""), tostring(s.held), "",
      allCost > 0 and money(math.floor(allCost + 0.5)) or "", money(s.deposits), signed(s.profit), signed(s.perUnit), word .. ((s.estSold or 0) > 0 and "|cffffd000 est.|r" or "") }, sort = { nm, s.made, s.sold, s.held, 0, allCost, s.deposits, s.profit, s.perUnit or 0, 0 }, id = it.id, group = it.id, head = true }
    end
    if inMail > 0 then
      local mp = s.mailProfit or 0
      out[#out + 1] = { cols = { "|cff7cfc00   sold, gold still in the mail|r", "", "|cff7cfc00+" .. inMail .. "|r", "", "", "", "", signed(mp), signed(mp / inMail), "" },
        sort = { nm, 0, inMail, 0, 0, 0, 0, mp, mp / inMail, 0 }, id = it.id, group = it.id, mail = true }
    end
    if p and p.olderN > 0 then
      out[#out + 1] = { cols = { GREY .. "   sold from earlier batches|r", "", tostring(p.olderN), "", "", "", p.olderDep > 0 and money(p.olderDep) or "", signed(p.olderProfit), signed(p.olderProfit / p.olderN), "" },
        sort = { nm, 0, p.olderN, 0, 0, 0, p.olderDep, p.olderProfit, p.olderProfit / p.olderN, 0 }, id = it.id, group = it.id }
    end
    local shown = bs
    if p then shown = {}; for _, b in ipairs(bs) do if (b.t or 0) >= since then shown[#shown + 1] = b end end end
    for i = #shown, 1, -1 do
      local b = shown[i]
      local notes = {}
      if b.expired > 0 then notes[#notes + 1] = b.expired .. " expired" end
      if (b.estSold or 0) > 0 then notes[#notes + 1] = "|cffffd000" .. b.estSold .. " sold, mail missed (est.)|r" .. GREY end
      if (b.gone or 0) > 0 then notes[#notes + 1] = b.gone .. " never listed: used or gone" end


      if (b.inCraft or 0) > 0 then notes[#notes + 1] = b.inCraft .. " used in other crafts" end
      if (b.given or 0) > 0 then notes[#notes + 1] = b.given .. " mailed away" end
      if (b.pending or 0) > 0 then notes[#notes + 1] = b.pending .. " in the mail" end
      local soldTxt = tostring(b.sold + (b.estSold or 0)) .. (((b.estSold or 0) > 0) and "|cffffd000~|r" or "")
      out[#out + 1] = { cols = { GREY .. "   " .. date("%b %d %H:%M", b.t) .. (#notes > 0 and (", " .. table.concat(notes, ", ")) or "") .. "|r",
        tostring(b.made), soldTxt, tostring(b.held), money(b.each) .. (b.est and (GREY .. " est.|r") or ""),
        b.each and money(math.floor(b.each * (b.made or 0) + 0.5)) or "", money(b.deposits), signed(b.profit), signed(b.perUnit), "" },
        sort = { nm, b.made, b.sold, b.held, b.each, (b.each or 0) * (b.made or 0), b.deposits, b.profit, b.perUnit or 0, 0 }, id = it.id, group = it.id }
    end
  end
  return out
end










function B.Period(since)
  local r = { made = 0, madeCost = 0, nsold = 0, sold = 0, soldCost = 0, deposits = 0, profit = 0, estN = 0, estSold = 0, mail = 0, mailN = 0, batches = 0, gone = 0 }
  local allTime = not since
  for id, bs in pairs(B.Build()) do
    for _, b in ipairs(bs) do
      local each = b.each or 0
      local touched = false
      if allTime or (b.t or 0) >= since then
        r.made = r.made + (b.made or 0); r.madeCost = r.madeCost + each * (b.made or 0); touched = true
      end
      for _, sl in ipairs(b.sales or {}) do
        if allTime or sl[1] >= since then
          r.nsold = r.nsold + sl[2]; r.sold = r.sold + sl[3]; r.soldCost = r.soldCost + each * sl[2]; touched = true
        end
      end
      for _, dp in ipairs(b.deps or {}) do
        if allTime or dp[1] >= since then r.deposits = r.deposits + dp[2]; touched = true end
      end
      if (b.estSold or 0) > 0 and (allTime or (b.estT or 0) >= since) then
        r.estN = r.estN + b.estSold; r.estSold = r.estSold + (b.estIncome or 0); r.soldCost = r.soldCost + each * b.estSold; touched = true
      end
      if (b.pending or 0) > 0 then


        local pend = b.pending
        local ah = B.AHHeld()
        local m, n = ah and ah.soldMoney and ah.soldMoney[b.id or id], ah and ah.sold and ah.sold[b.id or id]
        local pe = B.SoldEach(b.id or id, m, n, each)
        r.mailN = r.mailN + pend
        r.mail = r.mail + math.floor(pend * pe * (1 - ((C.settings and C.settings.ahCut) or 0.05)))
      end
      if allTime then r.gone = r.gone + (b.gone or 0) end
      if touched then r.batches = r.batches + 1 end
    end
  end
  r.profit = r.sold + r.estSold - r.soldCost - r.deposits

  r.spent, r.kept, r.total = r.madeCost + r.deposits, 0, r.profit
  return r
end


function B.ItemPeriod(id, since)
  local r = { made = 0, madeCost = 0, nsold = 0, sold = 0, soldCost = 0, deposits = 0, olderN = 0, olderProfit = 0, olderDep = 0 }
  for _, b in ipairs(B.For(id)) do
    local each = b.each or 0
    local older = (b.t or 0) < since
    if not older then r.made = r.made + (b.made or 0); r.madeCost = r.madeCost + each * (b.made or 0) end
    for _, sl in ipairs(b.sales or {}) do
      if sl[1] >= since then
        r.nsold = r.nsold + sl[2]; r.sold = r.sold + sl[3]; r.soldCost = r.soldCost + each * sl[2]
        if older then r.olderN = r.olderN + sl[2]; r.olderProfit = r.olderProfit + sl[3] - each * sl[2] end
      end
    end
    for _, dp in ipairs(b.deps or {}) do
      if dp[1] >= since then r.deposits = r.deposits + dp[2]; if older then r.olderDep = r.olderDep + dp[2]; r.olderProfit = r.olderProfit - dp[2] end end
    end
    if (b.estSold or 0) > 0 and (b.estT or 0) >= since then
      r.nsold = r.nsold + b.estSold; r.sold = r.sold + (b.estIncome or 0); r.soldCost = r.soldCost + each * b.estSold
      if older then r.olderN = r.olderN + b.estSold; r.olderProfit = r.olderProfit + (b.estIncome or 0) - each * b.estSold end
    end
  end
  r.profit = r.sold - r.soldCost - r.deposits
  return r
end

function B.InPeriod(b, since)
  if not since then return true end
  if (b.t or 0) >= since or (b.last or 0) >= since then return true end
  for _, sl in ipairs(b.sales or {}) do if sl[1] >= since then return true end end
  for _, dp in ipairs(b.deps or {}) do if dp[1] >= since then return true end end
  if (b.estSold or 0) > 0 and (b.estT or 0) >= since then return true end
  return false
end

function B.Since(key)
  local now = C.Now()
  if key == "today" then

    local t = date and date("*t", now)
    if t and time then
      local mid = time({ year = t.year, month = t.month, day = t.day, hour = 0, min = 0, sec = 0 })
      if mid and mid <= now and now - mid < 86400 then return mid end
    end
    return now - 86400
  elseif key == 7 or key == 30 then return now - key * 86400 end
  return nil
end

function B.Open() if C.OpenLedgerView then C.OpenLedgerView("crafts") end end

if C.OnLedger == nil then C.OnLedger = function() B.Forget() end
else local prev = C.OnLedger; C.OnLedger = function(...) B.Forget(); return prev(...) end end
