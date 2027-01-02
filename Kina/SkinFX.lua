-- Kina





local ADDON, C = ...
local S = C.Skin
if not S then return end
local COS = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
local UI = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\"





S.CRITTERS = { "xmas_rabbit", "xmas_chick", "xmas_piglet" }




S.WOW_CRITTERS = { 721, 1412, 620, 2620, 1420, 4075, 1933, 2442, 883, 5951, 13321 }
S.CRITTER_SIZE = 40


S.HAT_FIT = {
  { { "parrot", "macaw", "cockatiel", "owl", "hawk", "eagle", "bird", "chicken", "hatchling", "darter", "whelp", "dragon", "bat", "moth", "firefly", "phoenix", "wisp" }, 0.16, 0.36 },
  { { "snake", "serpent", "roach", "beetle", "toad", "frog", "rat", "mouse", "spider", "scorpi", "worm", "crab", "turtle", "slime", "ooze" }, 0.30, 0.04 },
  { { "squirrel", "rabbit", "hare", "bunny", "prairie", "cat", "kitten", "fox", "skunk" }, 0.26, 0.18 },
  { { "sheep", "cow", "deer", "fawn", "pig", "boar", "bear", "wolf", "worg", "raptor", "golem", "bot", "robot", "mech" }, 0.30, 0.30 },
}


