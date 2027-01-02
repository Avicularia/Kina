-- Kina






local _, C = ...
local GetItemInfo, GetItemIcon = C.GetItemInfo, C.GetItemIcon
function C.WidgetAlpha()
  local a = C.settings and tonumber(C.settings.widgetAlpha)
  return (a and a >= 0.2 and a <= 1) and a or 1
end

function C.ApplyWidgetAlpha(forceSee)
  local wf = _G.KinaWidget
  if not (wf and wf:IsShown()) then return end
  local a = C.WidgetAlpha()



  if math.abs((wf:GetAlpha() or 1) - a) > 0.01 then wf:SetAlpha(a) end
end
local floor = math.floor
local W, H = 300, 212
local w

local GOLD = { 1, 0.63, 0.06 }
local BG = { 0.03, 0.05, 0.11 }
local TILE = { 0.07, 0.10, 0.20 }

local function clock(sec)
  sec = math.max(0, floor(sec or 0))
  return string.format("%d:%02d:%02d", floor(sec / 3600), floor(sec / 60) % 60, sec % 60)
end
local function text(parent, font, justify)

  local fs = C.Text(parent, "OVERLAY", font or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  return fs
end
local function tip(btn, title, body) if C.ButtonTip then C.ButtonTip(btn, title, body) end end
local function smallButton(parent, label, width, onClick, height)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(b) end
  b:SetSize(width, height or 18); b:SetText(label); b:SetScript("OnClick", onClick)
  if b.GetFontString and b:GetFontString() then b:GetFontString():SetFontObject(C.Font and C.Font("GameFontHighlightSmall") or "GameFontHighlightSmall") end
  if C.Skin then C.Skin.Button(b) end
  return b
end

local PRESETS = { 0, 3600, 7200, 10800, 14400 }
local function presetText(sec) return (sec and sec > 0) and (floor(sec / 3600) .. "h timer") or "no timer" end


local function bestDrop(s)
  local bestID, bestV, bestN = nil, 0, 0




  if s.sync and s.sync.chain then
    local ex = C.FarmSync and C.FarmSync.Excluded and C.FarmSync.Excluded(s.sync) or {}
    local cnt, val, who, worth = {}, {}, {}, {}
    for _, ev in ipairs(s.sync.chain) do
      if ev.kind == "L" and not ex[ev.seq] then
        local id, n, sfx, v = (ev.data or ""):match("^(%d*):(%d*):([^:]*):(%-?%d*)$")
        id, n, v = tonumber(id), tonumber(n) or 1, tonumber(v) or 0
        if id and C.LootWorth then
          local k = id .. ":" .. (sfx or "")
          if worth[k] == nil then worth[k] = C.LootWorth(id, (sfx ~= "" and sfx) or nil) end
          v = worth[k]
        end
        if id then
          cnt[id] = (cnt[id] or 0) + n; val[id] = (val[id] or 0) + n * v
          who[id] = who[id] or {}; who[id][ev.origin or "?"] = true
        end
      end
    end
    for id, v in pairs(val) do if v > bestV then bestID, bestV, bestN = id, v, cnt[id] end end

    local names, k = {}, 0
    for nm in pairs(bestID and who[bestID] or {}) do k = k + 1; names[#names + 1] = C.Books.Name(nm) end
    return bestID, bestV, bestN, (k == 1 and names[1]) or (k > 1 and "the group") or nil
  end
  for id, n in pairs(s.items or {}) do
    local v = (C.FarmValue and C.FarmValue(id) or 0) * n
    if v > bestV then bestID, bestV, bestN = id, v, n end
  end
  return bestID, bestV, bestN
end
C.Widget = C.Widget or {}
C.Widget.BestDrop = function(s) return (bestDrop(s)) end
C.Widget.Strip = function() return C.Widget.strip end
local function itemIcon(id)
  if not id then return nil end
  if C_Item and C_Item.GetItemIconByID then local ok, t = pcall(C_Item.GetItemIconByID, id); if ok and t then return t end end
  if GetItemIcon then local ok, t = pcall(GetItemIcon, id); if ok then return t end end
end

local function applyAlpha()
  local c = (C.Skin and C.Skin.On()) and { 0.055, 0.055, 0.06 } or BG


  if w and w.bg then w.bg:SetColorTexture(c[1], c[2], c[3], (C.Skin and C.Skin.On()) and 1 or (C.settings.widgetAlpha or 0.85)) end
end


local function setTile(t, value, sub)
  t.value:SetText(value or "--")
  t.sub:SetText(sub or "")
end






local function atMax()
  local ok, lv = pcall(UnitLevel, "player")
  local okM, mx = pcall(function() return GetMaxPlayerLevel and GetMaxPlayerLevel() end)
  if not ok or not okM or type(lv) ~= "number" or type(mx) ~= "number" then return false end
  return lv >= math.max(60, mx)
end
local function shortXP(n)
  n = math.floor(n or 0)
  if n >= 10000 then return string.format("%.1fk", n / 1000) end
  return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end


local function questGold(s) return (s and s.money and s.money.quest) or 0 end
local function setGained(t, s, net)
  local q = questGold(s)
  local v = (net or 0) + q

  setTile(t, (v < 0 and "-" or "+") .. C.Money(math.abs(v)), q > 0 and ("incl. quests " .. C.Money(q)) or "loot, coin and quests")
end
local function setXPTile(t, s, kills, secs)
  kills = kills or 0
  if atMax() then
    t.label:SetText("KILLS")
    setTile(t, tostring(kills), (secs or 0) >= 60 and string.format("%d / hour", math.floor(kills * 3600 / secs)) or "")
    return
  end
  t.label:SetText("XP / HOUR")
  local xph = (s and (secs or 0) >= 60) and math.floor((s.gameXP or 0) * 3600 / secs) or nil
  setTile(t, xph and shortXP(xph) or "--", kills .. (kills == 1 and " kill" or " kills"))
end

local function refreshPay()
  local due = C.PayDue and C.PayDue()
  if not due then

    local rcv = C.ReceiveDue and C.ReceiveDue()
    if not rcv then w.pay:Hide(); return end
    local near = C.PayInRange and C.PayInRange({ to = rcv.from })
    local who = C.Books.Name(rcv.from)
    w.pay:SetText((near and "Ask " or "|cff9d9d9dAsk ") .. who .. " for " .. C.Money(rcv.amt) .. (near and "" or " (far)|r"))
    w.pay.rcv = rcv
    if near then w.pay:Enable() else w.pay:Disable() end
    w.pay:Show(); return
  end
  w.pay.rcv = nil
  local near = C.PayInRange and C.PayInRange(due)
  local who = C.Books.Name(due.to)
  w.pay:SetText((near and "Pay " or "|cff9d9d9dPay ") .. who .. " " .. C.Money(due.amt) .. (near and "" or " (far)|r"))
  if near then w.pay:Enable() else w.pay:Disable() end
  w.pay:Show()
end


local function brief(cp) cp = math.floor(cp or 0); return C.Money(cp >= 10000 and math.floor(cp / 100) * 100 or cp) end
local lastBest
local function showBest(s)
  local id, v, n, looter = nil, 0, 0, nil
  if s then id, v, n, looter = bestDrop(s) end
  if id then
    local r = C.Item(id)
    w.bestIcon:SetTexture(itemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"); w.bestIcon:Show()
    local nm, tailT = r and r.name or ("item " .. id), (n > 1 and (" x" .. n) or "") .. "  |cffffc54a" .. brief(v) .. "|r"

    local room = (w.best:GetWidth() or 0) > 20 and w.best:GetWidth() or 200
    local function fits(t) w.best:SetText(t); local sw = (w.best.GetUnboundedStringWidth and w.best:GetUnboundedStringWidth()) or w.best:GetStringWidth() or 0; return sw <= room end
    local whose = looter and looter ~= "the group" and ("  |cffcdc2a4" .. looter .. "|r") or ""
    if not (whose ~= "" and fits(nm .. tailT .. whose)) and not fits("|cffe8d5a8Best|r  " .. nm .. tailT) then
      while not fits(nm .. tailT) and nm:find("%s") do nm = nm:gsub("%s+%S*$", "") end
    end
    if lastBest and lastBest ~= id and v >= 10000 then w.flash = 1.5 end
    lastBest = id
  else
    w.bestIcon:Hide(); w.best:SetText(s and "|cffcdc2a4No drops yet|r" or "")
    lastBest = nil
  end
end


local chipIron = false


local function setSub(txt) w.rateSub:SetText(chipIron and "" or txt) end




local function setMode(word, r, g, b, why)
  if not w.mode then return end


  w.mode:SetText(word or ""); w.mode:SetTextColor(r or 1, g or 1, b or 1)
  w.modeWhy = why


  if w.bestFullW then
    local mw = (word or "") ~= "" and ((w.mode:GetStringWidth() or 0) + 8) or 0
    w.best:SetWidth(math.max(w.inBtns and 40 or 60, w.bestFullW - mw))
  end
end
local function layButtons(running)
  if not (w and w.go and w.pause and w.goFull) then return end
  running = running and true or false





  if w.inBtns then
    local compact = (not w.sq) and C.WidgetCompact and C.WidgetCompact()


    local function fit(b, least, most)
      local fs = b:GetFontString()
      local tw = fs and ((fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth()) or 0
      return math.max(least, math.min(most, math.ceil((tw or 0) + 8)))
    end
    w.pause:SetWidth(fit(w.pause, w.pause:GetText() == "Resume" and w.resumeW or w.pauseW, 46))
    w.go:SetWidth(running and fit(w.go, w.stopW, 36) or w.startW)
    if compact then
      w.pause.kinaWasShown = running or nil
      if w.pause:IsShown() then w.pause:Hide() end
    elseif (w.pause:IsShown() and true or false) ~= running then
      if running then w.pause:Show() else w.pause:Hide() end
    end
    w.btnRun = running
    if w.fitH then w.fitH() end
    return
  end
  w.go:SetWidth(running and w.goHalf or w.goFull); w.pause:SetWidth(w.goHalf)
  if w.runsBtn and not w.ironBtns then
    w.runsBtn:ClearAllPoints(); w.runsBtn:SetPoint("LEFT", running and w.pause or w.go, "RIGHT", 4, 0)
  end
  if C.WidgetCompact and C.WidgetCompact() then
    w.pause.kinaWasShown = running or nil
    if w.pause:IsShown() then w.pause:Hide() end
  elseif (w.pause:IsShown() and true or false) ~= running then
    if running then w.pause:Show() else w.pause:Hide() end
  end
  w.btnRun = running
end


local function setRate(txt, perHour)
  w.rate:SetText(txt)
  if not w.rateUnit then return end
  if perHour then
    local sw = (w.rate.GetUnboundedStringWidth and w.rate:GetUnboundedStringWidth()) or w.rate:GetStringWidth() or 0
    w.rateUnit:ClearAllPoints(); w.rateUnit:SetPoint("BOTTOMLEFT", w.rate, "BOTTOMLEFT", math.min(sw, (w.rate:GetWidth() or 190)) + 3, 2)
    w.rateUnit:Show()
  else w.rateUnit:Hide() end
end
local function chip(textv, r, g, b)
  w.chip.text:SetText(textv)
  if chipIron then return end
  w.chip.bg:SetColorTexture(r, g, b, 0.9)
  w.chip:SetWidth(math.max(40, (w.chip.text:GetStringWidth() or 30) + 12))
end





local function panel(title)
  local f = CreateFrame("Frame", nil, w)
  f:SetSize(236, 60); f:EnableMouse(true); f:Hide()
  local fill = f:CreateTexture(nil, "BACKGROUND", nil, -7); fill:SetPoint("TOPLEFT", 1, -1); fill:SetPoint("BOTTOMRIGHT", -1, 1)
  fill:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\bg_texture"); fill:SetVertexColor(0.8, 0.7, 0.6, 1)
  for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.86, 0.6, 0.24, 1)
    t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
  end
  if title then f.head = text(f, "GameFontNormalSmall"); f.head:SetPoint("TOPLEFT", 9, -5); f.head:SetText("|cffffa10f" .. title .. "|r") end
  f.rows = {}
  return f
end
C.Widget.Panel = panel
local strip
local dock
local NOKINA = setmetatable({}, { __mode = "k" })
local function first(n) return n and (tostring(n):match("^([^%-]+)") or tostring(n)) or "" end
local partyStrip
local function buildStrip()
  if strip then return strip end
  strip = panel("Party"); C.Widget.strip = strip
  strip:SetHeight(90)
  local function sb(label, wdt, fn, tipTitle, tipText)
    local b = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
    b:SetSize(wdt, 15); b:SetText(label)
    if b:GetFontString() then b:GetFontString():SetFontObject("GameFontHighlightSmall") end
    if C.Skin and C.Skin.Button then C.Skin.Button(b) end
    b:SetScript("OnClick", fn)
    tip(b, tipTitle, tipText)
    return b
  end
  local function step(d)
    local v = math.max(0.6, math.min(1.2, (C.settings.stripScale or 1) + d))
    C.settings.stripScale = math.floor(v * 10 + 0.5) / 10
    pcall(partyStrip)
  end
  strip.bigger = sb("+", 18, function() step(0.1) end, "Bigger portraits", "Makes the party portraits bigger.")
  strip.bigger:SetPoint("TOPRIGHT", strip, "TOPRIGHT", -6, -3)
  strip.smaller = sb("-", 18, function() step(-0.1) end, "Smaller portraits", "Makes the party portraits smaller.")
  strip.smaller:SetPoint("RIGHT", strip.bigger, "LEFT", -3, 0)
  strip.cells = {}
  for i = 1, 4 do
    local c = CreateFrame("Button", nil, strip); c:SetSize(70, 70)
    c.box = CreateFrame("Frame", nil, c); c.box:SetSize(38, 38); c.box:SetPoint("TOP", 0, -6)
    c.portrait = c.box:CreateTexture(nil, "ARTWORK")
    c.cos = C.Cos.Portrait(c.box, c.portrait)
    c.cos.plate:SetSize(44, 22); C.Cos.Font(c.cos.num, 9, "OUTLINE")
    c.name = C.Text(c, "OVERLAY", "GameFontHighlightSmall"); c.name:SetPoint("BOTTOM", 0, 0); c.name:SetWidth(70)
    if c.name.SetWordWrap then c.name:SetWordWrap(false) end
    local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.67, 0.17, 0.08)

    c:SetScript("OnClick", function(self)
      if not self.who then return end
      if NOKINA[self] then if C.Mentor and C.Mentor.ShareTo then C.Mentor.ShareTo(self.who) end
      elseif C.Profile then C.Profile.Show(self.who) end
    end)
    c:SetScript("OnEnter", function(self)
      if not (GameTooltip and self.who) then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(self.who)
      if NOKINA[self] then
        GameTooltip:AddLine("Doesn't have Kina yet.", 0.62, 0.62, 0.62)
        GameTooltip:AddLine("Click to share Kina in party chat.", 0.25, 0.86, 0.43)
      else
        if C.Cos and C.Cos.IsFounder and C.Cos.IsFounder(self.who) then GameTooltip:AddLine("Kina Founder", 0.47, 0.71, 1) end
        local bcu = C.Cos and C.Cos.BondFor and C.Cos.BondFor(self.who)
        if bcu then GameTooltip:AddLine("Your Kina partner: " .. C.Rep.BondText(bcu) .. "  |cff33ff66+" .. string.format("%.1f", C.Rep.PairBonus(bcu) * 100) .. "%|r", 1, 1, 1) end
        GameTooltip:AddLine("Click for their Kina profile", 1, 1, 1)
      end
      GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    strip.cells[i] = c
  end
  return strip
end
partyStrip = function()
  if not (C.Cos and C.Cos.Portrait) then return end
  local mates = {}
  local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
  local raid = IsInRaid and IsInRaid()
  local me = UnitName and UnitName("player")
  for i = 1, n do
    local u = raid and ("raid" .. i) or ("party" .. i)
    local ok, un = pcall(UnitName, u)
    if ok and un and not (issecretvalue and issecretvalue(un)) and un ~= me and #mates < 4 then mates[#mates + 1] = { u = u, name = first(un) } end
  end
  C.Fly.Set("party", #mates > 0, "Party " .. #mates, nil, tostring(#mates))
  if #mates == 0 or not C.Fly.IsOut("party") then return end
  buildStrip()
  local SW = C.Fly.Wide()
  local cw = SW / 4
  local sc = math.max(0.6, math.min(1.2, C.settings.stripScale or 1))



  local Wd = SW - 8
  local VIS = 86
  if #mates > 0 then sc = math.min(sc, (Wd / #mates) / VIS) end
  strip.head:SetText("|cffffa10fParty (" .. #mates .. ")|r")
  strip:SetHeight(18 + 72 * sc)
  for i, c in ipairs(strip.cells) do
    local m = mates[i]
    if m then

      c:SetScale(sc)
      local slot = math.min(Wd / #mates, math.max(cw * sc, VIS * sc))
      local x0 = (SW - slot * #mates) / 2
      c:ClearAllPoints(); c:SetPoint("TOP", strip, "TOPLEFT", (x0 + slot * (i - 0.5)) / sc, -18 / sc)
      c.who = m.name
      local vis = UnitIsVisible and UnitIsVisible(m.u) and "v" or "f"
      if c.lastUnit ~= m.u .. m.name .. vis then
        if C.Profile and C.Profile.SetPortrait then C.Profile.SetPortrait(c.portrait, m.name) elseif SetPortraitTexture then pcall(SetPortraitTexture, c.portrait, m.u) end
        c.lastUnit = m.u .. m.name .. vis
      end
      local pr = C.Share and C.Share.ProfileOf and C.Share.ProfileOf(m.name)
      local stand = pr and pr.stand
      local sname = type(stand) == "number" and C.Rep and C.Rep.StandingOf(stand) or nil
      local klv = (C.Progress and C.Progress.RingOf and C.Progress.RingOf(pr)) or (pr and pr.kinaLv)
      C.Cos.UpdatePortrait(c.cos, C.Cos.TheirRing(pr, sname or "Unproven"), (klv and klv > 0) and klv or 1, C.Cos.Stars(pr and pr.recruits, C.Cos.LookOf(m.name, pr).star))
      if C.Cos.SetFounder then C.Cos.SetFounder(c.cos, pr and pr.dev) end
      if C.Cos.SetBond then C.Cos.SetBond(c.cos, C.Cos.BondFor(m.name), C.Cos.LookOf(m.name, pr).bond) end
      if klv and klv > 0 then c.cos.plate:Show(); c.cos.num:Show() else c.cos.plate:Hide(); c.cos.num:Hide() end
      NOKINA[c] = (pr == nil) or nil
      if C.Cos.SetPlain then C.Cos.SetPlain(c.cos, pr == nil) end
      c.name:SetText((pr and "|cffffffff" or "|cffcdc2a4") .. m.name .. "|r")
      c:Show()
    else c:Hide(); c.who = nil end
  end
  C.Fly.Fit("party")
end

C.Fly.Add("party", { side = "bottom", icon = C.Fly.ART .. "fly_party", iconSize = 12, frame = buildStrip,
  fill = function() pcall(partyStrip) end,
  tip = function() return "Party", "Everyone in your group, with their Kina profile. Click a portrait to open it." end })





local mailF

local AMBER, GREY, GOLDC = "|cffffb030", "|cffcdc2a4", "|cffffa10f"
local function mailOn() return C.settings.mailGold ~= false end
local function clsHex(cls)
  local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  if not c then return "|cffffd84a" end
  return string.format("|cff%02x%02x%02x", math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255))
end
local function ago(t)
  if not tonumber(t) or t <= 0 then return "never" end
  local d = math.max(0, C.Now() - t)
  if d < 3600 then return math.max(1, math.floor(d / 60)) .. "m ago" end
  if d < 2 * 86400 then return math.floor(d / 3600) .. "h ago" end
  return math.floor(d / 86400) .. " days ago"
end
local function inMins(at)
  local d = (at or 0) - C.Now()
  if d < 60 then return "<1m" end
  return math.ceil(d / 60) .. "m"
end
local function nameOf(id)
  local r = C.Item and C.Item(id)
  return (r and r.name) or (GetItemInfo and GetItemInfo(id)) or ("item " .. tostring(id))
end



local LABEL_O = "|cfff0962a"
local function mailBox(parent)
  local b = CreateFrame("Frame", nil, parent)
  b:SetHeight(18)
  local bg = b:CreateTexture(nil, "BACKGROUND", nil, 2); bg:SetPoint("TOPLEFT", 1, -1); bg:SetPoint("BOTTOMRIGHT", -1, 1)
  bg:SetColorTexture(0.11, 0.075, 0.05, 0.95)
  if bg.SetGradient and CreateColor then pcall(bg.SetGradient, bg, "VERTICAL", CreateColor(0.07, 0.047, 0.03, 0.95), CreateColor(0.13, 0.09, 0.06, 0.95)) end
  for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = b:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.42, 0.29, 0.13, 1)
    t:SetPoint(e[1]); t:SetPoint(e[2]); if e[3] then t:SetHeight(1) else t:SetWidth(1) end
  end
  b.lab = C.Text(b, "OVERLAY", "GameFontNormalSmall"); b.lab:SetPoint("LEFT", 5, 0)
  b.val = C.Text(b, "OVERLAY", "GameFontHighlightSmall"); b.val:SetPoint("LEFT", b.lab, "RIGHT", 5, 0)
  b.sub = C.Text(b, "OVERLAY", "GameFontHighlightSmall"); b.sub:SetPoint("LEFT", b.val, "RIGHT", 4, 0)
  b.val:SetWordWrap(false); b.sub:SetWordWrap(false)
  b.fit = function()
    local sw = (b.sub:GetText() or "") ~= "" and ((b.sub:GetStringWidth() or 0) + 4) or 0
    b:SetWidth(6 + (b.lab:GetStringWidth() or 30) + 5 + (b.val:GetStringWidth() or 30) + sw + 7)
  end
  return b
end
local function buildMail()
  if mailF then return mailF end
  mailF = panel(); C.Widget.mail = mailF
  mailF.boxM = mailBox(mailF); mailF.boxM:SetPoint("TOPLEFT", 5, -5); mailF.boxM.lab:SetText(LABEL_O .. "MAIL|r")
  mailF.boxW = mailBox(mailF); mailF.boxW:SetPoint("LEFT", mailF.boxM, "RIGHT", 4, 0); mailF.boxW.lab:SetText(LABEL_O .. "ON ITS WAY|r")
  local acc = 0
  C.GuardScript(mailF, "OnUpdate", "Widget:420", function(_, el)
    acc = acc + el
    if acc >= 15 then acc = 0; pcall(C.Widget.RefreshMail) end
  end)
  return mailF
end
local function mailRow(i)
  local r = mailF.rows[i]
  if not r then
    r = { l = text(mailF), r = text(mailF, nil, "RIGHT") }
    mailF.rows[i] = r
  end
  local y = -26 - (i - 1) * 13
  r.l:ClearAllPoints(); r.l:SetPoint("TOPLEFT", mailF, "TOPLEFT", 10, y); r.l:SetPoint("TOPRIGHT", mailF, "TOPRIGHT", -120, y)
  r.r:ClearAllPoints(); r.r:SetPoint("TOPRIGHT", mailF, "TOPRIGHT", -10, y); r.r:SetWidth(170)
  return r
end
function C.Widget.RefreshMail()
  if not w then return end
  local F = C.Fly
  F.barMail = mailOn() and true or false
  if not mailOn() then F.Set("mail", false); if C.Fly.HostOf and C.Fly.HostOf() ~= w then F.Layout() end; return end
  local ok, mg = pcall(C.MailGold)
  if not ok or type(mg) ~= "table" then return end
  local me = mg.byKey[C.charKey or "?"]
  do
    local soon, now = nil, C.Now()
    for _, o in ipairs(mg.onway) do if type(o.at) == "number" and o.at > now and (not soon or o.at < soon) then soon = o.at end end
    C.Widget.mailNext = soon
  end
  local myWay, nextAt = 0, nil
  for _, o in ipairs(mg.onway) do if o.ck == C.charKey then myWay = myWay + o.money; nextAt = nextAt or o.at end end
  local here = me and (me.money + me.est) or 0
  local others = C.settings.mailOthers ~= false
  local warn = C.settings.mailWarn ~= false


  local guess = (me and me.est > 0) or myWay > 0
  F.Set("mail", here > 0 or myWay > 0, ((warn and me and me.exp) and AMBER or "|cffffd24a") .. (guess and "~" or "") .. brief(here + myWay) .. "|r")
  if not F.IsOut("mail") then return end
  buildMail()

  mailF.boxM.val:SetText(((me and me.est > 0) and "~" or "") .. C.Money(here) .. ((warn and me and me.exp) and (AMBER .. "  " .. me.exp .. " expiring|r") or ""))
  mailF.boxM.sub:SetText(""); mailF.boxM.fit()
  if myWay > 0 then
    mailF.boxW.val:SetText("|cffffd27a~" .. C.Money(myWay) .. "|r"); mailF.boxW.sub:SetText(GREY .. "in " .. inMins(nextAt) .. "|r")
    mailF.boxW.fit(); mailF.boxW:Show()
  else mailF.boxW:Hide() end

  local room = F.Wide() - 12
  local function width() return (mailF.boxM:GetWidth() or 0) + (mailF.boxW:IsShown() and (5 + (mailF.boxW:GetWidth() or 0)) or 0) end
  if width() > room and mailF.boxW:IsShown() then mailF.boxW.sub:SetText(""); mailF.boxW.fit() end
  if width() > room then mailF.boxM.val:SetText(((me and me.est > 0) and "~" or "") .. C.Money(here)); mailF.boxM.fit() end
  local n = 0


  local function add(l, r)
    n = n + 1; local row = mailRow(n); row.l:SetText(l or ""); row.r:SetText(r or ""); row.l:Show(); row.r:Show()
    local rw = (r and r ~= "" and row.r.GetStringWidth and row.r:GetStringWidth()) or 0
    local y = -26 - (n - 1) * 13
    row.l:SetPoint("RIGHT", mailF, "TOPRIGHT", -(10 + (rw > 0 and rw + 8 or 0)), y)
  end
  do
    add(GREY .. "IN THE MAILBOX|r", "")
    for _, c in ipairs(mg.chars) do
      if (others or c.ck == C.charKey) and (c.money + c.est > 0 or c.ck == C.charKey) then

        add(clsHex(c.class) .. c.name .. "|r", (c.money + c.est > 0) and ((c.est > 0 and "~" or "") .. C.Money(c.money + c.est)) or (GREY .. "no gold|r"))

        local sub = c.read and ("   read " .. ago(c.read) .. " · " .. (c.n or 0) .. " mail" .. ((c.n or 0) == 1 and "" or "s") .. (c.more and (" (+" .. c.more .. " more)") or ""))
          or "   mailbox not opened yet"
        add(GREY .. sub .. "|r",
          (warn and c.exp) and (AMBER .. c.exp .. " expire in " .. math.max(0, math.floor(c.soon or 0)) .. (math.floor(c.soon or 0) == 1 and " day" or " days") .. "|r") or "")
      end
    end
    local way = {}
    for _, o in ipairs(mg.onway) do if others or o.ck == C.charKey then way[#way + 1] = o end end
    if #way > 0 then
      add(GREY .. "ON ITS WAY|r", "")
      for i = 1, math.min(#way, 8) do
        local o = way[i]
        local who = (o.ck ~= C.charKey) and (GREY .. " · " .. (tostring(o.ck):match("^([^%-]+)") or "") .. "|r") or ""
        add(nameOf(o.id) .. " x" .. o.n .. who, "~" .. C.Money(o.money) .. GREY .. " · " .. inMins(o.at) .. "|r")
      end
      if #way > 8 then add(GREY .. "   and " .. (#way - 8) .. " more|r", "") end
    end
  end
  for i = n + 1, #mailF.rows do mailF.rows[i].l:Hide(); mailF.rows[i].r:Hide() end
  mailF:SetHeight(26 + n * 13 + 4)
  F.Fit("mail")
end
C.Fly.Add("mail", { side = "bottom", icon = C.Fly.ART .. "fly_mail", frame = buildMail, fill = function() C.Widget.RefreshMail() end,
  tip = function() return "Mail gold", "The gold waiting in your mailbox and the gold on its way from auctions that sold (it lands an hour after the sale). "
    .. "It updates each time you open a mailbox or your auctions; ~ marks an estimate until the mail is read. Click for each character and each sale." end })





local goalF, goalPick
local function goalOn() return C.settings.goalStrip ~= false end
local function gold100(cp) return C.Money(math.floor((cp or 0) / 100 + 0.5) * 100) end
function C.Widget.GoalPick()
  local FW, H = C.FarmWorth, C.Hot
  if not (FW and FW.Goal and H) then return nil end
  local st = C.settings
  local key = table.concat({ tostring(C.market and C.market.scanTime), tostring(UnitLevel and UnitLevel("player")), tostring(st.goalBelow), tostring(st.goalAbove),
    tostring(st.goalAnywhere), tostring(st.goalWindow), tostring(st.hotElites), tostring(C.charKey), tostring(FW.GoalNpc and FW.GoalNpc()) }, ":")
  if goalPick and (goalPick.key == key or C.session) then return goalPick.g end
  if InCombatLockdown and InCombatLockdown() then return goalPick and goalPick.g end
  if not H.byNpc then return nil end
  local ok, x = pcall(FW.MyGoal)
  goalPick = { key = key, g = ok and x and { consistent = x } or {} }
  return goalPick.g
end
function C.Widget.GoalChanged() goalPick = nil; if C.Widget.RefreshGoal then pcall(C.Widget.RefreshGoal) end end
local function buildGoal()
  if goalF then return goalF end
  goalF = panel("YOUR GOAL"); C.Widget.goal = goalF
  goalF.line = text(goalF)
  goalF.line:Hide()
  return goalF
end
local function goalRow(i)
  local r = goalF.rows[i]
  if not r then
    r = { l = text(goalF), r = text(goalF, nil, "RIGHT"), b = CreateFrame("Button", nil, goalF) }
    if r.l.SetWordWrap then r.l:SetWordWrap(true) end
    r.b:SetScript("OnEnter", function() r.r:SetAlpha(0.75) end); r.b:SetScript("OnLeave", function() r.r:SetAlpha(1) end)
    goalF.rows[i] = r
  end
  return r
end
function C.Widget.RefreshGoal()
  if not w then return end
  local F = C.Fly
  local g = goalOn() and C.Widget.GoalPick() or nil
  local x = g and (g.consistent or g.jackpot)
  F.Set("goal", x and true or false, "Goal")
  if not x or not F.IsOut("goal") then return end
  buildGoal()
  local r0, w0 = x.r, x.w
  goalF.line:SetText(r0.name .. " (" .. r0.lvl .. ")  " .. GREY .. gold100(w0.total) .. " an hour|r")
  local n, y = 0, 20
  local W0 = F.Wide()

  local function add(l, r, fn)
    n = n + 1
    local row = goalRow(n)
    row.r:ClearAllPoints(); row.r:SetPoint("TOPRIGHT", goalF, "TOPRIGHT", -10, -y); row.r:SetText(r or "")
    local rw = (r and r ~= "") and (row.r:GetStringWidth() or 0) + 8 or 0
    row.l:ClearAllPoints(); row.l:SetPoint("TOPLEFT", goalF, "TOPLEFT", 10, -y); row.l:SetWidth(math.max(60, W0 - 20 - rw)); row.l:SetText(l or "")
    row.l:Show(); row.r:Show()
    if fn then
      row.b:ClearAllPoints(); row.b:SetPoint("TOPRIGHT", goalF, "TOPRIGHT", -8, -y + 1); row.b:SetSize(math.max(30, rw), 14)
      row.b:SetScript("OnClick", fn); row.b:Show()
    else row.b:Hide() end
    y = y + math.max(12, math.ceil(row.l:GetStringHeight() or 12)) + 1
  end
  do
    local LINKC = "|cffffb84d"
    local function go(npc) return function() if C.RouteTo then C.RouteTo(npc) end end end
    add("|cffffffff" .. r0.name .. "|r" .. GREY .. " (" .. r0.lvl .. ")|r", LINKC .. "Start route|r", go(r0.npc))
    add("|cffffd24a" .. gold100(w0.total) .. " an hour|r" .. GREY .. ", " .. (r0.zone or "?") .. "|r", GREY .. "sells in " .. C.FarmWorth.Window() .. "h|r")
    if x.jackpot then
      local steady = math.max(0, 1 - (x.jackpotShare or 0)) * (w0.mobs or 0) + (w0.nodes and w0.nodes.total or 0) + (w0.greens or 0)
      add(AMBER .. gold100(steady) .. " of it is steady|r", AMBER .. C.Hot.OneIn(x.jackpot.rate) .. "|r")
    end
    local s = C.session
    if s and s.byNpc and (s.byNpc[r0.npc] or 0) > 0 then
      local sum = C.SessionSummary(s)
      if sum and (sum.secs or 0) >= 60 then add("You're farming it: " .. gold100(sum.perHour) .. " an hour so far", GREY .. clock(sum.secs) .. "|r") end
    end
    if g.backup then add(GREY .. "Backup:|r " .. g.backup.r.name .. "  " .. GREY .. gold100(g.backup.w.total) .. " an hour, " .. (g.backup.r.zone or "?") .. "|r", LINKC .. "Route|r", go(g.backup.r.npc)) end
    if g.jackpot and g.jackpot ~= x then add(GREY .. "Jackpot:|r " .. g.jackpot.r.name .. "  " .. GREY .. gold100(g.jackpot.w.total) .. " an hour on average, " .. (g.jackpot.r.zone or "?") .. "|r", LINKC .. "Route|r", go(g.jackpot.r.npc)) end
    y = y + 2
  end
  for i = n + 1, #goalF.rows do goalF.rows[i].l:Hide(); goalF.rows[i].r:Hide(); goalF.rows[i].b:Hide() end
  goalF:SetHeight(y + 2)
  F.Fit("goal")
end
C.Fly.Add("goal", { side = "bottom", frame = buildGoal, fill = function() C.Widget.RefreshGoal() end,
  tip = function()
    local g = C.Widget.GoalPick() or {}
    local x = g.consistent or g.jackpot
    return "Your goal" .. (x and (": " .. x.r.name) or ""), "The farm you picked in Hot Farms or Farms, with what it pays right now at your own pace. Click for the details and a route."
  end })






local cdF
local GREEN_T = "|cff7CFC00"
local function cdOn() return C.settings.cdStrip ~= false end
local function buildCd()
  if cdF then return cdF end
  cdF = panel("CRAFT COOLDOWNS"); C.Widget.cd = cdF
  local acc = 0
  C.GuardScript(cdF, "OnUpdate", "Widget:614", function(_, el) acc = acc + el; if acc >= 30 then acc = 0; pcall(C.Widget.RefreshCooldowns) end end)
  return cdF
end
C.Widget.CD_ROWS = 22
local function cdRow(i)
  local r = cdF.rows[i]
  if not r then
    r = { l = text(cdF), r = text(cdF, nil, "RIGHT") }; cdF.rows[i] = r

    r.b = CreateFrame("Button", nil, cdF); r.b:SetHeight(13); r.b:SetFrameLevel(cdF:GetFrameLevel() + 3); r.b:Hide()
    r.b:SetScript("OnClick", function(self)
      if self.key == "__more" then cdF.moreReals = not cdF.moreReals
      elseif self.key then cdF.openReal = (cdF.openReal ~= self.key) and self.key or nil; cdF.jump = cdF.openReal end
      C.Widget.RefreshCooldowns()
    end)
  end
  r.b:ClearAllPoints(); r.b:SetPoint("TOPLEFT", cdF, "TOPLEFT", 6, -20 - (i - 1) * 13); r.b:SetPoint("RIGHT", cdF, "RIGHT", -6, 0); r.b.key = nil; r.b:Hide()
  r.l:SetWidth(0)
  local y = -20 - (i - 1) * 13
  r.r:ClearAllPoints(); r.r:SetPoint("TOPRIGHT", cdF, "TOPRIGHT", -10, y)
  r.l:ClearAllPoints(); r.l:SetPoint("TOPLEFT", cdF, "TOPLEFT", 10, y)
  return r
end
function C.Widget.RefreshCooldowns()
  if not w then return end
  local F, CDm = C.Fly, C.Cooldowns
  local list = (cdOn() and CDm) and CDm.List() or {}
  local ready = #list > 0 and #CDm.Ready() or 0

  local new = (cdOn() and CDm) and CDm.Unseen() or {}

  local reals = (cdOn() and CDm and CDm.Reals) and CDm.Reals.Rows(true) or {}
  F.Set("clock", #list + #new + #reals > 0, nil, ready > 0 and "ready" or (#list > 0 and "wait" or nil))
  if #list + #new + #reals == 0 or not F.IsOut("clock") then return end
  buildCd()



  local L = {}
  local function line(l, rt, key, id) L[#L + 1] = { l = l, r = rt or "", key = key, id = id } end
  local k = 0
  for _, e in ipairs(list) do
    if k >= 12 then break end
    k = k + 1
    local left = CDm.Left(e)
    line(clsHex(e.class) .. e.who .. "|r" .. GREY .. " · |r" .. e.name, left == "READY" and (GREEN_T .. "READY|r") or (GREY .. left .. "|r"))
  end
  for _, e in ipairs(new) do
    if k >= 12 then break end
    k = k + 1
    line(clsHex(e.class) .. e.who .. "|r" .. GREY .. " · |r" .. e.name, "|cffcdc2a4open " .. (e.prof or "its window") .. "|r")
  end
  if #reals > 0 then
    local RLm = CDm.Reals
    local about = RLm.Rule() and "" or "~"
    local tnow = C.Now()
    local function when(at) return at <= tnow and (GREEN_T .. "READY|r") or (GREY .. about .. CDm.Left({ ready = at }) .. "|r") end
    line("|cffffc54aREALS|r", "")
    local fresh, freshN = 0, 0
    for _, row in ipairs(reals) do if row.fresh then fresh = fresh + 1; freshN = freshN + row.ready end end
    local who, saidFresh
    for _, row in ipairs(reals) do
      if row.ck ~= who then
        who = row.ck
        local rdy = 0
        for _, r2 in ipairs(reals) do if r2.ck == who then rdy = rdy + r2.ready end end
        line(clsHex(row.class) .. row.who .. "|r", GREEN_T .. rdy .. " ready|r")
      end
      local skip = false
      if row.fresh then
        if not saidFresh then
          saidFresh = true
          line(GREY .. "  " .. ((fresh == #reals or fresh == 12) and "Every dungeon" or (fresh .. " more dungeons")) .. "|r |cffffb84d" .. (cdF.moreReals and "(hide)" or "(show)") .. "|r", GREEN_T .. freshN .. "|r", "__more")
        end
        skip = not cdF.moreReals
      end
      if not skip then
        local key = row.ck .. "|" .. row.dungeon
        line("  " .. row.dungeon, row.ready > 0 and (GREEN_T .. row.ready .. "/" .. row.n .. "|r") or (GREY .. "0/" .. row.n .. " · " .. about .. CDm.Left({ ready = row.next or tnow }) .. "|r"), key, key)
        if cdF.openReal == key then
          for _, b in ipairs(row.bosses) do
            line(GREY .. "     " .. b.name .. (b.n > 1 and (" x" .. b.n) or "") .. "|r", when(b.ready))
          end
        end
      end
    end
  end

  local SHOW = C.Widget.CD_ROWS
  local maxOff = math.max(0, #L - SHOW)
  if cdF.jump then
    for i, x in ipairs(L) do if x.id == cdF.jump then cdF.off = math.max(0, i - 2) end end
    cdF.jump = nil
  end
  cdF.off = math.max(0, math.min(maxOff, cdF.off or 0))
  cdF.maxOff = maxOff
  local n = 0
  local pad = maxOff > 0 and 8 or 0
  for i = cdF.off + 1, math.min(#L, cdF.off + SHOW) do
    n = n + 1
    local x, r = L[i], cdRow(n)
    r.r:ClearAllPoints(); r.r:SetPoint("TOPRIGHT", cdF, "TOPRIGHT", -10 - pad, -20 - (n - 1) * 13)
    r.r:SetText(x.r); r.l:SetText(x.l)
    r.l:SetWidth(math.max(60, F.LW - 26 - pad - ((x.r ~= "") and (r.r:GetStringWidth() or 40) or 0)))
    if r.l.SetWordWrap then r.l:SetWordWrap(false) end
    r.l:Show(); r.r:Show()
    if x.key then r.b.key = x.key; r.b:Show() end
  end
  for i = n + 1, #cdF.rows do cdF.rows[i].l:Hide(); cdF.rows[i].r:Hide(); if cdF.rows[i].b then cdF.rows[i].b:Hide() end end
  cdF:SetHeight(20 + n * 13 + 4)

  if not cdF.bar then
    cdF.track = cdF:CreateTexture(nil, "ARTWORK"); cdF.track:SetColorTexture(0, 0, 0, 0.45); cdF.track:SetWidth(4)
    cdF.bar = cdF:CreateTexture(nil, "OVERLAY"); cdF.bar:SetColorTexture(0.86, 0.6, 0.24, 0.95); cdF.bar:SetWidth(4)
    cdF:EnableMouseWheel(true)
    cdF:SetScript("OnMouseWheel", function(self, d)
      if (self.maxOff or 0) <= 0 then return end
      self.off = math.max(0, math.min(self.maxOff, (self.off or 0) - d * 3))
      C.Widget.RefreshCooldowns()
    end)
  end
  if maxOff > 0 then
    local h = n * 13
    cdF.track:ClearAllPoints(); cdF.track:SetPoint("TOPRIGHT", -4, -20); cdF.track:SetHeight(h); cdF.track:Show()
    local th = math.max(14, h * SHOW / #L)
    cdF.bar:ClearAllPoints(); cdF.bar:SetPoint("TOPRIGHT", -4, -20 - (h - th) * (cdF.off / maxOff)); cdF.bar:SetHeight(th); cdF.bar:Show()
  else cdF.track:Hide(); cdF.bar:Hide() end
  cdF.lines = L
  F.Fit("clock")
end
C.Fly.Add("clock", { side = "left", icon = C.Fly.ART .. "fly_clock", glow = { 0.4, 1, 0.35 }, frame = buildCd, fill = function() C.Widget.RefreshCooldowns() end,
  tip = function()
    local CDm = C.Cooldowns
    local rd = CDm and CDm.Ready() or {}
    local lines = {}
    for i = 1, math.min(3, #rd) do lines[i] = rd[i].who .. ": " .. rd[i].name end
    local new = CDm and CDm.Unseen() or {}
    if #rd == 0 and #new > 0 and #CDm.List() == 0 then
      return "Craft cooldowns", "Kina knows " .. new[1].who .. " can make " .. new[1].name .. " but hasn't seen its cooldown yet. Open " .. (new[1].prof or "that profession") .. " on " .. new[1].who .. " once."
    end
    return #rd > 0 and "Craft cooldown ready" or "Craft cooldowns", (#rd > 0 and (table.concat(lines, "\n") .. (#rd > 3 and ("\nand " .. (#rd - 3) .. " more") or "") .. "\n\n") or "")
      .. "Green: one is ready on one of your characters. Red: all of them are still cooling down. Click for the list."
  end })





local ntF
local AMBER_T = "|cffffb030"
local function buildNotice()
  if ntF then return ntF end
  ntF = panel("FROM THE KINA DEVELOPER"); C.Widget.notice = ntF
  ntF.when = text(ntF, nil, "RIGHT"); ntF.when:SetPoint("TOPRIGHT", -24, -5)
  ntF.text = text(ntF)
  ntF.text:SetPoint("TOPLEFT", 9, -20); ntF.text:SetWidth(C.Fly.LW - 20)
  ntF.text:SetJustifyV("TOP"); ntF.text:SetWordWrap(true)
  if ntF.text.SetMaxLines then ntF.text:SetMaxLines(12) end
  local x = CreateFrame("Button", nil, ntF)
  x:SetSize(16, 16); x:SetPoint("TOPRIGHT", -3, -2)
  x.t = C.Text(x, "OVERLAY", "GameFontNormal"); x.t:SetAllPoints(); x.t:SetText(AMBER_T .. "x|r")
  x:SetScript("OnClick", function()
    local n = C.Net and C.Net.Notice and C.Net.Notice()
    if n then C.db.devNoticeHidden = n.id end
    C.Widget.RefreshNotice()
  end)
  tip(x, "Close", "Hides this notice until the developer sends a new one.")
  ntF.close = x
  return ntF
end
function C.Widget.RefreshNotice()
  if not w then return end
  local F = C.Fly
  local n = C.Net and C.Net.Notice and C.Net.Notice()
  if n and C.db and C.db.devNoticeHidden == n.id then n = nil end
  F.Set("news", n and true or false, nil, "news")
  if not n then if C.settings.flyOpen == "news" then C.settings.flyOpen = nil end; return end
  if C.db.devNoticePopped ~= n.id then C.db.devNoticePopped = n.id; F.Open("news") end
  if not F.IsOut("news") then return end
  buildNotice()
  local age = math.max(0, C.Now() - (tonumber(n.t) or C.Now()))
  ntF.when:SetText(GREY .. (age < 3600 and (math.max(1, math.floor(age / 60)) .. "m ago") or (math.floor(age / 3600) .. "h ago")) .. "|r")
  ntF.text:SetText(n.text)
  ntF:SetHeight(20 + math.max(12, math.ceil(ntF.text:GetStringHeight() or 12)) + 6)
  F.Fit("news")
end

C.Fly.Add("news", { side = "left", icon = C.Fly.ART .. "fly_news", glow = { 1, 0.28, 0.22 }, pulse = { 3.2, 0.12, 0.6 }, frame = buildNotice, fill = function() C.Widget.RefreshNotice() end,
  tip = function() return "A message from the Kina developer", "Click to read it." end })

dock = function() if w then C.Fly.Layout() end end
C.Widget.Dock = function() pcall(dock) end



local function part(name, fn)
  if not fn then return end


  local t0 = debugprofilestop and debugprofilestop()
  local ok, err = pcall(fn)
  if t0 and C.Slow then local dt = debugprofilestop() - t0; if dt >= 4 then C.Slow("widget part: " .. name, dt) end end
  if not ok and C.LogError then C.LogError("widget " .. name, err) end
end







local due = {}
C.Widget.EVERY = { pay = 10, party = 5, mail = 60, goal = 10, cooldowns = 300, notice = 60, share = 5, gather = 30, pockets = 5 }
local FLYOF = { party = "party", mail = "mail", goal = "goal", cooldowns = "clock", notice = "news", share = "share", pockets = "pockets" }
local WAKE = {
  cooldowns = function()
    local CDm = C.Cooldowns
    if not (CDm and CDm.List) then return nil end
    local now, best = C.Now(), nil
    for _, e in ipairs(CDm.List()) do
      local r = type(e) == "table" and tonumber(e.ready)
      if r and r > now and (not best or r < best) then best = r end
    end
    return best and (best - now + 1)
  end,
  mail = function() local at = C.Widget.mailNext; local now = C.Now(); return at and at > now and (at - now + 1) or nil end,
}
local dirty = false
function C.Widget.Dirty(name) dirty = true; if name then due[name] = nil else wipe(due) end end
function C.Widget.Due(name) return due[name] end
local function slow(name, fn, tick)
  if not fn then return end
  local now = C.Now()
  if tick and (due[name] or 0) > now and not (FLYOF[name] and C.Fly and C.Fly.IsOut(FLYOF[name])) then return end
  part(name, fn)
  local every = C.Widget.EVERY[name] or 10
  local ok, wake = pcall(WAKE[name] or function() end)
  wake = ok and tonumber(wake) or nil
  due[name] = now + math.max(1, math.min(every, wake or every))
end
C.Widget.runs = 0
local idleN = 0
function C.RefreshWidget(tick)
  tick = tick == true
  part("minimal", C.Widget.RefreshBare)
  if C.Widget.RefreshBar and not tick then part("bar", C.Widget.RefreshBar) end
  if not (w and w:IsShown()) then return end


  if tick and not C.session and not C.ahOpen and not dirty then
    idleN = idleN + 1
    if idleN % 5 ~= 1 then
      if idleN % 2 == 0 and C.Widget.RefreshPerf then pcall(C.Widget.RefreshPerf) end
      return
    end
  end
  C.Widget.runs = C.Widget.runs + 1
  dirty = false
  slow("pay", refreshPay, tick)
  part("boxes", w.boxes)
  slow("party", partyStrip, tick)
  slow("mail", C.Widget.RefreshMail, tick)
  slow("goal", C.Widget.RefreshGoal, tick)
  slow("cooldowns", C.Widget.RefreshCooldowns, tick)
  slow("notice", C.Widget.RefreshNotice, tick)
  slow("share", C.Widget.RefreshShare, tick)
  slow("gather", C.Widget.RefreshGather, tick)
  if C.WidgetCompact and C.WidgetCompact() then part("compact", C.Widget.ApplyCompact) end
  if C.Widget.RefreshPerf then pcall(C.Widget.RefreshPerf) end

  if C.Widget.RefreshPockets then
    local now = C.Now()
    if not (tick and (due.pockets or 0) > now and not (C.Fly and C.Fly.IsOut("pockets"))) then
      due.pockets = now + C.Widget.EVERY.pockets
      if C.After then C.After(0, function() part("pockets", C.Widget.RefreshPockets) end) else part("pockets", C.Widget.RefreshPockets) end
    end
  end

  if w.scan then
    if C.ahOpen and not w.pay:IsShown() then
      local txt = C.Widget.ScanText(w.sq)
      w.scan:SetText(txt); w.scan:Show()
    else
      w.scan:Hide()
    end
  end
  local s = C.session
  layButtons(s ~= nil)
  if w.sndIcon then w.sndIcon:SetTexture(C.Cos.Tex(C.Volume() == 0 and "sound_off" or "sound_on"))
  elseif chipIron then w.snd:SetText(C.settings.farmSound == false and "|cff888888Muted|r" or "Sound")
  else w.snd:SetText(C.settings.farmSound == false and "|cff888888SND|r" or "SND") end
  if w.rep and C.RepLine then pcall(function() w.rep.text:SetText(C.RepLine() .. (C.ShareData() and "" or " |cff888888paused|r")) end) end
  w.timer:SetText(presetText(C.settings.farmPreset))
  if chipIron then
    local left = s and s.limit and math.max(0, s.limit - C.SessionSecs(s))
    w.timer:SetText(left and (left >= 3600 and string.format("%d:%02d left", floor(left / 3600), floor(left / 60) % 60) or string.format("%d:%02d left", floor(left / 60), left % 60))
      or ((C.settings.farmPreset or 0) > 0 and (floor(C.settings.farmPreset / 3600) .. "h timer") or "No timer"))
    local fs = w.timer:GetFontString()
    if fs then w.timer:SetWidth(math.ceil((fs:GetStringWidth() or 40) + 10)) end
  end
  if s and C.FarmView then
    local v, group, leader = C.FarmView()
    if group then
      w.go:SetText("|cffff8080Stop|r"); w.pause:SetText(s.paused and "Resume" or "Pause")
      if v then
        local secs = math.max(1, v.secs)


        local mine, my = C.SessionSummary(s), math.max(1, C.SessionSecs(s))
        if v.paused then chip("PAUSED", 0.55, 0.42, 0.05); setMode("Paused", 1, 0.77, 0.29)
        elseif v.behind then chip("SYNCING", 0.45, 0.35, 0.05); setMode("Syncing", 1, 0.77, 0.29, "Catching up with the group's numbers.") else
          local n = 0; for _ in pairs(v.members or {}) do n = n + 1 end
          chip(n > 2 and "GROUP" or "DUO", 0.10, 0.35, 0.15); setMode(n > 2 and "Group" or "Duo", 0.56, 0.88, 0.54, "This farm is shared. The numbers here are yours; the group's total is on the farm's page in the Ledger.")
        end
        if not s.sync then setMode("Not shared", 1, 0.5, 0.25, "This farm started before Kina saw your group's Kina. Stop, then Start again to share it.") end
        w.clock:SetText((v.paused and "|cffffc54a" or "|cffffffff") .. clock(secs) .. "|r")
        setRate(my >= 30 and C.Money(mine.perHour) or "|cff9d9d9dmeasuring|r", my >= 30)
        setSub("per hour")
        setGained(w.tNet, s, mine.total)
        setTile(w.tLoot, C.Money(mine.items or 0), "coin " .. C.Money(mine.cash or 0))

        setXPTile(w.tKills, s, v.kills, secs)
        if s.sync then
          local bw = select(4, bestDrop(s))
          w.status:SetText(bw and ("|cff9d9d9dbest drop: " .. (bw == "the group" and "the group's" or (bw .. "'s")) .. "|r") or "|cff9d9d9dshared with the group|r")


        else w.status:SetText("|cffff8040not shared: Stop, then Start again to share|r") end
      else
        chip("WAITING", 0.45, 0.35, 0.05); setMode("Waiting", 1, 0.77, 0.29, "Waiting for " .. tostring(leader) .. "'s numbers.")
        w.clock:SetText("|cff9d9d9d" .. clock(C.SessionSecs(s)) .. "|r")

        local mine, my = C.SessionSummary(s), math.max(1, C.SessionSecs(s))
        setRate(my >= 30 and C.Money(mine.perHour) or "|cff9d9d9dmeasuring|r", my >= 30); setSub("per hour")
        setGained(w.tNet, s, mine.total)
        setTile(w.tLoot, C.Money(mine.items or 0), "coin " .. C.Money(mine.cash or 0))
        setXPTile(w.tKills, s, mine.kills, my)
        w.status:SetText("")
      end
      showBest(s)
      return
    end
  end
  if s then
    local sum = C.SessionSummary(s)
    local secs = C.SessionSecs(s)
    if s.paused then chip("PAUSED", 0.55, 0.42, 0.05); setMode("Paused", 1, 0.77, 0.29) else chip("SOLO", 0.12, 0.25, 0.50); setMode(chipIron and "" or "Solo", 0.56, 0.75, 1) end
    w.clock:SetText((s.paused and "|cffffc54a" or "|cffffffff") .. clock(secs) .. "|r")
    setRate(secs >= 30 and C.Money(sum.perHour) or "|cff9d9d9dmeasuring|r", secs >= 30)
    setSub("per hour")
    setGained(w.tNet, s, sum.total)
    setTile(w.tLoot, C.Money(sum.items or 0), "coin " .. C.Money(sum.cash or 0))
    setXPTile(w.tKills, s, sum.kills, secs)
    w.status:SetText(s.limit and ("|cffbbbbbbtimer ends in " .. clock(s.limit - secs) .. "|r") or "")
    w.go:SetText("|cffff8080Stop|r"); w.pause:SetText(s.paused and "Resume" or "Pause")
    showBest(s)
  else
    chip("READY", 0.20, 0.20, 0.25); setMode("")
    w.pause:SetText("Pause")

    local run = C.FarmSync and C.FarmSync.Running and C.FarmSync.Running()
    w.go:SetText(run and "|cff7CFC00Join|r" or "Start")
    local last = C.db.sessions[1]
    w.clock:SetText("|cffcdc2a4" .. clock(last and ((last.gview and last.gview.secs) or (last.result and last.result.secs)) or 0) .. "|r")
    local g = last and (last.result or last.gview)
    local net = g and ((type(g.net) == "number" and g.net) or g.total) or 0
    local secs = g and math.max(1, g.secs or 1) or 1
    if g then

      setRate(secs >= 60 and ("|cffe0d6bc" .. C.Money(net * 3600 / secs) .. "|r") or "|cff9d9d9d--|r", secs >= 60)
      setSub("last farm")
      setGained(w.tNet, last, net)
      setTile(w.tLoot, C.Money(g.items or 0), "")
      setXPTile(w.tKills, last, g.kills, secs)
    else
      setRate("|cff9d9d9d--|r"); setSub("press Start when you begin farming")
      for _, t in ipairs({ w.tNet, w.tCoin, w.tLoot, w.tKills }) do setTile(t, "--", "") end
    end
    w.status:SetText("")
    w.go:SetText(run and "|cff7CFC00Join|r" or "|cff7CFC00Start|r")
    if run then
      local who = (C.Books and C.Books.Name and C.Books.Name(run.leader)) or tostring(run.leader)
      setSub("|cff7CFC00" .. who .. "'s group farm is running: press Join|r")
      setMode("Join " .. who, 0.49, 0.99, 0, who .. "'s group farm is running: press Join.")
    end
    showBest(nil)


    if false and chipIron and last then
      local who = {}
      for n in pairs(last.split and last.split.incomes or {}) do if not (C.IsMyChar and C.IsMyChar(n)) then who[#who + 1] = C.Books and C.Books.Name(n) or n end end
      w.best:SetText("|cffe8d5a8Last farm" .. (#who == 1 and (" with " .. who[1]) or #who > 1 and (" with " .. #who .. " others") or "") .. "|r")
    end
  end
end


local refresh0 = C.RefreshWidget
function C.RefreshWidget(tick)
  refresh0(tick)
  if w and chipIron and (w.scan:IsShown() or w.pay:IsShown()) then w.best:Hide(); w.bestIcon:Hide()
  elseif w and chipIron and not (C.WidgetCompact and C.WidgetCompact()) then w.best:Show() end
end

local function makeTile(parent, label, x, y, width)
  local t = CreateFrame("Frame", nil, parent)
  t:SetSize(width, (C.Skin and C.Skin.On()) and 44 or 38); t:SetPoint("TOPLEFT", x, y)
  local bg = t:CreateTexture(nil, "BACKGROUND", nil, 1); bg:SetAllPoints(); bg:SetColorTexture(TILE[1], TILE[2], TILE[3], 0.9)
  local top = t:CreateTexture(nil, "BORDER"); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1)
  top:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)

  local iron = C.Skin and C.Skin.On()
  if iron then bg:Hide(); top:Hide(); C.Skin.Tile(t, 5) end
  t.label = text(t, "GameFontDisableSmall", "CENTER"); t.label:SetPoint("TOP", 0, iron and -5 or -3); t.label:SetText(label)
  t.value = text(t, "GameFontHighlight", "CENTER"); t.value:SetPoint("CENTER", 0, -1); t.value:SetWidth(width - (iron and 10 or 4))
  t.sub = text(t, "GameFontDisableSmall", "CENTER"); t.sub:SetPoint("BOTTOM", 0, iron and 5 or 2); t.sub:SetWidth(width - (iron and 10 or 4))
  if t.sub.SetFont then local f, _, fl = t.sub:GetFont(); if f then t.sub:SetFont(f, 8 * (C.TextScale and C.TextScale() or 1), fl) end end

  for _, fs in ipairs({ t.label, t.value, t.sub }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end
  return t
end

local function build()
  local ironLook = C.Skin and C.Skin.On()
  if ironLook then W = 324 end
  w = CreateFrame("Frame", "KinaWidget", UIParent)
  C.Fly.Host(w)

  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(0.2, function() if C.ApplyWidgetAlpha then pcall(C.ApplyWidgetAlpha) end end)
  end
  local DY = ironLook and 8 or 0
  w:SetSize(W, H + DY); w:SetFrameStrata((C.KeepOnTop and C.KeepOnTop()) and "HIGH" or "MEDIUM")
  C.RestorePos(w, "widget", "TOP", UIParent, "TOP", 0, -120)
  if C.Cos and C.Cos.Glow then pcall(C.Cos.Glow, w, 8) end

  local handle
  if ironLook then
    handle = CreateFrame("Frame", nil, w)
    handle:SetPoint("TOPLEFT", 0, 0); handle:SetSize(206, 26)
    handle:SetFrameLevel(w:GetFrameLevel() + 1)
  end
  C.MakeDraggable(w, "widget", handle, function() if dock then pcall(dock) end end)


  if C.ScaleGrip then w.grip = C.ScaleGrip(w, "widgetScale", 0.4, 4) end
  w.bg = w:CreateTexture(nil, "BACKGROUND"); w.bg:SetAllPoints()
  local iron = C.Skin and C.Skin.On()
  local function edge(p1, p2, horiz, a)
    if iron then return end
    local t = w:CreateTexture(nil, "BORDER"); t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], a or 0.85)
    t:SetPoint(p1); t:SetPoint(p2)
    if horiz then t:SetHeight(1) else t:SetWidth(1) end
  end
  edge("TOPLEFT", "TOPRIGHT", true); edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
  edge("TOPLEFT", "BOTTOMLEFT", false); edge("TOPRIGHT", "BOTTOMRIGHT", false)

  if iron then
    C.Skin.Frame(w, 14, false)


    local rl = w:CreateTexture(nil, "ARTWORK"); rl:SetPoint("TOPLEFT", 5, -25); rl:SetPoint("TOPRIGHT", -5, -25)
    rl:SetHeight(1); rl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.45)
  end

  local bar = w:CreateTexture(nil, "ARTWORK"); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(22)
  bar:SetColorTexture(0.09, 0.15, 0.36, 0.95)
  if bar.SetGradient and CreateColor then pcall(bar.SetGradient, bar, "VERTICAL", CreateColor(0.05, 0.08, 0.20, 0.95), CreateColor(0.12, 0.20, 0.45, 0.95)) end
  local rule = w:CreateTexture(nil, "ARTWORK"); rule:SetPoint("TOPLEFT", 1, -23); rule:SetPoint("TOPRIGHT", -1, -23)
  rule:SetHeight(1); rule:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.8)
  if iron then bar:Hide(); rule:Hide() end
  applyAlpha()

  local icon = w:CreateTexture(nil, "OVERLAY"); icon:SetSize(18, 18); icon:SetPoint("TOPLEFT", 4, -3)
  icon:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  local title = C.Text(w, "OVERLAY", "GameFontNormal"); title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
  title:SetText("KINA")

  w.chip = CreateFrame("Frame", nil, w); w.chip:SetSize(44, iron and 18 or 14); w.chip:SetPoint("LEFT", title, "RIGHT", 6, 0)
  w.chip.bg = w.chip:CreateTexture(nil, "ARTWORK"); w.chip.bg:SetAllPoints()
  w.chip.text = text(w.chip, "GameFontHighlightSmall", "CENTER"); w.chip.text:SetPoint("CENTER", 0, 0)
  if iron then w.chip.bg:Hide(); chipIron = true end

  w.rep = CreateFrame("Button", nil, w); w.rep:SetSize(70, 16); w.rep:SetPoint("LEFT", w.chip, "RIGHT", 6, 0)
  w.rep:SetFrameLevel(w:GetFrameLevel() + 5)
  w.rep.text = text(w.rep, "GameFontHighlightSmall", "LEFT"); w.rep.text:SetPoint("LEFT", 0, 0)
  w.rep:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    if C.TipOwner then C.TipOwner(self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") end
    if C.RenownTip then C.RenownTip() end
    GameTooltip:Show()
  end)
  w.rep:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  local close = smallButton(w, "x", 20, function() C.ShowWidget(false) end); close:SetPoint("TOPRIGHT", -2, -2)
  tip(close, "Hide", "Hides the widget. /kina widget (or the minimap button) brings it back; a running farm keeps going.")
  local alpha = smallButton(w, "%", 22, function()
    local a = (C.settings.widgetAlpha or 0.85) + 0.15
    if a > 1.0 then a = 0.35 end
    C.settings.widgetAlpha = a; applyAlpha()
  end); alpha:SetPoint("RIGHT", close, "LEFT", -2, 0)
  tip(alpha, "Background", "Click to make the background more or less see-through.")

  local vpop
  local function volumePopup(anchor)
    if vpop and vpop:IsShown() then vpop:Hide(); return end
    if not vpop then
      vpop = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
      vpop:SetSize(46, 150); vpop:SetFrameStrata("TOOLTIP"); vpop:EnableMouse(true)
      if vpop.SetBackdrop then
        vpop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        vpop:SetBackdropColor(0.06, 0.05, 0.04, 0.96); vpop:SetBackdropBorderColor(0.94, 0.58, 0.03, 1)
      end
      vpop.pct = C.Text(vpop, "OVERLAY", "GameFontHighlightSmall"); vpop.pct:SetPoint("BOTTOM", 0, 8)


      local lastVol, token = C.Volume(), 0
      local sb = C.Skin and C.Skin.Scrollbar and C.Skin.Scrollbar(vpop, function(v)
        C.SetVolume(4 - v); vpop.pct:SetText(C.Volume() == 0 and "|cff888888mute|r" or ((C.Volume() * 25) .. "%"))
        if C.Volume() ~= lastVol then
          lastVol = C.Volume(); token = token + 1
          local mine = token
          C.After(0.35, function() if mine == token and C.Volume() > 0 then C.PlayCue("paid") end end)
        end
        C.RefreshWidget()
      end)
      if sb then sb:SetPoint("TOP", 0, -10); sb:SetHeight(108) end
      vpop.sb = sb
      C.GuardScript(vpop, "OnUpdate", "Widget:492", function(self)

        if self:IsMouseOver(8, -8, -8, 8) or (anchor and anchor:IsMouseOver()) then self.away = 0
        else self.away = (self.away or 0) + 1; if self.away > 90 then self:Hide() end end
      end)
    end
    vpop:ClearAllPoints(); vpop:SetPoint("TOP", anchor, "BOTTOM", 0, -2)
    if vpop.sb then vpop.sb:KinaSet(4, 4 - C.Volume()) end
    vpop.pct:SetText(C.Volume() == 0 and "|cff888888mute|r" or ((C.Volume() * 25) .. "%"))
    vpop.away = 0; vpop:Show()
  end
  w.snd = smallButton(w, "SND", 36, function(self) volumePopup(self) end); w.snd:SetPoint("RIGHT", alpha, "LEFT", -2, 0)
  tip(w.snd, "Volume", "Kina's sound volume: drag the slider down to quiet it, all the way down to mute.")


  w.rate = text(w, "GameFontNormalLarge", "LEFT"); w.rate:SetPoint("TOPLEFT", 10, -30); w.rate:SetWidth(180)
  w.rateUnit = text(w, "GameFontNormal", "LEFT"); w.rateUnit:SetText("/h"); w.rateUnit:SetTextColor(0.85, 0.72, 0.45); w.rateUnit:Hide()
  if w.rate.SetFont then local f, _, fl = w.rate:GetFont(); if f then w.rate:SetFont(f, 20 * (C.TextScale and C.TextScale() or 1), fl or "OUTLINE") end end
  w.rateSub = text(w, "GameFontHighlightSmall", "LEFT"); w.rateSub:SetPoint("TOPLEFT", 10, -54); w.rateSub:SetWidth(190)
  w.clock = text(w, "GameFontNormalLarge", "RIGHT"); w.clock:SetPoint("TOPRIGHT", -10, -30); w.clock:SetWidth(100)
  w.timer = smallButton(w, "no timer", 74, function()
    local cur, nextP = C.settings.farmPreset or 0, 0
    for i, p in ipairs(PRESETS) do if p == cur then nextP = PRESETS[i % #PRESETS + 1] end end
    C.settings.farmPreset = nextP

    if C.session then C.session.limit = nextP > 0 and (C.SessionSecs(C.session) + nextP) or nil end
    C.RefreshWidget()
  end); w.timer:SetPoint("TOPRIGHT", -8, -50)
  w.timer:Hide()


  local tw, gap, x0 = ironLook and 74 or 68, 4, 8
  w.tNet = makeTile(w, "NET LOOTED", x0, -72, tw)
  w.tCoin = makeTile(w, "NET GAINED", x0 + (tw + gap), -72, tw)
  w.tLoot = makeTile(w, "LOOT", x0 + (tw + gap) * 2, -72, tw)
  w.tKills = makeTile(w, "XP / HOUR", x0 + (tw + gap) * 3, -72, tw)
  w.tParty = makeTile(w, "PARTY", x0, -72, tw); w.tParty:Hide()


  w.tCoin:Hide(); w.tLoot:Hide()
  local full = tw * 4 + gap * 3
  local nw = math.floor(full * 0.6)
  w.tNet:SetWidth(nw); w.tNet.value:SetWidth(nw - 6); w.tNet.sub:SetWidth(nw - 6)
  w.tKills:ClearAllPoints(); w.tKills:SetPoint("TOPLEFT", x0 + nw + gap * 2, -72); w.tKills:SetWidth(full - nw - gap * 2)
  w.tKills.value:SetWidth(full - nw - gap * 2 - 6); w.tKills.sub:SetWidth(full - nw - gap * 2 - 6)
  for _, tl in ipairs({ w.tNet, w.tKills }) do if tl.value.SetFont then local f, _, fl = tl.value:GetFont(); if f then tl.value:SetFont(f, 16, fl) end end end


  w.bestIcon = w:CreateTexture(nil, "OVERLAY"); w.bestIcon:SetSize(16, 16); w.bestIcon:SetPoint("TOPLEFT", 10, -116 - DY)
  w.best = text(w, "GameFontHighlightSmall", "LEFT"); w.best:SetPoint("LEFT", w.bestIcon, "RIGHT", 5, 0); w.best:SetWidth(W - 40)
  w.status = text(w, "GameFontHighlightSmall", "LEFT"); w.status:SetPoint("TOPLEFT", 10, -135 - DY); w.status:SetWidth(W - 20)

  w.status:SetWidth(W - 20 - 84)
  w.perf = text(w, "GameFontDisableSmall", "RIGHT"); w.perf:SetPoint("TOPRIGHT", w, "TOPRIGHT", -10, -135 - DY); w.perf:SetWidth(84)
  for _, fs in ipairs({ w.rate, w.rateSub, w.clock, w.best, w.status, w.perf }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end


  w.go = CreateFrame("Button", nil, w, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(w.go) end
  w.go:SetSize(ironLook and 100 or 96, 26); w.go:SetPoint("BOTTOMLEFT", 8, 8)
  if C.Skin then C.Skin.Button(w.go) end
  w.go:SetScript("OnClick", function()
    if C.session then C.StopSession() else C.StartSession() end
  end)
  tip(w.go, "Start / Stop", "Start a farm here (your duo partner gets a Join popup). Stop ends it for everyone in the shared farm.")
  w.pause = smallButton(w, "Pause", ironLook and 64 or 60, function() if C.session then C.PauseSession() end; C.RefreshWidget() end, 26)
  w.pause:SetPoint("LEFT", w.go, "RIGHT", 4, 0)
  tip(w.pause, "Pause", "Stops the clock and leaves out anything looted until you resume (a trip to town, a break). Pauses your partner's widget too.")
  local runs = smallButton(w, "Log", ironLook and 60 or 56, function() if C.OpenFarmLog then C.OpenFarmLog() else C.Toggle("Session") end end, 26)
  runs:SetPoint("LEFT", w.pause, "RIGHT", 4, 0)
  tip(runs, "Farm log", "Every kill, drop and coin this farm counted, newest first. Right-click a line to leave it out.")
  local function openKina()

    if C.Feedback and C.Feedback.Unread and C.Feedback.Unread() > 0 and C.Feedback.OpenPopup then C.Feedback.OpenPopup(); return end


    local u = C.UI or C.ui
    if u and u.frame and u.frame:IsShown() then C.Toggle() return end
    if u then u.youWho = nil end
    C.Toggle("You")
  end
  w.openKina = openKina
  local hide = smallButton(w, "Kina", ironLook and 68 or 64, openKina, 26)
  w.goFull, w.goHalf = (ironLook and 100 or 96) + 4 + (ironLook and 64 or 60), math.floor(((ironLook and 100 or 96) + (ironLook and 64 or 60)) / 2)
  w.kinaBtn = hide
  w.runsBtn = runs
  hide:SetPoint("LEFT", runs, "RIGHT", 4, 0)
  tip(hide, "Kina", "Opens the main Kina window: dungeons, farms, Hot and skill-up plans.")

  w.pay = smallButton(w, "Pay", W - 16, function(_, btn)

    if btn == "RightButton" then
      local due = w.pay.rcv or (C.PayDue and C.PayDue())
      if due and due.s and C.OpenLedgerFarm then C.OpenLedgerFarm(due.s) end
      return
    end
    if w.pay.rcv then if C.RequestSettle then C.RequestSettle(w.pay.rcv) end
    elseif C.PayStart then C.PayStart(C.PayDue and C.PayDue()) end
  end, (C.Skin and C.Skin.On()) and 24 or 20)
  w.pay:SetPoint("BOTTOMLEFT", 8, 38); w.pay:Hide()

  w.scan = smallButton(w, "Scan AH", W - 16, function() if C.StartScanLoop then C.StartScanLoop() end; C.RefreshWidget() end,
    (C.Skin and C.Skin.On()) and 24 or 20)
  w.scan:SetPoint("BOTTOMLEFT", 8, 38); w.scan:Hide()
  w.scan:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    if C.TipOwner then C.TipOwner(self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") end
    GameTooltip:AddLine("Auction house scan", 1, 0.82, 0)
    GameTooltip:AddLine("Kina prices your loot from auction scans: yours, or a groupmate's shared scan, whichever is newest.", 1, 1, 1, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(C.ScanSourceText and C.ScanSourceText() or "no scan yet", 0.31, 0.76, 0.97, true)
    GameTooltip:AddLine("Click to scan now; Kina then rescans every 15 minutes (the game's limit) while the auction house is open.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  w.scan:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  w.pay:RegisterForClicks("LeftButtonUp", "RightButtonUp")




  if ironLook then
    local FONT = STANDARD_TEXT_FONT or (GameFontNormal and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
    local function fx(fs, size, justify)
      if not (fs and fs.SetFont) then return end
      fs:SetFont(FONT, size, "")
      if fs.SetShadowOffset then fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 1) end
      if justify then fs:SetJustifyH(justify) end
    end
    local function place(f, point, x, y) f:ClearAllPoints(); f:SetPoint(point, w, point, x, y) end









    W = 112
    local IH = 98
    w:SetSize(W, IH)

    icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 10, -5); icon:SetSize(18, 18)
    fx(title, 14); title:SetText("Kina"); title:SetTextColor(1, 0.73, 0.14)
    title:ClearAllPoints(); title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    w.chip.text:Hide()

    w.rep:ClearAllPoints(); w.rep:SetPoint("TOPLEFT", w, "TOPLEFT", 8, -3); w.rep:SetSize(70, 22)
    w.rep.text:Hide()
    alpha:Hide()
    close:Hide()
    local x = CreateFrame("Button", nil, w, "UIPanelCloseButton")
    x:SetSize(20, 20); x:SetPoint("TOPRIGHT", w, "TOPRIGHT", 1, -3); x:SetFrameLevel(w:GetFrameLevel() + 47)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(w, x) end
    x:SetScript("OnClick", function() C.ShowWidget(false) end)
    tip(x, "Hide", "Hides the widget. /kina widget (or the minimap button) brings it back; a running farm keeps going.")


    icon:Hide(); title:Hide()



    local capSkin = C.Skin and C.Skin.Current and C.Skin.SKINS and (C.Skin.SKINS[C.Skin.Current() or ""] or {}).winter == "cap"


    local PW, PH, PY = 72, 21, -13
    local plate = CreateFrame("Frame", nil, w); plate:SetSize(PW, PH); plate:SetPoint("CENTER", w, "TOP", 1, PY)

    if w.grip then w.grip:SetSize(14, 14); w.grip:ClearAllPoints(); w.grip:SetPoint("CENTER", w, "BOTTOMRIGHT", 2, -2) end
    w.plate, w.plateY, w.plateW, w.plateH = plate, PY, PW, PH
    plate:SetFrameLevel(w:GetFrameLevel() + 45)
    local pt = plate:CreateTexture(nil, "ARTWORK"); pt:SetAllPoints(); pt:SetTexture(C.Cos and C.Cos.Tex("kina_nameplate") or nil)
    pt:SetTexCoord(0, 1, 0, 295 / 512)
    if C.DragBy then C.DragBy(w, plate) end


    do
      local dx, dy
      plate:HookScript("OnMouseDown", function(_, btn)
        dx, dy = nil, nil
        if btn == "LeftButton" and GetCursorPosition then dx, dy = GetCursorPosition() end
      end)
      plate:HookScript("OnMouseUp", function(_, btn)
        if btn ~= "LeftButton" then return end
        local x, y = nil, nil
        if GetCursorPosition then x, y = GetCursorPosition() end
        if dx and x and (math.abs(x - dx) > 4 or math.abs(y - dy) > 4) then return end
        openKina()
      end)
      w.plateClick = function() openKina() end
    end




    if C.DragBy and not w.topGrips then
      w.topGrips = {}
      for i, side in ipairs({ "LEFT", "RIGHT" }) do
        local g = CreateFrame("Frame", nil, w)



        if side == "LEFT" then g:SetPoint("TOPLEFT", w, "TOPLEFT", -10, 14); g:SetPoint("BOTTOMRIGHT", w, "TOP", 0, -4)
        else g:SetPoint("TOPLEFT", w, "TOP", 0, 14); g:SetPoint("BOTTOMRIGHT", w, "TOPRIGHT", -20, -4) end
        g:SetFrameLevel(w:GetFrameLevel() + 44)
        C.DragBy(w, g)
        w.topGrips[i] = g
        w.topGripGap = 0
      end
    end
    plate.kinaNoAlert = true
    if C.Cos and C.Cos.PlaqueFX then pcall(C.Cos.PlaqueFX, plate, PW, PH, 0, true) end
    local coin = CreateFrame("Button", nil, plate)
    coin:SetPoint("TOPLEFT", plate, "TOPLEFT", PW * 0.02, -PH * 0.18); coin:SetSize(PW * 0.21, PH * 0.75)
    coin:SetFrameLevel(plate:GetFrameLevel() + 4)
    local chl = coin:CreateTexture(nil, "HIGHLIGHT"); chl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    chl:SetBlendMode("ADD"); chl:SetPoint("TOPLEFT", -3, 3); chl:SetPoint("BOTTOMRIGHT", 3, -3)
    coin:SetScript("OnClick", function() openKina() end)
    tip(coin, "Kina", "Click the logo to open Kina's main window.")
    w.coinBtn = coin

    plate:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      if C.TipOwner then C.TipOwner(self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") end
      if C.RenownTip then C.RenownTip() end
      GameTooltip:Show()
    end)
    plate:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    w.rep:Hide()
    w.snd:SetSize(15, 15); w.snd:ClearAllPoints(); w.snd:SetPoint("TOPLEFT", w, "TOPLEFT", 4, -6)
    w.snd:SetFrameLevel(w:GetFrameLevel() + 40)
    for _, k in ipairs({ "Left", "Middle", "Right" }) do local t = w.snd[k]; if t and t.Hide then t:Hide() end end
    if w.snd.GetNormalTexture and w.snd:GetNormalTexture() then w.snd:GetNormalTexture():SetAlpha(0) end
    if w.snd.GetPushedTexture and w.snd:GetPushedTexture() then w.snd:GetPushedTexture():SetAlpha(0) end
    w.sndIcon = w.snd:CreateTexture(nil, "OVERLAY"); w.sndIcon:SetSize(13, 13); w.sndIcon:SetPoint("CENTER")
    local sk = w.snd.kinaSkin
    if type(sk) == "table" and rawget(sk, "fill") then sk.fill:Hide(); for _, t in ipairs(rawget(sk, "rim") or {}) do t:Hide() end end


    if type(sk) == "table" and rawget(sk, "shine") then sk.shine:Hide() end
    if w.snd:GetFontString() then w.snd:GetFontString():Hide() end
    if handle then
      handle:SetSize(W, 26)
      handle:EnableMouse(true)

    end



    w.tRate = CreateFrame("Frame", nil, w); w.tRate:SetPoint("TOPLEFT", w, "TOPLEFT", 5, -28); w.tRate:SetSize(W - 10, 20)
    if C.Skin.Tile then C.Skin.Tile(w.tRate, 3) end
    w.rate:SetParent(w.tRate); if w.rateUnit then w.rateUnit:SetParent(w.tRate) end
    w.rate:ClearAllPoints(); w.rate:SetPoint("LEFT", w.tRate, "LEFT", 6, 0); fx(w.rate, 12); w.rate:SetWidth(90)
    if w.rateUnit then fx(w.rateUnit, 8); w.rateUnit:SetTextColor(0.9, 0.79, 0.55) end
    w.rateSub:Hide()
    fx(w.clock, 9.5, "RIGHT"); w.clock:SetWidth(46)


    local gap, x0, ty, full = 2, 5, -50, W - 10
    w.tCoin:Hide(); w.tLoot:Hide()



    local partyAt, partyV = -99, 0
    w.boxes = function()
      local solo = atMax()
      local ps = C.session or (C.db.sessions and C.db.sessions[1])
      local party = C.PartyShown and C.PartyShown(ps) or false
      if party and C.WidgetCompact and C.WidgetCompact() then party = false end
      if party then
        if C.Now() - partyAt >= 5 then partyAt = C.Now(); partyV = C.PartyTotal(ps) end
        w.tParty.value:SetText(C.Money(partyV))
      end
      local key = (solo and "max" or "xp") .. (party and "+party" or "")
      if w.boxKey == key then return end
      w.boxKey = key; w.boxSolo = solo
      local list = { w.tNet }
      if party then list[#list + 1] = w.tParty end
      if not solo then list[#list + 1] = w.tKills end
      w.tParty:Hide(); w.tKills:Hide()
      local n = #list



      local labels = n >= 2
      local bh = labels and 26 or 20
      local half = math.floor((full - gap) / 2)
      for i, tl in ipairs(list) do
        local tw = (n == 1) and 60 or half
        local bx = (i == 2) and (x0 + half + gap) or x0
        local by = (i == 3) and (ty - bh - 2) or ty
        tl:Show()
        tl:ClearAllPoints(); tl:SetPoint("TOPLEFT", w, "TOPLEFT", bx, by); tl:SetSize(tw, bh)


        local sk = rawget(tl, "kinaSkin")
        if type(sk) == "table" and sk.border ~= 3 and sk.Layout then sk.border = 3; pcall(sk.Layout, sk) end
        fx(tl.label, 6.5, "CENTER"); tl.label:ClearAllPoints(); tl.label:SetPoint("TOP", tl, "TOP", 0, -4)
        tl.label:SetTextColor(0.91, 0.84, 0.66)
        if labels then tl.label:Show() else tl.label:Hide() end
        fx(tl.value, 9.5, "CENTER"); tl.value:ClearAllPoints()
        if labels then tl.value:SetPoint("BOTTOM", tl, "BOTTOM", 0, 4) else tl.value:SetPoint("CENTER", tl, "CENTER", 0, 0) end
        tl.value:SetWidth(tw - 6)
        if tl.value.SetWordWrap then tl.value:SetWordWrap(false) end
        tl.sub:Hide()
      end
      w.clock:ClearAllPoints()
      if n == 2 then w.clock:SetPoint("RIGHT", w, "TOPRIGHT", -6, -38); w.tRate:SetWidth(66); fx(w.rate, 11); w.rate:SetWidth(56)
      else w.clock:SetPoint("RIGHT", w, "TOPRIGHT", -6, ((n == 3) and (ty - bh - 2) or ty) - bh / 2); w.tRate:SetWidth(full); fx(w.rate, 12); w.rate:SetWidth(90) end
      w.sqBoxes, w.sqExtra = n, (labels and 6 or 0) + ((n == 3) and (bh + 2) or 0)
      if w.fitH then w.fitH() end
      w.tNet.label:SetText(party and "YOU" or "LOOTED")
      w.tParty.label:SetText("PARTY")
      partyAt = -99
      if party then partyV = C.PartyTotal(ps); partyAt = C.Now(); w.tParty.value:SetText(C.Money(partyV)) end
    end
    w.boxes()
    for _, t in ipairs({ { w.tNet, "Looted", "What you made: your loot, coin and quests, minus what you used. Items count at their best price: auction house, vendor or disenchant." },
      { w.tParty, "Party", "What your whole party made this farm: everyone's loot and coin that Kina saw, yours included. Your own is in the box beside it." },
      { w.tKills, "XP / hour", "Your character's experience an hour on this farm." } }) do
      local tl = t[1]
      if tl.EnableMouse then
        tl:EnableMouse(true)
        tl:SetScript("OnEnter", function(self)
          if not GameTooltip then return end
          if C.TipOwner then C.TipOwner(self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") end
          GameTooltip:AddLine(t[2], 1, 0.82, 0); GameTooltip:AddLine(t[3], 1, 1, 1, true)
          local q = tl == w.tNet and tostring(tl.sub:GetText() or "") or ""
          if q:find("incl. quests", 1, true) then GameTooltip:AddLine(q, 1, 0.82, 0.3) end
          GameTooltip:Show()
        end)
        tl:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      end
    end

    w.bestIcon:ClearAllPoints(); w.bestIcon:SetPoint("TOPLEFT", w, "TOPLEFT", 13, -112); w.bestIcon:SetSize(17, 17)
    fx(w.best, 11.5); w.best:SetWidth(W - 13 - 17 - 5 - 12); w.bestFullW = W - 13 - 17 - 5 - 12

    w.mode = C.Text(w, "OVERLAY", "GameFontHighlightSmall"); fx(w.mode, 11.5, "RIGHT"); w.mode:SetPoint("TOPRIGHT", -12, -114)
    if w.mode.SetWordWrap then w.mode:SetWordWrap(false) end
    w.modeHit = CreateFrame("Frame", nil, w); w.modeHit:SetPoint("TOPLEFT", w.mode, "TOPLEFT", -2, 2); w.modeHit:SetPoint("BOTTOMRIGHT", w.mode, "BOTTOMRIGHT", 2, -2)
    w.modeHit:EnableMouse(true)
    w.modeHit:SetScript("OnEnter", function(self)
      if not (GameTooltip and w.modeWhy) then return end
      if C.TipOwner then C.TipOwner(self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") end
      GameTooltip:AddLine(w.mode:GetText() or "", 1, 0.82, 0); GameTooltip:AddLine(w.modeWhy, 1, 1, 1, true); GameTooltip:Show()
    end)
    w.modeHit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    w.timer:ClearAllPoints(); w.timer:SetPoint("LEFT", w.mode, "RIGHT", 5, 0); w.timer:SetSize(56, 15)
    if w.timer:GetFontString() then fx(w.timer:GetFontString(), 10) end
    place(w.status, "TOPLEFT", 13, -114); w.status:SetAlpha(0)
    w.perf:ClearAllPoints(); w.perf:SetPoint("TOPRIGHT", w, "TOPRIGHT", -12, -114); w.perf:SetAlpha(0)

    runs:Hide()
    for _, b in ipairs({ w.go, w.pause, hide, w.pay, w.scan }) do
      if b and b.GetFontString and b:GetFontString() then fx(b:GetFontString(), 12) end
    end
    for _, b in ipairs({ w.pay, w.scan }) do b:ClearAllPoints(); b:SetPoint("TOPLEFT", 10, -111); b:SetSize(W - 20, 20) end
    local bw = math.floor((W - 20 - 2 * 4) / 3)


    hide:Hide()
    w.startW, w.stopW, w.pauseW, w.resumeW = 63, 30, 34, 44
    w.go:ClearAllPoints(); w.go:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 5, 7); w.go:SetSize(w.startW, 17)
    w.pause:ClearAllPoints(); w.pause:SetPoint("LEFT", w.go, "RIGHT", 1, 0); w.pause:SetSize(w.pauseW, 17)
    for _, b in ipairs({ w.go, w.pause }) do if b:GetFontString() then fx(b:GetFontString(), 8.5) end end
    for _, b in ipairs({ w.pay, w.scan }) do
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 5, 26); b:SetSize(W - 10, 16)
      if b:GetFontString() then fx(b:GetFontString(), 8.5) end
    end
    w.goFull, w.goHalf, w.ironBtns, w.inBtns, w.logoKina, w.lineW, w.sq = w.startW, w.stopW, true, true, true, W, true
    w.edgeBtns = nil
    if C.Fly.SetLead then C.Fly.SetLead(nil) end


    w.perfMs = C.Text(w, "OVERLAY", "GameFontDisableSmall")
    for _, fs in ipairs({ w.perf, w.perfMs }) do fx(fs, 7.5, "RIGHT"); fs:SetWidth(40); fs:SetAlpha(1); if fs.SetWordWrap then fs:SetWordWrap(false) end end
    w.perf:ClearAllPoints(); w.perf:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -6, 16)
    w.perfMs:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -6, 7)


    for _, r in ipairs({ w.best, w.bestIcon, w.mode, w.status }) do r:Hide(); r.Show = function() end; r.SetAlpha = function() end end
    if w.modeHit.EnableMouse then w.modeHit:EnableMouse(false) end; w.modeHit:Hide()

    w.fitH = function()
      local row = (w.scan:IsShown() or w.pay:IsShown()) and 18 or 0
      local h = IH + (w.sqExtra or 0) + row
      if math.abs((w:GetHeight() or 0) - h) > 0.5 then
        w:SetHeight(h)
        if dock then pcall(dock) end
        if C.Fly and C.Fly.Layout then pcall(C.Fly.Layout) end
      end
      return h
    end
  end

  local acc, tick = 0, 0
  C.GuardScript(w, "OnUpdate", "Widget:729", function(_, el)

    if w.flash and w.flash > 0 then
      w.flash = w.flash - el
      local a = 0.5 + 0.5 * math.abs(math.sin((w.flash or 0) * 6))
      w.best:SetAlpha(a); w.bestIcon:SetAlpha(a)
      if w.flash <= 0 then w.best:SetAlpha(1); w.bestIcon:SetAlpha(1) end
    end
    acc = acc + el; if acc < 1 then return end
    tick = tick + acc; acc = 0

    if tick >= 5 then tick = 0; C.stage = "session tick"; C.Timed("widget: session tick", C.SessionTick) end
    C.stage = "widget refresh"; C.Timed("widget: refresh", C.RefreshWidget, true); C.stage = "running"
  end)
end



function C.Widget.Part(k)
  if k == "strip" then return strip end
  if not w then return nil end
  if k == "frame" then return w end
  if k == "kinaBtn" and w.logoKina then return w.plate end
  return w[k]
end




local COMPACT_H = 152
local function belowTiles()
  local out = {}



  if w.sq then return out end

  for _, k in ipairs({ "go", "pause", "kinaBtn", "pay", "scan", "best", "bestIcon", "status", "perf", "perfMs", "mode", "modeHit" }) do
    if not (k == "kinaBtn" and w.logoKina) then out[#out + 1] = w[k] end
  end
  out[#out + 1] = chipIron and w.timer or w.runsBtn
  return out
end
local compactMenu
local function menuItem(parent, i, label, fn)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(110, 18); b:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -6 - (i - 1) * 19)
  b.t = C.Text(b, "OVERLAY", "GameFontHighlightSmall"); b.t:SetAllPoints(); b.t:SetJustifyH("LEFT"); b.t:SetText(label)
  b:SetScript("OnClick", function() parent:Hide(); pcall(fn) end)
  return b
end
local function showCompactMenu(at)
  at = at or w
  if not compactMenu then
    compactMenu = CreateFrame("Frame", nil, w)
    compactMenu:SetSize(122, 6 * 19 + 12); compactMenu:SetFrameLevel(w:GetFrameLevel() + 60)
    local bg = compactMenu:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
    if bg.SetColorTexture then bg:SetColorTexture(0.07, 0.06, 0.04, 0.95) end
    compactMenu.go = menuItem(compactMenu, 1, "Start / Stop", function() if w.go:GetScript("OnClick") then w.go:GetScript("OnClick")(w.go, "LeftButton") end end)
    menuItem(compactMenu, 2, "Pause / Resume", function() if C.session then C.PauseSession() end; C.RefreshWidget() end)
    menuItem(compactMenu, 3, "Farm log", function() if C.OpenFarmLog then C.OpenFarmLog() else C.Toggle("Session") end end)
    menuItem(compactMenu, 4, "Open Kina", function() C.Toggle() end)
    compactMenu.size = menuItem(compactMenu, 5, "Full widget", function()
      if C.WidgetBar() or C.WidgetMinimal() or C.WidgetCompact() then C.SetWidgetBar(false); C.SetWidgetMinimal(false); C.SetWidgetCompact(false) else C.SetWidgetCompact(true) end
    end)
    menuItem(compactMenu, 6, "Close menu", function() end)
  end
  if compactMenu.SetParent then compactMenu:SetParent(at); compactMenu:SetFrameLevel((at:GetFrameLevel() or 1) + 60) end
  compactMenu:ClearAllPoints(); compactMenu:SetPoint("TOPRIGHT", at, "BOTTOMRIGHT", 0, -2)
  compactMenu.go.t:SetText(C.session and "Stop farm" or "Start farm")
  compactMenu.size.t:SetText((C.WidgetBar() or C.WidgetMinimal() or C.WidgetCompact()) and "Full widget" or "Compact widget")
  compactMenu:Show()
end



C.Widget.FLASH_PULSES, C.Widget.FLASH_EACH = 1, 0.7
C.Widget.BAR_SCALE = 1.4
C.Widget.BAR_PAD = 5
C.Widget.BAR_H = 28
C.Widget.BAR_GRIP_IN = 3
C.Widget.BAR_SCAN_FLIP = 24
C.Widget.BAR_CAP_H, C.Widget.BAR_CAP_SINK = 11, 1.8
C.Widget.BARE_COIN = 18
C.Widget.BAR_X_GAP = 2
C.Widget.BAR_COIN_GAP = 2.5
C.Widget.BAR_PLUS_UP = 1.8
C.Widget.BAR_GRIP_FLIP = 8
C.Widget.BAR_BTN_GAP = 6
function C.Widget.Flash(f)
  if not (f and f.IsShown and f:IsShown()) then return false end
  local fl = f.kinaFlash
  if not fl then
    fl = CreateFrame("Frame", nil, f); f.kinaFlash = fl
    fl:SetAllPoints(f); fl:SetFrameLevel((f:GetFrameLevel() or 1) + 70)
    if fl.EnableMouse then fl:EnableMouse(false) end
    local G, size = { 1, 0.80, 0.25 }, 12
    local function band(horiz, flip)
      local t = fl:CreateTexture(nil, "OVERLAY"); t:SetTexture("Interface\\Buttons\\WHITE8X8"); t:SetBlendMode("ADD")
      local inner, outer = 0.9, 0
      if flip then inner, outer = outer, inner end
      local o = horiz and "HORIZONTAL" or "VERTICAL"
      if CreateColor and t.SetGradient then pcall(t.SetGradient, t, o, CreateColor(G[1], G[2], G[3], inner), CreateColor(G[1], G[2], G[3], outer))
      elseif t.SetGradientAlpha then pcall(t.SetGradientAlpha, t, o, G[1], G[2], G[3], inner, G[1], G[2], G[3], outer)
      else t:SetVertexColor(G[1], G[2], G[3], 0.45) end
      return t
    end
    local top, bot, left, right = band(false, false), band(false, true), band(true, true), band(true, false)
    top:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 0); top:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 0); top:SetHeight(size)
    bot:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, 0); bot:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, 0); bot:SetHeight(size)
    left:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0); left:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 0, 0); left:SetWidth(size)
    right:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0); right:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 0, 0); right:SetWidth(size)
    local wash = fl:CreateTexture(nil, "OVERLAY"); wash:SetAllPoints(f); wash:SetTexture("Interface\\Buttons\\WHITE8X8"); wash:SetBlendMode("ADD")
    wash:SetVertexColor(G[1], G[2], G[3], 0.22)
    fl.bands = { top, bot, left, right, wash }
  end
  fl.t = 0; fl:SetAlpha(0); fl:Show()
  local total = C.Widget.FLASH_PULSES * C.Widget.FLASH_EACH
  C.GuardScript(fl, "OnUpdate", "Widget:flash", function(self, el)
    self.t = self.t + (el or 0)
    if self.t >= total then self:SetScript("OnUpdate", nil); self:SetAlpha(0); self:Hide(); return end
    self:SetAlpha(math.abs(math.sin(math.pi * self.t / C.Widget.FLASH_EACH)))
  end)
  return true
end










function C.Widget.AlignMath(px, py, size, btnW, uiE, dx, dy, lo, hi)
  local s = (size / math.max(0.01, btnW)) / math.max(0.01, uiE)
  s = math.max(lo or 0.4, math.min(hi or 4, s))
  local e = s * uiE
  return s, px / e + dx, py / e + dy
end


function C.Widget.CoinGlow(coin)
  if not (coin and coin.CreateTexture) or coin.kinaGlow then return end
  local hl = coin:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo"); hl:SetBlendMode("ADD"); hl:SetAlpha(0.6)
  coin.kinaGlow = hl
end
function C.Widget.Spot(btn)
  if not (btn and btn.GetCenter and btn.GetEffectiveScale) then return nil end
  local x, y = btn:GetCenter()
  local e = btn:GetEffectiveScale()
  if not (x and y and e and e > 0) then return nil end
  return { x * e, y * e, (btn:GetWidth() or 16) * e }
end
function C.Widget.Align(f, btn, spot, posKey, scaleKey)
  if not (f and btn and spot and f.GetRight and btn.GetCenter) then return false end
  local uiE = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  local s = C.Widget.AlignMath(spot[1], spot[2], spot[3], btn:GetWidth() or 16, uiE, 0, 0)
  f:SetScale(s)
  local bx, by = btn:GetCenter()
  local r, t = f:GetRight(), f:GetTop()
  if not (bx and by and r and t) then return false end
  local _, X, Y = C.Widget.AlignMath(spot[1], spot[2], spot[3], btn:GetWidth() or 16, uiE, r - bx, t - by)
  f:ClearAllPoints(); f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", X, Y)
  C.settings.pos = C.settings.pos or {}
  if posKey then C.settings.pos[posKey] = { "TOPRIGHT", "BOTTOMLEFT", X, Y } end
  if scaleKey then C.settings.pos[scaleKey] = math.floor(s * 100 + 0.5) / 100 end
  return true
end

function C.Widget.HoldTopRight(f, posKey)
  local r, t = f.GetRight and f:GetRight(), f.GetTop and f:GetTop()
  if not (r and t) then return end
  f:ClearAllPoints(); f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", r, t)
  C.settings.pos = C.settings.pos or {}
  if posKey then C.settings.pos[posKey] = { "TOPRIGHT", "BOTTOMLEFT", r, t } end
end


function C.Widget.StepArt(b, bigger)
  local function hasAtlas(n)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, n)
    return ok and info ~= nil
  end
  local a = bigger and "RedButton-Expand" or "RedButton-Condense"
  if b.SetNormalAtlas and hasAtlas(a) then
    b:SetNormalAtlas(a)
    if b.SetPushedAtlas and hasAtlas(a .. "-Pressed") then b:SetPushedAtlas(a .. "-Pressed") end
    if b.SetHighlightAtlas and hasAtlas("RedButton-Highlight") then b:SetHighlightAtlas("RedButton-Highlight", "ADD") end
    b.kinaArt2 = "atlas"
  else
    local base = "Interface\\Buttons\\UI-Panel-" .. (bigger and "BiggerButton-" or "SmallerButton-")
    b:SetNormalTexture(base .. "Up"); b:SetPushedTexture(base .. "Down")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
      local t = b[get] and b[get](b)
      if t and t.SetTexCoord then t:SetTexCoord(0.146, 0.716, 0.233, 0.807) end
    end
    b.kinaArt2 = "cut"
  end
end









C.Widget.STRIP_BLEND = 10
function C.Widget.BarStrip(host, key)
  local d = C.SkinData and C.SkinData.header
  if not (d and host and host.CreateTexture) then return false end
  local iron = (not key) or key == "iron"
  local file = "Interface\\AddOns\\Kina\\Media\\UI\\" .. (iron and "" or (key .. "\\")) .. "header"
  local H = C.Widget.BAR_H
  local k = H / d.h
  local A0, A1 = math.floor(d.w * 0.30 + 0.5), math.floor(d.w * 0.70 + 0.5)
  local endL, endR, tileW = A0 * k, (d.w - A1) * k, (A1 - A0) * k
  local BW = C.Widget.STRIP_BLEND
  local bwa = BW / k
  local v1 = d.h / d.th
  local tint = iron and { 1, 0.86, 0.62 } or { 1, 1, 1 }
  local function piece(sub)
    local t = host:CreateTexture(nil, "BACKGROUND", nil, sub or 0); t:SetTexture(file)
    t:SetVertexColor(tint[1], tint[2], tint[3])
    return t
  end
  local L, R = piece(), piece()
  L:SetTexCoord(0, A0 / d.tw, 0, v1); L:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0); L:SetSize(endL, H)
  R:SetTexCoord(A1 / d.tw, d.w / d.tw, 0, v1); R:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0); R:SetSize(endR, H)
  local mids, blends = {}, {}
  local function blend(i, x, col)
    local t = blends[i]
    if not t then
      t = piece(1); blends[i] = t
      if CreateColor and t.SetGradient then pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(tint[1], tint[2], tint[3], 0), CreateColor(tint[1], tint[2], tint[3], 1))
      elseif t.SetGradientAlpha then pcall(t.SetGradientAlpha, t, "HORIZONTAL", tint[1], tint[2], tint[3], 0, tint[1], tint[2], tint[3], 1)
      else t.noFade = true end
    end
    if t.noFade then t:Hide() return end
    t:SetTexCoord((col - bwa) / d.tw, col / d.tw, 0, v1)
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", host, "TOPLEFT", x - BW, 0); t:SetSize(BW, H); t:Show()
  end
  function host.layStrip()
    local wd = host:GetWidth() or 300
    if host.stripW and math.abs(host.stripW - wd) < 0.01 then return host.stripN end
    host.stripW = wd
    local len = wd - endL - endR
    local n, nb = 0, 0
    if len <= 0 then
      L:SetWidth(wd / 2); R:SetWidth(wd / 2)
    else
      L:SetWidth(endL); R:SetWidth(endR)
      n = math.ceil(len / tileW - 1e-6)
      for i = 1, n do
        local t = mids[i] or piece(); mids[i] = t
        local x = endL + (i - 1) * tileW
        local w1 = math.min(tileW, endL + len - x)
        t:SetTexCoord(A0 / d.tw, (A0 + w1 / k) / d.tw, 0, v1)
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", host, "TOPLEFT", x, 0); t:SetSize(w1, H); t:Show()
        if i > 1 then nb = nb + 1; blend(nb, x, A0) end
      end
      nb = nb + 1; blend(nb, endL + len, A1)
    end
    for i = n + 1, #mids do mids[i]:Hide() end
    for i = nb + 1, #blends do blends[i]:Hide() end
    host.stripN, host.stripBlends = n, nb
    return n
  end
  host.strip = true
  host.stripEnd = { endL, endR, tileW }
  host.layStrip()
  return true
end


function C.Widget.BarDeco(host, key)
  local sk = key and C.Skin and C.Skin.SKINS and C.Skin.SKINS[key]
  if not sk then return end
  local COS = "Interface\\AddOns\\Kina\\Media\\Cos\\"
  local df = CreateFrame("Frame", nil, host); df:SetAllPoints(host); df:SetFrameLevel(host:GetFrameLevel() + 2)
  if df.EnableMouse then df:EnableMouse(false) end
  host.decoF = df
  if sk.winter == "cap" then
    local t = df:CreateTexture(nil, "OVERLAY")
    host.deco, host.decoKind = t, "cap"


    function host.layCap()
      local px = (host:GetWidth() or 300) * (host.GetEffectiveScale and host:GetEffectiveScale() or 1)
      local best, bd
      for _, p in ipairs(C.Skin.CAP_PIECES or { { "xmas_cap_l", 512 } }) do
        local dlt = math.abs(math.log(math.max(1, px) / p[2]))
        if not bd or dlt < bd then best, bd = p[1], dlt end
      end
      if host.capPiece ~= best then host.capPiece = best; t:SetTexture(COS .. best) end
      local cap = C.Widget.BAR_H * 13 / 82
      t:ClearAllPoints()
      t:SetPoint("BOTTOMLEFT", host, "TOPLEFT", cap - 2, -C.Widget.BAR_CAP_SINK); t:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -(cap - 2), -C.Widget.BAR_CAP_SINK)
      t:SetHeight(C.Widget.BAR_CAP_H * 64 / 52)
    end
    host.layCap()
  elseif sk.winter == "holly" then
    local t = df:CreateTexture(nil, "OVERLAY"); t:SetTexture(COS .. "xmas_holly_corner"); t:SetSize(30, 30)
    host.deco, host.decoKind, host.decoAt = t, "holly", { 4, -1 }
  elseif key == "rose" or key == "obsession" then
    local t = df:CreateTexture(nil, "OVERLAY"); t:SetTexture(COS .. "ring_scarlet_rose_top"); t:SetSize(22, 16)
    if t.SetTexCoord then t:SetTexCoord(92 / 256, 163 / 256, 3 / 256, 55 / 256) end
    host.deco, host.decoKind, host.decoAt = t, "rose", { 6, 0.5 }


    host.decoLowAt = { 6, 2.5 }
  end
  if host.deco and host.decoAt then host.deco:SetPoint("CENTER", host, "TOPLEFT", host.decoAt[1], host.decoAt[2]) end
end





function C.Widget.Samples(parent, key)
  local S = C.Skin
  if not (S and S.Nine and S.On and S.On()) then return nil end
  local UIP = "Interface\\AddOns\\Kina\\Media\\UI\\"
  local iron = (not key) or key == "iron"
  local dir = iron and "" or (key .. "\\")
  local function nine(fr, piece, border, opts) opts = opts or {}; opts.skin = iron and "iron" or key; return S.Nine(fr, piece, border, opts) end
  local function txt(fr, size, str, r, g, b, flags)
    local t = C.Text(fr, "OVERLAY", "GameFontHighlightSmall")
    local fn = t:GetFont(); if fn then t:SetFont(fn, size, flags or "") end
    t:SetText(str); if r then t:SetTextColor(r, g, b) end
    if t.SetWordWrap then t:SetWordWrap(false) end
    return t
  end
  local function sw(t) return (t.GetUnboundedStringWidth and t:GetUnboundedStringWidth()) or t:GetStringWidth() or 30 end
  local function plate(fr, wd, ht, label, r, g, b)
    local p = CreateFrame("Frame", nil, fr); p:SetSize(wd, ht)
    nine(p, "btn_normal", 3, { layer = "BACKGROUND" })
    if r then
      local fc = p:CreateTexture(nil, "BORDER"); fc:SetPoint("TOPLEFT", 2.75, -2.75); fc:SetPoint("BOTTOMRIGHT", -2.75, 2.75); fc:SetTexture("Interface\\Buttons\\WHITE8X8")
      if CreateColor and fc.SetGradient then pcall(fc.SetGradient, fc, "VERTICAL", CreateColor(r * 0.45, g * 0.45, b * 0.45, 0.92), CreateColor(r, g, b, 0.92)) else fc:SetVertexColor(r * 0.8, g * 0.8, b * 0.8, 0.92) end
    end
    if label then local t = txt(p, 9, label, 0.88, 1, 0.80); t:SetPoint("CENTER", 0, 0); p.t = t end
    return p
  end
  local function cell(fr, ht, label, value, label2, value2)
    local c = CreateFrame("Frame", nil, fr); c:SetHeight(ht)
    nine(c, "tile", 3.5, { layer = "BACKGROUND", sub = 2 })
    local l = txt(c, 6, label, 0.84, 0.67, 0.33); l:SetPoint("LEFT", 5, 0)
    local v = txt(c, 9.5, value, 1, 1, 1)
    local wd = 5 + sw(l) + 5 + sw(v) + 5
    if label2 then
      v:SetPoint("LEFT", l, "RIGHT", 5, 0)
      local l2 = txt(c, 6, label2, 0.84, 0.67, 0.33); l2:SetPoint("LEFT", v, "RIGHT", 8, 0)
      local v2 = txt(c, 9.5, value2, 0.31, 0.86, 0.39); v2:SetPoint("LEFT", l2, "RIGHT", 4, 0)
      wd = wd + 8 + sw(l2) + 4 + sw(v2)
    else v:SetPoint("RIGHT", -5, 0) end
    c:SetWidth(math.ceil(wd))
    return c
  end
  local LOGO = "Interface\\AddOns\\Kina\\Media\\KinaLogo"
  local out = {}

  do
    local H = C.Widget.BAR_H
    local bar = CreateFrame("Frame", nil, parent); bar:SetHeight(H)
    local cap = H * 13 / 82
    C.Widget.BarStrip(bar, key)
    local dy = H * (0.5 - 39 / 82)
    local x = cap + C.Widget.BAR_COIN_GAP
    local function put(fr, gap) fr:SetPoint("LEFT", bar, "LEFT", x, dy); x = x + (fr:GetWidth() or 16) + (gap or 2) end
    local coin = bar:CreateTexture(nil, "ARTWORK"); coin:SetTexture(LOGO); coin:SetSize(14, 14); coin:SetPoint("LEFT", bar, "LEFT", x, dy); x = x + 14 + C.Widget.BAR_COIN_GAP
    put(plate(bar, 34, 16, "Start", 0.13, 0.50, 0.13), C.Widget.BAR_BTN_GAP)
    put(cell(bar, 16, "LOOTED", "+12g 40s")); put(cell(bar, 16, "PER HOUR", "28g 40s")); put(cell(bar, 16, "TIME", "0:30:46")); put(cell(bar, 16, "FPS", "|cffc8c8c860|r", "MS", "35"), 3)
    local back = CreateFrame("Button", nil, bar); back:SetSize(16, 16); if back.EnableMouse then back:EnableMouse(false) end
    C.Widget.StepArt(back, true); put(back, C.Widget.BAR_X_GAP)
    local okx, xb = pcall(CreateFrame, "Button", nil, bar, "UIPanelCloseButton")
    if okx and xb then xb:SetSize(16, 16); if xb.EnableMouse then xb:EnableMouse(false) end; put(xb, 1) end
    bar:SetWidth(math.ceil(x - 1 + 0.5 + cap))
    if bar.layStrip then bar.layStrip() end
    C.Widget.BarDeco(bar, (not iron) and key or nil)
    out.bar = bar
  end

  do
    local W, IH = 112, 98
    local sq = CreateFrame("Frame", nil, parent); sq:SetSize(W, IH)
    local fill = sq:CreateTexture(nil, "BACKGROUND", nil, -7); fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetTexture(iron and "Interface\\AddOns\\Kina\\Media\\Cos\\bg_texture" or (UIP .. dir .. "leather"))
    local holder = CreateFrame("Frame", nil, sq); holder:SetAllPoints(sq); holder:SetFrameLevel(sq:GetFrameLevel() + 30)
    if holder.EnableMouse then holder:EnableMouse(false) end
    sq.kinaFrame = nine(holder, "frame", 14, { layer = "ARTWORK", outset = math.floor(14 * 0.7), noCenter = true })
    sq.kinaBorder = 14
    local pl = CreateFrame("Frame", nil, sq); pl:SetSize(72, 21); pl:SetPoint("CENTER", sq, "TOP", 1, -13); pl:SetFrameLevel(sq:GetFrameLevel() + 45)
    local pt = pl:CreateTexture(nil, "ARTWORK"); pt:SetAllPoints(); pt:SetTexture(C.Cos and C.Cos.Tex and C.Cos.Tex("kina_nameplate") or nil); pt:SetTexCoord(0, 1, 0, 295 / 512)
    local rate = CreateFrame("Frame", nil, sq); rate:SetSize(W - 10, 20); rate:SetPoint("TOPLEFT", 5, -28); nine(rate, "tile", 3, { layer = "BACKGROUND", sub = 2 })
    local rt = txt(rate, 12, "28g 40s |cffb4a078/h|r", 1, 0.85, 0.29); rt:SetPoint("CENTER", 0, 0)
    local box = CreateFrame("Frame", nil, sq); box:SetSize(60, 20); box:SetPoint("TOPLEFT", 5, -50); nine(box, "tile", 3, { layer = "BACKGROUND", sub = 2 })
    local bt = txt(box, 9.5, "+12g 40s", 1, 1, 1); bt:SetPoint("CENTER", 0, 0)
    local ck = txt(sq, 9, "0:30:46", 0.91, 0.84, 0.66); ck:SetPoint("RIGHT", sq, "TOPRIGHT", -6, -60)
    local go = plate(sq, 63, 17, "Start", 0.13, 0.50, 0.13); go:SetPoint("BOTTOMLEFT", 5, 7)
    local fps = txt(sq, 7, "60 fps", 0.78, 0.78, 0.78); fps:SetPoint("BOTTOMRIGHT", -6, 16)
    local ms = txt(sq, 7, "35 ms", 0.31, 0.86, 0.39); ms:SetPoint("BOTTOMRIGHT", -6, 8)
    if (not iron) and S.Effects then pcall(S.Effects, sq, key); if sq.kinaWinter and sq.kinaWinter.Start then pcall(sq.kinaWinter.Start) end end
    out.full = sq
  end

  do
    local nm = CreateFrame("Frame", nil, parent)
    local coin = nm:CreateTexture(nil, "ARTWORK"); coin:SetTexture(LOGO); coin:SetSize(C.Widget.BARE_COIN, C.Widget.BARE_COIN); coin:SetPoint("TOPLEFT", 5, -6)
    local net = txt(nm, 21, "+12g 40s", 1, 1, 1, "OUTLINE"); net:SetPoint("TOPLEFT", 6 + C.Widget.BARE_COIN + 4, -4)
    local rt = txt(nm, 14, "28g 40s /h", 1, 0.85, 0.29, "OUTLINE"); rt:SetPoint("BOTTOMLEFT", net, "BOTTOMRIGHT", 8, 1)
    local ck = txt(nm, 14, "0:30:46  |cffd2c8aalast farm|r", 1, 0.82, 0, "OUTLINE"); ck:SetPoint("TOPLEFT", net, "BOTTOMLEFT", -(C.Widget.BARE_COIN + 4), -3)
    nm:SetSize(math.ceil(14 + C.Widget.BARE_COIN + 4 + sw(net) + 8 + sw(rt)), 48)
    out.numbers = nm
  end
  for _, fr in pairs(out) do if fr.EnableMouse then fr:EnableMouse(false) end end
  return out
end

function C.Widget.ScanText(short)
  local sc = C.scan or {}
  local left = C.ScanCooldown and C.ScanCooldown() or 0
  local pct = math.floor(100 * (sc.done or 0) / math.max(1, sc.total or 1))
  if short then
    if sc.phase == "request" then return "Scan: asking..."
    elseif sc.phase == "names" then return "Scan: names " .. pct .. "%"
    elseif sc.phase == "read" or sc.phase == "items" then return "Scan: reading " .. pct .. "%"
    elseif sc.phase == "done" then return "|cff7CFC00Scan done|r"
    elseif left > 0 then return string.format("%s |cff9d9d9d(%d:%02d)|r", C.scanLoop and "Auto-scan" or "Scan AH", math.floor(left / 60), left % 60)
    else return C.scanLoop and "Auto-scan: now" or "Scan AH" end
  end
  if sc.phase == "request" then return "Scan AH: asking the auction house..."
  elseif sc.phase == "names" then return string.format("Scan AH: loading gear names %d%%", pct)
  elseif sc.phase == "read" or sc.phase == "items" then return string.format("Scan AH: reading %d%%", pct)
  elseif sc.phase == "done" then return string.format("|cff7CFC00Scan done: %d listings|r", sc.rows or 0)
  elseif left > 0 then return string.format("%s  |cff9d9d9d(next in %d:%02d)|r", C.scanLoop and "Auto-scanning" or "Scan AH", math.floor(left / 60), left % 60)
  else return C.scanLoop and "Auto-scanning: scanning now" or "Scan AH" end
end
function C.WidgetCompact() return C.settings.widgetCompact == true end
function C.WidgetBar() return C.settings.widgetBar == true end
local fullH
local function applyCompact()
  if not w then return end
  fullH = fullH or w:GetHeight()
  local on = C.WidgetCompact()
  if not w.fitH then w:SetHeight(on and (chipIron and 117 or COMPACT_H) or fullH) end
  if dock then pcall(dock) end


  if w.SetClipsChildren then w:SetClipsChildren(false) end


  for _, f in ipairs(belowTiles()) do
    if f then
      if on then
        if f:IsShown() then f.kinaWasShown = true end
        f:Hide()
      elseif f.kinaWasShown then
        f.kinaWasShown = nil; f:Show()
      end
    end
  end
  if w.miniBtn and w.miniBtn.kinaArt then w.miniBtn.kinaArt(on) end
  if compactMenu then compactMenu:Hide() end
  if w.fitH then w.fitH() end
end
function C.SetWidgetCompact(on)
  local was = C.settings.widgetCompact == true
  C.settings.widgetCompact = on and true or nil
  applyCompact()
  C.RefreshWidget()
  if was ~= (on and true or false) and not C.WidgetBar() and not C.WidgetMinimal() then C.Widget.Flash(w) end
end




local bare
function C.WidgetMinimal() return C.settings.widgetMinimal == true end
local function outline(parent, size)
  local t = C.Text(parent, "OVERLAY", "GameFontHighlight")
  local fnt = t:GetFont()
  if fnt then t:SetFont(fnt, size, "OUTLINE") end
  t:SetJustifyH("LEFT")
  return t
end
local function buildBare()
  bare = CreateFrame("Frame", "KinaWidgetBare", UIParent)
  bare:SetSize(190, 46); bare:SetFrameStrata((C.KeepOnTop and C.KeepOnTop()) and "HIGH" or "MEDIUM")



  local coin = CreateFrame("Button", nil, bare); coin:SetSize(C.Widget.BARE_COIN, C.Widget.BARE_COIN); coin:SetPoint("TOPLEFT", 5, -6); bare.coin = coin
  local ct = coin:CreateTexture(nil, "ARTWORK"); ct:SetAllPoints(); ct:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  coin:SetScript("OnClick", function() if w and w.openKina then w.openKina() end end)
  tip(coin, "Kina", "Opens Kina.")
  C.Widget.CoinGlow(coin)
  bare.net = outline(bare, 21); bare.net:SetPoint("TOPLEFT", 6 + C.Widget.BARE_COIN + 4, -4)
  bare.rate = outline(bare, 14); bare.rate:SetPoint("BOTTOMLEFT", bare.net, "BOTTOMRIGHT", 8, 1); bare.rate:SetTextColor(1, 0.85, 0.29)
  bare.clock = outline(bare, 14); bare.clock:SetPoint("TOPLEFT", bare.net, "BOTTOMLEFT", -(C.Widget.BARE_COIN + 4), -3)
  bare.ar = bare:CreateTexture(nil, "OVERLAY"); bare.ar:SetSize(17, 17); bare.ar:SetPoint("TOPLEFT", bare.clock, "BOTTOMLEFT", 0, -4)
  bare.ar:SetTexture(C.Route and C.Route.ARROW or "Interface\\Minimap\\MinimapArrow")
  bare.way = outline(bare, 12); bare.way:SetPoint("TOPLEFT", bare.ar, "TOPRIGHT", 5, -2); bare.way:SetWidth(210)
  if bare.way.SetWordWrap then bare.way:SetWordWrap(true) end
  bare.edge = {}
  for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = bare:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.78, 0.56, 0.18, 0.7)
    t:SetPoint(e[1]); t:SetPoint(e[2]); if e[3] then t:SetHeight(1) else t:SetWidth(1) end
    t:Hide(); bare.edge[#bare.edge + 1] = t
  end
  local b = CreateFrame("Button", nil, bare); bare.back = b
  b:SetSize(16, 16); b:SetPoint("TOPRIGHT", bare, "TOPRIGHT", 2, 2)
  C.Widget.StepArt(b, false)
  b:SetScript("OnClick", function()
    local spot = C.Widget.Spot(b)
    C.SetWidgetBar(true)
    local bar = C.Widget.Bar and C.Widget.Bar()
    if bar then C.Widget.Align(bar, bar.back, spot, "widgetBar", "widgetBarScale"); if bar.placeGrip then bar.placeGrip() end end
  end)
  tip(b, "Bar", "The same numbers as one thin bar you can park along an edge of the screen. Its own arrow brings the full widget back.")
  b:Hide()
  local p = C.settings.pos and C.settings.pos.widgetBare
  if type(p) ~= "table" and w and w.GetLeft and w:GetLeft() then
    bare:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", w:GetLeft(), w:GetTop())
  else C.RestorePos(bare, "widgetBare", "TOP", UIParent, "TOP", 0, -120) end
  do
    local sc = C.settings.pos and C.settings.pos.widgetBareScale
    if type(sc) == "number" then bare:SetScale(math.max(0.4, math.min(4, sc))) end
  end

  C.MakeDraggable(bare, "widgetBare", nil, function(f) C.Widget.HoldTopRight(f, "widgetBare") end)
  bare:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then showCompactMenu(bare) end end)
  local acc, over = 1, false
  C.GuardScript(bare, "OnUpdate", "Widget:1389", function(self, el)
    acc = acc + (el or 0)
    if self.kick then self.kick = nil; acc = 1; over = nil end
    if acc < 0.2 then return end
    acc = 0
    local o = self.IsMouseOver and self:IsMouseOver(6, -6, -6, 6) or false
    if o ~= over then over = o; for _, t in ipairs(self.edge) do if o then t:Show() else t:Hide() end end; if o then b:Show() else b:Hide() end end
    self.n = (self.n or 0) + 1
    if self.n % 5 == 0 or (C.Route and C.Route.Active and C.Route.Active()) then C.Widget.RefreshBare() end
  end)
end

local function bareNumbers()
  local s = C.session
  if s then
    local v = C.FarmView and C.FarmView()
    local sum = C.SessionSummary(s)
    local net, secs = sum and sum.total or 0, C.SessionSecs(s)
    return net + questGold(s), secs >= 30 and net * 3600 / math.max(1, secs) or nil, secs, true, s.paused or (v and v.paused)
  end
  local last = C.db.sessions and C.db.sessions[1]
  local g = last and (last.result or last.gview)
  if not g then return 0, nil, 0, false end
  local net, secs = (type(g.net) == "number" and g.net) or g.total or 0, math.max(1, g.secs or 1)
  return net + questGold(last), secs >= 60 and net * 3600 / secs or nil, secs, false
end
function C.Widget.RefreshBare()
  if not (bare and bare:IsShown()) then return end
  local net, rate, secs, live, paused = bareNumbers()
  bare.net:SetText((net < 0 and "-" or "+") .. C.Money(math.abs(net)))
  if live then bare.net:SetTextColor(net < 0 and 1 or 0.49, net < 0 and 0.42 or 0.99, net < 0 and 0.31 or 0) else bare.net:SetTextColor(0.72, 0.72, 0.68) end
  bare.rate:SetText(rate and (C.Money(rate) .. " /h") or "")

  local ps = C.session or (C.db.sessions and C.db.sessions[1])
  local partyTxt = ""
  if C.PartyShown and C.PartyShown(ps) then
    if C.Now() - (bare.partyAt or -99) >= 5 or bare.partyOf ~= ps then bare.partyAt, bare.partyOf, bare.partyV = C.Now(), ps, C.PartyTotal(ps) end
    partyTxt = "  |cffe8d5a8party " .. C.Money(bare.partyV or 0) .. "|r"
  end
  bare.clock:SetText((paused and "|cffffc54a" or live and "|cfff3e6c8" or "|cffcdc2a4") .. clock(secs) .. (paused and " paused" or not live and "  last farm" or "") .. "|r" .. partyTxt)
  local R = C.Route
  local rel, words, on
  if R and R.Line then rel, words, on = R.Line() end
  local h, wide = 8 + (bare.net:GetStringHeight() or 21) + 3 + (bare.clock:GetStringHeight() or 14), 14 + C.Widget.BARE_COIN + 4 + (bare.net:GetStringWidth() or 80) + 8 + (bare.rate:GetStringWidth() or 60)
  if on and R.ArrowOn and R.ArrowOn() then on = nil end
  if on then
    bare.way:SetText(words); bare.way:Show()
    if rel then bare.ar:Show(); if bare.ar.SetRotation then bare.ar:SetRotation(rel) end else bare.ar:Hide() end
    h = h + 6 + math.max(17, bare.way:GetStringHeight() or 12); wide = math.max(wide, 240)
  else bare.way:Hide(); bare.ar:Hide() end
  wide = math.max(wide, 14 + (bare.clock:GetStringWidth() or 60))
  bare:SetSize(math.max(120, wide), h)
end




function C.Widget.Bare() return bare end
function C.Widget.BareAtWidget()
  if not (bare and w and w.GetLeft and w:GetLeft() and w:GetTop()) then return false end
  local k = (w.GetEffectiveScale and w:GetEffectiveScale() or 1) / math.max(0.01, UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
  local x, y = w:GetLeft() * k, w:GetTop() * k
  bare:ClearAllPoints(); bare:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
  C.settings.pos = C.settings.pos or {}
  C.settings.pos.widgetBare = { "TOPLEFT", "BOTTOMLEFT", x, y }
  return true
end
function C.SetWidgetMinimal(on)
  local was = C.settings.widgetMinimal == true
  C.settings.widgetMinimal = on and true or nil
  if not w then return end
  local shown = C.settings.hudShown ~= false
  if on then
    if not bare then buildBare() end
    if bare.SetClampedToScreen then bare:SetClampedToScreen(true) end
    if not was and w:IsShown() then C.Widget.BareAtWidget() end
    w:Hide(); if shown then bare:Show(); C.Widget.RefreshBare(); if not was then C.Widget.Flash(bare) end end
  else
    if compactMenu then compactMenu:Hide() end
    if bare then bare:Hide() end
    if shown and not C.WidgetBar() then w:Show(); C.RefreshWidget(); if was then C.Widget.Flash(w) end end
  end
  if C.Route and C.Route.Dock then pcall(C.Route.Dock) end
end









local barF
local function barFont(fs, size, justify)
  local f, _, fl = fs:GetFont()
  if f then fs:SetFont(f, size * (C.TextScale and C.TextScale() or 1), fl) end
  if justify then fs:SetJustifyH(justify) end
  if fs.SetWordWrap then fs:SetWordWrap(false) end
end
local function barCell(label, label2)
  local c = CreateFrame("Frame", nil, barF); c:SetHeight(16)
  if C.Skin and C.Skin.On() then C.Skin.Tile(c, 3.5)
  else local bg = c:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(TILE[1], TILE[2], TILE[3], 0.9) end
  c.l = C.Text(c, "OVERLAY", "GameFontDisableSmall"); barFont(c.l, 6, "LEFT"); c.l:SetTextColor(0.84, 0.67, 0.33); c.l:SetText(label)



  c.l:SetPoint("LEFT", c, "LEFT", C.Widget.BAR_PAD, 0)
  c.v = C.Text(c, "OVERLAY", "GameFontHighlightSmall"); barFont(c.v, 9.5, "RIGHT")
  if label2 then
    c.v:SetPoint("LEFT", c.l, "RIGHT", 4, 0)
    c.div = c:CreateTexture(nil, "ARTWORK"); c.div:SetColorTexture(0.59, 0.45, 0.22, 0.9); c.div:SetSize(1, 8); c.div:SetPoint("LEFT", c.v, "RIGHT", 4, 0)
    c.l2 = C.Text(c, "OVERLAY", "GameFontDisableSmall"); barFont(c.l2, 6, "LEFT"); c.l2:SetTextColor(0.84, 0.67, 0.33); c.l2:SetText(label2)
    c.l2:SetPoint("LEFT", c.div, "RIGHT", 4, 0)
    c.v2 = C.Text(c, "OVERLAY", "GameFontHighlightSmall"); barFont(c.v2, 9.5, "RIGHT"); c.v2:SetPoint("RIGHT", c, "RIGHT", -C.Widget.BAR_PAD, 0)
  else c.v:SetPoint("RIGHT", c, "RIGHT", -C.Widget.BAR_PAD, 0) end
  c.label, c.label2 = label, label2
  return c
end
local function barButton(width, onClick)
  local b = CreateFrame("Button", nil, barF); b:SetSize(width, 16)
  if C.Skin and C.Skin.On() and C.Skin.Nine then
    b.plate = C.Skin.Nine(b, "btn_normal", 3, { layer = "BACKGROUND" })
    b:HookScript("OnEnter", function() b.plate:SetPiece("btn_hover") end)
    b:HookScript("OnLeave", function() b.plate:SetPiece("btn_normal") end)
  else
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.10, 0.16, 0.36, 0.95)
  end
  b.t = C.Text(b, "OVERLAY", "GameFontHighlightSmall"); barFont(b.t, 9, "CENTER"); b.t:SetPoint("CENTER", 0, 0)
  b:SetScript("OnClick", onClick)


  function b.face(r, g, bl)
    if not r then if b.faceT then b.faceT:Hide() end; b.faceC = nil; return end
    if not b.faceT then

      b.faceT = b:CreateTexture(nil, "BORDER"); b.faceT:SetPoint("TOPLEFT", 2.75, -2.75); b.faceT:SetPoint("BOTTOMRIGHT", -2.75, 2.75)
      b.faceT:SetTexture("Interface\\Buttons\\WHITE8X8")
    end
    local t = b.faceT
    if CreateColor and t.SetGradient then pcall(t.SetGradient, t, "VERTICAL", CreateColor(r * 0.45, g * 0.45, bl * 0.45, 0.92), CreateColor(r, g, bl, 0.92))
    elseif t.SetGradientAlpha then pcall(t.SetGradientAlpha, t, "VERTICAL", r * 0.45, g * 0.45, bl * 0.45, 0.92, r, g, bl, 0.92)
    else t:SetVertexColor(r * 0.8, g * 0.8, bl * 0.8, 0.92) end
    t:Show(); b.faceC = { r, g, bl }
  end
  if b.t.SetShadowOffset then b.t:SetShadowOffset(1, -1); b.t:SetShadowColor(0, 0, 0, 0.9) end
  return b
end
local function strW1(fs) return (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth() or 0 end

local function strW(fs)
  local t = fs:GetText() or ""
  local m = strW1(fs)
  if t:find("%d") then
    for _, d in ipairs({ "0", "4", "8" }) do fs:SetText((t:gsub("%d", d))); local n = strW1(fs); if n > m then m = n end end
    fs:SetText(t)
  end
  return m
end
local function buildBar()
  barF = CreateFrame("Frame", "KinaWidgetBar", UIParent)






  barF:SetSize(330, C.Widget.BAR_H); barF:SetFrameStrata((C.KeepOnTop and C.KeepOnTop()) and "HIGH" or "MEDIUM")
  if C.Skin and C.Skin.On() and C.Skin.Strip then
    barF.kinaDy = C.Widget.BAR_H * (0.5 - 39 / 82)

    C.Widget.BarStrip(barF, C.Skin.Current and C.Skin.Current() or nil)
  else
    local bg = barF:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(BG[1], BG[2], BG[3], 1)
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local t = barF:CreateTexture(nil, "BORDER"); t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.85)
      t:SetPoint(e[1]); t:SetPoint(e[2]); if e[3] then t:SetHeight(1) else t:SetWidth(1) end
    end
  end
  local coin = CreateFrame("Button", nil, barF); coin:SetSize(14, 14); barF.coin = coin
  local ct = coin:CreateTexture(nil, "ARTWORK"); ct:SetAllPoints(); ct:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  coin:SetScript("OnClick", function() if w and w.openKina then w.openKina() end end)
  tip(coin, "Kina", "Opens Kina.")
  C.Widget.CoinGlow(coin)
  barF.go = barButton(34, function() if w and w.go:GetScript("OnClick") then w.go:GetScript("OnClick")(w.go, "LeftButton") end; C.Widget.RefreshBar() end)
  tip(barF.go, "Start / Stop", "Start a farm here. Stop ends it for everyone in the shared farm.")
  barF.pause = barButton(18, function() if C.session then C.PauseSession() end; C.Widget.RefreshBar() end)
  tip(barF.pause, "Pause", "Stops the clock and leaves out anything looted until you resume.")

  do
    local p = barF.pause
    p.bars = {}
    for i, dx in ipairs({ -2, 2 }) do
      local t = p:CreateTexture(nil, "OVERLAY"); t:SetColorTexture(0.94, 0.89, 0.77, 1); t:SetSize(2, 7); t:SetPoint("CENTER", p, "CENTER", dx, 0); p.bars[i] = t
    end
    p.arrow = p:CreateTexture(nil, "OVERLAY"); p.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow"); p.arrow:SetSize(10, 10)
    p.arrow:SetPoint("CENTER", p, "CENTER", 1, 0); p.arrow:SetVertexColor(0.55, 1, 0.24); p.arrow:Hide()
    p.t:SetText("")
  end
  barF.cLoot = barCell("LOOTED")


  do
    local c = barF.cLoot
    c.sign = C.Text(c, "OVERLAY", "GameFontHighlightSmall"); barFont(c.sign, 9.5, "RIGHT")
    c.sign:SetPoint("RIGHT", c.v, "LEFT", -1, C.Widget.BAR_PLUS_UP)
  end
  barF.cParty = barCell("PARTY"); barF.cRate = barCell("PER HOUR"); barF.cTime = barCell("TIME"); barF.cPerf = barCell("FPS", "MS")
  local back = CreateFrame("Button", nil, barF); back:SetSize(16, 16); barF.back = back





  C.Widget.StepArt(back, true); back.kinaArt = back.kinaArt2
  back:SetScript("OnClick", function()
    local spot = C.Widget.Spot(back)
    C.SetWidgetBar(false)
    if w and w.minBtn then C.Widget.Align(w, w.minBtn, spot, "widget", "widgetScale") end
  end)
  tip(back, "Full widget", "Brings back the square widget.")
  local x = CreateFrame("Button", nil, barF, "UIPanelCloseButton"); x:SetSize(16, 16); barF.x = x
  x:SetScript("OnClick", function() C.ShowWidget(false) end)
  tip(x, "Hide", "Hides the widget. /kina widget (or the minimap button) brings it back; a running farm keeps going.")
  C.settings.pos = C.settings.pos or {}
  local p = C.settings.pos.widgetBar


  if type(C.settings.pos.widgetBarScale) ~= "number" then
    C.settings.pos.widgetBarScale = C.Widget.BAR_SCALE
    if type(p) == "table" and type(p[3]) == "number" then p[3], p[4] = p[3] / C.Widget.BAR_SCALE, (tonumber(p[4]) or 0) / C.Widget.BAR_SCALE end
  end
  if type(p) ~= "table" then barF:SetPoint("TOP", UIParent, "TOP", 0, -2) else C.RestorePos(barF, "widgetBar", "TOP", UIParent, "TOP", 0, -2) end









  C.Widget.BarDeco(barF, C.Skin and C.Skin.Current and C.Skin.Current())




  barF.scan = barButton(120, function() if C.StartScanLoop then C.StartScanLoop() end; C.Widget.RefreshBar() end)
  barF.scan:Hide()
  tip(barF.scan, "Scan AH", "Scans the auction house for prices. While a scan runs this shows how far it is.")
  function barF.placeScan()
    local sb = barF.scan
    local k = (barF.GetEffectiveScale and barF:GetEffectiveScale() or 1) / math.max(0.01, UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
    local bot = barF.GetBottom and barF:GetBottom()
    local low = bot ~= nil and bot * k < C.Widget.BAR_SCAN_FLIP
    local cap = C.Widget.BAR_H * 13 / 82
    sb:ClearAllPoints()
    if low then sb:SetPoint("BOTTOMLEFT", barF, "TOPLEFT", cap, (barF.decoKind == "cap") and (C.Widget.BAR_CAP_H - C.Widget.BAR_CAP_SINK) or 1)
    else sb:SetPoint("TOPLEFT", barF, "BOTTOMLEFT", cap, -1) end
    barF.scanAbove = low and true or false
  end
  function barF.placeGrip()
    if barF.placeScan then barF.placeScan() end
    local k = (barF.GetEffectiveScale and barF:GetEffectiveScale() or 1) / math.max(0.01, UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
    local g = barF.grip
    if g then
      local bot = barF.GetBottom and barF:GetBottom()
      local low = bot ~= nil and bot * k < C.Widget.BAR_GRIP_FLIP



      local k2 = C.Widget.BAR_GRIP_IN
      g:ClearAllPoints(); g:SetPoint("CENTER", barF, low and "TOPRIGHT" or "BOTTOMRIGHT", -k2, low and -k2 or k2)
      barF.gripTop = low and true or false
    end

    if barF.deco and barF.decoAt then
      local top = barF.GetTop and barF:GetTop()
      local sh = UIParent.GetHeight and UIParent:GetHeight()



      local dh = (barF.deco.GetHeight and barF.deco:GetHeight()) or 0
      local need = math.max(C.Widget.BAR_GRIP_FLIP, ((barF.decoAt[2] or 0) + dh / 2 + 1) * k)
      barF.decoNeed = need
      local high = top ~= nil and sh ~= nil and (sh - top * k) < need
      barF.deco:ClearAllPoints()
      if high and barF.decoLowAt then barF.deco:SetPoint("CENTER", barF, "BOTTOMLEFT", barF.decoLowAt[1], barF.decoLowAt[2])
      elseif high then barF.deco:SetPoint("CENTER", barF, "BOTTOMLEFT", barF.decoAt[1], -barF.decoAt[2])
      else barF.deco:SetPoint("CENTER", barF, "TOPLEFT", barF.decoAt[1], barF.decoAt[2]) end




      if barF.decoKind == "holly" and barF.deco.SetTexCoord then
        if high then barF.deco:SetTexCoord(0, 1, 1, 0) else barF.deco:SetTexCoord(0, 1, 0, 1) end
      end
      barF.decoFlip = (high and barF.decoKind == "holly") and true or false
      barF.decoLow = high and true or false
    end
    if barF.layCap then barF.layCap() end
  end

  C.MakeDraggable(barF, "widgetBar", nil, function() C.Widget.HoldTopRight(barF, "widgetBar"); barF.placeGrip() end)
  if C.ScaleGrip then
    barF.grip = C.ScaleGrip(barF, "widgetBarScale", 0.4, 4)
    if barF.grip then barF.grip:SetSize(8, 8); barF.grip:SetFrameLevel(barF:GetFrameLevel() + 30); barF.grip:HookScript("OnMouseUp", function() barF.placeGrip() end) end
  end
  barF.placeGrip()
  barF:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then showCompactMenu(barF) end end)
  local acc, n = 1, 0
  C.GuardScript(barF, "OnUpdate", "Widget:bar", function(_, el)
    acc = acc + (el or 0)
    if acc < 1 then return end
    acc = 0; n = n + 1




    local tp, bt = barF.GetTop and barF:GetTop(), barF.GetBottom and barF:GetBottom()
    if tp ~= barF.seenTop or bt ~= barF.seenBottom then barF.seenTop, barF.seenBottom = tp, bt; barF.placeGrip() end
    if C.session or n % 5 == 0 then C.Widget.RefreshBar() elseif n % 2 == 0 then C.Widget.RefreshBar(true) end
  end)
end

local function layBar()






  local x = (barF.strip and C.Widget.BAR_H * 13 / 82 or 2) + C.Widget.BAR_COIN_GAP
  local function put(f, wd, gap, dy) f:ClearAllPoints(); f:SetPoint("LEFT", barF, "LEFT", x, dy or barF.kinaDy or 0); f.x = x; if wd then f:SetWidth(wd) end; x = x + (wd or f:GetWidth() or 0) + (gap or 2) end
  put(barF.coin, 14, C.Widget.BAR_COIN_GAP)
  local run = C.session ~= nil
  put(barF.go, run and 30 or 34, run and 2 or C.Widget.BAR_BTN_GAP)
  if run then barF.pause:Show(); put(barF.pause, 18, C.Widget.BAR_BTN_GAP) else barF.pause:Hide() end
  local P = C.Widget.BAR_PAD
  for _, c in ipairs({ barF.cLoot, barF.cParty, barF.cRate, barF.cTime, barF.cPerf }) do
    if c:IsShown() then
      local cw
      if c.l2 then
        local function room(fs, digits)
          local t = fs:GetText() or ""
          local m = strW(fs)
          fs:SetText(string.rep("0", digits)); m = math.max(m, strW(fs)); fs:SetText(t)
          return math.ceil(m)
        end
        local v1, v2 = room(c.v, 3), room(c.v2, 3)
        c.v:SetWidth(v1); c.v2:SetWidth(v2)
        cw = P + strW(c.l) + 4 + v1 + 4 + 1 + 4 + strW(c.l2) + 4 + v2 + P
      else cw = P + strW(c.l) + 5 + ((c.sign and c.sign:IsShown()) and (strW1(c.sign) + 1) or 0) + strW(c.v) + P end
      put(c, math.ceil(cw), 2)
    end
  end



  local n = barF.iconN or 0
  local was = barF.kinaIconX
  if n > 0 then
    x = x + 2
    barF.kinaIconX = x
    x = x + n * 16 + (n - 1) * 1 + 2
  else barF.kinaIconX = nil end



  local moved = barF.kinaIconX ~= was
  x = x + 1
  put(barF.back, 16, C.Widget.BAR_X_GAP); put(barF.x, 16, 0)


  barF:SetWidth(math.ceil(x + 0.5 + (barF.strip and C.Widget.BAR_H * 13 / 82 or 2)))
  if barF.layStrip then barF.layStrip() end
  barF.laid = (barF.laid or 0) + 1
  if moved and C.Fly and C.Fly.Layout and C.Fly.HostOf and C.Fly.HostOf() == barF then C.Fly.Layout() end
end
function C.Widget.RefreshBar(perfOnly)
  if not (barF and barF:IsShown()) then return end
  local fps = GetFramerate and C.Plain(GetFramerate())
  local _, _, home, world = (GetNetStats or function() end)()
  home, world = C.Plain(home), C.Plain(world)
  local ms = (type(world) == "number" and world > 0 and world) or (type(home) == "number" and home) or nil
  local c = barF.cPerf
  if type(fps) == "number" then
    c.v:SetText("|cffc8c8c8" .. math.floor(fps + 0.5) .. "|r")
    local col = "45d459"
    if ms and ms >= 300 then col = "ff4a3b" elseif ms and ms >= 120 then col = "f2c230" end
    c.v2:SetText(ms and ("|cff" .. col .. math.floor(ms) .. "|r") or "-")
    c:Show()
  else c:Hide() end
  if not perfOnly then
    local net, rate, secs, live, paused = bareNumbers()
    local ps = C.session or (C.db.sessions and C.db.sessions[1])
    local party = C.PartyShown and C.PartyShown(ps) or false
    barF.cLoot.l:SetText(party and "YOU" or "LOOTED")
    local lc = barF.cLoot
    lc.v:SetText(C.Money(math.abs(net)))
    local sg = net < 0 and "-" or "+"
    if lc.signIs ~= sg then
      lc.signIs = sg; lc.sign:SetText(sg)
      lc.sign:ClearAllPoints(); lc.sign:SetPoint("RIGHT", lc.v, "LEFT", -1, sg == "+" and C.Widget.BAR_PLUS_UP or 0)
    end
    if party then
      if C.Now() - (barF.partyAt or -99) >= 5 or barF.partyOf ~= ps then barF.partyAt, barF.partyOf, barF.partyV = C.Now(), ps, C.PartyTotal(ps) end
      barF.cParty.v:SetText(C.Money(barF.partyV or 0)); barF.cParty:Show()
    else barF.cParty:Hide() end
    barF.cRate.v:SetText("|cfff0e2c4" .. (rate and C.Money(rate) or "-") .. "|r")
    barF.cTime.v:SetText((paused and "|cffffc54a" or "|cffd7cdb4") .. clock(secs) .. "|r")
    barF.go.t:SetText(live and "|cffffecd6Stop|r" or "|cffe1ffcdStart|r")
    if live then barF.go.face(0.62, 0.10, 0.08) else barF.go.face(0.13, 0.50, 0.13) end
    local p = barF.pause
    if p.bars then for _, t in ipairs(p.bars) do if paused then t:Hide() else t:Show() end end; if paused then p.arrow:Show() else p.arrow:Hide() end end
    p.paused = paused and true or false

    slow("cooldowns", C.Widget.RefreshCooldowns, true); slow("notice", C.Widget.RefreshNotice, true)
    slow("share", C.Widget.RefreshShare, true); slow("gather", C.Widget.RefreshGather, true)
    slow("mail", C.Widget.RefreshMail, true)

    if C.ahOpen then
      local txt = C.Widget.ScanText(false)
      local sb = barF.scan
      if sb.txt ~= txt then
        sb.txt = txt; sb.t:SetText(txt)
        sb:SetWidth(math.max(70, math.ceil(((sb.t.GetUnboundedStringWidth and sb.t:GetUnboundedStringWidth()) or sb.t:GetStringWidth() or 60) + 14)))
      end
      if not sb:IsShown() then sb:Show(); barF.placeScan() end
    elseif barF.scan:IsShown() then barF.scan:Hide() end
  end

  local key = (C.session and "r" or "i")
  for _, cc in ipairs({ barF.cLoot, barF.cParty, barF.cRate, barF.cTime, barF.cPerf }) do
    key = key .. "|" .. (cc:IsShown() and ((tostring(cc.l:GetText() or "") .. tostring(cc.v:GetText() or "") .. tostring(cc.v2 and cc.v2:GetText() or "")):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%d", "0")) or "")
  end
  if key ~= barF.key then barF.key = key; layBar() end
end
function C.Widget.Bar() return barF end
function C.Widget.ShowBar(show)
  if show then
    if not barF then buildBar() end


    barF.kinaBarHost = true
    barF.kinaOnIcons = function(n) if barF.iconN ~= n then barF.iconN = n; layBar(); if C.Fly and C.Fly.Layout then C.Fly.Layout() end end end
    if C.Fly and C.Fly.Host and C.Fly.HostOf() ~= barF then C.Fly.Host(barF) end
    barF:Show(); barF.key = nil; C.Widget.RefreshBar()
    if barF.placeGrip then barF.placeGrip() end
    if C.Fly and C.Fly.Layout then C.Fly.Layout() end
  else
    if barF then barF:Hide() end
    if w and C.Fly and C.Fly.Host and C.Fly.HostOf() ~= w then C.Fly.Host(w); C.Fly.Layout() end
  end
end
function C.SetWidgetBar(on)
  local wasBar = C.settings.widgetBar == true
  C.settings.widgetBar = on and true or nil
  if not w then return end
  local shown = C.settings.hudShown ~= false
  if compactMenu then compactMenu:Hide() end
  if on then
    C.settings.widgetMinimal, C.settings.widgetCompact = nil, nil
    if bare then bare:Hide() end
    w:Hide(); applyCompact()
    C.Widget.ShowBar(shown)
    if shown and not wasBar then C.Widget.Flash(barF) end
  else
    C.Widget.ShowBar(false)
    if shown then w:Show(); C.RefreshWidget(); if wasBar then C.Widget.Flash(w) end end
  end
  if C.Route and C.Route.Dock then pcall(C.Route.Dock) end
end





local shareMenu
local SHARE_TEX = "Interface\\AddOns\\Kina\\Media\\UI\\share"
local function shareTargets()
  local n = C.GroupSize and C.GroupSize() or 1
  local raid = IsInRaid and IsInRaid()
  local guild = IsInGuild and IsInGuild() and true or false
  local gname
  if guild and GetGuildInfo then local ok, g = pcall(GetGuildInfo, "player"); if ok then gname = g end end
  return {
    { key = raid and "RAID" or "PARTY", label = raid and "Raid" or "Party", ok = n > 1, why = "not in a group",
      note = n > 1 and ((n - 1) .. " with you") or nil, r = raid and 1 or 0.67, g = raid and 0.5 or 0.67, b = raid and 0 or 1 },
    { key = "GUILD", label = "Guild", ok = guild, why = "not in a guild", note = gname, r = 0.25, g = 1, b = 0.25 },
  }
end
local function buildShareMenu()
  if shareMenu then return shareMenu end
  local m = panel("SHARE THIS FARM IN"); shareMenu = m
  m:SetHeight(20 + 2 * 19 + 4)
  for i = 1, 2 do
    local r = CreateFrame("Button", nil, m); r:SetSize(C.Fly.LW - 10, 18); r:SetPoint("TOPLEFT", 5, -20 - (i - 1) * 19)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.l = C.Text(r, "OVERLAY", "GameFontHighlight"); r.l:SetPoint("LEFT", 5, 0)
    r.n = text(r, nil, "RIGHT"); r.n:SetPoint("RIGHT", -5, 0)
    r:SetScript("OnClick", function(self)
      local t = self.target
      if not (t and t.ok) then return end
      C.Fly.Close(); C.ShareFarm(t.key)
    end)
    m.rows[i] = r
  end
  return m
end
local function fillShareMenu(m)
  for i, t in ipairs(shareTargets()) do
    local r = m.rows[i]
    r.target = t
    r.l:SetText(t.label)
    if t.ok then
      r.l:SetTextColor(t.r, t.g, t.b); r.n:SetText(t.note or ""); r.n:SetTextColor(0.8, 0.76, 0.64)
      if r.Enable then r:Enable() end
    else
      r.l:SetTextColor(0.62, 0.59, 0.5); r.n:SetText(t.why); r.n:SetTextColor(0.62, 0.59, 0.5)
      if r.Disable then r:Disable() end
    end
  end
end
local function hasShare() return C.session ~= nil or (C.db and C.db.sessions and C.db.sessions[1] ~= nil) end

local shareAt, shareOn = -99, false
function C.Widget.RefreshShare()
  if C.Now() - shareAt >= 5 or not hasShare() then shareAt = C.Now(); shareOn = hasShare() and C.ShareReady and C.ShareReady() or false end
  C.Fly.Set("share", shareOn)
end
C.Widget.ShareMenu = function() return shareMenu end

C.Fly.Add("route", { side = "bottom", arrow = C.Route and C.Route.ARROW, frame = function() return C.Route.Guide() end, fill = function() C.Route.Fill() end,
  tip = function() local t = C.Route.Active(); return "Route" .. (t and (": " .. (t.goal or t.title or "")) or ""), "Every step of the way, with its own arrow. The loose arrow on your screen can be dragged anywhere." end })
C.Fly.Add("share", { side = "left", icon = SHARE_TEX, iconSize = 12, frame = buildShareMenu, fill = function() fillShareMenu(shareMenu) end,
  tip = function()
    local msg = C.ShareLine and C.ShareLine()
    return "Share this farm", msg and ("Pick party or guild chat. It posts:\n|cff99ccff" .. msg:gsub("^Kina %- Gold & Farming Intelligence: ", "") .. "|r") or "Nothing to share yet: start a farm."
  end })




local GATHER = { herbs = { prof = "Herbalism", item = 2447, head = "HERBS ON YOUR MINIMAP" }, ores = { prof = "Mining", item = 2770, head = "ORES ON YOUR MINIMAP" } }
local function gatherIcon(id)
  return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end



local GROW, GONE = 15, 16
local function buildGather(k)
  local G = GATHER[k]
  if G.f then return G.f end
  local f = panel(G.head); G.f = f
  local function link(label, w, x, fn, t1, t2)
    local b = CreateFrame("Button", nil, f); b:SetSize(w, 14); b:SetPoint("TOPLEFT", x, -19)
    b.t = text(b); b.t:SetPoint("LEFT", 0, 0); b.t:SetText("|cffffb84d" .. label .. "|r")
    b:SetScript("OnClick", fn); tip(b, t1, t2)
    return b
  end
  local function setAll(on) C.MinimapNodes.SetAll(G.prof, on); if C.GatherPicker then C.GatherPicker.Apply() end; C.Widget.RefreshGather() end
  f.all = link("Tick all", 50, 9, function() setAll(true) end, "Tick all", "Every one of them shows on your minimap.")
  f.none = link("Clear", 40, 66, function() setAll(false) end, "Clear", "None of them show, until you tick some.")
  f.full = link("Full list", 50, C.Fly.LW - 60, function() C.Fly.Close(); if C.GatherPicker then C.GatherPicker.Open(k) end end, "The full list",
    "The big window: prices, where each one grows, and the automatic ways to pick.")
  return f
end
local function gatherRow(f, i)
  local r = f.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, f); r:SetHeight(GROW)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r.box = r:CreateTexture(nil, "ARTWORK"); r.box:SetSize(15, 15); r.box:SetPoint("LEFT", 0, 0); r.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
  r.tick = r:CreateTexture(nil, "OVERLAY"); r.tick:SetSize(15, 15); r.tick:SetPoint("CENTER", r.box, "CENTER", 0, 0); r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(13, 13); r.ic:SetPoint("LEFT", 17, 0)
  if r.ic.SetTexCoord then r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  r.p = text(r, nil, "RIGHT"); r.p:SetPoint("RIGHT", -2, 0)
  r.l = text(r); r.l:SetPoint("LEFT", 33, 0); r.l:SetPoint("RIGHT", r.p, "LEFT", -4, 0)
  if r.l.SetWordWrap then r.l:SetWordWrap(false) end
  r:SetScript("OnClick", function(self)
    if not self.item then return end
    C.MinimapNodes.Toggle(self.prof, self.item); if C.GatherPicker then C.GatherPicker.Apply() end
    C.Widget.RefreshGather()
  end)
  r:SetScript("OnEnter", function(self)
    if not self.item then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.full or "", 1, 0.82, 0.2)
    GameTooltip:AddLine((self.on and "On your minimap. Click to take it off." or "Not on your minimap. Click to show it.")
      .. (self.skill and ("\nNeeds " .. self.skill .. " skill.") or "") .. ((self.price or 0) > 0 and ("\nSells for about " .. brief(self.price) .. " each.") or ""), 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.rows[i] = r
  return r
end
local function fillGather(k)
  local G, M = GATHER[k], C.MinimapNodes
  local f = buildGather(k)
  local allowed = M.Allowed(G.prof) or {}
  local items = M.ItemsOf(G.prof)
  local priced = not (C.HasPrices and not C.HasPrices())
  local two = #items > GONE
  local per = two and math.ceil(#items / 2) or #items
  local colW = two and math.floor((C.Fly.LW - 16) / 2) or (C.Fly.LW - 14)
  for i, it in ipairs(items) do
    local r = gatherRow(f, i)
    local col, row = two and math.floor((i - 1) / per) or 0, two and (i - 1) % per or (i - 1)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 7 + col * (colW + 2), -36 - row * GROW); r:SetWidth(colW)
    local on = allowed[it.item] and true or false
    local nm = (GetItemInfo and GetItemInfo(it.item)) or it.name:gsub(" Mineral Vein$", ""):gsub(" Vein$", ""):gsub(" Deposit$", "")
    local p = priced and (M.Price(it.item)) or 0
    r.item, r.prof, r.on, r.full, r.skill, r.price = it.item, G.prof, on, nm, it.skill, p
    r.ic:SetTexture(gatherIcon(it.item))
    if r.ic.SetDesaturated then r.ic:SetDesaturated(not on) end
    if on then r.tick:Show() else r.tick:Hide() end
    r.l:SetText(on and nm or (GREY .. nm .. "|r"))
    r.p:SetText((not two and (p or 0) > 0) and ("|cffffd24a" .. brief(p) .. "|r") or "")
    r:Show()
  end
  for i = #items + 1, #f.rows do f.rows[i]:Hide() end
  if f.more then f.more:SetText("") end
  f:SetHeight(36 + per * GROW + 6)
  C.Fly.Fit(k)
end
function C.Widget.Gather(k) return GATHER[k] and GATHER[k].f end
local gatherChecked = 0
function C.Widget.RefreshGather()
  local M = C.MinimapNodes
  for k, G in pairs(GATHER) do
    C.Fly.Set(k, M and M.Skill and M.Skill(G.prof) and C.settings.minimapNodes ~= false and true or false)
    if C.Fly.IsOut(k) then pcall(fillGather, k) end
  end
  if C.GatherPicker and C.GatherPicker.CheckMaxed and C.Now() - gatherChecked >= 5 then gatherChecked = C.Now(); pcall(C.GatherPicker.CheckMaxed) end
end
for k, G in pairs(GATHER) do
  C.Fly.Add(k, { side = "left", crop = true, icon = function() return gatherIcon(G.item) end,
    frame = function() return buildGather(k) end, fill = function() fillGather(k) end,
    tip = function()
      local M = C.MinimapNodes
      local n = 0
      for _ in pairs(M.Allowed(G.prof) or {}) do n = n + 1 end
      return k == "herbs" and "Herbs" or "Ores", n .. " of " .. #M.ItemsOf(G.prof) .. " show on your minimap. Click to see them and choose."
    end })
end

local function setupCompact()

  local b = CreateFrame("Button", nil, w)
  b:SetSize(24, 24); b:SetPoint("TOPRIGHT", w, "TOPRIGHT", -21, 1); b:SetFrameLevel(w:GetFrameLevel() + 47)




  if chipIron then b:SetSize(16, 16); b:ClearAllPoints(); b:SetPoint("TOPRIGHT", w, "TOPRIGHT", -2, -8); w.minOnIron = nil end
  b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
  function b.kinaArt(compact) C.Widget.StepArt(b, false) end
  C.Widget.miniArt = b
  b.kinaArt(C.WidgetCompact())
  w.minBtn = b

  b:SetScript("OnClick", function()
    local spot = C.Widget.Spot(b)
    if C.WidgetCompact() then
      C.SetWidgetMinimal(true)
      local bare = C.Widget.Bare and C.Widget.Bare()
      if bare then C.Widget.Align(bare, bare.back, spot, "widgetBare", "widgetBareScale"); bare.kick = true end
    else
      C.SetWidgetCompact(true)
      C.Widget.Align(w, b, spot, "widget", "widgetScale")
    end
  end)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine(C.WidgetCompact() and "Minimalist widget" or "Compact widget")
    GameTooltip:AddLine(C.WidgetCompact() and "Just the gold, gold an hour and the time, with no frame. Its own button brings the full widget back." or (w.sq and "The same widget without the party box." or "Shows only the gold, the clock and the boxes. Right-click it for Start, Pause, Log and Kina."), 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  w.miniBtn = b

  for _, f in ipairs(belowTiles()) do
    if f and f.HookScript then f:HookScript("OnShow", function(self) if C.WidgetCompact() then self.kinaWasShown = true; self:Hide() end end) end
  end

  w:HookScript("OnMouseUp", function(_, btn) if btn == "RightButton" then showCompactMenu() end end)
  for _, tl in ipairs({ w.tNet, w.tCoin, w.tLoot, w.tKills }) do
    if tl and tl.HookScript then tl:HookScript("OnMouseUp", function(_, btn) if btn == "RightButton" then showCompactMenu() end end) end
  end
  applyCompact()
end
C.Widget.ApplyCompact = applyCompact






local CINZEL = "Interface\\AddOns\\Kina\\Media\\Fonts\\Cinzel-Bold.ttf"
local pkFly
local function pocketsData()
  local s = C.session
  local pk = s and s.pk
  if not pk then return { picks = 0, coin = 0, items = {} }, 0, {} end
  local total, list = pk.coin or 0, {}
  for id, n in pairs(pk.items or {}) do
    local per = (C.LootWorth and C.LootWorth(id)) or (C.FarmValue and C.FarmValue(id)) or 0
    local v = (tonumber(per) or 0) * n
    total = total + v
    list[#list + 1] = { id = id, n = n, v = v }
  end
  table.sort(list, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.id < b.id end)
  return pk, total, list
end
local function itemLine(id, n)
  local nm, q
  if GetItemInfo then nm, _, q = GetItemInfo(id) end
  if not nm then local r = C.Item and C.Item(id); nm = r and r.name end
  nm = nm or ("item " .. id)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  local hex = (c and c.hex) or "|cffffffff"
  return hex .. nm .. (n > 1 and (" x" .. n) or "") .. "|r"
end
local function flyRows()
  local pk, total, list = pocketsData()
  local rows = {}



  local PG = C.PickGoal
  if PG and PG.On() and PG.Count() > 0 then
    local goal = {}
    for id in pairs(PG.Chosen()) do if C.Data.pickItems[id] then goal[#goal + 1] = { id = id, v = (PG.Value(id)) } end end
    table.sort(goal, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.id < b.id end)
    for i = 1, math.min(6, #goal) do
      local g = goal[i]
      local got, rate = PG.FarmStats(g.id)
      local nm = PG.Name(g.id)
      rows[#rows + 1] = { "|T" .. PG.Icon(g.id) .. ":12:12:0:0:64:64:5:59:5:59|t " .. nm .. "  " .. (got > 0 and "|cffffffff" or "|cff9d9d9d") .. got .. "|r"
        .. (rate and (" |cff9d9d9d(" .. C.Pct(rate) .. ")|r") or ""), "|cffffc54a" .. C.Money(math.floor(g.v + 0.5)) .. "|r" }
    end
    if #goal > 6 then rows[#rows + 1] = { "|cffcdc2a4" .. (#goal - 6) .. " more picked|r", "" } end
    local n, best = PG.NearYou()
    if n then
      rows[#rows + 1] = { (n > 0 and "|cff7cfc00" or "|cffcdc2a4") .. n .. " near you ready|r",
        best and ("|cffcdc2a4" .. math.floor(best + 0.5) .. " yd to nearest|r") or "|cff9d9d9dnone known in this zone|r" }
    end
    rows[#rows + 1] = "sep"
  end
  rows[#rows + 1] = { (pk.picks or 0) .. (pk.picks == 1 and " pick" or " picks"), "|cffffc54a" .. C.Money(math.floor(total)) .. "|r" }
  rows[#rows + 1] = { "|cffcdc2a4Coin|r", "|cffffc54a" .. C.Money(pk.coin or 0) .. "|r" }
  rows[#rows + 1] = "sep"
  if #list == 0 then rows[#rows + 1] = { "|cffcdc2a4No items yet|r", "" } end
  for i = 1, math.min(12, #list) do
    rows[#rows + 1] = { itemLine(list[i].id, list[i].n), "|cffffc54a" .. C.Money(math.floor(list[i].v)) .. "|r" }
  end
  if #list > 12 then rows[#rows + 1] = { "|cffcdc2a4" .. (#list - 12) .. " more|r", "" } end
  return rows
end
local function buildPockets()
  if pkFly then return pkFly end
  pkFly = panel("POCKETS THIS FARM")
  local ft = text(pkFly); ft:SetWordWrap(true)
  ft:SetText(GREY .. "Part of the farm's total. AH prices; vendor price when it won't sell.|r")
  pkFly.foot = ft
  return pkFly
end
local function fillFly()
  if not C.Fly.IsOut("pockets") then return end
  local f = buildPockets()
  local rows = flyRows()
  local W0, y = C.Fly.Wide(), -20
  f.l = f.l or {}; f.r = f.r or {}; f.seps = f.seps or {}
  local li, si = 0, 0
  for _, row in ipairs(rows) do
    if row == "sep" then
      si = si + 1
      local t = f.seps[si] or f:CreateTexture(nil, "ARTWORK"); f.seps[si] = t
      t:SetColorTexture(0.35, 0.25, 0.14, 1); t:SetHeight(1)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y - 3); t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, y - 3); t:Show()
      y = y - 6
    else
      li = li + 1
      local l = f.l[li] or text(f); f.l[li] = l
      local r = f.r[li] or text(f, nil, "RIGHT"); f.r[li] = r
      r:ClearAllPoints(); r:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, y); r:SetText(row[2])
      l:ClearAllPoints(); l:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y); l:SetText(row[1]); l:SetWidth(math.max(60, W0 - 28 - (r:GetStringWidth() or 0)))
      l:Show(); r:Show()
      y = y - 13
    end
  end
  for i = li + 1, #f.l do f.l[i]:Hide(); f.r[i]:Hide() end
  for i = si + 1, #f.seps do f.seps[i]:Hide() end
  f.foot:ClearAllPoints(); f.foot:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y - 4); f.foot:SetWidth(W0 - 20)
  f:SetHeight(-y + 2 + math.max(12, math.ceil(f.foot:GetStringHeight() or 24)) + 5)
  C.Fly.Fit("pockets")
end
C.Fly.Add("pockets", { side = "bottom", icon = "Interface\\Icons\\INV_Misc_Bag_11", crop = true, short = "", frame = buildPockets, fill = fillFly,
  tip = function()
    local pk, total = pocketsData()
    return "Pockets", (pk.picks or 0) == 0 and "No picks yet this farm." or ((pk.picks .. (pk.picks == 1 and " pick" or " picks")) .. " this farm, worth " .. C.Money(math.floor(total)) .. ". Click for what they were.")
  end })
local function chip(parent, label, dot)
  local c = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  c:SetHeight(15)
  if c.SetBackdrop then
    c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    c:SetBackdropColor(0.10, 0.065, 0.045, 0.92); c:SetBackdropBorderColor(0.72, 0.53, 0.18, 1)
  end
  local x = 5
  if dot then
    c.dot = c:CreateTexture(nil, "OVERLAY"); c.dot:SetTexture("Interface\\AddOns\\Kina\\Media\\route_dot")
    c.dot:SetSize(6, 6); c.dot:SetPoint("LEFT", 5, 0); x = 13
  end
  c.num = C.Text(c, "OVERLAY", "GameFontHighlightSmall"); c.num:SetPoint("LEFT", x, 0)
  c.num:SetTextColor(0.95, 0.9, 0.78)
  c.lab = C.Text(c, "OVERLAY", "GameFontNormalSmall")
  c.lab:SetFont(CINZEL, 7.5, ""); if not c.lab:GetFont() then c.lab:SetFontObject(GameFontNormalSmall) end
  c.lab:SetTextColor(0.93, 0.84, 0.64); c.lab:SetText(label); c.lab:SetPoint("BOTTOMLEFT", c.num, "BOTTOMRIGHT", 3, 1)
  c.x = x
  return c
end
local function setupPockets()
  if not w or w.perfSet then return end
  if not w.sq then w.perf:SetAlpha(0) end
  w.perfSet = true
end



C.Fly.Add("perf", { side = "bottom", plain = true, tip = function() return "Frames and latency", "Frames a second, and your latency to the game server (green, yellow from 120 ms, red from 300 ms)." end })
function C.Widget.RefreshPerf()
  if not (w and C.Fly) then return end
  local fps = GetFramerate and C.Plain(GetFramerate())
  local _, _, home, world = (GetNetStats or function() end)()
  home, world = C.Plain(home), C.Plain(world)
  local ms = (type(world) == "number" and world > 0 and world) or (type(home) == "number" and home) or nil
  if w.sq then
    C.Fly.Set("perf", false)
    if type(fps) ~= "number" then w.perf:SetText(""); w.perfMs:SetText(""); return end
    w.perf:SetText("|cffaaaaaa" .. math.floor(fps + 0.5) .. " fps|r")
    local col = "45d459"
    if ms and ms >= 300 then col = "ff4a3b" elseif ms and ms >= 120 then col = "f2c230" end
    w.perfMs:SetText(ms and ("|cff" .. col .. math.floor(ms) .. " ms|r") or "")
    return
  end
  if type(fps) ~= "number" then C.Fly.Set("perf", false); return end
  local f = tostring(math.floor(fps + 0.5))
  local label = f .. " fps"
  if ms then
    local col = "45d459"
    if ms >= 300 then col = "ff4a3b" elseif ms >= 120 then col = "f2c230" end
    label = label .. "  |cff" .. col .. math.floor(ms) .. " ms|r"
  end
  C.Fly.Set("perf", true, label, nil, f)
end
function C.Widget.PocketsFly() return pkFly end
function C.Widget.RefreshPockets()
  if not w then return end
  local s = C.session
  local P = C.Pockets
  local on = s and P and P.Active and P.Active() and C.settings.widgetPockets ~= false and true or false
  C.Fly.Set("pockets", on, "Pockets")
  if on then fillFly() end
end

function C.ShowWidget(show)
  if show and not w then build(); pcall(setupPockets); pcall(setupCompact) end
  C.settings.hudShown = show and true or false
  if w and C.WidgetBar() then
    w:Hide(); if bare then bare:Hide() end
    C.Widget.ShowBar(show)
  elseif w and C.WidgetMinimal() then
    if not bare then buildBare() end
    w:Hide(); if show then bare:Show(); C.Widget.RefreshBare() else bare:Hide() end
  elseif w then if show then w:Show(); C.RefreshWidget() else w:Hide() end end
  if C.Route and C.Route.Dock then pcall(C.Route.Dock) end
end
C.ShowHUD = C.ShowWidget

function C.ResetWidget()
  if w then C.RestorePos(w, "widget", "TOP", UIParent, "TOP", 0, -120) end
end


local ticker = CreateFrame("Frame")
local tacc = 0
C.GuardScript(ticker, "OnUpdate", "Widget:768", function(_, el)
  tacc = tacc + el
  if tacc < 5 or not C.ready then return end
  tacc = 0
  if not (w and w:IsShown()) then C.SessionTick() end
end)

C.OnSessionChange = function() C.RefreshWidget(); if C.Refresh then C.Refresh() end end
C.On("PLAYER_LOGIN", function()

  if C.db and not C.db.widgetSolid2980 then C.db.widgetSolid2980 = true; if C.settings then C.settings.widgetAlpha = nil end end



  if C.db and not C.db.widgetSolid2985 then C.db.widgetSolid2985 = true; if C.settings then C.settings.widgetAlpha = nil end; if applyAlpha then applyAlpha() end end


  if C.db and not C.db.timerOff2983 then C.db.timerOff2983 = true; if C.settings then C.settings.farmPreset = 0 end end
  C.ShowWidget(C.settings.hudShown ~= false)
end)
