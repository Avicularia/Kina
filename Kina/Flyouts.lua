-- Kina













local ADDON, C = ...
local F = {}
C.Fly = F


F.SHORTEN = { "perf", "pockets", "party", "pick", "run", "goal", "route" }
F.ORDER = { bottom = { "mail", "goal", "party", "pockets", "route", "pick", "run", "perf" }, left = { "news", "clock", "herbs", "ores", "share" } }
F.BH, F.IW = 16, 18
F.GAP, F.VGAP = 2, 3
F.LW = 236
F.POP, F.TUCK = 0.20, 0.11
F.TAIL = 6

local UI = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\"
F.ART = UI
local w
local defs, btns = {}, {}
local cur, nextKey
local anim
local drv
local flipped = false
local rows = 1

local LOOK = {
  ready = { 0.14, 0.40, 0.13, 0.05, 0.16, 0.05, 0.43, 0.88, 0.42 },
  wait = { 0.50, 0.08, 0.06, 0.23, 0.03, 0.03, 1, 0.35, 0.28 },
  news = { 0.46, 0.11, 0.09, 0.22, 0.05, 0.04, 1, 0.45, 0.38 },
  open = { 0.63, 0.42, 0.11, 0.33, 0.21, 0.05, 1, 0.81, 0.37 },
}



local function rim() return (w and w.kinaFrame) and math.floor((w.kinaBorder or 20) * 0.7) or 0 end
F.Rim = rim
function F.Wide() return (w and w:GetWidth() or 300) + 2 * rim() end


local function paint(b)
  local c = LOOK[(cur == b.key and "open") or b.barLook or b.look or ""]
  if c then
    if not b.over then
      b.over = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.over:SetPoint("TOPLEFT", 1, -1); b.over:SetPoint("BOTTOMRIGHT", -1, 1)
      b.over:SetTexture("Interface\\Buttons\\WHITE8X8")
      b.edge = {}
      for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "BORDER", nil, 2); t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
        b.edge[i] = t
      end
    end
    if b.over.SetGradient and CreateColor then
      b.over:SetVertexColor(1, 1, 1, 1)
      pcall(b.over.SetGradient, b.over, "VERTICAL", CreateColor(c[4], c[5], c[6], 1), CreateColor(c[1], c[2], c[3], 1))
    else b.over:SetVertexColor(c[1], c[2], c[3], 1) end
    b.over:Show()
    for _, t in ipairs(b.edge) do t:SetColorTexture(c[7], c[8], c[9], 1); t:Show() end
  elseif b.over then
    b.over:Hide(); for _, t in ipairs(b.edge) do t:Hide() end
  end
  if b.glow then b.glow:SetShown(b.look == "ready" or b.look == "news") end
end

