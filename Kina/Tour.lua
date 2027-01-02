local _, C = ...
local GetItemIcon = C.GetItemIcon
















local T = {}
C.Tour = T
T.steps = {}

function T.Add(step, beforeId)
  for i, s in ipairs(T.steps) do
    if beforeId and s.id == beforeId then table.insert(T.steps, i, step); return end
  end
  T.steps[#T.steps + 1] = step
end
function T.Remove(id)
  for i, s in ipairs(T.steps) do if s.id == id then table.remove(T.steps, i); return true end end
end
function T.Find(id) for i, s in ipairs(T.steps) do if s.id == id then return i, s end end end

local GOLD, GREY, RED = "|cffffc54a", "|cff9d9d9d", "|cffff6a50"
local CARD_W = 360
local ov, card, idx, current


local opts
local function S() return T.list or T.steps end
T.S = S




local function overlay()
  if ov then return ov end
  ov = CreateFrame("Frame", "KinaTourShade", UIParent)
  ov:SetAllPoints(UIParent); ov:SetFrameStrata("FULLSCREEN_DIALOG"); ov:SetFrameLevel(1)
  ov.pane = {}
  for i = 1, 4 do local t = ov:CreateTexture(nil, "BACKGROUND"); t:SetColorTexture(0, 0, 0, 0.62); ov.pane[i] = t end
  ov.ring = CreateFrame("Frame", nil, ov); ov.ring:SetFrameLevel(5)
  ov.edge = {}
  for i = 1, 4 do local t = ov.ring:CreateTexture(nil, "OVERLAY"); t:SetColorTexture(1, 0.66, 0.14, 1); ov.edge[i] = t end
  ov.glow = ov.ring:CreateTexture(nil, "ARTWORK")
  local halo = C.Cos and C.Cos.Tex and C.Cos.Tex("fx_halo")
  if halo then ov.glow:SetTexture(halo); if ov.glow.SetBlendMode then ov.glow:SetBlendMode("ADD") end
  else ov.glow:SetColorTexture(1, 0.62, 0.04, 0.15) end
  ov.glow:SetVertexColor(1, 0.64, 0.1, 0.9)
  ov.link = ov:CreateTexture(nil, "OVERLAY"); ov.link:SetColorTexture(1, 0.66, 0.14, 0.9)
  ov.dot = ov:CreateTexture(nil, "OVERLAY"); ov.dot:SetSize(7, 7); ov.dot:SetColorTexture(1, 0.75, 0.36, 1)
  local acc = 0
  C.GuardScript(ov, "OnUpdate", "Tour:57", function(_, el)
    acc = acc + el
    local a = 0.55 + 0.45 * math.abs(math.sin(acc * 2.2))
    for _, t in ipairs(ov.edge) do t:SetAlpha(a) end
    ov.glow:SetAlpha(0.35 + 0.4 * a)
  end)
  return ov
end




local SHIELDED = { "KinaWidget", "KinaFrame", "KinaMinimapButton", "KinaProfile", "KinaDetail", "KinaWelcomePick" }
local shields = {}
local function shield(on)
  local list = {}
  for _, n in ipairs(SHIELDED) do if _G[n] then list[#list + 1] = _G[n] end end
  if C.Widget and C.Widget.Strip then local s = C.Widget.Strip(); if s then list[#list + 1] = s end end
  for _, f in ipairs(list) do
    local sh = shields[f]
    if on and not sh and CreateFrame then
      sh = CreateFrame("Frame", nil, f); sh:SetAllPoints(f)
      sh:EnableMouse(true); if sh.EnableMouseWheel then sh:EnableMouseWheel(true) end
      sh:SetScript("OnMouseWheel", function() end)
      shields[f] = sh
    end
    if sh then
      if on then sh:SetFrameLevel((f:GetFrameLevel() or 1) + 200); sh:Show() else sh:Hide() end
    end
  end
end
T.Shield = shield


local function rectOf(f)
  if not (f and f.GetLeft and f.IsVisible and f:IsVisible()) then return nil end
  local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
  if not (l and r and t and b) then return nil end

  local sc = f.GetEffectiveScale and f:GetEffectiveScale()
  if not sc and f.GetParent and f:GetParent() and f:GetParent().GetEffectiveScale then sc = f:GetParent():GetEffectiveScale() end
  local k = (sc or 1) / (UIParent:GetEffectiveScale() or 1)
  return l * k, r * k, t * k, b * k
end

local function light(target, target2)
  local o = overlay()
  local W, H = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
  local l, r, t, b = rectOf(target)

  local l2, r2, t2, b2 = rectOf(target2)
  if l and l2 then l, r, t, b = math.min(l, l2), math.max(r, r2), math.max(t, t2), math.min(b, b2) end
  local p = o.pane
  for _, x in ipairs(p) do x:ClearAllPoints() end
  if not l then

    p[1]:SetAllPoints(o); for i = 2, 4 do p[i]:Hide() end; p[1]:Show()
    o.ring:Hide(); o.link:Hide(); o.dot:Hide()
    return nil
  end
  local pad = 6
  l, r, t, b = l - pad, r + pad, t + pad, b - pad
  for _, x in ipairs(p) do x:Show() end
  p[1]:SetPoint("TOPLEFT", o, "TOPLEFT", 0, 0); p[1]:SetPoint("BOTTOMRIGHT", o, "TOPRIGHT", 0, -(H - t))
  p[2]:SetPoint("TOPLEFT", o, "BOTTOMLEFT", 0, b); p[2]:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 0, 0)
  p[3]:SetPoint("TOPLEFT", o, "BOTTOMLEFT", 0, t); p[3]:SetPoint("BOTTOMRIGHT", o, "BOTTOMLEFT", l, b)
  p[4]:SetPoint("TOPLEFT", o, "BOTTOMLEFT", r, t); p[4]:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 0, b)
  local ring = o.ring
  ring:ClearAllPoints(); ring:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", l, b); ring:SetSize(r - l, t - b); ring:Show()
  local e = o.edge
  for _, x in ipairs(e) do x:ClearAllPoints() end
  e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(2)
  e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(2)
  e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(2)
  e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(2)
  o.glow:ClearAllPoints(); o.glow:SetPoint("TOPLEFT", ring, "TOPLEFT", -24, 24); o.glow:SetPoint("BOTTOMRIGHT", ring, "BOTTOMRIGHT", 24, -24)


  if (r - l) > 420 or (t - b) > 260 then o.glow:Hide() else o.glow:Show() end
  return l, r, t, b
end





local spot
function C.SpotlightOff()
  if not spot then return end
  local s = spot; spot = nil
  if s.above then pcall(s.above.SetFrameStrata, s.above, s.strata); pcall(s.above.SetFrameLevel, s.above, s.level) end
  if ov then ov:Hide(); ov:SetFrameStrata("FULLSCREEN_DIALOG"); ov:SetFrameLevel(1) end
end
function C.Spotlight(get, above)
  if T.active then return false end
  C.SpotlightOff()
  local me = { above = above, at = GetTime and GetTime() or 0 }
  if above then me.strata, me.level = above:GetFrameStrata(), above:GetFrameLevel() end
  spot = me
  local tries = 0
  local function look()
    if spot ~= me then return end
    local t = get
    if type(get) == "function" then local ok, x = pcall(get); t = ok and x or nil end
    if not rectOf(t) then
      tries = tries + 1
      if (me.lit or tries > 12) then C.SpotlightOff() elseif C.After then C.After(0.1, look) end
      return
    end
    local o = overlay()
    if not me.lit then
      me.lit = true
      o:SetFrameStrata("TOOLTIP"); o:SetFrameLevel(1)
      if above then above:SetFrameStrata("TOOLTIP"); above:SetFrameLevel(60) end
    end
    light(t); o.link:Hide(); o.dot:Hide(); o:Show()
    if (GetTime and GetTime() or 0) - me.at > 20 then return C.SpotlightOff() end
    if C.After then C.After(0.1, look) end
  end
  look()
  return true
end
do
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_DOWN")
  ev:SetScript("OnEvent", function()
    if not (spot and spot.lit) then return end
    if spot.above and spot.above.IsMouseOver and spot.above:IsMouseOver() then return end
    C.SpotlightOff()
  end)
end
C.SpotlightOn = function() return spot ~= nil and spot.lit == true end


local function btn(parent, label, w, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 24); b:SetText(label)
  if C.Skin and C.Skin.Button then C.Skin.Button(b) end
  b:SetScript("OnClick", fn)
  return b
end
local function makeCard()
  if card then return card end
  card = CreateFrame("Frame", "KinaTourCard", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  card:SetFrameStrata("FULLSCREEN_DIALOG"); card:SetFrameLevel(30); card:SetToplevel(true)
  card:SetWidth(CARD_W); card:EnableMouse(true); card:SetClampedToScreen(true)
  if C.Skin and C.Skin.Panel then C.Skin.Panel(card, 6)
  elseif card.SetBackdrop then
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    card:SetBackdropColor(0.07, 0.06, 0.05, 0.97); card:SetBackdropBorderColor(0.94, 0.6, 0.1, 1)
  end
  card.step = C.Text(card, "OVERLAY", "GameFontNormalSmall"); card.step:SetPoint("TOPLEFT", 18, -14)
  card.step:SetTextColor(0.78, 0.62, 0.33)
  card.title = C.Text(card, "OVERLAY", "GameFontNormalLarge"); card.title:SetPoint("TOPLEFT", 18, -30); card.title:SetWidth(CARD_W - 36)
  card.title:SetJustifyH("LEFT")
  if C.Cos and C.Cos.Font then C.Cos.Font(card.title, 19, "") end
  card.title:SetTextColor(1, 0.78, 0.34)
  card.rule = card:CreateTexture(nil, "ARTWORK"); card.rule:SetHeight(1); card.rule:SetColorTexture(0.52, 0.35, 0.11, 1)
  card.rule:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -8); card.rule:SetWidth(CARD_W - 36)
  card.body = C.Text(card, "OVERLAY", "GameFontHighlight"); card.body:SetPoint("TOPLEFT", card.rule, "BOTTOMLEFT", 0, -10)
  card.body:SetWidth(CARD_W - 36); card.body:SetJustifyH("LEFT"); card.body:SetJustifyV("TOP")
  if card.body.SetSpacing then card.body:SetSpacing(3) end

  card.rbox = CreateFrame("Frame", nil, card)
  card.rbox.bg = card.rbox:CreateTexture(nil, "BACKGROUND"); card.rbox.bg:SetAllPoints(); card.rbox.bg:SetColorTexture(0.16, 0.05, 0.03, 0.85)
  card.rbox.bar = card.rbox:CreateTexture(nil, "ARTWORK"); card.rbox.bar:SetPoint("TOPLEFT"); card.rbox.bar:SetPoint("BOTTOMLEFT"); card.rbox.bar:SetWidth(3)
  card.rbox.bar:SetColorTexture(0.85, 0.3, 0.2, 1)
  card.rbox.head = C.Text(card.rbox, "OVERLAY", "GameFontNormalSmall"); card.rbox.head:SetPoint("TOPLEFT", 12, -8)
  card.rbox.head:SetText(RED .. "THE RULES|r")
  card.rbox.text = C.Text(card.rbox, "OVERLAY", "GameFontHighlightSmall"); card.rbox.text:SetPoint("TOPLEFT", 12, -24)
  card.rbox.text:SetWidth(CARD_W - 60); card.rbox.text:SetJustifyH("LEFT"); card.rbox.text:SetJustifyV("TOP")
  if card.rbox.text.SetSpacing then card.rbox.text:SetSpacing(2) end
  card.back = btn(card, "Back", 76, function() T.Go(idx - 1, -1) end)
  card.next = btn(card, "Next", 96, function() T.Go(idx + 1, 1) end)
  card.next:SetPoint("BOTTOMRIGHT", -16, 14); card.back:SetPoint("RIGHT", card.next, "LEFT", -6, 0)
  card.skip = CreateFrame("Button", nil, card); card.skip:SetSize(90, 20); card.skip:SetPoint("BOTTOMLEFT", 14, 16)
  card.skip.t = C.Text(card.skip, "OVERLAY", "GameFontNormalSmall"); card.skip.t:SetAllPoints(); card.skip.t:SetJustifyH("LEFT")
  card.skip.t:SetText(GREY .. "Skip the tour|r")
  card.skip:SetScript("OnEnter", function(self) self.t:SetText("|cffe8d6a0" .. ((opts and opts.skipText) or "Skip the tour") .. "|r") end)
  card.skip:SetScript("OnLeave", function(self) self.t:SetText(GREY .. ((opts and opts.skipText) or "Skip the tour") .. "|r") end)
  card.skip:SetScript("OnClick", function() T.Stop(true) end)

  card.pips = {}
  return card
end

local function layoutCard(step)
  local c = makeCard()
  c.step:SetText("|TInterface\\AddOns\\Kina\\Media\\KinaLogo:14:14:0:0|t " .. string.format("%s  ·  %d OF %d", (opts and opts.name) or "KINA TOUR", idx, #S()))
  c.title:SetText(step.title or "")

  local function val(v) if type(v) == "function" then local ok, r = pcall(v); return ok and r or "" end; return v end
  c.title:SetText(val(step.title) or "")
  c.body:SetText(val(step.body) or "")
  local rules = val(step.rules)
  local h = 30 + (c.title:GetStringHeight() or 20) + 19 + (c.body:GetStringHeight() or 40)
  if rules and rules ~= "" then
    c.rbox.text:SetText(rules)
    local rh = (c.rbox.text:GetStringHeight() or 30) + 32
    c.rbox:ClearAllPoints(); c.rbox:SetPoint("TOPLEFT", c.body, "BOTTOMLEFT", 0, -12); c.rbox:SetSize(CARD_W - 36, rh); c.rbox:Show()
    h = h + 12 + rh
  else c.rbox:Hide() end

  for i = 1, math.max(#S(), #c.pips) do
    local p = c.pips[i]
    if not p and i <= #S() then p = c:CreateTexture(nil, "OVERLAY"); p:SetSize(6, 6); c.pips[i] = p end
    if p then
      if i <= #S() then
        p:ClearAllPoints(); p:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 18 + (i - 1) * 9, 44); p:Show()
        if i == idx then p:SetColorTexture(1, 0.66, 0.14, 1) elseif i < idx then p:SetColorTexture(0.66, 0.44, 0.13, 1) else p:SetColorTexture(0.33, 0.28, 0.2, 1) end
      else p:Hide() end
    end
  end
  h = h + 72
  c:SetHeight(h)
  if idx <= 1 then c.back:Disable() else c.back:Enable() end
  c.next:SetText(idx >= #S() and "Finish" or (idx == 1 and "Show me" or "Next"))
  c.skip.t:SetText(GREY .. ((opts and opts.skipText) or "Skip the tour") .. "|r")
end


local function placeCard(step, l, r, t, b, bl, br, bt, bb)
  local c = card
  local W, H = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
  local cw, ch = c:GetWidth(), c:GetHeight()
  c:ClearAllPoints()
  local o = ov
  if not l then
    c:SetPoint("CENTER", UIParent, "CENTER", 0, 40); o.link:Hide(); o.dot:Hide(); return
  end

  local tl, tr_, tt, tb = l, r, t, b
  if bl then l, r, t, b = bl, br, bt, bb end
  local room = { RIGHT = W - r, LEFT = l, TOP = H - t, BOTTOM = b }
  local side = step.side
  if not side or room[side] < ((side == "LEFT" or side == "RIGHT") and cw + 40 or ch + 40) then
    side = "RIGHT"
    for _, sd in ipairs({ "RIGHT", "LEFT", "BOTTOM", "TOP" }) do
      local need = (sd == "LEFT" or sd == "RIGHT") and cw + 40 or ch + 40
      if room[sd] >= need then side = sd; break end
    end
  end
  local gap = 34
  local cx, cy = (l + r) / 2, (t + b) / 2
  local x, y
  local ly = bl and (tt + 30) or (cy + ch / 2)
  if side == "RIGHT" then x, y = r + gap, ly
  elseif side == "LEFT" then x, y = l - gap - cw, ly
  elseif side == "BOTTOM" then x, y = cx - cw / 2, b - gap
  else x, y = cx - cw / 2, t + gap + ch end
  x = math.max(8, math.min(W - cw - 8, x)); y = math.max(ch + 8, math.min(H - 8, y))
  c:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)

  if bl then l, r, t, b = tl, tr_, tt, tb; cx, cy = (l + r) / 2, (t + b) / 2 end
  o.link:ClearAllPoints(); o.dot:ClearAllPoints()
  local my = math.max(y - ch + 12, math.min(y - 12, cy))
  local mx = math.max(x + 12, math.min(x + cw - 12, cx))
  if side == "RIGHT" then o.link:SetPoint("TOPLEFT", o, "BOTTOMLEFT", r, my + 1); o.link:SetSize(math.max(1, x - r), 2); o.dot:SetPoint("CENTER", o, "BOTTOMLEFT", r, my)
  elseif side == "LEFT" then o.link:SetPoint("TOPLEFT", o, "BOTTOMLEFT", x + cw, my + 1); o.link:SetSize(math.max(1, l - x - cw), 2); o.dot:SetPoint("CENTER", o, "BOTTOMLEFT", l, my)
  elseif side == "BOTTOM" then o.link:SetPoint("TOPLEFT", o, "BOTTOMLEFT", mx - 1, b); o.link:SetSize(2, math.max(1, b - y)); o.dot:SetPoint("CENTER", o, "BOTTOMLEFT", mx, b)
  else o.link:SetPoint("TOPLEFT", o, "BOTTOMLEFT", mx - 1, y - ch); o.link:SetSize(2, math.max(1, (y - ch) - t)); o.dot:SetPoint("CENTER", o, "BOTTOMLEFT", mx, t) end
  o.link:Show(); o.dot:Show()
end


local function leave()
  if current and current.close then pcall(current.close) end
  current = nil
end

function T.Go(i, dir)
  if i < 1 then return end
  if i > #S() then T.Stop(false, true); return end

  local sk = S()[i].skip
  if sk then
    local ok, yes = pcall(sk)
    if ok and yes then
      dir = dir or ((idx and i < idx) and -1 or 1)
      if i + dir >= 1 then return T.Go(i + dir, dir) end
    end
  end
  leave()
  idx = i
  local step = S()[i]
  current = step
  if step.open then local ok, err = pcall(step.open); if not ok and C.debug then C.Print("tour: " .. tostring(err)) end end
  local target, target2
  if step.target then local ok, f, f2 = pcall(step.target); if ok then target, target2 = f, f2 end end
  overlay():Show()
  shield(true)
  if C.After then C.After(0.1, function() if T.active then shield(true) end end) end
  layoutCard(step)
  local l, r, t, b = light(target, target2)
  local bl, br, bt, bb
  if l and step.beside then local ok, bf = pcall(step.beside); if ok then bl, br, bt, bb = rectOf(bf) end end
  placeCard(step, l, r, t, b, bl, br, bt, bb)
  card:Show()


  if C.After and step.target then
    C.After(0.3, function()
      if not (T.active and current == step) then return end
      local ok, f, f2 = pcall(step.target)
      if not ok then return end
      local l2, r2, t2, b2 = light(f, f2)
      local xl, xr, xt, xb
      if l2 and step.beside then local ok2, bf = pcall(step.beside); if ok2 then xl, xr, xt, xb = rectOf(bf) end end
      placeCard(step, l2, r2, t2, b2, xl, xr, xt, xb)
    end)
  end
end



function T.Rewarded() return C.settings and C.settings.tourRewarded or false end
function T.Reward()
  if T.Rewarded() or not C.Log then return end
  C.settings.tourRewarded = true
  C.Log("tour", "done")
  local R = C.Rep or {}
  C.Print("|cffffc54aTour complete.|r Welcome to Kina!")
  if C.PlayCue then pcall(C.PlayCue, "settled") end
  if C.Refresh then pcall(C.Refresh) end
  if C.RefreshWidget then pcall(C.RefreshWidget) end
end


local saved
function T.Start(at, list, o)
  if T.active then T.Stop(true) end
  T.list, opts = list, o
  if InCombatLockdown and InCombatLockdown() then
    C.Print("the Kina tour starts when you leave combat.")
    if not list then T.pending = true end
    T.list, opts = nil, nil
    return
  end
  if #S() == 0 then T.list, opts = nil, nil; return end
  if list then

    T.active = true
    idx = nil
    T.Go(1, 1)
    return
  end
  saved = { widget = C.settings and C.settings.hudShown, main = C.UI and C.UI.frame and C.UI.frame:IsShown(), tab = C.UI and C.UI.tab }
  T.active = true

  if StaticPopup_Hide then pcall(C.HidePopup, "KINA_DATA_NOTICE") end
  local i = 1
  if type(at) == "string" then i = T.Find(at) or 1 elseif type(at) == "number" then i = at end
  T.Go(i)
end
function T.Stop(skipped, finished)
  leave()
  if ov then ov:Hide() end
  if card then card:Hide() end
  T.active = false
  shield(false)
  if T.list then
    local o = opts
    T.list, opts = nil, nil
    if o and o.done then pcall(o.done, skipped, finished) end
    return
  end


  if C.ShowDataNotice and C.After then C.After(1.5, function() pcall(C.ShowDataNotice) end) end
  if C.settings then C.settings.tourSeen = C.version or true end
  if saved then
    if C.ShowWidget and saved.widget ~= nil then pcall(C.ShowWidget, saved.widget) end
    if C.UI and C.UI.frame then
      if saved.tab then C.UI.tab = saved.tab end
      if saved.main then C.UI.frame:Show() else C.UI.frame:Hide() end
    end
  end
  saved = nil

  if finished and not T.Rewarded() then T.Reward(); return end
  if skipped then C.Print("tour skipped. Replay it any time: " .. GOLD .. "/kina tour|r, or the Help tab.")
  else C.Print("that's Kina! Replay the tour any time with " .. GOLD .. "/kina tour|r; the Help tab has every rule.") end
end
function T.Current() return idx, current end



function T.First() if C.settings and not C.settings.tourSeen and not C.settings.tourOff then T.Start() end end
C.On("PLAYER_LOGIN", function()
  if not C.After then return end
  C.After(7, function()
    if C.Setup and C.Setup.Login() then return end
    T.First()
  end)
end)
C.On("PLAYER_REGEN_ENABLED", function() if T.pending then T.pending = nil; C.After(1, function() T.Start() end) end end)










local U = {}
C.Setup = U
U.NOTE = "Finish setup, then standby for Kina Addon Overlap check."
local function st() return C.settings end
local function off(v) if v then return nil end return false end
local function redock()
  local W = C.Widget
  if not W then return end
  for _, k in ipairs({ "RefreshMail", "RefreshCooldowns", "Dock" }) do if W[k] then pcall(W[k]) end end
end
local function hasProf(p) return C.MinimapNodes and C.MinimapNodes.Skill and C.MinimapNodes.Skill(p) ~= nil end
local kept = {}
local function nodeOpt(label, prof)
  return { label = label, when = function() return hasProf(prof) end,
    get = function() local ok, set = pcall(C.MinimapNodes.Allowed, prof); return ok and next(set or {}) ~= nil end,
    set = function(v)
      local g = C.db.gather and C.db.gather[prof]
      if not v then
        if type(g) == "table" then local p = {}; for i, x in pairs(g.pick or {}) do p[i] = x end; kept[prof] = { mode = g.mode, pick = p } end
        C.MinimapNodes.SetAll(prof, false)
      else
        local k = kept[prof]
        if k and g and (k.mode ~= "manual" or next(k.pick)) then g.pick = k.pick; C.MinimapNodes.SetMode(prof, k.mode); g.mode = k.mode; C.MinimapNodes.Changed()
        else C.MinimapNodes.SetMode(prof, "level") end

        if not next(C.MinimapNodes.Allowed(prof) or {}) then C.MinimapNodes.SetAll(prof, true) end
      end
    end }
end
local function style() return C.WidgetMinimal and C.WidgetMinimal() and "minimal" or C.WidgetCompact and C.WidgetCompact() and "compact" or "full" end
local function setStyle(k)
  if C.SetWidgetMinimal and k ~= "minimal" then C.SetWidgetMinimal(false) end
  if C.SetWidgetCompact then C.SetWidgetCompact(k == "compact") end
  if C.SetWidgetMinimal and k == "minimal" then C.SetWidgetMinimal(true) end
end

local AMB, GRN, DIM = "|cffffb030", "|cff7CFC00", "|cffa89f86"
local function pen(f)
  f.bits, f.nb, f.nt, f.texts = f.bits or {}, 0, 0, f.texts or {}
  local P = {}
  function P.box(x, y, w, h, r, g, b, a, rim)
    f.nb = f.nb + 1
    local t = f.bits[f.nb]
    if not t then
      t = { fill = f:CreateTexture(nil, "BORDER", nil, math.min(7, f.nb)), rim = {} }
      for i = 1, 4 do t.rim[i] = f:CreateTexture(nil, "ARTWORK") end
      f.bits[f.nb] = t
    end
    t.fill:SetTexture("Interface\\Buttons\\WHITE8X8"); t.fill:SetVertexColor(r, g, b, a or 1)
    t.fill:ClearAllPoints(); t.fill:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y); t.fill:SetSize(w, h); t.fill:Show()
    for i, q in ipairs({ { 0, 0, w, 1 }, { 0, h - 1, w, 1 }, { 0, 0, 1, h }, { w - 1, 0, 1, h } }) do
      local e = t.rim[i]
      e:SetColorTexture(0.72, 0.53, 0.18, 1); e:ClearAllPoints(); e:SetPoint("TOPLEFT", f, "TOPLEFT", x + q[1], -(y + q[2])); e:SetSize(q[3], q[4])
      if rim == false then e:Hide() else e:Show() end
    end
    return t.fill
  end

  function P.text(x, y, txt, size, right, w)
    f.nt = f.nt + 1
    local t = f.texts[f.nt] or C.Text(f, "OVERLAY", "GameFontHighlight")
    f.texts[f.nt] = t
    t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size or 11, "")
    t:ClearAllPoints(); t:SetPoint(right and "TOPRIGHT" or "TOPLEFT", f, "TOPLEFT", x, -y)
    t:SetJustifyH(right and "RIGHT" or "LEFT"); t:SetWidth(w or 0); if t.SetWordWrap then t:SetWordWrap(w ~= nil) end
    t:SetText(txt); t:Show()
    return t
  end
  function P.icon(x, y, s, tex) local t = P.box(x, y, s, s, 1, 1, 1, 1); t:SetTexture(tex); return t end
  function P.row(y, l, r, x, w) P.text(x or 24, y, l, 11); P.text((x or 24) + (w or 212), y, r, 11, true) end
  function P.done()
    for i = f.nb + 1, #f.bits do f.bits[i].fill:Hide(); for _, e in ipairs(f.bits[i].rim) do e:Hide() end end
    for i = f.nt + 1, #f.texts do f.texts[i]:Hide() end
  end
  return P
end
local function itemIcon(id) return (GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark" end
local function panel(P, y, h, title)
  P.box(16, y, 228, h, 0.06, 0.043, 0.028, 0.96); P.box(16, y, 228, 19, 0.16, 0.115, 0.06, 1); P.text(24, y + 4, "|cffffcf6b" .. title .. "|r", 11)
end
local function drawWidget(P)
  local k = style()
  if k == "minimal" then
    P.text(64, 88, GRN .. "+2g 14s|r", 22); P.text(64, 118, AMB .. "13g 05s /h|r   0:09:51", 13)
    return
  end

  local h = k == "compact" and 104 or 168
  P.box(40, 28, 180, h, 0.055, 0.045, 0.035, 0.96)
  P.box(90, 18, 80, 20, 0.2, 0.14, 0.07, 1); P.text(116, 22, "|cffffcf6bKINA|r", 13)
  P.text(48, 46, "|cffffd84a13g 05s|r |cffe3c88c/h|r", 16); P.text(212, 50, "0:09:51", 12, true)
  P.box(48, 74, 92, 40, 0.33, 0.07, 0.06, 1); P.text(56, 79, "|cffe8d5a8LOOTED|r", 9); P.text(56, 92, "+2g 14s", 14)
  P.box(144, 74, 68, 40, 0.33, 0.07, 0.06, 1); P.text(150, 79, "|cffe8d5a8XP / HOUR|r", 9); P.text(150, 92, "4,029", 14)
  if k == "full" then
    P.icon(48, 122, 14, itemIcon(3356)); P.text(66, 123, "Kingsblood x17  " .. AMB .. "15s 29c|r", 11)
    P.text(48, 141, "|cff8fc0ffSolo|r", 11)
    for i, b in ipairs({ "Stop", "Pause", "Kina" }) do P.box(46 + (i - 1) * 57, 162, 54, 22, 0.3, 0.06, 0.05, 1); P.text(56 + (i - 1) * 57, 167, b, 11) end
    for i, b in ipairs({ "~15g 45s", "Goal", "Party" }) do P.box(34 + (i - 1) * 62, 200, 58, 15, 0.3, 0.06, 0.05, 1); P.text(40 + (i - 1) * 62, 202, b, 10) end
  end
end
local function drawAH(P)
  panel(P, 22, 82, "Shopping list")
  P.row(50, "Solid Blasting Powder " .. DIM .. "x4|r", "|cffffcf6bBuy 5s 92c|r"); P.row(68, "Mithril Bar " .. DIM .. "x3|r", GRN .. "have 12|r"); P.row(86, "Unstable Trigger " .. DIM .. "x1|r", "|cffffcf6bBuy 12s 90c|r")
  panel(P, 116, 66, "My bags")
  P.row(144, "Kingsblood " .. DIM .. "x17|r", "|cffffcf6bSell at 94s 50c|r"); P.row(162, "Runecloth " .. DIM .. "x35|r", "|cffffcf6bSell at 5s 00c|r")
  P.text(20, 194, DIM .. "Your scan: 12 minutes ago|r", 11)
end
local function drawProf(P)
  panel(P, 16, 196, "Unstable Trigger")
  P.row(44, "Mithril Bar", AMB .. "2s 10c|r " .. DIM .. "AH|r"); P.row(60, "Mageweave Cloth", AMB .. "1s 45c|r " .. DIM .. "AH|r"); P.row(76, "Solid Blasting Powder", AMB .. "1s 48c|r " .. DIM .. "AH|r")
  P.box(24, 96, 212, 1, 0.35, 0.25, 0.14, 1, false)
  if st().craftPrices ~= false then P.row(104, "Costs you", "5s 03c"); P.row(120, "Sells for", "12s 90c"); P.row(136, GRN .. "Craft it|r", GRN .. "+7s 23c each|r") end
  if st().craftChain ~= false then P.row(160, "|cffffcf6bThe whole chain|r", DIM .. "where to stop|r") end
  if st().craftTimer ~= false then P.row(180, "|cffffcf6bCreate All|r " .. DIM .. "x20|r", "2m 40s left") end
end
local function drawNodes(P)
  local t = P.box(30, 14, 200, 200, 0.23, 0.33, 0.2, 1, false); t:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"); t:SetVertexColor(0.23, 0.35, 0.21, 1)
  local a = P.box(122, 104, 18, 18, 1, 1, 1, 1, false); a:SetTexture("Interface\\Minimap\\MinimapArrow")
  local on = st().minimapNodes ~= false
  local function put(prof, spots) if on and hasProf(prof) and next(C.MinimapNodes.Allowed(prof) or {}) then for _, s in ipairs(spots) do P.icon(s[1], s[2], 18, itemIcon(s[3])) end end end
  put("Herbalism", { { 72, 58, 2447 }, { 96, 150, 3356 }, { 160, 40, 765 } }); put("Mining", { { 168, 84, 2770 }, { 60, 112, 2772 }, { 170, 142, 3858 } })
end
local function drawMail(P)
  local s = st()
  local UIART = "Interface\\AddOns\\Kina\\Media\\UI\\"

  P.box(44, 40, 180, 100, 0.055, 0.045, 0.035, 0.96); P.text(112, 84, DIM .. "widget|r", 12)
  if s.cdStrip ~= false then P.box(20, 50, 20, 20, 0.08, 0.32, 0.07, 1); P.icon(22, 52, 16, UIART .. "fly_clock") end
  if s.mailGold ~= false then
    P.box(38, 144, 70, 17, 0.3, 0.06, 0.05, 1); P.icon(42, 147, 11, UIART .. "fly_mail"); P.text(56, 147, AMB .. "15g 45s|r", 10)
    P.box(38, 166, 192, 24, 0.08, 0.055, 0.035, 1); P.text(44, 172, AMB .. "MAIL|r 12g 40s   " .. AMB .. "ON ITS WAY|r 3g 05s", 10)
    if s.mailOthers ~= false then P.text(44, 196, DIM .. "Hybana 4g 10s   Avic 1g 25s|r", 10) end
  end
end

U.FEATURES = {
  { id = "widget", title = "Farm widget", text = "Your gold an hour, live, with what you looted and what it sells for.", radio = true, draw = drawWidget,
    on = function() return st().hudShown ~= false end, set = function(v) if C.ShowWidget then C.ShowWidget(v) end end,
    opts = { { label = "Full", get = function() return style() == "full" end, set = function() setStyle("full") end },
      { label = "Compact: the gold, the clock and the boxes", get = function() return style() == "compact" end, set = function() setStyle("compact") end },
      { label = "Minimalist: just the numbers, no frame", get = function() return style() == "minimal" end, set = function() setStyle("minimal") end } } },
  { id = "ah", title = "Auction house", text = "Kina opens beside the auction house to scan prices, buy what your crafts need and sell from your bags.", draw = drawAH,
    opts = { { label = "Open Kina when I talk to an auctioneer", get = function() return st().autoOpen ~= false end, set = function(v) st().autoOpen = v end },
      { label = "Shopping list", get = function() return st().shopAtAH ~= false end, set = function(v) st().shopAtAH = v end },
      { label = "Sell from My bags", get = function() return not st().ahSellOff end, set = function(v) st().ahSellOff = (not v) or nil; if C.PricesBags and C.PricesBags.Draw then pcall(C.PricesBags.Draw) end end },
      { label = "Rescan every 15 minutes while I'm there", get = function() return st().autoScan ~= false end, set = function(v) st().autoScan = v; if not v then C.scanLoop = false end end } } },
  { id = "professions", title = "Profession windows", text = "What a craft costs you, what it sells for and whether to make it, right on the window.", draw = drawProf,
    opts = { { label = "Prices", get = function() return st().craftPrices ~= false end, set = function(v) st().craftPrices = v end },
      { label = "The whole crafting chain", get = function() return st().craftChain ~= false end, set = function(v) st().craftChain = off(v) end },
      { label = "Create All timer", get = function() return st().craftTimer ~= false end, set = function(v) st().craftTimer = v; if not v and C.CraftTimer and C.CraftTimer.Hide then C.CraftTimer.Hide() end end } } },
  { id = "nodes", title = "Herbs and ore on your minimap", text = "Every spot for the herbs and ore you can gather, as icons on your minimap.", draw = drawNodes,
    when = function() return hasProf("Herbalism") or hasProf("Mining") end,
    on = function() return st().minimapNodes ~= false end, set = function(v) st().minimapNodes = v; if C.MinimapNodes then C.MinimapNodes.Changed() end end,
    opts = { nodeOpt("Herbs", "Herbalism"), nodeOpt("Ore", "Mining"),
      { label = "Sparkles on them in the world", get = function() return st().nodeSparkles ~= false end, set = function(v) if C.NodeSparkles and C.NodeSparkles.SetOn then C.NodeSparkles.SetOn(v) else st().nodeSparkles = v end end } } },
  { id = "strips", title = "Mail gold and cooldowns", text = "Buttons on the widget's edge: the gold in your mailbox and on its way, and an alarm clock that turns green when a craft is off cooldown.", draw = drawMail, after = redock,
    opts = { { label = "Mail gold", get = function() return st().mailGold ~= false end, set = function(v) st().mailGold = off(v) end },
      { label = "My other characters' mail", get = function() return st().mailOthers ~= false end, set = function(v) st().mailOthers = off(v) end },
      { label = "Craft cooldowns", get = function() return st().cdStrip ~= false end, set = function(v) st().cdStrip = off(v) end } } },


  { id = "xmas2026", title = "Your Christmas skin", radio = true, draw = function(P) return U.DrawXmas(P) end,
    text = "You reached the Seasonal Objective Father Christmas 2026. Pick the skin your Kina windows wear. It goes on with a reload.",
    when = function() return C.Objectives ~= nil and C.Objectives.Done("xmas2026") end,
    on = function() return C.db ~= nil and (C.db.skin == "frost" or C.db.skin == "evergreen") end,
    set = function(v) if v then if not (C.db.skin == "frost" or C.db.skin == "evergreen") then C.Objectives.Wear("frost") end else C.db.skin = nil end end,
    opts = { { label = "First Frost: frosted steel, snow on the top edge", get = function() return C.db.skin == "frost" end, set = function() C.Objectives.Wear("frost") end },
      { label = "Evergreen: pine green, holly on the corners", get = function() return C.db.skin == "evergreen" end, set = function() C.Objectives.Wear("evergreen") end } } },
}
function U.DrawXmas(P)
  local UIART = "Interface\\AddOns\\Kina\\Media\\UI\\"
  local pick = C.db and C.db.skin
  for i, k in ipairs({ "frost", "evergreen" }) do
    local y = 14 + (i - 1) * 104
    local t = P.box(40, y, 180, 92, 1, 1, 1, 1, false); t:SetTexture(UIART .. k .. "\\frame"); t:SetTexCoord(0, 1, 0, 0.52)
    if pick ~= k then t:SetVertexColor(0.45, 0.45, 0.45, 1) else t:SetVertexColor(1, 1, 1, 1) end
    P.text(130 - 40, y + 38, (pick == k and "|cffffffff" or "|cff9d9d9d") .. (k == "frost" and "First Frost" or "Evergreen") .. "|r", 12)
  end
end
function U.IsOn(x)
  if x.on then return x.on() end
  for _, o in ipairs(x.opts) do if (not o.when or o.when()) and o.get() then return true end end
  return false
end
function U.Set(x, v)
  if x.set then x.set(v) else for _, o in ipairs(x.opts) do if not o.when or o.when() then o.set(v) end end end
  if x.after then x.after() end
end

function U.List(all)
  local s, out = st(), {}
  local done = type(s.setupDone) == "table" and s.setupDone or {}
  for _, x in ipairs(U.FEATURES) do
    local ok, yes = true, true
    if x.when then ok, yes = pcall(x.when) end
    if ok and yes and (all or not done[x.id]) then out[#out + 1] = x end
  end
  return out
end
local function markDone(x)
  local s = st()
  s.setupDone = type(s.setupDone) == "table" and s.setupDone or {}
  s.setupDone[x.id] = true
end


local W, H, PW, PH = 600, 392, 260, 228
local F, O, list, at, hand
local function shell(name, w, h, title)
  local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(w, h); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8); bg:SetAllPoints(); bg:SetColorTexture(0.055, 0.042, 0.028, 0.98)
  if C.Skin and C.Skin.On() and C.Skin.Frame then C.Skin.Frame(f, 20)
  elseif f.SetBackdrop then f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 }); f:SetBackdropBorderColor(0.94, 0.6, 0.1, 1) end
  f.head = C.Text(f, "OVERLAY", "GameFontNormalLarge"); f.head:SetPoint("TOPLEFT", 20, -14); f.head:SetTextColor(1, 0.81, 0.42)
  if C.Cos and C.Cos.Font then C.Cos.Font(f.head, 16, "") end
  f.head:SetText(title)
  f.count = C.Text(f, "OVERLAY", "GameFontDisableSmall"); f.count:SetPoint("TOPRIGHT", -44, -17)
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetSize(26, 26); x:SetPoint("TOPRIGHT", -8, -8); x:SetFrameLevel(f:GetFrameLevel() + 40)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(f, x) end
  x:SetScript("OnClick", function() f:Hide() end); f.x = x
  local line = f:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(0.35, 0.26, 0.09, 1); line:SetHeight(1); line:SetPoint("TOPLEFT", 14, -38); line:SetPoint("TOPRIGHT", -14, -38)
  if UISpecialFrames then table.insert(UISpecialFrames, name) end
  return f
