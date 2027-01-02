-- Kina





local _, C = ...
local GetItemInfo, GetItemInfoInstant, GetItemIcon = C.GetItemInfo, C.GetItemInfoInstant, C.GetItemIcon
local P = {}
C.Prices = P

local ROWS, ROW_H = 16, 20
local CAT_ROWS = 21
local W, H = 860, 540
local GOLD, GREY, WHITE = "|cffffc54a", "|cff9d9d9d", "|cffffffff"




local function blizzCats()
  if not _G.AuctionCategories then
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuctionHouseUI") end
  end
  return _G.AuctionCategories
end
P.BlizzCats = blizzCats
local function skipCat(cat)
  return cat.HasFlag and (cat:HasFlag("WOW_TOKEN_FLAG") or cat:HasFlag("WOW_TOKEN"))
end

local function invType(e)
  local r = e.r or {}
  if r.inv == nil and C_Item and C_Item.GetItemInventoryTypeByID then
    local ok, v = pcall(C_Item.GetItemInventoryTypeByID, e.id)
    r.inv = (ok and v) or false
  end
  return r.inv or nil
end
local POOR = Enum and Enum.AuctionHouseFilter and Enum.AuctionHouseFilter.PoorQuality

local function inCat(e, cat)
  local r = e.r or {}
  if cat.implicitFilter and POOR and cat.implicitFilter == POOR and (r.q or -1) ~= 0 then return false end
  local fl = cat.filters
  if not fl or #fl == 0 then return true end
  for _, f in ipairs(fl) do
    if (f.classID == nil or f.classID == r.cls) and (f.subClassID == nil or f.subClassID == r.sub)
      and (f.inventoryType == nil or f.inventoryType == invType(e)) then return true end
  end
  return false
end
P.InCat = inCat

local CATS = { 2, 4, 1, 0, 7, 6, 11, 9, 5, 12, 15 }
local CAT_NAME = { [0] = "Consumables", [1] = "Containers", [2] = "Weapons", [4] = "Armor", [5] = "Reagents",
  [6] = "Projectiles", [7] = "Trade Goods", [9] = "Recipes", [11] = "Quivers", [12] = "Quest Items", [15] = "Miscellaneous" }