local petPool, petPoolAt = nil, -1e9
function S.PetPool()
  local t = (GetTime and GetTime()) or 0
  if petPool and t - petPoolAt < 600 then return petPool end
  local pool = {}
  local okL, mine = pcall(function() return C.Pets and C.Pets.GameList and C.Pets.GameList() end)
  if okL and type(mine) == "table" then
    for _, p in ipairs(mine) do if type(p) == "table" and (tonumber(p.npc) or tonumber(p.look)) then pool[#pool + 1] = { npc = p.npc, look = p.look, name = p.name } end end
  end
  petPool, petPoolAt = pool, t
  return pool
end
S._petPoolReset = function() petPool = nil end
function S.HatFit(name)
  name = type(name) == "string" and name:lower() or ""
  for _, row in ipairs(S.HAT_FIT) do
    for _, w in ipairs(row[1]) do if name:find(w, 1, true) then return row[2], row[3] end end
  end
  return 0.24, 0.26
end
S.CAP_PX = 1024

S.CAP_PIECES = { { "xmas_cap_s", 128 }, { "xmas_cap_m", 256 }, { "xmas_cap_l", 512 }, { "xmas_cap", 1024 } }
function S.Winter(f, key, sk)
  local o = CreateFrame("Frame", nil, f)
  o:SetPoint("TOPLEFT", 6, -6); o:SetPoint("BOTTOMRIGHT", -6, 6)
  o:SetFrameLevel(f:GetFrameLevel() + 1)
  if o.SetClipsChildren then o:SetClipsChildren(true) end
  if o.EnableMouse then o:EnableMouse(false) end
  f.kinaFX = o
  local flakes = {}
  for i = 1, 22 do
    local t = o:CreateTexture(nil, "ARTWORK"); t:SetTexture(COS .. "fx_spark"); t:SetBlendMode("ADD"); t:SetVertexColor(0.9, 0.96, 1)
    flakes[i] = { t = t, x = math.random(), age = math.random() * 9, life = 6 + math.random() * 6, dx = (math.random() - 0.5) * 50, sz = 5 + math.random() * 7 }
  end

  local d = CreateFrame("Frame", nil, f)
  d:SetAllPoints(f); d:SetFrameLevel(f:GetFrameLevel() + 31)
  if d.EnableMouse then d:EnableMouse(false) end
  f.kinaWinter = d
  d.deco = {}
  if sk.winter == "holly" then




    local b = f.kinaBorder or 20
    local off = b / 3 - (b - math.floor(b * 0.7))
    local h = d:CreateTexture(nil, "OVERLAY"); h:SetTexture(COS .. "xmas_holly_corner"); h:SetSize(58, 58)
    h:SetPoint("CENTER", d, "TOPLEFT", -off + 4, off + 2)
    d.deco[1] = h
  else



    for i = 1, 12 do local c = d:CreateTexture(nil, "OVERLAY"); c:SetTexture(COS .. "xmas_cap"); c:SetSize(128, 32); c:Hide(); d.deco[i] = c end


    d.capL = d:CreateTexture(nil, "OVERLAY"); d.capL:SetTexture(COS .. "xmas_cap_end"); d.capL:SetSize(32, 32); d.capL:SetTexCoord(1, 0, 0, 1)
    d.capR = d:CreateTexture(nil, "OVERLAY"); d.capR:SetTexture(COS .. "xmas_cap_end"); d.capR:SetSize(32, 32)
  end
  local run = d:CreateTexture(nil, "OVERLAY", nil, 2); run:SetSize(34, 34); run:Hide()

  local mdl, hat
  do
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, d)
    if ok and m and m.SetCreature then
      mdl = m
      m:SetSize(S.CRITTER_SIZE, S.CRITTER_SIZE); m:SetFrameLevel(d:GetFrameLevel() + 1)
      if m.EnableMouse then m:EnableMouse(false) end
      m:SetScript("OnModelLoaded", function(self) self.loaded = true end)
      m:Hide()
      local hf = CreateFrame("Frame", nil, d); hf:SetFrameLevel(d:GetFrameLevel() + 3); hf:SetSize(1, 1); hf:SetPoint("CENTER", m, "CENTER")
      hat = hf:CreateTexture(nil, "OVERLAY"); hat:SetTexture(COS .. "xmas_hat"); hat:SetSize(15, 15); hat:Hide()
      d.critter, d.critterHat = m, hat
    end
  end

  local function nextCritter()
    if not mdl then return end
    mdl.loaded = nil


    local look
    mdl.npc, mdl.petName = nil, nil
    do
      local pool = S.PetPool()
      if #pool > 0 then
        local p = pool[math.random(#pool)]
        mdl.npc, look, mdl.petName = tonumber(p.npc) or 0, tonumber(p.look), p.name
      end
    end
    if not mdl.npc then mdl.npc = S.WOW_CRITTERS[math.random(#S.WOW_CRITTERS)] end
    mdl:SetAlpha(0); mdl:ClearAllPoints(); mdl:SetPoint("BOTTOM", d, "TOPLEFT", 40, 0); mdl:Show()
    if mdl.ClearModel then pcall(mdl.ClearModel, mdl) end
    local shown = false
    if look and look > 0 and mdl.SetDisplayInfo then shown = pcall(mdl.SetDisplayInfo, mdl, look) end
    if not shown and mdl.npc > 0 then shown = pcall(mdl.SetCreature, mdl, mdl.npc) end
    if not shown then mdl.npc = nil; mdl:Hide() end
    if mdl.SetPortraitZoom then pcall(mdl.SetPortraitZoom, mdl, 0) end
    if mdl.SetCamDistanceScale then pcall(mdl.SetCamDistanceScale, mdl, 1.25) end
  end
  nextCritter()
  d.NextCritter = nextCritter
  d.run = run
  local T, capW = 0, -1
  local nextRun, r = 15 + math.random() * 45, nil
  d.Start = function() nextRun = 0 end
  C.GuardScript(o, "OnUpdate", "SkinFX:201", function(self, el)
    el = el or 0
    T = T + el
    local w, h = self:GetWidth() or 600, self:GetHeight() or 400
    for _, p in ipairs(flakes) do
      p.age = p.age + el
      if p.age > p.life then p.age, p.x, p.life = 0, math.random(), 6 + math.random() * 6 end
      local k = p.age / p.life
      p.t:ClearAllPoints()
      p.t:SetPoint("CENTER", self, "TOPLEFT", p.x * w + p.dx * k + math.sin(T * 0.9 + p.x * 7) * 10, -k * (h + 12))
      p.t:SetSize(p.sz, p.sz)
      p.t:SetAlpha((k < 0.08 and k / 0.08 or 1) * (k > 0.85 and (1 - k) / 0.15 or 1) * 0.8)
    end
    local fw = f:GetWidth() or 0

    if sk.winter == "cap" and fw ~= capW then
      capW = fw
      local lift = math.floor((f.kinaBorder or 20) * 0.35 + 0.5)


      local out = math.floor((f.kinaBorder or 20) * 0.7)
      local x0, x1 = -out + 1, fw + out - 1







      local span = x1 - x0
      local ok = span >= 80
      local best, bestD
      for _, pc in ipairs(S.CAP_PIECES) do
        local dd = math.abs(math.log(span / pc[2]))
        if not bestD or dd < bestD then best, bestD = pc, dd end
      end
      for i, c in ipairs(d.deco) do
        if ok and i == 1 then
          if d.capPiece ~= best[1] then c:SetTexture(COS .. best[1]); d.capPiece = best[1] end
          c:SetTexCoord(0, 1, 0, 1)
          c:ClearAllPoints(); c:SetSize(span, 32); c:SetPoint("BOTTOMLEFT", d, "TOPLEFT", x0, lift); c:Show()
          d.capFrac, d.capStretch = 1, span / best[2]
        else c:Hide() end
      end
      d.capL:Hide(); d.capR:Hide()
      d.capLift = lift
    end

    if not r then
      nextRun = nextRun - el
      if nextRun <= 0 and fw >= 160 then
        local left = math.random() < 0.5
        r = { x = 0, left = left, speed = 70 + math.random() * 40, tex = S.CRITTERS[math.random(#S.CRITTERS)] }

        r.model = mdl and mdl.npc and mdl.loaded and true or false
        if r.model then
          r.speed = 34 + math.random() * 16
          if mdl.SetFacing then pcall(mdl.SetFacing, mdl, left and -1.5708 or 1.5708) end
          if mdl.SetAnimation then pcall(mdl.SetAnimation, mdl, 4) end
          hat:SetTexCoord(left and 1 or 0, left and 0 or 1, 0, 1)
          hat:Show()
        else
          run:SetTexture(COS .. r.tex)
          if left then run:SetTexCoord(1, 0, 0, 1) else run:SetTexCoord(0, 1, 0, 1) end
          run:Show()
        end
      end
    else
      r.x = r.x + el * r.speed
      local span = fw + 50
      if r.x > span then
        if r.model then mdl:SetAlpha(0); hat:Hide(); nextCritter() end
        r = nil; run:Hide(); nextRun = 45 + math.random() * 45
      elseif r.model then
        local x = r.left and (fw + 25 - r.x) or (-25 + r.x)
        local y = (sk.winter == "cap" and ((d.capLift or 7) + 5) or 6)
        local a = (r.x < 20 and r.x / 20 or 1) * (r.x > span - 20 and (span - r.x) / 20 or 1)
        mdl:ClearAllPoints(); mdl:SetPoint("BOTTOM", d, "TOPLEFT", x, y); mdl:SetAlpha(a)

        hat:ClearAllPoints()
        local hx, hy = S.HatFit(mdl.petName)
        hat:SetPoint("CENTER", mdl, "CENTER", (r.left and -1 or 1) * S.CRITTER_SIZE * hx, S.CRITTER_SIZE * hy + math.sin(T * 7) * 1)
        hat:SetAlpha(a)
      else
        local x = r.left and (fw + 25 - r.x) or (-25 + r.x)
        run:ClearAllPoints()
        run:SetPoint("BOTTOM", d, "TOPLEFT", x, (sk.winter == "cap" and ((d.capLift or 7) + 9) or 10) + math.abs(math.sin(T * 9)) * 5)

        run:SetAlpha((r.x < 20 and r.x / 20 or 1) * (r.x > span - 20 and (span - r.x) / 20 or 1))
      end
    end
  end)
  return o
end

function S.Effects(f, key)
  local sk = S.SKINS[key]
  if not (f and sk) or f.kinaFX then return end
  if sk.winter then return S.Winter(f, key, sk) end
  local o = CreateFrame("Frame", nil, f)
  o:SetPoint("TOPLEFT", 6, -6); o:SetPoint("BOTTOMRIGHT", -6, 6)
  o:SetFrameLevel(f:GetFrameLevel() + 1)
  if o.SetClipsChildren then o:SetClipsChildren(true) end
  if o.EnableMouse then o:EnableMouse(false) end
  f.kinaFX = o
  local function tex(file, layer, blend)
    local t = o:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(file); if blend then t:SetBlendMode(blend) end
    return t
  end

  local low = tex(COS .. "fx_round", "BACKGROUND", "ADD"); low:SetPoint("CENTER", o, "BOTTOM", 0, 0); low:SetVertexColor(1, 0.28, 0.08)
  local high = tex(COS .. "fx_round", "BACKGROUND", "ADD"); high:SetPoint("CENTER", o, "TOP", 0, 0); high:SetVertexColor(1, 0.5, 0.2)



  local sweep = tex(COS .. "fx_round", "OVERLAY", "ADD"); sweep:SetVertexColor(1, 0.8, 0.45, 1); sweep:SetHeight(14)

  local embers = {}
  for i = 1, 26 do
    local e = tex(COS .. "fx_spark", "ARTWORK", "ADD")
    local hot = math.random() < 0.5
    e:SetVertexColor(1, hot and 0.82 or 0.45, hot and 0.45 or 0.15)
    embers[i] = { t = e, x = math.random(), age = math.random() * 6, life = 3 + math.random() * 4, dx = (math.random() - 0.5) * 60, sz = 6 + math.random() * 10 }
  end

  local petals = {}
  if sk.petals then
    for i = 1, 18 do
      local p = tex(UI .. "obsession\\petal", "OVERLAY")
      petals[i] = { t = p, x = math.random(), age = math.random() * 9, life = 6 + math.random() * 5, dx = (math.random() - 0.5) * 140,
        spin = (math.random() - 0.5) * 6, sz = 9 + math.random() * 9 }
    end
  end
  local T = 0
  C.GuardScript(o, "OnUpdate", "SkinFX:52", function(self, el)
    el = el or 0
    T = T + el
    local w, h = self:GetWidth() or 600, self:GetHeight() or 400

    local fl = 0.55 + 0.25 * math.sin(T * 1.7) + 0.12 * math.sin(T * 4.3 + 1) + 0.08 * math.sin(T * 11)
    low:SetSize(w * 1.3, h * 0.9); low:SetAlpha(0.32 * fl)
    high:SetSize(w * 1.1, h * 0.5); high:SetAlpha(0.14 + 0.06 * math.sin(T * 1.1))

    local c = T % 6
    if c < 1.6 then
      local k = c / 1.6; k = k * k * (3 - 2 * k)
      sweep:ClearAllPoints(); sweep:SetPoint("CENTER", self, "TOPLEFT", -80 + k * (w + 160), 2); sweep:SetWidth(160)
      sweep:SetAlpha(math.sin(k * math.pi) * 0.7); sweep:Show()
    else sweep:Hide() end
    for _, e in ipairs(embers) do
      e.age = e.age + el
      if e.age > e.life then e.age, e.x, e.life, e.dx = 0, math.random(), 3 + math.random() * 4, (math.random() - 0.5) * 60 end
      local k = e.age / e.life
      e.t:ClearAllPoints()
      e.t:SetPoint("CENTER", self, "BOTTOMLEFT", e.x * w + e.dx * k + math.sin(T * 2 + e.x * 9) * 6, k * h * 1.05)
      local a = (k < 0.1 and k / 0.1 or 1) * (1 - k)
      e.t:SetAlpha(a); e.t:SetSize(e.sz * (1 - k * 0.6), e.sz * (1 - k * 0.6))
    end
    for _, p in ipairs(petals) do
      p.age = p.age + el
      if p.age > p.life then p.age, p.x, p.life = 0, math.random(), 6 + math.random() * 5 end
      local k = p.age / p.life
      p.t:ClearAllPoints()
      p.t:SetPoint("CENTER", self, "TOPLEFT", p.x * w + p.dx * k + math.sin(T * 1.3 + p.x * 7) * 18, -k * (h + 30))
      if p.t.SetRotation then p.t:SetRotation(T * p.spin) end
      local sq = math.abs(math.sin(T * 1.8 + p.x * 5))
      p.t:SetSize(p.sz, p.sz * (0.45 + 0.55 * sq))
      p.t:SetAlpha((k < 0.08 and k / 0.08 or 1) * (k > 0.85 and (1 - k) / 0.15 or 1) * 0.95)
    end
  end)
  return o
end


local demo
S.PREVIEW_WIDGETS = 230
function S.Preview(key)

  local iron = key == "iron"
  local sk = iron and { name = "Forged Iron", need = 0 } or S.SKINS[key]
  if not sk or not CreateFrame then return end
  local ob = (not iron) and C.Objectives and C.Objectives.ForSkin(key) or nil
  if demo then demo:Hide(); demo = nil end
  local f = CreateFrame("Frame", "KinaSkinDemo", UIParent)
  demo = f
  f:SetSize(560, 380 + S.PREVIEW_WIDGETS); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetMovable(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  table.insert(UISpecialFrames or {}, "KinaSkinDemo")
  local fill = f:CreateTexture(nil, "BACKGROUND", nil, -7); fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
  if iron then fill:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\bg_texture") else fill:SetTexture(UI .. key .. "\\leather") end
  local holder = CreateFrame("Frame", nil, f); holder:SetAllPoints(f); holder:SetFrameLevel(f:GetFrameLevel() + 30)
  if holder.EnableMouse then holder:EnableMouse(false) end
  if S.Nine then S.Nine(holder, "frame", 34, { layer = "ARTWORK", outset = 24, noCenter = true, skin = key }) end
  S.Effects(f, key)
  if f.kinaWinter and f.kinaWinter.Start then f.kinaWinter.Start() end
  local title = C.Text(f, "OVERLAY", "GameFontNormalLarge"); title:SetPoint("TOP", 0, -26)
  title:SetText("|cffffe3b0" .. sk.name .. "|r")
  if C.Cos and C.Cos.Font then C.Cos.Font(title, 22, "OUTLINE") end

  local rg = f:CreateTexture(nil, "OVERLAY", nil, 3); rg:SetSize(64, 64); rg:SetPoint("TOPLEFT", 40, -18)
  if iron or ob then rg:SetTexture(C.Cos and C.Cos.RingFor and C.Cos.RingFor("Unproven") or nil) else rg:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\ring_scarlet_" .. key) end
  local face = f:CreateTexture(nil, "OVERLAY", nil, 2); face:SetSize(44, 44); face:SetPoint("CENTER", rg, "CENTER")
  if SetPortraitTexture then pcall(SetPortraitTexture, face, "player") end
  if face.SetMask then pcall(face.SetMask, face, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  local earned = iron or S.Earned(key)
  local tag = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); tag:SetPoint("TOP", title, "BOTTOM", 0, -4)
  tag:SetText(iron and "|cff40ff40Yours|r  ·  everyone has it" or earned and "|cff40ff40Yours|r" or ob and ("|cffffd24aDEMO|r  ·  " .. C.Objectives.Need(ob)) or string.format("|cffffd24aDEMO|r  ·  unlocks at Pets level %d", sk.need))

  local function btn(label, w, x, y, sel)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); b:SetSize(w, 24); b:SetPoint("TOPLEFT", x, y); b:SetText(label)
    b:SetFrameLevel(f:GetFrameLevel() + 32)
    b.kinaSkinKey = key
    S.Button(b); if sel and b.LockHighlight then b:LockHighlight() end
    return b
  end

  local PAGES = {
    { "Hot Farms", { { "Scalding Broodling", "Burning Steppes", "|cff40ff4014s 20c|r" }, { "Blackrock Soldier", "Burning Steppes", "|cff40ff4011s 85c|r" },
      { "Thaurissan Firewalker", "Burning Steppes", "|cff40ff409s 40c|r" }, { "Dark Iron Pillager", "Searing Gorge", "|cff40ff408s 15c|r" } } },
    { "Farms", { { "Dreadmaul Rock", "level 54-56", "|cff40ff4018g 40s/hr|r" }, { "Firewatch Ridge", "level 52-54", "|cff40ff4014g 10s/hr|r" },
      { "Thorium Point", "level 50-53", "|cff40ff4011g 75s/hr|r" }, { "The Cauldron", "level 50-52", "|cff40ff409g 90s/hr|r" } } },
    { "Session", { { "Farmed", "", "|cffffd24a21g 40s|r" }, { "Kills", "", "112" }, { "Best drop", "Widow Blade", "|cff1eff003g 09s|r" }, { "Party", "Mr, Scàrlet", "3" } } },
    { "Ledger", { { "Truesilver Transformer", "47 made", "|cff40ff40+11g 97s|r" }, { "Goblin Sapper Charge", "130 made", "|cff40ff40+4g 46s|r" },
      { "Heavy Silk Bandage", "280 made", "|cff40ff40+3g 29s|r" }, { "Thorium Grenade", "78 made", "|cffff6060-2g 57s|r" } } },
    { "You", { { "#1  Scàrlet", "", "64,910" }, { "#2  |TInterface\\GroupFrame\\UI-Group-LeaderIcon:12:12|t Deputy Hybana", "", "62,162" },
      { "#3  Mr Bowjangles", "", "45,820" }, { "#4  Whíte", "", "26,681" } } },
  }
  local cells, bands, tabsB = {}, {}, {}
  for i = 1, 4 do
    local y = -122 - (i - 1) * 30
    local band = f:CreateTexture(nil, "ARTWORK"); band:SetPoint("TOPLEFT", 40, y + 4); band:SetPoint("RIGHT", f, "RIGHT", -40, 0); band:SetHeight(26)
    bands[i] = band
    cells[i] = {}
    for j, cx in ipairs({ 52, 290, 430 }) do
      local fs = C.Text(f, "OVERLAY", "GameFontHighlight"); fs:SetPoint("TOPLEFT", cx, y - 2); cells[i][j] = fs
    end
  end
  local function page(n)
    for k, b in ipairs(tabsB) do if k == n then b:LockHighlight() else b:UnlockHighlight() end end
    for i, r in ipairs(PAGES[n][2]) do
      local mine = (n == 5 and i == 2) or (n == 3 and i == 1)
      bands[i]:SetColorTexture(mine and 0.6 or 0, mine and 0.25 or 0, 0, mine and 0.22 or (i % 2 == 0 and 0.28 or 0.12))
      for j = 1, 3 do cells[i][j]:SetText((mine and "|cffffe08a" or "|cfff0d0b8") .. (r[j] or "") .. "|r") end
    end
  end
  local x = 40
  for i, pg in ipairs(PAGES) do
    local b = btn(pg[1], 86, x, -78, false)
    b:SetScript("OnClick", function() page(i) end)
    tabsB[i] = b
    x = x + 92
  end
  page(5)


  if C.Widget and C.Widget.Samples then
    local okS, smp = pcall(C.Widget.Samples, f, key)
    if okS and smp then
      local rule = f:CreateTexture(nil, "ARTWORK"); rule:SetColorTexture(1, 0.8, 0.38, 0.35); rule:SetHeight(1)
      rule:SetPoint("TOPLEFT", 40, -248); rule:SetPoint("TOPRIGHT", -40, -248)
      local hd = C.Text(f, "OVERLAY", "GameFontNormalSmall"); hd:SetPoint("TOPLEFT", 40, -256); hd:SetText("|cffd6aa54THE WIDGET IN THIS SKIN|r")
      local function cap(fr, label) local t = C.Text(f, "OVERLAY", "GameFontDisableSmall"); t:SetPoint("TOP", fr, "BOTTOM", 0, -6); t:SetText(label) end
      for _, fr in pairs(smp) do fr:SetFrameLevel(f:GetFrameLevel() + 32) end
      smp.full:SetScale(1.15); smp.full:SetPoint("TOPLEFT", f, "TOPLEFT", 64 / 1.15, -296 / 1.15); cap(smp.full, "Full")
      smp.numbers:SetPoint("TOPLEFT", f, "TOPLEFT", 260, -322); cap(smp.numbers, "Numbers only")
      local room = 560 - 80
      local bs = math.min(1.25, room / math.max(1, smp.bar:GetWidth() or room))
      smp.bar:SetScale(bs); smp.bar:SetPoint("TOP", f, "TOP", 0, -(380 + S.PREVIEW_WIDGETS - 118) / bs); cap(smp.bar, "Bar")
      f.samples = smp
    end
  end
  local close = btn("Close", 90, 560 - 40 - 90, -330 - S.PREVIEW_WIDGETS)
  close:SetScript("OnClick", function() f:Hide(); demo = nil end)
  if earned then
    local inUse = iron and not C.db.skin or C.db.skin == key
    local use = btn(inUse and "In use" or "Use this skin", 130, 40, -330 - S.PREVIEW_WIDGETS)
    f.use = use
    use:SetScript("OnClick", function()
      C.db.skin = (not iron) and key or nil
      f:Hide(); demo = nil
      local CSn = C.CosScreen
      local open = _G.KinaCosmeticsScreen and _G.KinaCosmeticsScreen:IsShown()
      if CSn and CSn.SkinChosen then pcall(CSn.SkinChosen) end
      if C.Print then C.Print(sk.name .. " is your skin now. " .. (open and "Press the flashing Reload button" or "Type /reload") .. " to put it on every Kina window.") end
    end)
  else
    local note = C.Text(f, "OVERLAY", "GameFontDisableSmall"); note:SetPoint("BOTTOMLEFT", 44, 30)
    if ob then note:SetText("Reach Renown rank " .. (ob.rank or 1) .. " this season and it's yours to keep.")
    else note:SetText("Reach Pets level " .. sk.need .. " (You > Pet track) and it's yours.") end
  end
  f:Show(); if f.Raise then f:Raise() end
end
