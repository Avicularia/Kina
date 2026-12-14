local ADDON, C = ...
-- 1.4.0: Kina's cosmetics (Taylor's Scenario art, Nov 6): standing rings around the
-- portrait, the level plate, Mentor Star / starter leaf, profession emblems, forged XP and
-- standing bar frames, and the KINA title in the Cinzel font.
local K = {}
C.Cos = K
local P = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
K.FONT = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Fonts\\Cinzel-Bold.ttf"
local RING = { Unproven = "ring_base", Vouched = "ring_vouched", Reliable = "ring_reliable", Trusted = "ring_trusted",
  Honored = "ring_honored", Revered = "ring_revered", Exalted = "ring_exalted", -- 2.0: no broken rings
  ScarletRose = "ring_scarlet_rose", ScarletObsession = "ring_scarlet_obsession" } -- 2.5.44: the Pets track's rings
local PROF = { Mining = "prof_mining", Herbalism = "prof_herbalism", Skinning = "prof_skinning", Enchanting = "prof_enchanting" }
function K.Tex(name) return P .. name end
function K.RingFor(standing) return P .. (RING[standing or "Unproven"] or "ring_base") end
-- 2.5.52: the ring another player chose (from their Kina), else what their standing gives
function K.TheirRing(pr, fallback)
  local r = pr and pr.ring
  if r == "rose" then return "ScarletRose" elseif r == "obsession" then return "ScarletObsession" end
  return fallback
end
function K.ProfIcon(prof) return P .. (PROF[prof] or "prof_generic") end
function K.StarFor(recruits)
  recruits = tonumber(recruits) or 0
  if recruits >= 50 then return P .. "star_50" end -- 0.9.9: square, gem-set like the rings
  if recruits >= 20 then return P .. "star_20" end
  if recruits >= 10 then return P .. "star_10" end
  if recruits >= 5 then return P .. "star_5" end
  if recruits >= 1 then return P .. "star_1" end
end
function K.Font(fs, size, flags)
  if fs and fs.SetFont then
    local ok = pcall(fs.SetFont, fs, K.FONT, size, flags or "OUTLINE")
    if not ok then fs:SetFont(STANDARD_TEXT_FONT, size, flags or "OUTLINE") end
  end
end

-- the portrait: a round portrait inside the standing ring (with a glow from Honored
-- up, a slow pulse at Exalted), the badge crowning the ring, the level plate at its foot
local COLOR = { Unproven = "|cffbfbfbf", Vouched = "|cffd8d8d8", Reliable = "|cffd9a35a", Trusted = "|cffe0b060",
  Honored = "|cffe8d8a0", Revered = "|cfff2e6b8", Exalted = "|cffffd34d", Delinquent = "|cffff6040", Disgraced = "|cffff4030", Oathbreaker = "|cffd02020", Blacklisted = "|cff8a1010" }
