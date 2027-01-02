-- Kina








local _, C = ...
local R = {}
C.Route = R

R.ARRIVE = 30
R.TICK = 0.05
R.DOTS = 10
local ARROW = "Interface\\AddOns\\Kina\\Media\\route_arrow"
R.ARROW = ARROW
local DOT = "Interface\\AddOns\\Kina\\Media\\route_dot"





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

  local n = norm(name)
  for k, e in pairs(R.ENTRANCES) do
    local kn = norm(k)
    if kn == n or kn:sub(1, #n) == n or n:sub(1, #kn) == kn then return e end
  end
  return nil
end


local function vec(x, y) if CreateVector2D then return CreateVector2D(x, y) end return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end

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

function R.Vector(t)
  local map, x, y = R.Player()
  if not map then return nil end
  local px, py, pc = R.World(map, x, y)
  local tx, ty, tc = R.World(t.map, t.x, t.y)
  if px and tx and (pc == tc or not pc) then
    local dn, dw = tx - px, ty - py

    return math.sqrt(dn * dn + dw * dw), math.atan2(dw, dn), nil, px, py, pc, tx, ty, tc
  end
  if map == t.map then
    local de, ds = t.x - x, t.y - y
    return math.sqrt(de * de + ds * ds) * 1000, math.atan2(-de, -ds), true
  end
  return nil
end









local Walk = {}
R.Walk = Walk
Walk.LEAD = 14
Walk.STRAY = 25
Walk.EVERY = 2
Walk.WINDOW = 60
Walk.NEAR = 20

function Walk.On() return not (C.settings and C.settings.routeWalk == false) end


function Walk.Engine()
  local E = rawget(_G, "Kina_NavEngine")
  if E then return E end
  if Walk.tried or not Walk.On() then return nil end
  if InCombatLockdown and InCombatLockdown() then return nil end
  Walk.tried = true
  local load = (C_AddOns and C_AddOns.LoadAddOn) or rawget(_G, "LoadAddOn")
  if load then pcall(load, "Kina_Nav") end
  return rawget(_G, "Kina_NavEngine")
end


function Walk.Set(t, cont, points)
  local X, Y, D = {}, {}, {}
  local n, d = 0, 0
  for i = 1, #points do
    local p = points[i]
    local x, y = type(p) == "table" and tonumber(p.x), type(p) == "table" and tonumber(p.y)
    if x and y then
      if n > 0 then d = d + math.sqrt((x - X[n]) ^ 2 + (y - Y[n]) ^ 2) end
      n = n + 1; X[n], Y[n], D[n] = x, y, d
    end
  end
  if n < 2 then t.walk = nil; return nil end
  t.walk = { x = X, y = Y, d = D, n = n, i = 1, cont = cont }
  return t.walk
end


function Walk.Ask(t, cont, px, py, tx, ty)
  local now = GetTime and GetTime() or 0
  if t.asking or (t.askedAt and now - t.askedAt < Walk.EVERY) then return end
  local E = Walk.Engine()
  if not (E and E.Find) then t.walkWhy = "none"; return end
  if E.Available and not E.Available(cont) then t.walkWhy = "nodata"; return end
  t.askedAt, t.asking = now, true
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local ok, job = pcall(E.Find, cont, { x = px, y = py }, { x = tx, y = ty }, function(points, cost, j)
    if R.cur ~= t then return end
    t.asking, t.job = nil, nil
    if type(points) == "table" and Walk.Set(t, cont, points) then t.walkWhy = nil
    else t.walkWhy = type(cost) == "string" and cost or "none" end
  end, { profile = (faction == "Horde") and "Horde" or "Alliance" })
  if ok then t.job = job else t.asking, t.walkWhy = nil, "error" end
end


local function at(w, along)
  local X, Y, D, n = w.x, w.y, w.d, w.n
  if along >= D[n] then return X[n], Y[n] end
  local j = w.i
  while j < n - 1 and D[j + 1] < along do j = j + 1 end
  local seg = D[j + 1] - D[j]
  local u = seg > 0 and (along - D[j]) / seg or 0
  if u < 0 then u = 0 end
  return X[j] + (X[j + 1] - X[j]) * u, Y[j] + (Y[j + 1] - Y[j]) * u
end
Walk.At = at


function Walk.Follow(w, px, py)
  local X, Y, D, n = w.x, w.y, w.d, w.n
  local from = math.max(1, w.i - 1)
  local best, bi, bu = math.huge, from, 0
  local j = from
  local reach = (w.along or 0) + Walk.WINDOW
  while j < n and (j <= w.i or D[j] <= reach) do
    local ax, ay = X[j], Y[j]
    local dx, dy = X[j + 1] - ax, Y[j + 1] - ay
    local l2 = dx * dx + dy * dy
    local u = l2 > 0 and ((px - ax) * dx + (py - ay) * dy) / l2 or 0
    if u < 0 then u = 0 elseif u > 1 then u = 1 end
    local qx, qy = ax + dx * u - px, ay + dy * u - py
    local d2 = qx * qx + qy * qy
    if d2 < best then best, bi, bu = d2, j, u end
    j = j + 1
  end
  w.i = bi
  local along = D[bi] + (D[bi + 1] - D[bi]) * bu
  local ax, ay = at(w, along + Walk.LEAD)
  return along, math.sqrt(best), ax, ay
end


function Walk.Aim(t, pc, px, py, tc, tx, ty)
  if not (Walk.On() and pc and pc == tc and (pc == 0 or pc == 1 or pc == 2991)) then return tx, ty end
  local straight = math.sqrt((tx - px) ^ 2 + (ty - py) ^ 2)
  if straight <= Walk.NEAR then return tx, ty end
  local w = t.walk
  if w and w.cont == pc and (w.tx ~= tx or w.ty ~= ty) and w.tx then w = nil; t.walk = nil end
  if not w then Walk.Ask(t, pc, px, py, tx, ty); return tx, ty end
  w.tx, w.ty = w.tx or tx, w.ty or ty
  local along, off, ax, ay = Walk.Follow(w, px, py)
  w.along = along
  if off > Walk.STRAY then Walk.Ask(t, pc, px, py, tx, ty) end
  local left = (w.d[w.n] - along) + off

  left = left + math.sqrt((tx - w.x[w.n]) ^ 2 + (ty - w.y[w.n]) ^ 2)
  return ax, ay, left, true
end








local f, A, mmDots, mmPin
local drv
local PAD = 11
local onUpdate
local function wide() return C.Fly and C.Fly.Wide() or 252 end
local function wrap(parent, font, width)
  local t = parent:CreateFontString(nil, "OVERLAY", font)
  t:SetJustifyH("LEFT"); t:SetWidth(width)
  if t.SetWordWrap then t:SetWordWrap(true) end
  if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
  return t
end
local function textH(t, least) return math.max(least or 12, math.ceil(t.GetStringHeight and t:GetStringHeight() or 0)) end

local function buildArrow()
  if A then return A end
  A = CreateFrame("Button", "KinaRouteArrow", UIParent)
  A:SetSize(150, 104); A:SetFrameStrata("MEDIUM")
  A:SetMovable(true); A:EnableMouse(true); A:SetClampedToScreen(true)
  A:RegisterForClicks("RightButtonUp"); A:RegisterForDrag("LeftButton")
  local pos = C.db.routePos
  if type(pos) == "table" and pos[1] then A:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1], pos[2]) else A:SetPoint("TOP", UIParent, "TOP", 0, -140) end
  A:SetScript("OnDragStart", function(s) s:StartMoving() end)
  A:SetScript("OnDragStop", function(s)
    s:StopMovingOrSizing()
    if s.SetUserPlaced then pcall(s.SetUserPlaced, s, false) end
    local cx, cy = s:GetCenter()
    if cx then C.db.routePos = { cx, cy } end
  end)
  A.tex = A:CreateTexture(nil, "ARTWORK"); A.tex:SetSize(56, 56); A.tex:SetPoint("TOP", 0, 0); A.tex:SetTexture(ARROW)
  local function words(size)
    local t = C.Text(A, "OVERLAY", "GameFontHighlight")
    local fnt = t:GetFont(); if fnt then t:SetFont(fnt, size, "OUTLINE") end
    t:SetJustifyH("CENTER"); t:SetWidth(190)
    if t.SetWordWrap then t:SetWordWrap(true) end
    return t
  end
  A.dist = words(15); A.dist:SetPoint("TOP", A.tex, "BOTTOM", 0, -1)
  A.step = words(11); A.step:SetPoint("TOP", A.dist, "BOTTOM", 0, -1)
  A:SetScript("OnClick", function(_, btn) if btn == "RightButton" then R.Stop("closed") end end)
  A:SetScript("OnEnter", function(s)
    if not GameTooltip then return end
    GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Kina Route", 1, 0.48, 0.1)
    if R.cur then GameTooltip:AddLine(R.cur.goal or R.cur.title or "", 1, 1, 1, true) end
    GameTooltip:AddLine("Drag it anywhere   Right-click: end the route", 0.5, 0.8, 1)
    GameTooltip:Show()
  end)
  A:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  A:Hide()
  return A
