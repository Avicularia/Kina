-- Kina











local ADDON, C = ...
local NS = {}
C.NodeSparkles = NS

NS.TEXTURE = 984391
NS.COUNT, NS.AREA, NS.OFFSET = 8, 80, -55

NS.COUNT = 16
NS.SPARK = 2
NS.CVARS = { { "SoftTargetInteract", "3" }, { "SoftTargetIconGameObject", "1" }, { "SoftTargetInteractArc", "2" }, { "SoftTargetInteractRange", "30" } }
NS.ORE, NS.HERB, NS.HARD = { 1, 0.85, 0.45 }, { 0.75, 1, 0.55 }, { 0.6, 0.6, 0.6 }

local function on() return not (C.settings and C.settings.nodeSparkles == false) end


local byName
local function nodeNamed(name)
  if not byName then
    byName = {}
    for _, n in pairs(C.Gather and C.Gather.NODES or {}) do byName[n[1]] = { prof = n[2], skill = n[3], item = n[4] } end
  end
  return name and byName[name]
end


local function store()
  C.db.sparkleCVars = type(C.db.sparkleCVars) == "table" and C.db.sparkleCVars or { saved = {}, applied = {} }
  return C.db.sparkleCVars
end
local function getCV(n) return C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(n) or (GetCVar and GetCVar(n)) end
local function setCV(n, v) if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, n, v) elseif SetCVar then return pcall(SetCVar, n, v) end end
local pending, applying = false, false
function NS.Apply()
  if InCombatLockdown and InCombatLockdown() then pending = true; return end
  pending = false
  local st = store()
  applying = true

  local pm = rawget(_G, "PM_Settings")
  local pmOn = type(pm) == "table" and type(pm.nodeSparkleCVars) == "table" and type(pm.nodeSparkleCVars.applied) == "table" and next(pm.nodeSparkleCVars.applied) ~= nil
  NS.pmOn = pmOn
  if on() and not pmOn then
    for _, e in ipairs(NS.CVARS) do
      local old = getCV(e[1])
      if old ~= nil and tostring(old) ~= e[2] then
        setCV(e[1], e[2])
        if tostring(getCV(e[1])) == e[2] then
          if st.saved[e[1]] == nil then st.saved[e[1]] = tostring(old) end
          st.applied[e[1]] = e[2]
        end
      end
    end
  else
    for n, old in pairs(st.saved) do
      if st.applied[n] and tostring(getCV(n)) == st.applied[n] then setCV(n, old) end
    end
    st.saved, st.applied = {}, {}
  end
  applying = false
end


local frames, spare = {}, {}
local seenAt = {}
local function sparkleFrame()
  local f = table.remove(spare)
  if f then return f end
  f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(NS.AREA, NS.AREA); f:Hide()
  f.sp = {}
  for i = 1, NS.COUNT do
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetTexture(NS.TEXTURE); t:SetBlendMode("ADD"); t:SetAlpha(0)
    f.sp[i] = { t = t, dur = 0.5 + 0.7 * math.random(), age = -math.random() * 1.2 }
  end

  C.GuardScript(f, "OnUpdate", "NodeSparkles:89", function(self, el)
    for _, s in ipairs(self.sp) do
      s.age = s.age + (el or 0)
      if s.age >= s.dur * 2 then
        s.age = 0
        s.dur = 0.5 + 0.7 * math.random()
        local sz = NS.AREA * (0.15 + 0.15 * math.random()) * NS.SPARK
        s.t:SetSize(sz, sz)
        s.t:ClearAllPoints(); s.t:SetPoint("CENTER", self, "CENTER", (math.random() - 0.5) * NS.AREA * 0.8, (math.random() - 0.5) * NS.AREA * 0.8)
      end
      local k = s.age < 0 and 0 or (s.age < s.dur and s.age / s.dur or 2 - s.age / s.dur)
      s.t:SetAlpha(math.max(0, k))
    end
  end)
  return f
end
local function hide(unit)
  local f = frames[unit]
  if not f then return end
  frames[unit] = nil
  f:Hide(); f:ClearAllPoints(); f:SetParent(UIParent)
  spare[#spare + 1] = f
end
local function show(unit)
  if not (on() and not NS.pmOn) or type(unit) ~= "string" or not unit:find("^nameplate%d+$") then return end
  if not (UnitIsGameObject and UnitIsGameObject(unit)) then hide(unit); return end
  local ok, name = pcall(UnitName, unit)
  local node = ok and nodeNamed(name)
  if not node then hide(unit); return end
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
  if not plate or (plate.IsForbidden and plate:IsForbidden()) then hide(unit); return end
  local mine = C.GatherSkill and C.GatherSkill(node.prof) or (C.char and C.char.prof and tonumber(C.char.prof[node.prof]))
  local col = (not mine or mine < (node.skill or 0)) and NS.HARD or (node.prof == "Herbalism" and NS.HERB or NS.ORE)
  local f = frames[unit] or sparkleFrame()
  frames[unit] = f
  f:SetParent(plate); f:ClearAllPoints(); f:SetPoint("CENTER", plate, "BOTTOM", 0, NS.OFFSET)
  for _, s in ipairs(f.sp) do s.t:SetVertexColor(col[1], col[2], col[3]) end
  f:Show()

  local R = C.Route
  if R and R.Player and R.World and node.item then
    local map, x, y = R.Player()
    local pn, pw; if map then pn, pw = R.World(map, x, y) end
    if pn then seenAt[node.item] = { t = GetTime and GetTime() or 0, n = pn, w = pw } end
  end
end

function C.MinimapNodes_Seen(p)
  local s = p and seenAt[p.item]
  if not s or ((GetTime and GetTime() or 0) - s.t) > 4 then return false end
  local dn, dw = p.n - s.n, p.w - s.w
  return dn * dn + dw * dw <= 35 * 35
end
if C.MinimapNodes then C.MinimapNodes.Seen = C.MinimapNodes_Seen end

C.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(show, unit) end)
C.On("NAME_PLATE_UNIT_REMOVED", function(_, unit) hide(unit) end)
C.On("PLAYER_LOGIN", function() if C.After then C.After(3, function() pcall(NS.Apply) end) else pcall(NS.Apply) end end)
C.On("PLAYER_REGEN_ENABLED", function() if pending then pcall(NS.Apply) end end)
C.On("CVAR_UPDATE", function(_, name)
  if applying or not name then return end

  if tostring(name):lower() == "softtargetinteract" and on() and tostring(getCV("SoftTargetInteract")) ~= "3" then
    C.settings.nodeSparkles = false
    store().saved, store().applied = {}, {}
    if C.Print then C.Print("node sparkles off (you switched the interact key off). Settings > Node sparkles turns them back on.") end
  end
end)

function NS.SetOn(v)
  C.settings.nodeSparkles = v and true or false
  pcall(NS.Apply)
  if not v then for u in pairs(frames) do hide(u) end end
end
