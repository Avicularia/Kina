-- Kina






local ADDON, C = ...
local GetItemInfo, GetItemCount, GetItemIcon, GetItemCooldown = C.GetItemInfo, C.GetItemCount, C.GetItemIcon, C.GetItemCooldown
local CD = {}
C.Cooldowns = CD

CD.SALT = 15846
CD.MIN = 3600

local function now() return C.Now() end
function CD.Forget() if CD._fresh then CD._fresh() end; if C.Widget and C.Widget.Dirty then C.Widget.Dirty("cooldowns") end end
local function store(ck)
  C.db.cooldowns = type(C.db.cooldowns) == "table" and C.db.cooldowns or {}
  ck = ck or C.charKey or "?"
  if type(C.db.cooldowns[ck]) ~= "table" then C.db.cooldowns[ck] = {} end
  return C.db.cooldowns[ck]
end

function CD.KeyOf(name)
  if type(name) ~= "string" or name == "" then return nil end
  if name:find("^Transmute") then return "Transmute" end
  return name
end

function CD.Known(name)
  return type(name) == "string" and (name:find("^Transmute") ~= nil or name == "Mooncloth")
end


function CD.Is(name)
  local key = CD.KeyOf(name)
  if not key then return false end
  if CD.Known(name) then return true end
  for _, t in pairs(type(C.db.cooldowns) == "table" and C.db.cooldowns or {}) do if type(t) == "table" and t[key] then return true end end
  return false
end


function CD.Note(name, left, prof, icon, ck)
  local key = CD.KeyOf(name)
  if not key then return nil end
  local t = store(ck)
  local e = type(t[key]) == "table" and t[key] or {}
  local was = e.ready
  local wasProf, wasIcon = e.prof, e.icon
  e.name, e.prof, e.icon = key, prof or e.prof, icon or e.icon
  e.ready = now() + math.max(0, math.floor((left or 0) + 0.5))
  e.seen = now()

  if (left or 0) > 0 and (not was or was <= now() or e.ready > was + 60) then e.said = nil end
  t[key] = e

  if not was or math.abs(e.ready - was) > 2 or e.prof ~= wasProf or e.icon ~= wasIcon then CD.Forget() end
  return e
end



local function gatherOne(found, name, cd, icon)
  local key = CD.KeyOf(name)
  cd = tonumber(cd) or 0
  if not (key and (cd >= CD.MIN or store()[key] or CD.Known(name))) then return end
  local f, left = found[key], cd >= CD.MIN and cd or 0
  if not f or left > f.left then found[key] = { left = left, name = name, icon = icon } end
end
local function noteAll(found, prof)
  local n = 0
  for _, f in pairs(found) do CD.Note(f.name, f.left, prof, f.icon); n = n + 1 end
  if n > 0 then CD.Check() end
  return n
end




function CD.RecipeLeft(id)
  local t = C_TradeSkillUI
  if not (id and t and t.GetRecipeCooldown) then return nil end
  local ok, cd, _, charges, most = pcall(t.GetRecipeCooldown, id)
  if not ok then return nil end
  cd, charges, most = C.Plain(cd), C.Plain(charges), C.Plain(most)
  if (tonumber(most) or 0) > 0 and (tonumber(charges) or 0) > 0 then return 0 end
  return tonumber(cd) or 0
end
function CD.FromWindow(t, ids, prof)
  if not (t and t.GetRecipeCooldown and type(ids) == "table") then return 0 end
  local found = {}
  for _, id in ipairs(ids) do
    local info = t.GetRecipeInfo and t.GetRecipeInfo(id)
    if info and info.learned and info.name then gatherOne(found, info.name, CD.RecipeLeft(id), info.icon) end
  end
  return noteAll(found, prof)
end

function CD.ScanWindow()
  if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillCooldown) then return 0 end
  local prof = GetTradeSkillLine and GetTradeSkillLine() or nil
  local found = {}
  for i = 1, GetNumTradeSkills() or 0 do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind ~= "header" and kind ~= "subheader" then
      gatherOne(found, name, GetTradeSkillCooldown(i), GetTradeSkillIcon and GetTradeSkillIcon(i) or nil)
    end
  end
  return noteAll(found, prof)
end

