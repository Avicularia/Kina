-- Kina 2.5.44: the Scarlet skins' life (Taylor: "needs more texture and lighting ... the
-- animation also needs to be high budget"): firelight breathing up from below and down from
-- above, embers rising and drifting, a light sweeping along the gold every few seconds, and
-- for Scarlet Obsession rose petals falling and turning. All on one overlay under the
-- frame's gold, one OnUpdate, only while the window is open. And the Skins demo: any skin,
-- running, in its own window, earned or not.
local ADDON, C = ...
local S = C.Skin
if not S then return end
local COS = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
local UI = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\"

function S.Effects(f, key)
  local sk = S.SKINS[key]
  if not (f and sk) or f.kinaFX then return end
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
  -- firelight from below, a softer warmth from above
  local low = tex(COS .. "fx_round", "BACKGROUND", "ADD"); low:SetPoint("CENTER", o, "BOTTOM", 0, 0); low:SetVertexColor(1, 0.28, 0.08)
  local high = tex(COS .. "fx_round", "BACKGROUND", "ADD"); high:SetPoint("CENTER", o, "TOP", 0, 0); high:SetVertexColor(1, 0.5, 0.2)
  -- the sweep along the top gold
  local sweep = tex("Interface\\Buttons\\UI-Listbox-Highlight2", "OVERLAY", "ADD"); sweep:SetVertexColor(1, 0.9, 0.6, 1); sweep:SetHeight(18)
  -- embers
  local embers = {}
  for i = 1, 26 do
    local e = tex(COS .. "fx_spark", "ARTWORK", "ADD")
    local hot = math.random() < 0.5
    e:SetVertexColor(1, hot and 0.82 or 0.45, hot and 0.45 or 0.15)
    embers[i] = { t = e, x = math.random(), age = math.random() * 6, life = 3 + math.random() * 4, dx = (math.random() - 0.5) * 60, sz = 6 + math.random() * 10 }
  end
  -- petals (Scarlet Obsession)
  local petals = {}
  if sk.petals then
    for i = 1, 18 do
      local p = tex(UI .. "obsession\\petal", "OVERLAY")
      petals[i] = { t = p, x = math.random(), age = math.random() * 9, life = 6 + math.random() * 5, dx = (math.random() - 0.5) * 140,
        spin = (math.random() - 0.5) * 6, sz = 9 + math.random() * 9 }
    end
  end
  local T = 0
  o:SetScript("OnUpdate", function(self, el)
    el = el or 0
    T = T + el
    local w, h = self:GetWidth() or 600, self:GetHeight() or 400
    -- flicker: two slow waves and a quick one, so it never pulses in step
    local fl = 0.55 + 0.25 * math.sin(T * 1.7) + 0.12 * math.sin(T * 4.3 + 1) + 0.08 * math.sin(T * 11)
    low:SetSize(w * 1.3, h * 0.9); low:SetAlpha(0.32 * fl)
    high:SetSize(w * 1.1, h * 0.5); high:SetAlpha(0.14 + 0.06 * math.sin(T * 1.1))
    -- the sweep: across in 1.6 s, every 6 s
    local c = T % 6
    if c < 1.6 then
      local k = c / 1.6; k = k * k * (3 - 2 * k)
      sweep:ClearAllPoints(); sweep:SetPoint("TOP", self, "TOPLEFT", -60 + k * (w + 120), 4); sweep:SetWidth(120)
      sweep:SetAlpha(math.sin(k * math.pi) * 0.9); sweep:Show()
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
      local sq = math.abs(math.sin(T * 1.8 + p.x * 5)) -- (turning in the air)
      p.t:SetSize(p.sz, p.sz * (0.45 + 0.55 * sq))
      p.t:SetAlpha((k < 0.08 and k / 0.08 or 1) * (k > 0.85 and (1 - k) / 0.15 or 1) * 0.95)
    end
  end)
  return o
end

------------------------------------------------------------------ the Skins demo
local demo
function S.Preview(key)
  local sk = S.SKINS[key]
  if not sk or not CreateFrame then return end
  if demo then demo:Hide(); demo = nil end
  local f = CreateFrame("Frame", "KinaSkinDemo", UIParent)
  demo = f
  f:SetSize(560, 380); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetMovable(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  table.insert(UISpecialFrames or {}, "KinaSkinDemo")
  local fill = f:CreateTexture(nil, "BACKGROUND", nil, -7); fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
  fill:SetTexture(UI .. key .. "\\leather")
  local holder = CreateFrame("Frame", nil, f); holder:SetAllPoints(f); holder:SetFrameLevel(f:GetFrameLevel() + 30)
  if holder.EnableMouse then holder:EnableMouse(false) end
  if S.Nine then S.Nine(holder, "frame", 34, { layer = "ARTWORK", outset = 24, noCenter = true, skin = key }) end
  S.Effects(f, key)
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); title:SetPoint("TOP", 0, -26)
  title:SetText("|cffffe3b0" .. sk.name .. "|r")
  if C.Cos and C.Cos.Font then C.Cos.Font(title, 22, "OUTLINE") end
  -- its profile ring, turning slowly, top left
  local rg = f:CreateTexture(nil, "OVERLAY", nil, 3); rg:SetSize(64, 64); rg:SetPoint("TOPLEFT", 40, -18)
  rg:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\ring_scarlet_" .. key)
  local face = f:CreateTexture(nil, "OVERLAY", nil, 2); face:SetSize(44, 44); face:SetPoint("CENTER", rg, "CENTER")
  if SetPortraitTexture then pcall(SetPortraitTexture, face, "player") end
  if face.SetMask then pcall(face.SetMask, face, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  local earned = S.Earned(key)
  local tag = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); tag:SetPoint("TOP", title, "BOTTOM", 0, -4)
  tag:SetText(earned and "|cff40ff40Yours|r" or string.format("|cffffd24aDEMO|r  ·  unlocks at Pets level %d", sk.need))
  -- tabs and buttons, in the skin
  local function btn(label, w, x, y, sel)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); b:SetSize(w, 24); b:SetPoint("TOPLEFT", x, y); b:SetText(label)
    b:SetFrameLevel(f:GetFrameLevel() + 32)
    b.kinaSkinKey = key
    S.Button(b); if sel and b.LockHighlight then b:LockHighlight() end
    return b
  end
  -- 2.5.47 (Taylor: "the demo buttons click but nothing changes"): each tab shows its own page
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
      local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); fs:SetPoint("TOPLEFT", cx, y - 2); cells[i][j] = fs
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
  local close = btn("Close", 90, 560 - 40 - 90, -330)
  close:SetScript("OnClick", function() f:Hide(); demo = nil end)
  if earned then
    local use = btn(C.db.skin == key and "In use" or "Use this skin", 130, 40, -330)
    use:SetScript("OnClick", function()
      C.db.skin = key
      if C.Print then C.Print(sk.name .. " is your skin now: type /reload to put it on every Kina window.") end
      f:Hide(); demo = nil
    end)
  else
    local note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); note:SetPoint("BOTTOMLEFT", 44, 30)
    note:SetText("Reach Pets level " .. sk.need .. " (You > Pet track) and it's yours.")
  end
  f:Show(); if f.Raise then f:Raise() end
end
