-- Kina






local _, C = ...
local GetItemInfo = C.GetItemInfo
local PH = {}
C.PriceHist = PH

PH.HOURS = 7 * 24
PH.DAYS = 7
local function day(t) return math.floor(t / 86400) end
local function hour(t) return math.floor(t / 3600) end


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
  if watched[id] then return true end


  local seen = C.db and C.db.phSeen and C.db.phSeen[id]
  return seen ~= nil and (C.Now() - seen) < 30 * 86400
end
PH.MOVE_PCT, PH.MOVE_MIN = 0.10, 100
function PH.Look(id)
  if not (id and C.db) then return end
  C.db.phSeen = C.db.phSeen or {}
  C.db.phSeen[id] = C.Now()
  for k, t in pairs(C.db.phSeen) do if C.Now() - t > 30 * 86400 then C.db.phSeen[k] = nil end end
end
function PH.Forget() watched = nil end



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

function PH.NoteNet(id, low, qty, t)
  if not (C.market and PH.Watched(id)) then return end
  PH.Note(C.market, id, low, nil, qty, t)
  C.market.history = C.market.history or {}
  local h = C.market.history[id]
  if not h then h = {}; C.market.history[id] = h end
  local d = day(t or C.Now())
  if not h[d] then h[d] = { math.floor(low), nil, qty } end
end

function PH.KeepDays(id, default) return PH.Watched(id) and PH.DAYS or default end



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


