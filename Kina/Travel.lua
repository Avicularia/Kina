-- Kina 2.5.0: the fastest way anywhere (Taylor, Dec 7: "If I'm somewhere random, it should check
-- what flight points I have available, and then choose the fastest path ... some addons make you
-- go the long route, making you walk when you have flight paths, or taking boats that don't really
-- make sense").
--   * the flight points THIS character has: recorded each time a flight map opens
--   * flight times: measured on every flight you take, estimated until then
--   * boats, zeppelins and trams: Blizzard's docks (TravelData.lua)
--   * your hearthstone, when it's ready and gets you closer
-- TV.Plan(map, x, y, title) works out the quickest mix (shortest total time) and returns the
-- steps; C.RouteSteps follows them with Kina's arrow, one step at a time.
local _, C = ...
local TV = {}
C.Travel = TV

TV.RUN = 7              -- yards a second on foot
TV.MOUNT = 1.6          -- mounted (WoW Forever: level 40)
TV.TERRAIN = 1.25       -- straight lines aren't roads
TV.FLY = 30             -- yards a second on a flight path (estimate until measured)
TV.FLY_BEND = 1.25      -- flight paths aren't straight either
TV.FLY_EXTRA = 15       -- take-off and landing
TV.RIDE = { boat = 150, zeppelin = 120, tram = 50, portal = 5 }   -- the crossing
TV.WAIT = { boat = 90, zeppelin = 90, tram = 20, portal = 0 }     -- waiting for it, on average
TV.HEARTH = 15          -- cast and loading
local HEARTHSTONE = 6948

local function side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Horde" and "H" or "A"
end
local function sideOK(s) return s == "N" or s == side() end
local function world(map, x, y, pct)
  if not (C.Route and C.Route.World and x and y) then return nil end
  if pct or x > 1 or y > 1 then x, y = x / 100, y / 100 end
  return C.Route.World(map, x, y)
end
local function dist(a, b)
  if not (a.wx and b.wx) or a.cont ~= b.cont then return nil end
  local dx, dy = a.wx - b.wx, a.wy - b.wy
  return math.sqrt(dx * dx + dy * dy)
end
local function short(name) return (tostring(name or ""):gsub(",.*$", "")) end

------------------------------------------------------------------ what you have
-- your flight points: { [name] = true }, nil until a flight map has been opened on this character
function TV.Known()
  return C.char and type(C.char.fp) == "table" and next(C.char.fp) and C.char.fp or nil
end
local function noteFlightMap()
  if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType) then return end
  local n = NumTaxiNodes() or 0
  if n == 0 then return end
  C.char.fp = type(C.char.fp) == "table" and C.char.fp or {}
  for i = 1, n do
    local nm, ty = TaxiNodeName(i), TaxiNodeGetType(i)
    if nm and (ty == "REACHABLE" or ty == "CURRENT" or ty == "DISTANT") then C.char.fp[nm] = true end
    if ty == "CURRENT" then TV.here = nm end
  end
end
-- flight times you've flown: C.db.flightTimes["A|B"] = seconds
local flying
local function onTaxi() return UnitOnTaxi and UnitOnTaxi("player") end
if hooksecurefunc and rawget(_G, "TakeTaxi") then
  hooksecurefunc("TakeTaxi", function(i)
    local to = TaxiNodeName and TaxiNodeName(i)
    if to and TV.here then flying = { from = TV.here, to = to, t = GetTime and GetTime() or 0, up = false } end
  end)
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "TAXIMAP_OPENED", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  if not (C.ready and C.char) then return end
  if e == "TAXIMAP_OPENED" then pcall(noteFlightMap)
  elseif e == "PLAYER_CONTROL_LOST" and flying then flying.up = true
  elseif e == "PLAYER_CONTROL_GAINED" and flying and flying.up and not onTaxi() then
    local secs = (GetTime and GetTime() or 0) - flying.t
    if secs > 10 and secs < 1800 then
      C.db.flightTimes = type(C.db.flightTimes) == "table" and C.db.flightTimes or {}
      C.db.flightTimes[flying.from .. "|" .. flying.to] = math.floor(secs + 0.5)
    end
    flying = nil
  end
