-- Kina 2.1.14: Kina Discoveries (Taylor, Dec 4): multi-step farms the weekly discovery script
-- works out (vendor arbitrage, the two auction houses, crafting chains, mining loops ...).
-- The script writes C.Data.discoveries (DiscoveriesData.lua) into Taylor's own Kina first;
-- every one ships publicly in the next release unless he holds it back (private = true).
--   { id, name, where, lvl, gph (copper), unit ("an hour" | "a trip" | ...), est (true until
--     measured), private, needs = { level = n, prof = { Mining = 230 } }, found (time),
--     steps = { { text, map, x, y }, ... } }
local _, C = ...
local D = {}
C.Discoveries = D

-- 2.1.14: plus the ones your own Kina finds in your own scans (vendor flips, your crafts), the same
-- tests the weekly run uses, so a fresh scan can turn one up the minute it appears
D.LIVE_MIN = 5000            -- 50s a trip or batch
local live, liveAt
local function name(id) local r = C.Item and C.Item(id); return (r and r.name) or ("item " .. id) end
-- 2.2.1 (QA): only what really sells: sales a day from your scans (3+ observations)
local function perDay(id)
  local v = C.market and C.market.vel and C.market.vel[id]
  return v and (v.n or 0) >= 3 and (v.v or 0) * 24 or nil
end
D.PerDay = perDay
-- 2.4.0 (Taylor, Dec 5: "how confident are we on these engineering ones?"): every crafting and
-- vendor discovery is checked against your current prices each time the list is built: its
-- numbers come from today's market, and one that stopped making money drops off. Each row says
-- what one craft (or one item) makes and how many sell a day.
local function sellsText(pd)
  if not pd then return "sales not measured yet" end
  if pd >= 1000 then return "1,000+ sell a day" end
  return string.format("~%d sell a day", math.floor(pd + 0.5))
