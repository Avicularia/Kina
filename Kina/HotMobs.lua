-- Kina






















local _, C = ...
local H = {}
C.Hot = H





H.RATE_MIN = 0.08
H.RECIPE_MIN = 0.02
H.RECIPE_NEAR = 0.015
H.RECIPE_PRICEY = 100000
H.HOT_MED, H.HOT_TOP = 2.5, 1.5
H.KOS_MED, H.KOS_TOP = 2.5, 1.3
H.BAND = 3
H.BAND_MIN = 8
H.KINA_KILLS = 30
H.MIN_SPAWNS = 5
H.MIN_LISTED = 1
H.MIN_READINGS = 5

H.CROWD_MIN = 30
H.CROWD_RATES = 100



H.UNION_MIN, H.UNION_K, H.UNION_UNITS = 20, 20, 3
function H.WithSeen(m, rec)
  if not (m and rec and (m.loots or 0) > 0) then return m end
  local looted = rec.looted or 0
  if looted < H.UNION_MIN then return m end
  local add
  for id, n in pairs(rec.items or {}) do
    if type(id) == "number" and (n or 0) >= H.UNION_UNITS and not (m.items and m.items[id]) then
      add = add or {}
      add[id] = n / (looted + H.UNION_K) * m.loots
    end
  end
  if not add then return m end
  local c = {}
  for k, v in pairs(m) do c[k] = v end
  c.items = {}
  for id, v in pairs(m.items or {}) do c.items[id] = v end
  for id, v in pairs(add) do c.items[id] = v end
  c.seen = add
  return c
end
local TYPE_NUM = { Beast = 1, Dragonkin = 2, Demon = 3, Elemental = 4, Giant = 5, Undead = 6, Humanoid = 7, Critter = 8, Mechanical = 9 }

local COIN_TYPES = { [2] = true, [3] = true, [5] = true, [6] = true, [7] = true, [10] = true }
local TYPE_NAME = { [1] = "Beast", [2] = "Dragonkin", [3] = "Demon", [4] = "Elemental", [5] = "Giant", [6] = "Undead", [7] = "Humanoid", [8] = "Critter", [9] = "Mechanical", [10] = "Not specified" }
H.TYPE_NAME = TYPE_NAME



H.AREA_MAP = {
  [1] = 1426, [3] = 1418, [4] = 1419, [8] = 1435, [10] = 1431, [11] = 1437, [12] = 1429, [14] = 1411,
  [15] = 1445, [16] = 1447, [17] = 1413, [28] = 1422, [33] = 1434, [36] = 1416, [38] = 1432, [40] = 1436,
  [41] = 1430, [44] = 1433, [45] = 1417, [46] = 1428, [47] = 1425, [51] = 1427, [85] = 1420, [130] = 1421,
  [139] = 1423, [141] = 1438, [148] = 1439, [215] = 1412, [267] = 1424, [331] = 1440, [357] = 1444,
  [361] = 1448, [400] = 1441, [405] = 1443, [406] = 1442, [440] = 1446, [490] = 1449, [493] = 1450,
  [618] = 1452, [1377] = 1451,
}
function H.MapFor(area)
  if not area then return nil end
  return H.AREA_MAP[area]
end





function H.CoinEstimate(level, ctype, elite)
  if not level or level < 1 or not COIN_TYPES[ctype or 7] then return 0 end
  local c = 36 * (level / 22) ^ 2.87
  return c * (elite and 3.5 or 1)
end
local function coinFor(npc, m)
  local rec = C.LootRecord and C.LootRecord(npc)
  local looted = rec and (rec.coinLoots or rec.looted or 0) or 0
  if rec and looted >= 30 and rec.coin then return rec.coin / looted, "Kina kills" end
  if m.money and m.money > 0 then return m.money, "average" end
  return H.CoinEstimate(m.lvl, m.type, m.elite), "level estimate"
end


local CRATE = { "Crate", "Lockbox", "Strongbox", "Chest", "Coffer", "Footlocker", "Junkbox" }
local function isCrate(r)
  if not (r and r.name) then return false end
  for _, w in ipairs(CRATE) do if r.name:find(w) then return true end end
  return false
end








H.JACKPOT_LEVEL = 40
H.JACKPOT_PRICE = 250000
H.JACKPOT_RATE = 0.05
H.JACKPOT_SHARE = 0.5
H.JACKPOT_KILLS = 500

function H.JackpotOf(r)
  if not r or (r.lvl or 0) < H.JACKPOT_LEVEL then return nil end
  local jv, best = 0, nil
  for _, d in ipairs(r.det or {}) do
    if d.tg and d.kind ~= "skin" and d.kind ~= "coin" and (d.price or 0) >= H.JACKPOT_PRICE and (d.rate or 0) > 0 and d.rate <= H.JACKPOT_RATE then
      jv = jv + (d.value or 0)
      if not best or d.value > best.value then best = d end
    end
  end
  if best and jv >= H.JACKPOT_SHARE * (r.value or 0) then return best, jv, math.max(0, (r.value or 0) - jv) end
end

function H.OneIn(rate)
  if not rate or rate <= 0 then return "?" end
  local n = 1 / rate
  if n >= 100 then n = math.floor(n / 10 + 0.5) * 10 else n = math.floor(n + 0.5) end
  return string.format("1 in %d kills", n)
end