end
local function build()
  if drv then return end
  buildArrow()
  drv = CreateFrame("Frame"); drv:Hide()
  C.GuardScript(drv, "OnUpdate", "Route:292", function(_, el) onUpdate(_, el) end)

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

function R.Guide()
  if f then return f end
  f = C.Widget.Panel(); C.Widget.route = f
  local W = wide() - 2 * PAD
  f.title = wrap(f, "GameFontNormal", W); f.title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -9)
  f.title:SetTextColor(1, 0.81, 0.42)
  f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetSize(40, 40); f.tex:SetTexture(ARROW)
  f.dist = wrap(f, "GameFontHighlight", W - 50)
  local fnt, _, fl = f.dist:GetFont()
  if fnt then f.dist:SetFont(fnt, 18, fl) end
  f.eta = wrap(f, "GameFontHighlightSmall", W - 50); f.eta:SetTextColor(0.8, 0.76, 0.64)
  f.legs = {}
  f.close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  if C.Skin and C.Skin.Button then C.Skin.Button(f.close) end
  f.close:SetSize(76, 18); f.close:SetText("End route")
  f.close:SetScript("OnClick", function() R.Stop("closed") end)
  return f
end

local function hideLine()
  for _, d in ipairs(mmDots or {}) do d:Hide() end
  if mmPin then mmPin:Hide() end
