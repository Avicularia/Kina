-- Kina












local ADDON, C = ...
local GetItemInfo, GetItemIcon = C.GetItemInfo, C.GetItemIcon
local PG = {}
C.PickGoal = PG

PG.KINDS = { { "box", "Boxes" }, { "val", "Valuables" }, { "rec", "Recipes" } }
PG.NEAR = 250
PG.EMPTY = 35
PG.MERGE = 30

PG.SIZE = 12
PG.MIN_LEVEL_GAP = 3




PG.LOCK_LV = { [4632] = { 23, 26 }, [4633] = { 25, 31 }, [4634] = { 30, 36 }, [4636] = { 35, 40 }, [4637] = { 40, 45 }, [4638] = { 45, 50 },
  [5758] = { 50, 55 }, [5759] = { 55, 60 }, [5760] = { 60, 63 } }
PG.CHEST_ICON = "Interface\\Icons\\INV_Box_02"
PG.CHEST_MERGE = 20
PG.CHEST_BACK = 540
local merged
local function data()
  local P = C.Data and C.Data.pickItems or {}
  if not merged and C.Data and C.Data.lockboxes then
    merged = true
    for _, x in ipairs(C.Data.lockboxes) do
      local lv = PG.LOCK_LV[x.id]
      if lv and not P[x.id] then P[x.id] = { k = "box", by = "kill", nm = x.name, lv = lv, m = {} } end
    end
  end
  return P
end
local function mobs() return C.Data and C.Data.pickMobs or {} end
function PG.On() return C.settings.pickGoal ~= false end
function PG.Chosen()
  C.db.pickGoal = C.db.pickGoal or {}
  return C.db.pickGoal
end
function PG.Count()
  local n = 0
  for id, v in pairs(PG.Chosen()) do if v and data()[id] then n = n + 1 end end
  return n
end
local ver = 0
function PG.Changed()
  ver = ver + 1
  if C.Widget and C.Widget.RefreshPockets then pcall(C.Widget.RefreshPockets) end
  if PG.Refresh then pcall(PG.Refresh) end
  if C.Refresh and C.ui and C.ui.tab == "Hot Farms" then pcall(C.Refresh) end
end
function PG.Toggle(id)
  local t = PG.Chosen()
  t[id] = (not t[id]) or nil
  PG.Changed()
end
function PG.Clear()
  local t = PG.Chosen()
  for k in pairs(t) do t[k] = nil end
  PG.Changed()
end


function PG.Name(id)
  if id < 0 then return data()[id] and data()[id].nm or "Locked chest" end
  local nm = GetItemInfo and GetItemInfo(id)
  return nm or (data()[id] and data()[id].nm) or ("item " .. id)
end
function PG.Icon(id)
  if id < 0 then return PG.CHEST_ICON end
  return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function worth(id) return id > 0 and (C.LootWorth and C.LootWorth(id)) or 0 end

function PG.Inside(box)
  local rows = C.Data and C.Data.pickBox and C.Data.pickBox[box]
  if not rows then
    local avg, n = nil, 0
    if C.BoxAverage then avg, n = C.BoxAverage(box) end
    return n >= 3 and avg or nil
  end
  local v = 0
  for _, r in ipairs(rows) do v = v + worth(r[1]) * (r[2] / 10000) * (r[3] or 1) end
  return v
end

function PG.Value(id)
  local d = data()[id]
  local v = worth(id)
  if d and d.k == "box" then local inside = PG.Inside(id) or 0; if inside > v then return inside, true end end
  return v, false
end

