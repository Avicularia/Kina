-- Kina: reputation. Earned only from things two players' Kina both saw:
--   * paying what you owe (the other player's Kina confirmed the same money moved)
--   * shared farms of 15 minutes or more with other Kina users
-- It is worked out fresh from the event log (Log.lua) every time, never stored as a
-- number, so it is exactly as trustworthy as the log: if the log's chain is broken
-- (the saved file was edited), reputation shows as "log damaged" and counts as 0.
-- Until the Kina server checks both players' logs, everyone's level is "unverified".
-- Positive only: nothing is ever shown about debts someone hasn't paid.
-- Reputation only grows while data sharing is on (Settings > Data sharing): the drop
-- data and auction prices players share are what future Kina versions are built on.
local _, C = ...
local R = {}
C.Rep = R

local DAY = 86400
local PAY_BASE, PAY_PER_GOLD, PAY_MAX = 40, 10, 200 -- per confirmed payment you made
local RECV_XP = 10                                   -- per confirmed payment you received
local FARM_MIN_SECS, FARM_MAX = 900, 120             -- 1 XP per minute of a shared farm
local PARTNER_DAY_CAP = 300                          -- XP per partner per day
local FARM_DAY_CAP = 480                             -- farm XP per day

-- 1.3.0 (Taylor, Nov 5-6): STANDING, the trust ladder, in points. It rises from paying
-- what you owe (10 + 2 per gold of the debt, max 40, part payments their share; +5 when
-- paid before the due time), from qualifying group farms (+5) and later commendations;
-- it falls when a debt you owe lapses unpaid (-50). Worked out from the log like XP.
-- 2.0 (Taylor: "remove the Oathbreaker stuff"): no tiers below zero; standing never goes
-- below 0 and nobody is ever Blacklisted (the three below-zero rows are gone)
R.STANDING = {
  { 0, "Unproven" }, { 100, "Vouched" }, { 300, "Reliable" }, { 600, "Trusted" },
  { 1000, "Honored" }, { 1600, "Revered" }, { 2500, "Exalted" },
}
function R.StandingOf(pts)
  pts = tonumber(pts) or 0
  local name, at, nextAt, nextName = "Unproven", 0, nil, nil
  if pts < 0 then pts = 0 end
  for i = 1, #R.STANDING do
    if pts >= R.STANDING[i][1] then name, at = R.STANDING[i][2], R.STANDING[i][1]; nextAt = R.STANDING[i + 1] and R.STANDING[i + 1][1]; nextName = R.STANDING[i + 1] and R.STANDING[i + 1][2] end
  end
  return name, at, nextAt, nextName
end
function R.PayRep(totalCopper)
  if not totalCopper or totalCopper < 1 then return 0 end
  return math.min(40, 10 + math.floor(totalCopper / 10000) * 2)
end
R.EARLY_REP, R.FARM_REP, R.LAPSE_REP = 5, 5, -50
R.FORGIVE_XP, R.EXTEND_XP, R.LEAD_XP = 15, 5, 10

-- Kina level (experience): I to XX, shown in Roman numerals. Standing (trust) is a
-- separate, later system; it never changes the level.
R.MIN_LEVEL, R.MAX_LEVEL = 1, 20
local ROMAN = { { 10, "X" }, { 9, "IX" }, { 5, "V" }, { 4, "IV" }, { 1, "I" } }
function R.Roman(n)
  n = math.max(R.MIN_LEVEL, math.min(R.MAX_LEVEL, math.floor(tonumber(n) or 1)))
  local out = ""
  for _, p in ipairs(ROMAN) do while n >= p[1] do out = out .. p[2]; n = n - p[1] end end
  return out
end

function C.ShareData() return not (C.settings and C.settings.shareData == false) end
function C.SetShareData(on)
  on = on and true or false
  if C.ShareData() == on then return end
  C.settings.shareData = on
  if C.Log then C.Log("share", on and "on" or "off") end
  if C.Share and C.Share.InvalidateMarket then C.Share.InvalidateMarket() end
  C.Print(on and "data sharing on: your Kina level grows again." or
    "data sharing off: Kina stops collecting and sharing drop data and auction prices. Your Kina level is kept, but won't grow until you turn it back on.")
  if C.RefreshWidget then C.RefreshWidget() end
end

-- total XP needed for a level: I = 0, II = 350, III = 1,400, V = 5,600, X = 28,350, XX = 126,350
-- (XX takes about as long as the old level 50 did)
function R.XPFor(level) return 350 * (math.max(1, level) - 1) ^ 2 end
function R.LevelOf(xp)
  local L = R.MIN_LEVEL
  while L < R.MAX_LEVEL and xp >= R.XPFor(L + 1) do L = L + 1 end
  return L
end

local function day(t) return math.floor((tonumber(t) or 0) / DAY) end
local function fields(e)
  local f = {}
  for v in (e .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
  return f
end

-- Replays log lines on top of a state { xp, share, cap = { [key] = xp } }.
-- gains (optional): every XP gain is added to it as { t, xp, want, kind, who, sid, label, paidOff, cameIn, via, paused }
-- 1.5.4 (Taylor, Nov 7): THE STANDING RULES
--  * no daily caps on anything; a farm's XP is 1 a minute with no ceiling
--  * thumbs down: -10 every time; thumbs up +10 (gains below get the multiplier)
--  * multipliers apply to GAINS only (XP and standing):
--      below 0: x0.5 (x0.25 while Blacklisted); back at 0+ but under your best ever: x3
--  * falling below 0 the first time offers a one-time pardon ("jail" line): back to 1,
--    x3 until your best ever. Every later fall: the rules, x0.5 to 0, then x3 to your best
--  * positive standing with 10 thumbs down in 48 h or 15 in 7 days drops to -99
--  * -1000 or lower: Blacklisted (x0.25 until positive) and a permanent scar
--  * idle weeks ("decay" lines, worked out when you come back): -100/week while
--    positive (not below 0), +50/week while negative (+25 Blacklisted), never above -20
--  * while this Kina is out of date ("frozen" lines) nothing is gained or lost
R.BLACKLIST, R.BREAK_REP = -1000, -99
local STATE_KEYS = { "maxEver", "lowEver", "recoverTo", "black", "everBlack", "jailUsed", "frozen", "negSecs", "posSecs", "lastT", "fell", "lastFall", "lastFarmT", "tourDone", "partner", "bonds", "goldU", "partnerName", "pchars", "track" }
-- 0.9.18 (Taylor): Partners. +10% XP and standing on farms and payments together, and
-- the bond grows +1% for every 5 qualifying farms together, up to +20% (Pair.lua)
R.PAIR_BASE, R.PAIR_STEP, R.PAIR_EVERY, R.PAIR_MAX = 0.10, 0.01, 5, 0.20
-- 0.9.19: partners are ACCOUNTS (their Kina ID), never characters. Bonds are kept per
-- Kina ID as "uid=12;uid=3", and the partner's characters as ";uid/name;" (strings, so
-- the rolled-up state's hash covers them)
-- (a bonds string from before 1.0.2b counts farms: 1 farm = 1.6 units)
local function bondV2(s)
  if type(s) ~= "string" or s == "" or s:sub(1, 3) == "v2;" then return s end
  local out = {}
  for n, v in s:gmatch("([^;=]+)=(%d+)") do out[#out + 1] = n .. "=" .. math.floor((tonumber(v) or 0) * 160) end
  return "v2;" .. table.concat(out, ";")
end
R._BondV2 = bondV2
local function bondGet(s, name)
  if type(s) ~= "string" or not name then return 0 end
  s = bondV2(s)
  for n, v in s:gmatch("([^;=]+)=(%d+)") do if n == name then return tonumber(v) or 0 end end
  return 0
end
local function bondSet(s, name, v)
  local out, done = {}, false
  for n, x in (bondV2(type(s) == "string" and s or "") or ""):gmatch("([^;=]+)=(%d+)") do
    if n == "v2" then n = nil end
    if n then
      if n == name then x = tostring(v); done = true end
      out[#out + 1] = n .. "=" .. x
    end
  end
  if not done then out[#out + 1] = name .. "=" .. tostring(v) end
  return "v2;" .. table.concat(out, ";")
end
local function charKey(name) return (type(name) == "string" and name:match("^%s*([^%s%-]+)") or ""):lower() end
function R.AddChar(s, uid, name)
  s = type(s) == "string" and s ~= "" and s or ";"
  local k = charKey(name)
  if k == "" or s:find(";" .. uid .. "/" .. k .. ";", 1, true) then return s end
  return s .. uid .. "/" .. k .. ";"
end
function R.HasChar(s, uid, name)
  local k = charKey(name)
  return type(s) == "string" and k ~= "" and s:find(";" .. uid .. "/" .. k .. ";", 1, true) ~= nil
end
-- 1.0.2b (Taylor, Nov 14): the bond grows from GOLD earned together, not farm counts.
-- Each farm with your partner adds "gold units": your share of the farm's gold divided by
-- what a player of that level usually makes in an hour, times 1 + 0.01 per minute of the
-- farm (15 minutes = 1.15x). About 20 hours of ordinary farming together fills it, on a
-- curve (quicker at the start). Level-scaled, so a level 20 pair needs far less gold than
-- a level 60 pair. Bonds are kept in hundredths of a unit ("v2;uid=n;...").
-- (The same gold units, for every farm, feed the future gold cosmetics track: st.goldU.)
R.EXPECT = { { 1, 500 }, { 10, 4000 }, { 20, 10000 }, { 30, 25000 }, { 40, 50000 }, { 50, 80000 }, { 60, 120000 } }
function R.ExpectedGPH(lvl)
  lvl = tonumber(lvl) or 1
  local E = R.EXPECT
  if lvl <= E[1][1] then return E[1][2] end
  for i = 2, #E do
    if lvl <= E[i][1] then
      local a, b = E[i - 1], E[i]
      return a[2] + (b[2] - a[2]) * (lvl - a[1]) / (b[1] - a[1])
    end
  end
  return E[#E][2]
end
function R.GoldUnits(copper, lvl) return math.max(0, copper or 0) / R.ExpectedGPH(lvl) end
R.BOND_FULL = 32        -- units: ~20 hours at a usual rate in ~1 hour farms (x1.6)
R.BOND_CURVE = 0.8
function R.BondFrac(cu) return math.min(1, ((cu or 0) / 100) / R.BOND_FULL) ^ R.BOND_CURVE end
-- 20 bond levels (Taylor, Nov 14): 4 tiers of 5, each level +0.5% (+10.5% ... +20%)
function R.BondLevel(cu) return math.max(0, math.min(20, math.floor(R.BondFrac(cu) * 20 + 1e-9))) end
function R.PairBonus(cu) return R.PAIR_BASE + 0.005 * R.BondLevel(cu) end
-- 2.1.12: the bond units for a bonus (the smallest bond that gives it)
function R.BondForBonus(pct)
  local lvl = math.max(0, math.min(20, math.floor(((pct or 0) / 100 - R.PAIR_BASE) / 0.005 + 0.5)))
  if lvl == 0 then return 0 end
  local frac = lvl / 20
  return math.ceil(R.BOND_FULL * 100 * frac ^ (1 / R.BOND_CURVE)) + 1
end
function R.BondTier(cu) return math.max(1, math.ceil(R.BondLevel(cu) / 5)) end
function R.BondGems(cu) local l = R.BondLevel(cu); if l == 0 then return 0 end; return l - (R.BondTier(cu) - 1) * 5 end
R.BOND_TIERS = { "Uncommon", "Rare", "Epic", "Legendary" }
R.BOND_COLORS = { "|cff1eff00", "|cff0070dd", "|cffa335ee", "|cffff8000" }
function R.BondText(cu)
  local l = R.BondLevel(cu)
  if l == 0 then return "new bond" end
  return R.BOND_COLORS[R.BondTier(cu)] .. R.BOND_TIERS[R.BondTier(cu)] .. " " .. R.BondGems(cu) .. "|r"
end
-- one farm's gold units (x100) from its farmend line: your share of the group's gold, at
-- the group's highest level, times the minutes multiplier (older lines: 1.6 units)
function R.FarmBondCU(f)
  local secs, net, n = tonumber(f[7]) or 0, tonumber(f[13]), tonumber(f[14])
  local lvl = math.max(tonumber(f[12]) or 0, tonumber(f[11]) or 0)
  if not net or not n or lvl < 1 then return 160 end
  local u = R.GoldUnits(net / math.max(1, n), lvl) * (1 + 0.01 * secs / 60)
  return math.floor(u * 100 + 0.5)
end
R.TOUR_XP, R.TOUR_REP = 50, 20 -- 0.9.2 (Taylor): finishing the welcome tour, once
R.STATE_KEYS = STATE_KEYS
function R.Mult(st)
  if (st.rep or 0) < 0 then return st.black and 0.25 or 0.5 end
  if st.recoverTo and (st.rep or 0) < st.recoverTo then return 3 end
  return 1
end
function R.Replay(lines, st, gains)
  st = st or { xp = 0, share = true, cap = {} }
  st.cap = st.cap or {}
  st.rep = st.rep or 0
  st.maxEver = st.maxEver or math.max(0, st.rep); st.lowEver = st.lowEver or math.min(0, st.rep)
  st.negSecs, st.posSecs = st.negSecs or 0, st.posSecs or 0
  st.badTimes = st.badTimes or {}
  local function capped(_, _, want) return want end -- (1.5.4: no caps)
  local function after(t)
    if st.rep > st.maxEver then st.maxEver = st.rep end
    if st.rep < st.lowEver then st.lowEver = st.rep end
    if st.rep < 0 then st.rep = 0 end -- 2.0: never below zero
    st.black = nil; st.everBlack = nil
    if st.recoverTo and st.rep >= st.recoverTo then st.recoverTo = nil end
  end
  local function fell(before, t)
    if before >= 0 and st.rep < 0 then
      st.fell = (st.fell or 0) + 1; st.lastFall = t
      st.recoverTo = math.max(st.recoverTo or 0, st.maxEver)
    end
  end
  local lapsedRefs = {}
  -- 2.1.10: gains while out of date are held, and added when the "frozen off" line comes
  local held = { rep = 0, xp = 0 }
  local function gainRep(x, t)
    if st.track or x <= 0 then return 0 end
    if st.frozen then held.rep = held.rep + math.floor(x * R.Mult(st) + 0.5); return 0 end
    local g = math.floor(x * R.Mult(st) + 0.5)
    st.rep = st.rep + g; after(t); return g
  end
  local function loseRep(x, t)
    if st.frozen then return 0 end
    local before = st.rep
    st.rep = st.rep - x; after(t); fell(before, t); return -x
  end
  local function gainXP(x)
    if st.track or not st.share or x <= 0 then return 0 end
    if st.frozen then held.xp = held.xp + math.floor(x * R.Mult(st) + 0.5); return 0 end
    local g = math.floor(x * R.Mult(st) + 0.5)
    st.xp = st.xp + g; return g
  end
  for _, line in ipairs(lines) do
    local f = fields(line.e)
    local t, kind = tonumber(f[1]) or 0, f[2]
    if st.lastT and t > st.lastT then
      if st.rep < 0 then st.negSecs = st.negSecs + (t - st.lastT) elseif st.rep > 0 then st.posSecs = st.posSecs + (t - st.lastT) end
    end
    if not st.lastT or t > st.lastT then st.lastT = t end
    if kind == "share" then st.share = (f[3] ~= "off")
    elseif kind == "track" then
      -- 0.9.20: tracker only: no Kina XP or standing gained (losses still count)
      st.track = (f[3] == "on") or nil
    elseif kind == "partner" then
      -- partner|on|uid|Name, partner|off|uid (0.9.18's name-only lines don't count)
      local uid = f[4] and #f[4] == 12 and f[4]:match("^%x+$")
      if f[3] == "on" and uid then
        st.partner = uid
        if f[5] and f[5] ~= "" then st.partnerName = f[5]; st.pchars = R.AddChar(st.pchars, uid, f[5]) end
      elseif f[3] == "off" and uid and st.partner == uid then st.partner, st.partnerName = nil, nil end
    elseif kind == "bondset" then
      -- 2.1.12 (Taylor: "set my scarlet bond back up to 14%"): bondset|uid|units, written by
      -- the developer's repair (a bond filed under the wrong account when partners switched)
      local uid = f[3] and #f[3] == 12 and f[3]:match("^%x+$")
      local v = tonumber(f[4] or "")
      if uid and v and v >= 0 then st.bonds = bondSet(st.bonds, uid, math.floor(v)) end
    elseif kind == "pairchar" then
      -- another character of a partner's account: pairchar|uid|Name
      local uid = f[3] and #f[3] == 12 and f[3]:match("^%x+$")
      if uid and f[4] and f[4] ~= "" then
        st.pchars = R.AddChar(st.pchars, uid, f[4])
        if st.partner == uid then st.partnerName = f[4] end
      end
    elseif kind == "frozen" then
      st.frozen = (f[3] == "on") or nil
      if not st.frozen and (held.rep > 0 or held.xp > 0) then
        st.rep = st.rep + held.rep; st.xp = st.xp + held.xp; held.rep, held.xp = 0, 0
      end
    elseif kind == "jail" then
      -- the one-time pardon: back to 1, x3 until the best ever
      if not st.jailUsed and st.rep < 0 then
        st.jailUsed = true; st.rep = 1; st.black = nil
        st.recoverTo = math.max(st.recoverTo or 0, st.maxEver); after(t)
        if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "jail", rep = 1 } end
      end
    elseif kind == "tour" then
      -- 0.9.2: the welcome tour finished, the first time only
      if not st.tourDone then
        st.tourDone = true
        local gx, gr = gainXP(R.TOUR_XP), gainRep(R.TOUR_REP, t)
        if gains then gains[#gains + 1] = { t = t, xp = gx, want = R.TOUR_XP, kind = "tour", rep = gr } end
      end
    elseif kind == "carry" then
      -- 0.9.1 (security): this account's Kina file was wiped, but this character
      -- remembered a negative standing (KinaMark): it carries over, never improves
      local v = tonumber(f[3]) or 0
      if v < (st.rep or 0) then st.rep = v end
      after(t)
    elseif kind == "decay" then
      local amt = tonumber(f[3]) or 0
      if not st.frozen and amt ~= 0 then
        local before = st.rep
        if amt < 0 then st.rep = math.max(0, st.rep + amt) else st.rep = math.min(-20, st.rep + amt) end
        if before < 0 and st.rep < before then st.rep = before end
        after(t)
        if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "decay", rep = st.rep - before } end
      end
    elseif kind == "confirmed" and f[9] == "nx" then
      if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = (tonumber(f[7]) or 0) >= 1 and "pay" or "receipt", who = f[4] or "?",
        paidOff = tonumber(f[7]) or 0, cameIn = tonumber(f[8]) or 0, via = f[3], noProg = true } end
    elseif kind == "confirmed" then
      local who, paidOff, cameIn = f[4] or "?", tonumber(f[7]) or 0, tonumber(f[8]) or 0
      local want = 0
      if f[10] and f[10] ~= "" then want = (tonumber(f[10]) or 0) + (tonumber(f[11]) or 0)
      else
        if paidOff >= 1 then want = math.min(PAY_MAX, PAY_BASE + math.floor(paidOff / 10000) * PAY_PER_GOLD) end
        if cameIn >= 1 then want = want + RECV_XP end
      end
      local rp = 0
      if f[12] and f[12] ~= "" then rp = tonumber(f[12]) or 0
      elseif paidOff >= 1 then rp = R.PayRep(paidOff) end
      -- (only lines from before standing was logged; 0.9.1: a logged 0 stays 0, so many
      -- 1-copper part payments can't each earn a full payment's standing)
      if (not f[12] or f[12] == "") and rp <= 0 and paidOff < 1 and cameIn >= 1 then rp = R.PayRep(cameIn) end
      -- 0.9.18: a payment between partners (0.9.19: any character on their account)
      if st.partner and R.HasChar(st.pchars, st.partner, who) then
        local pb = R.PairBonus(bondGet(st.bonds, st.partner))
        want = math.floor(want * (1 + pb) + 0.5); rp = math.floor(rp * (1 + pb) + 0.5)
      end
      local got = gainXP(want)
      local gr = gainRep(rp, t)
      if want > 0 and gains then gains[#gains + 1] = { t = t, xp = got, want = want, kind = paidOff >= 1 and "pay" or "receipt", who = who, rep = gr,
        paidOff = paidOff, cameIn = cameIn, via = f[3], gave = tonumber(f[5]) or 0, got = tonumber(f[6]) or 0, paused = not st.share or nil } end
    elseif kind == "forgive" and f[3] == "got" and (lapsedRefs[f[6] or ""] or 0) > 0 then
      -- 1.0.2b (Taylor): a debt that "lapsed" but was forgiven (or cleared by a dispute)
      -- gives back the standing the lapse took
      lapsedRefs[f[6]] = lapsedRefs[f[6]] - 1
      if not st.frozen then st.rep = st.rep + math.abs(R.LAPSE_REP); after(t) end
      if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "unlapsed", who = f[4] or "?", rep = math.abs(R.LAPSE_REP) } end
    elseif kind == "forgive" and f[3] == "gave" then
      local got = gainXP(R.FORGIVE_XP)
      if gains and got > 0 then gains[#gains + 1] = { t = t, xp = got, want = R.FORGIVE_XP, kind = "forgive", who = f[4] or "?" } end
    elseif kind == "extend" and f[3] == "gave" then
      local got = gainXP(R.EXTEND_XP)
      if gains and got > 0 then gains[#gains + 1] = { t = t, xp = got, want = R.EXTEND_XP, kind = "extend", who = f[4] or "?" } end
    elseif kind == "vouch" and f[3] == "got" then
      local k = tonumber(f[5]) or 1
      local rp
      if k > 4 then
        -- 2.0 (Taylor: "no penalty on negative commendations"): a thumbs down costs nothing;
        -- it only shows on the profile
        rp = 0
        if false then
          local before = st.rep
          -- the thumbs-down breakpoint (positive standing only)
          local keep = {}
          for _, bt in ipairs(st.badTimes) do if t - bt < 7 * DAY then keep[#keep + 1] = bt end end
          keep[#keep + 1] = t; st.badTimes = keep
          local n48 = 0
          for _, bt in ipairs(keep) do if t - bt < 2 * DAY then n48 = n48 + 1 end end
          if before > 0 and (n48 >= 10 or #keep >= 15) and st.rep > R.BREAK_REP then
            st.rep = R.BREAK_REP; after(t); fell(before, t); rp = st.rep - before
            if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "breakpoint", rep = rp } end
          end
        end
      else
        rp = gainRep(math.max(0, tonumber(f[7]) or 10), t)
      end
      if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "vouched", who = f[4] or "?", rep = rp, vk = k } end
    elseif kind == "vouch" and f[3] == "gave" and (tonumber(f[5]) or 1) > 4 then
      -- giving a bad commendation earns nothing
    elseif kind == "vouch" and f[3] == "gave" then
      local got = gainXP(5)
      if gains and got > 0 then gains[#gains + 1] = { t = t, xp = got, want = 5, kind = "vouchgave", who = f[4] or "?" } end
    elseif kind == "refused" then
      local hit = (st.lastRefused and t - st.lastRefused < 30 * DAY) and 100 or 50
      st.lastRefused = t
      local r = loseRep(hit, t)
      if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "refused", who = f[3] or "?", rep = r } end
    elseif kind == "lapsed" then
      lapsedRefs[f[5] or ""] = (lapsedRefs[f[5] or ""] or 0) + 1
      local r = loseRep(-R.LAPSE_REP, t)
      if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "lapsed", who = f[3] or "?", rep = r } end
    elseif kind == "farmend" then
      local sid, secs, mates = f[4] or "", tonumber(f[7]) or 0, tonumber(f[10]) or 0
      -- 1.0.2b: lifetime gold units (the coming gold cosmetics track): every finished farm
      if secs >= FARM_MIN_SECS then st.goldU = (st.goldU or 0) + R.FarmBondCU(f) end
      st.lastFarmT = t
      local why = R.Unqualified(f)
      if why then
        if sid ~= "" then st.noProg = st.noProg or {}; st.noProg[sid] = true end
        if gains and sid ~= "" and mates >= 1 then
          gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "short", why = why, sid = sid, label = f[3], secs = secs }
        end
      elseif sid ~= "" and mates >= 1 and secs >= FARM_MIN_SECS then
        local want = math.floor(secs / 60)
        local repW, pb = R.FARM_REP, nil
        -- 0.9.18: your partner was in this farm when it ended
        if f[15] == "p" and st.partner then
          local bond = bondGet(st.bonds, st.partner)
          pb = R.PairBonus(bond)
          want = math.floor(want * (1 + pb) + 0.5); repW = math.floor(repW * (1 + pb) + 0.5)
          st.bonds = bondSet(st.bonds, st.partner, bond + R.FarmBondCU(f))
        end
        local got = gainXP(want)
        gainRep(repW, t)
        if gains then gains[#gains + 1] = { t = t, xp = got, want = want, kind = "farm", sid = sid, label = f[3], secs = secs, paused = not st.share or nil, pair = pb } end
      elseif sid ~= "" and mates >= 1 then
        st.shortFarm = st.shortFarm or {}; st.shortFarm[sid] = f[3] or true
        if gains then gains[#gains + 1] = { t = t, xp = 0, want = 0, kind = "short", sid = sid, label = f[3], secs = secs } end
      end
    elseif kind == "farmfix" then
      -- 0.9.5: a shared farm that stopped itself early by mistake (0.9.4 and older), its
      -- real length worked out from its log: it counts as the farm it really was
      local sid, secs = f[3] or "", tonumber(f[4]) or 0
      if st.shortFarm and st.shortFarm[sid] and secs >= FARM_MIN_SECS then
        local label = st.shortFarm[sid]
        st.shortFarm[sid] = nil
        local want = math.floor(secs / 60)
        local got = gainXP(want)
        gainRep(R.FARM_REP, t)
        if gains then gains[#gains + 1] = { t = t, xp = got, want = want, kind = "farm", sid = sid, label = type(label) == "string" and label or "farm", secs = secs } end
      end
    end
  end
  st.cap = {}
  return st
end

-- 1.0.10: the gold a farm needs for Kina progression, in copper.
-- base(L) = 20 ^ ((L - 10) / 50) gold for the highest level L in the group (L10 1g, L30 3g30s,
-- L60 20g), times (1 + 0.5 x (players - 1)), counting players who don't run Kina.
function R.FarmNeeds(maxLvl, players)
  local L = math.max(10, tonumber(maxLvl) or 10)
  local base = 10000 * 20 ^ ((L - 10) / 50)
  return math.floor(base * (1 + 0.5 * (math.max(1, tonumber(players) or 1) - 1)) + 0.5)
end
-- why a finished farm gives no progression ("under10", "gold"), or nil. Farms logged
-- before 1.0.10 (no level fields) keep the old rule.
function R.Unqualified(f)
  local minL, maxL, net, players = tonumber(f[11]), tonumber(f[12]), tonumber(f[13]), tonumber(f[14])
  if not minL then return nil end
  if minL > 0 and minL < (C.PROG_MIN_LEVEL or 10) then return "under10" end
  -- (1.1.1: the gold target is gone, Taylor's call after the first long farm; 15 minutes is the rule)
  return nil
end

-- every XP gain still in the log (older ones were rolled up), oldest first
function R.History()
  local log = C.db and C.db.log
  local gains = {}
  if not log then return gains end
  local st = { xp = 0, share = true, cap = {} }
  if log.repState then
    st.xp, st.share, st.rep = log.repState.xp or 0, log.repState.share ~= false, log.repState.rep or 0
    for _, k in ipairs(R.STATE_KEYS) do st[k] = log.repState[k] end
    st.lastRefused = log.repState.lastRefused
    if log.repState.badTimes then st.badTimes = {}; for i, v in ipairs(log.repState.badTimes) do st.badTimes[i] = v end end
  end
  R.Replay(log.lines or {}, st, gains)
  return gains, log.repState and log.repState.xp or 0
end
-- 1.4.5: XP per hour of farming, honestly: every XP gained in the last `days` days
-- (farms, payments, forgiving...) divided by the hours of shared farming in those days.
-- (The old figure divided ALL XP ever by all hours, and a long farm's XP caps at 120.)
function R.XPPerHour(days)
  local gains = R.History()
  local since = C.Now() - (days or 7) * DAY
  local xp, secs = 0, 0
  for _, g in ipairs(gains) do
    if g.t >= since then
      xp = xp + (g.xp or 0)
      if (g.kind == "farm" or g.kind == "short") and g.secs then secs = secs + g.secs end
    end
  end
  if secs < 600 then return nil end
  return math.floor(xp * 3600 / secs)
end
-- XP a payment of this size would give (before the daily cap per partner)
function R.PayXP(copper)
  if not copper or copper < 1 then return 0 end
  return math.min(PAY_MAX, PAY_BASE + math.floor(copper / 10000) * PAY_PER_GOLD)
end
R.RECV_XP, R.FARM_MIN_SECS, R.FARM_MAX = RECV_XP, FARM_MIN_SECS, FARM_MAX

-- Your reputation now: { xp, level, title, next, share, ok }
-- 0.9.1: worked out at most every 30 s, or when the log changes (it replays the whole
-- log, which grows for months)
local mineCache, mineKey, mineAt
function R.Invalidate() mineCache = nil end
function R.Mine()
  local log = C.db and C.db.log
  if log then
    local last = log.lines and log.lines[#log.lines]
    local key = tostring(log.lines and #log.lines or 0) .. (last and last.h or "") .. tostring(log.base) .. tostring(log.repHash) .. tostring(log.repState)
    local now = GetTime and GetTime() or C.Now()
    if mineCache and mineKey == key and now - (mineAt or 0) < 30 then return mineCache end
    local m = R.MineNow()
    mineCache, mineKey, mineAt = m, key, now
    return m
  end
  return R.MineNow()
end
function R.MineNow()
  local log = C.db and C.db.log
  if not log then return { xp = 0, level = 1, title = "", next = R.XPFor(2), share = C.ShareData(), ok = true } end
  local ok = C.EventLog and C.EventLog.Verify() or false
  local st = { xp = 0, share = true, cap = {} }
  if log.repState then
    st.xp, st.share, st.rep = log.repState.xp or 0, log.repState.share ~= false, log.repState.rep or 0
    for _, k in ipairs(R.STATE_KEYS) do st[k] = log.repState[k] end
    st.lastRefused = log.repState.lastRefused
    if log.repState.badTimes then st.badTimes = {}; for i, v in ipairs(log.repState.badTimes) do st.badTimes[i] = v end end
  end
  st = R.Replay(log.lines or {}, st)
  local xp = ok and st.xp or 0
  local lv = R.LevelOf(xp)
  -- 0.9.1 (security): a damaged or edited log shows 0, or the last standing a good log
  -- had if that was lower (editing a bad record no longer wipes it clean)
  local mark = C.db.mark
  local rp = ok and (st.rep or 0) or math.min(0, tonumber(mark and mark.rep) or 0)
  if ok then
    C.db.mark = { rep = rp, t = C.Now() }
    if type(KinaMark) ~= "table" then KinaMark = {} end
    KinaMark.rep, KinaMark.black, KinaMark.t = rp, nil, C.Now()
  end
  local sname, sat, snext, snextName = R.StandingOf(rp)
  -- 1.5.4: the record numbers (time counted up to now)
  local neg, pos = st.negSecs or 0, st.posSecs or 0
  if st.lastT and C.Now() > st.lastT then
    if (st.rep or 0) < 0 then neg = neg + (C.Now() - st.lastT) elseif (st.rep or 0) > 0 then pos = pos + (C.Now() - st.lastT) end
  end
  local n48, n7 = 0, 0
  for _, bt in ipairs(st.badTimes or {}) do
    if C.Now() - bt < 7 * DAY then n7 = n7 + 1 end
    if C.Now() - bt < 2 * DAY then n48 = n48 + 1 end
  end
  return { xp = xp, level = lv, title = "", next = R.XPFor(math.min(R.MAX_LEVEL, lv + 1)),
    rep = rp, standing = sname, standingAt = sat, standingNext = snext, standingNextName = snextName,
    share = C.ShareData(), ok = ok,
    best = st.maxEver or math.max(0, rp), lowest = st.lowEver or math.min(0, rp), negDays = neg / DAY, posDays = pos / DAY,
    black = nil, everBlack = nil, jailUsed = st.jailUsed, mult = R.Mult(st), recoverTo = st.recoverTo,
    lastFarmT = st.lastFarmT, fell = st.fell or 0, frozen = st.frozen, bad48 = n48, bad7 = n7,
    partner = st.partner, partnerName = st.partnerName, pchars = st.pchars, bondFarms = st.partner and bondGet(st.bonds, st.partner) or 0, goldU = st.goldU or 0,
    pairBonus = st.partner and R.PairBonus(bondGet(st.bonds, st.partner)) or 0, bonds = st.bonds }
end

-- what Kina tells other Kina users (in its hello): level, or -1 if the log is damaged
function R.Announce()
  local m = R.Mine()
  return m.ok and m.level or -1
end

-- for the widget and Settings
function C.RepLine()
  local m = R.Mine()
  if not m.ok then return "|cffff8040Rep -|r" end
  return "|cffffc54aLv " .. R.Roman(m.level) .. "|r"
end
function C.RepDetail()
  local m = R.Mine()
  local out = {}
  if not m.ok then
    out[1] = "|cffff8040Your Kina log doesn't check out (the saved file was changed), so your Renown counts as 0.|r"
    return out
  end
  if m.level >= R.MAX_LEVEL then out[1] = string.format("Kina level %s: %d XP (top level).", R.Roman(m.level), m.xp)
  else out[1] = string.format("Kina level %s: %d / %d XP to level %s.", R.Roman(m.level), m.xp, m.next, R.Roman(m.level + 1)) end
  out[2] = "Earn it by paying what you owe and farming with Kina users (15+ min)."
  out[3] = "Unverified until the Kina server checks both players' logs."
  if not m.share then out[4] = "|cffff8040Paused: turn data sharing on to keep earning.|r" end
  return out
end

-- another Kina user's reputation, as their Kina announced it (nil if unknown)
function R.Of(name)
  local S = C.Share and C.Share.DB and C.Share.DB()
  if not (S and S.authors and name) then return nil end
  local want = C.FirstName and C.FirstName(name) or name
  local best
  for _, a in pairs(S.authors) do
    if a.rep and a.name and (C.FirstName and C.FirstName(a.name) or a.name) == want then
      if not best or (a.seen or 0) > (best.seen or 0) then best = a end
    end
  end
  return best and best.rep
end

-- player tooltips: "Kina rep 7 (unverified)" for Kina users
-- 1.2.8: in combat the game hands tooltips "secret" unit values that addons may not
-- touch (UnitIsPlayer on one raised an error every tooltip, 264 times). Skip those, and
-- keep the "already added" mark in Kina's own table instead of on Blizzard's tooltip.
local added = setmetatable({}, { __mode = "k" })
local function onUnitSafe(tip)
  if tip ~= GameTooltip or not tip.GetUnit or added[tip] then return end
  local _, unit = tip:GetUnit()
  if unit == nil then return end
  if issecretvalue and issecretvalue(unit) then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if not (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  added[tip] = true
  local name = UnitName(unit)
  local lv
  if UnitIsUnit and UnitIsUnit(unit, "player") then lv = R.Announce() else
    local r = R.Of(name); lv = r and r.lv
  end
  if not lv then return end
  if lv < 0 then tip:AddLine("Kina: level unavailable", 0.6, 0.6, 0.6)
  else tip:AddLine(string.format("Kina %s |cff888888(unverified)|r", R.Roman(lv)), 0.31, 0.76, 0.97) end
  tip:Show()
end
local function onUnit(tip) pcall(onUnitSafe, tip) end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onUnit)
elseif GameTooltip and GameTooltip.HasScript and GameTooltip:HasScript("OnTooltipSetUnit") then
  GameTooltip:HookScript("OnTooltipSetUnit", onUnit)
end
if GameTooltip and GameTooltip.HookScript then
  GameTooltip:HookScript("OnTooltipCleared", function(self) added[self] = nil end)
end

-- level-up message
local lastLevel
C.On("PLAYER_LOGIN", function() lastLevel = R.Mine().level end)
function R.Check()
  local m = R.Mine()
  if lastLevel and m.ok and m.level > lastLevel then
    C.Print("|cffffc54aKina level " .. R.Roman(m.level) .. "!|r")
    if C.PlayCue then pcall(C.PlayCue, "start") end
  end
  lastLevel = m.level
end

-- first login: say plainly what is collected and offer the switch right there
C.On("PLAYER_LOGIN", function()
  if C.settings.dataNoticeSeen or not C.Dialogs then return end
  C.Dialogs.KINA_DATA_NOTICE = C.Dialogs.KINA_DATA_NOTICE or {
    text = "Welcome to Kina!\n\nKina collects which mobs drop what and the auction prices you see, and shares them with other Kina users to build the farm and price features of a future version. Nothing about you, your chat or other players is collected.\n\nYour Kina level only grows while sharing is on. You can change this any time in Settings.",
    button1 = "Keep sharing", button2 = "Turn it off", timeout = 0, whileDead = true, hideOnEscape = false,
    OnAccept = function() C.settings.dataNoticeSeen = C.Now() end,
    OnCancel = function(_, _, reason)
      if reason == "clicked" then C.settings.dataNoticeSeen = C.Now(); C.SetShareData(false) end
    end }
  C.After(8, function() pcall(C.ShowDataNotice) end)
end)
-- shown after the tour when the tour is running (Tour.lua calls it when it ends)
function C.ShowDataNotice()
  if C.settings.dataNoticeSeen or not (C.Dialogs and C.Dialogs.KINA_DATA_NOTICE) then return end
  if C.Tour and C.Tour.active then return end
  if C.ShowPopup then C.ShowPopup("KINA_DATA_NOTICE") else C.ShowPopup("KINA_DATA_NOTICE") end
end

-- 0.9.18: the bond (farms together) with someone's account, partner or not
-- (0.9.19: by Kina ID; a character name is looked up to its account)
function R.BondOf(nameOrUid)
  local m = R.Mine and R.Mine()
  if not m or type(nameOrUid) ~= "string" then return 0 end
  local uid = nameOrUid:match("^%x+$") and #nameOrUid == 12 and nameOrUid or (C.Share and C.Share.UIDOf and C.Share.UIDOf(nameOrUid))
  return uid and bondGet(m.bonds, uid) or 0
end