local function shape(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%d", "0")) end

local function widthFor(b, label)
  local has = (label or "") ~= ""
  b.t:SetText(label or "")
  local w0 = (has and (b.t:GetStringWidth() or 20) or 0) + 9 + (b.ic and ((b.ic:GetWidth() or 12) + (has and 3 or 0)) or 0)
  if b.arrow then w0 = w0 + 15 end
  return math.ceil(w0)
end

local function build(key)
  local d = defs[key]
  if btns[key] or not (d and w) then return btns[key] end
  local b = CreateFrame("Button", nil, w)
  b.key, b.side = key, d.side
  b:SetFrameLevel((w:GetFrameLevel() or 1) + 4)
  b:SetSize(F.IW, d.side == "left" and F.IW or F.BH)
  local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.10, 0.03, 0.02, 1)
  b.t = (C.Text and C.Text(b, "OVERLAY", "GameFontHighlightSmall")) or C.Text(b, "OVERLAY", "GameFontHighlightSmall")
  if b.t.SetWordWrap then b.t:SetWordWrap(false) end
  if C.Skin and C.Skin.Button then C.Skin.Button(b) end
  if not b.kinaSkin then
    for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local t = b:CreateTexture(nil, "BORDER"); t:SetColorTexture(1, 0.63, 0.06, 0.7); t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
    end
  end
  if d.icon then
    b.ic = b:CreateTexture(nil, "ARTWORK")
    local n = d.iconSize or (d.side == "left" and 14 or 12)
    b.ic:SetSize(n, n); b.ic:SetTexture(type(d.icon) == "function" and d.icon() or d.icon)
    if d.crop and b.ic.SetTexCoord then b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92) else b.ic:SetVertexColor(1, 0.86, 0.56) end
  end
  if d.arrow then
    b.arrow = b:CreateTexture(nil, "ARTWORK"); b.arrow:SetSize(13, 13); b.arrow:SetPoint("RIGHT", -3, 0); b.arrow:SetTexture(d.arrow)
  end
  if d.side == "left" then
    if b.ic then b.ic:SetPoint("CENTER", 0, 0) end
    b.t:Hide()
  elseif b.ic then b.ic:SetPoint("LEFT", 4, 0); b.t:SetPoint("LEFT", b.ic, "RIGHT", 3, 0)
  elseif b.arrow then b.t:SetPoint("LEFT", 5, 0)
  else b.t:SetPoint("CENTER", 0, 0) end
  if d.glow then
    b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -6); b.glow:SetPoint("TOPLEFT", -4, 4); b.glow:SetPoint("BOTTOMRIGHT", 4, -4)
    b.glow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\fx_round"); b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(d.glow[1], d.glow[2], d.glow[3]); b.glow:Hide()

    local per, lo, hi = (d.pulse or {})[1] or 1.25, (d.pulse or {})[2] or 0.45, (d.pulse or {})[3] or 0.95
    local t = 0
    C.GuardScript(b, "OnUpdate", "Flyouts:122", function(_, el)
      if not b.glow:IsShown() then return end
      t = t + (el or 0)
      local k = 0.5 - 0.5 * math.cos(t * 2 * math.pi / per)
      b.glow:SetAlpha(lo + (hi - lo) * k)
      if d.pulse and b.over and b.over:IsShown() then b.over:SetAlpha(0.7 + 0.3 * k) end
    end)
  end
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, btn) if d.plain then return end; if btn == "RightButton" and d.right then d.right() else F.Toggle(key) end end)
  b:HookScript("OnEnter", function(self)
    if not (GameTooltip and d.tip) then return end

    GameTooltip:SetOwner(self, ({ bottom = "ANCHOR_BOTTOM", top = "ANCHOR_TOP", left = "ANCHOR_LEFT", right = "ANCHOR_RIGHT" })[d.side or "bottom"] or "ANCHOR_BOTTOM")
    local title, body = d.tip()

    if self.barLook then title = (title or "") .. ": " .. ((self.on and self.label and self.label ~= "") and self.label or "|cffff5a47none|r") end
    GameTooltip:AddLine(title or "", 1, 0.82, 0)
    if body and body ~= "" then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  btns[key] = b
  return b
end


local function screen()
  local s = (w:GetEffectiveScale() or 1) / (UIParent and UIParent:GetEffectiveScale() or 1)
  if not s or s <= 0 then s = 1 end
  return w:GetLeft(), w:GetBottom(), w:GetRight(), w:GetTop(), (UIParent and UIParent:GetWidth() or 0) / s, (UIParent and UIParent:GetHeight() or 0) / s
end


local function layoutBar()
  for _, k in ipairs(F.ORDER.bottom) do local b = btns[k]; if b and k ~= "mail" then b:Hide() end end
  for _, f in ipairs(F.leads or {}) do if f.GetParent and f:GetParent() == w then f:Hide() end end




  local list = {}
  for _, k in ipairs(F.ORDER.left) do
    local b = btns[k]
    if b and b.on then list[#list + 1] = b elseif b then b:Hide() end
  end



  if F.barMail ~= false and defs.mail then
    local b = btns.mail or build("mail")
    if b then
      if not b.barForm then
        b.barForm = true
        b:SetSize(F.IW, F.IW); b.t:Hide()
        if b.ic then b.ic:ClearAllPoints(); b.ic:SetPoint("CENTER", 0, 0); b.ic:SetSize(14, 14) end
      end
      local look = b.on and "ready" or "wait"
      if b.barLook ~= look then b.barLook = look; paint(b) end
      list[#list + 1] = b
    end
  elseif btns.mail then btns.mail:Hide() end
  F.barCount = #list
  if w.kinaOnIcons then w.kinaOnIcons(#list) end
  local s, x0 = F.BAR_ICON, w.kinaIconX or F.BAR_X
  for i, b in ipairs(list) do
    b.x, b.y = x0 + (i - 1) * (F.IW * s + 1), 0
    if b.SetScale then b:SetScale(s) end
    b:ClearAllPoints(); b:SetPoint("LEFT", w, "LEFT", b.x / s, (w.kinaDy or 0) / s); b:Show()
  end
  if w.SetClampRectInsets then w:SetClampRectInsets(0, 0, w.kinaClampTop or 0, 0) end
  rows = 0
  F.Fit()
end
F.BAR_X = 3
F.BAR_ICON = 16 / 18
F.BAR_PANEL = 300
function F.Layout()
  if not w then return end
  if w.kinaBarHost then return layoutBar() end
  local r = rim()
  local l, _, rt, _, sw = screen()
  local need = r + F.IW + F.TAIL + F.LW
  flipped = (l and rt and sw and l < need and (sw - rt) > l) and true or false




  local x0 = r > 0 and -(r - 1) or 0
  local right = (w:GetWidth() or 300) - x0
  local list = {}
  for _, k in ipairs(F.ORDER.bottom) do
    local b = btns[k]
    if b and b.on then list[#list + 1] = b elseif b then b:Hide() end
  end

  local lead = 0
  for _, f in ipairs(F.leads or {}) do
    if f:IsShown() then
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", w, "BOTTOMLEFT", x0 + lead, -(r - 2)); f:SetHeight(F.BH)
      lead = lead + (f:GetWidth() or 40) + F.GAP
    end
  end
  F.lead = lead
  local function need(useShort)
    local tot = 0
    for i, b in ipairs(list) do
      local short = useShort[b.key] and b.shortW
      tot = tot + (short or b.fullW or b:GetWidth() or 30) + (i > 1 and F.GAP or 0)
    end
    return tot
  end
  local useShort = {}
  for _, k in ipairs(F.SHORTEN) do
    if need(useShort) <= right - x0 - lead then break end
    for _, b in ipairs(list) do if b.key == k and b.shortW then useShort[k] = true end end
  end
  local x, line = x0 + lead, 0
  local lineOf = {}
  for _, b in ipairs(list) do
    local short = useShort[b.key] and b.shortW and true or false
    if b.short ~= nil and b.isShort ~= short then b.isShort = short; b.t:SetText(short and b.short or b.label or "") end
    local bw = short and b.shortW or b.fullW or b:GetWidth() or 30
    b:SetWidth(bw)
    if x > x0 and x + bw > right then x = x0; line = line + 1 end
    b.x, b.y, b.line = x, r - 2 + line * (F.BH + 2), line
    lineOf[line] = b
    x = x + bw + F.GAP
  end

  local rb = btns.route
  if rb and rb.on and rb.line then
    local last = lineOf[rb.line]
    local spare = right - (last.x + (last:GetWidth() or 0))
    if spare > 0 then
      rb:SetWidth((rb:GetWidth() or 40) + spare)
      for _, b in ipairs(list) do if b.line == rb.line and b.x > rb.x then b.x = b.x + spare end end
    end
  end

  local pb = btns.perf
  if pb and pb.on and pb.line and lineOf[pb.line] == pb then pb.x = math.max(pb.x, right - (pb:GetWidth() or 0)) end
  for _, b in ipairs(list) do b:ClearAllPoints(); b:SetPoint("TOPLEFT", w, "BOTTOMLEFT", b.x, -b.y); b:Show() end
  rows = (#list > 0) and (line + 1) or (lead > 0 and 1 or 0)

  local i = 0
  for _, k in ipairs(F.ORDER.left) do
    local b = btns[k]
    if b and b.on then
      b.y = (((w:GetHeight() or 200) < 150) and 6 or 30) + i * (F.IW + F.VGAP); i = i + 1
      b:ClearAllPoints()
      if flipped then b:SetPoint("TOPLEFT", w, "TOPRIGHT", r - 2, -b.y) else b:SetPoint("TOPRIGHT", w, "TOPLEFT", -(r - 2), -b.y) end
      b:Show()
    elseif b then b:Hide() end
  end
  F.Fit()
end

local function box(key)
  local b, f = btns[key], defs[key].frame()
  if not (b and f) then return end
  local W, H, r = w:GetWidth() or 300, w:GetHeight() or 200, rim()
  local fw, fh = f:GetWidth() or 200, f:GetHeight() or 80
  if w.kinaBarHost then
    local side = F.IW * F.BAR_ICON
    local px = (b.x or 0) + side / 2
    local y1 = H + F.TAIL
    local _, bot, _, top, _, sh = screen()
    local x1 = math.max(0, math.min(b.x or 0, W - fw))
    if bot ~= nil and bot - F.TAIL - fh < 0 and top ~= nil and (sh - top) > bot then return x1, -4 - fh, px, -4, f, "up" end
    return x1, y1, px, y1 - F.TAIL, f, "down"
  end
  if b.side == "bottom" then
    local px = (b.x or 0) + (b:GetWidth() or 30) / 2
    local y1 = H + (r - 2) + rows * (F.BH + 2) - 2 + F.TAIL
    local mode = C.settings.attachStack
    local up = mode == "up"
    if mode ~= "up" and mode ~= "down" then
      local _, bot, _, top, _, sh = screen()
      up = bot ~= nil and bot - (y1 - H) - fh < 0 and top ~= nil and (sh - top) > bot
    end
    if up then return -r, -(r > 0 and 28 or 4) - fh, px, -(r > 0 and 28 or 4), f, "up" end
    return -r, y1, px, y1 - F.TAIL, f, "down"
  end
  local py = (b.y or 0) + F.IW / 2
  local y1 = math.max(-10, py - math.min(fh / 2, 22))
  local off = (r - 2) + F.IW + F.TAIL
  if flipped then return W + off, y1, W + off - F.TAIL, py, f, "right" end
  return -off - fw, y1, -off + F.TAIL, py, f, "left"
end

local function tail(f, dir, dx, dy)
  if not f.flyTail then
    f.flyTail = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    f.flyTail:SetTexture(UI .. "fly_tail"); f.flyTail:SetVertexColor(0.86, 0.6, 0.24, 1)
  end
  local t = f.flyTail
  t:ClearAllPoints()
  if dir == "down" then t:SetSize(12, F.TAIL); t:SetPoint("BOTTOM", f, "TOPLEFT", dx, 0); if t.SetRotation then t:SetRotation(0) end; t:Show()
  elseif dir == "up" then t:Hide()
  else
    t:SetSize(12, 12); t:SetPoint("CENTER", f, dir == "left" and "TOPRIGHT" or "TOPLEFT", dir == "left" and 3 or -3, -dy)
    if t.SetRotation then t:SetRotation(dir == "left" and -math.pi / 2 or math.pi / 2) end; t:Show()
  end
end

local function put(key, s)
  local x1, y1, px, py, f, dir = box(key)
  if not f then return end
  s = math.max(0.03, s)
  f:SetScale(s)
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", w, "TOPLEFT", (px + (x1 - px) * s) / s, -(py + (y1 - py) * s) / s)
  if s == 1 then tail(f, dir, px - x1, py - y1) end
end

function F.Fit(key)
  if cur and (key == nil or key == cur) and not anim then put(cur, 1) end
end



function F.Ease(dir, k)
  if dir > 0 then local c = 1.45; local q = k - 1; return 1 + (c + 1) * q * q * q + c * q * q end
  return 1 - k * k * k
end
local open
local function finish()
  local a = anim
  anim = nil; drv:Hide()
  local f = defs[a.key].frame()
  if a.dir > 0 then put(a.key, 1); if f then f:SetAlpha(1) end
  else
    if f then f:Hide(); f:SetScale(1); f:SetAlpha(1) end
    if nextKey then local k = nextKey; nextKey = nil; if btns[k] and btns[k].on then open(k) end end
  end
end
local function run(key, dir)
  anim = { key = key, dir = dir, t = 0 }
  if not drv then
    drv = CreateFrame("Frame")
    C.GuardScript(drv, "OnUpdate", "Flyouts:293", function(_, el)
      local a = anim
      if not a then drv:Hide(); return end
      a.t = a.t + (el or 0)
      local k = a.t / (a.dir > 0 and F.POP or F.TUCK)
      if k >= 1 then finish(); return end
      put(a.key, F.Ease(a.dir, k))
    end)
  end
  put(key, dir > 0 and 0.03 or 1)
  drv:Show()
end
open = function(key)
  local d = defs[key]
  local f = d.frame()
  if not f then return end
  cur = key
  f:SetParent(w); f:SetFrameLevel((w:GetFrameLevel() or 1) + 34)
  if d.side == "left" then f:SetWidth(F.LW) elseif w.kinaBarHost then f:SetWidth(F.BAR_PANEL) else f:SetWidth(F.Wide()) end
  if f.SetClampedToScreen then f:SetClampedToScreen(false) end
  f:Show()
  if d.fill then pcall(d.fill) end
  for _, b in pairs(btns) do paint(b) end
  run(key, 1)
end
local function close()
  local key = cur
  cur = nil
  for _, b in pairs(btns) do paint(b) end
  if key then run(key, -1) end
end

function F.Current() return cur end
function F.IsOut(key) return cur == key end
function F.Button(key) return btns[key] end
function F.Shown() local t = {}; for k, b in pairs(btns) do if b.IsShown and b:IsShown() then t[#t + 1] = { k, b } end end; table.sort(t, function(a, b) return a[1] < b[1] end); return t end
function F.Close()
  C.settings.flyOpen = nil; nextKey = nil
  if cur then close() end
end
function F.Open(key)
  if not (w and defs[key]) or defs[key].plain then return end
  build(key)
  C.settings.flyOpen = key
  if cur == key then return end
  if not (btns[key] and btns[key].on) then return end
  if cur then nextKey = key; close()
  elseif anim then nextKey = key
  else open(key) end
end
local function widest(b, label)
  local m = widthFor(b, label)
  for _, d in ipairs({ "0", "4", "8" }) do
    local n = widthFor(b, (tostring(label or ""):gsub("(|c%x%x%x%x%x%x%x%x)", "\1"):gsub("%d", d)))
    if n > m then m = n end
  end
  return m
end
function F.Toggle(key) if cur == key or nextKey == key then F.Close() else F.Open(key) end end


function F.Add(key, d) defs[key] = d; d.key = key end
function F.Def(key) return defs[key] end
function F.Set(key, on, label, look, short)
  if not (w and defs[key]) then return end
  on = on and true or false
  local b = btns[key]
  if not b then if not on then return end; b = build(key) end
  local moved = b.on ~= on
  b.on = on
  if on then
    if b.look ~= look then b.look = look; paint(b) end
    if b.side == "bottom" then
      short = short or defs[key].short
      local sh = shape(label) .. "\1" .. shape(short)
      if b.label ~= label or b.short ~= short then
        b.label, b.short = label, short
        b.t:SetText((b.isShort and short) or label or "")
      end
      if b.shape ~= sh then
        b.shape = sh


        b.fullW = widest(b, label)
        b.shortW = short and widest(b, short) or nil
        b.t:SetText((b.isShort and short) or label or "")
        moved = true
      end
    end
  end
  if not on and (cur == key or (anim and anim.key == key)) then
    if anim and anim.key == key then anim = nil; if drv then drv:Hide() end end
    local f = defs[key].frame()
    if f then f:Hide(); f:SetScale(1) end
    if cur == key then cur = nil end
    if nextKey and btns[nextKey] and btns[nextKey].on then local k = nextKey; nextKey = nil; open(k) end
  end
  if moved then F.Layout() end
  if on and not cur and not anim and C.settings.flyOpen == key then open(key) end
end

function F.Arrow(key, rel, lit)
  local b = btns[key]
  if not (b and b.arrow) then return end
  if rel and b.arrow.SetRotation then b.arrow:SetRotation(rel) end
  local g = lit == false and 0.5 or 1
  b.arrow:SetVertexColor(g, g, g)
end
function F.SetLead(frames) F.leads = frames; if w then F.Layout() end end
function F.Host(frame)

  if anim then anim = nil; if drv then drv:Hide() end end
  if cur or nextKey then
    local d = cur and defs[cur]
    local f = d and d.frame and d.frame()
    if f then f:Hide(); f:SetScale(1); f:SetAlpha(1) end
    cur, nextKey = nil, nil
  end
  w = frame
  for _, b in pairs(btns) do
    b:SetParent(w); if b.SetScale then b:SetScale(1) end; b:SetFrameLevel((w:GetFrameLevel() or 1) + 4)
    if b.barForm then
      b.barForm, b.barLook = nil, nil
      b:SetHeight(F.BH); b:SetWidth(b.fullW or F.IW); b.t:Show()
      if b.ic then b.ic:ClearAllPoints(); b.ic:SetPoint("LEFT", 4, 0); b.ic:SetSize(12, 12) end
      if not b.on then b:Hide() end
    end
    paint(b)
  end
end
function F.HostOf() return w end