end


local OUT = { [0] = 233.3, 200, 166.7, 133.3, 100, 66.7 }
local IN = { [0] = 150, 120, 90, 60, 40, 25 }




local function mmRadius()
  local z = Minimap and Minimap.GetZoom and Minimap:GetZoom() or 0
  local indoors
  local out = GetCVar and tonumber(GetCVar("minimapZoom") or "")
  local inn = GetCVar and tonumber(GetCVar("minimapInsideZoom") or "")
  if out and out ~= z then indoors = true
  elseif inn and inn ~= z then indoors = false
  else indoors = IsIndoors and IsIndoors() and true or false end
  return (indoors and IN or OUT)[z] or 233.3
end
R.MinimapRadius = mmRadius


local function legRow(i)
  local g = f.legs[i]
  if not g then
    g = CreateFrame("Frame", nil, f)
    g.bg = g:CreateTexture(nil, "BACKGROUND"); g.bg:SetAllPoints(); g.bg:SetColorTexture(0.29, 0.055, 0.047, 0.9)
    g.num = C.Text(g, "OVERLAY", "GameFontNormalSmall"); g.num:SetPoint("TOPLEFT", 5, -4); g.num:SetWidth(14); g.num:SetJustifyH("LEFT")
    g.t = wrap(g, "GameFontHighlightSmall", wide() - 2 * PAD - 26); g.t:SetPoint("TOPLEFT", 21, -4)
    f.legs[i] = g
  end
  return g
end

local function layout()
  local W0 = wide()
  f.title:SetWidth(W0 - 2 * PAD); f.dist:SetWidth(W0 - 2 * PAD - 50); f.eta:SetWidth(W0 - 2 * PAD - 50)
  local y = 9 + textH(f.title, 12) + 5
  f.tex:ClearAllPoints(); f.tex:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  f.dist:ClearAllPoints(); f.dist:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 50, -(y + 2))
  local dh = (f.dist:GetText() or "") ~= "" and textH(f.dist, 18) + 2 or 0
  f.eta:ClearAllPoints(); f.eta:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 50, -(y + 2 + dh))
  y = y + math.max(43, 2 + dh + textH(f.eta, 12)) + 5
  local t, k = R.cur, 0
  for i, s in ipairs(t and t.steps or {}) do
    if #t.steps > 1 and i >= (t.step or 1) and k < 5 then
      k = k + 1
      local g = legRow(k)
      g.t:SetWidth(W0 - 2 * PAD - 26)
      g.num:SetText(tostring(i)); g.t:SetText((i == t.step and "|cffffffff" or "|cffcdc2a4") .. (s.text or "") .. "|r")
      if i == t.step then g.bg:Show() else g.bg:Hide() end
      local h = textH(g.t, 11) + 8
      g:ClearAllPoints(); g:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y); g:SetSize(W0 - 2 * PAD, h); g:Show()
      y = y + h + 1
    end
  end
  for i = k + 1, #f.legs do f.legs[i]:Hide() end
  if k > 0 then y = y + 5 end
  f.close:ClearAllPoints(); f.close:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  f:SetHeight(y + 18 + 9)
  if C.Fly then C.Fly.Fit("route") end
