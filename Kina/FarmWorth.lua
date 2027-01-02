-- Kina





















local _, C = ...
local GetItemInfo = C.GetItemInfo
local FW = {}
C.FarmWorth = FW

FW.GAP = 300
FW.MIN_OWN = 20
FW.MIN_OWN_SECS = 600
FW.MIN_SLOW, FW.SLOW_SECS = 10, 900
FW.MIN_NET = 30
FW.TYPICAL = 50
FW.RESPAWN_PER_HOUR = 12
FW.NODE_RADIUS = 7
FW.NODES_PER_SPAWN = 0.35
FW.PLACE = 5
FW.NODES_MAX = 24
FW.GATHER_SECS = 8
FW.SKIN_SECS = 4
FW.MARKET_SHARE = 0.5



FW.SESSION_HOURS = 2
FW.WINDOW_HOURS = 24
function FW.Window() return tonumber(C.settings and C.settings.goalWindow) or FW.WINDOW_HOURS end

local function db()
  local d = C.db


  d.pace2 = type(d.pace2) == "table" and d.pace2 or {}
  d.paceBy2 = type(d.paceBy2) == "table" and d.paceBy2 or {}
  d.netPace2 = type(d.netPace2) == "table" and d.netPace2 or {}
  d.real = type(d.real) == "table" and d.real or {}
  return d
end


local lastKill
local function bucket(lvl, elite, me)
  me = me or (UnitLevel and UnitLevel("player")) or 1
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
  pcall(FW.NoteEstimate, npc)

  if C.GroupSize and C.GroupSize() > 1 then lastKill = nil; return end
  if not prev then return end
  local dt = now - prev
  if dt <= 0 or dt > FW.GAP then return end
  local inside = IsInInstance and IsInInstance()
  local lvl, elite = mobFacts(npc)
  FW.Count(npc, dt, C.Now(), lvl, elite, inside)
end


function FW.Count(npc, dt, t, lvl, elite, inside, me)
  local d = db()
  local p = d.pace2[npc] or { k = 0, s = 0 }
  p.k, p.s, p.t = p.k + 1, p.s + dt, math.max(p.t or 0, t or 0)
  d.pace2[npc] = p
  if lvl and not inside then
    local b = bucket(lvl, elite, me)
    local q = d.paceBy2[b] or { k = 0, s = 0 }
    q.k, q.s = q.k + 1, q.s + dt
    d.paceBy2[b] = q
  end
end

FW.TICK = 5
function FW.Alone(s)
  local secs = (s.stop or s.last or 0) - (s.start or 0)
  return not (s.sync or (type(s.party) == "table" and next(s.party)) or (s.togetherTicks or 0) * FW.TICK > secs * 0.1)
end
function FW.Rebuild()
  if C.db.paceFrom then return false end
  C.db.paceFrom = C.Now()
  local H, n = C.Hot, 0
  for _, s in ipairs(C.db.sessions or {}) do
    if FW.Alone(s) and type(s.log) == "table" then
      local prev
      for _, e in ipairs(s.log) do
        if type(e) == "table" and e[2] == "kill" and tonumber(e[1]) then
          local npc = tonumber(e[3])

          if e[4] == 1 or e[7] or not npc then prev = nil
          else
            local dt = prev and (e[1] - prev)
            prev = e[1]
            if dt and dt > 0 and dt <= FW.GAP then
              local lvl, elite = mobFacts(npc)
              local r = H and H.Info and H.Info(npc)
              FW.Count(npc, dt, (s.start or 0) + e[1], s.maxLvl and lvl, elite, s.leftDungeon or (r and H.IsDungeon and H.IsDungeon(r)), s.maxLvl)
              n = n + 1
            end
          end
        end
      end
    end
  end
  return true, n
end

function FW.Seed()
  if C.db.realFrom then return false end
  C.db.realFrom = C.Now()
  local n = 0
  if C.Hot and C.Hot.List then C.Hot.List() end
  for i = #(C.db.sessions or {}), 1, -1 do n = n + (FW.Learn(C.db.sessions[i], true) or 0) end
  return true, n
end
C.On("PLAYER_LOGIN", function() if C.After then C.After(20, function() pcall(FW.Rebuild); pcall(FW.Seed) end) end end)
function FW.ResetClock() lastKill = nil end



