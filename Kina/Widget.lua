-- Kina: farm widget (P1.0.2 redesign).
-- Header: mode chip (SOLO / DUO / PAUSED / SYNCING) and SND, %, x.
-- Hero: gold per hour, big; clock and timer beside it.
-- Tiles: NET, COIN, LOOT, KILLS. Best drop with its icon (it flashes on a big drop).
-- Pay / Ask row after a split, then Start/Stop, Pause, Log, Kina.
-- Start plays the "gates open" fanfare; Stop (by hand or timer) plays the
-- "city cheers" finale. SND turns both off; % changes the background.
local _, C = ...
function C.WidgetAlpha()
  local a = C.settings and tonumber(C.settings.widgetAlpha)
  return (a and a >= 0.2 and a <= 1) and a or 1
end
-- forceSee: while the slider moves, show the chosen opacity even with the mouse over it
function C.ApplyWidgetAlpha(forceSee)
  local wf = _G.KinaWidget
  if not (wf and wf:IsShown()) then return end
  local a = C.WidgetAlpha()
  if not forceSee and a < 1 and MouseIsOver and MouseIsOver(wf) then a = 1 end
  if math.abs((wf:GetAlpha() or 1) - a) > 0.01 then wf:SetAlpha(a) end
end
local floor = math.floor
local W, H = 300, 212
local function ironOn() return C.Skin and C.Skin.On() end
local w -- the widget frame

local GOLD = { 1, 0.63, 0.06 }
local BG = { 0.03, 0.05, 0.11 }
local TILE = { 0.07, 0.10, 0.20 }

local function clock(sec)
  sec = math.max(0, floor(sec or 0))
  return string.format("%d:%02d:%02d", floor(sec / 3600), floor(sec / 60) % 60, sec % 60)
end
local function signed(cp)
  if not cp then return "--" end
  return (cp < 0 and "|cffff6060-" or "|cff7CFC00+") .. C.Money(math.abs(cp)) .. "|r"
end
local function text(parent, font, justify)
  -- 1.1.1: Kina's own font copies, so the widget follows the Text size setting (115% by default)
  local fs = C.Text and C.Text(parent, "OVERLAY", font or "GameFontHighlightSmall") or parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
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

-- best single drop this session by value
local function bestDrop(s)
  local bestID, bestV, bestN = nil, 0, 0
  -- 1.0.10: a shared farm's best drop comes from the shared log (priced by the leader),
  -- so every widget shows the same one
  if s.sync and s.sync.chain then
    local ex = C.FarmSync and C.FarmSync.Excluded and C.FarmSync.Excluded(s.sync) or {}
    local cnt, val, who = {}, {}, {}
    for _, ev in ipairs(s.sync.chain) do
      if ev.kind == "L" and not ex[ev.seq] then
        local id, n, _, v = (ev.data or ""):match("^(%d*):(%d*):([^:]*):(%-?%d*)$")
        id, n, v = tonumber(id), tonumber(n) or 1, tonumber(v) or 0
        if id then
          cnt[id] = (cnt[id] or 0) + n; val[id] = (val[id] or 0) + n * v
          who[id] = who[id] or {}; who[id][ev.origin or "?"] = true
        end
      end
    end
    for id, v in pairs(val) do if v > bestV then bestID, bestV, bestN = id, v, cnt[id] end end
    -- 1.2.6: whose drop it was (not whose Kina priced it)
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
  local c = (C.Skin and C.Skin.On()) and { 0.055, 0.055, 0.06 } or BG -- iron look: neutral near-black, no navy
  if w and w.bg then w.bg:SetColorTexture(c[1], c[2], c[3], C.settings.widgetAlpha or 0.85) end
end

-- the four stat tiles
local function setTile(t, value, sub)
  t.value:SetText(value or "--")
  t.sub:SetText(sub or "")