function K.StandingColor(st) return COLOR[st or "Unproven"] or "|cffbfbfbf" end
-- 0.9.7 (Taylor, mocks approved): every tier's look, in one family. Round soft halos
-- (no more blurry copies of the ring), getting bigger and warmer as you climb; Trusted
-- adds a glint that runs round the rim; Honored adds two circling sparks and rising
-- embers; Revered a violet-and-gold double halo, turning rays and more embers; Exalted
-- all of it, brightest. Dishonour is deliberately NOT pretty: no glow, a grey portrait,
-- dimmed or broken rings, and at Oathbreaker and Blacklisted a dark red shadow that
-- throbs in from the edge.
--  halo  = { r, g, b, size (x portrait), alpha, breathe depth, breathe speed }
--  halo2 = an inner second halo (same fields); rays = { alpha, r, g, b }
--  sparks / sparkTint, embers (at full size) / emberTints, glint = true
local FX = {
  -- 2.5.48 (Taylor: "I like the spikes and glow effects on the thorns one"): Scarlet Obsession beats.
  -- 2.5.49: its band is a red koru (kowhaiwhai) pattern engraved in black stone: the light runs
  -- around it one section at a time, and on each heartbeat the whole pattern flares; Scarlet's
  -- necklace and the roses stay on top
  -- 2.5.53 (Taylor: "too fast, halve it. And after the last flash ... make the green emeralds
  -- glint"): half the speed, and the necklace's emeralds glint in three steps down the necklace
  ScarletObsession = { beat = 0.25, heart = true, segs = 10, tex = "ring_scarlet_obsession", mode = "beat", gems = 3 },
  -- 2.5.50 (Taylor: "start at the rose and swirl down through the swirls and finish with a nice big
  -- flash"): Scarlet Rose's long wind swirls light neon blue from the rose down both sides; where
  -- they meet at the bottom, the tridents and feather strokes flash, then it all fades to gold
  ScarletRose = { heart = true, segs = 12, tex = "ring_scarlet_rose", mode = "pour", period = 3.6 },
  Vouched  = { halo = { 0.95, 0.70, 0.45, 1.55, 0.20, 0, 0 } },
  Reliable = { halo = { 0.55, 0.95, 0.60, 1.60, 0.26, 0.15, 0.9 } },
  Trusted  = { halo = { 0.59, 0.75, 1.00, 1.75, 0.34, 0.05, 0.8 }, glint = true },
  Honored  = { halo = { 1.00, 0.77, 0.35, 2.15, 0.62, 0.18, 1.6 }, sparks = 2, sparkTint = { 1, 0.80, 0.42 },
               embers = 16, emberTints = { { 1, 0.80, 0.42 } } },
  Revered  = { halo = { 0.67, 0.43, 1.00, 2.40, 0.55, 0.15, 1.8 }, halo2 = { 1.00, 0.80, 0.43, 1.55, 0.45, 0.15, 1.8 },
               rays = { 0.42, 0.95, 0.75, 1.00 }, sparks = 2, sparkTint = { 0.85, 0.60, 1.00 },
               embers = 20, emberTints = { { 0.85, 0.60, 1.00 }, { 1, 0.80, 0.42 } } },
  Exalted  = { halo = { 1.00, 0.76, 0.30, 2.60, 0.75, 0.20, 2.4 }, halo2 = { 1.00, 0.95, 0.78, 1.60, 0.50, 0.20, 2.4 },
               rays = { 0.55, 1.00, 0.82, 0.40 }, sparks = 2, sparkTint = { 1, 0.95, 0.80 }, glint = true,
               embers = 26, emberTints = { { 1, 0.80, 0.42 }, { 1, 0.95, 0.80 } } },
  -- 0.9.13 (Taylor, redesign approved: "I like the design of oathbreaker"): dishonour
  -- BREAKS you, a step at a time. Delinquent: one crack through ring and portrait, a
  -- chip off the level plate. Disgraced: the portrait shattered, a chunk broken out of
  -- the ring, the plate cracked. Oathbreaker: ring and portrait snapped in two, the
  -- plate split. Nothing glows. damage = overlay on the portrait, ring/plate = the
  -- broken versions, ash = grit falling from grit = { x, y, spread } (portrait widths)
}
local function heartbeat(t, rate)
  local p = (t * rate) % 1
  local function g(d) return math.exp(-(d / 0.07) * (d / 0.07)) end
  return g(p) + g(p - 1) + 0.6 * g(p - 0.2)
end
-- the Kina level numeral, in each ring's colour
local NUMCOL = { Unproven = { 0.71, 0.71, 0.71 }, Vouched = { 0.91, 0.57, 0.35 }, Reliable = { 0.86, 0.69, 0.34 },
  Trusted = { 0.75, 0.83, 0.95 }, Honored = { 1.00, 0.79, 0.24 }, Revered = { 0.79, 0.64, 1.00 }, Exalted = { 1.00, 0.88, 0.40 },
  Delinquent = { 0.85, 0.39, 0.23 }, Disgraced = { 0.76, 0.23, 0.16 }, Oathbreaker = { 0.69, 0.08, 0.11 }, Blacklisted = { 0.54, 0.06, 0.06 } }
-- grey portrait (Delinquent half grey), how dark the portrait gets, the ring's dimming,
-- and the creeping red shadow (alpha) for the worst
local SHAME = { Delinquent = 1, Disgraced = 1, Oathbreaker = 1, Blacklisted = 1 } -- 0.9.13: all fully grey
local DARK = { Delinquent = 0.9, Disgraced = 0.85, Oathbreaker = 0.62, Blacklisted = 0.5 }
local RINGDIM = { Delinquent = 0.85, Disgraced = 0.78, Oathbreaker = 0.72, Blacklisted = 0.6 }
local VIGNETTE = { Delinquent = 0.6, Disgraced = 0.75, Oathbreaker = 0.9, Blacklisted = 1 }
local VIGCOL = { Delinquent = { 0.10, 0.05, 0.03 }, Disgraced = { 0.10, 0.04, 0.03 }, Oathbreaker = { 0.08, 0.03, 0.02 }, Blacklisted = { 0.16, 0, 0 } }
-- 0.9.12 (Taylor: the portrait "looks like a nintendo 64 cd art cover"): the big
-- portraits show the character's live 3D model when the game has it (you, and anyone
-- in sight). The game's 2D portrait is a small, blurry picture; the model is drawn at
-- full size. The model sits between the portrait and the ring: a dark inner rim hides
-- its square edges, the ring and its effects draw on top.
local models = setmetatable({}, { __mode = "k" }) -- [portrait texture] = cosmetics object
local modelUnit = setmetatable({}, { __mode = "k" })
function K.Portrait(box, portrait, opts)
  local o = {}
  if portrait.SetMask then pcall(portrait.SetMask, portrait, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  portrait:ClearAllPoints(); portrait:SetPoint("TOPLEFT", 4, -4); portrait:SetPoint("BOTTOMRIGHT", -4, 4)
  o.portrait = portrait
  local W = box:GetWidth() or 80
  o.W = W
  -- everything over the portrait lives on a frame above it (so it also draws over the model)
  local top = CreateFrame("Frame", nil, box); top:SetAllPoints(box)
  if top.SetFrameLevel and box.GetFrameLevel then top:SetFrameLevel((box:GetFrameLevel() or 1) + 3) end
  o.top = top
  if opts and opts.model then
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, box)
    if ok and m and m.SetUnit then
      if m.SetFrameLevel and box.GetFrameLevel then m:SetFrameLevel((box:GetFrameLevel() or 1) + 1) end
      m:SetPoint("CENTER", portrait, "CENTER", 0, 0); m:SetSize(W * 0.84, W * 0.84); m:Hide()
      m:SetScript("OnShow", function(self) local u = modelUnit[self]; if u then K.ModelUnit(self, u) end end)
      o.model = m
      o.bezel = top:CreateTexture(nil, "OVERLAY", nil, 0)
      o.bezel:SetPoint("CENTER", portrait, "CENTER"); o.bezel:SetSize(W * 1.30, W * 1.30)
      o.bezel:SetTexture(P .. "portrait_bezel"); o.bezel:Hide()
    end
  end
  models[portrait] = o
  local function addTex(layer, sub, file, size)
    local t = (layer == "OVERLAY" and top or box):CreateTexture(nil, layer, nil, sub); t:SetPoint("CENTER", portrait, "CENTER"); t:SetSize(size, size)
    t:SetTexture(P .. file); t:SetBlendMode("ADD"); t:Hide(); return t
  end
  o.halo = addTex("BACKGROUND", -5, "fx_round", W * 2)
  o.halo2 = addTex("BACKGROUND", -4, "fx_round", W * 1.5)
  o.rays = addTex("BACKGROUND", -3, "fx_rays", W * 1.95)
  o.glow = addTex("BACKGROUND", -2, "fx_round", W) -- (kept for older callers; unused)
  o.ring = top:CreateTexture(nil, "OVERLAY", nil, 2)
  o.ring:SetPoint("CENTER", portrait, "CENTER", 0, 0); o.ring:SetSize(W * 1.30, W * 1.30)
  -- 2.0.20 (Taylor: the ring looked flat next to the game's own art): a shadow of the ring's
  -- own shape under it, and a faint light along its top-left edge (the ring's texture twice)
  o.ringShadow = top:CreateTexture(nil, "OVERLAY", nil, 1)
  o.ringShadow:SetPoint("CENTER", portrait, "CENTER", W * 0.03, -W * 0.05); o.ringShadow:SetSize(W * 1.32, W * 1.32)
  o.ringShadow:SetVertexColor(0, 0, 0, 0.6)
  o.ringLight = top:CreateTexture(nil, "OVERLAY", nil, 3)
  o.ringLight:SetPoint("CENTER", portrait, "CENTER", -W * 0.008, W * 0.012); o.ringLight:SetSize(W * 1.30, W * 1.30)
  o.ringLight:SetBlendMode("ADD"); o.ringLight:SetVertexColor(1, 0.92, 0.75, 0.22)
  o.segs = {}
  for i = 1, 12 do
    local sg = top:CreateTexture(nil, "OVERLAY", nil, 3)
    sg:SetPoint("CENTER", portrait, "CENTER", 0, 0); sg:SetSize(W * 1.30, W * 1.30); sg:Hide()
    o.segs[i] = sg
  end
  o.heart = top:CreateTexture(nil, "OVERLAY", nil, 3)
  o.heart:SetPoint("CENTER", portrait, "CENTER", 0, 0); o.heart:SetSize(W * 1.30, W * 1.30); o.heart:Hide()
  -- (2.5.49, Taylor: "the maori symbols are animating on top of the roses"): the roses and
  -- necklace sit a layer above the glow, and the level plate above them
  o.heartTop = top:CreateTexture(nil, "OVERLAY", nil, 4)
  o.heartTop:SetPoint("CENTER", portrait, "CENTER", 0, 0); o.heartTop:SetSize(W * 1.30, W * 1.30); o.heartTop:Hide()
  o.gems = {}
  for i = 1, 3 do
    local g = top:CreateTexture(nil, "OVERLAY", nil, 5)
    g:SetPoint("CENTER", portrait, "CENTER", 0, 0); g:SetSize(W * 1.30, W * 1.30); g:SetBlendMode("ADD"); g:Hide()
    o.gems[i] = g
  end
  o.vig = top:CreateTexture(nil, "OVERLAY", nil, 1); o.vig:SetAllPoints(portrait); o.vig:SetTexture(P .. "fx_vig2"); o.vig:Hide()
  o.glint = addTex("OVERLAY", 3, "fx_glint", W * 1.30)
  o.cracks = top:CreateTexture(nil, "OVERLAY", nil, 1); o.cracks:SetAllPoints(portrait); o.cracks:SetTexture(P .. "fx_cracks")
  o.cracks:SetBlendMode("BLEND"); o.cracks:Hide()
  o.falls, o.smoke = {}, {}
  o.sparks = {}
  for i = 1, 2 do o.sparks[i] = addTex("OVERLAY", 6, "fx_spark", W * 0.32) end
  o.embers = {}
  o.plate = top:CreateTexture(nil, "OVERLAY", nil, 5)
  -- 0.9.13 (Taylor): the level sits on a small copy of the Kina nameplate
  -- (curved to follow the bottom of the ring; the plate's body sits 27/256 below the texture's centre)
  o.plate:SetSize(math.max(40, W * 0.66), math.max(20, W * 0.33)); o.plate:SetPoint("CENTER", o.ring, "BOTTOM", 0, W * 0.105)
  o.plate:SetTexture(P .. "kina_plaque_arc")
  o.num = top:CreateFontString(nil, "OVERLAY")
  K.Font(o.num, 12, "OUTLINE"); o.num:SetPoint("CENTER", o.plate, "CENTER", 0, -W * 0.035); o.num:SetTextColor(1, 0.86, 0.45)
  if o.num.SetShadowOffset then o.num:SetShadowOffset(1, -1); o.num:SetShadowColor(0, 0, 0, 0.9) end
  o.badge = top:CreateTexture(nil, "OVERLAY", nil, 5)
  o.badge:SetPoint("CENTER", o.ring, "TOP", 0, 2)
  o.badgeGlow = top:CreateTexture(nil, "OVERLAY", nil, 4); o.badgeGlow:SetPoint("CENTER", o.badge, "CENTER")
  o.badgeGlow:SetTexture(P .. "fx_spark"); o.badgeGlow:SetBlendMode("ADD"); o.badgeGlow:SetVertexColor(0.35, 1, 0.35); o.badgeGlow:Hide()
  local t = 0
  local pulser = CreateFrame("Frame", nil, box)
  C.GuardScript(pulser, "OnUpdate", "Cosmetics:146", function(_, el)
    if not box:IsVisible() then return end
    if el > 0.2 then el = 0.2 end
    t = t + el
    local fx = o.fx
    if fx then
      local function breathe(h, tex) if h then tex:SetAlpha(math.max(0, math.min(1, h[5] * (1 + h[6] * math.sin(t * (h[7] > 0 and h[7] or 1)))))) end end
      breathe(fx.halo, o.halo); breathe(fx.halo2, o.halo2)
      local beat = fx.beat and heartbeat(t, fx.beat) or 0
      if fx.heart and o.heart and fx.mode == "beat" then
        o.heart:SetAlpha(math.min(1, 0.95 * beat))
        local ph = (t * fx.beat) % 1
        for i = 1, fx.segs do
          local d = math.abs(((ph - (i - 0.5) / fx.segs + 0.5) % 1) - 0.5)
          o.segs[i]:SetAlpha(0.92 * math.exp(-(d / 0.07) * (d / 0.07)))
        end
        -- the glints: after the second (last) flash of each beat, one step after another
        for i = 1, (fx.gems or 0) do
          local c = 0.30 + (i - 1) * 0.06
          local d = (ph - c) / 0.025
          o.gems[i]:SetAlpha(math.min(1, math.exp(-d * d)))
        end
      elseif fx.heart and o.heart and fx.mode == "pour" then
        local T = 0.55
        local p = (t / fx.period) % 1
        local flash = 0
        if p >= T then
          local q = (p - T) / 0.06
          flash = q < 1 and q or math.exp(-(p - T - 0.06) / 0.12)
        end
        o.heart:SetAlpha(math.min(1, flash))
        local front = p / T * 180
        for i = 1, fx.segs do
          local c = (i - 0.5) / fx.segs * 360
          local dtop = math.min(c, 360 - c)
          local a
          if p < T then
            a = math.exp(-((dtop - front) / 28) ^ 2) + ((dtop < front) and 0.25 * math.exp(-(front - dtop) / 90) or 0)
          else a = flash end
          o.segs[i]:SetAlpha(math.min(1, a))
        end
      end
      if fx.beat and fx.halo then o.halo:SetAlpha(math.min(1, fx.halo[5] * (0.55 + 0.6 * beat))) end
      if fx.darkRays and o.rays.SetRotation then pcall(o.rays.SetRotation, o.rays, -t * 0.1); o.rays:SetAlpha(fx.darkRays) end
      if fx.beat and o.vigOn then o.vig:SetAlpha(math.min(1, o.vigOn * (0.6 + 0.4 * beat))) end
      for _, p in ipairs(o.falls) do
        if p.on then
          p.life = p.life + el * p.speed
          if p.life >= 1 then p.life = 0; p.x = math.random() * 1.4 - 0.7 end
          local s = W * p.size
          p.tex:SetSize(s, s); p.tex:ClearAllPoints()
          local g = fx.grit
          if g then p.tex:SetPoint("CENTER", portrait, "CENTER", (g[1] + (p.x / 1.4) * g[3]) * W, (g[2] - p.life * 0.9) * W)
          else p.tex:SetPoint("CENTER", portrait, "CENTER", p.x * W + math.sin(p.life * 5 + p.wob) * W * 0.04, W * 0.55 - p.life * W * 1.25) end
          p.tex:SetAlpha(math.sin(p.life * math.pi) * (p.ash and 0.75 or 0.9))
        end
      end
      for _, p in ipairs(o.smoke) do
        if p.on then
          p.life = p.life + el * p.speed
          if p.life >= 1 then p.life = 0; p.x = math.random() * 1.2 - 0.6 end
          local s = W * p.size * (0.6 + p.life)
          p.tex:SetSize(s, s); p.tex:ClearAllPoints()
          p.tex:SetPoint("CENTER", portrait, "CENTER", p.x * W * 0.6, W * 0.45 + p.life * W * 0.7)
          p.tex:SetAlpha(math.sin(p.life * math.pi) * 0.55)
        end
      end
      if fx.rays and not fx.darkRays and o.rays.SetRotation then pcall(o.rays.SetRotation, o.rays, t * 0.12); o.rays:SetAlpha(fx.rays[1] * (0.8 + 0.2 * math.sin(t * 1.3))) end
      for i = 1, (fx.sparks or 0) do
        local sp = o.sparks[i]
        local a = t * 0.9 + (i - 1) * math.pi
        local rr = W * 0.57
        sp:ClearAllPoints(); sp:SetPoint("CENTER", o.ring, "CENTER", math.cos(a) * rr, math.sin(a) * rr)
        sp:SetAlpha(0.55 + 0.45 * math.sin(t * 3 + i))
      end
      if fx.glint and o.glint.SetRotation then
        -- a glint runs a quarter of the way round the rim every 4.2 s
        local k = (t % 4.2) / 1.0
        if k <= 1 then
          pcall(o.glint.SetRotation, o.glint, math.pi * 0.75 - k * math.pi * 0.5)
          o.glint:SetAlpha(math.sin(k * math.pi)); o.glint:Show()
        else o.glint:Hide() end
      end
      for _, p in ipairs(o.embers) do
        if p.on then
          p.life = p.life + el * p.speed
          if p.life >= 1 then p.life = 0; p.x = math.random() * 1.1 - 0.55; p.size = 0.05 + math.random() * 0.06 end
          local s = W * p.size * (1 - p.life * 0.5)
          p.tex:SetSize(s, s); p.tex:ClearAllPoints()
          p.tex:SetPoint("CENTER", portrait, "CENTER", p.x * W + math.sin(p.life * 6 + p.wob) * W * 0.03, -W * 0.35 + p.life * W * 1.1)
          p.tex:SetAlpha(math.sin(p.life * math.pi) * 0.85)
        end
      end
    end
    if o.vigOn and not (fx and fx.beat) then o.vig:SetAlpha(o.vigOn * (0.8 + 0.2 * math.sin(t * 0.7))) end
    if o.badgeGlow:IsShown() then o.badgeGlow:SetAlpha(0.55 + 0.25 * math.sin(t * 1.5)) end
  end)
  return o
end
-- the framing (0.9.15 rework, Taylor: "each character's height is different"): the
-- game's own portrait camera, exactly as unit-frame 3D portraits use it. Every race and
-- body has its own portrait camera aimed at its face, so nothing here may move the
-- MODEL (0.9.12-0.9.14 moved it up a fixed amount, which suited one dwarf and not the
-- other). It's set again once the model has loaded: other players' models load a moment
-- after SetUnit, and framing an empty model aimed at nothing. A nudge, if ever wanted,
-- moves the picture on screen (the same for everyone): /kina face <pixels>.
local function frame(m)
  if m.SetPosition then pcall(m.SetPosition, m, 0, 0, 0) end
  if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1) end
  if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 1) end
  local y = tonumber(C.settings and C.settings.facePx) or 0
  if m.SetViewTranslation then pcall(m.SetViewTranslation, m, 0, y) end
end
K.FrameModel = frame
function K.ModelUnit(m, unit)
  pcall(m.ClearModel, m)
  local ok = pcall(m.SetUnit, m, unit)
  frame(m)
  -- and again when it has loaded (and a beat later, for clients without that event)
  if m.HasScript and m:HasScript("OnModelLoaded") then m:SetScript("OnModelLoaded", function(self) frame(self) end) end
  if C.After then C.After(0.3, function() frame(m) end); C.After(1.5, function() frame(m) end) end
  return ok
end
-- show the live 3D model for this portrait (true), or false: keep the 2D picture
function K.ShowModel(portrait, unit)
  local o = models[portrait]
  if not (o and o.model and unit) or o.noModel then return false end
  if UnitIsVisible and not UnitIsVisible(unit) then K.HideModel(portrait); return false end
  modelUnit[o.model] = unit
  if not K.ModelUnit(o.model, unit) then K.HideModel(portrait); return false end
  o.model:Show(); o.bezel:Show()
  portrait:SetTexture(P .. "portrait_bg"); portrait:SetAlpha(1)
  return true
end
function K.HideModel(portrait)
  local o = models[portrait]
  if not (o and o.model) then return end
  modelUnit[o.model] = nil
  o.model:Hide(); o.bezel:Hide()
end
local function setHalo(tex, h, W)
  if not h then tex:Hide(); return end
  tex:SetVertexColor(h[1], h[2], h[3]); tex:SetSize(W * h[4], W * h[4]); tex:SetAlpha(h[5]); tex:Show()
end
function K.UpdatePortrait(o, standing, level, recruits, starter)
  if not o then return end
  o.ring:SetTexture(K.RingFor(standing))
  local fx0 = FX[standing or ""]
  if fx0 and fx0.ring then o.ring:SetTexture(P .. fx0.ring) end
  if o.ringShadow then local rt = o.ring:GetTexture(); o.ringShadow:SetTexture(rt); o.ringLight:SetTexture(rt) end
  o.plate:SetTexture(P .. ((fx0 and fx0.plate) or "kina_plaque_arc"))
  local fx = FX[standing or ""]
  o.fx = fx
  if o.heart then
    if fx and fx.heart then
      o.heart:SetTexture(P .. fx.tex .. "_flash"); o.heart:Show()
      o.heartTop:SetTexture(P .. fx.tex .. "_top"); o.heartTop:Show()
      for i, g in ipairs(o.gems or {}) do
        if i <= (fx.gems or 0) then g:SetTexture(P .. fx.tex .. "_gem" .. i); g:SetAlpha(0); g:Show() else g:Hide() end
      end
      for i, sg in ipairs(o.segs) do
        if i <= fx.segs then sg:SetTexture(P .. fx.tex .. "_seg" .. i); sg:Show() else sg:Hide() end
      end
    else
      o.heart:Hide(); o.heartTop:Hide()
      for _, sg in ipairs(o.segs) do sg:Hide() end
      for _, g in ipairs(o.gems or {}) do g:Hide() end
    end
  end
  local W = o.W or 80
  setHalo(o.halo, fx and fx.halo, W); setHalo(o.halo2, fx and fx.halo2, W)
  o.glow:Hide()
  if fx and fx.darkRays then
    o.rays:SetBlendMode("BLEND"); o.rays:SetVertexColor(0.09, 0, 0); o.rays:SetSize(W * 2.0, W * 2.0); o.rays:Show()
  elseif fx and fx.rays then
    o.rays:SetBlendMode("ADD"); o.rays:SetSize(W * 1.95, W * 1.95); o.rays:SetVertexColor(fx.rays[2], fx.rays[3], fx.rays[4]); o.rays:Show()
  else o.rays:Hide() end
  if fx and fx.damage then o.cracks:SetTexture(P .. fx.damage); o.cracks:SetAlpha(1); o.cracks:Show() else o.cracks:Hide() end
  -- falling ash and embers (in front), rising smoke (behind)
  local small = W < 120 and (W / 160) or 1
  local nAsh, nFall = math.floor((fx and fx.ash or 0) * small), math.floor((fx and fx.fall or 0) * small)
  for i = 1, nAsh + nFall do
    local p = o.falls[i]
    if not p then
      local tx = o.top:CreateTexture(nil, "OVERLAY", nil, 7)
      p = { tex = tx, x = math.random() * 1.4 - 0.7, life = math.random(), speed = 0.12 + math.random() * 0.18, size = 0.04 + math.random() * 0.05, wob = math.random() * 6.28 }
      o.falls[i] = p
    end
    p.ash = i <= nAsh
    if fx.grit then p.size = 0.015 + math.random() * 0.02 end
    if p.ash then p.tex:SetTexture(P .. "fx_ash"); p.tex:SetBlendMode("BLEND"); p.tex:SetVertexColor(1, 1, 1)
    else p.tex:SetTexture(P .. "fx_spark"); p.tex:SetBlendMode("ADD"); p.tex:SetVertexColor(1, 0.25, 0.08) end
    p.tex:Show(); p.on = true
  end
  for i = nAsh + nFall + 1, #o.falls do o.falls[i].on = false; o.falls[i].tex:Hide() end
  local nSmoke = math.floor((fx and fx.smoke or 0) * small)
  for i = 1, nSmoke do
    local p = o.smoke[i]
    if not p then
      local tx = o.portrait:GetParent():CreateTexture(nil, "BACKGROUND", nil, -1); tx:SetTexture(P .. "fx_round"); tx:SetBlendMode("BLEND")
      tx:SetVertexColor(0.02, 0.01, 0.01)
      p = { tex = tx, x = math.random() * 1.2 - 0.6, life = math.random(), speed = 0.08 + math.random() * 0.08, size = 0.3 + math.random() * 0.25 }
      o.smoke[i] = p
    end
    p.tex:Show(); p.on = true
  end
  for i = nSmoke + 1, #o.smoke do o.smoke[i].on = false; o.smoke[i].tex:Hide() end
  for i = 1, 2 do
    local on = fx and (fx.sparks or 0) >= i
    if on then local c = fx.sparkTint or { 1, 0.95, 0.8 }; o.sparks[i]:SetVertexColor(c[1], c[2], c[3]); o.sparks[i]:Show() else o.sparks[i]:Hide() end
  end
  if not (fx and fx.glint) then o.glint:Hide() end
  -- embers: fewer on small portraits (the party strip)
  local want = fx and fx.embers or 0
  if W < 120 then want = math.floor(want * W / 160) end
  for i = 1, want do
    local p = o.embers[i]
    if not p then
      local tx = (o.top or o.portrait:GetParent()):CreateTexture(nil, "OVERLAY", nil, 7); tx:SetTexture(P .. "fx_spark"); tx:SetBlendMode("ADD")
      p = { tex = tx, x = math.random() * 1.1 - 0.55, life = math.random(), speed = 0.18 + math.random() * 0.25, size = 0.05 + math.random() * 0.06, wob = math.random() * 6.28 }
      o.embers[i] = p
    end
    local c = fx.emberTints[(i - 1) % #fx.emberTints + 1]
    p.tex:SetVertexColor(c[1], c[2], c[3]); p.tex:Show(); p.on = true
  end
  for i = want + 1, #o.embers do o.embers[i].on = false; o.embers[i].tex:Hide() end
  -- dishonour: grey, darker portrait; dimmed or broken ring; the red shadow
  local sh = SHAME[standing or ""]
  if o.portrait then
    if o.portrait.SetDesaturation then pcall(o.portrait.SetDesaturation, o.portrait, sh or 0)
    elseif o.portrait.SetDesaturated then pcall(o.portrait.SetDesaturated, o.portrait, sh ~= nil) end
    local dk = DARK[standing or ""] or 1
    o.portrait:SetVertexColor(dk, dk * (sh and 0.96 or 1), dk * (sh and 0.92 or 1))
  end
  local rd = RINGDIM[standing or ""] or 1
  o.ring:SetVertexColor(rd, rd * (sh and 0.95 or 1), rd * (sh and 0.9 or 1))
  o.vigOn = VIGNETTE[standing or ""]
  if o.vigOn then local vc = VIGCOL[standing or ""] or { 0.16, 0, 0 }; o.vig:SetVertexColor(vc[1], vc[2], vc[3]); o.vig:Show() else o.vig:Hide() end
  o.num:SetText(C.Rep and C.Rep.Roman and C.Rep.Roman(level or 1) or tostring(level or 1))
  local nc = NUMCOL[standing or "Unproven"] or NUMCOL.Unproven
  o.num:SetTextColor(nc[1], nc[2], nc[3])
  if o.num.SetShadowOffset then o.num:SetShadowOffset(1, -2); o.num:SetShadowColor(0, 0, 0, 1) end
  -- 0.9.17 (Taylor): a dishonoured portrait keeps its moving 3D model, greyed out.
  -- Where the game can't desaturate a model, a grey wash over it drains the colour
  -- (the model still moves underneath). 0.9.13-0.9.16 swapped in the still 2D picture.
  o.noModel = nil
  if o.model then
    local canGrey = type(o.model.SetDesaturation) == "function"
    if canGrey then pcall(o.model.SetDesaturation, o.model, sh and 1 or 0) end
    if not o.wash then
      o.wash = o.top:CreateTexture(nil, "OVERLAY", nil, 0)
      o.wash:SetPoint("CENTER", o.portrait, "CENTER"); o.wash:SetSize(W * 0.86, W * 0.86)
      o.wash:SetTexture(P .. "fx_disc"); o.wash:SetBlendMode("BLEND")
    end
    if sh and not canGrey then
      o.wash:SetVertexColor(0.30, 0.30, 0.31); o.wash:SetAlpha(0.62); o.wash:Show()
    else o.wash:Hide() end
  end
  local star, wide = K.StarFor(recruits)
  -- 1.5.3 (Taylor: the mentor star was tiny): sized from the portrait, and bigger
  -- 0.9.7 (Taylor): the new player leaf is bright green with a soft green glow
  o.badgeGlow:Hide()
  if starter then
    o.badge:SetTexture(P .. "leaf_green"); o.badge:SetSize(W * 0.48, W * 0.48); o.badge:Show()
    o.badgeGlow:SetSize(W * 1.0, W * 1.0); o.badgeGlow:Show()
  elseif star then o.badge:SetTexture(star); if wide then o.badge:SetSize(W * 1.25, W * 0.62) else o.badge:SetSize(W * 0.6, W * 0.6) end; o.badge:Show()
  else o.badge:Hide() end
end
-- 0.9.23 (Taylor, mock approved): someone WITHOUT Kina wears no ring and no level plate,
-- just a plain dimmed rim and the Kina "+" coin (click to share Kina with them)
function K.SetPlain(o, on)
  if not o then return end
  local W = o.W or 80
  if on then
    if not o.rim then
      o.rim = o.top:CreateTexture(nil, "OVERLAY", nil, 2); o.rim:SetPoint("CENTER", o.portrait, "CENTER"); o.rim:SetSize(W * 1.30, W * 1.30)
      o.rim:SetTexture(P .. "rim_plain")
      o.plus = o.top:CreateTexture(nil, "OVERLAY", nil, 5); o.plus:SetSize(W * 0.46, W * 0.46)
      o.plus:SetPoint("CENTER", o.portrait, "CENTER", W * 0.38, -W * 0.36); o.plus:SetTexture(P .. "kina_plus")
    end
    o.ring:Hide(); o.plate:Hide(); o.num:Hide(); o.badge:Hide(); o.badgeGlow:Hide()
    if o.heart then o.heart:Hide(); o.heartTop:Hide(); for _, sg in ipairs(o.segs) do sg:Hide() end; for _, g in ipairs(o.gems or {}) do g:Hide() end end
    if o.ringShadow then o.ringShadow:Hide(); o.ringLight:Hide() end
    if o.halo then o.halo:Hide() end; if o.halo2 then o.halo2:Hide() end; if o.rays then o.rays:Hide() end
    o.rim:Show(); o.plus:Show()
    if o.portrait then
      if o.portrait.SetDesaturation then pcall(o.portrait.SetDesaturation, o.portrait, 0.35) end
      o.portrait:SetVertexColor(0.72, 0.72, 0.72)
    end
    o.plain = true
  else
    if o.rim then o.rim:Hide(); o.plus:Hide() end
    o.ring:Show()
    if o.heart and o.fx and o.fx.heart then o.heart:Show(); o.heartTop:Show(); for i, sg in ipairs(o.segs) do if i <= o.fx.segs then sg:Show() end end
      for i, g in ipairs(o.gems or {}) do if i <= (o.fx.gems or 0) then g:Show() end end end
    if o.ringShadow then o.ringShadow:Show(); o.ringLight:Show() end
    o.plain = nil
  end
end
-- 0.9.23 (Taylor, mock approved: "a fancy sapphire shade"): the Kina Founder laurel, for
-- team installs only. Sapphire and gold leaves with ruby gems frame whatever ring the
-- player has earned (it adds to their progress, never replaces it); now and then the
-- leaves shimmer.
local founderFX = setmetatable({}, { __mode = "k" })
local founderTicker
local function founderTick(_, el)
  for o, st in pairs(founderFX) do
    if o.laurel and o.laurel:IsShown() then
      st.t = st.t + el
      if st.t >= st.next then
        local f = (st.t - st.next) / 0.9
        if f >= 1 then st.t = 0; st.next = 6 + math.random() * 3; o.laurelGlint:SetAlpha(0)
        else o.laurelGlint:SetAlpha(math.sin(f * math.pi) * 0.38) end
      end
    end
  end
end
function K.SetFounder(o, on)
  if not o then return end
  local W = o.W or 80
  if on and not o.plain then
    if not o.laurel then
      o.laurel = o.top:CreateTexture(nil, "OVERLAY", nil, 1)
      o.laurel:SetPoint("CENTER", o.portrait, "CENTER", 0, -W * 0.06); o.laurel:SetSize(W * 2.2, W * 2.2)
      o.laurel:SetTexture(P .. "founder_laurel")
      o.laurelGlint = o.top:CreateTexture(nil, "OVERLAY", nil, 3)
      o.laurelGlint:SetAllPoints(o.laurel); o.laurelGlint:SetTexture(P .. "founder_glint"); o.laurelGlint:SetBlendMode("ADD"); o.laurelGlint:SetAlpha(0)
      founderFX[o] = { t = 0, next = 2 + math.random() * 4 }
      if not founderTicker and CreateFrame then
        founderTicker = CreateFrame("Frame")
        C.GuardScript(founderTicker, "OnUpdate", "founder shimmer", founderTick)
      end
    end
    o.laurel:Show(); o.laurelGlint:Show()
  elseif o.laurel then o.laurel:Hide(); o.laurelGlint:Hide() end
end
-- 1.0.2b (Taylor, Nov 14): the bond crest on your partner's portrait. Two-tone shield:
-- the tier is its colour (Uncommon green, Rare blue, Epic purple, Legendary orange, with a
-- bronze/silver/gold/pale-gold rim; Legendary glows), and 1-5 gems are the level in the tier.
-- Art: Taylor's Scenario shield and gem, recoloured per tier (Media/Cos/bond_*).
local GEMPOS = { [1] = { { 0, -0.02 } }, [2] = { { -0.17, -0.02 }, { 0.17, -0.02 } },
  [3] = { { -0.18, -0.13 }, { 0.18, -0.13 }, { 0, 0.12 } },
  [4] = { { -0.17, -0.15 }, { 0.17, -0.15 }, { -0.17, 0.12 }, { 0.17, 0.12 } },
  [5] = { { -0.19, -0.17 }, { 0.19, -0.17 }, { 0, -0.02 }, { -0.19, 0.13 }, { 0.19, 0.13 } } }
function K.SetBond(o, cu)
  if not o then return end
  if cu == nil or o.plain then
    if o.bond then o.bond:Hide(); for _, g in ipairs(o.bondGems) do g:Hide() end end
    return
  end
  local R = C.Rep
  local W = o.W or 80
  local S = W * 0.62                      -- the crest's square
  if not o.bond then
    o.bond = o.top:CreateTexture(nil, "OVERLAY", nil, 4)
    o.bond:SetSize(S, S)
    o.bond:SetPoint("CENTER", o.portrait, "BOTTOMLEFT", W * 0.08, W * 0.12)
    o.bondGems = {}
    for i = 1, 5 do
      local g = o.top:CreateTexture(nil, "OVERLAY", nil, 5)
      o.bondGems[i] = g
    end
  end
  local tier, gems = R.BondTier(cu), R.BondGems(cu)
  o.bond:SetTexture(P .. "bond_shield_" .. tier); o.bond:Show()
  local Hs = S / 1.2                      -- the shield's height inside the square
  local Ws = Hs * 0.8085
  local gs = Ws * (gems <= 2 and 0.30 or gems <= 4 and 0.27 or 0.25) * (64 / 44)
  for i = 1, 5 do
    local g = o.bondGems[i]
    local pos = GEMPOS[gems] and GEMPOS[gems][i]
    if pos then
      g:SetTexture(P .. "bond_gem_" .. tier); g:SetSize(gs, gs); g:ClearAllPoints()
      g:SetPoint("CENTER", o.bond, "CENTER", pos[1] * Hs, -pos[2] * Hs); g:Show()
    else g:Hide() end
  end
end
-- your partner's bond as seen by you (nil for anyone else)
function K.BondFor(name)
  if not (name and C.Pair and C.Pair.IsPartner and C.Pair.IsPartner(name)) then return nil end
  return C.Rep and C.Rep.BondOf and C.Rep.BondOf(name) or 0
end
-- who is a founder: your own team install, or a Kina user whose hello says so
function K.IsFounder(name)
  if not name or (C.IsMyChar and C.IsMyChar(name)) then return C.Unlocked and C.Unlocked() and C.PUBLIC or false end
  local pr = C.Share and C.Share.ProfileOf and C.Share.ProfileOf(name)
  return pr and pr.dev or false
end
K.FOUNDER = "|cff78b4ffKina Founder|r"
-- a forged frame over a status bar
-- (1.4.2: hugs the bar: the art's own bounds, only 7 px wider and 4 px taller each side)
local CROP = { xp_bar = { 14 / 64, 49 / 64 }, standing_bar = { 8 / 64, 55 / 64 } }
function K.BarFrame(bar, which)
  local t = bar:CreateTexture(nil, "OVERLAY", nil, 3)
  t:SetTexture(P .. which)
  t:SetPoint("TOPLEFT", bar, "TOPLEFT", -7, 4); t:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 7, -4)
  local c = CROP[which] or { 0, 1 }
  t:SetTexCoord(2 / 512, 510 / 512, c[1], c[2])
  return t
end

------------------------------------------------------------------ test pickers
-- 1.4.2 (Taylor): try every cosmetic in place. A small "Try" button next to each piece
-- opens a list; picking one shows it right away (preview only, nothing is saved).
K.preview = {}
local menu
function K.OpenList(anchor, label, options, onPick, style)
  if menu and menu:IsShown() and menu.owner == anchor then menu:Hide(); return end
  if not menu then
    menu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetFrameStrata("TOOLTIP"); menu:SetClampedToScreen(true)
    if menu.SetBackdrop then
      menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
      menu:SetBackdropColor(0.06, 0.05, 0.04, 0.96); menu:SetBackdropBorderColor(0.85, 0.68, 0.25, 1)
    end
    menu.rows = {}
  end
  menu.owner = anchor
  for _, r in ipairs(menu.rows) do r:Hide() end
  local title = menu.title or menu:CreateFontString(nil, "OVERLAY", "GameFontNormal"); menu.title = title
  title:SetPoint("TOPLEFT", 10, -8); title:SetText(label)
  for i, opt in ipairs(options) do
    local r = menu.rows[i]
    if not r then
      r = CreateFrame("Button", nil, menu); r:SetSize(230, 18)
      r.t = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.t:SetPoint("LEFT", 6, 0)
      r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints()
      menu.rows[i] = r
    end
    r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * 18)
    -- 1.5.2: "bad" lists (bad commendations) are red: red border, red tint, red highlight
    if style == "bad" then r.hl:SetColorTexture(1, 0.15, 0.1, 0.30) else r.hl:SetColorTexture(1, 0.85, 0.4, 0.16) end
    r.t:SetText(opt[1])
    r:SetScript("OnClick", function()
      menu:Hide()
      -- (0.9.2: a choice that fails is logged, so it can be found)
      local ok, err = pcall(onPick, opt[2])
      if not ok and C.LogError then C.LogError("list " .. tostring(label), err) end
    end)
    r:Show()
  end
  menu:SetSize(244, 34 + #options * 18)
  if menu.SetBackdropBorderColor then
    if style == "bad" then menu:SetBackdropColor(0.22, 0.03, 0.02, 0.97); menu:SetBackdropBorderColor(1, 0.18, 0.12, 1)
    else menu:SetBackdropColor(0.06, 0.05, 0.04, 0.96); menu:SetBackdropBorderColor(0.85, 0.68, 0.25, 1) end
  end
  menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  menu:Show()
end
function K.Picker(parent, label, options, onPick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(b) end
  b:SetSize(46, 18); b:SetText("Try"); b:SetFrameLevel((parent:GetFrameLevel() or 1) + 20)
  local fs = b:GetFontString(); if fs then fs:SetFont(STANDARD_TEXT_FONT, 10, "") end
  b:SetScript("OnClick", function(self) K.OpenList(self, label, options, onPick) end)
  return b
end

------------------------------------------------------------------ standing glow on windows
-- 1.5.0: the Kina window and the farm widget take on your standing: a soft golden edge
-- glow from Honored up (brighter at Revered, slowly pulsing at Exalted), a dull red one
-- when your standing is below 0. Nothing below Honored, so it means something.
local EDGE = { Honored = { 0.95, 0.85, 0.55, 0.35 }, Revered = { 1, 0.92, 0.70, 0.50 }, Exalted = { 1, 0.80, 0.25, 0.65 } }
local glows = {}
local function edge(f, p1, p2, w, h, x1, y1, x2, y2, horiz, flip)
  local t = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  t:SetTexture("Interface\\Buttons\\WHITE8X8"); t:SetBlendMode("ADD")
  t:SetPoint(p1, f, p1, x1, y1); t:SetPoint(p2, f, p2, x2, y2)
  if w then t:SetWidth(w) end; if h then t:SetHeight(h) end
  t.horiz, t.flip = horiz, flip
  return t
end
local function paint(t, c, a)
  local inner, outer = a, 0
  if t.flip then inner, outer = outer, inner end
  local o = t.horiz and "HORIZONTAL" or "VERTICAL"
  if CreateColor and t.SetGradient then
    pcall(t.SetGradient, t, o, CreateColor(c[1], c[2], c[3], inner), CreateColor(c[1], c[2], c[3], outer))
  elseif t.SetGradientAlpha then
    pcall(t.SetGradientAlpha, t, o, c[1], c[2], c[3], inner, c[1], c[2], c[3], outer)
  else t:SetVertexColor(c[1], c[2], c[3], a * 0.5) end
end
function K.Glow(f, size)
  if not f or glows[f] then return end
  size = size or 14
  local g = {
    edge(f, "BOTTOMLEFT", "BOTTOMRIGHT", nil, size, -size, 0, size, 0, false, false),   -- top band, above the frame
    edge(f, "TOPLEFT", "TOPRIGHT", nil, size, -size, 0, size, 0, false, true),          -- bottom band
    edge(f, "TOPRIGHT", "BOTTOMRIGHT", size, nil, 0, 0, 0, 0, true, true),              -- left band
    edge(f, "TOPLEFT", "BOTTOMLEFT", size, nil, 0, 0, 0, 0, true, false),               -- right band
  }
  g[1]:ClearAllPoints(); g[1]:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -size, 0); g[1]:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", size, 0)
  g[2]:ClearAllPoints(); g[2]:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -size, 0); g[2]:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", size, 0)
  g[3]:ClearAllPoints(); g[3]:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0); g[3]:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 0, 0)
  g[4]:ClearAllPoints(); g[4]:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0); g[4]:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 0, 0)
  glows[f] = g
  K.UpdateGlows()