function PG.Levels(id)
  local d = data()[id]
  if not d then return nil end
  if d.lv then return d.lv[1], d.lv[2] end
  local lv = {}
  for npc, ch in pairs(d.m) do
    local m = mobs()[npc]
    if m and ch >= 300 then lv[#lv + 1] = m[2]; lv[#lv + 1] = m[3] end
  end
  if #lv == 0 then return nil end
  table.sort(lv)
  local lo, hi = lv[math.max(1, math.floor(#lv * 0.1))], lv[math.max(1, math.ceil(#lv * 0.9))]
  return lo, hi
end

function PG.Zones(id)
  local out = {}
  for _, z in ipairs(data()[id] and data()[id].zones or {}) do out[#out + 1] = C.Hot and C.Hot.ZoneName and C.Hot.ZoneName(z) or ("zone " .. z) end
  return out
end

function PG.From(id)
  local d = data()[id]
  if d and d.by == "open" then
    local z = PG.Zones(id)
    if #z == 0 then return "locked chest" end
    return "locked chest: " .. z[1] .. (z[2] and (", " .. z[2]) or "") .. (#z > 2 and (" and " .. (#z - 2) .. " more") or "")
  end
  local lo, hi = PG.Levels(id)
  if not lo then return "" end
  return string.format(d.by == "kill" and "from kills, mobs %d to %d" or "from pockets, mobs %d to %d", lo, hi)
end
function PG.Best(id)
  local d = data()[id]
  local best = 0
  for _, ch in pairs(d and d.m or {}) do if ch > best then best = ch end end
  return best / 10000
end

function PG.List(kind)
  local out = {}
  for id, d in pairs(data()) do
    if d.k == kind then
      local v, inside = PG.Value(id)
      out[#out + 1] = { id = id, v = v, inside = inside }
    end
  end

  local rank = { kill = 2, open = 3 }
  table.sort(out, function(a, b)
    local ra, rb = rank[data()[a.id].by or ""] or 1, rank[data()[b.id].by or ""] or 1
    if ra ~= rb then return ra < rb end
    if a.v ~= b.v then return a.v > b.v end
    return a.id < b.id
  end)
  return out
end



function PG.Chance(npc, id)
  local d = data()[id]
  local c = d and d.m[npc]
  return c and c / 10000 or nil
end

function PG.PerPick(npc)
  local v = 0
  for id, d in pairs(data()) do
    local c = d.m[npc]
    if c then v = v + (c / 10000) * (PG.Value(id)) end
  end
  local P = C.Pockets
  local e = P and P.DB().loot[npc]
  local m = e and e.money
  if m and (m.count or 0) > 0 and (e.picks or 0) > 0 then v = v + (m.total / m.count) * ((m.seen or m.count) / e.picks) end
  return v
end

function PG.Carriers(maxLevel)
  local chosen = PG.Chosen()
  local by = {}
  for id in pairs(chosen) do
    local d = data()[id]
    if d then
      local v = PG.Value(id)
      for npc, c in pairs(d.m) do
        local m = mobs()[npc]
        if m and (not maxLevel or m[2] <= maxLevel) then
          local r = by[npc]
          if not r then
            local area = tonumber((m[5] or ""):match("^(%-?%d+):"))
            r = { npc = npc, name = m[1], lo = m[2], hi = m[3], elite = m[4], area = area, goal = 0, has = {} }
            by[npc] = r
          end
          r.goal = r.goal + v * c / 10000
          r.has[#r.has + 1] = { id = id, chance = c / 10000 }
        end
      end
    end
  end
  local out = {}
  for _, r in pairs(by) do
    table.sort(r.has, function(a, b) return a.chance > b.chance end)
    out[#out + 1] = r
  end
  table.sort(out, function(a, b) if a.goal ~= b.goal then return a.goal > b.goal end return a.npc < b.npc end)
  return out
end




function PG.PocketLines(npc)
  local list = {}
  for id, d in pairs(data()) do
    local c = d.m[npc]
    if c then local v, inside = PG.Value(id); list[#list + 1] = { id = id, c = c / 10000, v = v, inside = inside } end
  end
  if #list == 0 then return {} end
  table.sort(list, function(a, b) if a.c * a.v ~= b.c * b.v then return a.c * a.v > b.c * b.v end return a.id < b.id end)
  local e = C.Pockets and C.Pockets.DB().loot[npc]
  local picks = e and e.picks or 0
  local out = { "", "|cffffa10fWhat's in its pockets|r" .. (picks > 0 and ("|cff9d9d9d  (you: " .. picks .. (picks == 1 and " pick" or " picks") .. ")|r") or "") }
  for i = 1, math.min(8, #list) do
    local x = list[i]
    local seen = e and e.items and e.items[x.id] and e.items[x.id].seen or 0
    local mine = picks > 0 and (seen > 0 and string.format("|cff7cfc00%d (%s)|r", seen, C.Pct(seen / picks)) or "|cff9d9d9dnone yet|r") or ""
    out[#out + 1] = string.format("  |T%s:12:12:0:0:64:64:5:59:5:59|t %s   %s   |cffffd24a%s%s|r   %s", PG.Icon(x.id), PG.Name(x.id), C.Pct(x.c),
      C.Money(math.floor(x.v + 0.5)), x.inside and " inside" or "", mine)
  end
  return out
end




function PG.ChestValue(c)
  local v = 0
  for _, r in ipairs(c[3] or {}) do v = v + worth(r[1]) * (r[2] / 10000) * (r[3] or 1) end
  return v
end
local BOXNAME = { [16882] = "Battered", [16883] = "Worn", [16884] = "Sturdy", [16885] = "Heavy" }
function PG.Dungeons(maxLevel)
  local by = {}
  local function isDungeon(area)
    local z = area and C.ZoneInfo and C.ZoneInfo(area)
    return z and (z.inst or 0) > 0
  end
  for npc, m in pairs(mobs()) do
    local area = tonumber((m[5] or ""):match("^(%-?%d+):"))
    if area and isDungeon(area) then
      local d = by[area]
      if not d then d = { area = area, lo = m[2], hi = m[3], mobs = 0, per = 0, box = {}, best = nil }; by[area] = d end
      d.lo, d.hi = math.min(d.lo, m[2]), math.max(d.hi, m[3])
      local per = PG.PerPick(npc)
      d.mobs = d.mobs + 1; d.per = d.per + per
      if not d.best or per > d.best.per then d.best = { npc = npc, name = m[1], per = per } end
      for box in pairs(BOXNAME) do
        local c = PG.Chance(npc, box)
        if c then d.box[box] = (d.box[box] or 0) + c end
      end
    end
  end
  local out = {}
  for area, d in pairs(by) do
    if not maxLevel or d.lo <= maxLevel then
      d.per = d.per / math.max(1, d.mobs)
      local bb, bc = nil, 0
      for box, c in pairs(d.box) do if c > bc then bb, bc = box, c end end
      d.boxId, d.boxChance = bb, bb and (bc / d.mobs) or 0
      d.boxName = bb and BOXNAME[bb] or nil
      d.name = (C.Hot and C.Hot.ZoneName and C.Hot.ZoneName(area)) or ("zone " .. area)
      d.chests = {}
      for _, c in ipairs(C.Data.pickChests or {}) do
        for _, a in ipairs(c[2]) do if a == area then d.chests[#d.chests + 1] = { name = c[1], v = PG.ChestValue(c) } end end
      end
      table.sort(d.chests, function(a, b) return a.v > b.v end)
      if C.Runs then local _, _, hour, n = C.Runs.Average(C.Runs.Of(d.name)); d.hour, d.runs = hour, n end
      out[#out + 1] = d
    end
  end
  table.sort(out, function(a, b) if a.per ~= b.per then return a.per > b.per end return a.area < b.area end)
  return out
end




function PG.FarmStats(id)
  local s = C.session
  local d0 = data()[id]
  if d0 and d0.by == "kill" then
    local got, kills = s and s.items and s.items[id] or 0, s and s.kills or 0
    return got, got > 0 and kills > 0 and got / kills or nil, kills
  elseif d0 and d0.by == "open" then
    local got = 0
    for _, oid in ipairs(d0.ids or {}) do got = got + (s and s.opens and s.opens[oid] or 0) end
    return got, nil, 0
  end
  local pk = s and s.pk
  if not pk then return 0, nil, 0 end
  local got = (pk.items and pk.items[id]) or 0
  local seen = (pk.seen and pk.seen[id]) or 0
  local d = data()[id]
  local picks = 0
  for npc, n in pairs(pk.byNpc or {}) do
    local own = C.Pockets and C.Pockets.DB().loot[npc]
    if (d and d.m[npc]) or (own and own.items and own.items[id]) then picks = picks + n end
  end
  if picks == 0 and not d then picks = pk.picks or 0 end
  return got, picks > 0 and (seen / picks) or nil, picks
end


local cacheMap, cacheVer, cachePts


local function addPoint(list, grid, n, w, npc, chest)
  local M = chest and PG.CHEST_MERGE or PG.MERGE
  local gn, gw = math.floor(n / M), math.floor(w / M)
  for a = gn - 1, gn + 1 do
    local row = grid[a]
    if row then
      for b = gw - 1, gw + 1 do
        for _, p in ipairs(row[b] or {}) do
          local dn, dw = p.n - n, p.w - w
          if dn * dn + dw * dw < M * M then
            for _, k in ipairs(p.npcs) do if k == npc then return end end
            p.npcs[#p.npcs + 1] = npc
            return
          end
        end
      end
    end
  end
  local p = { n = n, w = w, npc = npc, npcs = { npc }, chest = chest }
  list[#list + 1] = p
  grid[gn] = grid[gn] or {}
  grid[gn][gw] = grid[gn][gw] or {}
  table.insert(grid[gn][gw], p)
end

function PG.Points(map)
  local ownVer = C.Pockets and C.Pockets.DB().myVer or 0
  if cacheMap == map and cacheVer == ver .. ":" .. ownVer and cachePts then return cachePts end
  local list, grid = {}, {}
  local R, H = C.Route, C.Hot
  if map and R and R.World and H and H.MapFor then
    local seen = {}
    local function spots(npc)
      if seen[npc] then return end
      seen[npc] = true
      local m = mobs()[npc]
      for part in tostring(m and m[5] or ""):gmatch("[^/]+") do
        local area, rest = part:match("^(%-?%d+):(.*)$")
        if area and rest ~= "" and H.MapFor(tonumber(area)) == map then
          for x, y in rest:gmatch("([%d.]+),([%d.]+)") do
            local n, w = R.World(map, tonumber(x) / 100, tonumber(y) / 100)
            if n then addPoint(list, grid, n, w, npc) end
          end
        end
      end

      local own = C.Pockets and C.Pockets.DB().loot[npc]
      for _, l in ipairs(own and own.locs or {}) do
        if l.m == map then
          local n, w = R.World(map, l.x, l.y)
          if n then addPoint(list, grid, n, w, npc) end
        end
      end
    end
    for id in pairs(PG.Chosen()) do
      local d = data()[id]
      for npc in pairs(d and d.m or {}) do spots(npc) end

      for npc, e in pairs(C.Pockets and C.Pockets.DB().loot or {}) do
        if e.items and e.items[id] then spots(npc) end
      end
    end

    local _, _, cont = R.World(map, 0.5, 0.5)
    local cgrid = {}
    for id in pairs(PG.Chosen()) do
      local sp = data()[id] and data()[id].spots
      for n, w in tostring(sp and cont and sp[cont] or ""):gmatch("(%-?%d+),(%-?%d+)") do addPoint(list, cgrid, tonumber(n), tonumber(w), id, true) end
    end
  end
  cacheMap, cacheVer, cachePts = map, ver .. ":" .. ownVer, list
  return list
end

PG.recent = {}

function PG.NoteOpen(oid)
  local ours
  for _, d in pairs(data()) do if d.ids then for _, k in ipairs(d.ids) do if k == oid then ours = true end end end end
  if not ours then return end
  local s = C.session
  if s and not s.paused then s.opens = s.opens or {}; s.opens[oid] = (s.opens[oid] or 0) + 1 end
  PG.NotePick(true)
end
function PG.NotePick(chest)
  local R = C.Route
  if not (R and R.Player and R.World) then return end
  local map, x, y = R.Player()
  if not map then return end
  local n, w = R.World(map, x, y)
  if not n then return end
  PG.recent[#PG.recent + 1] = { map = map, n = n, w = w, t = GetTime and GetTime() or 0, chest = chest or nil }
  if #PG.recent > 200 then table.remove(PG.recent, 1) end
end
local function refill() return (C.Pockets and C.Pockets.REFILL) or 600 end
function PG.Emptied(map, p)
  local now = GetTime and GetTime() or 0
  for i = #PG.recent, 1, -1 do
    local r = PG.recent[i]
    if now - r.t >= (r.chest and PG.CHEST_BACK or refill()) then table.remove(PG.recent, i)
    elseif r.map == map and (r.chest or false) == (p.chest or false) then
      local dn, dw = r.n - p.n, r.w - p.w
      local reach = r.chest and PG.CHEST_MERGE or PG.EMPTY
      if dn * dn + dw * dw <= reach * reach then return true end
    end
  end
  return false
end

function PG.NearYou()
  local R = C.Route
  if not (R and R.Player and R.World) or PG.Count() == 0 then return nil end
  local map, x, y = R.Player()
  if not map then return nil end
  local pn, pw = R.World(map, x, y)
  if not pn then return nil end
  local n, best = 0, nil
  for _, p in ipairs(PG.Points(map)) do
    if not PG.Emptied(map, p) then
      local dn, dw = p.n - pn, p.w - pw
      local d = math.sqrt(dn * dn + dw * dw)
      if d <= PG.NEAR then n = n + 1 end
      if not best or d < best then best = d end
    end
  end
  return n, best
end


local pool = {}
local function tip(self)
  local p = self.p
  if not (p and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if p.chest then
    for _, id in ipairs(p.npcs) do GameTooltip:AddLine(PG.Name(id), 1, 0.82, 0.3) end
    GameTooltip:AddLine("A locked chest can be here. They move between their spots, so not every one is up at once. Point at the chest for the Lockpicking it takes.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
    return
  end
  local own = C.Pockets and C.Pockets.DB().loot or {}
  local function name(npc) local m = mobs()[npc]; return (m and m[1]) or (own[npc] and own[npc].name) or "A mob with pockets" end
  if #(p.npcs or {}) < 2 then
    GameTooltip:AddLine(name(p.npc), 1, 0.82, 0.3)
    for id in pairs(PG.Chosen()) do
      local c = PG.Chance(p.npc, id)
      if c then GameTooltip:AddDoubleLine(PG.Name(id), C.Pct(c) .. " of picks", 1, 1, 1, 0.8, 0.8, 0.8) end
    end
  else

    local list = {}
    for _, npc in ipairs(p.npcs) do
      local best, what
      for id in pairs(PG.Chosen()) do
        local c = PG.Chance(npc, id)
        if c and (not best or c > best or (c == best and id < what)) then best, what = c, id end
      end
      list[#list + 1] = { npc = npc, c = best or 0, what = what }
    end
    table.sort(list, function(x, y) if x.c ~= y.c then return x.c > y.c end return x.npc < y.npc end)
    GameTooltip:AddLine("Pockets around here", 1, 0.82, 0.3)
    for i = 1, math.min(#list, 5) do
      local e = list[i]
      GameTooltip:AddDoubleLine(name(e.npc), e.what and (C.Pct(e.c) .. " " .. PG.Name(e.what)) or "", 1, 1, 1, 0.8, 0.8, 0.8)
    end
    if #list > 5 then GameTooltip:AddLine("and " .. (#list - 5) .. " more kinds", 0.7, 0.7, 0.7) end
  end
  GameTooltip:AddLine("A spot where pockets are known to be. After a pick, the marks here go for 10 minutes.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end
local function pin(i)
  local b = pool[i]
  if not b then
    b = CreateFrame("Frame", nil, Minimap)
    b:SetSize(PG.SIZE, PG.SIZE)
    b.tex = b:CreateTexture(nil, "ARTWORK", nil, 3); b.tex:SetAllPoints()
    b.tex:SetTexture((C.Pockets and C.Pockets.ICON) or "Interface\\Icons\\INV_Misc_Bag_11")
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if b.CreateMaskTexture then
      local m = b:CreateMaskTexture()
      if m and m.SetTexture and b.tex.AddMaskTexture then
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(b.tex); b.tex:AddMaskTexture(m)
      end
    end
    b.ring = b:CreateTexture(nil, "OVERLAY"); b.ring:SetPoint("CENTER"); b.ring:SetSize(PG.SIZE + 6, PG.SIZE + 6)
    b.ring:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\fx_round"); b.ring:SetVertexColor(1, 0.75, 0.25); b.ring:SetAlpha(0.55)
    if b.ring.SetBlendMode then b.ring:SetBlendMode("ADD") end
    b:SetFrameLevel((Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 1) + 5)
    b:EnableMouse(true)
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pool[i] = b
  end
  return b
end
local function hideFrom(i) for k = i, #pool do pool[k]:Hide() end end
function PG._pool() return pool end
function PG.MarksOn()
  return PG.On() and C.settings.pickMarks ~= false and C.Pockets and C.Pockets.Active and C.Pockets.Active() and PG.Count() > 0
end
function PG.Update()
  if not (Minimap and PG.MarksOn()) then hideFrom(1); return end
  if IsResting and IsResting() then hideFrom(1); return end
  local R = C.Route
  local map, x, y = R.Player()
  if not map then hideFrom(1); return end
  local pn, pw = R.World(map, x, y)
  if not pn then hideFrom(1); return end
  local yr = (R.MinimapRadius and R.MinimapRadius()) or 233.3
  local half = (Minimap:GetWidth() or 140) / 2
  local scale = half / yr
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local rot = GetCVar and GetCVar("rotateMinimap") == "1"
  local facing = rot and GetPlayerFacing and GetPlayerFacing() or 0
  local i = 0
  for _, p in ipairs(PG.Points(map)) do
    local dn, dw = p.n - pn, p.w - pw
    if dn > -yr * 1.5 and dn < yr * 1.5 and dw > -yr * 1.5 and dw < yr * 1.5 and not PG.Emptied(map, p) then
      local dist = math.sqrt(dn * dn + dw * dw)
      local b = math.atan2(dw, dn) - facing
      local sx, sy = -math.sin(b) * dist * scale, math.cos(b) * dist * scale
      local inside
      if square then inside = math.abs(sx) <= half - 4 and math.abs(sy) <= half - 4 else inside = dist * scale <= half - 4 end
      if inside then
        i = i + 1
        local f = pin(i)
        f.p = p
        if f.chest ~= (p.chest or false) then
          f.chest = p.chest or false
          f.tex:SetTexture(p.chest and PG.CHEST_ICON or (C.Pockets and C.Pockets.ICON) or "Interface\\Icons\\INV_Misc_Bag_11")
        end
        f:ClearAllPoints(); f:SetPoint("CENTER", Minimap, "CENTER", sx, sy); f:Show()
      end
    end
  end
  hideFrom(i + 1)
end
do
  local acc = 0
  local driver = CreateFrame and CreateFrame("Frame")
  if driver then
    C.GuardScript(driver, "OnUpdate", "PickGoal:438", function(_, el)
      acc = acc + (el or 0)
      local turning = GetCVar and GetCVar("rotateMinimap") == "1"
      if acc < 0.2 and not (turning and acc >= 0.05) then return end
      acc = 0
      if not pcall(PG.Update) then hideFrom(1) end
    end)
  end
end


local W, ROWS = 560, 10
local f
local tab = "box"
local function txt(parent, size)
  local s = C.Text and C.Text(parent, "OVERLAY", "GameFontHighlight") or C.Text(parent, "OVERLAY", "GameFontHighlight")
  if size and C.Cos and C.Cos.Font then pcall(C.Cos.Font, s, size) end
  return s
end
local function btn(parent, label, w, h, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 22); b:SetText(label)
  b:SetScript("OnClick", fn)
  if C.Skin and C.Skin.Button then pcall(C.Skin.Button, b) end
  return b
end
local function build()
  f = CreateFrame("Frame", "KinaPickGoal", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetFrameStrata("DIALOG")
  if C.Skin and C.Skin.Frame then pcall(C.Skin.Frame, f, 24) end
  if not (C.Skin and C.Skin.On and C.Skin.On()) and f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 } })
  end
  if UISpecialFrames then table.insert(UISpecialFrames, "KinaPickGoal") end
  local handle = CreateFrame("Frame", nil, f)
  handle:SetPoint("TOPLEFT", 4, -2); handle:SetPoint("TOPRIGHT", -50, -2); handle:SetHeight(40)
  handle:SetFrameLevel(f:GetFrameLevel() + 20)
  if C.RestorePos then pcall(C.RestorePos, f, "pickGoal", "CENTER", 140, 40) end
  if C.MakeDraggable then C.MakeDraggable(f, "pickGoal", handle) end
  f.title = txt(f, 15); f.title:SetPoint("TOPLEFT", 22, -18); f.title:SetText("|cffffe1a1PICKPOCKET GOAL|r |cffb48cff(BETA)|r")
  f.count = txt(f, 11); f.count:SetPoint("TOPRIGHT", -54, -21); f.count:SetJustifyH("RIGHT")
  f.x = btn(f, "X", 24, 22, function() f:Hide() end); f.x:SetPoint("TOPRIGHT", -16, -14); f.x:SetFrameLevel(f:GetFrameLevel() + 50)
  f.tabs = {}
  for i, k in ipairs(PG.KINDS) do
    local b = btn(f, k[2], 92, 22, function() tab = k[1]; PG.Refresh() end)
    b:SetPoint("TOPLEFT", 22 + (i - 1) * 96, -44)
    if C.Skin and C.Skin.Tab then pcall(C.Skin.Tab, b) end
    f.tabs[k[1]] = b
  end
  f.none = btn(f, "None", 60, 22, function() PG.Clear() end); f.none:SetPoint("TOPRIGHT", -22, -44)
  f.rows = {}
  local colW = (W - 44 - 8) / 2
  for i = 1, ROWS * 2 do
    local col, r = math.floor((i - 1) / ROWS), (i - 1) % ROWS
    local row = CreateFrame("Button", nil, f)
    row:SetSize(colW, 30); row:SetPoint("TOPLEFT", 22 + col * (colW + 8), -72 - r * 32)
    local line = row:CreateTexture(nil, "BACKGROUND"); line:SetHeight(1); line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT")
    line:SetColorTexture(0.79, 0.59, 0.25, 0.25)
    row.on = row:CreateTexture(nil, "BACKGROUND"); row.on:SetAllPoints(); row.on:SetColorTexture(1, 0.75, 0.3, 0.10); row.on:Hide()
    row.ck = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"); row.ck:SetSize(20, 20); row.ck:SetPoint("LEFT", 0, 0)
    row.ck:SetScript("OnClick", function() if row.item then PG.Toggle(row.item) end end)
    row:SetScript("OnClick", function() if row.item then PG.Toggle(row.item) end end)
    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT", 24, 0)
    row.price = txt(row, 11); row.price:SetPoint("RIGHT", -4, 0); row.price:SetJustifyH("RIGHT")
    row.name = txt(row, 12); row.name:SetPoint("LEFT", 50, 6); row.name:SetPoint("RIGHT", row.price, "LEFT", -6, 6); row.name:SetJustifyH("LEFT")
    if row.name.SetWordWrap then row.name:SetWordWrap(false) end
    row.sub = txt(row, 9); row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1); row.sub:SetTextColor(0.62, 0.58, 0.5)
    row:SetScript("OnEnter", function(self)
      if not (self.item and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if self.item < 0 then
        GameTooltip:AddLine(PG.Name(self.item), 1, 0.82, 0.3)
        GameTooltip:AddLine("Locked chests in " .. table.concat(PG.Zones(self.item), ", ") .. ".", 1, 1, 1, true)
        GameTooltip:AddLine(next(data()[self.item].spots or {}) and "Pick it and its spots outside dungeons show on your minimap." or "Inside dungeons the game gives no position, so these get no minimap mark.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
        return
      end
      if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) else GameTooltip:AddLine(PG.Name(self.item)) end
      local c = PG.Best(self.item)
      if c > 0 then GameTooltip:AddLine(string.format("Up to %s of picks, on the mobs that carry it most.", C.Pct(c)), 0.8, 0.8, 0.8, true) end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.rows[i] = row
  end
  f.foot = txt(f, 10); f.foot:SetPoint("TOPLEFT", 24, -72 - ROWS * 32 - 6); f.foot:SetWidth(W - 48); f.foot:SetJustifyH("LEFT")
  f.foot:SetTextColor(0.7, 0.66, 0.58)
  f.foot:SetText("Prices are your auction house's cheapest listing right now (vendor price when nobody lists it). A box shows what's inside it on average. Your picks show on Hot mobs, the widget's Pockets button and the minimap. Lockboxes come from kills, so they get no minimap marks; locked chests do, outside dungeons.")
  f:SetSize(W, 72 + ROWS * 32 + 66)
  f:SetScript("OnShow", function() PG.Refresh() end)
  return f
end
function PG.Refresh()
  if not (f and f:IsShown()) then return end
  local chosen = PG.Chosen()
  local n = PG.Count()
  f.count:SetText(n == 0 and "|cff9d9d9dnothing picked|r" or (n .. " picked"))
  for k, b in pairs(f.tabs) do
    if b.LockHighlight then if k == tab then b:LockHighlight() else b:UnlockHighlight() end end
    local c = 0
    for id, v in pairs(chosen) do if v and data()[id] and data()[id].k == k then c = c + 1 end end
    for _, kk in ipairs(PG.KINDS) do if kk[1] == k then b:SetText(kk[2] .. (c > 0 and (" (" .. c .. ")") or "")) end end
  end
  local list = PG.List(tab)
  for i, row in ipairs(f.rows) do
    local it = list[i]
    if it then
      row.item = it.id
      row.icon:SetTexture(PG.Icon(it.id))
      row.name:SetText(PG.Name(it.id))
      row.sub:SetText(PG.From(it.id))
      if C.Shrink then C.Shrink(row.sub, row:GetWidth() - 54) end
      row.price:SetText(it.v > 0 and ("|cffffd24a" .. C.Money(math.floor(it.v + 0.5)) .. (it.inside and " inside" or "") .. "|r") or "|cff9d9d9dno price yet|r")
      row.ck:SetChecked(chosen[it.id] and true or false)
      row.on:SetShown(chosen[it.id] and true or false)
      row:Show()
    else row.item = nil; row:Hide() end
  end
end
function PG.Open(which)
  if not f then build() end
  if which then tab = which end
  f:Show(); if C.RaiseKina then C.RaiseKina(f) else f:Raise() end
  PG.Refresh()
end
function PG.Shown() return f and f:IsShown() or false end
function PG.Frame() return f end
