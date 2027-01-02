-- Kina














local _, C = ...
local GetItemCount = C.GetItemCount
local PL = {}
C.CraftPlan = PL


local DEEP, KEEP = 6, 0.9
local AGAIN, STALE = 30, 90
local GOLD, GREY, AMBER, GREEN, RED, WHITE, TEAL = "|cffffc857", "|cff9d9d9d", "|cffffb84a", "|cff7cfc00", "|cffff6060", "|cffffffff", "|cff6fd6c8"

local function clock() return GetTime and GetTime() or 0 end
local function CP() return C.CraftPrices end
local function data()
  local d = C.Shop.Data()
  for _, k in ipairs({ "craft", "way", "cap" }) do if type(d[k]) ~= "table" then d[k] = {} end end
  return d
end
local cache
local function changed() cache = nil end


function PL.Recipe(e) local cat = C.RecipeCatalog and C.RecipeCatalog() or {}; return e and cat[e.spell] end
function PL.Count() return #data().craft end
local function entry(spell) for i, e in ipairs(data().craft) do if e.spell == spell then return e, i end end end
function PL.Has(spell) return entry(spell) ~= nil end



local function finished(e) return (e.made or 0) > 0 and (e.made or 0) >= (e.want or 0) end
PL.Finished = finished
local function fresh(e, n)
  e.want, e.made, e.got, e.due, e.t = n, 0, nil, nil, C.Now()
  local d, idle = data(), true
  for _, x in ipairs(d.craft) do if x ~= e and (x.made or 0) > 0 and not finished(x) then idle = false end end
  if idle then d.got = {} end
end
function PL.Add(r, n)
  if not (r and r.spell and r.out and r.reagents) then return false end
  n = math.max(1, math.floor(tonumber(n) or 1))
  local e = entry(r.spell)
  if e then if finished(e) then fresh(e, n) elseif n > e.want then e.want = n end
  else table.insert(data().craft, { spell = r.spell, id = r.out, want = n, made = 0, t = C.Now() }) end
  PL.Recap()
  return true
end
function PL.Remove(spell)
  local _, i = entry(spell)
  if i then table.remove(data().craft, i) end
  if #data().craft == 0 then local d = data(); wipe(d.way); wipe(d.cap); d.got = nil end
  PL.Recap()
end
function PL.SetWant(spell, n)
  local e = entry(spell)
  n = tonumber(n)
  if e and n and n >= 1 then
    n = math.floor(n)
    if finished(e) and n ~= e.want then fresh(e, n) else e.want = n end
    PL.Recap()
  end
end







PL.IDLE = 4 * 3600
function PL.Restart()
  local d, any = data(), false
  for _, e in ipairs(d.craft) do
    if (e.made or 0) > 0 and not finished(e) and C.Now() - (e.last or e.t or 0) > PL.IDLE then
      fresh(e, math.max(1, (e.want or 0) - (e.made or 0))); any = true
    end
  end
  return any
end
function PL.ScanMade()
  local d = data()
  if #d.craft == 0 then return end
  PL.Restart()
  local first = type(d.got) ~= "table"
  if first then d.got = {}; for _, e in ipairs(d.craft) do e.due = e.made or 0 end end
  local function part(x) local g = d.got[x.id] or { n = 0, v = 0, due = 0 }; d.got[x.id] = g; g.due = (g.due or 0) + (tonumber(x.qty) or 1); changed() end
  local list, from = C.Trades and C.Trades() or {}, math.huge
  for _, e in ipairs(d.craft) do from = math.min(from, e.t or 0) end
  for i = #list, math.max(1, #list - 400), -1 do
    local x = list[i]
    if (tonumber(x.t) or 0) < from - 5 then break end
    if first and x.kind == "craft" and x.planSeen then
      local mine; for _, e in ipairs(d.craft) do mine = mine or e.id == x.id end
      if not mine then part(x) end
    elseif x.kind == "craft" and not x.planSeen then
      x.planSeen = true
      local mine
      for _, e in ipairs(d.craft) do
        if e.id == x.id and (x.t or 0) >= (e.t or 0) - 5 and (e.made or 0) < e.want then
          local was = e.made or 0
          e.made = math.min(e.want, was + (tonumber(x.qty) or 1)); e.due = (e.due or 0) + e.made - was; changed(); mine = true
          e.last = C.Now()
          break
        end
      end
      if not mine then part(x) end
    end
  end
end



local function buyable(id, q)
  local n = math.max(1, math.ceil(q))
  local p, w = CP().Buy(id, n, true)
  if not p or w == "old" then local p2, w2 = CP().Buy(id, n); if p2 then p, w = p2, w2 end end
  if w == "vendor" and not (C.MerchantSteady and C.MerchantSteady(id)) then return nil end
  return p, w
