-- Kina: the iron look (1.1.0). Draws Kina's windows, buttons, tiles, tabs and chips
-- with the LOCKED UI pieces (handoff Revs 58-64): A-30 window frame, A-31 buttons
-- (4 states), A-32 stat tile, A-33 header bar, A-34 tabs, A-35 chip, A-36 row.
-- The art is only resized for the game (Media/UI/*.tga, SkinData.lua), never redrawn.
-- 9-slice rules (Rev 59): corners kept whole, edges TILED from the middle 30-70% of
-- each side (never stretched), centre stretched. Settings > "Kina iron look" turns it
-- off (the classic look); the switch applies after a /reload.
local _, C = ...
local S = {}
C.Skin = S

local PATH = "Interface\\AddOns\\Kina\\Media\\UI\\"
-- 2.5.44 (Taylor: "when we make full ui skins ... they need to be made to replace every stock
-- forged iron border. This should be a modular process"): a skin is a folder under Media\UI
-- holding its own copy of any piece (frame, buttons, tabs, header, rows, tiles, scrollbar,
-- leather); a piece a skin doesn't have stays iron. Buttons and panels, drawn in code, take
-- the skin's colours. Earned skins only; chosen in Cosmetics; applied with a /reload.
S.SKINS = {
  rose = { name = "Scarlet Rose", need = 5, btn = { normal = { 0.40, 0.06, 0.05, 0.17, 0.02, 0.02 }, over = { 0.58, 0.10, 0.07, 0.26, 0.03, 0.03 },
    down = { 0.20, 0.03, 0.02, 0.30, 0.05, 0.04 }, sel = { 0.72, 0.16, 0.08, 0.38, 0.06, 0.04 } }, rim = { 1, 0.8, 0.38 }, panel = { 0.09, 0.015, 0.012, 0.72 }, text = { 1, 0.88, 0.7 } },
  obsession = { name = "Scarlet Obsession", need = 10, petals = true, btn = { normal = { 0.46, 0.05, 0.12, 0.19, 0.02, 0.05 }, over = { 0.64, 0.09, 0.18, 0.28, 0.03, 0.07 },
    down = { 0.22, 0.02, 0.06, 0.34, 0.04, 0.09 }, sel = { 0.78, 0.14, 0.24, 0.42, 0.05, 0.10 } }, rim = { 1, 0.82, 0.45 }, panel = { 0.10, 0.012, 0.03, 0.72 }, text = { 1, 0.86, 0.86 } },
}
function S.Earned(key)
  local sk = S.SKINS[key]
  return sk ~= nil and ((C.Pets and C.Pets.BestLevel and C.Pets.BestLevel()) or 0) >= sk.need
end
-- the skin in use (set at load: a /reload applies a new choice)
local current
function S.Current()
  if current == nil then
    if not C.db then return nil end -- (2.5.52: not before your saved data is loaded)
    local k = C.db.skin
    current = (k and S.Earned(k)) and k or false
  end
  return current or nil
end
function S.Dir(key) key = key or S.Current(); return key and (key .. "\\") or "" end
local function skinOf(opts) return (opts and opts.skin) or S.Current() end

function S.On()
  return C.settings ~= nil and C.settings.look ~= "classic" and C.SkinData ~= nil and C.SkinData.frame ~= nil
end

------------------------------------------------------------------ 9-slice
local Nine = {}
Nine.__index = Nine

-- piece: a SkinData name. border: in-game size of the top edge (or, for a strip with
-- no top/bottom inset, the strip's height). opts: layer, sub, outset, noCenter, alpha,
-- owner (the frame that holds the textures, when it isn't the one they're measured on:
-- so a strip can sit under its window's text)
function S.Nine(parent, piece, border, opts)
  local n = setmetatable({ parent = parent, piece = piece, border = border, opts = opts or {}, pool = {}, used = 0 }, Nine)
  if parent.HookScript then
    parent:HookScript("OnSizeChanged", function() n:Layout() end)
    parent:HookScript("OnShow", function() n:Layout() end)
  end
  n:Layout()
  return n
end

function Nine:get()
  self.used = self.used + 1
  local t = self.pool[self.used]
  if not t then
    t = (self.opts.owner or self.parent):CreateTexture(nil, self.opts.layer or "BACKGROUND", nil, self.opts.sub or 0)
    self.pool[self.used] = t
  end
  t:ClearAllPoints()
  local sk = skinOf(self.opts)
  t:SetTexture(PATH .. S.Dir(sk) .. self.piece)
  -- 0.9.16 (Taylor): the banner/logo gold. The art files stay as they are (locked); their
  -- gold is warmed as it's drawn. The iron frame keeps its own colour. (A skin: as painted.)
  if self.piece ~= "frame" and not sk then t:SetVertexColor(1, 0.86, 0.62) else t:SetVertexColor(1, 1, 1) end
  if self.opts.alpha then t:SetAlpha(self.opts.alpha) end
  t:Show()
  return t
end

-- x, y from the top-left of the drawn area (in game units); u/v in texture pixels
function Nine:place(x, y, w, h, u0, u1, v0, v1)
  if w <= 0.01 or h <= 0.01 then return end
  local d, o = C.SkinData[self.piece], self.opts.outset or 0
  local t = self:get()
  t:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x - o, -(y - o))
  t:SetSize(w, h)
  t:SetTexCoord(u0 / d.tw, u1 / d.tw, v0 / d.th, v1 / d.th)
end

-- a run of tiles along an edge: copies of the source's middle 30-70%, the last one cut short
function Nine:run(horiz, from, to, fixedPos, thick, a0, a1, b0, b1, k)
  -- the tiled part: the middle 30-70% of the edge, or the piece's own clean range (mid)
  local d = C.SkinData[self.piece]
  local m0, m1 = 0.3, 0.7
  if d and d.mid then m0, m1 = d.mid[1], d.mid[2] end
  local srcLen = (a1 - a0) * (m1 - m0)
  local s0 = a0 + (a1 - a0) * m0
  local seg = srcLen * k
  if seg < 1 then return end
  local pos = from
  local guard = 0
  while pos < to - 0.01 and guard < 200 do
    guard = guard + 1
    local len = math.min(seg, to - pos)
    local frac = len / seg
    if horiz then self:place(pos, fixedPos, len, thick, s0, s0 + srcLen * frac, b0, b1)
    else self:place(fixedPos, pos, thick, len, b0, b1, s0, s0 + srcLen * frac) end
    pos = pos + len
  end
end

function Nine:Layout()
  local d = C.SkinData and C.SkinData[self.piece]
  if not d then return end
  local o = self.opts.outset or 0
  local W = (self.parent:GetWidth() or 0) + 2 * o
  local H = (self.parent:GetHeight() or 0) + 2 * o
  -- nothing changed since the last layout: keep it (buttons are shown and hidden a lot)
  local key = self.piece .. ":" .. math.floor(W * 4 + 0.5) .. ":" .. math.floor(H * 4 + 0.5) .. ":" .. o
  if key == self.key then return end
  self.key = key
  self.used = 0
  if W > 1 and H > 1 then
    if not d.inset then
      -- stretched whole (the oval chip)
      self:place(0, 0, W, H, 0, d.w, 0, d.h)
    else
      local l, r, t, b = d.inset[1], d.inset[2], d.inset[3], d.inset[4]
      local k
      if t == 0 and b == 0 then k = H / d.h
      elseif l == 0 and r == 0 then k = W / d.w
      else k = self.border / math.max(t, b) end
      local cl, cr, ct, cb = l * k, r * k, t * k, b * k
      -- never let the corners overlap on a small frame
      if cl + cr > W then local f = W / (cl + cr); cl, cr = cl * f, cr * f end
      if ct + cb > H then local f = H / (ct + cb); ct, cb = ct * f, cb * f end
      local x1, x2, y1, y2 = l, d.w - r, t, d.h - b
      local midW, midH = W - cl - cr, H - ct - cb
      if l == 0 and r == 0 then
        -- a vertical strip (the scrollbar track): end caps whole, middle tiled
        self:place(0, 0, W, ct, 0, d.w, 0, y1)
        self:place(0, H - cb, W, cb, 0, d.w, y2, d.h)
        self:run(false, ct, H - cb, 0, W, y1, y2, 0, d.w, k)
      elseif t > 0 then
        self:place(0, 0, cl, ct, 0, x1, 0, y1)
        self:place(W - cr, 0, cr, ct, x2, d.w, 0, y1)
        self:run(true, cl, W - cr, 0, ct, x1, x2, 0, y1, k)
      end
      if b > 0 and not (l == 0 and r == 0) then
        self:place(0, H - cb, cl, cb, 0, x1, y2, d.h)
        self:place(W - cr, H - cb, cr, cb, x2, d.w, y2, d.h)
        self:run(true, cl, W - cr, H - cb, cb, x1, x2, y2, d.h, k)
      end
      if l == 0 and r == 0 then
        -- (vertical strip: done above)
      elseif t == 0 and b == 0 then
        -- a horizontal strip: end caps whole, middle tiled
        self:place(0, 0, cl, H, 0, x1, 0, d.h)
        self:place(W - cr, 0, cr, H, x2, d.w, 0, d.h)
        self:run(true, cl, W - cr, 0, H, x1, x2, 0, d.h, k)
      else
        self:run(false, ct, H - cb, 0, cl, y1, y2, 0, x1, k)
        self:run(false, ct, H - cb, W - cr, cr, y1, y2, x2, d.w, k)
        if not self.opts.noCenter then self:place(cl, ct, midW, midH, x1, x2, y1, y2) end
      end
    end
  end
  for i = self.used + 1, #self.pool do self.pool[i]:Hide() end
end

function Nine:SetPiece(piece)
  if piece == self.piece then return end
  local a, b = C.SkinData[self.piece], C.SkinData[piece]
  self.piece = piece
  if a and b and a.tw == b.tw and a.th == b.th and a.w == b.w and a.h == b.h and self.key then
    -- same size and slices (the 4 button states, the 3 tabs): just swap the texture
    for i = 1, self.used do self.pool[i]:SetTexture(PATH .. S.Dir(skinOf(self.opts)) .. piece) end
    self.key = piece .. self.key:match("(:.*)$")
    return
  end
  self:Layout()
end

function Nine:Show(on) for i = 1, self.used do if on then self.pool[i]:Show() else self.pool[i]:Hide() end end end

------------------------------------------------------------------ pieces
-- the window frame: drawn on its own frame above the content (clicks pass through);
-- the gold trim sits just inside the window's edge
function S.Frame(f, border, bg)
  if not S.On() or f.kinaFrame then return end
  if bg ~= false then
    local fill = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
    -- 1.5.5: a textured dark background (leather and stone), still solid
    fill:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\bg_texture"); fill:SetVertexColor(1, 1, 1, 1)
    if S.Current() then fill:SetTexture(PATH .. S.Dir() .. "leather") end
    f.kinaFill = fill
  end
  if S.Current() and S.Effects then pcall(S.Effects, f, S.Current()) end
  local holder = CreateFrame("Frame", nil, f)
  holder:SetAllPoints(f)
  holder:SetFrameLevel(f:GetFrameLevel() + 30)
  if holder.EnableMouse then holder:EnableMouse(false) end
  f.kinaFrame = S.Nine(holder, "frame", border, { layer = "ARTWORK", outset = math.floor(border * 0.7), noCenter = true })
  return f.kinaFrame
end

local function hideRegions(b)
  for _, k in ipairs({ "Left", "Middle", "Right", "LeftSeparator", "RightSeparator" }) do
    if b[k] and b[k].SetAlpha then b[k]:SetAlpha(0) end
  end
  for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
    local tex = b[get] and b[get](b)
    if tex and tex.SetAlpha then tex:SetAlpha(0) end
  end
end

-- a button: 4 states (normal / hover / pressed / disabled)
-- 1.5.5 (Taylor: "all bars and buttons get the same pass"): one look everywhere: a dark
-- bronze fill with a soft vertical gradient, a fine gold rim, a light top edge; brighter
-- on hover, gold-filled when selected (tabs and page buttons), dim when disabled.
local BTN = { normal = { 0.13, 0.10, 0.06, 0.07, 0.055, 0.035 }, over = { 0.22, 0.17, 0.09, 0.12, 0.09, 0.05 },
  down = { 0.06, 0.05, 0.03, 0.10, 0.08, 0.045 }, sel = { 0.36, 0.27, 0.10, 0.20, 0.15, 0.06 } }
local function grad(t, c)
  if t.SetGradient and CreateColor then
    pcall(t.SetGradient, t, "VERTICAL", CreateColor(c[4], c[5], c[6], 0.96), CreateColor(c[1], c[2], c[3], 0.96))
  else t:SetColorTexture(c[1], c[2], c[3], 0.96) end
end
function S.Button(b, border)
  if not S.On() or not b or b.kinaSkin then return end
  hideRegions(b)
  local fill = b:CreateTexture(nil, "BACKGROUND", nil, 1); fill:SetPoint("TOPLEFT", 1, -1); fill:SetPoint("BOTTOMRIGHT", -1, 1)
  fill:SetTexture("Interface\\Buttons\\WHITE8X8")
  local rim = {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = b:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.86, 0.56, 0.13, 0.95)
    t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
    rim[i] = t
  end
  local shine = b:CreateTexture(nil, "BORDER", nil, 1); shine:SetPoint("TOPLEFT", 2, -2); shine:SetPoint("TOPRIGHT", -2, -2); shine:SetHeight(1)
  shine:SetColorTexture(1, 0.78, 0.43, 0.22)
  b.kinaSkin = { fill = fill, rim = rim }
  local function state()
    hideRegions(b)
    local sk = S.SKINS[b.kinaSkinKey or S.Current() or ""]
    local P = sk and sk.btn or BTN
    local c = P.normal
    if b.kinaSel then c = P.sel elseif b.kinaDown then c = P.down elseif b.kinaOver then c = P.over end
    grad(fill, c)
    local bright = (b.kinaOver or b.kinaSel) and 1 or 0.8
    local rc = sk and sk.rim or { 1, 0.65, 0.13 }
    for _, t in ipairs(rim) do t:SetColorTexture(rc[1] * bright, rc[2] * bright, rc[3] * bright, 0.95) end
    local fs = b.GetFontString and b:GetFontString()
    local off = b.IsEnabled and not b:IsEnabled()
    b:SetAlpha(off and 0.45 or 1)
    if fs then if b.kinaSel then fs:SetTextColor(1, 0.77, 0.25) elseif sk then fs:SetTextColor(sk.text[1], sk.text[2], sk.text[3]) else fs:SetTextColor(0.96, 0.84, 0.59) end end
  end
  b.kinaState = state
  b:HookScript("OnEnter", function() b.kinaOver = true; state() end)
  b:HookScript("OnLeave", function() b.kinaOver = false; b.kinaDown = false; state() end)
  b:HookScript("OnMouseDown", function() b.kinaDown = true; state() end)
  b:HookScript("OnMouseUp", function() b.kinaDown = false; state() end)
  pcall(b.HookScript, b, "OnEnable", state)
  pcall(b.HookScript, b, "OnDisable", state)
  if hooksecurefunc then
    pcall(hooksecurefunc, b, "LockHighlight", C.Safe("tab highlight", function() b.kinaSel = true; state() end))
    pcall(hooksecurefunc, b, "UnlockHighlight", C.Safe("tab highlight", function() b.kinaSel = nil; state() end))
  end
  b:HookScript("OnShow", state)
  state()
end

-- 1.2.0: a big panel: the tray's iron border (A-32) on a flat dark fill (its recessed
-- centre only works small; stretched to a panel it looked like a pit)
function S.Panel(f, border)
  if not S.On() or f.kinaSkin then return end
  -- 1.5.5: a dark glass panel over the textured window, fine gold rim, light top line
  local fill = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  fill:SetPoint("TOPLEFT", 1, -1); fill:SetPoint("BOTTOMRIGHT", -1, 1)
  fill:SetColorTexture(0.035, 0.03, 0.025, 0.66)
  local skp = S.SKINS[S.Current() or ""]
  if skp then fill:SetColorTexture(skp.panel[1], skp.panel[2], skp.panel[3], skp.panel[4]) end
  for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.52, 0.35, 0.11, 1)
    t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
  end
  local top = f:CreateTexture(nil, "BORDER", nil, 1); top:SetPoint("TOPLEFT", 8, -2); top:SetPoint("TOPRIGHT", -8, -2); top:SetHeight(1)
  top:SetColorTexture(0.94, 0.63, 0.19, 0.55)
  f.kinaSkin = { fill = fill }
end

-- a stat tile (the recessed tray)
function S.Tile(t, border)
  if not S.On() or t.kinaSkin then return end
  t.kinaSkin = S.Nine(t, "tile", border or 6, { layer = "BACKGROUND", sub = 2 })
end

-- a horizontal bar (header A-33, row divider A-36) across a frame
-- (the textures belong to the parent, so its text stays on top; the holder only sizes them)
function S.Strip(parent, piece, height, layer)
  if not S.On() then return end
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetHeight(height)
  if holder.EnableMouse then holder:EnableMouse(false) end
  holder.nine = S.Nine(holder, piece, height, { layer = layer or "BORDER", owner = parent })
  return holder
end

-- the oval status chip: the colour moves from the background to the text
function S.Chip(chip)
  if not S.On() or chip.kinaSkin then return end
  chip.kinaSkin = S.Nine(chip, "chip", chip:GetHeight() or 18, { layer = "BACKGROUND" })
  if chip.bg then chip.bg:Hide() end
end
function S.ChipColor(chip, r, g, b)
  if not (chip and chip.kinaSkin) then return false end
  -- lighten the state colour so it reads on dark iron
  local function up(v) return math.min(1, 0.35 + v * 1.6) end
  if chip.text then chip.text:SetTextColor(up(r), up(g), up(b)) end
  return true
end

-- a tab: active (raised, bright) or inactive (dimmed, 4 px lower)
function S.Tab(b)
  if not S.On() or b.kinaTab then return end
  hideRegions(b)
  b.kinaTab = S.Nine(b, "tab_dim", 9, { layer = "BACKGROUND" })
  b:HookScript("OnShow", function() hideRegions(b) end)
end
function S.TabActive(b, on)
  if not (b and b.kinaTab) then return end
  b.kinaTab:SetPiece(on and "tab_active" or "tab_dim")
  b.kinaTab.opts.outset = on and 2 or 0
  b.kinaTab:Layout() -- (the layout key includes the outset)
end

-- the Blizzard window template's own art, hidden under the iron frame
function S.HideTemplate(f)
  if not S.On() then return end
  for _, k in ipairs({ "NineSlice", "Bg", "TitleBg", "TopTileStreaks", "Inset" }) do
    local r = f[k]
    if r then if r.Hide then r:Hide() end end
  end
  if f.Inset then f.Inset:Hide() end
end

-- 1.1.1: the corner resize grip as an iron knob (A-37), no gold box
function S.Grip(grip)
  if not S.On() then return false end
  grip:SetSize(22, 22)
  -- inside the frame's corner, above the frame (which is drawn over the window's edge)
  local p = grip:GetParent()
  if p then
    -- 1.2.0: on the frame's bottom-right rivet (grab the rivet to resize), clear of the buttons
    grip:ClearAllPoints(); grip:SetPoint("CENTER", p, "BOTTOMRIGHT", 3, -3)
    grip:SetFrameLevel(p:GetFrameLevel() + 40)
  end
  local t = grip:CreateTexture(nil, "ARTWORK")
  t:SetAllPoints(); t:SetTexture(PATH .. S.Dir() .. "scroll_knob")
  local d = C.SkinData.scroll_knob
  t:SetTexCoord(0, d.w / d.tw, 0, d.h / d.th)
  t:SetAlpha(1)
  -- 1.0.5 (Taylor: make the draggables easier to notice): a soft gold glow on the knob
  local g = grip:CreateTexture(nil, "OVERLAY")
  g:SetPoint("CENTER", t, "CENTER"); g:SetSize(34, 34)
  g:SetTexture(PATH .. S.Dir() .. "scroll_knob"); g:SetTexCoord(0, d.w / d.tw, 0, d.h / d.th); g:SetBlendMode("ADD"); g:SetVertexColor(1, 0.7, 0.25); g:SetAlpha(0.4)
  grip.kinaKnob = t
  grip:HookScript("OnEnter", function() g:SetAlpha(1) end)
  grip:HookScript("OnLeave", function() g:SetAlpha(0.4) end)
  return true
end

-- 1.1.1: a vertical scrollbar (A-37 track and knob). onScroll(value) gets whole steps.
function S.Scrollbar(parent, onScroll)
  local sb = CreateFrame("Slider", nil, parent)
  sb:SetWidth(18)
  -- 1.0.5 (Taylor: dragging still didn't work): above the list rows, which reached under
  -- it and took the clicks
  if sb.SetFrameLevel and parent.GetFrameLevel then sb:SetFrameLevel((parent:GetFrameLevel() or 1) + 30) end
  -- 1.0.5 (Taylor: "this scroll bar doesn't work when you click to drag it"): a slider
  -- only takes the mouse when it's told to; without this the knob couldn't be dragged
  sb:EnableMouse(true)
  if sb.SetHitRectInsets then sb:SetHitRectInsets(-4, -4, 0, 0) end
  if sb.SetOrientation then sb:SetOrientation("VERTICAL") end
  sb:SetMinMaxValues(0, 0); sb:SetValue(0)
  if sb.SetValueStep then sb:SetValueStep(1) end
  if sb.SetObeyStepOnDrag then sb:SetObeyStepOnDrag(true) end
  local thumb = sb:CreateTexture(nil, "OVERLAY")
  thumb:SetSize(22, 26) -- (1.0.5: bigger, easier to see and grab)
  if S.On() then
    sb.track = S.Nine(sb, "scroll_track", 16, { layer = "BACKGROUND" })
    thumb:SetTexture(PATH .. S.Dir() .. "scroll_knob")
    local d = C.SkinData.scroll_knob
    thumb:SetTexCoord(0, d.w / d.tw, 0, d.h / d.th)
  else
    local bg = sb:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.45)
    thumb:SetColorTexture(1, 0.63, 0.06, 0.85); thumb:SetSize(12, 24)
  end
  if sb.SetThumbTexture then sb:SetThumbTexture(thumb) end
  -- 1.0.5: a glow on the knob when the mouse is over the bar or dragging it
  local glow = sb:CreateTexture(nil, "OVERLAY", nil, 1)
  glow:SetPoint("CENTER", thumb, "CENTER"); glow:SetSize(34, 38)
  if S.On() then local d = C.SkinData.scroll_knob; glow:SetTexture(PATH .. S.Dir() .. "scroll_knob"); glow:SetTexCoord(0, d.w / d.tw, 0, d.h / d.th)
  else glow:SetColorTexture(1, 0.75, 0.3, 1) end
  glow:SetBlendMode("ADD"); glow:SetVertexColor(1, 0.7, 0.25); glow:SetAlpha(0.35)
  sb:SetScript("OnEnter", function() glow:SetAlpha(0.9) end)
  sb:SetScript("OnLeave", function(self) if not self.kinaDrag then glow:SetAlpha(0.35) end end)
  -- 1.0.5: Kina drags it itself (click anywhere on the bar and hold): the knob follows the
  -- mouse whatever the game's slider does, and redraws don't snap it back mid-drag
  local function follow(self)
    local top, bottom = self:GetTop(), self:GetBottom()
    local _, y = GetCursorPosition()
    if not (top and bottom and y) or top <= bottom then return end
    y = y / (self:GetEffectiveScale() or 1)
    local lo, hi = 0, self.kinaMax or 0
    local half = 13
    local frac = (top - half - y) / math.max(1, (top - bottom) - half * 2)
    frac = math.max(0, math.min(1, frac))
    local v = math.floor(lo + (hi - lo) * frac + 0.5)
    if v ~= self.kinaLast then
      self.kinaLast = v
      self.kinaQuiet = true; self:SetValue(v); self.kinaQuiet = false
      onScroll(v)
    end
  end
  sb:SetScript("OnMouseDown", function(self, btn)
    if btn and btn ~= "LeftButton" then return end
    self.kinaDrag = true; self.kinaLast = nil; glow:SetAlpha(1)
    follow(self)
    self:SetScript("OnUpdate", follow)
  end)
  sb:SetScript("OnMouseUp", function(self)
    self.kinaDrag = false; self:SetScript("OnUpdate", nil)
    glow:SetAlpha(self:IsMouseOver() and 0.9 or 0.35)
  end)
  sb:SetScript("OnHide", function(self) self.kinaDrag = false; self:SetScript("OnUpdate", nil) end)
  sb:SetScript("OnValueChanged", function(self, v)
    if self.kinaQuiet then return end
    onScroll(math.floor((v or 0) + 0.5))
  end)
  -- set range and position without calling back
  function sb:KinaSet(maxV, v)
    if self.kinaDrag then -- (mid-drag: only the range may change)
      if self.kinaMax ~= math.max(0, maxV) then self.kinaMax = math.max(0, maxV); self.kinaQuiet = true; self:SetMinMaxValues(0, self.kinaMax); self.kinaQuiet = false end
      return
    end
    self.kinaMax = math.max(0, maxV)
    self.kinaQuiet = true
    self:SetMinMaxValues(0, math.max(0, maxV))
    self:SetValue(math.max(0, math.min(maxV, v)))
    self.kinaQuiet = false
    if maxV > 0 then self:Show() else self:Hide() end
  end
  return sb
end

-- 1.1.1: strip a Blizzard window template down to nothing: every texture it made and
-- every child frame except the close button (called before Kina adds its own parts)
function S.StripTemplate(f)
  if not S.On() then return end
  for _, r in ipairs({ f:GetRegions() }) do
    if r.GetObjectType and r:GetObjectType() == "Texture" then r:Hide() end
  end
  for _, ch in ipairs({ f:GetChildren() }) do
    if ch ~= f.CloseButton then ch:Hide() end
  end
  if f.TitleText then f.TitleText:Hide() end
end
