local ADDON, C = ...
-- 1.2.6: a payment fanfare. When both Kinas confirm a payment, a toast shows who paid
-- whom and what each side earned ("You +5 XP · Tri +44 XP"); a debt that closes gets a
-- bigger "Debt settled!". Only confirmed payments against a real open debt count; tiny
-- part payments that earn nothing get a chat line instead; one toast per person per
-- 5 minutes (more merge into it); never in combat (it waits); follows the fanfare setting.
local T = {}
C.Toast = T
local GOLD, GREEN, GREY = "|cffffc54a", "|cff7CFC00", "|cff9d9d9d"
local frame, last, waiting = nil, {}, {}

local function build()
  if frame then return frame end
  local f = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(380, 104); f:SetPoint("TOP", UIParent, "TOP", 0, -140); f:SetFrameStrata("HIGH")
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.05, 0.04, 0.03, 0.92); f:SetBackdropBorderColor(0.94, 0.58, 0.03, 1)
  end
  local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
  f.title = f:CreateFontString(nil, "OVERLAY"); f.title:SetFont(font, 17, "OUTLINE"); f.title:SetPoint("TOP", 0, -10)
  f.line1 = f:CreateFontString(nil, "OVERLAY"); f.line1:SetFont(font, 13, ""); f.line1:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
  f.line2 = f:CreateFontString(nil, "OVERLAY"); f.line2:SetFont(font, 12, ""); f.line2:SetPoint("TOP", f.line1, "BOTTOM", 0, -4)
  f:Hide()
  local t = 0
  C.GuardScript(f, "OnUpdate", "Toast:26", function(self, el)
    t = t + el
    if t > 6 then self:SetAlpha(math.max(0, 1 - (t - 6))) end
    if t > 7 then self:Hide() end
  end)
  f:SetScript("OnShow", function(self) t = 0; self:SetAlpha(1) end)
  f:EnableMouse(true); f:SetScript("OnMouseDown", function(self) self:Hide() end)
  frame = f
  return f
end