local function fallbackCats()
  local out = {}
  for _, cls in ipairs(CATS) do out[#out + 1] = { name = CAT_NAME[cls], filters = { { classID = cls } } } end
  return out
end
local QUAL = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local QCOL = { [0] = "|cff9d9d9d", "|cffffffff", "|cff1eff00", "|cff0070dd", "|cffa335ee", "|cffff8000" }

local state = { cat = nil, path = nil, expanded = {}, catOffset = 0, text = "", minL = nil, maxL = nil, minQ = nil, sort = "low", desc = false, offset = 0, sel = nil,
  house = "home" }
local function neutral() return state.house == "neutral" end

local function scanOf(who) return who and "another Kina's scan" or "your scan" end
P.state = state



local cache, cacheAt
local cacheHouse
local function collect()
  local now = GetTime and GetTime() or 0
  if cache and cacheAt and now - cacheAt < 10 and cacheHouse == state.house then return cache end
  cacheHouse = state.house

  if neutral() then
    local out = {}
    local Tr = C.Transport
    local items, t, who = nil, nil, nil
    if Tr and Tr.NeutralBrowse then items, t, who = Tr.NeutralBrowse() end
    for id, mi in pairs(items or {}) do
      if type(mi) == "table" and (mi.m or mi.md or mi.d or mi.any) then out[#out + 1] = { id = id, r = C.Item(id), mi = mi, who = who, t = t } end
    end
    cache, cacheAt = out, now
    return out
  end
  local ids = {}
  for id in pairs(C.market and C.market.items or {}) do ids[id] = true end
  local S = C.Share
  local d = S and S.DB and S.DB()
  local mk = C.MarketKey and C.MarketKey()
  for _, a in pairs(d and d.authors or {}) do
    local m = a.market
    if m and m.mkey == mk and m.items then for id in pairs(m.items) do ids[id] = true end end
  end
  local out = {}
  for id in pairs(ids) do
    local mi, who, t
    if S and S.MarketItem then mi, who, t = S.MarketItem(id) end
    if not mi then mi = C.market.items and C.market.items[id]; t = C.market.scanTime end


    if mi and (mi.m or mi.md or mi.d or mi.any) then
      local r = C.Item(id)
      out[#out + 1] = { id = id, r = r, mi = mi, who = who, t = t }
    end
  end
  cache, cacheAt = out, now
  return out
end
function P.Invalidate() cache = nil end

local function lowest(e) return e.mi.m or e.mi.d or e.mi.md or e.mi.any or 0 end

local function rolledOnly(e) return not e.roll and not e.mi.m and e.mi.any and true or false end
local function avail(e) return (e.mi.q or 0) + (e.roll and 0 or (e.mi.sxq or 0)) end

local function rollsOf(e)
  if e.roll then return nil end
  if e.mi.sxn then return e.mi.sxn, e.t, e.who, e.mi end
  if neutral() then return nil end
  local own = C.market and C.market.items and C.market.items[e.id]
  if own and own.sxn then return own.sxn, own.t or C.market.scanTime, nil, own end
end




P.MOVE_PCT, P.MOVE_MIN = 0.10, 100
local AMBER = "|cffffb030"
local UP = "|TInterface\\Buttons\\Arrow-Up-Up:11:11:0:-2|t"
local DOWN = "|TInterface\\Buttons\\Arrow-Down-Up:11:11:0:-2|t"
function P.Moved(id, now, t)
  if not (id and now and now > 0 and C.db) then return nil end
  C.db.kpSeen = type(C.db.kpSeen) == "table" and C.db.kpSeen or {}
  local s = C.db.kpSeen[id]
  t = t or 0
  if not s then C.db.kpSeen[id] = { p = now, t = t, at = C.Now() }; return nil end
  if t > (s.t or 0) then s.prev, s.p, s.t = s.p, now, t end
  s.at = C.Now()
  local was = s.prev
  if not was or was <= 0 then return nil end
  local d = now - was
  if math.abs(d) >= P.MOVE_MIN and math.abs(d) / was >= P.MOVE_PCT then return d > 0 and 1 or -1, was end
  return nil
end
function P.MovedMark(dir) return dir == 1 and UP or dir == -1 and DOWN or "" end
local function prune()
  local t = C.db and C.db.kpSeen
  if type(t) ~= "table" then return end
  local cut = C.Now() - 14 * 86400
  for id, s in pairs(t) do if type(s) ~= "table" or (s.at or 0) < cut then t[id] = nil end end
end


local function typical(e)
  if e.roll or rolledOnly(e) then return 0 end
  if not e.wk then
    local book = neutral() and C.Transport and C.Transport.Book and C.Transport.Book() or nil
    e.wk = C.WeekAvg and C.WeekAvg(e.id, book) or e.mi.m or 0
  end
  return e.wk
end
local function vendor(e) return (C.VendorPrice and C.VendorPrice(e.id)) or 0 end
local function level(e) return (e.r and (e.r.rl or 0)) or 0 end
local function qual(e) return (e.r and e.r.q) or -1 end
local function name(e) return ((e.r and e.r.name) or ("item " .. e.id)) .. (e.roll and (" " .. e.roll) or "") end
local function low(e) if not e.ln then e.ln = name(e):lower() end return e.ln end




local function crossLow(e)
  if neutral() then
    local mi = C.MarketItem and C.MarketItem(e.id)
    if e.roll then local r = mi and mi.sxn and mi.sxn[e.roll]; return r and r[1] or 0 end
    return (mi and mi.m) or 0
  end
  local b = C.Transport and C.Transport.NeutralItem and C.Transport.NeutralItem(e.id)
  if e.roll then local r = b and b.sxn and b.sxn[e.roll]; return r and r[1] or 0 end
  return (b and b.m) or 0
end
local SORTS = {
  name = function(a, b) return low(a) < low(b) end,
  lvl = function(a, b) return level(a) < level(b) end,
  qty = function(a, b) return avail(a) < avail(b) end,


  low = function(a, b)
    local x, y = lowest(a), lowest(b)
    if (x == 0) ~= (y == 0) then return y == 0 end
    if x == y then return low(a) < low(b) end
    return x < y
  end,
  typ = function(a, b) return typical(a) < typical(b) end,
  vend = function(a, b) return vendor(a) < vendor(b) end,
  cross = function(a, b) return crossLow(a) < crossLow(b) end,
}

function P.List()
  local text = (state.text or ""):lower()
  local out = {}
  for _, e in ipairs(collect()) do
    local r = e.r or {}
    local ok = true
    if state.cat and not inCat(e, state.cat) then ok = false end
    if ok and state.minL and level(e) < state.minL then ok = false end
    if ok and state.maxL and level(e) > state.maxL then ok = false end
    if ok and state.minQ and qual(e) < state.minQ then ok = false end
    if ok and text ~= "" then

      local hit = low(e):find(text, 1, true)
      local rolls, t, who, src = rollsOf(e)
      if hit and not (rolls and rolledOnly(e)) then out[#out + 1] = e end
      if rolls then
        e.rows = e.rows or {}
        for suf, v in pairs(rolls) do
          local x = e.rows[suf]
          if not x then
            x = { id = e.id, r = e.r, roll = suf, base = e, who = who, t = (src.sxt and src.sxt[suf]) or t, mi = { m = v[1], q = v[2] } }
            e.rows[suf] = x
          end
          if low(x):find(text, 1, true) then out[#out + 1] = x end
        end
      end
    elseif ok then out[#out + 1] = e end
  end
  local f = SORTS[state.sort] or SORTS.name
  table.sort(out, function(a, b)
    if state.desc then return f(b, a) end
    return f(a, b)
  end)
  return out
end

local function ago(t)
  if not t or t <= 0 then return "never" end
  local s = math.max(0, (C.Now and C.Now() or time()) - t)
  if s < 3600 then return math.floor(s / 60) .. "m ago" end
  if s < 86400 then return math.floor(s / 3600) .. "h ago" end
  return math.floor(s / 86400) .. "d ago"
end


local f
local function btn(parent, text, w, h, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 20); b:SetText(text)
  if C.Skin and C.Skin.Button then C.Skin.Button(b) end
  b:SetScript("OnClick", fn)
  return b
end
local function edit(parent, w, numeric)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 20); e:SetAutoFocus(false)
  if numeric and e.SetNumeric then e:SetNumeric(true) end
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return e
end

local function build()
  if f then return f end
  f = CreateFrame("Frame", "KinaPrices", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 20)
  f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true)
  local function stopMove(self) self:StopMovingOrSizing(); C.dragging = nil; if C.SavePos then C.SavePos(self, "prices") end end
  if C.RestorePos then C.RestorePos(f, "prices", "CENTER", UIParent, "CENTER", 0, 20) end


  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then
    C.Skin.Frame(f, 20)

    if C.IronGrab then C.IronGrab(f, function() C.dragging = f; f:StartMoving() end, function() stopMove(f) end, { outset = 14, grip = 0 }) end
  elseif f.SetBackdrop then
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", stopMove)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.97); f:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
  end
  local title = C.Text(f, "OVERLAY", "GameFontNormal"); title:SetPoint("TOPLEFT", 14, -12)
  if C.Cos and C.Cos.Font then C.Cos.Font(title, 15, "") end
  title:SetText(GOLD .. "Kina prices|r"); title:SetTextColor(1, 0.78, 0.34)
  f.sub = C.Text(f, "OVERLAY", "GameFontDisableSmall"); f.sub:SetPoint("LEFT", title, "RIGHT", 12, 0)
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(f, x) end

  f.shop = btn(f, "Shopping list", 130, 20, function() if C.Shop then C.Shop.Toggle() end end)
  f.shop:SetPoint("TOPRIGHT", -36, -9)


  f.scan = btn(f, "Scan", 118, 20, function() P.Scan() end)
  f.scan:SetPoint("RIGHT", f.shop, "LEFT", -6, 0)
  f.sub:SetPoint("RIGHT", f.scan, "LEFT", -10, 0); f.sub:SetJustifyH("LEFT")
  if f.sub.SetWordWrap then f.sub:SetWordWrap(true) end
  local sh = f.scan.HookScript and "HookScript" or "SetScript"
  f.scan[sh](f.scan, "OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Get the newest prices", 1, 0.82, 0.29)
    GameTooltip:AddLine("At the auction house: scans it. Anywhere else: brings in the newest full scan from another Kina player, when there's one newer than yours.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.scan[sh](f.scan, "OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1, function() if f:IsShown() then pcall(P.ScanButton) end end) end


  local nl = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); nl:SetPoint("TOPLEFT", 16, -42); nl:SetText("Name")
  f.search = edit(f, 190); f.search:SetPoint("TOPLEFT", 16, -56)
  f.search:SetScript("OnTextChanged", function(self) state.text = self:GetText() or ""; state.offset = 0; P.Draw(); P.AskSoon() end)
  local ll = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); ll:SetPoint("TOPLEFT", 226, -42); ll:SetText("Level range")
  f.minL = edit(f, 34, true); f.minL:SetPoint("TOPLEFT", 228, -56)
  local dash = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); dash:SetPoint("LEFT", f.minL, "RIGHT", 4, 0); dash:SetText("-")
  f.maxL = edit(f, 34, true); f.maxL:SetPoint("LEFT", dash, "RIGHT", 8, 0)
  local function levels()
    state.minL = tonumber(f.minL:GetText() or ""); state.maxL = tonumber(f.maxL:GetText() or ""); state.offset = 0; P.Draw()
  end
  f.minL:SetScript("OnTextChanged", levels); f.maxL:SetScript("OnTextChanged", levels)
  local ql = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); ql:SetPoint("TOPLEFT", 330, -42); ql:SetText("Rarity")
  f.qual = btn(f, "All", 96, 20, function()
    if state.minQ == nil then state.minQ = 0 elseif state.minQ >= 5 then state.minQ = nil else state.minQ = state.minQ + 1 end
    state.offset = 0; P.Draw()
  end)
  f.qual:SetPoint("TOPLEFT", 330, -56)
  f.reset = btn(f, "Reset", 70, 20, function()
    state.cat, state.path, state.text, state.minL, state.maxL, state.minQ, state.offset, state.sel, state.selRoll = nil, nil, "", nil, nil, nil, 0, nil, nil
    state.expanded, state.catOffset = {}, 0
    f.search:SetText(""); f.minL:SetText(""); f.maxL:SetText(""); P.Draw()
  end)
  f.reset:SetPoint("LEFT", f.qual, "RIGHT", 8, 0)

  f.house = btn(f, "Faction", 96, 20, function()
    state.house = neutral() and "home" or "neutral"
    state.offset, state.sel, state.selRoll = 0, nil, nil
    cache = nil
    P.Draw()
  end)
  f.house:SetPoint("LEFT", f.reset, "RIGHT", 8, 0)
  local hook = f.house.HookScript and "HookScript" or "SetScript"
  f.house[hook](f.house, "OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Faction or neutral auction house", 1, 0.82, 0.29)
    GameTooltip:AddLine("Faction: your faction's auction house. Neutral: Booty Bay, Gadgetzan and Everlook (one house), from the newest neutral scan, yours or another Kina's. The other house's price stays in its own column.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.house[hook](f.house, "OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f.count = C.Text(f, "OVERLAY", "GameFontDisableSmall"); f.count:SetPoint("TOPRIGHT", -18, -60)


  f.catBtns = {}
  for i = 1, CAT_ROWS do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(150, 16); b:SetPoint("TOPLEFT", 14, -92 - (i - 1) * 16)
    b.t = C.Text(b, "OVERLAY", "GameFontHighlightSmall"); b.t:SetPoint("LEFT", 4, 0); b.t:SetJustifyH("LEFT"); b.t:SetWidth(144)
    b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(); b.hl:SetColorTexture(0.86, 0.6, 0.2, 0.22); b.hl:Hide()
    b:SetScript("OnEnter", function(self) if not self.sel then self.hl:Show() end end)
    b:SetScript("OnLeave", function(self) if not self.sel then self.hl:Hide() end end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, d) P.ScrollCats(d) end)
    b:SetScript("OnClick", function(self)
      local node = self.node
      if not node then state.cat, state.path = nil, nil
      elseif state.path == node.path then

        state.cat, state.path = nil, nil; state.expanded[node.path] = nil
      else
        state.cat, state.path = node.cat, node.path
        if node.cat.subCategories then state.expanded[node.path] = true end
      end
      state.offset = 0; P.Draw()
    end)
    f.catBtns[i] = b
  end
  local vline = f:CreateTexture(nil, "ARTWORK"); vline:SetColorTexture(0.52, 0.35, 0.11, 0.8); vline:SetWidth(1)
  vline:SetPoint("TOPLEFT", 172, -88); vline:SetPoint("BOTTOMLEFT", 172, 104)


  local COLS = {
    { key = "name", label = "Item", x = 182, w = 236 },
    { key = "lvl", label = "Lvl", x = 420, w = 32 },
    { key = "qty", label = "Available", x = 456, w = 64 },
    { key = "low", label = "Faction", x = 524, w = 84 },
    { key = "typ", label = "Week avg", x = 612, w = 80 },
    { key = "cross", label = "Cross-faction", x = 696, w = 86 },
    { key = "vend", label = "Vendor", x = 786, w = 60 },
  }
  P.COLS = COLS
  f.heads = {}
  for _, c in ipairs(COLS) do
    local h = CreateFrame("Button", nil, f)
    h:SetSize(c.w, 18); h:SetPoint("TOPLEFT", c.x, -88)
    h.t = C.Text(h, "OVERLAY", "GameFontNormalSmall"); h.t:SetAllPoints()
    h.t:SetJustifyH(c.key == "name" and "LEFT" or "RIGHT")
    h:SetScript("OnClick", function()
      if state.sort == c.key then state.desc = not state.desc else state.sort, state.desc = c.key, (c.key ~= "name" and c.key ~= "lvl") and false or false end
      state.offset = 0; P.Draw()
    end)
    h.key, h.label = c.key, c.label
    f.heads[#f.heads + 1] = h
  end
  local hline = f:CreateTexture(nil, "ARTWORK"); hline:SetColorTexture(0.52, 0.35, 0.11, 0.8); hline:SetHeight(1)
  hline:SetPoint("TOPLEFT", 180, -107); hline:SetPoint("TOPRIGHT", -14, -107)


  f.rows = {}
  for i = 1, ROWS do
    local r = CreateFrame("Button", nil, f)
    r:SetSize(W - 196, ROW_H); r:SetPoint("TOPLEFT", 180, -110 - (i - 1) * ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
    r.hl = r:CreateTexture(nil, "BORDER"); r.hl:SetAllPoints(); r.hl:SetColorTexture(0.86, 0.6, 0.2, 0.2); r.hl:Hide()
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 2, 0)
    r.cells = {}
    for k, c in ipairs(COLS) do
      local fs = C.Text(r, "OVERLAY", "GameFontHighlightSmall")
      local x0 = c.x - 180 + (k == 1 and 22 or 0)
      fs:SetPoint("LEFT", r, "LEFT", x0, 0); fs:SetWidth(c.w - (k == 1 and 22 or 0))
      fs:SetJustifyH(k == 1 and "LEFT" or "RIGHT")
      if fs.SetWordWrap then fs:SetWordWrap(false) end
      r.cells[k] = fs
    end
    r:SetScript("OnEnter", function(self)
      self.hl:Show()
      if self.e and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.e.id)
        if self.e.roll then GameTooltip:AddLine(self.e.roll, 0.12, 1, 0) end
        GameTooltip:Show()
      end
    end)
    r:SetScript("OnLeave", function(self) if not (self.e and state.sel == self.e.id and state.selRoll == self.e.roll) then self.hl:Hide() end; if GameTooltip then GameTooltip:Hide() end end)
    local function linkIt(id, plain)
      local link = C.ItemLink and C.ItemLink(id)
      if link then C.LinkToChat(link, plain) end
    end
    local function pick(id, roll)
      state.sel, state.selRoll = id, roll; P.Draw()
      P.AskLive(id)


      if C.PriceHist and C.PriceHist.Open then
        pcall(C.PriceHist.Look, id)
        pcall(C.PriceHist.Open, id, { anchor = f, owner = "prices" })
      end
    end
    r:SetScript("OnClick", function(self, button)
      if not self.e then return end
      local id, roll, e = self.e.id, self.e.roll, self.e
      if button == "RightButton" and (roll or rolledOnly(self.e)) then
        if C.ShowMenu then C.ShowMenu({ { "Price sheet", function() pick(id, roll) end }, { "Link in chat", function() linkIt(id, true) end } }) end
        return
      end

      if button == "RightButton" and C.ShowMenu and C.Shop then
        local menu = {
          { C.Shop.Has(id) and "On your shopping list" or "Add to shopping list", function() C.Shop.AddFromPrices(id) end },
          C.CraftPlan and C.CraftPlan.CanAdd(id) and { "Add what it takes to make one", function() C.CraftPlan.AddRecipe(C.CraftPlan.CanAdd(id), 1) end } or
          { "Price sheet", function() pick(id) end },
          { "Link in chat", function() linkIt(id, true) end },
        }
        for _, it in ipairs(C.SharePriceItems(id, e.mi, e.t, neutral())) do menu[#menu + 1] = it end
        C.ShowMenu(menu)
        return
      end
      if IsShiftKeyDown and IsShiftKeyDown() then linkIt(id); return end
      pick(id, roll)
    end)
    f.rows[i] = r
  end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d)
    local n = #(P.lastList or {})
    state.offset = math.max(0, math.min(math.max(0, n - ROWS), state.offset - d * 3)); P.Draw()
  end)


  local bline = f:CreateTexture(nil, "ARTWORK"); bline:SetColorTexture(0.52, 0.35, 0.11, 0.8); bline:SetHeight(1)
  bline:SetPoint("BOTTOMLEFT", 12, 100); bline:SetPoint("BOTTOMRIGHT", -12, 100)
  f.detail = C.Text(f, "OVERLAY", "GameFontHighlightSmall")
  f.detail:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 16, 94); f.detail:SetWidth(W - 32); f.detail:SetJustifyH("LEFT"); f.detail:SetSpacing(3)
  f.addShop = btn(f, "+ Shopping list", 120, 16, function() if state.sel and C.Shop then C.Shop.AddFromPrices(state.sel) end end)
  f.addShop:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -16, 96); f.addShop:Hide()
  local hint = C.Text(f, "OVERLAY", "GameFontDisableSmall"); hint:SetPoint("BOTTOMLEFT", 16, 10); hint:SetJustifyH("LEFT")
  hint:SetText("Click: listings and price graph  |  Right-click: shopping list  |  Shift-click: link in chat  |  /kp name: search")
  if C.Shrink then C.Shrink(hint, W - 32) end
  f:HookScript("OnShow", function() if C.Shrink then C.Shrink(hint, W - 32) end; if C.CheckTextSoon then C.CheckTextSoon() end end)

  tinsert(UISpecialFrames, "KinaPrices")
  f:Hide()
  return f