local ivCache
local function itemValue(id)
  local r = C.Item and C.Item(id)
  if r and (C.IsGear(r) or isCrate(r)) then return 0, "excluded" end


  local vend = (C.VendorPrice and C.VendorPrice(id)) or 0
  local mi = C.MarketItem and C.MarketItem(id)
  local vel = C.market and C.market.vel and C.market.vel[id]

  local sold = (vel and (vel.n or 0) >= H.MIN_READINGS) and (vel.v or 0) or nil
  local listed = mi and (mi.n or 0) or 0
  local ah = 0
  if mi and listed >= H.MIN_LISTED then
    local v, route = C.FarmValue(id)
    if route ~= "VENDOR" and route ~= "DISENCHANT" and route ~= "BOUND" then ah = v or 0 end
  end




  local thin
  if ah > 0 and mi and mi.m and mi.m > 0 then
    local up, uq = H.Usual(id)
    if up and uq and uq >= H.THIN_MIN and (mi.q or 0) < uq * H.THIN and mi.m > up * H.SPIKE then
      ah = ah * up / mi.m
      thin = true
    end
  end
  if ah > vend then return ah, "AH", sold, listed, thin end
  return vend, "vendor", sold, listed, thin
end
H.THIN = 0.25
H.THIN_MIN = 20



