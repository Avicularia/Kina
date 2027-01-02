-- Kina








local ADDON, C = ...
local GetItemInfo = C.GetItemInfo
local DR = {}
C.Runs = DR
DR.HOUR, DR.DAY = 5, 30
DR.BETWEEN = 20 * 60
DR.SAME = 30 * 60
DR.KEEP = 400

local function db()
  C.db.runs = type(C.db.runs) == "table" and C.db.runs or {}
  local d = C.db.runs
  d.list = type(d.list) == "table" and d.list or {}
  d.entries = type(d.entries) == "table" and d.entries or {}
  d.cap = type(d.cap) == "table" and d.cap or {}
  d.state = type(d.state) == "table" and d.state or {}
  return d
end
DR.DB = db
function DR.On() return C.settings.runTimer ~= false end
local function ck() return C.charKey or "?" end
local function now() return C.Now() end
function DR.Caps()
  local c = db().cap
  return tonumber(c.hour) or DR.HOUR, tonumber(c.day) or DR.DAY
end

function DR.Entries(at)
  at = at or now()
  local list = db().entries[ck()] or {}
  local hour, day, oldest = 0, 0, nil
  for _, t in ipairs(list) do
    if at - t < 86400 then day = day + 1 end
    if at - t < 3600 then hour = hour + 1; if not oldest or t < oldest then oldest = t end end
  end
  return hour, day, oldest and (oldest + 3600) or nil