end
local function makersOf(id)
  local out = {}
  for _, r in ipairs(CP().Makers(id) or {}) do if CP().Known(r) then out[#out + 1] = r end end
  return out
end

local function slow(r) return C.Cooldowns and C.Cooldowns.Known and C.Cooldowns.Known(r.name) or false end
local function stock(id)
  local S = C.Shop

  local keep = S.WantOf(id)
  for _, e in ipairs(data().craft) do if e.id == id then keep = keep + (e.made or 0) end end
  return math.max(0, S.Have(id) + S.InMail(id) - keep)
end

local function buyAll(id, q)
  if q <= 0 then return 0 end
  local p, w = buyable(id, q)
  return p and p * q, w
end

local cheapest
local function makeAll(id, q, path, deep)
  if q <= 0 then return 0 end
  local best, r
  if deep >= DEEP or path[id] then return nil end
  path[id] = true
  for _, m in ipairs(makersOf(id)) do
    local y, sum = CP().Yield(m), 0
    for part, n in pairs(m.reagents) do
      local x = cheapest(part, q / y * n - math.min(stock(part), q / y * n), path, deep + 1)
      if not x then sum = nil; break end
      sum = sum + x
    end
    if sum and (not best or sum < best) then best, r = sum, m end
  end
  path[id] = nil
  return best, r
end
cheapest = function(id, q, path, deep)
  if q <= 0 then return 0 end
  local buy, way = buyAll(id, q), data().way[id]
  if way == "buy" and buy then return buy end
  local make, r = makeAll(id, q, path, deep)
  if way == "craft" and make then return make end
  if make and buy and slow(r) then return buy end
  return buy and make and math.min(buy, make) or buy or make
end



local function split(id, N)
  local x = { make = 0, buy = N }
  local way = data().way[id]
  local B, M = {}, {}
  local function buys(q) if B[q] == nil then B[q] = buyAll(id, q) or false end return B[q] end
  local function makes(q) if M[q] == nil then M[q] = makeAll(id, q, {}, 1) or false end return M[q] end
  local n = math.max(1, N)
  local all, own = buys(n), makes(n)
  local _, w = buyAll(id, n)
  local _, r = makeAll(id, n, {}, 1)
  x.where, x.r = w, own and r or nil
  x.buyEach, x.makeEach = all and all / n, own and own / n
  if N <= 0 then x.buy = 0; x.way = own and (way == "craft" or way ~= "buy" and not (r and slow(r)) and (not all or own < all)) and "craft" or "buy"; x.cost = 0; return x end
  local k = 0
  if own and (way == "craft" or not all) then k = N
  elseif not own or way == "buy" or slow(r) then k = 0
  else
    k = own < all and N or 0
    local pure = math.min(own, all)


    local step = math.max(1, math.ceil(CP().Yield(r)))
    if N > step and own - (makes(N - step) or own) > (buys(step) or 0) and all - (buys(N - step) or all) > (makes(step) or 0) then
      local lo, hi = 0, math.floor(N / step)
      while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        local up = (makes(mid * step) or math.huge) - (makes((mid - 1) * step) or 0)
        local down = (buys(N - (mid - 1) * step) or math.huge) - (buys(N - mid * step) or 0)
        if up <= down then lo = mid else hi = mid end
      end
      local q = lo * step
      local both = q > 0 and (makes(q) or math.huge) + (buys(N - q) or math.huge)
      if both and both < pure * 0.98 then k = q end
    end
  end
  x.make, x.buy = k, N - k
  x.way = k > 0 and "craft" or "buy"
  x.bought, x.made = x.buy > 0 and buys(x.buy) or 0, k > 0 and makes(k) or 0
  x.saves = all and k > 0 and all - x.bought - x.made or nil
  return x
end
local function sellNet(id) local s = CP().Sells(id)[1]; return s and s.net or nil end







local function earned(out, finals, reach)
  local d = data()
  local got = d.got or {}
  d.got = got
  local U, full
  local function unit(id, deep, path)
    if U[id] then return U[id] end
    if deep > DEEP or path[id] then return {} end
    path[id] = true
    local b, best, r = buyable(id, math.max(1, full and full[id] or 1)), nil, nil
    for _, m in ipairs(makersOf(id)) do
      local sum = 0
      for p, n in pairs(m.reagents) do local u = unit(p, deep + 1, path); if not u.cost then sum = nil; break end; sum = sum + u.cost * n end
      if sum then sum = sum / CP().Yield(m); if not best or sum < best then best, r = sum, m end end
    end
    path[id] = nil
    local way = d.way[id]
    local made = best and (way == "craft" or not b or way ~= "buy" and not slow(r) and best < b) or false
    U[id] = { buy = b, made = made, r = r, cost = made and best or b }
    return U[id]
  end

  local function worth(id, deep)
    local u = unit(id, deep, {})
    if u.worth then return u.worth end
    if not (u.made and u.r) or deep > DEEP then u.worth, u.adds = u.cost or 0, 0; return u.worth end
    local inside = 0
    for p, n in pairs(u.r.reagents) do inside = inside + worth(p, deep + 1) * n end
    inside = inside / CP().Yield(u.r)
    u.worth = math.max(u.buy or 0, inside); u.adds = u.worth - inside
    return u.worth
  end
  local uses = {}
  for pass = 1, 2 do
    U = {}
    local now = {}
    for i, f in ipairs(finals) do
      local use = {}
      local function walk(r, q, deep)
        if deep > DEEP then return end
        for p, n in pairs(r.reagents) do
          local need = q * n / CP().Yield(r)
          now[p] = (now[p] or 0) + need * f.e.want
          local u = unit(p, 1, {})
          if u.r and (u.made or got[p]) then use[p] = (use[p] or 0) + need; walk(u.r, need, deep + 1) end
        end
      end
      walk(f.r, 1, 1)
      uses[i] = use
    end
    full = now
  end
  local share
  for i, f in ipairs(finals) do
    local cost = 0
    for p, n in pairs(f.r.reagents) do local c = unit(p, 1, {}).cost; if not c then cost = nil; break end; cost = cost + c * n end
    f.each = f.price and cost and f.price - cost / CP().Yield(f.r) or nil
    local parts = 0
    for p, q in pairs(uses[i]) do worth(p, 1); parts = parts + (U[p].adds or 0) * q end

    if f.each and f.each > 0 then share = math.min(share or 1, parts > 0 and 0.8 * f.each / parts or 1) end
  end
  share = share or 0
  local spent = {}
  out.made, out.whole = 0, 0
  for i, f in ipairs(finals) do
    local e = f.e
    if f.each and (e.due or 0) > 0 then e.got = (e.got or 0) + f.each * e.due; e.due = nil end
    f.got = e.got or 0
    out.made = out.made + f.got
    if out.whole and f.each then out.whole = out.whole + f.got + f.each * f.net else out.whole = nil end
    for p, q in pairs(uses[i]) do spent[p] = (spent[p] or 0) + q * (e.made or 0) end
  end
  for id, g in pairs(got) do
    local N = full[id] or 0
    if not reach[id] then got[id] = nil
    else
      if (g.due or 0) > 0 then
        worth(id, 1)
        local n = math.min(g.due, math.max(0, math.ceil(N - 0.001) - g.n))
        g.n, g.v, g.due = g.n + n, g.v + n * share * (U[id].adds or 0), nil
      end
      if N > 0 and g.n > math.ceil(N) then g.v = g.v * math.ceil(N) / g.n; g.n = math.ceil(N) end
      if g.n > 0 then out.made = out.made + g.v * (1 - math.min(1, (spent[id] or 0) / g.n)) end
    end
  end
  for _, s in ipairs(out.steps) do
    worth(s.id, 1)
    s.each2 = share * (U[s.id].adds or 0)
    s.got = got[s.id] and got[s.id].v or 0
    s.madeN = got[s.id] and got[s.id].n or 0
  end
end


function PL.Solve()
  if cache and cache.at == clock() then return cache end
  pcall(PL.ScanMade)
  local out = { at = clock(), crafts = {}, buy = {}, steps = {}, uses = {}, cost = 0, unknown = 0, secs = 0, income = 0, all = 0, ah = 0 }
  cache = out
  local need, order, seen = {}, {}, {}
  local function visit(id, deep)
    if seen[id] then return end
    seen[id] = true
    if deep < DEEP then for _, r in ipairs(makersOf(id)) do for m in pairs(r.reagents) do visit(m, deep + 1) end end end
    order[#order + 1] = id
  end
  local finals = {}
  for _, e in ipairs(data().craft) do
    local r = PL.Recipe(e)
    local row = { e = e, r = r, id = e.id, left = math.max(0, e.want - (e.made or 0)) }
    out.crafts[#out.crafts + 1] = row
    if r then
      row.crafts = math.ceil(row.left / CP().Yield(r) - 0.001)
      for m, n in pairs(r.reagents) do need[m] = (need[m] or 0) + n * row.crafts; visit(m, 1) end
      row.day, row.measured = CP().Reach(e.id)
      row.net = sellNet(e.id)
      if row.net then out.income = out.income + row.net * row.crafts * CP().Yield(r) else out.noPrice = true end
      out.secs = out.secs + (CP().CraftSecs(r) or 0) * row.crafts
      finals[#finals + 1] = { id = e.id, r = r, crafts = row.crafts, need = e.want, have = e.made or 0, net = row.left, final = true, e = e, price = row.net }
    end
  end

  for i = #order, 1, -1 do
    local id = order[i]
    local D = need[id] or 0
    if D > 0 then
      out.uses[id] = true
      local have = stock(id)
      local net = math.max(0, D - have)
      local x = split(id, net)
      local function row(n) return { id = id, need = D, have = have, net = n, where = x.where, r = x.r, buy = x.buyEach, make = x.makeEach, both = x.make > 0 and x.buy > 0 } end
      if x.make > 0 or x.way == "craft" then
        local r = row(x.make)
        r.way, r.saves = "craft", x.saves
        r.crafts = math.ceil(x.make / CP().Yield(x.r) - 0.001)
        for m, n in pairs(x.r.reagents) do need[m] = (need[m] or 0) + n * r.crafts end
        out.secs = out.secs + (CP().CraftSecs(x.r) or 0) * r.crafts
        table.insert(out.steps, 1, r)
      end
      if x.buy > 0 or x.way == "buy" then
        local r = row(x.buy)
        r.way = "buy"
        r.each = x.buy > 0 and x.bought and x.bought / x.buy or x.buyEach
        if x.buy > 0 then
          if x.bought then out.cost = out.cost + x.bought; out.all = out.all + x.bought; if x.where ~= "vendor" then out.ah = out.ah + x.bought end
          else out.unknown = out.unknown + 1 end
        end
        table.insert(out.buy, 1, r)
      end

      local used = D - net
      local one = used > 0 and (x.buyEach and x.makeEach and math.min(x.buyEach, x.makeEach) or x.buyEach or x.makeEach)
      if one then out.all = out.all + one * used; if x.where ~= "vendor" then out.ah = out.ah + one * used end end
    end
  end
  table.sort(out.buy, function(a, b)
    if (a.net > 0) ~= (b.net > 0) then return a.net > 0 end
    return C.Shop.NameOf(a.id) < C.Shop.NameOf(b.id)
  end)
  earned(out, finals, seen)
  for _, s in ipairs(finals) do out.steps[#out.steps + 1] = s end
  out.profit = not out.noPrice and out.unknown == 0 and out.income - out.all or nil
  return out
end
function PL.Uses(id) return PL.Count() > 0 and PL.Solve().uses[id] == true end
function PL.ToBuy() if PL.Count() == 0 then return 0 end; local n = 0; for _, r in ipairs(PL.Solve().buy) do if r.net > 0 then n = n + 1 end end; return n end

function PL.Flip(id)
  local d, now, n = data(), nil, 1
  local p = PL.Solve()
  for _, t in ipairs({ p.steps, p.buy }) do for _, r in ipairs(t) do if r.id == id and not r.final then now = now or r; n = math.max(n, r.need) end end end
  if not now then return false end
  local to = now.way == "craft" and "buy" or "craft"
  if to == "craft" and not now.make or to == "buy" and not now.buy then return false end
  d.way[id] = nil
  changed()
  local x = split(id, n)
  if x.way ~= to or x.make > 0 and x.buy > 0 then d.way[id] = to end
  PL.Recap()
  return true
end



function PL.Recap()
  changed()
  local d = data()
  for id, c in pairs(d.cap) do if type(c) ~= "table" or not c.own then d.cap[id] = nil end end
  if C.Shop.Refresh then C.Shop.Refresh() end
  if CP() and CP().PlanLabel then CP().PlanLabel() end
end
function PL.Cap(row)
  local d = data()
  local c = d.cap[row.id]

  if c and (c.own or (c.k == KEEP and C.Now() - (c.t or 0) < 12 * 3600)) then return c.v, c.own end
  if not row.each then return nil end
  local p = PL.Solve()
  local k = 1
  if p.profit and p.profit > 0 and p.ah > 0 then k = 1 + (1 - KEEP) * p.profit / p.ah end
  local v = row.each * k
  v = math.max(1, math.ceil(row.each), math.floor(v))
  d.cap[row.id] = { v = v, t = C.Now(), k = KEEP }
  return v, false
end



PL.KEEPS = { 1, 0.75, 0.5, 0.25 }
function PL.CapFor(row, keep)
  if not (row and row.each) then return nil end
  local p = PL.Solve()
  local k = 1
  if p.profit and p.profit > 0 and p.ah > 0 then k = 1 + (1 - keep) * p.profit / p.ah end
  return math.max(1, math.ceil(row.each), math.floor(row.each * k))
end
function PL.SetCap(id, v)
  data().cap[id] = v and v > 0 and { v = math.floor(v), own = true, t = C.Now() } or nil
  changed()
  if C.Shop.Refresh then C.Shop.Refresh() end
end

function PL.Coins(s)
  s = tostring(s or ""):lower():gsub("%s+", ""):gsub(",", ".")
  local v, any = 0, false
  for n, u in s:gmatch("(%d*%.?%d+)([gsc])") do v = v + tonumber(n) * (u == "g" and 10000 or u == "s" and 100 or 1); any = true end
  if any then return math.floor(v + 0.5) end
  local n = tonumber(s)
  return n and math.floor(n * 100 + 0.5) or nil
end
function PL.Words(v)
  v = math.floor((v or 0) + 0.5)
  local g, s, c = math.floor(v / 10000), math.floor(v / 100) % 100, v % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. "g" end
  if s > 0 then t[#t + 1] = s .. "s" end
  if c > 0 and g == 0 or #t == 0 then t[#t + 1] = c .. "c" end
  return table.concat(t, " ")
end


local live, asked = {}, nil
PL._live = live
local function AH() return C_AuctionHouse end
function PL.Look(id)
  local A = AH()
  if not (C.ahOpen and A and A.SendSearchQuery) then return false end
  local sort = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
  local ok = pcall(A.SendSearchQuery, C.Shop.KeyOf(id), { { sortOrder = sort, reverseSort = false } }, false)
  if ok then asked = { id = id, at = clock() } end
  return ok
end
local function heard(id, rows)
  if not (id and PL.Count() > 0 and PL.Uses(id)) then return end
  table.sort(rows, function(a, b) return a[1] < b[1] end)
  live[id] = { at = clock(), rows = rows }
  if asked and asked.id == id then asked = nil end
  local cap = data().cap[id]
  if not cap and rows[1] then data().cap[id] = { v = rows[1][1], t = C.Now() } end
  if C.Shop.Draw then C.Shop.Draw() end
end
local function commodity(_, id)
  local A = AH()
  if not (id and A and A.GetNumCommoditySearchResults) then return end
  local rows = {}
  for i = 1, A.GetNumCommoditySearchResults(id) or 0 do
    local x = A.GetCommoditySearchResultInfo(id, i)
    local q = x and (x.quantity or 0) - (x.numOwnerItems or 0) or 0
    if q > 0 and (x.unitPrice or 0) > 0 then rows[#rows + 1] = { x.unitPrice, q } end
  end
  heard(id, rows)
end
C.On("COMMODITY_SEARCH_RESULTS_UPDATED", commodity)
C.On("ITEM_SEARCH_RESULTS_UPDATED", function(_, key)
  local id = type(key) == "table" and key.itemID
  local A = AH()
  if not (id and A and A.GetNumItemSearchResults) or (C.Shop.buy and C.Shop.buy.id == id and not C.Shop.buy.plan) then return end
  local rows = {}
  for i = 1, A.GetNumItemSearchResults(key) or 0 do
    local x = A.GetItemSearchResultInfo(key, i)
    if x and x.auctionID and (x.buyoutAmount or 0) > 0 and not x.containsOwnerItem then
      local q = math.max(1, x.quantity or 1)
      rows[#rows + 1] = { x.buyoutAmount / q, q, x.auctionID, x.buyoutAmount }
    end
  end
  heard(id, rows)
end)

function PL.Under(row)
  local L = live[row.id]
  if not L or clock() - L.at > STALE * 2 then return nil end
  local cap, n = PL.Cap(row), 0
  for _, r in ipairs(L.rows) do if cap and r[1] <= cap then n = n + r[2] end end
  return n, L.rows[1] and L.rows[1][1]
end


function PL.State(row)
  local b = C.Shop.buy
  if b and b.plan and b.id == row.id then return b.stage == "quoted" and "confirm" or "busy", b.qty end
  if row.net <= 0 then return "stocked" end
  if row.where == "vendor" then return "vendor" end
  if not C.ahOpen then return "closed" end
  local n = PL.Under(row)



  if not n then return "busy" end
  if n > 0 then return "buy", math.min(n, math.ceil(row.net)) end
  return asked and asked.id == row.id and "busy" or "refresh"
end


function PL.TooDear(b) return b.plan and (b.total or 0) > (b.expect or (b.cap or 0) * (b.qty or 1)) end
function PL.Buy(row)
  local S = C.Shop
  local id, st, n = row.id, PL.State(row)
  if st == "vendor" then return PL.AtVendor(row) end
  if st == "confirm" then return S.Buy(id) end
  if st == "look" or st == "refresh" then PL.Look(id); S.Draw(); return end
  if st ~= "buy" then return end
  local b = S.buy
  if b and b.stage == "buying" and clock() - b.at < 6 then return end
  if b then S.ClearBuy(true) end
  local A, cap = AH(), PL.Cap(row)
  if S.IsCommodity(id) then
    local sum, k = 0, n
    for _, r in ipairs(live[id].rows) do local q = math.min(k, r[2]); sum = sum + q * r[1]; k = k - q; if k <= 0 then break end end
    S.buy = { id = id, qty = n, stage = "asking", at = clock(), commodity = true, plan = true, cap = cap, expect = sum }
    if not (A.StartCommoditiesPurchase and pcall(A.StartCommoditiesPurchase, id, n)) then S.buy = nil; C.Print("shopping list: the auction house didn't answer. Try again in a moment.") end
  else
    local pick
    for _, r in ipairs(live[id].rows) do if r[1] <= cap and (not pick or pick[2] > row.net) and r[2] <= math.max(row.net, r[2]) then pick = r; if r[2] <= row.net then break end end end
    if not pick then return end
    S.buy = { id = id, qty = pick[2], stage = "quoted", at = clock(), commodity = false, plan = true, cap = cap, auctionID = pick[3], buyout = pick[4], unit = math.floor(pick[1] + 0.5), total = pick[4] }
  end
  S.Draw()
end

function PL.Spent(id) live[id] = nil end



local tick, acc = CreateFrame("Frame"), 0
C.GuardScript(tick, "OnUpdate", "To craft prices", function(_, dt)
  acc = acc + dt
  if acc < 1.2 then return end
  acc = 0
  local S = C.Shop
  local f = S and S.Frame()
  if not (C.ahOpen and f and f:IsShown() and PL.Count() > 0 and PL.Open()) then return end
  local ph = C.scan and C.scan.phase
  if S.buy or ph == "request" or ph == "read" or ph == "names" or ph == "items" then return end
  if asked then if clock() - asked.at < 8 then return end; asked = nil end
  local A = AH()
  if A and A.IsThrottledMessageSystemReady and not A.IsThrottledMessageSystemReady() then return end
  local pick, old
  for _, row in ipairs(PL.Solve().buy) do
    if row.net > 0 and row.where ~= "vendor" then
      local L = live[row.id]
      local age = L and clock() - L.at or math.huge
      local n = L and PL.Under(row) or 0
      if age > ((n or 0) > 0 and STALE or AGAIN) and (not old or age > old) then pick, old = row.id, age end
    end
  end
  if pick then PL.Look(pick) end
end)
C.On("AUCTION_HOUSE_CLOSED", function() asked = nil; wipe(live) end)



function PL.AtVendor(row)
  local M = C_MerchantFrame
  if MerchantFrame and MerchantFrame:IsShown() and M and M.GetItemInfo and BuyMerchantItem then
    for i = 1, GetMerchantNumItems() or 0 do
      if C.ItemIDFromLink(GetMerchantItemLink(i)) == row.id then
        local info = M.GetItemInfo(i) or {}
        if (info.numAvailable or -1) >= 0 then C.Print("shopping list: this vendor only has a few. Kina leaves those to you."); return end
        local pack = math.max(1, info.stackCount or 1)
        local left = math.ceil(row.net / pack) * pack
        local most = math.max(pack, GetMerchantItemMaxStack and GetMerchantItemMaxStack(i) or pack)
        most = math.floor(most / pack) * pack
        local cost = (info.price or 0) * left / pack
        if cost > (GetMoney and GetMoney() or 0) then C.Print("shopping list: that's " .. C.Money(cost) .. ", more than you're carrying."); return end
        C.Print(string.format("shopping list: buying %d %s for %s.", left, C.Shop.NameOf(row.id), C.Money(cost)))
        while left > 0 do local n = math.min(most, left); BuyMerchantItem(i, n); left = left - n end
        return
      end
    end
  end
  C.WaypointToVendor(row.id)
end
function PL.AtMerchant(id)
  if not (MerchantFrame and MerchantFrame:IsShown() and GetMerchantNumItems) then return false end
  for i = 1, GetMerchantNumItems() or 0 do if C.ItemIDFromLink(GetMerchantItemLink(i)) == id then return true end end
  return false
end

function PL.CanMake(row)
  if row.net <= 0 or not row.r then return 0 end
  local n = C.CraftTimer and C.CraftTimer.CanMake and C.CraftTimer.CanMake(row.r) or 0
  return math.min(n or 0, row.crafts or 0)
end


local function window(r)
  local T = C_TradeSkillUI
  if not (T and T.GetBaseProfessionInfo and T.IsTradeSkillReady and T.IsTradeSkillReady()) then return false end
  local p = T.GetBaseProfessionInfo()
  if not p then return false end
  local ids = T.GetAllRecipeIDs and T.GetAllRecipeIDs()
  if type(ids) == "table" and #ids > 0 then
    if PL.idsFor ~= ids[1] or PL.idsN ~= #ids or PL.idsProf ~= p.professionName then
      PL.idsFor, PL.idsN, PL.idsProf, PL.ids = ids[1], #ids, p.professionName, {}
      for _, id in ipairs(ids) do PL.ids[id] = true end
    end
    return PL.ids[r.spell] == true and (r.prof == nil or p.professionName == nil or p.professionName == r.prof)
  end
  return p.professionName == r.prof
end

function PL.Missing(r)
  local T = C_TradeSkillUI
  if not (T and T.GetRecipeRequirements and r and window(r)) then return nil end
  local ok, l = pcall(T.GetRecipeRequirements, r.spell)
  if not ok or type(l) ~= "table" then return nil end
  local tool = Enum and Enum.RecipeRequirementType and Enum.RecipeRequirementType.Totem or 1
  for _, q in ipairs(l) do if type(q) == "table" and q.met == false and q.name then return { name = q.name, near = q.type ~= tool } end end
end
local function anA(s) return (s:find("^[AEIOUaeiou]") and "an " or "a ") .. s:lower() end
function PL.MissingWords(m) return m.near and ("Stand next to " .. anA(m.name) .. " to make this.") or ("You need " .. anA(m.name) .. " in your bags to make this.") end
PL.WindowOpen = window
local ui_
function PL.Make(row)
  local T, n = C_TradeSkillUI, PL.CanMake(row)
  if not (T and row.r) then return end
  if not window(row.r) then
    local ok, p = pcall(T.GetProfessionInfoByRecipeID, row.r.spell)
    local line = ok and type(p) == "table" and (p.parentProfessionID or p.professionID)
    if not (line and T.OpenTradeSkill and pcall(T.OpenTradeSkill, line)) then C.Print("open " .. tostring(row.r.prof or "that profession") .. " first.") end
    return
  end
  if not (n > 0 and T.CraftRecipe) then return end
  local miss = PL.Missing(row.r)
  if miss then C.Print(C.Shop.NameOf(row.id) .. ": " .. PL.MissingWords(miss)) end
  PL.asked = { at = GetTime and GetTime() or 0, id = row.id, r = row.r, miss = miss }
  T.CraftRecipe(row.r.spell, n)

  local mine = PL.asked
  C.After(1.5, function()
    if PL.asked ~= mine or mine.began or mine.miss or mine.said then return end
    C.Print("the game didn't start " .. C.Shop.NameOf(mine.id) .. ". Click it in the " .. tostring(mine.r.prof or "profession") .. " window once, then Craft All again.")
    if C.NoteText then C.NoteText("make didn't start", tostring(mine.r.spell) .. " " .. tostring(mine.r.name) .. " " .. tostring(mine.r.prof)) end
  end)
end
do
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED" }) do if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, e, "player") end end
  pcall(ev.RegisterEvent, ev, "UI_ERROR_MESSAGE")
  ev:SetScript("OnEvent", function(_, e)
    local a = PL.asked
    if not a or (GetTime and GetTime() or 0) - a.at > 1.6 then return end
    if e == "UI_ERROR_MESSAGE" then a.said = true else a.began = true end
  end)
end

function PL.NeedSig()
  local s = ""
  if not (ui_ and ui_()) then return s end
  for _, r in ipairs(ui_().step) do
    if r:IsShown() and r.row and r.row.net > 0 and r.row.r then local m = PL.Missing(r.row.r); s = s .. (window(r.row.r) and "w" or "o") .. (m and m.name or "-") .. "," end
  end
  return s
end


do
  local soon
  local function look()
    if soon then return end
    soon = true
    C.After(0.05, function()
      soon = nil
      local f = C.Shop and C.Shop.Frame()
      if not (f and f:IsShown()) then return end
      local g = PL.NeedSig()
      if g ~= PL.sigSeen then PL.sigSeen = g; C.Shop.Draw() end
    end)
  end
  for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_CLOSE" }) do C.On(e, look) end
  PL.LookSoon = look
end


local ROW = 20
local MAX_CRAFT, MAX_BUY, MAX_STEP = 5, 10, 8
local ui
ui_ = function() return ui end
function PL.Open() return not (C.settings and C.settings.craftListRolled) end
local function short(n) return n >= 10000 and string.format("%dk", math.floor(n / 1000)) or tostring(math.floor(n + 0.5)) end
local function build(f)
  if ui then return ui end
  local U = C.Shop.UI
  local W = f:GetWidth()
  ui = { craft = {}, buy = {}, step = {} }
  local h = CreateFrame("Button", nil, f); h:SetSize(W - 28, 22); ui.head = h
  h.mark = h:CreateTexture(nil, "ARTWORK"); h.mark:SetSize(13, 13); h.mark:SetPoint("LEFT", 2, 0)
  h.t = U.text(h, "GameFontNormal"); h.t:SetPoint("LEFT", 20, 0)
  if C.Cos and C.Cos.Font then C.Cos.Font(h.t, 14, "") end
  h.t:SetText("To craft"); h.t:SetTextColor(1, 0.78, 0.34)
  h.beta = U.text(h); h.beta:SetPoint("LEFT", h.t, "RIGHT", 8, 0); h.beta:SetText("|cffff9f1a(BETA)|r")
  h.line = h:CreateTexture(nil, "ARTWORK"); h.line:SetPoint("TOPLEFT", 0, 5); h.line:SetPoint("TOPRIGHT", 0, 5); h.line:SetHeight(1); h.line:SetColorTexture(0.86, 0.6, 0.2, 0.35)
  h.r = U.text(h); h.r:SetPoint("RIGHT", -2, 0)
  h:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
  h:SetScript("OnClick", function() C.settings.craftListRolled = PL.Open() or nil; C.Shop.Draw() end)
  h:SetScript("OnEnter", function(self) U.tip(self, { "To craft", "What you want to make, worked back to what you have to buy. A part is made when that's cheaper than buying it. What you already have counts." }) end)
  h:SetScript("OnLeave", U.hideTip)
  local function heading(words)
    local t = {}
    for _, c in ipairs(words) do
      local s = U.text(f, c[4] and "GameFontNormal" or "GameFontDisableSmall"); s:SetText(c[1]); s.x, s.right = c[2], c[3]; t[#t + 1] = s
      if c[4] and C.Shrink then s:SetJustifyH("LEFT"); C.Shrink(s, 124) end
    end
    return t
  end
  ui.buyHead = heading({ { "Buy these", 18, nil, true }, { "Have / need", 242, true }, { "Pay up to", 316, true }, { "Buy", 394, true } })
  ui.stepHead = heading({ { "Then make", 18, nil, true }, { "Have / need", 242, true }, { "Profit", 394, true } })
  local function base(i)
    local r = CreateFrame("Button", nil, f)
    r:SetSize(W - 28, ROW)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 2, 0)
    r.name = U.text(r); r.name:SetPoint("LEFT", 25, 0); r.name:SetWidth(134); r.name:SetJustifyH("LEFT")
    r.have = U.text(r); r.have:SetPoint("RIGHT", r, "LEFT", 228, 0); r.have:SetJustifyH("RIGHT")
    r.num = U.text(r); r.num:SetPoint("RIGHT", r, "LEFT", 380, 0); r.num:SetJustifyH("RIGHT")
    r.act = U.btn(r, "Buy", 56, 18); r.act:SetPoint("LEFT", 385, 0)
    r:SetScript("OnLeave", U.hideTip)
    r:SetScript("OnEnter", function(self)
      if not (self.row and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.row.id)
      for _, l in ipairs(PL.About(self.row)) do GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
      GameTooltip:Show()
    end)
    return r
  end
  for i = 1, MAX_CRAFT do
    local r = base(i)
    r.want = U.edit(r, 60); r.want:SetPoint("LEFT", 240, 0)
    r.want:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    r.want:SetScript("OnEditFocusLost", function(self) if r.row then PL.SetWant(r.row.e.spell, self:GetText()) end end)
    r.act:Hide()
    r.del = CreateFrame("Button", nil, r); r.del:SetSize(18, 18); r.del:SetPoint("LEFT", 442, 0)
    r.del.t = U.text(r.del, "GameFontNormal"); r.del.t:SetPoint("CENTER"); r.del.t:SetText("|cffc0503ax|r")
    r.del:SetScript("OnClick", function() if r.row then PL.Remove(r.row.e.spell) end end)
    r.del:SetScript("OnEnter", function(self) U.tip(self, { "Take it off the list" }) end); r.del:SetScript("OnLeave", U.hideTip)
    ui.craft[i] = r
  end
  local function flip(r)
    r.flip = CreateFrame("Button", nil, r); r.flip:SetSize(16, 16); r.flip:SetPoint("LEFT", 444, 0)
    local t = r.flip:CreateTexture(nil, "ARTWORK"); t:SetAllPoints(); t:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    r.flip:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    r.flip:SetScript("OnClick", function() if r.row then PL.Flip(r.row.id) end end)
    r.flip:SetScript("OnEnter", function(self)
      local x = r.row
      if x then U.tip(self, { x.way == "craft" and "Buy it instead" or "Make it instead",
        "Making one costs " .. (x.make and C.Money(math.floor(x.make + 0.5)) or "?") .. ", buying one " .. (x.buy and C.Money(math.floor(x.buy + 0.5)) or "?") .. ".",
        data().way[x.id] and "This is your pick. Click to go back to the cheaper way." or "Kina picked the cheaper way." }) end
    end)
    r.flip:SetScript("OnLeave", U.hideTip)
  end
  for i = 1, MAX_BUY do
    local r = base(i)
    r.cap = U.edit(r, 62); r.cap:SetPoint("LEFT", 240, 0)
    if r.cap.SetNumeric then r.cap:SetNumeric(false) end
    if r.cap.SetMaxLetters then r.cap:SetMaxLetters(12) end
    r.cap:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    r.cap:SetScript("OnEditFocusLost", function(self)
      if not r.row then return end
      local typed = self:GetText() or ""
      if typed == "" then PL.SetCap(r.row.id, nil)
      elseif typed ~= r.capText then PL.SetCap(r.row.id, PL.Coins(typed)) end
      r.capText = nil
    end)
    r.capMore = U.btn(r, "v", 16, 18); r.capMore:SetPoint("LEFT", r.cap, "RIGHT", 2, 0)
    r.capMore:SetScript("OnClick", function(self) if r.row then PL.CapMenu(r, self) end end)
    U.hook(r.capMore, "OnEnter", function(self) U.tip(self, { "Pick a limit", "Kina's own number, or the limit that keeps 100%, 75%, 50% or 25% of today's profit." }) end)
    U.hook(r.capMore, "OnLeave", U.hideTip)
    r.cap:SetScript("OnEnter", function(self)
      local v, own = r.row and PL.Cap(r.row)
      U.tip(self, { "The most to pay for one", own and "Your limit. Pick Kina's default from the arrow (or empty the box) to let Kina fill it in again."
        or "Kina's: even if every material cost its limit, you'd keep 90% of today's profit. Type your own, like 1s 92c.", "Kina never buys one that costs more." })
    end)
    r.cap:SetScript("OnLeave", U.hideTip)
    r.act:SetScript("OnClick", function() if r.row then PL.Buy(r.row) end end)
    U.hook(r.act, "OnEnter", function(self) if r.row then U.tip(self, PL.ButtonTip(r.row)) end end)
    U.hook(r.act, "OnLeave", U.hideTip)
    flip(r)
    ui.buy[i] = r
  end
  for i = 1, MAX_STEP do
    local r = base(i)
    r.act:SetSize(60, 18); r.act:ClearAllPoints(); r.act:SetPoint("LEFT", 382, 0); r.num:SetPoint("RIGHT", r, "LEFT", 377, 0)
    r.act:SetScript("OnClick", function() if r.row then PL.Make(r.row) end end)
    U.hook(r.act, "OnEnter", function(self)
      local x = r.row
      if not x then return end
      if x.net <= 0 then U.tip(self, { "Done" })
      elseif not window(x.r) then U.tip(self, { "Open " .. tostring(x.r.prof or "the profession"), "Then Craft All makes what your bags have materials for." })
      elseif PL.CanMake(x) > 0 and PL.Missing(x.r) then U.tip(self, { "Craft All: " .. PL.CanMake(x) .. " now", PL.MissingWords(PL.Missing(x.r)) })
      else U.tip(self, { "Craft All: " .. PL.CanMake(x) .. " now", PL.CanMake(x) > 0 and "Crafts as many as your bags have materials for, up to what's needed." or "The materials aren't in your bags yet." }) end
    end)
    U.hook(r.act, "OnLeave", U.hideTip)
    flip(r)
    ui.step[i] = r
  end

  ui.auto = U.btn(f, "Auto", 56, 18); ui.auto:Hide()
  ui.auto:SetScript("OnClick", function() PL.Auto.Press(true) end)
  U.hook(ui.auto, "OnEnter", function(self) U.tip(self, PL.Auto.Tip()) end)
  U.hook(ui.auto, "OnLeave", U.hideTip)
  ui.sum = U.text(f); ui.sumR = U.text(f); ui.warn = U.text(f)
  ui.warn:SetWidth(W - 34); ui.warn:SetJustifyH("LEFT"); if ui.warn.SetWordWrap then ui.warn:SetWordWrap(true) end
  PL.ui = ui
  return ui
end
function PL.SayShort(row, st, n)
  PL.said = PL.said or {}
  local k = tostring(row.id) .. st
  if clock() - (PL.said[k] or -999) < 300 then return end
  PL.said[k] = clock()
  local cap, _, low = PL.Cap(row), PL.Under(row)
  local name, lim = C.Shop.NameOf(row.id), cap and C.Money(cap) or "your limit"
  if st == "refresh" then
    C.Print("shopping list: not buying " .. name .. ": the cheapest is " .. C.Money(math.floor((low or 0) + 0.5)) .. " each, over your limit of " .. lim .. ". Raise Pay up to, or wait: Kina looks again by itself.")
  else
    C.Print("shopping list: only " .. n .. " of the " .. math.ceil(row.net) .. " " .. name .. " you need are at " .. lim .. " or less. The rest cost more than your limit, so Kina won't buy them.")
  end
end
function PL.ButtonTip(row)
  local st, n = PL.State(row)
  local cap = PL.Cap(row)
  local _, low = PL.Under(row)
  local up = cap and C.Money(cap) or "your limit"
  if st == "stocked" then return { "Stocked", "You have enough for this list." } end
  if st == "vendor" then return PL.AtMerchant(row.id) and { "Buy from this vendor", string.format("%d for %s.", math.ceil(row.net), C.Money(math.floor((row.each or 0) * math.ceil(row.net)))) }
    or { "A vendor sells this", "He never runs out, and he's cheaper than the auction house. Click for the way to the nearest one you've met." } end
  if st == "closed" then return { "Buy", "Open the auction house to buy." } end
  if st == "confirm" then local b = C.Shop.buy; return { "Confirm", string.format("Buy %d for %s (%s each).", b.qty or 0, C.Money(b.total or 0), C.Money(b.unit or 0)) } end
  if st == "busy" then return { "Waiting for the auction house", "The auction house takes a few seconds to answer, for a price and again to hand the goods over. Kina goes on the moment it does." } end
  if st == "look" then return { "Look it up", "Asks the auction house what's listed at " .. up .. " or less." } end
  if st == "refresh" then return { "Refresh", (low and ("The cheapest is " .. C.Money(math.floor(low + 0.5)) .. " now, over your limit of " .. up .. ".") or "None are listed right now."),
    "Kina looks again about every 30 seconds while the auction house is open. Buy comes back when some are listed at your limit or less." } end
  return { "Buy " .. n, n < math.ceil(row.net) and (n .. " are listed at " .. up .. " or less. You need " .. math.ceil(row.net) .. ".") or ("Enough are listed at " .. up .. " or less."),
    "The next click shows the exact price. Nothing over your limit is bought." }
end
function PL.About(row)
  local l = {}
  local function amount(v) return (v < 0 and "-" or "+") .. C.Money(math.floor(math.abs(v) + 0.5)) end
  if row.final then
    if row.each then l[#l + 1] = "Each one makes " .. amount(row.each) .. ", its parts' profit included." end
    if (row.e.made or 0) > 0 then l[#l + 1] = row.e.made .. " made in this batch: " .. amount(row.got or 0) .. ". " .. ((GetItemCount and GetItemCount(row.e.id)) or 0) .. " in your bags." end
    return l
  end
  if row.way == "craft" then
    if (row.each2 or 0) >= 1 then l[#l + 1] = "Each one you make adds " .. amount(row.each2) .. ": what it costs to buy, less what goes into it."
    elseif row.each2 then l[#l + 1] = "Making this one adds nothing on its own: its profit counts when the end product is made." end
    if (row.madeN or 0) > 0 then l[#l + 1] = row.madeN .. " made: " .. amount(row.got or 0) .. "." end
  end
  if row.way == "buy" and row.each and row.net > 0 then l[#l + 1] = string.format("%d at about %s each: %s", math.ceil(row.net), C.Money(math.floor(row.each + 0.5)), C.Money(math.floor(row.each * row.net + 0.5))) end
  if row.way == "buy" and not row.each then l[#l + 1] = "Kina hasn't seen a price for this yet." end
  if row.both then l[#l + 1] = row.way == "craft" and "Make " .. math.ceil(row.net) .. " and buy the rest: past that, the materials get dearer than buying one." or "Buy " .. math.ceil(row.net) .. " and make the rest: the cheap materials don't stretch further." end
  if row.where == "old" then l[#l + 1] = "None listed in the last scan: that's the last price seen." end
  if row.make and row.buy then l[#l + 1] = string.format("Making one costs %s, buying one %s.", C.Money(math.floor(row.make + 0.5)), C.Money(math.floor(row.buy + 0.5))) end
  return l
end


function PL.Draw(f, y)
  if PL.Count() == 0 then
    if ui then
      ui.head:Hide(); ui.sum:Hide(); ui.sumR:Hide(); ui.warn:Hide()
      for _, k in ipairs({ "craft", "buy", "step" }) do for _, r in ipairs(ui[k]) do r.row = nil; r:Hide() end end
      for _, k in ipairs({ "buyHead", "stepHead" }) do for _, s in ipairs(ui[k]) do s:Hide() end end
    end
    return y
  end
  build(f)
  local U, S, p, open = C.Shop.UI, C.Shop, PL.Solve(), PL.Open()
  y = y - 12
  ui.head:ClearAllPoints(); ui.head:SetPoint("TOPLEFT", 14, y); ui.head:Show(); y = y - 26
  ui.head.mark:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
  ui.head.r:SetText(open and "" or (GREY .. #p.crafts .. (#p.crafts == 1 and " craft" or " crafts") .. (PL.ToBuy() > 0 and (", " .. PL.ToBuy() .. " to buy") or ", nothing to buy") .. "|r"))
  local function put(r) r:ClearAllPoints(); r:SetPoint("TOPLEFT", 14, y); r:Show(); y = y - ROW end
  local function head(t, on) for _, s in ipairs(t) do s:ClearAllPoints(); if on then if s.right then s:SetPoint("TOPRIGHT", f, "TOPLEFT", s.x + 14 - 14, y - 7) else s:SetPoint("TOPLEFT", s.x, y - 5) end; s:Show() else s:Hide() end end; if on then y = y - 22 end end
  local function common(r, x) r.row = x; r.icon:SetTexture(S.IconOf(x.id)); r.name:SetText(S.NameOf(x.id)) end
  local top = math.max(0, math.min(PL.craftOff or 0, #p.crafts - MAX_CRAFT)); PL.craftOff = top
  for i = 1, MAX_CRAFT do
    local r, x = ui.craft[i], open and p.crafts[i + top] or nil
    if x then
      common(r, x); put(r)
      local over = x.day and x.measured and x.left > x.day
      r.have:SetText((x.e.made or 0) > 0 and (GREEN .. "made " .. short(x.e.made) .. "|r") or "")
      if not (r.want.HasFocus and r.want:HasFocus()) then r.want:SetText(tostring(x.e.want)) end
      r.num:SetText(not x.r and (RED .. "blueprint?|r") or x.left == 0 and (GREEN .. "done|r") or "")
      local d = x.day and math.floor(x.day + 0.5)
      if x.r and x.left > 0 and d then r.num:SetText((over and AMBER or GREY) .. (x.measured and "" or "~") .. short(d) .. " a day|r") end
    else r.row = nil; r:Hide() end
  end
  local rows = open and p.buy or {}
  local off = math.max(0, math.min(PL.offset or 0, #rows - MAX_BUY)); PL.offset = off
  head(ui.buyHead, #rows > 0)
  for i = 1, MAX_BUY do
    local r, x = ui.buy[i], rows[i + off]
    if x then
      common(r, x); put(r)
      local st, n = PL.State(x)
      r.have:SetText((x.net <= 0 and GREEN or WHITE) .. short(math.min(x.have, x.need)) .. "|r" .. GREY .. " / " .. short(math.ceil(x.need)) .. "|r")
      local cap, own = PL.Cap(x)

      local ah = x.where ~= "vendor"
      r.cap:SetShown(ah); r.capMore:SetShown(ah)
      if ah and not (r.cap.HasFocus and r.cap:HasFocus()) then
        r.capText = cap and PL.Words(cap) or ""
        r.cap:SetText(r.capText)
        if r.cap.SetTextColor then if own then r.cap:SetTextColor(1, 0.82, 0.35) else r.cap:SetTextColor(0.75, 0.75, 0.75) end end
      end
      local b = S.buy
      if st == "confirm" then r.cap:Hide(); r.capMore:Hide() end
      if st == "confirm" then r.num:SetText(AMBER .. C.Money(b.total or 0) .. "|r")
      elseif x.net <= 0 then r.num:SetText("")
      elseif st == "buy" and n < math.ceil(x.net) then r.num:SetText(AMBER .. short(n) .. "|r" .. GREY .. " of " .. short(math.ceil(x.net)) .. "|r")
      elseif st == "refresh" then r.num:SetText(RED .. "over|r")
      elseif st == "vendor" then r.num:SetText(AMBER .. short(math.ceil(x.net)) .. "|r")
      else r.num:SetText(AMBER .. short(math.ceil(x.net)) .. "|r") end


      if (st == "refresh" and select(2, PL.Under(x))) or (st == "buy" and n and n < math.ceil(x.net)) then PL.SayShort(x, st, n) end
      local words = { stocked = "Stocked", vendor = PL.AtMerchant(x.id) and "Buy" or "Vendor", closed = "Buy", busy = (b and b.plan and b.id == x.id and b.stage == "buying") and "Buying" or "Asking", confirm = "Confirm", look = "Look", buy = "Buy", refresh = "Refresh" }
      r.act:SetText(words[st]); U.stockedLook(r.act, st == "stocked")
      if st == "closed" or st == "busy" then r.act:Disable() else r.act:Enable() end
      r.act.state = st
      r.flip:SetShown(x.make ~= nil and x.buy ~= nil)
    else r.row = nil; r:Hide() end
  end
  local steps = open and p.steps or {}
  local first = 0
  if #steps > MAX_STEP then
    for i = 1, #steps do if steps[i].net > 0 then first = i - 1; break end end
    PL.stepOff = math.max(-first, math.min(PL.stepOff or 0, #steps - MAX_STEP - first))
  else PL.stepOff = 0 end
  local from = math.max(0, math.min(first + PL.stepOff, #steps - MAX_STEP))
  local hy = y
  head(ui.stepHead, #steps > 0)
  PL.Auto.Button(ui.auto, f, hy, steps)
  for i = 1, MAX_STEP do
    local r, x = ui.step[i], steps[i + from]
    if x then
      common(r, x); put(r)
      if x.r and x.r.prof == "Mining" then r.name:SetText("Smelt " .. S.NameOf(x.id)) end
      r.have:SetText((x.net <= 0 and GREEN or WHITE) .. short(math.min(x.have, x.need)) .. "|r" .. GREY .. " / " .. short(math.ceil(x.need)) .. "|r")
      if x.both then r.have:SetText(WHITE .. "make " .. short(x.net) .. "|r") end

      local each, got, some = x.final and x.each or x.each2 or 0, x.got or 0, x.final and (x.e.made or 0) > 0 or (x.madeN or 0) > 0
      local v = some and math.abs(got) >= 1 and got or each
      local words = math.abs(v) >= 1 and ((v < 0 and "-" or "+") .. C.Money(math.floor(math.abs(v) + 0.5))) or ""
      r.num:SetText(words == "" and "" or v == got and some and ((v < 0 and RED or GREEN) .. words .. "|r") or (GREY .. words .. " each|r"))
      local done = x.net <= 0
      local miss = not done and x.r and PL.CanMake(x) > 0 and PL.Missing(x.r) or nil

      r.act:SetText(done and "Done" or (x.r and not window(x.r)) and "Open" or miss and (AMBER .. (#miss.name <= 7 and miss.name or miss.near and "Not here" or "No tool") .. "|r") or "Craft All")
      if done or (x.r and window(x.r) and PL.CanMake(x) == 0) then r.act:Disable() else r.act:Enable() end
      r.flip:SetShown(not x.final and x.buy ~= nil and x.make ~= nil)
    else r.row = nil; r:Hide() end
  end
  if open then
    y = y - 3
    ui.sum:ClearAllPoints(); ui.sum:SetPoint("TOPLEFT", 16, y); ui.sum:Show()
    ui.sum:SetText(GREY .. (p.cost > 0 and ("Buy for about " .. C.Money(math.floor(p.cost + 0.5)) .. (p.unknown > 0 and "+" or "") .. "|r" .. GREY) or "nothing to buy")
      .. (p.secs > 0 and ("  ·  " .. CP().Secs(p.secs) .. " of crafting") or "") .. "|r")
    local st = PL.Auto.Status()
    if st then ui.sum:SetText(st)
    elseif #p.crafts == 1 and p.cost <= 0 and (p.crafts[1].e.made or 0) > 0 then

      local e1 = p.crafts[1].e
      ui.sum:SetText(WHITE .. ((GetItemCount and GetItemCount(e1.id)) or 0) .. "|r" .. GREY .. " in bags, |r" .. GREEN .. e1.made .. "|r" .. GREY .. " from this batch|r")
    end
    ui.sumR:ClearAllPoints(); ui.sumR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, y); ui.sumR:Show()

    local function amount(v) return (v < 0 and "-" or "+") .. C.Money(math.floor(math.abs(v) + 0.5)) end
    local made, whole = p.made or 0, p.whole
    ui.sumR:SetText(math.abs(made) >= 1 and ((made < 0 and RED or GREEN) .. amount(made) .. "|r" .. GREY .. (whole and math.abs(whole) >= 1 and (" of " .. amount(whole)) or "") .. " profit|r")
      or whole and math.abs(whole) >= 1 and ((whole < 0 and RED or GREEN) .. amount(whole) .. "|r" .. GREY .. " profit when it's all made|r") or "")

    if (ui.sum:GetStringWidth() or 0) + (ui.sumR:GetStringWidth() or 0) + 12 > f:GetWidth() - 32 then
      y = y - 15; ui.sumR:ClearAllPoints(); ui.sumR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, y)
    end
    y = y - 16
    local w = {}
    if #p.crafts > MAX_CRAFT then w[#w + 1] = GREY .. "Scroll over the crafts for " .. (#p.crafts - MAX_CRAFT) .. " more. All of them are counted.|r" end
    if #rows > MAX_BUY then w[#w + 1] = GREY .. "Scroll over the materials for " .. (#rows - MAX_BUY) .. " more to buy.|r" end
    for _, x in ipairs(p.crafts) do
      if x.r and x.day and x.measured and x.left > x.day then w[#w + 1] = AMBER .. S.NameOf(x.id) .. ": about " .. short(math.max(1, math.floor(x.day + 0.5))) .. " a day sell. " .. x.left .. " would take " .. short(math.ceil(x.left / math.max(0.1, x.day))) .. " days or push the price down.|r" end
    end
    if #steps > MAX_STEP then w[#w + 1] = GREY .. "Scroll over the steps to see all " .. #steps .. ".|r" end
    if p.profit and p.profit < 0 and p.income > 0 then w[#w + 1] = RED .. "At today's prices the materials are worth more than what you'd make.|r" end
    if #w > 0 then
      ui.warn:SetText(table.concat(w, "\n")); ui.warn:ClearAllPoints(); ui.warn:SetPoint("TOPLEFT", 16, y); ui.warn:Show()
      y = y - math.max(12, ui.warn:GetStringHeight() or 12) - 3
    else ui.warn:Hide() end
  else ui.sum:Hide(); ui.sumR:Hide(); ui.warn:Hide() end
  return y
end

function PL.Wheel(d)
  if not (ui and PL.Count() > 0 and PL.Open()) then return false end
  for key, rows in pairs({ craftOff = ui.craft, offset = ui.buy, stepOff = ui.step }) do
    for _, r in ipairs(rows) do
      if r:IsShown() and r.IsMouseOver and r:IsMouseOver() then PL[key] = (PL[key] or 0) - d; C.Shop.Draw(); return true end
    end
  end
  return false
end



local function boxNumber()
  local ok, n = pcall(function()
    local p = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local e = p and p.CreateMultipleInputBox
    return e and (e.GetValue and e:GetValue() or tonumber(e:GetText()))
  end)
  return ok and tonumber(n) or 1
end
function PL.AddRecipe(r, n)
  if not PL.Add(r, n or boxNumber()) then return false end
  if C.settings then C.settings.craftListRolled = nil end
  C.Shop.Open()
  for _, x in ipairs(ui and ui.craft or {}) do
    if x.row and x.row.e.spell == r.spell and x:IsShown() then x.want:SetFocus(); if x.want.HighlightText then x.want:HighlightText() end end
  end
  return true
end
function PL.CanAdd(id) return CP() and CP().Makers and makersOf(id)[1] or nil end


function PL.CapMenu(r, anchor)
  local U = C.Shop.UI
  local host = C.Shop.Frame()
  local m = PL.capMenu
  if m and m:IsShown() and m.forRow == r then m:Hide(); return end
  if not m then
    m = CreateFrame("Frame", nil, host, BackdropTemplateMixin and "BackdropTemplate" or nil)
    m:SetSize(200, 8 + 5 * 20); m:EnableMouse(true)
    if m.SetBackdrop then
      m:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
      m:SetBackdropColor(0.07, 0.05, 0.035, 0.98); m:SetBackdropBorderColor(0.6, 0.45, 0.18, 1)
    end
    m.rows = {}
    for i = 1, 5 do
      local b = CreateFrame("Button", nil, m); b:SetSize(192, 20); b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.8, 0.4, 0.12)
      b.l = U.text(b); b.l:SetPoint("LEFT", 6, 0); b.v = U.text(b); b.v:SetPoint("RIGHT", -6, 0)
      b:SetScript("OnClick", function(self)
        local row = m.forRow and m.forRow.row
        if row then PL.SetCap(row.id, self.keep and PL.CapFor(row, self.keep) or nil) end
        m:Hide()
        if m.forRow and m.forRow.cap.ClearFocus then m.forRow.cap:ClearFocus() end
        if C.Shop.Draw then C.Shop.Draw() end
      end)
      m.rows[i] = b
    end
    host:HookScript("OnHide", function() m:Hide() end)
    PL.capMenu = m
  end
  m.forRow = r
  m:SetFrameLevel((host:GetFrameLevel() or 1) + 30)
  m:ClearAllPoints(); m:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
  local row = r.row
  local d = data()
  local was = d.cap[row.id]; d.cap[row.id] = nil
  local def = PL.Cap(row); d.cap[row.id] = was
  if was and not was.own and was.k == KEEP then def = was.v end
  m.rows[1].keep = nil; m.rows[1].l:SetText(GOLD .. "Kina's default|r"); m.rows[1].v:SetText(def and PL.Words(def) or "")
  for i, keep in ipairs(PL.KEEPS) do
    local b = m.rows[i + 1]
    b.keep = keep
    b.l:SetText("Keep " .. math.floor(keep * 100 + 0.5) .. "% of profit")
    local v = PL.CapFor(row, keep); b.v:SetText(v and PL.Words(v) or "")
  end
  m:Show()
end







do
  local A = { on = false }
  PL.Auto = A
  local T = function() return C_TradeSkillUI end
  local function t() return GetTime and GetTime() or 0 end
  local function nm(x) local n = C.Shop.NameOf(x.id); return x.r and x.r.prof == "Mining" and ("Smelt " .. n) or n end
  local function redraw()
    local f = C.Shop.Frame(); if f and f:IsShown() then C.Shop.Draw() end
    if C.AutoPanel then pcall(C.AutoPanel.Refresh) end
  end
  A.Name, A.AnA = nm, anA
  local function build() return tonumber((select(2, pcall(function() return (select(4, GetBuildInfo())) end)))) or 0 end

  function A.Free()
    local s = C.settings

    if not (s and s.autoCraft and s.autoCraftFor == build() and s.autoCraftV == 2) then return nil end
    return s.autoCraft == 1
  end
  local function setFree(ok) if C.settings then C.settings.autoCraft, C.settings.autoCraftFor, C.settings.autoCraftV = ok and 1 or 0, build(), 2 end end

  local function trace(what, extra)
    if not C.db then return end
    local l = C.db.autoTrace or {}; C.db.autoTrace = l
    l[#l + 1] = { t = time and time() or 0, w = what, s = A.cur and nm(A.cur) or nil, x = extra }
    while #l > 20 do table.remove(l, 1) end
  end
  A.Trace = trace
  function A.Stop(why)
    if not A.on then return end



    if A.batch and A.batch.began then
      local T = C_TradeSkillUI
      if T and T.StopRecipeRepeat then pcall(T.StopRecipeRepeat) end
      A.stoppedAt = t()
    end
    A.on, A.wait, A.batch, A.try, A.open, A.needOpen = false, nil, nil, nil, nil, nil
    trace("stop", why)
    if why then C.Print("Auto: " .. why) end
    redraw()
  end
  local function hold(kind, note)
    if A.wait == kind and A.note == note then return end
    A.wait, A.note, A.waitAt = kind, note, t()
    trace(kind, note)

    if kind == "press" then if C.PlayCue then C.PlayCue("press") elseif C.PlayClick then C.PlayClick() end end
    redraw()
  end





  function A.Pick(p)
    for _, x in ipairs(p.steps) do
      if x.net > 0 and x.r and PL.CanMake(x) > 0 then return x end
    end
  end

  local function stuck(p)
    local left
    for _, x in ipairs(p.steps) do if x.net > 0 then left = left or x end end
    if not left then return "everything on the list is made." end
    for _, x in ipairs(p.steps) do
      if x.net > 0 and x.r then
        for id, q in pairs(x.r.reagents) do
          local made; for _, y in ipairs(p.steps) do if y.id == id and y.net > 0 then made = true end end
          local bags = GetItemCount and GetItemCount(id) or 0
          if not made and bags < q then
            return (C.Shop.Have(id) >= q and (C.Shop.NameOf(id) .. " is in your bank.") or C.Shop.InMail(id) > 0 and (C.Shop.NameOf(id) .. " is in your mailbox.") or ("you're out of " .. C.Shop.NameOf(id) .. "."))
          end
        end
      end
    end
    return "the materials for " .. nm(left) .. " aren't in your bags."
  end
  local step
  local function start(x, hw)
    local n = PL.CanMake(x)
    A.cur = x
    if not hw and A.Free() == false then hold("press"); return end
    A.wait, A.note = nil, nil
    A.batch = { id = x.id, spell = x.r.spell, name = nm(x), n = n, done = 0, last = t() }
    A.try = { at = t(), hw = hw }
    trace(hw and "start" or "start alone", n)
    PL.asked = nil
    local ok = pcall(T().CraftRecipe, x.r.spell, n)
    if not ok then A.try.refused = true end
    redraw()
  end
  step = function(hw)
    if not A.on then return end
    local was, wasNote = A.wait, A.note
    A.batch, A.try, A.wait, A.note, A.needOpen = nil, nil, nil, nil, nil
    PL.Recap()
    local p = PL.Solve()
    local x = A.Pick(p)
    if not x then return A.Stop(stuck(p)) end
    A.cur = x
    if not window(x.r) then


      if not hw and A.openNo then A.needOpen = x.r.prof or "the profession"; return hold("press") end
      local ok, i = pcall(T().GetProfessionInfoByRecipeID, x.r.spell)
      local line = ok and type(i) == "table" and (i.parentProfessionID or i.professionID)
      if not line then return A.Stop("open " .. tostring(x.r.prof or "that profession") .. " first.") end
      A.open = { at = t(), hw = hw, prof = x.r.prof }
      pcall(T().OpenTradeSkill, line)
      redraw()
      return
    end
    local miss = PL.Missing(x.r)
    if miss and miss.near then return hold("place", miss.name) end
    if miss then

      if not (was == "tool" and wasNote == miss.name) then
        C.Print("Auto: you need " .. anA(miss.name) .. " in your bags to make " .. nm(x) .. ". Auto goes on as soon as you have one.")
      end
      return hold("tool", miss.name)
    end
    start(x, hw)
  end

  function A.Press(button)
    if not (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) then return end
    if not A.on then
      if InCombatLockdown and InCombatLockdown() then C.Print("Auto: not in combat."); return end
      if PL.Count() == 0 then C.Print("Auto: nothing to craft on your shopping list."); return end
      A.on = true; step(true); redraw()
      if C.CraftTimer and C.CraftTimer.Quiet then pcall(C.CraftTimer.Quiet) end
    elseif A.wait == "press" then step(true)
    elseif button then A.Stop("off.") end
  end
  local function casting() return UnitCastingInfo and UnitCastingInfo("player") and true or false end
  local function moving() return GetUnitSpeed and (GetUnitSpeed("player") or 0) > 0 or false end




  function A.Nope()
    A.nopeAt = t()
    if C.PlayCue then C.PlayCue("no") end
    trace("not yet", A.wait)
    if C.AutoPanel then pcall(C.AutoPanel.Refresh) end
  end
  function A.Box()
    if not A.on then return end
    if A.wait == "press" then return step(true) end
    if A.wait == "place" or A.wait == "tool" or A.wait == "still" then
      if A.cur and not PL.Missing(A.cur.r) and not moving() then return step(true) end
      return A.Nope()
    end
  end
  function A.Tick()
    if not A.on then return end
    local n = t()
    if A.open then
      local x = A.cur
      if x and window(x.r) then A.open = nil; return step(false) end
      if n - A.open.at > 2.5 then
        if not A.open.hw then A.openNo = true; A.needOpen = A.open.prof or "the profession"; A.open = nil; hold("press") else A.Stop("the game didn't open " .. tostring(A.open.prof) .. ".") end
      end
      return
    end
    if not A.wait and not A.batch then return step(false) end
    if A.wait == "place" then
      if not PL.Missing(A.cur.r) and not moving() then step(false) end
      return
    end
    if A.wait == "tool" then
      if not (A.cur and PL.Missing(A.cur.r)) then step(false) end
      return
    end
    if A.wait == "still" then
      if moving() then A.stillAt = n elseif n - (A.stillAt or n) > 0.6 then step(false) end
      return
    end
    local b = A.batch
    if not b then return end
    if casting() then b.last = n; b.began = true end
    if b.done >= b.n and not casting() then
      if n - b.last > 0.7 then step(false) end
      return
    end


    if b.cut and n - b.cut > 0.3 and not casting() then
      local moved = moving() or b.moved
      A.batch, A.try = nil, nil
      trace("cut", moved and "moved" or nil)
      if moved then A.stillAt = n; hold("still") elseif A.Free() == false then step(false) else A.Stop("off: the batch stopped.") end
      return
    end
    if A.try and not b.began and b.done == 0 then
      if A.try.refused or n - A.try.at > 1.6 then
        local hw, said, refused = A.try.hw, A.try.said, A.try.refused
        A.batch, A.try = nil, nil
        if said and not refused then return hold("press", said) end
        if hw then return A.Stop("the game didn't start " .. tostring(b.name) .. ". Click it in its window once, then Auto again.") end

        if refused then setFree(false) else A.suspect = b.spell end
        hold("press")
      end
      return
    end
    if n - b.last > 2.2 then
      A.batch, A.try = nil, nil
      if moving() or b.moved then A.stillAt = n; hold("still") else A.Stop("off: the batch stopped.") end
    end
    if moving() then b.moved = true end
  end
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED" }) do if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, e, "player") end end
  for _, e in ipairs({ "UI_ERROR_MESSAGE", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "PLAYER_REGEN_DISABLED", "TRADE_SKILL_CLOSE" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e, a, b, c)
    if not A.on then return end
    local w = A.batch
    if e == "UNIT_SPELLCAST_START" then
      if w and (c == nil or c == w.spell) then
        if A.try and not A.try.hw and not w.began then setFree(true); A.suspect = nil end
        if A.try and A.try.hw and not w.began and A.suspect == w.spell then setFree(false); A.suspect = nil end

        local CT = C.CraftTimer
        if CT and CT.Start and not w.began and A.cur and A.cur.r then


          pcall(CT.Start, A.cur.r, w.n, true)
          local cb = CT.Batch and CT.Batch(); if cb then cb.castAt = t() end
        end
        w.began, w.last, w.cut, w.castAt = true, t(), nil, t()
      end
    elseif e == "UNIT_SPELLCAST_INTERRUPTED" then
      if w and w.began and (c == nil or c == w.spell) then w.cut = t() end
    elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
      if w and c == w.spell then w.done, w.began, w.last = w.done + 1, true, t(); redraw() end
    elseif e == "UI_ERROR_MESSAGE" then
      if A.try and w and not w.began then A.try.said = type(b) == "string" and b or "the game said no"; trace("game said", A.try.said) end
    elseif e == "ADDON_ACTION_BLOCKED" or e == "ADDON_ACTION_FORBIDDEN" then
      if a == "Kina" and A.try and not A.try.hw and w and not w.began then A.try.refused = true
      elseif a == "Kina" and A.open and not A.open.hw then A.open.at = -10 end
    elseif e == "PLAYER_REGEN_DISABLED" then A.Stop("off: you're in combat.")
    elseif e == "TRADE_SKILL_CLOSE" then
      C.After(1, function() if A.on and not A.open and not (C.CraftPrices.Frame and C.CraftPrices.Frame()) then A.Stop("off: the profession window closed.") end end)
    end
  end)
  local acc = 0
  C.GuardScript(ev, "OnUpdate", "CraftPlan:auto", function(_, el)
    if not A.on then return end
    acc = acc + (el or 0)
    if acc < 0.2 then return end
    acc = 0; A.Tick()
  end)

  function A.Status()
    if not A.on then return nil end
    local x = A.cur
    if A.wait == "place" then return AMBER .. "Auto: stand next to " .. anA(A.note or "it") .. "|r" end
    if A.wait == "still" then return AMBER .. "Auto: goes on when you stand still|r" end
    if A.wait == "tool" then return RED .. "Auto: you need " .. anA(A.note or "a tool") .. " in your bags|r" end
    if A.wait == "press" and A.needOpen then return GOLD .. "Auto: press Open for " .. tostring(A.needOpen) .. "|r" end
    if A.wait == "press" then return GOLD .. "Auto: press Next for " .. (x and nm(x) or "the next one") .. "|r" .. (A.note and (GREY .. "  (" .. A.note .. ")|r") or "") end
    if A.open then return GREEN .. "Auto: opening " .. tostring(A.open.prof) .. "|r" end
    if A.batch then return GREEN .. "Auto: " .. A.batch.name .. ", " .. math.min(A.batch.done + 1, A.batch.n) .. " of " .. A.batch.n .. "|r" end
    return GREEN .. "Auto: on|r"
  end
  function A.Tip()
    if A.on and A.wait == "tool" then return { "Auto is waiting for a tool", "You need " .. anA(A.note or "a tool") .. " in your bags for " .. (A.cur and nm(A.cur) or "the next batch") .. ". Auto goes on as soon as you have one.", "Click to turn Auto off." } end
    if A.on and A.wait == "press" and A.needOpen then return { "Open", "Opens " .. tostring(A.needOpen) .. " for " .. (A.cur and nm(A.cur) or "the next batch") .. ". The game wants a press of yours for it.", "Then press Next to start the batch." } end
    if A.on and A.wait == "press" then return { "Next", "Starts " .. (A.cur and nm(A.cur) or "the next batch") .. ".", "It has a key too: Options > Key Bindings > Kina." } end
    if A.on then return { "Auto is on", "Click to turn it off." } end
    return { "Auto", "Makes everything on the list in order, from the first bar to the finished item. It opens the right profession for you and waits while you walk to a forge or an anvil.",
      A.Free() == false and "The game only starts a batch on a press of yours, so Auto can't run the whole chain from one click: this button says Next (or Open) when it needs you. It has a key too, in Options > Key Bindings > Kina." or nil }
  end

  local PERIOD = 2.4
  local function sparks(b)
    local o = CreateFrame("Frame", nil, b); o:SetPoint("TOPLEFT", -1, 1); o:SetPoint("BOTTOMRIGHT", 1, -1)
    o:SetFrameLevel((b:GetFrameLevel() or 1) + 4); o.s = {}
    for i = 1, 12 do
      local x = o:CreateTexture(nil, "OVERLAY"); x:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\fx_spark"); x:SetBlendMode("ADD")
      local tail = (i - 1) % 3
      x:SetSize(13 - tail * 3, 13 - tail * 3); x.at, x.tail = math.floor((i - 1) / 3) / 4 - tail * 0.022, tail; o.s[i] = x
    end
    C.GuardScript(o, "OnUpdate", "CraftPlan:autoSparks", function(self, el)
      self.t = (self.t or 0) + (el or 0)
      local w, h = b:GetWidth() + 2, b:GetHeight() + 2
      local round = 2 * (w + h)
      local wait = A.wait == "press"
      local beat = wait and (0.55 + 0.45 * math.sin(self.t * 5)) or 1
      for _, x in ipairs(self.s) do
        local d = ((self.t / PERIOD + x.at) % 1) * round
        local px, py
        if d < w then px, py = d, 0 elseif d < w + h then px, py = w, -(d - w) elseif d < 2 * w + h then px, py = w - (d - w - h), -h else px, py = 0, -(h - (d - 2 * w - h)) end
        x:ClearAllPoints(); x:SetPoint("CENTER", self, "TOPLEFT", px, py)
        x:SetVertexColor(1, wait and 0.72 or 0.93, wait and 0.2 or 0.55); x:SetAlpha((1 - x.tail * 0.3) * beat)
      end
    end)
    o:Hide()
    return o
  end
  function A.Button(b, f, y, steps)
    local left; for _, x in ipairs(steps) do if x.net > 0 then left = true end end
    if not (A.on or left) or #steps == 0 then if b.sparks then b.sparks:Hide() end; b:Hide(); return end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPLEFT", 355, y - 2); b:Show()
    b.sparks = b.sparks or sparks(b)
    b.sparks:SetShown(A.on)
    b:SetText(not A.on and "Auto" or A.wait == "press" and (GOLD .. (A.needOpen and "Open" or "Next") .. "|r") or A.wait == "tool" and (RED .. "Tool|r") or A.wait == "place" and (AMBER .. ((A.note and #A.note <= 7) and A.note or "Walk") .. "|r") or (GREEN .. "Auto|r"))
  end
end
