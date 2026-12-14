-- Kina: the You tab (a character sheet) and the Ledger's Debts page (1.2.0).
-- Both are panels inside the main window, shown instead of the row list: a tab's
-- builder returns opts.panel = "you" / "debts" and UI.lua's Refresh calls C.ShowPanel.
-- Real buttons (iron look), not clickable text.
local _, C = ...

local panels, builders = {}, {}
local GOLD, GREY, GREEN, ORANGE = "|cffffc54a", "|cff9d9d9d", "|cff7CFC00", "|cffff8040"

local function ui() return C.UI end
-- 2.2.3 (Taylor: the search bar works on every page): does this text match the search box?
local function hit(...)
  local q = C.SearchText and C.SearchText()
  if not q then return true end
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...)) or "") end
  return C.LooseMatch(q, table.concat(parts, " "))
end
local function searching() return C.SearchText and C.SearchText() end
local function money(v) return (v and v >= 1) and C.Money(math.floor(v + 0.5)) or (GREY .. "-|r") end
local function text(parent, font, justify)
  local fs = C.Text(parent, "OVERLAY", font or "GameFontHighlight")
  fs:SetJustifyH(justify or "LEFT")
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  return fs
end
local function iron() return C.Skin and C.Skin.On() end

-- a framed area: the iron tile, or a faint box in the classic look
local function box(parent)
  local f = CreateFrame("Frame", nil, parent)
  if iron() then C.Skin.Panel(f, 6)
  else local t = f:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(1, 1, 1, 0.05) end
  return f
end

