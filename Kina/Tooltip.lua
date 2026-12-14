-- Kina: item tooltip prices.
-- Hovering any item (bags, bank, chests/loot, auction house, vendors, links) adds:
--   Vendor     - what a merchant pays you (learned price when Kina has seen one)
--   Auction    - lowest buyout in Kina's last scan, and what you'd net after the cut
--   Disenchant - expected net value of the materials, plus the % breakdown
-- Read-only: no AH queries, no saved-data writes beyond what C.Item already caches.
-- /kina tooltip turns it on or off.
local _, C = ...
local D = C.Data
local floor = math.floor

local HEAD  = { 1.00, 0.82, 0.35 }  -- 1.5.4: Kina gold
local LABEL = { 0.80, 0.80, 0.80 }
local GOLD  = { 1, 0.62, 0 }
local DIM   = { 0.60, 0.60, 0.60 }
local GOOD  = { 0.40, 1.00, 0.50 }
local WARN  = { 1.00, 0.55, 0.35 }

local curSuffix -- 2.5.35: the hovered roll ("of the Falcon"), see C.SuffixOf
local function money(cp) return (cp and cp > 0) and C.Money(cp) or "-" end

local function matName(id)
  local r = C.Item(id)
  local name = (r and r.name) or ("item #" .. id)
  local q = r and r.q
  local col = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if col and col.hex then return col.hex .. name .. "|r" end
  return name
end

local function qtyText(lo, hi)
  if not lo then return "" end
  if hi and hi ~= lo then return string.format("x%d-%d", lo, hi) end
  if lo ~= floor(lo) then return string.format("x%.1f", lo) end
  return "x" .. lo
end

local function tier(list, il)
  for _, t in ipairs(list) do if il >= t[1] and il <= t[2] then return t end end
end