function FW.Pace(npc, lvl, elite)
  local d = db()
  local own = d.pace2[npc]
  if own and ((own.k >= FW.MIN_OWN and own.s >= FW.MIN_OWN_SECS) or (own.k >= FW.MIN_SLOW and own.s >= FW.SLOW_SECS)) then
    return own.k / (own.s / 3600), "measured", string.format("your %d kills", own.k)
  end
  local net = d.netPace2[npc]
  if net and (net.k or 0) >= FW.MIN_NET and (net.s or 0) > 0 then
    return net.k / (net.s / 3600), "network", string.format("%d kills by other Kina players", net.k)
  end
  if not lvl then lvl, elite = mobFacts(npc) end
  if lvl then
    local q = d.paceBy2[bucket(lvl, elite)]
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









FW.HERE_EVERY, FW.HERE_FOR = 600, 1500
local hereSent = {}
local hereNow = {}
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


local function profFor(item)
  local G = C.Gather

  local best
  for oid, node in pairs(G and G.NODES or {}) do
    if node[4] == item and not node[1]:find("^Ooze") and not (G.SPECIAL_NODES and G.SPECIAL_NODES[oid])
      and (not best or node[3] < best[2]) then best = { node[2], node[3], oid } end
  end
  if best then return best[1], best[2], best[3] end
end





