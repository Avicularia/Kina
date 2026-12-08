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
function CP.Cheapest(id, depth, memo)
  memo = memo or {}
  local key = id .. ":" .. (depth or 0)
  if memo[key] ~= nil then return memo[key] or nil end
  memo[key] = false -- (a recipe loop can't recurse forever)
  local p, w = CP.Buy(id)
  local best = { price = p, where = w, buy = p, buyWhere = w }
  if (depth or 0) > 0 then
    for _, r in ipairs(makers(id) or {}) do
      local skill = r.prof and C.MySkill and C.MySkill(r.prof)
      if skill and skill >= (r.l or 0) then
        local cost, ok = 0, true
        for mat, q in pairs(r.reagents) do
          local c = CP.Cheapest(mat, depth - 1, memo)
          if c and c.price then cost = cost + c.price * q else ok = false; break end
        end
        if ok then
          cost = cost / math.max(1, r.n or 1)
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

-- one recipe ({ out, n, reagents = { [item] = qty } }), per finished item:
-- { cost, missing, reagents = { { id, qty, price, where, path } }, sells, ready, readyWhere, verdict }
-- verdict: { kind = "sell", where, gross, net } | { kind = "buy", where, save } | nil
function CP.Recipe(r)
  if not (r and r.out and r.reagents) then return nil end
  local n = math.max(1, r.n or 1)
  local x = { reagents = {}, missing = 0, cost = 0, out = r.out, recipe = r }
  local memo = {}
  for id, q in pairs(r.reagents) do
    local c = CP.Cheapest(id, 1, memo)
    x.reagents[#x.reagents + 1] = { id = id, qty = q, price = c and c.price, where = c and c.where, path = c }
    if c and c.price then x.cost = x.cost + c.price * q else x.missing = x.missing + 1 end
  end
  table.sort(x.reagents, function(a, b) return a.id < b.id end)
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

-- the block under the reagents: { { text, click = function } } lines
function CP.BlockLines(x, name)
  if not x then return nil end
  local L = {}
  local function add(t, click) L[#L + 1] = { text = t, click = click } end
  local r = x.recipe
  if r then
    if known(r) then add(GREEN .. "Blueprint: known|r")
    else add(RED .. "Needs the |r|cff6ab0ff[blueprint]|r", function() CP.ShowBlueprint(r) end) end
  end
  local anyPrice = false
  for _, rg in ipairs(x.reagents) do if rg.price then anyPrice = true end end
  if not anyPrice then
    add(GREY .. "No prices yet: open the auction house once (or wait for a Kina scan) and they fill in.|r")
    return L
  end
  add(GREY .. "Cost to make (cheapest path)|r  " .. (x.cost and ("|cffffffff" .. C.Money(x.cost) .. "|r") or (GREY .. "a reagent has no price yet|r")))
  for _, rg in ipairs(x.reagents) do
    local c = rg.path
    local nm = itemName(rg.id) or ("item " .. rg.id)
    if c and c.where == "craft" then
      add(GREY .. "  " .. nm .. ":|r craft " .. C.Money(c.price) .. (c.buy and (GREY .. " (buy " .. C.Money(c.buy) .. " " .. CP.Tag(c.buyWhere) .. GREY .. ")|r") or "")
        .. GREY .. " · blueprint: |r" .. GREEN .. "known|r")
    end
    if c and c.alt then
      local ar = c.alt.recipe
      add(GREY .. "  " .. nm .. ": crafting it would be " .. C.Money(c.alt.price) .. ", needs the |r|cff6ab0ff[blueprint]|r", function() CP.ShowBlueprint(ar) end)
    end
  end
  add(GOLD .. (name or "This item") .. ":|r")
  for i, s in ipairs(x.sells) do
    add(GREY .. (i == 1 and "Sell  " or "         ") .. "|r|cffffffff" .. C.Money(s.price) .. "|r " .. CP.Tag(s.where)
      .. (s.where ~= "vendor" and (GREY .. "  keep " .. C.Money(s.net) .. "|r") or ""))
  end
  if #x.sells == 0 then add(GREY .. "Sell  no price yet|r") end
  if x.ready then add(GREY .. "Buy   |r|cffffffff" .. C.Money(x.ready) .. "|r " .. CP.Tag(x.readyWhere)) end
  local v = x.verdict
  if v and v.kind == "buy" then add(RED .. "Buy it: " .. C.Money(v.save) .. " cheaper than crafting it|r")
  elseif v then add(GREEN .. "Craft it: +" .. C.Money(v.net) .. " each" .. (v.where ~= "vendor" and " after the AH's cut" or " at the vendor") .. "|r") end
  local pd = C.Discoveries and C.Discoveries.PerDay and x.out and C.Discoveries.PerDay(x.out)
  if pd then add(GREY .. (C.Discoveries.SellsText and C.Discoveries.SellsText(pd) or "") .. "|r") end
  return L
end
function CP.BlockText(x, name)
  local L = CP.BlockLines(x, name)
  if not L then return nil end
  local t = {}
  for _, l in ipairs(L) do t[#t + 1] = l.text end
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
local function label(anchorTo, point, rel, dx, dy, text, justify, click)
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
  -- a clickable line (the [blueprint] links): a button over the text
  if click then
    if not fs.btn then
      fs.btn = CreateFrame("Button", nil, h)
      fs.btn.kinaCP = true
      fs.btn:SetScript("OnEnter", function(b) if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:SetText("Where to get the blueprint"); GameTooltip:Show() end end)
      fs.btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    fs.btn:ClearAllPoints(); fs.btn:SetAllPoints(fs); fs.btn:SetFrameLevel(h:GetFrameLevel() + 2)
    fs.btn:SetScript("OnClick", click); fs.btn:Show()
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
  if not v then return nil end
  if v.kind == "buy" then return RED .. "Buy " .. C.Money(v.save) .. "|r" end
  return GREEN .. "+" .. C.Money(v.net) .. "|r"
end

function CP.Draw()
  used = 0
  local top = CP.On() and profFrame()
  if not top then hideRest(0); return end
  local names = recipes()
  local all = {}
  texts(top, all, 0)
  -- 2.5.0 review: the window's own width can't be trusted to split list from detail (a client can
  -- size the frame bigger than what you see), so Kina reads the layout: the selected recipe is
  -- the recipe name in the largest type, and everything left of it is the recipe list
  local matches, sel, selFS, selSize = {}, nil, nil, 0
  for _, fs in ipairs(all) do
    local t = clean(fs:GetText())
    local r = t and names[t]
    if r then
      local _, size = fs:GetFont()
      matches[#matches + 1] = { fs = fs, r = r, size = size or 0 }
      if (size or 0) > selSize then sel, selFS, selSize = r, fs, size or 0 end
    end
  end
  -- (one size everywhere means no title is showing: then it's all list)
  local split = math.huge
  if selFS then
    local smaller = false
    for _, m in ipairs(matches) do if m.size < selSize - 0.5 then smaller = true; break end end
    if smaller or #matches == 1 then split = (selFS:GetLeft() or 0) - 8 else sel, selFS = nil, nil end
  end
  -- the recipe list: a tag at the right end of each line (the short form when the name is long)
  for _, m in ipairs(matches) do
    local left = m.fs:GetLeft() or 0
    if m.fs ~= selFS and left < split then
      local x = CP.Recipe(m.r)
      local txt = CP.LineText(x)
      if txt then
        local row = m.fs:GetParent()
        local rr = row and row.GetRight and row:GetRight()
        if rr and rr < split + 40 then
          local tag = label(row, "RIGHT", "RIGHT", -6, 0, txt, "RIGHT")
          local nameEnd = left + (m.fs.GetStringWidth and m.fs:GetStringWidth() or 0)
          if nameEnd + (tag.GetStringWidth and tag:GetStringWidth() or 0) + 10 > rr - 6 then tag:SetText(CP.LineShort(x)) end
        else
          label(m.fs, "LEFT", "RIGHT", 6, 0, txt)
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
      for _, rg in ipairs(x.reagents) do
        local nm = itemName(rg.id)
        if nm then
          -- the reagent's line ("0/3 Solid Blasting Powder"); a bare name only if it isn't a list line
          local hit
          for _, fs in ipairs(all) do
            local t = clean(fs:GetText())
            if t and fs ~= selFS and (fs:GetLeft() or 0) >= split then
              if t:match("^%d+/%d+%s") and t:sub(-#nm) == nm then hit = fs; break end
              if not hit and t == nm then hit = fs end
            end
          end
          if hit then
            local txt = rg.price and ((rg.qty > 1 and (rg.qty .. " × ") or "") .. "|cffffffff" .. C.Money(rg.price) .. "|r " .. CP.Tag(rg.where)) or (GREY .. "no price|r")
            label(hit, "LEFT", "RIGHT", 10, 0, txt)
            local row = hit:GetParent() or hit
            local b = row.GetBottom and row:GetBottom()
            if b and (not lowest or b < (lowest:GetBottom() or 0)) then lowest = row end
          end
        end
      end
      local anchor = lowest or selFS
      local lines = CP.BlockLines(x, sel.name) or {}
      -- keep it inside the window: if it would run into the buttons at the bottom, the extra sell
      -- lines and sales note go first
      local room = ((anchor.GetBottom and anchor:GetBottom()) or 0) - (((top.GetBottom and top:GetBottom()) or 0) + 40)
      if room > 0 and #lines * 14 > room then
        local keep = {}
        for _, l in ipairs(lines) do if not l.text:find("^" .. GREY .. "         ") and not l.text:find("sell a day") then keep[#keep + 1] = l end end
        lines = keep
      end
      local prev
      for i, l in ipairs(lines) do
        if i == 1 then prev = label(anchor, "TOPLEFT", "BOTTOMLEFT", 0, -10, l.text, nil, l.click)
        else prev = label(prev, "TOPLEFT", "BOTTOMLEFT", 0, -2, l.text, nil, l.click) end
      end
    end
  end
  hideRest(used)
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
  if profFrame() then
    local ok, err = pcall(CP.Draw)
    -- (2.4.3: a failure says so once, instead of showing nothing)
    if not ok and not CP.saidErr then CP.saidErr = true; C.Print("profession prices hit an error (type /kina craftcheck and send it to the developer): " .. tostring(err)) end
  elseif used > 0 or (pool[1] and pool[1]:IsShown()) then hideRest(0); used = 0 end
end)