-- Breakdown rows: { mat, p, lo, hi, avg }. Uses your own disenchants when there are
-- 20+ in the band (same rule as C.DEOutcomes), otherwise the Classic table.
local function breakdown(r)
  local obs = C.db.deObs and C.db.deObs[C.DETierKey(r)]
  if C.settings.deMine and obs and obs.n and obs.n >= C.DE_OBS_MIN and obs.mats then
    local rows = {}
    for mat, n in pairs(obs.mats) do
      local avg = n / obs.n
      rows[#rows + 1] = { mat = mat, avg = avg, lo = avg, hi = avg, observed = true }
    end
    return rows, "your " .. obs.n .. " disenchants"
  end
  local il, rows = r.il, {}
  if r.q == 2 then
    local t = tier(D.deGreen, C.DELevel(r)); if not t then return nil end
    local pct = (r.cls == 2) and t[11] or t[10]
    rows[#rows + 1] = { mat = t[3], p = pct[1], lo = t[6], hi = t[7] }
    rows[#rows + 1] = { mat = t[4], p = pct[2], lo = t[8], hi = t[9] }
    if t[5] and pct[3] and pct[3] > 0 then rows[#rows + 1] = { mat = t[5], p = pct[3], lo = 1, hi = 1 } end
  elseif r.q == 3 then
    local t = tier(D.deRare, C.DELevel(r)); if not t then return nil end
    rows[#rows + 1] = { mat = t[3], p = t[4], lo = 1, hi = 1 }
    if t[5] then rows[#rows + 1] = { mat = t[5], p = t[6], lo = 1, hi = 1 } end
  elseif r.q == 4 then
    local t = tier(D.deEpic, il); if not t then return nil end
    rows[#rows + 1] = { mat = t[3], p = 1, lo = t[4], hi = t[5] }
  end
  if #rows == 0 then return nil end
  table.sort(rows, function(a, b) return (a.p or 0) > (b.p or 0) end)
  return rows, (r.q == 4) and "Classic table" or (D.deSource or "Forever guide table")
end

local function pctText(p)
  if p >= 0.995 or p == 0 then return string.format("%3.0f%%", p * 100) end
  if p < 0.01 then return string.format("%.1f%%", p * 100) end
  return string.format("%3.0f%%", p * 100)
end

local function addDE(tip, id, r)
  local ok, why = C.CanDE(id)
  if ok == false then
    -- only worth saying for gear someone might expect to disenchant
    if why == "game refuses" or why == "shirt/tabard" then
      tip:AddDoubleLine("Disenchant", "can't be disenchanted", LABEL[1], LABEL[2], LABEL[3], WARN[1], WARN[2], WARN[3])
    end
    return
  end
  if ok == nil then
    tip:AddDoubleLine("Disenchant", "item data loading...", LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
    return
  end
  local rows, basis = breakdown(r)
  if not rows then
    tip:AddDoubleLine("Disenchant", "no table for ilvl " .. tostring(r.il), LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
    return
  end

  local dv = C.DEValue(id)
  local ev = dv and dv.ev
  local right = ev and ev > 0 and C.Money(ev) or "no mat prices"
  if dv and dv.missing and ev and ev > 0 then right = right .. "+" end
  tip:AddDoubleLine("Disenchant (avg)", right, LABEL[1], LABEL[2], LABEL[3], GOLD[1], GOLD[2], GOLD[3])
  if dv and dv.lo and dv.hi and dv.hi > dv.lo and not dv.missing then
    tip:AddDoubleLine("   range", C.Money(dv.lo) .. " - " .. C.Money(dv.hi), DIM[1], DIM[2], DIM[3], DIM[1], DIM[2], DIM[3])
  end

  for _, row in ipairs(rows) do
    local unit = C.MatExit(row.mat)
    local avgQty = row.avg or ((row.lo + row.hi) / 2)
    local val = unit and floor(unit * avgQty) or nil
    local left = row.observed
      and string.format("   avg %s %s", qtyText(row.avg), matName(row.mat))
      or string.format("   %s  %s %s", pctText(row.p), matName(row.mat), qtyText(row.lo, row.hi))
    tip:AddDoubleLine(left, val and C.Money(val) or "no price", 1, 1, 1,
      val and GOLD[1] or DIM[1], val and GOLD[2] or DIM[2], val and GOLD[3] or DIM[3])
  end

  -- your own results, shown beside the table (they only replace it with the Settings switch on and 100+)
  local obs = C.db.deObs and C.db.deObs[C.DETierKey(r)]
  if obs and obs.n and obs.n > 0 and obs.mats and not (rows[1] and rows[1].observed) then
    local parts = {}
    for mat, n in pairs(obs.mats) do parts[#parts + 1] = string.format("%.2f %s", n / obs.n, matName(mat)) end
    tip:AddLine(string.format("   your %d disenchants here: %s each", obs.n, table.concat(parts, ", ")), DIM[1], DIM[2], DIM[3], true)
  end
  local who = C.DisenchanterText and C.DisenchanterText()
  local skillCol = who and DIM or WARN
  tip:AddDoubleLine("   " .. (who and ("disenchanter: " .. who) or "needs an enchanter (any skill)"), basis, skillCol[1], skillCol[2], skillCol[3], DIM[1], DIM[2], DIM[3])
end

local function addLines(tip, id)
  local r = C.Item(id)
  -- 1.5.4 (Taylor): one clean block, headed by the Kina coin
  local head = "|TInterface\\AddOns\\Kina\\Media\\KinaLogo:14:14|t |cffffcf55Kina|r"
  if not r then
    -- 2.0.11: an item Kina has no record of can still be a quest item
    -- (collected first, so an item with nothing to say gets no Kina block at all)
    if C.QuestItems then
      local rows = {}
      local rec = { AddDoubleLine = function(_, ...) rows[#rows + 1] = { 2, ... } end, AddLine = function(_, ...) rows[#rows + 1] = { 1, ... } end }
      local ok, any = pcall(C.QuestItems.Lines, rec, id)
      if ok and any then
        tip:AddLine(head, 1, 1, 1)
        for _, row in ipairs(rows) do
          if row[1] == 2 then tip:AddDoubleLine(unpack(row, 2)) else tip:AddLine(unpack(row, 2)) end
        end
      end
    end
    return
  end
  tip:AddLine(head, 1, 1, 1)
  -- 2.0.11 (Taylor): the quest an item is for, its zone and level, and whether you still have it
  if C.QuestItems then pcall(C.QuestItems.Lines, tip, id) end

  -- Vendor
  local v, how, claimed = C.VendorPrice(id)
  if v and v > 0 then
    tip:AddDoubleLine("Vendor", C.Money(v),
      LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
  elseif how == "unconfirmed" then
    -- 2.5.25: the item data's price, not trusted until a sale shows it
    tip:AddDoubleLine("Vendor", "unconfirmed (game says " .. C.Money(claimed) .. ")", LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
  else
    tip:AddDoubleLine("Vendor", "no vendor value", LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
  end

  -- Auction
  local exactAH -- 2.1.13: the exact listing price, for the Best line
  local mi, who, scanT = C.MarketItem(id)
  local sfx = curSuffix
  local sxr = sfx and mi and mi.sxn and mi.sxn[sfx]
  if r.bind == 1 or r.bind == 4 then
    tip:AddDoubleLine("Auction", "soulbound: can't auction", LABEL[1], LABEL[2], LABEL[3], WARN[1], WARN[2], WARN[3])
  elseif sfx then
    if sxr then
      tip:AddDoubleLine("Auction price (" .. sfx .. ")", C.Money(sxr[1]), LABEL[1], LABEL[2], LABEL[3], GOOD[1], GOOD[2], GOOD[3])
      tip:AddLine(string.format("   %d listed  ·  you keep about %s after the AH's 5%% cut", sxr[2] or 1, C.Money(math.floor(sxr[1] * 0.95))), DIM[1], DIM[2], DIM[3])
      exactAH = sxr[1]
    else
      tip:AddDoubleLine("Auction (" .. sfx .. ")", "none in last scan", LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
    end
    if mi and mi.m then
      tip:AddLine(string.format("   Plain version (no bonus): %s, %d listed", C.Money(mi.m), mi.q or mi.n or 0), DIM[1], DIM[2], DIM[3])
    end
  elseif (mi and mi.m) or (C.Transport and C.Transport.NeutralFresh() and C.Transport.NeutralItem(id)) then
    -- 2.1.0 (Taylor: "Auction Price (z) where z is which auction house wins the price less
    -- the fees and taxes"): what a sale keeps at the winning house, after its cut and the
    -- deposit you lose when ~30% of listings expire
    local net, price, cut, risk, house = C.AHNet(id, 1)
    local Tr = C.Transport
    local hname = Tr and Tr.HouseName(house) or "auction house"
    if net then
      -- 2.1.13 (Taylor: "auctionator prices were the correct ones, kina should always show
      -- the exact price"): the line shows the exact cheapest listing, what the auction house
      -- itself shows; what a sale keeps after the cut sits under it
      -- 2.5.20 (Taylor: "I need the actual auction price at all times"): the line is always the
      -- cheapest listing at that house; what Kina values it at, when different, is said under it
      local Tr0 = C.Transport
      local shown = (house == "bb") and (Tr0 and Tr0.NeutralItem(id) or {}).m or (mi and mi.m)
      tip:AddDoubleLine("Auction price (" .. hname .. ")", C.Money(shown or price or net), LABEL[1], LABEL[2], LABEL[3], GOOD[1], GOOD[2], GOOD[3])
      local listed = (house == "bb") and Tr.NeutralItem(id) or mi
      tip:AddLine(string.format("   %d listed  ·  you keep about %s after the AH's cut and deposit", (listed and (listed.q or listed.n)) or 0,
        C.Money(net)), DIM[1], DIM[2], DIM[3])
      exactAH = price or net
      -- 2.5.19: when the price isn't simply the cheapest listing, say why
      local why = C.AHWhy and C.AHWhy[id]
      if why and house ~= "bb" then
        local msg
        local v = C.Money(price or net)
        if why.kind == "bait" then msg = string.format("   Kina values it at %s: that cheapest %s %d bait listing%s, well under the rest", v, (why.n or 1) == 1 and "is" or "are", why.n or 1, (why.n or 1) == 1 and "" or "s")
        elseif why.kind == "week" then msg = "   Kina values it at " .. v .. ": few listed, so the week's typical price"
        elseif why.kind == "thin" then msg = "   Kina values it at " .. v .. ": only " .. (why.n or 1) .. " listed, so three quarters of the week's price" end
        if msg then tip:AddLine(msg, 1, 0.82, 0.29, true) end
      end
      -- the other house, when both count
      if Tr and Tr.NeutralFresh() then
        local other = (house == "bb") and Tr.HomeNet(id) or Tr.BBNet(id)
        if other then tip:AddLine(string.format("   %s: %s after its cut", Tr.HouseName(house == "bb" and "home" or "bb"), C.Money(other)), DIM[1], DIM[2], DIM[3]) end
      end
      -- 2.5.20: the average of the cheapest 20, as its own figure at the bottom
      local lst = (house == "bb") and Tr.NeutralItem(id) or mi
      if lst and lst.d and lst.d ~= lst.m then
        tip:AddDoubleLine("   Average of the cheapest 20", C.Money(lst.d), DIM[1], DIM[2], DIM[3], DIM[1], DIM[2], DIM[3])
      end
    elseif mi and mi.m then
      tip:AddDoubleLine("Auction (" .. (mi.q or mi.n or 0) .. " listed)", C.Money(mi.m), LABEL[1], LABEL[2], LABEL[3], GOOD[1], GOOD[2], GOOD[3])
    end
  elseif C.market.scanTime or (C.Share and next(C.Share.DB().authors)) then
    tip:AddDoubleLine("Auction", "not in last scan", LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
  else
    tip:AddDoubleLine("Auction", "no scan yet", LABEL[1], LABEL[2], LABEL[3], DIM[1], DIM[2], DIM[3])
  end

  -- Disenchant (gear only; the breakdown can be switched off in Settings)
  if C.IsGear(r) and C.settings.tipDE ~= false and (not C.DEOn or C.DEOn()) then addDE(tip, id, r) end

  -- 2.5.8: your own craft batches of this item, and how long to list it
  if C.Batches then
    local ok, rec = pcall(C.Batches.Line, id)
    if ok and rec then tip:AddLine(rec, 1, 1, 1, true) end
  end
  -- the recommendation (1.5.4: the same call as the disenchant edge rule when it can be
  -- disenchanted: DE has to beat the best sale by 10-20%)
  local d = C.DECall and C.DECall(id)
  if sfx and r.bind ~= 1 and r.bind ~= 4 then
    local ahKeep = sxr and math.floor(sxr[1] * 0.95) or 0
    local de = (d and d.ev) or 0
    local vend = (v and v > 0) and v or 0
    local name, val = "Vendor", vend
    if de > val then name, val = "Disenchant", de end
    if ahKeep > val then name, val = "Auction house", sxr[1] end
    if val > 0 then tip:AddDoubleLine("Best: " .. name, C.Money(val), GOOD[1], GOOD[2], GOOD[3], GOLD[1], GOLD[2], GOLD[3]) end
    d = nil
  elseif d then
    local name = (d.call == "disenchant" and "Disenchant") or (d.call == "auction" and "Auction house") or "Vendor"
    tip:AddDoubleLine("Best: " .. name, C.Money((d.call == "auction" and exactAH) or d.best), GOOD[1], GOOD[2], GOOD[3], GOLD[1], GOLD[2], GOLD[3])
  else
    local route, best, det = C.BestRoute(id, 1)
    if route and route ~= "KEEP" then
      local why = ""
      local nm = (route == "AUCTION" and "Auction house") or (route == "DISENCHANT" and "Disenchant") or "Vendor"
      if route == "VENDOR" and v and v > 0 then best = v end
      -- 2.1.13 (Taylor, batch): your whole stack against how fast it sells. More than a
      -- day's sales (or a market thousands deep with no sales data) and a vendor price
      -- close to the AH's: the vendor is the better call for the lot
      local note
      if route == "AUCTION" and v and v > 0 then
        local have = (GetItemCount and GetItemCount(id, true)) or 0
        local vel = C.market and C.market.vel and C.market.vel[id]
        local perHour = vel and (vel.n or 0) >= 3 and vel.v or nil
        local q = mi and (mi.q or mi.n) or 0
        local glut = have > 1 and ((perHour and have > perHour * 24) or (not perHour and q >= 1000 and have >= 100))
        if glut and v >= (best or 0) * 0.75 then
          route, nm, best = "VENDOR", "Vendor", v
          note = perHour and string.format("   for all %d: the AH sells about %d a day, so a vendor gets them gone", have, math.floor(perHour * 24 + 0.5))
            or string.format("   for all %d: %d are already listed, so a vendor gets them gone", have, q)
        end
      end
      if route == "AUCTION" and exactAH then best = exactAH end
      -- 2.1.13: a box is worth what's inside it once opened
      if C.BoxAverage then
        local avg = C.BoxAverage(id)
        if avg and avg > (best or 0) then nm, best, note = "Open it", math.floor(avg + 0.5), nil end
      end
      tip:AddDoubleLine("Best: " .. nm .. why, C.Money(best), GOOD[1], GOOD[2], GOOD[3], GOLD[1], GOLD[2], GOLD[3])
      if note then tip:AddLine(note, DIM[1], DIM[2], DIM[3]) end
    end
  end

  -- 2.1.14: auto-sell will sell this one at the vendor
  if C.AutoSell and C.AutoSell.On() then
    local ok, each = pcall(C.AutoSell.Verdict, id)
    if ok and each then tip:AddLine("Kina auto-sells this at the vendor  (/kina keep to stop)", DIM[1], DIM[2], DIM[3]) end
  end
  -- 2.1.14 (Taylor): crafting it into something of yours beats selling it (Crafts.lua)
  if C.CraftTipOn and C.CraftTipOn() and C.CraftCall then
    local ok, cc = pcall(C.CraftCall, id)
    if ok and cc then
      local row = cc.row
      local nm = row.name or (C.ItemName and C.ItemName(row.out)) or "it"
      tip:AddDoubleLine("Or craft: " .. nm, "+" .. C.Money(math.floor(cc.gain + 0.5)), GOOD[1], GOOD[2], GOOD[3], GOLD[1], GOLD[2], GOLD[3])
      tip:AddLine(string.format("   uses %d of these; %s more than selling its materials (+%d%%)%s",
        cc.uses, C.Money(math.floor(cc.gain + 0.5)), math.floor(math.min(cc.edge, 9.99) * 100 + 0.5),
        cc.perDay and string.format(", sells ~%d a day", math.floor(cc.perDay + 0.5)) or ", sales not measured yet"), DIM[1], DIM[2], DIM[3])
    end
  end

  -- 2.1.13 (Taylor): a junkbox or lockbox: what's inside on average, and a fair tip for the
  -- rogue who opens it (10% of that)
  local bx, bkind = C.BoxInfo and C.BoxInfo(id)
  if bx then
    local tipV, avg, n, pct = C.BoxTip(id)
    if tipV then
      tip:AddDoubleLine(string.format("Inside, on average (%d opened)", n), C.Money(math.floor(avg + 0.5)), LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
      tip:AddDoubleLine(string.format("Fair tip to open it (%d%%)", math.floor(pct * 100 + 0.5)), C.Money(tipV), LABEL[1], LABEL[2], LABEL[3], GOLD[1], GOLD[2], GOLD[3])
    else
      tip:AddLine("   Open a few and Kina learns what's inside, and a fair tip for opening it.", DIM[1], DIM[2], DIM[3])
    end
    tip:AddLine(string.format("   Lockpicking %d to open%s", bx.skill or 1, bkind == "junk" and " (soulbound: open or vendor)" or ""), DIM[1], DIM[2], DIM[3])
  end

  if mi and scanT then
    local age = math.max(0, floor((C.Now() - scanT) / 60))
    if who or age >= 60 then
      local whoText = who and ((who == "the Kina network") and "the Kina network" or "another Kina's scan") or "your scan"
      local ageText = age < 60 and (age .. "m") or (floor(age / 60) .. "h")
      tip:AddLine(string.format("AH price from %s, %s old", whoText, ageText), DIM[1], DIM[2], DIM[3])
    end
    -- 2.5.0: a much different new price from one Kina waits for a second one to back it up
    if mi.pending then
      tip:AddLine(string.format("   New price %s from one Kina: unconfirmed until another scan agrees", C.Money(mi.pending)), DIM[1], DIM[2], DIM[3])
    end
  end
  -- 2.5.0 (from Advanced Market Tool): an old or missing price asks the network for this item
  local ir = C.Item and C.Item(id)
  local boundIt = ir and (ir.bind == 1 or ir.bind == 4)
  if not boundIt and C.NetPrices and C.NetPrices.Want and (not scanT or C.Now() - scanT >= (C.NetPrices.WANT_OLDER or 600)) then
    if C.NetPrices.Want(id) then tip:AddLine("   Asking other Kinas for a fresher price...", DIM[1], DIM[2], DIM[3]) end
  end
end

------------------------------------------------------------------ hooks
-- 1.5.4 (Taylor): back on in the public build, and FIRST among the add-on lines: the
-- block goes in right after the item's own sell-price line (a line hook, which runs
-- before other add-ons' whole-tooltip hooks); items without a sell price get it at the
-- end as before. One block per hover (kept in a local table, never on the tooltip).
local shown = setmetatable({}, { __mode = "k" })
-- 2.5.35 (Taylor: "it definitely needs to say the exact version of greens"): the roll of a
-- random-bonus item ("of the Falcon"), from the hovered link's own name (curSuffix, declared at the top)
function C.SuffixOf(id, link)
  if type(link) ~= "string" then return nil end
  local nm = link:match("%[(.-)%]")
  local base = (C.db and C.db.items and C.db.items[id] and C.db.items[id].name) or (GetItemInfo and GetItemInfo(id))
  if nm and base and #nm > #base + 1 and nm:sub(1, #base) == base and nm:sub(#base + 1, #base + 1) == " " then
    return nm:sub(#base + 2)
  end
  return nil
end
local function idOf(tip, data)
  local id = type(data) == "table" and tonumber(data.id) or nil
  local link
  if tip.GetItem then
    local _, l = tip:GetItem()
    if l and not (issecretvalue and issecretvalue(l)) then link = l end
  end
  if not id and link then id = C.ItemIDFromLink(link) end
  curSuffix = id and C.SuffixOf(id, link) or nil
  return id
end
-- 1.0.2 (Taylor: "I need either Vendor, AH, Disenchant in giant bold letters on the
-- tooltip so that I can easily see what to do"): what to do with one of this item, and
-- what that pays. The same call the "Best:" line and the merchant view use.
function C.ItemCall(id)
  if type(id) ~= "number" then return nil end
  if C.IsBound and C.Item then
    local r = C.Item(id)
    if not r then return nil end
  end
  local d = C.DECall and C.DECall(id)
  if d then
    if d.call == "disenchant" then return "DISENCHANT", d.best end
    if d.call == "auction" and d.ah > 0 then return "AUCTION", d.best end
    if d.vend > 0 then return "VENDOR", d.vend end
    return nil
  end
  local route, best = C.BestRoute(id, 1)
  if not route or route == "KEEP" then return nil end
  if route == "VENDOR" then
    local v = C.VendorPrice(id)
    if not (v and v > 0) then return nil end
    best = v
  end
  return route, best
end
local showCall, hideCall
local function handle(tip, data)
  if not C.ready or C.settings.tooltip == false then return end
  if not tip or (tip.IsForbidden and tip:IsForbidden()) then return end
  if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end -- skip comparison tooltips
  if InCombatLockdown and InCombatLockdown() then return end
  local id = idOf(tip, data)
  local key = id and (curSuffix and (id .. ":" .. curSuffix) or id)
  if not id or shown[tip] == key then return end
  shown[tip] = key
  local ok, err = pcall(addLines, tip, id)
  if not ok and C.debug then C.Print("tooltip error: " .. tostring(err)) end
  tip:Show()
  -- 0.9.9: copied straight away, in the same frame (0.9.8 waited a frame, so the
  -- game's tooltip showed for one frame every time the game refreshed it: the flash)
  if C.settings.tipOnly and tip.NumLines and tip.GetName and tip:GetName() then
    local okc = pcall(C.TipOnlyKina, tip, tip:GetName(), tip:NumLines(), id)
    if not okc then C._TipRelease(tip) end
  end
  if tip == GameTooltip then pcall(showCall, tip, id) end
end
-- 1.5.4 (Taylor): "the only thing I need to see is the part you added": with Settings >
-- "Only Kina in item tooltips" on, the lines other add-ons put under Kina's block are
-- dropped (the tooltip is rebuilt from the game's own lines and Kina's)
-- 0.9.8: "Only Kina" shows its OWN tooltip over the game's: the item's own lines and
-- Kina's block, copied once. The game's tooltip stays where it is, invisible, so other
-- add-ons can keep adding to it without anything being rebuilt, hidden or resized under
-- them (each of those made the tooltip flash).
local kt -- Kina's item tooltip
local active = setmetatable({}, { __mode = "k" })
local function kinaTip()
  if not kt then
    kt = CreateFrame("GameTooltip", "KinaItemTooltip", UIParent, "GameTooltipTemplate")
    kt:SetFrameStrata("TOOLTIP")
  end
  return kt
end
local function release(tip)
  if active[tip] then
    active[tip] = nil -- (before SetAlpha: the hold hook below must not catch this one)
    if kt then kt:Hide() end
    tip:SetAlpha(1)
  end
end
C._TipRelease = release
-- the big call: Kina's own small frame sitting on top of the tooltip (nothing of the
-- game's tooltip is changed). It follows the tooltip and goes away with it.
local banner
local CALL = { VENDOR = { "VENDOR", 1.00, 0.82, 0.20 }, AUCTION = { "AUCTION HOUSE", 0.74, 0.58, 1.00 }, DISENCHANT = { "DISENCHANT", 0.49, 0.99, 0.00 } }
hideCall = function() if banner then banner:Hide(); banner.tip = nil end end
C._TipCallHide = hideCall
function C.TipCallShown() return banner and banner:IsShown() and banner.word or nil end
showCall = function(tip, id)
  if C.settings.tipCall == false then return hideCall() end
  local route, best = C.ItemCall(id)
  local c = route and CALL[route]
  if not c then return hideCall() end
  if not banner then
    banner = CreateFrame("Frame", "KinaTipCall", UIParent)
    banner:SetFrameStrata("TOOLTIP"); banner:SetSize(180, 32)
    if banner.SetClampedToScreen then banner:SetClampedToScreen(true) end
    local bg = banner:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.03, 0.03, 0.04, 0.94)
    banner.bar = banner:CreateTexture(nil, "BORDER"); banner.bar:SetPoint("BOTTOMLEFT"); banner.bar:SetPoint("BOTTOMRIGHT"); banner.bar:SetHeight(3)
    banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); banner.text:SetPoint("LEFT", 10, 1)
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if banner.text.SetFont then pcall(banner.text.SetFont, banner.text, font, 22, "THICKOUTLINE") end
    banner.val = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); banner.val:SetPoint("LEFT", banner.text, "RIGHT", 10, 0)
    C.GuardScript(banner, "OnUpdate", "tooltip call", function(self)
      local t = self.tip
      if not t or not t:IsShown() or shown[t] == nil then self:Hide(); self.tip = nil; return end
      local host = (active[t] and kt and kt:IsShown()) and kt or t
      if host ~= self.host then self.host = host; self:ClearAllPoints(); self:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 0, -2) end
    end)
  end
  banner.word = c[1]
  banner.text:SetText(c[1]); banner.text:SetTextColor(c[2], c[3], c[4])
  banner.bar:SetColorTexture(c[2], c[3], c[4], 0.9)
  banner.val:SetText(best and best > 0 and C.Money(math.floor(best)) or "")
  local tw = (banner.text.GetStringWidth and banner.text:GetStringWidth() or 120) + (banner.val.GetStringWidth and banner.val:GetStringWidth() or 40)
  banner:SetWidth(math.max(120, tw + 32))
  local host = (active[tip] and kt and kt:IsShown()) and kt or tip
  banner.tip, banner.host = tip, host
  banner:ClearAllPoints(); banner:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 0, -2)
  banner:Show()
end
function C.TipOnlyKina(tip, name, keep, id)
  if tip ~= GameTooltip or not tip:IsShown() or shown[tip] ~= id then return release(tip) end
  local rows = {}
  for i = 1, keep do
    local L, R = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
    local lt = L and L:GetText()
    if lt and issecretvalue and issecretvalue(lt) then return release(tip) end
    local rt = R and R:IsShown() and R:GetText() or nil
    if rt and issecretvalue and issecretvalue(rt) then rt = nil end
    local lr, lg, lb = 1, 1, 1; if L then lr, lg, lb = L:GetTextColor() end
    local rr, rg, rb = 1, 1, 1; if R then rr, rg, rb = R:GetTextColor() end
    -- the game draws the sell price with coins next to the text: keep it as text
    if lt and SELL_PRICE and lt:find(SELL_PRICE, 1, true) and C.VendorPrice then
      local v = C.VendorPrice(id); if v and v > 0 then lt = SELL_PRICE .. " " .. C.Money(v) end
    end
    rows[i] = { lt or " ", rt, lr, lg, lb, rr, rg, rb }
  end
  local k = kinaTip()
  k:SetOwner(UIParent, "ANCHOR_NONE")
  k:ClearAllPoints(); k:SetPoint("TOPLEFT", tip, "TOPLEFT", 0, 0)
  k:ClearLines()
  for _, r in ipairs(rows) do
    if r[2] and r[2] ~= "" then k:AddDoubleLine(r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8])
    else k:AddLine(r[1], r[3], r[4], r[5], #r[1] > 48) end
  end
  k:Show()
  active[tip] = true
  tip:SetAlpha(0)
end

C._TooltipAdd = function(tip, id, sfx) curSuffix = sfx; return addLines(tip, id) end -- for tests
C._TipCallShow = function(tip, id) return showCall(tip, id) end
local hooked = false
local function install()
  if hooked then return end
  hooked = true
  for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tip and tip.HookScript then
      -- 0.9.9: a refresh (the game redraws bag items' tooltips several times a second)
      -- clears and refills the tooltip in one go. Kina's tooltip and the hidden game one
      -- stay as they are through it; only if the refill wasn't an item does it let go.
      tip:HookScript("OnTooltipCleared", C.Safe("tooltip clear", function(self) shown[self] = nil; if banner and banner.tip == self then hideCall() end end))
      tip:HookScript("OnHide", C.Safe("tooltip hide", function(self) shown[self] = nil; release(self); if banner and banner.tip == self then hideCall() end end))
      -- 0.9.17 (Taylor: loot-roll tooltips showed both at once): some tooltips (a loot
      -- roll, the AH) are refilled every frame, and their data can land a frame after the
      -- clear. Kina only lets go when the tooltip is no longer showing an item at all, and
      -- holds the game's tooltip invisible against anything that shows it again.
      local function stillItem(self)
        local ok, _, link = pcall(self.GetItem, self)
        return ok and link ~= nil
      end
      tip:HookScript("OnUpdate", C.Safe("tooltip hold", function(self)
        if not active[self] then return end
        if not C.settings.tipOnly or (shown[self] == nil and not stillItem(self)) then release(self); return end
        if self:GetAlpha() > 0 then self:SetAlpha(0) end
      end))
      if hooksecurefunc then
        local guard
        local hold = C.Safe("tooltip show", function(self) if active[self] and not guard and self:GetAlpha() > 0 then guard = true; self:SetAlpha(0); guard = nil end end)
        hooksecurefunc(tip, "Show", hold)
        hooksecurefunc(tip, "SetAlpha", hold)
      end
    end
  end
  local TDP = TooltipDataProcessor
  if TDP and TDP.AddLinePostCall and Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice then
    TDP.AddLinePostCall(Enum.TooltipDataLineType.SellPrice, C.Safe("tooltip price", function(tip) local _, d = pcall(function() return tip.GetPrimaryTooltipData and tip:GetPrimaryTooltipData() end); handle(tip, d) end))
  end
  if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, C.Safe("tooltip item", handle))
  else
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
      if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", C.Safe("tooltip item", function(self) handle(self) end)) end
    end
  end
end
-- registered as soon as Kina loads (not at INIT), so it runs ahead of later hooks
install()

function C.ToggleTooltip()
  C.settings.tooltip = (C.settings.tooltip == false)
  C.Print("item tooltip prices: " .. (C.settings.tooltip and "on" or "off"))
end