function CD.OnCast(spellID)
  spellID = C.Plain(spellID)
  if not spellID then return end
  local name = C.SpellName and C.SpellName(spellID)
  local recipe = (C.db.recipes and C.db.recipes[spellID]) or (C.Data and C.Data.recipes and C.Data.recipes[spellID])
  if not name or not (recipe or CD.Known(name) or store()[CD.KeyOf(name) or ""]) then return end
  C.After(1, function()
    local left = CD.RecipeLeft(spellID) or 0
    if left < CD.MIN and GetTime then
      local s, d
      if C_Spell and C_Spell.GetSpellCooldown then
        local ok, t = pcall(C_Spell.GetSpellCooldown, spellID)
        if ok and type(t) == "table" then s, d = t.startTime, t.duration end
      elseif GetSpellCooldown then s, d = GetSpellCooldown(spellID) end
      s, d = tonumber(C.Plain(s)) or 0, tonumber(C.Plain(d)) or 0
      if d >= CD.MIN then left = CD.LeftOf(s, d) end
    end
    if left >= CD.MIN - 60 then
      CD.Note(name, left, type(recipe) == "table" and recipe.prof or nil, nil)
      CD.Check()
    end
  end)
end



CD.WRAP = 4294967.296
function CD.LeftOf(s, d, t)
  s, d, t = tonumber(s) or 0, tonumber(d) or 0, tonumber(t) or (GetTime and GetTime()) or 0
  if d <= 0 then return 0 end
  if s > t + 1 then s = s - CD.WRAP end
  local left = s + d - t
  if left > d then left = d end
  return left > 0 and left or 0
end

function CD.ScanItems()
  if (tonumber(C.Plain(GetItemCount(CD.SALT))) or 0) <= 0 then return end
  local s, d = GetItemCooldown(CD.SALT)
  s, d = tonumber(C.Plain(s)) or 0, tonumber(C.Plain(d)) or 0
  local name = GetItemInfo(CD.SALT) or "Salt Shaker"
  local icon = GetItemIcon(CD.SALT)
  local left = (d > 1.5 and GetTime) and CD.LeftOf(s, d) or 0
  local e = store()[name]

  if e and d > 1.5 and (e.ready or 0) - now() > d + 60 then e.ready = 0 end

  if left > 0 or not e or (e.ready or 0) > now() then CD.Note(name, left, "Leatherworking", icon) end
end


local function classOf(ck) local r = C.db and C.db.chars and C.db.chars[ck]; return r and r.class end
local function first(ck) return tostring(ck):match("^([^%-]+)") or tostring(ck) end


local unseen, unseenAt = {}, -99
CD._fresh = function() unseenAt = -99 end
function CD.Unseen()
  if now() - unseenAt < 30 then return unseen end
  unseenAt = now()
  local out, had = {}, {}
  for _, r in pairs(C.db and type(C.db.recipes) == "table" and C.db.recipes or {}) do
    if type(r) == "table" and CD.Known(r.name) and type(r.owners) == "table" then
      local key = CD.KeyOf(r.name)
      for ck in pairs(r.owners) do
        local ch = C.db.chars and C.db.chars[ck]
        local seen = type(C.db.cooldowns) == "table" and type(C.db.cooldowns[ck]) == "table" and C.db.cooldowns[ck][key]
        if ch and not seen and not had[ck .. key] and not (type(ch.prof) == "table" and next(ch.prof) and r.prof and not ch.prof[r.prof]) then
          had[ck .. key] = true
          out[#out + 1] = { ck = ck, who = first(ck), class = classOf(ck), key = key, name = key, prof = r.prof, unseen = true }
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.who .. a.name < b.who .. b.name end)
  unseen = out
  return out
end