end
local function prune()
  local e = db().entries[ck()]
  if not e then return end
  local keep = {}
  for _, t in ipairs(e) do if now() - t < 86400 then keep[#keep + 1] = t end end
  db().entries[ck()] = keep
end


function DR.Open()
  local st = db().state[ck()]
  local r = st and st.run and db().list[st.run]
  if r and not r.t1 then return r, st end
  return nil, st
end
local function close(r, at)
  if r and not r.t1 then r.t1 = at or now() end
end






function DR.Tidy()
  local d = db()
  local out, n, was = {}, 0, {}
  for _, r in ipairs(d.list) do was[tostring(r.d)] = (was[tostring(r.d)] or 0) + 1 end
  local keep = {}
  for i, r in ipairs(d.list) do
    local c = {}
    for k, v in pairs(r) do if type(v) == "table" then local t = {}; for a, b in pairs(v) do t[a] = b end; c[k] = t else c[k] = v end end
    keep[i] = c
  end
  for _, r in ipairs(d.list) do
    local p = out[#out]
    if p and p.d == r.d and p.ck == r.ck and p.t1 and r.t0 and math.abs(r.t0 - p.t1) <= 2 then
      p.t1 = r.t1
      p.gold, p.coin = (p.gold or 0) + (r.gold or 0), (p.coin or 0) + (r.coin or 0)
      p.picks, p.spent = (p.picks or 0) + (r.picks or 0), (p.spent or 0) + (r.spent or 0)
      p.items = type(p.items) == "table" and p.items or {}
      for id, q in pairs(type(r.items) == "table" and r.items or {}) do p.items[id] = (p.items[id] or 0) + q end
      n = n + 1
    else out[#out + 1] = r end
  end
  if n == 0 then return 0, {} end
  local seen, now_ = {}, {}
  for _, r in ipairs(out) do
    local k = tostring(r.d); seen[k] = (seen[k] or 0) + 1; r.n = seen[k]
    now_[tostring(r.d)] = (now_[tostring(r.d)] or 0) + 1
  end
  d.listBefore, d.list = keep, out
  local rows = {}
  for name, c in pairs(was) do if c ~= (now_[name] or 0) then rows[#rows + 1] = { name, c, now_[name] or 0 } end end
  table.sort(rows, function(a, b) return a[2] > b[2] end)
  return n, rows
end
function DR.TidyUndo()
  local d = db()
  if type(d.listBefore) ~= "table" then return false end
  d.list, d.listBefore = d.listBefore, nil
  return true
end



local function zoneNow()
  local z = GetRealZoneText and GetRealZoneText()
  if C.Plain then z = C.Plain(z) end
  return (type(z) == "string" and z ~= "") and z or nil
end
function DR.Away()
  local r, st = DR.Open()
  if not (r and st) or st.inside or not st.out then return false end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
  local z = zoneNow()
  if not z or z == st.last then return false end
  if not st.outZone then st.outZone = z; return false end
  if z ~= st.outZone then close(r, st.out); return true end
  return false
end
function DR.Tick()
  local r, st = DR.Open()
  if r and st and not st.inside and st.out and now() - st.out > DR.BETWEEN then close(r, st.out) end
  DR.Away()
end
local function instanceNow()
  if not IsInInstance then return nil end
  local inside, kind = IsInInstance()
  if not inside or kind ~= "party" then return nil end
  local name = GetInstanceInfo and GetInstanceInfo() or (GetRealZoneText and GetRealZoneText())
  return name
end

function DR.Enter(name, t)
  local d = db()
  local st = d.state[ck()]
  close((DR.Open()), t)
  local e = d.entries[ck()] or {}
  e[#e + 1] = t; d.entries[ck()] = e
  prune()
  local n = 0
  for _, x in ipairs(d.list) do if x.d == name then n = n + 1 end end
  d.list[#d.list + 1] = { d = name, ck = ck(), t0 = t, gold = 0, coin = 0, items = {}, picks = 0, spent = 0, n = n + 1 }
  while #d.list > DR.KEEP do table.remove(d.list, 1) end
  st.run = #d.list
  local hour = DR.Entries(t)


  if d.cap.hour and hour > d.cap.hour then d.cap.hour = nil end
  local capH = DR.Caps()
  if hour >= capH and C.Print then
    C.Print(string.format("this is your last dungeon entry this hour (%d of %d). The next one opens at %s.", hour, capH, date("%H:%M", (select(3, DR.Entries(t))) or t)))
  end
end






local function note(st, kind, extra)
  if st.seenKind == kind then return end
  st.seenKind = kind
  local l = db().trace or {}; db().trace = l
  l[#l + 1] = { t = now(), d = st.inside, k = kind, x = extra }
  while #l > 16 do table.remove(l, 1) end
end
function DR.SeeGUID(g, from)
  if not (C.db and DR.On()) then return end
  local st = db().state[ck()]
  if not (st and st.inside) then return end
  if issecretvalue and issecretvalue(g) then note(st, "hidden", from); return end
  if type(g) ~= "string" then return end
  local kind, server, copy = g:match("^(%a+)%-%d+%-(%d+)%-%d+%-(%d+)%-")
  if not (copy and (kind == "Creature" or kind == "Vehicle" or kind == "GameObject")) then
    if not g:find("^Player") and not g:find("^Pet") then note(st, "other", (g:match("^%a+") or "?") .. " " .. select(2, g:gsub("%-", "-"))) end
    return
  end
  local uid = server .. "-" .. copy
  if not st.uid then st.uid, st.uidZin = uid, st.zin; note(st, "first", from .. " " .. uid); return end
  if st.uid == uid then st.uidZin = st.zin; return end




  if st.uidZin == st.zin then st.uid = uid; st.seenKind = nil; note(st, "same visit", from .. " " .. uid); return end
  st.uid, st.uidZin, st.seenKind = uid, st.zin, nil
  note(st, "new copy", from .. " " .. uid)
  DR.Enter(st.inside, now())
  if C.Widget and C.Widget.RefreshRun then pcall(C.Widget.RefreshRun) end
end
function DR.SeeUnit(unit)
  if not UnitGUID then return end
  DR.SeeGUID(UnitGUID(unit), unit)
end
C.On("LOOT_OPENED", function()
  if not (GetLootSourceInfo and GetNumLootItems) then return end
  for slot = 1, GetNumLootItems() or 0 do
    local ok, g = pcall(GetLootSourceInfo, slot)
    if ok then pcall(DR.SeeGUID, g, "loot") end
  end
end)
C.On("PLAYER_TARGET_CHANGED", function() pcall(DR.SeeUnit, "target") end)
C.On("UPDATE_MOUSEOVER_UNIT", function() pcall(DR.SeeUnit, "mouseover") end)
C.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(DR.SeeUnit, unit) end)

C.On("PLAYER_LOGIN", function() if C.db then local d = db(); if not d.capFix2920 then d.capFix2920 = true; d.cap = {} end end end)

function DR.Zoned(name, reload)
  if not (C.db and DR.On()) then return end
  local d = db()
  d.state[ck()] = d.state[ck()] or {}
  local st = d.state[ck()]
  local t = now()
  DR.Tick()
  if name then
    if st.inside == name and DR.Open() then return end
    local fresh = not (st.last == name and st.out and t - st.out < DR.SAME and not st.reset)
    if reload and st.last == name and not st.reset then fresh = false end
    if not DR.Open() then fresh = true end
    st.inside, st.last, st.reset, st.outZone = name, name, nil, nil
    st.seenKind = nil
    st.zin = (tonumber(st.zin) or 0) + 1
    if fresh then st.uid = nil; DR.Enter(name, t)
    elseif st.ghostExit then st.uidZin = st.zin end
    st.ghostExit = nil
  else
    if st.inside then
      st.ghostExit = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") or nil
      st.inside, st.out, st.outZone = nil, t, nil
      local hour, _, opens = DR.Entries(t)
      if d.cap.hour and hour > d.cap.hour then d.cap.hour = nil end
      local capH = DR.Caps()
      if hour >= capH and C.Print and opens then
        C.Print(string.format("that was your last dungeon entry this hour (%d of %d). The next one opens at %s.", hour, capH, date("%H:%M", opens)))
      end
    end
  end
  if C.Widget and C.Widget.RefreshRun then pcall(C.Widget.RefreshRun) end
end

local function value(id, n) return ((C.LootWorth and C.LootWorth(id)) or 0) * (n or 1) end
function DR.Loot(id, n)
  local r = DR.Open()
  if not (r and id) then return end
  r.items[id] = (r.items[id] or 0) + (n or 1)
  r.gold = r.gold + value(id, n)
end
function DR.Coin(v)
  local r = DR.Open()
  if not (r and v and v > 0) then return end
  r.coin = r.coin + v; r.gold = r.gold + v
end
function DR.Pick()
  local r = DR.Open()
  if r then r.picks = (r.picks or 0) + 1 end
end

do
  local before
  C.On("MERCHANT_SHOW", function() before = GetMoney and GetMoney() end)
  C.On("MERCHANT_CLOSED", function()
    local r = DR.Open()
    local m = GetMoney and GetMoney()
    if r and before and m and m < before then r.spent = (r.spent or 0) + (before - m); r.gold = r.gold - (before - m) end
    before = nil
  end)
end

C.On("CHAT_MSG_SYSTEM", function(_, msg)
  if type(msg) ~= "string" then return end
  local fmt = INSTANCE_RESET_SUCCESS or "%s has been reset."
  local pat = "^" .. fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
  if msg:match(pat) and C.db then local st = db().state[ck()]; if st then st.reset = true end end

  if C.db and DR.On() and msg:lower():find("reset", 1, true) and not msg:match(pat) then
    local l = db().trace or {}; db().trace = l
    l[#l + 1] = { t = now(), k = "said", x = msg:sub(1, 90) }
    while #l > 16 do table.remove(l, 1) end
  end
  DR.Refused(msg)
end)

function DR.Refused(msg)
  if type(msg) ~= "string" or not msg:lower():find("too many instances", 1, true) then return end
  if not C.db then return end
  local hour, day = DR.Entries()
  local d = db()
  local capH, capD = DR.Caps()
  if day >= capD and hour < capH then d.cap.day = day elseif hour > 0 then d.cap.hour = hour end
  if C.Print then C.Print(string.format("the game says you've entered too many instances: Kina now counts %d an hour%s.", DR.Caps(), d.cap.day and (" and " .. d.cap.day .. " a day") or "")) end
end
C.On("UI_ERROR_MESSAGE", function(_, a, b) DR.Refused(type(b) == "string" and b or a) end)
C.On("PLAYER_ENTERING_WORLD", function(_, login, reload)
  if C.After then C.After(1, function() pcall(DR.Zoned, instanceNow(), reload or login) end) end
end)
C.On("ZONE_CHANGED_NEW_AREA", function() if C.After then C.After(1, function() pcall(DR.Zoned, instanceNow()) end) end end)


function DR.Secs(r) return math.max(0, (r.t1 or now()) - r.t0) end
function DR.Best(r)
  local best, bv
  for id, n in pairs(r.items or {}) do
    local v = value(id, n)
    if not bv or v > bv then best, bv = id, v end
  end
  return best, best and r.items[best] or 0
end
local function itemName(id)
  local nm = GetItemInfo and GetItemInfo(id)
  if not nm then local it = C.Item and C.Item(id); nm = it and it.name end
  return nm or ("item " .. id)
end
DR.ItemName = itemName

function DR.Of(dungeon, since)
  local out = {}
  for _, r in ipairs(db().list) do
    if r.d == dungeon and (not since or r.t0 >= since) then out[#out + 1] = r end
  end
  table.sort(out, function(a, b) return a.t0 > b.t0 end)
  return out
end
function DR.Average(list)
  local g, s, n = 0, 0, 0
  for _, r in ipairs(list) do if r.t1 and DR.Secs(r) >= 60 then g = g + r.gold; s = s + DR.Secs(r); n = n + 1 end end
  if n == 0 then return nil end
  return g / n, s / n, s > 0 and (g / s * 3600) or nil, n
end
function DR.Dungeons(since)
  local seen, out = {}, {}
  for _, r in ipairs(db().list) do
    if not seen[r.d] and (not since or r.t0 >= since) then seen[r.d] = true; out[#out + 1] = r.d end
  end
  table.sort(out)
  return out
end




function DR.Numbers()
  local num, seen = {}, {}
  for _, r in ipairs(db().list) do local k = tostring(r.d); seen[k] = (seen[k] or 0) + 1; num[r] = seen[k] end
  return num
end
function DR.Clock(s)
  s = math.floor((s or 0) + 0.5)
  local h = math.floor(s / 3600)
  if h > 0 then return string.format("%d:%02d:%02d", h, math.floor(s % 3600 / 60), s % 60) end
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function DR.Rows(since)
  local rows = {}
  local GREY, GOLDC = "|cff9d9d9d", "|cffffd24a"
  local num = DR.Numbers()
  for _, dn in ipairs(DR.Dungeons(since)) do
    local list = DR.Of(dn, since)
    local chars, nch = {}, 0
    for _, r in ipairs(list) do if not chars[r.ck or "?"] then chars[r.ck or "?"] = true; nch = nch + 1 end end
    local avgG, avgS, hour, n = DR.Average(list)
    rows[#rows + 1] = { head = true, cols = { "|cffffa10f" .. dn .. "|r", avgS and DR.Clock(avgS) or "", avgG and (GOLDC .. C.Money(math.floor(avgG + 0.5)) .. "|r") or "",
      hour and (GOLDC .. C.Money(math.floor(hour / 100 + 0.5) * 100) .. "|r") or "", "", n and (GREY .. "average of " .. n .. (n == 1 and " run" or " runs") .. ", door to door|r") or (GREY .. "no finished run yet|r") },
      sort = { dn, avgS or 0, avgG or 0, hour or 0, 0, "" }, group = dn }
    for _, r in ipairs(list) do
      local secs = DR.Secs(r)
      local best, bn = DR.Best(r)
      local rate = (r.t1 and secs >= 60) and (r.gold / secs * 3600) or nil
      local who = nch > 1 and ("  " .. (tostring(r.ck or ""):match("^[^%-]+") or "")) or ""
      rows[#rows + 1] = { group = dn, cols = { "   Run " .. (num[r] or r.n or "?") .. GREY .. "  " .. date("%m/%d %H:%M", r.t0) .. who .. (r.t1 and "" or "  (going on)") .. "|r", DR.Clock(secs),
        GOLDC .. C.Money(math.floor(r.gold + 0.5)) .. "|r", rate and C.Money(math.floor(rate / 100 + 0.5) * 100) or (GREY .. "-|r"), tostring(r.picks or 0),
        best and (itemName(best) .. (bn > 1 and (" x" .. bn) or "")) or (GREY .. "-|r") },
        sort = { dn, secs, r.gold, rate or 0, r.picks or 0, "" } }
    end
  end
  return rows
end


local runF
local function txt(parent, font, justify)
  local s = C.Text(parent, "OVERLAY", font or "GameFontHighlightSmall")
  if justify then s:SetJustifyH(justify) end
  if s.SetWordWrap then s:SetWordWrap(false) end
  return s
end
local function buildRun()
  if runF then return runF end
  if not (C.Widget and C.Widget.Panel) then return nil end
  runF = C.Widget.Panel(nil)
  local f = runF
  f.title = txt(f, "GameFontNormalSmall"); f.title:SetPoint("TOPLEFT", 9, -5)
  f.clock = txt(f, "GameFontNormalSmall", "RIGHT"); f.clock:SetPoint("TOPRIGHT", -9, -5)
  f.l1 = txt(f); f.l1:SetPoint("TOPLEFT", 9, -20)
  f.r1 = txt(f, nil, "RIGHT"); f.r1:SetPoint("TOPRIGHT", -9, -20)
  f.sep = f:CreateTexture(nil, "ARTWORK"); f.sep:SetColorTexture(0.35, 0.25, 0.14, 1); f.sep:SetHeight(1)
  f.sep:SetPoint("TOPLEFT", 9, -36); f.sep:SetPoint("TOPRIGHT", -9, -36)
  f.l2 = txt(f); f.l2:SetPoint("TOPLEFT", 9, -41)
  f.r2 = txt(f, "GameFontNormalSmall", "RIGHT"); f.r2:SetPoint("TOPRIGHT", -9, -41)
  f.boxes = {}
  for i = 1, 10 do
    local b = f:CreateTexture(nil, "ARTWORK"); b:SetSize(11, 8); b:Hide()
    local e = f:CreateTexture(nil, "BORDER"); e:SetSize(13, 10); e:SetPoint("CENTER", b, "CENTER"); e:SetColorTexture(0.55, 0.42, 0.2, 1); e:Hide()
    f.boxes[i] = { b = b, e = e }
  end
  f.l3 = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.l3:SetPoint("TOPLEFT", 9, -56); f.l3:SetJustifyH("LEFT")
  if f.l3.SetWordWrap then f.l3:SetWordWrap(true) end
  return f
end
function DR.Fill()
  local F = C.Fly
  if not (F and F.IsOut("run")) then return end
  local f = buildRun()
  if not f then return end
  local r = DR.Open()
  local st = db().state[ck()] or {}
  local dn = (r and r.d) or st.last or "Dungeon"
  local hour, _, opens = DR.Entries()
  local capH = DR.Caps()
  local last = hour >= capH
  f.title:SetText((last and "|cffffa040" or "|cffffa10f") .. "RUN " .. ((r and r.n) or "-") .. "|r  |cffffffff" .. dn .. "|r")
  f.clock:SetText("|cffffd24a" .. (r and DR.Clock(DR.Secs(r)) or "") .. "|r")
  local list = DR.Of(dn)
  local best
  for _, x in ipairs(list) do if x.t1 and (not best or x.gold > best.gold) then best = x end end
  f.l1:SetText(r and ("|cff7cfc00+" .. C.Money(math.floor(math.max(0, r.gold) + 0.5)) .. " so far|r") or "|cff9d9d9dbetween runs|r")
  f.r1:SetText(best and ("|cffcdc2a4best run " .. C.Money(math.floor(best.gold + 0.5)) .. " in " .. DR.Clock(DR.Secs(best)) .. "|r") or "")
  f.l2:SetText(last and "|cffffa040Last entry this hour|r" or "|cffcdc2a4Entries this hour|r")
  f.r2:SetText((last and "|cffffa040" or "|cffffffff") .. hour .. " of " .. capH .. "|r")
  local W = F.Wide and F.Wide() or 236
  local show = math.min(capH, 10)
  for i, b in ipairs(f.boxes) do
    if i <= show then
      b.b:ClearAllPoints(); b.b:SetPoint("RIGHT", f.r2, "LEFT", -8 - (show - i) * 15, 0)
      if i <= hour then
        if last then b.b:SetColorTexture(1, 0.6, 0.15, 1) else b.b:SetColorTexture(0.35, 0.85, 0.3, 1) end
      else b.b:SetColorTexture(0.08, 0.06, 0.04, 1) end
      b.b:Show(); b.e:Show()
    else b.b:Hide(); b.e:Hide() end
  end
  local h = 56
  if last and opens then
    f.l3:SetWidth(W - 18)
    f.l3:SetText("Next one opens at |cffffd24a" .. date("%H:%M", opens) .. "|r. Finish slowly or sell in between.")
    f.l3:Show(); h = h + math.max(12, math.ceil(f.l3:GetStringHeight() or 12)) + 4
  else f.l3:Hide() end
  f:SetHeight(h + 2)
  F.Fit("run")
end
function C.Widget_RefreshRun()
  local F = C.Fly
  if not F then return end
  DR.Tick()
  local r, st = DR.Open()
  local on = DR.On() and C.db and (r ~= nil or (st and st.inside)) and true or false
  local hour = DR.Entries()
  local last = hour >= (DR.Caps())
  local clock = r and DR.Clock(DR.Secs(r)) or ""
  F.Set("run", on, "Run " .. ((r and r.n) or "") .. " " .. clock, last and "warn" or nil, clock)
  if on then DR.Fill() end
end
if C.Fly then
  C.Fly.Add("run", { side = "bottom", frame = buildRun, fill = function() DR.Fill() end,
    tip = function()
      local hour, _, opens = DR.Entries()
      local capH = DR.Caps()

      local r = DR.Open()
      local which = r and string.format("%s, run %d on this character. ", tostring(r.d), r.n or 1) or ""
      return "Dungeon run", string.format("%sTimed from zone-in to the next zone-in: the walk, the reset and the vendor stop count while you stay in the zone outside. %d of %d dungeon entries used this hour%s. Click for this run.",
        which, hour, capH, (hour >= capH and opens) and (", the next opens at " .. date("%H:%M", opens)) or "")
    end })
end

do
  local acc = 0
  local tick = CreateFrame and CreateFrame("Frame")
  if tick then
    C.GuardScript(tick, "OnUpdate", "DungeonRuns:336", function(_, el)
      acc = acc + (el or 0)
      if acc < 1 then return end
      acc = 0
      if C.Widget and C.Widget.RefreshRun and C.db then pcall(C.Widget.RefreshRun) end
    end)
  end
end
C.Widget = C.Widget or {}
C.Widget.RefreshRun = C.Widget_RefreshRun