end
-- 0.9.21 (Taylor: "I need in-game exp/hr on the widget"): the fourth tile is character
-- XP per hour (the game's experience, not Kina XP), with the kills underneath. At max
-- level there's no XP to earn, so it goes back to kills.
local function atMax()
  local ok, lv = pcall(UnitLevel, "player")
  local okM, mx = pcall(function() return GetMaxPlayerLevel and GetMaxPlayerLevel() end)
  if not ok or not okM or type(lv) ~= "number" or type(mx) ~= "number" then return false end
  return lv >= mx
end
local function shortXP(n)
  n = math.floor(n or 0)
  if n >= 10000 then return string.format("%.1fk", n / 1000) end
  return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end
-- 1.0.2 (Taylor: "Net Looted and Net Gained which includes quest rewards"): the second
-- tile is everything the farm brought in: what was looted plus quest reward gold.
local function questGold(s) return (s and s.money and s.money.quest) or 0 end
local function setGained(t, s, net)
  local q = questGold(s)
  local v = (net or 0) + q
  -- 2.0.4: the one gold box: loot, coin and quests, minus what you used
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
    -- you are owed: ask the payer to settle (they get a Pay popup)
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

local lastBest -- flash the best-drop line when a new top drop lands
local function showBest(s)
  local id, v, n, looter = nil, 0, 0, nil
  if s then id, v, n, looter = bestDrop(s) end
  if id then
    local r = C.Item(id)
    w.bestIcon:SetTexture(itemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"); w.bestIcon:Show()
    w.best:SetText(string.format("|cff9d9d9dBest|r  %s%s  |cffffc54a%s|r", (r and r.name or ("item " .. id)):sub(1, 22), n > 1 and (" x" .. n) or "", C.Money(v)))
    if lastBest and lastBest ~= id and v >= 10000 then w.flash = 1.5 end
    lastBest = id
  else
    w.bestIcon:Hide(); w.best:SetText(s and "|cff9d9d9dNo drops yet|r" or "")
    lastBest = nil
  end
end

-- (plain locals, not fields on the frame: 1.2.2)
local chipIron, modeWord = false, nil
-- the line under gold per hour; in the iron look it carries the mode ("per hour · duo · Darkshore")
local function setSub(txt)
  if chipIron then
    txt = txt:gsub("^per hour, group", "per hour")
    if modeWord then
      local head, rest = txt:match("^(%S+ %S+)%s+(.*)$")
      if head then txt = head .. "  |cff6f6f6f·|r  " .. modeWord .. "  |cff6f6f6f·|r  " .. rest
      else txt = txt .. "  |cff6f6f6f·|r  " .. modeWord end
    end
  end
  w.rateSub:SetText(txt)
end
-- 0.9.23 (Taylor: "people won't know what that number is"): "/h" right after the big
-- gold-per-hour figure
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
  if chipIron then
    -- 1.2.2: no badge in the header; the mode goes into the line under the gold
    local function up(v) return math.floor(math.min(1, 0.35 + v * 1.6) * 255) end
    modeWord = (textv ~= "READY") and string.format("|cff%02x%02x%02x%s|r", up(r), up(g), up(b), textv:lower()) or nil
    return
  end
  w.chip.bg:SetColorTexture(r, g, b, 0.9)
  w.chip:SetWidth(math.max(40, (w.chip.text:GetStringWidth() or 30) + 12))
end

-- 1.5.3 (Taylor): your party under the widget: each member's portrait in their standing
-- ring (their Kina level on the plate, a mentor star when they have one); click one for
-- their Kina profile. Hidden when you're alone.
local strip
local NOKINA = setmetatable({}, { __mode = "k" }) -- 0.9.23: cells showing someone without Kina
local function first(n) return n and (tostring(n):match("^([^%-]+)") or tostring(n)) or "" end
local function partyStrip()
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
  if #mates == 0 then if strip then strip:Hide() end; return end
  if not strip then
    strip = CreateFrame("Frame", nil, w); C.Widget.strip = strip
    strip:SetHeight(78)
    -- 2.0 (Taylor: "a way to minimize the party section, or resize it"): a header row:
    -- "Party (n)" on the left; smaller / bigger and hide / show as Kina buttons on the right
    strip.head = strip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    strip.head:SetPoint("TOPLEFT", strip, "TOPLEFT", 10, -7)
    strip.head:SetTextColor(1, 0.82, 0.29)
    local function sb(label, wdt, fn, tipTitle, tipText)
      local b = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
      b:SetSize(wdt, 16); b:SetText(label)
      if b:GetFontString() then b:GetFontString():SetFontObject("GameFontHighlightSmall") end
      if C.Skin and C.Skin.Button then C.Skin.Button(b) end
      b:SetScript("OnClick", fn)
      tip(b, tipTitle, tipText)
      return b
    end
    strip.tog = sb("Hide", 44, function() C.settings.stripHidden = not C.settings.stripHidden; pcall(partyStrip) end,
      "Party portraits", "Hide or show your party's portraits under the widget.")
    strip.tog:SetPoint("TOPRIGHT", strip, "TOPRIGHT", -8, -5)
    local function step(d)
      local v = math.max(0.6, math.min(1.2, (C.settings.stripScale or 1) + d))
      C.settings.stripScale = math.floor(v * 10 + 0.5) / 10
      pcall(partyStrip)
    end
    strip.bigger = sb("+", 18, function() step(0.1) end, "Bigger portraits", "Makes the party portraits bigger.")
    strip.bigger:SetPoint("RIGHT", strip.tog, "LEFT", -6, 0)
    strip.smaller = sb("-", 18, function() step(-0.1) end, "Smaller portraits", "Makes the party portraits smaller.")
    strip.smaller:SetPoint("RIGHT", strip.bigger, "LEFT", -3, 0)
    if C.Skin and C.Skin.On() and C.Skin.Panel then C.Skin.Panel(strip, 6)
    else local bg = strip:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.6) end
    strip.cells = {}
    for i = 1, 4 do
      local c = CreateFrame("Button", nil, strip); c:SetSize(70, 70)
      c.box = CreateFrame("Frame", nil, c); c.box:SetSize(38, 38); c.box:SetPoint("TOP", 0, -10)
      c.portrait = c.box:CreateTexture(nil, "ARTWORK")
      c.cos = C.Cos.Portrait(c.box, c.portrait)
      c.cos.plate:SetSize(44, 22); C.Cos.Font(c.cos.num, 9, "OUTLINE")
      c.name = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); c.name:SetPoint("BOTTOM", 0, 0); c.name:SetWidth(70)
      if c.name.SetWordWrap then c.name:SetWordWrap(false) end
      local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.67, 0.17, 0.08)
      -- 0.9.23: a Kina user opens their profile; someone without Kina gets Kina shared in party chat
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
  end
  local gapY = (C.Skin and C.Skin.On()) and -12 or -4 -- (below the iron rim, which overhangs)
  strip:ClearAllPoints(); strip:SetPoint("TOPLEFT", w, "BOTTOMLEFT", 0, gapY); strip:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", 0, gapY)
  local cw = (w:GetWidth() or 324) / 4
  local hidden = C.settings.stripHidden
  local sc = math.max(0.6, math.min(1.2, C.settings.stripScale or 1))
  -- 2.1.10 (Taylor: "the widget when full party is in has problems with overlap"): a full
  -- party never gets bigger than fits: each portrait (ring and laurel about 86 wide) gets
  -- its own room, and the size shrinks to fit instead of overlapping
  local Wd = (w:GetWidth() or 324) - 8
  local VIS = 86
  if #mates > 0 then sc = math.min(sc, (Wd / #mates) / VIS) end
  strip.head:SetText("Party (" .. #mates .. ")")
  strip.tog:SetText(hidden and "Show" or "Hide")
  strip.smaller:SetShown(not hidden); strip.bigger:SetShown(not hidden)
  strip:SetHeight(hidden and 26 or (26 + 74 * sc))
  for i, c in ipairs(strip.cells) do
    local m = mates[i]
    if m and hidden then c:Hide()
    elseif m then
      -- (offsets in the cell's own scale)
      c:SetScale(sc)
      local slot = math.min(Wd / #mates, math.max(cw * sc, VIS * sc))
      local x0 = ((w:GetWidth() or 324) - slot * #mates) / 2
      c:ClearAllPoints(); c:SetPoint("TOP", strip, "TOPLEFT", (x0 + slot * (i - 0.5)) / sc, -26 / sc)
      c.who = m.name
      local vis = UnitIsVisible and UnitIsVisible(m.u) and "v" or "f"
      if c.lastUnit ~= m.u .. m.name .. vis then
        if C.Profile and C.Profile.SetPortrait then C.Profile.SetPortrait(c.portrait, m.name) elseif SetPortraitTexture then pcall(SetPortraitTexture, c.portrait, m.u) end
        c.lastUnit = m.u .. m.name .. vis
      end
      local pr = C.Share and C.Share.ProfileOf and C.Share.ProfileOf(m.name)
      local stand = pr and pr.stand
      local sname = type(stand) == "number" and C.Rep and C.Rep.StandingOf(stand) or nil
      local klv = (C.Progress and C.Progress.RingOf and C.Progress.RingOf(pr)) or (pr and pr.kinaLv) -- 2.0.14: Renown rank
      C.Cos.UpdatePortrait(c.cos, C.Cos.TheirRing(pr, sname or "Unproven"), (klv and klv > 0) and klv or 1, pr and pr.recruits)
      if C.Cos.SetFounder then C.Cos.SetFounder(c.cos, pr and pr.dev) end
      if C.Cos.SetBond then C.Cos.SetBond(c.cos, C.Cos.BondFor(m.name)) end
      if klv and klv > 0 then c.cos.plate:Show(); c.cos.num:Show() else c.cos.plate:Hide(); c.cos.num:Hide() end
      NOKINA[c] = (pr == nil) or nil
      if C.Cos.SetPlain then C.Cos.SetPlain(c.cos, pr == nil) end
      c.name:SetText((pr and "|cffffffff" or "|cff9d9d9d") .. m.name .. "|r")
      c:Show()
    else c:Hide(); c.who = nil end
  end
  strip:Show()
end

function C.RefreshWidget()
  if not (w and w:IsShown()) then return end
  pcall(refreshPay)
  pcall(partyStrip)
  if C.WidgetCompact and C.WidgetCompact() and C.Widget.ApplyCompact then pcall(C.Widget.ApplyCompact) end
  if w.perf then
    local ok, txt = pcall(function()
      local fps = GetFramerate and C.Plain(GetFramerate())
      local _, _, home, world = (GetNetStats or function() end)()
      home, world = C.Plain(home), C.Plain(world)
      local ms = (type(world) == "number" and world > 0 and world) or (type(home) == "number" and home) or nil
      local out = {}
      if type(fps) == "number" then out[#out + 1] = math.floor(fps + 0.5) .. " fps" end
      if ms then out[#out + 1] = math.floor(ms) .. " ms" end
      return table.concat(out, "  ")
    end)
    w.perf:SetText(ok and ("|cff8a8a8a" .. txt .. "|r") or "")
  end
  -- 1.1.0: the Scan AH button and what it's doing
  if w.scan then
    if C.ahOpen and not w.pay:IsShown() then
      local sc = C.scan or {}
      local left = C.ScanCooldown and C.ScanCooldown() or 0
      local txt
      if sc.phase == "request" then txt = "Scan AH: asking the auction house..."
      elseif sc.phase == "read" or sc.phase == "items" then txt = string.format("Scan AH: reading %d%%", math.floor(100 * (sc.done or 0) / math.max(1, sc.total or 1)))
      elseif sc.phase == "done" then txt = string.format("|cff7CFC00Scan done: %d listings|r", sc.rows or 0)
      elseif left > 0 then txt = string.format("%s  |cff9d9d9d(next in %d:%02d)|r", C.scanLoop and "Auto-scanning" or "Scan AH", math.floor(left / 60), left % 60)
      else txt = C.scanLoop and "Auto-scanning: scanning now" or "Scan AH" end
      local was = w.scan:IsShown()
      w.scan:SetText(txt); w.scan:Show()
      if not was and w.idle and w.idle:IsShown() and w.idle.last then pcall(w.idle.fill, w.idle.last) end
    else
      local was = w.scan:IsShown()
      w.scan:Hide()
      if was and w.idle and w.idle:IsShown() and w.idle.last then pcall(w.idle.fill, w.idle.last) end
    end
  end
  local s = C.session
  if w.sndIcon then w.sndIcon:SetTexture(C.Cos.Tex(C.Volume() == 0 and "sound_off" or "sound_on"))
  elseif chipIron then w.snd:SetText(C.settings.farmSound == false and "|cff888888Muted|r" or "Sound")
  else w.snd:SetText(C.settings.farmSound == false and "|cff888888SND|r" or "SND") end
  if w.rep and C.RepLine then pcall(function() w.rep.text:SetText(C.RepLine() .. (C.ShareData() and "" or " |cff888888paused|r")) end) end
  w.timer:SetText(presetText(C.settings.farmPreset))
  if s and C.FarmView then
    local v, group, leader = C.FarmView()
    if group then
      w.go:SetText("|cffff8080Stop|r"); w.pause:SetText(s.paused and "Resume" or "Pause")
      if v then
        local secs = math.max(1, v.secs)
        if v.paused then chip("PAUSED", 0.55, 0.42, 0.05) elseif v.behind then chip("SYNCING", 0.45, 0.35, 0.05) else
          local n = 0; for _ in pairs(v.members or {}) do n = n + 1 end
          chip(n > 2 and "GROUP" or "DUO", 0.10, 0.35, 0.15)
        end
        w.clock:SetText((v.paused and "|cffffc54a" or "|cffffffff") .. clock(secs) .. "|r")
        setRate(secs >= 30 and (C.Money(v.net * 3600 / secs)) or "|cff9d9d9dmeasuring|r", secs >= 30)
        setSub("per hour, group" .. (v.noSplit and " |cffffc54ano split|r" or "") .. "  |cff9d9d9d" .. ((s.label or "farm"):sub(1, v.noSplit and 10 or 16)) .. "|r")
        setGained(w.tNet, s, v.net)
        setTile(w.tLoot, C.Money(v.items or 0), "coin " .. C.Money(v.coin or 0)) -- 1.0.0: consumables are personal, not the group's
        -- 1.4.6: the kills tile's second line is game XP per hour (falls back to kills/h)
        setXPTile(w.tKills, s, v.kills, secs)
        if s.sync then
          local bw = select(4, bestDrop(s))
          w.status:SetText(bw and ("|cff9d9d9dbest drop: " .. (bw == "the group" and "the group's" or (bw .. "'s")) .. "|r") or "|cff9d9d9dshared with the group|r")
        -- 1.0.10: the farm started before Kina saw your partner's Kina: it isn't shared, and
        -- their loot only counts when they loot near you
        else w.status:SetText("|cffff8040not shared: Stop, then Start again to share|r") end
      else
        chip("WAITING", 0.45, 0.35, 0.05)
        w.clock:SetText("|cff9d9d9d" .. clock(C.SessionSecs(s)) .. "|r")
        setRate("|cff9d9d9d...|r"); setSub("waiting for " .. tostring(leader) .. "'s numbers")
        for _, t in ipairs({ w.tNet, w.tCoin, w.tLoot, w.tKills }) do setTile(t, "--", "") end
        w.status:SetText("")
      end
      showBest(s)
      return
    end
  end
  if s then
    local sum = C.SessionSummary(s)
    local secs = C.SessionSecs(s)
    if s.paused then chip("PAUSED", 0.55, 0.42, 0.05) else chip("SOLO", 0.12, 0.25, 0.50) end
    w.clock:SetText((s.paused and "|cffffc54a" or "|cffffffff") .. clock(secs) .. "|r")
    setRate(secs >= 30 and C.Money(sum.perHour) or "|cff9d9d9dmeasuring|r", secs >= 30)
    setSub("per hour  |cff9d9d9d" .. ((s.label or "farm"):sub(1, 20)) .. "|r")
    setGained(w.tNet, s, sum.total)
    setTile(w.tLoot, C.Money(sum.items or 0), "coin " .. C.Money(sum.cash or 0))
    setXPTile(w.tKills, s, sum.kills, secs)
    if w.idle then w.idle:Hide(); w.best:Show(); w.bestIcon:Show(); w.status:Show() end
    w.status:SetText(s.limit and ("|cffbbbbbbtimer ends in " .. clock(s.limit - secs) .. "|r") or "")
    w.go:SetText("|cffff8080Stop|r"); w.pause:SetText(s.paused and "Resume" or "Pause")
    showBest(s)
  else
    chip("READY", 0.20, 0.20, 0.25)
    w.pause:SetText("Pause")
    -- 1.0.2: your group already has a shared farm running: Start joins it
    local run = C.FarmSync and C.FarmSync.Running and C.FarmSync.Running()
    w.go:SetText(run and "|cff7CFC00Join|r" or "Start")
    local last = C.db.sessions[1]
    w.clock:SetText("|cff9d9d9d" .. clock(last and ((last.gview and last.gview.secs) or (last.result and last.result.secs)) or 0) .. "|r")
    local g = last and (last.gview or last.result)
    local net = g and ((type(g.net) == "number" and g.net) or g.total) or 0
    local secs = g and math.max(1, g.secs or 1) or 1
    if g then
      -- 2.1.8: a farm under a minute has no meaningful hourly rate
      setRate(secs >= 60 and ("|cffbbbbbb" .. C.Money(net * 3600 / secs) .. "|r") or "|cff9d9d9d--|r", secs >= 60)
      setSub("last farm  |cff9d9d9d" .. ((last.label or "?"):sub(1, 18)) .. ", " .. (last.why or "stopped") .. "|r")
      setGained(w.tNet, last, net)
      setTile(w.tLoot, C.Money((last.gview and last.gview.items) or (last.result and last.result.items) or 0), "")
      setXPTile(w.tKills, last, g.kills, secs)
    else
      setRate("|cff9d9d9d--|r"); modeWord = nil; setSub("press Start when you begin farming")
      for _, t in ipairs({ w.tNet, w.tCoin, w.tLoot, w.tKills }) do setTile(t, "--", "") end
    end
    local tr = last and last.split and last.split.loot and last.split.transfers
    -- 0.9.8 (Taylor): while the farm's split waits for a fresh auction scan there is no
    -- number yet: the split from the old prices isn't what anyone will owe
    if last and last.hold and not last.hold.done then
      w.status:SetText("|cffffc54awaiting for the auction house scan|r")
    elseif tr and tr[1] then
      -- 1.1.0: no debts; the split is information (fair share in the farm's log)
      local each = last.split and last.split.each
      w.status:SetText("|cff7CFC00split: " .. (each and ("each gets " .. C.Money(math.floor(each))) or "fair share in the Ledger") .. "|r")
    elseif last and last.g and not last.settled and last.gview then w.status:SetText("|cffffc54asplit: waiting for the leader's numbers|r")
    else w.status:SetText("") end
    w.go:SetText(run and "|cff7CFC00Join|r" or "|cff7CFC00Start|r")
    if run then setSub("|cff7CFC00" .. ((C.Books and C.Books.Name and C.Books.Name(run.leader)) or tostring(run.leader)) .. "'s group farm is running: press Join|r") end
    showBest(nil)
    if w.idle then local okI, eI = pcall(w.idle.fill, last); if not okI then w.idle:Hide(); w.best:Show(); w.bestIcon:Show(); w.status:Show() end end
  end
end

local function makeTile(parent, label, x, y, width)
  local t = CreateFrame("Frame", nil, parent)
  t:SetSize(width, (C.Skin and C.Skin.On()) and 44 or 38); t:SetPoint("TOPLEFT", x, y)
  local bg = t:CreateTexture(nil, "BACKGROUND", nil, 1); bg:SetAllPoints(); bg:SetColorTexture(TILE[1], TILE[2], TILE[3], 0.9)
  local top = t:CreateTexture(nil, "BORDER"); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1)
  top:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
  -- 1.1.0 iron look: the recessed tray, text pulled in clear of its 5 px border
  local iron = C.Skin and C.Skin.On()
  if iron then bg:Hide(); top:Hide(); C.Skin.Tile(t, 5) end
  t.label = text(t, "GameFontDisableSmall", "CENTER"); t.label:SetPoint("TOP", 0, iron and -5 or -3); t.label:SetText(label)
  t.value = text(t, "GameFontHighlight", "CENTER"); t.value:SetPoint("CENTER", 0, -1); t.value:SetWidth(width - (iron and 10 or 4))
  t.sub = text(t, "GameFontDisableSmall", "CENTER"); t.sub:SetPoint("BOTTOM", 0, iron and 5 or 2); t.sub:SetWidth(width - (iron and 10 or 4))
  if t.sub.SetFont then local f, _, fl = t.sub:GetFont(); if f then t.sub:SetFont(f, 8 * (C.TextScale and C.TextScale() or 1), fl) end end
  -- one line each: a long text is cut short instead of wrapping over the value
  for _, fs in ipairs({ t.label, t.value, t.sub }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end
  return t
end

local function build()
  local ironLook = C.Skin and C.Skin.On()
  if ironLook then W = 324 end -- 1.2.0: wider, so the 115% text fits the tiles
  w = CreateFrame("Frame", "KinaWidget", UIParent)
  -- 2.0.20 (Taylor): the widget's opacity (Settings > Window); solid under the mouse
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(0.2, function() if C.ApplyWidgetAlpha then pcall(C.ApplyWidgetAlpha) end end)
  end
  local DY = ironLook and 8 or 0 -- 1.1.1: taller tiles in the iron look
  w:SetSize(W, H + DY); w:SetFrameStrata((C.KeepOnTop and C.KeepOnTop()) and "HIGH" or "MEDIUM")
  C.RestorePos(w, "widget", "TOP", UIParent, "TOP", 0, -120)
  if C.Cos and C.Cos.Glow then pcall(C.Cos.Glow, w, 10) end -- 1.5.0: standing glow on the widget
  -- 1.1.1: with the iron look the widget moves by its title area only
  local handle
  if ironLook then
    handle = CreateFrame("Frame", nil, w)
    handle:SetPoint("TOPLEFT", 0, 0); handle:SetSize(206, 26)
    handle:SetFrameLevel(w:GetFrameLevel() + 1)
  end
  C.MakeDraggable(w, "widget", handle)
  -- 2.5.54 (Taylor: "a tiny button on the side of the widget that opens that page"): Herbs and Ores,
  -- each only when this character has the profession
  w.gather = {}
  for i, k in ipairs({ { "herbs", "Herbalism", 2447 }, { "ores", "Mining", 2770 } }) do
    local b = CreateFrame("Button", nil, w)
    b:SetSize(22, 22); b:SetPoint("TOPLEFT", w, "TOPRIGHT", 3, -4 - (i - 1) * 26)
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.06, 0.03, 0.02, 0.9)
    local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetPoint("TOPLEFT", 2, -2); ic:SetPoint("BOTTOMRIGHT", -2, 2)
    ic:SetTexture(GetItemIcon and GetItemIcon(k[3]) or "Interface\\Icons\\INV_Misc_QuestionMark")
    if ic.SetTexCoord then ic:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local t = b:CreateTexture(nil, "OVERLAY"); t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
      t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
    end
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function() if C.GatherPicker then C.GatherPicker.Open(k[1]) end end)
    b:SetScript("OnEnter", function(self)
      C.TipOwner(self)
      GameTooltip:AddLine("Kina Gathering Nodes: " .. (k[1] == "herbs" and "Herbs" or "Ores"), 1, 0.82, 0)
      local M = C.MinimapNodes
      if M and M.Allowed and M.ItemsOf then
        local on, all = 0, #M.ItemsOf(k[2])
        for _ in pairs(M.Allowed(k[2])) do on = on + 1 end
        local mode = M.Cfg(k[2]).mode
        GameTooltip:AddLine((mode == "level" and "Auto: level · " or mode == "price" and "Auto: price · " or "") .. on .. " of " .. all .. " on your minimap", 1, 1, 1)
      end
      GameTooltip:AddLine("Click to choose which show", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    w.gather[i] = { b = b, prof = k[2] }
  end
  local function gatherShow()
    local M = C.MinimapNodes
    local n = 0
    for _, g in ipairs(w.gather) do
      local has = M and M.Skill and M.Skill(g.prof) and (not C.settings or C.settings.minimapNodes ~= false)
      if has then n = n + 1; g.b:ClearAllPoints(); g.b:SetPoint("TOPLEFT", w, "TOPRIGHT", 3, -4 - (n - 1) * 26); g.b:Show() else g.b:Hide() end
    end
    if C.GatherPicker and C.GatherPicker.CheckMaxed then pcall(C.GatherPicker.CheckMaxed) end
  end
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(5, function() pcall(gatherShow) end) end
  if C.After then C.After(3, function() pcall(gatherShow) end) end
  -- 2.0.4 (Taylor: "make the widget scale to a much smaller size while keeping the
  -- relevant stats large enough to see"): two big boxes, and the grip goes down to 40%
  if C.ScaleGrip then C.ScaleGrip(w, "widgetScale", 0.4) end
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
  -- 1.1.0 iron look: the A-30 frame (20 px, Rev 59) and the A-33 header bar
  if iron then
    C.Skin.Frame(w, 20, false)
    -- 1.2.2: a plain header (the hammered strip behind small text was unreadable),
    -- just a fine gold rule under it
    local rl = w:CreateTexture(nil, "ARTWORK"); rl:SetPoint("TOPLEFT", 10, -27); rl:SetPoint("TOPRIGHT", -10, -27)
    rl:SetHeight(1); rl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.45)
  end
  -- header band with a soft gradient
  local bar = w:CreateTexture(nil, "ARTWORK"); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(22)
  bar:SetColorTexture(0.09, 0.15, 0.36, 0.95)
  if bar.SetGradient and CreateColor then pcall(bar.SetGradient, bar, "VERTICAL", CreateColor(0.05, 0.08, 0.20, 0.95), CreateColor(0.12, 0.20, 0.45, 0.95)) end
  local rule = w:CreateTexture(nil, "ARTWORK"); rule:SetPoint("TOPLEFT", 1, -23); rule:SetPoint("TOPRIGHT", -1, -23)
  rule:SetHeight(1); rule:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.8)
  if iron then bar:Hide(); rule:Hide() end
  applyAlpha()

  local icon = w:CreateTexture(nil, "OVERLAY"); icon:SetSize(18, 18); icon:SetPoint("TOPLEFT", 4, -3)
  icon:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  local title = w:CreateFontString(nil, "OVERLAY", "GameFontNormal"); title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
  title:SetText("KINA")
  -- mode chip
  w.chip = CreateFrame("Frame", nil, w); w.chip:SetSize(44, iron and 18 or 14); w.chip:SetPoint("LEFT", title, "RIGHT", 6, 0)
  w.chip.bg = w.chip:CreateTexture(nil, "ARTWORK"); w.chip.bg:SetAllPoints()
  w.chip.text = text(w.chip, "GameFontHighlightSmall", "CENTER"); w.chip.text:SetPoint("CENTER", 0, 0)
  if iron then w.chip.bg:Hide(); chipIron = true end
  -- your Kina level (hover for details)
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
  -- 1.5.4 (Taylor): the speaker opens a volume slider (top loud, bottom muted)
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
      vpop.pct = vpop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); vpop.pct:SetPoint("BOTTOM", 0, 8)
      -- 1.0.0 (Taylor: holding the slider made "an ungodly noise"): the sample plays once,
      -- a moment after the slider stops moving, never while it's being dragged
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
        -- close when the mouse leaves both the slider and the speaker for a moment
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

  -- hero: gold per hour
  w.rate = text(w, "GameFontNormalLarge", "LEFT"); w.rate:SetPoint("TOPLEFT", 10, -30); w.rate:SetWidth(180)
  w.rateUnit = text(w, "GameFontNormal", "LEFT"); w.rateUnit:SetText("/h"); w.rateUnit:SetTextColor(0.85, 0.72, 0.45); w.rateUnit:Hide()
  if w.rate.SetFont then local f, _, fl = w.rate:GetFont(); if f then w.rate:SetFont(f, 20 * (C.TextScale and C.TextScale() or 1), fl or "OUTLINE") end end
  w.rateSub = text(w, "GameFontHighlightSmall", "LEFT"); w.rateSub:SetPoint("TOPLEFT", 10, -54); w.rateSub:SetWidth(190)
  w.clock = text(w, "GameFontNormalLarge", "RIGHT"); w.clock:SetPoint("TOPRIGHT", -10, -30); w.clock:SetWidth(100)
  w.timer = smallButton(w, "no timer", 74, function()
    local cur, nextP = C.settings.farmPreset or 0, 0
    for i, p in ipairs(PRESETS) do if p == cur then nextP = PRESETS[i % #PRESETS + 1] end end
    C.settings.farmPreset = nextP
    -- during a farm, a timer counts from NOW (1h = stop an hour from now); "no timer" removes it
    if C.session then C.session.limit = nextP > 0 and (C.SessionSecs(C.session) + nextP) or nil end
    C.RefreshWidget()
  end); w.timer:SetPoint("TOPRIGHT", -8, -50)
  tip(w.timer, "Timer", "Click to cycle a farm timer (1 to 4 hours). The farm stops itself when it runs out.")

  -- stat tiles
  local tw, gap, x0 = ironLook and 74 or 68, 4, 8
  w.tNet = makeTile(w, "NET LOOTED", x0, -72, tw)
  w.tCoin = makeTile(w, "NET GAINED", x0 + (tw + gap), -72, tw)
  w.tLoot = makeTile(w, "LOOT", x0 + (tw + gap) * 2, -72, tw)
  w.tKills = makeTile(w, "XP / HOUR", x0 + (tw + gap) * 3, -72, tw)
  -- 2.0.4: two boxes. Net looted is everything you gained (loot, coin and quests); the
  -- separate Net gained and Loot boxes are gone (they repeated it)
  w.tCoin:Hide(); w.tLoot:Hide()
  local full = tw * 4 + gap * 3
  local nw = math.floor(full * 0.6)
  w.tNet:SetWidth(nw); w.tNet.value:SetWidth(nw - 6); w.tNet.sub:SetWidth(nw - 6)
  w.tKills:ClearAllPoints(); w.tKills:SetPoint("TOPLEFT", x0 + nw + gap * 2, -72); w.tKills:SetWidth(full - nw - gap * 2)
  w.tKills.value:SetWidth(full - nw - gap * 2 - 6); w.tKills.sub:SetWidth(full - nw - gap * 2 - 6)
  for _, tl in ipairs({ w.tNet, w.tKills }) do if tl.value.SetFont then local f, _, fl = tl.value:GetFont(); if f then tl.value:SetFont(f, 16, fl) end end end

  -- best drop + status
  w.bestIcon = w:CreateTexture(nil, "OVERLAY"); w.bestIcon:SetSize(16, 16); w.bestIcon:SetPoint("TOPLEFT", 10, -116 - DY)
  w.best = text(w, "GameFontHighlightSmall", "LEFT"); w.best:SetPoint("LEFT", w.bestIcon, "RIGHT", 5, 0); w.best:SetWidth(W - 40)
  w.status = text(w, "GameFontHighlightSmall", "LEFT"); w.status:SetPoint("TOPLEFT", 10, -135 - DY); w.status:SetWidth(W - 20)
  -- 1.0.2 (Taylor: "a latency reading on the widget, small, along with fps")
  w.status:SetWidth(W - 20 - 84)
  w.perf = text(w, "GameFontDisableSmall", "RIGHT"); w.perf:SetPoint("TOPRIGHT", w, "TOPRIGHT", -10, -135 - DY); w.perf:SetWidth(84)
  for _, fs in ipairs({ w.rate, w.rateSub, w.clock, w.best, w.status, w.perf }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end

  -- buttons
  w.go = CreateFrame("Button", nil, w, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(w.go) end
  w.go:SetSize(ironLook and 100 or 96, 26); w.go:SetPoint("BOTTOMLEFT", 8, 8)
  if C.Skin then C.Skin.Button(w.go) end
  w.go:SetScript("OnClick", function()
    if C.session then C.StopSession() else C.StartSession() end
  end)
  tip(w.go, "Start / Stop", "Start a farm here (your duo partner gets a Join popup). Stop ends it for everyone in the shared farm and works out the split.")
  w.pause = smallButton(w, "Pause", ironLook and 64 or 60, function() if C.session then C.PauseSession() end; C.RefreshWidget() end, 26)
  w.pause:SetPoint("LEFT", w.go, "RIGHT", 4, 0)
  tip(w.pause, "Pause", "Stops the clock and leaves out anything looted until you resume (a trip to town, a break). Pauses your partner's widget too.")
  local runs = smallButton(w, "Log", ironLook and 60 or 56, function() if C.OpenFarmLog then C.OpenFarmLog() else C.Toggle("Session") end end, 26)
  runs:SetPoint("LEFT", w.pause, "RIGHT", 4, 0)
  tip(runs, "Farm log", "Every kill, drop and coin this farm counted, newest first. Right-click a line to leave it out.")
  local hide = smallButton(w, "Kina", ironLook and 68 or 64, function()
    -- 1.0.7 (Taylor): a feedback message waiting: the Kina button opens it first
    if C.Feedback and C.Feedback.Unread and C.Feedback.Unread() > 0 and C.Feedback.OpenPopup then C.Feedback.OpenPopup(); return end
    C.Toggle()
  end, 26)
  w.kinaBtn = hide
  w.runsBtn = runs
  hide:SetPoint("LEFT", runs, "RIGHT", 4, 0)
  tip(hide, "Kina", "Opens the main Kina window: dungeons, farms, Hot and skill-up plans.")
  -- pay what the split says you owe: opens the trade and puts the money in
  w.pay = smallButton(w, "Pay", W - 16, function(_, btn)
    -- 1.1.1: right-click opens the farm's Ledger details (forgive, more time)
    if btn == "RightButton" then
      local due = w.pay.rcv or (C.PayDue and C.PayDue())
      if due and due.s and C.OpenLedgerFarm then C.OpenLedgerFarm(due.s) end
      return
    end
    if w.pay.rcv then if C.RequestSettle then C.RequestSettle(w.pay.rcv) end
    elseif C.PayStart then C.PayStart(C.PayDue and C.PayDue()) end
  end, (C.Skin and C.Skin.On()) and 24 or 20)
  w.pay:SetPoint("BOTTOMLEFT", 8, 38); w.pay:Hide()
  -- 1.1.0: at the auction house the same spot is a Scan AH button (when nothing is owed)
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
  tip(w.pay, "Settle up", "")

  -- 1.2.1 iron look: a clean layout with fixed, chosen text sizes. Scaling the game's
  -- small fonts up made text sit on the tile borders and crowd the header; the whole
  -- widget can still be made bigger with its corner grip.
  if ironLook then
    local FONT = STANDARD_TEXT_FONT or (GameFontNormal and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
    local function fx(fs, size, justify)
      if not (fs and fs.SetFont) then return end
      fs:SetFont(FONT, size, "")
      if fs.SetShadowOffset then fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 1) end
      if justify then fs:SetJustifyH(justify) end
    end
    local function place(f, point, x, y) f:ClearAllPoints(); f:SetPoint(point, w, point, x, y) end
    local IH = 256
    w:SetSize(W, IH)
    -- header: logo, KINA, mode, level ... Sound, close
    icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 10, -5); icon:SetSize(18, 18)
    fx(title, 14); title:SetText("Kina"); title:SetTextColor(1, 0.73, 0.14)
    title:ClearAllPoints(); title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    w.chip.text:Hide()
    -- your Kina level: hover the logo (it's also on the You tab)
    w.rep:ClearAllPoints(); w.rep:SetPoint("TOPLEFT", w, "TOPLEFT", 8, -3); w.rep:SetSize(70, 22)
    w.rep.text:Hide()
    alpha:Hide() -- (background: Settings, or right-click the title)
    close:Hide()
    local x = CreateFrame("Button", nil, w, "UIPanelCloseButton")
    x:SetSize(24, 24); x:SetPoint("TOPRIGHT", w, "TOPRIGHT", 1, 1); x:SetFrameLevel(w:GetFrameLevel() + 40)
    x:SetScript("OnClick", function() C.ShowWidget(false) end)
    tip(x, "Hide", "Hides the widget. /kina widget (or the minimap button) brings it back; a running farm keeps going.")
    -- 1.5.3 (Taylor): the same KINA nameplate as the main window, centred on the top edge;
    -- the sound toggle is a speaker in the top-left corner, opposite the close X
    icon:Hide(); title:Hide()
    -- 0.9.16 (Taylor): the widget wears the new banner nameplate too
    local plate = CreateFrame("Frame", nil, w); plate:SetSize(196, 56); plate:SetPoint("CENTER", w, "TOP", 0, 2)
    plate:SetFrameLevel(w:GetFrameLevel() + 45)
    local pt = plate:CreateTexture(nil, "ARTWORK"); pt:SetAllPoints(); pt:SetTexture(C.Cos and C.Cos.Tex("kina_nameplate") or nil)
    pt:SetTexCoord(0, 1, 0, 295 / 512)
    if C.DragBy then C.DragBy(w, plate) end
    if C.Cos and C.Cos.PlaqueFX then pcall(C.Cos.PlaqueFX, plate, 196, 56, 14) end -- 1.5.5
    -- hovering the plate shows your Kina level (what the little level button did)
    plate:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      if C.TipOwner then C.TipOwner(self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") end
      if C.RenownTip then C.RenownTip() end
      GameTooltip:Show()
    end)
    plate:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    w.rep:Hide()
    w.snd:SetSize(24, 22); w.snd:ClearAllPoints(); w.snd:SetPoint("TOPLEFT", w, "TOPLEFT", 6, -2)
    w.snd:SetFrameLevel(w:GetFrameLevel() + 40)
    for _, k in ipairs({ "Left", "Middle", "Right" }) do local t = w.snd[k]; if t and t.Hide then t:Hide() end end
    if w.snd.GetNormalTexture and w.snd:GetNormalTexture() then w.snd:GetNormalTexture():SetAlpha(0) end
    if w.snd.GetPushedTexture and w.snd:GetPushedTexture() then w.snd:GetPushedTexture():SetAlpha(0) end
    w.sndIcon = w.snd:CreateTexture(nil, "OVERLAY"); w.sndIcon:SetSize(20, 20); w.sndIcon:SetPoint("CENTER")
    local sk = w.snd.kinaSkin
    if type(sk) == "table" and rawget(sk, "fill") then sk.fill:Hide(); for _, t in ipairs(rawget(sk, "rim") or {}) do t:Hide() end end
    if w.snd:GetFontString() then w.snd:GetFontString():Hide() end
    if handle then
      handle:EnableMouse(true)
      handle:HookScript("OnMouseUp", function(_, btn)
        if btn == "RightButton" then
          local a = (C.settings.widgetAlpha or 0.85) + 0.15
          if a > 1.0 then a = 0.35 end
          C.settings.widgetAlpha = a; applyAlpha()
        end
      end)
    end
    -- hero row: gold per hour on the left, the clock and timer on the right
    place(w.rate, "TOPLEFT", 14, -34); fx(w.rate, 24); w.rate:SetWidth(190)
    if w.rateUnit then fx(w.rateUnit, 14); w.rateUnit:SetTextColor(0.85, 0.72, 0.45) end
    place(w.rateSub, "TOPLEFT", 15, -62); fx(w.rateSub, 11); w.rateSub:SetWidth(200)
    place(w.clock, "TOPRIGHT", -14, -35); fx(w.clock, 19, "RIGHT"); w.clock:SetWidth(110)
    w.timer:ClearAllPoints(); w.timer:SetPoint("TOPRIGHT", w, "TOPRIGHT", -12, -58); w.timer:SetSize(86, 20)
    if w.timer:GetFontString() then fx(w.timer:GetFontString(), 10) end
    -- tiles: 74 x 54, label / value / note each clear of the 5 px border
    -- 2.0.4: two boxes across the same width, numbers big enough to read with the widget
    -- scaled well down: Net looted (3/5) and XP / hour (2/5)
    local gap, x0, ty = 6, 10, -86
    local full = 74 * 4 + 4 * 3
    local nw = math.floor(full * 0.6)
    w.tCoin:Hide(); w.tLoot:Hide()
    for i, tl in ipairs({ w.tNet, w.tKills }) do
      local tw = (i == 1) and nw or (full - nw - gap)
      tl:ClearAllPoints(); tl:SetPoint("TOPLEFT", w, "TOPLEFT", (i == 1) and x0 or (x0 + nw + gap), ty); tl:SetSize(tw, 54)
      fx(tl.label, 10, "CENTER"); tl.label:ClearAllPoints(); tl.label:SetPoint("TOP", tl, "TOP", 0, -8)
      tl.label:SetTextColor(0.62, 0.62, 0.62)
      fx(tl.value, 19, "CENTER"); tl.value:ClearAllPoints(); tl.value:SetPoint("CENTER", tl, "CENTER", 0, 0); tl.value:SetWidth(tw - 8)
      fx(tl.sub, 9, "CENTER"); tl.sub:ClearAllPoints(); tl.sub:SetPoint("BOTTOM", tl, "BOTTOM", 0, 7); tl.sub:SetWidth(tw - 12)
      tl.sub:SetTextColor(0.55, 0.55, 0.55)
    end
    -- best drop and status
    w.bestIcon:ClearAllPoints(); w.bestIcon:SetPoint("TOPLEFT", w, "TOPLEFT", 14, -152); w.bestIcon:SetSize(18, 18)
    fx(w.best, 11); w.best:SetWidth(W - 50)
    place(w.status, "TOPLEFT", 15, -178); fx(w.status, 11); w.status:SetWidth(W - 30)
    -- 2.0 (Taylor: "the spacing is off"): fps / latency in the corner above the buttons
    w.perf:ClearAllPoints(); w.perf:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -14, 42)
    -- buttons
    for _, b in ipairs({ w.go, w.pause, runs, hide, w.pay, w.scan }) do
      if b and b.GetFontString and b:GetFontString() then fx(b:GetFontString(), 12) end
    end
    w.pay:ClearAllPoints(); w.pay:SetPoint("BOTTOMLEFT", 10, 40); w.pay:SetWidth(W - 20)
    w.scan:ClearAllPoints(); w.scan:SetPoint("BOTTOMLEFT", 10, 40); w.scan:SetWidth(W - 20)
    w.go:ClearAllPoints(); w.go:SetPoint("BOTTOMLEFT", 10, 10)
    local bw = math.floor((W - 20 - 3 * 4) / 4)
    for _, b in ipairs({ w.go, w.pause, runs, hide }) do b:SetSize(bw, 26) end
    -- 1.5.4 (Taylor): between farms, a "last farm" card instead of a lone status line
    local card = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
    card:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -146); card:SetPoint("RIGHT", w, "RIGHT", -10, 0); card:SetHeight(66)
    if card.SetBackdrop then
      card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
      card:SetBackdropColor(0.14, 0.12, 0.10, 0.95); card:SetBackdropBorderColor(0.66, 0.44, 0.11, 1)
    end
    local kick = card:CreateFontString(nil, "OVERLAY"); fx(kick, 8); kick:SetPoint("TOPLEFT", 8, -6); kick:SetText("|cff9a8f7aLAST FARM|r")
    local zone = card:CreateFontString(nil, "OVERLAY"); if C.Cos then C.Cos.Font(zone, 14, "OUTLINE") end
    zone:SetPoint("TOPLEFT", 8, -17); zone:SetTextColor(1, 0.79, 0.39); zone:SetWidth(W - 130); zone:SetJustifyH("LEFT")
    local l1 = card:CreateFontString(nil, "OVERLAY"); fx(l1, 10); l1:SetPoint("TOPLEFT", 8, -36); l1:SetWidth(W - 40); l1:SetJustifyH("LEFT")
    local l2 = card:CreateFontString(nil, "OVERLAY"); fx(l2, 10); l2:SetPoint("TOPLEFT", 8, -50); l2:SetWidth(W - 40); l2:SetJustifyH("LEFT")
    for _, fs in ipairs({ zone, l1, l2 }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end
    local pill = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil); pill:SetSize(86, 18); pill:SetPoint("TOPRIGHT", -7, -7)
    if pill.SetBackdrop then pill:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }) end
    local pt = pill:CreateFontString(nil, "OVERLAY"); fx(pt, 9, "CENTER"); pt:SetPoint("CENTER", 0, 0)
    local PILL = { settled = { "SETTLED", 0.12, 0.35, 0.16, 0.45, 0.86, 0.48 }, owe = { "YOU OWE", 0.40, 0.18, 0.06, 1, 0.55, 0.25 },
      owed = { "OWED TO YOU", 0.35, 0.28, 0.05, 1, 0.82, 0.3 }, waiting = { "WAITING", 0.2, 0.2, 0.2, 0.6, 0.6, 0.6 }, solo = { "SOLO", 0.16, 0.16, 0.2, 0.55, 0.55, 0.65 } }
    card.fill = function(last)
      card.last = last
      if not last then card:Hide(); w.best:Show(); w.bestIcon:Show(); w.status:Show(); return end
      w.best:Hide(); w.bestIcon:Hide(); w.status:Hide()
      zone:SetText(last.label or last.zone or "Farm")
      local g = last.gview or last.result or {}
      local who = {}
      for n in pairs(last.split and last.split.incomes or {}) do if not (C.IsMyChar and C.IsMyChar(n)) then who[#who + 1] = C.Books and C.Books.Name(n) or n end end
      local mins = math.floor((g.secs or 0) / 60 + 0.5)
      l1:SetText("|cffcfcfcf" .. (mins >= 60 and string.format("%.1f h", mins / 60) or (mins .. " min")) .. "  ·  " .. (g.kills or 0) .. " kills"
        .. (#who > 0 and ("  ·  with " .. table.concat(who, ", ")) or "") .. "|r")
      local st = w.status:GetText() or ""
      local state = (st:find("settled") and "settled") or (st:find("you owe") and "owe") or (st:find("owes you") and "owed") or (st:find("waiting") and "waiting") or (#who == 0 and "solo") or "settled"
      local share
      local ok, r = pcall(function() return C.Books and C.Books.Farm(last) end)
      if ok and r and r.share then share = r.share end
      if state == "owe" or state == "owed" or state == "waiting" then l2:SetText(st)
      else l2:SetText(share and share >= 1 and ("|cff7CFC00your share " .. C.Money(math.floor(share)) .. "|r") or "|cff9d9d9dpress Start for the next farm|r") end
      local p = PILL[state]
      pt:SetText(string.format("|cff%02x%02x%02x%s|r", math.floor(p[5] * 255), math.floor(p[6] * 255), math.floor(p[7] * 255), p[1]))
      if pill.SetBackdropColor then pill:SetBackdropColor(p[2], p[3], p[4], 0.95); pill:SetBackdropBorderColor(p[5], p[6], p[7], 1) end
      pill:SetWidth(math.max(64, (pt:GetStringWidth() or 50) + 18))
      -- the Pay / Scan button sits under it when it's showing
      -- 2.5.31 (Taylor: "formating is off on the widget": the scan line sat on top of the card): the
      -- Scan line shows whenever the auction house is open, so the card makes room for it then too
      local compact = w.pay:IsShown() or w.scan:IsShown() or (w.scan and C.ahOpen and true) or false
      card:SetHeight(compact and 46 or 66)
      -- compact (the Pay / Scan button is under it): the line that matters most
      local owing = state == "owe" or state == "owed" or state == "waiting"
      l2:ClearAllPoints(); l2:SetPoint("TOPLEFT", 8, (compact and owing) and -36 or -50)
      if compact then if owing then l1:Hide(); l2:Show() else l1:Show(); l2:Hide() end else l1:Show(); l2:Show() end
      card:Show()
    end
    card:Hide(); w.idle = card
    -- 2.0 (Taylor: the last farm card hid fps and latency): while the card shows, fps and
    -- latency sit in its bottom-right corner, above it; back on the status row when it hides
    card:HookScript("OnShow", function()
      w.perf:SetParent(card); w.perf:ClearAllPoints(); w.perf:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, 6)
      w.perf:SetDrawLayer("OVERLAY", 7)
    end)
    card:HookScript("OnHide", function()
      w.perf:SetParent(w); w.perf:ClearAllPoints(); w.perf:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -14, 42)
    end)
  end

  local acc, tick = 0, 0
  C.GuardScript(w, "OnUpdate", "Widget:729", function(_, el)
    -- big new best drop: the line glows for a moment
    if w.flash and w.flash > 0 then
      w.flash = w.flash - el
      local a = 0.5 + 0.5 * math.abs(math.sin((w.flash or 0) * 6))
      w.best:SetAlpha(a); w.bestIcon:SetAlpha(a)
      if w.flash <= 0 then w.best:SetAlpha(1); w.bestIcon:SetAlpha(1) end
    end
    acc = acc + el; if acc < 1 then return end
    tick = tick + acc; acc = 0
    -- 1.2.4: name the step, so a blocked call says which part of Kina was running
    if tick >= 5 then tick = 0; C.stage = "session tick"; C.SessionTick() end
    C.stage = "widget refresh"; C.RefreshWidget(); C.stage = "running"
  end)
end

-- 0.9.1: parts of the widget, for the welcome tour ("frame", "go", "pay", "snd",
-- "tNet", "strip", ...)
function C.Widget.Part(k)
  if k == "strip" then return strip end
  if not w then return nil end
  if k == "frame" then return w end
  return w[k]
end

-- 2.0 (Taylor: "squeeze the widget box down to only show" the rate, timer and the four
-- tiles): compact mode. The − button by the close X shrinks it; + brings it back. While
-- compact, right-click the widget for Start/Stop, Pause, Log and Kina.
local COMPACT_H = 152
local function belowTiles()
  return { w.go, w.pause, w.runsBtn, w.kinaBtn, w.pay, w.scan, w.idle, w.best, w.bestIcon, w.status, w.perf }
end
local compactMenu
local function menuItem(parent, i, label, fn)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(110, 18); b:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -6 - (i - 1) * 19)
  b.t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.t:SetAllPoints(); b.t:SetJustifyH("LEFT"); b.t:SetText(label)
  b:SetScript("OnClick", function() parent:Hide(); pcall(fn) end)
  return b
end
local function showCompactMenu()
  if not compactMenu then
    compactMenu = CreateFrame("Frame", nil, w)
    compactMenu:SetSize(122, 6 * 19 + 12); compactMenu:SetFrameLevel(w:GetFrameLevel() + 60)
    local bg = compactMenu:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
    if bg.SetColorTexture then bg:SetColorTexture(0.07, 0.06, 0.04, 0.95) end
    compactMenu.go = menuItem(compactMenu, 1, "Start / Stop", function() if w.go:GetScript("OnClick") then w.go:GetScript("OnClick")(w.go, "LeftButton") end end)
    menuItem(compactMenu, 2, "Pause / Resume", function() if C.session then C.PauseSession() end; C.RefreshWidget() end)
    menuItem(compactMenu, 3, "Farm log", function() if C.OpenFarmLog then C.OpenFarmLog() else C.Toggle("Session") end end)
    menuItem(compactMenu, 4, "Open Kina", function() C.Toggle() end)
    menuItem(compactMenu, 5, "Full widget", function() C.SetWidgetCompact(false) end)
    menuItem(compactMenu, 6, "Close menu", function() end)
  end
  compactMenu:ClearAllPoints(); compactMenu:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", 0, -2)
  compactMenu.go.t:SetText(C.session and "Stop farm" or "Start farm")
  compactMenu:Show()
end
function C.WidgetCompact() return C.settings.widgetCompact == true end
local fullH
local function applyCompact()
  if not w then return end
  fullH = fullH or w:GetHeight()
  local on = C.WidgetCompact()
  w:SetHeight(on and COMPACT_H or fullH)
  -- (2.0.3: no clipping: it cut off the logo on top and the iron rim; what sits below
  -- the tiles is hidden instead)
  if w.SetClipsChildren then w:SetClipsChildren(false) end
  -- going compact: remember what was showing; back to full: show those again (the next
  -- refresh settles the rest)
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
  if not on and compactMenu then compactMenu:Hide() end
end
function C.SetWidgetCompact(on)
  C.settings.widgetCompact = on and true or nil
  applyCompact()
  C.RefreshWidget()
end
local function setupCompact()
  -- the game's own minimize / maximize buttons, the same family as the close X beside it
  local b = CreateFrame("Button", nil, w)
  b:SetSize(24, 24); b:SetPoint("TOPRIGHT", w, "TOPRIGHT", -21, 1); b:SetFrameLevel(w:GetFrameLevel() + 40)
  b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
  function b.kinaArt(compact)
    local base = compact and "Interface\\Buttons\\UI-Panel-BiggerButton-" or "Interface\\Buttons\\UI-Panel-SmallerButton-"
    b:SetNormalTexture(base .. "Up"); b:SetPushedTexture(base .. "Down")
  end
  b.kinaArt(C.WidgetCompact())
  b:SetScript("OnClick", function() C.SetWidgetCompact(not C.WidgetCompact()) end)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine(C.WidgetCompact() and "Full widget" or "Compact widget")
    GameTooltip:AddLine(C.WidgetCompact() and "Brings back the buttons and the last farm card." or "Shows only the rate, the timer and the four boxes. Right-click it for Start, Pause, Log and Kina.", 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  w.miniBtn = b
  -- whatever shows one of these later stays hidden while compact
  for _, f in ipairs(belowTiles()) do
    if f and f.HookScript then f:HookScript("OnShow", function(self) if C.WidgetCompact() then self.kinaWasShown = true; self:Hide() end end) end
  end
  w:HookScript("OnMouseUp", function(_, btn) if btn == "RightButton" and C.WidgetCompact() then showCompactMenu() end end)
  for _, tl in ipairs({ w.tNet, w.tCoin, w.tLoot, w.tKills }) do
    if tl and tl.HookScript then tl:HookScript("OnMouseUp", function(_, btn) if btn == "RightButton" and C.WidgetCompact() then showCompactMenu() end end) end
  end
  applyCompact()
end
C.Widget.ApplyCompact = applyCompact

function C.ShowWidget(show)
  if show and not w then build(); pcall(setupCompact) end
  C.settings.hudShown = show and true or false
  if w then if show then w:Show(); C.RefreshWidget() else w:Hide() end end
end
C.ShowHUD = C.ShowWidget

function C.ResetWidget()
  if w then C.RestorePos(w, "widget", "TOP", UIParent, "TOP", 0, -120) end
end

-- The idle/timer stop still works with the widget hidden.
local ticker = CreateFrame("Frame")
local tacc = 0
C.GuardScript(ticker, "OnUpdate", "Widget:768", function(_, el)
  tacc = tacc + el
  if tacc < 5 or not C.ready then return end
  tacc = 0
  if not (w and w:IsShown()) then C.SessionTick() end
end)

C.OnSessionChange = function() C.RefreshWidget(); if C.Refresh then C.Refresh() end end
C.On("PLAYER_LOGIN", function() C.ShowWidget(C.settings.hudShown ~= false) end)