local function show(p)
  if InCombatLockdown and InCombatLockdown() then waiting[#waiting + 1] = p; return end
  local f = build()
  f.title:SetText(p.closed and (GREEN .. "Debt settled!|r") or (GOLD .. p.head .. "|r"))
  f.line1:SetText(p.closed and p.head or p.sub)
  f.line2:SetText(p.gains)
  f:Hide(); f:Show()
  if C.PlayCue then C.PlayCue(p.closed and "settled" or "paid") end
end
C.On("PLAYER_REGEN_ENABLED", function()
  local q = waiting; waiting = {}
  if q[1] then
    local p = q[#q]
    if #q > 1 then p.sub = p.sub .. GREY .. " (" .. #q .. " payments)|r" end
    show(p)
  end
end)

-- r = the confirmed settle record; myXP / theirXP = what each side earned
function T.Payment(r, myXP, theirXP, myRep, theirRep)
  if not r then return end
  local who = C.Books and C.Books.Name and C.Books.Name(r.who) or r.who
  local paid = (r.paidOff or 0) >= 1
  local amt = paid and r.paidOff or (r.cameIn or 0)
  if amt < 1 then return end -- not against a debt: no fanfare
  local still = 0
  for _, d in ipairs(C.Debts and C.Debts() or {}) do
    if (d.who or ""):match("^[^%-]+") == (r.who or ""):match("^[^%-]+") then still = still + d.amt end
  end
  local closed = still < 1
  local function part(xp, rp)
    local s = string.format("%s+%d XP|r", GREEN, xp or 0)
    if (rp or 0) > 0 then s = s .. string.format(" %s+%d rep|r", "|cff4fc3f7", rp) end
    return s
  end
  local gains = string.format("You %s  %s·|r  %s %s", part(myXP, myRep), GREY, who, part(theirXP, theirRep))
  if (myRep or 0) > 0 and C.Rep and C.Rep.Mine then
    local ok, m = pcall(C.Rep.Mine)
    if ok and m then gains = gains .. string.format("\n%sYour standing: %d%s  %s|r", GREY, m.rep or 0, m.standingNext and (" / " .. m.standingNext) or "", m.standing or "") end
  end
  local head = paid and ("You paid " .. who .. " " .. C.Money(amt)) or (who .. " paid you " .. C.Money(amt))
  if (myXP or 0) + (theirXP or 0) < 1 and not closed then
    C.Print(head .. GREY .. " (a small part payment: no XP)|r")
    return
  end
  local key = (r.who or ""):match("^[^%-]+") or "?"
  local now = GetTime and GetTime() or 0
  local l = last[key]
  if l and now - l.t < 300 and not closed then
    l.n = l.n + 1; l.amt = l.amt + amt; l.t = now
    C.Print(string.format("%s %s(%d payments, %s in all)|r", head, GREY, l.n, C.Money(l.amt)))
    return
  end
  last[key] = { t = now, n = 1, amt = amt }
  show({ head = head, sub = C.Money(amt) .. (still >= 1 and (GREY .. "  ·  " .. C.Money(math.floor(still)) .. " still open|r") or ""), gains = gains, closed = closed })
end

-- 1.2.9: Kina level-up: a toast and the level-up sound (checked now and then; cheap enough)
do
  local function check()
    if not (C.Rep and C.Rep.Mine and C.settings) then return end
    local ok, m = pcall(C.Rep.Mine)
    if not ok or not m then return end
    local lv = m.level or 1
    local was = tonumber(C.settings.lastKinaLv)
    C.settings.lastKinaLv = lv
    if false and was and lv > was then -- 2.0.14: the old debt-era Kina level; Renown has its own rank toast
      show({ head = "Kina level " .. (C.Rep.Roman and C.Rep.Roman(lv) or lv) .. "!", sub = GREY .. "keep paying fast and farming together|r", gains = GREEN .. m.xp .. " XP|r" })
      if C.PlayCue then C.PlayCue("level") end
    end
    -- 1.3.0: a new standing title
    local stWas = C.settings.lastStanding
    C.settings.lastStanding = m.standing
    if stWas and m.standing and stWas ~= m.standing and (m.rep or 0) > 0 then
      local up = false
      for i, x in ipairs(C.Rep.STANDING) do if x[2] == m.standing then for j = 1, i - 1 do if C.Rep.STANDING[j][2] == stWas then up = true end end end end
      if false and up then -- 2.0.14: standing is gone in 2.0
        show({ head = "Standing: " .. m.standing .. "!", sub = GREY .. "people can see you settle your debts|r", gains = "|cff4fc3f7" .. m.rep .. " rep|r" })
        if C.PlayCue then C.PlayCue("standing") end
      end
    end
    -- 1.3.0: debts you owe: a warning 15 minutes before the due time, and a lapse after it
    T.CheckDue()
  end
  T.CheckLevel = check
  local warned = {}
  function T.CheckDue()
    if not (C.Debts and C.DebtDue) then return end
    if C.TickDebtClocks then pcall(C.TickDebtClocks) end
    for _, d in ipairs(C.Debts()) do
      if d.dir == "owe" and d.amt >= 1 and d.s and not d.topup then
        local due = C.DebtDue(d)
        local sp = d.s.split or {}
        local key = tostring(d.s.start or 0) .. (d.key or "")
        if due and C.Now() >= due and sp.offered and sp.offered[d.key] then
          sp.lapsed = sp.lapsed or {}
          if not sp.lapsed[d.key] then
            sp.lapsed[d.key] = true
            if C.Log then C.Log("offered", d.who, math.floor(d.amt), (d.s.sync and d.s.sync.sid) or ("t" .. tostring(d.s.start or 0))) end
            C.Print(string.format("%s's debt time ran out after you offered the full %s: no standing lost.", C.Books and C.Books.Name(d.who) or d.who, C.Money(math.floor(d.amt))))
          end
        elseif due and C.Now() >= due then
          sp.lapsed = sp.lapsed or {}
          if not sp.lapsed[d.key] then
            sp.lapsed[d.key] = true
            if C.Log then C.Log("lapsed", d.who, math.floor(d.amt), (d.s.sync and d.s.sync.sid) or ("t" .. tostring(d.s.start or 0))) end
            show({ head = "Debt lapsed: " .. (C.Books and C.Books.Name(d.who) or d.who), sub = C.Money(math.floor(d.amt)) .. GREY .. " (" .. (d.farm or "farm") .. ") was not paid in time|r", gains = "|cffff4040" .. C.Rep.LAPSE_REP .. " rep|r" .. GREY .. "  (paying it late still earns 80% of the XP and standing)|r" })
            if C.PlayCue then C.PlayCue("repdown") end
          end
        elseif due and due - C.Now() < 900 and not warned[key] then
          warned[key] = true
          C.Print(string.format("|cffff8040%s to %s is due in %d min.|r Pay now (widget Pay button) or ask for more time.", C.Money(math.floor(d.amt)), C.Books and C.Books.Name(d.who) or d.who, math.max(1, math.floor((due - C.Now()) / 60))))
          if C.PlayCue then C.PlayCue("warning") end
        end
      elseif d.dir == "owed" and d.amt >= 1 and d.s and not d.topup then
        -- the creditor's side: time ran out on a debt whose full payment I turned down
        local due = C.DebtDue(d)
        local sp = d.s.split or {}
        if due and C.Now() >= due and sp.refusedSeen and sp.refusedSeen[d.key] then
          sp.lapsed = sp.lapsed or {}
          if not sp.lapsed[d.key] then
            sp.lapsed[d.key] = true
            if C.Log then C.Log("refused", d.who, math.floor(d.amt), (d.s.sync and d.s.sync.sid) or ("t" .. tostring(d.s.start or 0))) end
            show({ head = "Payment refused: " .. (C.Books and C.Books.Name(d.who) or d.who), sub = GREY .. "they offered the full amount and the time ran out|r", gains = "|cffff4040standing lost|r" })
            if C.PlayCue then C.PlayCue("repdown") end
          end
        elseif due and C.Now() >= due then
          -- 0.9.2: the creditor's copy notes it ran out too (Collections, and a late payment
          -- after 14 days still finds it)
          sp.lapsed = sp.lapsed or {}; sp.lapsed[d.key] = sp.lapsed[d.key] or true
        end
      end
    end
  end
  local t = 0
  local f = CreateFrame("Frame")
  C.GuardScript(f, "OnUpdate", "Toast:173", function(_, el) t = t + el; if t >= 30 then t = 0; if not (InCombatLockdown and InCombatLockdown()) then check() end end end)
end

-- 1.2.9: the group ad. While a farm runs and you're in a party or raid (1.0.0: any farm,
-- not only shared ones; a shared farm's line comes from its leader) Kina posts one line to
-- party/raid chat every 15 minutes (never Say, channels or whispers). Setting: Settings >
-- "Post farm stats to group chat" (on unless turned off).
-- 1.0.2 (Taylor: "it's erratic and seldom", "false gold per hour numbers"):
--   * the 15 minutes are counted on the clock and kept with the farm, so a pause, a
--     reload or a fight when the line was due no longer skips a whole round (a line that
--     is due in combat goes out a few seconds after the fight);
--   * the gold per hour is the widget's own number (C.FarmRate), never a different sum;
--   * no "search ... on CurseForge" tail; character XP per hour, kills and time instead.
do
  -- the same numbers the widget shows: net, seconds, kills, Kina users, shared, leader
  function C.FarmRate(s)
    s = s or C.session
    if not s then return nil end
    if C.FarmView then
      local v, group, leader = C.FarmView()
      if group then
        if not v then return nil end
        local n = 0; for _ in pairs(v.members or {}) do n = n + 1 end
        return { net = v.net or 0, secs = math.max(1, v.secs or 0), kills = v.kills or 0, users = math.max(1, n), group = true, leader = leader }
      end
    end
    local sum = C.SessionSummary and C.SessionSummary(s)
    if not sum then return nil end
    return { net = sum.total or 0, secs = math.max(1, C.SessionSecs(s) or 0), kills = sum.kills or 0, users = 1 }
  end
  local function plain(c)
    c = math.floor(c); local g, sv = math.floor(c / 10000), math.floor((c % 10000) / 100)
    return (g > 0 and (g .. "g ") or "") .. sv .. "s"
  end
  local function shortN(n)
    n = math.floor(n or 0)
    if n >= 10000 then return string.format("%.1fk", n / 1000) end
    if n >= 1000 then return string.format("%d,%03d", math.floor(n / 1000), n % 1000) end
    return tostring(n)
  end
  -- 1.0.2b (Taylor: "I need how many Kina users ... it helps us advertise"): every Kina
  -- user in your group, you included (tracker-only users count too)
  function C.KinaUsersInGroup()
    local users = 1
    local me = (UnitName and UnitName("player") or ""):match("^[^%-]+") or ""
    local seen = { [me] = true }
    local au = C.Share and C.Share.DB and C.Share.DB().authors
    for _, a in pairs(type(au) == "table" and au or {}) do
      -- (a damaged save can hold anything here)
      local k = type(a) == "table" and type(a.name) == "string" and a.name:match("^[^%-%s]+")
      if k and not seen[k] and type(a.seen) == "number" and C.Now() - a.seen < 1800 and C.InGroupName(a.name) then seen[k] = true; users = users + 1 end
    end
    return users
  end
  -- 1.0.2b (Taylor: "when the farm ends, in the party chat I want the stats from the farm"):
  -- one line to party/raid chat when a farm of 5+ minutes ends (never whispers; a shared
  -- farm's line comes from its leader; Settings > "Post farm stats to group chat").
  function C.FarmEndLine(s)
    if not (s and s.stop and s.start) then return nil end
    local net, secs, kills = 0, 0, 0
    if s.gview and s.gview.net then
      net, secs, kills = s.gview.net or 0, s.gview.secs or 0, s.gview.kills or 0
    else
      local r = s.result or {}
      net, secs, kills = r.total or 0, r.secs or 0, r.kills or 0
    end
    if secs < 300 then return nil end
    local users = C.KinaUsersInGroup()
    local m = math.floor(secs / 60)
    local parts = {
      (s.label or "Farm") .. " done",
      (m >= 60 and string.format("%dh %02dm", math.floor(m / 60), m % 60) or (m .. " min")),
      plain(math.max(0, net)) .. " total",
      plain(math.max(0, net) * 3600 / math.max(1, secs)) .. "/h",
    }
    local xph = C.GameXPPerHour and C.GameXPPerHour(s)
    if xph and xph > 0 then parts[#parts + 1] = shortN(xph) .. " XP/h" end
    if kills > 0 then parts[#parts + 1] = kills .. " kills" end
    local drops = C.FarmDrops and C.FarmDrops(s) or {}
    local best = drops[1]
    local tail = {}
    if s.split and s.split.transfers and not s.noSplit then
      local n = #s.split.transfers
      tail[#tail + 1] = n == 0 and "split: everyone even" or ("split: " .. n .. (n == 1 and " trade" or " trades"))
    end
    local head = "Kina (" .. users .. (users == 1 and " user" or " users") .. "): "
    local msg = head .. table.concat(parts, ", ")
    if best and best.v and best.v >= 1 then
      local link = (C.ItemLink and C.ItemLink(best.id)) or nil
      local name = link or ("item " .. best.id)
      -- 2.0.15 (Taylor): who got it, in parentheses after the item
      local whoGot = best.who and best.who ~= "?" and ((tostring(best.who):match("^([^%-%s]+)")) or best.who) or (UnitName and UnitName("player")) or nil
      local cand = msg .. ", best drop " .. name .. (best.n > 1 and (" x" .. best.n) or "") .. (whoGot and (" (" .. whoGot .. ")") or "") .. " " .. plain(best.v)
      if #cand + 40 <= 255 then msg = cand end
    end
    for _, t in ipairs(tail) do if #msg + #t + 2 <= 255 then msg = msg .. ", " .. t end end
    return msg
  end
  function C.FarmEndAd(s)
    if C.settings.groupAd == false or not SendChatMessage then return end
    if not (C.GroupSize and C.GroupSize() > 1) then return end
    if s.sync and s.sync.leader then
      local me = UnitName and UnitName("player")
      if (s.sync.leader:match("^[^%-]+")) ~= me then return end
    end
    local tries = 0
    local function go()
      tries = tries + 1
      if InCombatLockdown and InCombatLockdown() and tries < 60 then return C.After(5, go) end
      local msg = C.FarmEndLine(s)
      if not msg then return end
      pcall(SendChatMessage, msg, (IsInRaid and IsInRaid()) and "RAID" or "PARTY")
    end
    -- a few seconds: the split and the best drop are filed by then
    C.After(4, go)
  end
  -- 2.5.15 (Taylor: "add a farm start message in party chat, similar concept as the farm end
  -- marketing message"): one line when a farm starts in a group, from whoever started it (a shared
  -- farm's leader). Same switch as the other group lines.
  function C.FarmStartLine(s)
    local users = math.max(1, C.KinaUsersInGroup and C.KinaUsersInGroup() or 1)
    local where = (GetInstanceInfo and IsInInstance and select(2, IsInInstance()) ~= "none" and GetInstanceInfo()) or (GetRealZoneText and GetRealZoneText()) or ""
    local msg = "Kina farm tracker (" .. users .. (users == 1 and " user" or " users") .. "): farm started" .. (where ~= "" and (" in " .. where) or "")
      .. ". Tracking gold/h, XP/h, kills and the best drop for the group"
    -- a hot mob nearby makes a good opener
    local N = C.HotNudge
    local ok, n = pcall(function() return N and N.Nearest and N.Nearest() end)
    if ok and n and n.row and n.row.name and n.row.value and n.row.value >= 1 and not n.row.hideValue then
      local cand = msg .. ". Hot here: " .. n.row.name .. " " .. plain(n.row.value) .. "/kill"
      if #cand <= 250 then msg = cand end
    end
    return msg
  end
  function C.FarmStartAd(s, fromParty)
    if fromParty or not s or C.settings.groupAd == false or not SendChatMessage then return end
    local tries = 0
    local function go()
      tries = tries + 1
      if C.session ~= s then return end -- (stopped already)
      if not (C.GroupSize and C.GroupSize() > 1) then return end
      if s.sync and s.sync.leader then
        local me = UnitName and UnitName("player")
        if (s.sync.leader:match("^[^%-]+")) ~= me then return end
      end
      if InCombatLockdown and InCombatLockdown() and tries < 60 then return C.After(5, go) end
      pcall(SendChatMessage, C.FarmStartLine(s), (IsInRaid and IsInRaid()) and "RAID" or "PARTY")
    end
    -- (a few seconds: the shared farm and its leader are set by then)
    C.After(3, go)
  end
  function C.FarmAdLine(s)
    local r = C.FarmRate(s)
    if not r then return nil end
    local users = math.max(C.KinaUsersInGroup(), r.users or 1)
    local parts = { "Kina farm tracker (" .. users .. (users == 1 and " user" or " users") .. "): " .. plain(r.net * 3600 / r.secs) .. "/h" }
    local xph = C.GameXPPerHour and C.GameXPPerHour(s) or 0
    if xph and xph > 0 then parts[#parts + 1] = shortN(xph) .. " XP/h" end
    if (r.kills or 0) > 0 then parts[#parts + 1] = r.kills .. " kills" end
    local m = math.floor(r.secs / 60)
    parts[#parts + 1] = (m >= 60 and string.format("%dh %02dm", math.floor(m / 60), m % 60) or (m .. " min"))
    local where = (GetInstanceInfo and IsInInstance and select(2, IsInInstance()) ~= "none" and GetInstanceInfo()) or (GetRealZoneText and GetRealZoneText()) or ""
    local msg = table.concat(parts, ", ")
    if where and where ~= "" then msg = msg .. " in " .. where end
    return msg, r
  end
  -- true = posted (or nothing to post this round); false = try again in a few seconds
  local function post(s)
    if not SendChatMessage then return true end
    if InCombatLockdown and InCombatLockdown() then return false end
    local msg, r = C.FarmAdLine(s)
    if not msg then return false end
    -- a shared farm's line comes from its leader only
    if r.group and s.sync then
      local me = UnitName and UnitName("player")
      if not r.leader or (r.leader:match("^[^%-]+") ~= me) then return true end
    end
    if r.net < 1 then return false end
    local chan = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
    pcall(SendChatMessage, msg, chan)
    return true
  end
  local f = CreateFrame("Frame")
  local t = 0
  C.GuardScript(f, "OnUpdate", "Toast:206", function(_, el)
    t = t + el; if t < 5 then return end; t = 0
    local s = C.session
    if not s or s.paused or C.settings.groupAd == false then return end
    if not (C.GroupSize and C.GroupSize() > 1) then return end
    local secs = C.SessionSecs and C.SessionSecs(s) or 0
    if secs < 900 then return end
    local now = C.Now()
    if s.adAt and now - s.adAt < 900 then return end
    if post(s) then s.adAt = now end
  end)
end

-- 1.3.1 (Taylor, Nov 6): the disenchant call on item tooltips. Kina ranks vendor, safe AH
-- and the average disenchant result; disenchant needs a 10% edge, +5% while Forever's
-- odds aren't confirmed, +5% when a bad roll is really bad (worst likely result under
-- half the alternative), never more than 20%. All three numbers are always shown.
-- the call itself (also used by the full Kina tooltip block): nil when it can't be disenchanted
function C.DECall(id)
  if not (C.DEValue and C.BestRoute) then return end
  -- 1.0.2: only real gear the game lets you disenchant (green trade goods and the like
  -- used to get a disenchant value), and only when this character uses disenchanting
  if C.CanDE and C.CanDE(id) ~= true then return end
  if C.DEOn and not C.DEOn() then return end
  local dv = C.DEValue(id)
  if not dv or dv.ev < 1 then return end
  local _, _, det = C.BestRoute(id, 1)
  local vend = (C.VendorPrice and C.VendorPrice(id)) or 0
  local ah = det and det.ah or 0
  local alt = math.max(vend, ah)
  local worst, top
  for _, o in ipairs(dv.outcomes or {}) do if not top or o.p > top.p then top = o end end
  if top then worst = 0; for mat, qty in pairs(top.mats) do worst = worst + (C.MatExit(mat) or 0) * ((top.lo or qty)) end end
  local edge = 0.10 + 0.05 -- odds not yet confirmed on Forever
  if worst and alt > 0 and worst < alt * 0.5 then edge = edge + 0.05 end
  edge = math.min(edge, 0.20)
  local pct = alt > 0 and math.floor((dv.ev / alt - 1) * 100) or 100
  local call
  if dv.ev >= alt * (1 + edge) then call = "disenchant" elseif ah > vend then call = "auction" else call = "vendor" end
  return { call = call, pct = pct, edge = edge, vend = vend, ah = ah, ev = dv.ev, best = (call == "disenchant" and dv.ev) or alt }
end
do
  local added = setmetatable({}, { __mode = "k" })
  local function line(tip)
    -- 1.5.4: the full Kina block (Tooltip.lua) carries this call now; this one line is
    -- only for when that block is switched off
    if not (C.settings and C.settings.tooltip == false) then return end
    if tip ~= GameTooltip or added[tip] or (InCombatLockdown and InCombatLockdown()) then return end
    if C.settings and C.settings.deTip == false then return end
    if not (tip.GetItem and C.DEValue and C.BestRoute) then return end
    local _, link = tip:GetItem()
    if not link or (issecretvalue and issecretvalue(link)) then return end
    local id = tonumber(link:match("item:(%d+)"))
    if not id then return end
    local d = C.DECall(id)
    if not d then return end
    added[tip] = true
    local call = (d.call == "disenchant" and "|cff7CFC00disenchant|r") or (d.call == "auction" and "|cffb083ffauction house|r") or "|cff8ecfffvendor|r"
    tip:AddLine(string.format("Kina: vendor %s · AH %s · DE %s avg (%s%d%%) -> %s", C.Money(d.vend), d.ah > 0 and C.Money(d.ah) or "-", C.Money(d.ev), d.pct >= 0 and "+" or "", d.pct, call), 0.85, 0.85, 0.85)
    tip:Show()
  end
  local function safe(tip) pcall(line, tip) end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, safe)
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetItem", safe)
  end
  if GameTooltip and GameTooltip.HookScript then GameTooltip:HookScript("OnTooltipCleared", function(self) added[self] = nil end) end
end

-- 1.4.1 / 1.5.2 (Taylor): the Kina theme plays when a farm ends (it replaces the short
-- farm-end sting). 1.0.2 (Taylor: "the song at the end of the farm got swapped back to
-- the short clip"): ON unless turned off (it was off by default, so a fresh settings
-- file went back to the sting). Settings > "Play the Kina theme when a farm ends".
-- (1.5.2: it used to wait for the Ledger and looked at the OLDEST farm, so it never played.)
do
  local handle, playId = nil, 0
  -- 1.5.4 (Taylor): the game's music goes quiet while the theme plays, then comes back.
  -- Only if it was on; the flag is saved so a reload or logout mid-song still restores it.
  local function musicBack()
    if C.settings and C.settings.themeMutedMusic then
      C.settings.themeMutedMusic = nil
      if SetCVar then pcall(SetCVar, "Sound_EnableMusic", "1") end
    end
  end
  T.MusicBack = musicBack
  function T.ThemeStop() if handle and StopSound then pcall(StopSound, handle, 1500) end; handle = nil; musicBack() end
  function T.ThemeAtFarmEnd()
    if not (C.settings and C.settings.themeMusic ~= false and PlaySoundFile) or (C.Volume and C.Volume() == 0) then return false end
    T.ThemeStop()
    local ok, will, h = pcall(PlaySoundFile, C.SoundFile and C.SoundFile("kina_theme") or ("Interface\\AddOns\\" .. ADDON .. "\\Sounds\\kina_theme.ogg"), "SFX")
    if ok and will then
      handle = h
      if GetCVar and SetCVar and tostring(GetCVar("Sound_EnableMusic")) == "1" then
        C.settings.themeMutedMusic = true; pcall(SetCVar, "Sound_EnableMusic", "0")
      end
      playId = playId + 1
      local mine = playId
      if C.After then C.After(28, function() if playId == mine then handle = nil; musicBack() end end) end -- 1.0.5: the theme ends at its first fade-out (2.1.14: 27.6 s, so the last big hit rings out)
      return true
    end
    return false
  end
  function T.ThemeOnLedger() end -- kept for older callers
end

-- 1.1.0: any toast (the farm recap's level-up flyout)
function T.Show(p) show(p) end
-- 1.0.6: a plain notice (feedback answered, new feedback)
function T.Notice(head, sub)
  show({ head = head, sub = sub or "", gains = "" })
  if C.PlayCue then C.PlayCue("standing") end
end

-- 1.5.0: someone vouched for you
function T.Vouched(from, kindName, rep, bad)
  if bad then -- 1.5.2: a bad commendation
    show({ head = "|cffff4030" .. from .. " gave you a bad commendation|r", sub = "|cffff4030" .. (kindName or "") .. "|r", gains = "|cffff4030" .. (rep or 0) .. " rep|r" })
    if C.PlayCue then C.PlayCue("repdown") end
    C.Print(string.format("|cffff4030%s gave you a bad commendation: %s (%d rep).|r", from, kindName or "", rep or 0))
    return
  end
  show({ head = from .. " vouched for you!", sub = "|cffffc54a" .. (kindName or "") .. "|r", gains = "|cff4fc3f7+" .. (rep or 0) .. " rep|r" })
  if C.PlayCue then C.PlayCue("standing") end
  C.Print(string.format("|cff4fc3f7%s vouched for you: %s (+%d rep).|r", from, kindName or "", rep or 0))
end
-- 2.0: a commendation, with what it's worth now: +10% of that farm's Renown and Kina XP.
-- A thumbs down only shows (no penalty).
function T.Commended(from, kindName, bad, add, why)
  -- 2.0.15: with the Farm complete window open, it's listed there, not a separate toast
  if C.RecapCommended then
    local ok, took = pcall(C.RecapCommended, from, kindName, bad, add, why)
    if ok and took then
      C.Print(string.format("%s %s you: %s%s", from, bad and "gave a thumbs down to" or "commended", kindName or "", (add and add > 0) and (" (+" .. add .. " Renown)") or ""))
      return
    end
  end
  if bad then
    show({ head = from .. " gave you a thumbs down", sub = "|cffff8060" .. (kindName or "") .. "|r", gains = "|cff9d9d9dno penalty: it only shows on your record|r" })
    C.Print(string.format("|cffff8060%s gave you a thumbs down: %s (no penalty).|r", from, kindName or ""))
    return
  end
  local gains, line
  if add and add > 0 then
    gains = "|cff4fc3f7+" .. add .. " Renown|r  |cff9d9d9d(+10% of this farm)|r"
    line = string.format("+%d Renown (+10%% of this farm)", add)
  elseif why == "pending" then
    gains = "|cff4fc3f7+10% of this farm's Renown|r |cff9d9d9dwhen Kina scores it|r"
    line = "+10% of this farm's Renown once Kina scores the farm"
  elseif why == "noearn" then
    gains = "|cff9d9d9dthis farm earned no Renown (nobody else's Kina joined), so +10% adds nothing|r"
    line = "this farm earned no Renown, so the +10% adds nothing"
  else
    gains = "|cff4fc3f7on your record|r"
    line = "on your record"
  end
  show({ head = from .. " commended you!", sub = "|cffffc54a" .. (kindName or "") .. "|r", gains = gains })
  if C.PlayCue then C.PlayCue("standing") end
  C.Print(string.format("|cff4fc3f7%s commended you: %s. %s.|r", from, kindName or "", line))
end
-- 1.4.6: /kina preview levelup | repup | repdown | paid | settled: see and hear a toast
-- without changing anything
function T.Preview(kind)
  kind = tostring(kind or ""):lower()
  if kind == "levelup" or kind == "level" then
    show({ head = "Kina level XII!", sub = GREY .. "(preview)|r", gains = GREEN .. "28,350 XP|r" }); if C.PlayCue then C.PlayCue("level") end
  elseif kind == "repup" or kind == "standing" then
    show({ head = "Standing: Honored!", sub = GREY .. "(preview)|r", gains = "|cff4fc3f71,000 rep|r" }); if C.PlayCue then C.PlayCue("standing") end
  elseif kind == "repdown" or kind == "lapsed" then
    show({ head = "Debt lapsed: Tri", sub = GREY .. "(preview)|r", gains = "|cffff4040-50 rep|r" }); if C.PlayCue then C.PlayCue("repdown") end
  elseif kind == "vouch" then
    T.Vouched("Tri", "Pulled their weight", 15)
  elseif kind == "badvouch" then
    T.Vouched("Tri", "Greedy with loot", -10, true)
  elseif kind == "paid" then
    show({ head = "Tri paid you 11s 26c", sub = GREY .. "(preview)|r", gains = "You " .. GREEN .. "+5 XP|r  ·  Tri " .. GREEN .. "+44 XP|r" }); if C.PlayCue then C.PlayCue("paid") end
  elseif kind == "settled" then
    show({ head = "Tri paid you 11s 26c", sub = GREY .. "(preview)|r", gains = "You " .. GREEN .. "+5 XP|r", closed = true }); if C.PlayCue then C.PlayCue("settled") end
  else
    C.Print("/kina preview levelup | repup | repdown | paid | settled")
  end
end

-- 1.5.4: a reload or logout during the theme left the game's music off: put it back
C.On("PLAYER_LOGIN", function() if C.Toast and C.Toast.MusicBack then pcall(C.Toast.MusicBack) end end)

-- 1.0.2b (Taylor: "make the best drop link a hover tooltip capable link"): the item in
-- Kina's farm line is a real item link (anyone can click it to see the item). With
-- Kina, hovering ANY item link in chat shows its tooltip, no click needed. Only hooks
-- the chat windows' own hover events; nothing is stored on them.
do
  local hooked = {}
  local function enter(self, link)
    if type(link) ~= "string" or not link:find("^item:") then return end
    if not (GameTooltip and GameTooltip.SetOwner and GameTooltip.SetHyperlink) then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    pcall(GameTooltip.SetHyperlink, GameTooltip, link)
    GameTooltip:Show()
  end
  local function leave() if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end end
  local function hookAll()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
      local f = _G["ChatFrame" .. i]
      if f and f.HookScript and not hooked[f] then
        hooked[f] = true
        f:HookScript("OnHyperlinkEnter", C.Safe("chat link hover", enter))
        f:HookScript("OnHyperlinkLeave", C.Safe("chat link hover", leave))
      end
    end
  end
  C.On("PLAYER_ENTERING_WORLD", function() pcall(hookAll) end)
end