end

local function money(cp) if not cp or cp <= 0 then return GREY .. "-|r" end; return C.Money(cp) end


local function shopBits()
  if not (f and f.shop and C.Shop) then return end
  local n = C.Shop.Count()
  f.shop:SetText(n > 0 and ("Shopping list (" .. n .. ")") or "Shopping list")
  if state.sel and not state.selRoll and not state.selRolled then
    local on = C.Shop.Has(state.sel)
    f.addShop:SetText(on and "On your list" or "+ Shopping list")
    if on then f.addShop:Disable() else f.addShop:Enable() end
    f.addShop:Show()
  else f.addShop:Hide() end
end
function P.ShopChanged() if f and f:IsShown() then shopBits() end end

function P.Scan()
  if C.ahOpen and C.Scan then C.Scan()
  elseif C.NetPrices and C.NetPrices.FetchNewest then
    if C.NetPrices.FetchNewest() == "off" then C.Print("prices from other Kina players are off: Settings > Share AH prices with every Kina. At the auction house this button scans it yourself.") end
  end
  P.ScanButton()
end
function P.ScanButton()
  if not (f and f.scan) then return end
  local sc, txt, busy = C.scan or {}, "Scan", false
  if C.ahOpen then
    local left = C.ScanCooldown and C.ScanCooldown() or 0
    if sc.phase == "request" then txt, busy = "Scanning...", true
    elseif sc.phase == "names" then txt, busy = string.format("Gear names %d%%", math.floor(100 * (sc.done or 0) / math.max(1, sc.total or 1))), true
    elseif sc.phase == "read" or sc.phase == "items" then txt, busy = string.format("Scanning %d%%", math.floor(100 * (sc.done or 0) / math.max(1, sc.total or 1))), true
    elseif left > 0 then txt, busy = string.format("Scan in %d:%02d", math.floor(left / 60), left % 60), true end
  else
    local st = C.NetPrices and C.NetPrices.FetchState and C.NetPrices.FetchState()
    if type(st) == "number" then txt, busy = "Getting it " .. st .. "%", true
    elseif st == "asking" then txt, busy = "Looking...", true
    elseif st == "none" then txt = "None newer" end
  end
  f.scan:SetText(txt)
  if busy then f.scan:Disable() else f.scan:Enable() end