function FW.NodesNear(spot)
  local pts = C.Data and C.Data.nodePoints
  if not (pts and spot and spot.map and spot.x) then return nil end
  local area = C.Data.nodeGridMap and C.Data.nodeGridMap[spot.map]
  local z = area and pts[area]
  if not z then return nil end
  local cx, cy = spot.x * 1000, spot.y * 1000
  local out, spots, places = {}, {}, 0
  local G = C.Gather
  for key, s in pairs(z) do
    local item, rich, soid = G.KeyOf(key)
    local prof, skill, oid = profFor(item)
    if soid and G.NODES[soid] then skill, oid = G.NODES[soid][3], soid end
    local mine = prof and (C.GatherSkill and C.GatherSkill(prof) or (C.char and C.char.prof and tonumber(C.char.prof[prof])))
    if mine and mine >= (rich and 275 or skill or 999) then
      local n, r = 0, FW.NODE_RADIUS * 10
      for x, y in s:gmatch("(%d+),(%d+)") do
        local dx, dy = tonumber(x) - cx, tonumber(y) - cy
        if dx * dx + dy * dy <= r * r then
          n = n + 1
          local px, py, known = tonumber(x), tonumber(y), false
          local list = spots[prof] or {}
          spots[prof] = list
          for _, q in ipairs(list) do
            if (q[1] - px) ^ 2 + (q[2] - py) ^ 2 <= FW.PLACE * FW.PLACE then known = true; break end
          end
          if not known then list[#list + 1] = { px, py }; places = places + 1 end
        end
      end
      if n > 0 then out[#out + 1] = { item = item, n = n, prof = prof, oid = oid } end
    end
  end
  return out, area, places
end
local function gatherValue(oid)
  local G, H = C.Gather, C.Hot
  if not (G and H and oid) then return 0, "est." end
  local y, how = G.Yield(oid)
  local v = 0
  for id, per in pairs(y or {}) do v = v + per * (H.ItemValue(id) or 0) end
  return v, how
end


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




function FW.Worth(r, raw)
  if not r then return nil end
  local kph, how, why = FW.Pace(r.npc, r.lvl, r.elite)
  local spot
  local notes
  kph, notes, spot = FW.Capped(r.npc, kph)

  local list, _, places = FW.NodesNear(spot)
  local nodes = { total = 0, list = {}, perHour = 0, places = places }
  local spawnPts = 0
  for _, x in ipairs(list or {}) do spawnPts = spawnPts + x.n end
  if spawnPts > 0 then
    local perHour = math.min(FW.NODES_MAX, (places or spawnPts) * FW.NODES_PER_SPAWN)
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

    kph = kph * math.max(0.5, 1 - perHour * FW.GATHER_SECS / 3600)
  end

  if how ~= "measured" then
    for _, d in ipairs(r.det or {}) do if d.kind == "skin" then kph = kph / (1 + kph * FW.SKIN_SECS / 3600); break end end
  end


  local rawKph = kph
  local value, L = r.value or 0, nil
  if not raw then
    local ok, x = pcall(FW.Learned, r, nodes.total)
    L = ok and x or nil
    if L then
      kph = kph * L.pace
      local _, jv = C.Hot and C.Hot.JackpotOf and C.Hot.JackpotOf(r)
      value = (value - (jv or 0)) * L.drops + (jv or 0)
      if L.other then nodes.total, nodes.learned = L.other, true end
    end
  end
  local mobs = value * kph






  for _, d in ipairs(r.det or {}) do
    if d.kind ~= "coin" and d.how == "AH" and (d.rate or 0) > 0 then
      local sold = d.sold
      if sold == nil then sold = (C.Econ and C.Econ.Velocity and C.Econ.Velocity(d.id)) or 0 end

      local units, can = kph * d.rate, sold * FW.MARKET_SHARE * FW.Window() / FW.SESSION_HOURS
      if units > can then
        local vend = (C.VendorPrice and C.VendorPrice(d.id, true)) or 0
        mobs = mobs - (units - can) * math.max(0, (d.price or 0) - vend)
        notes = notes or {}
        local ir = C.Item and C.Item(d.id)
        local nm = (ir and ir.name) or (GetItemInfo and GetItemInfo(d.id)) or ("item " .. tostring(d.id))
        local inWin = can * FW.SESSION_HOURS
        notes[#notes + 1] = inWin < 1 and string.format("the AH buys under 1 %s in %dh (the rest is vendored)", nm, FW.Window())
          or string.format("the AH buys ~%d %s in %dh (the rest is vendored)", math.floor(inWin + 0.5), nm, FW.Window())
      end
    end
  end
  mobs = math.max(0, mobs)

  C.deSelfOnly = true
  local okG, gpk = pcall(greensPerKill, r.npc)
  C.deSelfOnly = nil
  if not okG then gpk = 0 end
  local greens = gpk * kph
  return { total = mobs + greens + nodes.total, kph = kph, how = how, paceWhy = why, notes = notes,
    mobs = mobs, greens = greens, nodes = nodes, learn = L, rawKph = rawKph, perKillGreens = gpk }
end













FW.REAL_KILLS = 10
FW.REAL_KEEP = 20
FW.REAL_SECS = 1800
FW.PACE_PRIOR = 30
FW.DROP_PRIOR = 100
FW.NODE_SECS = 30
FW.ONE_OFF = 20
local realRev = 0
function FW._bump() realRev = realRev + 1 end
local function steadyOf(r, w)
  local _, jv = C.Hot and C.Hot.JackpotOf and C.Hot.JackpotOf(r)
  return math.max(0, (r.value or 0) - (jv or 0)) + ((w and w.perKillGreens) or 0)
end
local function expects(r)
  local shown, w = FW.Worth(r), FW.Worth(r, true)
  if not (shown and w) then return nil end
  return { math.floor(shown.total + 0.5), math.floor(w.kph * 10 + 0.5) / 10, math.floor(steadyOf(r, w) + 0.5), math.floor(w.nodes.total + 0.5) }
end

function FW.NoteEstimate(npc)
  local s, H = C.session, C.Hot
  if not s or s.paused or s.sync or (s.est and s.est[npc]) then return end
  local r = H and H.byNpc and H.byNpc[npc]
  if not r then return end
  s.est = s.est or {}
  s.est[npc] = expects(r) or {}
end

function FW.Tally(s)
  local res = s.result or {}
  local secs, total = tonumber(res.secs) or 0, tonumber(res.total) or 0
  local K, by = 0, {}
  for npc, k in pairs(s.byNpc or {}) do
    npc, k = tonumber(npc), tonumber(k) or 0
    if npc and k > 0 then by[npc] = { k = k, drops = 0, steady = 0 }; K = K + k end
  end
  if K == 0 or secs < 60 then return nil end
  local H, got = C.Hot, 0
  local jack, cap = {}, {}
  for npc in pairs(by) do
    local r = H and H.byNpc and H.byNpc[npc]
    local jd = r and H.JackpotOf and H.JackpotOf(r)
    jack[npc] = jd and jd.id
    cap[npc] = math.max(20000, FW.ONE_OFF * ((r and r.value) or 0))
  end
  for _, e in ipairs(s.log or {}) do
    local npc = tonumber(e[6])
    if e[2] == "loot" and not e[7] and npc and by[npc] and (e[5] == "corpse" or e[5] == "skin") then
      local b = s.basis and s.basis[e[3]]
      local each = tonumber(b and b[1]) or (C.FarmValue and C.FarmValue(e[3])) or 0
      local v = each * (tonumber(e[4]) or 1)
      by[npc].drops = by[npc].drops + v; got = got + v
      if e[3] ~= jack[npc] and each <= cap[npc] then by[npc].steady = by[npc].steady + v end
    end
  end
  local coin = (tonumber(res.coin) or 0) + (tonumber(res.pickpocket) or 0)
  local rest = math.max(0, total - got - coin)
  for _, x in pairs(by) do
    local share = x.k / K
    x.s = secs * share
    x.g = x.drops + (coin + rest) * share
    x.c = x.steady + coin * share
    x.o = rest * share
  end
  return by, K, tonumber(s.nodes) or 0
end

function FW.Learn(s, old)
  if not (s and s.start and FW.Alone(s)) then return 0 end
  local by, K, nodes = FW.Tally(s)
  if not by then return 0 end
  local H, real, n = C.Hot, db().real, 0
  for npc, x in pairs(by) do
    if x.k >= FW.REAL_KILLS then
      local r = H and H.byNpc and H.byNpc[npc]
      local est = s.est and s.est[npc]
      if not (est and est[2]) and r then est = expects(r); if est then est[1] = nil end end
      local rec = real[npc] or { f = {} }
      real[npc] = rec
      rec.f = type(rec.f) == "table" and rec.f or {}
      local have
      for _, f in ipairs(rec.f) do if f.t == s.start then have = true end end
      if not have then
        local inside = s.leftDungeon or (r and H.IsDungeon and H.IsDungeon(r))
        local function i(v) return math.floor((v or 0) + 0.5) end
        table.insert(rec.f, { t = s.start, s = i(x.s), k = x.k, g = i(x.g), c = i(x.c), o = i(x.o),
          e = est and est[1], p = est and est[2], v = est and est[3], n = est and est[4],
          m = not inside and 1 or nil, d = nodes > 0 and i(nodes * x.k / K) or nil })
        table.sort(rec.f, function(a, b) return (a.t or 0) > (b.t or 0) end)
        while #rec.f > FW.REAL_KEEP do table.remove(rec.f) end
        n = n + 1
      end
    end
  end
  if n > 0 then realRev = realRev + 1 end
  return n
end

local allPace, allFarms, allAt
local function overall()
  if allAt == realRev and allPace then return allPace, allFarms end
  local P, K, n = 0, 0, 0
  for _, rec in pairs(db().real) do
    for _, f in ipairs(type(rec) == "table" and rec.f or {}) do
      if f.m and (f.p or 0) > 0 then
        P = P + f.p * math.max(f.s * 0.4, f.s - (f.d or 0) * FW.NODE_SECS) / 3600; K = K + f.k; n = n + 1
      end
    end
  end
  allPace, allFarms, allAt = (K + FW.PACE_PRIOR) / (P + FW.PACE_PRIOR), n, realRev
  return allPace, allFarms
end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function FW.Learned(r, nodesNow)
  local H = C.Hot
  local rec = db().real[r.npc]
  local inside = H and H.IsDungeon and H.IsDungeon(r)
  local fg, n = overall()
  if inside then fg, n = 1, 0 end
  local list = type(rec) == "table" and rec.f or {}
  if n == 0 and #list == 0 then return nil end
  local A, B = FW.PACE_PRIOR, FW.DROP_PRIOR
  local P, K, V, C1, O, S = 0, 0, 0, 0, 0, 0
  for _, f in ipairs(list) do
    if (f.p or 0) > 0 then P = P + f.p * f.s / 3600; K = K + f.k end
    if (f.v or 0) > 0 then V = V + f.v * f.k; C1 = C1 + (f.c or 0) end
    O, S = O + (f.o or 0), S + (f.s or 0)
  end
  local L = { pace = clamp((K + A * fg) / (P + A), 0.25, 1.5), drops = 1, here = #list, secs = S, all = n }
  local v0 = math.max(0, (r.value or 0) - (select(2, H.JackpotOf(r)) or 0))
  if V > 0 and v0 > 0 then L.drops = clamp((C1 + B * v0) / (V + B * v0), 0.4, 2) end
  if S > 0 then L.other = (O + (nodesNow or 0)) / (S / 3600 + 1) end
  return L
end




function FW.OwnGold(f) return math.max(0, (f.g or 0) - (f.o or 0)) end
function FW.Realized(npc, own)
  local rec = db().real[npc]
  local list = type(rec) == "table" and rec.f or {}
  if #list == 0 then return nil end
  local x = { secs = 0, k = 0, g = 0, farms = #list, list = list }
  for _, f in ipairs(list) do x.secs, x.k, x.g = x.secs + (f.s or 0), x.k + (f.k or 0), x.g + (own and FW.OwnGold(f) or (f.g or 0)) end
  if x.secs >= FW.REAL_SECS then x.perHour = x.g * 3600 / x.secs end
  return x
end
local UP, DOWN = "|TInterface\\Buttons\\Arrow-Up-Up:11:11:0:-2|t", "|TInterface\\Buttons\\Arrow-Down-Up:11:11:0:-2|t"
local function round(cp) return C.Money(math.floor((cp or 0) / 100 + 0.5) * 100) end

function FW.RealizedText(npc, expected, mobOnly)
  local x = FW.Realized(npc, mobOnly)
  if x and x.perHour then
    local pct = (expected or 0) > 0 and (x.perHour / expected - 1) * 100 or 0
    if (expected or 0) <= 0 then return round(x.perHour), x.perHour end
    if pct >= 10 then return string.format("|cff7CFC00%s %s +%d%%|r", round(x.perHour), UP, math.floor(pct + 0.5)), x.perHour end
    if pct <= -10 then return string.format("|cffff6a50%s %s -%d%%|r", round(x.perHour), DOWN, math.floor(-pct + 0.5)), x.perHour end
    return round(x.perHour) .. " |cffa89f86about the same|r", x.perHour
  end
  local own = C.db.loot and C.db.loot[npc]
  local k = type(own) == "table" and math.max(own.kills or 0, own.looted or 0) or 0
  if k > 0 then return string.format("|cffa89f86%d kill%s, %s|r", k, k == 1 and "" or "s", x and (math.floor(x.secs / 60 + 0.5) .. "m timed") or "not timed"), 0 end
  return "|cff9d9d9d-|r", -1
end

function FW.RealizedLines(npc, expected, expectedKph, all, mobOnly)
  local function gold(f) return mobOnly and FW.OwnGold(f) or (f.g or 0) end
  local out, GR = {}, "|cffa89f86"
  local own = C.db.loot and C.db.loot[npc]
  local k = type(own) == "table" and math.max(own.kills or 0, own.looted or 0) or 0
  if k > 0 then
    local items = 0
    for id, n in pairs(own.items or {}) do items = items + (C.FarmValue and C.FarmValue(id) or 0) * n end
    local g = items + (own.coin or 0)
    out[#out + 1] = string.format("All your kills: %d, looted |cffffd84a%s|r %s(%s a kill)|r", k, round(g), GR, C.Money(math.floor(g / k + 0.5)))
    out[#out + 1] = string.format("%s   coin %s, items %s at today's prices|r", GR, round(own.coin or 0), round(items))
  end
  local x = FW.Realized(npc, mobOnly)
  if x then
    out[#out + 1] = string.format("Timed farms alone: %d, %s, %d of those kills", x.farms, x.secs >= 3600 and string.format("%dh %02dm", math.floor(x.secs / 3600), math.floor(x.secs % 3600 / 60)) or (math.floor(x.secs / 60) .. "m"), x.k)
    if x.perHour then
      out[#out + 1] = "   Realized " .. (FW.RealizedText(npc, expected, mobOnly)) .. (expected and string.format("  %sKina expects %s%s|r", GR, round(expected), mobOnly and " from the mob" or "") or "")
      if mobOnly then out[#out + 1] = GR .. "   from this mob alone: ore, herbs and chests from those farms aren't counted|r" end
      out[#out + 1] = string.format("   %d kills an hour%s", math.floor(x.k * 3600 / x.secs + 0.5), expectedKph and string.format(" %s(Kina expects %d)|r", GR, math.floor(expectedKph + 0.5)) or "")
    else out[#out + 1] = GR .. "   gold an hour shows after 30 timed minutes|r" end
    if all then
      out[#out + 1] = "Your timed farms here"
      for i = 1, math.min(8, #x.list) do
        local f = x.list[i]
        out[#out + 1] = string.format("   %s%s   %dm   %d kills|r   %s an hour%s", GR, date and date("%b %d", f.t) or "?", math.floor((f.s or 0) / 60 + 0.5), f.k or 0,
          round(gold(f) * 3600 / math.max(1, f.s or 1)), f.e and string.format("   %sKina expected %s|r", GR, round(f.e)) or "")
      end
    elseif x.farms > 1 then
      local best, worst
      for _, f in ipairs(x.list) do
        local v = gold(f) / math.max(1, f.s or 1)
        if not best or v > best.v then best = { v = v, f = f } end
        if not worst or v < worst.v then worst = { v = v, f = f } end
      end
      out[#out + 1] = string.format("%sBest %s: %s an hour. Slowest %s: %s|r", GR, date and date("%b %d", best.f.t) or "?", round(best.v * 3600), date and date("%b %d", worst.f.t) or "?", round(worst.v * 3600))
    end
  elseif k > 0 then out[#out + 1] = GR .. "Not timed yet: press Start on the widget and farm it alone, 10 kills or more.|r" end
  return out
end

function FW.LearnedText(L)
  if not L then return nil end
  local p = {}
  local function pct(f) local d = math.floor((f - 1) * 100 + 0.5); return d == 0 and "as expected" or string.format("%+d%%", d) end
  if L.here > 0 then
    p[#p + 1] = string.format("your %d farm%s here: pace %s, gold a kill %s", L.here, L.here == 1 and "" or "s", pct(L.pace), pct(L.drops))
  elseif L.all > 0 then p[#p + 1] = string.format("your %d other farm%s: pace %s", L.all, L.all == 1 and "" or "s", pct(L.pace)) end
  return p[1] and ("learned from " .. p[1]) or nil
end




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
  for npc, p in pairs(db().pace2) do if p.k >= FW.MIN_OWN then list[#list + 1] = { npc = npc, p = p } end end
  table.sort(list, function(a, b) return (a.p.t or 0) > (b.p.t or 0) end)
  local msg, n = "KP|", 0
  for _, x in ipairs(list) do
    local e = b36(x.npc) .. ":" .. b36(x.p.k) .. ":" .. b36(x.p.s)
    if #msg + #e + 1 > 240 then break end
    msg = msg .. (n > 0 and ";" or "") .. e; n = n + 1
  end
  if n > 0 then N.BroadcastBulk(msg) end
end
local fromWho = {}
local function onKP(from, f)
  local who = tostring(from):lower()
  for e in tostring(f[2] or ""):gmatch("[^;]+") do
    local a, b, c = e:match("^(%w+):(%w+):(%w+)$")
    local npc, k, s = tonumber(a or "", 36), tonumber(b or "", 36), tonumber(c or "", 36)
    if npc and k and s and k > 0 and s > 0 and s / k >= 5 then
      fromWho[npc] = fromWho[npc] or {}
      fromWho[npc][who] = { k = math.min(k, 5000), s = s }
      local tk, ts = 0, 0
      for _, v in pairs(fromWho[npc]) do tk, ts = tk + v.k, ts + v.s end
      db().netPace2[npc] = { k = tk, s = ts, t = C.Now() }
    end
  end
end
do
  local N = C.Net
  if N and N.On then N.On("KP", onKP); N.On("HN", onHN) end
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1800, function() pcall(FW.Send) end) end
end


function FW.PointsOf(map, item)
  local pts = C.Data and C.Data.nodePoints
  local area = C.Data and C.Data.nodeGridMap and C.Data.nodeGridMap[map]
  local s = pts and area and pts[area] and pts[area][item]
  if not s then return {} end
  local out = {}
  for x, y in s:gmatch("(%d+),(%d+)") do out[#out + 1] = { tonumber(x) / 1000, tonumber(y) / 1000 } end
  return out
end





function FW.Ranked(lo, hi)
  local H = C.Hot
  local list = {}
  for _, r in ipairs(H and H.List() or {}) do
    local known = (r.lvl or 0) > 0 and r.zone and r.zone ~= "?" and not tostring(r.name or ""):find("^NPC %d")
    if known and r.lvl <= hi and r.lvl >= lo and (r.value or 0) > 0 and H.Shown(r) and not r.hideValue then
      local ok, w = pcall(FW.Worth, r)
      if ok and w and w.total > 0 then
        local jd, jv = H.JackpotOf(r)
        list[#list + 1] = { r = r, w = w, jackpot = jd, jackpotShare = jd and (jv / math.max(1, r.value)) or 0 }
      end
    end
  end
  table.sort(list, function(a, b) return a.w.total > b.w.total end)
  return list
end

local function continentOf(map)
  if not (map and C_Map and C_Map.GetMapInfo) then return nil end
  local seen = 0
  while map and seen < 8 do
    local ok, info = pcall(C_Map.GetMapInfo, map)
    if not ok or not info then return nil end
    if info.mapType == 2 then return map end
    map = info.parentMapID; seen = seen + 1
  end
end
FW.ContinentOf = continentOf
function FW.GoalRange()
  local st = C.settings or {}
  local L = (UnitLevel and UnitLevel("player")) or 1
  return L - (tonumber(st.goalBelow) or 3), L + (tonumber(st.goalAbove) or 2), st.goalAnywhere ~= true
end

function FW.InTravel(r)
  local _, _, sameOnly = FW.GoalRange()
  if not sameOnly then return true end
  local here = C_Map and C_Map.GetBestMapForUnit and continentOf(C_Map.GetBestMapForUnit("player"))
  if not here then return true end
  local sp = C.Hot and C.Hot.Spot and C.Hot.Spot(r.npc)
  local there = sp and continentOf(sp.map)
  return not there or there == here
end




function FW.Elsewhere(a, b)
  local p, q = C.Hot.Spot(a.npc), C.Hot.Spot(b.npc)
  if not (p and q) or p.map ~= q.map then return true end
  return not (p.x and q.x and C.SameCamp and C.SameCamp(p.x, p.y, q.x, q.y))
end
function FW.Goal()
  local lo, hi = FW.GoalRange()
  local out = {}
  for _, x in ipairs(FW.Ranked(lo, hi)) do
    local r = x.r
    if not (C.Hot.IsDungeon and C.Hot.IsDungeon(r)) and (not r.elite or (C.settings and C.settings.hotElites))
      and C.Hot.Spot and C.Hot.Spot(r.npc) and FW.InTravel(r) then
      local k = x.jackpot and "jackpot" or "consistent"
      if not out[k] then out[k] = x
      elseif k == "consistent" and not out.backup and FW.Elsewhere(out.consistent.r, r) then out.backup = x end
      if out.jackpot and out.consistent and out.backup then break end
    end
  end
  return out
end


function FW.GoalNpc()
  local g = C.db and C.db.goals
  return type(g) == "table" and tonumber(g[C.charKey or "?"]) or nil
end
function FW.SetGoal(npc)
  C.db.goals = type(C.db.goals) == "table" and C.db.goals or {}
  C.db.goals[C.charKey or "?"] = tonumber(npc)
  if C.Widget and C.Widget.GoalChanged then C.Widget.GoalChanged() end
end
function FW.MyGoal()
  local npc = FW.GoalNpc()
  local r = npc and C.Hot and C.Hot.byNpc and C.Hot.byNpc[npc]
  if not r then return nil end
  local w = FW.Worth(r)
  if not w then return nil end
  local jd = C.Hot.JackpotOf and C.Hot.JackpotOf(r)
  return { r = r, w = w, jackpot = jd }
end

function FW.GoalLines()
  local g = FW.Goal()
  local lines = {}
  local function money(cp) return C.Money(math.floor((cp or 0) / 100 + 0.5) * 100) end
  if g.consistent then
    local r, w = g.consistent.r, g.consistent.w
    lines[#lines + 1] = string.format("Consistent: %s (%d), %s: ~%s an hour that sells within %dh.", r.name, r.lvl, r.zone or "?", money(w.total), FW.Window())
  end
  if g.backup then
    local r, w = g.backup.r, g.backup.w
    lines[#lines + 1] = string.format("Backup, if that camp is taken: %s (%d), %s: ~%s an hour.", r.name, r.lvl, r.zone or "?", money(w.total))
  end
  if g.jackpot then
    local r, w, jd = g.jackpot.r, g.jackpot.w, g.jackpot.jackpot
    local nm = (C.Item and C.Item(jd.id) or {}).name or ("item " .. jd.id)
    lines[#lines + 1] = string.format("Jackpot: %s (%d), %s: %s drops about %s (worth %s). Averages ~%s an hour over %d kills.",
      r.name, r.lvl, r.zone or "?", nm, C.Hot.OneIn(jd.rate), money(jd.price), money(w.total), C.Hot.JACKPOT_KILLS)
  end
  if #lines == 0 then
    local lo, hi = FW.GoalRange()
    lines[1] = string.format("No farm priced from level %d to %d yet: scan the AH and it fills in.", math.max(1, lo), hi)
  end
  return lines, g
end
