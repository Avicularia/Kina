-- Kina






local _, C = ...
local O = {}
C.Objectives = O
O.LIST = {
  { key = "xmas2026", name = "Father Christmas 2026", season = "S1", rank = 2,
    skins = { "evergreen", "frost" }, auto = "frost", title = "Father Christmas 2026", titleKey = "objxmas2026" },
}
function O.Get(key) for _, o in ipairs(O.LIST) do if o.key == key then return o end end end
function O.ByTitleKey(k) for _, o in ipairs(O.LIST) do if o.titleKey == k then return o end end end
function O.ForSkin(skin)
  for _, o in ipairs(O.LIST) do for _, s in ipairs(o.skins or {}) do if s == skin then return o end end end
end
local function store()
  if not C.db then return {} end
  C.db.objectives = type(C.db.objectives) == "table" and C.db.objectives or {}
  return C.db.objectives
end
local function rankNow()
  local PG = C.Progress
  if not (PG and PG.State and PG.Rank) then return 1 end
  local ok, st = pcall(PG.State)
  return ok and type(st) == "table" and (PG.Rank(st.renown)) or 1
end

function O.Open(o) return o ~= nil and C.Season ~= nil and C.Season.id == o.season end

function O.Progress(o)
  if not o then return 0, 0 end
  return math.min(rankNow(), o.rank or 1), o.rank or 1
end

function O.Done(key)
  local o = O.Get(key)
  if not o then return false end
  local s = store()
  if s[key] then return true end
  if O.Open(o) and rankNow() >= (o.rank or 1) and C.db then
    s[key] = { t = (C.Now and C.Now()) or 0 }
    O.fresh = O.fresh or {}; O.fresh[#O.fresh + 1] = o
    return true
  end
  return false
end

function O.Need(o)
  local sn = (C.Season and C.Season.id == o.season and C.Season.name) or o.season
  return string.format("Seasonal Objective: Renown rank %d in %s", o.rank or 1, sn)
end







function O.SkinName(key) local sk = C.Skin and C.Skin.SKINS and C.Skin.SKINS[key]; return sk and sk.name or key end
function O.Wear(key)
  if not (C.db and C.Skin and C.Skin.SKINS and C.Skin.SKINS[key]) then return false end
  C.db.skin = key
  if C.settings and C.settings.look == "classic" then C.settings.look = nil end
  return true
end

function O.NeedsReload()
  local cur = C.Skin and C.Skin.Current and C.Skin.Current() or nil
  return C.db ~= nil and (C.db.skin or false) ~= (cur or false)
end
function O.AskReload()
  if not O.NeedsReload() then return false end
  local name = C.db.skin and O.SkinName(C.db.skin) or "Forged Iron"


  if C.Dialogs and C.ShowPopup then
    C.Dialogs.KINA_OBJ_RELOAD = C.Dialogs.KINA_OBJ_RELOAD or {
      text = "Kina: %s is your window skin now.\n\nReload to put it on every Kina window?", button1 = "Reload now", button2 = "Later",
      OnAccept = function() C.Reload() end, timeout = 0, whileDead = true, hideOnEscape = true }
    C.ShowPopup("KINA_OBJ_RELOAD", name)
  end
  return true
end

function O.AskWhich(o)
  if not (C.Dialogs and C.ShowPopup and o and o.skins and #o.skins >= 2) then return false end
  local first, second = o.auto or o.skins[1], nil
  for _, k in ipairs(o.skins) do if k ~= first then second = second or k end end
  local function pick(k)
    O.Wear(k)
    local s = store(); if type(s[o.key]) == "table" then s[o.key].picked = k end
    if C.settings then C.settings.setupDone = type(C.settings.setupDone) == "table" and C.settings.setupDone or {}; C.settings.setupDone[o.key] = true end
    if O.NeedsReload() then C.Reload() end
  end
  C.Dialogs.KINA_OBJ_WHICH = {
    text = "Kina: %s reached!\n\nPick your window skin. Kina reloads to put it on.\n(No pick: " .. O.SkinName(first) .. ".)",
    button1 = O.SkinName(first), button2 = O.SkinName(second),
    OnAccept = function() pick(first) end,
    OnCancel = function(_, _, why) if why == "clicked" then pick(second) end end,
    timeout = 0, whileDead = true, hideOnEscape = false }
  O.pickFns = { [first] = function() pick(first) end, [second] = function() pick(second) end }
  C.ShowPopup("KINA_OBJ_WHICH", o.name)
  return true
end
function O.PutOn(fresh)
  local s, put, obj = store(), nil, nil
  for _, o in ipairs(O.LIST) do
    local e = s[o.key]
    local k = o.auto or (o.skins and o.skins[1])
    if type(e) == "table" and not e.applied and k then
      e.applied = true
      if C.db and not C.db.skin and not (C.settings and C.settings.look == "classic") then
        O.Wear(k); put, obj = k, o
      end
    end
  end
  if put then
    if C.Print then C.Print("|cffffc54a" .. O.SkinName(put) .. "|r is your window skin now. Type /reload to see it; change it any time under Cosmetics.") end

    local isFresh = false
    for _, o in ipairs(fresh or {}) do if o == obj then isFresh = true end end
    if isFresh then O.AskWhich(obj) end
  end
  return put
end

function O.Check()
  for _, o in ipairs(O.LIST) do O.Done(o.key) end
  local f = O.fresh; O.fresh = nil
  for _, o in ipairs(f or {}) do
    local names = {}
    for _, s in ipairs(o.skins or {}) do local sk = C.Skin and C.Skin.SKINS and C.Skin.SKINS[s]; if sk then names[#names + 1] = sk.name end end
    if C.Print then
      C.Print("|cffffc54aSeasonal Objective reached:|r |cffff6a3c" .. o.name .. "|r. Yours to keep: the "
        .. table.concat(names, " and ") .. " window skin" .. (#names > 1 and "s" or "") .. (o.title and (" and the title \"" .. o.title .. "\"") or "")
        .. ". Pick them under Cosmetics on the You tab.")
    end
    if C.PlayCue then pcall(C.PlayCue, "level") end
  end
  pcall(O.PutOn, f)
  return f and #f or 0
end
C.On("PLAYER_LOGIN", function()
  if not C.After then return end
  local function loop() pcall(O.Check); C.After(60, loop) end
  C.After(12, loop)
end)
