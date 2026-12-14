-- Kina 2.1.14: Kina Route (Taylor, Dec 4): "Polestar-like: a fast-updating arrow and a line on the
-- minimap, only to the entrance or the farm area, only once a farm is picked, and an intuitive way
-- to end it."
--   C.RouteTo(npc)                  head for a mob's farm (its dungeon's entrance for a dungeon mob)
--   C.RouteToPoint(map, x, y, title, opts)   any place (x, y as 0-1 or 0-100)
--   C.Route.Stop(why)
-- A route ends six ways: you arrive (within 30 yards), you go into the dungeon it led to, you click
-- the arrow's X, you right-click the arrow, you type /kina route stop, or you start another route.
-- The arrow moves with shift-drag. Directions come from the game's world positions, so it works
-- across zones on the same continent.
local _, C = ...
local R = {}
C.Route = R

R.ARRIVE = 30          -- yards
R.TICK = 0.05          -- arrow update (20 a second)
R.DOTS = 10            -- minimap line dots
local ARROW = "Interface\\AddOns\\Kina\\Media\\route_arrow"
local DOT = "Interface\\AddOns\\Kina\\Media\\route_dot"

-- Dungeon entrances (outdoor map, x, y in percent). 2.2.1 (QA): WoW Forever's own list (game data,
-- as ForeverDungeonJournal records it), with its new dungeons and every wing; the 2.2.0 list was
-- from memory and had Ragefire Chasm and the Stockade wrong. Once a Kina player walks in, Kina uses
-- where they actually were the moment before they zoned (C.db.entrances).
R.ENTRANCES = {
  ["Alcaz Prison"] = { 1445, 75.3, 14.1 }, ["Blackfathom Deeps"] = { 1440, 14.5, 14.2 },
  ["Blackmaw Hold"] = { 1447, 38.6, 33.2 }, ["Blackrock Depths"] = { 1427, 34.8, 84.0 },
  ["Blackrock Spire"] = { 1427, 34.8, 84.0 }, ["City of Dalaran"] = { 1416, 8.5, 59.3 },
  ["Dire Maul"] = { 1444, 59.0, 45.0 }, ["Dire Maul: East"] = { 1444, 59.0, 45.0 },
  ["Dire Maul: North"] = { 1444, 59.0, 45.0 }, ["Dire Maul: West"] = { 1444, 59.0, 45.0 },
  ["Excavation Site: Wetlands"] = { 1437, 47.7, 56.2 }, ["Gnomeregan"] = { 1426, 24.3, 39.8 },
  ["Hall of Thanes"] = { 1455, 43.5, 52.0 }, ["Krol'dok Stronghold"] = { 2548, 37.5, 37.3 },
  ["Lower Blackrock Spire"] = { 1427, 34.8, 84.0 }, ["Maraudon"] = { 1443, 29.1, 62.5 },
  ["Ragefire Chasm"] = { 1454, 52.6, 49.0 }, ["Razorfen Downs"] = { 1413, 50.0, 92.0 },
  ["Razorfen Kraul"] = { 1413, 42.9, 90.2 }, ["Ruins of Lordaeron"] = { 1420, 63.4, 67.4 },
  ["Scarlet Monastery"] = { 1420, 82.6, 33.8 }, ["Scarlet Monastery: Armory"] = { 1420, 82.6, 33.8 },
  ["Scarlet Monastery: Cathedral"] = { 1420, 82.6, 33.8 }, ["Scarlet Monastery: Graveyard"] = { 1420, 84.8, 30.4 },
  ["Scarlet Monastery: Library"] = { 1420, 85.4, 32.4 }, ["Scholomance"] = { 1422, 69.7, 73.2 },
  ["Shadowfang Keep"] = { 1421, 44.8, 67.8 }, ["Shaper's Terrace"] = { 1449, 48.1, 6.1 },
  ["Stratholme"] = { 1423, 27.7, 10.4 }, ["Stratholme: Living"] = { 1423, 27.7, 10.4 },
  ["Stratholme: Undead"] = { 1423, 41.6, 17.1 }, ["Sunken Temple"] = { 1435, 69.5, 53.5 },
  ["The Deadmines"] = { 1436, 42.5, 71.7 }, ["The Drowned City"] = { 1434, 21.4, 27.9 },
  ["The Stockade"] = { 1453, 52.4, 70.0 }, ["The Temple of Atal'Hakkar"] = { 1435, 69.5, 53.5 },
  ["Uldaman"] = { 1418, 44.3, 12.0 }, ["Upper Blackrock Spire"] = { 1427, 34.8, 84.0 },
  ["Wailing Caverns"] = { 1413, 46.0, 36.4 }, ["Zul'Farrak"] = { 1446, 38.7, 20.0 },
}
-- 2.2.1 (QA): dungeons by area id too (Hot Farms names a dungeon from its area id with the game's
-- own lookup; if a name ever differs, the id still finds the entrance)
R.AREA = { [1581] = "The Deadmines", [718] = "Wailing Caverns", [209] = "Shadowfang Keep", [719] = "Blackfathom Deeps",
  [717] = "The Stockade", [721] = "Gnomeregan", [491] = "Razorfen Kraul", [722] = "Razorfen Downs", [796] = "Scarlet Monastery",
  [1337] = "Uldaman", [1176] = "Zul'Farrak", [2100] = "Maraudon", [1477] = "Sunken Temple", [1584] = "Blackrock Depths",
  [1583] = "Blackrock Spire", [2557] = "Dire Maul", [2057] = "Scholomance", [2017] = "Stratholme", [2437] = "Ragefire Chasm" }
