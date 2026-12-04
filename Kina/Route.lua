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

-- Dungeon entrances (outdoor map, x, y in percent). Approximate: once a Kina player walks in, Kina
-- uses where they actually were the moment before they zoned (C.db.entrances, shared below).
R.ENTRANCES = {
  ["The Deadmines"] = { 1436, 42.6, 71.8 }, ["Wailing Caverns"] = { 1413, 46.0, 36.4 },
  ["Shadowfang Keep"] = { 1421, 44.8, 67.8 }, ["Blackfathom Deeps"] = { 1440, 14.1, 13.9 },
  ["The Stockade"] = { 1453, 50.3, 66.3 }, ["Gnomeregan"] = { 1426, 24.4, 39.8 },
  ["Razorfen Kraul"] = { 1413, 42.3, 89.9 }, ["Razorfen Downs"] = { 1413, 49.0, 93.9 },
  ["Scarlet Monastery"] = { 1420, 82.6, 33.8 }, ["Uldaman"] = { 1418, 44.4, 12.2 },
  ["Zul'Farrak"] = { 1446, 38.7, 20.0 }, ["Maraudon"] = { 1443, 29.1, 62.5 },
  ["Sunken Temple"] = { 1435, 69.6, 53.5 }, ["The Temple of Atal'Hakkar"] = { 1435, 69.6, 53.5 },
  ["Blackrock Depths"] = { 1427, 34.8, 85.3 }, ["Blackrock Spire"] = { 1427, 34.8, 85.3 },
  ["Dire Maul"] = { 1444, 58.8, 44.6 }, ["Scholomance"] = { 1422, 69.4, 72.8 },
  ["Stratholme"] = { 1423, 31.3, 15.7 }, ["Ragefire Chasm"] = { 1454, 52.0, 58.0 },
}
function R.Entrance(name)
  if not name then return nil end
  local own = C.db and type(C.db.entrances) == "table" and C.db.entrances[name]
  if own and own.map then return { own.map, own.x * 100, own.y * 100, learned = true } end
  return R.ENTRANCES[name]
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
    f.dist:SetText("|cff9d9d9dno direction here (another continent or indoors)|r")
    hideLine()
    return
  end
  f.tex:SetVertexColor(1, 1, 1)
  if not rough and yards <= R.ARRIVE then return R.Stop("arrived") end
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
  if C.db then C.db.route = { map = t.map, x = t.x, y = t.y, title = t.title, dungeon = t.dungeon } end
  C.Print("route: " .. (t.title or "") .. "  (right-click the arrow or /kina route stop to end it)")
  R.Update(0)
  return true
end

function R.Stop(why)
  local t = R.cur
  R.cur = nil
  if C.db then C.db.route = nil end
  if f then f:SetScript("OnUpdate", nil); f:Hide() end
  hideLine()
  if t then
    if why == "arrived" then
      C.Print("you're there: " .. (t.title or "route") .. ".")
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
    local e = R.Entrance(r.zone)
    if e then return C.RouteToPoint(e[1], e[2], e[3], (r.zone or "Dungeon") .. " entrance (" .. (r.name or "") .. ")", { dungeon = r.zone }) end
    C.Print("no entrance known for " .. tostring(r.zone) .. " yet.")
    return false
  end
  local s = H and H.Spot and H.Spot(npc)
  if not (s and s.map) then
    if H and H.Waypoint then return H.Waypoint(npc) end
    return false
  end
  return C.RouteToPoint(s.map, s.x, s.y, (r and r.name or "Farm") .. (r and r.zone and (" · " .. r.zone) or ""))
end

------------------------------------------------------------------ learning entrances
-- Where you were the moment before you zoned into a dungeon is its entrance (outdoors only).
local lastOut
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function()
  if not C.db then return end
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
