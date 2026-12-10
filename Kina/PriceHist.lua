-- Kina 2.5.5: price history and the price graph (Taylor, Dec 8: "When I left click a reagent or
-- product, kina needs to pop up a separate box beside it that shows me the price graph, sortable by
-- hour, day, week and I want to see a pretty decent sized history").
-- History: every scan already keeps one point a day per item (30 days). For the items you care
-- about (what your professions make and use, and what's in your bags) Kina also keeps a point an
-- hour for 7 days and the daily points for 90 days, at your own house and at Booty Bay. Prices from
-- the Kina network count too, so the hour view fills in even if you rarely scan.
local _, C = ...
local PH = {}
C.PriceHist = PH

PH.HOURS = 7 * 24
PH.DAYS = 90
local function day(t) return math.floor(t / 86400) end
local function hour(t) return math.floor(t / 3600) end

------------------------------------------------------------------ what's watched
local watched, watchedAt = nil, -1e9
function PH.Watched(id)
  local t = GetTime and GetTime() or 0
  if not watched or t - watchedAt > 600 then
    watched, watchedAt = {}, t
    local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
    for _, r in pairs(cat) do
      if type(r) == "table" and r.prof and C.MySkill and C.MySkill(r.prof) then
        if r.out then watched[r.out] = true end
        for mat in pairs(r.reagents or {}) do watched[mat] = true end
      end
    end
    local ok, counts = pcall(function() return C.NetWorth and C.NetWorth.Count and C.NetWorth.Count(C.PlayerBags()) end)
    for bid in pairs(ok and counts or {}) do watched[bid] = true end
  end
  return watched[id] or false
end
function PH.Forget() watched = nil end

------------------------------------------------------------------ recording
-- one point an hour (the newest of the hour wins); book = C.market or the Booty Bay book
function PH.Note(book, id, low, typ, qty, t)
  if not (book and id and low and low > 0 and PH.Watched(id)) then return end
  t = t or C.Now()
  book.hourly = book.hourly or {}
  local h = book.hourly[id]
  if not h then h = {}; book.hourly[id] = h end
  local k = hour(t)
  h[k] = { math.floor(low), typ and math.floor(typ) or nil, qty }
  if not h.pruned or h.pruned < k - 24 then
    h.pruned = k
    for kk in pairs(h) do if type(kk) == "number" and kk < k - PH.HOURS then h[kk] = nil end end
  end
end
-- a price from the network: its hour, and its day when no scan of yours made one
function PH.NoteNet(id, low, qty, t)
  if not (C.market and PH.Watched(id)) then return end
  PH.Note(C.market, id, low, nil, qty, t)
  C.market.history = C.market.history or {}
  local h = C.market.history[id]
  if not h then h = {}; C.market.history[id] = h end
  local d = day(t or C.Now())
  if not h[d] then h[d] = { math.floor(low), nil, qty } end
end
-- how long a day's point is kept: 90 days for watched items, 30 for the rest
function PH.KeepDays(id, default) return PH.Watched(id) and PH.DAYS or default end

-- how far a price moved in the last day: |now - a day ago| / a day ago, from the hour points
-- (20-28 hours back) or else yesterday's daily point; nil when there's nothing that old
function PH.DayMove(id, house, now)
  if not (id and now and now > 0) then return nil end
  local book = house == "bb" and (C.Transport and C.Transport.Book and C.Transport.Book()) or C.market
  if not book then return nil end
  local t = C.Now()
  local ref
  local Hh = book.hourly and book.hourly[id]
  if Hh then
    local k = hour(t)
    for back = 24, 28 do local p = Hh[k - back]; if p and p[1] then ref = p[1]; break end end
    if not ref then for back = 23, 20, -1 do local p = Hh[k - back]; if p and p[1] then ref = p[1]; break end end end
  end
  if not ref then
    local D = book.history and book.history[id]
    local p = D and D[day(t) - 1]
    ref = p and p[1]
  end
  if not ref or ref <= 0 then return nil end
  return math.abs(now - ref) / ref
end

------------------------------------------------------------------ the series
local function neutralBook() return C.Transport and C.Transport.Book and C.Transport.Book() end
local function median(t)
  if #t == 0 then return nil end
  table.sort(t)
  return t[math.ceil(#t / 2)]
end
PH.VIEWS = {
  h = { slots = 48, label = "last 48 hours", first = "48h ago" },
  d = { slots = 30, label = "last 30 days", first = "30 days ago" },
  w = { slots = 13, label = "last 13 weeks", first = "13 weeks ago" },
}
-- values per slot (oldest first), nil where nothing was seen; plus each slot's start time
function PH.Series(id, house, view)
  local book = house == "bb" and neutralBook() or C.market
  local V = PH.VIEWS[view]
  local now = C.Now()
  local out, times = {}, {}
  if not (book and V) then return out, times end
  if view == "h" then
    local H = book.hourly and book.hourly[id] or {}
    local cur = hour(now)
    for i = 1, V.slots do
      local k = cur - V.slots + i
      local p = H[k]
      out[i] = p and p[1] or nil
      times[i] = k * 3600
    end
  else
    local D = book.history and book.history[id] or {}
    local today = day(now)
    if view == "d" then
      for i = 1, V.slots do
        local d = today - V.slots + i
        local p = D[d]
        out[i] = p and p[1] or nil
        times[i] = d * 86400
      end
    else
      for i = 1, V.slots do
        local last = today - 7 * (V.slots - i)
        local vals = {}
        for d = last - 6, last do local p = D[d]; if p and p[1] then vals[#vals + 1] = p[1] end end
        out[i] = median(vals)
        times[i] = (last - 6) * 86400
      end
    end
  end
  -- the newest slot: what's listed now, when the book has nothing for it yet
  if out[#times] == nil then
    local mi = house == "bb" and (C.Transport and C.Transport.NeutralItem and C.Transport.NeutralItem(id)) or (C.MarketItem and C.MarketItem(id))
    if mi and mi.m and house ~= "bb" then out[#times] = mi.m end
  end
  return out, times
end

------------------------------------------------------------------ the window
local GOLD, GREY, WHITE = "|cffffd24a", "|cff9d9d9d", "|cffffffff"
local COL = { home = { 0.71, 0.55, 1 }, bb = { 1, 0.56, 0.78 } }
local W, H, LEFT, TOP, CW, CH = 470, 330, 64, -62, 388, 150
local f, view, shownId, opts = nil, "d", nil, {}
local lines, dots, hits, texts, grids = {}, {}, {}, {}, {}
local function money(v) return v and C.Money(math.floor(v)) or "-" end

local function build()
  f = CreateFrame("Frame", "KinaPriceGraph", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f.kinaCP = true
  f:SetSize(W, H)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then C.Skin.Frame(f, 20)
  elseif f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.97); f:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
  end
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  x:SetScript("OnClick", function() f:Hide(); shownId = nil end)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.title:SetPoint("TOPLEFT", 16, -14); f.title:SetPoint("RIGHT", -30, 0); f.title:SetJustifyH("LEFT")
  f.tabs = {}
  local prev
  for _, k in ipairs({ "h", "d", "w" }) do
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(58, 20)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 14, -34) end
    b:SetText(k == "h" and "Hour" or k == "d" and "Day" or "Week")
    b:SetScript("OnClick", function() view = k; PH.Draw() end)
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, b) end
    f.tabs[k] = b
    prev = b
  end
  f.range = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.range:SetPoint("LEFT", prev, "RIGHT", 10, 0)
  f.chart = CreateFrame("Frame", nil, f)
  f.chart:SetSize(CW, CH); f.chart:SetPoint("TOPLEFT", LEFT, TOP)
  f.legend = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.legend:SetPoint("TOPLEFT", 16, TOP - CH - 22); f.legend:SetPoint("RIGHT", -16, 0); f.legend:SetJustifyH("LEFT")
  f.stats = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.stats:SetPoint("TOPLEFT", f.legend, "BOTTOMLEFT", 0, -8); f.stats:SetPoint("RIGHT", -16, 0)
  f.stats:SetJustifyH("LEFT"); f.stats:SetJustifyV("TOP"); if f.stats.SetSpacing then f.stats:SetSpacing(3) end
  f.empty = f.chart:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.empty:SetPoint("CENTER"); f.empty:SetWidth(CW - 40)
  tinsert(UISpecialFrames, "KinaPriceGraph")
end

local function tex(pool, i, layer)
  local t = pool[i]
  if not t then t = f.chart:CreateTexture(nil, layer or "ARTWORK"); pool[i] = t end
  t:Show()
  return t
end
local function fs(i)
  local t = texts[i]
  if not t then t = f.chart:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); texts[i] = t end
  t:Show(); t:ClearAllPoints()
  return t
end
local function hide(pool, from) for i = from, #pool do pool[i]:Hide() end end

-- a straight line from a to b (CreateLine where the client has it, dots otherwise)
local nLine, nDot = 0, 0
local function seg(x1, y1, x2, y2, c, dashed)
  local l
  if f.chart.CreateLine and not dashed and not PH.noLines then
    l = lines[nLine + 1]
    if not l then
      local ok, made = pcall(f.chart.CreateLine, f.chart, nil, "ARTWORK")
      l = ok and made and made.SetStartPoint and made or nil
      if l then lines[nLine + 1] = l else PH.noLines = true end
    end
  end
  if l then
    nLine = nLine + 1
    l:Show()
    l:SetThickness(2)
    l:SetColorTexture(c[1], c[2], c[3], 1)
    l:SetStartPoint("BOTTOMLEFT", f.chart, x1, y1)
    l:SetEndPoint("BOTTOMLEFT", f.chart, x2, y2)
    return
  end
  local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
  local step = dashed and 6 or 2
  for s = 0, len, step do
    if not dashed or math.floor(s / 6) % 2 == 0 then
      nDot = nDot + 1
      local t = tex(dots, nDot)
      t:SetColorTexture(c[1], c[2], c[3], dashed and 0.6 or 1)
      t:SetSize(2, 2)
      t:ClearAllPoints()
      local k = len > 0 and s / len or 0
      t:SetPoint("CENTER", f.chart, "BOTTOMLEFT", x1 + (x2 - x1) * k, y1 + (y2 - y1) * k)
    end
  end
end

function PH.Draw()
  if not (f and shownId) then return end
  local id = shownId
  local r = C.Item and C.Item(id)
  f.title:SetText("|TInterface\\AddOns\\Kina\\Media\\KinaLogo:14:14:0:0|t " .. GOLD .. ((r and r.name) or (GetItemInfo and GetItemInfo(id)) or ("item " .. id)) .. "|r")
  for k, b in pairs(f.tabs) do if k == view then b:LockHighlight() else b:UnlockHighlight() end end
  local V = PH.VIEWS[view]
  f.range:SetText(GREY .. V.label .. "|r")
  nLine, nDot = 0, 0
  local home = PH.Series(id, "home", view)
  local bb = PH.Series(id, "bb", view)
  local lo, hi, any = math.huge, 0, 0
  for _, s in ipairs({ home, bb }) do
    for i = 1, V.slots do local v = s[i]; if v then any = any + 1; lo = math.min(lo, v); hi = math.max(hi, v) end end
  end
  local cost = opts.cost
  if cost and any > 0 then lo = math.min(lo, cost); hi = math.max(hi, cost) end
  local nt = 0
  if any == 0 then
    f.empty:SetText(GREY .. "No prices for this item in the " .. V.label .. " yet. Each scan (yours or the Kina network's) adds a point; the hour view fills in from today.|r")
    f.empty:Show()
  else
    f.empty:Hide()
    if hi <= lo then hi = lo + 1 end
    local pad = (hi - lo) * 0.12
    lo, hi = math.max(0, lo - pad), hi + pad
    local function Y(v) return (v - lo) / (hi - lo) * CH end
    local function X(i) return (i - 1) * CW / math.max(1, V.slots - 1) end
    -- grid: three lines with prices
    local ng = 0
    for g = 0, 2 do
      local v = lo + (hi - lo) * (0.15 + g * 0.35)
      ng = ng + 1
      local t = tex(grids, ng, "BACKGROUND")
      t:SetColorTexture(1, 1, 1, 0.08); t:SetHeight(1); t:ClearAllPoints()
      t:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 0, Y(v)); t:SetPoint("BOTTOMRIGHT", f.chart, "BOTTOMRIGHT", 0, Y(v))
      nt = nt + 1
      local l = fs(nt); l:SetPoint("RIGHT", f.chart, "BOTTOMLEFT", -6, Y(v)); l:SetText(GREY .. money(v) .. "|r")
    end
    if cost then seg(0, Y(cost), CW, Y(cost), { 0.6, 0.6, 0.6 }, true) end
    for _, pair in ipairs({ { home, COL.home }, { bb, COL.bb } }) do
      local s, c = pair[1], pair[2]
      local px, py
      for i = 1, V.slots do
        local v = s[i]
        if v then
          local x, y = X(i), Y(v)
          if px then seg(px, py, x, y, c) else seg(x - 1, y, x + 1, y, c) end
          px, py = x, y
        end
      end
    end
    nt = nt + 1
    local a = fs(nt); a:SetPoint("TOPLEFT", f.chart, "BOTTOMLEFT", 0, -4); a:SetText(GREY .. V.first .. "|r")
    nt = nt + 1
    local b = fs(nt); b:SetPoint("TOPRIGHT", f.chart, "BOTTOMRIGHT", 0, -4); b:SetText(GREY .. "now|r")
    -- hover: one column a slot
    local _, times = PH.Series(id, "home", view)
    for i = 1, V.slots do
      local h = hits[i]
      if not h then
        h = CreateFrame("Frame", nil, f.chart); hits[i] = h
        h:EnableMouse(true)
        h:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:AddLine(self.when or "", 1, 0.82, 0.29)
          GameTooltip:AddDoubleLine("AH · " .. (C.Transport and C.Transport.HomeShort and C.Transport.HomeShort() or "home"), money(self.a), 0.71, 0.55, 1, 1, 1, 1)
          GameTooltip:AddDoubleLine("AH · BB/GZ", money(self.b), 1, 0.56, 0.78, 1, 1, 1)
          GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
      h:Show()
      h:ClearAllPoints()
      local w = CW / V.slots
      h:SetSize(w, CH)
      h:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", (i - 1) * w, 0)
      h.a, h.b = home[i], bb[i]
      local t = times[i]
      h.when = t and date and date(view == "h" and "%a %H:00" or (view == "d" and "%a %b %d" or "week of %b %d"), t) or ""
    end
    for i = V.slots + 1, #hits do hits[i]:Hide() end
  end
  if any == 0 then for i = 1, #hits do hits[i]:Hide() end end
  for i = nLine + 1, #lines do lines[i]:Hide() end
  hide(dots, nDot + 1)
  for i = nt + 1, #texts do texts[i]:Hide() end
  if any == 0 then hide(grids, 1) end
  -- legend and numbers
  local hs = C.Transport and C.Transport.HomeShort and C.Transport.HomeShort() == "OG" and "OG/UC" or "SW/IF"
  f.legend:SetText("|cffb48cff━ AH · " .. hs .. "|r   |cffff8fc8━ AH · BB/GZ|r" .. (cost and (GREY .. "   ┄ your cost to make (" .. money(cost) .. ")|r") or ""))
  local mi = C.MarketItem and C.MarketItem(id)
  local wk = C.WeekMedian and C.WeekMedian(id)
  local pd = C.Discoveries and C.Discoveries.PerDay and C.Discoveries.PerDay(id)
  local loS, hiS
  for i = 1, V.slots do local v = home[i]; if v then loS = math.min(loS or v, v); hiS = math.max(hiS or v, v) end end
  local L = {}
  L[#L + 1] = GREY .. "Listed now|r  " .. WHITE .. money(mi and mi.m) .. "|r" .. ((mi and (mi.q or mi.n)) and (GREY .. "  (" .. (mi.q or mi.n) .. " listed)|r") or "")
  L[#L + 1] = GREY .. "Typical this week|r  " .. WHITE .. money(wk) .. "|r"
  L[#L + 1] = GREY .. "Low / high (" .. V.label .. ")|r  " .. WHITE .. money(loS) .. " / " .. money(hiS) .. "|r"
  L[#L + 1] = GREY .. "Sells a day|r  " .. WHITE .. (pd and ("~" .. math.floor(pd + 0.5)) or "not measured yet") .. "|r"
  f.stats:SetText(table.concat(L, "\n"))
end

-- open (or switch to) an item; the same item again closes it
function PH.Show(id, o)
  if not id then return end
  if not f then build() end
  if f:IsShown() and shownId == id then f:Hide(); shownId = nil; return end
  shownId, opts = id, o or {}
  -- beside the window it was opened from: on its right, or its left when there's no room
  local by = opts.anchor
  f:ClearAllPoints()
  if by and by.GetRight and by:GetRight() then
    local room = (UIParent:GetRight() or 1920) - by:GetRight()
    if room >= W + 10 then f:SetPoint("TOPLEFT", by, "TOPRIGHT", 6, 0) else f:SetPoint("TOPRIGHT", by, "TOPLEFT", -6, 0) end
  else f:SetPoint("CENTER", 0, 60) end
  f:Show()
  PH.Draw()
end
function PH.Hide() if f then f:Hide(); shownId = nil end end
function PH.FromCP() return f and f:IsShown() and opts and opts.fromCP or false end
function PH.ShownId() return f and f:IsShown() and shownId or nil end
-- a new scan (yours or the network's) redraws an open graph
if C.OnMarket then C.OnMarket(function() if f and f:IsShown() then pcall(PH.Draw) end end) end
