-- Kina 1.0.8: the network log (Taylor: "I don't have a way to verify the Kina server is
-- working ... I should have a log screen to see what Kina is doing and who it is talking
-- to in real time"). Every addon message Kina sends or receives (group, guild and the
-- Kina network), in plain words, newest first. Memory only: nothing is saved.
-- Open: /kina net, or Settings > Network log.
local ADDON, C = ...
local L = {}
C.NetLogUI = L
local MAX = 400
local lines = {}            -- { t, dir ("in"/"out"/"note"), where, who, what }
local totals = { inN = 0, outN = 0, inB = 0, outB = 0, scansIn = 0, scansOut = 0 }
L.totals = totals
L.lines = lines

-- what a message is, from its first field (group/guild prefix and the Kina network's)
-- (1.0.8 fix: every label read from what Share.lua actually does with each type)
local GROUP = { H = "hello (version, scan ages)", Q = "asks for data", B = "start of a data transfer", M = "AH prices (part of a scan)",
  L = "mob loot records", I = "item info", P = "places", V = "vendor prices", O = "merchant offers", E = "end of a data transfer",
  C = "community drops", T = "note (commendation, record, price hold, data digest)", S = "shared farm log", Z = "farm invite / start / stop",
  X = "farm edit", W = "live farm numbers", K = "a kill in the farm", U = "item used in the farm", Y = "farm split",
  G = "live split numbers", R = "asks for the farm split", F = "Kina Partner farm", N = "recruit credit", A = "recruit thanks",
  J = "recruit claim", D = "Kina Partner request" }
local NET = { P = "here (version)", O = "developer online", V = "version", F = "feedback", R = "feedback answer", K = "feedback receipt",
  H = "feedback hello", M = "feedback mute", PS = "has an AH scan to share", PQ = "asks for that scan",
  PZB = "AH scan: start", PZ = "AH scan: part", PZE = "AH scan: done", PL = "AH scan: price levels",
  PI = "asks for one item's price", PA = "answers one item's price",
  PB = "asks for fresh prices of the items in their bags", PR = "answers bag prices",
  VC = "a commendation", VK = "a commendation arrived",
  RN = "relay check-in", W = "note passed on by a relay",
  LX = "drop data for a mob", LB = "leaderboard numbers", LD = "leaderboard: passed on",
  TS = "has a Booty Bay scan", TQ = "asks for that Booty Bay scan", TZB = "Booty Bay scan: start", TZ = "Booty Bay scan: part", TZE = "Booty Bay scan: done" }
local function describe(net, msg)
  if net then
    local k = msg:match("^([^|]+)") or "?"
    return NET[k] or ("network message " .. k), k
  end
  local k = msg:match("^(%u)|") or "?"
  return GROUP[k] or ("message " .. k), k
end
L.describe = describe

local function now() return GetTime and GetTime() or 0 end
-- every other Kina heard on any channel: full name (Forever names have a surname), when, how
L.peers = {}
local function mine(name)
  local me = UnitName and UnitName("player") or ""
  local full = C.Net and C.Net.meFull
  if full and name:lower() == full:lower() then return true end
  if full and name:find(" ", 1, true) then return false end -- someone else with your first name
  local first = (name:match("^([^%s%-]+)") or name):lower()
  if first == me:lower() then return true end
  return C.IsMyChar and C.IsMyChar(first) or false
end
local function notePeer(who, where, msg)
  if type(who) ~= "string" or who == "" then return end
  local disp = who:gsub("%-.*$", "")
  if mine(disp) then return end
  local key = (disp:match("^(%S+)") or disp):lower()
  local p = L.peers[key] or {}
  p.name = (#disp > #(p.name or "")) and disp or p.name
  p.t = time and time() or 0
  -- 2.0: every way they were heard, not only the last
  p.vias = p.vias or {}
  p.vias[where] = true
  local v = {}
  for k in pairs(p.vias) do v[#v + 1] = k end
  table.sort(v)
  p.via = table.concat(v, " + ")
  local ver
  if type(msg) == "string" then
    if msg:sub(1, 2) == "H|" then
      local f = {}
      for v in (msg:sub(3) .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
      if f[14] and f[14]:match("^%d+%.%d+%.%d+$") then ver = f[14] end -- the hello's version field
    else ver = msg:match("^V|(%d+%.%d+%.%d+)") end
  end
  if ver then p.ver = ver end
  L.peers[key] = p
end
local function push(dir, where, who, what, bytes)
  -- 2.0: a run of the same kind of message (a scan's parts, a data transfer) is one line
  local top = lines[1]
  local key = (what or ""):gsub("%d+", "#")
  if top and top.dir == dir and top.where == (where or "") and top.who == (who or "") and top.key == key and dir ~= "note" then
    top.n = (top.n or 1) + 1
    top.t = time and time() or 0
    top.what = (what or "") .. "  |cff9d9d9d(x" .. top.n .. ")|r"
    if dir == "in" then totals.inN = totals.inN + 1; totals.inB = totals.inB + (bytes or 0)
    else totals.outN = totals.outN + 1; totals.outB = totals.outB + (bytes or 0) end
    if L.frame and L.frame:IsShown() then L.dirty = true end
    return
  end
  table.insert(lines, 1, { t = time and time() or 0, dir = dir, where = where or "", who = who or "", what = what or "", base = what or "", key = key })
  if #lines > MAX then table.remove(lines) end
  if dir == "in" then totals.inN = totals.inN + 1; totals.inB = totals.inB + (bytes or 0)
  elseif dir == "out" then totals.outN = totals.outN + 1; totals.outB = totals.outB + (bytes or 0) end
  if L.frame and L.frame:IsShown() then L.dirty = true end
end

-- called by Share.lua (group/guild) and Net.lua (Kina network) for every message
function C.NetLog(dir, channel, who, msg, net)
  if type(msg) ~= "string" then return end
  local what = describe(net, msg)
  local where
  if not net then where = (channel or ""):lower()
  elseif channel == "WHISPER" then where = "network, to one Kina"
  elseif channel == "RELAYED" then where = "network (relayed)"
  elseif channel == "RELAY" then where = "relay channel"
  else
    local i = C.Net and C.Net.Which and C.Net.Which(channel)
    where = (type(i) == "number" and i > 1) and ("Kina network " .. string.char(64 + i)) or "Kina network"
  end
  local disp = who and (tostring(who):gsub("%-.*$", "")) or ""
  if dir == "in" then notePeer(disp, where, msg) end
  push(dir, where, disp, what, #msg)
end
-- a plain-words line for something bigger (a whole scan sent or received)
function C.NetNote(text)
  if text:find("scan") and text:find("^got") then totals.scansIn = totals.scansIn + 1 end
  if text:find("scan") and text:find("^sent") then totals.scansOut = totals.scansOut + 1 end
  push("note", "", "", text, 0)
end

------------------------------------------------------------------ the window
local ROWS = 21
local GOLD, GREY, GREEN, BLUE, WHITE = "|cffffc54a", "|cff9d9d9d", "|cff40ff40", "|cff6fb4ff", "|cffffffff"
local function summary()
  local N = C.Net
  local on = N and N.Enabled and N.Enabled()
  local out = {}
  local joined = N and N.Joined and N.Joined()
  out[#out + 1] = GOLD .. "Kina network:|r " .. (not on and ("|cffff6a50off|r (Settings > Kina network)") or (joined and (GREEN .. "on, joined|r" .. GREY .. " (" .. tostring(N.CHANNEL) .. ((N.Relay and N.Relay.IsRelay()) and "; you're relaying it to the other Kina channels" or "") .. ")|r") or ("|cffff6a50on, but not joined yet|r" .. GREY .. " (retrying every 30 s)|r")))
  -- 1.0.8 (Taylor: "showing 1 person online but there's definitely more"): every other Kina
  -- heard on any channel in the last 30 minutes (it used to count only the network, and you)
  local list, t = {}, time and time() or 0
  for _, p in pairs(L.peers) do if t - (p.t or 0) < 1800 then list[#list + 1] = p end end
  table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
  local parts, onNet = {}, 0
  for _, p in ipairs(list) do
    if p.via:find("network") then onNet = onNet + 1 end
    local ago = math.floor((t - p.t) / 60)
    parts[#parts + 1] = WHITE .. p.name .. "|r" .. GREY .. " (" .. (p.ver and ("v" .. p.ver .. ", ") or "") .. p.via .. ", " .. (ago < 1 and "now" or (ago .. "m")) .. ")|r"
  end
  out[#out + 1] = GOLD .. "Other Kinas heard (last 30 min):|r " .. (#list > 0 and (WHITE .. #list .. "|r  " .. table.concat(parts, ", ")) or (GREY .. "none yet|r"))
  -- 2.0: whether the channel really carries your messages (the game sends each one back to you)
  local echo = N and N.lastEcho
  out[#out + 1] = GOLD .. "Channel check:|r " .. (not joined and (GREY .. "not joined|r") or (echo and (t - echo) < 900) and (GREEN .. "working|r" .. GREY .. " (your own messages come back " .. math.floor((t - echo) / 60) .. "m ago, so other Kinas on " .. tostring(N.CHANNEL) .. " hear you)|r") or ("|cffff6a50no echo yet|r" .. GREY .. " (your messages haven't come back: the channel may be refusing them)|r"))
  out[#out + 1] = GREY .. "On the Kina network: " .. onNet .. ". Only Kina 1.0.7 and newer join it (realm-wide prices); older Kinas talk over group and guild only.|r"
  out[#out + 1] = string.format("%sThis session:|r sent %d messages (%.1f KB), received %d (%.1f KB).  AH scans sent %d, received %d.",
    GOLD, totals.outN, totals.outB / 1024, totals.inN, totals.inB / 1024, totals.scansOut, totals.scansIn)
  local sync = C.Share and C.Share.SyncStatus and C.Share.SyncStatus() or ""
  out[#out + 1] = GOLD .. "Right now:|r " .. (sync ~= "" and sync or (GREY .. "nothing moving|r"))
  return table.concat(out, "\n")
end

local function build()
  if L.frame then return L.frame end
  local f = CreateFrame("Frame", "KinaNetLog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(680, 570); f:SetPoint("CENTER", 0, 40)
  f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetFrameLevel(120); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.96); f:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
  end
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); title:SetPoint("TOPLEFT", 14, -12)
  if C.Cos and C.Cos.Font then C.Cos.Font(title, 15, "") end
  title:SetText(GOLD .. "Kina network log|r"); title:SetTextColor(1, 0.78, 0.34)
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  -- 2.5.0 (from Advanced Market Tool's network monitor): four numbers and the last hour, at a
  -- glance. Counts only: never who.
  f.tiles = {}
  local TW = (680 - 28 - 3 * 8) / 4
  for i = 1, 4 do
    local t = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    t:SetSize(TW, 44); t:SetPoint("TOPLEFT", 14 + (i - 1) * (TW + 8), -34)
    if t.SetBackdrop then
      t:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      t:SetBackdropColor(0.09, 0.075, 0.05, 0.95); t:SetBackdropBorderColor(0.40, 0.29, 0.12, 1)
    end
    local bar = t:CreateTexture(nil, "ARTWORK"); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("BOTTOMLEFT", 1, 1); bar:SetWidth(3)
    bar:SetColorTexture(0.96, 0.77, 0.29, 1)
    t.big = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge"); t.big:SetPoint("TOPLEFT", 10, -5)
    if C.Cos and C.Cos.Font then C.Cos.Font(t.big, 17, "") end
    t.small = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); t.small:SetPoint("BOTTOMLEFT", 10, 6); t.small:SetPoint("RIGHT", -6, 0)
    t.small:SetJustifyH("LEFT"); if t.small.SetWordWrap then t.small:SetWordWrap(false) end
    f.tiles[i] = t
  end
  local ch = CreateFrame("Frame", nil, f)
  ch:SetPoint("TOPLEFT", 14, -84); ch:SetPoint("TOPRIGHT", -14, -84); ch:SetHeight(46)
  ch.label = ch:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); ch.label:SetPoint("TOPLEFT", 0, 0)
  ch.label:SetText("Prices from the network, last hour")
  ch.bars = {}
  for i = 1, 60 do
    local b = ch:CreateTexture(nil, "ARTWORK"); b:SetColorTexture(0.47, 0.82, 0.36, 0.9)
    b:SetWidth(8); b:SetPoint("BOTTOMLEFT", (i - 1) * 10.85, 0); b:SetHeight(1)
    ch.bars[i] = b
  end
  f.chart = ch
  f.sum = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.sum:SetPoint("TOPLEFT", 14, -136)
  f.sum:SetWidth(650); f.sum:SetJustifyH("LEFT"); f.sum:SetSpacing(3)
  local rule = f:CreateTexture(nil, "ARTWORK"); rule:SetColorTexture(0.52, 0.35, 0.11, 0.9); rule:SetHeight(1)
  rule:SetPoint("TOPLEFT", 12, -224); rule:SetPoint("TOPRIGHT", -12, -224)
  -- 2.0.15 (Taylor: "the network log needs a very smooth scroll bar"): every line sits in a
  -- scroll frame with a real scroll bar; the wheel glides there instead of jumping 3 lines
  local sf = CreateFrame("ScrollFrame", "KinaNetLogScroll", f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 12, -228); sf:SetPoint("BOTTOMRIGHT", -32, 36)
  local child = CreateFrame("Frame", nil, sf); child:SetSize(630, 15); sf:SetScrollChild(child)
  f.sf, f.child, f.rows = sf, child, {}
  f.offset = 0
  sf.target = 0
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, d)
    local maxS = self:GetVerticalScrollRange() or 0
    self.target = math.max(0, math.min(maxS, (self.target or self:GetVerticalScroll()) - d * 60))
  end)
  sf:HookScript("OnUpdate", function(self, el)
    local t = self.target
    if not t then return end
    local cur = self:GetVerticalScroll() or 0
    if math.abs(t - cur) < 0.5 then if cur ~= t then self:SetVerticalScroll(t) end; self.target = nil; return end
    self:SetVerticalScroll(cur + (t - cur) * math.min(1, el * 14))
  end)
  -- hide the farm chatter (kills, farm log) to see the rest
  local quiet = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate"); quiet:SetSize(22, 22)
  quiet:SetPoint("BOTTOMLEFT", 10, 8)
  local ql = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); ql:SetPoint("LEFT", quiet, "RIGHT", 2, 0)
  ql:SetText("Hide farm chatter (kills, farm log)")
  quiet:SetScript("OnClick", function(self) L.quiet = self:GetChecked() and true or false; f.sf.target = nil; f.sf:SetVerticalScroll(0); L.Draw() end)
  local tip = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); tip:SetPoint("BOTTOMRIGHT", -14, 13)
  tip:SetText("newest first  |  scroll or drag the bar for older  |  /kina net")
  tinsert(UISpecialFrames, "KinaNetLog")
  local acc = 0
  f:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 1 and not L.dirty then return end
    if acc < 0.25 then return end
    acc = 0; L.dirty = false; L.Draw()
  end)
  f:Hide()
  L.frame = f
  return f
end

local CHATTER = { ["a kill"] = true, ["farm log"] = true, ["farm numbers"] = true, ["relay check-in"] = true }
-- the four tiles and the chart: { big, small } x 4, and 60 minute counts (oldest first)
function L.Dashboard()
  local NP = C.NetPrices
  local st = NP and NP.stats or { got = 0, answered = 0, given = 0, answerSecs = 0, perMin = {} }
  local pct = NP and NP.FreshShare and NP.FreshShare()
  local avg = (st.given or 0) > 0 and (st.answerSecs / st.given) or nil
  local tiles = {
    { BreakUpLargeNumbers and BreakUpLargeNumbers(st.got or 0) or tostring(st.got or 0), "prices from other Kinas this session" },
    { pct and (pct .. "%") or "-", "of your fresh prices came from the network" },
    { tostring(st.answered or 0), "requests you answered" .. (avg and string.format(", avg %.1f s", avg) or "") },
    { tostring(NP and NP.Sharers and NP.Sharers() or 0), "Kinas sharing prices now" },
  }
  local m = math.floor((GetTime and GetTime() or 0) / 60)
  local bars = {}
  for i = 1, 60 do bars[i] = (st.perMin and st.perMin[m - 60 + i]) or 0 end
  return tiles, bars
end
function L.Draw()
  local f = L.frame
  if not f then return end
  local tiles, bars = L.Dashboard()
  for i, t in ipairs(tiles) do f.tiles[i].big:SetText(t[1]); f.tiles[i].small:SetText(t[2]) end
  local top = 1
  for _, v in ipairs(bars) do if v > top then top = v end end
  for i, v in ipairs(bars) do f.chart.bars[i]:SetHeight(v > 0 and math.max(2, 32 * v / top) or 1); f.chart.bars[i]:SetAlpha(v > 0 and 0.9 or 0.25) end
  f.sum:SetText(summary())
  local shown = {}
  for _, l in ipairs(lines) do if not (L.quiet and CHATTER[l.base or l.what]) then shown[#shown + 1] = l end end
  -- one row per line, made as needed and reused
  for i = 1, math.max(#shown, 1) do
    if not f.rows[i] then
      local r = f.child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r:SetPoint("TOPLEFT", 2, -(i - 1) * 15); r:SetWidth(626); r:SetJustifyH("LEFT")
      if r.SetWordWrap then r:SetWordWrap(false) end
      f.rows[i] = r
    end
  end
  for i = #shown + 1, #f.rows do f.rows[i]:SetText("") end
  f.child:SetHeight(math.max(15, #shown * 15))
  for i = 1, math.max(#shown, 1) do
    local l = shown[i]
    if l then
      local arrow = (l.dir == "out" and (BLUE .. "sent|r")) or (l.dir == "in" and (GREEN .. "got |r")) or (GOLD .. "  * |r")
      local when = date and date("%H:%M:%S", l.t) or ""
      local who = l.who ~= "" and ((l.dir == "out" and " to " or " from ") .. WHITE .. l.who .. "|r") or ""
      if l.dir == "out" and l.who == "" then who = "" end
      local where = l.where ~= "" and (GREY .. "  (" .. l.where .. ")|r") or ""
      f.rows[i]:SetText(GREY .. when .. "|r  " .. arrow .. "  " .. l.what .. who .. where)
    else f.rows[i]:SetText(i == 1 and #shown == 0 and (GREY .. "Nothing sent or received yet this session.|r") or "") end
  end
end

function L.Toggle()
  local f = build()
  if f:IsShown() then f:Hide() else f.sf.target = nil; f.sf:SetVerticalScroll(0); f:Show(); f:Raise(); L.Draw() end
end