local function neutralBook() return C.Transport and C.Transport.Book and C.Transport.Book() end
local function average(t)
  if #t == 0 then return nil end
  local s = 0
  for _, v in ipairs(t) do s = s + v end
  return math.floor(s / #t + 0.5)
end
PH.VIEWS = {
  h = { slots = 48, label = "last 48 hours", first = "48h ago" },
  d = { slots = 8, label = "last 7 days", first = "7 days ago" },
  w = { slots = 13, label = "last 13 weeks", first = "13 weeks ago" },
}

function PH.Series(id, house, view)
  local book = house == "bb" and neutralBook() or C.market
  local V = PH.VIEWS[view]
  local now = C.Now()
  local out, times, qty = {}, {}, {}
  if not (book and V) then return out, times, qty end
  if view == "h" then
    local H = book.hourly and book.hourly[id] or {}
    local cur = hour(now)
    for i = 1, V.slots do
      local k = cur - V.slots + i
      local p = H[k]
      out[i] = p and p[1] or nil
      qty[i] = p and tonumber(p[3]) or nil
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
        qty[i] = p and tonumber(p[3]) or nil
        times[i] = d * 86400
      end
    else
      for i = 1, V.slots do
        local last = today - 7 * (V.slots - i)
        local vals, qs = {}, {}
        for d = last - 6, last do local p = D[d]; if p and p[1] then vals[#vals + 1] = p[1]; if tonumber(p[3]) then qs[#qs + 1] = tonumber(p[3]) end end end
        out[i] = average(vals)
        qty[i] = average(qs)
        times[i] = (last - 6) * 86400
      end
    end
  end

  if out[#times] == nil then
    local mi = house == "bb" and (C.Transport and C.Transport.NeutralItem and C.Transport.NeutralItem(id)) or (C.MarketItem and C.MarketItem(id))
    if mi and mi.m and house ~= "bb" then out[#times] = mi.m; qty[#times] = qty[#times] or mi.q or mi.n end
  end
  return out, times, qty
end


local GOLD, GREY, WHITE = "|cffffd24a", "|cff9d9d9d", "|cffffffff"
local COL = { home = { 0.71, 0.55, 1 }, bb = { 1, 0.56, 0.78 } }
local W, H, LEFT, TOP, CW, CH = 470, 330, 64, -62, 388, 150
local f, view, shownId, opts = nil, "d", nil, {}
local lines, dots, hits, texts, grids, bars, rings, holes = {}, {}, {}, {}, {}, {}, {}, {}
local function money(v) return v and C.Money(math.floor(v)) or "-" end

local function build()
  f = CreateFrame("Frame", "KinaPriceGraph", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f.kinaCP = true
  f:SetSize(W, H)

  f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true)
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then
    C.Skin.Frame(f, 20)

    if C.IronGrab then
      C.IronGrab(f, function() C.dragging = f; f:StartMoving() end,
        function() f:StopMovingOrSizing(); C.dragging = nil end, { outset = 14, grip = 0 })
    end
  elseif f.SetBackdrop then
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.97); f:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
  end
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(f, x) end
  x:SetScript("OnClick", function() f:Hide(); shownId = nil end)
  f.title = C.Text(f, "OVERLAY", "GameFontNormal"); f.title:SetPoint("TOPLEFT", 16, -14); f.title:SetPoint("TOPRIGHT", -30, -14); f.title:SetJustifyH("LEFT")
  f.tabs = {}
  local prev
  for _, k in ipairs({ "h", "d" }) do
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(58, 20)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 14, -34) end
    b:SetText(k == "h" and "Hour" or k == "d" and "Day" or "Week")
    b:SetScript("OnClick", function() view = k; PH.Draw() end)
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, b) end
    f.tabs[k] = b
    prev = b
  end
  f.range = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.range:SetPoint("LEFT", prev, "RIGHT", 10, 0)
  f.chart = CreateFrame("Frame", nil, f)
  f.chart:SetSize(CW, CH); f.chart:SetPoint("TOPLEFT", LEFT, TOP)
  f.legend = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.legend:SetPoint("TOPLEFT", 16, TOP - CH - 22); f.legend:SetPoint("TOPRIGHT", -16, TOP - CH - 22); f.legend:SetJustifyH("LEFT")
  f.stats = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.stats:SetPoint("TOPLEFT", f.legend, "BOTTOMLEFT", 0, -8); f.stats:SetPoint("TOPRIGHT", f.legend, "BOTTOMRIGHT", 0, -8)
  f.stats:SetJustifyH("LEFT"); f.stats:SetJustifyV("TOP"); if f.stats.SetSpacing then f.stats:SetSpacing(3) end
  f.empty = C.Text(f.chart, "OVERLAY", "GameFontHighlightSmall"); f.empty:SetPoint("CENTER"); f.empty:SetWidth(CW - 40)
  tinsert(UISpecialFrames, "KinaPriceGraph")
end

local function tex(pool, i, layer, sub)
  local t = pool[i]
  if not t then t = f.chart:CreateTexture(nil, layer or "ARTWORK", nil, sub); pool[i] = t end
  t:Show()
  return t
end
local function fs(i)
  local t = texts[i]
  if not t then t = C.Text(f.chart, "OVERLAY", "GameFontHighlightSmall"); texts[i] = t end
  t:Show(); t:ClearAllPoints()
  return t
end
local function hide(pool, from) for i = from, #pool do pool[i]:Hide() end end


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
  local home, _, homeQ = PH.Series(id, "home", view)
  local bb = PH.Series(id, "bb", view)


  local qmax = 0
  for i = 1, V.slots do local q = homeQ[i]; if q and q > qmax then qmax = q end end
  local VOLH = qmax > 0 and math.floor(CH * 0.28) or 0
  local lo, hi, any = math.huge, 0, 0
  for _, s in ipairs({ home, bb }) do
    for i = 1, V.slots do local v = s[i]; if v then any = any + 1; lo = math.min(lo, v); hi = math.max(hi, v) end end
  end
  local cost = opts.cost
  if cost and any > 0 then lo = math.min(lo, cost); hi = math.max(hi, cost) end
  local nt, nr = 0, 0
  if any == 0 then
    f.empty:SetText(GREY .. "No prices for this item in the " .. V.label .. " yet. Each scan (yours or the Kina network's) adds a point; the hour view fills in from today.|r")
    f.empty:Show()
  else
    f.empty:Hide()
    if hi <= lo then hi = lo + 1 end
    local pad = (hi - lo) * 0.12
    lo, hi = math.max(0, lo - pad), hi + pad
    local function Y(v) return VOLH + 4 + (v - lo) / (hi - lo) * (CH - VOLH - 4) end
    local function X(i) return (i - 1) * CW / math.max(1, V.slots - 1) end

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
    local nb = 0
    if VOLH > 0 then
      local bw = math.max(1, CW / V.slots - 2)
      for i = 1, V.slots do
        local q = homeQ[i]
        if q and q > 0 then
          nb = nb + 1
          local t = tex(bars, nb, "BACKGROUND")
          t:SetColorTexture(0.71, 0.55, 1, 0.28)
          t:ClearAllPoints()
          t:SetSize(bw, math.max(1, q / qmax * VOLH))
          t:SetPoint("BOTTOM", f.chart, "BOTTOMLEFT", (i - 1) * CW / math.max(1, V.slots - 1), 0)
        end
      end
      nt = nt + 1
      local vl = fs(nt); vl:SetPoint("RIGHT", f.chart, "BOTTOMLEFT", -6, VOLH); vl:SetText(GREY .. qmax .. " listed|r")
    end
    hide(bars, nb + 1)


    for _, pair in ipairs({ { home, COL.home }, { bb, COL.bb } }) do
      local s, c = pair[1], pair[2]
      local px, py, pv
      for i = 1, V.slots do
        local v = s[i]
        if v then
          local x, y = X(i), Y(v)
          if px then seg(px, py, x, y, c) else seg(x - 1, y, x + 1, y, c) end
          if pv and pv > 0 and math.abs(v - pv) >= PH.MOVE_MIN and math.abs(v - pv) / pv >= PH.MOVE_PCT then
            nr = nr + 1
            local o = tex(rings, nr, "OVERLAY", 1)
            o:SetColorTexture(c[1], c[2], c[3], 1); o:SetSize(8, 8); o:ClearAllPoints(); o:SetPoint("CENTER", f.chart, "BOTTOMLEFT", x, y)
            local h = tex(holes, nr, "OVERLAY", 2)
            h:SetColorTexture(0.04, 0.035, 0.03, 1); h:SetSize(4, 4); h:ClearAllPoints(); h:SetPoint("CENTER", f.chart, "BOTTOMLEFT", x, y)
          end
          px, py, pv = x, y, v
        end
      end
    end
    hide(rings, nr + 1); hide(holes, nr + 1)
    nt = nt + 1
    local a = fs(nt); a:SetPoint("TOPLEFT", f.chart, "BOTTOMLEFT", 0, -4); a:SetText(GREY .. V.first .. "|r")
    nt = nt + 1
    local b = fs(nt); b:SetPoint("TOPRIGHT", f.chart, "BOTTOMRIGHT", 0, -4); b:SetText(GREY .. "now|r")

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
          if self.q then GameTooltip:AddDoubleLine("Listed", tostring(self.q), 0.62, 0.62, 0.62, 1, 1, 1) end
          GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
      h:Show()
      h:ClearAllPoints()
      local w = CW / V.slots
      h:SetSize(w, CH)
      h:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", (i - 1) * w, 0)
      h.a, h.b, h.q = home[i], bb[i], homeQ[i]
      local t = times[i]
      h.when = t and date and date(view == "h" and "%a %H:00" or (view == "d" and "%a %b %d" or "week of %b %d"), t) or ""
    end
    for i = V.slots + 1, #hits do hits[i]:Hide() end
  end
  if any == 0 then for i = 1, #hits do hits[i]:Hide() end end
  for i = nLine + 1, #lines do lines[i]:Hide() end
  hide(dots, nDot + 1)
  for i = nt + 1, #texts do texts[i]:Hide() end
  if any == 0 then hide(grids, 1); hide(bars, 1); hide(rings, 1); hide(holes, 1) end

  local hs = C.Transport and C.Transport.HomeShort and C.Transport.HomeShort() == "OG" and "OG/UC" or "SW/IF"
  f.legend:SetText("|cffb48cff━ AH · " .. hs .. "|r   |cffff8fc8━ AH · BB/GZ|r" .. (qmax > 0 and "   |cff7a64a8bars: listed|r" or "") .. (nr > 0 and (GREY .. "   hollow: moved 10%+|r") or "") .. (cost and (GREY .. "   ┄ your cost to make (" .. money(cost) .. ")|r") or ""))
  local mi = C.MarketItem and C.MarketItem(id)
  local wk = C.WeekAvg and C.WeekAvg(id)
  local pd = C.Discoveries and C.Discoveries.PerDay and C.Discoveries.PerDay(id)
  local loS, hiS
  for i = 1, V.slots do local v = home[i]; if v then loS = math.min(loS or v, v); hiS = math.max(hiS or v, v) end end
  local L = {}
  L[#L + 1] = GREY .. "Listed now|r  " .. WHITE .. money(mi and mi.m) .. "|r" .. ((mi and (mi.q or mi.n)) and (GREY .. "  (" .. (mi.q or mi.n) .. " listed)|r") or "")
  L[#L + 1] = GREY .. "Average this week|r  " .. WHITE .. money(wk) .. "|r"
  L[#L + 1] = GREY .. "Low / high (" .. V.label .. ")|r  " .. WHITE .. money(loS) .. " / " .. money(hiS) .. "|r"
  L[#L + 1] = GREY .. "Sells a day|r  " .. WHITE .. (pd and ("~" .. math.floor(pd + 0.5)) or "not measured yet") .. "|r"
  f.stats:SetText(table.concat(L, "\n"))
end


function PH.Show(id, o)
  if not id then return end
  if not f then build() end
  if f:IsShown() and shownId == id then f:Hide(); shownId = nil; return end
  shownId, opts = id, o or {}

  local by = opts.anchor
  f:ClearAllPoints()
  if by and by.GetRight and by:GetRight() then
    local room = (UIParent:GetRight() or 1920) - by:GetRight()
    if room >= W + 10 then f:SetPoint("TOPLEFT", by, "TOPRIGHT", 6, 0) else f:SetPoint("TOPRIGHT", by, "TOPLEFT", -6, 0) end
  else f:SetPoint("CENTER", 0, 60) end
  f:Show()
  if C.FrontKina then C.FrontKina(f) end
  PH.Draw()
end
function PH.Hide() if f then f:Hide(); shownId = nil end end


function PH.Open(id, o)
  if not id then return end
  if f and f:IsShown() and shownId == id then opts = o or opts; if C.FrontKina then C.FrontKina(f) end; PH.Draw(); return end
  if f and f:IsShown() then f:Hide(); shownId = nil end
  PH.Show(id, o)
end
function PH.Owner() return f and f:IsShown() and opts and opts.owner or nil end
function PH.FromCP() return f and f:IsShown() and opts and opts.fromCP or false end
function PH.ShownId() return f and f:IsShown() and shownId or nil end

if C.OnMarket then C.OnMarket(function() if f and f:IsShown() then pcall(PH.Draw) end end) end
