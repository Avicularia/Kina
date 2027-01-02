-- Kina














local _, C = ...
local GetItemInfo, GetItemCount = C.GetItemInfo, C.GetItemCount
local CP = {}
local GRAPH_TIP = "Click for its price graph"
C.CraftPrices = CP

local PURPLE, PINK, BLUE = "|cffb9a6ff", "|cffeaa8ff", "|cff8fd8ff"
local GREEN, RED, GREY, GOLD = "|cff7cfc00", "|cffff6a5a", "|cff9a8f78", "|cfff5c542"

local AMBER = "|cffffb030"
local function itemName(id)
  local r = C.Item and C.Item(id)
  if r and r.name then return r.name end
  if GetItemInfo then local n = GetItemInfo(id); return n end
end
CP.ItemName = itemName

function CP.On() return not (C.settings and C.settings.craftPrices == false) and not (C.HasPrices and not C.HasPrices()) end

local function T() return C.Transport end
local function homeTag()
  local t = T()
  local s = t and t.HomeShort and t.HomeShort() or "SW"
  return s == "OG" and "AH · OG/UC" or "AH · SW/IF"
end

function CP.Tag(where, buying)
  if where == "craft" then return "|cfff5d76eCraft|r" end
  if where == "home" then return PURPLE .. homeTag() .. "|r" end
  if where == "bb" then return PINK .. "AH · BB/GZ|r" end
  if where == "old" then return "|cff8a8a8aAH · last seen|r" end


  return BLUE .. (buying and "Vendor sells|r" or "Vendor pays|r")
end
local function short(where) return where == "vendor" and "Vendor" or "AH" end






