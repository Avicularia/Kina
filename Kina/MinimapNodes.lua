-- Kina 2.5.35: ore and herb spawn points on the minimap.
-- Taylor: "I would like this to also be on Kina so that we aren't dependent on another addon for
-- that feature... make the icons a little see-through so that its more obvious when there's a
-- yellow dot that pops up under it when the ore is actually physically there and available."
-- Every spawn point Kina ships (NodeDensity.lua) for what you can gather, as the material's icon
-- at half strength over the minimap; your tracking's yellow dot shows through when a node is up.
-- Hover one for the node, the skill it takes (orange / yellow / green / grey), what it gives and
-- what that's worth.
local ADDON, C = ...
local MN = {}
C.MinimapNodes = MN
MN.ALPHA = 1 -- 2.5.39 (Taylor: "the opacity ... needs to be doubled, they are hard to see")
MN.NEAR_ALPHA = 0.5 -- (2.5.39: doubled too) 2.5.36: inside tracking range the game's own marker should win
MN.TRACK_YARDS = 100 -- how far Find Minerals / Find Herbs show a node (Profession Master's figure)
MN.SIZE = 9 -- 2.5.35b: smaller than the game's Find Minerals marker, so it always shows around ours (Profession Master's size)
MN.MERGE = 8 -- yards: spawn points this close are one spot (Mithril, Truesilver and Gold share spots)
-- 2.5.44: the ring color near you, one per ore (herbs green)
MN.COLOR = { [2770] = { 0.85, 0.45, 0.2 }, [2771] = { 0.75, 0.85, 0.75 }, [2775] = { 0.92, 0.92, 1 }, [2772] = { 0.8, 0.3, 0.25 },
  [2776] = { 1, 0.78, 0.2 }, [3858] = { 0.35, 0.65, 1 }, [7911] = { 0.8, 0.55, 1 }, [10620] = { 0.3, 0.9, 0.4 }, [11370] = { 0.45, 0.45, 0.5 } }
MN.MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
MN.TICK = 0.15

local function on() return not (C.settings and C.settings.minimapNodes == false) end
-- 2.5.52 (Taylor: "theres nodes showing in the big cities"): no spawn spots in a capital, whatever the data says
MN.CITY = { [1453] = true, [1455] = true, [1457] = true, [1454] = true, [1456] = true, [1458] = true }

-- the node behind a material: name, profession, skill, node object id
local byItem
local function nodeOf(item)
  if not byItem then
    byItem = {}
    for oid, n in pairs(C.Gather and C.Gather.NODES or {}) do
      -- the easiest node that gives it (Small Thorium Vein at 245, not Rich at 275: rich ones are their own points)
      local cur = byItem[n[4]]
      if not n[1]:find("^Ooze") and (not cur or n[3] < cur.skill) then byItem[n[4]] = { name = n[1], prof = n[2], skill = n[3], oid = oid } end
    end
  end
  return byItem[item]
end
MN.NodeOf = nodeOf

local function skillOf(prof)
  local p = C.char and C.char.prof
  return p and tonumber(p[prof]) or nil
end

-- every point on this map you can gather, with world yards (worked out once per map)
local cache = {}
-- 2.5.52 (Taylor: "theres flowers right in front of someone that doesn't have a circle"): the shipped
-- spawn list (the same one every gathering addon uses) misses some of Forever's spots. Every node
-- you gather that isn't near a known spot is learned where you stood, and shared over the Kina
-- network, so the gaps fill in as people play. C.db.nodeLearn[map] = { { item, x, y, rich }, ... }
local function learned(map)
  C.db.nodeLearn = type(C.db.nodeLearn) == "table" and C.db.nodeLearn or {}
  return C.db.nodeLearn[map]