end
function K.OpenFeedback()
  if C.Toggle then
    local u = C.ui
    if not (u and u.frame and u.frame:IsShown()) then C.Toggle("Help") end
    if u and u.frame then C.ui.tab = "Help" end
  end
  if C.ShowHelpTopic then C.ShowHelpTopic("Feedback") end
end
function K.FeedbackAlert()
  local ok, n = pcall(function() return C.Feedback and C.Feedback.Unread and C.Feedback.Unread() or 0 end)
  return ok and (n or 0) > 0
end

local pulse, t0 = false, 0
function K.UpdateGlows(standing)
  if not standing then
    local ok, m = pcall(function() return C.Rep and C.Rep.Mine and C.Rep.Mine() end)
    standing = (K.preview and K.preview.ring) or (ok and m and m.standing) or "Unproven"
  end
  local c = EDGE[standing]
  pulse = standing == "Exalted"
  for _, g in pairs(glows) do
    for _, t in ipairs(g) do
      if c then paint(t, c, c[4]); t:Show() else t:Hide() end
    end
  end
end
local pf = CreateFrame("Frame")
local acc = 0
C.GuardScript(pf, "OnUpdate", "Cosmetics:489", function(_, el)
  acc = acc + el
  if acc > 60 then acc = 0; pcall(K.UpdateGlows) end -- standing can change
  if pulse then
    t0 = t0 + el
    local a = 0.6 + 0.4 * math.sin(t0 * 2)
    for _, g in pairs(glows) do for _, t in ipairs(g) do t:SetAlpha(a) end end
  end
end)

