-- Kina






local ADDON, C = ...
local CS = {}
C.CosScreen = CS

local W, H = 960, 600
local LEFT, MID = 300, 250
local COS = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
local GOLD, GREY, ORANGE, GREEN = "|cffffd24a", "|cff9d9d9d", "|cffffa040", "|cff7cfc00"
local f
local slot = "ring"
local filter = "all"
local offset, pages = 0, 0
local COLS, ROWS = 3, 3
local trying = {}


local RANK_RINGS = {
  { key = "Unproven", name = "Iron", rank = 1 }, { key = "Vouched", name = "Copper", rank = 3 }, { key = "Reliable", name = "Bronze", rank = 5 },
  { key = "Trusted", name = "Silver", rank = 6 }, { key = "Honored", name = "Gold", rank = 7 }, { key = "Revered", name = "Amethyst", rank = 8 },
  { key = "Exalted", name = "Crown", rank = 9 },
}
local function rankNow()
  local PG = C.Progress
  if not (PG and PG.State and PG.Rank) then return 1 end
  local ok, st = pcall(PG.State)
  return ok and st and (PG.Rank(st.renown)) or 1
end
local function petsLevel() return (C.Pets and C.Pets.BestLevel and C.Pets.BestLevel()) or 0 end
local function rankTitle(r)
  local rk = C.Season and C.Season.ranks and C.Season.ranks[r]
  return rk and rk.title or "?"
end

local LEVELS = { banner = true, hoard = true, star = true, bond = true }
local function seasonTiers(id)
  for _, tr in ipairs(C.Season and C.Season.tracks or {}) do if tr.id == id then return tr.tiers or {} end end
  return {}
end
local function gold(v) return C.Money and C.Money(math.floor((v or 0) * 10000 + 0.5)) or (tostring(v) .. "g") end
function CS.RealTier(kind)
  local PG = C.Progress
  if kind == "banner" then return (PG and PG.TierOf and PG.BestGph and PG.TierOf(PG.BestGph() or 0, seasonTiers("banner"))) or 0
  elseif kind == "hoard" then
    local ok, st = pcall(function() return PG.State() end)
    return (ok and st and PG.TierOf and PG.TierOf(st.gold or 0, seasonTiers("hoard"))) or 0
  elseif kind == "star" then return C.Cos.StarTier(C.Mentor and C.Mentor.Count and C.Mentor.Count() or 0)
  elseif kind == "bond" then
    local cu = C.Cos.Mine and (select(4, C.Cos.Mine()))
    return (cu ~= nil and C.Rep and C.Rep.BondTier and C.Rep.BondTier(cu)) or 0
  end
  return 0
end
local function myLook() return (C.db and C.db.look) or {} end