end
local function out() return f and C.Fly and C.Fly.IsOut("route") end

function R.Fill()
  local t, n = R.cur, R.now or {}
  if not (t and f) then return end
  f.title:SetText(t.goal or t.title or ""); f.dist:SetText(n.dist or ""); f.eta:SetText(n.eta or "")
  if f.tex.SetRotation then f.tex:SetRotation(n.rel or 0) end
  local g = n.rel and 1 or 0.5; f.tex:SetVertexColor(g, g, g)
  f.shape = nil
  layout()
end

function R.ArrowOn() return C.settings.routeArrow ~= false end

function R.Dock()
  local on = R.cur and true or false
  if A then if on and R.ArrowOn() then A:Show() else A:Hide() end end
  if C.Fly then
    local dist = R.now and R.now.dist or ""
    C.Fly.Set("route", on, "Route" .. (dist ~= "" and (" " .. dist) or ""), nil, dist ~= "" and dist or nil)
    C.Fly.Arrow("route", R.now and R.now.rel, R.now and R.now.rel ~= nil)
  end
end
function R.GuideFrame() return out() and f or nil end

function R.Line()
  local t = R.cur
  if not t then return nil end
  local n = R.now or {}
  local step = t.steps and t.steps[t.step or 1]
  return n.rel, (n.dist and n.dist ~= "" and (n.dist .. " · ") or "") .. ((step and step.text) or t.goal or t.title or ""), true
end

local function say(rel, dist, eta)
  R.now = R.now or {}
  R.now.rel, R.now.dist, R.now.eta = rel, dist, eta
  local t = R.cur
  local grey = rel and 1 or 0.5
  if A then
    if A.tex.SetRotation and rel then A.tex:SetRotation(rel) end
    A.tex:SetVertexColor(grey, grey, grey)
    A.dist:SetText(dist or "")
    local step = t and t.steps and t.steps[t.step or 1]
    A.step:SetText((step and step.text) or (t and (t.goal or t.title)) or "")
  end
  if C.Fly then
    C.Fly.Set("route", t and true or false, "Route" .. ((dist or "") ~= "" and (" " .. dist) or ""), nil, (dist or "") ~= "" and dist or nil)
    C.Fly.Arrow("route", rel, rel ~= nil)
  end
  if not out() then return end
  if f.tex.SetRotation and rel then f.tex:SetRotation(rel) end
  f.tex:SetVertexColor(grey, grey, grey)
  f.dist:SetText(dist or ""); f.eta:SetText(eta or "")
  local two = #(dist or "") .. "|" .. (#(eta or "") > 26 and "long" or "")
  if f.shape ~= two then f.shape = two; layout() end
end

local acc, phase = 0, 0
onUpdate = function(_, el)
  acc = acc + (el or 0)
  if acc < R.TICK then return end
  local dt = acc; acc = 0
  R.Update(dt)
end