CP.BATCH = 20
local function ladderAvg(mi, qty)
  if not (mi and mi.l and qty and qty > 1 and #mi.l > 0) then return mi and mi.m end
  local got, cost, last = 0, 0, nil
  for _, l in ipairs(mi.l) do
    local p, n = l[1], l[2] or 0
    if p and p > 0 and n > 0 then
      local take = math.min(qty - got, n)
      cost = cost + take * p; got = got + take; last = p
      if got >= qty then break end
    end
  end
  if got <= 0 then return mi.m end
  if got < qty then cost = cost + (qty - got) * last end
  return cost / qty
end
CP.LadderAvg = ladderAvg

CP.STALE = 24 * 3600
function CP.Age(id)
  local mi, _, bt
  if C.MarketItem then mi, _, bt = C.MarketItem(id) end
  local t = tonumber(bt) or (mi and tonumber(mi.t))
  if not t or t <= 0 then t = C.market and C.market.scanTime end
  if not t then return 1e9 end
  return math.max(0, C.Now() - t)
end
local function ageText(sec)
  if sec >= 1e8 then return "old" end
  local h = math.floor(sec / 3600)
  if h >= 48 then return math.floor(h / 24) .. " days old" end
  return h .. "h old"
end
CP.AgeText = ageText
function CP.Buy(id, qty, home)
  local best, where
  local function take(p, w) if p and p > 0 and (not best or p < best) then best, where = p, w end end
  local mi = C.MarketItem and C.MarketItem(id)
  if mi and (mi.n or 0) > 0 then take(ladderAvg(mi, qty), "home") end
  local t = T()
  local bb = not home and t and t.NeutralItem and t.NeutralItem(id)
  if bb and (bb.n or 0) > 0 then take(ladderAvg(bb, qty), "bb") end
  if C.MerchantSteady then take((C.MerchantSteady(id)), "vendor") end

  if not best and C.LastKnown then local lk = C.LastKnown(id); if lk then best, where = lk, "old" end end
  if not best and C.NetPrices and C.NetPrices.WantProf then C.NetPrices.WantProf(id) end
  if not best and C.MerchantPrice then take((C.MerchantPrice(id)), "vendor") end
  return best, where
end

function CP.Shelf(id, price)
  local each, o
  if C.MerchantPrice then each, o = C.MerchantPrice(id) end
  if each and price and each < price and o and type(o.stock) == "number" and o.stock > 0 then return o end
end

function CP.Sells(id)
  local out = {}
  local r = C.Item and C.Item(id)
  local bound = r and (r.bind == 1 or r.bind == 4)
  local t = T()
  if not bound then
    local net, price
    if t and t.HomeNet then net, price = t.HomeNet(id) elseif C.AHNet then net, price = C.AHNet(id, 1) end
    if net and price then





      local mi = C.MarketItem and C.MarketItem(id)
      local now = mi and mi.m

      local why = C.AHWhy and C.AHWhy[id]
      if why and why.kind == "bait" then now = price end



      local mp, offer = nil, nil
      if C.MerchantPrice then mp, offer = C.MerchantPrice(id) end
      if now and mp and mp > 0 and offer and offer.stock == "unlimited" and now > mp then now = mp end
      if now and now > 0 and price > 0 then
        out[#out + 1] = { where = "home", price = now, net = (now >= 100) and math.floor(now * net / price) or (now * net / price), week = price,
          move = C.PriceHist and C.PriceHist.DayMove and C.PriceHist.DayMove(id, "home", now) }
      else out[#out + 1] = { where = "home", price = price, net = net } end
    end
    if t and t.BBNet then
      local n2, p2 = t.BBNet(id)


      if n2 and p2 then
        if not t.NeutralFresh or t.NeutralFresh() then
          out[#out + 1] = { where = "bb", price = p2, net = n2, move = C.PriceHist and C.PriceHist.DayMove and C.PriceHist.DayMove(id, "bb", p2) }
        else
          local _, bt = t.Neutral()
          out.staleBB = { price = p2, net = n2, age = bt and (C.Now() - bt) or nil }
        end
      end
    end
  end

  if not bound and #out == 0 and C.LastKnown then
    local lk = C.LastKnown(id)
    if lk then out[#out + 1] = { where = "old", price = lk, net = math.floor(lk * 0.95), old = true } end
  end
  if #out == 0 and C.NetPrices and C.NetPrices.WantProf then C.NetPrices.WantProf(id) end

  local v, how, claimed
  if C.VendorPrice then v, how, claimed = C.VendorPrice(id) end
  if v and v > 0 then out[#out + 1] = { where = "vendor", price = v, net = v, seen = (how == "seen" or how == "forever") } end
  if how == "unconfirmed" then out.vendorQ = claimed end
  local stale = out.staleBB
  local vq = out.vendorQ
  out.staleBB, out.vendorQ = nil, nil
  table.sort(out, function(a, b) return a.net > b.net end)
  out.staleBB, out.vendorQ = stale, vq
  return out
end





local byOut, byOutAt
local function makers(id)
  local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
  if not byOut or byOutAt ~= cat then
    byOut, byOutAt = {}, cat
    for spell, r in pairs(cat) do
      if type(r) == "table" and r.out and r.reagents then
        r.spell = r.spell or spell
        byOut[r.out] = byOut[r.out] or {}
        table.insert(byOut[r.out], r)
      end
    end
  end
  return byOut[id]
end
CP.Makers = makers
local function known(r) return r.spell and C.IsKnown and C.IsKnown(r.spell) or false end
CP.Known, CP.Makers = known, makers


function CP.Cheapest(id, depth, memo, qty)
  memo = memo or {}
  local key = id .. ":" .. (depth or 0) .. ":" .. (qty or 1)
  if memo[key] ~= nil then return memo[key] or nil end
  memo[key] = false
  local p, w = CP.Buy(id, qty)
  local best = { price = p, where = w, buy = p, buyWhere = w }
  if (depth or 0) > 0 then
    for _, r in ipairs(makers(id) or {}) do
      local skill = r.prof and C.MySkill and C.MySkill(r.prof)
      if skill and skill >= (r.l or 0) then
        local cost, ok = 0, true
        for mat, q in pairs(r.reagents) do
          local c = CP.Cheapest(mat, depth - 1, memo, q * CP.BATCH)
          if c and c.price then cost = cost + c.price * q else ok = false; break end
        end
        if ok then
          cost = cost / CP.Yield(r)
          if known(r) then
            if not best.price or cost < best.price then best.price, best.where, best.recipe = cost, "craft", r end
          elseif (not best.price or cost < best.price) and (not best.alt or cost < best.alt.price) then
            best.alt = { recipe = r, price = cost }
          end
        end
      end
    end
  end
  if not best.price and not best.alt then best = nil end
  memo[key] = best or false
  return best
end




function CP.CraftSecs(r)
  if not (r and r.spell) then return nil end
  local m = C.db and C.db.craftTimes and C.db.craftTimes[r.spell]
  if m and (m.n or 0) >= 2 and (m.t or 0) > 0 then return m.t end
  local ms
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, t = pcall(C_Spell.GetSpellInfo, r.spell)
    if ok and type(t) == "table" then ms = tonumber(t.castTime) end
  end
  if not ms and GetSpellInfo then
    local ok, _, _, _, c = pcall(GetSpellInfo, r.spell)
    if ok then ms = tonumber(c) end
  end



  local est = ms and ms > 0 and ms / 1000 or nil
  local typical = CP.TypicalSecs(r.prof)
  if typical and (not est or est < typical) then est = typical end
  if est then return est, true end
  if m and (m.t or 0) > 0 then return m.t end
  return nil
end
function CP.TypicalSecs(prof)
  local ts, cat = {}, C.RecipeCatalog and C.RecipeCatalog() or {}
  for sp, m in pairs(C.db and C.db.craftTimes or {}) do
    local rr = cat[sp]
    if (m.n or 0) >= 2 and (m.t or 0) > 0 and (not prof or (rr and rr.prof == prof)) then ts[#ts + 1] = m.t end
  end
  if #ts == 0 and prof then return CP.TypicalSecs(nil) end
  if #ts == 0 then return nil end
  table.sort(ts)
  return ts[math.ceil(#ts / 2)]
end

do
  local castSpell, castAt
  local function now() return GetTime and GetTime() or 0 end
  C.On("UNIT_SPELLCAST_START", function(_, unit, _, spellID)
    if unit ~= "player" or not spellID then return end
    local cat = C.RecipeCatalog and C.RecipeCatalog()
    if cat and cat[spellID] then castSpell, castAt = spellID, now() else castSpell = nil end
  end)
  C.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit ~= "player" or not castSpell or spellID ~= castSpell or not castAt then return end
    local dt = now() - castAt
    castSpell = nil
    if dt < 0.3 or dt > 120 or not C.db then return end
    C.db.craftTimes = C.db.craftTimes or {}
    local m = C.db.craftTimes[spellID] or { n = 0, t = dt }
    m.n = math.min((m.n or 0) + 1, 20)
    m.t = m.t + (dt - m.t) / m.n
    C.db.craftTimes[spellID] = m
  end)
end

function CP.Secs(t)
  t = math.floor((t or 0) + 0.5)
  if t < 60 then return t .. "s" end
  return string.format("%dm %02ds", math.floor(t / 60), t % 60)
end

function CP.PerHour(c)
  if not c then return nil end
  if c >= 100000 then return string.format("%dg", math.floor(c / 10000 + 0.5)) end
  if c >= 10000 then return (string.format("%.1fg", c / 10000):gsub("%.0g$", "g")) end
  return math.max(0, math.floor(c / 100 + 0.5)) .. "s"
end





function CP.Yield(r)
  if not r then return 1 end
  local y = r.out and C.db and C.db.yield and C.db.yield[r.out]
  if y and (y.n or 0) >= 5 and (y.avg or 0) > 0 and (r.nMax or (r.n or 1) % 1 ~= 0) then return y.avg, true end
  return math.max(1, r.n or 1), false
end



function CP.Recipe(r)
  if not (r and r.out and r.reagents) then return nil end
  local n, learned = CP.Yield(r)
  local x = { reagents = {}, missing = 0, cost = 0, out = r.out, recipe = r, yield = n, yieldLearned = learned }
  local memo = {}
  for id, q in pairs(r.reagents) do
    local c = CP.Cheapest(id, 1, memo, q * CP.BATCH)
    x.reagents[#x.reagents + 1] = { id = id, qty = q, price = c and c.price, where = c and c.where, path = c }
    if c and c.price then x.cost = x.cost + c.price * q else x.missing = x.missing + 1 end
  end
  table.sort(x.reagents, function(a, b) return a.id < b.id end)
  x.cost = x.cost / n
  x.sells = CP.Sells(r.out)
  x.ready, x.readyWhere = CP.Buy(r.out, CP.BATCH)


  local stale = {}
  for _, rg in ipairs(x.reagents) do
    if rg.where == "old" or ((rg.where == "home" or rg.where == "bb") and CP.Age(rg.id) > CP.STALE) then stale[#stale + 1] = itemName(rg.id) or ("item " .. rg.id) end
  end
  local s1 = x.sells and x.sells[1]
  if s1 and (s1.old or ((s1.where == "home" or s1.where == "bb") and CP.Age(r.out) > CP.STALE)) then stale[#stale + 1] = itemName(r.out) or ("item " .. r.out) end
  x.stale = #stale > 0 and stale or nil
  if x.missing > 0 then x.cost = nil; return x end
  if x.ready and x.ready < x.cost then
    x.verdict = { kind = "buy", where = x.readyWhere, save = x.cost - x.ready }
  else
    local s = x.sells[1]
    if s and s.net > x.cost then x.verdict = { kind = "sell", where = s.where, gross = s.price - x.cost, net = s.net - x.cost } end
  end
  local okp, pl = pcall(CP.Plan, x)
  x.plan = okp and pl or nil


  local one, est = CP.CraftSecs(r)
  if one then
    x.secs = one / n
    x.secsEst = est
    local all, made, buyCost, buyOK = x.secs, {}, x.cost, true
    for _, rg in ipairs(x.reagents) do
      local pth = rg.path
      if pth and pth.where == "craft" and pth.recipe then
        local ps = CP.CraftSecs(pth.recipe)
        if ps and all then all = all + rg.qty * ps / math.max(1, pth.recipe.n or 1) / n else all = nil end
        made[#made + 1] = rg.id
        if pth.buy then buyCost = buyCost + (pth.buy - pth.price) * rg.qty / n else buyOK = false end
      end
    end
    x.secsAll, x.made = all, made
    local v = x.verdict
    if v and v.kind == "sell" then
      if all and all > 0 then x.gph = v.net / all * 3600 end
      if #made > 0 and buyOK then
        local s = x.sells[1]
        x.buyNet = s and (s.net - buyCost) or nil
        if x.buyNet and x.buyNet > 0 and x.secs > 0 then x.gphBuy = x.buyNet / x.secs * 3600 end
      end
    end
  end
  return x
end












CP.UNDERCUT = 1
function CP.Plan(x)
  if not (x and x.cost and x.out) then return nil end
  local s = x.sells and x.sells[1]
  if not s then return nil end
  local plan = { scans = 0 }
  if s.where == "vendor" then
    plan.vendor = true
    plan.perSale = s.net - x.cost
    return plan
  end


  local function under(p) if p < 100 then return math.min(CP.UNDERCUT, p * 0.01) end return CP.UNDERCUT end
  local function rnd(v, p) if p >= 100 then return math.floor(v) end return v end
  local keep = rnd((s.price - under(s.price)) * ((s.price > 0) and (s.net / s.price) or 0), s.price)


  local guessDep = 0
  local price = s.price
  if s.where == "home" then
    local cut = (C.settings and C.settings.ahCut) or 0.05




    local mi = C.market and C.market.items and C.market.items[x.out]
    if mi and (mi.mine or 0) > 0 and mi.om and mi.om > price then price = mi.om; plan.ownCheapest = mi.om end
    keep = rnd((price - under(price)) * (1 - cut), price)
    guessDep = math.floor(0.3 * ((C.Econ and C.Econ.DepositFor and C.Econ.DepositFor(x.out, 1)) or 0) + 0.5)
  end
  local v = C.market and C.market.vel and C.market.vel[x.out]
  plan.scans = v and v.n or 0
  local B = C.Batches
  local h, d = nil, nil

  if B and B.For then
    local n, cut = 0, C.Now() - 7 * 86400
    for _, b in ipairs(B.For(x.out)) do
      for _, sl in ipairs(b.sales or {}) do if sl[1] >= cut then n = n + sl[2] end end
      if (b.estSold or 0) > 0 and (b.estT or 0) >= cut then n = n + b.estSold end
    end
    plan.mine7 = n
  end

  local share = 0.5
  do


    local mi = C.market and C.market.items and C.market.items[x.out]
    if C.market and C.market.omOK and mi and (mi.mine or 0) > 0 and not mi.om then share = 0.9 end
  end
  plan.share = share


  local sphAll = v and (v.v + (plan.mine7 or 0) / (7 * 24)) or nil
  if B and B.Duration and plan.scans >= 3 and sphAll then h, d = B.Duration(x.out, sphAll, share) end




  local cut = (C.settings and C.settings.ahCut) or 0.05

  if s.where ~= "home" and s.price and s.price > 0 and s.net then cut = math.max(cut, 1 - s.net / s.price) end
  local Bt = C.Batches
  local dep1 = (Bt and Bt.DepositEach and Bt.DepositEach(x.out, 2)) or guessDep
  local basis = x.cost
  if Bt and Bt.For then
    for _, b in ipairs(Bt.For(x.out)) do if (b.held or 0) > 0 and (b.each or 0) > 0 then basis = b.each; break end end
  end



  if basis > x.cost then plan.heldEach = basis end
  basis = x.cost
  plan.basis = basis
  local function setFloor(dep)
    local fv = (basis + dep) / (1 - cut)
    plan.floor = (fv >= 100) and (math.ceil(fv) + 1) or (math.ceil(fv * 100) / 100)
    plan.thin = rnd(price * 0.9 * (1 - cut), price) - dep < x.cost
  end
  setFloor(dep1)

  local held = 0
  if Bt and Bt.For then for _, b in ipairs(Bt.For(x.out)) do held = held + (b.held or 0) end end
  plan.held = held
  plan.make = math.max(0, 2 - held)


  local listed7 = false
  do
    local tr = C.Trades and C.Trades() or {}
    local cut7 = C.Now() - 7 * 86400
    for i = #tr, math.max(1, #tr - 5000), -1 do
      local e = tr[i]
      if (e.t or 0) < cut7 then break end
      if e.kind == "post" and e.id == x.out then listed7 = true; break end
    end
  end
  if held > 0 and listed7 and (plan.mine7 or 0) == 0 and Bt and Bt.For then
    for _, b in ipairs(Bt.For(x.out)) do
      if (b.held or 0) > 0 and (b.t or C.Now()) < C.Now() - 3 * 86400 then plan.stuck = true; break end
    end
  end
  if plan.stuck then plan.make = 0 end


  if plan.scans >= 3 and sphAll and sphAll <= 0 then plan.dead = true; plan.make = 0 end

  if Bt and Bt.Verdict then
    local okv, rv = pcall(Bt.Verdict, x.out)
    if okv and rv and rv.kind == "stop" then plan.recordLoss = rv.s and rv.s.perAll and -rv.s.perAll or 0 end
  end
  local yieldN = math.max(1, x.yield or 1)
  plan.crafts = math.ceil(plan.make / yieldN)
  if not h then
    plan.unknown = true
    plan.perSale = keep - x.cost - guessDep
    return plan
  end
  local o = d[h]
  local sph = sphAll
  plan.hours, plan.p, plan.lose, plan.dep = h, o.p, o.lose, o.dep
  plan.buyersDay = sph * 24
  plan.perDay = sph * 24 * share
  plan.perSale = keep - x.cost - o.lose

  plan.list = math.max(1, math.min(40 * yieldN, math.floor(sph * share * h + 0.5)))
  plan.profitDay = plan.perSale * plan.perDay
  plan.capital = x.cost * plan.list
  plan.make = plan.stuck and 0 or math.max(0, plan.list * 2 - held)
  plan.crafts = math.ceil(plan.make / yieldN)


  if Bt and Bt.DepositEach then setFloor(Bt.DepositEach(x.out, h) or dep1) end
  return plan
end

function CP.MoneyUnit(v)
  if not v then return "?" end
  if v < 1 then return C.Money(math.ceil(v * 100)) .. " per 100" end
  return C.Money(math.floor(v + 0.5))
end

function CP.FloorFor(id)
  local r = C.RecipeForItem and C.RecipeForItem(id)
  if not r then return nil end
  local x = CP.Recipe(r)
  return x and x.plan and x.plan.floor, x
end



function CP.State(x)
  local pl = x and x.plan
  if not pl or pl.vendor then return nil end
  if pl.perSale <= 0 then return "loss" end
  if pl.unknown and not pl.dead and not (C.market and C.market.unlocked) then return "locked" end
  if x.stale then return "stale" end
  if pl.dead then return "dead" end
  if pl.unknown then return "unknown" end
  if pl.stuck then return "stuck" end
  if pl.recordLoss then return "record" end
  if pl.thin then return "thin" end
  return "go"
end




local function mult(x) return math.max(1, (x and tonumber(x.yield)) or 1) end
CP.PerCraft = mult
local function cm(x, v) return C.Money(math.floor(math.abs(v or 0) * mult(x) + 0.5)) end

function CP.Amount(x, v)
  local n = mult(x)
  if n <= 1 then return C.Money(math.floor(math.abs(v or 0) + 0.5)) .. " each" end
  local made = (math.abs(n - math.floor(n + 0.5)) < 0.05) and tostring(math.floor(n + 0.5)) or ("about " .. string.format("%.1f", n))
  return cm(x, v) .. " a craft (" .. made .. " made)"
end

local function planTag(x)
  local pl = x and x.plan
  if not pl or pl.vendor then return nil end
  if pl.perSale <= 0 then return RED .. "Loss " .. cm(x, pl.perSale) .. "|r" end
  if CP.State(x) ~= "go" then return AMBER .. "~+" .. cm(x, pl.perSale) .. "|r" end
  return GREEN .. "+" .. cm(x, pl.perSale) .. "|r"
end
CP.PlanTag = planTag



local GREYT = "|cff8a8a8a"
local function noVerdict(x, short)
  if not x then return nil end
  if not x.cost then return GREYT .. (short and "?" or "Never listed") .. "|r" end
  local s = x.sells and x.sells[1]
  if not s then return GREYT .. (short and "-" or "No sale") .. "|r" end
  return GREYT .. (short and "-" or "Loss ") .. cm(x, math.max(0, x.cost - s.net)) .. "|r"
end
function CP.LineText(x)
  local v = x and x.verdict
  if not v then return noVerdict(x) end




  if v.kind == "buy" then return CP.BuyAsLoss(x) end


  local pt = planTag(x); if pt then return pt end
  if x.stale then return AMBER .. "~+" .. cm(x, v.net) .. "|r" end
  return GREEN .. (v.where == "old" and "~+" or "+") .. cm(x, v.net) .. "|r"
end
function CP.BuyAsLoss(x, short)
  local s = x and x.sells and x.sells[1]

  if s and x.cost and s.net > x.cost then return AMBER .. "~+" .. cm(x, s.net - x.cost) .. "|r" end
  return noVerdict(x, short)
end




local WHITE = "|cffffffff"


function CP.MoveColor(s)
  local m = s and s.move
  if s and s.where == "vendor" then return WHITE end
  if not m then return WHITE end
  if m > 0.5 then return "|cffff4040" elseif m > 0.15 then return "|cffffd000" end
  return "|cff40ff40"
end
CP.LOGO_S = "|TInterface\\AddOns\\Kina\\Media\\KinaLogo:11:11:0:0|t "
CP.LOGO = "|TInterface\\AddOns\\Kina\\Media\\KinaLogo:14:14:0:0|t "










CP.CHAIN_DEEP = 6
CP.SLOW_LIST = 10
local function sellNet(id)
  local s = CP.Sells(id)[1]
  return s and s.net or nil
end

local function reach(id)
  local v = C.market and C.market.vel and C.market.vel[id]
  if v and (v.n or 0) >= 3 then return (v.v or 0) * 24 * 0.5, true end
  local e = C.Econ and C.Econ.Velocity and C.Econ.Velocity(id)
  return e and e * 24 * 0.5 or nil, false
end
CP.Reach = reach
local function chainRecipe(id)
  local best, bestIn
  for _, r in ipairs(makers(id) or {}) do
    if known(r) then
      local sum = 0
      for m, q in pairs(r.reagents) do local v = sellNet(m) or (CP.Buy(m, 1)); if not v then sum = nil; break end; sum = sum + v * q end
      if sum then sum = sum / CP.Yield(r); if not bestIn or sum < bestIn then best, bestIn = r, sum end end
    end
  end
  return best, bestIn
end
function CP.Chain(top)
  if not (top and top.out and top.reagents) or not known(top) then return nil end
  local yield0 = CP.Yield(top)
  local need, order, rec, onPath, bad = {}, {}, {}, {}, false
  local buys = {}

  local function walk(r, crafts, deep)
    local ids = {}
    for m in pairs(r.reagents) do ids[#ids + 1] = m end
    table.sort(ids)
    for _, m in ipairs(ids) do
      local q = r.reagents[m] * crafts
      local pr, into = nil, nil
      if deep < CP.CHAIN_DEEP and not onPath[m] then pr, into = chainRecipe(m) end
      if pr then
        local buy = CP.Buy(m, math.max(1, math.floor(q + 0.5)))
        if buy and into and buy < into then buys[m] = true; pr = nil end
      end
      if pr then
        onPath[m] = true
        walk(pr, q / CP.Yield(pr), deep + 1)
        onPath[m] = nil
        if not need[m] then need[m] = 0; order[#order + 1] = m; rec[m] = pr end
        need[m] = need[m] + q
      end
    end
  end
  onPath[top.out] = true
  walk(top, 1, 1)
  if #order == 0 then return nil end
  need[top.out], rec[top.out] = yield0, top; order[#order + 1] = top.out

  local unit, busy = {}, {}
  local function per(id)
    local u = unit[id]
    if u ~= nil then return u end
    local r = rec[id]

    if busy[id] then local v = sellNet(id) or (CP.Buy(id, 1)); return v and { sell = v, gain = 0, secs = 0, ok = true } or false end
    if not r then local v = sellNet(id) or CP.Buy(id, 1); u = v and { sell = v, gain = 0, secs = 0, ok = true } or false; unit[id] = u; return u end
    local y, sell, secs, est = CP.Yield(r), sellNet(id), CP.CraftSecs(r)
    if not sell or not secs then unit[id] = false; return false end
    local into, gain, t, ok = 0, 0, secs / y, true
    busy[id] = true
    for m, q in pairs(r.reagents) do
      local pu = per(m)
      if not pu then busy[id] = nil; unit[id] = false; return false end
      into = into + pu.sell * q / y; gain = gain + pu.gain * q / y; t = t + pu.secs * q / y; ok = ok and pu.ok
    end
    busy[id] = nil
    local adds = sell - into
    u = { sell = sell, adds = adds, step = secs / y, gain = gain + adds, secs = t, ok = ok and adds > 0, est = est }
    unit[id] = u
    return u
  end
  local out = { steps = {}, yield = yield0, out = top.out, buys = buys }
  local gain, secs = 0, 0
  for _, id in ipairs(order) do
    local u = per(id)
    if not u then return nil end
    local q = need[id]
    local day, measured = reach(id)
    if id == top.out and top.planDay then day, measured = top.planDay, true end
    local lot = math.max(CP.SLOW_LIST, (CP.Yield(rec[id])))
    local st = { id = id, qty = q, adds = u.adds * q, secs = u.step * q, day = day, measured = measured, slow = measured and day < lot or false,
      each = u.gain, eachSecs = u.secs, ok = u.ok, final = id == top.out, prof = rec[id].prof, yield = CP.Yield(rec[id]) }

    local Bt = C.Batches
    if Bt and Bt.Verdict then
      local okv, v = pcall(Bt.Verdict, id)
      if okv and v and v.s and v.s.perAll and (v.s.batches or 0) >= 3 and (v.s.soldAll or 0) >= 3 then
        st.record, st.batches = v.s.perAll, v.s.batches
        if st.record < st.each then st.eachReal = st.record end
      end
    end
    st.hour = st.secs > 0 and st.adds * 3600 / st.secs or nil
    st.stopHour = st.eachSecs > 0 and (st.eachReal or st.each) * 3600 / st.eachSecs or nil
    out.steps[#out.steps + 1] = st
    gain, secs = gain + st.adds, secs + st.secs
  end
  out.gain, out.secs, out.hour = gain, secs, secs > 0 and gain * 3600 / secs or nil
  for _, st in ipairs(out.steps) do
    if st.ok and st.measured and not st.slow and (st.eachReal or st.each) > 0 and st.stopHour and (not out.pick or st.stopHour > out.pick.stopHour) then out.pick = st end
  end
  return out
end

function CP.ChainLines(r, x, add, row)
  if C.settings and C.settings.craftChain == false then return end
  if not (C.market and C.market.unlocked) then return end
  r.planDay = x and x.plan and not x.plan.unknown and x.plan.perDay or nil
  local ok, ch = pcall(CP.Chain, r)
  if not ok or not ch then return end
  local AM = "|cffffb030"
  local multi = ch.yield > 1
  local function signed(v) return (v < 0 and (RED .. "-") or (GREEN .. "+")) .. C.Money(math.abs(math.floor(v + 0.5))) .. "|r" end
  local function hr(v) return v and v > 0 and (C.Money(math.floor(v / 100 + 0.5) * 100):gsub(" 00c$", "")) or (RED .. "loses|r") end
  local function qty(n) return n >= 10 and string.format("%d", math.floor(n + 0.5)) or (string.format("%.1f", n):gsub("%.0$", "")) end
  local function big(n) n = math.floor(n + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
  add("|cffffcf55The whole chain|r |cffff9f1a(BETA)|r " .. GREY .. (multi and ("one craft, " .. qty(ch.yield)) or "each") .. "|r", "chain")
  row("chain", GREY .. "Step|r", GREY .. "Adds|r", GREY .. "Time|r", GREY .. "An hour|r", GREY .. "A day|r")
  for _, st in ipairs(ch.steps) do
    local nm = itemName(st.id) or ("item " .. st.id)
    local lead = (st.prof == "Mining") and "Smelt " or ""
    local n = st.final and "" or (math.abs(st.qty - 1) > 0.05 and (qty(st.qty) .. " ") or "")
    row("chain", (st.adds < 0 and RED or WHITE) .. lead .. n .. nm .. "|r", signed(st.adds), WHITE .. CP.Secs(st.secs) .. "|r", WHITE .. hr(st.hour) .. "|r",
      GREY .. (st.day and ((st.measured and "" or "~") .. big(st.day)) or "?") .. "|r")
  end
  row("chain", WHITE .. "All the way|r", signed(ch.gain), WHITE .. CP.Secs(ch.secs) .. "|r", WHITE .. hr(ch.hour) .. "|r", "")
  local last, pick = ch.steps[#ch.steps], ch.pick
  local lastName = itemName(last.id) or "it"
  local function each(st)
    local k = st.yield > 1 and st.yield or 1
    return "+" .. C.Money(math.floor((st.eachReal or st.each) * k + 0.5)) .. (k > 1 and " a craft, " or " each, ") .. CP.Secs(st.eachSecs * k) .. ", " .. hr(st.stopHour) .. " an hour"
  end
  if last.adds < 0 then
    add(RED .. "The last step loses: " .. (multi and (qty(ch.yield) .. " ") or "") .. lastName .. " sells for " .. C.Money(math.floor(-last.adds + 0.5)) .. " less than what goes into it|r", "chain")
  elseif last.slow then
    add(RED .. string.format("Slow seller: about %s a day reach you", big(last.day)) .. "|r" .. AM .. ". Not picked as a place to stop: make 1 or 2 and see before making more.|r", "chain")
  end
  if not pick then
    add(AM .. "No step here is a safe place to stop right now: each one loses gold, sells slowly or hasn't been measured yet (~).|r", "chain")
  elseif pick.final then
    add(GREEN .. "Go all the way: " .. each(pick) .. "|r", "chain")
  else
    add(GREEN .. "Stop at " .. (itemName(pick.id) or "it") .. " and sell them: " .. each(pick) .. "|r", "chain")
    if last.adds > 0 and not last.slow and last.measured and last.stopHour and ch.gain > pick.each then
      add(GREY .. "Going all the way adds more to each craft (" .. "+" .. C.Money(math.floor(ch.gain + 0.5)) .. ") but only " .. hr(last.stopHour) .. " an hour.|r", "chain")
    end
  end
  if last.eachReal and last.each - last.eachReal > 0.1 * math.abs(last.each) then
    add(AM .. "Your own " .. lastName .. " has made " .. (last.record < 0 and "-" or "+") .. C.Money(math.floor(math.abs(last.record) + 0.5)) .. " each over " .. last.batches .. " batches, not the " .. (last.each < 0 and "-" or "+") .. C.Money(math.floor(math.abs(last.each) + 0.5)) .. " today's prices say. Kina goes by the lower one.|r", "chain")
  end
end

function CP.BlockLines(x, name, withReagents)
  if not x then return nil end
  local L = {}
  local function add(t, click) L[#L + 1] = { text = t, click = click } end

  add(CP.LOGO .. "|cffffcf55Kina|r"); L[#L].part = "kina"

  if x.station == false then add(GREEN .. "Field craft: no station needed|r"); L[#L].opt = true
  elseif x.station then add("|cffffa040Needs " .. x.station .. ": not a field craft|r") end
  local function row(kind, a, b, c, d) L[#L + 1] = { cols = { a or "", b or "", c or "", d or "" }, kind = kind } end
  local r = x.recipe
  if r then
    if known(r) then add(GREEN .. "Blueprint: known|r"); L[#L].opt2 = true
    else add(RED .. "Needs the |r|cff6ab0ff[blueprint]|r", function() CP.ShowBlueprint(r) end) end
    L[#L].part = "blueprint"
  end
  local anyPrice = false
  for _, rg in ipairs(x.reagents) do if rg.price then anyPrice = true end end
  if not anyPrice then
    add(GREY .. "None of these has ever been listed on an auction house Kina has seen. Kina is asking the network now.|r")
    return L
  end

  if withReagents then
    for _, rg in ipairs(x.reagents) do
      local nm = itemName(rg.id) or ("item " .. rg.id)
      local rid = rg.id
      row("reag", GREY .. (rg.qty > 1 and (rg.qty .. " × ") or "") .. "|r" .. nm,
        rg.price and (WHITE .. C.Money(rg.price * rg.qty) .. "|r") or (GREY .. "never listed|r"), rg.price and CP.Tag(rg.where, true) or "")
      L[#L].click = function() CP.Graph(rid) end; L[#L].tip = GRAPH_TIP; L[#L].both = true
    end
  end

  local per = ""
  local rr = x.recipe
  if rr and ((rr.nMax and rr.nMax > (rr.nMin or 0)) or (x.yield or 1) > 1) then
    local rng = (rr.nMax and rr.nMin) and (rr.nMin .. "-" .. rr.nMax) or tostring(math.floor((x.yield or 1) + 0.5))
    local avg = string.format("%.1f", x.yield or 1):gsub("%.0$", "")
    per = GREY .. "each: makes " .. rng .. (rng ~= avg and ((x.yieldLearned and ", yours average " or ", about ") .. avg) or "") .. "|r"
  end
  row("money", GREY .. "Cost to make|r", x.cost and (WHITE .. C.Money(x.cost) .. "|r") or (GREY .. "?|r"), x.cost and per or (GREY .. "a reagent has never been listed|r"))
  L[#L].part = "cost"
  if x.out then L[#L].click = function() CP.Graph(x.out, x.cost) end; L[#L].tip = GRAPH_TIP; L[#L].priceOnly = true end
  for _, rg in ipairs(x.reagents) do
    local c = rg.path
    local nm = itemName(rg.id) or ("item " .. rg.id)
    if c and c.where == "craft" then

      add(GREY .. "   " .. nm .. ": craft it for " .. C.Money(c.price) .. (c.buy and (" (buy " .. C.Money(c.buy) .. ")") or "") .. "|r")
      L[#L].opt = true
    end
    local shelf = CP.Shelf(rg.id, rg.price)
    if shelf then
      add(GREY .. "   " .. nm .. ": " .. (tostring(shelf.who or "a vendor"):gsub(" +%(via.*%)$", "")) .. " had " .. shelf.stock .. " for " .. C.Money(shelf.each) .. (shelf.stock > 1 and " each" or "") .. "|r")
      L[#L].opt = true
    end
    if c and c.alt then
      local ar = c.alt.recipe
      add(GREY .. "   " .. nm .. ": " .. C.Money(c.alt.price) .. " to craft with the |r|cff6ab0ff[blueprint]|r", function() CP.ShowBlueprint(ar) end)
    end
  end
  add(GOLD .. (name or "This item") .. "|r", x.out and function() CP.Graph(x.out, x.cost) end); L[#L].opt2 = true
  if x.out then L[#L].tip = GRAPH_TIP end
  local function graphRow() if x.out then L[#L].click = function() CP.Graph(x.out, x.cost) end; L[#L].tip = GRAPH_TIP; L[#L].priceOnly = true end end
  for i, s in ipairs(x.sells) do

    row("money", i == 1 and (GREY .. "Sell|r") or "", CP.MoveColor(s) .. C.Money(s.price) .. "|r", CP.Tag(s.where))
    if i == 1 then L[#L].part = "sell" end
    if s.where ~= "vendor" then graphRow() end

    if s.where == "vendor" and i > 1 then L[#L].opt = true end
  end
  if #x.sells == 0 then row("money", GREY .. "Sell|r", GREY .. "?|r", GREY .. "never listed on any AH Kina has seen|r") end


  if x.sells.vendorQ then
    add(GREY .. "   Vendor: unconfirmed. The game says " .. C.Money(x.sells.vendorQ) .. ", but it's listed for less, so Kina won't count it until it sees one sold.|r")
  end

  do
    local vs, ah
    for _, s in ipairs(x.sells) do
      if s.where == "vendor" and s.seen then vs = s end
      if s.where == "home" then ah = s end
    end
    if vs and ah and ah.price < vs.price then
      add("|cffffd000Listed on the AH below what a vendor pays (" .. C.Money(vs.price) .. "): buy them and vendor them.|r")
    end
  end
  local st = x.sells.staleBB
  if st then
    local a = st.age
    local age = not a and "a while" or a < 5400 and (math.floor(a / 60) .. "m") or a < 172800 and (math.floor(a / 3600) .. "h") or (math.floor(a / 86400) .. "d")
    add(GREY .. "     Booty Bay " .. C.Money(st.price) .. " (scanned " .. age .. " ago: not counted)|r")
    L[#L].opt = true
  end

  local buyTag = CP.Tag(x.readyWhere)
  if x.readyWhere == "vendor" then
    local _, o
    if C.MerchantPrice then _, o = C.MerchantPrice(x.out) end
    local who = o and o.who and (tostring(o.who):gsub(" %(via.*%)$", ""))
    buyTag = BLUE .. "Vendor sells" .. (who and (": " .. who) or "") .. "|r"
  end
  if x.ready then row("money", GREY .. "Buy|r", WHITE .. C.Money(x.ready) .. "|r", buyTag); graphRow(); L[#L].part = "buy" end
  local v = x.verdict


  local Bt = C.Batches
  local cushion, hrs = 0, 2
  if Bt and x.out and v and v.kind == "sell" and v.where ~= "vendor" then
    hrs = Bt.Duration(x.out) or 2
    cushion = ((C.settings and C.settings.failedDeposits) or 5) * Bt.DepositEach(x.out, hrs)
  end

  local pl = x.plan
  if pl and not pl.vendor and v and v.kind == "sell" then
    local each = CP.Amount(x, pl.perSale)
    local st = CP.State(x)
    if st == "loss" then
      add(RED .. "Don't make it to sell: you lose " .. each .. " after the AH's cut, undercutting and expired listings' deposits|r")
    elseif st == "locked" then
      local n = math.min(2, (C.market and C.market.fullScans) or 0)
      add(AMBER .. "Requires 3 scans to populate numbers (" .. ({ "not scanned yet", "scanned once", "scanned twice" })[n + 1] .. "). Scan the auction house, 15 minutes apart.|r")
    elseif st == "stale" then
      local oldest = CP.Age(x.out)
      for _, rg in ipairs(x.reagents) do oldest = math.max(oldest, CP.Age(rg.id)) end
      add(AMBER .. "Maybe +" .. each .. ", but these prices are " .. ageText(oldest) .. ": " .. table.concat(x.stale, ", ") .. ". Search them on the AH (or scan) before crafting.|r")
    elseif st == "dead" then
      add(AMBER .. "No buyers: +" .. each .. " on paper, but none sold across your last " .. (pl.scans or 3) .. " scans and you sold none in 7 days. Not worth making to sell right now.|r")
    elseif st == "unknown" then
      add(AMBER .. "Maybe +" .. each .. " (a deposit guessed in): this item hasn't been in 3 of your scans yet, so how fast it sells isn't measured. Make a few, not many.|r")
    elseif st == "stuck" then
      add(AMBER .. "Not selling: you hold " .. (pl.held or 0) .. " and none sold in 7 days. Don't make more until they move.|r")
    elseif st == "record" then
      add(AMBER .. "Careful: +" .. each .. " at today's prices, but your own batches of this lost " .. CP.Amount(x, pl.recordLoss) .. ". Make a few and see before making many.|r")
    elseif st == "thin" then
      add(AMBER .. "Thin: +" .. each .. ", but a 10% undercut turns it into a loss. Make only what you list, and hold at the floor.|r")
    else
      add(GREEN .. "Make it: +" .. each .. " after the cut, undercutting and expired listings|r")
    end
    L[#L].part = "verdict"
    if not pl.unknown then
      add(GREY .. string.format("Sells ~%d a day here; %s: ~%d a day for you.", math.floor(pl.buyersDay + 0.5),
        (pl.share or 0.5) >= 0.9 and "you're the only seller, so nearly all of them" or "about half reach you while you're the cheapest", math.floor(pl.perDay + 0.5)) .. "|r")
      L[#L].opt = true; L[#L].part = "plan"
      if pl.perSale > 0 then
        add(GREY .. string.format("List %d at a time for %dh (each sale loses ~%s to expired listings). ~+%s a day, %s tied up.", pl.list, pl.hours,
          C.Money(math.floor(pl.lose + 0.5)), C.Money(math.floor(pl.profitDay + 0.5)), C.Money(math.floor(pl.capital + 0.5))) .. "|r")
        L[#L].opt = true; L[#L].part = "plan"
      end
    end
    local locked = pl.unknown and not (C.market and C.market.unlocked)
    if pl.perSale > 0 and pl.floor and not locked then
      add(GOLD .. "Never sell below " .. CP.MoneyUnit(pl.floor) .. " each: that's break-even (cost + the cut + one lost deposit). Cheapest lower? Wait it out.|r")
      L[#L].part = "plan"
      local s1 = x.sells and x.sells[1]
      if pl.heldEach and s1 and pl.heldEach > (s1.net or 0) then
        add(GREY .. "The ones you hold cost you " .. C.Money(math.floor(pl.heldEach + 0.5)) .. " each (older, pricier materials): at today's price they sell for less than you paid, but making new ones still profits.|r"); L[#L].part = "plan"
      end
      if pl.ownCheapest then add(GREY .. "You're already the cheapest: don't undercut yourself (the next seller is at " .. C.Money(pl.ownCheapest) .. ").|r"); L[#L].part = "plan" end
      local mk = (pl.crafts and pl.crafts ~= pl.make) and (pl.crafts .. " craft" .. (pl.crafts == 1 and "" or "s") .. " (" .. pl.make .. ")") or tostring(pl.make)
      if pl.dead or pl.stuck then
      elseif (pl.make or 0) > 0 then add(GREY .. "Make " .. mk .. ((pl.held or 0) > 0 and (" more (you hold " .. pl.held .. ")") or " (two listings' worth)") .. ", more as they sell.|r")
      else add(GREY .. "You hold " .. (pl.held or 0) .. " already: make more as they sell.|r") end
      if not (pl.dead or pl.stuck) then L[#L].opt = true; L[#L].part = "plan" end
    end
    if (pl.mine7 or 0) > 0 then add(GREY .. "You sold " .. pl.mine7 .. " in the last 7 days.|r"); L[#L].opt = true end
  end
  local planned = pl and not pl.vendor and v and v.kind == "sell"
  if planned then

  elseif v and v.kind == "sell" and x.stale then
    local oldest = 0
    for _, rg in ipairs(x.reagents) do oldest = math.max(oldest, CP.Age(rg.id)) end
    add(AMBER .. "Maybe +" .. CP.Amount(x, v.net) .. ", but these prices are " .. ageText(oldest) .. ": " .. table.concat(x.stale, ", ") .. ". Search them on the AH (or scan) before crafting.|r")
  elseif v and v.kind == "buy" then add(RED .. "Buy it: " .. CP.Amount(x, v.save) .. " cheaper than crafting it" .. (v.where == "vendor" and " (from the vendor)" or "") .. "|r")
  elseif v and cushion > 0 and v.net < cushion then
    add("|cffffd000Craft it: +" .. CP.Amount(x, v.net) .. ", under " .. ((C.settings and C.settings.failedDeposits) or 5) .. " failed " .. hrs .. "h listings (" .. C.Money(math.floor(cushion)) .. ")|r")
  elseif v then add(GREEN .. "Craft it: +" .. CP.Amount(x, v.net) .. (v.where ~= "vendor" and " after the AH's cut" or " at the vendor") .. "|r") end
  if v and not planned then L[#L].part = "verdict" end

  if x.secs and v and v.kind == "sell" then
    local what
    if x.made and #x.made == 1 then what = "the " .. (itemName(x.made[1]) or "part") .. " you make"
    elseif x.made and #x.made > 1 then what = "the parts you make" end
    local t = WHITE .. (x.secsEst and "~" or "") .. CP.Secs(x.secs) .. "|r" .. GREY .. " here|r"
    if what and x.secsAll then t = t .. GREY .. ", |r" .. WHITE .. CP.Secs(x.secsAll) .. "|r" .. GREY .. " with " .. what .. "|r" end
    if x.secsEst then t = t .. GREY .. " (until you've timed it)|r" end
    add(GREY .. ((x.yield or 1) > 1 and "Time each: |r" or "Time: |r") .. t)
    L[#L].part = "time"
    if what and x.buyNet then
      local nm = (#x.made == 1) and ("the " .. (itemName(x.made[1]) or "part")) or "the parts"
      if x.gphBuy then add(GREY .. "   Buying " .. nm .. " instead: " .. CP.Secs(x.secs) .. ", +" .. C.Money(math.floor(x.buyNet)) .. " each|r")
      else add(GREY .. "   Buying " .. nm .. " leaves no profit|r") end
      L[#L].opt = true
    end
  end

  if Bt and x.out then
    local rec = Bt.Line(x.out)


    if rec and CP.State(x) ~= "go" then
      rec = rec:gsub("|cff40ff40", "|cff9d9d9d"):gsub(" Keep making it%.", "")
    end
    if rec then add(rec, function() if C.Batches.Open then C.Batches.Open(x.out) end end); L[#L].tip = "Your batches of this item (Ledger > Crafts)"; L[#L].part = "record" end


    local plx = x.plan
    local ll = planned and plx and not plx.unknown and plx.buyersDay and Bt.ListLine(x.out, plx.buyersDay / 24, plx.share)
    if ll then add(ll); L[#L].opt = true; L[#L].part = "duration" end
  end

  if x.recipe then
    CP.ChainLines(x.recipe, x, function(t, part) add(t); L[#L].part = part; L[#L].opt = true end,
      function(kind, ...) L[#L + 1] = { cols = { ... }, kind = kind, part = "chain", opt = true } end)
  end
  local pd = C.Discoveries and C.Discoveries.PerDay and x.out and C.Discoveries.PerDay(x.out)

  if pd and not planned then add(GREY .. (C.Discoveries.SellsText and C.Discoveries.SellsText(pd) or "") .. " at " .. homeTag() .. "|r"); L[#L].opt = true end
  return L
end
function CP.BlockText(x, name)
  local L = CP.BlockLines(x, name)
  if not L then return nil end
  local t = {}
  for _, l in ipairs(L) do
    if l.cols then
      local c = {}
      for _, v in ipairs(l.cols) do if v ~= "" then c[#c + 1] = v end end
      t[#t + 1] = table.concat(c, "  ")
    else t[#t + 1] = l.text end
  end
  return table.concat(t, "\n")
end





local box
local function where(p) return string.format("%s (%.1f, %.1f)", tostring(p.zone or C.MapName(p.map) or "?"), (p.x > 1 and p.x or p.x * 100), (p.y > 1 and p.y or p.y * 100)) end
function CP.BlueprintSources(r)
  local out = {}
  if r.trainer and C.RecipeTrainer then
    local t = C.RecipeTrainer(r.prof, r.l or 1)
    out[#out + 1] = { kind = "trainer", text = "Trainer: " .. (t and t.name or (r.prof .. " trainer")) .. (t and (GREY .. "  " .. where(t) .. "|r") or ""), point = t }
  end
  if r.src then

    local fac = (UnitFactionGroup and UnitFactionGroup("player") == "Horde") and "H" or "A"
    local mp = C.MerchantPrice and C.MerchantPrice(r.src)
    local v
    for _, npc in ipairs((C.Data.recipeVendors or {})[r.src] or {}) do
      local n = C.Data.recipeNPCs and C.Data.recipeNPCs[npc]
      if n and tostring(n[5]):find(fac, 1, true) then
        v = { name = n[1], map = n[2], x = n[3], y = n[4], zone = C.MapName(n[2]) }
        out[#out + 1] = { kind = "vendor", text = "Vendor: " .. (v.name or "?") .. (mp and ("  |cffffffff" .. C.Money(mp) .. "|r") or "") .. " " .. CP.Tag("vendor", true)
          .. GREY .. "\n    " .. where(v) .. "|r", point = v }
      end
    end
    if not v and C.RecipeVendor then
      v = C.RecipeVendor(r.src)
      if v and v.map then
        out[#out + 1] = { kind = "vendor", text = "Vendor: " .. (v.name or "?") .. (mp and ("  |cffffffff" .. C.Money(mp) .. "|r") or "") .. " " .. CP.Tag("vendor", true)
          .. GREY .. "\n    " .. where(v) .. "|r", point = v }
      end
    end
    local mi = C.MarketItem and C.MarketItem(r.src)
    local bb = C.Transport and C.Transport.NeutralItem and C.Transport.NeutralItem(r.src)
    if mi and mi.m and (mi.n or 0) > 0 then out[#out + 1] = { kind = "ah", text = "Auction house: |cffffffff" .. C.Money(mi.m) .. "|r " .. CP.Tag("home") } end
    if bb and bb.m and (bb.n or 0) > 0 then out[#out + 1] = { kind = "ah", text = "Auction house: |cffffffff" .. C.Money(bb.m) .. "|r " .. CP.Tag("bb") } end
    if not (v and v.map) then out[#out + 1] = { kind = "drop", text = "A drop or a quest reward (no vendor sells it)" } end
  end
  if #out == 0 then out[#out + 1] = { kind = "none", text = GREY .. "No source known yet.|r" } end
  return out
end
function CP.ShowBlueprint(r)
  if not r then return end
  if not box then
    box = CreateFrame("Frame", "KinaBlueprint", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box.kinaCP = true
    box:SetSize(380, 300); box:SetPoint("CENTER", 0, 60)
    box:SetFrameStrata("DIALOG"); box:SetToplevel(true); box:SetClampedToScreen(true)
    box:EnableMouse(true); box:SetMovable(true); box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", box.StartMoving); box:SetScript("OnDragStop", box.StopMovingOrSizing)
    if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then C.Skin.Frame(box, 20)
    elseif box.SetBackdrop then
      box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
      box:SetBackdropColor(0.04, 0.035, 0.03, 0.97); box:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
    end
    local x = CreateFrame("Button", nil, box, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(box, x) end
    box.title = C.Text(box, "OVERLAY", "GameFontNormal"); box.title:SetPoint("TOPLEFT", 16, -14); box.title:SetPoint("TOPRIGHT", -30, -14); box.title:SetJustifyH("LEFT")
    box.body = C.Text(box, "OVERLAY", "GameFontHighlightSmall"); box.body:SetPoint("TOPLEFT", 16, -36); box.body:SetPoint("TOPRIGHT", -16, -36)
    box.body:SetJustifyH("LEFT"); box.body:SetJustifyV("TOP"); if box.body.SetSpacing then box.body:SetSpacing(3) end
    box.go = CreateFrame("Button", nil, box, "UIPanelButtonTemplate"); box.go:SetSize(110, 22); box.go:SetPoint("BOTTOMLEFT", 14, 14); box.go:SetText("Start route")
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, box.go) end
    tinsert(UISpecialFrames, "KinaBlueprint")
  end
  box.title:SetText(GOLD .. "Blueprint: " .. (r.name or "?") .. "|r")
  local L = {}
  local mine = r.prof and C.MySkill and C.MySkill(r.prof)
  L[#L + 1] = GREY .. (r.prof or "") .. " " .. tostring(r.l or "?") .. (mine and (" · you have " .. mine) or "") .. "|r"
  L[#L + 1] = known(r) and (GREEN .. "You know it.|r") or (RED .. "You don't know it yet.|r")
  L[#L + 1] = " "

  local dest, plan, why
  for _, src in ipairs(CP.BlueprintSources(r)) do
    L[#L + 1] = src.text
    if src.point and src.point.map then
      local ok, p, w = false, nil, nil
      if C.Travel then ok, p, w = pcall(C.Travel.Plan, src.point.map, src.point.x, src.point.y, src.point.name or "the blueprint") end
      if ok and p then
        if not plan or p.secs < plan.secs then dest, plan = src, p end
      elseif not dest then dest, why = src, (ok and w) or nil end
    end
  end
  if dest then
    L[#L + 1] = " "
    if plan then
      L[#L + 1] = GOLD .. "Fastest way there: " .. (dest.point.name or "?") .. " · " .. C.Travel.Time(plan.secs) .. "|r"
      for i, st in ipairs(plan.steps) do L[#L + 1] = i .. ". " .. st.text end
      for _, n in ipairs(plan.notes) do L[#L + 1] = GREY .. "(" .. n .. ")|r" end
    elseif why then L[#L + 1] = GREY .. "Route: " .. tostring(why) .. "|r" end
  end
  box.body:SetText(table.concat(L, "\n"))
  box:SetHeight(math.max(160, (box.body:GetStringHeight() or 200) + 80))
  if dest then
    box.go:Show()
    box.go:SetScript("OnClick", function()
      C.RouteSteps(dest.point.map, dest.point.x, dest.point.y, (dest.point.name or "Blueprint") .. " (" .. (r.name or "") .. ")")
      box:Hide()
    end)
  else box.go:Hide() end
  box:Show()
end





local open, found, lastLook = false, nil, 0



local function named()

  local mine = open and C.settings and C.settings.profWindow
  for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame", type(mine) == "string" and mine or nil }) do
    local f = rawget(_G, n)
    if f and f.IsShown and f:IsShown() then return f end
  end
end
local texts
local recipes
local function clean(s)
  if type(s) ~= "string" then return nil end
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " ")
  s = s:gsub("%s*%(%d+%)%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return s
end
CP.Clean = clean
local function hits(f)
  local all = {}
  texts(f, all, 0)
  local names, n = recipes(), 0
  for _, fs in ipairs(all) do local t = clean(fs:GetText()); if t and names[t] then n = n + 1 end end
  return n
end
local function profFrame()
  local f = named()
  if f then return f end
  if not open then return nil end
  if found and found:IsShown() then return found end
  found = nil
  local t = GetTime and GetTime() or 0
  if t - lastLook < 2 then return nil end
  lastLook = t
  local best, bestN = nil, 2
  for _, c in ipairs({ UIParent:GetChildren() }) do
    if c.IsShown and c:IsShown() and not c.kinaCP and not (c.GetName and tostring(c:GetName() or ""):find("^Kina")) then
      local ok, n = pcall(hits, c)
      if ok and n > bestN then best, bestN = c, n end
    end
  end
  found = best
  local nm = found and found.GetName and found:GetName()

  local ah = C.AHWindow and C.AHWindow()
  if type(nm) == "string" and nm ~= "" and C.settings and open and not C.ahOpen and found ~= ah then C.settings.profWindow = nm end
  return found
end
CP.Frame = profFrame
function CP.ProfOpen() return open end
local ev = CreateFrame("Frame")
ev.kinaCP = true
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "CRAFT_SHOW", "CRAFT_CLOSE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  open = not e:find("CLOSE")
  found, lastLook = nil, 0
end)

local byName, byNameAt

local outCat, outMap
function CP.OutNames()
  local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
  if outCat == cat and outMap then return outMap end
  local m, pending = {}, false
  for _, r in pairs(cat) do
    if type(r) == "table" and r.out and r.reagents then
      local nm = itemName(r.out)
      if nm then m[nm] = m[nm] or {}; table.insert(m[nm], r) else pending = true end
    end
  end

  if not pending then outCat = cat end
  outMap = m
  return m
end
recipes = function()
  local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
  if byName and byNameAt == cat then return byName end
  byName, byNameAt = {}, cat
  for spell, r in pairs(cat) do
    if type(r) == "table" and r.name and r.out and r.reagents then byName[r.name] = r; r.spell = r.spell or spell end
  end
  return byName
end


texts = function(f, out, depth)
  if depth > 12 or not (f and f.IsVisible and f:IsVisible()) then return end
  if f.GetRegions then
    for _, r in ipairs({ f:GetRegions() }) do
      if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() then out[#out + 1] = r end
    end
  end
  if f.GetChildren then
    for _, c in ipairs({ f:GetChildren() }) do
      if not c.kinaCP then texts(c, out, depth + 1) end
    end
  end
end

CP.Texts = function(f, out, depth) return texts(f, out, depth) end

local pool, used = {}, 0







local function rowEdges(row, rr, nameFS, nameEnd)
  local regs = {}
  local function take(rg)
    if rg == nameFS or rg.kinaTag or not (rg.IsShown and rg:IsShown()) or not rg.GetLeft then return end
    local l, r = rg:GetLeft(), rg:GetRight()
    local w = (rg.GetWidth and rg:GetWidth()) or 0
    if not (l and r) or w <= 0 or w > 70 then return end
    local isText = rg.GetObjectType and rg:GetObjectType() == "FontString"
    if isText and (rg:GetText() or "") == "" then return end
    regs[#regs + 1] = { l = l, r = r, text = isText }
  end
  if row.GetRegions then for _, rg in ipairs({ row:GetRegions() }) do take(rg) end end
  if row.GetChildren then for _, ch in ipairs({ row:GetChildren() }) do
    if not ch.kinaTag then
      take(ch)
      if ch.GetRegions then for _, rg in ipairs({ ch:GetRegions() }) do take(rg) end end
    end
  end end
  table.sort(regs, function(x, y) return x.l < y.l end)
  for _, g in ipairs(regs) do
    if g.text and g.l >= nameEnd - 4 and g.l <= nameEnd + 16 then nameEnd = math.max(nameEnd, g.r); g.name = true end
  end
  local minL
  for _, g in ipairs(regs) do
    if not g.name and g.l > nameEnd + 4 and g.r >= rr - 90 and (not minL or g.l < minL) then minL = g.l end
  end
  return nameEnd, minL
end

local function tiny(txt) return (txt:gsub("(%d+g) %d+s", "%1"):gsub("(%d+s) %d+c", "%1")) end
CP._rowEdges, CP._tiny = rowEdges, tiny
local function label(anchorTo, point, rel, dx, dy, text, justify, click, width, own, trunc)
  local tip = CP.nextTip; CP.nextTip = nil
  used = used + 1
  local fs = pool[used]
  if not fs then
    local holder = CreateFrame("Frame", nil, UIParent)
    holder.kinaCP = true
    holder:SetSize(1, 1)
    fs = C.Text(holder, "OVERLAY", "GameFontHighlightSmall")
    fs.holder = holder
    pool[used] = fs
  end
  local h = fs.holder
  if fs.bg then fs.bg:Hide() end
  local top = profFrame()




  if own and own.GetFrameLevel and own.GetFrameStrata then



    h:SetParent(own)
    h:SetFrameStrata(own:GetFrameStrata() or "MEDIUM")
    h:SetFrameLevel(math.min(9000, (own:GetFrameLevel() or 1) + 5))
  elseif top then
    h:SetParent(top)
    local order = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
    local cur = top:GetFrameStrata() or "MEDIUM"
    local up = "DIALOG"
    for i, n in ipairs(order) do if n == cur then up = order[math.min(i + 1, #order - 1)] end end
    h:SetFrameStrata(up)
    h:SetFrameLevel(math.min(9000, (top:GetFrameLevel() or 1) + 100))
  end
  h:Show()
  fs:ClearAllPoints()
  fs:SetPoint(point, anchorTo, rel, dx, dy)
  fs:SetJustifyH(justify or "LEFT")

  if width and width > 40 then
    fs:SetWidth(width)

    if fs.SetWordWrap then fs:SetWordWrap(not trunc) end
  else
    fs:SetWidth(0)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
  end
  fs:SetText(text)
  fs:Show()

  if click then
    if not fs.btn then
      fs.btn = CreateFrame("Button", nil, h)
      fs.btn.kinaCP = true
      fs.btn:SetScript("OnEnter", function(b) if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:SetText(b.tip or "Where to get the blueprint"); GameTooltip:Show() end end)
      fs.btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    fs.btn:ClearAllPoints(); fs.btn:SetAllPoints(fs); fs.btn:SetFrameLevel(h:GetFrameLevel() + 2)
    fs.btn:SetScript("OnClick", click); fs.btn.tip = tip; fs.btn:Show()
  elseif fs.btn then fs.btn:Hide() end
  return fs
end
function CP.Shown() local n = 0; for i = 1, used do if pool[i] and pool[i]:IsShown() then n = n + 1 end end; return n end





local area
local BOTTOM_ROOM = 86
local function blockArea(top, anchor, width)
  if not area then
    local sf = CreateFrame("ScrollFrame", nil, UIParent)
    sf.kinaCP = true
    local body = CreateFrame("Frame", nil, sf); body.kinaCP = true
    body:SetSize(1, 1); sf:SetScrollChild(body)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, d)
      local mx = self.maxScroll or 0
      if mx <= 0 then return end
      local v = math.max(0, math.min(mx, (self:GetVerticalScroll() or 0) - d * 28))
      self:SetVerticalScroll(v)
      if self.bar then self.bar:SetValue(v) end
    end)
    area = { sf = sf, body = body }
  end
  local sf, body = area.sf, area.body
  sf:SetParent(top)
  local order = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
  local cur = top:GetFrameStrata() or "MEDIUM"
  local up = "DIALOG"
  for i, n in ipairs(order) do if n == cur then up = order[math.min(i + 1, #order - 1)] end end
  sf:SetFrameStrata(up); sf:SetFrameLevel(math.min(8900, (top:GetFrameLevel() or 1) + 90))
  body:SetFrameStrata(up); body:SetFrameLevel(math.min(8900, (top:GetFrameLevel() or 1) + 91))
  sf:ClearAllPoints()
  sf:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
  sf:SetPoint("BOTTOM", top, "BOTTOM", 0, BOTTOM_ROOM)
  sf:SetWidth(math.max(120, width or 300))
  body:SetWidth(math.max(120, width or 300))
  if not area.bar and C.Skin and C.Skin.Scrollbar then
    area.bar = C.Skin.Scrollbar(sf, function(v) sf:SetVerticalScroll(v) end)
    sf.bar = area.bar
  end
  if area.bar then
    area.bar:ClearAllPoints()
    area.bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 2, -4); area.bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 2, 4)
    if area.bar.SetFrameStrata then area.bar:SetFrameStrata(up) end
  end
  sf:Show(); body:Show()
  return body, sf
end

local function fitArea(last, recipe)
  if not area then return end
  local sf, body = area.sf, area.body
  local tp, bt = body:GetTop(), last and last.GetBottom and last:GetBottom()
  local content = (tp and bt) and (tp - bt + 8) or 0
  body:SetHeight(math.max(1, content))
  local room = sf:GetHeight() or 0
  local mx = math.max(0, math.floor(content - room + 0.5))
  sf.maxScroll = mx
  if area.recipe ~= recipe then area.recipe = recipe; sf:SetVerticalScroll(0) end
  if (sf:GetVerticalScroll() or 0) > mx then sf:SetVerticalScroll(mx) end
  if area.bar then
    if mx > 0 then
      area.bar:SetMinMaxValues(0, mx); area.bar:SetValue(sf:GetVerticalScroll() or 0); area.bar:Show()
    else area.bar:Hide() end
  end
  CP.lastRoom = { room = room, need = content, scroll = mx }
end
local function hideArea() if area then area.sf:Hide() end end
CP._area = function() return area end
CP._fitArea = fitArea
local function hideRest(from)
  for i = from + 1, #pool do pool[i]:Hide(); pool[i].holder:Hide() end
end


function CP.LineShort(x)
  local v = x and x.verdict
  if not v then return noVerdict(x, true) end
  if v.kind == "buy" then return CP.BuyAsLoss(x, true) end
  local pt = planTag(x); if pt then return pt end
  if x.stale then return AMBER .. "~+" .. cm(x, v.net) .. "|r" end
  return GREEN .. (v.where == "old" and "~+" or "+") .. cm(x, v.net) .. "|r"
end


function CP.Graph(id, cost)
  if not id then return end


  if not C.PriceHist then
    C.Print("The price graph needs WoW fully closed and reopened once (a /reload doesn't load Kina's new files).")
    return
  end
  local ok, err = pcall(C.PriceHist.Show, id, { anchor = profFrame(), cost = cost, fromCP = true })
  if not ok then C.Print("The price graph hit an error: " .. tostring(err)) end
end

local hitPool, hitUsed = {}, 0
local function hitOver(target, fn)
  if not (target and target.GetLeft and target:GetLeft()) then return end
  hitUsed = hitUsed + 1
  local b = hitPool[hitUsed]
  if not b then
    b = CreateFrame("Button", nil, UIParent)
    b.kinaCP = true
    if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp") end
    b:SetScript("OnEnter", function(self) if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(GRAPH_TIP); GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    hitPool[hitUsed] = b
  end
  local top = profFrame()
  if top then
    b:SetParent(top)
    local order = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
    local cur, up = top:GetFrameStrata() or "MEDIUM", "DIALOG"
    for i, n in ipairs(order) do if n == cur then up = order[math.min(i + 1, #order - 1)] end end
    b:SetFrameStrata(up)
  end
  b:ClearAllPoints()
  b:SetAllPoints(target)
  b:SetScript("OnClick", fn)
  b:Show()
end
local function hitsDone() for i = hitUsed + 1, #hitPool do hitPool[i]:Hide() end end
CP.HitsShown = function() local n = 0; for i = 1, #hitPool do if hitPool[i]:IsShown() then n = n + 1 end end; return n end



CP.STATIONS = { "Anvil", "Forge", "Cooking Fire", "Moonwell", "Altar", "Workbench" }
function CP.StationOf(all, r)
  local found
  for _, fs in ipairs(all or {}) do
    local t = clean(fs:GetText())
    if t and t:find("^Requires:") then
      found = false
      for _, s in ipairs(CP.STATIONS) do if t:find(s, 1, true) then found = s; break end end
      break
    end
  end
  if found ~= nil and r and C.db then
    C.db.recipeStation = C.db.recipeStation or {}
    C.db.recipeStation[r.spell or r.out or 0] = found
  end
  if found == nil and r and C.db and C.db.recipeStation then found = C.db.recipeStation[r.spell or r.out or 0] end
  return found
end
local function ago(t)
  local s = math.max(0, (C.Now and C.Now() or time()) - t)
  if s < 3600 then return math.floor(s / 60) .. "m ago" end
  if s < 86400 then return math.floor(s / 3600) .. "h ago" end
  return math.floor(s / 86400) .. "d ago"
end
function CP.ScanAges()
  local t = T()
  if not t then return nil end
  local ht, hwho; if t.Home then ht, hwho = t.Home() end
  local parts = {}
  parts[#parts + 1] = ht and (t.HomeShort() == "OG" and "Horde AH " or "Alliance AH ") .. ago(ht) .. (hwho and (" (" .. hwho .. ")") or "") or "Alliance AH: no scan yet"
  local _, bt; if t.Neutral then _, bt = t.Neutral() end
  if bt then
    local note = ""
    if not (t.SellNeutral and t.SellNeutral()) then note = ", not used for selling"
    elseif not t.NeutralFresh() then note = ", too old to count" end
    parts[#parts + 1] = "Booty Bay " .. ago(bt) .. note
  else parts[#parts + 1] = "Booty Bay: no scan" end
  return GREY .. "Scans: " .. table.concat(parts, " · ") .. "|r"
end


local BLIZZ = { "^TradeSkill", "^Professions", "^Craft", "^ProfessionsFrame", "^GameTooltip", "^DropDownList", "^UIDropDown", "^Kina" }
local function blizz(name)
  for _, p in ipairs(BLIZZ) do if name:find(p) then return true end end
  return false
end
local addonTitles
local function addonFor(name)
  if not addonTitles then
    addonTitles = {}
    local n = (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns()) or (GetNumAddOns and GetNumAddOns()) or 0
    for i = 1, n do
      local folder, title = (C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo)(i)
      if folder then addonTitles[#addonTitles + 1] = { key = folder:lower():gsub("[^%w]", ""), name = folder } end
    end
    table.sort(addonTitles, function(a, b) return #a.key > #b.key end)
  end
  local k = name:lower():gsub("[^%w]", "")
  for _, a in ipairs(addonTitles) do if #a.key >= 3 and k:find(a.key, 1, true) == 1 then return a.name end end
  return name:match("^([%a]+)") or name
end
local function hasText(f, depth)
  if depth > 6 then return false end
  if f.GetRegions then for _, r in ipairs({ f:GetRegions() }) do
    if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() and (r:GetText() or "") ~= "" then return true end
  end end
  if f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do if c.IsVisible and c:IsVisible() and hasText(c, depth + 1) then return true end end end
  return false
end
local foreignCache, foreignAt, foreignFor = {}, -99, nil
function CP.Foreign(top)
  local now = GetTime and GetTime() or 0
  if foreignFor == top and now - foreignAt < 5 then return foreignCache end
  foreignFor, foreignAt = top, now
  local found, list = {}, {}


  local function usable(f)
    if not f or (f.IsForbidden and f:IsForbidden()) then return false end
    local ok, vis = pcall(f.IsVisible, f)
    return ok and vis
  end
  local function walk(f, depth)
    if depth > 8 or not usable(f) or f.kinaCP then return end
    local name = f.GetName and f:GetName()
    if name and not blizz(name) and hasText(f, 0) then
      local a = addonFor(name)
      if a and not found[a] then found[a] = true; list[#list + 1] = a end
      return
    end
    if f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do walk(c, depth + 1) end end
  end
  if top then pcall(walk, top, 0) end

  if top and UIParent and UIParent.GetChildren then
    for _, c in ipairs({ UIParent:GetChildren() }) do
      pcall(function()
      if usable(c) and not c.kinaCP and c.GetPoint and c.GetName and c:GetName() and not blizz(c:GetName()) then
        local _, rel = c:GetPoint(1)
        local p = rel
        local d = 0
        while p and d < 10 do if p == top then break end; p = p.GetParent and p:GetParent(); d = d + 1 end
        if p == top and hasText(c, 0) then
          local a = addonFor(c:GetName())
          if a and not found[a] then found[a] = true; list[#list + 1] = a end
        end
      end
      end)
    end
  end
  table.sort(list)
  foreignCache = list
  return list
end





local timeBox
local function hideCraftTime() if timeBox then timeBox:Hide() end end
CP.HideCraftTime = hideCraftTime
function CP.CraftTimeBox() return timeBox end
local function recipeIcon()
  for _, n in ipairs({ "TradeSkillSkillIcon", "CraftIcon" }) do
    local b = rawget(_G, n)
    if b and b.IsVisible and b:IsVisible() then return b end
  end
end
CP.RecipeIcon = recipeIcon
local function showCraftTime(top, r, x)
  local icon = recipeIcon()
  local secs, est = CP.CraftSecs(r)
  if not (icon and secs and secs > 0) then hideCraftTime(); return end
  if not timeBox then
    local f = CreateFrame("Frame", nil, top)
    f.kinaCP = true
    f:SetSize(110, 40)
    local w = f:CreateTexture(nil, "OVERLAY"); w:SetSize(16, 16); w:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    w:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local big = C.Text(f, "OVERLAY", "GameFontNormalLarge")
    local fnt, _, fl = big:GetFont(); if fnt then big:SetFont(fnt, 18, fl) end
    big:SetTextColor(1, 0.82, 0); big:SetShadowOffset(1, -1)
    local small = C.Text(f, "OVERLAY", "GameFontDisableSmall")
    small:SetTextColor(0.75, 0.71, 0.63)
    big:SetPoint("TOP", f, "TOP", 10, 0); w:SetPoint("RIGHT", big, "LEFT", -5, 0)
    small:SetPoint("TOP", big, "BOTTOM", -10, -1)
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("One craft: " .. CP.Secs(self.secs), 1, 0.82, 0)
      GameTooltip:AddLine(self.est and "From the recipe's cast time until you've timed two of your own crafts." or "Timed from your own crafts.", 0.8, 0.8, 0.8, true)
      if (self.can or 0) > 1 then GameTooltip:AddLine("Create All (" .. self.can .. "): about " .. CP.Secs(self.secs * self.can), 1, 1, 1) end
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.big, f.small, f.watch = big, small, w
    timeBox = f
  end
  local f = timeBox
  f:SetParent(top)
  local order = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
  local cur, up = top:GetFrameStrata() or "MEDIUM", "DIALOG"
  for i, n in ipairs(order) do if n == cur then up = order[math.min(i + 1, #order - 1)] end end
  f:SetFrameStrata(up); f:SetFrameLevel(math.min(9000, (top:GetFrameLevel() or 1) + 100))
  f:ClearAllPoints(); f:SetPoint("TOP", icon, "BOTTOM", 0, -4)
  f.secs, f.est = secs, est

  local can
  for _, rg in ipairs(x and x.reagents or {}) do
    local have = (GetItemCount and GetItemCount(rg.id)) or 0
    local n = math.floor(have / math.max(1, rg.qty or 1))
    if not can or n < can then can = n end
  end
  f.can = can
  f.big:SetText(CP.Secs(secs))
  f.small:SetText("per craft")
  f:Show()
end


CP.parts = {}
function CP.Draw()
  used = 0
  hitUsed = 0
  hideCraftTime()
  local top = CP.On() and profFrame()
  local drewBlock = false
  if not top then hideRest(0); hideArea(); hitsDone(); if CP.TourButton then CP.TourButton(nil) end; if CP.PlanButton then CP.PlanButton(nil) end; if CP.ToggleButton then CP.ToggleButton(nil) end; return end


  if CP.ToggleButton then CP.ToggleButton(top) end
  if C.settings and C.settings.cpHidden then hideRest(0); hideArea(); hitsDone(); if CP.TourButton then CP.TourButton(nil) end; if CP.PlanButton then CP.PlanButton(nil) end; return end
  local parts = {}
  CP.parts = parts
  parts.window = top
  if CP.TourButton then CP.TourButton(top) end
  local names = recipes()
  local all = {}
  texts(top, all, 0)




  local function fsTop(fs) return (fs.GetTop and fs:GetTop()) or 0 end
  local function fsLeft(fs) return (fs.GetLeft and fs:GetLeft()) or 0 end
  local reagentFS, reagentNames = {}, {}
  for _, fs in ipairs(all) do
    local t = clean(fs:GetText())
    local nm = t and t:match("^%d+/%d+%s+(.+)$")
    if not nm and t and t:match("^%d+/%d+$") then

      local best, bd
      for _, o in ipairs(all) do
        local ot = o ~= fs and clean(o:GetText())
        if ot and ot ~= "" and not ot:match("^%d") and math.abs(fsTop(o) - fsTop(fs)) < 8 and fsLeft(o) > fsLeft(fs) then
          local d = fsLeft(o) - fsLeft(fs)
          if d < 220 and (not bd or d < bd) then best, bd = o, d end
        end
      end
      if best then nm = clean(best:GetText()); fs = best end
    end
    if nm then reagentFS[#reagentFS + 1] = { fs = fs, name = nm }; reagentNames[nm] = true end
  end
  local matches = {}
  for _, fs in ipairs(all) do
    local t = clean(fs:GetText())
    local r = t and names[t]
    if r then matches[#matches + 1] = { fs = fs, r = r } end
  end
  local sel, selFS
  if #reagentFS > 0 then

    local bestScore = 0
    for _, m in ipairs(matches) do
      local want, hit = 0, 0
      for id in pairs(m.r.reagents or {}) do
        want = want + 1
        local nm = itemName(id)
        if nm and reagentNames[nm] then hit = hit + 1 end
      end
      if want > 0 and hit == want and hit == #reagentFS then

        local rTop = fsTop(reagentFS[1].fs)
        for _, rr in ipairs(reagentFS) do if fsTop(rr.fs) > rTop then rTop = fsTop(rr.fs) end end
        local gap = fsTop(m.fs) - rTop


        local rLeft = fsLeft(reagentFS[1].fs)
        for _, rr in ipairs(reagentFS) do if fsLeft(rr.fs) < rLeft then rLeft = fsLeft(rr.fs) end end
        local score = (gap > 0 and fsLeft(m.fs) >= rLeft - 120) and (10000 - gap) or 0
        if score > bestScore then sel, selFS, bestScore = m.r, m.fs, score end
      end
    end
  end



  if not sel and #reagentFS > 0 then
    local rTop, rLeft = fsTop(reagentFS[1].fs), fsLeft(reagentFS[1].fs)
    for _, rr in ipairs(reagentFS) do rTop = math.max(rTop, fsTop(rr.fs)); rLeft = math.min(rLeft, fsLeft(rr.fs)) end
    local byOutName = CP.OutNames()
    local bestGap
    for _, fs in ipairs(all) do
      local t = clean(fs:GetText())
      local list = t and byOutName[t]
      local gap = list and (fsTop(fs) - rTop)
      if list and gap > 0 and fsLeft(fs) >= rLeft - 120 and (not bestGap or gap < bestGap) then
        for _, r in ipairs(list) do
          local want, hit = 0, 0
          for id in pairs(r.reagents or {}) do
            want = want + 1
            local nm = itemName(id)
            if nm and reagentNames[nm] then hit = hit + 1 end
          end
          if want > 0 and hit == want and hit == #reagentFS then sel, selFS, bestGap = r, fs, gap; break end
        end
      end
    end
  end
  if not sel then

    local big, bigSize, smaller = nil, 0, false
    for _, m in ipairs(matches) do
      local _, size = m.fs:GetFont()
      if (size or 0) > bigSize then big, bigSize = m, size or 0 end
    end
    for _, m in ipairs(matches) do local _, size = m.fs:GetFont(); if (size or 0) < bigSize - 0.5 then smaller = true end end
    if big and (smaller or #matches == 1) then sel, selFS = big.r, big.fs end
  end
  local split = math.huge
  if selFS then
    split = fsLeft(selFS) - 8
    for _, rr in ipairs(reagentFS) do split = math.min(split, fsLeft(rr.fs) - 8) end
  end
  if CP.PlanButton then
    local over; for _, rr in ipairs(reagentFS) do over = math.max(over or 0, fsTop(rr.fs)) end

    local left = split + 8
    for _, fs in ipairs(all) do local l = fsLeft(fs); if l >= split - 60 and l < left then left = l end end
    CP.PlanButton(top, sel, selFS, { all = all, left = left, over = over })
  end
  CP.last = { recipe = sel, sel = sel and sel.name, reagents = #reagentFS, matches = #matches, split = split, texts = #all }

  CP.shownIds = {}
  for _, m in ipairs(matches) do
    if m.r and m.r.out then
      CP.shownIds[m.r.out] = true
      for rid in pairs(m.r.reagents or {}) do CP.shownIds[rid] = true end
    end
  end
  for _, m in ipairs(matches) do
    local left = m.fs:GetLeft() or 0
    if m.fs ~= selFS and left < split then
      local x = CP.Recipe(m.r)

      local txt = CP.LineText(x)
      if txt then txt = CP.LOGO_S .. txt end
      if txt then
        local row = m.fs:GetParent()
        local rr = row and row.GetRight and row:GetRight()
        if rr and rr < split + 40 then
          local tag = label(row, "RIGHT", "RIGHT", -6, 0, txt, "RIGHT", nil, nil, row)
          tag.kinaTag = true
          local nameEnd, ol = rowEdges(row, rr, m.fs, left + (m.fs.GetStringWidth and m.fs:GetStringWidth() or 0))
          nameEnd = math.min(nameEnd, rr)
          local edge = rr - 6
          if ol and ol < rr - 2 then
            edge = ol - 4
            tag:ClearAllPoints(); tag:SetPoint("RIGHT", row, "RIGHT", edge - rr, 0)
          end


          local function fitsNow() return nameEnd + (tag.GetStringWidth and tag:GetStringWidth() or 0) + 8 <= edge end
          if not fitsNow() then tag:SetText(CP.LOGO_S .. CP.LineShort(x)) end
          if not fitsNow() then tag:SetText(CP.LOGO_S .. tiny(CP.LineShort(x))) end
          if not fitsNow() then tag:SetText(tiny(CP.LineShort(x))) end


          if not fitsNow() then
            tag:SetText(CP.LOGO_S .. CP.LineShort(x))
            local h = tag.holder
            if h and h.CreateTexture then
              if not tag.bg then
                tag.bg = h:CreateTexture(nil, "BACKGROUND")
                if tag.bg.SetColorTexture then tag.bg:SetColorTexture(0.06, 0.05, 0.04, 0.96) end
              end
              tag.bg:ClearAllPoints()
              tag.bg:SetPoint("TOPLEFT", tag, "TOPLEFT", -4, 3)
              tag.bg:SetPoint("BOTTOMRIGHT", tag, "BOTTOMRIGHT", 3, -3)
              tag.bg:Show()
            end
          end

          local kind = (x and x.verdict and x.verdict.kind) or "none"
          if row.IsVisible and row:IsVisible() and not parts["list_" .. kind] then parts["list_" .. kind] = row end
          if row.IsVisible and row:IsVisible() and not parts.list then parts.list = row end
        else
          label(m.fs, "LEFT", "RIGHT", 6, 0, txt, nil, nil, nil, m.fs.GetParent and m.fs:GetParent())
        end
      end
    end
  end

  if sel then
    local x = CP.Recipe(sel)
    if x then
      x.out = sel.out
      pcall(showCraftTime, top, sel, x)
      local lowest



      local winRight = ((top.GetRight and top:GetRight()) or 1e9) - 12
      local twoCol = false
      for a = 1, #reagentFS do for b = a + 1, #reagentFS do
        if math.abs(fsTop(reagentFS[a].fs) - fsTop(reagentFS[b].fs)) < 12 then twoCol = true end
      end end
      local placed, fits = {}, not twoCol
      for _, rg in ipairs(x.reagents) do
        local nm = itemName(rg.id)
        if nm then
          local hit
          for _, rr in ipairs(reagentFS) do if rr.name == nm then hit = rr.fs; break end end
          if not hit then
            for _, fs in ipairs(all) do
              local t = clean(fs:GetText())
              if t and fs ~= selFS and (fs:GetLeft() or 0) >= split and t == nm then hit = fs; break end
            end
          end
          if hit then
            if fits then
              local txt = rg.price and ((rg.qty > 1 and (rg.qty .. " × ") or "") .. "|cffffffff" .. C.Money(rg.price) .. "|r " .. CP.Tag(rg.where, true)) or (GREY .. "never listed|r")
              local rid = rg.id
              CP.nextTip = GRAPH_TIP
              local tag = label(hit, "LEFT", "RIGHT", 10, 0, txt, nil, function() CP.Graph(rid) end)
              placed[#placed + 1] = tag
              if not parts.reagTag then parts.reagTag, parts.reag = tag, hit end
              local tr = tag.GetRight and tag:GetRight()
              if not tr and tag.GetLeft and tag:GetLeft() and tag.GetStringWidth then tr = tag:GetLeft() + tag:GetStringWidth() end
              if tr and tr > winRight then fits = false end
            end
            do local rid = rg.id; hitOver(hit, function() CP.Graph(rid) end) end
            local row = hit:GetParent() or hit
            local b = row.GetBottom and row:GetBottom()
            if b and (not lowest or b < (lowest:GetBottom() or 0)) then lowest = row end
          end
        end
      end
      if not fits then for _, t in ipairs(placed) do t:SetText(""); t:Hide(); t.holder:Hide(); if t.btn then t.btn:Hide() end end; parts.reagTag = nil end
      parts.title = selFS

      do local out, cost = sel.out, x.cost; hitOver(selFS, function() CP.Graph(out, cost) end) end
      local anchor = lowest or selFS
      x.station = CP.StationOf(all, sel)
      local lines = CP.BlockLines(x, sel.name, not fits) or {}

      local ages = CP.ScanAges()
      if ages then lines[#lines + 1] = { text = ages, opt = true } end


      local foreign = CP.Foreign(top)
      if #foreign > 0 then lines[#lines + 1] = { text = "|cffff8040Also writing on this window: " .. table.concat(foreign, ", ") .. "|r" } end
      local width = (top.GetRight and top:GetRight() and anchor.GetLeft and anchor:GetLeft()) and (top:GetRight() - anchor:GetLeft() - 18) or nil

      if width then width = width - 14 end
      local body = blockArea(top, anchor, width)

      local COL = { money = { 0, 150, 158, 240 }, reag = { 0, 250, 258 } }
      local prev
      for i, l in ipairs(lines) do
        local dy = (i == 1) and -10 or -2
        if l.cols then
          local sp = prev and label(prev, "TOPLEFT", "BOTTOMLEFT", 0, dy, " ", nil, nil, nil, body) or label(body, "TOPLEFT", "TOPLEFT", 0, dy, " ", nil, nil, nil, body)
          if l.part then parts[l.part] = sp; parts[l.part .. "W"] = sp end
          local c = COL[l.kind] or COL.money
          if l.kind == "chain" then

            local R = math.max(250, width or 300)
            local at = { R - 146, R - 110, R - 46, R }
            label(sp, "TOPLEFT", "TOPLEFT", 0, 0, l.cols[1], nil, nil, R - 146 - 62, body, true)
            for k = 1, 4 do if (l.cols[k + 1] or "") ~= "" then label(sp, "TOPRIGHT", "TOPLEFT", at[k], 0, l.cols[k + 1], "RIGHT", nil, nil, body) end end
          else
          if l.cols[1] ~= "" then
            local nameClick = not l.priceOnly and l.click or nil
            CP.nextTip = nameClick and l.tip or nil
            label(sp, "TOPLEFT", "TOPLEFT", c[1], 0, l.cols[1], nil, nameClick, l.kind == "reag" and (c[2] - 70) or nil, body, true)
          end

          if l.cols[2] ~= "" then CP.nextTip = l.click and l.tip or nil; label(sp, "TOPRIGHT", "TOPLEFT", c[2], 0, l.cols[2], "RIGHT", l.click, nil, body) end
          if l.cols[3] ~= "" then label(sp, "TOPLEFT", "TOPLEFT", c[3], 0, l.cols[3], nil, nil, nil, body) end
          if c[4] and l.cols[4] ~= "" then label(sp, "TOPLEFT", "TOPLEFT", c[4], 0, l.cols[4], nil, nil, nil, body) end
          end
          if l.part then parts[l.part .. "2"] = pool[used] end
          prev = sp
        elseif prev then CP.nextTip = l.tip; prev = label(prev, "TOPLEFT", "BOTTOMLEFT", 0, dy, l.text, nil, l.click, width, body)
        else CP.nextTip = l.tip; prev = label(body, "TOPLEFT", "TOPLEFT", 0, dy, l.text, nil, l.click, width, body) end
        if l.part and not l.cols then parts[l.part] = prev end
        if i == 1 then parts.blockFirst = prev end
        parts.blockLast = prev
      end
      fitArea(parts.blockLast, sel and (sel.out or sel.name)); drewBlock = true
    end
  end
  hideRest(used)
  if not drewBlock then hideArea() end
  hitsDone()


  local w = {}
  for _, m in ipairs(matches) do w[#w + 1] = m.fs end
  for _, rr in ipairs(reagentFS) do w[#w + 1] = rr.fs end
  if selFS then w[#w + 1] = selFS end
  CP.watch = w
end

local sigBuf = {}
function CP.Sig()
  local w = CP.watch
  if not w then return "" end
  for i = 1, #w do
    local fs = w[i]
    sigBuf[i] = (fs.IsVisible and fs:IsVisible() and fs:GetText()) or "-"
  end
  for i = #w + 1, #sigBuf do sigBuf[i] = nil end
  return table.concat(sigBuf, "\31")
end


function CP.Check()
  local f = profFrame()
  if not CP.On() then C.Print("Prices on profession windows is off (Settings)."); return end
  if not f then
    C.Print("craftcheck: no profession window found (open one first). Named windows: "
      .. tostring(rawget(_G, "ProfessionsFrame") ~= nil) .. "/" .. tostring(rawget(_G, "TradeSkillFrame") ~= nil) .. "/" .. tostring(rawget(_G, "CraftFrame") ~= nil)
      .. ", trade skill open: " .. tostring(open))
    return
  end
  local all = {}
  texts(f, all, 0)
  local names, n, nm, big = recipes(), 0, nil, 0
  for _, fs in ipairs(all) do
    local t = clean(fs:GetText())
    if t and names[t] then
      n = n + 1
      local _, size = fs:GetFont()
      if (size or 0) > big then nm, big = t, size or 0 end
    end
  end
  local cnt = 0; for _ in pairs(names) do cnt = cnt + 1 end
  C.Print(string.format("craftcheck: window %s, %d texts on it, %d recipe names matched (of %d known; selected: %s), %d labels shown.",
    tostring(f.GetName and f:GetName() or "unnamed"), #all, n, cnt, tostring(nm), CP.Shown()))
  local ok, err = pcall(CP.Draw)
  if not ok then C.Print("craftcheck error: " .. tostring(err)) end
  local l = CP.last or {}
  C.Print(string.format("craftcheck: reagent lines %s, selected recipe %s, list column ends at %s, labels shown %d.",
    tostring(l.reagents), tostring(l.sel), l.split and l.split < 1e9 and string.format("%.0f", l.split) or "-", CP.Shown()))
end




local drv = CreateFrame("Frame")
drv.kinaCP = true
local acc = 0
C.GuardScript(drv, "OnUpdate", "CraftPrices:1982", function(_, el)
  acc = acc + (el or 0)
  if not C.ready then return end
  local open = profFrame()
  if open and acc < 0.5 and CP.Sig() == CP.lastSig then return end
  acc = 0
  if open then
    local ok, err = pcall(CP.Draw)

    CP.lastSig = CP.Sig()
    if not ok and not CP.saidErr then CP.saidErr = true; C.Print("profession prices hit an error (type /kina craftcheck and send it to the developer): " .. tostring(err)) end
  elseif used > 0 or (pool[1] and pool[1]:IsShown()) then
    hideRest(0); used = 0; hitUsed = 0; hitsDone()

    if CP.TourButton then pcall(CP.TourButton, nil) end
    if CP.PlanButton then pcall(CP.PlanButton, nil) end

    if C.PriceHist and C.PriceHist.FromCP and C.PriceHist.FromCP() then C.PriceHist.Hide() end
  end
end)
