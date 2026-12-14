-- Kina 2.4.2: prices on the profession window (Taylor, Dec 7: "show me on this screen the
-- lowest purchase price next to each ingredient along with (Auction - SW/IF, Auction - Booty
-- Bay/Gadgetzan, Vendor) and then the best selling price with the same exact auction and vendor
-- tags under the recipe"; "every single craftable profession"; the use: "seeing whether its
-- cheaper to sell the finished product or buy the finished product, as well as profit").
--
-- Kina only adds text to the game's own profession window (whatever version of it this client
-- has): it finds the recipe names and reagent names on the window and writes beside them.
--   * each reagent: its cheapest source and price
--   * under the reagents: cost to make one, where the finished item sells (each house and the
--     vendor), what buying it ready costs, and the verdict
--   * each recipe line: green "Sell AH 23c (20c)" = profit over the cost to make, before and
--     after the AH's cut, deposits and unsold listings; red "Buy AH 23c" = buying it ready saves
--     that much over crafting it from bought materials
-- Prices update with every scan Kina sees (its own, another addon's, the network's).
local _, C = ...
local CP = {}
C.CraftPrices = CP

local PURPLE, PINK, BLUE = "|cffb9a6ff", "|cffeaa8ff", "|cff8fd8ff"
local GREEN, RED, GREY, GOLD = "|cff7cfc00", "|cffff6a5a", "|cff9a8f78", "|cfff5c542"

local function itemName(id)
  local r = C.Item and C.Item(id)
  if r and r.name then return r.name end
  if GetItemInfo then local n = GetItemInfo(id); return n end
end
CP.ItemName = itemName

function CP.On() return not (C.settings and C.settings.craftPrices == false) end

local function T() return C.Transport end
local function homeTag()
  local t = T()
  local s = t and t.HomeShort and t.HomeShort() or "SW"
  return s == "OG" and "AH · OG/UC" or "AH · SW/IF"
end
-- the source tags, colored (purple = your house, pink = Booty Bay / Gadgetzan, blue = vendor)
function CP.Tag(where)
  if where == "craft" then return "|cfff5d76eCraft|r" end
  if where == "home" then return PURPLE .. homeTag() .. "|r" end
  if where == "bb" then return PINK .. "AH · BB/GZ|r" end
  if where == "old" then return "|cff8a8a8aAH · last seen|r" end
  return BLUE .. "Vendor pays|r"
end
local function short(where) return where == "vendor" and "Vendor" or "AH" end

------------------------------------------------------------------ prices
-- the cheapest way to buy one: price, where ("home" | "bb" | "vendor")
-- 2.5.30 (Taylor's Transformer cost: Elemental Earth at 40s when buying 40 really cost about 70s
-- each): a material costs what buying a batch's worth costs, walking up the listings from the
-- cheapest. Short of listings, the rest counts at the dearest one seen.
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
function CP.Buy(id, qty)
  local best, where
  local function take(p, w) if p and p > 0 and (not best or p < best) then best, where = p, w end end
  local mi = C.MarketItem and C.MarketItem(id)
  if mi and (mi.n or 0) > 0 then take(ladderAvg(mi, qty), "home") end
  local t = T()
  local bb = t and t.NeutralItem and t.NeutralItem(id)
  if bb and (bb.n or 0) > 0 then take(ladderAvg(bb, qty), "bb") end
  if C.MerchantPrice then take((C.MerchantPrice(id)), "vendor") end
  -- 2.5.48: nothing listed right now: the last price an AH scan saw (tagged "last seen")
  if not best and C.LastKnown then local lk = C.LastKnown(id); if lk then best, where = lk, "old" end end
  if not best and C.NetPrices and C.NetPrices.WantProf then C.NetPrices.WantProf(id) end
  return best, where