end
local function build()
  F = shell("KinaSetup", W, H, "Set up Kina")
  F.note = C.Text(F, "OVERLAY", "GameFontHighlight"); F.note:SetPoint("TOP", 0, -46); F.note:SetTextColor(1, 0.25, 0.2); F.note:SetText(U.NOTE)
  F.pics = {}
  F.title = C.Text(F, "OVERLAY", "GameFontNormalLarge"); F.title:SetPoint("TOPLEFT", 20 + PW + 18, -72); F.title:SetWidth(W - PW - 58); F.title:SetJustifyH("LEFT")
  if C.Cos and C.Cos.Font then C.Cos.Font(F.title, 18, "") end
  F.title:SetTextColor(1, 0.81, 0.42)
  F.text = C.Text(F, "OVERLAY", "GameFontHighlight"); F.text:SetPoint("TOPLEFT", F.title, "BOTTOMLEFT", 0, -8); F.text:SetWidth(W - PW - 58); F.text:SetJustifyH("LEFT")
  F.onB = btn(F, "On", 84, function() U.Set(list[at], true); U.Draw() end)
  F.offB = btn(F, "Off", 84, function() U.Set(list[at], false); U.Draw() end)
  F.onB:SetPoint("TOPLEFT", F.text, "BOTTOMLEFT", 0, -10); F.offB:SetPoint("LEFT", F.onB, "RIGHT", 4, 0)
  F.opts = {}
  F.back = btn(F, "Back", 84, function() if at > 1 then at = at - 1; U.Draw() end end); F.back:SetPoint("BOTTOMLEFT", 20, 18)
  F.next = btn(F, "Next", 84, function() U.Next() end); F.next:SetPoint("BOTTOMRIGHT", -20, 18)
  F.skip = btn(F, "Skip the rest", 104, function() for i = at, #list do markDone(list[i]) end; U.Finish() end); F.skip:SetPoint("RIGHT", F.next, "LEFT", -6, 0)
  F.pips = {}
end
local function optRow(i)
  local o = F.opts[i]
  if o then return o end
  o = CreateFrame("Button", nil, F); o:SetSize(W - PW - 58, 20)
  o.box = o:CreateTexture(nil, "ARTWORK"); o.box:SetSize(18, 18); o.box:SetPoint("TOPLEFT", 0, 0)
  o.tick = o:CreateTexture(nil, "OVERLAY"); o.tick:SetAllPoints(o.box)
  o.t = C.Text(o, "OVERLAY", "GameFontHighlight"); o.t:SetPoint("TOPLEFT", 25, -2); o.t:SetWidth(W - PW - 58 - 25); o.t:SetJustifyH("LEFT")
  o:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  F.opts[i] = o
  return o
end
function U.Draw()
  local x = list and list[at]
  if not (F and x) then return end
  F.head:SetText(hand and "Set up Kina" or (#list < #U.List(true)) and "New in Kina" or "Set up Kina")
  F.count:SetText(at .. " of " .. #list)
  F.title:SetText(x.title); F.text:SetText(x.text)
  local on = U.IsOn(x)
  if on then F.onB:LockHighlight(); F.offB:UnlockHighlight() else F.offB:LockHighlight(); F.onB:UnlockHighlight() end
  local prev, n = F.onB, 0
  for _, o in ipairs(x.opts) do
    if not o.when or o.when() then
      n = n + 1
      local r = optRow(n)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, n == 1 and -12 or -6)
      local kind = x.radio and "Interface\\Buttons\\UI-RadioButton" or nil
      if kind then
        r.box:SetTexture(kind); r.box:SetTexCoord(0, 0.25, 0, 1); r.tick:SetTexture(kind); r.tick:SetTexCoord(0.25, 0.5, 0, 1)
      else
        r.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up"); r.box:SetTexCoord(0, 1, 0, 1); r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); r.tick:SetTexCoord(0, 1, 0, 1)
      end
      local isOn = on and o.get()
      if isOn then r.tick:Show() else r.tick:Hide() end
      r.t:SetText(o.label); r.on = isOn and true or false
      r:SetHeight(math.max(18, (r.t:GetStringHeight() or 14) + 3))
      r:SetScript("OnClick", function()
        if not on and x.set then x.set(true) end
        if x.radio then o.set(true) else o.set(not isOn) end
        if x.after then x.after() end
        if C.PlayClick then C.PlayClick() end
        U.Draw()
      end)
      r:Show(); prev = r
    end
  end
  for i = n + 1, #F.opts do F.opts[i]:Hide() end
  F.shown = n
  for id, p in pairs(F.pics) do if id ~= x.id then p:Hide() end end
  local p = F.pics[x.id]
  if not p then
    p = CreateFrame("Frame", nil, F); p:SetSize(PW, PH); p:SetPoint("TOPLEFT", 20, -72); F.pics[x.id] = p
    local bg = p:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.11, 0.15, 0.125, 1)
    if p.SetClipsChildren then p:SetClipsChildren(true) end
  end
  p:SetAlpha(on and 1 or 0.35)
  local P = pen(p); pcall(x.draw, P); P.done(); p:Show()
  if at > 1 then F.back:Enable() else F.back:Disable() end
  F.next:SetText(at == #list and "Finish" or "Next")
  if at == #list then F.skip:Hide() else F.skip:Show() end
  for i = 1, math.max(#list, #F.pips) do
    local t = F.pips[i]
    if not t then t = F:CreateTexture(nil, "ARTWORK"); t:SetSize(14, 4); F.pips[i] = t end
    t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 124 + (i - 1) * 18, 28)
    if i <= at then t:SetColorTexture(1, 0.75, 0.29, 1) else t:SetColorTexture(0.29, 0.23, 0.11, 1) end
    if i <= #list then t:Show() else t:Hide() end
  end
end
function U.Next()
  markDone(list[at])
  if at < #list then at = at + 1; U.Draw() else U.Finish() end
end
function U.Finish()
  if F then F:Hide() end
  if C.Objectives and C.Objectives.AskReload then pcall(C.Objectives.AskReload) end
  if C.RefreshSettings then pcall(C.RefreshSettings) end
  C.Print("Kina Addon Overlap check: standby...")
  U.standby = true
  if C.After then C.After(1.5, function() U.standby = nil; U.Check(hand) end) else U.standby = nil; U.Check(hand) end
end

function U.Open(all)
  if InCombatLockdown and InCombatLockdown() then C.Print("setup opens when you leave combat."); U.waiting = all and "all" or "new"; return false end
  if T.active then T.Stop(true) end
  list, hand, at = U.List(all), all and true or false, 1
  if #list == 0 then return false end
  if not F then build() end
  if O then O:Hide() end
  F:Show(); U.Draw()
  return true
end
function U.Frame() return F, O end
function U.Busy() return (F and F:IsShown()) or (O and O:IsShown()) or (U.waiting or U.standby) and true or false end
function U.At() return list and list[at] and list[at].id, at, list and #list end

function U.Login()
  if not st() or st().setupOff or #U.List() == 0 then return false end
  if IsInInstance and IsInInstance() then return false end
  if InCombatLockdown and InCombatLockdown() then U.waiting = "new"; return true end
  return U.Open(false)
end
C.On("PLAYER_REGEN_ENABLED", function() if U.waiting then local w = U.waiting; U.waiting = nil; C.After(1, function() U.Open(w == "all") end) end end)





local function loaded(n)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local ok, v = pcall(function() return f and f(n) end)
  return ok and v and true or false
end
local function titleOf(n)
  local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(function() return f and f(n, "Title") end)
  v = ok and type(v) == "string" and v or n
  return (v:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function U.Other(id)
  for _, row in ipairs(U.OVERLAP) do
    if row.id == id then for _, n in ipairs(row.addons) do if loaded(n) then return n end end end
  end
end


U.AUCTION = { scan = { "CraftersJournal", "ForeverForge_Auction", "Auctionator" }, post = { "ForeverForge_Auction" } }


function U.SearchAuctions(name, before)
  local ok, done = pcall(function()
    if before then
      local w = (rawget(_G, "ForeverForgeAuction") or {}).Window
      if not (w and w.frame and w.frame:IsShown()) then return false end
      if w.Current and w:Current() ~= "browse" and w.Select then w:Select("browse") end
      local view = w.pages and w.pages.browse and w.pages.browse.view
      if view and view.SearchFor then view:SearchFor(name); return true end
      return false
    end
    local api = (rawget(_G, "Auctionator") or {}).API
    if api and api.v1 and api.v1.MultiSearchExact then api.v1.MultiSearchExact("Kina", { name }); return true end
  end)
  return ok and done or false
end

local function onoff(v) if v then return nil end return false end
U.OVERLAP = {
  { id = "nodes", what = "Herbs and ore on the minimap", addons = { "GatherLite", "ProfessionMaster", "GatherMate2", "Gatherer" }, say = "Each spot gets an icon from both, one on top of the other. Keep one.",
    need = function() return hasProf("Herbalism") or hasProf("Mining") end,
    on = function() return st().minimapNodes ~= false end, off = function(v) st().minimapNodes = onoff(v); if C.MinimapNodes then C.MinimapNodes.Changed() end end },
  { id = "sparkles", what = "Sparkles on herbs and ore", addons = { "ProfessionMaster" }, say = "Both draw on the same plant or vein.",
    need = function() return hasProf("Herbalism") or hasProf("Mining") end,
    on = function() return st().nodeSparkles ~= false end, off = function(v) if C.NodeSparkles and C.NodeSparkles.SetOn then C.NodeSparkles.SetOn(v and true or false) else st().nodeSparkles = onoff(v) end end },
  { id = "selling", what = "Selling at the auction house", addons = { "ForeverForge_Auction", "Auctionator", "TradeSkillMaster" }, say = "Both list from your bags, each at its own price. Use one of them.",
    on = function() return not st().ahSellOff end, off = function(v) st().ahSellOff = (not v) or nil; if C.PricesBags and C.PricesBags.Draw then pcall(C.PricesBags.Draw) end end },
  { id = "tooltips", what = "Prices on item tooltips", addons = { "ForeverForge_Auction", "Auctionator", "TradeSkillMaster" }, say = "You see two price blocks on every item. Nothing breaks.",
    on = function() return st().tooltip ~= false end, off = function(v) st().tooltip = onoff(v) end },
  { id = "crafts", what = "A shopping list for crafting", addons = { "CraftersJournal", "ProfessionMaster", "TradeSkillMaster", "Auctionator" }, say = "Both can list what a craft takes. They don't touch each other's list; use the one you like.",
    need = function() return C.CraftPlan and C.CraftPlan.Count() > 0 end, on = function() return C.CraftPlan and C.CraftPlan.Count() > 0 end },
  { id = "pockets", what = "Pockets", addons = { "KaydeesPockets" }, say = "Its badges are showing, so Kina leaves its own badges off and still records your picks.",
    need = function() return C.Pockets and C.Pockets.Active and C.Pockets.Active() end, on = function() return C.Pockets and C.Pockets.Active and C.Pockets.Active() end },

  { id = "arrow", what = "A route arrow on your screen", addons = { "Polestar", "TomTom", "AzerothWaypoint", "Beeline" }, say = "Each puts its own arrow on your screen while it leads you somewhere. Kina's shows only during a Kina route.",
    on = function() return st().routeArrow ~= false end, off = function(v) st().routeArrow = onoff(v); if C.Route and C.Route.Dock then C.Route.Dock() end end },


  { id = "guides", what = "A levelling guide leading you", addons = { "ZygorGuidesViewerClassic", "ZygorGuidesViewer", "RXPGuides", "APR", "AAP-Classic",
      "AzerothAutoPilot", "Questie", "Guidelime", "WoWPro", "DugiGuidesViewerZ", "AuroraGuide" },
    say = "It leads you from quest to quest with its own arrow and steps. Kina's arrow only shows while you follow a Kina route, so the two only meet when you start one; turn Kina's arrow off to keep the guide's.", keeps = true,
    on = function() return st().routeArrow ~= false end, off = function(v) st().routeArrow = onoff(v); if C.Route and C.Route.Dock then C.Route.Dock() end end },

  { id = "runs", what = "Dungeon entries this hour", addons = { "NovaInstanceTracker" }, say = "Both count your dungeon entries and time your runs. Either is fine; two counters just say the same thing twice.",
    on = function() return st().runTimer ~= false end, off = function(v) st().runTimer = onoff(v); if C.Widget and C.Widget.RefreshRun then pcall(C.Widget.RefreshRun) end end },

  { id = "pickgoal", what = "Pickpocket marks on the minimap", addons = { "KaydeesPockets" }, say = "Both can mark pockets on your minimap. Kina's only show the mobs that carry your Pickpocket Goal.",
    need = function() return C.PickGoal and C.PickGoal.On() and C.PickGoal.Count() > 0 and C.Pockets and C.Pockets.Active and C.Pockets.Active() end,
    on = function() return st().pickMarks ~= false end, off = function(v) st().pickMarks = onoff(v) end },
  { id = "proftitle", what = "Profession window title", addons = { "EllesmereUIBlizzardSkin" }, say = "If the profession's name is covered, that's its Title Row Tabs option: turn it off in its own settings.", keeps = true,
    on = function() return st().craftPrices ~= false end },
}
function U.Overlaps(all)
  local okd = type(st().overlapOk) == "table" and st().overlapOk or {}
  local out = {}
  for _, x in ipairs(U.OVERLAP) do
    local names, dirs = {}, {}
    for _, n in ipairs(x.addons) do if loaded(n) then names[#names + 1] = titleOf(n); dirs[#dirs + 1] = n end end
    local ok, on = pcall(x.on)
    local okn, need = true, true
    if x.need then okn, need = pcall(x.need) end
    on = ok and on and true or false
    local key = x.id .. ":" .. table.concat(names, ",")


    if #names > 0 and ok and okn and need and (on or all) and (all or not okd[key]) then out[#out + 1] = { x = x, names = names, dirs = dirs, key = key, on = on } end
  end
  return out
end


local function myName() return UnitName and UnitName("player") or nil end
local function addonCall(fn, n)
  local f = (C_AddOns and C_AddOns[fn]) or rawget(_G, fn)
  if not f then return false end
  local ok = pcall(f, n, myName())
  local save = (C_AddOns and C_AddOns.SaveAddOns) or rawget(_G, "SaveAddOns")
  if ok and save then pcall(save) end
  return ok
end
function U.CanSwitchAddons() return ((C_AddOns and C_AddOns.DisableAddOn and C_AddOns.EnableAddOn) or rawget(_G, "DisableAddOn")) and true or false end

function U.Off()
  local s, me = st(), myName() or "?"
  s.overlapOff = type(s.overlapOff) == "table" and s.overlapOff or {}
  s.overlapOff[me] = type(s.overlapOff[me]) == "table" and s.overlapOff[me] or {}
  return s.overlapOff[me]
end
function U.SetAddon(n, on)
  if not addonCall(on and "EnableAddOn" or "DisableAddOn", n) then return false end
  if on then U.Off()[n] = nil else U.Off()[n] = titleOf(n) end
  return true
end

C.On("PLAYER_LOGIN", function() if C.settings then for n in pairs(U.Off()) do if loaded(n) then U.Off()[n] = nil end end end end)

function U.NeedsReload()
  for n in pairs(U.Off()) do if loaded(n) then return true end end
  for n in pairs(U.back or {}) do if not loaded(n) then return true end end
  return false
end
local OW, rowsNow = 760, nil
local function answered(r)
  local s = st()
  s.overlapOk = type(s.overlapOk) == "table" and s.overlapOk or {}
  s.overlapOk[r.key] = true
end
local function overlapRow(i)
  local r = O.rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, O); r:SetSize(OW - 40, 48)
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetWidth(5); r.bar:SetPoint("TOPLEFT", 0, -5); r.bar:SetPoint("BOTTOMLEFT", 0, 5)
  r.what = C.Text(r, "OVERLAY", "GameFontHighlight"); r.what:SetPoint("TOPLEFT", 14, -7); r.what:SetWidth(205); r.what:SetJustifyH("LEFT")
  r.who = C.Text(r, "OVERLAY", "GameFontDisableSmall"); r.who:SetPoint("TOPLEFT", r.what, "BOTTOMLEFT", 0, -2); r.who:SetWidth(205); r.who:SetJustifyH("LEFT")
  r.say = C.Text(r, "OVERLAY", "GameFontHighlight"); r.say:SetPoint("LEFT", 230, 0); r.say:SetWidth(OW - 40 - 230 - 254); r.say:SetJustifyH("LEFT")

  local function theirs(on) for _, n in ipairs(r.r.dirs or {}) do U.SetAddon(n, on) end end
  local function choose(sel)
    local d = r.r
    if d.back then U.back = U.back or {}; U.back[d.dir] = true; U.SetAddon(d.dir, true); U.Relist(); return end
    r.sel = sel
    if d.x.off then d.x.off(sel ~= "theirs") end
    if not d.x.keeps then theirs(sel ~= "kina") end
    answered(d)
    if C.RefreshSettings then pcall(C.RefreshSettings) end
    U.DrawOverlaps()
  end
  r.keep = btn(r, "Both", 60, function() choose("keep") end); r.keep:SetPoint("RIGHT", 0, 0)
  r.offB = btn(r, "Use theirs", 88, function() choose("theirs") end); r.offB:SetPoint("RIGHT", r.keep, "LEFT", -4, 0)
  r.onB = btn(r, "Use Kina's", 88, function() choose("kina") end); r.onB:SetPoint("RIGHT", r.offB, "LEFT", -4, 0)
  r.line = r:CreateTexture(nil, "BACKGROUND"); r.line:SetColorTexture(0.2, 0.15, 0.07, 1); r.line:SetHeight(1); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
  O.rows[i] = r
  return r
end
function U.DrawOverlaps()
  if not (O and rowsNow) then return end
  local y = 48 + math.max(14, math.ceil(O.lead:GetStringHeight() or 14)) + 10
  for i, d in ipairs(rowsNow) do
    local r = overlapRow(i)
    r.r = d
    if d.back then

      r.what:SetText(d.name); r.who:SetText("Switched off here"); r.say:SetText("Off for this character. The game's own AddOns list can switch it back on too.")
      r.bar:SetColorTexture(0.5, 0.5, 0.5, 1); r.onB:Hide(); r.offB:Hide(); r.keep:SetText("Turn it back on"); r.keep:SetWidth(130); r.keep:UnlockHighlight()
    else
      local names = table.concat(d.names, " and ")
      r.what:SetText(d.x.what); r.who:SetText("Also: " .. table.concat(d.names, ", ")); r.keep:SetWidth(60)

      local on, off = true, #d.dirs > 0
      if d.x.off then local ok, v = pcall(d.x.on); on = ok and v and true or false end
      for _, n in ipairs(d.dirs) do if not U.Off()[n] then off = false end end
      local sel = (off and on and "kina") or (not on and not off and "theirs") or "keep"
      local canKina = not d.x.keeps and U.CanSwitchAddons()
      r.keep:SetText((d.x.off or canKina) and "Both" or "OK")
      if d.x.off then r.offB:Show() else r.offB:Hide() end
      if canKina then r.onB:Show() else r.onB:Hide() end
      r.onB:ClearAllPoints(); r.onB:SetPoint("RIGHT", d.x.off and r.offB or r.keep, "LEFT", -4, 0)
      for b, k in pairs({ [r.onB] = "kina", [r.offB] = "theirs", [r.keep] = "keep" }) do if k == sel and (d.x.off or canKina or r.sel) then b:LockHighlight() else b:UnlockHighlight() end end
      if sel == "kina" then r.bar:SetColorTexture(0.43, 0.88, 0.42, 1)
        r.say:SetText("Kina's is on. |cffffb84dAll of " .. names .. " switches off|r for this character when you reload, not just this part.")
      elseif sel == "theirs" then r.bar:SetColorTexture(0.43, 0.88, 0.42, 1); r.say:SetText("Kina's is off. You're using " .. names .. " for this.")
      else r.bar:SetColorTexture(1, 0.6, 0.23, 1); r.say:SetText(d.x.say) end
      if d.x.keeps then r.bar:SetColorTexture(0.43, 0.88, 0.42, 1); if on then r.say:SetText(d.x.say) end end
    end
    local h = math.max(46, (r.what:GetStringHeight() or 14) + (r.who:GetStringHeight() or 12) + 18, (r.say:GetStringHeight() or 14) + 16)
    r:SetHeight(h); r:ClearAllPoints(); r:SetPoint("TOPLEFT", O, "TOPLEFT", 20, -y); r:Show()
    y = y + h
  end
  for i = #rowsNow + 1, #O.rows do O.rows[i]:Hide() end
  local wait = U.NeedsReload()
  O.reload:SetShown(wait); O.wait:SetShown(wait)
  O:SetHeight(y + 56)
end

local function listNow(all)
  local out = U.Overlaps(all)
  if all then
    local gone = {}
    for n, nm in pairs(U.Off()) do if not loaded(n) then gone[#gone + 1] = { back = true, dir = n, name = type(nm) == "string" and nm or n } end end
    table.sort(gone, function(a, b) return a.name < b.name end)
    for _, g in ipairs(gone) do out[#out + 1] = g end
  end
  return out
end
function U.Relist() rowsNow = listNow(true); U.DrawOverlaps() end

function U.Check(all)
  rowsNow = listNow(all)
  if #rowsNow == 0 then
    C.Print("Kina Addon Overlap check: " .. (#U.Overlaps(true) == 0 and "nothing overlaps." or "nothing new overlaps.") .. " You're all set.")
    if C.After then C.After(1, T.First) end
    return false
  end
  if not O then
    O = shell("KinaOverlap", OW, 300, "Kina Addon Overlap check"); O.rows = {}
    O.lead = C.Text(O, "OVERLAY", "GameFontHighlight"); O.lead:SetPoint("TOPLEFT", 20, -48); O.lead:SetWidth(OW - 40); O.lead:SetJustifyH("LEFT")
    O.lead:SetText("These addons do the same job as part of Kina. Pick whose you want for each. Kina never changes another addon's settings: \"Use Kina's\" switches the whole addon off for this character.")
    local function close() for _, d in ipairs(rowsNow or {}) do if d.key then answered(d) end end; O:Hide(); if C.After then C.After(1, T.First) end end
    O.done = btn(O, "Done", 92, close); O.done:SetPoint("BOTTOMRIGHT", -20, 18)
    O.reload = btn(O, "Reload now", 110, function() close(); C.Reload() end); O.reload:SetPoint("RIGHT", O.done, "LEFT", -8, 0)
    O.wait = C.Text(O, "OVERLAY", "GameFontHighlight"); O.wait:SetPoint("BOTTOMLEFT", 20, 24); O.wait:SetWidth(OW - 40 - 230); O.wait:SetJustifyH("LEFT")
    O.wait:SetText("|cffffb84dAddons switch on or off at the next reload.|r")
    O.x:SetScript("OnClick", close)
  end
  for _, r in ipairs(O.rows) do r.sel = nil end
  O:Show(); U.DrawOverlaps()
  return true
end