local function norm(s) return (tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%w]", "")) end
function R.Entrance(name, area)
  if area and R.AREA[area] then name = name or R.AREA[area] end
  if not name then return nil end
  local own = C.db and type(C.db.entrances) == "table" and C.db.entrances[name]
  if own and own.map then return { own.map, own.x * 100, own.y * 100, learned = true } end
  if R.ENTRANCES[name] then return R.ENTRANCES[name] end
  if area and R.AREA[area] and R.ENTRANCES[R.AREA[area]] then return R.ENTRANCES[R.AREA[area]] end
  -- "the" or punctuation differs, or a wing ("Scarlet Monastery: Library")
  local n = norm(name)
  for k, e in pairs(R.ENTRANCES) do
    local kn = norm(k)
    if kn == n or kn:sub(1, #n) == n or n:sub(1, #kn) == kn then return e end
  end
  return nil
end

------------------------------------------------------------------ positions
local function vec(x, y) if CreateVector2D then return CreateVector2D(x, y) end return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
-- world yards for a map point: north, west (the game's world axes), and the continent
function R.World(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and map and x) then return nil end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, vec(x, y))
  if not ok or not pos then return nil end
  local wx, wy
  if pos.GetXY then wx, wy = pos:GetXY() else wx, wy = pos.x, pos.y end
  return wx, wy, cont
end
function R.Player()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not map then return nil end
  local p = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  if not p then return nil end
  local x, y
  if p.GetXY then x, y = p:GetXY() else x, y = p.x, p.y end
  if not x then return nil end
  return map, x, y
end
-- from you to the target: yards, and the bearing counter-clockwise from north (like GetPlayerFacing)
function R.Vector(t)
  local map, x, y = R.Player()
  if not map then return nil end
  local px, py, pc = R.World(map, x, y)
  local tx, ty, tc = R.World(t.map, t.x, t.y)
  if px and tx and (pc == tc or not pc) then
    local dn, dw = tx - px, ty - py           -- north, west
    return math.sqrt(dn * dn + dw * dw), math.atan2(dw, dn)
  end
  if map == t.map then                        -- no world positions: same map, map distances
    local de, ds = t.x - x, t.y - y            -- east, south (map fractions)
    return math.sqrt(de * de + ds * ds) * 1000, math.atan2(-de, -ds), true
  end
  return nil
end

------------------------------------------------------------------ the arrow
local f, mmDots, mmPin
local function build()
  if f then return end
  f = CreateFrame("Button", "KinaRouteArrow", UIParent)
  f:SetSize(64, 84)
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:RegisterForDrag("LeftButton")
  local pos = C.db.routePos
  if type(pos) == "table" and pos[1] then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1], pos[2]) else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
  f:SetScript("OnDragStart", function(s) if IsShiftKeyDown and IsShiftKeyDown() then s:StartMoving() end end)
  f:SetScript("OnDragStop", function(s)
    s:StopMovingOrSizing()
    local cx, cy = s:GetCenter()
    if cx then C.db.routePos = { cx, cy } end
  end)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetSize(56, 56); f.tex:SetPoint("TOP", f, "TOP", 0, 0); f.tex:SetTexture(ARROW)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOP", f.tex, "BOTTOM", 0, -2)
  f.dist = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.dist:SetPoint("TOP", f.title, "BOTTOM", 0, -1)
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetSize(20, 20); f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 14, 6)
  f.close:SetScript("OnClick", function() R.Stop("closed") end)
  f:SetScript("OnClick", function(_, btn) if btn == "RightButton" then R.Stop("closed") end end)
  f:SetScript("OnEnter", function(s)
    if not GameTooltip then return end
    GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Kina Route", 1, 0.48, 0.1)
    if R.cur then GameTooltip:AddLine(R.cur.title or "", 1, 1, 1, true) end
    GameTooltip:AddLine("Right-click or X: end the route   Shift-drag: move", 0.5, 0.8, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f:Hide()
  -- the minimap line: dots from you toward the target, marching
  mmDots = {}
  if Minimap then
    for i = 1, R.DOTS do
      local d = Minimap:CreateTexture(nil, "OVERLAY")
      d:SetTexture(DOT); d:SetSize(7, 7); d:Hide()
      mmDots[i] = d
    end
    mmPin = Minimap:CreateTexture(nil, "OVERLAY")
    mmPin:SetTexture(DOT); mmPin:SetSize(13, 13); mmPin:SetVertexColor(0.5, 1, 0.4); mmPin:Hide()
  end
end

local function hideLine()
  for _, d in ipairs(mmDots or {}) do d:Hide() end
  if mmPin then mmPin:Hide() end
end

-- the minimap's radius in yards at its zoom (outdoors / indoors)
local OUT = { [0] = 233.3, 200, 166.7, 133.3, 100, 66.7 }
local IN = { [0] = 150, 120, 90, 60, 40, 25 }
local function mmRadius()
  local z = Minimap and Minimap.GetZoom and Minimap:GetZoom() or 0
  local indoors = GetCVar and GetCVar("minimapZoom") ~= nil and IsIndoors and IsIndoors()
  return (indoors and IN or OUT)[z] or 233.3
end
R.MinimapRadius = mmRadius

local acc, phase = 0, 0
local function onUpdate(_, el)
  acc = acc + (el or 0)
  if acc < R.TICK then return end
  local dt = acc; acc = 0
  R.Update(dt)
end

function R.Update(dt)
  local t = R.cur
  if not (t and f) then return end
  -- into the dungeon it led to: done
  if t.dungeon and IsInInstance then
    local inside, kind = IsInInstance()
    if inside and (kind == "party" or kind == "raid") then return R.Stop("inside") end
  end
  local yards, bearing, rough = R.Vector(t)
  if not yards then
    f.tex:SetVertexColor(0.5, 0.5, 0.5)
    f.dist:SetText(t.steps and ("|cff9d9d9d" .. (t.steps[t.step] and t.steps[t.step].text or "") .. "|r")
      or "|cff9d9d9dno direction here (another continent or indoors)|r")
    hideLine()
    return
  end
  f.tex:SetVertexColor(1, 1, 1)
  if not rough and yards <= (t.radius or R.ARRIVE) then return R.Stop("arrived") end
  local facing = GetPlayerFacing and GetPlayerFacing() or 0
  local rel = bearing - facing
  if f.tex.SetRotation then f.tex:SetRotation(rel) end
  -- speed for a time to go
  local now = GetTime and GetTime() or 0
  if t.lastY and dt and dt > 0 then
    local sp = (t.lastY - yards) / dt
    t.speed = (t.speed or 0) * 0.9 + sp * 0.1
  end
  t.lastY = yards
  local eta = (t.speed or 0) > 2 and yards / t.speed or nil
  f.dist:SetText((rough and "|cff9d9d9din this zone|r" or (math.floor(yards + 0.5) .. " yd"))
    .. (eta and string.format("  |cff9d9d9d%d:%02d|r", math.floor(eta / 60), math.floor(eta % 60)) or ""))
  -- minimap line
  if Minimap and mmDots and #mmDots > 0 then
    local rot = GetCVar and GetCVar("rotateMinimap") == "1"
    local a = rot and rel or bearing
    local r = (Minimap:GetWidth() or 140) / 2
    local yr = mmRadius()
    local frac = math.min(1, yards / yr)
    phase = (phase + (dt or 0) * 0.8) % 1
    local sx, sy = -math.sin(a), math.cos(a)
    for i, d in ipairs(mmDots) do
      local k = ((i - 1) + phase) / #mmDots
      if k <= frac * 0.97 then
        d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "CENTER", sx * r * k * 0.92, sy * r * k * 0.92)
        d:SetAlpha(0.45 + 0.55 * (1 - k)); d:Show()
      else d:Hide() end
    end
    if mmPin then
      if frac < 1 then mmPin:ClearAllPoints(); mmPin:SetPoint("CENTER", Minimap, "CENTER", sx * r * frac * 0.92, sy * r * frac * 0.92); mmPin:Show()
      else mmPin:Hide() end
    end
  end
end

function R.Start(t)
  if not (t and t.map and t.x and t.y) then return false end
  if t.x > 1 or t.y > 1 then t.x, t.y = t.x / 100, t.y / 100 end
  build()
  if R.cur then R.cur = nil end        -- starting another route ends the last one
  R.cur = t
  f.title:SetText(t.title or "Kina Route")
  f.dist:SetText("")
  f:SetScript("OnUpdate", onUpdate)
  f:Show()
  if C.db then C.db.route = { map = t.map, x = t.x, y = t.y, title = t.title, dungeon = t.dungeon, radius = t.radius,
    steps = t.steps, step = t.step, goal = t.goal, at = C.Now and C.Now() or 0 } end
  if not t.quiet then C.Print("route: " .. (t.title or "") .. "  (right-click the arrow or /kina route stop to end it)") end
  R.Update(0)
  return true
end

function R.Stop(why)
  local t = R.cur
  -- 2.5.0: a route of steps (C.RouteSteps) goes on to the next step
  if why == "arrived" and t and t.steps and t.step < #t.steps then
    local i = t.step + 1
    local s = t.steps[i]
    C.Print(string.format("route %d/%d: %s", i, #t.steps, s.text))
    if PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING) end
    R.cur = nil
    return R.Start({ map = s.map, x = s.x, y = s.y, title = string.format("%d/%d: %s", i, #t.steps, s.text), radius = s.radius,
      steps = t.steps, step = i, goal = t.goal, dungeon = t.dungeon, quiet = true })
  end
  R.cur = nil
  if C.db then C.db.route = nil end
  if f then f:SetScript("OnUpdate", nil); f:Hide() end
  hideLine()
  if t then
    if why == "arrived" then
      C.Print("you're there: " .. (t.goal or t.title or "route") .. ".")
      if PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING) end
    elseif why == "inside" then C.Print("in the dungeon: route done.")
    end
  end
  return t ~= nil
end
function R.Active() return R.cur end

function C.RouteToPoint(map, x, y, title, opts)
  local t = { map = map, x = x, y = y, title = title }
  for k, v in pairs(opts or {}) do t[k] = v end
  return R.Start(t)
end

-- a mob's farm: the camp, or its dungeon's entrance
function C.RouteTo(npc)
  local H = C.Hot
  local r = H and H.Info and H.Info(npc)
  if r and H.IsDungeon(r) then
    local e = R.Entrance(r.zone, r.area)
    if e then return (C.RouteSteps or C.RouteToPoint)(e[1], e[2], e[3], (r.zone or "Dungeon") .. " entrance (" .. (r.name or "") .. ")", { dungeon = r.zone }) end
    C.Print("no entrance known for " .. tostring(r.zone) .. " yet.")
    return false
  end
  local s = H and H.Spot and H.Spot(npc)
  if not (s and s.map) then
    if H and H.Waypoint then return H.Waypoint(npc) end
    return false
  end
  return (C.RouteSteps or C.RouteToPoint)(s.map, s.x, s.y, (r and r.name or "Farm") .. (r and r.zone and (" · " .. r.zone) or ""))
end

------------------------------------------------------------------ learning entrances
-- Where you were the moment before you zoned into a dungeon is its entrance (outdoors only).
local lastOut
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, e)
  if not C.db then return end
  -- 2.5.0 review: a /reload (or a loading screen) mid-route picks the route up where it was
  if e == "PLAYER_ENTERING_WORLD" and not R.cur and type(C.db.route) == "table" and C.db.route.map
    and C.Now and (C.Now() - (tonumber(C.db.route.at) or 0)) < 2 * 3600 then
    local t = {}
    for k, v in pairs(C.db.route) do t[k] = v end
    t.quiet = true
    -- (a damaged save: steps that aren't a list of places are dropped, the arrow still works)
    local okSteps = type(t.steps) == "table" and #t.steps > 0 and tonumber(t.step) and t.steps[t.step]
    if okSteps then
      for _, st in ipairs(t.steps) do
        if type(st) ~= "table" or not (tonumber(st.map) and tonumber(st.x) and tonumber(st.y)) then okSteps = false; break end
      end
    end
    if not okSteps then t.steps, t.step = nil, nil end
    if tonumber(t.map) and tonumber(t.x) and tonumber(t.y) then pcall(R.Start, t) else C.db.route = nil end
  end
  local inside, kind = false, nil
  if IsInInstance then inside, kind = IsInInstance() end
  if inside and (kind == "party" or kind == "raid") then
    local name = GetInstanceInfo and GetInstanceInfo() or (GetRealZoneText and GetRealZoneText())
    if lastOut and name and GetTime and GetTime() - lastOut.t < 120 then
      C.db.entrances = type(C.db.entrances) == "table" and C.db.entrances or {}
      C.db.entrances[name] = { map = lastOut.map, x = lastOut.x, y = lastOut.y }
    end
  end
end)
local tick = 0
ev:SetScript("OnUpdate", function(_, el)
  tick = tick + (el or 0)
  if tick < 2 then return end
  tick = 0
  local inside = IsInInstance and IsInInstance()
  if inside then return end
  local map, x, y = R.Player()
  if map then lastOut = { map = map, x = x, y = y, t = GetTime and GetTime() or 0 } end
end)