end
-- where it sells: { { where, price (what buyers pay), net (what you keep) } }, best (by net) first
function CP.Sells(id)
  local out = {}
  local r = C.Item and C.Item(id)
  local bound = r and (r.bind == 1 or r.bind == 4)
  local t = T()
  if not bound then
    local net, price
    if t and t.HomeNet then net, price = t.HomeNet(id) elseif C.AHNet then net, price = C.AHNet(id, 1) end
    if net and price then
      -- 2.5.5 (Taylor: "these aren't selling for 10g 30s right now"): a thin book counts at its
      -- week's typical price; when the cheapest listing now is well above that, say so
      -- 2.5.7 (Taylor: "the sell 10g30s needs to say the current auction price"): the price is the
      -- cheapest listed now (what you'd list against), kept after the same cut; the week's typical
      -- price lives on the graph. Its colour says how much it moved in the last day.
      local mi = C.MarketItem and C.MarketItem(id)
      local now = mi and mi.m
      -- (2.5.19: a bait listing Kina skipped isn't "now" either)
      local why = C.AHWhy and C.AHWhy[id]
      if why and why.kind == "bait" then now = price end
      if now and now > 0 and price > 0 then
        out[#out + 1] = { where = "home", price = now, net = math.floor(now * net / price), week = price,
          move = C.PriceHist and C.PriceHist.DayMove and C.PriceHist.DayMove(id, "home", now) }
      else out[#out + 1] = { where = "home", price = price, net = net } end
    end
    if t and t.BBNet then
      local n2, p2 = t.BBNet(id)
      -- 2.5.5 (Taylor: "none of these numbers line up anywhere"): Booty Bay counts only while its
      -- scan is fresh, the same rule as the tooltip; an older one is shown, greyed, with its age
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
  -- 2.5.48: not listed anywhere right now: what it last sold for on your AH, after the cut, tagged
  if not bound and #out == 0 and C.LastKnown then
    local lk = C.LastKnown(id)
    if lk then out[#out + 1] = { where = "old", price = lk, net = math.floor(lk * 0.95), old = true } end
  end
  if #out == 0 and C.NetPrices and C.NetPrices.WantProf then C.NetPrices.WantProf(id) end
  -- (called directly: "C.VendorPrice and C.VendorPrice(id)" would keep only its first answer)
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

-- 2.5.0 (Taylor: "I want to see the cheapest available path, including a breakdown if necessary for
-- materials. Solid Blasting Powder from the auction house vs. crafting it, the price should be there
-- and the lowest is whats used. And it should also state whether or not I need the blueprint"):
-- a reagent you can craft is priced both ways; crafting counts only with a blueprint you know.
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
CP.Known = known
-- the cheapest way to have one: { price, where ("home" | "bb" | "vendor" | "craft"), buy, buyWhere,
-- recipe (when crafting wins), alt = { recipe, price } (cheaper still, with a blueprint you don't have) }
function CP.Cheapest(id, depth, memo, qty)
  memo = memo or {}
  local key = id .. ":" .. (depth or 0) .. ":" .. (qty or 1)
  if memo[key] ~= nil then return memo[key] or nil end
  memo[key] = false -- (a recipe loop can't recurse forever)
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

-- 2.5.23 (Taylor: "Goblin Sapper Charge is a 25 second craft, Solid Blasting Powder is an 8 second
-- craft. If we have craft times and totals for items we need to put them in here"): how long one
-- craft takes. Your own measured crafts win once there are two; otherwise the game's cast time.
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
  -- 2.5.30 (Taylor: "Mithril frag bomb isn't a 3 second craft, it's 8 seconds"): Forever's spell
  -- data says less than crafts really take. Until you've timed this one, it's at least what your
  -- other crafts in that profession take (the middle of them)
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
-- your own crafts, timed from the cast starting to it finishing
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
    m.t = m.t + (dt - m.t) / m.n -- (a running average over the last twenty or so)
    C.db.craftTimes[spellID] = m
  end)
end
-- "25s", "1m 05s"
function CP.Secs(t)
  t = math.floor((t or 0) + 0.5)
  if t < 60 then return t .. "s" end
  return string.format("%dm %02ds", math.floor(t / 60), t % 60)
end
-- gold an hour, short: "13g", "6.5g", "45s"
function CP.PerHour(c)
  if not c then return nil end
  if c >= 100000 then return string.format("%dg", math.floor(c / 10000 + 0.5)) end
  if c >= 10000 then return (string.format("%.1fg", c / 10000):gsub("%.0g$", "g")) end
  return math.max(0, math.floor(c / 100 + 0.5)) .. "s"
end

-- one recipe ({ out, n, reagents = { [item] = qty } }), per finished item:
-- 2.5.25 (Taylor's 100 Iron Grenades: "2-4" was counted as 3, he really got about 2.5): how many
-- one craft really makes. A recipe that makes a range uses your own average once Kina has seen
-- five of your crafts of it; otherwise the middle of the range.
function CP.Yield(r)
  if not r then return 1 end
  local y = r.out and C.db and C.db.yield and C.db.yield[r.out]
  if y and (y.n or 0) >= 5 and (y.avg or 0) > 0 and (r.nMax or (r.n or 1) % 1 ~= 0) then return y.avg, true end
  return math.max(1, r.n or 1), false
end

-- { cost, missing, reagents = { { id, qty, price, where, path } }, sells, ready, readyWhere, verdict }
-- verdict: { kind = "sell", where, gross, net } | { kind = "buy", where, save } | nil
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
  if x.missing > 0 then x.cost = nil; return x end
  if x.ready and x.ready < x.cost then
    x.verdict = { kind = "buy", where = x.readyWhere, save = x.cost - x.ready }
  else
    local s = x.sells[1]
    if s and s.net > x.cost then x.verdict = { kind = "sell", where = s.where, gross = s.price - x.cost, net = s.net - x.cost } end
  end
  -- 2.5.23: the time it takes, per finished item: this craft alone, and with the parts Kina has you
  -- crafting too; and the gold an hour of each (buying those parts instead, when they're on sale)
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

-- the recipe line's tag: "Sell AH 23c (20c)" in green, "Buy AH 23c" in red, or nil
-- 2.5.3 (Taylor: "the new ones just show blank prices"): every line gets a tag. No profit either
-- way is a grey "Loss 1s 20c"; a reagent with no price yet is a grey "No price yet".
local GREYT = "|cff8a8a8a"
local function noVerdict(x, short)
  if not x then return nil end
  if not x.cost then return GREYT .. (short and "?" or "Never listed") .. "|r" end
  local s = x.sells and x.sells[1]
  if not s then return GREYT .. (short and "-" or "No sale") .. "|r" end
  return GREYT .. (short and "-" or "Loss ") .. C.Money(math.max(0, x.cost - s.net)) .. "|r"
end
function CP.LineText(x)
  local v = x and x.verdict
  if not v then return noVerdict(x) end
  -- 2.5.22 (Taylor: "still formatting issues"): one format on every line. "Sell AH 64s 41c (30s 36c)"
  -- read like a price and ran past the list; it's the profit after the AH's cut now, as the short form was
  -- 2.5.23 (Taylor: "i feel like these two lines do the same thing"): buying it ready being cheaper
  -- is a loss when selling it too, so the list says Loss for both; "Buy it" stays in the details
  if v.kind == "buy" then return CP.BuyAsLoss(x) end
  -- 2.5.28 (Taylor: "The gold per hour estimations are wildly unrealistic... extremely misleading"):
  -- an hour of crafting isn't an hour of selling, so no gold an hour on profession windows
  return GREEN .. (v.where == "old" and "~+" or "+") .. C.Money(v.net) .. "|r"
end
function CP.BuyAsLoss(x, short)
  local s = x and x.sells and x.sells[1]
  if s and x.cost and s.net > x.cost then return GREEN .. "+" .. C.Money(s.net - x.cost) .. "|r" end
  return noVerdict(x, short)
end

-- the block under the reagents: { { text, click = function } } lines, or a table row
-- { cols = { ... }, kind = "money" | "reag" } drawn in aligned columns (2.5.4, Taylor: "formatting is
-- still completely scuffed")
local WHITE = "|cffffffff"
-- 2.5.7 (Taylor): a sale price's colour: green when it's held within 15% over the last day,
-- yellow when it moved more than 15%, red when more than 50%; white when there's no day-old price
function CP.MoveColor(s)
  local m = s and s.move
  if s and s.where == "vendor" then return WHITE end
  if not m then return WHITE end
  if m > 0.5 then return "|cffff4040" elseif m > 0.15 then return "|cffffd000" end
  return "|cff40ff40"
end
CP.LOGO_S = "|TInterface\\AddOns\\Kina\\Media\\KinaLogo:11:11:0:0|t "
CP.LOGO = "|TInterface\\AddOns\\Kina\\Media\\KinaLogo:14:14:0:0|t "
function CP.BlockLines(x, name, withReagents)
  if not x then return nil end
  local L = {}
  local function add(t, click) L[#L + 1] = { text = t, click = click } end
  -- 2.5.24: a Kina header over Kina's lines (never dropped for room)
  add(CP.LOGO .. "|cffffcf55Kina|r"); L[#L].part = "kina"
  -- 2.5.30 (Taylor: Mithril Frag Bomb was a "field" pick but needs an anvil): where you can make it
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
  -- the reagents, when the window had no room for a price beside each one
  if withReagents then
    for _, rg in ipairs(x.reagents) do
      local nm = itemName(rg.id) or ("item " .. rg.id)
      local rid = rg.id
      row("reag", GREY .. (rg.qty > 1 and (rg.qty .. " × ") or "") .. "|r" .. nm,
        rg.price and (WHITE .. C.Money(rg.price * rg.qty) .. "|r") or (GREY .. "never listed|r"), rg.price and CP.Tag(rg.where) or "")
      L[#L].click = function() CP.Graph(rid) end; L[#L].tip = GRAPH_TIP; L[#L].both = true
    end
  end
  -- 2.5.25 (Taylor: "these numbers make no sense"): say what the cost is per, when a craft makes more than one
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
      -- (crafting only wins with a blueprint you know, so "known" goes without saying)
      add(GREY .. "   " .. nm .. ": craft it for " .. C.Money(c.price) .. (c.buy and (" (buy " .. C.Money(c.buy) .. ")") or "") .. "|r")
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
    -- 2.5.22: no "keep" column: it ran into the game's Track Recipe box, and the Craft it line says it
    row("money", i == 1 and (GREY .. "Sell|r") or "", CP.MoveColor(s) .. C.Money(s.price) .. "|r", CP.Tag(s.where))
    if i == 1 then L[#L].part = "sell" end
    if s.where ~= "vendor" then graphRow() end
    -- (a vendor sale that isn't the best is the first thing dropped when the window is short of room)
    if s.where == "vendor" and i > 1 then L[#L].opt = true end
  end
  if #x.sells == 0 then row("money", GREY .. "Sell|r", GREY .. "?|r", GREY .. "never listed on any AH Kina has seen|r") end
  -- 2.5.25: a vendor price the game claims but no merchant has been seen paying, above the AH: shown,
  -- never counted (Iron Grenades: the game says 5s, vendors pay 1s 25c)
  if x.sells.vendorQ then
    add(GREY .. "   Vendor: unconfirmed. The game says " .. C.Money(x.sells.vendorQ) .. ", but it's listed for less, so Kina won't count it until it sees one sold.|r")
  end
  -- a vendor price Kina has seen paid, above what the AH lists it for: buy them and vendor them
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
  if x.ready then row("money", GREY .. "Buy|r", WHITE .. C.Money(x.ready) .. "|r", CP.Tag(x.readyWhere)); graphRow(); L[#L].part = "buy" end
  local v = x.verdict
  -- 2.5.8 (Taylor: "default threshold should assume 5 failed deposits"): a profit under the
  -- deposits of that many failed listings is yellow, not green
  local Bt = C.Batches
  local cushion, hrs = 0, 2
  if Bt and x.out and v and v.kind == "sell" and v.where ~= "vendor" then
    hrs = Bt.Duration(x.out) or 2
    cushion = ((C.settings and C.settings.failedDeposits) or 5) * Bt.DepositEach(x.out, hrs)
  end
  if v and v.kind == "buy" then add(RED .. "Buy it: " .. C.Money(v.save) .. " cheaper than crafting it|r")
  elseif v and cushion > 0 and v.net < cushion then
    add("|cffffd000Craft it: +" .. C.Money(v.net) .. " each, under " .. ((C.settings and C.settings.failedDeposits) or 5) .. " failed " .. hrs .. "h listings (" .. C.Money(math.floor(cushion)) .. ")|r")
  elseif v then add(GREEN .. "Craft it: +" .. C.Money(v.net) .. " each" .. (v.where ~= "vendor" and " after the AH's cut" or " at the vendor") .. "|r") end
  if v then L[#L].part = "verdict" end
  -- 2.5.23: the time, and the gold an hour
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
  -- your own record beats any estimate; and how long to list
  if Bt and x.out then
    local rec = Bt.Line(x.out)
    if rec then add(rec, function() if C.Batches.Open then C.Batches.Open(x.out) end end); L[#L].tip = "Your batches of this item (Ledger > Crafts)"; L[#L].part = "record" end
    local ll = Bt.ListLine(x.out)
    if ll then add(ll); L[#L].opt = true; L[#L].part = "duration" end
  end
  local pd = C.Discoveries and C.Discoveries.PerDay and x.out and C.Discoveries.PerDay(x.out)
  -- (measured at your own house: say so, since the best sale may be at Booty Bay)
  if pd then add(GREY .. (C.Discoveries.SellsText and C.Discoveries.SellsText(pd) or "") .. " at " .. homeTag() .. "|r"); L[#L].opt = true end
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

------------------------------------------------------------------ the blueprint box
-- (Taylor: "the word blueprint should be clickable to pop up a context box like Kina has that
-- details where to get the blueprint, is it on the AH, is it from a vendor, is it a quest recipe,
-- and then coordinates and kina's navigation system to get there")
local box
local function where(p) return string.format("%s (%.1f, %.1f)", tostring(p.zone or C.MapName(p.map) or "?"), (p.x > 1 and p.x or p.x * 100), (p.y > 1 and p.y or p.y * 100)) end
function CP.BlueprintSources(r)
  local out = {}
  if r.trainer and C.RecipeTrainer then
    local t = C.RecipeTrainer(r.prof, r.l or 1)
    out[#out + 1] = { kind = "trainer", text = "Trainer: " .. (t and t.name or (r.prof .. " trainer")) .. (t and (GREY .. "  " .. where(t) .. "|r") or ""), point = t }
  end
  if r.src then
    -- every vendor of your faction that sells it (the box routes to the quickest one)
    local fac = (UnitFactionGroup and UnitFactionGroup("player") == "Horde") and "H" or "A"
    local mp = C.MerchantPrice and C.MerchantPrice(r.src)
    local v
    for _, npc in ipairs((C.Data.recipeVendors or {})[r.src] or {}) do
      local n = C.Data.recipeNPCs and C.Data.recipeNPCs[npc]
      if n and tostring(n[5]):find(fac, 1, true) then
        v = { name = n[1], map = n[2], x = n[3], y = n[4], zone = C.MapName(n[2]) }
        out[#out + 1] = { kind = "vendor", text = "Vendor: " .. (v.name or "?") .. (mp and ("  |cffffffff" .. C.Money(mp) .. "|r") or "") .. " " .. CP.Tag("vendor")
          .. GREY .. "\n    " .. where(v) .. "|r", point = v }
      end
    end
    if not v and C.RecipeVendor then
      v = C.RecipeVendor(r.src)
      if v and v.map then
        out[#out + 1] = { kind = "vendor", text = "Vendor: " .. (v.name or "?") .. (mp and ("  |cffffffff" .. C.Money(mp) .. "|r") or "") .. " " .. CP.Tag("vendor")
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
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal"); box.title:SetPoint("TOPLEFT", 16, -14); box.title:SetPoint("RIGHT", -30, 0); box.title:SetJustifyH("LEFT")
    box.body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); box.body:SetPoint("TOPLEFT", 16, -36); box.body:SetPoint("RIGHT", -16, 0)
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
  -- the place to go: whichever trainer or vendor is quickest to reach from here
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

------------------------------------------------------------------ the window
-- 2.4.3 (Taylor: "im not seeing the profession pricing on here"): the window isn't always the
-- game's named one (Forever's own, or an addon's replacement), so Kina also finds it by what's
-- on it: a shown window with recipe names you know on it. Found once per opening.
local open, found, lastLook = false, nil, 0
local function named()
  for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
    local f = rawget(_G, n)
    if f and f.IsShown and f:IsShown() then return f end
  end
end
local texts -- (below)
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
  return found
end
CP.Frame = profFrame
local ev = CreateFrame("Frame")
ev.kinaCP = true
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "CRAFT_SHOW", "CRAFT_CLOSE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  open = not e:find("CLOSE")
  found, lastLook = nil, 0
end)

local byName, byNameAt
-- the item each recipe makes, by its name (built once per recipe list)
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
  -- (an item name the client hasn't loaded yet: try again on the next pass)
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

-- every visible font string under the window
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

local pool, used = {}, 0
local function label(anchorTo, point, rel, dx, dy, text, justify, click, width, own, trunc)
  local tip = CP.nextTip; CP.nextTip = nil
  used = used + 1
  local fs = pool[used]
  if not fs then
    local holder = CreateFrame("Frame", nil, UIParent)
    holder.kinaCP = true
    holder:SetSize(1, 1)
    fs = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs.holder = holder
    pool[used] = fs
  end
  local h = fs.holder
  local top = profFrame()
  -- 2.5.1 (Taylor: "The Profession pricing still isn't showing up"): the window's own panels sit
  -- on frames above the window itself, so text at the window's level drew underneath them. Kina's
  -- text now draws one layer (strata) above the window: always on top of it, and the game's
  -- tooltips (a higher layer still) still cover it.
  if own and own.GetFrameLevel and own.GetFrameStrata then
    -- 2.5.3 (Taylor: "very laggy when i click through the list"): a list tag belongs to its row,
    -- so it moves with the row the instant the list scrolls and the list's edge clips it the way
    -- it clips the row's own text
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
  -- 2.5.1 (Taylor: "lots of text running off the screen"): block lines wrap inside the window
  if width and width > 40 then
    fs:SetWidth(width)
    -- (trunc: one line, cut with "..." when too long)
    if fs.SetWordWrap then fs:SetWordWrap(not trunc) end
  else
    fs:SetWidth(0)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
  end
  fs:SetText(text)
  fs:Show()
  -- a clickable line (the [blueprint] links): a button over the text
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
local function hideRest(from)
  for i = from + 1, #pool do pool[i]:Hide(); pool[i].holder:Hide() end
end

-- the compact recipe-line tag, for a line with no room for the full one
function CP.LineShort(x)
  local v = x and x.verdict
  if not v then return noVerdict(x, true) end
  if v.kind == "buy" then return CP.BuyAsLoss(x, true) end
  return GREEN .. (v.where == "old" and "~+" or "+") .. C.Money(v.net) .. "|r"
end

-- 2.5.5: left-click a reagent or the product for its price graph (PriceHist.lua)
local GRAPH_TIP = "Click for its price graph"
function CP.Graph(id, cost)
  if not id then return end
  -- (2.5.6, Taylor: "left clicking doesn't bring up a graph": the graph is a new file, which a
  -- /reload doesn't load; say so instead of doing nothing)
  if not C.PriceHist then
    C.Print("The price graph needs WoW fully closed and reopened once (a /reload doesn't load Kina's new files).")
    return
  end
  local ok, err = pcall(C.PriceHist.Show, id, { anchor = profFrame(), cost = cost, fromCP = true })
  if not ok then C.Print("The price graph hit an error: " .. tostring(err)) end
end
-- invisible buttons over the window's own reagent names and the recipe title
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

-- 2.5.30: the station a recipe needs, read from the window's "Requires:" line. Tools you carry
-- (a hammer, a spanner) don't count; an anvil or a forge does. Kept, for field picks.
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
  local ht, hwho = t.Home and t.Home()
  local parts = {}
  parts[#parts + 1] = ht and (t.HomeShort() == "OG" and "Horde AH " or "Alliance AH ") .. ago(ht) .. (hwho and (" (" .. hwho .. ")") or "") or "Alliance AH: no scan yet"
  local _, bt = t.Neutral and t.Neutral()
  if bt then
    local note = ""
    if not (t.SellNeutral and t.SellNeutral()) then note = ", not used for selling"
    elseif not t.NeutralFresh() then note = ", too old to count" end
    parts[#parts + 1] = "Booty Bay " .. ago(bt) .. note
  else parts[#parts + 1] = "Booty Bay: no scan" end
  return GREY .. "Scans: " .. table.concat(parts, " · ") .. "|r"
end
-- 2.5.30: other addons drawing on the profession window. A named frame on the window that isn't
-- the game's or Kina's, showing text, is another addon's; its name is matched to the addon.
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
  -- 2.5.36: forbidden frames (the game's protected ones) can't even be asked if they're shown;
  -- touching one threw "calling 'IsVisible' on bad self"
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
  -- frames on UIParent pinned to the window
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

-- 2.5.22: what's where on the window right now, for the Kina Tour (CraftTour.lua)
CP.parts = {}
function CP.Draw()
  used = 0
  hitUsed = 0
  local top = CP.On() and profFrame()
  if not top then hideRest(0); hitsDone(); if CP.TourButton then CP.TourButton(nil) end; if CP.ToggleButton then CP.ToggleButton(nil) end; return end
  -- 2.5.30 (Taylor: "Add a toggle at the top of the profession window that turns kina's data off on
  -- that page and back on"): off leaves only the switch
  if CP.ToggleButton then CP.ToggleButton(top) end
  if C.settings and C.settings.cpHidden then hideRest(0); hitsDone(); if CP.TourButton then CP.TourButton(nil) end; return end
  local parts = {}
  CP.parts = parts
  parts.window = top
  if CP.TourButton then CP.TourButton(top) end
  local names = recipes()
  local all = {}
  texts(top, all, 0)
  -- 2.5.1: which recipe is selected is read from the reagent lines ("0/8 Mithril Bar"): the recipe
  -- whose reagents are exactly those. Its title is the recipe name closest above them, and the
  -- recipe list is everything left of that column. (2.5.0 took the biggest recipe-name text, and
  -- a window with another big copy of the name put the prices off to one side.)
  local function fsTop(fs) return (fs.GetTop and fs:GetTop()) or 0 end
  local function fsLeft(fs) return (fs.GetLeft and fs:GetLeft()) or 0 end
  local reagentFS, reagentNames = {}, {}
  for _, fs in ipairs(all) do
    local t = clean(fs:GetText())
    local nm = t and t:match("^%d+/%d+%s+(.+)$")
    if not nm and t and t:match("^%d+/%d+$") then
      -- the count and the name in two texts: the name is the one just right of it, same line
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
    -- the recipe on the window whose reagents are these
    local bestScore = 0
    for _, m in ipairs(matches) do
      local want, hit = 0, 0
      for id in pairs(m.r.reagents or {}) do
        want = want + 1
        local nm = itemName(id)
        if nm and reagentNames[nm] then hit = hit + 1 end
      end
      if want > 0 and hit == want and hit == #reagentFS then
        -- of the texts with that name, the one closest above the reagents is the title
        local rTop = fsTop(reagentFS[1].fs)
        for _, rr in ipairs(reagentFS) do if fsTop(rr.fs) > rTop then rTop = fsTop(rr.fs) end end
        local gap = fsTop(m.fs) - rTop
        -- 2.5.4: the title sits over the reagent column; the same name in the recipe list (the
        -- Favorites line, say) is off to the left and never the title
        local rLeft = fsLeft(reagentFS[1].fs)
        for _, rr in ipairs(reagentFS) do if fsLeft(rr.fs) < rLeft then rLeft = fsLeft(rr.fs) end end
        local score = (gap > 0 and fsLeft(m.fs) >= rLeft - 120) and (10000 - gap) or 0
        if score > bestScore then sel, selFS, bestScore = m.r, m.fs, score end
      end
    end
  end
  -- 2.5.6 (Taylor's Goblin Rocket Fuel Recipe screenshot: nothing on the right): the window's
  -- title is the item it makes ("Recipe: Goblin Rocket Fuel"), not the recipe's name ("Goblin
  -- Rocket Fuel Recipe"). With no recipe-name title over the reagents, the item's name counts.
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
    -- no reagent lines readable: fall back to the biggest recipe-name text, if one stands out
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
  CP.last = { sel = sel and sel.name, reagents = #reagentFS, matches = #matches, split = split, texts = #all }
  -- the recipe list: a tag at the right end of each line (the short form when the name is long)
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
      -- 2.5.24 (Taylor: "The kina logo needs to be somewhere around any kina data"): Kina's tags carry the logo
      local txt = CP.LineText(x)
      if txt then txt = CP.LOGO_S .. txt end
      if txt then
        local row = m.fs:GetParent()
        local rr = row and row.GetRight and row:GetRight()
        if rr and rr < split + 40 then
          local tag = label(row, "RIGHT", "RIGHT", -6, 0, txt, "RIGHT", nil, nil, row)
          local nameEnd = left + (m.fs.GetStringWidth and m.fs:GetStringWidth() or 0)
          if nameEnd + (tag.GetStringWidth and tag:GetStringWidth() or 0) + 10 > rr - 6 then tag:SetText(CP.LOGO_S .. CP.LineShort(x)) end
          -- (the tour lights a whole line: the first one of each kind still on screen)
          local kind = (x and x.verdict and x.verdict.kind) or "none"
          if row.IsVisible and row:IsVisible() and not parts["list_" .. kind] then parts["list_" .. kind] = row end
          if row.IsVisible and row:IsVisible() and not parts.list then parts.list = row end
        else
          label(m.fs, "LEFT", "RIGHT", 6, 0, txt, nil, nil, nil, m.fs.GetParent and m.fs:GetParent())
        end
      end
    end
  end
  -- the selected recipe: each reagent, then the block under the reagents
  if sel then
    local x = CP.Recipe(sel)
    if x then
      x.out = sel.out
      local lowest
      -- 2.5.4: a price beside each reagent only when every one fits: no reagent beside it on the
      -- same line (the window lays long lists out in two columns) and nothing past the window's
      -- edge. Otherwise the reagents and their prices are a table in the block below.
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
              local txt = rg.price and ((rg.qty > 1 and (rg.qty .. " × ") or "") .. "|cffffffff" .. C.Money(rg.price) .. "|r " .. CP.Tag(rg.where)) or (GREY .. "never listed|r")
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
      -- the recipe's title opens the product's graph, with your cost to make on it
      do local out, cost = sel.out, x.cost; hitOver(selFS, function() CP.Graph(out, cost) end) end
      local anchor = lowest or selFS
      x.station = CP.StationOf(all, sel)
      local lines = CP.BlockLines(x, sel.name, not fits) or {}
      -- 2.5.30 (Taylor: "I also don't see a way to determine how old each scan is"): both scans' age
      local ages = CP.ScanAges()
      if ages then lines[#lines + 1] = { text = ages, opt = true } end
      -- 2.5.30 (Taylor: "make absolutely sure there are no other addons trying to write in the same
      -- profession window space... pinpoint which addon"): name any that is
      local foreign = CP.Foreign(top)
      if #foreign > 0 then lines[#lines + 1] = { text = "|cffff8040Also writing on this window: " .. table.concat(foreign, ", ") .. "|r" } end
      -- keep it inside the window: if it would run into the buttons at the bottom, the extra sell
      -- lines and sales note go first
      -- 2.5.22: the game's Create buttons and Track Recipe box take about 64 at the bottom, and a
      -- long line wraps: count its real height, not 14 a line
      local width0 = (top.GetRight and top:GetRight() and anchor.GetLeft and anchor:GetLeft()) and (top:GetRight() - anchor:GetLeft() - 18) or 360
      local room = ((anchor.GetBottom and anchor:GetBottom()) or 0) - (((top.GetBottom and top:GetBottom()) or 0) + 64)
      local function need(ls)
        local h = 0
        for i, l in ipairs(ls) do
          local n = 1
          if not l.cols then
            local vis = tostring(l.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            n = math.max(1, math.ceil(#vis * 6.3 / math.max(100, width0)))
          end
          h = h + n * 14 + (i == 1 and 10 or 2)
        end
        return h
      end
      CP.lastRoom = { room = room, need = need(lines) }
      if room > 0 and need(lines) > room then
        local keep = {}
        -- 2.5.5: the optional lines go (vendor when it isn't best, a stale Booty Bay price, sales a
        -- day); your own house's sell line always stays
        for _, l in ipairs(lines) do if not l.opt then keep[#keep + 1] = l end end
        lines = keep
        -- still too tall: the "known" and product-name lines go too (the title above says both)
        if need(lines) > room then
          keep = {}
          for _, l in ipairs(lines) do if not l.opt2 then keep[#keep + 1] = l end end
          lines = keep
        end
      end
      local width = (top.GetRight and top:GetRight() and anchor.GetLeft and anchor:GetLeft()) and (top:GetRight() - anchor:GetLeft() - 18) or nil
      -- columns: money rows = label | price (right edge) | where | keep; reagent rows = name | price | where
      local COL = { money = { 0, 150, 158, 240 }, reag = { 0, 250, 258 } }
      local prev
      for i, l in ipairs(lines) do
        local dy = (i == 1) and -10 or -2
        if l.cols then
          local sp = prev and label(prev, "TOPLEFT", "BOTTOMLEFT", 0, dy, " ") or label(anchor, "TOPLEFT", "BOTTOMLEFT", 0, dy, " ")
          if l.part then parts[l.part] = sp; parts[l.part .. "W"] = sp end
          local c = COL[l.kind] or COL.money
          if l.cols[1] ~= "" then
            local nameClick = not l.priceOnly and l.click or nil
            CP.nextTip = nameClick and l.tip or nil
            label(sp, "TOPLEFT", "TOPLEFT", c[1], 0, l.cols[1], nil, nameClick, l.kind == "reag" and (c[2] - 70) or nil, nil, true)
          end
          -- 2.5.7: every price is clickable for its graph
          if l.cols[2] ~= "" then CP.nextTip = l.click and l.tip or nil; label(sp, "TOPRIGHT", "TOPLEFT", c[2], 0, l.cols[2], "RIGHT", l.click) end
          if l.cols[3] ~= "" then label(sp, "TOPLEFT", "TOPLEFT", c[3], 0, l.cols[3]) end
          if c[4] and l.cols[4] ~= "" then label(sp, "TOPLEFT", "TOPLEFT", c[4], 0, l.cols[4]) end
          if l.part then parts[l.part .. "2"] = pool[used] end -- (the row's last column: the tour lights from its start to here)
          prev = sp
        elseif prev then CP.nextTip = l.tip; prev = label(prev, "TOPLEFT", "BOTTOMLEFT", 0, dy, l.text, nil, l.click, width)
        else CP.nextTip = l.tip; prev = label(anchor, "TOPLEFT", "BOTTOMLEFT", 0, dy, l.text, nil, l.click, width) end
        if l.part and not l.cols then parts[l.part] = prev end
        if i == 1 then parts.blockFirst = prev end
        parts.blockLast = prev
      end
    end
  end
  hideRest(used)
  hitsDone()
  -- what to watch between full passes: the list lines, the reagent lines and the title. When any
  -- of their texts changes (a click, a scroll that reuses a row), the next frame redraws.
  local w = {}
  for _, m in ipairs(matches) do w[#w + 1] = m.fs end
  for _, rr in ipairs(reagentFS) do w[#w + 1] = rr.fs end
  if selFS then w[#w + 1] = selFS end
  CP.watch = w
end
-- a cheap fingerprint of the watched texts (a handful of GetText calls)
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

-- /kina craftcheck: what Kina sees on the open profession window (for a bug report)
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

-- while a profession window is open: a full pass twice a second (new rows, new scans), and the
-- frame after any watched text changes (2.5.3: a click or a scroll redraws at once instead of up to
-- a third of a second later); nothing runs while it's closed
local drv = CreateFrame("Frame")
drv.kinaCP = true
local acc = 0
drv:SetScript("OnUpdate", function(_, el)
  acc = acc + (el or 0)
  if not C.ready then return end
  local open = profFrame()
  if open and acc < 0.5 and CP.Sig() == CP.lastSig then return end
  acc = 0
  if open then
    local ok, err = pcall(CP.Draw)
    -- (2.4.3: a failure says so once, instead of showing nothing)
    CP.lastSig = CP.Sig()
    if not ok and not CP.saidErr then CP.saidErr = true; C.Print("profession prices hit an error (type /kina craftcheck and send it to the developer): " .. tostring(err)) end
  elseif used > 0 or (pool[1] and pool[1]:IsShown()) then
    hideRest(0); used = 0; hitUsed = 0; hitsDone()
    -- (2.5.24 QC: the window closing ends its tour too; Draw doesn't run once it's closed)
    if CP.TourButton then pcall(CP.TourButton, nil) end
    -- (the graph opened from the profession window closes with it)
    if C.PriceHist and C.PriceHist.FromCP and C.PriceHist.FromCP() then C.PriceHist.Hide() end
  end
end)