end
function P.Draw()
  if not (f and f:IsShown()) then return end
  P.ScanButton()

  local nodes = { { all = true } }
  local function add(list, depth, prefix)
    for k, cat in ipairs(list or {}) do
      if not skipCat(cat) then
        local path = prefix and (prefix .. "." .. k) or tostring(k)
        nodes[#nodes + 1] = { cat = cat, depth = depth, path = path }
        if depth < 2 and state.expanded[path] then add(cat.subCategories, depth + 1, path) end
      end
    end
  end
  add(blizzCats() or fallbackCats(), 0, nil)
  P.catNodes = nodes
  state.catOffset = math.max(0, math.min(state.catOffset or 0, math.max(0, #nodes - CAT_ROWS)))
  for k, b in ipairs(f.catBtns) do
    local node = nodes[k + state.catOffset]
    if node then
      local sel = node.all and state.cat == nil or (node.path and node.path == state.path)
      b.node = (not node.all) and node or nil
      local text = node.all and "All items" or (node.cat.name or "?")
      b.t:SetText(string.rep("   ", node.depth or 0) .. (sel and GOLD or (node.depth and node.depth > 0 and "|cffd8d0c0" or WHITE)) .. text .. "|r")
      b.sel = sel
      if sel then b.hl:Show() else b.hl:Hide() end
      b:Show()
    else b:Hide(); b.node = nil end
  end

  for _, h in ipairs(f.heads) do
    local label = h.label
    if neutral() and h.key == "low" then label = "Neutral" elseif neutral() and h.key == "cross" then label = "Faction" end
    h.t:SetText((state.sort == h.key and GOLD or "|cffd9b36a") .. label .. (state.sort == h.key and (state.desc and " v" or " ^") or "") .. "|r")
  end
  if f.house and f.house.SetText then f.house:SetText(neutral() and "Neutral" or "Faction") end
  f.qual:SetText(state.minQ and (QCOL[state.minQ] .. QUAL[state.minQ] .. "|r+") or "All")
  local list = P.List()
  P.lastList = list
  state.offset = math.max(0, math.min(state.offset, math.max(0, #list - ROWS)))
  f.count:SetText(#list == 0 and "no items" or string.format("%d-%d of %d", state.offset + 1, math.min(#list, state.offset + ROWS), #list))

  local own = C.market and C.market.scanTime
  local sharedT
  local d = C.Share and C.Share.DB and C.Share.DB()
  local mk = C.MarketKey and C.MarketKey()
  for _, a in pairs(d and d.authors or {}) do
    local m = a.market
    if m and m.mkey == mk and (m.t or 0) > (sharedT or 0) then sharedT = m.t end
  end
  local bits = {}
  if neutral() then
    local _, nt, nwho, nown
    if C.Transport and C.Transport.NeutralBrowse then _, nt, nwho, nown = C.Transport.NeutralBrowse() end
    bits[#bits + 1] = nt and ("neutral house: " .. scanOf(not nown) .. " " .. ago(nt))
      or "no neutral scan yet: scan the Booty Bay, Gadgetzan or Everlook auction house"
  else
  bits[#bits + 1] = own and ("your scan " .. ago(own)) or "no scan of yours yet"
  if sharedT and (not own or sharedT > own) then bits[#bits + 1] = "newest: another Kina's, " .. ago(sharedT) end
  end
  f.sub:SetText(GREY .. table.concat(bits, "   |   ") .. "|r   " .. AMBER .. "amber " .. UP .. DOWN .. "|r" .. GREY .. " = moved 10%+ since you last looked|r")
  for k, r in ipairs(f.rows) do
    local e = list[state.offset + k]
    r.e = e
    if e then
      local q = qual(e)

      local tex
      if GetItemInfoInstant then tex = select(5, GetItemInfoInstant(e.id)) end
      if not tex and C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(e.id) end
      if not tex and GetItemIcon then tex = GetItemIcon(e.id) end
      r.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
      local nr = 0
      if rolledOnly(e) then for _ in pairs(rollsOf(e) or {}) do nr = nr + 1 end end
      r.cells[1]:SetText((QCOL[q] or WHITE) .. name(e) .. "|r" .. (nr > 0 and (GREY .. "  " .. nr .. (nr == 1 and " roll" or " rolls") .. "|r") or ""))
      if C.Shrink then C.Shrink(r.cells[1], P.COLS[1].w - 22) end
      r.cells[2]:SetText(level(e) > 0 and tostring(level(e)) or "")
      r.cells[3]:SetText(tostring(avail(e)))
      r.cells[4]:SetText(money(lowest(e)))
      r.cells[5]:SetText(money(typical(e)))
      local cl = crossLow(e)

      local lo = lowest(e)
      r.cells[6]:SetText(cl > 0 and ((lo > 0 and cl < lo) and ("|cff6ee678" .. money(cl) .. "|r") or money(cl)) or "|cff9d9d9d-|r")
      if lo > 0 and cl > 0 and lo < cl then r.cells[4]:SetText("|cff6ee678" .. money(lo) .. "|r") end
      local dir = lo > 0 and P.Moved((neutral() and ("n" .. e.id) or e.id) .. (e.roll and (" " .. e.roll) or ""), lo, e.mi.t or e.t or (C.market and C.market.scanTime))
      if dir then
        if lo > 0 and cl > 0 and lo < cl then r.cells[4]:SetText("|cff6ee678" .. money(lo) .. "|r " .. P.MovedMark(dir))
        else r.cells[4]:SetText(AMBER .. money(lo) .. "|r " .. P.MovedMark(dir)) end
      end
      r.cells[7]:SetText(money(vendor(e)))
      if state.sel == e.id and state.selRoll == e.roll then r.hl:Show() else r.hl:Hide() end
      r:Show()
    else r:Hide() end
  end

  local sel
  for _, e in ipairs(list) do if e.id == state.sel and e.roll == state.selRoll then sel = e; break end end
  if not sel then for _, e in ipairs(collect()) do if e.id == state.sel then sel = e; state.selRoll = nil; break end end end
  state.selRolled = sel and rolledOnly(sel) or nil
  shopBits()
  if sel and (sel.roll or rolledOnly(sel)) then

    local rolls = rollsOf(sel.base or sel)
    local others = {}
    for suf, v in pairs(rolls or {}) do if suf ~= sel.roll then others[#others + 1] = { suf, v[1], v[2] } end end
    table.sort(others, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
    local parts = {}
    for i = 1, math.min(4, #others) do parts[i] = others[i][1] .. " " .. C.Money(others[i][2]) .. " (" .. others[i][3] .. ")" end
    local de = C.DEValue and C.DEValue(sel.id)
    local xl = crossLow(sel)
    f.detail:SetText(table.concat({
      (QCOL[qual(sel)] or WHITE) .. name(sel) .. "|r" .. GREY .. "   (" .. scanOf(sel.who) .. ", " .. ago(sel.t) .. ")|r",
      GOLD .. "Lowest:|r " .. money(lowest(sel)) .. "   " .. GOLD .. "Available:|r " .. avail(sel) .. "   " .. GOLD .. "Vendor:|r " .. money(vendor(sel))
        .. ((type(de) == "number" and de > 0) and ("   " .. GOLD .. "Disenchant:|r " .. C.Money(de)) or "")
        .. (xl > 0 and ("   " .. GOLD .. (neutral() and "Faction:|r " or "Booty Bay:|r ") .. C.Money(xl)) or ""),
      GOLD .. (sel.roll and "Other rolls, cheapest first:|r " or "Cheapest rolls:|r ") .. (#parts > 0 and table.concat(parts, ",  ") or "none listed"),
      GREY .. "Search its name to see every roll with its own price.|r",
    }, "\n"))
  elseif sel then
    local mi = sel.mi
    local steps = {}
    for n, st in ipairs(mi.l or {}) do
      if n > 8 then break end
      steps[#steps + 1] = (st[2] or 1) .. " at " .. C.Money(st[1])
    end
    local de = C.DEValue and C.DEValue(sel.id)
    local src = scanOf(sel.who) .. ", " .. ago(sel.t)
    f.detail:SetText(table.concat({
      (QCOL[qual(sel)] or WHITE) .. name(sel) .. "|r" .. GREY .. "   (" .. src .. ")|r",
      GOLD .. "Cheapest listings:|r " .. (#steps > 0 and table.concat(steps, ",  ") or "none listed"),
      GOLD .. "Available:|r " .. (mi.q or 0) .. " in " .. (mi.n or 0) .. " listings   " .. GOLD .. "Lowest:|r " .. money(lowest(sel))
        .. "   " .. GOLD .. "Week average:|r " .. money(typical(sel)) .. "   " .. GOLD .. "Vendor:|r " .. money(vendor(sel))
        .. ((type(de) == "number" and de > 0) and ("   " .. GOLD .. "Disenchant:|r " .. C.Money(de)) or ""),

      (function()
        local Tr = C.Transport
        if not Tr then return "" end
        local b = Tr.NeutralItem and Tr.NeutralItem(sel.id)
        local _, bt, bwho = Tr.Neutral()
        local homeN, bbN = Tr.HomeNet and Tr.HomeNet(sel.id), Tr.BBNet and Tr.BBNet(sel.id)
        local home = GOLD .. Tr.HomeName() .. " (faction):|r " .. money(lowest(sel)) .. (homeN and (GREY .. " (keep " .. C.Money(homeN) .. ", 5% cut)|r") or "")
        local cross
        if b and b.m then
          cross = GOLD .. "Booty Bay (cross-faction):|r " .. C.Money(b.m) .. " (" .. (b.q or b.n or 0) .. " listed)"
            .. (bbN and (GREY .. " (keep " .. C.Money(bbN) .. ", 15% cut)|r") or "")
            .. GREY .. "  " .. scanOf(bwho) .. ", " .. ago(bt) .. "|r"
        elseif bt then
          cross = GOLD .. "Booty Bay (cross-faction):|r " .. GREY .. "not listed in the last scan (" .. ago(bt) .. ")|r"
        else
          cross = GOLD .. "Booty Bay (cross-faction):|r " .. GREY .. "no scan yet: scan the Booty Bay, Gadgetzan or Everlook AH|r"
        end
        return home .. "     " .. cross
      end)(),
    }, "\n"))
  else
    f.detail:SetText(GREY .. "Pick an item to see its cheapest listings and where its price came from.|r")
  end
end



P.askedAt = {}
function P.AskLive(id, try)
  if not (id and C.ahOpen) or C.ahNeutral or neutral() then return false end
  local T = C.Transport
  if not (T and T.Query) then return false end
  local now = GetTime and GetTime() or 0
  if P.askedAt[id] and now - P.askedAt[id] < 15 then return false end
  local ph = C.scan and C.scan.phase
  if ph == "request" or ph == "read" or ph == "names" then return false end
  if T.Query(id) then P.askedAt[id] = now; return true end

  if (try or 0) < 5 and C.After then C.After(1, function() if f and f:IsShown() then P.AskLive(id, (try or 0) + 1) end end) end
  return false
end
local askTok = 0
function P.AskSoon()
  if not C.ahOpen or not C.After then return end
  askTok = askTok + 1
  local tok = askTok
  C.After(0.6, function()
    if tok ~= askTok or not (f and f:IsShown()) then return end
    local text = (state.text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #text < 3 then return end
    local ids, n, exact = {}, 0, nil
    for _, e in ipairs(P.lastList or {}) do
      if not e.roll and not rolledOnly(e) then
        if low(e) == text then exact = e.id end
        if not ids[e.id] then ids[e.id] = true; n = n + 1 end
      end
    end
    if exact then P.AskLive(exact) elseif n >= 1 and n <= 3 then for id in pairs(ids) do P.AskLive(id) end end
  end)
end

local redraw
function P.Redraw()
  P.Invalidate()
  if redraw or not (f and f:IsShown()) then return end
  if not C.After then P.Draw(); return end
  redraw = true
  C.After(0.1, function() redraw = nil; if f:IsShown() then P.Draw() end end)
end

function P.ScrollCats(d)
  local n = #(P.catNodes or {})
  state.catOffset = math.max(0, math.min(math.max(0, n - CAT_ROWS), (state.catOffset or 0) - d * 3))
  P.Draw()
end

function P.Open(text)
  pcall(prune)
  build()
  P.Invalidate()
  f:Show()

  if C.RaiseKina then C.RaiseKina(f) else f:Raise() end
  if type(text) == "string" and f.search then f.search:SetText(text) end

  if C.PricesBags then
    pcall(C.PricesBags.Attach, f)
    if type(text) == "string" and text ~= "" then C.PricesBags.Show("browse") else C.PricesBags.Draw() end
  end
  P.Draw()
end
function P.Toggle()
  build()
  if f:IsShown() then f:Hide() else P.Open() end
end
P.Frame = function() return f end
if C.OnMarket then C.OnMarket(function() P.Invalidate(); if f and f:IsShown() then P.Draw(); if C.PricesBags then C.PricesBags.Draw() end end end) end