end
------------------------------------------------------------------ which nodes show (2.5.54)
-- Taylor, Dec 14: Herbs or Ores, never mixed; Auto: level shows what can still raise your skill
-- (orange, yellow, green) up to your skill and moves with it; at max skill it hands over to your
-- picks; Auto: price shows the 10 most valuable you can gather; Manual is your own picks.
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
-- the skill-up colour of a node at your skill: o(range), y(ellow), g(reen), gr(ey), r(ed: too high)
function MN.Color(skill, req)
  if not skill or skill < req then return "r" end
  if skill >= MN.MAXSKILL then return "gr" end
  if skill < req + 25 then return "o" elseif skill < req + 50 then return "y" elseif skill < req + 100 then return "g" end
  return "gr"
end
MN.COLORS = { o = { 1, 0.54, 0.12 }, y = { 1, 0.88, 0.29 }, g = { 0.31, 0.88, 0.23 }, gr = { 0.54, 0.54, 0.54 }, r = { 0.88, 0.19, 0.16 } }
-- what an item is worth: the AH or the vendor, whichever is higher (and where/how old)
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
function MN.Changed() MN.ver = MN.ver + 1; for k in pairs(cache) do cache[k] = nil end; if C.GatherPicker and C.GatherPicker.Refresh then pcall(C.GatherPicker.Refresh) end end
function MN.SetMode(prof, mode)
  if not MN.MODES[mode] then return end
  local g = cfg(prof)
  if mode == "manual" and g.mode ~= "manual" and not next(g.pick) then
    for item in pairs(MN.Allowed(prof)) do g.pick[item] = true end -- (start from what you see now)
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
-- level mode with nothing left to level from (maxed): it hands over to your picks
function MN.HandedOver(prof)
  local g = cfg(prof)
  local sk = skillOf(prof)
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
  else -- price: the 10 most valuable you can gather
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
    local item = math.abs(key)
    local n = nodeOf(item)
    local mine = n and skillOf(n.prof)
    local need = key < 0 and 275 or (n and n.skill) or 999
    if mine and mine >= need and MN.Allowed(n.prof)[item] then
      for x, y in str:gmatch("(%d+),(%d+)") do
        local fx, fy = tonumber(x) / 1000, tonumber(y) / 1000
        local wn, ww
        if R and R.World then wn, ww = R.World(map, fx, fy) end
        local col = MN.COLOR[item] or (n and n.prof == "Herbalism" and { 0.55, 1, 0.45 }) or { 1, 0.85, 0.4 }
        if wn then list[#list + 1] = { item = item, rich = key < 0, n = wn, w = ww, node = n, need = need, rr = col[1], rg = col[2], rb = col[3] } end
      end
    end
  end
  for _, e in ipairs(learned(map) or {}) do
    local item, rich = e[1], e[4] == 1
    -- (final adversarial pass: a spot only one other player reported waits for a second
    -- player, so nobody can paint fake nodes on everyone's minimap)
    local n = MN.Shown(e) and nodeOf(item)
    local mine = n and skillOf(n.prof)
    local need = rich and 275 or (n and n.skill) or 999
    if mine and mine >= need and MN.Allowed(n.prof)[item] then
      local wn, ww
      if R and R.World then wn, ww = R.World(map, e[2] / 1000, e[3] / 1000) end
      local col = MN.COLOR[item] or (n and n.prof == "Herbalism" and { 0.55, 1, 0.45 }) or { 1, 0.85, 0.4 }
      if wn then list[#list + 1] = { item = item, rich = rich, n = wn, w = ww, node = n, need = need, rr = col[1], rg = col[2], rb = col[3], learned = true } end
    end
  end
  -- one spot per place: the most valuable node you can mine there leads, the others ride along
  local function worth(p)
    local mi = C.MarketItem and C.MarketItem(p.item)
    return (mi and mi.m) or 0
  end
  table.sort(list, function(x, y) local a, b = worth(x), worth(y); if a ~= b then return a > b end; return x.item < y.item end)
  local spots, m2 = {}, MN.MERGE * MN.MERGE
  for _, p in ipairs(list) do
    local home
    for _, sp in ipairs(spots) do
      local dn, dw = sp.n - p.n, sp.w - p.w
      if dn * dn + dw * dw <= m2 then home = sp; break end
    end
    if home then
      local dup
      for _, o in ipairs(home.also) do if o.item == p.item and o.rich == p.rich then dup = true end end
      if not dup and not (home.item == p.item and home.rich == p.rich) then home.also[#home.also + 1] = p end
    else
      p.also = {}
      spots[#spots + 1] = p
    end
  end
  cache[map] = { skills = skills, list = spots }
  return spots
end

------------------------------------------------------------------ pins
local pool, used = {}, 0
local function tip(self)
  local p = self.p
  if not (p and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local n = p.node
  local name = (p.rich and "Rich " or "") .. (n and n.name or "Node")
  GameTooltip:AddDoubleLine(name, (n and n.prof or "") .. " " .. p.need, 1, 1, 1, 1, 0.82, 0)
  local you = n and skillOf(n.prof) or 0
  local s = p.need
  GameTooltip:AddLine(string.format("|cffff8040%d|r |cffffff00%d|r |cff40c040%d|r |cff9d9d9d%d|r   (You: %d)", s, s + 25, s + 65, s + 100, you))
  if p.also and #p.also > 0 then
    local bits = {}
    for _, o in ipairs(p.also) do bits[#bits + 1] = (o.rich and "Rich " or "") .. ((o.node and o.node.name) or "?") .. " (" .. o.need .. ")" end
    GameTooltip:AddLine("Also spawns here: " .. table.concat(bits, ", "), 0.62, 0.62, 0.62, true)
  end
  GameTooltip:AddLine((C.CraftPrices and C.CraftPrices.LOGO_S or "") .. "|cffffcf55Kina|r")
  local y, how = C.Gather and C.Gather.Yield and C.Gather.Yield(n and n.oid)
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
  GameTooltip:AddLine("|cff9d9d9dA spawn point: your tracking's yellow dot shows when it's up|r")
  GameTooltip:Show()
end
local function pin(i)
  local b = pool[i]
  if not b then
    b = CreateFrame("Frame", nil, Minimap)
    b:SetSize(MN.SIZE, MN.SIZE)
    b.ring = b:CreateTexture(nil, "OVERLAY", nil, 3)
    -- 2.5.48 (Taylor: "need to be a little thicker / higher quality"): a 128 px ring with a dark
    -- outline, drawn at 20 px, so it reads on any ground and the yellow tracking dot sits inside
    b.ring:SetPoint("CENTER"); b.ring:SetSize(MN.SIZE + 11, MN.SIZE + 11)
    b.ring:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\node_ring"); b.ring:Hide()
    b.glow = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.glow:SetPoint("CENTER"); b.glow:SetSize(MN.SIZE * 3, MN.SIZE * 3)
    b.glow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\fx_spark"); b.glow:SetBlendMode("ADD"); b.glow:SetVertexColor(1, 0.85, 0.4); b.glow:Hide()
    b.tex = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- a second, smaller icon behind it when more than one node spawns there
    b.fan = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.fan:SetSize(MN.SIZE * 0.8, MN.SIZE * 0.8)
    b.fan:SetPoint("CENTER", b, "CENTER", MN.SIZE * 0.45, MN.SIZE * 0.45)
    b.fan:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if b.CreateMaskTexture then
      for _, t in ipairs({ b.tex, b.fan }) do
        local m = b:CreateMaskTexture()
        if m and m.SetTexture and t.AddMaskTexture then m:SetTexture(MN.MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t)
        t:AddMaskTexture(m) end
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
      if inside then
        i = i + 1
        local f = pin(i)
        f.p = p
        local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(p.item)) or (GetItemIcon and GetItemIcon(p.item))
        if f.icon ~= icon then f.tex:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark"); f.icon = icon end
        local sz = p.rich and MN.SIZE + 2 or MN.SIZE
        f:SetSize(sz, sz)
        local o = p.also and p.also[1]
        if o then
          local fi = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(o.item)) or (GetItemIcon and GetItemIcon(o.item))
          if f.fanIcon ~= fi then f.fan:SetTexture(fi or "Interface\\Icons\\INV_Misc_QuestionMark"); f.fanIcon = fi end
          f.fan:Show()
        else
          f.fan:Hide()
        end
        -- 2.5.36 (Taylor: "Do they dim as I get close enough for the game to draw the tracking
        -- spell icon?"): inside tracking range, faded and single, so the yellow marker stands out
        -- and a faded icon without one means nothing is up there
        local near = dist <= MN.TRACK_YARDS
        -- 2.5.44 (Taylor: "the yellow circles ... still not visible enough"): inside tracking range
        -- the icon becomes a hollow ring in the ore's color, so the game's yellow dot shows
        -- clearly inside it; a node Kina's in-world sparkle has seen is lit and pulsing
        if near then
          f.fan:Hide(); f.tex:Hide()
          f.ring:Show(); f.ring:SetVertexColor(p.rr or 1, p.rg or 0.85, p.rb or 0.4)
          local seen = MN.Seen and MN.Seen(p)
          f:SetAlpha(1)
          if seen then
            f.ring:SetVertexColor(1, 0.95, 0.5)
            local k = 0.5 + 0.5 * math.sin((GetTime and GetTime() or 0) * 6)
            f.glow:Show(); f.glow:SetAlpha(0.45 + 0.55 * k)
          else f.glow:Hide() end
        else
          f.tex:Show(); f.ring:Hide(); f.glow:Hide()
          f:SetAlpha(MN.ALPHA)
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
    driver:SetScript("OnUpdate", function(_, el)
      acc = acc + (el or 0)
      if acc < MN.TICK then return end
      acc = 0
      local ok = pcall(MN.Update)
      if not ok then hideFrom(1) end
    end)
  end
end
C.On("SKILL_LINES_CHANGED", function() cache = {} end)

------------------------------------------------------------------ learning new spots
MN.LEARN_NEAR = 15   -- yards: a gather this close to a known spot of the same node is that spot
MN.CONFIRM_NEAR = 6  -- yards: another player's report this close confirms a spot
local function knownNear(map, item, rich, wn, ww)
  local R = C.Route
  local function near(fx, fy)
    local a, b = R.World(map, fx, fy)
    return a and ((a - wn) ^ 2 + (b - ww) ^ 2) <= MN.LEARN_NEAR * MN.LEARN_NEAR
  end
  local area = C.Data and C.Data.nodeGridMap and C.Data.nodeGridMap[map]
  local str = C.Data and C.Data.nodePoints and area and C.Data.nodePoints[area] and C.Data.nodePoints[area][rich and -item or item]
  if str then for x, y in str:gmatch("(%d+),(%d+)") do if near(tonumber(x) / 1000, tonumber(y) / 1000) then return true end end end
  for _, e in ipairs(learned(map) or {}) do
    if e[1] == item and (e[4] == 1) == rich and near(e[2] / 1000, e[3] / 1000) then
      local a, b = R.World(map, e[2] / 1000, e[3] / 1000)
      return e, math.sqrt((a - wn) ^ 2 + (b - ww) ^ 2)
    end
  end
  return false
end
-- which node a gathered object is: by its object id, or by name (Forever's weaker variants
-- carry the base node's name inside theirs)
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
-- a learned spot shows when you gathered it yourself (e[5] == true) or two different
-- players reported it (e[5] = { [name] = true, ... })
function MN.Shown(e)
  local r = e[5]
  if r == nil or r == true then return true end -- (yours, or learned before 2.5.52's sharing)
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
    -- a known spot: someone else's report confirms it; your own gather makes it yours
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
    -- full: the oldest spot only one player vouched for makes room (yours and confirmed ones stay)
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
-- you gathered a node: learn its spot if Kina didn't know it (Loot.lua calls this)
function MN.Learn(oid, name)
  local item, rich = MN.ItemOfNode(oid, name)
  if not item or not C.PlayerPos then return false end
  local map, x, y = C.PlayerPos()
  if not (map and x and y) then return false end
  return MN.Add(map, item, math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5), rich, true)
end
-- someone else's Kina learned one: a sane spot, at most 60 an hour from one player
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
