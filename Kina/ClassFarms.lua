-- Kina






local _, C = ...
C.Data = C.Data or {}


C.Data.junkboxes = {
  { id = 16882, name = "Battered Junkbox", skill = 1, lo = 20, hi = 30 },
  { id = 16883, name = "Worn Junkbox", skill = 70, lo = 30, hi = 40 },
  { id = 16884, name = "Sturdy Junkbox", skill = 175, lo = 40, hi = 50 },
  { id = 16885, name = "Heavy Junkbox", skill = 250, lo = 50, hi = 60 },
}




C.Data.lockboxes = {
  { id = 4632, name = "Ornate Bronze Lockbox", skill = 1 },
  { id = 4633, name = "Heavy Bronze Lockbox", skill = 25 },
  { id = 4634, name = "Iron Lockbox", skill = 70 },
  { id = 4636, name = "Strong Iron Lockbox", skill = 125 },
  { id = 4637, name = "Steel Lockbox", skill = 175 },
  { id = 4638, name = "Reinforced Steel Lockbox", skill = 225 },
  { id = 5758, name = "Mithril Lockbox", skill = 225 },
  { id = 5759, name = "Thorium Lockbox", skill = 225 },
  { id = 5760, name = "Eternium Lockbox", skill = 225 },
}
function C.BoxInfo(id)
  for _, x in ipairs(C.Data.junkboxes or {}) do if x.id == id then return x, "junk" end end
  for _, x in ipairs(C.Data.lockboxes or {}) do if x.id == id then return x, "lock" end end
end


function C.BoxAverage(id)
  local b = C.db.boxes and C.db.boxes[id]
  if not b or (b.n or 0) < 1 then return nil, 0 end
  local v = b.coin or 0
  for item, n in pairs(b.items or {}) do
    local _, u = C.BestRoute(item, 1)
    if not u or u <= 0 then u = C.VendorPrice(item) or 0 end
    v = v + (u or 0) * n
  end
  return v / b.n, b.n
end
C.TIP_SHARE = 0.10
function C.BoxTip(id)
  local avg, n = C.BoxAverage(id)
  if not avg then return nil end
  local pct = (C.settings.tipPct or (C.TIP_SHARE * 100)) / 100
  local tip = avg * pct

  if tip >= 100 then tip = math.floor(tip / 100 + 0.5) * 100 else tip = math.max(10, math.floor(tip / 10 + 0.5) * 10) end
  return tip, avg, n, pct
end



function C.JunkboxValue(id)
  local j
  for _, x in ipairs(C.Data.junkboxes) do if x.id == id then j = x end end
  if not j then return nil end
  local mi = C.MarketItem(id)
  local sell = math.max(mi and mi.m and math.floor(mi.m * (1 - C.settings.ahCut)) or 0, C.VendorPrice(id) or 0)
  local lp = C.char.lockpicking or 0
  local b = C.db.boxes and C.db.boxes[id]
  if lp >= j.skill and b and b.n >= 3 then
    local v = b.coin
    for item, n in pairs(b.items) do local _, u = C.BestRoute(item, 1); v = v + (u or 0) * n end
    local opened = v / b.n
    if opened > sell then return opened, string.format("opened (%d seen)", b.n) end
  end
  if lp >= j.skill then return sell, "sell or open (open 3+ to measure)" end
  return sell, "sell (Lockpicking " .. j.skill .. " to open)"
end
local function isJunkbox(id) for _, x in ipairs(C.Data.junkboxes) do if x.id == id then return true end end end