end
D.SellsText = sellsText
-- 2.5.5 (Taylor: "kina discoveries is busted too. What prices is it even going off of?"): one price
-- engine everywhere. A craft is priced exactly as the profession window prices it (cheapest path,
-- the AH's cut, a thin book checked against its week, Booty Bay only while its scan is fresh); a
-- carry between the two auction houses exactly as the Prices window's carry list does. Nothing is
-- a discovery unless Kina has watched it sell where you'd sell it.
local function houseListed(id, where)
  if where == "bb" then local b = C.Transport and C.Transport.NeutralItem and C.Transport.NeutralItem(id); return b and (b.q or b.n) or 0 end
  local mi = C.MarketItem and C.MarketItem(id)
  return mi and (mi.q or mi.n) or 0
end
function D.CraftCheck(r)
  local CP = C.CraftPrices
  if not (CP and r and r.out and r.reagents) then return nil end
  local x = CP.Recipe(r)
  local v = x and x.verdict
  if not (v and v.kind == "sell" and v.where ~= "vendor" and x.cost and x.cost > 0) then return nil end
  local pd
  if v.where == "bb" then
    local sph = C.Transport and C.Transport.SoldPerHour and C.Transport.SoldPerHour(r.out, true)
    pd = sph and sph * 24
  else pd = perDay(r.out) end
  if not pd or pd < 4 then return nil end
  -- a margin over 3x the materials is only believed on a deep market (20+ listed)
  if v.net > x.cost * 3 and houseListed(r.out, v.where) < 20 then return nil end
  local n = math.max(1, r.n or 1)
  local profit, cost = v.net * n, x.cost * n
  if profit < 2000 or profit / cost < 0.3 then return nil end
  local per = math.min(20, math.floor(pd * 0.25 / n))
  if per < 1 then return nil end
  local s = x.sells and x.sells[1]
  return { profit = profit, cost = cost, per = per, pd = pd, where = v.where, sell = s and s.price, x = x }
end
-- buy at one auction house, sell at the other: only with a fresh Booty Bay scan and measured sales
function D.CarryCheck(id)
  local T = C.Transport
  if not (T and T.NeutralFresh and T.NeutralFresh() and T.Item) then return nil end
  local it = T.Item(id)
  local c = it and it.carry
  if not c or c.slow or not c.sold or not c.each or c.each <= 0 then return nil end
  local buyAt = c.from == "bb" and it.bbLow or it.homeLow
  if not buyAt or buyAt <= 0 then return nil end
  if c.each > buyAt * 3 and houseListed(id, c.to == "bb" and "bb" or "home") < 20 then return nil end
  local per = math.min(20, c.depth or 0, math.floor(c.sold * 24 * 0.25))
  if per < 1 or c.each * per < D.LIVE_MIN then return nil end
  return { each = c.each, per = per, pd = c.sold * 24, from = c.from, to = c.to, buy = buyAt, upTo = c.upTo, sell = c.sell }
end
local craftCache, flipCache, cacheAt
local function markets()
  local t = GetTime and GetTime() or 0
  if cacheAt and t - cacheAt < 60 then return craftCache, flipCache end
  cacheAt = t
  craftCache, flipCache = {}, {}
  local ok, rows = pcall(C.CraftRows, { mine = true })
  for _, r in ipairs(ok and rows or {}) do if r.spell then craftCache[r.spell] = r end end
  local ok2, flips = pcall(C.VendorFlips)
  for _, f in ipairs(ok2 and flips or {}) do flipCache[f.id] = f end
  return craftCache, flipCache
end
function D.Recheck(d)
  local crafts, flips = markets()
  local kind, num = tostring(d.id):match("^(%a%a)(%d+)$")
  num = tonumber(num)
  if kind == "cr" and num then
    local rec = C.RecipeCatalog and C.RecipeCatalog()[num]
    -- (2.5.5: a craft is only shown once Kina can price it now; a found-once number never stands)
    if not rec then return nil end
    local k = D.CraftCheck(rec)
    if not k then return nil end
    local x = {}
    for kk, v in pairs(d) do x[kk] = v end
    x.gph, x.checked = math.floor(k.profit * k.per), true
    x.note = C.Money(math.floor(k.profit)) .. " a craft · " .. sellsText(k.pd)
    x.why = string.format("%s profit a craft, %d%% over the materials (your prices now).", C.Money(math.floor(k.profit)), math.floor(k.profit * 100 / k.cost + 0.5))
    x.steps = { { text = "Buy the materials (" .. C.Money(math.floor(k.cost)) .. " a craft)" }, { text = string.format("Craft %d", k.per) },
      { text = "Sell on the AH" .. (k.where == "bb" and " at Booty Bay" or "") .. (k.sell and (" (about " .. C.Money(k.sell) .. " each)") or "") } }
    return x
  elseif kind == "ah" and num then
    local k = D.CarryCheck(num)
    if not k then return nil end
    local x = {}
    for kk, v in pairs(d) do x[kk] = v end
    local T = C.Transport
    local home = T.HomeName and T.HomeName() or "your auction house"
    local from = k.from == "bb" and "Booty Bay" or home
    local to = k.to == "bb" and "Booty Bay" or home
    x.gph, x.checked = math.floor(k.each * k.per), true
    x.note = C.Money(math.floor(k.each)) .. " each · " .. sellsText(k.pd)
    x.why = string.format("%s keeps %s more each at %s (your prices now).", name(num), C.Money(math.floor(k.each)), to)
    x.steps = { { text = string.format("Buy up to %d at the %s AH under %s", k.per, from, C.Money(k.upTo or k.buy)) },
      { text = "Take them to " .. to }, { text = k.sell and ("List at about " .. C.Money(k.sell)) or "List them" } }
    return x
  elseif kind == "vf" and num then
    local mi = C.market and C.market.items and C.market.items[num]
    if not mi then return d end -- (not in your scans yet: kept as found)
    local f = flips[num]
    local pd = perDay(num)
    if not f or not pd then return nil end
    local per = math.min(f.stock or 20, math.floor(pd * 0.25))
    if per < 1 or f.net * per < D.LIVE_MIN then return nil end
    local x = {}
    for k, v in pairs(d) do x[k] = v end
    x.gph, x.checked = f.net * per, true
    x.note = C.Money(math.floor(f.net)) .. " each · " .. sellsText(pd)
    return x
  end
  return d
end

-- crafts an hour: the recipe's cast plus a moment between, capped by what the AH has of each
-- reagent a merchant doesn't sell
function D.CraftsPerHour(r)
  local cast = 3
  -- (2.5.24 QC: Forever removed the global GetSpellInfo, so this was always 3s; the craft time now
  -- comes from the same place as the profession window's: your timed crafts, else the game's)
  local s = C.CraftPrices and C.CraftPrices.CraftSecs and C.CraftPrices.CraftSecs(r)
  if s and s > 0 then cast = s end
  local per = math.floor(3600 / (cast + 0.5))
  for id, q in pairs(r.reagents or {}) do
    if not (C.MerchantPrice and C.MerchantPrice(id)) then
      local mi = C.MarketItem and C.MarketItem(id)
      local have = mi and (mi.q or mi.n) or 0
      per = math.min(per, math.floor(have / math.max(1, q)))
    end
  end
  return math.max(0, per)
end
-- your best hot mob's worth an hour (0 when nothing is hot or measured)
local bestHot, bestHotAt
function D.BestHot()
  local t = GetTime and GetTime() or 0
  if bestHotAt and t - bestHotAt < 60 then return bestHot end
  bestHot, bestHotAt = 0, t
  local H, FW = C.Hot, C.FarmWorth
  if not (H and H.List and FW and FW.Worth) then return 0 end
  local ok, rows = pcall(H.List)
  for _, r in ipairs(ok and rows or {}) do
    if r.tier then
      local ok2, w = pcall(FW.Worth, r)
      if ok2 and type(w) == "table" and (w.total or 0) > bestHot then bestHot = w.total end
    end
  end
  return bestHot
end

function D.Live()
  local t = GetTime and GetTime() or 0
  if live and liveAt and t - liveAt < 60 then return live end
  live, liveAt = {}, t
  local ok, flips = pcall(C.VendorFlips)
  for i, f in ipairs(ok and flips or {}) do
    if i > 4 then break end
    local pd = perDay(f.id)
    local per = pd and math.min(f.stock or 20, math.floor(pd * 0.25)) or 0 -- your share: a quarter of a day's sales (vanished listings include cancels and reposts)
    local o = C.db.offers and C.db.offers[f.id]
    if per >= 1 and f.net * per >= D.LIVE_MIN then
      live[#live + 1] = { id = "vf" .. f.id, live = true, name = name(f.id) .. ": vendor to AH", where = f.where or "", gph = f.net * per, unit = "a trip", est = true,
        checked = true, note = C.Money(math.floor(f.net)) .. " each · " .. sellsText(pd),
        steps = { { text = string.format("Buy %d from %s (%s each)", per, f.who or "the vendor", C.Money(f.buy)), map = o and o.map, x = o and o.x, y = o and o.y },
          { text = string.format("List on the AH at about %s", C.Money(f.ah)) } } }
    end
  end
  local ok2, rows = pcall(C.CraftRows, { mine = true })
  -- 2.4.2 (Taylor, Dec 7: crafts go on the Farms page "if they are a significant source of
  -- income": vendor sales at "as fast as you can make them", AH sales at "realistic
  -- sell-through"): only a craft that beats your best hot mob an hour is listed
  local floor = math.max(D.LIVE_MIN, D.BestHot())
  local nv = 0
  for _, r in ipairs(ok2 and rows or {}) do
    if nv >= 3 then break end
    if r.status == "learned" and C.CraftPrices then
      local x = C.CraftPrices.Recipe(r)
      local v = x and x.verdict
      if v and v.kind == "sell" and v.where == "vendor" and v.net > 0 then
        local per = D.CraftsPerHour(r)
        local gph = v.net * (r.n or 1) * per
        if gph >= floor then
          nv = nv + 1
          live[#live + 1] = { id = "cv" .. tostring(r.spell), live = true, name = (r.name or name(r.out)) .. ": craft and vendor", where = r.prof or "",
            gph = gph, unit = "an hour", est = true, needs = { prof = { [r.prof] = r.l or 1 } }, checked = true,
            note = C.Money(math.floor(v.net)) .. " each · as fast as you craft",
            steps = { { text = "Buy the materials (" .. C.Money(math.floor(x.cost * (r.n or 1))) .. " a craft)" },
              { text = string.format("Craft about %d an hour", per) }, { text = "Sell them to any vendor" } } }
        end
      end
    end
  end
  local n = 0
  for _, r in ipairs(ok2 and rows or {}) do
    if n >= 3 then break end
    local rec = (r.status == "learned" or r.status == "can") and r.spell and C.RecipeCatalog and C.RecipeCatalog()[r.spell]
    local k = rec and D.CraftCheck(rec)
    if k and k.profit * k.per >= floor then
      n = n + 1
      live[#live + 1] = { id = "cr" .. tostring(r.spell), live = true, name = (r.name or name(r.out)) .. ": craft and sell", where = r.prof or "",
        gph = math.floor(k.profit * k.per), unit = "a batch", est = true, needs = { prof = { [r.prof] = r.l or 1 } },
        checked = true, note = C.Money(math.floor(k.profit)) .. " a craft · " .. sellsText(k.pd),
        steps = { { text = "Buy the materials (" .. C.Money(math.floor(k.cost)) .. " a craft)" }, { text = string.format("Craft %d", k.per) },
          { text = "Sell on the AH" .. (k.where == "bb" and " at Booty Bay" or "") } } }
    end
  end
  return live
end
local function all()
  local out, seen = {}, {}
  for _, d in ipairs((C.Data and C.Data.discoveries) or {}) do
    seen[d.id] = true
    local ok, x = pcall(D.Recheck, d)
    if not ok then x = d end
    if x then out[#out + 1] = x end
  end
  for _, d in ipairs(D.Live()) do if not seen[d.id] then out[#out + 1] = d end end
  return out
end
function D.Get(id) for _, d in ipairs(all()) do if d.id == id then return d end end end

-- what you're missing for it ("Mining 230"), or nil when you can do it
function D.Needs(d)
  local miss = {}
  local L = (UnitLevel and UnitLevel("player")) or 1
  if d.needs and d.needs.level and L < d.needs.level then miss[#miss + 1] = "level " .. d.needs.level end
  for prof, sk in pairs(d.needs and d.needs.prof or {}) do
    local mine = C.char and C.char.prof and tonumber(C.char.prof[prof]) or 0
    if mine < sk then miss[#miss + 1] = prof .. " " .. sk end
  end
  return #miss > 0 and table.concat(miss, ", ") or nil
end

function D.List()
  local out = {}
  for _, d in ipairs(all()) do
    local x = {}
    for k, v in pairs(d) do x[k] = v end
    local miss = D.Needs(d)
    x.needsText = miss and ("|cffff8060needs " .. miss .. "|r") or (d.needs and "|cff7CFC00you can|r" or nil)
    out[#out + 1] = x
  end
  table.sort(out, function(a, b)
    local ma, mb = D.Needs(a) == nil, D.Needs(b) == nil
    if ma ~= mb then return ma end
    return (a.gph or 0) > (b.gph or 0)
  end)
  return out
end

-- head for its first step with a place (the route arrow when it exists, else a map pin)
function D.Start(id, step)
  local d = D.Get(id)
  if not d then return false end
  for i = step or 1, #(d.steps or {}) do
    local s = d.steps[i]
    if s.map and s.x then
      if C.RouteToPoint then return (C.RouteSteps or C.RouteToPoint)(s.map, s.x, s.y, d.name .. ": " .. s.text) end
      return C.Waypoint and C.Waypoint(s.map, s.x, s.y, d.name .. ": " .. s.text)
    end
  end
  C.Print(d.name .. ": no place to head for in its steps.")
  return false
end

function D.Show(id)
  local d = D.Get(id)
  if not (d and C.ShowLinesPage) then return end
  local money = function(cp) return C.Money(math.floor((cp or 0) / 100 + 0.5) * 100) end
  local lines = { "|cffffffff" .. d.name .. "|r",
    (d.where or "") .. (d.lvl and ("  ·  level " .. d.lvl .. "+") or ""),
    string.format("|cffffc54aWorth:|r |cff40ff40~%s|r %s  (%s)", money(d.gph), d.unit or "an hour", d.est and "estimated" or "measured") }
  local miss = D.Needs(d)
  lines[#lines + 1] = miss and ("|cffff8060You need " .. miss .. "|r") or "|cff7CFC00You can do this one|r"
  lines[#lines + 1] = ""
  lines[#lines + 1] = "|cffffc54aSteps|r"
  for i, s in ipairs(d.steps or {}) do lines[#lines + 1] = string.format("  %d. %s", i, s.text or "") end
  if d.why then lines[#lines + 1] = ""; lines[#lines + 1] = "|cff9d9d9d" .. d.why .. "|r" end
  if d.live then lines[#lines + 1] = "|cff9d9d9dFound by your Kina in your own scans|r" end
  if d.found then lines[#lines + 1] = string.format("|cff9d9d9dFound by Kina %s%s|r", date and date("%b %d", d.found) or "", d.private and "  ·  private for now" or "") end
  C.ShowLinesPage(lines, { { "Start route", function() D.Start(id) end }, { "Close", nil } })
end