function R.Update(dt)
  local t = R.cur
  if not (t and drv) then return end

  if t.dungeon and IsInInstance then
    local inside, kind = IsInInstance()
    if inside and (kind == "party" or kind == "raid") then return R.Stop("inside") end
  end
  local yards, bearing, rough = R.Vector(t)
  if not yards then
    say(nil, "", t.steps and "follow the step below" or "no direction from here (another continent, or indoors)")
    hideLine()
    return
  end
  if not rough and yards <= (t.radius or R.ARRIVE) then return R.Stop("arrived") end

  local straightBearing, walking = bearing, false
  local _, _, _, px, py, pc, tx, ty, tc = R.Vector(t)
  if not rough and px and tx then
    local ax, ay, left, isWalk = Walk.Aim(t, pc, px, py, tc, tx, ty)
    if isWalk then
      walking = true
      bearing = math.atan2(ay - py, ax - px)
      yards = left
    end
  end
  if walking ~= (t.walking or false) then t.lastY, t.speed = nil, nil end
  t.walking = walking
  local facing = GetPlayerFacing and GetPlayerFacing() or 0
  local rel = bearing - facing

  local now = GetTime and GetTime() or 0
  if t.lastY and dt and dt > 0 then
    local sp = (t.lastY - yards) / dt
    t.speed = (t.speed or 0) * 0.9 + sp * 0.1
  end
  t.lastY = yards
  local eta = (t.speed or 0) > 2 and yards / t.speed or nil
  say(rel, rough and "" or (math.floor(yards + 0.5) .. " yd"),
    rough and "in this zone, that way" or (t.asking and not walking) and "finding the path"
      or eta and string.format("about %d:%02d to go", math.floor(eta / 60), math.floor(eta % 60)) or (walking and "along the path" or "straight ahead"))

  if Minimap and mmDots and #mmDots > 0 then
    local rot = GetCVar and GetCVar("rotateMinimap") == "1"
    local r = (Minimap:GetWidth() or 140) / 2
    local yr = mmRadius()
    phase = (phase + (dt or 0) * 0.8) % 1

    if walking and t.walk then
      local w = t.walk
      local along = w.along or 0
      local function place(tex, dn, dw)
        local dist = math.sqrt(dn * dn + dw * dw)
        if dist > yr * 0.97 then tex:Hide(); return end
        local a = math.atan2(dw, dn) - (rot and facing or 0)
        local k = dist / yr * r * 0.92
        tex:ClearAllPoints(); tex:SetPoint("CENTER", Minimap, "CENTER", -math.sin(a) * k, math.cos(a) * k); tex:Show()
      end
      for i, d in ipairs(mmDots) do
        local k = ((i - 1) + phase) / #mmDots
        local wx, wy = Walk.At(w, along + k * yr)
        place(d, wx - px, wy - py)
        if d:IsShown() then d:SetAlpha(0.45 + 0.55 * (1 - k)) end
      end
      if mmPin then place(mmPin, tx - px, ty - py) end
      return
    end
    local a = rot and (straightBearing - facing) or straightBearing
    local frac = math.min(1, yards / yr)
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
  if R.cur then
    local old = R.cur
    local E = old.job and rawget(_G, "Kina_NavEngine")
    if E and E.Cancel then pcall(E.Cancel, old.job) end
    R.cur = nil
  end
  R.cur = t
  R.now = nil
  drv:Show()
  R.Dock()
  if C.db then C.db.route = { map = t.map, x = t.x, y = t.y, title = t.title, dungeon = t.dungeon, radius = t.radius,
    steps = t.steps, step = t.step, goal = t.goal, at = C.Now and C.Now() or 0 } end
  if not t.quiet then C.Print("route: " .. (t.title or "") .. "  (right-click the arrow, or /kina route stop, ends it)") end
  R.Update(0)
  return true
end

function R.Stop(why)
  local t = R.cur

  if t and t.job then
    local E = rawget(_G, "Kina_NavEngine")
    if E and E.Cancel then pcall(E.Cancel, t.job) end
    t.job, t.asking = nil, nil
  end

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
  if drv then drv:Hide() end
  R.now = nil
  R.Dock()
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



local lastOut
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, e)
  if not C.db then return end

  if e == "PLAYER_ENTERING_WORLD" and not R.cur and type(C.db.route) == "table" and C.db.route.map
    and C.Now and (C.Now() - (tonumber(C.db.route.at) or 0)) < 2 * 3600 then
    local t = {}
    for k, v in pairs(C.db.route) do t[k] = v end
    t.quiet = true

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
C.GuardScript(ev, "OnUpdate", "Route:654", function(_, el)
  tick = tick + (el or 0)
  if tick < 2 then return end
  tick = 0
  local inside = IsInInstance and IsInInstance()
  if inside then return end
  local map, x, y = R.Player()
  if map then lastOut = { map = map, x = x, y = y, t = GetTime and GetTime() or 0 } end
end)
