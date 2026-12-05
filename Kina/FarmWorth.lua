-- Kina 2.1.14: what a farm is really worth an hour (Taylor, Dec 4: "How does hot mobs define
-- your pace ... Kina farms also needs to be smart enough to factor in gathering professions
-- such as skinning, disenchanting, mining and herb nodes in the area ... Build the smarter
-- tools we discussed").
--
-- PACE, per mob. Forever blocks the combat log, so Kina can't time a fight. It times kills
-- instead: when you kill a mob within 2 minutes of your last kill, the time since that kill
-- is what this kill cost you (the fight, the run to the next one, eating). Summed per mob,
-- that's your real kills an hour on it. For a mob you haven't farmed:
--   1. other Kina players' measured pace on it (shared on the network, PC notes)
--   2. your pace on mobs like it: the same level gap to you, elite or not
--   3. a typical 50 an hour, slower for elites and mobs above you
-- then capped by what its camp can respawn (spawn points x 12 an hour), and shared with any
-- other Kina players farming it right now.
--
-- WORTH an hour = mob value x pace (drops, coin, skins when Skinning is on)
--               + greens and better you've seen it drop, at the better of AH and disenchant
--               + nearby herb and ore spawn points you can gather x what a gather is worth
-- Every part says whether it's measured or estimated.
local _, C = ...
local FW = {}
C.FarmWorth = FW

FW.GAP = 120            -- a kill more than 2 minutes after the last isn't farming pace
FW.MIN_OWN = 20         -- kills on a mob before your own pace counts
FW.MIN_OWN_SECS = 600
FW.MIN_NET = 30
FW.TYPICAL = 50
FW.RESPAWN_PER_HOUR = 12
FW.NODE_RADIUS = 7      -- map percent around the camp
FW.NODES_PER_SPAWN = 0.35 -- gathers an hour per spawn point nearby (spawn points share nodes; most sit empty)
FW.NODES_MAX = 24
FW.GATHER_SECS = 8      -- what a gather costs you in kills
FW.MARKET_SHARE = 0.5   -- 2.2.3: of an item's sales an hour, the share you can count on getting

local function db()
  local d = C.db
  d.pace = type(d.pace) == "table" and d.pace or {}
  d.paceBy = type(d.paceBy) == "table" and d.paceBy or {}
  d.netPace = type(d.netPace) == "table" and d.netPace or {}
  return d
end

------------------------------------------------------------------ measuring
local lastKill
local function bucket(lvl, elite)
  local me = (UnitLevel and UnitLevel("player")) or 1
  local gap = math.max(-10, math.min(5, (lvl or me) - me))
  return gap .. (elite and "e" or "")
end
local function mobFacts(npc)
  local H = C.Hot
  local r = H and H.Info and H.Info(npc)
  if r then return r.lvl, r.elite end
  local s = C.db.hotSeen and C.db.hotSeen[npc]
  if s then return s.lvl, s.elite end
  local rec = C.LootRecord and C.LootRecord(npc)
  if rec then return rec.lvl, rec.elite end
  return nil, nil
end
function FW.NoteKill(npc, now)
  if not npc then return end
  now = now or (GetTime and GetTime()) or 0
  local prev = lastKill
  lastKill = now
  pcall(FW.SayHere, npc, now)
  if not prev then return end
  local dt = now - prev
  if dt <= 0 or dt > FW.GAP then return end
  local d = db()
  local p = d.pace[npc] or { k = 0, s = 0 }
  p.k, p.s, p.t = p.k + 1, p.s + dt, C.Now()
  d.pace[npc] = p
  local lvl, elite = mobFacts(npc)
  if lvl then
    local b = bucket(lvl, elite)
    local q = d.paceBy[b] or { k = 0, s = 0 }
    q.k, q.s = q.k + 1, q.s + dt
    d.paceBy[b] = q
  end
end
function FW.ResetClock() lastKill = nil end

------------------------------------------------------------------ pace
-- kills an hour on this mob: kph, how ("measured" | "network" | "like mobs" | "typical"), detail
function FW.Pace(npc, lvl, elite)
  local d = db()
  local own = d.pace[npc]
  if own and own.k >= FW.MIN_OWN and own.s >= FW.MIN_OWN_SECS then
    return own.k / (own.s / 3600), "measured", string.format("your %d kills", own.k)
  end
  local net = d.netPace[npc]
  if net and (net.k or 0) >= FW.MIN_NET and (net.s or 0) > 0 then
    return net.k / (net.s / 3600), "network", string.format("%d kills by other Kina players", net.k)
  end
  if not lvl then lvl, elite = mobFacts(npc) end
  if lvl then
    local q = d.paceBy[bucket(lvl, elite)]
    if q and q.k >= 30 and q.s > 0 then
      return q.k / (q.s / 3600), "like mobs", "your pace on mobs like it"
    end
  end
  local me = (UnitLevel and UnitLevel("player")) or 1
  local kph = FW.TYPICAL
  if elite then kph = kph * 0.4 end
  local gap = (lvl or me) - me
  if gap > 2 then kph = kph * (0.8 ^ (gap - 2)) elseif gap < -5 then kph = kph * 1.25 end
  return kph, "typical", "a typical pace"
end

-- 2.1.14 (Taylor, Dec 4: "does the other Kina here actually work? Reliably?"): it didn't. It
-- counted loot records relayed on the network in the last 2 hours, and a relay of an old record
-- carried the time it was passed on, so anyone online who'd ever farmed a mob looked "there".
-- Now a Kina farming a mob says so: HN|npc|map, at its first kill and every 5 minutes while it
-- keeps killing it. A Kina counts as there for 12 minutes after its last note.
-- (Taylor, Dec 4: "I'd rather have that [channel] open for faster AH scans and mob data": one
-- 15-byte note per farming player every 10 minutes, at the lowest priority, so it waits behind
-- everything else; a Kina counts as there for 25 minutes after its last note)
FW.HERE_EVERY, FW.HERE_FOR = 600, 1500
local hereSent = {}     -- [npc] = GetTime() of our last HN
local hereNow = {}      -- [sender lower] = { npc, map, t (C.Now()), who }
function FW.SayHere(npc, t)
  local N = C.Net
  if not (npc and N and N.BroadcastBulk and N.Enabled and N.Enabled()) then return false end
  t = t or (GetTime and GetTime()) or 0
  if hereSent[npc] and t - hereSent[npc] < FW.HERE_EVERY then return false end
  hereSent[npc] = t
  local map = (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")) or 0
  N.BroadcastBulk(string.format("HN|%d|%d", npc, map))
  return true
end
local function onHN(from, f)
  local npc, map = tonumber(f[2] or ""), tonumber(f[3] or "")
  if not npc then return end
  local me = UnitName and UnitName("player")
  if me and tostring(from):match("^[^%-]+") == me then return end
  hereNow[tostring(from):lower()] = { npc = npc, map = map, t = C.Now(), who = tostring(from):match("^[^%-]+") }
end
-- who's farming it now: { {who, map, ago}, ... }  (also for Kina LFG)
function FW.Here(npc)
  local out, now = {}, C.Now()
  for k, e in pairs(hereNow) do
    if now - e.t > FW.HERE_FOR then hereNow[k] = nil
    elseif not npc or e.npc == npc then out[#out + 1] = { who = e.who, npc = e.npc, map = e.map, ago = now - e.t } end
  end
  table.sort(out, function(a, b) return a.ago < b.ago end)
  return out
end
function FW.Others(npc) return #FW.Here(npc) end

-- your pace with the camp's limits: how many spawn there, and who else is there
function FW.Capped(npc, kph)
  local H = C.Hot
  local spot = H and H.Spot and H.Spot(npc)
  local cap, notes = nil, {}
  local spawns = spot and (spot.inCamp or spot.total)
  if spawns and spawns > 0 then
    cap = spawns * FW.RESPAWN_PER_HOUR
    if kph > cap then kph = cap; notes[#notes + 1] = string.format("capped by %d spawns", spawns) end
  end
  local others = FW.Others(npc)
  if others > 0 then
    kph = kph / (1 + 0.5 * others)
    notes[#notes + 1] = string.format("%d other Kina player%s there", others, others == 1 and "" or "s")
  end
  return kph, notes, spot
end

------------------------------------------------------------------ gathering near the camp
local function profFor(item)
  local G = C.Gather
  for oid, node in pairs(G and G.NODES or {}) do
    if node[4] == item and not node[1]:find("^Ooze") then return node[2], node[3], oid end
  end
end
-- nearby spawn points you can gather: { {item, n, prof, oid}, ... }, area
-- (2.1.14: every spawn point ships in NodeDensity.lua; also FW.PointsOf for maps and routes)
function FW.NodesNear(spot)
  local pts = C.Data and C.Data.nodePoints
  if not (pts and spot and spot.map and spot.x) then return nil end
  local area = C.Data.nodeGridMap and C.Data.nodeGridMap[spot.map]
  local z = area and pts[area]
  if not z then return nil end
  local cx, cy = spot.x * 1000, spot.y * 1000 -- (points are in tenths of a map percent)
  local out = {}
  for key, s in pairs(z) do
    local item = math.abs(key)
    local prof, skill, oid = profFor(item)
    local mine = prof and C.char and C.char.prof and tonumber(C.char.prof[prof])
    if mine and mine >= (key < 0 and 275 or skill or 999) then
      local n, r = 0, FW.NODE_RADIUS * 10
      for x, y in s:gmatch("(%d+),(%d+)") do
        local dx, dy = tonumber(x) - cx, tonumber(y) - cy
        if dx * dx + dy * dy <= r * r then n = n + 1 end
      end
      if n > 0 then out[#out + 1] = { item = item, n = n, prof = prof, oid = oid } end
    end
  end
  return out, area
end
local function gatherValue(oid)
  local G, H = C.Gather, C.Hot
  if not (G and H and oid) then return 0, "est." end
  local y, how = G.Yield(oid)
  local v = 0
  for id, per in pairs(y or {}) do v = v + per * (H.ItemValue(id) or 0) end
  return v, how
end

------------------------------------------------------------------ greens
local function greensPerKill(npc)
  local rec = C.LootRecord and C.LootRecord(npc)
  local kills = rec and math.max(rec.kills or 0, rec.looted or 0) or 0
  if kills < 30 or not rec.items then return 0, kills end
  local listed = {}
  local H = C.Hot
  local r = H and H.Info and H.Info(npc)
  for _, d in ipairs(r and r.det or {}) do if type(d) == "table" and d.id then listed[d.id] = true end end
  local v = 0
  for id, n in pairs(rec.items) do
    local it = C.Item and C.Item(id)
    if it and (it.q or 0) >= 2 and not listed[id] and C.IsGear and C.IsGear(it) then
      local _, best = C.BestRoute(id, 1)
      v = v + (best or 0) * n
    end
  end
  return v / kills, kills
end

------------------------------------------------------------------ worth
-- { total, kph, how, paceWhy, notes, mobs, greens, nodes = { total, list, perHour } }
function FW.Worth(r)
  if not r then return nil end
  local kph, how, why = FW.Pace(r.npc, r.lvl, r.elite)
  local spot
  local notes
  kph, notes, spot = FW.Capped(r.npc, kph)
  -- gathering nearby
  local list = FW.NodesNear(spot)
  local nodes = { total = 0, list = {}, perHour = 0 }
  local spawnPts = 0
  for _, x in ipairs(list or {}) do spawnPts = spawnPts + x.n end
  if spawnPts > 0 then
    local perHour = math.min(FW.NODES_MAX, spawnPts * FW.NODES_PER_SPAWN)
    local own = C.Gather and C.Gather.Pace and C.Gather.Pace()
    if own and own < perHour then perHour = own end
    nodes.perHour = perHour
    for _, x in ipairs(list) do
      local share = x.n / spawnPts
      local v, vhow = gatherValue(x.oid)
      local val = perHour * share * v
      nodes.total = nodes.total + val
      nodes.list[#nodes.list + 1] = { item = x.item, n = x.n, perHour = perHour * share, value = val, how = vhow }
    end
    table.sort(nodes.list, function(a, b) return a.value > b.value end)
    -- time spent gathering is time not killing
    kph = kph * math.max(0.5, 1 - perHour * FW.GATHER_SECS / 3600)
  end
  local mobs = (r.value or 0) * kph
  -- 2.2.3 (Taylor: "do those numbers even look right?"): 64 Small Eggs an hour can't all
  -- sell at the AH price when the market buys ~34 an hour. Count half the market's sales
  -- at the AH price and the rest at the vendor.
  for _, d in ipairs(r.det or {}) do
    if d.kind ~= "coin" and d.how == "AH" and (d.sold or 0) > 0 and (d.rate or 0) > 0 then
      local units, can = kph * d.rate, d.sold * FW.MARKET_SHARE
      if units > can then
        local vend = (C.VendorPrice and C.VendorPrice(d.id, true)) or 0
        mobs = mobs - (units - can) * math.max(0, (d.price or 0) - vend)
        notes = notes or {}
        local ir = C.Item and C.Item(d.id)
        local nm = (ir and ir.name) or (GetItemInfo and GetItemInfo(d.id)) or ("item " .. tostring(d.id))
        notes[#notes + 1] = string.format("the AH only takes ~%d %s an hour (the rest is vendored)", math.floor(can + 0.5), nm)
      end
    end
  end
  mobs = math.max(0, mobs)
  local gpk = greensPerKill(r.npc)
  local greens = gpk * kph
  return { total = mobs + greens + nodes.total, kph = kph, how = how, paceWhy = why, notes = notes,
    mobs = mobs, greens = greens, nodes = nodes }
end

------------------------------------------------------------------ the network: PC notes
-- PC|npc:kills:secs;...  your measured paces, so other Kinas can use them (every 30 min)
local function b36(n)
  n = math.floor(math.max(0, n or 0))
  local s, dg = "", "0123456789abcdefghijklmnopqrstuvwxyz"
  repeat local x = n % 36; s = dg:sub(x + 1, x + 1) .. s; n = math.floor(n / 36) until n == 0
  return s
end
function FW.Send()
  local N = C.Net
  if not (N and N.BroadcastBulk and N.Enabled and N.Enabled()) then return end
  if C.ShareData and not C.ShareData() then return end
  local list = {}
  for npc, p in pairs(db().pace) do if p.k >= FW.MIN_OWN then list[#list + 1] = { npc = npc, p = p } end end
  table.sort(list, function(a, b) return (a.p.t or 0) > (b.p.t or 0) end)
  local msg, n = "PC|", 0
  for _, x in ipairs(list) do
    local e = b36(x.npc) .. ":" .. b36(x.p.k) .. ":" .. b36(x.p.s)
    if #msg + #e + 1 > 240 then break end
    msg = msg .. (n > 0 and ";" or "") .. e; n = n + 1
  end
  if n > 0 then N.BroadcastBulk(msg) end
end
local fromWho = {}  -- [npc][sender] = { k, s }: one sender's report replaces their last
local function onPC(from, f)
  local who = tostring(from):lower()
  for e in tostring(f[2] or ""):gmatch("[^;]+") do
    local a, b, c = e:match("^(%w+):(%w+):(%w+)$")
    local npc, k, s = tonumber(a or "", 36), tonumber(b or "", 36), tonumber(c or "", 36)
    if npc and k and s and k > 0 and s > 0 and s / k >= 5 then -- (under 5 s a kill is nonsense)
      fromWho[npc] = fromWho[npc] or {}
      fromWho[npc][who] = { k = math.min(k, 5000), s = s }
      local tk, ts = 0, 0
      for _, v in pairs(fromWho[npc]) do tk, ts = tk + v.k, ts + v.s end
      db().netPace[npc] = { k = tk, s = ts, t = C.Now() }
    end
  end
end
do
  local N = C.Net
  if N and N.On then N.On("PC", onPC); N.On("HN", onHN) end
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1800, function() pcall(FW.Send) end) end
end

-- every spawn point of a node material in a zone: { {x, y}, ... } in map fractions (0-1)
function FW.PointsOf(map, item)
  local pts = C.Data and C.Data.nodePoints
  local area = C.Data and C.Data.nodeGridMap and C.Data.nodeGridMap[map]
  local s = pts and area and pts[area] and pts[area][item]
  if not s then return {} end
  local out = {}
  for x, y in s:gmatch("(%d+),(%d+)") do out[#out + 1] = { tonumber(x) / 1000, tonumber(y) / 1000 } end
  return out
end