function CD.List()
  local out = {}
  for ck, t in pairs(C.db and type(C.db.cooldowns) == "table" and C.db.cooldowns or {}) do
    if type(t) == "table" then
      for key, e in pairs(t) do
        if type(e) == "table" and tonumber(e.ready) then


          if e.ready - now() > 40 * 86400 then e.ready = e.ready - CD.WRAP end
          out[#out + 1] = { ck = ck, who = first(ck), class = classOf(ck), key = key, name = e.name or key, prof = e.prof, icon = e.icon, ready = e.ready }
        end
      end
    end
  end
  local n = now()
  table.sort(out, function(a, b)
    local ra, rb = a.ready <= n, b.ready <= n
    if ra ~= rb then return ra end
    if a.ready ~= b.ready then return a.ready < b.ready end
    return a.who .. a.name < b.who .. b.name
  end)
  return out
end
function CD.Ready()
  local out, n = {}, now()
  for _, e in ipairs(CD.List()) do if e.ready <= n then out[#out + 1] = e end end
  return out
end
function CD.Left(e)
  local d = (e.ready or 0) - now()
  if d <= 0 then return "READY" end
  if d >= 86400 then return string.format("%dd %dh", math.floor(d / 86400), math.floor(d % 86400 / 3600)) end
  if d >= 3600 then return string.format("%dh %dm", math.floor(d / 3600), math.floor(d % 3600 / 60)) end
  return math.max(1, math.ceil(d / 60)) .. "m"
end
function CD.Ago(e)
  local d = now() - (e.ready or 0)
  if d < 60 then return "just now" end
  if d < 3600 then return math.floor(d / 60) .. "m ago" end
  if d < 2 * 86400 then return math.floor(d / 3600) .. "h ago" end
  return math.floor(d / 86400) .. " days ago"
end






local RL = {}
CD.Reals = RL
RL.ID = 3469
RL.DAY = 86400
RL.NO_PAY_SECS = 90

RL.DATA = {
  { "Blackmaw Hold", "Impaan the Imprisoner=1;Bonesnout the Unbroken=1;Withermaw=1;Elder Shaman Bloodmane=1;Blackmaw Behemoth=1;Unbound Spirit=1;Varrox Bleakhoof=1" },
  { "Blackrock Depths", "Fineous Darkvire=1;Lord Incendius=1;Bael'Gar=1;General Angerforge=1;Golem Lord Argelmach=1;Hurley Blackbreath=1;Phalanx=1;Ambassador Flamelash=1;Magmus=1;Emperor Dagran Thaurissan=2" },
  { "Lower Blackrock Spire", "Highlord Omokk=1;Shadow Hunter Vosh'gajin=1;War Master Voone=1;Mother Smolderweb=1;Urok Doomhowl=1;Halycon=1;Gizrul the Slavener=1;Overlord Wyrmthalak=3" },
  { "Upper Blackrock Spire", "Pyroguard Emberseer=1;Warchief Rend Blackhand=1;The Beast=1;General Drakkisath=3" },
  { "Dire Maul East", "Pusillin=1;Zevrim Thornhoof=1;Hydrospawn=1;Lethtendris=1;Alzzin the Wildshaper=1" },
  { "Dire Maul North", "King Gordok=3" },
  { "Dire Maul West", "Tendris Warpwood=1;Magister Kalendris=1;Illyana Ravenoak=1;Immol'thar=1;Prince Tortheldrin=1" },
  { "Scholomance", "Kirtonos the Herald=1;Jandice Barov=1;Rattlegore=1;Marduk Blackpool=1;Vectus=1;Ras Frostwhisper=1;Instructor Malicia=1;Doctor Theolen Krastinov=1;Lorekeeper Polkelt=1;The Ravenian=1;Lord Alexei Barov=1;Lady Illucia Barov=1;Darkmaster Gandling=1" },
  { "Shaper's Terrace", "Titanosaur=1;Venomridge=1;Thunderhoof=1;Direhorn Matriarch=1;Cinder=1;Bolt=1;Snowtalon=1;Vitrix=1;Izha'Rel/Tor'Rel=1;Nanaya=1" },
  { "Stratholme Living", "The Unforgiven=1;Timmy the Cruel=1;Malor the Zealous=1;Postmaster Malown=1;Ezra Grimm=1;Cannon Master Willey=1;Archivist Galford=1;Balnazzar=1" },
  { "Stratholme Undead", "Nerub'enkan=1;Baroness Anastari=1;Maleki the Pallid=1;Magistrate Barthilas=1;Ramstein the Gorger=1;Baron Rivendare=2" },
  { "Sunken Temple", "Atal'alarion=1;Morphaz/Hazzas=1;Jammal'an/Ogom=1;Dreamscythe/Weaver=1;Shade of Eranikus=1;Avatar of Hakkar=1" },
}
RL.list, RL.byName = {}, {}
for _, d in ipairs(RL.DATA) do
  local dg = { name = d[1], bosses = {}, total = 0 }
  for part in d[2]:gmatch("[^;]+") do
    local names, n = part:match("^(.-)=(%d+)$")
    local b = { name = names:gsub("/", " & "), n = tonumber(n), dungeon = dg.name }
    b.name = (names:gsub("/", " & "))
    for alias in names:gmatch("[^/]+") do RL.byName[alias:lower()] = b end
    dg.bosses[#dg.bosses + 1] = b
    dg.total = dg.total + b.n
  end
  RL.list[#RL.list + 1] = dg
end

function RL.Find(name)
  if type(name) ~= "string" or name == "" then return nil end
  local l = name:lower()
  if RL.byName[l] then return RL.byName[l] end
  for alias, b in pairs(RL.byName) do
    if l:sub(1, #alias + 1) == alias .. " " then return b end
  end
  return nil
end
local function rstore(ck)
  C.db.reals = type(C.db.reals) == "table" and C.db.reals or {}
  C.db.reals.chars = type(C.db.reals.chars) == "table" and C.db.reals.chars or {}
  ck = ck or C.charKey or "?"
  local t = C.db.reals.chars[ck]
  if type(t) ~= "table" then t = { b = {} }; C.db.reals.chars[ck] = t end
  if type(t.b) ~= "table" then t.b = {} end
  return t
end
function RL.Rule() return type(C.db.reals) == "table" and C.db.reals.rule or nil end

local seen, lastBoss, lootBoss, gainedInLoot = {}, nil, nil, false
function RL.See(unit)
  if not (UnitName and UnitExists and UnitExists(unit)) then return end
  local name, guid = UnitName(unit), UnitGUID and UnitGUID(unit)
  if C.Plain then name, guid = C.Plain(name), C.Plain(guid) end
  local b = RL.Find(name)
  if not b then return end
  if type(guid) == "string" then seen[guid] = b end
  lastBoss = { b = b, t = now() }
  return b
end
function RL.Qty()
  local ok, info = pcall(function() return C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(RL.ID) end)
  local q = ok and type(info) == "table" and info.quantity or nil
  if C.Plain then q = C.Plain(q) end
  return tonumber(q)
end
local function untilReset()
  local ok, s = pcall(function() return GetQuestResetTime and GetQuestResetTime() end)
  s = ok and tonumber(s) or nil
  return (s and s > 0 and s <= RL.DAY) and s or nil
end



local function rtrace(row)
  C.db.reals = type(C.db.reals) == "table" and C.db.reals or {}
  local tr = type(C.db.reals.trace) == "table" and C.db.reals.trace or {}
  C.db.reals.trace = tr
  row.v = C.version
  tr[#tr + 1] = row
  while #tr > 40 do table.remove(tr, 1) end
end





local killed
function RL.Loose(name)
  if type(name) ~= "string" or name == "" then return nil end
  local l = name:lower()
  for alias, b in pairs(RL.byName) do
    if #alias >= 5 and (l:find(alias, 1, true) or (#l >= 5 and alias:find(l, 1, true))) then return b end
  end
  return nil
end
function RL.Encounter(name, success)
  if C.Plain then name = C.Plain(name) end
  if type(name) ~= "string" then return nil end
  local b = RL.Find(name) or RL.Loose(name)
  if b then lastBoss = { b = b, t = now() } end
  if success == 1 or success == true then
    local kt = now()
    killed = { b = b, t = kt, name = name }
    if not b then rtrace({ t = kt, n = 0, why = "boss killed that isn't in the list: " .. name }) end




    if b and C.After then
      C.After(RL.NO_PAY_SECS, function()
        local ok = pcall(function()
          local st = rstore()
          local e = st.b[b.name]
          if e and ((tonumber(e.t) or 0) >= kt - 5 or RL.ReadyAt(e) > now()) then return end
          local left = untilReset()
          st.b[b.name] = { t = kt, r = left and (now() + left) or nil, guess = true }
          rtrace({ t = now(), n = 0, took = b.name, why = "killed and no Real came: it had already paid today" })
          if C.Widget and C.Widget.RefreshCooldowns then pcall(C.Widget.RefreshCooldowns) end
        end)
      end)
    end
  end
  return b
end
C.On("ENCOUNTER_START", function(_, id, name) pcall(RL.Encounter, name, false) end)
C.On("ENCOUNTER_END", function(_, id, name, diff, size, success) pcall(RL.Encounter, name, success) end)

function RL.Gain(n, boss)
  local st, t = rstore(), now()
  n = tonumber(n) or 0
  local kb = killed and t - killed.t <= 600 and killed.b or nil


  local okT, tb = pcall(RL.See, "target"); tb = okT and tb or nil
  local dead = false
  if tb then local okD, dd = pcall(function() return UnitIsDead and UnitIsDead("target") end); dead = okD and dd and true or false end
  local strong = boss or kb or lootBoss or (tb and dead and tb) or nil
  local weak = tb or (lastBoss and t - lastBoss.t <= 600 and lastBoss.b) or nil
  local b = strong or weak
  gainedInLoot = true
  local row = { t = t, n = n, q = RL.Qty(), kill = killed and (killed.name .. " " .. math.floor(t - killed.t) .. "s") or nil,
    loot = lootBoss and lootBoss.name or nil, tgt = tb and tb.name or nil, dead = dead or nil,
    last = lastBoss and lastBoss.b.name or nil, age = lastBoss and math.floor(t - lastBoss.t) or nil }
  if not b then row.why = "no boss seen"; rtrace(row); return nil end


  if n > b.n and not strong then row.why = "more than " .. b.name .. " gives (" .. b.n .. ")"; rtrace(row); return nil end
  row.took = b.name; rtrace(row)
  if kb and b == kb then killed = nil end
  local e = st.b[b.name]

  if e and e.t and t - e.t < RL.DAY - 600 and t - e.t > 300 then C.db.reals.rule = "day" end
  local left = untilReset()
  st.b[b.name] = { t = t, r = left and (t + left) or nil, n = (n ~= b.n) and n or nil }
  if C.Widget and C.Widget.RefreshCooldowns then pcall(C.Widget.RefreshCooldowns) end
  return b
end
function RL.Check()
  local q = RL.Qty()
  if not q then return end
  local st = rstore()
  if st.q and q > st.q then RL.Gain(q - st.q) end
  st.q = q
  st.qt = now()
end

function RL.ReadyAt(e)
  if type(e) ~= "table" or not tonumber(e.t) then return 0 end
  if (RL.Rule() == "day" or e.guess) and tonumber(e.r) then return e.r end
  return e.t + RL.DAY
end



function RL.Mine()
  local lvl = UnitLevel and tonumber(C.Plain and C.Plain(UnitLevel("player")) or UnitLevel("player")) or 0
  return lvl >= 55 or (RL.Qty() or 0) > 0
end
function RL.Rows(all)
  local out, t = {}, now()
  local chars = type(C.db.reals) == "table" and type(C.db.reals.chars) == "table" and C.db.reals.chars or {}
  if all and C.charKey and RL.Mine() then
    local mine = type(chars[C.charKey]) == "table" and type(chars[C.charKey].b) == "table" and chars[C.charKey].b or {}
    for i, dg in ipairs(RL.list) do
      local any = false
      for _, b in ipairs(dg.bosses) do if mine[b.name] then any = true end end
      if not any then
        local row = { ck = C.charKey, who = first(C.charKey), class = classOf(C.charKey), dungeon = dg.name, order = i, n = #dg.bosses, ready = #dg.bosses, bosses = {}, mine = true, fresh = true }
        for _, b in ipairs(dg.bosses) do row.bosses[#row.bosses + 1] = { name = b.name, n = b.n, ready = 0 } end
        out[#out + 1] = row
      end
    end
  end
  for ck, st in pairs(chars) do
    if type(st) == "table" and type(st.b) == "table" then
      for i, dg in ipairs(RL.list) do
        local row = { ck = ck, who = first(ck), class = classOf(ck), dungeon = dg.name, order = i, n = #dg.bosses, ready = 0, bosses = {}, mine = ck == C.charKey }
        local any = false
        for _, b in ipairs(dg.bosses) do
          local e = st.b[b.name]
          local at = e and RL.ReadyAt(e) or 0
          if e then any = true end
          if at <= t then row.ready = row.ready + 1 elseif not row.next or at < row.next then row.next = at end
          row.bosses[#row.bosses + 1] = { name = b.name, n = b.n, ready = at }
        end
        if any then out[#out + 1] = row end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.mine ~= b.mine then return a.mine end
    if (a.fresh or false) ~= (b.fresh or false) then return not a.fresh end
    if a.who ~= b.who then return a.who < b.who end
    return a.order < b.order
  end)
  return out
end
C.On("PLAYER_TARGET_CHANGED", function() pcall(RL.See, "target") end)
C.On("UPDATE_MOUSEOVER_UNIT", function() pcall(RL.See, "mouseover") end)
local function lootOpened()
  gainedInLoot = false
  if not (GetNumLootItems and GetLootSourceInfo) then return end
  for slot = 1, GetNumLootItems() do
    local src = { pcall(GetLootSourceInfo, slot) }
    for i = 2, #src do
      local g = C.Plain and C.Plain(src[i]) or src[i]
      if type(g) == "string" and seen[g] then lootBoss = seen[g] end
    end
  end
end
C.On("LOOT_OPENED", function() pcall(lootOpened) end)
C.On("LOOT_CLOSED", function()
  pcall(RL.Check)

  if lootBoss and not gainedInLoot and not RL.Rule() then
    local e = rstore().b[lootBoss.name]
    local t = now()
    if e and tonumber(e.r) and t > e.r + 300 and t < e.t + RL.DAY - 600 then C.db.reals.rule = "roll" end
  end
  lootBoss = nil
end)
C.On("CURRENCY_DISPLAY_UPDATE", function() pcall(RL.Check) end)
C.On("CHAT_MSG_CURRENCY", function() pcall(RL.Check) end)


C.On("PLAYER_LOGIN", function()
  if not C.After then return end




  local n = 0
  local function loop()
    n = n + 1
    local inside = IsInInstance and C.Plain(IsInInstance())
    if inside == true or n % 15 == 0 then pcall(RL.Check) end
    C.After(2, loop)
  end
  C.After(5, loop)
end)


local function line(list)
  local bits = {}
  for _, e in ipairs(list) do bits[#bits + 1] = e.who .. "'s " .. e.name end
  return table.concat(bits, ", ")
end
function CD.Announce(list)
  if #list == 0 then return end
  local st = C.settings or {}
  if st.cdStrip == false then return end
  local txt = line(list)
  C.Print("|cff7CFC00Cooldown ready:|r " .. txt .. ".")
  if st.cdSound ~= false and PlaySound then
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
  end
  if st.cdCenter == true and RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "Cooldown ready: " .. txt, (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or { r = 0.5, g = 1, b = 0.3 })
  end
end

function CD.Check(atLogin)
  local fresh, n = {}, now()
  for _, e in ipairs(CD.Ready()) do
    local rec = store(e.ck)[e.key]
    if rec and (atLogin or not rec.said) then rec.said = n; fresh[#fresh + 1] = e end
  end
  CD.Announce(fresh)

  if (#fresh > 0 or atLogin) and C.Widget and C.Widget.RefreshCooldowns then pcall(C.Widget.RefreshCooldowns) end
  return fresh
end

function CD.Print()
  local list = CD.List()
  for _, e in ipairs(CD.Unseen()) do C.Print(string.format("  %s: %s  open %s on %s once so Kina can read it", e.who, e.name, e.prof or "its profession", e.who)) end
  if #list == 0 then
    if #CD.Unseen() > 0 then return end
    C.Print("no craft cooldowns yet. Open a profession window on each character with one (Alchemy, Tailoring, a Salt Shaker in your bags) and Kina keeps track.")
    return
  end
  C.Print("craft cooldowns:")
  for _, e in ipairs(list) do
    local left = CD.Left(e)
    C.Print(string.format("  %s: %s  %s", e.who, e.name, left == "READY" and "|cff7CFC00READY|r" or left))
  end
end

function CD.Clear() if C.db then C.db.cooldowns = {} end; CD.Forget(); C.Print("craft cooldowns forgotten."); if C.Widget and C.Widget.RefreshCooldowns then pcall(C.Widget.RefreshCooldowns) end end


for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE" }) do
  C.On(ev, function() if C.After then C.After(0.3, function() pcall(CD.ScanWindow) end) end end)
end
C.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
  if unit == "player" then pcall(CD.OnCast, spellID) end
end)
for _, ev in ipairs({ "BAG_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED" }) do
  C.On(ev, function() pcall(CD.ScanItems) end)
end
C.On("PLAYER_LOGIN", function()
  if not C.After then return end
  C.After(12, function() pcall(CD.ScanItems); pcall(CD.Check, true) end)
  local function tick() pcall(CD.Check); C.After(60, tick) end
  C.After(72, tick)
end)