function H.Usual(id)
  local h = C.market and C.market.history and C.market.history[id]
  if not h then return nil end
  local today, days, sum, nq = math.floor(C.Now() / 86400), {}, 0, 0
  for d = today - 1, today - 14, -1 do
    local p = h[d]
    local v = type(p) == "table" and tonumber(p[1])
    if v and v > 0 then
      local q = tonumber(p[3])
      days[#days + 1] = { v, q }
      if q then sum = sum + q; nq = nq + 1 end
    end
  end
  if #days < 3 then return nil end
  local usual = nq >= 3 and sum / nq or nil
  local p, n = 0, 0
  for _, x in ipairs(days) do
    if not usual or (x[2] and x[2] >= usual * H.THIN) then p, n = p + x[1], n + 1 end
  end
  return p / n, usual
end
function H.ItemValue(id)
  if not ivCache then return itemValue(id) end
  local c = ivCache[id]
  if not c then c = { itemValue(id) }; ivCache[id] = c end
  return c[1], c[2], c[3], c[4], c[5]
end


local cache, cacheAt
function H.Invalidate() cache = nil end




H.REBUILD_MIN = 900




local provisional
function H.RequestRebuild()


  if cache and not provisional and C.Now() - (cacheAt or 0) < H.REBUILD_MIN then return end
  cache = nil
  pcall(H.List)
  if C.After then C.After(0.5, function() pcall(H.RefreshPlates) end) end
end

function H.DropItems()
  local out = {}
  for _, r in ipairs(cache or {}) do
    if r.tier or r.best then
      for _, d in ipairs(r.det or {}) do if d.id then out[d.id] = true end end
    end
  end
  return out
end


local function extraMobs()
  return C.Data.hotExtra or {}
end


local function whMob(npc)
  local e = C.Data.hotExtra and C.Data.hotExtra[npc]
  if e then return e end
  local S = C.DropSnapshot and C.DropSnapshot()
  return S and S.mobs and S.mobs[npc]
end



H.POOL_KILLS = 5000
local function keepRare(cm, m)
  if not (cm and m) then return cm end
  cm.tg, cm.sk = m.tg, m.sk
  if m.tg and (m.loots or 0) > 0 then
    local K = math.min(m.loots, H.POOL_KILLS)
    for id in pairs(m.tg) do
      local wr = (m.items and m.items[id] or 0) / m.loots
      if wr > 0 then
        cm.rare = cm.rare or {}
        cm.rare[id] = (((cm.items or {})[id] or 0) + wr * K) / ((cm.loots or 0) + K)
      end
    end
  end
  return cm
end
H._keepRare = keepRare

local function spawnsOf(npc)
  local s = C.Data.hotSpawns and C.Data.hotSpawns[npc]
  return s
end


local function crowdMob(npc, rec)
  local looted = math.max(rec.looted or 0, 1)
  return { nm = rec.nm or ("NPC " .. npc), lvl = rec.lvl or 1, type = TYPE_NUM[rec.type or ""] or 10, elite = rec.elite and true or false,
    loots = looted, items = rec.items or {}, zoneName = rec.zone, crowd = true }
end






local function dayOf(t) return math.floor(t / 86400) end
function H.Spike(id)
  local h = C.market and C.market.history and C.market.history[id]
  local mi = C.MarketItem and C.MarketItem(id)
  local now = mi and (mi.m or mi.p)
  if not (h and now and now > 0) then return nil end
  local today, sum, n = dayOf(C.Now()), 0, 0
  for d = today - 14, today - 1 do
    local p = h[d]; local v = p and p[1]
    if v and v > 0 then sum, n = sum + v, n + 1 end
  end
  if n < 3 then return nil end
  local base = sum / n
  return now / base, base, n
end
H.SPIKE = 1.5
H.SPIKE_SHARE = 0.3


function H.SkinsOn()
  local s = C.settings and C.settings.hotSkins
  if s == nil then
    local p = C.char and C.char.prof
    return (p and tonumber(p.Skinning)) and true or false
  end
  return s and true or false
end

local function skinSkill()
  local p = C.char and C.char.prof
  return p and tonumber(p.Skinning) or nil
end

local function evaluate(npc, m, rec)
  local coin, coinHow = coinFor(npc, m)
  local det = { { kind = "coin", value = coin, how = coinHow } }
  local total = coin



  local function item(id, rate, kind, count, targeted)
    local v, how, sold, listed, thin
    if targeted then
      if rate <= 0 then return end
      v, how, sold, listed, thin = H.ItemValue(id)
    elseif kind == "recipe" then
      if rate < H.RECIPE_NEAR then return end
      v, how, sold, listed, thin = H.ItemValue(id)
      if rate < H.RECIPE_MIN and v < H.RECIPE_PRICEY then return end
    else
      if rate < H.RATE_MIN then return end
      v, how, sold, listed, thin = H.ItemValue(id)
    end
    if v <= 0 then return end
    local sp = not thin and H.Spike(id) or nil
    det[#det + 1] = { kind = kind, id = id, rate = rate, price = v, value = rate * v, how = how, sold = sold, listed = listed, spike = sp, tg = targeted and true or nil }
    total = total + rate * v
  end
  for id, c in pairs(m.items or {}) do
    local isRecipe = (m.rc and m.rc[id]) or (C.Item and C.Item(id) or {}).cls == 9
    local rate = (m.rare and m.rare[id]) or c / m.loots
    item(id, rate, isRecipe and "recipe" or "item", c, m.tg and m.tg[id])
  end

  for id, rate in pairs(m.rare or {}) do
    if not (m.items and m.items[id]) then
      local isRecipe = (m.rc and m.rc[id]) or (C.Item and C.Item(id) or {}).cls == 9
      item(id, rate, isRecipe and "recipe" or "item", 0, true)
    end
  end





  rec = rec or (C.LootRecord and C.LootRecord(npc))
  if H.SkinsOn() then
    local sk = skinSkill()
    local canSkin = not sk or not C.SkinSkillNeeded or sk >= C.SkinSkillNeeded(m.lvl or 1)
    if canSkin then
      if rec and rec.skinItems and (rec.skins or 0) >= 5 then
        for id, c in pairs(rec.skinItems) do item(id, c / rec.skins, "skin", c) end
      elseif m.sk then

        for id, c in pairs(m.sk) do item(id, c / 10000, "skin", nil, true) end
      elseif m.type == 1 and C.Data and C.Data.skinTable then
        local L = m.lvl or 1
        for _, t in ipairs(C.Data.skinTable) do
          if L >= t[1] and L <= t[2] then
            local n0 = #det
            item(t[3], t[4], "skin"); item(t[5], t[6], "skin")
            for i = n0 + 1, #det do det[i].est = true end
            break
          end
        end
      end
    end
  end
  table.sort(det, function(a, b) return a.value > b.value end)
  return total, det
end

local function streakOf(total, det)
  local best
  for _, d in ipairs(det) do
    if d.kind ~= "coin" and d.how == "AH" and d.spike and d.spike >= H.SPIKE and total > 0 then
      local share = d.value / total
      if share >= H.SPIKE_SHARE and (not best or share > best.share) then best = { id = d.id, ratio = d.spike, share = share } end
    end
  end
  return best
end

function H.List()
  if cache then return cache end
  ivCache = {}
  C.deSelfOnly = true
  local ok, res = pcall(H.Build)
  C.deSelfOnly = nil
  ivCache = nil
  if not ok then error(res, 0) end
  return res
end
function H.Build()
  local S = C.DropSnapshot and C.DropSnapshot()
  local rows = {}
  local function add(npc, m)
    local rec = C.LootRecord and C.LootRecord(npc)
    local looted = rec and (rec.looted or 0) or 0

    if rec and looted >= H.CROWD_RATES then
      local cm = crowdMob(npc, rec)
      cm.nm = m and m.nm or cm.nm; cm.lvl = m and m.lvl or cm.lvl; cm.elite = (m and m.elite) or cm.elite; cm.loc = m and m.loc
      cm.money = m and m.money
      m = keepRare(cm, m)
    elseif rec and m and not m.crowd then
      m = H.WithSeen(m, rec)
    end
    if not m or m.boss then return end
    if not m.crowd and (m.loots or 0) < 300 then return end
    if m.crowd and looted < H.CROWD_MIN then return end
    local sp = spawnsOf(npc)
    if sp and (sp.n or 0) < H.MIN_SPAWNS then return end
    local total, det = evaluate(npc, m, rec)
    local area = sp and sp.area or m.loc
    rows[#rows + 1] = { npc = npc, name = m.nm, lvl = m.lvl, elite = m.elite and true or false, type = m.type,
      area = area, zone = (area and H.ZoneName(area)) or m.zoneName or "?", value = total, det = det, loots = m.loots,
      source = m.crowd and "Kina" or "data",
      kinaKills = rec and math.max(rec.kills or 0, rec.looted or 0) or 0, spawn = sp, streak = streakOf(total, det) }
  end
  local seen = {}

  for npc, m in pairs(extraMobs()) do seen[npc] = true; add(npc, m) end
  for npc, m in pairs(S and S.mobs or {}) do if not seen[npc] then seen[npc] = true; add(npc, m) end end

  for npc in pairs(C.LootNPCs and C.LootNPCs() or {}) do
    local rec = type(npc) == "number" and not seen[npc] and C.LootRecord and C.LootRecord(npc)
    if type(rec) == "table" then seen[npc] = true; add(npc, crowdMob(npc, rec)) end
  end

  local byZone = {}
  for _, r in ipairs(rows) do
    local k = tostring(r.zone) .. (r.elite and "e" or "")
    byZone[k] = byZone[k] or {}
    table.insert(byZone[k], r)
  end
  for _, list in pairs(byZone) do
    table.sort(list, function(a, b) return a.value > b.value end)
    for i, r in ipairs(list) do r.rank, r.zoneN = i, #list end
  end



  local byLvl, bands = {}, {}
  for _, x in ipairs(rows) do




    if (x.lvl or 0) > 0 and (x.value or 0) > 0 then
      local k = (x.elite and "e" or "n") .. x.lvl
      byLvl[k] = byLvl[k] or {}
      table.insert(byLvl[k], x.value)
    end
  end
  local function bandOf(elite, lvl)
    local key = (elite and "e" or "n") .. lvl
    local b = bands[key]
    if b then return b[1], b[2] end
    local band, w = {}, H.BAND
    repeat
      band = {}
      for l = lvl - w, lvl + w do
        for _, v in ipairs(byLvl[(elite and "e" or "n") .. l] or {}) do band[#band + 1] = v end
      end
      w = w + 2
    until #band >= H.BAND_MIN or w > H.BAND + 6
    table.sort(band)
    local med = band[math.max(1, math.ceil(#band / 2))] or 1
    local top = band[math.max(1, math.floor(0.9 * (#band - 1)) + 1)] or 1
    bands[key] = { med, top }
    return med, top
  end
  for _, r in ipairs(rows) do
    local med, top = bandOf(r.elite, r.lvl)
    r.xMed = r.value / math.max(10, med)
    r.xTop = r.value / math.max(10, top)
    local zoneOK = (r.zoneN or 0) >= 4 and (r.lvl or 0) > 0
    if zoneOK and r.rank == 1 and r.xMed >= H.HOT_MED and r.xTop >= H.HOT_TOP then r.tier = "hot"
    elseif zoneOK and r.rank <= 3 and r.xMed >= H.KOS_MED and r.xTop >= H.KOS_TOP then r.tier = "kos" end


    if r.streak and r.xMed >= 1.5 and (r.lvl or 0) > 0 then r.tier = "hot" end
  end







  local HL = C.Data and C.Data.hotList
  local listed = (HL and HL.mobs and not H.ignoreList) and HL.mobs or {}
  local have = {}
  for _, r in ipairs(rows) do
    local e = listed[r.npc]
    have[r.npc] = true
    if e then
      r.listed = true
      if r.tier ~= "hot" then r.tier = e.tier or r.tier end
    end
  end
  for npc, e in pairs(listed) do
    if not have[npc] then
      local area = e.area
      rows[#rows + 1] = { npc = npc, name = e.nm or ("mob " .. npc), lvl = e.lvl or 1, elite = e.elite and true or false, type = e.type,
        area = area, zone = (area and H.ZoneName(area)) or "?", value = 0, det = {}, loots = 0, source = "you",
        tier = e.tier, listed = true }
    end
  end
  for _, r in ipairs(rows) do
    if r.tier then
      local own = C.db.loot and C.db.loot[r.npc]
      local mine = type(own) == "table" and math.max(own.kills or 0, own.looted or 0) or 0
      r.kinaKills, r.mine = math.max(r.kinaKills or 0, mine), mine
      if mine >= H.KINA_KILLS and (own.looted or 0) >= H.KINA_KILLS then
        local m = keepRare(crowdMob(r.npc, own), whMob(r.npc))
        m.lvl = r.lvl
        local total, det = evaluate(r.npc, m, own)

        local coin = (own.coin or 0) / math.max(own.looted or 0, 1)
        total = total - ((det[1] and det[1].kind == "coin") and det[1].value or 0) + coin
        for _, d in ipairs(det) do if d.kind == "coin" then d.value, d.how = coin, "your kills" end end
        r.value, r.det, r.loots, r.source = total, det, own.looted or 0, "you"
        r.streak = streakOf(total, det) or r.streak
      end
    end
  end


  C.db.hotSeen = type(C.db.hotSeen) == "table" and C.db.hotSeen or {}
  local hs, now = C.db.hotSeen, {}
  for _, r in ipairs(rows) do
    if r.tier then
      now[r.npc] = true
      local s = hs[r.npc] or {}
      s.nm, s.lvl, s.area, s.tier, s.elite, s.type = r.name, r.lvl, r.area, r.tier, r.elite, r.type


      if not s.first then s.first, s.hk = C.Now(), 0 end
      s.removed, s.frozenG = nil, nil
      hs[r.npc] = s
    end
  end
  for npc, s in pairs(hs) do
    if not now[npc] and not s.removed then s.removed = C.Now(); s.frozenG = H.HotGold(npc, s) end
  end



  if not C.db.cardsPruned and next(now) then
    C.db.cardsPruned = C.Now()
    for npc, s in pairs(hs) do
      if not now[npc] and (tonumber(s.hk) or 0) == 0 then hs[npc] = nil end
    end
  end
  for _, r in ipairs(rows) do
    r.grey = r.tier and (r.mine or 0) < H.KINA_KILLS or false
  end
  cache, cacheAt = rows, C.Now()
  provisional = (#rows == 0) or (C.scan and C.scan.loadingItems) or false
  H.byNpc = {}
  for _, r in ipairs(rows) do H.byNpc[r.npc] = r end
  H.bestMarked = nil
  return rows
end



H.CARDS = { { key = "legendary", name = "|cffff8000Legendary|r", at = 1000 }, { key = "epic", name = "|cffa335eeEpic|r", at = 500 },
  { key = "rare", name = "|cff0070ddRare|r", at = 250 }, { key = "uncommon", name = "|cff1eff00Uncommon|r", at = 100 },
  { key = "common", name = "Common", at = 30 } }
function H.CardTier(kills)
  for _, c in ipairs(H.CARDS) do if (kills or 0) >= c.at then return c.key, c.name end end
  return nil
end



H.GLOWS = { { key = "aura", at = 5000 * 10000 }, { key = "flames", at = 1000 * 10000 }, { key = "shimmer", at = 250 * 10000 },
  { key = "glow", at = 50 * 10000 }, { key = "faint", at = 10 * 10000 } }
function H.GlowTier(gold)
  for _, g in ipairs(H.GLOWS) do if (gold or 0) >= g.at then return g.key end end
  return nil
end

function H.CountKill(npc)
  local HL = C.Data and C.Data.hotList
  local s = C.db.hotSeen and C.db.hotSeen[npc]


  local _ = HL
  if s and not s.removed then s.hk = (s.hk or 0) + 1 end
end

function H.HotGold(npc, s)
  s = s or (C.db.hotSeen and C.db.hotSeen[npc])
  if not s then return 0 end
  if s.removed and s.frozenG then return s.frozenG end
  local m = H.Mine(npc)
  if (m.kills or 0) <= 0 then return 0 end
  return m.total * math.min(1, (s.hk or 0) / m.kills)
end

function H.Card(npc)
  local s = C.db.hotSeen and C.db.hotSeen[npc]
  if not s then return nil end
  local k = s.hk or 0
  local frame, frameName = H.CardTier(k)
  if not frame then return nil end
  local g = H.HotGold(npc, s)
  return { kills = k, gold = g, frame = frame, frameName = frameName, glow = H.GlowTier(g), frozen = s.removed and true or false }
end



function H.Mine(npc)
  local own = C.db.loot and C.db.loot[npc]
  if type(own) ~= "table" then return { kills = 0, total = 0 } end
  local kills = math.max(own.kills or 0, own.looted or 0)
  local total = own.coin or 0
  for id, c in pairs(own.items or {}) do total = total + c * (H.ItemValue(id) or 0) end
  local per
  if kills >= H.KINA_KILLS then
    local total1, det = evaluate(npc, keepRare(crowdMob(npc, own), whMob(npc)))
    local coin = (own.coin or 0) / math.max(own.looted or 0, 1)
    per = total1 - ((det[1] and det[1].kind == "coin") and det[1].value or 0) + coin
  end
  local card, cardName = H.CardTier(kills)
  return { kills = kills, per = per, total = total, card = card, cardName = cardName }
end


function H.Archive()
  H.List()
  local out = {}
  for npc, s in pairs(C.db.hotSeen or {}) do
    if s.removed then
      local m = H.Mine(npc)
      if m.kills > 0 then
        local cd = H.Card(npc)
        out[#out + 1] = { npc = npc, name = s.nm or ("mob " .. npc), lvl = s.lvl or 1, zone = (s.area and H.ZoneName(s.area)) or "?",
          tier = s.tier, removed = s.removed, kills = m.kills, per = m.per, total = m.total,
          card = cd and cd.frame, cardName = cd and cd.frameName, glow = cd and cd.glow }
      end
    end
  end
  table.sort(out, function(a, b) return a.removed > b.removed end)
  return out
end

function H.ZoneName(area)
  if not area then return "?" end
  if C_Map and C_Map.GetAreaInfo then
    local ok, n = pcall(C_Map.GetAreaInfo, area)
    if ok and n and n ~= "" then return n end
  end
  local map = H.MapFor(area)
  local nm = map and C.MapName and C.MapName(map)
  return nm or ("zone " .. tostring(area))
end

function H.Info(npc)
  H.List()
  return H.byNpc and H.byNpc[npc]
end


function H.IsHot(npc) local t = H.Tier(npc); return t == "hot" end
function H.Tier(npc)
  if C.HasPrices and not C.HasPrices() then return nil end
  local r = H.Info(npc)
  if r and H.Shown and not H.Shown(r) then return nil end
  if r and not r.tier then




    if not H.bestMarked then H.bestMarked = true; pcall(H.Farms, nil) end
    if r.best then return "best", (r.mine or 0) < H.KINA_KILLS end
  end
  return r and r.tier, r and r.grey
end










H.BEST_PER_LEVEL = 0



function H.IsDungeon(r)
  local z = r and r.area and C.ZoneInfo and C.ZoneInfo(r.area)
  return (z and (z.inst or 0) > 0) and true or false
end
function H.Shown(r)
  if not r then return false end
  local st = C.settings or {}
  if r.elite and not st.hotElites then return false end
  if H.IsDungeon(r) and not st.hotDungeons then return false end
  return true
end
local function farmable(r)
  return (r.lvl or 0) > 0 and (r.value or 0) > 0
end
function H.Farms(range)
  local L = (UnitLevel and UnitLevel("player")) or 1
  local out, byLvl = {}, {}
  for _, r in ipairs(H.List()) do


    local inRange = not range or (r.lvl >= L - 3 and r.lvl <= L + range)

    local known = (r.lvl or 0) > 0 and r.zone and r.zone ~= "?" and not tostring(r.name or ""):find("^NPC %d")
    if inRange and known and H.Shown(r) then
      if r.tier then out[#out + 1] = r
      elseif farmable(r) then


        local k = r.lvl .. (H.IsDungeon(r) and "d" or "") .. (r.elite and "e" or "")
        byLvl[k] = byLvl[k] or {}; table.insert(byLvl[k], r)
      end
    end
  end
  for _, list in pairs(byLvl) do
    table.sort(list, function(a, b) return a.value > b.value end)
    for i = 1, math.min(H.BEST_PER_LEVEL, #list) do list[i].best = true; out[#out + 1] = list[i] end
  end
  local rank = { hot = 3, kos = 2 }
  table.sort(out, function(a, b)
    local ra, rb = rank[a.tier] or 1, rank[b.tier] or 1
    if ra ~= rb then return ra > rb end
    return a.value > b.value
  end)
  return out
end








H.SPOT_KILLS = 3
function H.Spot(npc)
  local rec = C.LootRecord and C.LootRecord(npc)
  local best, bm
  for map, p in pairs(rec and rec.locs or {}) do if type(p) == "table" and p.x and (not best or (p.n or 0) > (best.n or 0)) then best, bm = p, map end end
  local sp = spawnsOf(npc)
  if best and math.max(rec.kills or 0, rec.looted or 0) >= H.KINA_KILLS then
    return { map = bm, x = best.x, y = best.y, seen = best.n, inCamp = sp and sp.c, total = sp and sp.n, how = "where Kina users kill it" }
  end
  if sp and sp.x then
    local map = H.MapFor(sp.area)
    if map then return { map = map, x = sp.x / 100, y = sp.y / 100, inCamp = sp.c, total = sp.n, how = "known spawn points" } end
    return { x = sp.x / 100, y = sp.y / 100, inCamp = sp.c, total = sp.n, how = "known spawn points", noMap = true }
  end
  local f = C.NPCFacts and C.NPCFacts(npc)
  if f and f.spawns and #f.spawns > 0 then
    local p = C.Nearest(f.spawns)
    if p then return { map = p[1], x = p[2], y = p[3], total = #f.spawns, how = "NPC database" } end
  end
  if best and (best.n or 0) >= H.SPOT_KILLS then
    return { map = bm, x = best.x, y = best.y, seen = best.n, how = "where Kina users kill it" }
  end
  return nil
end

function H.Waypoint(npc)
  local r = H.Info(npc)
  local s = H.Spot(npc)
  if not s then C.Print("no spawn points known for this mob yet."); return false end
  if s.noMap then
    C.Print(string.format("no map pin for this zone yet; type: /way %s %.1f %.1f %s", r and r.zone or "?", s.x * 100, s.y * 100, r and r.name or ""))
    return false
  end
  return C.Waypoint(s.map, s.x, s.y, (r and r.name or "Hot mob") .. " (thickest spawn)")
end




local LOGO = "Interface\\AddOns\\Kina\\Media\\KinaLogo"
local FIRE = "Interface\\AddOns\\Kina\\Media\\UI\\hot_fire"
local pool, active = {}, {}
local FRAMES, FPS = 16, 16
local visible
local driver = CreateFrame("Frame")




local function measure(obj, method)
  if not obj or not obj[method] then return nil end
  local ok, v = pcall(obj[method], obj)
  if ok then return v end
  return nil
end
H.Measure = measure
H._driver = driver
local clock = 0
driver:Hide()
local watch = 0
local release
C.GuardScript(driver, "OnUpdate", "HotMobs:839", function(_, dt)
  clock = clock + dt





  watch = watch + dt
  if watch >= 0.25 then
    watch = 0
    for unit, f in pairs(active) do
      local plate = f:GetParent()

      local now = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
      if C_NamePlate and C_NamePlate.GetNamePlateForUnit and now ~= plate then release(unit); f = nil end
      if f then
      local lost = not measure(f, "GetLeft") or (f.anchorFS and not visible(f.anchorFS))


      f.lostN = lost and ((f.lostN or 0) + 1) or 0

      local combat = InCombatLockdown and InCombatLockdown()
      if f.lostN >= 2 and not combat and plate and plate.IsShown and plate:IsShown() then
        f.lostN = 0; f.noSpot = nil
        pcall(H.Anchor, f, plate, unit)
      end

      local ok = plate and plate.IsVisible and plate:IsVisible() and not f.noSpot and not (f.anchorFS and not visible(f.anchorFS))
      if ok and not f:IsShown() then f:Show() elseif not ok and f:IsShown() then f:Hide() end
      if plate and plate.GetFrameLevel and f:GetFrameLevel() <= (plate:GetFrameLevel() or 0) + 40 then f:SetFrameLevel(math.min(9000, (plate:GetFrameLevel() or 0) + 50)) end
      end
    end
  end
  local k = math.floor(clock * FPS) % FRAMES
  local u, v = (k % 4) / 4, math.floor(k / 4) / 4
  for _, f in pairs(active) do if f.fire:IsShown() then f.fire:SetTexCoord(u, u + 0.25, v, v + 0.25) end end
end)




function H.FireBadge(parent, size, fireRatio)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  local fs = size * (fireRatio or (58 / 22))
  f.fire = f:CreateTexture(nil, "ARTWORK"); f.fire:SetTexture(FIRE); f.fire:SetBlendMode("ADD"); f.fire:SetSize(fs, fs)
  f.logo = f:CreateTexture(nil, "OVERLAY"); f.logo:SetTexture(LOGO); f.logo:SetAllPoints()
  f.fire:SetPoint("CENTER", f.logo, "CENTER", 0, fs * (0.725 - 0.5))
  local t = 0
  C.GuardScript(f, "OnUpdate", "HotMobs:888", function(_, dt)
    t = t + dt
    local k = math.floor(t * FPS) % FRAMES
    local u, v = (k % 4) / 4, math.floor(k / 4) / 4
    f.fire:SetTexCoord(u, u + 0.25, v, v + 0.25)
  end)
  f.fire:SetTexCoord(0, 0.25, 0, 0.25)


  local anim = f:GetScript("OnUpdate")
  function f.SetLit(lit)
    if f.lit == lit then return end
    f.lit = lit
    if f.logo.SetDesaturated then f.logo:SetDesaturated(not lit) end
    if f.fire.SetDesaturated then f.fire:SetDesaturated(not lit) end
    f.logo:SetVertexColor(lit and 1 or 0.65, lit and 1 or 0.65, lit and 1 or 0.65)
    f.fire:SetAlpha(lit and 1 or 0.3)
    if lit then f:SetScript("OnUpdate", anim) else f:SetScript("OnUpdate", nil); f.fire:SetTexCoord(0, 0.25, 0, 0.25) end
  end
  f.lit = true
  f:Hide()
  return f
end
local function acquire()
  local f = table.remove(pool)
  if f then return f end
  f = CreateFrame("Frame")
  f:SetSize(22, 22)
  f.fire = f:CreateTexture(nil, "ARTWORK")
  f.fire:SetTexture(FIRE); f.fire:SetBlendMode("ADD")
  f.fire:SetSize(58, 58)
  f.logo = f:CreateTexture(nil, "OVERLAY")
  f.logo:SetTexture(LOGO); f.logo:SetAllPoints()

  f.fire:SetPoint("CENTER", f.logo, "CENTER", 0, 58 * (0.725 - 0.5))


  f.val = C.Text(f, "OVERLAY", "GameFontHighlightSmall")
  f.val:SetPoint("RIGHT", f.logo, "LEFT", -2, 0)
  f.val:SetTextColor(0.25, 1, 0.25)
  if f.val.SetShadowOffset then f.val:SetShadowOffset(1, -1) end
  return f
end
function release(unit)
  local f = active[unit]
  if not f then return end
  active[unit] = nil
  f:Hide(); f:ClearAllPoints(); f:SetParent(nil)
  pool[#pool + 1] = f
  if not next(active) then driver:Hide() end
end
local function npcOf(unit)
  local g = UnitGUID and UnitGUID(unit)
  local id = g and select(6, strsplit("-", g))
  return tonumber(id)
end




visible = function(r)
  if not measure(r, "IsVisible") then return false end
  local a = measure(r, "GetEffectiveAlpha") or measure(r, "GetAlpha") or 1
  return type(a) == "number" and a > 0.05
end
local function findOnPlate(plate, uf, want)
  local best, bestW, nameFS
  local function walk(fr, depth)
    if depth > 5 or fr == uf or not visible(fr) then return end
    if fr.GetRegions then
      for _, r in ipairs({ fr:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" and visible(r) and want and measure(r, "GetText") == want then

          if not nameFS or ((measure(r, "GetTop") or 0) > (measure(nameFS, "GetTop") or 0)) then nameFS = r end
        end
      end
    end
    if fr.GetObjectType and fr:GetObjectType() == "StatusBar" then
      local w = measure(fr, "GetWidth") or 0
      if w > (bestW or 0) then best, bestW = fr, w end
    end
    if fr.GetChildren then for _, ch in ipairs({ fr:GetChildren() }) do walk(ch, depth + 1) end end
  end
  walk(plate, 0)
  return nameFS, best
end

local function besideText(f, fs)
  f.anchorFS = fs
  local w = measure(fs, "GetStringWidth") or 0
  local j = measure(fs, "GetJustifyH") or "CENTER"
  if j == "LEFT" then f:SetPoint("RIGHT", fs, "LEFT", -2, 0)
  elseif j == "RIGHT" then f:SetPoint("RIGHT", fs, "RIGHT", -w - 2, 0)
  else f:SetPoint("RIGHT", fs, "CENTER", -w / 2 - 2, 0) end
end
function H.Anchor(f, plate, unit)
  local uf = plate.UnitFrame

  local nameFS, bar = findOnPlate(plate, uf, UnitName and UnitName(unit))



  if nameFS and nameFS == f.anchorFS and visible(nameFS) and measure(f, "GetLeft") then return end
  f:ClearAllPoints(); f.anchorFS = nil; f.noSpot = nil
  if nameFS then return besideText(f, nameFS) end
  if uf and visible(uf) and uf.name and visible(uf.name) then return besideText(f, uf.name) end
  if bar then return f:SetPoint("RIGHT", bar, "LEFT", -3, 0) end



  f:SetPoint("BOTTOM", plate, "TOP", 0, 2)
  f.noSpot = true
end
local function show(unit)
  release(unit)
  if C.settings and C.settings.hotPlates == false then return end
  if IsInInstance and IsInInstance() then return end
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
  local npc = npcOf(unit)
  if not npc or UnitIsPlayer(unit) then return end
  local cls = UnitClassification and UnitClassification(unit)
  if cls == "rare" or cls == "rareelite" or cls == "worldboss" then return end
  local tier, grey = H.Tier(npc)
  if tier ~= "hot" then tier = nil end
  if not tier then return end


  local L = (UnitLevel and UnitLevel("player")) or 1
  local ml = UnitLevel and UnitLevel(unit)
  if ml and ml > 0 and (ml < L - 3 or ml > L + 4) then return end
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  local f = acquire()
  local ok = pcall(function()
    f:SetParent(plate)

    f:SetFrameLevel(math.min(9000, (plate:GetFrameLevel() or 0) + 50))
    pcall(H.Anchor, f, plate, unit)
  end)

  if ok and C.After then C.After(0.2, function() if active[unit] == f then pcall(H.Anchor, f, plate, unit) end end) end
  if not ok then f:Hide(); pool[#pool + 1] = f; return end
  f.logo:SetDesaturated(grey and true or false)
  f.fire:SetDesaturated(grey and true or false)
  f.fire:SetAlpha(grey and 0.45 or 1)
  f.fire:SetShown(tier == "hot")
  local r = H.byNpc and H.byNpc[npc]
  if r and not r.hideValue and (r.value or 0) > 0 then f.val:SetText("|cff40ff40" .. C.Money(math.floor(r.value + 0.5)) .. "|r"); f.val:Show()
  else f.val:SetText(""); f.val:Hide() end
  f:Show()
  active[unit] = f
  driver:Show()
end
function H.ActiveFor(unit) return active[unit] end
function H.RefreshPlates()
  for unit in pairs(active) do release(unit) end
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken
    if unit then show(unit) end
  end
end
C.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(show, unit) end)
C.On("NAME_PLATE_UNIT_REMOVED", function(_, unit) release(unit) end)

local function replace()
  for unit, f in pairs(active) do
    local plate = f:GetParent()
    if plate then pcall(H.Anchor, f, plate, unit) end
  end
end
C.On("UPDATE_MOUSEOVER_UNIT", function() if C.After then C.After(0.05, replace) end end)
C.On("PLAYER_TARGET_CHANGED", function() if C.After then C.After(0.05, replace) end end)

C.On("INIT", function()

  if C.After then C.After(0.1, function() pcall(H.List) end) end
  if C_Timer and C_Timer.NewTicker then



    C_Timer.NewTicker(600, function()
      for _, r in ipairs(cache or {}) do
        if r.tier and r.grey then
          local own = C.db.loot and C.db.loot[r.npc]
          if type(own) == "table" and math.max(own.kills or 0, own.looted or 0) >= H.KINA_KILLS then

            r.mine = math.max(own.kills or 0, own.looted or 0); r.grey = false
            pcall(H.RefreshPlates)
          end
        end
      end
    end)
  end
end)






local badge
local function tipBadge()
  if badge or not (CreateFrame and GameTooltip) then return badge end
  badge = CreateFrame("Frame", nil, GameTooltip)
  badge:SetSize(20, 20)
  badge.fire = badge:CreateTexture(nil, "ARTWORK"); badge.fire:SetTexture(FIRE); badge.fire:SetBlendMode("ADD")
  badge.fire:SetPoint("CENTER"); badge.fire:SetSize(32, 32)
  badge.logo = badge:CreateTexture(nil, "OVERLAY"); badge.logo:SetTexture(LOGO); badge.logo:SetAllPoints()
  badge:Hide()
  if GameTooltip.HookScript then
    GameTooltip:HookScript("OnHide", function() badge:Hide() end)
    if GameTooltip:HasScript("OnTooltipCleared") then GameTooltip:HookScript("OnTooltipCleared", function() badge:Hide() end) end
  end
  return badge
end
function H.TipLine(npc)
  local tier, grey = H.Tier(npc)
  if tier ~= "hot" then tier = nil end
  if not tier then return nil end

  local seen = type(C.db.hotSeen) == "table" and C.db.hotSeen[npc]
  local kills = type(seen) == "table" and tonumber(seen.hk) or 0
  if kills ~= kills or kills < 0 then kills = 0 end
  kills = math.floor(math.min(kills, 9999999))
  local T = C.Cards and C.Cards.TIERS or { { at = 30 }, { at = 100 }, { at = 250 }, { at = 500 }, { at = 1000 } }
  local nxt
  for _, x in ipairs(T) do if kills < x.at then nxt = x; break end end
  local col = grey and "|cffbebebe" or ((nxt and nxt.hex) and ("|c" .. nxt.hex) or "|cffff8000")
  local text = nxt and string.format("%d/%d", kills, nxt.at) or tostring(kills)
  return col .. text .. "|r", grey and true or false, tier
end
local function onUnitTip(tip)
  if tip ~= GameTooltip then return end
  if C.settings and C.settings.hotPlates == false then return end
  local _, unit = tip:GetUnit()
  if not unit or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local npc = npcOf(unit)
  if not npc then return end
  local text, grey, tier = H.TipLine(npc)
  local right = _G.GameTooltipTextRight1
  if not (text and right) then return end
  right:SetText("        " .. text)
  right:Show()
  local b = tipBadge()
  if not b then return end
  b.logo:SetDesaturated(grey and true or false)
  b.fire:SetShown(not grey)
  b:SetFrameLevel((tip:GetFrameLevel() or 0) + 5)
  b:Show()

  b:ClearAllPoints()
  b:SetPoint("RIGHT", right, "RIGHT", -(H.TipCountWidth and H.TipCountWidth(text) or 30) - 4, 0)
  tip:Show()
end

local meas
function H.TipCountWidth(text)
  if not (GameTooltip and GameTooltip.CreateFontString) then return 30 end
  if not meas then meas = GameTooltip:CreateFontString(nil, "OVERLAY", "GameTooltipText"); meas:Hide() end
  local r = _G.GameTooltipTextRight1
  if r and r.GetFont and meas.SetFont then local f, s, fl = r:GetFont(); if f then meas:SetFont(f, s, fl) end end
  meas:SetText(text)
  return (meas:GetStringWidth() or 30)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tip) pcall(onUnitTip, tip) end)
elseif GameTooltip and GameTooltip.HasScript and GameTooltip:HasScript("OnTooltipSetUnit") then
  GameTooltip:HookScript("OnTooltipSetUnit", function(tip) pcall(onUnitTip, tip) end)
end