function C.PickBreakdown(npc, farm)
  local P = C.Pockets
  local e = P and P.Known(npc)
  if e then
    local coin, items, boxes, boxRate, how = e.coin / e.picks, 0, 0, 0, nil
    for id, q in pairs(e.items) do
      local per = q / e.picks
      if isJunkbox(id) then
        local v, h = C.JunkboxValue(id); boxes = boxes + (v or 0) * per; boxRate = boxRate + per; how = h
      else
        local _, u = C.BestRoute(id, 1); if not u or u == 0 then u = C.VendorPrice(id) or 0 end
        items = items + u * per
      end
    end
    return { coin = coin, items = items, boxes = boxes, boxRate = boxRate, boxHow = how, total = coin + items + boxes, picks = e.picks }
  end
  if farm and farm.type == "Humanoid" then

    local coin = (farm.coin or 0) * 0.5
    return { coin = coin, items = 0, boxes = 0, boxRate = 0, total = coin, picks = 0, estimated = true }
  end
end




function C.ClassMode()
  local cls = UnitClass and select(2, UnitClass("player"))
  if cls ~= "ROGUE" and cls ~= "DRUID" then return nil, cls end
  if C.char.classFarms == false then return nil, cls end
  return cls, cls
end

local KIND_ORDER = { Camp = 0, ["Pick+Kill"] = 1, Kill = 1, Pick = 2, Junkbox = 3, Lockpick = 4, Service = 5, ["Chest run"] = 6,
  ["Stealth nodes"] = 6, ["Underwater herbs"] = 7, Underwater = 7, ["Niche herb"] = 8 }
C.FarmKindOrder = KIND_ORDER




function C.CampEdit(c, make)
  C.db.campEdits = C.db.campEdits or {}
  local e = C.db.campEdits[c.key]
  if not e and make then e = { add = {}, drop = {} }; C.db.campEdits[c.key] = e end
  return e
end

function C.CampName(c)
  local e = C.CampEdit(c)
  return (e and e.name and e.name ~= "") and e.name or c.name
end