end)

local function hearth()
  if not (GetItemCount and GetItemCount(HEARTHSTONE) > 0) then return nil, "no hearthstone" end
  local start, dur = 0, 0
  if C_Container and C_Container.GetItemCooldown then start, dur = C_Container.GetItemCooldown(HEARTHSTONE)
  elseif GetItemCooldown then start, dur = GetItemCooldown(HEARTHSTONE) end
  if (start or 0) > 0 and (dur or 0) > 1.5 then return nil, "hearthstone on cooldown" end
  local bind = GetBindLocation and GetBindLocation()
  if not bind or bind == "" then return nil end
  -- where it takes you: the flight master of that town
  for _, p in ipairs(C.Data.travel and C.Data.travel.fp or {}) do
    local town = short(p[1])
    if sideOK(p[5]) and (town == bind or bind:find(town, 1, true) or town:find(bind, 1, true)) then
      return { map = p[2], x = p[3], y = p[4], name = bind }
    end
  end
  return nil, "hearthstone set to " .. bind
end

------------------------------------------------------------------ the plan
-- returns { steps = { { how, text, map, x, y, title, radius } }, secs, notes = { ... } } or nil, why
function TV.Plan(map, x, y, title)
  if not (C.Route and C.Route.Player) then return nil, "no route support" end
  local pmap, px, py = C.Route.Player()
  if not pmap then return nil, "Kina can't tell where you are here" end
  local nodes = {}
  local function add(n)
    n.wx, n.wy, n.cont = world(n.map, n.x, n.y, n.pct)
    if n.wx then nodes[#nodes + 1] = n; n.i = #nodes; return n end
  end
  local S = add({ kind = "start", map = pmap, x = px, y = py, title = "you" })
  local G = add({ kind = "goal", map = map, x = x, y = y, title = title or "there" })
  if not (S and G) then return nil, "no map position for that place" end
  local known = TV.Known()
  local fps = {}
  for _, p in ipairs(C.Data.travel and C.Data.travel.fp or {}) do
    if sideOK(p[5]) and known and known[p[1]] then
      fps[#fps + 1] = add({ kind = "fp", name = p[1], map = p[2], x = p[3], y = p[4], pct = true, title = short(p[1]) .. " flight master" })
    end
  end
  local docks = {}
  for _, l in ipairs(C.Data.travel and C.Data.travel.links or {}) do
    if sideOK(l[8]) and l[5] then
      -- "Boat to Auberdine, Darkshore" -> walk to "the boat to Auberdine", arrive at "Auberdine"
      local dest = short((l[9]:gsub("^%a+ to ", ""):gsub(" and onto.*$", "")))
      local a = add({ kind = "dock", map = l[1], x = l[2], y = l[3], pct = true, how = l[7], dest = dest, title = "the " .. l[7] .. " to " .. dest })
      local b = add({ kind = "land", map = l[4], x = l[5], y = l[6], pct = true, title = dest .. " dock" })
      if a and b then docks[#docks + 1] = { a, b, l[7] } end
    end
  end
  local H, hearthWhy = hearth()
  local hn = H and add({ kind = "hearth", map = H.map, x = H.x, y = H.y, pct = true, title = H.name })
  -- edges
  local mounted = (UnitLevel and UnitLevel("player") or 1) >= 40
  local speed = TV.RUN * (mounted and TV.MOUNT or 1)
  local edges = {}
  local function edge(a, b, secs, how) edges[a.i] = edges[a.i] or {}; edges[a.i][#edges[a.i] + 1] = { b, secs, how } end
  for i = 1, #nodes do
    for j = 1, #nodes do
      local a, b = nodes[i], nodes[j]
      if i ~= j and b.kind ~= "start" and a.kind ~= "goal" then
        local d = dist(a, b)
        if d then edge(a, b, d * TV.TERRAIN / speed, "walk") end
      end
    end
  end
  local times = type(C.db.flightTimes) == "table" and C.db.flightTimes or {}
  for _, a in ipairs(fps) do
    for _, b in ipairs(fps) do
      local d = a ~= b and dist(a, b)
      if d then edge(a, b, times[a.name .. "|" .. b.name] or (d * TV.FLY_BEND / TV.FLY + TV.FLY_EXTRA), "fly") end
    end
  end
  for _, dk in ipairs(docks) do edge(dk[1], dk[2], (TV.RIDE[dk[3]] or 120) + (TV.WAIT[dk[3]] or 60), dk[3]) end
  if hn then edge(S, hn, TV.HEARTH, "hearth") end
  -- shortest time (Dijkstra; a hundred-odd places)
  local best, prev, done = { [S.i] = 0 }, {}, {}
  while true do
    local u, ub
    for i, v in pairs(best) do if not done[i] and (not ub or v < ub) then u, ub = i, v end end
    if not u or u == G.i then break end
    done[u] = true
    for _, e in ipairs(edges[u] or {}) do
      local v, c = e[1].i, ub + e[2]
      if not best[v] or c < best[v] then best[v], prev[v] = c, { u, e[3], e[2] } end
    end
  end
  if not best[G.i] then return nil, "no way there Kina knows (another continent with no boat it knows)" end
  -- the steps, walking legs merged
  local chain = {}
  local v = G.i
  while prev[v] do table.insert(chain, 1, { from = nodes[prev[v][1]], to = nodes[v], how = prev[v][2], secs = prev[v][3] }); v = prev[v][1] end
  local steps = {}
  for _, c in ipairs(chain) do
    local s = { how = c.how, map = c.to.map, x = c.to.x, y = c.to.y, title = c.to.title, secs = c.secs }
    local yd = dist(c.from, c.to)
    if c.how == "walk" then
      s.text = string.format("%s %d yd to %s", mounted and "Ride" or "Walk", math.floor((yd or 0) * TV.TERRAIN + 0.5), c.to.title)
      -- a flight master or a dock isn't a pin-point: close enough is there
      if c.to.kind == "fp" or c.to.kind == "dock" then s.radius = 25 end
    elseif c.how == "fly" then
      s.text = string.format("Fly %s to %s (about %d min)", short(c.from.name), short(c.to.name), math.max(1, math.floor(c.secs / 60 + 0.5)))
      s.radius = 80
    elseif c.how == "hearth" then
      s.text = "Hearth to " .. c.to.title; s.radius = 150
    else
      s.text = "Take the " .. c.how .. " to " .. (c.from.dest or c.to.title); s.radius = 80
    end
    steps[#steps + 1] = s
  end
  -- what it passed on, so the choice makes sense
  local notes = {}
  if not known then notes[#notes + 1] = "open any flight master once so Kina knows your flight points" end
  if hearthWhy then notes[#notes + 1] = hearthWhy end
  local direct = dist(S, G)
  if direct and #steps > 1 then
    local walk = direct * TV.TERRAIN / speed
    if walk > best[G.i] then notes[#notes + 1] = string.format("walking all the way: about %d min", math.floor(walk / 60 + 0.5)) end
  end
  return { steps = steps, secs = best[G.i], notes = notes }
end

-- "about 7 min"
function TV.Time(secs)
  if secs < 90 then return "about 1 min" end
  return string.format("about %d min", math.floor(secs / 60 + 0.5))
end

-- plan and follow it (falls back to a straight arrow when there's no plan)
function C.RouteSteps(map, x, y, title, opts)
  local plan, why = TV.Plan(map, x, y, title)
  if not plan or #plan.steps <= 1 then
    if why then C.Print("route: " .. why .. "; pointing straight there.") end
    return C.RouteToPoint(map, x, y, title, opts)
  end
  C.Print(string.format("route to %s, %s:", title or "there", TV.Time(plan.secs)))
  for i, s in ipairs(plan.steps) do C.Print(string.format("  %d. %s", i, s.text)) end
  for _, n in ipairs(plan.notes) do C.Print("  |cff9d9d9d(" .. n .. ")|r") end
  local first = plan.steps[1]
  return C.Route.Start({ map = first.map, x = first.x, y = first.y, title = string.format("1/%d: %s", #plan.steps, first.text),
    radius = first.radius, steps = plan.steps, step = 1, goal = title, dungeon = opts and opts.dungeon })
end
