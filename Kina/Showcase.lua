-- Kina








local _, C = ...
local SC = {}
C.Showcase = SC

local WHITE = "Interface\\Buttons\\WHITE8X8"
local DISC = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SPARK = "Interface\\Cooldown\\star4"

local function tex(parent, layer, sub, file)
  local t = parent:CreateTexture(nil, layer, nil, sub or 0)
  t:SetTexture(file or WHITE)
  return t
end
local function grad(t, r1, g1, b1, r2, g2, b2)

  if t.SetGradient and CreateColor then
    pcall(t.SetGradient, t, "VERTICAL", CreateColor(r2, g2, b2, 1), CreateColor(r1, g1, b1, 1))
  elseif t.SetGradientAlpha then
    pcall(t.SetGradientAlpha, t, "VERTICAL", r2, g2, b2, 1, r1, g1, b1, 1)
  else t:SetVertexColor(r1, g1, b1) end
end



SC.BANNER = {
  { 0.30, 0.24, 0.18, trim = false }, { 0.18, 0.34, 0.16, trim = false },
  { 0.16, 0.26, 0.48, trim = true },  { 0.46, 0.08, 0.08, trim = true },
  { 0.34, 0.12, 0.46, trim = true },  { 0.10, 0.18, 0.52, trim = true, crest = true },
  { 0.12, 0.10, 0.08, trim = true, crest = true }, { 0.40, 0.10, 0.52, trim = true, crest = true, glow = true },
}
function SC.Banner(card, tier, label)
  local b = card.kinaBanner
  if not b then
    b = CreateFrame("Frame", nil, card); b:SetFrameLevel(math.max(0, card:GetFrameLevel()))
    b:SetPoint("TOPLEFT", 14, -10); b:SetPoint("BOTTOMRIGHT", -14, 40)
    b.rod = tex(b, "BORDER", 2); b.rod:SetPoint("TOPLEFT", -6, 0); b.rod:SetPoint("TOPRIGHT", 6, 0); b.rod:SetHeight(8)
    grad(b.rod, 0.55, 0.38, 0.12, 0.98, 0.80, 0.38)
    b.knobL = tex(b, "BORDER", 3, DISC); b.knobL:SetSize(16, 16); b.knobL:SetPoint("CENTER", b.rod, "LEFT", 0, 0); b.knobL:SetVertexColor(0.95, 0.75, 0.3)
    b.knobR = tex(b, "BORDER", 3, DISC); b.knobR:SetSize(16, 16); b.knobR:SetPoint("CENTER", b.rod, "RIGHT", 0, 0); b.knobR:SetVertexColor(0.95, 0.75, 0.3)
    b.shadow = tex(b, "BACKGROUND", 0); b.shadow:SetPoint("TOPLEFT", 16, -10); b.shadow:SetPoint("BOTTOMRIGHT", -8, 26); b.shadow:SetColorTexture(0, 0, 0, 0.45)
    b.cloth = tex(b, "BACKGROUND", 1); b.cloth:SetPoint("TOPLEFT", 10, -6); b.cloth:SetPoint("BOTTOMRIGHT", -10, 34)
    b.tail = tex(b, "BACKGROUND", 1); b.tail:SetPoint("CENTER", b.cloth, "BOTTOM", 0, 0)
    b.fold1 = tex(b, "BACKGROUND", 2); b.fold1:SetPoint("TOP", b.cloth, "TOP", -40, 0); b.fold1:SetPoint("BOTTOM", b.cloth, "BOTTOM", -40, 0); b.fold1:SetWidth(18)
    b.fold2 = tex(b, "BACKGROUND", 2); b.fold2:SetPoint("TOP", b.cloth, "TOP", 40, 0); b.fold2:SetPoint("BOTTOM", b.cloth, "BOTTOM", 40, 0); b.fold2:SetWidth(18)
    b.trimL = tex(b, "BORDER", 1); b.trimL:SetPoint("TOPLEFT", b.cloth, "TOPLEFT", 4, 0); b.trimL:SetPoint("BOTTOMLEFT", b.cloth, "BOTTOMLEFT", 4, 0); b.trimL:SetWidth(3)
    b.trimR = tex(b, "BORDER", 1); b.trimR:SetPoint("TOPRIGHT", b.cloth, "TOPRIGHT", -4, 0); b.trimR:SetPoint("BOTTOMRIGHT", b.cloth, "BOTTOMRIGHT", -4, 0); b.trimR:SetWidth(3)
    b.head = tex(b, "BORDER", 0); b.head:SetPoint("TOPLEFT", b.cloth, "TOPLEFT"); b.head:SetPoint("TOPRIGHT", b.cloth, "TOPRIGHT"); b.head:SetHeight(26)
    b.text = C.Text(b, "OVERLAY", "GameFontNormal"); b.text:SetPoint("CENTER", b.head, "CENTER", 0, -1)
    if C.Cos and C.Cos.Font then C.Cos.Font(b.text, 12, "OUTLINE") end
    b.crest = tex(b, "BORDER", 4, SPARK); b.crest:SetSize(34, 34); b.crest:SetPoint("CENTER", b.cloth, "BOTTOM", 0, 6); b.crest:SetBlendMode("ADD")
    b.glow = tex(b, "BACKGROUND", 0, DISC); b.glow:SetPoint("TOPLEFT", -30, 20); b.glow:SetPoint("BOTTOMRIGHT", 30, -10); b.glow:SetBlendMode("ADD")
    card.kinaBanner = b
  end
  if not tier or tier < 1 then b:Hide(); return b end
  local t = SC.BANNER[math.min(tier, #SC.BANNER)]
  local w = (b:GetWidth() or 280) - 20
  b.tail:SetSize(w / 1.414, w / 1.414); if b.tail.SetRotation then b.tail:SetRotation(math.pi / 4) end


  local lift = 34 + w / 2
  b.cloth:SetPoint("BOTTOMRIGHT", -10, lift)
  b.shadow:SetPoint("BOTTOMRIGHT", -8, lift - 8)
  grad(b.cloth, t[1] * 1.15, t[2] * 1.15, t[3] * 1.15, t[1] * 0.55, t[2] * 0.55, t[3] * 0.55)
  b.tail:SetVertexColor(t[1] * 0.55, t[2] * 0.55, t[3] * 0.55)
  b.fold1:SetColorTexture(0, 0, 0, 0.18); b.fold2:SetColorTexture(1, 1, 1, 0.05)
  b.head:SetColorTexture(t[1] * 0.6, t[2] * 0.6, t[3] * 0.6, 0.95)
  local trim = t.trim and { 0.95, 0.76, 0.32, 0.9 } or { 0.45, 0.36, 0.24, 0.6 }
  b.trimL:SetColorTexture(unpack(trim)); b.trimR:SetColorTexture(unpack(trim))
  b.text:SetText(label or "")
  if t.crest then b.crest:Show(); b.crest:SetVertexColor(1, 0.82, 0.35, 0.9) else b.crest:Hide() end
  if t.glow then b.glow:Show(); b.glow:SetVertexColor(0.8, 0.45, 1, 0.18) else b.glow:Hide() end
  b:Show()
  return b
end





SC.HOARD = {
  { 222, 52, 256, 64 }, { 264, 64, 512, 64 }, { 296, 75, 512, 128 }, { 344, 94, 512, 128 }, { 380, 111, 512, 128 },
  { 418, 127, 512, 128 }, { 448, 145, 512, 256 }, { 488, 161, 512, 256 }, { 512, 180, 512, 256 }, { 512, 201, 512, 256 },
}
function SC.Hoard(card, level)
  local h = card.kinaHoard
  if not level or level < 1 then if h then h:Hide() end; return h end
  if not h then

    h = CreateFrame("Frame", nil, card); h:SetFrameLevel(math.max(0, card:GetFrameLevel()))
    h:SetPoint("BOTTOM", card, "BOTTOM", 0, 3)
    h.glow = tex(h, "BORDER", 6, "Interface\\AddOns\\Kina\\Media\\Cos\\fx_round"); h.glow:SetBlendMode("ADD")
    h.glow:SetTexCoord(0, 1, 0, 0.5); h.glow:SetPoint("BOTTOM")
    h.pile = tex(h, "ARTWORK", 0); h.pile:SetAllPoints()
    h.sparks = {}
    for i = 1, 6 do local s = tex(h, "ARTWORK", 2, SPARK); s:SetBlendMode("ADD"); s:SetSize(13, 13); s:SetVertexColor(1, 0.95, 0.75); s.phase = i * 1.9; h.sparks[i] = s end
    C.GuardScript(h, "OnUpdate", "Showcase:hoard", function(self, el)
      self.t = (self.t or 0) + (el or 0)
      for _, s in ipairs(self.sparks) do if s:IsShown() then s:SetAlpha(math.max(0, math.sin(self.t * 1.3 + s.phase)) ^ 6 * 0.9) end end
    end)
    card.kinaHoard = h
  end
  level = math.min(math.floor(level), #SC.HOARD)
  local d = SC.HOARD[level]
  local cw, ch = card:GetWidth() or 340, card:GetHeight() or 500

  local k = math.min((cw - 6) / 512, ch / 751)
  local w, t = d[1] * k, d[2] * k
  h:SetSize(w, t)
  if h.level ~= level then
    h.pile:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\hoard_" .. level)
    h.pile:SetTexCoord(0, d[1] / d[3], 0, d[2] / d[4])
    h.level = level
  end
  h.glow:SetSize(math.min(cw - 6, w * 1.15), t * 1.35); h.glow:SetVertexColor(1, 0.62, 0.2, 0.12 + 0.03 * level)
  for i, s in ipairs(h.sparks) do
    s:SetShown(i <= 1 + level / 2)
    local u = ((i * 0.618) % 1) * 1.5 - 0.75
    s:ClearAllPoints(); s:SetPoint("CENTER", h, "BOTTOM", u * w / 2, t * (1 - u * u) * (0.45 + 0.07 * i))
  end
  h:Show()
  return h
end



SC.PLATE = { name = { 0.16, 0.11, 0.05, 0.98, 0.78, 0.32 }, title = { 0.06, 0.12, 0.05, 0.43, 0.9, 0.47 },
  badge = { 0.05, 0.09, 0.16, 0.47, 0.75, 1 } }




SC.RIM = { name = { 0.95, 0.74, 0.40, 0.36, 0.20, 0.07 }, title = { 0.95, 0.74, 0.40, 0.36, 0.20, 0.07 },
  badge = { 0.92, 0.95, 0.99, 0.30, 0.34, 0.42 } }
function SC.Plate(parent, style, w, h)
  w, h = w or 220, h or 28
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(w, h)
  local c = SC.PLATE[style] or SC.PLATE.name
  local m = SC.RIM[style] or SC.RIM.name
  local tip = h * 0.72

  p.shadow = tex(p, "BACKGROUND", 0); p.shadow:SetPoint("TOPLEFT", 3, -4); p.shadow:SetPoint("BOTTOMRIGHT", 3, -4)
  p.shadow:SetColorTexture(0, 0, 0, 0.55)

  p.rim = tex(p, "BORDER", 0); p.rim:SetAllPoints(); grad(p.rim, m[1], m[2], m[3], m[4], m[5], m[6])
  p.ends = {}
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local sh = tex(p, "BACKGROUND", 1); sh:SetSize(tip, tip); sh:SetPoint("CENTER", p, side, 3, -4)
    if sh.SetRotation then sh:SetRotation(math.pi / 4) end
    sh:SetColorTexture(0, 0, 0, 0.5)
    local d = tex(p, "BORDER", 1); d:SetSize(tip, tip); d:SetPoint("CENTER", p, side, 0, 0)
    if d.SetRotation then d:SetRotation(math.pi / 4) end
    grad(d, m[1] * 0.9, m[2] * 0.9, m[3] * 0.9, m[4], m[5], m[6])

    local rv = tex(p, "OVERLAY", 3, DISC); rv:SetSize(math.max(6, h * 0.26), math.max(6, h * 0.26))
    rv:SetPoint("CENTER", p, side, side == "LEFT" and -tip * 0.18 or tip * 0.18, 0)
    rv:SetVertexColor(m[4] * 1.3, m[5] * 1.3, m[6] * 1.3)
    local hl = tex(p, "OVERLAY", 4, DISC); hl:SetSize(math.max(3, h * 0.11), math.max(3, h * 0.11))
    hl:SetPoint("CENTER", rv, "CENTER", -1, 1); hl:SetVertexColor(1, 0.97, 0.85, 0.9)
    p.ends[i] = d
  end

  p.bevelT = tex(p, "BORDER", 2); p.bevelT:SetPoint("TOPLEFT", 0, 0); p.bevelT:SetPoint("TOPRIGHT", 0, 0); p.bevelT:SetHeight(1)
  p.bevelT:SetColorTexture(1, 0.95, 0.8, 0.7)
  p.bevelB = tex(p, "BORDER", 2); p.bevelB:SetPoint("BOTTOMLEFT", 0, 0); p.bevelB:SetPoint("BOTTOMRIGHT", 0, 0); p.bevelB:SetHeight(1)
  p.bevelB:SetColorTexture(0, 0, 0, 0.7)

  local inset = math.max(3, math.floor(h * 0.13))
  p.edge = tex(p, "ARTWORK", 0); p.edge:SetPoint("TOPLEFT", inset - 1, -(inset - 1)); p.edge:SetPoint("BOTTOMRIGHT", -(inset - 1), inset - 1)
  p.edge:SetColorTexture(c[4] * 0.55, c[5] * 0.55, c[6] * 0.55, 1)
  p.face = tex(p, "ARTWORK", 1); p.face:SetPoint("TOPLEFT", inset, -inset); p.face:SetPoint("BOTTOMRIGHT", -inset, inset)
  grad(p.face, math.min(1, c[1] * 1.8 + 0.03), math.min(1, c[2] * 1.8 + 0.03), math.min(1, c[3] * 1.8 + 0.03), c[1] * 0.55, c[2] * 0.55, c[3] * 0.55)
  p.inner = tex(p, "ARTWORK", 2); p.inner:SetPoint("TOPLEFT", p.face, "TOPLEFT"); p.inner:SetPoint("TOPRIGHT", p.face, "TOPRIGHT"); p.inner:SetHeight(2)
  p.inner:SetColorTexture(0, 0, 0, 0.55)
  p.sheen = tex(p, "ARTWORK", 3); p.sheen:SetPoint("TOPLEFT", p.face, "TOPLEFT", 0, -2); p.sheen:SetPoint("TOPRIGHT", p.face, "TOPRIGHT", 0, -2)
  p.sheen:SetHeight(math.max(2, (h - 2 * inset) * 0.35)); p.sheen:SetColorTexture(1, 1, 1, 0.05)
  p.lip = tex(p, "ARTWORK", 3); p.lip:SetPoint("BOTTOMLEFT", p.face, "BOTTOMLEFT"); p.lip:SetPoint("BOTTOMRIGHT", p.face, "BOTTOMRIGHT"); p.lip:SetHeight(1)
  p.lip:SetColorTexture(1, 1, 1, 0.1)
  p.text = C.Text(p, "OVERLAY", "GameFontNormal"); p.text:SetPoint("LEFT", 10, 0); p.text:SetPoint("RIGHT", -10, 0)
  if p.text.SetWordWrap then p.text:SetWordWrap(false) end
  if p.text.SetShadowOffset then p.text:SetShadowOffset(1, -1); p.text:SetShadowColor(0, 0, 0, 0.9) end
  function p:SetLabel(t2) self.text:SetText(t2 or ""); if t2 and t2 ~= "" then self:Show() else self:Hide() end end
  return p
end