function C.CampMobs(c)
  local e = C.CampEdit(c)
  if not e then return c.mobs end
  local out, seen = {}, {}
  for _, id in ipairs(c.mobs) do if not (e.drop and e.drop[id]) then out[#out + 1] = id; seen[id] = true end end
  for id in pairs(e.add or {}) do if not seen[id] then out[#out + 1] = id end end
  return out
end

local NO_SKIN = { [428] = true, [442] = true, [505] = true }
function C.NoSkin(npc)
  local mine = C.db and C.db.noSkin and C.db.noSkin[npc]
  if mine ~= nil then return mine end
  return NO_SKIN[npc] or false
end





local function inCampFarm(s, c, set)
  if s.camp then return s.camp == c.key end
  if s.zone and c.zone and s.zone ~= c.zone then return false end
  local inCamp, all = 0, s.kills or 0
  for npc, k in pairs(s.byNpc or {}) do if set[npc] then inCamp = inCamp + k end end
  return all > 0 and inCamp / all >= 0.5
end
local function campMix(c)
  local set, kills, total = {}, {}, 0
  for _, id in ipairs(C.CampMobs(c)) do set[id] = true end
  for _, s in ipairs(C.db.sessions or {}) do
    if inCampFarm(s, c, set) then
      for npc, k in pairs(s.byNpc or {}) do if set[npc] then kills[npc] = (kills[npc] or 0) + k; total = total + k end end
    end
  end
  return kills, total
end
local function campRate(c)
  local set, income, secs, n = {}, 0, 0, 0
  for _, id in ipairs(C.CampMobs(c)) do set[id] = true end
  for _, s in ipairs(C.db.sessions or {}) do
    if s.result and (s.kills or 0) > 0 and inCampFarm(s, c, set) and (s.result.secs or 0) >= 300 then
      income = income + ((s.split and s.split.each) or s.result.total or 0); secs = secs + s.result.secs; n = n + 1
    end
  end
  if secs > 0 then return income * 3600 / secs, n end
end
function C.CampRows(opts)
  local camps = C.Data.camps or {}
  local want = {}
  for _, c in ipairs(camps) do for _, id in ipairs(C.CampMobs(c)) do want[id] = true end end
  local byNpc = {}
  for _, r in ipairs(C.RankFarms({ all = true, match = function(_, npc) return want[npc] end })) do byNpc[r.npc] = r end
  local mine = UnitFactionGroup and UnitFactionGroup("player")
  local out = {}
  for _, c in ipairs(camps) do

    local yours = C.CampEdit(c) ~= nil
    if not yours then for _, s in ipairs(C.db.sessions or {}) do if s.camp == c.key then yours = true; break end end end
    local overlap = not opts.lo or (c.hi >= opts.lo and c.lo <= opts.hi) or yours
    local z = C.ZoneInfo and C.ZoneInfo(c.area)
    local enemy = z and ((z.terr == 0 and mine == "Horde") or (z.terr == 1 and mine == "Alliance"))
    if (overlap or opts.all) and (not enemy or C.settings.showEnemy) then
      local kills, total = campMix(c)
      local per, common, wsum, parts = 0, 0, 0, {}
      for _, id in ipairs(C.CampMobs(c)) do
        local r = byNpc[id]
        if r then
          local w = total > 0 and (kills[id] or 0) / total or 1
          per = per + w * (r.perKill or 0); common = common + w * (r.perKillCommon or 0); wsum = wsum + w
          parts[#parts + 1] = { npc = id, name = r.name, level = r.level, per = r.perKill, common = r.perKillCommon, w = w, row = r,
            skins = (r.skins or 0) / (r.group or 1), beast = r.type == "Beast" and not C.NoSkin(id) }
        end
      end

      local empty = wsum == 0
      if empty then wsum = 1 end
      do
        local rate, n = campRate(c)
        local ce = C.CampEdit(c)
        out[#out + 1] = { camp = c, campParts = parts, kind = "Camp", name = C.CampName(c), fav = ce and ce.fav or nil, level = c.lo == c.hi and c.lo or (c.lo .. "-" .. c.hi),
          per = per / wsum, perCommon = common / wsum, perHour = rate,
          evidence = (empty and #C.CampMobs(c) == 0 and "|cffff8040no mobs: open it, then Edit mobs to add some|r")
            or (empty and "|cff9d9d9dno kill data yet: farm it once and Kina measures it|r")
            or (#parts .. " mob types, " .. (total > 0 and (total .. " of your kills") or "equal mix (estimate)") .. (c.src == "C" and ", Classic guide" or "")),
          druid = "Yes", where = c.zone, note = c.note, measuredMix = total > 0, rateFarms = n }
      end
    end
  end
  return out
end



function C.CampCenter(c)
  local e = C.CampEdit(c)
  if e and e.pin and e.pin[1] then return e.pin[1], e.pin[2], e.pin[3], 0, 0, true end
  local pts = {}
  for _, id in ipairs(C.CampMobs(c)) do
    local f = C.NPCFacts and C.NPCFacts(id)
    for _, p in ipairs(f and f.spawns or {}) do
      local close = not c.near or (math.abs(p[2] - c.near[1]) <= (c.near[3] or 0.08) and math.abs(p[3] - c.near[2]) <= (c.near[3] or 0.08))
      if close and C.MapName and C.MapName(p[1]) == c.zone then pts[#pts + 1] = { p[1], p[2], p[3], id } end
    end
  end
  if #pts == 0 then return nil end


  local best, bestScore = nil, -1
  for _, a in ipairs(pts) do
    local n, types, seen = 0, 0, {}
    for _, b in ipairs(pts) do
      if math.abs(a[2] - b[2]) <= 0.04 and math.abs(a[3] - b[3]) <= 0.04 then
        n = n + 1
        if not seen[b[4]] then seen[b[4]] = true; types = types + 1 end
      end
    end
    local score = types * 1000 + n
    if score > bestScore then best, bestScore = a, score end
  end
  local sx, sy, n = 0, 0, 0
  for _, b in ipairs(pts) do
    if math.abs(best[2] - b[2]) <= 0.04 and math.abs(best[3] - b[3]) <= 0.04 then sx, sy, n = sx + b[2], sy + b[3], n + 1 end
  end
  return best[1], sx / n, sy / n, n, #pts
end