------------------------------------------------------------------ the KINA plaque's life
-- 1.5.5 (Taylor): a breathing gold halo around the nameplate, a light sweep across the
-- plate every few seconds, and gold sparks drifting up off it. Runs only while shown.
function K.PlaqueFX(plate, w, h, count)
  local halo = plate:CreateTexture(nil, "BACKGROUND", nil, -3)
  -- 0.9.21 (Taylor: "a visible flat line at the top where the glow stops"): fx_halo2 is
  -- the same glow with 25% more room round it, fading to nothing before every edge
  halo:SetTexture(P .. "fx_halo2"); halo:SetBlendMode("ADD"); halo:SetVertexColor(1, 0.59, 0)
  halo:SetPoint("CENTER", plate, "CENTER", 0, 0); halo:SetSize(w * 1.22 * 1.25, h * 1.75 * 1.25)
  local clip = CreateFrame("Frame", nil, plate); clip:SetPoint("CENTER", plate, "CENTER", 0, 0); clip:SetSize(w * 0.74, h * 0.62)
  if clip.SetClipsChildren then clip:SetClipsChildren(true) end
  clip:SetFrameLevel(plate:GetFrameLevel() + 2)
  local sweep = clip:CreateTexture(nil, "OVERLAY"); sweep:SetTexture(P .. "fx_sweep"); sweep:SetBlendMode("ADD")
  sweep:SetSize(h * 0.5, h); sweep:SetVertexColor(1, 0.95, 0.8); sweep:SetAlpha(0)
  local fx = CreateFrame("Frame", nil, plate); fx:SetAllPoints(plate); fx:SetFrameLevel(plate:GetFrameLevel() + 3)
  local sparks = {}
  count = count or 22
  for i = 1, count do
    local s = fx:CreateTexture(nil, "OVERLAY"); s:SetTexture(P .. "fx_spark"); s:SetBlendMode("ADD"); s:SetVertexColor(1, 0.67, 0.2)
    sparks[i] = { tex = s, x = math.random() * w * 0.9 - w * 0.45, life = math.random(), speed = 0.25 + math.random() * 0.35,
      size = 4 + math.random() * 7, wob = math.random() * 6.28 }
  end
  local t, nextSweep, sweepT = 0, 2, nil
  local flashT -- 0.9.3: a quick flare (a new tab opened)
  -- 2.2.2 (Taylor: "the animated glow around the kina logo just needs to pulsate red" while
  -- feedback is unread; click it to open Feedback)
  local red, chk = false, 1
  local hit = CreateFrame("Button", nil, plate)
  hit:SetAllPoints(clip); hit:SetFrameLevel(plate:GetFrameLevel() + 6); hit:Hide()
  hit:SetScript("OnClick", function() K.OpenFeedback() end)
  hit:SetScript("OnEnter", function(s)
    if not GameTooltip then return end
    GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Unread feedback", 1, 0.3, 0.3)
    GameTooltip:AddLine("Click to read it.", 1, 1, 1)
    GameTooltip:Show()
  end)
  hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  local function setRed(on)
    red = on
    hit:SetShown(on)
    if on then halo:SetVertexColor(1, 0.12, 0.10) else halo:SetVertexColor(1, 0.59, 0) end
    for _, p in ipairs(sparks) do
      if on then p.tex:SetVertexColor(1, 0.25, 0.2) else p.tex:SetVertexColor(1, 0.67, 0.2) end
    end
  end
  C.GuardScript(fx, "OnUpdate", "Cosmetics:523", function(_, el)
    if el > 0.2 then el = 0.2 end
    t = t + el
    local boost = 0
    if flashT then
      flashT = flashT + el
      if flashT >= 0.45 then flashT = nil else boost = math.sin(flashT / 0.45 * math.pi) * 0.45 end
    end
    chk = chk + el
    if chk >= 1 then chk = 0; local a = K.FeedbackAlert(); if a ~= red then setRed(a) end end
    if red then halo:SetAlpha(0.35 + 0.65 * math.abs(math.sin(t * 2.4))) -- a stronger, faster pulse
    else halo:SetAlpha(math.min(1, 0.55 + 0.30 * math.sin(t * 1.6) + boost)) end
    -- the sweep: across the plate in 0.9 s, every 5-7 s
    if not sweepT and t >= nextSweep then sweepT = 0 end
    if sweepT then
      sweepT = sweepT + el
      local f = sweepT / 0.9
      if f >= 1 then sweepT = nil; nextSweep = t + 5 + math.random() * 2; sweep:SetAlpha(0)
      else
        sweep:ClearAllPoints(); sweep:SetPoint("CENTER", clip, "CENTER", (f - 0.5) * (w * 0.9), 0)
        sweep:SetAlpha(math.sin(f * math.pi) * 0.55)
      end
    end
    -- sparks rise from the plate and fade
    for _, p in ipairs(sparks) do
      p.life = p.life + el * p.speed
      if p.life >= 1 then p.life = 0; p.x = math.random() * w * 0.9 - w * 0.45; p.size = 4 + math.random() * 7 end
      local yy = -h * 0.30 + p.life * h * 1.05
      local xx = p.x + math.sin(p.life * 6 + p.wob) * 4
      local s = p.size * (1 - p.life * 0.4)
      p.tex:SetSize(s, s); p.tex:ClearAllPoints(); p.tex:SetPoint("CENTER", fx, "CENTER", xx, yy)
      p.tex:SetAlpha(math.sin(p.life * math.pi) * 0.9)
    end
  end)
  -- (returned, not stored on the frame) flash(): the halo flares and a sweep runs now
  return { frame = fx, flash = function() flashT = 0; if not sweepT then sweepT = 0 end end }
end
