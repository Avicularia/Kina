-- Kina







local ADDON, C = ...
local GetItemInfo, GetItemIcon = C.GetItemInfo, C.GetItemIcon
local MN = {}
C.MinimapNodes = MN


MN.NEAR_ALPHA = 0.2


MN.ALPHA = 0.8









MN.SHOW_YARDS = 105
MN.WIDER = 1.21
MN.KEEP_YARDS = 10
MN.SIZE = 9




MN.MERGE = 16





MN.MERGE = 8
MN.SAME = 3

MN.COLOR = { [2770] = { 0.85, 0.45, 0.2 }, [2771] = { 0.75, 0.85, 0.75 }, [2775] = { 0.92, 0.92, 1 }, [2772] = { 0.8, 0.3, 0.25 },
  [2776] = { 1, 0.78, 0.2 }, [3858] = { 0.35, 0.65, 1 }, [7911] = { 0.8, 0.55, 1 }, [10620] = { 0.3, 0.9, 0.4 }, [11370] = { 0.45, 0.45, 0.5 } }
MN.MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"



MN.RICH_SIZE, MN.HEAVY_SIZE = 14, 18
MN.HEAVY_ICON = "Interface\\AddOns\\Kina\\Media\\Nodes\\heavy_crystal"
MN.GLOW = "Interface\\AddOns\\Kina\\Media\\Nodes\\heavy_glow"
MN.HEAVY_GLOW = { 0.66, 0.36, 1 }


MN.LOTUS = { [13468] = true }
MN.LOTUS_SIZE = 18
MN.LOTUS_GLOW_TEX = "Interface\\AddOns\\Kina\\Media\\Nodes\\lotus_glow"
MN.LOTUS_GLOW = { 1, 0.78, 0.2 }
MN.TICK = 0.1


local function on() return not (C.settings and C.settings.minimapNodes == false) end

MN.CITY = { [1453] = true, [1455] = true, [1457] = true, [1454] = true, [1456] = true, [1458] = true }


local byItem
local function nodeOf(item)
  if not byItem then
    byItem = {}
    for oid, n in pairs(C.Gather and C.Gather.NODES or {}) do

      local cur = byItem[n[4]]

      if not n[1]:find("^Ooze") and not n[1]:find("^Wilted") and not n[1]:find("^Stunted") and (not cur or n[3] < cur.skill) then byItem[n[4]] = { name = n[1], prof = n[2], skill = n[3], oid = oid } end
    end
  end
  return byItem[item]
end
MN.NodeOf = nodeOf


local byRich
local function richOf(item)
  if not byRich then
    byRich = {}
    for oid, n in pairs(C.Gather and C.Gather.NODES or {}) do
      if n[1]:find("^Rich ") then byRich[n[4]] = { name = n[1], prof = n[2], skill = n[3], oid = oid } end
    end
  end
  return byRich[item]
end
MN.RichOf = richOf
local function nodeFor(item, rich)
  if rich then return richOf(item) or nodeOf(item) end
  return nodeOf(item)
end
MN.NodeFor = nodeFor

local bySpecial = {}
local function specialOf(oid)
  local c = bySpecial[oid]
  if c == nil then
    local n = C.Gather and C.Gather.NODES[oid]
    c = n and { name = n[1], prof = n[2], skill = n[3], oid = oid } or false
    bySpecial[oid] = c
  end
  return c or nil
end
MN.SpecialOf = specialOf

local function skillOf(prof)
  if C.GatherSkill then return C.GatherSkill(prof) end
  local p = C.char and C.char.prof
  return p and tonumber(p[prof]) or nil
end


local cache = {}




local function learned(map)
  C.db.nodeLearn = type(C.db.nodeLearn) == "table" and C.db.nodeLearn or {}
  return C.db.nodeLearn[map]
end