-- a progress bar: a dark tray with a coloured fill and a centred label
local function bar(parent, r, g, b, plain)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(18)
  local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.55)
  local fill = f:CreateTexture(nil, "ARTWORK"); fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMLEFT", 2, 2)
  fill:SetColorTexture(r, g, b, 0.85)
  if fill.SetGradient and CreateColor then pcall(fill.SetGradient, fill, "VERTICAL", CreateColor(r * 0.55, g * 0.55, b * 0.55, 0.9), CreateColor(r, g, b, 0.9)) end
  local edge = {}
  for _, p in ipairs(plain and {} or { { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.94, 0.57, 0.03, 0.8)
    t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
    edge[#edge + 1] = t
  end
  f.label = text(f, "GameFontHighlightSmall", "CENTER"); f.label:SetPoint("CENTER", 0, 0)
  -- 1.0.8 (Taylor: the bars on the cosmetics page stayed empty): a bar anchored at both
  -- ends has no width until the page is laid out, so the fill is redone when it gets one
  local function paint(self)
    local frac = self.frac or 0
    local w = (self:GetWidth() or 0) - 4
    if frac <= 0.001 or w <= 0 then fill:Hide() else fill:Show(); fill:SetWidth(math.max(1, w * frac)) end
  end
  function f:Set(frac, label)
    self.frac = math.max(0, math.min(1, frac or 0))
    paint(self)
    self.label:SetText(label or "")
  end
  f:SetScript("OnSizeChanged", paint)
  return f
end

local function heading(parent, s, noRule)
  local t = text(parent, "GameFontNormal")
  -- 1.5.5: panel titles in the Kina serif, with a fine rule under the first one
  if C.Cos and C.Cos.Font then C.Cos.Font(t, 15, ""); t:SetTextColor(1, 0.78, 0.34) end
  t:SetText(s)
  if not noRule then
    local rule = parent:CreateTexture(nil, "ARTWORK"); rule:SetHeight(1); rule:SetColorTexture(0.52, 0.35, 0.11, 0.9)
    rule:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -38); rule:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -38)
  end
  return t
end

-- 0.9.1: other files add pages (Help.lua) with the same look
function C.RegisterPanel(name, fn) builders[name] = fn end
C.SheetKit = { text = text, box = box, heading = heading, bar = bar }

-- 1.0.5 (Taylor: text, boxes and art must fit or scale with the window): pages are
-- laid out for the default window (848 x 534 inside it) and scaled with the window;
-- a big window makes everything bigger, a small one a little smaller.
C.PANEL_W, C.PANEL_H = 848, 534
local function place(p, u)
  local top = u.panelTop or 92
  local W = math.max(100, (u.frame:GetWidth() or 880) - 32)
  local H = math.max(100, (u.frame:GetHeight() or 660) - top - 44)
  local s = math.max(0.7, math.min(1.6, W / C.PANEL_W, H / C.PANEL_H))
  p:SetScale(s); p:ClearAllPoints()
  p:SetPoint("TOPLEFT", u.frame, "TOPLEFT", 16 / s, -top / s)
  p:SetSize(W / s, H / s)
  p.pageScale = s
end
C.PlacePanel = place
function C.ShowPanel(name)
  local u = ui()
  if not (u and u.frame) then return end
  if name and not panels[name] and builders[name] then
    local p = CreateFrame("Frame", nil, u.frame)
    place(p, u)
    builders[name](p)
    panels[name] = p
  end
  for n, p in pairs(panels) do
    if n == name then
      place(p, u)
      p:Show()
      -- (0.9.2: a page that fails to draw is logged, not silently left half-drawn)
      if p.refresh then local ok, err = pcall(p.refresh); if not ok and C.LogError then C.LogError("panel " .. tostring(n), err) end end
    else p:Hide() end
  end
end

------------------------------------------------------------------ You: a character sheet
local function youPage(p, them)
  -- 1.5.4 (Taylor): the portrait takes the left half (about 4x bigger), the numbers the
  -- right. The same page shows anyone else's profile (C.UI.youWho), with their data.
  local idBox = box(p); idBox:SetPoint("TOPLEFT", 0, 0); idBox:SetPoint("BOTTOM", p, "BOTTOM", 0, 0); idBox:SetWidth(340) -- (1.0.5: 40% of the page, see relayout)
  local PW = C.Cos and 200 or 96
  local portraitBox = CreateFrame("Frame", nil, idBox); portraitBox:SetSize(PW, PW); portraitBox:SetPoint("TOP", idBox, "TOP", 0, -104) -- 0.9.10: lower, so the star clears the tab bar
  if iron() and not C.Cos then C.Skin.Tile(portraitBox, 6) end
  local portrait = portraitBox:CreateTexture(nil, "ARTWORK"); portrait:SetPoint("TOPLEFT", 7, -7); portrait:SetPoint("BOTTOMRIGHT", -7, 7)
  local cos
  local name = text(idBox, "GameFontNormalLarge", "CENTER"); name:SetPoint("TOP", portraitBox, "BOTTOM", 0, -62) -- (offset set again in relayout); name:SetPoint("LEFT", idBox, "LEFT", 10, 0); name:SetPoint("RIGHT", idBox, "RIGHT", -10, 0)
  local line = text(idBox, "GameFontHighlight", "CENTER"); line:SetPoint("TOP", name, "BOTTOM", 0, -6); line:SetPoint("LEFT", idBox, "LEFT", 10, 0); line:SetPoint("RIGHT", idBox, "RIGHT", -10, 0)
  -- 1.1.0 (Taylor): the gold plate under the ring, above the rank: gold farmed or gold per
  -- hour (click to swap)
  local plate = CreateFrame("Button", nil, idBox); plate:SetSize(220, 34); plate:SetPoint("TOP", line, "BOTTOM", 0, -8)
  plate.bg = plate:CreateTexture(nil, "BACKGROUND"); plate.bg:SetAllPoints(); plate.bg:SetColorTexture(0.16, 0.11, 0.04, 0.9)
  plate.edge = plate:CreateTexture(nil, "BORDER"); plate.edge:SetPoint("TOPLEFT", -2, 2); plate.edge:SetPoint("BOTTOMRIGHT", 2, -2); plate.edge:SetColorTexture(0.86, 0.6, 0.2, 0.9)
  plate.num = text(plate, "GameFontNormalLarge", "CENTER"); plate.num:SetPoint("CENTER", 0, 1)
  plate.what = text(idBox, "GameFontDisableSmall", "CENTER"); plate.what:SetPoint("TOP", plate, "BOTTOM", 0, -2)
  plate:SetScript("OnClick", function() if C.Progress then C.Progress.TogglePlate() end end)
  plate:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Gold plate")
    GameTooltip:AddLine("Click to show gold farmed or gold per hour (this season, confirmed group farms).", 1, 1, 1, true); GameTooltip:Show()
  end)
  plate:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  plate:Hide(); plate.what:Hide()
  local standT = text(idBox, "GameFontNormal", "CENTER"); if standT.SetWordWrap then standT:SetWordWrap(true) end
  standT:SetPoint("TOP", plate.what, "BOTTOM", 0, -6); standT:SetPoint("LEFT", idBox, "LEFT", 10, 0); standT:SetPoint("RIGHT", idBox, "RIGHT", -10, 0)
  local lvl = text(idBox, "GameFontNormalLarge", "CENTER"); if lvl.SetWordWrap then lvl:SetWordWrap(true) end -- (1.0.5: the founder line was cut to "Kina II...")
  lvl:SetPoint("TOP", standT, "BOTTOM", 0, -6); lvl:SetPoint("LEFT", idBox, "LEFT", 10, 0); lvl:SetPoint("RIGHT", idBox, "RIGHT", -10, 0)
  -- 2.0.15 (Taylor: "the title and sub-titles like Founder should have fancy plates"):
  -- the name, the rank title and the Founder badge each sit on a plate
  local SC = C.Showcase
  local namePlate = SC and SC.Plate(idBox, "name", 230, 40)
  local titlePlate = SC and SC.Plate(idBox, "title", 200, 26)
  local badgePlate = SC and SC.Plate(idBox, "badge", 150, 22)
  if namePlate then
    portraitBox:SetFrameLevel(idBox:GetFrameLevel() + 4)
    for _, pl in ipairs({ namePlate, titlePlate, badgePlate }) do pl:SetFrameLevel(idBox:GetFrameLevel() + 12) end
    -- (each label fills its plate, centred: Taylor saw the name off-centre)
    for _, pr in ipairs({ { name, namePlate, 1 }, { standT, titlePlate, 0 }, { lvl, badgePlate, 0 } }) do
      local fs, pl = pr[1], pr[2]
      fs:SetParent(pl); fs:ClearAllPoints(); fs:SetPoint("LEFT", pl, "LEFT", 14, pr[3]); fs:SetPoint("RIGHT", pl, "RIGHT", -14, pr[3])
      fs:SetJustifyH("CENTER"); if fs.SetWordWrap then fs:SetWordWrap(false) end
      if fs.SetShadowOffset then fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 0.9) end -- 2.0.20: easy to read on the metal
    end
    line:ClearAllPoints(); line:SetPoint("TOP", namePlate, "BOTTOM", 0, -4)
    titlePlate:SetPoint("TOP", line, "BOTTOM", 0, -6)
    badgePlate:SetPoint("TOP", titlePlate, "BOTTOM", 0, -6)
  end
  -- 2.0 (Taylor: it sat under the Kina level and founder title): top-left, across from Try
  local share = text(idBox, "GameFontHighlightSmall"); share:SetPoint("TOPLEFT", 14, -14)
  -- someone else's page: back, commend / bad, whisper
  local back = CreateFrame("Button", nil, idBox, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(back) end; back:SetSize(90, 22); back:SetPoint("TOPLEFT", 10, -10); back:SetText("< Back to me")
  back:SetScript("OnClick", function() if C.UI then C.UI.youWho = nil end; if C.Refresh then C.Refresh() end end)
  local wh = CreateFrame("Button", nil, idBox, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(wh) end; wh:SetSize(90, 24); wh:SetText("Whisper"); wh:SetPoint("BOTTOM", idBox, "BOTTOM", 0, 12)

  -- 2.0.15 (Taylor: three tracks, all on the profile): Renown (the ring), best gold per
  -- hour (the banner), gold farmed (the coin hoard), one row each: name, bar, what's next
  local prog = box(p); prog:SetPoint("TOPLEFT", idBox, "TOPRIGHT", 12, 0); prog:SetPoint("RIGHT", p, "RIGHT", 0, 0); prog:SetHeight(196) -- (2.5.43: a fourth row, Pets; 2.5.44: in the same height, the professions box was pushed out)
  local h1 = heading(prog, "Season 1"); h1:SetPoint("TOPLEFT", 16, -14)
  local hReset = text(prog, "GameFontDisableSmall", "RIGHT"); hReset:SetPoint("TOPRIGHT", -16, -18); hReset:SetText("all three reset each season")
  local tracks = {}
  for i, def in ipairs({ { "Renown", "the ring and title", 0.30, 0.52, 0.90 }, { "Best gold / hour", "the banner", 0.85, 0.60, 0.18 }, { "Gold farmed", "the coin hoard", 0.85, 0.60, 0.18 },
      { "Pets", "the menagerie", 0.88, 0.32, 0.20 } }) do
    local y = -36 - (i - 1) * 38
    local lab = text(prog, "GameFontHighlight"); lab:SetPoint("TOPLEFT", 16, y); lab:SetText(def[1] .. GREY .. "  ·  " .. def[2] .. "|r")
    local val = text(prog, "GameFontHighlightSmall", "RIGHT"); val:SetPoint("TOPRIGHT", -16, y)
    local br = bar(prog, def[3], def[4], def[5], true); br:SetPoint("TOPLEFT", 16, y - 16); br:SetPoint("RIGHT", prog, "RIGHT", -16, 0); br:SetHeight(10)
    local nt = text(prog, "GameFontDisableSmall"); nt:SetPoint("TOPLEFT", br, "BOTTOMLEFT", 0, -3); nt:SetPoint("RIGHT", prog, "RIGHT", -16, 0)
    if nt.SetWordWrap then nt:SetWordWrap(false) end
    tracks[i] = { lab = lab, val = val, bar = br, note = nt }
  end
  -- (the old names, kept so the rest of the page keeps working)
  local xpBar, xpNote = tracks[1].bar, tracks[1].note
  local h2 = { SetText = function() end }
  local stBar, stNote = tracks[2].bar, text(prog, "GameFontDisableSmall")
  stNote:SetPoint("BOTTOMRIGHT", prog, "BOTTOMRIGHT", -16, 6)
  -- fills the three rows: renown, best gold an hour (in gold), gold farmed (in gold)
  local function seasonRows(renown, gph, gold)
    local PG = C.Progress
    local function nn(v) v = math.floor((v or 0) + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v) end
    local function gtext(g) return C.Money(math.floor((g or 0) * 10000 + 0.5)) end
    local r, cur, nx = PG.Rank(renown or 0)
    tracks[1].bar:Set(nx and math.max(0, math.min(1, ((renown or 0) - cur.at) / math.max(1, nx.at - cur.at))) or 1, "")
    tracks[1].val:SetText(nx and (nn(renown) .. " / " .. nn(nx.at)) or nn(renown))
    tracks[1].note:SetText(((PG.QCOLOR[cur.q] or "") .. cur.title .. "|r") .. GREY .. (nx and ("  ·  next: " .. nx.title .. " in " .. nn(nx.at - (renown or 0))) or "  ·  top rank") .. "  ·  gold x time x commendations x bond|r")
    local function ladder(i, v, tiers, unit)
      local lv = PG.TierOf(v or 0, tiers)
      local nxt, prev = tiers[lv + 1], tiers[lv] or 0
      tracks[i].bar:Set(nxt and math.max(0, math.min(1, ((v or 0) - prev) / math.max(0.0001, nxt - prev))) or 1, "")
      tracks[i].val:SetText(gtext(v) .. (nxt and (" / " .. gtext(nxt)) or "") .. unit)
      return lv, nxt
    end
    local S1 = C.Season
    local bTiers, hTiers
    for _, tr in ipairs(S1.tracks) do if tr.id == "banner" then bTiers = tr.tiers elseif tr.id == "hoard" then hTiers = tr.tiers end end
    local bl, bn = ladder(2, gph, bTiers or {}, " an hour")
    tracks[2].note:SetText(GREY .. "banner " .. bl .. " of " .. #(bTiers or {}) .. (bn and ("  ·  next at " .. gtext(bn) .. " an hour") or "  ·  top banner") .. "  ·  your share, best farm this season|r")
    local hl, hn = ladder(3, gold, hTiers or {}, "")
    tracks[3].note:SetText(GREY .. "hoard " .. hl .. " of " .. #(hTiers or {}) .. (hn and ("  ·  next at " .. gtext(hn)) or "  ·  top hoard") .. "  ·  every farm this season|r")
    -- 2.5.43: Pets (Taylor: "Season 1 panel doesn't have a pet track on it yet")
    if tracks[4] and C.Pets then
      local PT = C.Pets
      local xp, pl = PT.XP(), PT.Level()
      local tiers = PT.Tiers()
      local nxt, prev = tiers[pl + 1], tiers[pl] or 0
      tracks[4].bar:Set(nxt and math.max(0, math.min(1, (xp - prev) / math.max(1, nxt - prev))) or 1, "")
      tracks[4].val:SetText(nn(xp) .. (nxt and (" / " .. nn(nxt)) or "") .. " XP")
      tracks[4].note:SetText(GREY .. "level " .. pl .. " of 10" .. (nxt and ("  ·  next: " .. (PT.TITLES[pl + 1] or "")) or "  ·  top level") .. "  ·  You > Pets|r")
    end
    return r, bl, hl
  end

  local rec = box(p); rec:SetPoint("TOPLEFT", prog, "BOTTOMLEFT", 0, -10); rec:SetPoint("RIGHT", p, "RIGHT", 0, 0); rec:SetHeight(184)
  local h4 = heading(rec, "Record"); h4:SetPoint("TOPLEFT", 16, -14)
  -- 0.9.18: Kina Partner (who, the bonus, the bond)
  -- (1.0.0: the partner line is a record row now; it overlapped the rows under the heading)
  local pairT = { SetText = function() end }
  -- (1.5.4: no "Commend someone": commending only happens in the end-of-farm window)
  local pb = CreateFrame("Button", nil, rec, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(pb) end; pb:SetSize(110, 22); pb:SetPoint("TOPRIGHT", -14, -10)
  pb:SetText("Party profiles"); pb:SetScript("OnClick", function(self) if C.Profile then C.Profile.Picker(self) end end)
  if not them then
    -- 0.9.17 (Taylor): share Kina's link in party chat; the first sharer gets the install
    local sb = CreateFrame("Button", nil, rec, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(sb) end
    sb:SetSize(100, 22); sb:SetPoint("RIGHT", pb, "LEFT", -6, 0); sb:SetText("Share Kina")
    sb:SetScript("OnClick", function() if C.Mentor then C.Mentor.Share() end end)
    sb:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Share Kina")
      GameTooltip:AddLine("Posts Kina's download link in party chat. If someone installs it and their Kina first meets yours in a party, the install counts for you (once they've farmed 15 minutes).", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    sb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  end
  -- 0.9.18: partner up / end it, on someone else's profile
  local pairB = CreateFrame("Button", nil, rec, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(pairB) end
  pairB:SetSize(110, 22); pairB:Hide()
  -- 2.0.15: Whisper and Partner up side by side at the foot of the card
  pairB:SetParent(idBox); pairB:SetFrameLevel(idBox:GetFrameLevel() + 14); pairB:SetSize(120, 24)
  pairB:SetPoint("BOTTOMRIGHT", idBox, "BOTTOM", 60 + 63, 12)
  wh:ClearAllPoints(); wh:SetSize(120, 24); wh:SetPoint("BOTTOMRIGHT", idBox, "BOTTOM", -3, 12); wh:SetFrameLevel(idBox:GetFrameLevel() + 14)
  pairB:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  local recL, recR, recTip = {}, {}, {}
  local colA = CreateFrame("Frame", nil, rec); colA:SetPoint("TOPLEFT", 16, -44); colA:SetPoint("BOTTOMRIGHT", rec, "BOTTOM", -10, 6)
  local colB = CreateFrame("Frame", nil, rec); colB:SetPoint("TOPLEFT", rec, "TOP", 10, -44); colB:SetPoint("BOTTOMRIGHT", -16, 6)
  for i = 1, 16 do -- (1.5.4: two columns of six; 0.9.10: seven; 2.0: eight, for net worth)
    local col = i <= 8 and colA or colB
    local y = -((i - 1) % 8) * 17
    if (i - 1) % 2 == 0 then -- 1.5.5: zebra rows
      local z = col:CreateTexture(nil, "BACKGROUND"); z:SetPoint("TOPLEFT", -6, y + 3); z:SetPoint("RIGHT", col, "RIGHT", 6, 0); z:SetHeight(16)
      z:SetColorTexture(1, 0.8, 0.51, 0.04)
    end
    local l = text(col, "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 0, y)
    local r = text(col, "GameFontHighlight", "RIGHT"); r:SetPoint("TOPRIGHT", 0, y)
    r:SetPoint("LEFT", l, "RIGHT", 6, 0) -- (1.0.5: long values cut with "..." instead of covering the label)
    recL[i], recR[i] = l, r
  end

  local profBox = box(p); profBox:SetPoint("TOPLEFT", rec, "BOTTOMLEFT", 0, -12); profBox:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
  local h3 = heading(profBox, "Professions"); h3:SetPoint("TOPLEFT", 16, -14)
  local profBars = {}
  for i = 1, 4 do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local ic = profBox:CreateTexture(nil, "ARTWORK"); ic:SetSize(26, 26)
    local lb = text(profBox, "GameFontHighlightSmall"); lb:SetWidth(220)
    local b = bar(profBox, 0.35, 0.75, 0.30); b:SetWidth(220); b:SetHeight(14)
    profBars[i] = { lb, b, ic, col, row }
  end
  local profNone = text(profBox, "GameFontHighlightSmall"); profNone:SetPoint("TOPLEFT", 16, -50); profNone:SetPoint("RIGHT", profBox, "RIGHT", -16, 0)

  -- 1.0.5: sizes follow the page (the page itself scales with the window)
  local function relayout()
    local W, H = p:GetWidth() or C.PANEL_W, p:GetHeight() or C.PANEL_H
    local iw = math.floor(math.max(300, math.min(W * 0.4, 560))); idBox:SetWidth(iw)
    -- 2.0 (Taylor: "everything is stepping on everything else"): the portrait is sized so
    -- the whole column fits: ring and laurels, then name, class, gold plate, rank, Kina
    -- level and title (about 200 high) above the bottom edge
    local ps = math.max(0.6, math.min(1.5, (iw - 30) / 320, (H - 96 - 200) / 262))
    portraitBox:SetScale(ps); portraitBox:ClearAllPoints(); portraitBox:SetPoint("TOP", idBox, "TOP", 0, -96 / ps)
    -- below the laurels, which grow with the ring
    if namePlate then
      namePlate:ClearAllPoints(); namePlate:SetPoint("TOP", portraitBox, "BOTTOM", 0, -40 * ps)
      namePlate:SetWidth(math.min(iw - 40, 260))
    else
      name:ClearAllPoints(); name:SetPoint("TOP", portraitBox, "BOTTOM", 0, -62 * ps)
      name:SetPoint("LEFT", idBox, "LEFT", 10, 0); name:SetPoint("RIGHT", idBox, "RIGHT", -10, 0)
    end
  end
  local function setRows(rows)
    relayout()
    local colW = recL[1]:GetParent():GetWidth() or 200
    for i = 1, #recL do
      local x = rows[i]
      local l, r = recL[i], recR[i]
      l:SetText(x and (GREY .. x[1] .. "|r") or "")
      l:SetWidth(math.min((l:GetStringWidth() or 60) + 2, colW * 0.55))
      r:SetText(x and x[2] or "")
      -- a shorter form when the full one doesn't fit
      if x and x[3] and (r:GetStringWidth() or 0) > colW - l:GetWidth() - 8 then r:SetText(x[3]) end
      -- 2.0.19 (Taylor: "I want to see the bonuses listed out in tooltip fashion when I hover"):
      -- a row can carry a tooltip (x.tip: a title and lines)
      recTip[i] = recTip[i] or (function()
        local b = CreateFrame("Frame", nil, l:GetParent())
        b:SetPoint("TOPLEFT", l, "TOPLEFT", -4, 3); b:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 4, -3)
        b:SetScript("OnEnter", function(self)
          local tp = self.tip
          if not (tp and GameTooltip) then return end
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(tp[1], 1, 0.82, 0.3)
          for j = 2, #tp do
            local ln = tp[j]
            if type(ln) == "table" then GameTooltip:AddDoubleLine(ln[1], ln[2], 1, 1, 1, 1, 1, 1)
            else GameTooltip:AddLine(ln, 0.85, 0.85, 0.85, true) end
          end
          GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        return b
      end)()
      recTip[i].tip = x and x.tip or nil
      if recTip[i].EnableMouse then recTip[i]:EnableMouse(recTip[i].tip and true or false) end
    end
  end
  local function setProfs(profs, mine)
    local list = {}
    for n, sk in pairs(profs or {}) do if not mine or (C.TradeSkill and C.TradeSkill(n)) then list[#list + 1] = { n, sk } end end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local half = ((profBox:GetWidth() or 560) - 48) / 2
    for i, pb in ipairs(profBars) do
      local x = list[i]
      local x0 = 12 + pb[4] * (half + 16)
      local y0 = -48 - pb[5] * 40
      pb[3]:ClearAllPoints(); pb[3]:SetPoint("TOPLEFT", x0, y0)
      pb[1]:ClearAllPoints(); pb[1]:SetPoint("TOPLEFT", x0 + 32, y0 - 2); pb[1]:SetWidth(half - 32)
      pb[2]:ClearAllPoints(); pb[2]:SetPoint("TOPLEFT", pb[1], "BOTTOMLEFT", 0, -3); pb[2]:SetWidth(half - 32)
      -- 2.0.19 (Taylor): hover a profession for what it has earned (your own profile only)
      pb.hover = pb.hover or (function()
        local h = CreateFrame("Frame", nil, profBox)
        h:SetScript("OnEnter", function(self)
          if not (self.prof and GameTooltip) then return end
          local PG = C.Progress
          local tot = PG and PG.ProfTotals and PG.ProfTotals() or {}
          local x2 = tot[self.prof]
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.prof, 1, 0.82, 0.3)
          if x2 then
            GameTooltip:AddDoubleLine("Earned, all time", C.Money(x2.total), 1, 1, 1, 1, 0.82, 0.3)
            GameTooltip:AddDoubleLine("This season", C.Money(x2.season), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddDoubleLine("Farms with it", tostring(x2.farms), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddDoubleLine("Best farm", C.Money(x2.best) .. (x2.bestLabel and ("  " .. x2.bestLabel) or ""), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddLine("What it gathered in your farms, at today's prices. Each farm's share is in its row on the Session tab (search the profession's name).", 0.7, 0.7, 0.7, true)
          else
            local gathering = { Skinning = true, Mining = true, Herbalism = true, Fishing = true, Lockpicking = true }
            GameTooltip:AddLine(gathering[self.prof] and "Nothing gathered in a farm yet." or "Kina counts what gathering brings in during your farms. Crafting isn't counted yet.", 0.85, 0.85, 0.85, true)
          end
          GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        return h
      end)()
      pb.hover:ClearAllPoints(); pb.hover:SetPoint("TOPLEFT", pb[3], "TOPLEFT", 0, 0); pb.hover:SetPoint("BOTTOMRIGHT", pb[2], "BOTTOMRIGHT", 0, 0)
      pb.hover.prof = (x and mine) and x[1] or nil
      if pb.hover.EnableMouse then pb.hover:EnableMouse(pb.hover.prof and true or false) end
      if x then
        pb[1]:SetText(string.format("%s  %s%d / 300|r", x[1], GREY, x[2])); pb[1]:Show(); pb[2]:Show(); pb[2]:Set(x[2] / 300, "")
        if C.Cos then pb[3]:SetTexture(C.Cos.ProfIcon(x[1])); pb[3]:Show() else pb[3]:Hide() end
      else pb[1]:Hide(); pb[2]:Hide(); pb[3]:Hide() end
    end
    if #list == 0 then profNone:SetText(ORANGE .. (mine and "None read yet: open your professions (skills) window once." or "None shared yet.") .. "|r"); profNone:Show() else profNone:Hide() end
  end
  local function makeCos()
    if cos or not C.Cos then return end
    cos = C.Cos.Portrait(portraitBox, portrait, { model = true }); C.Cos.Font(lvl, 13, ""); C.Cos.Font(name, 22, "OUTLINE"); C.Cos.Font(standT, 15, "")
    cos.plate:SetSize(PW * 0.66, PW * 0.33); C.Cos.Font(cos.num, math.floor(PW * 0.13), "THICKOUTLINE")
    cos.xpF = C.Cos.BarFrame(xpBar, "xp_bar"); cos.stF = C.Cos.BarFrame(stBar, "standing_bar")
    local pv = C.Cos.preview
    local function redo() if p.refresh then p.refresh() end end
    -- 2.0.15b (Taylor: "the try menu still has all the old tracks"): the three season tracks
    local PG = C.Progress
    local opts = { { "Ring: (my real rank)", { "ring", false } } }
    for i, rk in ipairs(C.Season.ranks) do
      if i == 1 or i == 3 or i == 5 or i == 7 or i == 10 then opts[#opts + 1] = { "Ring: rank " .. i .. " " .. rk.title, { "ring", PG.RING_ART[i] } } end
    end
    opts[#opts + 1] = { "Banner: (real)", { "banner", false } }
    for _, b in ipairs({ 1, 3, 4, 6, 8 }) do opts[#opts + 1] = { "Banner: level " .. b, { "banner", b } } end
    -- (2.0.19: no hoard art for now, so nothing to try)
    cos.try = C.Cos.Picker(idBox, "Try cosmetics", opts, function(v) pv[v[1]] = v[2] or nil; if v[1] == "ring" and C.Cos.UpdateGlows then C.Cos.UpdateGlows() end; redo() end)
    cos.try:SetPoint("TOPRIGHT", idBox, "TOPRIGHT", -8, -8)
    -- 2.5.43 (Taylor: "the pet / title / try tabs are overlapping the banner and look super low
    -- budget"): one Cosmetics button under your plates opens the cosmetics panel (Pets.lua)
    cos.cosBtn = CreateFrame("Button", nil, idBox, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(cos.cosBtn) end
    cos.cosBtn:SetSize(130, 22); cos.cosBtn:SetText("|cffffd24aCosmetics|r  |TInterface\\Buttons\\Arrow-Down-Up:12:12:0:-3|t")
    cos.cosBtn:SetFrameLevel((idBox:GetFrameLevel() or 1) + 20)
    cos.cosBtn:SetScript("OnClick", function(self) if C.Pets and C.Pets.OpenCosmetics then C.Pets.OpenCosmetics(self, redo) end end)
    cos.title, cos.petBtn = nil, nil
    do
      local ok, m = pcall(CreateFrame, "PlayerModel", nil, idBox)
      if ok and m then
        m:SetSize(120, 100); m:SetPoint("BOTTOM", idBox, "BOTTOM", 0, 6)
        m:SetFrameLevel((idBox:GetFrameLevel() or 1) + 5)
        m:Hide(); cos.pet = m
        m.facing, m.want, m.t = -0.35, -0.35, 0
        -- now and then it turns a little, the way a pet looks around
        m:SetScript("OnUpdate", function(self, el)
          self.t = self.t + (el or 0)
          if self.t > 6 + math.random() * 6 then self.t = 0; self.want = -0.35 + (math.random() - 0.5) * 1.2 end
          self.facing = self.facing + (self.want - self.facing) * math.min(1, (el or 0) * 1.5)
          if self.SetFacing then pcall(self.SetFacing, self, self.facing) end
        end)
        m:SetScript("OnShow", function(self) if self.npc then pcall(self.SetCreature, self, self.npc); if self.SetAnimation then pcall(self.SetAnimation, self, 0) end end end)
      end
    end
    cos.bars = CreateFrame("Frame", nil, prog); cos.bars:Hide() -- (1.0.5: the bar-frame preview is gone)
  end
  local function standingLine(stName, pts, vn, vbad)
    return C.Cos.StandingColor(stName) .. stName .. "|r" .. GREY .. "  " .. (pts or 0) .. " rep|r"
      .. ((vn or 0) > 0 and ("   |T" .. C.Vouch.UP_ICON .. ":16|t|cffffc54a" .. vn .. "|r") or "")
      .. ((vbad or 0) > 0 and ("  |T" .. C.Vouch.DOWN_ICON .. ":16|t" .. C.Vouch.RED .. vbad .. "|r") or "")
  end

  local function refreshThem(who)
    makeCos()
    back:Hide(); pb:Hide(); share:Hide(); h4:SetText("You and " .. who) -- (0.9.4: the tab's X closes it)
    if cos and cos.try then cos.try:Hide(); cos.bars:Hide(); if cos.cosBtn then cos.cosBtn:Hide() end; if cos.pet then cos.pet:Hide() end end
    local pr = C.Share and C.Share.ProfileOf and C.Share.ProfileOf(who)
    local ch = pr and pr.char
    -- their live portrait when they're in sight, else their class crest
    if C.Profile and C.Profile.SetPortrait then pcall(C.Profile.SetPortrait, portrait, who) end
    local stand = pr and pr.stand
    local sname, sat, snext = "Unproven", 0, 100
    if type(stand) == "number" and C.Rep then sname, sat, snext = C.Rep.StandingOf(stand) end
    local klv = pr and pr.kinaLv
    -- 2.0.5: their 2.0 numbers (this season's Kina level and Renown) when their Kina sends them
    local PG = C.Progress
    local sea = PG and pr and pr.season
    if not sea and C.Board then sea = C.Board.SeasonOf(who) end -- 2.0.20: known from the leaderboard
    -- 2.2.3 (Taylor: "this person's rank and title don't match"): numbers known only from
    -- the leaderboard have no pr.season, so RingOf gave nothing and the ring said I while
    -- the title said Prospector. The ring is the rank of the Renown shown, wherever it came from.
    if sea then klv = (sea.renown and (PG.Rank(sea.renown))) or PG.RingOf(pr) end
    if cos then C.Cos.UpdatePortrait(cos, C.Cos.TheirRing(pr, sname), (klv and klv > 0) and klv or 1, pr and pr.recruits); if not (klv and klv > 0) then cos.plate:Hide(); cos.num:Hide() else cos.plate:Show(); cos.num:Show() end
      if C.Cos.SetFounder then C.Cos.SetFounder(cos, pr and pr.dev) end
      if C.Cos.SetBond then C.Cos.SetBond(cos, C.Cos.BondFor(who)) end
      cos.xpF:Hide(); cos.stF:Hide() end
    name:SetText(C.FullName and C.FullName(who) or who)
    local cls = ch and ch.class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[ch.class] or ch.class)
    line:SetText(ch and string.format("Level %s %s", tostring(ch.level or "?"), cls or "") or (GREY .. "no Kina heard from them yet|r"))
    local b = C.Profile and C.Profile.Between(who) or {}
    standT:SetText((pr and stand and standingLine(sname, stand, b.got, b.gotBad) or (GREY .. "standing not shared yet|r"))
      )
    if C.Rules then
      C.Rules.Cover(portraitBox, type(stand) == "number" and stand <= (C.Rep.BLACKLIST or -1000))
      -- 2.0.12: measured against the newest build people can download, not this beta
      local newest = math.max((C.Share and C.Share.newestBuild) or 0, (not C.BETA) and (C.BUILD or 0) or 0)
      local old = pr and pr.ver and ((pr.build or 0) < newest)
      -- 2.1.10 (Taylor: "This dialogue box needs to say what version he's on")
      local newestV = (C.Rules.Newest and select(2, C.Rules.Newest())) or nil
      if not newestV or ((C.Share and C.Share.newestBuild) or 0) < (C.BUILD or 0) then newestV = C.version end
      C.Rules.Cover(p, old and true or false, string.format("THEIR KINA IS OUT OF DATE\n\n|cffffffffThey're on Kina %s. The newest is %s.\nThey need to update to keep earning Renown and Kina XP.|r",
        tostring(pr and pr.ver or "?"), tostring(newestV or "?")))
    end
    -- 2.0.15: their season on the card (banner, hoard, plates) and in the three tracks
    local SC = C.Showcase
    lvl:SetText((pr and pr.dev) and (C.Cos.FOUNDER or "Kina Founder") or "")
    if badgePlate then if pr and pr.dev then badgePlate:Show() else badgePlate:Hide() end end
    if sea then
      local rk, bl, hl = seasonRows(sea.renown, sea.gph or 0, sea.gold or 0)
      local _, cur = PG.Rank(sea.renown)
      standT:SetText((PG.QCOLOR[cur.q] or "") .. cur.title .. "|r")
      if SC then
        SC.Banner(idBox, bl, (sea.gph or 0) > 0 and ("BEST " .. C.Money(math.floor(sea.gph * 10000)) .. " AN HOUR") or "")
        SC.Hoard(idBox, portraitBox, 0) -- (2.0.19: no hoard art for now)
      end
      if cos then cos.plate:Show(); cos.num:Show() end
    else
      seasonRows(0, 0, 0)
      standT:SetText(GREY .. "on an older Kina|r")
      tracks[1].note:SetText(GREY .. "Their Kina is older than 2.0.5, so it doesn't share its season yet.|r")
      if SC then SC.Banner(idBox, 0); SC.Hoard(idBox, portraitBox, 0) end
    end
    if titlePlate then titlePlate:Show() end
    -- 2.0.19 (Taylor): the rank number plate is back on the ring (set above, with their rank)
    if cos and not sea then cos.plate:Hide(); cos.num:Hide() end
    -- 2.0.12 (Taylor: "his version is a little hard to see"): the version in white
    stNote:SetText(pr and pr.seen and ("|cffffffffKina " .. (pr.ver or "?") .. "|r" .. GREY .. "  ·  heard " .. math.floor((C.Now() - pr.seen) / 60) .. " min ago|r") or "")
    setProfs(ch and ch.profs or {}, false)
    local open = ((b.owe or 0) >= 1 and (ORANGE .. "you owe " .. C.Money(math.floor(b.owe)) .. "|r"))
      or ((b.owed or 0) >= 1 and (GOLD .. "they owe you " .. C.Money(math.floor(b.owed)) .. "|r")) or (GREEN .. "all settled|r")
    -- 2.1.14 (Taylor: "on their profile I want their characters listed"): every character
    -- Kina knows on their account, and their guild
    local Bd = C.Board
    local acct = Bd and Bd.AccountOf and Bd.AccountOf(who)
    local chars = Bd and Bd.CharsOfAccount and Bd.CharsOfAccount(acct, who) or {}
    local names, tipL = {}, {}
    for _, cx in ipairs(chars) do
      local c2 = cx.c and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cx.c]
      local nmC = (c2 and c2.colorStr and ("|c" .. c2.colorStr) or "|cffffffff") .. cx.n .. "|r"
      names[#names + 1] = nmC
      local cls2 = cx.c and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cx.c] or cx.c) or nil
      tipL[#tipL + 1] = nmC .. "  " .. GREY .. table.concat({ cx.l and ("level " .. cx.l) or nil, cls2,
        (cx.gu and cx.gu ~= "") and ("<" .. cx.gu .. ">") or nil }, " ") .. "|r"
    end
    local guild = Bd and Bd.GuildOfAccount and Bd.GuildOfAccount(chars)
    local whoLink = Bd and Bd.LinkOf and Bd.LinkOf(who)
    if whoLink and whoLink.gu ~= nil then guild = whoLink.gu ~= "" and whoLink.gu or nil end
    setRows({
      { "Characters", #names > 0 and table.concat(names, ", ") or (GREY .. "just this one so far|r"), #names .. " characters " .. GREY .. "(hover to see)|r",
        tip = { "Characters on their account", unpack(#tipL > 0 and tipL or { "Kina hasn't heard of others yet." }) } },
      { "Guild", guild and ("|cff9fe0a0<" .. guild .. ">|r") or (GREY .. "none known|r") },
      { "Farms together", tostring(b.farms or 0) .. ((b.hours or 0) > 0 and (GREY .. string.format("  (%.1f h)", b.hours) .. "|r") or "") },
      { "You commended", tostring(b.gave or 0) .. ((b.gaveBad or 0) > 0 and ("  " .. C.Vouch.RED .. b.gaveBad .. " bad|r") or "") },
      { "Commended you", tostring(b.got or 0) .. ((b.gotBad or 0) > 0 and ("  " .. C.Vouch.RED .. b.gotBad .. " bad|r") or "") },
      { "Partner bond", ((C.Pair and C.Pair.IsPartner(who)) and (GREEN .. "your partner, +" .. math.floor(C.Pair.Bonus(who) * 100 + 0.5) .. "%|r  ") or "")
        .. ((C.Rep.BondOf and C.Rep.BondOf(who) or 0) > 0 and (C.Rep.BondText(C.Rep.BondOf(who)) .. ", " .. math.floor(C.Rep.BondFrac(C.Rep.BondOf(who)) * 100) .. "% full") or (GREY .. "none yet|r")) },
      -- 1.0.5 (Taylor): their record and Kina high score (click either for more)
      { "Kina high score", C.Record and C.Record.HighScoreText(C.Record.Of(who)) or "",
        C.Record and (C.Record.HighScoreText(C.Record.Of(who)):match("^(.-/hr|r)")) or nil },
      { "Record", (C.Record and C.Record.Summary(C.Record.Of(who), who) or "") .. "  |cff78beff>|r" },
    })
    if C.Record then
      C.Record.Request(who)
      p.recClick = p.recClick or {}
      for k, idx in ipairs({ 9, 10 }) do
        local b = p.recClick[k]
        if not b then
          b = CreateFrame("Button", nil, recR[idx]:GetParent()); p.recClick[k] = b
          b:SetPoint("TOPLEFT", recL[idx], "TOPLEFT", -4, 4); b:SetPoint("BOTTOMRIGHT", recR[idx], "BOTTOMRIGHT", 4, -4)
          b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
          local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.8, 0.4, 0.08)
        end
        b:SetScript("OnClick", function() if idx == 9 then C.Profile.hsAnchor = b; C.Record.ShowHighScore(who) else C.Record.Show(who) end end)
        b:Show()
      end
    end
    -- 0.9.18: Kina Partner
    local P = C.Pair
    if P then
      local isP = P.IsPartner(who)
      local b = P.Bonus(who)
      pairT:SetText(isP and string.format("%sYour Kina Partner|r  |cff33ff66+%d%% XP and standing together|r", GOLD, math.floor(b * 100 + 0.5))
        or (GREY .. "Not your partner.|r"))
      local canAsk = C.InGroupName and C.InGroupName(who) and pr and pr.ver
      if isP or canAsk then
        pairB:SetText(isP and "End partnership" or "Partner up"); pairB:Show()
        pairB:SetScript("OnClick", function() if isP then P.End(who) else P.Ask(who) end; if p.refresh then p.refresh() end end)
        pairB:SetScript("OnEnter", function(self)
          if not GameTooltip then return end
          GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(isP and "End partnership" or "Partner up")
          GameTooltip:AddLine(isP and "Ends your Kina partnership. Your bond is kept if you partner up again."
            or "Asks them to be your Kina Partner: you share a bond crest that grows with the gold you farm together.", 1, 1, 1, true)
          GameTooltip:Show()
        end)
      else pairB:Hide() end
    end
    do
      wh:Show(); wh:SetScript("OnClick", function() if ChatFrame_SendTell then pcall(ChatFrame_SendTell, who) end end)
    end
  end

  p.refresh = function()
    -- 0.9.4: two separate pages: You (always me) and Profile (someone else, own tab)
    if them then local who = C.UI and C.UI.profileWho; if who then return refreshThem(who) end; return end
    back:Hide(); pb:Show(); share:Show(); h4:SetText("Your record"); pairB:Hide()
    pairT:SetText(C.Pair and C.Pair.Line() or "")
    wh:Hide()
    local me = C.YouProfile and C.YouProfile() or { name = UnitName("player"), level = UnitLevel("player"), class = "?", profs = {} }
    if C.Profile and C.Profile.ClearCrest then C.Profile.ClearCrest(portrait) end
    if not (C.Cos and C.Cos.ShowModel and C.Cos.ShowModel(portrait, "player")) then
      if SetPortraitTexture then pcall(SetPortraitTexture, portrait, "player") end
    end
    name:SetText(C.FullName and C.FullName(nil) or me.name or "You")
    line:SetText(string.format("Level %s %s", tostring(me.level or "?"), me.className or "?"))
    local m = C.Rep and C.Rep.Mine() or { level = 1, xp = 0, ok = true }
    -- 1.1.0: Kina level, Renown and the gold plate come from the season (Progress.lua)
    local PG = C.Progress
    local st = PG.State()
    -- 2.0.14: the ring number is your Renown rank; no separate Kina level
    m.level = (PG.Rank(st.renown))
    lvl:SetText(C.Cos.IsFounder(nil) and (C.Cos.FOUNDER or "Kina Founder") or "")
    if badgePlate then if C.Cos.IsFounder(nil) then badgePlate:Show() else badgePlate:Hide() end end
    if C.Cos then
      makeCos()
      -- 0.9.20: the Try previews only when unlocked (admin password in Settings)
      if cos.try then if C.Unlocked() then cos.try:Show() else cos.try:Hide(); cos.bars:Hide() end end
      if cos.cosBtn then
        cos.cosBtn:ClearAllPoints()
        local under = (badgePlate and badgePlate:IsShown() and badgePlate) or titlePlate or lvl
        -- 2.5.44 (Taylor: "They need to be bottom left on that profile box in the corner")
        cos.cosBtn:SetPoint("BOTTOMLEFT", idBox, "BOTTOMLEFT", 10, 10)
        cos.cosBtn:Show()
        C.ui = C.ui or {}; C.ui.cosmeticsButton = cos.cosBtn -- (the tour points at it)
        if cos.try then cos.try:ClearAllPoints(); cos.try:SetPoint("BOTTOMLEFT", cos.cosBtn, "TOPLEFT", 0, 4) end
      end
      if cos.pet then
        local npc = C.Pets and C.Pets.Shown and C.Pets.Shown()
        if npc then
          if cos.pet.npc ~= npc then cos.pet.npc = npc; pcall(cos.pet.SetCreature, cos.pet, npc); if cos.pet.SetAnimation then pcall(cos.pet.SetAnimation, cos.pet, 0) end end
          cos.pet:Show()
        else cos.pet:Hide() end
      end
      local pv = C.Cos.preview
      local rec0 = C.YouRecord and C.YouRecord() or {}
      local starter = (rec0.farms or 0) == 0 or ((rec0.farms or 0) == 1 and ((rec0.oweNow or 0) >= 1 or (rec0.owedNow or 0) >= 1))
      local recruits = C.Mentor and C.Mentor.Count() or 0
      if pv.badge == "leaf" then starter = true elseif pv.badge == "none" then starter = false
      elseif type(pv.badge) == "number" then starter, recruits = false, pv.badge end
      local rankNow = PG.Rank(st.renown)
      -- 2.5.44: a Scarlet ring you've earned and chosen (Cosmetics)
      local myRing = C.db.ring and C.Skin and C.Skin.Earned and C.Skin.Earned(C.db.ring) and (C.db.ring == "rose" and "ScarletRose" or "ScarletObsession") or nil
      C.Cos.UpdatePortrait(cos, pv.ring or myRing or PG.RING_ART[rankNow], pv.level or rankNow, recruits, starter)
      -- 2.5.43 (Taylor: "The mentor star is overlapping the BEST gold stat"): on your page the
      -- star is pinned to the ring's upper right, clear of the banner's words
      if cos.badge and cos.ring then cos.badge:ClearAllPoints(); cos.badge:SetPoint("CENTER", cos.ring, "TOPRIGHT", -(cos.W or 200) * 0.16, -(cos.W or 200) * 0.16) end
      cos.plate:Show(); cos.num:Show() -- 2.0.19 (Taylor: "I want the number plate back on the frame")
      if C.Cos.SetFounder then C.Cos.SetFounder(cos, C.Cos.IsFounder(nil)) end
      local stName = pv.ring or m.standing or "Unproven"
      local vn, _, vbad = 0, nil, 0
      if C.Vouch then vn, _, vbad = C.Vouch.Counts() end
      local _, curR = PG.Rank(st.renown)
      local chosen = C.ChosenTitle and C.ChosenTitle()
      standT:SetText(chosen and ("|cffff6a3c" .. chosen .. "|r") or ((PG.QCOLOR[curR.q] or "") .. curR.title .. "|r"))
      -- 2.5.43 (Taylor: "The title doesn't fit the frame"): the plate grows to fit
      if titlePlate and standT.GetUnboundedStringWidth then
        local w = (standT:GetUnboundedStringWidth() or 0) + 56
        titlePlate:SetWidth(math.max(200, math.min((idBox:GetWidth() or 340) - 24, w)))
      elseif titlePlate and standT.GetStringWidth then
        titlePlate:SetWidth(math.max(200, math.min((idBox:GetWidth() or 340) - 24, (standT:GetStringWidth() or 0) + 56)))
      end
      plate:Hide(); plate.what:Hide() -- (the gold plate: the banner and hoard show it now)
      cos.xpF:Hide(); cos.stF:Hide() -- (1.0.5, Taylor: no frames on the level / standing bars)
    end
    share:SetText(""); share:Hide() -- 2.0.19 (Taylor): not on this screen (it's in Settings)
    local R = C.Rep
    local function n(v) v = math.floor(v + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v) end
    -- 2.0.15: the three season tracks, and the card art they drive
    local _, bl, hl = seasonRows(st.renown, PG.BestGph(), st.gold)
    stNote:SetText("")
    if C.Showcase then
      local g = PG.BestGph()
      local pv2 = C.Cos and C.Cos.preview or {}
      C.Showcase.Banner(idBox, pv2.banner or bl, g > 0 and ("BEST " .. C.Money(math.floor(g * 10000)) .. " AN HOUR") or (pv2.banner and "PREVIEW" or ""))
      C.Showcase.Hoard(idBox, portraitBox, 0) -- 2.0.19 (Taylor): no hoard art until the new art is in
    end
    setProfs(me.profs, true)
    if C.Rules then
      C.Rules.Cover(portraitBox, m.black and true or false)
      C.Rules.Cover(p, (m.frozen and not C.session) and true or false, "ADDON OUT OF DATE\n\n|cffffffffYour Renown and Kina XP are saved. Update Kina and they're added right away.|r")
    end
    local mult = nil and m.mult and m.mult ~= 1 and (m.mult < 1 and (ORANGE .. "gains x" .. m.mult .. "|r") or (GREEN .. "gains x" .. m.mult .. " until " .. (m.recoverTo or m.best or 0) .. "|r")) or nil
    local r = C.YouRecord and C.YouRecord() or {}
    local vn2 = C.Vouch and select(1, C.Vouch.Counts()) or 0
    local k = st.streak or {}
    local streakB = PG.StreakBonus(st)
    -- 2.0.19 (Taylor): hours are real farm time (15+ minute farms, clock minus pauses); one
    -- gold per hour (your share, best farm this season); the bonuses itemized on hover
    local hAll, hGrp, hSolo = PG.Hours(0)
    local hSea = PG.Hours(PG.SeasonStart())
    local bg, be = PG.BestGph()
    local B = C.Season.bonus
    local function pc(v) return "+" .. math.floor((v or 0) * 100 + 0.5) .. "%" end
    local tl, tlOf = 0, 0
    for _, e in ipairs(PG.Tracks(st)) do tl, tlOf = tl + (e.level or 0), tlOf + (e.of or 0) end
    local partnerB = 0
    if C.Pair and C.Pair.Partner and C.Pair.Partner() then local ok, b = pcall(C.Pair.Bonus, C.Pair.Partner()); partnerB = ok and tonumber(b) or 0 end
    local bonusTip = { "Bonus now: " .. pc(PG.BonusNow(st)),
      { "Streak (" .. (k.days or 0) .. " days" .. (k.half and ", half" or "") .. ")", pc(streakB) },
      { "Track levels (" .. tl .. " x " .. pc(B.trackLevel) .. ")", pc(B.trackLevel * tl) },
      " ",
      "Added during a farm:",
      { "Party: each other Kina", pc(B.partyEach) .. " (up to " .. pc(B.partyMax) .. ")" },
      { "Campfire (Camp Benefits on you)", "up to " .. pc(B.campfire) },
      { "Kina Partner in the farm", partnerB > 0 and pc(partnerB) or "+10% to +20%" },
      { "Each commendation for that farm", pc(B.commend) },
      " ",
      "All of these add up and multiply the Renown a farm earns." }
    local hsr = C.Record and C.Record.Of(UnitName("player"))
    local hsT = C.Record and C.Record.HighScoreText(hsr) or ""
    setRows({
      { "Hours farmed", string.format("%.1f h", hAll) .. GREY .. string.format("  (%.1f h this season)", hSea) .. "|r", string.format("%.1f h", hAll),
        tip = { "Hours farmed", "Every farm of 15 minutes or more that Kina logged, clock time minus pauses.",
          { "All time", string.format("%.1f h", hAll) }, { "This season", string.format("%.1f h", hSea) },
          { "In a group", string.format("%.1f h", hGrp) }, { "Solo", string.format("%.1f h", hSolo) } } },
      { "Gold farmed", GOLD .. PG.ShortGold(st.gold) .. "|r" .. GREY .. "  (whole group's loot)|r", GOLD .. PG.ShortGold(st.gold) .. "|r" },
      { "Gold per hour", GOLD .. C.Money(math.floor(bg * 10000)) .. "/hr|r" .. GREY .. "  (your share, best farm)|r", GOLD .. C.Money(math.floor(bg * 10000)) .. "/hr|r",
        tip = be and { "Gold per hour", "Your own share (what you looted and were paid) per hour, on your best farm of 15+ minutes this season. This is the banner's number.",
          { be.label or "farm", date and date("%b %d", be.t) or "" } } or nil },
      { "Best farm", PG.ShortGold((st.best.farm or 0) / 10000) },
      { "Streak", (k.days and k.days > 0 and streakB > 0) and (string.format("%d days  ", k.days) .. GREEN .. "+" .. math.floor(streakB * 100 + 0.5) .. "%|r" .. (k.half and (ORANGE .. " (half)|r") or "")) or (GREY .. "farm today to start one|r"),
        tip = { "Streak", "Days in a row with a farm. +2% a day, up to +20%. Miss a day: half. Miss two: it starts over. It carries into every new season." } },
      { "Bonus now", GREEN .. pc(PG.BonusNow(st)) .. "|r" .. GREY .. "  (hover for the list)|r", GREEN .. pc(PG.BonusNow(st)) .. "|r", tip = bonusTip },
      { "Track levels", tl .. " / " .. tlOf .. GREY .. "  (+1% each)|r" .. (PG.Complete(st) and ("  " .. GOLD .. C.Season.masterTitle .. "|r") or ""), tl .. " / " .. tlOf,
        tip = { "Track levels", "Every level of every track this season adds +1% to the Renown you earn. All of them: the title " .. C.Season.masterTitle .. "." } },
      { "Commendations", tostring(vn2 or 0) },
      { "Installs shared", tostring(C.Mentor and C.Mentor.Count() or 0) },
      { "Kina high score", hsT .. "  |cff78beff>|r", (hsT:match("^(.-/hr|r)") or "") .. " |cff78beff>|r" },
      { "Farmed with", r.partners or (GREY .. "nobody yet|r") },
      { "Kina Partner", C.Pair and C.Pair.Short() or (GREY .. "none yet|r") },
      { "Pets", (function() local PT = C.Pets; if not PT then return "" end; local h, a = PT.Count(); local g = PT.GameCount and PT.GameCount() or 0
          return string.format("%d of %d%s  ·  level %d", h, a, g > h and (GREY .. " (" .. g .. " in all)|r") or "", PT.Level()) end)(),
        tip = { "Pets", "Pets your account has learned that Kina knows (they count for the Pets track), and every pet you have in all. You > Pets." } },
      { "Season", (C.Season and C.Season.name or "") .. GREY .. "  (resets track bonuses)|r", C.Season and C.Season.name or "" },
      { "Net worth", C.NetWorth and (GOLD .. PG.ShortGold(C.NetWorth.Total() / 10000) .. "|r" .. GREY .. "  " .. C.NetWorth.Breakdown(PG.ShortGold) .. "|r") or "",
        C.NetWorth and (GOLD .. PG.ShortGold(C.NetWorth.Total() / 10000) .. "|r") or "" },
    })
    -- 1.0.5: your high score opens that farm
    if C.Record and not p.hsMine then
      local b = CreateFrame("Button", nil, recR[10]:GetParent()); p.hsMine = b
      b:SetPoint("TOPLEFT", recL[10], "TOPLEFT", -4, 4); b:SetPoint("BOTTOMRIGHT", recR[10], "BOTTOMRIGHT", 4, -4)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.8, 0.4, 0.08)
      b:SetScript("OnClick", function() C.Record.ShowHighScore(UnitName("player")) end)
    end
  end
end

builders.you = function(p) return youPage(p, false) end
builders.them = function(p) return youPage(p, true) end

------------------------------------------------------------------ Debts: people on the left, one card on the right
builders.debts = function(p)
  -- 1.2.3: keep the page live (due dates, payments and answers arriving while it's open)
  local tick = 0
  C.GuardScript(p, "OnUpdate", "Sheets:375", function(_, el)
    tick = tick + el; if tick < 2 then return end; tick = 0
    if InCombatLockdown and InCombatLockdown() then return end
    if p.refresh then pcall(p.refresh) end
  end)
  local left = box(p); left:SetPoint("TOPLEFT", 0, 0); left:SetPoint("BOTTOMLEFT", 0, 0); left:SetWidth(250)
  local lh = heading(left, "People"); lh:SetPoint("TOPLEFT", 16, -14)
  local people = {}
  for i = 1, 9 do
    local b = CreateFrame("Button", nil, left)
    b:SetPoint("TOPLEFT", 10, -46 - (i - 1) * 40); b:SetSize(230, 36)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.07)
    b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); b.sel:SetColorTexture(0.94, 0.57, 0.03, 0.16); b.sel:Hide()
    b.name = text(b, "GameFontNormal"); b.name:SetPoint("TOPLEFT", 8, -3); b.name:SetWidth(214)
    b.sub = text(b, "GameFontHighlightSmall"); b.sub:SetPoint("TOPLEFT", 8, -20); b.sub:SetWidth(214)
    b:SetScript("OnClick", function(self) p.selected = self.who; p.refresh() end)
    people[i] = b
  end
  local empty = text(left, "GameFontHighlightSmall"); empty:SetPoint("TOPLEFT", 16, -50); empty:SetWidth(220)
  if empty.SetWordWrap then empty:SetWordWrap(true) end

  local card = box(p); card:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0); card:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
  -- 1.4.0: their profile: portrait in a ring, level, class, professions, Kina level
  local cPortF = CreateFrame("Frame", nil, card); cPortF:SetSize(40, 40); cPortF:SetPoint("TOPLEFT", 16, -10)
  local cPort = cPortF:CreateTexture(nil, "ARTWORK"); cPort:SetAllPoints()
  local cRing = cPortF:CreateTexture(nil, "OVERLAY"); cRing:SetPoint("CENTER"); cRing:SetSize(52, 52)
  if cPort.SetMask then pcall(cPort.SetMask, cPort, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  local cName = text(card, "GameFontNormalLarge"); cName:SetPoint("TOPLEFT", 66, -14)
  local cPick
  if C.Cos and C.Cos.Picker and not C.PUBLIC then -- (0.9.8: no Try on the Debts page)
    local opts = { { "(their real standing)", false } }
    for _, st in ipairs({ "Unproven", "Vouched", "Reliable", "Trusted", "Honored", "Revered", "Exalted" }) do opts[#opts + 1] = { st, st } end
    cPick = C.Cos.Picker(card, "Their ring", opts, function(v) C.Cos.preview.theirRing = v or nil; if p.refresh then p.refresh() end end)
    cPick:SetPoint("TOPRIGHT", card, "TOPRIGHT", -18, -36)
  end
  local cSub = text(card, "GameFontHighlightSmall"); cSub:SetPoint("TOPLEFT", cName, "BOTTOMLEFT", 0, -4)
  local cBal = text(card, "GameFontHighlight", "RIGHT"); cBal:SetPoint("TOPRIGHT", -18, -16); cBal:SetWidth(300)
  local lines = {}
  local B = C.UIButton
  for i = 1, 6 do
    local l = CreateFrame("Frame", nil, card)
    l:SetPoint("TOPLEFT", 14, -62 - (i - 1) * 62); l:SetPoint("RIGHT", card, "RIGHT", -14, 0); l:SetHeight(56)
    local sep = l:CreateTexture(nil, "BACKGROUND"); sep:SetPoint("BOTTOMLEFT", 0, 0); sep:SetPoint("BOTTOMRIGHT", 0, 0); sep:SetHeight(1); sep:SetColorTexture(0.94, 0.57, 0.03, 0.25)
    l.what = text(l, "GameFontHighlight"); l.what:SetPoint("TOPLEFT", 4, -4); l.what:SetWidth(380)
    l.status = text(l, "GameFontHighlightSmall"); l.status:SetPoint("TOPLEFT", l.what, "BOTTOMLEFT", 0, -4); l.status:SetWidth(380)
    l.amt = text(l, "GameFontNormal", "RIGHT"); l.amt:SetPoint("TOPRIGHT", -4, -4); l.amt:SetWidth(140)
    l.btns = {}
    for k = 1, 3 do
      local b = B(l, "", 120, function(self) if self.act then self.act() end end)
      b:SetHeight(24)
      l.btns[k] = b
    end
    -- buttons right to left along the bottom of the line
    l.btns[1]:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", -2, 6)
    l.btns[2]:SetPoint("RIGHT", l.btns[1], "LEFT", -6, 0)
    l.btns[3]:SetPoint("RIGHT", l.btns[2], "LEFT", -6, 0)
    lines[i] = l
  end
  local note = text(card, "GameFontHighlightSmall"); note:SetPoint("BOTTOMLEFT", 18, 14); note:SetPoint("RIGHT", card, "RIGHT", -18, 0)
  if note.SetWordWrap then note:SetWordWrap(true) end

  local function setBtn(b, label, act, width)
    if not label then b:Hide(); b.act = nil; return end
    b:SetText(label); b.act = act; b:SetWidth(width or 120); b:Show()
  end

  p.refresh = function()
    -- every open debt, grouped by person
    local byWho, order = {}, {}
    for _, d in ipairs(C.Debts()) do
      local lap = d.s and d.s.split and d.s.split.lapsed and d.s.split.lapsed[d.key]
      if lap then d = nil end -- (1.5.4: lapsed debts live in Collections)
      if d then
      local who = C.Books.Name(d.who)
      if not byWho[who] then byWho[who] = { who = who, debts = {}, owe = 0, owed = 0 }; order[#order + 1] = who end
      local x = byWho[who]
      x.debts[#x.debts + 1] = d
      if d.dir == "owe" then x.owe = x.owe + d.amt else x.owed = x.owed + d.amt end
      end
    end
    table.sort(order)
    do
      local kept = {}
      for _, who in ipairs(order) do
        local x, farms = byWho[who], {}
        for _, d in ipairs(x.debts) do farms[#farms + 1] = d.s and d.s.label or "" end
        if hit(who, table.concat(farms, " ")) then kept[#kept + 1] = who end
      end
      order = kept
    end
    if C.debtsWant then
      for k in pairs(byWho) do if tostring(k):lower():match("^[^%-]+") == tostring(C.debtsWant):lower():match("^[^%-]+") then p.selected = k end end
      C.debtsWant = nil
    end
    if not (p.selected and byWho[p.selected]) then p.selected = order[1] end
    for i, b in ipairs(people) do
      local x = byWho[order[i] or ""]
      if x then
        b.who = x.who
        b.name:SetText(x.who)
        local parts = {}
        if x.owe >= 1 then parts[#parts + 1] = ORANGE .. "you owe " .. C.Money(math.floor(x.owe)) .. "|r" end
        if x.owed >= 1 then parts[#parts + 1] = GOLD .. "owes you " .. C.Money(math.floor(x.owed)) .. "|r" end
        b.sub:SetText(table.concat(parts, "  "))
        if x.who == p.selected then b.sel:Show() else b.sel:Hide() end
        b:Show()
      else b:Hide() end
    end
    if #order == 0 and searching() then
      empty:SetText(GREY .. "No open debt matches \"" .. searching() .. "\".|r")
    elseif #order == 0 then
      empty:SetText(GREEN .. "Nothing open.|r\n\nWhen a shared farm's split leaves someone owing, they show up here with Pay, Ask, more time and Forgive.")
      empty:Show()
    else empty:Hide() end

    local x = byWho[p.selected or ""]
    if not x then
      cName:SetText(""); cSub:SetText(""); cBal:SetText("")
      for _, l in ipairs(lines) do l:Hide() end
      note:SetText(GREY .. "Debts from shared farms, with the person you owe or who owes you. Paying, asking for more time and forgiving all close on both sides.|r")
      return
    end
    cName:SetText(x.who)
    local rep = C.Rep and C.Rep.Of and C.Rep.Of(x.who)
    local ch = C.Share and C.Share.CharOf and C.Share.CharOf(x.who)
    local bits = {}
    if ch then
      bits[#bits + 1] = "Level " .. tostring(ch.level or "?") .. " " .. tostring(ch.class or ""):lower():gsub("^%l", string.upper)
      local pl = {}
      for pn, sk in pairs(ch.profs or {}) do pl[#pl + 1] = pn .. " " .. sk end
      table.sort(pl)
      if #pl > 0 then bits[#bits + 1] = table.concat(pl, ", ") end
    end
    bits[#bits + 1] = (rep and rep.lv and rep.lv > 0) and ("Kina " .. C.Rep.Roman(rep.lv) .. " (unverified)") or "Kina level unknown"
    cSub:SetText(GREY .. table.concat(bits, "  ·  ") .. "|r")
    cPort:SetTexture(nil)
    local unit
    for _, u in ipairs({ "party1", "party2", "party3", "party4", "target" }) do
      if UnitName and UnitExists and UnitExists(u) and (UnitName(u) or ""):lower() == tostring(x.who):lower():match("^[^%-]+") then unit = u end
    end
    if C.Profile and C.Profile.SetPortrait then C.Profile.SetPortrait(cPort, x.who)
    elseif unit and SetPortraitTexture then pcall(SetPortraitTexture, cPort, unit) else cPort:SetColorTexture(0.1, 0.1, 0.1, 1) end
    local theirPts = C.Share and C.Share.StandingOf and C.Share.StandingOf(x.who)
    local theirSt = theirPts and C.Rep.StandingOf(theirPts) or "Unproven"
    if theirPts then cSub:SetText(cSub:GetText() .. GREY .. "  ·  " .. theirSt .. " (" .. theirPts .. ", unverified)|r") end
    if C.Cos then cRing:SetTexture(C.Cos.RingFor(C.Cos.preview.theirRing or theirSt)) end
    local net = x.owed - x.owe
    cBal:SetText(net >= 1 and (GOLD .. x.who .. " owes you " .. C.Money(math.floor(net)) .. "|r") or (net <= -1 and (ORANGE .. "You owe " .. x.who .. " " .. C.Money(math.floor(-net)) .. "|r") or ""))
    for i, l in ipairs(lines) do
      local d = x.debts[i]
      if d then
        local farm = (d.farm or "farm") .. (d.t and (GREY .. "  " .. date("%m/%d", d.t) .. "|r") or "")
        l.what:SetText((d.dir == "owe" and "You owe for " or "Owed to you for ") .. farm)
        local sp = d.s and d.s.split or {}
        local st = d.topup and (GREY .. "an auction sale paid more than the split counted|r") or (C.DueText and C.DueText(d) or "")
        if d.dir == "owe" and sp.plea and sp.plea[d.key] then st = st .. GREY .. "   (you asked for more time)|r" end
        if d.dir == "owed" and sp.pleaFrom and sp.pleaFrom[d.key] then st = st .. GOLD .. "   asks for more time|r" end
        l.status:SetText(st)
        l.amt:SetText((d.dir == "owe" and ORANGE or GOLD) .. C.Money(math.floor(d.amt)) .. "|r")
        if d.dir == "owe" then
          setBtn(l.btns[1], "Pay " .. C.Money(math.floor(d.amt)), function()
            if C.PayStart then C.PayStart({ to = d.who, amt = math.floor(d.amt), s = d.s }) end end, 150)
          setBtn(l.btns[2], (not d.topup and not (sp.plea and sp.plea[d.key])) and "Ask for more time" or nil, function() C.AskForTime(d); p.refresh() end, 150)
          -- 1.0.2b: "it was already paid / forgiven": ask them to clear it
          setBtn(l.btns[3], (not d.topup) and "Dispute" or nil, function() C.AskDispute(d); p.refresh() end, 100)
        else
          setBtn(l.btns[1], "Forgive", function()
            if C.Dialogs and StaticPopup_Show then
              C.Dialogs["KINA_FORGIVE"] = C.Dialogs["KINA_FORGIVE"] or {
                text = "Forgive %s?\n\nThe debt closes for both of you and can't be reopened.",
                button1 = "Forgive", button2 = "Cancel", timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
                OnAccept = function(_, y) if y and C.Forgive then C.Forgive(y) end end }
              C.ShowPopup("KINA_FORGIVE", x.who .. " the " .. C.Money(math.floor(d.amt)), nil, d)
            else C.Forgive(d) end
          end, 100)
          setBtn(l.btns[2], (sp.pleaFrom and sp.pleaFrom[d.key]) and ("Give " .. C.EXTEND_HOURS .. " more hours") or nil, function() C.ExtendDebt(d); p.refresh() end, 150)
          setBtn(l.btns[3], "Ask to pay", function()
            if C.RequestSettle then C.RequestSettle({ from = d.who, amt = math.floor(d.amt), s = d.s }) end end, 110)
        end
        l:Show()
      else l:Hide() end
    end
    note:SetText(GREY .. "Pay opens a trade (stand next to them) and puts the money in; at a mailbox Kina can also pay by mail. Both Kinas confirm every payment.|r")
  end
end

------------------------------------------------------------------ You > Commendations and You > Farm stats (1.5.2)
-- Taylor: "which vouches I got and how many, who vouched for me (click a name to see what
-- they gave me), a top 5 of who vouched for me most, and top 5 farm stats: which of my
-- characters farmed and who with, with time". Two pages beside the overview, each a few
-- clean boxes; everything is worked out from the event log and the farm history.
local RED = "|cffff4030"
local function first(n) return n and (tostring(n):match("^([^%-]+)") or tostring(n)) or "?" end
local function hrs(secs)
  secs = secs or 0
  if secs < 3600 then return string.format("%d min", math.floor(secs / 60 + 0.5)) end
  return string.format("%.1f h", secs / 3600)
end
local function icon(bad, size) return "|T" .. (bad and C.Vouch.DOWN_ICON or C.Vouch.UP_ICON) .. ":" .. (size or 14) .. "|t" end
local function dateOf(t) return (date and date("%b %d", t)) or "" end

-- every commendation in the log (the log is kept for good; the vouch list is pruned)
function C.VouchStats()
  local st = { got = 0, gotBad = 0, gave = 0, gaveBad = 0, byKind = {}, from = {}, list = {} }
  local lines = C.db and C.db.log and C.db.log.lines or {}
  local isBad = C.Vouch and C.Vouch.IsBad or function() return false end
  for _, line in ipairs(lines) do
    local e = line.e or ""
    if e:find("|vouch|", 1, true) then
      local f = {}
      for v in (e .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
      local t, k = tonumber(f[1]) or 0, tonumber(f[5]) or 1
      if f[3] == "got" then
        local who = first(f[4])
        local bad = isBad(k)
        if bad then st.gotBad = st.gotBad + 1 else st.got = st.got + 1 end
        st.byKind[k] = (st.byKind[k] or 0) + 1
        local p = st.from[who]
        if not p then p = { who = who, good = 0, bad = 0, items = {} }; st.from[who] = p; st.list[#st.list + 1] = p end
        if bad then p.bad = p.bad + 1 else p.good = p.good + 1 end
        table.insert(p.items, 1, { t = t, kind = k, rep = tonumber(f[7]) or 0 })
        p.last = math.max(p.last or 0, t)
      elseif f[3] == "gave" then
        if isBad(k) then st.gaveBad = st.gaveBad + 1 else st.gave = st.gave + 1 end
      end
    end
  end
  table.sort(st.list, function(a, b)
    if a.good ~= b.good then return a.good > b.good end
    return (a.last or 0) > (b.last or 0)
  end)
  return st
end

-- farm totals per character of mine and per partner
function C.FarmStats()
  local chars, partners, cl, pl = {}, {}, {}, {}
  local tot = { farms = 0, secs = 0, share = 0 }
  local gains = C.Rep and C.Rep.History and C.Rep.History() or {}
  local bySid = {}
  for _, s in ipairs(C.db and C.db.sessions or {}) do
    if type(s) == "table" and s.start and s.stop then
      local secs = (s.result and s.result.secs) or math.max(0, s.stop - s.start - (s.pausedSecs or 0))
      local share = 0
      local ok, fr = pcall(C.Books.Farm, s, gains, bySid)
      if ok and fr then share = fr.share or 0 end
      if share <= 0 and not s.sync and s.result then share = s.result.total or 0 end
      -- which of my characters: recorded since 1.5.2, else the one of mine in the split
      local mine = s.char and first(s.char)
      local inc = s.split and s.split.incomes or {}
      if not mine then for n in pairs(inc) do if C.IsMyChar and C.IsMyChar(n) then mine = first(n) end end end
      mine = mine or "(not recorded)"
      local c = chars[mine]
      if not c then c = { who = mine, farms = 0, secs = 0, share = 0, class = s.class }; chars[mine] = c; cl[#cl + 1] = c end
      c.farms, c.secs, c.share = c.farms + 1, c.secs + secs, c.share + share
      c.class = c.class or s.class
      tot.farms, tot.secs, tot.share = tot.farms + 1, tot.secs + secs, tot.share + share
      for n in pairs(inc) do
        if not (C.IsMyChar and C.IsMyChar(n)) then
          local k = first(n)
          local p = partners[k]
          if not p then p = { who = k, farms = 0, secs = 0 }; partners[k] = p; pl[#pl + 1] = p end
          p.farms, p.secs = p.farms + 1, p.secs + secs
        end
      end
      if not tot.best or (s.result and (s.result.perHour or 0) > (tot.best.perHour or 0)) then
        if s.result and (s.result.perHour or 0) > 0 then tot.best = { label = s.label, perHour = s.result.perHour } end
      end
    end
  end
  table.sort(cl, function(a, b) return a.secs > b.secs end)
  table.sort(pl, function(a, b) return a.secs > b.secs end)
  return cl, pl, tot
end

-- a ranked row: rank, name, value on the right, and a thin bar under it
local function rankRow(parent, i, w, clickable)
  local r = CreateFrame(clickable and "Button" or "Frame", nil, parent)
  r:SetSize(w, 34)
  r.rank = text(r, "GameFontNormalLarge", "CENTER"); r.rank:SetPoint("LEFT", 0, 2); r.rank:SetWidth(22)
  if C.Cos then C.Cos.Font(r.rank, 15, "OUTLINE") end
  r.name = text(r, "GameFontHighlight"); r.name:SetPoint("TOPLEFT", 28, -3)
  r.val = text(r, "GameFontHighlight", "RIGHT"); r.val:SetPoint("TOPRIGHT", -4, -3)
  r.sub = text(r, "GameFontHighlightSmall", "RIGHT"); r.sub:SetPoint("TOPRIGHT", r.val, "BOTTOMRIGHT", 0, -2)
  local tray = r:CreateTexture(nil, "BACKGROUND"); tray:SetPoint("BOTTOMLEFT", 28, 3); tray:SetPoint("BOTTOMRIGHT", -4, 3); tray:SetHeight(3)
  tray:SetColorTexture(1, 1, 1, 0.06)
  r.fill = r:CreateTexture(nil, "ARTWORK"); r.fill:SetPoint("BOTTOMLEFT", 28, 3); r.fill:SetHeight(3); r.fill:SetColorTexture(1, 0.62, 0.06, 0.85)
  r.barW = w - 32
  if clickable then
    local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.67, 0.17, 0.08)
    r.sel = r:CreateTexture(nil, "BACKGROUND", nil, -1); r.sel:SetAllPoints(); r.sel:SetColorTexture(0.94, 0.57, 0.03, 0.16); r.sel:Hide()
  end
  function r:Bar(frac) if frac and frac > 0 then self.fill:Show(); self.fill:SetWidth(math.max(2, self.barW * math.min(1, frac))) else self.fill:Hide() end end
  return r
end
local RANK = { "|cffffc54a", "|cffd9d9d9", "|cffd08a4a", "|cff9d9d9d", "|cff9d9d9d" }

builders.youVouch = function(p)
  -- left: totals and every kind
  local L = box(p); L:SetPoint("TOPLEFT", 0, 0); L:SetPoint("BOTTOMLEFT", 0, 0); L:SetWidth(300)
  local h = heading(L, "Commendations received"); h:SetPoint("TOPLEFT", 16, -14)
  local big = text(L, "GameFontNormalHuge"); big:SetPoint("TOPLEFT", 16, -50)
  if C.Cos then C.Cos.Font(big, 26, "OUTLINE") end
  local bigSub = text(L, "GameFontHighlightSmall"); bigSub:SetPoint("TOPLEFT", 16, -104) -- (1.5.3: clear of the big icons)
  local kindRows = {}
  for i = 1, 8 do
    local y = -130 - (i - 1) * 26 - (i > 4 and 12 or 0)
    local l = text(L, "GameFontHighlight"); l:SetPoint("TOPLEFT", 16, y)
    local n = text(L, "GameFontHighlight", "RIGHT"); n:SetPoint("TOPRIGHT", -16, y)
    kindRows[i] = { l, n }
  end
  local gaveT = text(L, "GameFontHighlightSmall"); gaveT:SetPoint("BOTTOMLEFT", 16, 14); gaveT:SetPoint("RIGHT", L, "RIGHT", -16, 0)

  -- middle: top 5 who commended you (click one)
  local M = box(p); M:SetPoint("TOPLEFT", L, "TOPRIGHT", 12, 0); M:SetPoint("BOTTOMLEFT", L, "BOTTOMRIGHT", 12, 0); M:SetWidth(300)
  local h2 = heading(M, "Who commended you most", true); h2:SetPoint("TOPLEFT", 16, -14)
  local h2s = text(M, "GameFontHighlightSmall"); h2s:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -3); h2s:SetText(GREY .. "click a name to see what they gave you|r")
  local top = {}
  for i = 1, 5 do
    local r = rankRow(M, i, 10, true); r:SetPoint("TOPLEFT", 16, -56 - (i - 1) * 40); r:SetPoint("RIGHT", M, "RIGHT", -16, 0); top[i] = r
  end
  local more = text(M, "GameFontHighlightSmall"); more:SetPoint("BOTTOMLEFT", 16, 14)
  local empty = text(M, "GameFontHighlightSmall"); empty:SetPoint("TOPLEFT", 16, -60); empty:SetWidth(290)
  if empty.SetWordWrap then empty:SetWordWrap(true) end

  -- right: what the selected person gave you
  local R = box(p); R:SetPoint("TOPLEFT", M, "TOPRIGHT", 12, 0); R:SetPoint("BOTTOMRIGHT", 0, 0)
  local h3 = heading(R, "", true); h3:SetPoint("TOPLEFT", 16, -14)
  local h3s = text(R, "GameFontHighlightSmall"); h3s:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 0, -3)
  local prof = CreateFrame("Button", nil, R, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(prof) end; prof:SetSize(96, 20); prof:SetPoint("TOPRIGHT", -12, -10); prof:SetText("Profile")
  local items = {}
  for i = 1, 12 do
    local y = -56 - (i - 1) * 22
    local d = text(R, "GameFontHighlightSmall"); d:SetPoint("TOPLEFT", 16, y); d:SetWidth(52)
    local k = text(R, "GameFontHighlight"); k:SetPoint("TOPLEFT", 70, y + 1)
    local rp = text(R, "GameFontHighlightSmall", "RIGHT"); rp:SetPoint("TOPRIGHT", -16, y)
    k:SetPoint("RIGHT", rp, "LEFT", -6, 0)
    items[i] = { d, k, rp }
  end

  p.refresh = function()
    local st = C.VouchStats()
    local V = C.Vouch
    if searching() then
      local kept = {}
      for _, x in ipairs(st.list) do if hit(x.who) then kept[#kept + 1] = x end end
      st.list = kept
      if p.sel and not hit(p.sel) then p.sel = kept[1] and kept[1].who end
    end
    big:SetText(icon(false, 26) .. " |cffffc54a" .. st.got .. "|r     " .. icon(true, 26) .. " " .. RED .. st.gotBad .. "|r")
    bigSub:SetText(GREY .. "from " .. #st.list .. (#st.list == 1 and " player" or " players") .. "|r")
    for i = 1, 8 do
      local bad = V.IsBad(i)
      local n = st.byKind[i] or 0
      kindRows[i][1]:SetText(icon(bad) .. " " .. (bad and (RED .. V.KINDS[i] .. "|r") or V.KINDS[i]))
      kindRows[i][2]:SetText(n > 0 and ((bad and RED or GOLD) .. n .. "|r") or (GREY .. "0|r"))
    end
    gaveT:SetText(GREY .. "You've given " .. st.gave .. " " .. icon(false, 12) .. "  and  " .. st.gaveBad .. " " .. icon(true, 12) .. "|r")
    -- top 5
    local maxN = 1
    for _, x in ipairs(st.list) do maxN = math.max(maxN, x.good) end
    if not p.sel or not st.from[p.sel] then p.sel = st.list[1] and st.list[1].who end
    for i = 1, 5 do
      local r, x = top[i], st.list[i]
      if x then
        r:Show()
        r.barW = (r:GetWidth() or 268) - 32
        r.rank:SetText(RANK[i] .. i .. "|r"); r.name:SetText(x.who)
        r.val:SetText(GOLD .. x.good .. "|r " .. icon(false, 13) .. (x.bad > 0 and ("  " .. RED .. x.bad .. "|r " .. icon(true, 13)) or ""))
        r.sub:SetText(GREY .. "last " .. dateOf(x.last) .. "|r")
        r:Bar(x.good / maxN)
        if x.who == p.sel then r.sel:Show() else r.sel:Hide() end
        r:SetScript("OnClick", function() p.sel = x.who; p.refresh() end)
      else r:Hide() end
    end
    more:SetText(#st.list > 5 and (GREY .. "+" .. (#st.list - 5) .. " more players|r") or "")
    empty:SetText((#st.list == 0 and searching()) and (GREY .. "Nobody matches \"" .. searching() .. "\".|r") or #st.list == 0 and (GREY .. "No commendations yet. When a group farm ends, the people you farmed with can commend you.|r") or "")
    -- the selected person
    local x = p.sel and st.from[p.sel]
    if x then
      h3:SetText("From " .. x.who); h3s:SetText(GOLD .. x.good .. "|r " .. icon(false, 12) .. (x.bad > 0 and ("   " .. RED .. x.bad .. "|r " .. icon(true, 12)) or "") .. GREY .. "   newest first|r")
      prof:Show(); prof:SetScript("OnClick", function() if C.Profile then C.Profile.Show(x.who) end end)
    else h3:SetText("From ..."); h3s:SetText(""); prof:Hide() end
    for i = 1, 12 do
      local it = x and x.items[i]
      local row = items[i]
      if it then
        local bad = V.IsBad(it.kind)
        row[1]:SetText(GREY .. dateOf(it.t) .. "|r")
        row[2]:SetText(icon(bad) .. " " .. (bad and (RED .. (V.KINDS[it.kind] or "?") .. "|r") or (V.KINDS[it.kind] or "?")))
        row[3]:SetText(it.rep ~= 0 and ((it.rep > 0 and ("|cff4fc3f7+" .. it.rep) or (RED .. it.rep)) .. " rep|r") or "")
      else row[1]:SetText(""); row[2]:SetText(""); row[3]:SetText("") end
    end
  end
end

builders.youFarms = function(p)
  local S = box(p); S:SetPoint("TOPLEFT", 0, 0); S:SetPoint("TOPRIGHT", 0, 0); S:SetHeight(64)
  local sums = {}
  for i = 1, 4 do
    local v = text(S, "GameFontNormalLarge"); if C.Cos then C.Cos.Font(v, 18, "OUTLINE") end
    local l = text(S, "GameFontHighlightSmall")
    sums[i] = { v, l }
  end
  local L = box(p); L:SetPoint("TOPLEFT", S, "BOTTOMLEFT", 0, -12); L:SetPoint("BOTTOMLEFT", 0, 0); L:SetPoint("RIGHT", p, "CENTER", -6, 0)
  local hl = heading(L, "Your characters", true); hl:SetPoint("TOPLEFT", 16, -14)
  local hls = text(L, "GameFontHighlightSmall"); hls:SetPoint("TOPLEFT", hl, "BOTTOMLEFT", 0, -3); hls:SetText(GREY .. "by time farmed|r")
  local R = box(p); R:SetPoint("TOPLEFT", S, "BOTTOM", 6, -12); R:SetPoint("BOTTOMRIGHT", 0, 0)
  local hr = heading(R, "Farmed with most", true); hr:SetPoint("TOPLEFT", 16, -14)
  local hrs_ = text(R, "GameFontHighlightSmall"); hrs_:SetPoint("TOPLEFT", hr, "BOTTOMLEFT", 0, -3); hrs_:SetText(GREY .. "by time together  ·  click for their profile|r")
  local cRows, pRows = {}, {}
  for i = 1, 5 do
    local a = rankRow(L, i, 10, false); a:SetPoint("TOPLEFT", 16, -56 - (i - 1) * 44); a:SetPoint("RIGHT", L, "RIGHT", -16, 0); cRows[i] = a
    local b = rankRow(R, i, 10, true); b:SetPoint("TOPLEFT", 16, -56 - (i - 1) * 44); b:SetPoint("RIGHT", R, "RIGHT", -16, 0); pRows[i] = b
  end
  local note = text(L, "GameFontHighlightSmall"); note:SetPoint("BOTTOMLEFT", 16, 14); note:SetPoint("RIGHT", L, "RIGHT", -16, 0)
  local pnote = text(R, "GameFontHighlightSmall"); pnote:SetPoint("BOTTOMLEFT", 16, 14)
  p.refresh = function()
    local cl, pl, tot = C.FarmStats()
    if searching() then
      local function keep(l) local k = {}; for _, x in ipairs(l) do if hit(x.who, x.class) then k[#k + 1] = x end end; return k end
      cl, pl = keep(cl), keep(pl)
    end
    local w = (S:GetWidth() or 1000) - 32
    local vals = {
      { tostring(tot.farms), "farms" }, { hrs(tot.secs), "farmed" }, { money(tot.share), "your share" },
      { tot.best and (C.Money(math.floor(tot.best.perHour)) .. GREY .. "/h|r") or (GREY .. "-|r"), "best farm" .. (tot.best and tot.best.label and (": " .. tot.best.label) or "") },
    }
    for i, s in ipairs(sums) do
      s[1]:ClearAllPoints(); s[1]:SetPoint("TOPLEFT", 16 + (i - 1) * (w / 4), -12); s[1]:SetText(GOLD .. vals[i][1] .. "|r")
      s[2]:ClearAllPoints(); s[2]:SetPoint("TOPLEFT", s[1], "BOTTOMLEFT", 0, -4); s[2]:SetText(GREY .. vals[i][2] .. "|r"); s[2]:SetWidth(w / 4 - 12)
    end
    local function fill(rows, list, isChar)
      local maxS = 1
      for _, x in ipairs(list) do maxS = math.max(maxS, x.secs) end
      for i = 1, 5 do
        local r, x = rows[i], list[i]
        if x then
          r:Show()
          r.barW = (r:GetWidth() or 300) - 32
          r.rank:SetText(RANK[i] .. i .. "|r")
          local cc = isChar and x.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[x.class]
          r.name:SetText(cc and string.format("|cff%02x%02x%02x%s|r", math.floor(cc.r * 255), math.floor(cc.g * 255), math.floor(cc.b * 255), x.who) or x.who)
          r.val:SetText(hrs(x.secs))
          r.sub:SetText(GREY .. x.farms .. (x.farms == 1 and " farm" or " farms") .. (isChar and ("  ·  " .. money(x.share)) or "") .. "|r")
          r:Bar(x.secs / maxS)
          if not isChar then r:SetScript("OnClick", function() if C.Profile then C.Profile.Show(x.who) end end) end
        else r:Hide() end
      end
    end
    fill(cRows, cl, true); fill(pRows, pl, false)
    local unrec = false
    for _, c in ipairs(cl) do if c.who == "(not recorded)" then unrec = true end end
    note:SetText(unrec and (GREY .. "(not recorded): solo farms from before 1.5.2, when Kina didn't note the character.|r") or "")
    pnote:SetText(#pl == 0 and (GREY .. "No group farms yet.|r") or (#pl > 5 and (GREY .. "+" .. (#pl - 5) .. " more|r") or ""))
  end
end

------------------------------------------------------------------ Ledger > Collections (1.5.4)
-- Every debt that is no longer simply "open": lapsed (still payable / forgivable),
-- refused, forgiven, settled. Last 60 days, newest first. What you can still do:
-- pay a lapsed debt late (earns standing back), forgive a lapsed debt owed to you,
-- and open the farm.
function C.Collections()
  local me = (UnitName and UnitName("player") or ""):match("^[^%-]+")
  local out = {}
  for _, s in ipairs(C.db.sessions or {}) do
    if s.stop and C.Now() - s.stop > 60 * 86400 then break end
    local sp = s.split
    for _, t in ipairs(sp and sp.transfers or {}) do
      local mineFrom = (t.from or ""):match("^[^%-]+") == me or t.from == "you"
      local mineTo = (t.to or ""):match("^[^%-]+") == me or t.to == "you"
      if (mineFrom or mineTo) and (t.amt or 0) >= 1 then
        local who = mineFrom and t.to or t.from
        local key = who
        local map = mineFrom and sp.paid or sp.received
        local v = map and map[key]
        local rest = (v == true) and 0 or math.max(0, t.amt - (tonumber(v) or 0))
        local stamp
        if sp.forgiven and sp.forgiven[key] then stamp = "forgiven"
        elseif sp.lapsed and sp.lapsed[key] and rest >= 1 then stamp = "lapsed"
        elseif rest < 1 then stamp = "settled" end
        if stamp then
          out[#out + 1] = { stamp = stamp, dir = mineFrom and "owe" or "owed", who = who, amt = t.amt, rest = rest, s = s, key = key,
            farm = s.label or "farm", t = s.stop or s.start, refused = sp.refusedSeen and sp.refusedSeen[key] or (sp.offered and sp.offered[key]) }
        end
      end
    end
  end
  return out
end
builders.collections = function(p)
  local L = box(p); L:SetAllPoints(p)
  local filters, filter = {}, "all"
  local FL = { { "all", "All" }, { "lapsed", "Lapsed" }, { "forgiven", "Forgiven" }, { "settled", "Settled" } }
  for i, f in ipairs(FL) do
    local b = CreateFrame("Button", nil, L, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(b) end; b:SetSize(86, 22); b:SetText(f[2])
    b:SetPoint("TOPLEFT", 16 + (i - 1) * 92, -12)
    b:SetScript("OnClick", function() filter = f[1]; p.refresh() end)
    filters[i] = b
  end
  local STAMP = { lapsed = { "LAPSED", "|cffff4030" }, forgiven = { "FORGIVEN", "|cff9fd0ff" }, settled = { "SETTLED", "|cff7CFC00" } }
  local rows = {}
  for i = 1, 10 do
    local r = CreateFrame("Frame", nil, L); r:SetPoint("TOPLEFT", 14, -46 - (i - 1) * 44); r:SetPoint("RIGHT", L, "RIGHT", -14, 0); r:SetHeight(40)
    local sep = r:CreateTexture(nil, "BACKGROUND"); sep:SetPoint("BOTTOMLEFT"); sep:SetPoint("BOTTOMRIGHT"); sep:SetHeight(1); sep:SetColorTexture(0.94, 0.57, 0.03, 0.2)
    r.port = r:CreateTexture(nil, "ARTWORK"); r.port:SetSize(30, 30); r.port:SetPoint("LEFT", 2, 0)
    if r.port.SetMask then pcall(r.port.SetMask, r.port, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    r.stamp = text(r, "GameFontNormalSmall"); r.stamp:SetPoint("LEFT", 40, 8); r.stamp:SetWidth(80)
    r.what = text(r, "GameFontHighlight"); r.what:SetPoint("LEFT", 124, 8); r.what:SetWidth(300)
    r.sub = text(r, "GameFontHighlightSmall"); r.sub:SetPoint("LEFT", 124, -9); r.sub:SetWidth(300)
    r.amt = text(r, "GameFontNormal", "RIGHT"); r.amt:SetPoint("RIGHT", -366, 0); r.amt:SetWidth(100)
    r.b1 = CreateFrame("Button", nil, r, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(r.b1) end; r.b1:SetSize(110, 22); r.b1:SetPoint("RIGHT", -4, 0)
    r.b2 = CreateFrame("Button", nil, r, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(r.b2) end; r.b2:SetSize(110, 22); r.b2:SetPoint("RIGHT", r.b1, "LEFT", -6, 0)
    r.b3 = CreateFrame("Button", nil, r, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(r.b3) end; r.b3:SetSize(110, 22); r.b3:SetPoint("RIGHT", r.b2, "LEFT", -6, 0)
    rows[i] = r
  end
  local empty = text(L, "GameFontHighlightSmall"); empty:SetPoint("TOPLEFT", 18, -52)
  p.refresh = function()
    for i, b in ipairs(filters) do if FL[i][1] == filter then b:LockHighlight() else b:UnlockHighlight() end end
    local list = {}
    for _, c in ipairs(C.Collections()) do
      if (filter == "all" or c.stamp == filter) and hit(C.Books and C.Books.Name(c.who) or c.who, c.farm, c.stamp) then list[#list + 1] = c end
    end
    -- 0.9.3 (Taylor): say so plainly, so an empty page is clearly working
    local EMPTY = { all = "No collections detected yet: debts that are settled, forgiven or lapse will show up here.",
      lapsed = "No lapsed debts detected.", forgiven = "No forgiven debts detected.", settled = "No settled debts detected yet." }
    empty:SetText(#list == 0 and (GREY .. (searching() and ("Nothing matches \"" .. searching() .. "\".") or EMPTY[filter] or EMPTY.all) .. "|r") or "")
    for i, r in ipairs(rows) do
      local c = list[i]
      if c then
        local st = STAMP[c.stamp]
        r.stamp:SetText(st[2] .. st[1] .. "|r")
        if C.Profile and C.Profile.SetPortrait then C.Profile.SetPortrait(r.port, c.who) end
        local nm = C.Books and C.Books.Name(c.who) or c.who
        r.what:SetText((c.dir == "owe" and ("You owed " .. nm) or (nm .. " owed you")) .. GREY .. "  ·  " .. c.farm .. "|r")
        r.sub:SetText(GREY .. (c.t and date("%b %d", c.t) or "") .. (c.stamp == "lapsed" and ("  ·  " .. C.Money(math.floor(c.rest)) .. " still open") or "") .. "|r")
        r.amt:SetText((c.dir == "owe" and ORANGE or GOLD) .. C.Money(math.floor(c.amt)) .. "|r")
        r.b1:Hide(); r.b2:Hide(); r.b3:Hide()
        if c.stamp == "lapsed" and c.dir == "owe" then
          r.b1:SetText("Pay late"); r.b1:Show()
          r.b1:SetScript("OnClick", function() if C.PayStart then C.PayStart({ to = c.who, amt = math.floor(c.rest), s = c.s }) end end)
          r.b2:SetText("Dispute"); r.b2:Show()
          r.b2:SetScript("OnClick", function() C.AskDispute({ dir = "owe", who = c.who, amt = math.floor(c.rest), s = c.s, farm = c.farm }) end)
        elseif c.stamp == "lapsed" and c.dir == "owed" then
          r.b1:SetText("Forgive"); r.b1:Show()
          r.b1:SetScript("OnClick", function()
            for _, d in ipairs(C.Debts()) do if d.s == c.s and d.key == c.key and d.dir == "owed" then C.Forgive(d) end end
            p.refresh()
          end)
        end
        if C.OpenLedgerFarm then
          -- 1.0.3b: "Farm details" used to take the Dispute button's place
          local b = (not r.b1:IsShown() and r.b1) or (not r.b2:IsShown() and r.b2) or r.b3
          b:SetText("Farm details"); b:Show(); b:SetScript("OnClick", function() C.OpenLedgerFarm(c.s) end)
        end
        r:Show()
      else r:Hide() end
    end
  end
end
