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

function CP.On() return not (C.settings and C.settings.craftPrices == false) end

local function T() return C.Transport end
local function homeTag()
  local t = T()
  local s = t and t.HomeShort and t.HomeShort() or "SW"
  return s == "OG" and "AH · OG/UC" or "AH · SW/IF"
end
-- the source tags, colored (purple = your house, pink = Booty Bay / Gadgetzan, blue = vendor)
function CP.Tag(where)
  if where == "home" then return PURPLE .. homeTag() .. "|r" end
  if where == "bb" then return PINK .. "AH · BB/GZ|r" end
  return BLUE .. "Vendor|r"
end
local function short(where) return where == "vendor" and "Vendor" or "AH" end

------------------------------------------------------------------ prices
-- the cheapest way to buy one: price, where ("home" | "bb" | "vendor")
function CP.Buy(id)
  local best, where
  local function take(p, w) if p and p > 0 and (not best or p < best) then best, where = p, w end end
  local mi = C.MarketItem and C.MarketItem(id)
  if mi and (mi.n or 0) > 0 then take(mi.m, "home") end
  local t = T()
  local bb = t and t.NeutralItem and t.NeutralItem(id)
  if bb and (bb.n or 0) > 0 then take(bb.m, "bb") end
  if C.MerchantPrice then take((C.MerchantPrice(id)), "vendor") end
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
    if net and price then out[#out + 1] = { where = "home", price = price, net = net } end
    if t and t.BBNet then
      local n2, p2 = t.BBNet(id)
      if n2 and p2 then out[#out + 1] = { where = "bb", price = p2, net = n2 } end
    end
  end
  local v = C.VendorPrice and C.VendorPrice(id)
  if v and v > 0 then out[#out + 1] = { where = "vendor", price = v, net = v } end
  table.sort(out, function(a, b) return a.net > b.net end)
  return out
end

-- one recipe ({ out, n, reagents = { [item] = qty } }), per finished item:
-- { cost, missing, reagents = { { id, qty, price, where } }, sells, ready, readyWhere, verdict }
-- verdict: { kind = "sell", where, gross, net } | { kind = "buy", where, save } | nil
function CP.Recipe(r)
  if not (r and r.out and r.reagents) then return nil end
  local n = math.max(1, r.n or 1)
  local x = { reagents = {}, missing = 0, cost = 0 }
  for id, q in pairs(r.reagents) do
    local p, w = CP.Buy(id)
    x.reagents[#x.reagents + 1] = { id = id, qty = q, price = p, where = w }
    if p then x.cost = x.cost + p * q else x.missing = x.missing + 1 end
  end
  x.cost = x.cost / n
  x.sells = CP.Sells(r.out)
  x.ready, x.readyWhere = CP.Buy(r.out)
  if x.missing > 0 then x.cost = nil; return x end
  if x.ready and x.ready < x.cost then
    x.verdict = { kind = "buy", where = x.readyWhere, save = x.cost - x.ready }
  else
    local s = x.sells[1]
    if s and s.net > x.cost then x.verdict = { kind = "sell", where = s.where, gross = s.price - x.cost, net = s.net - x.cost } end
  end
  return x
end

-- the recipe line's tag: "Sell AH 23c (20c)" in green, "Buy AH 23c" in red, or nil
function CP.LineText(x)
  local v = x and x.verdict
  if not v then return nil end
  if v.kind == "buy" then return RED .. "Buy " .. short(v.where) .. " " .. C.Money(v.save) .. "|r" end
  if v.where == "vendor" then return GREEN .. "Sell Vendor " .. C.Money(v.net) .. "|r" end
  return GREEN .. "Sell AH " .. C.Money(v.gross) .. " (" .. C.Money(v.net) .. ")|r"
end

-- the block under the reagents
function CP.BlockText(x, name)
  if not x then return nil end
  local L = {}
  L[#L + 1] = GREY .. "Cost to make|r  " .. (x.cost and ("|cffffffff" .. C.Money(x.cost) .. "|r") or (GREY .. "a reagent has no price yet|r"))
  L[#L + 1] = GOLD .. (name or "This item") .. ":|r"
  for i, s in ipairs(x.sells) do
    L[#L + 1] = GREY .. (i == 1 and "Sell  " or "         ") .. "|r|cffffffff" .. C.Money(s.price) .. "|r " .. CP.Tag(s.where)
      .. (s.where ~= "vendor" and (GREY .. "  keep " .. C.Money(s.net) .. "|r") or "")
  end
  if #x.sells == 0 then L[#L + 1] = GREY .. "Sell  no price yet|r" end
  if x.ready then L[#L + 1] = GREY .. "Buy   |r|cffffffff" .. C.Money(x.ready) .. "|r " .. CP.Tag(x.readyWhere) end
  local v = x.verdict
  if v and v.kind == "buy" then
    L[#L + 1] = RED .. "Buy it: " .. C.Money(v.save) .. " cheaper than crafting it|r"
  elseif v then
    L[#L + 1] = GREEN .. "Craft it: +" .. C.Money(v.net) .. " each" .. (v.where ~= "vendor" and " after the AH's cut" or " at the vendor") .. "|r"
  end
  local pd = C.Discoveries and C.Discoveries.PerDay and x.out and C.Discoveries.PerDay(x.out)
  if pd then L[#L + 1] = GREY .. (C.Discoveries.SellsText and C.Discoveries.SellsText(pd) or "") .. "|r" end
  return table.concat(L, "\n")
end

------------------------------------------------------------------ the window
local function profFrame()
  for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
    local f = rawget(_G, n)
    if f and f.IsShown and f:IsShown() then return f end
  end
end
CP.Frame = profFrame

local byName, byNameAt
local function recipes()
  local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
  if byName and byNameAt == cat then return byName end
  byName, byNameAt = {}, cat
  for spell, r in pairs(cat) do
    if type(r) == "table" and r.name and r.out and r.reagents then byName[r.name] = r; r.spell = r.spell or spell end
  end
  return byName
end
local function clean(s)
  if type(s) ~= "string" then return nil end
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " ")
  s = s:gsub("%s*%(%d+%)%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return s
end
local function itemName(id)
  local r = C.Item and C.Item(id)
  if r and r.name then return r.name end
  if GetItemInfo then local n = GetItemInfo(id); return n end
end

-- every visible font string under the window
local function texts(f, out, depth)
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
local function label(anchorTo, point, rel, dx, dy, text, justify)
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
  if top then h:SetParent(top); h:SetFrameStrata(top:GetFrameStrata()); h:SetFrameLevel(top:GetFrameLevel() + 50) end
  h:Show()
  fs:ClearAllPoints()
  fs:SetPoint(point, anchorTo, rel, dx, dy)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetText(text)
  fs:Show()
  return fs
end
function CP.Shown() local n = 0; for i = 1, used do if pool[i] and pool[i]:IsShown() then n = n + 1 end end; return n end
local function hideRest(from)
  for i = from + 1, #pool do pool[i]:Hide(); pool[i].holder:Hide() end
end

function CP.Draw()
  used = 0
  local top = CP.On() and profFrame()
  if not top then hideRest(0); return end
  local names = recipes()
  local all = {}
  texts(top, all, 0)
  local mid = (top:GetLeft() or 0) + (top:GetWidth() or 0) * 0.4
  -- the selected recipe: its name in the detail side, in the largest type
  local sel, selFS, selSize = nil, nil, 0
  local lines = {}
  for _, fs in ipairs(all) do
    local t = clean(fs:GetText())
    local r = t and names[t]
    if r then
      local left = fs:GetLeft() or 0
      local _, size = fs:GetFont()
      if left >= mid then
        if (size or 0) > selSize then sel, selFS, selSize = r, fs, size or 0 end
      else lines[#lines + 1] = { fs = fs, r = r } end
    end
  end
  -- the recipe list: a tag at the right end of each line
  for _, l in ipairs(lines) do
    local x = CP.Recipe(l.r)
    local txt = CP.LineText(x)
    if txt then
      local row = l.fs:GetParent()
      if row and row.GetRight and row:GetRight() and row:GetRight() < mid + 40 then
        label(row, "RIGHT", "RIGHT", -6, 0, txt, "RIGHT")
      else
        label(l.fs, "LEFT", "RIGHT", 6, 0, txt)
      end
    end
  end
  -- the selected recipe: each reagent, then the block under the reagents
  if sel then
    local x = CP.Recipe(sel)
    if x then
      x.out = sel.out
      local lowest
      for _, rg in ipairs(x.reagents) do
        local nm = itemName(rg.id)
        if nm then
          for _, fs in ipairs(all) do
            local t = clean(fs:GetText())
            if t and (fs:GetLeft() or 0) >= mid and (t == nm or t:sub(-#nm - 1) == " " .. nm) then
              local txt = rg.price and ("|cffffffff" .. C.Money(rg.price) .. "|r " .. CP.Tag(rg.where)) or (GREY .. "no price|r")
              label(fs, "LEFT", "RIGHT", 10, 0, txt)
              local row = fs:GetParent() or fs
              local b = row.GetBottom and row:GetBottom()
              if b and (not lowest or b < (lowest:GetBottom() or 0)) then lowest = row end
              break
            end
          end
        end
      end
      local anchor = lowest or selFS
      local block = CP.BlockText(x, sel.name)
      if block then label(anchor, "TOPLEFT", "BOTTOMLEFT", 0, -10, block) end
    end
  end
  hideRest(used)
end

-- while a profession window is open: redrawn a few times a second (selection, scrolling and
-- new scans all show up on the next pass); nothing runs while it's closed
local drv = CreateFrame("Frame")
drv.kinaCP = true
local acc = 0
drv:SetScript("OnUpdate", function(_, el)
  acc = acc + (el or 0)
  if acc < 0.35 then return end
  acc = 0
  if not C.ready then return end
  if profFrame() then pcall(CP.Draw) elseif used > 0 or (pool[1] and pool[1]:IsShown()) then hideRest(0); used = 0 end
end)