MN.MODES = { level = true, price = true, manual = true }
MN.MAXSKILL = 300
function MN.ItemsOf(prof)
  local out, seen = {}, {}
  for _, n in pairs(C.Gather and C.Gather.NODES or {}) do
    if n[2] == prof and not seen[n[4]] then
      local b = nodeOf(n[4])
      if b then seen[n[4]] = true; out[#out + 1] = { item = n[4], name = b.name, skill = b.skill, prof = prof } end
    end
  end
  table.sort(out, function(a, b) if a.skill ~= b.skill then return a.skill < b.skill end return a.name < b.name end)
  return out
end
function MN.Skill(prof) return skillOf(prof) end

function MN.Color(skill, req)
  if not skill or skill < req then return "r" end
  if skill >= MN.MAXSKILL then return "gr" end
  if skill < req + 25 then return "o" elseif skill < req + 50 then return "y" elseif skill < req + 100 then return "g" end
  return "gr"
end
MN.COLORS = { o = { 1, 0.54, 0.12 }, y = { 1, 0.88, 0.29 }, g = { 0.31, 0.88, 0.23 }, gr = { 0.54, 0.54, 0.54 }, r = { 0.88, 0.19, 0.16 } }

function MN.Price(item)
  local best, where, old
  local cp = C.CraftPrices
  if cp and cp.Sells then
    local ok, list = pcall(cp.Sells, item)
    for _, sl in ipairs(ok and list or {}) do
      if sl.price and (not best or sl.price > best) then best, where, old = sl.price, sl.where, sl.old end
    end
  end
  if not best then
    local sell = GetItemInfo and select(11, GetItemInfo(item))
    if tonumber(sell) and sell > 0 then best, where = sell, "vendor" end
  end
  return best, where, old
end
local function cfg(prof)
  C.db.gather = type(C.db.gather) == "table" and C.db.gather or {}
  local g = C.db.gather[prof]
  if type(g) ~= "table" then g = { mode = "level", pick = {} }; C.db.gather[prof] = g end
  if not MN.MODES[g.mode] then g.mode = "level" end
  if type(g.pick) ~= "table" then g.pick = {} end
  return g
end
MN.Cfg = cfg
MN.ver = 0
function MN.Changed() MN.ver = MN.ver + 1; for k in pairs(cache) do cache[k] = nil end; if C.GatherPicker then if C.GatherPicker.MarkDirty then C.GatherPicker.MarkDirty() end; if C.GatherPicker.Refresh then pcall(C.GatherPicker.Refresh) end end end


function MN.RefreshNow()
  MN.ver = MN.ver + 1
  for k in pairs(cache) do cache[k] = nil end
  if MN.Update then pcall(MN.Update) end
end
function MN.SetMode(prof, mode)
  if not MN.MODES[mode] then return end
  local g = cfg(prof)
  if mode == "manual" and g.mode ~= "manual" and not next(g.pick) then
    for item in pairs(MN.Allowed(prof)) do g.pick[item] = true end
  end
  g.mode = mode; MN.Changed()
end
function MN.Toggle(prof, item, only)
  local g = cfg(prof)
  if g.mode ~= "manual" then
    local cur = MN.Allowed(prof)
    g.pick = {}; for i in pairs(cur) do g.pick[i] = true end
    g.mode = "manual"
  end
  if only then g.pick = { [item] = true } else g.pick[item] = not g.pick[item] or nil end
  MN.Changed()
end
function MN.SetAll(prof, on)
  local g = cfg(prof)
  g.mode = "manual"; g.pick = {}
  if on then for _, it in ipairs(MN.ItemsOf(prof)) do g.pick[it.item] = true end end
  MN.Changed()
end

function MN.HandedOver(prof)
  local g = cfg(prof)
  local sk = C.char and C.char.prof and tonumber(C.char.prof[prof])
  return g.mode == "level" and sk ~= nil and sk >= MN.MAXSKILL
end
local allowCache = {}
function MN.Allowed(prof)
  local g = cfg(prof)
  local sk = skillOf(prof)
  local bucket = math.floor((C.Now and C.Now() or 0) / 300)
  local key = g.mode .. ":" .. tostring(sk) .. ":" .. MN.ver .. ":" .. (g.mode == "price" and bucket or 0)
  local c = allowCache[prof]
  if c and c.key == key then return c.set end
  local set = {}
  local items = MN.ItemsOf(prof)
  if g.mode == "manual" or MN.HandedOver(prof) then
    for _, it in ipairs(items) do if g.pick[it.item] then set[it.item] = true end end
  elseif g.mode == "level" then
    for _, it in ipairs(items) do
      local col = MN.Color(sk, it.skill)
      if col == "o" or col == "y" or col == "g" then set[it.item] = true end
    end
  else
    local can = {}
    for _, it in ipairs(items) do if sk and sk >= it.skill then can[#can + 1] = { item = it.item, p = MN.Price(it.item) or 0 } end end
    table.sort(can, function(a, b) return a.p > b.p end)
    for i = 1, math.min(10, #can) do set[can[i].item] = true end
  end
  allowCache[prof] = { key = key, set = set }
  return set
end

function MN.Points(map)
  if MN.CITY[map] then return {} end
  local skills = (skillOf("Mining") or -1) .. ":" .. (skillOf("Herbalism") or -1) .. ":" .. MN.ver .. ":" .. math.floor((C.Now and C.Now() or 0) / 300)
  local c = cache[map]
  if c and c.skills == skills then return c.list end
  local list = {}
  local pts = C.Data and C.Data.nodePoints
  local area = C.Data and C.Data.nodeGridMap and C.Data.nodeGridMap[map]
  local R = C.Route
  for key, str in pairs(pts and area and pts[area] or {}) do
    local item, rich, soid = C.Gather.KeyOf(key)
    local n = soid and specialOf(soid) or nodeFor(item, rich)
    local mine = n and skillOf(n.prof)
    local need = (n and n.skill) or (rich and 275) or 999
    if mine and mine >= need and MN.Allowed(n.prof)[item] then
      for x, y in str:gmatch("(%d+),(%d+)") do
        local fx, fy = tonumber(x) / 1000, tonumber(y) / 1000
        local wn, ww
        if R and R.World then wn, ww = R.World(map, fx, fy) end
        local col = MN.COLOR[item] or (n and n.prof == "Herbalism" and { 0.55, 1, 0.45 }) or { 1, 0.85, 0.4 }
        if wn then list[#list + 1] = { item = item, rich = rich, heavy = soid and true or nil, lotus = MN.LOTUS[item], n = wn, w = ww, node = n, need = need, rr = col[1], rg = col[2], rb = col[3] } end
      end
    end
  end
  for _, e in ipairs(learned(map) or {}) do
    local item, rich = e[1], e[4] == 1


    local n = MN.Shown(e) and nodeFor(item, rich)
    local mine = n and skillOf(n.prof)
    local need = (n and n.skill) or (rich and 275) or 999
    if mine and mine >= need and MN.Allowed(n.prof)[item] then
      local wn, ww
      if R and R.World then wn, ww = R.World(map, e[2] / 1000, e[3] / 1000) end
      local col = MN.COLOR[item] or (n and n.prof == "Herbalism" and { 0.55, 1, 0.45 }) or { 1, 0.85, 0.4 }
      if wn then list[#list + 1] = { item = item, rich = rich, lotus = MN.LOTUS[item], n = wn, w = ww, node = n, need = need, rr = col[1], rg = col[2], rb = col[3], learned = true } end
    end
  end


  table.sort(list, function(x, y)
    if x.need ~= y.need then return x.need > y.need end
    if x.rich ~= y.rich then return x.rich and true or false end
    return x.item < y.item
  end)
  local spots, m2, s2 = {}, MN.MERGE * MN.MERGE, MN.SAME * MN.SAME
  for _, p in ipairs(list) do


    local home, twice
    for _, sp in ipairs(spots) do
      local dn, dw = sp.n - p.n, sp.w - p.w
      local d2 = dn * dn + dw * dw
      if d2 <= m2 then
        local has = sp.item == p.item and sp.rich == p.rich and sp.node == p.node
        for _, o in ipairs(sp.also) do if o.item == p.item and o.rich == p.rich and o.node == p.node then has = true end end
        if has then
          if d2 <= s2 then twice = true; break end
        elseif not home then home = sp end
      end
    end
    if twice then

    elseif home then
      home.also[#home.also + 1] = p
    else
      p.also = {}
      spots[#spots + 1] = p
    end
  end
  cache[map] = { skills = skills, list = spots }
  return spots
end



function MN.Range()
  local d = C.db and C.db.dotYards
  if type(d) == "table" and #d >= 3 then
    local t = {}
    for i, v in ipairs(d) do t[i] = v end
    table.sort(t)
    return math.floor(t[math.floor((#t + 1) / 2)] * MN.WIDER + 0.5), #d
  end
  return math.floor(MN.SHOW_YARDS * MN.WIDER + 0.5), type(d) == "table" and #d or 0
end


local gone = {}




MN.TRACK = { Mining = { spell = 2580, tex = 136025, word = "mineral" }, Herbalism = { spell = 2383, tex = 133939, word = "herb" } }
local trackAt, trackSeen = -10, {}
function MN.Tracking(prof)
  local want = MN.TRACK[prof]
  if not want then return nil end
  local t = GetTime and GetTime() or 0
  if t - trackAt < 1 and trackSeen[prof] ~= nil then
    if trackSeen[prof] == "?" then return nil end
    return trackSeen[prof]
  end
  if t - trackAt >= 1 then trackAt = t; trackSeen = {} end
  local function is(name, tex, spell)
    if C.Plain then name, tex, spell = C.Plain(name), C.Plain(tex), C.Plain(spell) end
    if tonumber(spell) == want.spell or tonumber(tex) == want.tex then return true end
    return type(name) == "string" and name:lower():find(want.word, 1, true) ~= nil
  end
  local known, on = false, false
  local CM = C_Minimap
  if CM and CM.GetNumTrackingTypes and CM.GetTrackingInfo then
    local ok, n = pcall(CM.GetNumTrackingTypes)
    for i = 1, (ok and tonumber(n)) or 0 do
      local ok2, a, b, c, _, _, f = pcall(CM.GetTrackingInfo, i)
      if ok2 then
        known = true
        if type(a) == "table" then if a.active and is(a.name, a.texture, a.spellID) then on = true end
        elseif c and is(a, b, f) then on = true end
      end
    end
  end
  if not known and GetTrackingTexture then
    local ok, tex = pcall(GetTrackingTexture)
    if ok then known = true; on = tex ~= nil and is(nil, tex, nil) end
  end
  if known then trackSeen[prof] = on else trackSeen[prof] = "?" end
  if not known then return nil end
  return on
end




MN.EDGE = 0.55
function MN.DimRange()
  local r = MN.Range()
  local yr = C.Route and C.Route.MinimapRadius and C.Route.MinimapRadius()
  if tonumber(yr) and yr > 0 and r > yr * MN.EDGE then r = yr * MN.EDGE end
  return r
end
function MN.Near(p, d)
  local key = math.floor(p.n + 0.5) .. ":" .. math.floor(p.w + 0.5)
  if p.node and MN.Tracking(p.node.prof) == false then gone[key] = nil; return false end
  local r = MN.DimRange()
  if gone[key] then
    if d > r + MN.KEEP_YARDS then gone[key] = nil end
  elseif d <= r then gone[key] = true end
  return gone[key] or false
end
function MN._forget() gone = {} end


function MN.Dot()
  local map, x, y = C.Route.Player()
  local pn, pw
  if map then pn, pw = C.Route.World(map, x, y) end
  if not (pn and pw) then C.Print("no position here."); return end
  local best
  for _, p in ipairs(MN.Points(map)) do
    for _, q in ipairs({ p, unpack(p.also or {}) }) do
      local d = math.sqrt((q.n - pn) ^ 2 + (q.w - pw) ^ 2)
      if not best or d < best then best = d end
    end
  end
  if not best or best > 200 then C.Print("no spawn spot Kina knows within 200 yards of you."); return end
  C.db.dotYards = type(C.db.dotYards) == "table" and C.db.dotYards or {}
  local t = C.db.dotYards
  t[#t + 1] = math.floor(best + 0.5)
  while #t > 9 do table.remove(t, 1) end
  local r, n = MN.Range()
  gone = {}
  if n < 3 then
    C.Print(string.format("dot at %d yards. %d more and Kina uses your measured distance (icons dim at %d yards for now).", t[#t], 3 - n, r))
  else
    C.Print(string.format("dot at %d yards. Icons now dim at %d yards (the middle of your last %d, plus %d%%).", t[#t], r, n, math.floor((MN.WIDER - 1) * 100 + 0.5)))
  end
end
function MN.DotReset() if C.db then C.db.dotYards = nil end; gone = {}; C.Print("dot distance back to " .. MN.SHOW_YARDS .. " yards: icons dim at " .. (MN.Range()) .. ".") end


local pool, used = {}, 0
local function tip(self)
  local p = self.p
  if not (p and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local n = p.node
  local name = n and n.name or "Node"
  if p.heavy then
    GameTooltip:AddDoubleLine(name, (n and n.prof or "") .. " " .. p.need, MN.HEAVY_GLOW[1], MN.HEAVY_GLOW[2], MN.HEAVY_GLOW[3], 1, 0.82, 0)
    GameTooltip:AddLine("Can give Heavy Thorium Ore", 1, 1, 1)
  elseif p.lotus then
    GameTooltip:AddDoubleLine(name, (n and n.prof or "") .. " " .. p.need, MN.LOTUS_GLOW[1], MN.LOTUS_GLOW[2], MN.LOTUS_GLOW[3], 1, 0.82, 0)
    GameTooltip:AddLine("Rare spawn", 1, 1, 1)
  else
    GameTooltip:AddDoubleLine(name, (n and n.prof or "") .. " " .. p.need, 1, 1, 1, 1, 0.82, 0)
  end
  local you = n and skillOf(n.prof) or 0
  local s = p.need
  local bonus = n and C.char and C.char.profMod and tonumber(C.char.profMod[n.prof]) or 0
  GameTooltip:AddLine(string.format("|cffff8040%d|r |cffffff00%d|r |cff40c040%d|r |cff9d9d9d%d|r   (You: %d%s)", s, s + 25, s + 65, s + 100, you,
    bonus > 0 and string.format(" = %d |cff40c040+%d|r", you - bonus, bonus) or ""))
  if p.also and #p.also > 0 then
    local bits = {}
    for _, o in ipairs(p.also) do bits[#bits + 1] = ((o.node and o.node.name) or "?") .. " (" .. o.need .. ")" end
    GameTooltip:AddLine("Also spawns here: " .. table.concat(bits, ", "), 0.62, 0.62, 0.62, true)
  end
  GameTooltip:AddLine((C.CraftPrices and C.CraftPrices.LOGO_S or "") .. "|cffffcf55Kina|r")
  local y, how; if C.Gather and C.Gather.Yield then y, how = C.Gather.Yield(n and n.oid) end
  local shown = 0
  for id, per in pairs(y or {}) do
    local nm = (C.Item and C.Item(id) and C.Item(id).name) or (GetItemInfo and GetItemInfo(id)) or ("item " .. id)
    local mi = C.MarketItem and C.MarketItem(id)
    local price = mi and mi.m
    local left = per >= 1 and string.format("%s ×%.1f", nm, per) or string.format("%s %d%%", nm, math.floor(per * 100 + 0.5))
    GameTooltip:AddDoubleLine(left, price and C.Money(price) or "-", 0.85, 0.85, 0.85, 1, 1, 1)
    shown = shown + 1
  end
  local drops = C.Data and C.Data.nodeDrops and C.Data.nodeDrops[p.item]
  if drops then
    GameTooltip:AddLine("Rare drops", 1, 0.82, 0)
    for _, dr in ipairs(drops) do
      if not (y and y[dr[1]]) then
        local id = dr[1]
        local nm = (C.Item and C.Item(id) and C.Item(id).name) or (GetItemInfo and GetItemInfo(id)) or ("item " .. id)
        local mi = C.MarketItem and C.MarketItem(id)
        GameTooltip:AddDoubleLine(string.format("%s %d%%", nm, dr[2]), (mi and mi.m) and C.Money(mi.m) or "-", 0.85, 0.85, 0.85, 1, 1, 1)
      end
    end
  end
  if how == "est." and shown > 0 then GameTooltip:AddLine("|cff9d9d9dTypical gather; Kina learns yours as you mine|r") end
  GameTooltip:AddLine("|cff9d9d9dA spawn point: walk closer and the icon fades; the game's yellow dot shows there if it's up|r")
  GameTooltip:Show()
end
local function pin(i)
  local b = pool[i]
  if not b then
    b = CreateFrame("Frame", nil, Minimap)
    b:SetSize(MN.SIZE, MN.SIZE)
    b.tex = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if b.CreateMaskTexture then
      for _, t in ipairs({ b.tex }) do
        local m = b:CreateMaskTexture()
        if m and m.SetTexture and t.AddMaskTexture then m:SetTexture(MN.MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t)
        t:AddMaskTexture(m); b.mask = m end
      end
    end
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture(MN.GLOW)
    if b.glow.SetBlendMode then b.glow:SetBlendMode("BLEND") end
    b.glow:SetVertexColor(MN.HEAVY_GLOW[1], MN.HEAVY_GLOW[2], MN.HEAVY_GLOW[3])
    b.glow:SetPoint("CENTER")
    b.glow:Hide()
    if b.glow.CreateAnimationGroup then
      local ag = b.glow:CreateAnimationGroup()
      local a = ag and ag.CreateAnimation and ag:CreateAnimation("Alpha")
      if a and a.SetFromAlpha then
        a:SetFromAlpha(0.35); a:SetToAlpha(1); a:SetDuration(0.9)
        if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
        if ag.SetLooping then ag:SetLooping("BOUNCE") end
        b.pulse = ag
      end
    end
    b:SetFrameLevel((Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 1) + 4)
    b:EnableMouse(true)
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pool[i] = b
  end
  return b
end
local function hideFrom(i) for k = i, #pool do pool[k]:Hide() end end
function MN._pool() return pool end

function MN.Update()
  if not (on() and Minimap and C.Route and C.Route.Player) then hideFrom(1); return end


  if IsResting and IsResting() then hideFrom(1); return end
  local map, x, y = C.Route.Player()
  if not map then hideFrom(1); return end
  local list = MN.Points(map)
  if #list == 0 then hideFrom(1); return end
  local pn, pw = C.Route.World(map, x, y)
  if not pn then hideFrom(1); return end
  local yr = (C.Route.MinimapRadius and C.Route.MinimapRadius()) or 233.3
  local half = (Minimap:GetWidth() or 140) / 2
  local scale = half / yr
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local rot = GetCVar and GetCVar("rotateMinimap") == "1"
  local facing = rot and GetPlayerFacing and GetPlayerFacing() or 0
  local i = 0
  for _, p in ipairs(list) do
    local dn, dw = p.n - pn, p.w - pw
    if dn > -yr * 1.5 and dn < yr * 1.5 and dw > -yr * 1.5 and dw < yr * 1.5 then
      local dist = math.sqrt(dn * dn + dw * dw)
      local b = math.atan2(dw, dn) - facing
      local sx, sy = -math.sin(b) * dist * scale, math.cos(b) * dist * scale
      local inside
      if square then inside = math.abs(sx) <= half - 4 and math.abs(sy) <= half - 4 else inside = dist * scale <= half - 4 end

      local dmin = dist
      for _, q in ipairs(p.also or {}) do
        local qn, qw = q.n - pn, q.w - pw
        local qd = math.sqrt(qn * qn + qw * qw)
        if qd < dmin then dmin = qd end
      end
      local near = MN.Near(p, dmin)
      if inside then
        i = i + 1
        local f = pin(i)
        f.p = p
        local icon
        if p.heavy then icon = MN.HEAVY_ICON
        else icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(p.item)) or (GetItemIcon and GetItemIcon(p.item)) end
        if f.icon ~= icon then
          f.tex:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark"); f.icon = icon

          if p.heavy then f.tex:SetTexCoord(0, 1, 0, 1) else f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) end


          if f.mask and f.tex.RemoveMaskTexture and f.tex.AddMaskTexture then
            if p.heavy and not f.unmasked then f.tex:RemoveMaskTexture(f.mask); f.unmasked = true
            elseif not p.heavy and f.unmasked then f.tex:AddMaskTexture(f.mask); f.unmasked = nil end
          end
        end
        local sz = (p.heavy and MN.HEAVY_SIZE) or (p.lotus and MN.LOTUS_SIZE) or (p.rich and MN.RICH_SIZE) or MN.SIZE
        f:SetSize(sz, sz)
        if p.heavy or p.lotus then
          local kind = p.heavy and "heavy" or "lotus"
          if f.glowKind ~= kind then
            f.glowKind = kind
            local c = p.heavy and MN.HEAVY_GLOW or MN.LOTUS_GLOW
            f.glow:SetTexture(p.heavy and MN.GLOW or MN.LOTUS_GLOW_TEX); f.glow:SetVertexColor(c[1], c[2], c[3])
          end
          f.glow:SetSize(sz * 2, sz * 2); f.glow:Show()
          if f.pulse and not (f.pulse.IsPlaying and f.pulse:IsPlaying()) then f.pulse:Play() end
        elseif f.glow:IsShown() then
          f.glow:Hide()
          if f.pulse and f.pulse.Stop then f.pulse:Stop() end
        end
        f.tex:Show()
        f:SetAlpha(near and MN.NEAR_ALPHA or MN.ALPHA)


        if f.near ~= near then
          f.near = near
          if f.EnableMouse then f:EnableMouse(not near) end
          if near and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
        end
        f:ClearAllPoints()
        f:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
        f:Show()
      end
    end
  end
  hideFrom(i + 1)
end

do
  local acc = 0
  local driver = CreateFrame and CreateFrame("Frame")
  if driver then
    C.GuardScript(driver, "OnUpdate", "MinimapNodes:560", function(_, el)
      acc = acc + (el or 0)
      local turning = GetCVar and GetCVar("rotateMinimap") == "1"
      if acc < MN.TICK and not turning then return end
      acc = 0
      local ok = pcall(MN.Update)
      if not ok then hideFrom(1) end
    end)
  end
end
C.On("SKILL_LINES_CHANGED", function() cache = {} end)


MN.LEARN_NEAR = 15
MN.CONFIRM_NEAR = 6
local function knownNear(map, item, rich, wn, ww)
  local R = C.Route
  local function near(fx, fy)
    local a, b = R.World(map, fx, fy)
    return a and ((a - wn) ^ 2 + (b - ww) ^ 2) <= MN.LEARN_NEAR * MN.LEARN_NEAR
  end
  local area = C.Data and C.Data.nodeGridMap and C.Data.nodeGridMap[map]


  local z = C.Data and C.Data.nodePoints and area and C.Data.nodePoints[area]
  for k, str in pairs(z or {}) do
    if C.Gather.KeyOf(k) == item then
      for x, y in str:gmatch("(%d+),(%d+)") do if near(tonumber(x) / 1000, tonumber(y) / 1000) then return true end end
    end
  end
  for _, e in ipairs(learned(map) or {}) do
    if e[1] == item and (e[4] == 1) == rich and near(e[2] / 1000, e[3] / 1000) then
      local a, b = R.World(map, e[2] / 1000, e[3] / 1000)
      return e, math.sqrt((a - wn) ^ 2 + (b - ww) ^ 2)
    end
  end
  return false
end


function MN.ItemOfNode(oid, name)
  local G = C.Gather and C.Gather.NODES
  local n = G and oid and G[oid]
  if n then return n[4], n[1]:find("^Rich") ~= nil end
  if type(name) == "string" and G then
    local best
    for _, v in pairs(G) do if not v[1]:find("^Ooze") and name:find(v[1], 1, true) and (not best or #v[1] > #best[1]) then best = v end end
    if best then return best[4], best[1]:find("^Rich") ~= nil end
  end
end


function MN.Shown(e)
  local r = e[5]
  if r == nil or r == true then return true end
  if type(r) ~= "table" then return false end
  local k = 0
  for _ in pairs(r) do k = k + 1; if k >= 2 then return true end end
  return false
end
local function who(from) return (tostring(from or ""):match("^([^%-]+)") or ""):lower() end
function MN.Add(map, item, x, y, rich, share, from)
  if not (map and item and x and y) or MN.CITY[map] then return false end
  if not (C.Data and C.Data.nodeGridMap and C.Data.nodeGridMap[map]) then return false end
  local R = C.Route
  local wn, ww
  if R and R.World then wn, ww = R.World(map, x / 1000, y / 1000) end
  if not (wn and ww) then return false end
  local near, dist = knownNear(map, item, rich, wn, ww)
  if near then

    if type(near) == "table" and type(near[5]) == "table" then
      if not from then near[5] = true
      elseif not MN.Shown(near) and (dist or 99) <= MN.CONFIRM_NEAR then near[5][who(from)] = true end
      cache[map] = nil
    end
    return false
  end
  C.db.nodeLearn[map] = C.db.nodeLearn[map] or {}
  local l = C.db.nodeLearn[map]
  if #l >= 400 then

    local drop
    for i, e in ipairs(l) do if not MN.Shown(e) then drop = i; break end end
    if not drop then return false end
    table.remove(l, drop)
  end
  l[#l + 1] = { item, x, y, rich and 1 or nil, from and { [who(from)] = true } or true }
  cache[map] = nil
  if share and C.Net and C.Net.Broadcast and C.Net.Enabled and C.Net.Enabled() then
    pcall(C.Net.Broadcast, table.concat({ "NL", map, item, x, y, rich and 1 or 0 }, "|"))
  end
  return true
end




function MN.Trace(oid, name)
  local R = C.Route
  local map, x, y = R.Player()
  if not map then return end
  local item, rich = MN.ItemOfNode(oid, name)
  local e = { t = C.Now(), map = map, x = math.floor(x * 1000 + 0.5), y = math.floor(y * 1000 + 0.5), node = name, item = item, rich = rich and 1 or nil }
  local n = item and nodeFor(item, rich)
  e.skill = n and skillOf(n.prof) or nil
  e.need = n and n.skill or nil
  e.ticked = (n and item and MN.Allowed(n.prof)[item]) and 1 or 0
  e.track = n and MN.Tracking(n.prof)
  if e.track == nil then e.track = "?" end
  e.radius = R.MinimapRadius and math.floor(R.MinimapRadius() + 0.5) or nil
  e.dimAt = math.floor(MN.DimRange() + 0.5)
  e.on = (C.settings and C.settings.minimapNodes == false) and 0 or 1
  local pn, pw = R.World(map, x, y)
  local ok, pts = pcall(MN.Points, map)
  if pn and ok then
    e.spots = #pts
    for _, p in ipairs(pts) do
      local cands = { p }
      for _, q in ipairs(p.also or {}) do cands[#cands + 1] = q end
      for _, q in ipairs(cands) do
        local d = math.sqrt((q.n - pn) ^ 2 + (q.w - pw) ^ 2)
        if q.item == item and (not e.near or d < e.near) then e.near = math.floor(d + 0.5); e.lead = p.item end
      end
    end
  end
  C.db.nodeTrace = type(C.db.nodeTrace) == "table" and C.db.nodeTrace or {}
  table.insert(C.db.nodeTrace, e)
  while #C.db.nodeTrace > 12 do table.remove(C.db.nodeTrace, 1) end
  return e
end
function MN.Learn(oid, name)
  pcall(MN.Trace, oid, name)

  local G = C.Gather
  if G and G.SPECIAL_NODES then
    for s in pairs(G.SPECIAL_NODES) do if oid == s or (G.NODES[s] and name == G.NODES[s][1]) then return false end end
  end
  local item, rich = MN.ItemOfNode(oid, name)
  if not item or not C.PlayerPos then return false end
  local map, x, y = C.PlayerPos()
  if not (map and x and y) then return false end
  return MN.Add(map, item, math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5), rich, true)
end

local heardFrom = {}
if C.After then
  C.After(0, function()
    local N = C.Net
    if not (N and N.On) then return end
    N.On("NL", function(from, f) return MN._onNL(from, f) end)
  end)
end
function MN._onNL(from, f)
  do
      local map, item, x, y, rich = tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), f[6] == "1"
      if not (map and item and x and y) or x < 0 or x > 1000 or y < 0 or y > 1000 then return end
      if not (nodeOf(item)) then return end
      local now = GetTime and GetTime() or 0
      from = who(from)
      if from == "" then return end
      local h = heardFrom[from] or { t = now, n = 0 }
      if now - h.t > 3600 then h.t, h.n = now, 0 end
      if h.n >= 60 then return end
      h.n = h.n + 1; heardFrom[from] = h
      pcall(MN.Add, map, item, x, y, rich, false, from)
  end
end
