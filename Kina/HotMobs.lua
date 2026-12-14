-- Kina: hot mobs (1.0.5). Which mobs you should never skip.
-- Taylor's rules (locked 2026-11-15):
--   * value = average gold PER KILL, never per hour: coin (only creatures that drop coin)
--     plus every drop that drops 8% or more (recipes 2%, or 1.5% at 10g+) x its price. Gear
--     and crates never count.
--     An AH price only counts when 5+ are listed and it sells at least 20 an hour (a
--     market you can actually farm into; Taylor: "one an hour shouldn't make the hot
--     list"); otherwise the vendor price.
--   * a mob is compared with mobs within 3 levels of it, valued the same way; elites
--     only with elites.
--   * HOT (burning logo): the best in its zone, 2.5x the median mob of its level and
--     1.5x the top 10% of its level.
--   * KILL ON SIGHT (logo, no fire): top 3 in its zone, 2.5x the median, 1.3x the top 10%.
--   * rares, named mobs and anything with fewer than 5 spawn points never count.
--   * the logo is grey until Kina users have recorded 30 kills of it.
-- Where the numbers come from:
--   * Kina users' own kills (yours plus your guild's and party's, Share.lua): once a mob
--     has 100+ looted kills, its drop rates and coin come only from those.
--   * The private build also has Wowhead Forever's drop rates (DropData.lua) and spawn
--     points (HotSpawns.lua). The public build strips them (Wowhead's data can't be
--     redistributed), so there a mob needs 30+ Kina kills before it can be ranked.
local _, C = ...
local H = {}
C.Hot = H

-- 2.1.2 (Taylor, Nov 25: "The only drops we need are drops that have an 8% or higher chance
-- of dropping such as crafting materials, and also recipes that have a 2% drop chance or
-- higher. Unless 1.5% or something close to 2% is very expensive"): was 15% and any recipe
-- seen 3+ times
H.RATE_MIN = 0.08
H.RECIPE_MIN = 0.02
H.RECIPE_NEAR = 0.015 -- a recipe this close to 2% still counts when it's worth...
H.RECIPE_PRICEY = 100000 -- ...10 gold or more
H.HOT_MED, H.HOT_TOP = 2.5, 1.5
H.KOS_MED, H.KOS_TOP = 2.5, 1.3
H.BAND = 3
H.KINA_KILLS = 30
H.MIN_SPAWNS = 5
H.MIN_SOLD = 20     -- sales per hour before an item's AH price counts
H.MIN_READINGS = 5  -- ...measured over at least this many pairs of AH scans (Taylor: don't
                    -- weight hot mobs with items we can't actually tell are selling)
H.CROWD_MIN = 30   -- Kina kills before a mob without Wowhead data is ranked at all
H.CROWD_RATES = 100 -- Kina kills before Kina's own drop rates replace Wowhead's
local TYPE_NUM = { Beast = 1, Dragonkin = 2, Demon = 3, Elemental = 4, Giant = 5, Undead = 6, Humanoid = 7, Critter = 8, Mechanical = 9 }

local COIN_TYPES = { [2] = true, [3] = true, [5] = true, [6] = true, [7] = true, [10] = true }
local TYPE_NAME = { [1] = "Beast", [2] = "Dragonkin", [3] = "Demon", [4] = "Elemental", [5] = "Giant", [6] = "Undead", [7] = "Humanoid", [8] = "Critter", [9] = "Mechanical", [10] = "Not specified" }
H.TYPE_NAME = TYPE_NAME

-- Wowhead zone (area) ID -> the game's map ID, for waypoints. WoW Forever's own new zones
-- are looked up through the NPC database addon (when installed) or Kina's kill records.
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
  if H.AREA_MAP[area] then return H.AREA_MAP[area] end
  local t = rawget(_G, "ForeverVendors_AreaToMap")
  return type(t) == "table" and t[area] or nil
end

------------------------------------------------------------------ coin
-- Coin per kill from Kina's own kill records (yours plus your guild's) once there are
-- 30+ looted kills; before that the level estimate (fitted to Kina kills at levels
-- 10-25 and Wowhead Forever's averages at 36-44; elites drop about 3.5x).
function H.CoinEstimate(level, ctype, elite)
  if not level or level < 1 or not COIN_TYPES[ctype or 7] then return 0 end
  local c = 36 * (level / 22) ^ 2.87
  return c * (elite and 3.5 or 1)
end
local function coinFor(npc, m)
  local rec = C.LootRecord and C.LootRecord(npc)
  local looted = rec and (rec.coinLoots or rec.looted or 0) or 0
  if rec and looted >= 30 and rec.coin then return rec.coin / looted, "Kina kills" end
  if m.money and m.money > 0 then return m.money, "Wowhead average" end
  return H.CoinEstimate(m.lvl, m.type, m.elite), "level estimate"
end

------------------------------------------------------------------ items
local CRATE = { "Crate", "Lockbox", "Strongbox", "Chest", "Coffer", "Footlocker", "Junkbox" }
local function isCrate(r)
  if not (r and r.name) then return false end
  for _, w in ipairs(CRATE) do if r.name:find(w) then return true end end
  return false
end
-- what one of this item is worth to a farmer, and how fast it sells
function H.ItemValue(id)
  local r = C.Item and C.Item(id)
  if r and (C.IsGear(r) or isCrate(r)) then return 0, "excluded" end
  local vend = (r and (r.vend or r.sell)) or 0
  local mi = C.MarketItem and C.MarketItem(id)
  local vel = C.market and C.market.vel and C.market.vel[id]
  local sold = (vel and (vel.n or 0) >= H.MIN_READINGS) and vel.v or 0
  local listed = mi and (mi.n or 0) or 0
  local ah = 0
  if mi and listed >= 5 and sold >= H.MIN_SOLD then
    local v, route = C.FarmValue(id)
    if route ~= "VENDOR" and route ~= "DISENCHANT" then ah = v or 0 end
  end
  if ah > vend then return ah, "AH", sold, listed end
  return vend, "vendor", sold, listed
end

------------------------------------------------------------------ the list
local cache, cacheAt
function H.Invalidate() cache = nil end
-- 2.1.7 (Taylor, Nov 27: "hot mobs only needs to rebuild the list when a new scan appears,
-- at most once every 15 minutes"): the list is kept until a new AH scan asks for a
-- rebuild, and rebuilds at most once per 15 minutes; a scan inside that window is folded
-- in when it ends. (H.Invalidate is the hard reset, for tests and first load.)
H.REBUILD_MIN = 900
-- 2.1.9 (Taylor: "can we make it only compile hot mobs while scanning the AH?"): the
-- list is built only while a scan runs (the screen is already busy then) and once at
-- login, inside the loading screen. A scan inside the 15 minutes is skipped; the next
-- scan after that rebuilds. Nothing rebuilds it in the open world any more.
local provisional
function H.RequestRebuild()
  -- 2.5.31 (Taylor: toggled Skinning during a scan and "now there are no hot mobs at all"): a list
  -- built while the scan's items were still loading, or an empty one, never blocks the rebuild
  if cache and not provisional and C.Now() - (cacheAt or 0) < H.REBUILD_MIN then return end
  cache = nil
  pcall(H.List) -- now, during the scan, not on the next mouseover
  if C.After then C.After(0.5, function() pcall(H.RefreshPlates) end) end
end
-- every item that makes a listed mob worth farming, so a scan can load those first
function H.DropItems()
  local out = {}
  for _, r in ipairs(cache or {}) do
    if r.tier or r.best then
      for _, d in ipairs(r.det or {}) do if d.id then out[d.id] = true end end
    end
  end
  return out
end

-- Wowhead mobs beyond the bundled snapshot (levels 36-44 so far)
local function extraMobs()
  return C.Data.hotExtra or {}
end

local function spawnsOf(npc)
  local s = C.Data.hotSpawns and C.Data.hotSpawns[npc]
  return s
end

-- a Kina kill record as a mob entry (drop counts per looted kill)
local function crowdMob(npc, rec)
  local looted = math.max(rec.looted or 0, 1)
  return { nm = rec.nm or ("NPC " .. npc), lvl = rec.lvl or 1, type = TYPE_NUM[rec.type or ""] or 10, elite = rec.elite and true or false,
    loots = looted, items = rec.items or {}, zoneName = rec.zone, crowd = true }
end

-- 2.0.6 (Taylor: "if specific materials like thundering charm are having a hot streak
-- moment"): how today's AH price compares with the item's own last two weeks (the median of
-- its daily prices before today). Returns the ratio, that baseline and how many days it had;
-- nil without 3+ earlier days.
local function dayOf(t) return math.floor(t / 86400) end
function H.Spike(id)
  local h = C.market and C.market.history and C.market.history[id]
  local mi = C.MarketItem and C.MarketItem(id)
  local now = mi and (mi.m or mi.p)
  if not (h and now and now > 0) then return nil end
  local today, vals = dayOf(C.Now()), {}
  for d = today - 14, today - 1 do
    local p = h[d]; local v = p and (p[2] or p[1])
    if v and v > 0 then vals[#vals + 1] = v end
  end
  if #vals < 3 then return nil end
  table.sort(vals)
  local base = vals[math.ceil(#vals / 2)]
  return now / base, base, #vals
end
H.SPIKE = 1.5        -- today's price this many times its two-week median = a hot streak
H.SPIKE_SHARE = 0.3  -- ...and that item is at least this share of the mob's gold per kill

-- 2.1.13: the Skinning toggle (nil = follow the profession)
function H.SkinsOn()
  local s = C.settings and C.settings.hotSkins
  if s == nil then
    local p = C.char and C.char.prof
    return (p and tonumber(p.Skinning)) and true or false
  end
  return s and true or false
end
-- your skinning skill (nil without the profession)
local function skinSkill()
  local p = C.char and C.char.prof
  return p and tonumber(p.Skinning) or nil
end

local function evaluate(npc, m, rec)
  local coin, coinHow = coinFor(npc, m)
  local det = { { kind = "coin", value = coin, how = coinHow } }
  local total = coin
  -- 2.1.1 (Taylor: "roll in recipes that are target farmable to a specific mob"): a recipe
  -- counts at any drop chance once it has dropped 3+ times in the data (rare drops are where
  -- recipes live; one lucky drop isn't a rate)
  local function item(id, rate, kind, count)
    local v, how, sold, listed
    if kind == "recipe" then
      if rate < H.RECIPE_NEAR then return end
      v, how, sold, listed = H.ItemValue(id)
      if rate < H.RECIPE_MIN and v < H.RECIPE_PRICEY then return end
    else
      if rate < H.RATE_MIN then return end
      v, how, sold, listed = H.ItemValue(id)
    end
    if v <= 0 then return end
    local sp = H.Spike(id)
    det[#det + 1] = { kind = kind, id = id, rate = rate, price = v, value = rate * v, how = how, sold = sold, listed = listed, spike = sp }
    total = total + rate * v
  end
  for id, c in pairs(m.items or {}) do
    local isRecipe = (m.rc and m.rc[id]) or (C.Item and C.Item(id) or {}).cls == 9
    item(id, c / m.loots, isRecipe and "recipe" or "item", c)
  end
  -- 2.0.6: skins count the same way (a drop rate per kill) once you can skin it.
  -- 2.1.13 (Taylor: "make sure a skinning toggle allows the hot list to also factor in
  -- skins"): the Skinning toggle on Hot Farms decides it (default: on when this character
  -- has Skinning). On: your own skinning record (5+ skins); without one, a beast counts
  -- the usual leather for its level (est.). Too low a skill for the mob: no skins.
  rec = rec or (C.LootRecord and C.LootRecord(npc))
  if H.SkinsOn() then
    local sk = skinSkill()
    local canSkin = not sk or not C.SkinSkillNeeded or sk >= C.SkinSkillNeeded(m.lvl or 1)
    if canSkin then
      if rec and rec.skinItems and (rec.skins or 0) >= 5 then
        for id, c in pairs(rec.skinItems) do item(id, c / rec.skins, "skin", c) end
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
-- the hottest streaking drop of a mob: { id, ratio, share } or nil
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
  local S = C.DropSnapshot and C.DropSnapshot()
  local rows = {}
  local function add(npc, m)
    local rec = C.LootRecord and C.LootRecord(npc)
    local looted = rec and (rec.looted or 0) or 0
    -- Kina's own drop rates take over at 100+ looted kills
    if rec and looted >= H.CROWD_RATES then
      local cm = crowdMob(npc, rec)
      cm.nm = m and m.nm or cm.nm; cm.lvl = m and m.lvl or cm.lvl; cm.elite = (m and m.elite) or cm.elite; cm.loc = m and m.loc
      cm.money = m and m.money
      m = cm
    end
    if not m or m.boss then return end
    if not m.crowd and (m.loots or 0) < 300 then return end
    if m.crowd and looted < H.CROWD_MIN then return end
    local sp = spawnsOf(npc)
    if sp and (sp.n or 0) < H.MIN_SPAWNS then return end -- a named rare or quest mob, not a farm
    local total, det = evaluate(npc, m, rec)
    local area = sp and sp.area or m.loc
    rows[#rows + 1] = { npc = npc, name = m.nm, lvl = m.lvl, elite = m.elite and true or false, type = m.type,
      area = area, zone = (area and H.ZoneName(area)) or m.zoneName or "?", value = total, det = det, loots = m.loots,
      source = m.crowd and "Kina" or "Wowhead",
      kinaKills = rec and math.max(rec.kills or 0, rec.looted or 0) or 0, spawn = sp, streak = streakOf(total, det) }
  end
  local seen = {}
  -- the newer Wowhead pull (levels 30-44) wins over the October snapshot
  for npc, m in pairs(extraMobs()) do seen[npc] = true; add(npc, m) end
  for npc, m in pairs(S and S.mobs or {}) do if not seen[npc] then seen[npc] = true; add(npc, m) end end
  -- mobs only Kina users have data for (the whole list in the public build)
  for npc in pairs(C.LootNPCs and C.LootNPCs() or {}) do
    local rec = type(npc) == "number" and not seen[npc] and C.LootRecord and C.LootRecord(npc)
    if type(rec) == "table" then seen[npc] = true; add(npc, crowdMob(npc, rec)) end
  end
  -- compare: zone rank (same elite-ness), level band median and top 10%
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
  -- 2.1.6 (Taylor: the game hitches every so often): the level-band median and top 10%
  -- are worked out once per level, not once per mob. With 2,000+ mobs the old way did
  -- millions of comparisons on every rebuild of the list.
  local byLvl, bands = {}, {}
  for _, x in ipairs(rows) do
    local k = (x.elite and "e" or "n") .. x.lvl
    byLvl[k] = byLvl[k] or {}
    table.insert(byLvl[k], x.value)
  end
  local function bandOf(elite, lvl)
    local key = (elite and "e" or "n") .. lvl
    local b = bands[key]
    if b then return b[1], b[2] end
    local band = {}
    for l = lvl - H.BAND, lvl + H.BAND do
      for _, v in ipairs(byLvl[(elite and "e" or "n") .. l] or {}) do band[#band + 1] = v end
    end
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
    local zoneOK = (r.zoneN or 0) >= 4
    if zoneOK and r.rank == 1 and r.xMed >= H.HOT_MED and r.xTop >= H.HOT_TOP then r.tier = "hot"
    elseif zoneOK and r.rank <= 3 and r.xMed >= H.KOS_MED and r.xTop >= H.KOS_TOP then r.tier = "kos" end
    -- 2.0.6: a drop on a hot streak makes a mob hot while it lasts, if the mob is already
    -- worth more than the usual mob of its level (the levelling crowd buying it up)
    if r.streak and r.xMed >= 1.5 then r.tier = "hot" end
  end
  -- 2.0.6 (Taylor: "Hot list needs to rebuild live based on character level and mob loot
  -- table... Show the details now and leave the logo and creature cards as the
  -- collectibles"): tiers come from the live ranking above, every time it's rebuilt (each
  -- AH scan and every 10 minutes). The curated list that ships with Kina only adds mobs:
  -- a listed mob is at least its listed tier. Gold per kill always shows; once you have
  -- 30 kills of a mob it comes from your own kills and loot. The logo stays grey until your
  -- 30th kill, and the cards grow with your kills, as collectibles.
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
        local m = crowdMob(r.npc, own)
        m.lvl = r.lvl
        local total, det = evaluate(r.npc, m, own)
        -- coin: what you actually looted per kill
        local coin = (own.coin or 0) / math.max(own.looted or 0, 1)
        total = total - ((det[1] and det[1].kind == "coin") and det[1].value or 0) + coin
        for _, d in ipairs(det) do if d.kind == "coin" then d.value, d.how = coin, "your kills" end end
        r.value, r.det, r.loots, r.source = total, det, own.looted or 0, "you"
        r.streak = streakOf(total, det) or r.streak
      end
    end
  end
  -- remember every mob that has been hot, for its card; one that stops being hot freezes
  -- its card (the archive) until it's hot again
  C.db.hotSeen = type(C.db.hotSeen) == "table" and C.db.hotSeen or {}
  local hs, now = C.db.hotSeen, {}
  for _, r in ipairs(rows) do
    if r.tier then
      now[r.npc] = true
      local s = hs[r.npc] or {}
      s.nm, s.lvl, s.area, s.tier, s.elite, s.type = r.name, r.lvl, r.area, r.tier, r.elite, r.type
      -- 2.1.14 (Taylor, Dec 3: "Card kills are only while they are hot"): a new card starts
      -- at 0, not with the kills made before the mob was hot
      if not s.first then s.first, s.hk = C.Now(), 0 end
      s.removed, s.frozenG = nil, nil
      hs[r.npc] = s
    end
  end
  for npc, s in pairs(hs) do
    if not now[npc] and not s.removed then s.removed = C.Now(); s.frozenG = H.HotGold(npc, s) end
  end
  -- 2.4.2 (Taylor: "Batch in the suggested fix for the cards"): once, drop the cards left
  -- over from the old, looser Hot Farms lists: off the list now and never killed while hot.
  -- Only once a real list exists, so a login before any prices can't empty the binder.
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
  H.bestMarked = nil -- (2.1.14: the best-per-level marks are redone for the new list)
  return rows
end

-- 1.0.6: card tiers by your kills (the card cosmetics read this when they arrive)
-- 2.1.14: the card rarities (Cards.lua): Common 30, Uncommon 100, Rare 250, Epic 500, Legendary 1,000
H.CARDS = { { key = "legendary", name = "|cffff8000Legendary|r", at = 1000 }, { key = "epic", name = "|cffa335eeEpic|r", at = 500 },
  { key = "rare", name = "|cff0070ddRare|r", at = 250 }, { key = "uncommon", name = "|cff1eff00Uncommon|r", at = 100 },
  { key = "common", name = "Common", at = 30 } }
function H.CardTier(kills)
  for _, c in ipairs(H.CARDS) do if (kills or 0) >= c.at then return c.key, c.name end end
  return nil
end

-- 1.0.6 (Taylor): a card only grows while its mob is hot. Kills while hot set the frame and
-- background; gold from it while hot sets the glow and animation. Off the list, it freezes.
H.GLOWS = { { key = "aura", at = 5000 * 10000 }, { key = "flames", at = 1000 * 10000 }, { key = "shimmer", at = 250 * 10000 },
  { key = "glow", at = 50 * 10000 }, { key = "faint", at = 10 * 10000 } } -- (copper; proposed, waiting on Taylor)
function H.GlowTier(gold)
  for _, g in ipairs(H.GLOWS) do if (gold or 0) >= g.at then return g.key end end
  return nil
end
-- a kill of yours: counts toward its card only while the mob is on the hot list
function H.CountKill(npc)
  local HL = C.Data and C.Data.hotList
  local s = C.db.hotSeen and C.db.hotSeen[npc]
  -- 2.1.14: "hot" is the live list now (hotSeen marks what's on it), not the shipped list,
  -- which missed every mob that turned hot from today's prices
  local _ = HL
  if s and not s.removed then s.hk = (s.hk or 0) + 1 end
end
-- gold from it while hot: your total from it, in proportion to the kills made while hot
function H.HotGold(npc, s)
  s = s or (C.db.hotSeen and C.db.hotSeen[npc])
  if not s then return 0 end
  if s.removed and s.frozenG then return s.frozenG end
  local m = H.Mine(npc)
  if (m.kills or 0) <= 0 then return 0 end
  return m.total * math.min(1, (s.hk or 0) / m.kills)
end
-- a mob's card: { kills, gold, frame, frameName, glow, frozen } or nil if you have none
function H.Card(npc)
  local s = C.db.hotSeen and C.db.hotSeen[npc]
  if not s then return nil end
  local k = s.hk or 0
  local frame, frameName = H.CardTier(k)
  if not frame then return nil end
  local g = H.HotGold(npc, s)
  return { kills = k, gold = g, frame = frame, frameName = frameName, glow = H.GlowTier(g), frozen = s.removed and true or false }
end

-- what one mob has given you: kills, gold per kill (once you've lit it), total gold
-- (coin plus every drop at today's price), card
function H.Mine(npc)
  local own = C.db.loot and C.db.loot[npc]
  if type(own) ~= "table" then return { kills = 0, total = 0 } end
  local kills = math.max(own.kills or 0, own.looted or 0)
  local total = own.coin or 0
  for id, c in pairs(own.items or {}) do total = total + c * (H.ItemValue(id) or 0) end
  local per
  if kills >= H.KINA_KILLS then
    local total1, det = evaluate(npc, crowdMob(npc, own))
    local coin = (own.coin or 0) / math.max(own.looted or 0, 1)
    per = total1 - ((det[1] and det[1].kind == "coin") and det[1].value or 0) + coin
  end
  local card, cardName = H.CardTier(kills)
  return { kills = kills, per = per, total = total, card = card, cardName = cardName }
end

-- hot mobs taken off the list that you killed: newest removal first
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
function H.Tier(npc)
  local r = H.Info(npc)
  if r and H.Shown and not H.Shown(r) then return nil end -- 2.1.7: the dungeon / elite toggles
  if r and not r.tier then
    -- 2.1.14 (Taylor: "Searing lava spider ... is on the hot farms list but the icon is not
    -- popping up on the nameplate"): the best mobs of each level are on Hot Farms too, but
    -- only marked when the list was drawn. Mark them for the whole list once, and give
    -- them the logo (grey under 30 of your kills, like on the list).
    if not H.bestMarked then H.bestMarked = true; pcall(H.Farms, nil) end
    if r.best then return "best", (r.mine or 0) < H.KINA_KILLS end
  end
  return r and r.tier, r and r.grey
end

-- Hot Farms tab: hot and kill-on-sight mobs near your level, best first; nil range =
-- every level. 1.0.5 (questing): it leans ahead, from 2 below you to `range` above (the
-- zones a guide sends you to next), since questers outlevel a zone fast.
-- 2.1.6 (Taylor, Nov 27: "Every level zone needs mobs that are the best in that level
-- range, even if they don't meet hot mobs"): besides the HOT and kill-on-sight standouts,
-- the best open-world, non-elite mobs of each level are listed too (r.best), so no level
-- range is ever empty. Standouts first, then by gold per kill.
-- 2.4.0 (Taylor, Dec 6: "I don't like fillers, that dilutes my list. Let's go back to mobs
-- that are the outliers"): no more fillers; Hot Farms lists only HOT and kill-on-sight mobs.
H.BEST_PER_LEVEL = 0
-- 2.1.7 (Taylor, Nov 27: "dungeon mobs and elites need toggles"): dungeon and elite mobs
-- are left off Hot Farms, the nameplate logo and the nearby line unless their toggle at
-- the top of Hot Farms is on (both off by default). Bosses never show.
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
    -- 2.5.13 (Taylor: "why are forest striders not on the hot mobs list"): the nearby line
    -- calls mobs down to 3 levels below you hot, so the list goes down to 3 below too
    local inRange = not range or (r.lvl >= L - 3 and r.lvl <= L + range)
    -- 2.1.9: a mob our data has no name, zone or level for ("NPC 258042, ?, 0") isn't listed
    local known = (r.lvl or 0) > 0 and r.zone and r.zone ~= "?" and not tostring(r.name or ""):find("^NPC %d")
    if inRange and known and H.Shown(r) then
      if r.tier then out[#out + 1] = r
      elseif farmable(r) then
        -- the best of each level, kept apart for open world, dungeons and elites, so
        -- turning a toggle on adds those mobs without pushing the open-world ones out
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

-- The middle of the thickest spawn: { map, x, y, inCamp, total, how } or nil.
-- Kina's own kill positions win once there are 30+ kills (that's where people farm);
-- then Wowhead's spawn points; then the NPC database addon.
function H.Spot(npc)
  local rec = C.LootRecord and C.LootRecord(npc)
  if rec and rec.locs and math.max(rec.kills or 0, rec.looted or 0) >= H.KINA_KILLS then
    local best, bm
    for map, p in pairs(rec.locs) do if type(p) == "table" and p.x and (not best or (p.n or 0) > (best.n or 0)) then best, bm = p, map end end
    if best then return { map = bm, x = best.x, y = best.y, inCamp = best.n, how = "where Kina users kill it" } end
  end
  local sp = spawnsOf(npc)
  if sp and sp.x then
    local map = H.MapFor(sp.area)
    if map then return { map = map, x = sp.x / 100, y = sp.y / 100, inCamp = sp.c, total = sp.n, how = "Wowhead spawn points" } end
    return { x = sp.x / 100, y = sp.y / 100, inCamp = sp.c, total = sp.n, how = "Wowhead spawn points", noMap = true }
  end
  local f = C.NPCFacts and C.NPCFacts(npc)
  if f and f.spawns and #f.spawns > 0 then
    local p = C.Nearest(f.spawns)
    if p then return { map = p[1], x = p[2], y = p[3], total = #f.spawns, how = "NPC database" } end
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

------------------------------------------------------------------ nameplates
-- The burning Kina logo next to a hot mob's name. Kina's own frames sit on the
-- nameplate; nothing is stored on (or changed in) the game's nameplate frames.
local LOGO = "Interface\\AddOns\\Kina\\Media\\KinaLogo"
local FIRE = "Interface\\AddOns\\Kina\\Media\\UI\\hot_fire"
local pool, active = {}, {}
local FRAMES, FPS = 16, 16
local visible -- (defined with the anchoring code below)
local driver = CreateFrame("Frame")
-- 2.1.11 (Taylor's Lua error, Nov 29: "Frame:GetLeft(): Action(FrameMeasurement) failed
-- because (Can't measure restricted regions)", 1,038 times): the game now refuses to
-- measure some nameplates (restricted plates, e.g. in combat). Every measurement of a
-- plate or of something on it goes through here: refused = nil, never an error.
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
driver:SetScript("OnUpdate", function(_, dt)
  clock = clock + dt
  -- 2.0.19 (Taylor: "the kina hot icon is on these young panthers, but only for a split
  -- second when i first hover over them, then it disappears"): a nameplate addon (Threat
  -- Plates) rebuilds or rescales its plate on mouseover and target, and the name the badge
  -- sat beside went away under it. Four times a second the badge checks it still has a
  -- place on screen and finds one again if not.
  watch = watch + dt
  if watch >= 0.25 then
    watch = 0
    for unit, f in pairs(active) do
      local plate = f:GetParent()
      local lost = not measure(f, "GetLeft") or (f.anchorFS and not visible(f.anchorFS))
      -- 2.1.6: lost for two checks in a row (half a second), not one: a nameplate addon
      -- redraws its name on hover and the badge used to jump back and forth with it
      f.lostN = lost and ((f.lostN or 0) + 1) or 0
      if f.lostN >= 2 and plate and plate.IsShown and plate:IsShown() then
        f.lostN = 0
        pcall(H.Anchor, f, plate, unit)
        if not measure(f, "GetLeft") then f:ClearAllPoints(); f:SetPoint("BOTTOM", plate, "TOP", 0, 2) end
      end
      if not f:IsShown() then f:Show() end
      if plate and plate.GetFrameLevel and f:GetFrameLevel() <= (plate:GetFrameLevel() or 0) + 40 then f:SetFrameLevel(math.min(9000, (plate:GetFrameLevel() or 0) + 50)) end
    end
  end
  local k = math.floor(clock * FPS) % FRAMES
  local u, v = (k % 4) / 4, math.floor(k / 4) / 4
  for _, f in pairs(active) do if f.fire:IsShown() then f.fire:SetTexCoord(u, u + 0.25, v, v + 0.25) end end
end)
-- 2.1.10 (Taylor: "When the hot mobs tab is open, I want the Kina hot mobs graphic to
-- animate above the Kina logo plate ... also put it next to the hot farms button"): the
-- same burning logo as on the nameplates, as a badge any frame can carry. It animates
-- only while shown.
function H.FireBadge(parent, size, fireRatio)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  local fs = size * (fireRatio or (58 / 22))
  f.fire = f:CreateTexture(nil, "ARTWORK"); f.fire:SetTexture(FIRE); f.fire:SetBlendMode("ADD"); f.fire:SetSize(fs, fs)
  f.logo = f:CreateTexture(nil, "OVERLAY"); f.logo:SetTexture(LOGO); f.logo:SetAllPoints()
  f.fire:SetPoint("CENTER", f.logo, "CENTER", 0, fs * (0.725 - 0.5))
  local t = 0
  f:SetScript("OnUpdate", function(_, dt)
    t = t + dt
    local k = math.floor(t * FPS) % FRAMES
    local u, v = (k % 4) / 4, math.floor(k / 4) / 4
    f.fire:SetTexCoord(u, u + 0.25, v, v + 0.25)
  end)
  f.fire:SetTexCoord(0, 0.25, 0, 0.25)
  -- 2.1.10 (Taylor: in the Hot Farms list, "greyed out and not animated for mobs that don't
  -- have 30 kills, animated and colored when the mob has 30 kills")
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
  -- the logo sits at the base of the flames (as in the approved mock)
  f.fire:SetPoint("CENTER", f.logo, "CENTER", 0, 58 * (0.725 - 0.5))
  -- 2.1.14 (Taylor, Dec 4: "next to the icon above their nameplate I want the gold per kill
  -- average placed next to it in green font"): beside the logo, green, on every listed mob
  f.val = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.val:SetPoint("RIGHT", f.logo, "LEFT", -2, 0)
  f.val:SetTextColor(0.25, 1, 0.25)
  if f.val.SetShadowOffset then f.val:SetShadowOffset(1, -1) end
  return f
end
local function release(unit)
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
-- 2.0 (Taylor: with a nameplate addon the logo sat on the health bar): beside the name the
-- player actually sees. Blizzard's plate: its name. Another addon's plate (Blizzard's is
-- hidden but still there): that addon's name text, found by the mob's name; failing that,
-- just left of its health bar.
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
          -- several: the highest on screen (the name above the bar, not one inside it)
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
-- the badge's right edge just left of where a font string's text starts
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
  -- a nameplate addon's own name first: Blizzard's may be kept "visible" under it
  local nameFS, bar = findOnPlate(plate, uf, UnitName and UnitName(unit))
  -- 2.1.6 (Taylor: the icon flickers on and off while hovering a mob): already beside that
  -- same visible name and on screen, leave it be. Clearing and re-placing it on every
  -- hover and every quarter second is what made it blink.
  if nameFS and nameFS == f.anchorFS and visible(nameFS) and measure(f, "GetLeft") then return end
  f:ClearAllPoints(); f.anchorFS = nil
  if nameFS then return besideText(f, nameFS) end
  if uf and visible(uf) and uf.name and visible(uf.name) then return besideText(f, uf.name) end
  if bar then return f:SetPoint("RIGHT", bar, "LEFT", -3, 0) end
  f:SetPoint("BOTTOM", plate, "TOP", 0, 2)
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
  if not tier then return end
  -- 2.5.16 (Taylor: a level 11 Harvest Golem marked hot at level 52): the logo only goes on mobs
  -- near your level, the same range as Hot Farms and the nearby line (3 below to 4 above)
  local L = (UnitLevel and UnitLevel("player")) or 1
  local ml = UnitLevel and UnitLevel(unit)
  if ml and ml > 0 and (ml < L - 3 or ml > L + 4) then return end
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  local f = acquire()
  local ok = pcall(function()
    f:SetParent(plate)
    -- (2.0.19: well above the plate's own parts, which an addon may raise on mouseover)
    f:SetFrameLevel(math.min(9000, (plate:GetFrameLevel() or 0) + 50))
    pcall(H.Anchor, f, plate, unit) -- 2.1.11: a refused measurement never breaks the logo
  end)
  -- (a nameplate addon may build or name its plate just after this: place it again)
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
function H.ActiveFor(unit) return active[unit] end -- 2.5.43: the pet badge sits above it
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
-- 2.0.19: mouseover and target change what a nameplate addon shows: place the badges again
local function replace()
  for unit, f in pairs(active) do
    local plate = f:GetParent()
    if plate then pcall(H.Anchor, f, plate, unit) end
  end
end
C.On("UPDATE_MOUSEOVER_UNIT", function() if C.After then C.After(0.05, replace) end end)
C.On("PLAYER_TARGET_CHANGED", function() if C.After then C.After(0.05, replace) end end)
-- prices change after a scan, kill counts change as the guild farms
C.On("INIT", function()
  -- 2.1.9: built inside the loading screen (after every INIT has run), not on the first mouseover
  if C.After then C.After(0.1, function() pcall(H.List) end) end
  if C_Timer and C_Timer.NewTicker then
    -- 2.1.7: no timed rebuild any more (only a new scan rebuilds the list). Every 10
    -- minutes only check whether one of your grey hot mobs reached 30 of your kills, so
    -- its logo lights up without waiting for the next scan.
    C_Timer.NewTicker(600, function()
      for _, r in ipairs(cache or {}) do
        if r.tier and r.grey then
          local own = C.db.loot and C.db.loot[r.npc]
          if type(own) == "table" and math.max(own.kills or 0, own.looted or 0) >= H.KINA_KILLS then
            -- 2.1.9: lit in place, no rebuild
            r.mine = math.max(own.kills or 0, own.looted or 0); r.grey = false
            pcall(H.RefreshPlates)
          end
        end
      end
    end)
  end
end)

------------------------------------------------------------------ the mob's tooltip
-- 2.5.52 (Taylor: "on the mobs tooltip, in the top right needs to be the grey or fire variant of
-- the kina logo that tells us how many we have killed and how many to the next level. For
-- example, 14/30 or 31/100"): a hot mob's tooltip carries its logo (grey until your 30th kill,
-- on fire after) and your kills toward the next card tier (30, 100, 250, 500, 1000)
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
  if not tier then return nil end
  -- the card's count (kills made while it's hot), the same number as You > Cards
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
  right:SetText("        " .. text) -- (the spaces keep room for the logo beside the count)
  right:Show()
  local b = tipBadge()
  if not b then return end
  b.logo:SetDesaturated(grey and true or false)
  b.fire:SetShown(not grey)
  b:SetFrameLevel((tip:GetFrameLevel() or 0) + 5)
  b:Show()
  -- the logo sits just left of the count, inside the spaces
  b:ClearAllPoints()
  b:SetPoint("RIGHT", right, "RIGHT", -(H.TipCountWidth and H.TipCountWidth(text) or 30) - 4, 0)
  tip:Show()
end
-- how wide the count is, measured once with a hidden string in the tooltip's font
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