function CS.Tiles(which)
  local out = {}
  if which == "ring" then
    local r = rankNow()
    local wornScarlet = C.db.ring and C.Skin and C.Skin.Earned and C.Skin.Earned(C.db.ring) and C.db.ring or nil
    local mine
    for _, rr in ipairs(RANK_RINGS) do if r >= rr.rank then mine = rr.key end end
    for _, rr in ipairs(RANK_RINGS) do
      out[#out + 1] = { id = rr.key, name = rr.name, have = r >= rr.rank, tex = C.Cos.RingFor(rr.key),
        sub = (r >= rr.rank) and ("Renown rank " .. rr.rank) or ("at Renown rank " .. rr.rank), worn = not wornScarlet and rr.key == mine, renown = true }
    end
    for _, sk in ipairs({ { "rose", "ScarletRose", "Scarlet Rose", 5 }, { "obsession", "ScarletObsession", "Scarlet Obsession", 10 } }) do
      out[#out + 1] = { id = sk[2], skin = sk[1], name = sk[3], have = petsLevel() >= sk[4], tex = C.Cos.RingFor(sk[2]),
        sub = (petsLevel() >= sk[4] and "Pets level " or "at Pets level ") .. sk[4], worn = wornScarlet == sk[1] }
    end
  elseif which == "skin" then
    local cur = C.db.skin
    out[#out + 1] = { id = false, name = "Forged Iron", have = true, sub = "Everyone has it", tex = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\frame", worn = not cur }
    for _, sk in ipairs({ { "rose", "Scarlet Rose", 5 }, { "obsession", "Scarlet Obsession", 10 } }) do
      out[#out + 1] = { id = sk[1], name = sk[2], have = petsLevel() >= sk[3], sub = (petsLevel() >= sk[3] and "Pets level " or "at Pets level ") .. sk[3],
        tex = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\" .. sk[1] .. "\\frame", worn = cur == sk[1] }
    end

    local OB = C.Objectives
    for _, o in ipairs(OB and OB.LIST or {}) do
      local done = OB.Done(o.key)
      for _, key in ipairs(o.skins or {}) do
        local sk = C.Skin and C.Skin.SKINS and C.Skin.SKINS[key]
        if sk and (done or OB.Open(o)) then
          out[#out + 1] = { id = key, name = sk.name, have = done, sub = done and ("Seasonal Objective: " .. o.name) or OB.Need(o),
            tex = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\" .. key .. "\\frame", worn = cur == key }
        end
      end
    end
  elseif which == "title" then
    local chosen = C.ChosenTitleKey and C.ChosenTitleKey()
    out[#out + 1] = { id = false, name = rankTitle(rankNow()), have = true, sub = "your Renown title", worn = not chosen, text = true }
    local titles = C.Pets and C.Pets.TITLES or {}
    local lv = petsLevel()
    for i, t in ipairs(titles) do
      out[#out + 1] = { id = "pet" .. i, name = t, have = lv >= i, sub = (lv >= i and "Pets level " or "at Pets level ") .. i, worn = chosen == ("pet" .. i), text = true }
    end
    local OB = C.Objectives
    for _, o in ipairs(OB and OB.LIST or {}) do
      local done = OB.Done(o.key)
      if o.title and (done or OB.Open(o)) then
        out[#out + 1] = { id = o.titleKey, name = o.title, have = done, sub = done and "Seasonal Objective" or OB.Need(o), worn = chosen == o.titleKey, text = true }
      end
    end
  elseif LEVELS[which] then
    local real = CS.RealTier(which)
    local worn = C.Cos.Tier(real, myLook()[which])
    local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
    local SC = C.Showcase
    if which == "banner" then
      local tiers = seasonTiers("banner")
      for i = 1, math.min(#tiers, SC and #SC.BANNER or 0) do
        out[#out + 1] = { id = i, name = "Banner " .. i, have = i <= real, worn = i == worn, swatch = SC.BANNER[i],
          sub = (i <= real and "best " or "at ") .. gold(tiers[i]) .. " an hour" }
      end
    elseif which == "hoard" then
      local tiers = seasonTiers("hoard")
      for i = 1, math.min(#tiers, SC and #SC.HOARD or 0) do
        out[#out + 1] = { id = i, name = "Hoard " .. i, have = i <= real, worn = i == worn, tex = MEDIA .. "hoard_" .. i, pile = SC.HOARD[i],
          sub = (i <= real and "farmed " or "at ") .. gold(tiers[i]) .. (i <= real and "" or " farmed") }
      end
    elseif which == "star" then
      for i, n in ipairs(C.Cos.STARS) do
        out[#out + 1] = { id = i, name = "Star " .. i, have = i <= real, worn = i == worn, tex = MEDIA .. "star_" .. n,
          sub = (i <= real and "" or "at ") .. n .. (n == 1 and " install" or " installs") }
      end
    else
      for i = 1, 4 do
        out[#out + 1] = { id = i, name = "Bond shield " .. i, have = i <= real, worn = i == worn, tex = MEDIA .. "bond_shield_" .. i,
          sub = (i <= real and "bond level " or "at bond level ") .. ((i - 1) * 5 + 1) }
      end
    end
  elseif which == "pet" then
    local shownNpc, shownName
    if C.Pets and C.Pets.Shown then shownNpc, shownName = C.Pets.Shown() end
    out[#out + 1] = { id = false, name = "No pet", have = true, sub = "", tex = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", worn = not shownNpc and not shownName }
    local ok, list = pcall(function() return C.Pets and C.Pets.GameList() or {} end)
    for _, pe in ipairs(ok and list or {}) do
      out[#out + 1] = { id = pe, name = pe.name, have = true, sub = (pe.npc or pe.look) and "" or "Shows as its icon", tex = pe.icon or "Interface\\Icons\\INV_Box_PetCarrier_01",
        worn = (pe.npc and pe.npc == shownNpc) or (not pe.npc and pe.name == shownName), pet = true }
    end
  end
  return out
end
local SLOTS = { { "ring", "Profile ring" }, { "skin", "Window skin" }, { "title", "Title" }, { "pet", "Pet on your profile" },
  { "banner", "Banner" }, { "hoard", "Gold hoard" }, { "star", "Mentor star" }, { "bond", "Bond badge" } }
local function wornName(which)
  for _, t in ipairs(CS.Tiles(which)) do if t.worn then return t.name end end
  if which == "pet" and C.Pets and C.Pets.Shown then return (select(2, C.Pets.Shown())) or "None" end
  if LEVELS[which] then return which == "bond" and "No Kina Partner yet" or "None yet" end
  return "-"
end
local function tryName(which)
  local v = trying[which]
  if v == nil then return nil end
  for _, t in ipairs(CS.Tiles(which)) do if t.id == v or (t.pet and type(v) == "table" and t.id.name == v.name) then return t.name end end
  return nil
end


local function txt(parent, size, font)
  local s = C.Text(parent, "OVERLAY", font or "GameFontHighlight")
  if size and C.Cos and C.Cos.Font then pcall(C.Cos.Font, s, size) end
  return s
end

local function fit(fs, s, w, size, lines)
  local file, _, flags = fs:GetFont()
  if not file then fs:SetText(s); return end
  fs:SetFont(file, size, flags or ""); fs:SetWidth(0)
  local most = 1
  for word in s:gmatch("%S+") do
    fs:SetText(word)
    most = math.max(most, (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth() or 0)
  end
  if most > w - 2 then fs:SetFont(file, math.max(8, size * (w - 2) / most), flags or "") end
  fs:SetWidth(w)
  if fs.SetWordWrap then fs:SetWordWrap(true) end
  if fs.SetMaxLines then fs:SetMaxLines(lines) end
  fs:SetText(s)

  local _, now = fs:GetFont()
  now = now or size
  while fs.IsTruncated and fs:IsTruncated() and now > 7 do
    now = now - 0.5
    fs:SetFont(file, now, flags or ""); fs:SetText(s)
  end
end
CS.Fit = fit


local function glow(tb, fs, have)
  local g = tb.glow
  g:ClearAllPoints(); g:SetPoint("TOPLEFT", fs, "TOPLEFT", -3, 4); g:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 3, -4)
  if have then g:SetVertexColor(0.25, 1, 0.35, 0.5) else g:SetVertexColor(1, 0.22, 0.16, 0.5) end
  g.have = have and true or false
  g:Show()
end
local function btn(parent, label, w, h, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 22); b:SetText(label); b:SetScript("OnClick", fn)
  if C.Skin and C.Skin.Button then pcall(C.Skin.Button, b) end
  return b
end
local function box(parent, x, y, w, h)
  local b = CreateFrame("Frame", nil, parent)
  b:SetPoint("TOPLEFT", x, y); b:SetSize(w, h)
  local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.06, 0.045, 0.03, 0.85)
  for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = b:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.42, 0.3, 0.13, 1)
    t:SetPoint(e[1]); t:SetPoint(e[2]); if e[3] then t:SetHeight(1) else t:SetWidth(1) end
  end
  return b
end
local function build()
  f = CreateFrame("Frame", "KinaCosmeticsScreen", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, H); f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  if C.Skin and C.Skin.Frame then pcall(C.Skin.Frame, f, 24) end
  if not (C.Skin and C.Skin.On and C.Skin.On()) and f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 } })
  end
  if UISpecialFrames then table.insert(UISpecialFrames, "KinaCosmeticsScreen") end
  local handle = CreateFrame("Frame", nil, f); handle:SetPoint("TOPLEFT", 4, -2); handle:SetPoint("TOPRIGHT", -50, -2); handle:SetHeight(40)
  handle:SetFrameLevel(f:GetFrameLevel() + 20)
  f:SetPoint("CENTER", 0, 20)
  if C.MakeDraggable then C.MakeDraggable(f, "cosScreen", handle, function() CS.TakeAlong() end) end
  f.title = txt(f, 16); f.title:SetPoint("TOPLEFT", 66, -18); f.title:SetText("|cffffe1a1KINA: COSMETICS|r |cffb48cff(BETA)|r")
  f.x = btn(f, "X", 24, 22, function() CS.Close() end); f.x:SetPoint("TOPRIGHT", -16, -14); f.x:SetFrameLevel(f:GetFrameLevel() + 50)

  f.arrow = C.BackArrow(f, 44, function() if C.PlayClick then C.PlayClick() end; CS.Back() end, "Back to your You page.")
  f.arrow:SetPoint("TOPLEFT", 16, -3); f.arrow:SetFrameLevel(f:GetFrameLevel() + 50)

  local L = box(f, 20, -48, LEFT, H - 70)
  f.left = L
  local pb = CreateFrame("Frame", nil, L); pb:SetSize(190, 190); pb:SetPoint("TOP", 0, -56)
  local portrait = pb:CreateTexture(nil, "ARTWORK")
  f.portrait = portrait
  if C.Cos and C.Cos.Portrait then
    local ok, o = pcall(C.Cos.Portrait, pb, portrait, { model = true })
    if ok then f.cos = o end

    if ok and o and o.badge and o.ring then o.badge:ClearAllPoints(); o.badge:SetPoint("CENTER", o.ring, "TOPRIGHT", -190 * 0.16, -190 * 0.16) end
  end

  local SC = C.Showcase
  local under
  if SC and SC.Plate then
    local np = SC.Plate(L, "name", 244, 36); np:SetPoint("TOP", pb, "BOTTOM", 0, -36); np:SetFrameLevel(L:GetFrameLevel() + 12)
    local tp = SC.Plate(L, "title", 200, 24); tp:SetPoint("TOP", np, "BOTTOM", 0, -8); tp:SetFrameLevel(L:GetFrameLevel() + 12)
    f.name = txt(np, 18); f.name:SetPoint("CENTER", 0, 0)
    f.sub = txt(tp, 13); f.sub:SetPoint("CENTER", 0, 0)
    f.namePlate, f.titlePlate, under = np, tp, tp
  else
    f.name = txt(L, 22); f.name:SetPoint("TOP", pb, "BOTTOM", 0, -42)
    f.sub = txt(L, 14); f.sub:SetPoint("TOP", f.name, "BOTTOM", 0, -4)
    under = f.sub
  end
  local facing = 0
  local function turn(d)
    local m = f.cos and f.cos.model
    if m and m.SetFacing then facing = facing + d; pcall(m.SetFacing, m, facing) end
  end
  f.tl = btn(L, "Turn left", 84, 22, function() turn(-0.5) end); f.tl:SetPoint("TOP", under, "BOTTOM", -98, -14)
  f.anim = btn(L, "Play animation", 104, 22, function()
    local m = f.cos and f.cos.model
    if m and m.SetAnimation then pcall(m.SetAnimation, m, 69); if C.After then C.After(4, function() pcall(m.SetAnimation, m, 0) end) end end
  end); f.anim:SetPoint("TOP", under, "BOTTOM", 0, -14)
  f.tr = btn(L, "Turn right", 84, 22, function() turn(0.5) end); f.tr:SetPoint("TOP", under, "BOTTOM", 98, -14)
  local nb = CreateFrame("Frame", nil, L); nb:SetSize(176, 18); nb:SetPoint("TOP", f.anim, "BOTTOM", 0, -6); nb:SetFrameLevel(L:GetFrameLevel() + 12)
  local nbg = nb:CreateTexture(nil, "BACKGROUND"); nbg:SetAllPoints(); nbg:SetColorTexture(0, 0, 0, 0.6)
  f.note = txt(nb, 10, "GameFontHighlightSmall"); f.note:SetPoint("CENTER", 0, 0); f.note:SetWidth(170)
  f.note:SetText("Your live character and pet")

  local okP, m = pcall(CreateFrame, "PlayerModel", nil, L)
  if okP and m then
    m:SetSize(170, 116); m:SetPoint("BOTTOM", L, "BOTTOM", 0, 6); m:Hide()
    if m.EnableMouse then m:EnableMouse(false) end
    f.pet = m
    m.turn = 0
    C.GuardScript(m, "OnUpdate", "CosScreen:pet", function(self, el) self.turn = (self.turn + (el or 0) * 0.5) % (math.pi * 2); if self.SetFacing then pcall(self.SetFacing, self, self.turn) end end)
    m.onPetEmpty = function(self) self:Hide(); f.petPic:Show() end
    m:SetScript("OnShow", function(self) local p = self.petNow; if p and C.Pets then C.Pets.SetModel(self, p.npc, p.look) end end)
  end
  f.petPic = L:CreateTexture(nil, "ARTWORK"); f.petPic:SetSize(56, 56); f.petPic:SetPoint("BOTTOM", L, "BOTTOM", 0, 30); f.petPic:SetTexCoord(0.07, 0.93, 0.07, 0.93); f.petPic:Hide()

  local M = box(f, 20 + LEFT + 8, -48, MID, H - 70)
  local sh = txt(M, 11, "GameFontNormalSmall"); sh:SetPoint("TOPLEFT", 12, -12); sh:SetText("|cffffa10fSLOTS|r")
  f.slots = {}
  for i, s in ipairs(SLOTS) do
    local b = CreateFrame("Button", nil, M); b:SetSize(MID - 24, 46); b:SetPoint("TOPLEFT", 12, -30 - (i - 1) * 52)
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.1, 0.075, 0.05, 1)
    b.on = b:CreateTexture(nil, "BORDER"); b.on:SetAllPoints(); b.on:SetColorTexture(0.55, 0.38, 0.12, 0.35); b.on:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.8, 0.4, 0.08)
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(36, 36); b.ic:SetPoint("LEFT", 6, 0)
    b.k = txt(b, 10, "GameFontDisableSmall"); b.k:SetPoint("TOPLEFT", 52, -9); b.k:SetText(s[2])
    b.v = txt(b, 13); b.v:SetPoint("TOPLEFT", 52, -24); b.v:SetWidth(MID - 84); b.v:SetJustifyH("LEFT")
    if b.v.SetWordWrap then b.v:SetWordWrap(false) end
    b:SetScript("OnClick", function() slot = s[1]; offset = 0; CS.Refresh() end)
    b.key, b.label = s[1], s[2]
    f.slots[i] = b
  end
  f.wear = btn(M, "Wear this look", MID - 24, 24, function() CS.Wear() end); f.wear:SetPoint("BOTTOMLEFT", 12, 44)




  local half = math.floor((MID - 24 - 6) / 2)
  f.back = btn(M, "Put it back", half, 24, function() CS.PutBack() end); f.back:SetPoint("BOTTOMLEFT", 12, 12)
  f.reload = btn(M, "Reload", MID - 24 - 6 - half, 24, function() if CS.NeedsReload() then C.Reload() end end); f.reload:SetPoint("BOTTOMLEFT", f.back, "BOTTOMRIGHT", 6, 0)
  f.reload.glow = f.reload:CreateTexture(nil, "OVERLAY"); f.reload.glow:SetAllPoints(); f.reload.glow:SetColorTexture(1, 0.72, 0.18, 1); f.reload.glow:SetBlendMode("ADD"); f.reload.glow:Hide()
  f.reload:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine("Reload", 1, 0.82, 0.3)
    GameTooltip:AddLine(CS.NeedsReload() and "A window skin goes on every Kina window with a reload. Click to do it now." or "Nothing to reload: your windows wear the skin you chose.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.reload:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  local T = 0
  C.GuardScript(f.reload, "OnUpdate", "CosScreen:301", function(self, el)
    if not self.need then return end
    T = T + (el or 0)
    self.glow:SetAlpha(0.10 + 0.30 * (0.5 + 0.5 * math.sin(T * 5)))
  end)

  local RW = W - 40 - LEFT - MID - 16
  local R = box(f, 20 + LEFT + MID + 16, -48, RW, H - 70)
  f.right = R
  f.rh = txt(R, 11, "GameFontNormalSmall"); f.rh:SetPoint("TOPLEFT", 12, -14)
  f.filters = {}
  for i = 3, 1, -1 do
    local k = ({ "all", "mine", "missing" })[i]
    local b = btn(R, ({ "All", "Mine", "Missing" })[i], 58, 20, function() filter = k; offset = 0; CS.Refresh() end)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 62, -34)
    f.filters[k] = b
  end
  f.tiles = {}
  local cols, tw, th = COLS, math.floor((RW - 24 - 20 - (COLS - 1) * 6) / COLS), 126
  for i = 1, COLS * ROWS do
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    local t = CreateFrame("Button", nil, R); t:SetSize(tw, th); t:SetPoint("TOPLEFT", 12 + col * (tw + 6), -62 - row * (th + 6))
    local bg = t:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.09, 0.065, 0.045, 1)
    t.edge = {}
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local x = t:CreateTexture(nil, "BORDER"); x:SetColorTexture(0.3, 0.22, 0.1, 1)
      x:SetPoint(e[1]); x:SetPoint(e[2]); if e[3] then x:SetHeight(1) else x:SetWidth(1) end
      t.edge[#t.edge + 1] = x
    end
    local hl = t:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.8, 0.4, 0.07)
    t.img = t:CreateTexture(nil, "ARTWORK"); t.img:SetSize(66, 66); t.img:SetPoint("CENTER", t, "TOP", 0, -38)
    t.big = txt(t, 13); t.big:SetPoint("CENTER", t, "TOP", 0, -56); t.big:SetWidth(tw - 10)
    t.n = txt(t, 12); t.n:SetPoint("TOP", t, "TOP", 0, -72); t.n:SetWidth(tw - 8)
    t.tw = tw - 8
    t.glow = t:CreateTexture(nil, "ARTWORK", nil, -1); t.glow:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight"); t.glow:SetBlendMode("ADD"); t.glow:Hide()

    t.mini = CreateFrame("Frame", nil, t); t.mini:SetSize(180, 250); t.mini:SetScale(0.27); t.mini:SetPoint("CENTER", t, "TOP", 0, -40 / 0.27); t.mini:Hide()
    t.s = txt(t, 10, "GameFontDisableSmall"); t.s:SetPoint("BOTTOM", t, "BOTTOM", 0, 7); t.s:SetWidth(tw - 8)
    t.worn = C.Text(t, "OVERLAY", "GameFontNormalSmall"); t.worn:SetPoint("TOPRIGHT", -4, -3); t.worn:SetText("|cff000000WORN|r")
    t.wornBg = t:CreateTexture(nil, "ARTWORK", nil, 2); t.wornBg:SetPoint("TOPLEFT", t.worn, "TOPLEFT", -3, 2); t.wornBg:SetPoint("BOTTOMRIGHT", t.worn, "BOTTOMRIGHT", 3, -2)
    t.wornBg:SetColorTexture(1, 0.78, 0.3, 1)
    t:SetScript("OnClick", function(self) if self.tile then CS.Try(self.tile) end end)
    t:SetScript("OnEnter", function(self)
      local tl = self.tile
      if not (tl and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(tl.name, 1, 0.82, 0.3)
      GameTooltip:AddLine(tl.have and "Yours." or ("Earned " .. tl.sub:gsub("^at ", "at ") .. ". Try it on anyway."), 1, 1, 1, true)
      if tl.renown then GameTooltip:AddLine("Renown rings show your rank to everyone: wearing one means wearing your own rank's ring.", 0.7, 0.7, 0.7, true) end
      GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.tiles[i] = t
  end

  R:EnableMouseWheel(true)
  R:SetScript("OnMouseWheel", function(_, d) CS.Scroll(offset - d) end)
  if C.Skin and C.Skin.Scrollbar then
    f.bar = C.Skin.Scrollbar(R, function(v) CS.Scroll(v) end)
    f.bar:SetPoint("TOPRIGHT", -8, -62); f.bar:SetPoint("BOTTOMRIGHT", R, "TOPRIGHT", -8, -62 - ROWS * th - (ROWS - 1) * 6)
  end
  f.foot = txt(R, 10, "GameFontDisableSmall"); f.foot:SetPoint("BOTTOMLEFT", 12, 12); f.foot:SetWidth(RW - 24); f.foot:SetJustifyH("LEFT")
  f:Hide()
  f:SetScript("OnHide", function() CS.PutBack(true) end)
  return f
end


local function applyPreview()
  local pv = C.Cos and C.Cos.preview
  if pv then
    pv.ring = (trying.ring ~= nil) and trying.ring or nil
    for k in pairs(LEVELS) do pv[k] = trying[k] end
  end
  if C.Cos and C.Cos.UpdateGlows then pcall(C.Cos.UpdateGlows) end
  if C.Refresh and C.ui and C.ui.frame and C.ui.frame:IsShown() then pcall(C.Refresh) end
end
function CS.Scroll(v)
  local was = offset
  offset = math.max(0, math.min(pages, math.floor((v or 0) + 0.5)))
  if offset ~= was then CS.Refresh() end
end
function CS.Try(tile)



  if not tile or (LEVELS[slot] and type(tile.id) ~= "number") then return end
  if slot == "ring" then trying.ring = tile.id
  elseif slot == "skin" then
    trying.skin = tile.id
    if C.Skin and C.Skin.Preview then pcall(C.Skin.Preview, tile.id or "iron") end
  elseif slot == "title" then trying.title = tile.id
  elseif slot == "pet" then trying.pet = tile.id
  elseif LEVELS[slot] then trying[slot] = tile.id end
  applyPreview()
  CS.Refresh()
end
function CS.PutBack(quiet)
  trying = {}
  local pv = C.Cos and C.Cos.preview
  if pv then pv.ring = nil; for k in pairs(LEVELS) do pv[k] = nil end end
  local demo = _G.KinaSkinDemo
  if demo and demo.Hide then demo:Hide() end
  if not quiet then applyPreview(); CS.Refresh() elseif C.Cos and C.Cos.UpdateGlows then pcall(C.Cos.UpdateGlows) end
end

function CS.Wear()
  local said = {}
  local function have(which, id)
    for _, t in ipairs(CS.Tiles(which)) do if t.id == id then return t end end
  end
  if trying.ring ~= nil then
    local t = have("ring", trying.ring)
    if t and t.have then
      C.db.ring = t.skin or nil
      if t.renown then said[#said + 1] = "your Renown ring" else said[#said + 1] = t.name .. " ring" end
    elseif t then said[#said + 1] = GREY .. t.name .. " isn't yours yet (" .. t.sub .. ")|r" end
  end
  local reload = false
  if trying.skin ~= nil then
    local t = have("skin", trying.skin)
    if t and t.have then
      C.db.skin = t.id or nil
      if C.settings and C.settings.look == "classic" and t.id then C.settings.look = nil end




      local worn = C.Skin and C.Skin.Current and C.Skin.Current() or nil
      if (C.db.skin or false) ~= (worn or false) then reload = true end
      said[#said + 1] = t.name .. " window skin"
    elseif t then said[#said + 1] = GREY .. t.name .. " isn't yours yet (" .. t.sub .. ")|r" end
  end
  if trying.title ~= nil then
    local t = have("title", trying.title)
    if t and t.have then C.db.title = t.id or nil; said[#said + 1] = "the title " .. t.name
    elseif t then said[#said + 1] = GREY .. t.name .. " isn't yours yet (" .. t.sub .. ")|r" end
  end
  if trying.pet ~= nil then
    if C.Pets and C.Pets.SetShown then pcall(C.Pets.SetShown, trying.pet or nil) end
    said[#said + 1] = trying.pet and (trying.pet.name or "your pet") or "no pet"
  end

  for _, k in ipairs({ "banner", "hoard", "star", "bond" }) do
    if trying[k] ~= nil then
      local t = have(k, trying[k])
      if t and t.have then
        C.db.look = C.db.look or {}
        C.db.look[k] = (t.id < CS.RealTier(k)) and t.id or nil
        said[#said + 1] = t.name
      elseif t then said[#said + 1] = GREY .. t.name .. " isn't yours yet (" .. t.sub .. ")|r" end
    end
  end
  if C.Board and C.Board.SendMine then pcall(C.Board.SendMine) end
  CS.PutBack(true)
  if C.Print and #said > 0 then C.Print("wearing " .. table.concat(said, ", ") .. ".") end
  if reload and C.Print then C.Print("Window skin chosen. Press the flashing |cffffc54aReload|r button to put it on every Kina window.") end
  applyPreview()
  CS.Refresh()
end


function CS.NeedsReload()
  local worn = C.Skin and C.Skin.Current and C.Skin.Current() or nil
  return C.db ~= nil and (C.db.skin or false) ~= (worn or false)
end

function CS.ReloadButton()
  local f = _G.KinaCosmeticsScreen
  local b = f and f.reload
  if not b then return end
  local need = CS.NeedsReload()
  b.need = need
  if need then b:Enable(); b.glow:Show(); b:SetText("Reload now")
  else b:Disable(); b.glow:Hide(); b:SetText("Reload") end
end



function CS.SkinChosen()
  trying.skin = nil
  if C.settings and C.settings.look == "classic" and C.db and C.db.skin then C.settings.look = nil end
  if C.Board and C.Board.SendMine then pcall(C.Board.SendMine) end
  if _G.KinaCosmeticsScreen and _G.KinaCosmeticsScreen:IsShown() then CS.Refresh() end
end


function CS.Refresh()
  CS.ReloadButton()
  if not (f and f:IsShown()) then return end

  local r = rankNow()
  local myRing = C.db.ring and C.Skin and C.Skin.Earned and C.Skin.Earned(C.db.ring) and (C.db.ring == "rose" and "ScarletRose" or "ScarletObsession") or nil
  local art = (C.Progress and C.Progress.RING_ART and C.Progress.RING_ART[r]) or "Unproven"
  if f.cos and C.Cos.UpdatePortrait then
    local look = myLook()
    local stars = C.Mentor and C.Mentor.Count and C.Mentor.Count() or 0
    if trying.star then stars = C.Cos.STARS[trying.star] or stars else stars = C.Cos.Stars(stars, look.star) end
    pcall(C.Cos.UpdatePortrait, f.cos, (trying.ring ~= nil and trying.ring) or myRing or art, r, stars, false)
    if C.Cos.SetBond then pcall(C.Cos.SetBond, f.cos, C.Cos.Mine and (select(4, C.Cos.Mine())) or nil, trying.bond or look.bond, trying.bond ~= nil) end
    if f.cos.plate then f.cos.plate:Show() end
    if f.cos.num then f.cos.num:Show() end
  end
  if not (C.Cos and C.Cos.ShowModel and C.Cos.ShowModel(f.portrait, "player")) and SetPortraitTexture then pcall(SetPortraitTexture, f.portrait, "player") end
  f.name:SetText(GOLD .. string.upper((C.FullName and C.FullName(nil)) or (UnitName and UnitName("player")) or "You") .. "|r")
  local titleShown
  if trying.title ~= nil then titleShown = trying.title and (C.TitleText and C.TitleText(trying.title)) or rankTitle(r)
  else titleShown = (C.ChosenTitle and C.ChosenTitle()) or rankTitle(r) end
  f.sub:SetText("|cffff6a3c" .. (titleShown or "") .. "|r")
  if f.namePlate then
    if C.Shrink then C.Shrink(f.name, 224) end
    local tw = (f.sub.GetUnboundedStringWidth and f.sub:GetUnboundedStringWidth()) or (f.sub.GetStringWidth and f.sub:GetStringWidth()) or 0

    f.titlePlate:SetWidth(math.max(200, math.min(LEFT - 12, (tw or 0) + 56)))
    if C.Shrink then C.Shrink(f.sub, LEFT - 12 - 34, 8) end
  end

  if C.Showcase and f.left then
    local look, PG = myLook(), C.Progress
    local g = PG and PG.BestGph and PG.BestGph() or 0
    local bt = trying.banner or C.Cos.Tier(CS.RealTier("banner"), look.banner)
    local ht = trying.hoard or C.Cos.Tier(CS.RealTier("hoard"), look.hoard)
    pcall(C.Showcase.Banner, f.left, bt, trying.banner and "TRYING ON" or (g > 0 and ("BEST " .. C.Money(math.floor(g * 10000)) .. " AN HOUR") or ""))
    pcall(C.Showcase.Hoard, f.left, ht)
  end

  local pet = trying.pet
  if pet == nil then pet = C.Pets and C.Pets.ShownPet and C.Pets.ShownPet() end
  for _, b in ipairs(f.slots) do
    b.on:SetShown(b.key == slot)
    local t = tryName(b.key)
    b.k:SetText(t and (ORANGE .. "Trying on|r") or b.label)

    local nm = t or wornName(b.key)
    if t then b.v:SetTextColor(1, 0.63, 0.25) else b.v:SetTextColor(1, 1, 1) end
    fit(b.v, nm, MID - 84, #nm > 18 and 10 or 12, 2)
    b.v:ClearAllPoints(); b.v:SetPoint("TOPLEFT", 52, #nm > 18 and -20 or -24)
    b.k:ClearAllPoints(); b.k:SetPoint("TOPLEFT", 52, #nm > 18 and -5 or -9)
    if b.key == "ring" then b.ic:SetTexture(C.Cos.RingFor((trying.ring ~= nil and trying.ring) or myRing or art))
    elseif b.key == "skin" then b.ic:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\" .. ((trying.skin ~= nil and trying.skin or C.db.skin) and ((trying.skin ~= nil and trying.skin or C.db.skin) .. "\\") or "") .. "frame"); b.ic:SetTexCoord(0, 0.3, 0, 0.3)
    elseif b.key == "title" then b.ic:SetTexture("Interface\\Icons\\INV_Scroll_03")
    elseif LEVELS[b.key] then
      local lv = tonumber(trying[b.key]) or tonumber(C.Cos.Tier(CS.RealTier(b.key), myLook()[b.key])) or 0
      local tl
      for _, x in ipairs(CS.Tiles(b.key)) do if x.id == math.max(1, lv) then tl = x end end
      b.ic:SetTexCoord(0, 1, 0, 1)
      if tl and tl.swatch then b.ic:SetColorTexture(tl.swatch[1], tl.swatch[2], tl.swatch[3], 1)
      elseif tl then b.ic:SetTexture(tl.tex); if tl.pile then b.ic:SetTexCoord(0, tl.pile[1] / tl.pile[3], 0, tl.pile[2] / tl.pile[4]) end end
      b.ic:SetDesaturated(lv < 1); b.ic:SetAlpha(lv < 1 and 0.5 or 1)
    else b.ic:SetTexture(pet and pet.icon or "Interface\\Icons\\INV_Box_PetCarrier_01") end
  end

  if f.pet then
    local was = f.pet.petNow
    if not pet then f.pet.petNow = nil; f.pet:Hide(); f.petPic:Hide()
    elseif not was or was.npc ~= pet.npc or was.look ~= pet.look or was.name ~= pet.name or not (f.pet:IsShown() or f.petPic:IsShown()) then
      f.pet.petNow = pet; f.petPic:Hide(); f.petPic:SetTexture(pet.icon or "Interface\\Icons\\INV_Box_PetCarrier_01")
      if not C.Pets.SetModel(f.pet, pet.npc, pet.look) then f.pet.onPetEmpty(f.pet) end
    end
  end
  local any = next(trying) ~= nil
  if any then f.wear:Enable(); f.back:Enable() else f.wear:Disable(); f.back:Disable() end

  local all = CS.Tiles(slot)
  local have, of = 0, 0
  for _, t in ipairs(all) do if not (t.id == false and slot == "pet") then of = of + 1; if t.have then have = have + 1 end end end
  local label = ({ ring = "PROFILE RINGS", skin = "WINDOW SKINS", title = "TITLES", pet = "PETS", banner = "BANNERS", hoard = "GOLD HOARDS", star = "MENTOR STARS", bond = "BOND BADGES" })[slot]
  f.rh:SetText("|cffffa10f" .. label .. "|r  " .. GREY .. (slot == "pet" and (have .. " collected") or (have .. " of " .. of .. " collected")) .. "|r")
  f.foot:SetText("Click one to try it on, then press Wear this look." .. (slot == "pet" and " Your pet stands on your You page." or " Locked ones can be tried on too, and show how to earn them.")
    .. (slot == "ring" and " Other players see your ring on your profile." or "")
    .. (LEVELS[slot] and " You can show any level you have earned." or "")
    .. (slot == "bond" and " Your Kina Partner sees your bond badge." or ""))
  local only = slot == "pet" and "all" or filter
  for k, b in pairs(f.filters) do b:SetShown(slot ~= "pet"); if b.LockHighlight then if k == filter then b:LockHighlight() else b:UnlockHighlight() end end end
  local shown = {}
  for _, t in ipairs(all) do
    if only == "all" or (only == "mine" and t.have) or (only == "missing" and not t.have) then shown[#shown + 1] = t end
  end
  pages = math.max(0, math.ceil(#shown / COLS) - ROWS)
  offset = math.min(offset, pages)
  if f.bar then f.bar:KinaSet(pages, offset) end
  for i, tb in ipairs(f.tiles) do
    local t = shown[i + offset * COLS]
    tb.tile = t
    if t then
      local tv = trying[slot]
      local isTry = tv ~= nil and (tv == t.id or (t.pet and type(tv) == "table" and t.id.name == tv.name))
      if t.text then
        tb.img:Hide(); tb.mini:Hide(); fit(tb.big, t.name, tb.tw, 13, 4); tb.big:SetTextColor(1, 0.42, 0.24); tb.big:Show()
        tb.n:SetText(""); glow(tb, tb.big, t.have)
      else
        tb.big:Hide(); if t.swatch then tb.img:SetColorTexture(t.swatch[1], t.swatch[2], t.swatch[3], 1) else tb.img:SetTexture(t.tex) end; tb.img:Show()
        if slot == "skin" then tb.img:SetTexCoord(0, 1, 0, 0.56); tb.img:SetSize(86, 48) else tb.img:SetTexCoord(0, 1, 0, 1); tb.img:SetSize(66, 66) end
        if slot == "pet" then tb.img:SetTexCoord(0.07, 0.93, 0.07, 0.93); tb.img:SetSize(52, 52) end
        if t.swatch and C.Showcase and C.Showcase.Banner then
          tb.img:Hide(); tb.mini:Show(); pcall(C.Showcase.Banner, tb.mini, t.id, ""); tb.mini.tier = t.id
        else tb.mini:Hide() end
        if t.swatch then tb.img:SetSize(40, 60)
        elseif t.pile then tb.img:SetTexCoord(0, t.pile[1] / t.pile[3], 0, t.pile[2] / t.pile[4]); tb.img:SetSize(90, math.floor(90 * t.pile[2] / t.pile[1] + 0.5)) end
        tb.img:SetDesaturated(false); tb.img:SetAlpha(1)
        fit(tb.n, t.name, tb.tw, 12, 2); tb.n:SetTextColor(1, 1, 1); glow(tb, tb.n, t.have)
      end
      fit(tb.s, t.sub or "", tb.tw, 10, 2); if t.have then tb.s:SetTextColor(0.62, 0.62, 0.62) else tb.s:SetTextColor(1, 0.6, 0.25) end
      local c = isTry and { 1, 0.6, 0.2 } or (t.worn and { 1, 0.78, 0.3 } or { 0.3, 0.22, 0.1 })
      for _, e in ipairs(tb.edge) do e:SetColorTexture(c[1], c[2], c[3], 1) end
      tb.worn:SetShown(t.worn and true or false); tb.wornBg:SetShown(t.worn and true or false)
      tb:Show()
    else tb:Hide() end
  end
end


local function main() return C.ui and C.ui.frame end
local function takePlace()
  local k = main()
  local sw, sh = UIParent:GetWidth() or 1900, UIParent:GetHeight() or 1200
  local s = k and k:GetScale() or (C.settings and C.settings.pos and tonumber(C.settings.pos.mainScale)) or 1
  s = math.max(0.4, math.min(s, (sw - 40) / W, (sh - 40) / H))
  f:SetScale(s)
  local l, t, w, ks = k and k:GetLeft(), k and k:GetTop(), k and k:GetWidth(), k and k:GetScale() or 1
  f:ClearAllPoints()
  if l and t and w then


    local cx, top = (l + w / 2) * ks / s, t * ks / s
    cx = math.max(W / 2 + 10, math.min(cx, sw / s - W / 2 - 10))
    top = math.max(H + 10, math.min(top, sh / s - 10))
    f:SetPoint("TOP", UIParent, "BOTTOMLEFT", cx, top)
  else f:SetPoint("CENTER", UIParent, "CENTER", 0, 20) end
end

function CS.TakeAlong()
  local k = main()
  if not (k and f) or C.ahOpen then return end
  local l, t, s, ks = f:GetLeft(), f:GetTop(), f:GetScale(), k:GetScale()
  if not (l and t) then return end
  k:ClearAllPoints(); k:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (l + W / 2) * s / ks - (k:GetWidth() or C.MAIN_W) / 2, t * s / ks)
  if C.SavePos then C.SavePos(k, "main") end
end
function CS.Back()
  CS.Close()
  if C.UI then C.UI.youWho = nil; C.UI.youView = nil end
  if C.Toggle then C.Toggle("You") end
  if C.SolidKina then C.SolidKina() end
end
function CS.Open(which)
  if not f then build() end
  if not f:IsShown() then
    takePlace()
    local k = main()
    if k and k:IsShown() then if C.CloseKina then C.CloseKina() else k:Hide() end end
  end
  if which then slot = which; offset = 0 end
  f:Show(); if C.RaiseKina then C.RaiseKina(f) else f:Raise() end
  CS.Refresh()
end
function CS.Close() if f then f:Hide() end end
function CS.Shown() return f and f:IsShown() or false end
function CS.Frame() return f end
function CS.At() return offset, pages end
