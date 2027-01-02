-- Kina


local ADDON, C = ...
local GetItemInfoInstant = C.GetItemInfoInstant
C.TOGETHER_YARDS = 1000
local D = C.Data
local tagged = {}
local localTagged = {}
local credited = {}
local skinCastAt = 0
local seenLoot = {}
local lootContext, lootOpen = nil, false



local winAttr = {}
local recentKills = {}
local recentByKey = {}
local castAt = {}
local burst
local windowRead = false
local readAt = {}
local merchantOpen, mailOpen = false, false
local lastMoney


local scratch = {}
local function npcRecord(id)

  if C.ShareData and not C.ShareData() then
    scratch[id] = scratch[id] or { kills = 0, looted = 0, coin = 0, coinLoots = 0, pp = 0, ppCoin = 0, skins = 0, items = {}, ppItems = {}, skinItems = {} }
    return scratch[id]
  end
  local r = C.db.loot[id]
  if not r then r = { kills = 0, looted = 0, coin = 0, coinLoots = 0, pp = 0, ppCoin = 0, skins = 0,
    items = {}, ppItems = {}, skinItems = {} }; C.db.loot[id] = r end
  return r
end

local function noteUnit(unit)
  local P = C.Plain
  if not UnitExists(unit) or P(UnitIsPlayer(unit)) then return end
  local id, kind = C.NPCIDFromGUID(P(UnitGUID(unit)))
  if kind ~= "npc" then return end
  local r = npcRecord(id)
  r.nm = P(UnitName(unit)) or r.nm

  local inInst, itype = false, nil
  if IsInInstance then inInst, itype = IsInInstance() end
  if inInst and (itype == "party" or itype == "raid") then r.inst = true end
  local lvl = UnitLevel and P(UnitLevel(unit)); if lvl and lvl > 0 then r.lvl = lvl end
  r.type = UnitCreatureType and P(UnitCreatureType(unit)) or r.type
  local cls = UnitClassification and P(UnitClassification(unit))
  if cls then
    r.elite = (cls == "elite" or cls == "rareelite" or cls == "worldboss")
    r.rare = (cls == "rare" or cls == "rareelite") or nil
  end
  if GetZoneText then r.zone = GetZoneText() end
end


function C.SameCamp(x1, y1, x2, y2) return (x1 - x2) ^ 2 + (y1 - y2) ^ 2 <= 0.08 * 0.08 end








local function killKey(guid)


  local npc, spawn = guid:match("%-(%d+)%-(%x+)$")
  return npc and (npc .. ":" .. spawn) or guid
end





local MATCH = 4
local recentAny = {}
local function noteAny(npc, key, own, xp)
  local now = GetTime and GetTime() or 0
  recentAny[#recentAny + 1] = { npc = npc, t = now, key = key, own = own, xp = xp }
  while recentAny[1] and now - recentAny[1].t > 30 do table.remove(recentAny, 1) end
end
local function unmatched(npc, xpSide)
  local now = GetTime and GetTime() or 0
  for i = #recentAny, 1, -1 do
    local k = recentAny[i]
    if now - k.t > MATCH then break end
    if k.npc == npc and not k.matched and ((xpSide and k.xp) or (not xpSide and not k.xp)) then return k end
  end
end
local countKill
countKill = function(guid, fromParty, npcOverride)
  if not guid then return end
  local key = npcOverride and guid or killKey(guid)
  local id, kind
  if npcOverride then id, kind = npcOverride, "npc" else id, kind = C.NPCIDFromGUID(guid) end
  if kind ~= "npc" then return end
  if not npcOverride and not tagged[key] and not localTagged[key] then

    local x = unmatched(id, true)
    if x then x.matched = true; tagged[key] = true; localTagged[key] = true; return end
  end
  if not tagged[key] and not localTagged[key] then noteAny(id, key, not fromParty, npcOverride and true or false) end

  if not fromParty and not localTagged[key] then
    localTagged[key] = true; local r = npcRecord(id); r.kills = r.kills + 1
    local k = { npc = id, t = GetTime and GetTime() or 0, key = key }
    recentKills[#recentKills + 1] = k; recentByKey[key] = k
    if #recentKills > 30 then recentByKey[table.remove(recentKills, 1).key] = nil end

    if C.HotNudge then pcall(C.HotNudge.NoteKill, id) end
    if C.Hot and C.Hot.CountKill then pcall(C.Hot.CountKill, id) end
    if C.FarmWorth then pcall(C.FarmWorth.NoteKill, id) end
  end
  if tagged[key] then return end
  tagged[key] = true
  if C.Progress then pcall(C.Progress.NoteKill, id) end
  if C.session and C.session.sync then


    if not C.session.paused then C.session.lastKill = C.Now() end

    if not fromParty and not C.session.paused and C.FarmSync then C.FarmSync.Observe("K", (tostring(key):gsub("[:|]", "-"))) end
    return
  end
  if C.session and C.session.paused then
    C.SessionLog("kill", id, fromParty and 1 or 0); C.session.log[#C.session.log][7] = true
    return
  end
  if C.session then
    C.session.last = C.Now()
    C.session.lastKill = C.Now()
    C.session.kills = C.session.kills + 1
    C.session.byNpc[id] = (C.session.byNpc[id] or 0) + 1
    C.SessionLog("kill", id, fromParty and 1 or 0)
    if not fromParty and C.Share and C.Share.SendKill and C.GroupSize and C.GroupSize() > 1 then pcall(C.Share.SendKill, guid) end
  end
end
C.countKill = countKill

local nameNpc = {}
local function npcByName(name)
  if nameNpc[name] then return nameNpc[name] end
  for id, r in pairs(C.db and C.db.loot or {}) do if type(r) == "table" and r.nm == name then nameNpc[name] = id; return id end end
  return nil
end
local xpN = 0
local function xpPattern()
  local f = rawget(_G, "COMBATLOG_XPGAIN_FIRSTPERSON") or "%s dies, you gain %d experience."
  local p = f:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p
end
function C.OnXPKill(text)
  if type(text) ~= "string" then return end
  local name = text:match(xpPattern())
  if not name then return end
  local npc = npcByName(name)
  if not npc then return end
  local k = unmatched(npc, false)
  if k then
    k.matched = true

    if not k.own then
      k.own = true; countKill(k.key, false, npc)

      if C.session and C.session.sync and not C.session.paused and C.FarmSync and C.FarmSync.Observe then
        pcall(C.FarmSync.Observe, "K", (tostring(k.key):gsub("[:|]", "-")))
      end
    end
    return
  end
  xpN = xpN + 1
  countKill("xp:" .. npc .. ":" .. xpN, false, npc)
end
C.On("CHAT_MSG_COMBAT_XP_GAIN", function(_, text) pcall(C.OnXPKill, text) end)










local PLATES = 40
function C.ScanPlateKills()
  if C.settings.plateKills == false then return end
  local grouped = C.GroupSize and C.GroupSize() > 1
  local P = C.Plain
  for i = 1, PLATES do
    local u = "nameplate" .. i

    pcall(function()
      if UnitExists(u) and UnitName and not P(UnitIsPlayer(u)) then
        local g = P(UnitGUID(u)); local n2, k2 = C.NPCIDFromGUID(g)
        if k2 == "npc" then nameNpc[P(UnitName(u))] = n2 end
      end
      if UnitExists(u) and UnitIsDead and P(UnitIsDead(u)) and not P(UnitIsPlayer(u))
        and not (UnitIsTapDenied and P(UnitIsTapDenied(u))) then
        local guid = P(UnitGUID(u))
        local npc, kind = C.NPCIDFromGUID(guid)
        if kind == "npc" and not tagged[killKey(guid)] then
          countKill(guid, grouped)
          C.char.plateKills = (C.char.plateKills or 0) + 1
        end
      end
    end)
  end
end

local lastTarget
local function watchTarget()
  local P = C.Plain
  local guid = UnitExists("target") and P(UnitGUID("target")) or nil
  if guid ~= lastTarget then
    lastTarget = guid
    if guid then
      noteUnit("target")
      local n2, k2 = C.NPCIDFromGUID(guid)
      if k2 == "npc" and UnitName then nameNpc[P(UnitName("target"))] = n2 end
    end
  end
  if guid and UnitIsDead and P(UnitIsDead("target")) and not P(UnitIsPlayer("target"))
    and not (UnitIsTapDenied and P(UnitIsTapDenied("target"))) then
    countKill(guid)
  end
end
local poll = CreateFrame("Frame")
local acc, accPlates = 0, 0
C.GuardScript(poll, "OnUpdate", "Loot:154", function(_, elapsed)
  acc = acc + elapsed
  if acc < 0.25 or not C.ready then return end
  accPlates = accPlates + acc
  acc = 0
  if accPlates >= 0.5 then accPlates = 0; pcall(C.ScanPlateKills) end


  local ok, err = pcall(watchTarget)
  if not ok then C.LogError("target poll", err) end
end)


local function addItem(t, id, n) t[id] = (t[id] or 0) + n end



function C.SessionLog(k, a, b, c, d)
  local s = C.session
  if not s then return end
  s.log = s.log or {}
  if #s.log >= 600 then table.remove(s.log, 2) end
  s.log[#s.log + 1] = { C.Now() - s.start, k, a, b, c, d }
end
local function sessionItem(id, n, ctx, npc, suffix)
  if not C.session then return end
  local s = C.session
  if s.paused then
    s.excl = s.excl or { coin = 0, items = {} }
    s.excl.items[id] = (s.excl.items[id] or 0) + n
    C.SessionLog("loot", id, n, ctx, npc); s.log[#s.log][7] = true
    s.log[#s.log][8] = suffix
    return
  end
  C.session.last = C.Now()
  addItem(C.session.items, id, n)
  if suffix then
    s.sx = s.sx or {}; s.sx[id] = s.sx[id] or {}
    s.sx[id][suffix] = (s.sx[id][suffix] or 0) + n
  end
  C.SessionLog("loot", id, n, ctx, npc); s.log[#s.log][8] = suffix
end

local function attr(id, qty, ctx, npc, noIncome)
  if not id or not qty or qty <= 0 then return end
  winAttr[#winAttr + 1] = { id = id, n = qty, ctx = ctx, npc = npc, no = noIncome, t = GetTime and GetTime() or 0 }
end


local SKIN_SPELLS = { [8613] = true, [8617] = true, [8618] = true, [10768] = true }

local DE_SPELLS, NODE_SPELLS, FISH_SPELLS = { [13262] = true }, { [2575] = true, [2366] = true }, { [7620] = true, [7731] = true }

local function spellName(id)
  if not id then return nil end
  if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, id); if ok and n then return n end end
  if C_Spell and C_Spell.GetSpellInfo then local ok, t = pcall(C_Spell.GetSpellInfo, id); if ok and type(t) == "table" and t.name then return t.name end end
  if GetSpellInfo then local ok, n = pcall(GetSpellInfo, id); if ok then return n end end
end
C.SpellName = spellName
local skinName
C.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
  if unit ~= "player" then return end
  if not skinName then skinName = spellName(8613) end
  local nm = spellName(spellID)
  if (spellID and SKIN_SPELLS[spellID]) or (nm and skinName and nm == skinName) then skinCastAt = GetTime() end

  local function is(set, ...)
    if spellID and set[spellID] then return true end
    if not nm then return false end
    for _, id in ipairs({ ... }) do if nm == spellName(id) then return true end end
    return false
  end
  if is(DE_SPELLS, 13262) then castAt.de = GetTime(); C.deGearCache = nil
  elseif is(NODE_SPELLS, 2575, 2366) then castAt.node = GetTime()
  elseif is(FISH_SPELLS, 7620, 7731) then castAt.fish = GetTime() end
end)

local function readLoot()
  if not GetNumLootItems then return end
  local fishing = IsFishingLoot and IsFishingLoot()
  local targetGUID = UnitExists("target") and UnitGUID("target")
  local targetAlive = targetGUID and not (UnitIsDead and UnitIsDead("target"))
  lootContext = "corpse"
  C.pendingMoney = nil


  local firstSrc = GetLootSourceInfo and GetNumLootItems() > 0 and GetLootSourceInfo(1) or nil
  if C.PocketLootActive and C.PocketLootActive(firstSrc) then
    lootContext = "pickpocket"
    if firstSrc and readAt[firstSrc] and GetTime() - readAt[firstSrc] < 3 then return end
    if firstSrc then readAt[firstSrc] = GetTime() end


    local oid, okind = C.NPCIDFromGUID(firstSrc)
    local r = okind == "npc" and npcRecord(oid) or nil
    local key = tostring(firstSrc) .. "pickpocket"
    if r and not seenLoot[key] then seenLoot[key] = true; r.pp = r.pp + 1 else r = nil end
    for slot = 1, GetNumLootItems() do
      local id = C.ItemIDFromLink(GetLootSlotLink and GetLootSlotLink(slot))
      local q = GetLootSlotInfo and select(3, GetLootSlotInfo(slot)) or 1
      if id then
        attr(id, (q and q > 0) and q or 1, "pick")
        if r then addItem(r.ppItems, id, (q and q > 0) and q or 1) end
      elseif r then r.ppCoin = r.ppCoin + (C.CoinInSlot(slot) or 0)
      end
    end
    return
  end


  local skinning = GetTime and (GetTime() - skinCastAt) < 5
  local ctxOf = {}
  local function contextFor(guid)
    if ctxOf[guid] then return ctxOf[guid] end
    local ctx = "corpse"
    if fishing then ctx = "fish"
    elseif targetAlive and not (issecretvalue and (issecretvalue(targetGUID) or issecretvalue(guid))) and guid == targetGUID then ctx = "pickpocket"
    elseif skinning and seenLoot[tostring(guid) .. "corpse"] then ctx = "skin" end
    ctxOf[guid] = ctx
    return ctx
  end

  local nowT = GetTime and GetTime() or 0
  local stale = {}
  for slot = 1, GetNumLootItems() do
    local src = GetLootSourceInfo and { GetLootSourceInfo(slot) } or {}
    for i = 1, #src, 2 do
      contextFor(src[i])
      local g = src[i]
      if g and readAt[g] and nowT - readAt[g] < 3 then stale[g] = true end
    end
  end
  for slot = 1, GetNumLootItems() do
    local kind = GetLootSlotType and GetLootSlotType(slot) or 1
    local link = GetLootSlotLink and GetLootSlotLink(slot)
    local slotQty = GetLootSlotInfo and select(3, GetLootSlotInfo(slot)) or 1
    local id = C.ItemIDFromLink(link)
    local src = GetLootSourceInfo and { GetLootSourceInfo(slot) } or {}
    if #src == 0 then src = { "none", slotQty } end
    for i = 1, #src, 2 do
      local guid, qty = src[i], src[i + 1] or slotQty or 1
      if stale[guid] then guid = nil end
      if guid == nil then

      else
      if guid ~= "none" then readAt[guid] = nowT end


      local ctx = contextFor(guid)
      if ctx == "pickpocket" then lootContext = "pickpocket" end
      local key = tostring(guid) .. ctx
      local oid, okind = C.NPCIDFromGUID(guid)
      if okind == "npc" then
        local r = npcRecord(oid)
        if not seenLoot[key] then
          seenLoot[key] = true
          if ctx == "pickpocket" then r.pp = r.pp + 1
          elseif ctx == "skin" then r.skins = r.skins + 1
            if C.session then C.session.skins = (C.session.skins or 0) + 1 end
            local rk = recentByKey[killKey(guid)]; if rk then rk.skinned = true end
          elseif ctx == "corpse" then
            r.looted = r.looted + 1; countKill(guid)
            local rk = recentByKey[killKey(guid)]; if rk then rk.looted = true end




            local map, px, py = C.PlayerPos()
            if map and px then
              r.locs = r.locs or {}
              local p = r.locs[map] or { x = 0, y = 0, n = 0 }
              if p.n == 0 then p.v = 1 end
              if p.n == 0 or C.SameCamp(p.x, p.y, px, py) then
                p.x = (p.x * p.n + px) / (p.n + 1); p.y = (p.y * p.n + py) / (p.n + 1); p.n = math.min(p.n + 1, 200)
              elseif p.an and C.SameCamp(p.ax, p.ay, px, py) then
                p.ax = (p.ax * p.an + px) / (p.an + 1); p.ay = (p.ay * p.an + py) / (p.an + 1); p.an = math.min(p.an + 1, 200)
                if p.an > p.n or (not p.v and p.an >= 10) then p = { x = p.ax, y = p.ay, n = p.an, v = 1, ax = p.v and p.x, ay = p.v and p.y, an = p.v and p.n } end
              elseif not p.an or p.an <= 1 then p.ax, p.ay, p.an = px, py, 1
              else p.an = p.an - 1 end
              r.locs[map] = p
              if GetSubZoneText and GetSubZoneText() ~= "" then r.subzone = GetSubZoneText() end
            end
          end
        end
        if kind == 2 and src[i + 1] and qty > 0 then

          local ck = tostring(guid) .. ctx .. "coin"
          local before = credited[ck] or 0
          if qty > before then credited[ck] = qty end
          qty = qty - before
          if qty <= 0 then qty = 0 end
        end
        if kind == 2 and src[i + 1] and qty == 0 then

        elseif kind == 2 then
          if not src[i + 1] or qty <= 0 then

            C.pendingMoney = C.pendingMoney or {}
            table.insert(C.pendingMoney, { r = r, pp = (ctx == "pickpocket") })
          elseif ctx == "pickpocket" then r.ppCoin = r.ppCoin + qty; attr("coin", qty, ctx)
          else r.coin = r.coin + qty; r.coinLoots = r.coinLoots + 1; attr("coin", qty, ctx, oid) end
        elseif id then

          local ck = tostring(guid) .. ctx .. id
          local before = credited[ck] or 0
          if qty > before then credited[ck] = qty end
          qty = qty - before
        end
        if kind ~= 2 and id and qty > 0 then
          if ctx == "pickpocket" then addItem(r.ppItems, id, qty)
          elseif ctx == "skin" then addItem(r.skinItems, id, qty)
            if C.session then C.session.skinItems = C.session.skinItems or {}; addItem(C.session.skinItems, id, qty) end
          else addItem(r.items, id, qty) end
          attr(id, qty, ctx == "pickpocket" and "pick" or ctx, oid)
        end
      elseif type(guid) == "string" and guid:find("^Item%-") and C.NoteBoxLoot then


        local de = C.NoteDELoot and C.NoteDELoot(guid, kind, id, qty)
        if not de then C.NoteBoxLoot(guid, key, kind, id, qty) end
        if id then attr(id, qty, de and "de" or "box", nil, de and true or nil) end
      elseif okind == "object" then
        local n = C.db.nodes[oid] or { n = 0, items = {} }
        C.db.nodes[oid] = n
        if not seenLoot[key] then
          seenLoot[key] = true; n.n = n.n + 1
          n.gn = (n.gn or 0) + 1
          if C.session and not C.session.paused then C.session.nodes = (C.session.nodes or 0) + 1 end




          local known = C.Gather and C.Gather.NODES and C.Gather.NODES[oid]
          if known then n.name = known[1]
          else
            local owner = GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()
            local unit = GameTooltip and GameTooltip.GetUnit and GameTooltip:GetUnit()
            local world = (owner == nil or owner == UIParent or owner == WorldFrame) and not unit
            local nm = world and GameTooltip.IsShown and GameTooltip:IsShown() and GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
            if type(nm) == "string" and not (issecretvalue and issecretvalue(nm)) and nm ~= "" then


              if n.name and n.name ~= nm and n.alt ~= nm then n.alt = nm else n.name, n.alt = nm, nil end
            end
          end


          local pm, px, py = C.PlayerPos()
          C.SessionLog("opened", oid, n.name, pm, pm and px and (math.floor(px * 10000 + 0.5) .. "," .. math.floor(py * 10000 + 0.5)) or nil)
          if C.MinimapNodes and C.MinimapNodes.Learn then pcall(C.MinimapNodes.Learn, oid, n.name) end
          if C.PickGoal and C.PickGoal.NoteOpen then pcall(C.PickGoal.NoteOpen, tonumber(oid)) end
        end
        if id then



          addItem(n.items, id, qty); attr(id, qty, "node")
          winAttr[#winAttr].oid = oid
        end
      elseif id then
        attr(id, qty, "other")
      end
      end
    end
  end
end

local function onLootShown()
  lootOpen = true
  if windowRead or not GetNumLootItems or GetNumLootItems() == 0 then return end
  windowRead = true
  local ok, err = pcall(readLoot)
  if not ok then C.LogError("readLoot", err) end
end
C.On("LOOT_READY", onLootShown)
C.On("LOOT_OPENED", onLootShown)
C.On("LOOT_CLOSED", function() lootOpen = false; windowRead = false; lootContext = nil end)





local function guessMob(ctx, now)
  local npc, pick
  for i = #recentKills, 1, -1 do
    local k = recentKills[i]
    if now - k.t > 120 then break end
    local open
    if ctx == "skin" then open = k.looted and not k.skinned else open = not k.looted end
    if open then
      if npc and npc ~= k.npc then return nil end
      npc, pick = k.npc, k
    end
  end
  return npc, pick
end
local function chatSource(now)
  if burst and now - burst.t < 0.5 then burst.t = now; return burst end
  local b = { ctx = "corpse", t = now }
  if C.PocketLootActive and C.PocketLootActive() then b.ctx = "pick"
  elseif now - skinCastAt < 5 then b.ctx = "skin"
  elseif now - (castAt.de or -99) < 5 then b.ctx = "de"
  elseif now - (castAt.node or -99) < 5 then b.ctx = "node"
  elseif now - (castAt.fish or -99) < 5 then b.ctx = "fish" end
  if b.ctx == "corpse" or b.ctx == "skin" then
    local npc, k = guessMob(b.ctx, now)
    if k then
      b.npc = npc
      local r = npcRecord(npc)
      if b.ctx == "corpse" then k.looted = true; r.looted = r.looted + 1
      else k.skinned = true; r.skins = r.skins + 1; if C.session then C.session.skins = (C.session.skins or 0) + 1 end end
    end
  end
  burst = b
  return b
end

local function takeWindow(id, now)
  local found
  for i = #winAttr, 1, -1 do
    local a = winAttr[i]
    if now - a.t > 10 then table.remove(winAttr, i)
    elseif a.id == id and not found then found = a end
  end
  if found then
    for i, a in ipairs(winAttr) do if a == found then table.remove(winAttr, i); break end end
  end
  return found
end
local function suffixOf(id, link)
  local full = link and link:match("%[(.-)%]")
  local base = C.db.items and C.db.items[id] and C.db.items[id].name
  if full and base and full ~= base and full:sub(1, #base) == base then return full:sub(#base + 2) end
  if full and not base then return full:match(" (of the %a[%a ]*)$") end
end

local function ownLoot(link, n)
  local id = C.ItemIDFromLink(link)
  if not id then return end
  if C.Runs then pcall(C.Runs.Loot, id, n) end
  local now = GetTime and GetTime() or 0
  local suffix = suffixOf(id, link)
  local a = takeWindow(id, now)
  if a then
    if a.oid and C.db.nodes[a.oid] then
      local nd = C.db.nodes[a.oid]
      nd.got = type(nd.got) == "table" and nd.got or {}; addItem(nd.got, id, n)
      local s = C.session
      if s and not s.paused then s.gather = s.gather or {}; addItem(s.gather, id, n) end
    end
    if not a.no then sessionItem(id, n, a.ctx, a.npc, suffix) end
    return
  end
  local b = chatSource(now)
  if b.ctx == "de" then return end
  if b.npc then
    local r = npcRecord(b.npc)
    if b.ctx == "skin" then
      addItem(r.skinItems, id, n)
      if C.session then C.session.skinItems = C.session.skinItems or {}; addItem(C.session.skinItems, id, n) end
    else addItem(r.items, id, n) end
  end
  sessionItem(id, n, (b.ctx == "corpse" and not b.npc) and "unknown" or b.ctx, b.npc, suffix)
end

local function ownCoin(v)
  if C.Runs then pcall(C.Runs.Coin, v) end
  local now = GetTime and GetTime() or 0
  if not takeWindow("coin", now) then
    local b = chatSource(now)
    if b.npc and b.ctx == "corpse" then local r = npcRecord(b.npc); r.coin = r.coin + v; r.coinLoots = r.coinLoots + 1 end
  end

  local s = C.session
  if not (s and s.money) then return end


  C.coinIn = C.coinIn or {}
  local line = { left = v }
  table.insert(C.coinIn, line)
  C.After(5, function() line.left = 0; while C.coinIn[1] and C.coinIn[1].left <= 0 do table.remove(C.coinIn, 1) end end)
  C.FileLootCoin(s, v)
  s.last = C.Now()
end
function C.FileLootCoin(s, v)
  if s.paused then
    s.excl = s.excl or { coin = 0, items = {} }
    s.excl.coin = (s.excl.coin or 0) + v
    C.SessionLog("excluded coin", v)
  elseif C.PocketLootActive and C.PocketLootActive() then
    s.money.pickpocket = (s.money.pickpocket or 0) + v
    C.SessionLog("gold", v, "pickpocket")
  else
    s.money.coin = (s.money.coin or 0) + v
    C.SessionLog("gold", v, "coin")
  end
end


local function noteUse(bag, slot)
  local id = C_Container and C_Container.GetContainerItemID and C_Container.GetContainerItemID(bag, slot)
    or (GetContainerItemID and GetContainerItemID(bag, slot))
  if id and C.BoxInfo and C.BoxInfo(id) then C.lastBoxUse = { id = id, t = GetTime() } end
end
if hooksecurefunc then
  if C_Container and C_Container.UseContainerItem then pcall(hooksecurefunc, C_Container, "UseContainerItem", noteUse) end
  if UseContainerItem then pcall(hooksecurefunc, "UseContainerItem", noteUse) end
end

local boxSeen = {}
function C.NoteBoxLoot(guid, key, kind, id, qty)
  local boxID
  if C_Item and C_Item.GetItemIDByGUID then local ok, v = pcall(C_Item.GetItemIDByGUID, guid); if ok then boxID = v end end

  if not boxID and C.lastBoxUse and (GetTime() - C.lastBoxUse.t) < 10 then boxID = C.lastBoxUse.id end
  if not boxID then return end
  if not (C.BoxInfo and C.BoxInfo(boxID)) then return end
  C.db.boxes = C.db.boxes or {}
  local b = C.db.boxes[boxID] or { n = 0, coin = 0, items = {} }
  C.db.boxes[boxID] = b
  if not boxSeen[guid] then boxSeen[guid] = true; b.n = b.n + 1 end
  if kind == 2 and qty and qty > 0 then b.coin = b.coin + qty
  elseif id then b.items[id] = (b.items[id] or 0) + (qty or 1) end
end


C.On("MERCHANT_SHOW", function() merchantOpen = true end)
C.On("MERCHANT_CLOSED", function() merchantOpen = false end)
C.On("MAIL_SHOW", function() mailOpen = true end)
C.On("MAIL_CLOSED", function() mailOpen = false end)
C.On("PLAYER_MONEY", function()
  local now = GetMoney()
  local delta = now - (lastMoney or now)
  lastMoney = now
  if lootOpen and delta > 0 and C.pendingMoney and #C.pendingMoney > 0 then
    local share = delta / #C.pendingMoney
    for _, p in ipairs(C.pendingMoney) do
      if p.pp then p.r.ppCoin = p.r.ppCoin + share else p.r.coin = p.r.coin + share; p.r.coinLoots = p.r.coinLoots + 1 end
    end
    C.pendingMoney = nil
  end
  local s = C.session
  if not s or delta == 0 then return end



  local cat
  if merchantOpen and C.MerchantIsOpen() ~= false then cat = (delta > 0) and "vendor" or "spent"
  elseif mailOpen and C.MailIsOpen() ~= false then cat = (delta > 0) and "mail" or "spent"
  elseif delta < 0 then cat = "spent" end
  if cat then
    s.money[cat] = (s.money[cat] or 0) + delta
    C.SessionLog("gold", delta, cat)
    return
  end


  C.pendingIn = C.pendingIn or {}
  table.insert(C.pendingIn, delta)
  C.After(1.5, function()
    local s2 = C.session
    local list = C.pendingIn or {}
    C.pendingIn = {}
    for _, d in ipairs(list) do
      local take = 0
      for _, line in ipairs(C.coinIn or {}) do
        if take >= d then break end
        local n = math.min(line.left, d - take)
        line.left = line.left - n; take = take + n
      end
      local rest = d - take
      if rest > 0 and s2 and s2.money then
        s2.money.other = (s2.money.other or 0) + rest
        C.SessionLog("gold", rest, "other")
      end
    end
  end)
end)
C.On("PLAYER_ENTERING_WORLD", function() lastMoney = GetMoney and GetMoney() or 0 end)


C.On("QUEST_TURNED_IN", function(_, _, _, money)
  money = C.Plain and C.Plain(money) or money
  local s = C.session
  if not s or s.paused or type(money) ~= "number" or money <= 0 or money > 1e9 then return end
  s.money = s.money or {}
  s.money.quest = (s.money.quest or 0) + money
end)




local SOUND = "Interface\\AddOns\\" .. ADDON .. "\\Sounds\\"




local cueHandle
local CUES = { start = "farm_start", stop = "farm_stop", paid = "paid", settled = "settled",
  level = "level_up", standing = "standing_up", warning = "warning", repdown = "rep_down", press = "auto_press", no = "auto_no" }

function C.PlayClick()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
end


function C.Volume()
  local v = C.settings.kinaVolume
  if v == nil then v = (C.settings.farmSound == false) and 0 or 4 end
  return math.max(0, math.min(4, math.floor(v)))
end
function C.SetVolume(v)
  v = math.max(0, math.min(4, math.floor(v or 4)))
  C.settings.kinaVolume = v
  C.settings.farmSound = v > 0
  if C.Toast and C.Toast.ThemeStop and v == 0 then pcall(C.Toast.ThemeStop) end
end
local VSUF = { "_25", "_50", "_75", "" }
function C.SoundFile(base) return SOUND .. base .. (VSUF[C.Volume()] or "") .. ".ogg" end

function C.LastKillAt(s)
  local lk = s.lastKill or s.last or s.start or C.Now()
  local sy = s.sync
  if sy and sy.chain and sy.startAt then
    for i = sy.head or #sy.chain, 1, -1 do
      local ev = sy.chain[i]
      if ev and ev.kind == "K" and ev.t then lk = math.max(lk, sy.startAt + ev.t); break end
    end
  end
  return lk
end


local function repairIdleStops()
  for i = 1, math.min(10, #(C.db.sessions or {})) do
    local s = C.db.sessions[i]
    if s and s.why == "no kills for an hour" and s.sync and s.sync.chain and not s.idleFixed and s.stop and C.Now() - s.stop < 3 * 86400 then
      s.idleFixed = true
      local trueEnd = C.LastKillAt(s) + 60
      if trueEnd > s.stop + 120 and trueEnd <= C.Now() then
        s.stop = trueEnd
        local ok, sum = pcall(C.SessionSummary, s)
        if ok and sum then s.result = sum end
        local secs = math.floor(s.stop - s.start - (s.pausedSecs or 0))
        if C.Log then C.Log("farmfix", s.sync.sid or "", secs) end
        C.Print(string.format("|cffffc54aFixed:|r your %s farm stopped itself by mistake; it now counts as %d minutes.", s.label or "group", math.floor(secs / 60)))
      end
    end
  end
end
C.RepairIdleStops = repairIdleStops

local function repairZeroSecs()
  for i = 1, math.min(50, #(C.db.sessions or {})) do
    local s = C.db.sessions[i]
    if s and s.gview and (s.gview.secs or 0) < 1 and s.stop and s.start then
      local secs = math.floor(s.stop - s.start - (s.pausedSecs or 0))
      if secs > 0 then s.gview.secs = secs end
    end
  end
end
C.On("INIT", function() if C.After then C.After(12, function() pcall(repairIdleStops); pcall(repairZeroSecs) end) end end)
function C.PlayCue(which)
  if C.Volume() == 0 or not PlaySoundFile then return end
  if cueHandle and StopSound then pcall(StopSound, cueHandle, 200) end
  cueHandle = nil
  local file = (CUES[which] or "farm_start") .. (VSUF[C.Volume()] or "") .. ".ogg"


  local ok, willPlay, handle = pcall(PlaySoundFile, SOUND .. file, (which == "press" or which == "no") and "Master" or "SFX")
  if ok and willPlay then cueHandle = handle end
end


function C.ExcludedItemValue(s)
  local v = 0
  for id, n in pairs(s and s.excl and s.excl.items or {}) do v = v + (C.FarmValue and C.FarmValue(id) or 0) * n end
  return v
end


function C.SessionSecs(s)
  s = s or C.session
  if not s then return 0 end
  local now = s.stop or C.Now()
  local paused = (s.pausedSecs or 0) + ((s.paused and not s.stop) and (now - (s.pauseAt or now)) or 0)
  return math.max(0, now - s.start - paused)
end
function C.PauseSession(fromParty, want)
  local s = C.session
  if not s then return end
  if want == nil then want = not s.paused end
  if want == (s.paused and true or false) then return end
  if want then s.paused, s.pauseAt = true, C.Now()
  else s.pausedSecs = (s.pausedSecs or 0) + (C.Now() - (s.pauseAt or C.Now())); s.paused, s.pauseAt = nil, nil; s.resumeAt = C.Now() end
  C.SessionLog(want and "pause" or "resume")
  C.Print(want and "farm paused: the clock stops and nothing you kill or loot counts until you resume." or "farm resumed.")
  if s.sync then
    if not fromParty and C.FarmSync then C.FarmSync.Observe("P", want and "1" or "0") end
  elseif not fromParty and C.Share and C.Share.SendFarmCmd then pcall(C.Share.SendFarmCmd, want and "pause" or "resume") end
  if C.OnSessionChange then C.OnSessionChange() end
end

function C.StartSession(label, fromParty, campKey)
  if C.Toast and C.Toast.ThemeStop then pcall(C.Toast.ThemeStop) end
  if C.PriceHold and C.PriceHold.MovedOn then pcall(C.PriceHold.MovedOn) end

  if not fromParty and not C.session and C.FarmSync and C.FarmSync.JoinRunning and C.FarmSync.JoinRunning() then return end
  if C.Rules and C.Rules.Decay then pcall(C.Rules.Decay) end
  if C.session then
    C.StopSession()



    if C.session then
      C.pendingStart = { label = label, fromParty = fromParty, camp = campKey, t = C.Now() }
      C.Print("the current farm is ending first; " .. (label or "the new farm") .. " starts when it has.")
      return
    end
  end
  C.pendingStart = nil
  lastMoney = GetMoney()
  local now = C.Now()
  C.session = { start = now, last = now, label = label or (GetZoneText and GetZoneText()) or "session",
    startMoney = lastMoney, startCounts = C.Holdings(true), posted = {}, party = C.GroupMates and C.GroupMates() or {}, kills = 0, byNpc = {}, items = {}, money = {}, zone = GetZoneText and GetZoneText(),
    limit = (C.settings.farmPreset or 0) > 0 and C.settings.farmPreset or nil,
    char = C.charKey, class = UnitClass and select(2, UnitClass("player")) or nil }
  C.db.activeSession = C.session
  seenLoot = {}
  C.PlayCue("start")
  C.SessionLog("start", lastMoney)
  pcall(C.TrackLevels, C.session)
  C.session.g = { coin = 0, loot = {} }
  C.session.camp = campKey
  C.session.byParty = fromParty and true or nil
  C.Print("farm started: " .. C.session.label .. (fromParty and " (your group started it)" or ""))
  if C.Consumables then pcall(function() C.session.cons = C.Consumables(); C.session.consV = 2 end) end

  local synced = not fromParty and C.FarmSync and C.FarmSync.Begin(C.session, C.session.label, campKey)
  if not fromParty and not synced and C.Share and C.Share.SendFarmCmd then pcall(C.Share.SendFarmCmd, "start", C.session.label, campKey) end
  if C.FarmStartAd then pcall(C.FarmStartAd, C.session, fromParty) end
  if C.OnSessionChange then C.OnSessionChange() end
end



local function farmValue(id) return C.FarmValue and C.FarmValue(id) or select(2, C.BestRoute(id, 1)) or 0 end
function C.SessionItemValue(s, list)
  local total = 0
  local rolls = not list and s.sx or {}
  for id, n in pairs(list or s.items) do

    for sfx, k in pairs(rolls[id] or {}) do
      k = math.min(k, n); n = n - k
      total = total + ((C.FarmValue and C.FarmValue(id, sfx)) or farmValue(id) or 0) * k
    end
    total = total + (farmValue(id) or 0) * n
  end
  return total
end







local BANK_BAGS = C.BankBags()
local function countBags(list, out)
  local CT = C_Container
  if not (CT and CT.GetContainerNumSlots) then return out end
  for _, bag in ipairs(list) do
    local ok, slots = pcall(CT.GetContainerNumSlots, bag)
    for slot = 1, (ok and slots) or 0 do
      if CT.GetContainerItemInfo then
        local info = CT.GetContainerItemInfo(bag, slot)
        if info and info.itemID then
          out[info.itemID] = (out[info.itemID] or 0) + (info.stackCount or 1)

          if C.NoteNoValue and type(info.hasNoValue) == "boolean" then C.NoteNoValue(info.itemID, info.hasNoValue) end
        end
      elseif GetContainerItemInfo then
        local _, n, _, _, _, _, _, _, _, id = GetContainerItemInfo(bag, slot)
        if id then out[id] = (out[id] or 0) + (n or 1) end
      end
    end
  end
  return out
end
local bankOpen = false
local function saveBank() if bankOpen and C.char then C.char.bank = countBags(BANK_BAGS, {}) end end
C.On("BANKFRAME_OPENED", function() bankOpen = true; saveBank() end)


C.On("BANKFRAME_CLOSED", function() bankOpen = false end)
function C.BankOpen() return bankOpen end
C.On("PLAYERBANKSLOTS_CHANGED", saveBank)
C.On("BAG_UPDATE_DELAYED", function() if bankOpen then saveBank() end end)
local holdCache, holdAt = nil, -100
function C.Holdings(fresh)
  local now = GetTime and GetTime() or 0
  if holdCache and not fresh and now - holdAt < 3 then return holdCache end
  local out = countBags(C.PlayerBags(), {})
  for id, n in pairs(C.char and C.char.bank or {}) do out[id] = (out[id] or 0) + n end
  for id, n in pairs(C.session and C.session.posted or {}) do if n > 0 then out[id] = (out[id] or 0) + n end end
  holdCache, holdAt = out, now
  return out
end

local function changeValue(from, to)
  local v = 0
  for id, n in pairs(to) do local d = n - (from[id] or 0); if d ~= 0 then v = v + d * farmValue(id) end end
  for id, n in pairs(from) do if to[id] == nil and n ~= 0 then v = v - n * farmValue(id) end end
  return v
end

function C.ItemChanges(from, to)
  local out, seen = {}, {}
  local function add(id)
    if seen[id] then return end
    seen[id] = true
    local a, b = from[id] or 0, to[id] or 0
    if a ~= b then local each = farmValue(id); out[#out + 1] = { id, a, b, each, (b - a) * each } end
  end
  for id in pairs(to) do add(id) end
  for id in pairs(from) do add(id) end
  table.sort(out, function(x, y) return math.abs(x[5]) > math.abs(y[5]) end)
  return out
end




function C.PriceBasis(id)
  local each, how = C.FarmValue(id)
  local mi, by, t
  if C.MarketItem then mi, by, t = C.MarketItem(id) end
  t = tonumber(t) or (mi and tonumber(mi.t)) or (C.market and C.market.scanTime)
  local listed = C.PriceTrust and select(2, C.PriceTrust(id)) or 0
  local ah = how == "AUCTION" or how == "affix"
  return { each or 0, how or "KEEP", ah and mi and mi.m or nil, ah and t or nil, ah and listed or nil, (ah and not by) and 1 or nil }
end
function C.KeepPriceBasis(s)
  local ids = {}
  for id in pairs(s.items or {}) do ids[#ids + 1] = id end
  local v = {}
  for _, id in ipairs(ids) do v[id] = (C.FarmValue(id) or 0) * (s.items[id] or 0) end
  table.sort(ids, function(a, b) if v[a] ~= v[b] then return v[a] > v[b] end return a < b end)
  s.basis = {}
  for i = 1, math.min(#ids, 30) do s.basis[ids[i]] = C.PriceBasis(ids[i]) end
end

function C.BasisText(b, at)
  if type(b) ~= "table" then return "" end
  if b[2] == "VENDOR" then return "vendor price" end
  if b[2] == "DISENCHANT" then return "disenchanted" end
  if b[2] == "BOUND" then return "soulbound: vendor or disenchant" end
  if b[2] == "KEEP" or (b[1] or 0) <= 0 then return "no price" end
  local ago = b[4] and at and math.max(0, at - b[4]) or nil
  local age = not ago and "" or ago < 3600 and (math.floor(ago / 60) .. " min") or ago < 172800 and (math.floor(ago / 3600) .. "h") or (math.floor(ago / 86400) .. " days")
  return "auction, " .. (b[5] or 0) .. " listed" .. (age ~= "" and (", seen " .. age .. " before") or "")
end


function C.NodeRoute(s)
  local r = { n = 0, by = {}, order = {}, laps = nil, gap = 0, placed = 0 }
  local paused, off, lastAct = nil, 0, 0
  local seen = {}
  local function near(a, b)
    if a[1] ~= b[1] then return false end
    if C.Route and C.Route.World then
      local n0, w0 = C.Route.World(a[1], a[2], a[3]); local n1, w1 = C.Route.World(b[1], b[2], b[3])
      if n0 and n1 then return (n1 - n0) ^ 2 + (w1 - w0) ^ 2 <= 400 end
    end
    return (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2 <= 0.004 ^ 2
  end
  for _, e in ipairs(s.log or {}) do
    local act = (paused or e[1]) - off
    if e[2] == "pause" and not paused then
      r.gap = math.max(r.gap, r.n > 0 and act - lastAct or 0); paused = e[1]
    elseif e[2] == "resume" and paused then off = off + e[1] - paused; paused = nil
    elseif e[2] == "stop" then r.gap = math.max(r.gap, r.n > 0 and act - lastAct or 0)
    elseif e[2] == "opened" then
      if r.n > 0 then r.gap = math.max(r.gap, act - lastAct) end
      lastAct = act; r.n = r.n + 1
      if not r.by[e[3]] then r.by[e[3]] = 0; r.order[#r.order + 1] = e[3] end
      r.by[e[3]] = r.by[e[3]] + 1
      local x, y = tostring(e[6] or ""):match("^(%d+),(%d+)$")
      if tonumber(e[5]) and x then
        local p = { tonumber(e[5]), x / 10000, y / 10000, act }
        r.placed = r.placed + 1; r.laps = r.laps or 1
        for _, q in ipairs(seen) do if act - q[4] >= 180 and near(p, q) then r.laps = r.laps + 1; seen = {}; break end end
        seen[#seen + 1] = p
      end
    end
  end
  table.sort(r.order, function(a, b) if r.by[a] ~= r.by[b] then return r.by[a] > r.by[b] end return tostring(a) < tostring(b) end)
  return r
end



C.IDLE_SECS = 300
local BUSY = { kill = true, loot = true, gold = true, opened = true, gloot = true, gcoin = true, start = true, resume = true }
function C.IdleOf(s)
  local at = {}
  for _, e in ipairs(s.log or {}) do
    if BUSY[e[2]] or e[2] == "pause" or e[2] == "stop" then at[#at + 1] = { tonumber(e[1]) or 0, e[2], e[3], e[4] } end
  end
  for _, ev in pairs(s.sync and s.sync.chain or {}) do
    local t = type(ev) == "table" and tonumber(ev.t)
    if t and t > 1000000 then t = t - s.start end
    if t and (ev.kind == "K" or ev.kind == "L" or ev.kind == "C") then at[#at + 1] = { t, "loot" } end
  end
  table.sort(at, function(a, b) return a[1] < b[1] end)
  if s.stop and (not at[1] or at[#at][2] ~= "stop") then at[#at + 1] = { s.stop - s.start, "stop" } end
  local out, sum, last, paused = {}, 0, nil, false
  for _, e in ipairs(at) do
    if last and not paused and e[1] - last[1] >= C.IDLE_SECS then
      local d = e[1] - last[1]
      local what
      if last[2] == "opened" then
        local k = C.Gather and C.Gather.NODES and C.Gather.NODES[tonumber(last[3]) or 0]
        what = k and k[1] or last[4]
      elseif last[2] == "kill" and tonumber(last[3]) then what = C.NPCName and C.NPCName(last[3]) or nil end
      out[#out + 1] = { last[1], e[1], d, type(what) == "string" and what or nil }; sum = sum + d
    end
    paused = e[2] == "pause" or (paused and e[2] ~= "resume")
    last = e
  end
  table.sort(out, function(a, b) return a[3] > b[3] end)
  return out, sum
end
function C.IdleText(sec)
  sec = math.floor(sec + 0.5)
  return sec >= 3600 and string.format("%dh %02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60)) or string.format("%d min", math.floor(sec / 60 + 0.5))
end


function C.SessionPosted(id, qty)
  local s = C.session
  if not (s and s.posted and id) then return end
  s.posted[id] = math.max(0, (s.posted[id] or 0) + qty)
  C.SessionLog(qty > 0 and "post" or "listing gone", id, qty > 0 and qty or nil)
end


local bagCache, bagAt = 0, -100
function C.BagWorth(fresh)
  local now = GetTime and GetTime() or 0
  if fresh or now - bagAt > 5 then
    local ok, rows = pcall(C.AdviseBags)
    local t = 0
    if ok and type(rows) == "table" then for _, r in ipairs(rows) do t = t + (r.total or 0) end end
    bagCache, bagAt = t, now
  end
  return bagCache
end












function C.ConsumeCost(id)
  local fv = (C.FarmValue and C.FarmValue(id)) or 0
  local best = fv > 0 and fv or nil
  local mp = C.MerchantPrice and C.MerchantPrice(id)
  if mp and mp > 0 and (not best or mp < best) then best = mp end
  local r = C.Item and C.Item(id)
  local vend = r and tonumber(r.vend) or 0
  if r and r.cls == 0 and vend > 0 and not mp then
    local cap = vend * 4
    if best and best > cap * 10 then best = cap end
  end
  return best or 0
end
local function usedValueOf(s, me)
  local v = 0
  for who, list in pairs(s.g and s.g.used or {}) do
    if not me or who == me then for id, n in pairs(list) do v = v + C.ConsumeCost(id) * n end end
  end
  return v
end
local function myUsedValue(s)
  local me = (UnitName and UnitName("player") or ""):match("^([^%-]+)")
  return usedValueOf(s, me)
end

function C.FixUsedValues()
  if not C.db or C.db.usedFix260 then return 0 end
  local fixed = 0
  for _, s in ipairs(C.db.sessions or {}) do
    if type(s) == "table" and s.endUsed and s.endWorth and s.g and s.g.used then
      local me = s.char and tostring(s.char):match("^([^%-]+)")
      local nv = math.floor(usedValueOf(s, me) + 0.5)
      if nv < s.endUsed then
        s.endWorth = s.endWorth + (s.endUsed - nv)
        if type(s.result) == "table" then
          s.result.used = nv; s.result.total = s.endWorth
          local secs = tonumber(s.result.secs)
          if secs and secs > 0 then s.result.perHour = s.endWorth * 3600 / secs end
        end
        s.endUsed = nv
        fixed = fixed + 1
      end
    end
  end
  C.db.usedFix260 = true
  return fixed
end
C.On("PLAYER_LOGIN", function() if C.After then C.After(12, function() pcall(C.FixUsedValues) end) end end)



function C.FixSoldAsUsed()
  if not C.db or C.db.soldUsedFix2822 then return 0 end
  local trades = (C.db.ledger and C.db.ledger.trades) or {}
  local fixed = 0
  for _, s in ipairs(C.db.sessions or {}) do
    if type(s) == "table" and s.g and s.g.used and type(s.log) == "table" and s.start then
      local me = s.char and tostring(s.char):match("^([^%-]+)")
      local changed = false
      for _, e in ipairs(s.log) do
        if type(e) == "table" and e[2] == "used" and not e.sold then
          local id, n, who = e[3], tonumber(e[4]) or 0, e[5]
          local t = s.start + (tonumber(e[1]) or 0)
          local list = who and s.g.used[who]
          if n > 0 and list and (list[id] or 0) >= n then
            local sold = 0
            for _, x in ipairs(trades) do
              if x.kind == "ahsale" and x.id == id and (x.t or 0) <= t + 5 and (x.t or 0) >= t - 900 then sold = sold + (tonumber(x.qty) or 0) end
            end
            if sold >= n then
              list[id] = list[id] - n
              if list[id] <= 0 then list[id] = nil end
              e.sold = true
              changed = true
            end
          end
        end
      end
      if changed then
        if s.endUsed and s.endWorth then
          local nv = math.floor(usedValueOf(s, me) + 0.5)
          if nv < s.endUsed then
            s.endWorth = s.endWorth + (s.endUsed - nv)
            if type(s.result) == "table" then
              s.result.used = nv; s.result.total = s.endWorth
              local secs = tonumber(s.result.secs)
              if secs and secs > 0 then s.result.perHour = s.endWorth * 3600 / secs end
            end
            s.endUsed = nv
          end
          if C.Progress and C.Progress.HistAdd then pcall(C.Progress.HistAdd, s) end
        end
        fixed = fixed + 1
      end
    end
  end
  C.db.soldUsedFix2822 = true
  return fixed
end
C.On("PLAYER_LOGIN", function() if C.After then C.After(13, function() pcall(C.FixSoldAsUsed) end) end end)

local function farmKills(s)
  if s.sync and not s.stop and C.FarmSync then
    local ok, t = pcall(C.FarmSync.Totals, s.sync)
    if ok and t then return math.max(s.kills or 0, t.kills or 0) end
  end
  return s.kills
end
function C.SessionSummary(s)
  s = s or C.session
  if not s then return nil end
  local secs0 = math.max(1, C.SessionSecs(s))
  if s.income or not s.stop then
    if s.income and s.endWorth then
      return { secs = secs0, cash = s.endGold, items = s.endItems, used = s.endUsed or 0, total = s.endWorth, perHour = s.endWorth * 3600 / secs0,
        coin = s.money.coin or 0, pickpocket = s.money.pickpocket or 0, vendor = s.money.vendor or 0, spent = s.money.spent or 0, kills = farmKills(s), net = true, income = true }
    end
    local coin = (s.money.coin or 0) + (s.money.pickpocket or 0)
    local items = C.SessionItemValue(s)
    local used = myUsedValue(s)
    local total = coin + items - used
    return { secs = secs0, cash = coin, items = items, used = used, total = total, perHour = total * 3600 / secs0,
      coin = s.money.coin or 0, pickpocket = s.money.pickpocket or 0, vendor = s.money.vendor or 0, spent = s.money.spent or 0, kills = farmKills(s), net = true, income = true }
  end
  local secs = secs0
  local cash = (s.money.coin or 0) + (s.money.pickpocket or 0) + (s.money.vendor or 0) + (s.money.mail or 0) + (s.money.other or 0)
  local spent = s.money.spent or 0
  if s.endGold then
    return { secs = secs, cash = s.endGold, items = s.endItems, total = s.endWorth, perHour = s.endWorth * 3600 / secs,
      coin = s.money.coin or 0, pickpocket = s.money.pickpocket or 0, vendor = s.money.vendor or 0, spent = spent, kills = farmKills(s), net = true }
  elseif s.startCounts and s.startMoney and GetMoney then
    local gold = GetMoney() - s.startMoney - (s.excl and s.excl.coin or 0) - (s.money.mail or 0)
    local items = changeValue(s.startCounts, C.Holdings()) - C.ExcludedItemValue(s)
    return { secs = secs, cash = gold, items = items, total = gold + items, perHour = (gold + items) * 3600 / secs,
      coin = s.money.coin or 0, pickpocket = s.money.pickpocket or 0, vendor = s.money.vendor or 0, spent = spent, kills = farmKills(s), net = true }
  end
  local items = C.SessionItemValue(s)
  local total
  if s.endWorth then total = s.endWorth
  elseif s.startBag and s.startMoney and GetMoney and not s.stop then
    total = (GetMoney() - s.startMoney) + (C.BagWorth() - s.startBag)
  else total = cash + spent + items end
  return { secs = secs, cash = cash + spent, items = total - (cash + spent), total = total, perHour = total * 3600 / secs,
    coin = s.money.coin or 0, pickpocket = s.money.pickpocket or 0, vendor = s.money.vendor or 0,
    spent = spent, kills = farmKills(s), net = s.startBag ~= nil }
end


function C.StopSession(at, why, silent, fromParty)
  local s = C.session
  if not s then return end

  if s.sync and not s.sync.closed and not fromParty and C.FarmSync and C.FarmSync.Active() then



    local waited = s.stopAskedAt and C.Now() - s.stopAskedAt >= 10
    if why == nil and (not C.FarmSync.CanReachLeader() or waited) then
      s.sync.leftAlone = true
      C.Print(waited and "|cffffc54aThe farm leader didn't close the farm,|r so you left it."
        or "|cffffc54aThe farm leader can't be reached|r (offline or out of your group), so you left the farm.")
      return C.StopSession(at, why, silent, true)
    end
    if C.FlushUse then pcall(C.FlushUse, true) end
    C.FarmSync.Observe("S", why == "no kills for an hour" and "idle" or (why == "left the dungeon" and "left") or nil)
    if why == nil then s.stopAskedAt = s.stopAskedAt or C.Now() end
    C.Print("stopping the group farm: filing the last loot (about 8 seconds)...")
    return
  end
  if s.sync and C.FarmSync then
    local t = C.FarmSync.Totals(s.sync)
    local tv = C.FarmSync.Totals(s.sync, C.LootWorth)
    local secs = C.FarmSync.Active() and C.FarmSync.Node():Elapsed() or 0
    s.gview = { secs = secs, net = tv.net, coin = tv.coin, items = tv.items, used = tv.used, kills = t.kills }
    local by = {}
    for who, v in pairs(t.byLooter) do by[who] = math.floor(v + 0.5) end
    local total, each, transfers = C.FarmSync.Split(by)
    if t.noSplit then transfers = {}; s.noSplit = true end

    if (s.sync.forged or 0) > 0 then
      transfers = {}; s.noSplit = true; s.forged = true
      C.Print("|cffff4030This farm's log was changed by someone else|r (it has loot under your name you never looted): Kina doesn't count it for you.")
    end

    local held, fair, fairWorth = {}, {}, {}
    for who, v in pairs(t.heldBy or {}) do held[who] = math.floor(v + 0.5) end
    for who, v in pairs(t.owedBy or {}) do fair[who] = math.floor(v + 0.5) end


    for who, v in pairs(tv.owedBy or {}) do fairWorth[who] = math.floor(v + 0.5) end


    local worth = {}
    for who, v in pairs(tv.heldBy or {}) do worth[who] = math.floor(v + 0.5) end
    s.split = { worth = worth, coinBy = tv.coinBy, total = total, each = each, incomes = by, held = held, fair = fair, fairWorth = fairWorth, transfers = transfers, loot = true }
    s.settled, s.gsplitShown = true, true

    if #transfers > 0 and C.PriceHold and C.PriceHold.Begin then pcall(C.PriceHold.Begin, s) end
    s.kills = math.max(s.kills or 0, t.kills)
    if C.RecordFloors then pcall(C.RecordFloors, s) end
  end
  if s.paused then s.pausedSecs = (s.pausedSecs or 0) + (C.Now() - (s.pauseAt or C.Now())); s.paused = nil end

  local okv, gv = pcall(function() return C.FarmView and C.FarmView() end)
  if okv and gv then s.gview = { secs = gv.secs, net = gv.net, coin = gv.coin, items = gv.items, used = gv.used, kills = gv.kills } end

  if s.g and C.FarmLeader and C.GroupSize and C.GroupSize() > 1 and not (C.TrackOnly and C.TrackOnly()) then
    local leader, lead = C.FarmLeader()
    if lead then
      local gf = C.GroupFarm(s)
      local by = {}
      for who, v in pairs(gf and gf.byLooter or {}) do by[who] = math.floor(v + 0.5) end
      s.gsplit = { by = by, from = leader, mine = true }
      if C.Share and C.Share.SendSplit then
        pcall(C.Share.SendSplit, by)

        if C.After then for _, d in ipairs({ 6, 20 }) do C.After(d, function() pcall(C.Share.SendSplit, by) end) end end
      end
    end
  end
  if not fromParty and C.Share and C.Share.SendFarmCmd then pcall(C.Share.SendFarmCmd, "stop") end

  local okEnd, endErr = pcall(function()

  do
    local sumNow = C.SessionSummary(s)
    s.income = true
    s.endGold, s.endItems, s.endUsed, s.endWorth = sumNow.cash, sumNow.items, sumNow.used, sumNow.total
  end
  if s.startCounts and s.startMoney and GetMoney then


    local now = C.Holdings(true)
    s.itemChanges = C.ItemChanges(s.startCounts, now)
    pcall(C.KeepPriceBasis, s)
    C.SessionLog("stop", GetMoney())
    s.startCounts, s.posted = nil, nil
  end
  end)
  if not okEnd then C.Print("farm stop: couldn't total your items (" .. tostring(endErr) .. "); the farm still ended. Please report it on the Feedback page.") end
  s.stop = math.max(s.start + 1, math.min(at or C.Now(), C.Now()))
  s.why = why or "stopped"
  local okSum, sum = pcall(C.SessionSummary, s)
  if not okSum then C.Print("farm stop: summary failed (" .. tostring(sum) .. "). Please report it on the Feedback page."); sum = { secs = 0, total = 0, perHour = 0, kills = s.kills or 0, cash = 0, items = 0 } end
  s.result = sum




  if s.gview and (s.gview.secs or 0) < 1 and (sum.secs or 0) > 0 then s.gview.secs = sum.secs end
  table.insert(C.db.sessions, 1, s)
  while #C.db.sessions > 50 do table.remove(C.db.sessions) end
  if C.FarmWorth and C.FarmWorth.Learn then pcall(C.FarmWorth.Learn, s) end
  C.session = nil
  C.db.activeSession = nil
  if C.FarmEnded then pcall(C.FarmEnded, s) end

  local ps = C.pendingStart
  if ps and C.Now() - (ps.t or 0) < 600 then
    C.pendingStart = nil
    C.After(1, function() if not C.session then C.StartSession(ps.label, ps.fromParty, ps.camp) end end)
  else C.pendingStart = nil end
  if C.FarmEndAd and not silent then pcall(C.FarmEndAd, s) end
  if not silent and not (C.Toast and C.Toast.ThemeAtFarmEnd and C.Toast.ThemeAtFarmEnd()) then C.PlayCue("stop") end



  local farmSecs = (s.stop or C.Now()) - (s.start or C.Now()) - (s.pausedSecs or 0)
  if not silent and s.sync and farmSecs >= (C.FARM_MIN_SECS or 600) then
    local ref = s.sync.sid or ("t" .. tostring(s.start))


    if C.Vouch and C.Vouch.ShowPrompt then pcall(C.Vouch.ShowPrompt, false, ref) end
  end
  C.Print(string.format("farm ended (%s): %s total (%s/hour), %d kills.", s.why, C.Money(sum.total), C.Money(sum.perHour), sum.kills))
  if s.sync and not s.sync.closed and C.FarmSync and C.FarmSync.Detach then pcall(C.FarmSync.Detach, s.sync) end
  if C.OnSessionChange then C.OnSessionChange() end
end





C.PROG_MIN_LEVEL = 10
function C.TrackLevels(s)
  s = s or C.session
  if not (s and UnitLevel) then return end
  local units = { "player" }
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if IsInGroup and IsInGroup() then
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and n or (n - 1) do units[#units + 1] = raid and ("raid" .. i) or ("party" .. i) end
  end
  for _, u in ipairs(units) do
    local ok, lv = pcall(UnitLevel, u)
    if ok and type(lv) == "number" and lv > 0 then
      if not s.minLvl or lv < s.minLvl then s.minLvl = lv end
      if not s.maxLvl or lv > s.maxLvl then s.maxLvl = lv end
    end
  end
  s.groupN = math.max(s.groupN or 1, (IsInGroup and IsInGroup()) and math.max(1, n) or 1)
  if not (IsInGroup and IsInGroup()) then s.nowTogether = nil end

  if IsInGroup and IsInGroup() and GetRaidRosterInfo and not s.paused then
    local mine = GetRealZoneText and GetRealZoneText() or (GetZoneText and GetZoneText())
    local apart = false


    local members
    if s.sync and s.sync.chain then
      members = {}
      for _, ev in ipairs(s.sync.chain) do
        if ev.kind == "J" and ev.origin then members[(ev.origin:match("^([^%-]+)") or ev.origin):lower()] = true end
      end
    end



    local unitOf = {}
    do
      local raid = IsInRaid and IsInRaid()
      for i = 1, raid and n or math.max(0, n - 1) do
        local u = raid and ("raid" .. i) or ("party" .. i)
        local ok, un = pcall(UnitName, u)
        if ok and type(un) == "string" then unitOf[(un:match("^([^%-]+)") or un):lower()] = u end
      end
    end
    local myMap, myN, myW
    if C.PlayerPos and C.Route and C.Route.World then
      local m, px, py = C.PlayerPos()
      if m and px then myMap = m; myN, myW = C.Route.World(m, px, py) end
    end
    local others, near = 0, false
    local meShort = ((UnitName and UnitName("player") or ""):match("^([^%-]+)") or ""):lower()
    for i = 1, n do
      local ok, name, _, _, _, _, _, zone, online = pcall(GetRaidRosterInfo, i)
      local short = ok and type(name) == "string" and ((name:match("^([^%-]+)") or name):lower()) or nil
      local counts = short and short ~= meShort and (not members or members[short]) and online ~= false
      if counts then
        others = others + 1
        if zone and mine and (zone == "" or zone == mine) then
          local d
          local u = unitOf[short]
          if u and myN and C_Map and C_Map.GetPlayerMapPosition then
            local okp, pos = pcall(C_Map.GetPlayerMapPosition, myMap, u)
            if okp and pos then
              local x, y
              if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
              local on, ow
              if x and y then on, ow = C.Route.World(myMap, x, y) end
              if on and ow then d = math.sqrt((on - myN) ^ 2 + (ow - myW) ^ 2) end
            end
          end
          if not d or d <= C.TOGETHER_YARDS then near = true end
        end
      end
    end
    apart = others > 0 and not near
    s.nowTogether = not apart
    if apart then s.apartTicks = (s.apartTicks or 0) + 1 else s.togetherTicks = (s.togetherTicks or 0) + 1 end
  end
  if s.minLvl and s.minLvl < C.PROG_MIN_LEVEL and not s.lowNoted then
    s.lowNoted = true
    local key = (UnitName and UnitName("player") or "?")
    C.settings.lowLevelSeen = C.settings.lowLevelSeen or {}
    if not C.settings.lowLevelSeen[key] then
      C.settings.lowLevelSeen[key] = true
      C.Print("|cffffc54aNote:|r someone in this farm is under level 10, so it won't give Renown. The gold tracking still works. (Shown once per character.)")
    end
  end
end
function C.SessionTick()
  local s = C.session
  if not s then return end
  pcall(C.TrackLevels, s)
  if s.sync and C.FlushUse then pcall(C.FlushUse) end
  local now = C.Now()
  if s.limit and C.SessionSecs(s) >= s.limit then
    C.StopSession(nil, "timer done"); return
  end



  local lk = math.max(C.LastKillAt(s), s.resumeAt or 0)

  if s.sync and not s.paused and now - lk >= 3600 then C.StopSession(lk + 60, "no kills for an hour"); return end






  if s.sync and s.sync.chain and C.FarmSync and C.FarmSync.InGroup and not (C.loginAt and now - C.loginAt < 60) then
    local myName = ((UnitName and UnitName("player") or ""):match("^([^%-]+)") or ""):lower()
    local others, together = 0, false
    local seen = {}
    for _, ev in ipairs(s.sync.chain) do
      local o = ev.origin and ((ev.origin:match("^([^%-]+)") or ev.origin):lower())
      if o and o ~= myName and not seen[o] then
        seen[o] = true; others = others + 1
        if C.FarmSync.InGroup(ev.origin:match("^([^%-]+)") or ev.origin) then together = true end
      end
    end
    if others == 0 or together then s.awayAt = nil
    else
      s.awayAt = s.awayAt or s.lastTick or now
      if now - s.awayAt >= 600 then
        C.Print("|cffffc54aNobody from your farm has been in your group for 10 minutes,|r so your part of it ended when you left. It's scored for your time in it.")
        s.sync.leftAlone = true
        C.StopSession(s.awayAt, "left the group", nil, true)
        return
      end
    end
  end

  if not (C.loginAt and now - C.loginAt < 60) then s.lastTick = now end




  if s.g and C.KinaUsersInGroup and C.KinaUsersInGroup() <= 1 then return nil end
  if s.g and s.sync and C.GroupSize and C.GroupSize() > 1 and C.FarmLeader then
    local _, lead = C.FarmLeader()
    if lead and C.Share and C.Share.SendGroupView then
      local gf, gw = C.GroupFarm(s), C.GroupFarm(s, true)
      pcall(C.Share.SendGroupView, { secs = math.floor(C.SessionSecs(s)), net = gw.net, coin = gw.coin, items = gw.items, used = gw.used, kills = s.kills, paused = s.paused })

      local sig = ""
      for who, v in pairs(gf.byLooter or {}) do sig = sig .. who .. math.floor(v) end
      local now = C.Now()
      if C.Share.SendLiveSplit and (sig ~= s.liveSig or now - (s.liveAt or 0) >= 30) then
        s.liveSig, s.liveAt = sig, now
        pcall(C.Share.SendLiveSplit, gf.byLooter or {})
      end
    end
  end
end



function C.FarmView()
  local s = C.session
  if not s then return nil end
  if s.sync and C.FarmSync then
    local v, leader = C.FarmSync.View()
    if v then return v, true, leader end
    return nil, true, s.sync.leader
  end



  if s.g and C.KinaUsersInGroup and C.KinaUsersInGroup() <= 1 then return nil end




  if not s.sync then return nil end
  if s.g and C.GroupSize and C.GroupSize() > 1 and C.FarmLeader then
    local leader, lead = C.FarmLeader()
    if lead then
      local gf = C.GroupFarm(s, true)
      return { secs = C.SessionSecs(s), net = gf.net, coin = gf.coin, items = gf.items, used = gf.used, kills = s.kills, paused = s.paused }, true, leader
    end
    local v = C.groupView
    local now = GetTime and GetTime() or 0
    if v and now - v.t < 15 then
      return { secs = v.secs + (v.paused and 0 or (now - v.t)), net = v.net, coin = v.coin, items = v.items, used = v.used, kills = v.kills, paused = v.paused }, true, v.from
    end
    return nil, true, leader
  end
  return nil
end



C.On("INIT", function()
  if C.db.skinReset0140 then return end
  C.db.skinReset0140 = true
  local n = 0
  for _, r in pairs(C.db.loot or {}) do
    if type(r) == "table" and ((r.skins or 0) > 0 or (r.skinItems and next(r.skinItems))) then r.skins = 0; r.skinItems = {}; n = n + 1 end
  end
  local S = C.Share and C.Share.DB and C.Share.DB()
  for _, a in pairs(S and S.authors or {}) do
    for _, r in pairs(a.loot and a.loot.npcs or {}) do if type(r) == "table" then r.skins = 0; r.skinItems = {} end end
  end
  if n > 0 then C.Print("skinning records reset (" .. n .. " mobs): older ones counted ordinary corpse loot as skins. New skins are counted correctly.") end
end)

C.On("PLAYER_LOGOUT", function()
  local s = C.session
  if s and not s.sync and not s.paused then s.paused, s.pauseAt, s.offPause = true, C.Now(), true end
end)
C.On("INIT", function()
  local s = C.db.activeSession
  if type(s) ~= "table" or not s.start then C.db.activeSession = nil; s = nil end




  C.db.parked = type(C.db.parked) == "table" and C.db.parked or {}
  if s and s.char and C.charKey and s.char ~= C.charKey then
    C.db.parked[s.char] = s
    C.db.activeSession = nil
    C.Print(string.format("your farm \"%s\" on %s waits for %s: it carries on when you log in there.", tostring(s.label), tostring(s.char:match("^[^%-]+")), tostring(s.char:match("^[^%-]+"))))
    s = nil
  end
  if not s and C.charKey and type(C.db.parked[C.charKey]) == "table" then
    s = C.db.parked[C.charKey]; C.db.parked[C.charKey] = nil
    C.db.activeSession = s
  end
  if not s then return end
  C.session = s
  s.items = s.items or {}; s.money = s.money or {}; s.byNpc = s.byNpc or {}; s.kills = s.kills or 0


  if not s.sync then
    if s.offPause then
      s.pausedSecs = (s.pausedSecs or 0) + math.max(0, C.Now() - (s.pauseAt or C.Now()))
      s.paused, s.pauseAt, s.offPause = nil, nil, nil
      s.resumeAt = C.Now()
    end
    C.Print("farm resumed: " .. tostring(s.label))
    return
  end

  local lk = C.LastKillAt(s)
  if C.Now() - lk >= 3600 then
    C.StopSession(lk + 60, "no kills for an hour", true)
  else
    C.Print("farm resumed: " .. tostring(s.label))
  end
end)





local function pattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end
local LOOT_PATS
local function lootPatterns()
  if LOOT_PATS then return LOOT_PATS end
  LOOT_PATS = {
    { pattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d."), self = true, multi = true },
    { pattern(LOOT_ITEM_SELF or "You receive loot: %s."), self = true },
    { pattern(LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d."), multi = true },
    { pattern(LOOT_ITEM or "%s receives loot: %s.") },
  }
  return LOOT_PATS
end
local function shortName(n) return n and (n:match("^([^%-]+)") or n) end



local function seenOther(s, text)
  if not (s and not s.paused and type(text) == "string") or (issecretvalue and issecretvalue(text)) then return end
  if not (C.GroupSize and C.GroupSize() > 1) then return end
  for _, p in ipairs(lootPatterns()) do
    if p[1] and not p.self then
      local who, link, n = text:match(p[1])
      if who then
        local id = C.ItemIDFromLink(link)
        if id and C.IsFarmMate and not C.IsFarmMate(who) then C.NoteSeenDrop(s, who, id, p.multi and tonumber(n) or 1) end
        return
      end
    end
  end
end
C.On("CHAT_MSG_LOOT", function(_, text, player)
  local s = C.session
  pcall(seenOther, s, text)
  if type(text) == "string" then
    for _, p in ipairs(lootPatterns()) do
      if p[1] and p.self then
        local a, b = text:match(p[1])
        if a then
          local ok, err = pcall(ownLoot, a, p.multi and tonumber(b) or 1)
          if not ok then C.LogError("ownLoot", err) end
          break
        end
      end
    end
  end
  if s and s.sync and type(text) == "string" then



    local nowDE = GetTime and GetTime() or 0
    if nowDE - (castAt.de or -99) < 5 then
      local gear = C.DEGearNow and C.DEGearNow(s)
      if not gear then return end
      if C.deSwapDone ~= castAt.de and not s.paused and C.FarmSync then
        C.deSwapDone = castAt.de
        C.FarmSync.Observe("D", gear .. ":1")
      end
    end
    for _, p in ipairs(lootPatterns()) do
      if p[1] and p.self then
        local a, b = text:match(p[1])
        if a then
          local id = C.ItemIDFromLink(a)
          if id then
            local n = p.multi and tonumber(b) or 1
            local suffix
            local full = a:match("%[(.-)%]")
            local base = C.db.items and C.db.items[id] and C.db.items[id].name
            if full and base and full ~= base and full:sub(1, #base) == base then suffix = full:sub(#base + 2)
            elseif full and not base then suffix = full:match(" (of the %a[%a ]*)$") end
            if not s.paused and C.FarmSync then C.FarmSync.Observe("L", id .. ":" .. n .. ":" .. (suffix or "")) end
          end
          return
        end
      end
    end
    return
  end
  if not (s and s.g and type(text) == "string") then return end
  if not (C.GroupSize and C.GroupSize() > 1) then return end
  for _, p in ipairs(lootPatterns()) do
    if p[1] then
      local a, b, c = text:match(p[1])
      if a then
        local who, link, n
        if p.self then who, link, n = UnitName("player"), a, p.multi and tonumber(b) or 1
        else who, link, n = a, b, p.multi and tonumber(c) or 1 end
        local id = C.ItemIDFromLink(link)




        if id and not p.self and C.IsFarmMate and not C.IsFarmMate(who) then return end
        if id then
          who = shortName(who)

          local suffix
          local full = link:match("%[(.-)%]")
          local base = C.db.items and C.db.items[id] and C.db.items[id].name
          if full and base and full ~= base and full:sub(1, #base) == base then suffix = full:sub(#base + 2)
          elseif full and not base then suffix = full:match(" (of the %a[%a ]*)$") end
          if s.paused then
            C.SessionLog("gloot", id, n or 1, who, suffix); s.log[#s.log][7] = true
            return
          end
          s.g.loot[who] = s.g.loot[who] or {}
          s.g.loot[who][id] = (s.g.loot[who][id] or 0) + (n or 1)
          if suffix then
            s.g.sx = s.g.sx or {}; s.g.sx[who] = s.g.sx[who] or {}; s.g.sx[who][id] = s.g.sx[who][id] or {}
            s.g.sx[who][id][suffix] = (s.g.sx[who][id][suffix] or 0) + (n or 1)
          end
          C.SessionLog("gloot", id, n or 1, who, suffix)
        end
        return
      end
    end
  end
end)
local function parseCoin(text)
  local function amt(fmt)
    local word = (fmt or ""):gsub("%%d", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if word == "" then return 0 end
    return tonumber(text:match("(%d+)%s*" .. word)) or 0
  end
  return amt(GOLD_AMOUNT or "%d Gold") * 10000 + amt(SILVER_AMOUNT or "%d Silver") * 100 + amt(COPPER_AMOUNT or "%d Copper")
end


function C.CoinInSlot(slot)
  if GetLootSlotLink and GetLootSlotLink(slot) then return nil end
  local n
  if GetLootSourceInfo then
    local src = { GetLootSourceInfo(slot) }
    for i = 2, #src, 2 do local v = C.Plain(src[i]); if type(v) == "number" and v > 0 then n = (n or 0) + v end end
  end
  if n then return n end
  local words = GetLootSlotInfo and C.Plain((select(2, GetLootSlotInfo(slot))))
  n = type(words) == "string" and parseCoin(words) or 0
  return n > 0 and n or nil
end
C.On("CHAT_MSG_MONEY", function(_, text)
  local s = C.session
  if type(text) == "string" then
    local v = parseCoin(text)
    if v > 0 then local ok, err = pcall(ownCoin, v); if not ok then C.LogError("ownCoin", err) end end

    if v > 0 and s and not s.paused and LOOT_MONEY_SPLIT and text:find((LOOT_MONEY_SPLIT:gsub("%%s.*$", "")), 1, true) then
      local size = C.GroupSize and C.GroupSize() or 1
      local mates = C.FarmMates and select(2, C.FarmMates()) or 1
      if size > mates then s.seenCoin = (tonumber(s.seenCoin) or 0) + v * (size - mates) end
    end
  end
  if s and s.sync and type(text) == "string" then

    local v = parseCoin(text)
    if v > 0 and not s.paused and C.FarmSync then C.FarmSync.Observe("C", tostring(v)) end
    return
  end
  if not (s and s.g and type(text) == "string") then return end
  if not (C.GroupSize and C.GroupSize() > 1) then return end
  local v = parseCoin(text)
  if v <= 0 or s.paused then return end
  local split = LOOT_MONEY_SPLIT and text:find((LOOT_MONEY_SPLIT:gsub("%%s.*$", "")), 1, true)

  local mates = C.FarmMates and select(2, C.FarmMates()) or (C.GroupSize and C.GroupSize() or 1)
  local n = split and math.max(1, mates) or 1
  s.g.coin = s.g.coin + v * n
  C.SessionLog("gcoin", v * n, n)
end)





local tradeOpen = false
C.On("TRADE_SHOW", function() tradeOpen = true end)
C.On("TRADE_CLOSED", function() tradeOpen = false end)
local function isConsumable(id)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not fn then return false end
  local classID = select(6, fn(id))
  return classID == 0 or classID == 6
end
local function consumables()
  local out = {}




  local held = countBags(C.PlayerBags(), {})
  for id, n in pairs(C.char and C.char.bank or {}) do held[id] = (held[id] or 0) + n end
  for id, n in pairs(held) do if n > 0 and isConsumable(id) then out[id] = n end end
  return out
end
C.Consumables = consumables



function C.FlushUse(force)
  local s = C.session
  if not (s and s.sync and s.pendUse and next(s.pendUse)) then return end
  if not force then
    if InCombatLockdown and InCombatLockdown() then return end
    if C.Now() - (s.useFlushAt or 0) < 30 then return end
  end
  s.useFlushAt = C.Now()
  local list = s.pendUse
  s.pendUse = {}
  for id, n in pairs(list) do
    if n > 0 and C.FarmSync then C.FarmSync.Observe("U", id .. ":" .. n) end
  end
end
function C.RecordUse(s, who, id, n, fromParty)
  if s.sync then
    if not fromParty then
      s.pendUse = s.pendUse or {}
      s.pendUse[id] = (s.pendUse[id] or 0) + n
      if not s.useFlushAt then s.useFlushAt = C.Now() end
    end
    C.SessionLog("used", id, n, who)
    return
  end
  s.g.used = s.g.used or {}
  s.g.used[who] = s.g.used[who] or {}
  s.g.used[who][id] = (s.g.used[who][id] or 0) + n
  C.SessionLog("used", id, n, who)
  if not fromParty and C.Share and C.Share.SendUse then pcall(C.Share.SendUse, id, n) end
  if C.RefreshWidget then C.RefreshWidget() end
end
C.On("BAG_UPDATE_DELAYED", function()
  local s = C.session
  if not (s and (s.g or s.sync)) then return end
  local now = consumables()
  local before = s.cons
  s.cons = now

  if s.consV ~= 2 then s.consV = 2; return end
  if not before then return end
  if (merchantOpen and C.MerchantIsOpen() ~= false) or (mailOpen and C.MailIsOpen() ~= false) or tradeOpen or C.ahOpen or (C.BankOpen and C.BankOpen()) or s.paused then return end
  local me = shortName(UnitName("player"))
  for id, n in pairs(before) do
    local gone = n - (now[id] or 0)
    if gone > 0 then C.RecordUse(s, me, id, gone) end
  end
end)

function C.OnFarmUse(from, id, n)
  local s = C.session
  if s and s.g and not s.paused then C.RecordUse(s, (from:match("^([^%-]+)") or from), id, n, true) end
end

local function usedBy(s, by)
  local total = 0
  for who, list in pairs(s.g.used or {}) do
    local v = 0
    for id, n in pairs(list) do v = v + (C.FarmValue and C.FarmValue(id) or 0) * n end
    total = total + v
    if by then
      local key = who
      for k in pairs(by) do if C.FirstName and C.FirstName(k) == C.FirstName(who) then key = k end end
      by[key] = (by[key] or 0) - v
    end
  end
  return total
end






C.SEEN_MIN, C.SEEN_KEEP = 10000, 12
function C.NoteSeenDrop(s, who, id, n)
  if not (s and id) or (issecretvalue and (issecretvalue(who) or issecretvalue(id))) then return end
  if type(who) ~= "string" or who == "" then return end
  local v = (C.FarmValue and tonumber((C.FarmValue(id))) or 0) * (n or 1)
  s.seenV = (tonumber(s.seenV) or 0) + v
  if v < C.SEEN_MIN then return end
  s.seen = type(s.seen) == "table" and s.seen or {}
  local short = who:match("^([^%-%s]+)") or who
  for _, e in ipairs(s.seen) do if e[1] == id and e[2] == short then e[3] = e[3] + (n or 1); return end end
  if #s.seen >= C.SEEN_KEEP then

    local low, lv
    for i, e in ipairs(s.seen) do local ev = (tonumber((C.FarmValue(e[1]))) or 0) * e[3]; if not lv or ev < lv then low, lv = i, ev end end
    if lv >= v then return end
    table.remove(s.seen, low)
  end
  s.seen[#s.seen + 1] = { id, short, n or 1 }
end

function C.SeenBest(s)
  local best
  for _, e in ipairs(s and type(s.seen) == "table" and s.seen or {}) do
    local v = (C.FarmValue and tonumber((C.FarmValue(e[1]))) or 0) * (e[3] or 1)
    if v > 0 and (not best or v > best.v) then best = { id = e[1], n = e[3] or 1, v = v, who = e[2] } end
  end
  return best
end


function C.PartyExtra(s)
  return s and math.floor((tonumber(s.seenV) or 0) + (tonumber(s.seenCoin) or 0) + 0.5) or 0
end


function C.PartyTotal(s)
  if not s then return 0 end
  local base
  if s == C.session then
    local g = C.GroupFarm and C.GroupFarm(s, true)
    base = g and (tonumber(g.net) or 0) - (tonumber(g.used) or 0)
    if not base then local sum = C.SessionSummary and C.SessionSummary(s); base = sum and sum.total or 0 end
  else
    base = (s.gview and tonumber(s.gview.net)) or (s.result and tonumber(s.result.total)) or 0
  end
  return math.max(0, base) + C.PartyExtra(s)
end

function C.PartyShown(s)
  if not s then return false end
  if s.sync or (s.groupN or 1) > 1 or C.PartyExtra(s) > 0 then return true end
  return s == C.session and C.GroupSize and C.GroupSize() > 1 or false
end
function C.LootWorth(id, sfx)
  local v = C.FarmValue and C.FarmValue(id, sfx)
  return tonumber(v) or 0
end
function C.GroupFarm(s, worth)
  s = s or C.session
  if s and s.sync and C.FarmSync then
    local t = C.FarmSync.Totals(s.sync)
    local tv = worth and C.FarmSync.Totals(s.sync, C.LootWorth) or t
    return { coin = tv.coin, items = tv.items, used = tv.used, net = tv.net, kills = t.kills, byLooter = t.byLooter, synced = true }
  end
  if not (s and s.g) then return nil end
  local items, by = 0, {}
  for who, list in pairs(s.g.loot) do
    local v, w = 0, 0
    local rolls = s.g.sx and s.g.sx[who] or {}
    for id, n in pairs(list) do
      local left = n
      for suf, c in pairs(rolls[id] or {}) do
        local k = math.min(c, left)
        if k > 0 then v = v + (C.SplitValue(id, suf) or 0) * k; w = w + C.LootWorth(id, suf) * k; left = left - k end
      end
      v = v + (C.SplitValue(id) or 0) * left; w = w + C.LootWorth(id) * left
    end
    by[who] = v; items = items + (worth and w or v)
  end


  local used = usedBy(s, nil)
  return { coin = s.g.coin, items = items, used = used, net = s.g.coin + items, kills = s.kills, byLooter = by }
end




local function applyLoot(s, who, id, n, on)
  local me = shortName(UnitName("player"))
  if s.g then
    s.g.loot[who] = s.g.loot[who] or {}
    s.g.loot[who][id] = math.max(0, (s.g.loot[who][id] or 0) + (on and n or -n))
  end
  if who == me then
    s.excl = s.excl or { coin = 0, items = {} }
    s.excl.items[id] = math.max(0, (s.excl.items[id] or 0) + (on and -n or n))
  end
end
local function applyKill(s, npc, on)
  s.kills = math.max(0, (s.kills or 0) + (on and 1 or -1))
  s.byNpc[npc] = math.max(0, (s.byNpc[npc] or 0) + (on and 1 or -1))
end
function C.FarmEditEntry(s, i)
  local e = s and s.log and s.log[i]
  if not e then return end
  local on = e[7] and true or false
  local k = e[2]
  if k == "gloot" then
    applyLoot(s, e[5], e[3], e[4] or 1, on)
    if C.Share and C.Share.SendFarmEdit then pcall(C.Share.SendFarmEdit, "g", e[3], e[4] or 1, e[5], on) end
  elseif k == "loot" then


    if not on and (s.g or s.sync or (s.party and #s.party > 0)) then
      C.Print("you can't leave your own loot out of a group farm. Ask a farm partner to leave it out.")
      return
    end

    s.excl = s.excl or { coin = 0, items = {} }
    local n = e[4] or 1
    s.excl.items[e[3]] = math.max(0, (s.excl.items[e[3]] or 0) + (on and -n or n))
    s.items[e[3]] = math.max(0, (s.items[e[3]] or 0) + (on and n or -n))
    if e[8] and s.sx and s.sx[e[3]] then s.sx[e[3]][e[8]] = math.max(0, (s.sx[e[3]][e[8]] or 0) + (on and n or -n)) end
  elseif k == "kill" then
    applyKill(s, e[3], on)
    if C.Share and C.Share.SendFarmEdit then pcall(C.Share.SendFarmEdit, "k", e[3], 1, "", on) end
  else return end
  e[7] = (not on) or nil
  if C.RefreshWidget then C.RefreshWidget() end
  if C.Refresh then C.Refresh() end
end

function C.OnFarmEdit(kind, id, n, who, on, from)
  local s = C.session
  if not s then return end

  if kind == "g" and not on and tostring(who or ""):lower():match("^[^%-]*") == tostring(from or ""):lower():match("^[^%-]*") then return end
  if kind == "g" then applyLoot(s, who, id, n, on) elseif kind == "k" then applyKill(s, id, on) end
  C.SessionLog("edit", id, on and 1 or 0, kind, from)
  if C.RefreshWidget then C.RefreshWidget() end
end




do
  local askedFor, waitFor, location, offeredSession
  local IF = { WAIT = 20 }
  C.InstanceFarm = IF

  function IF.LeaderHasKina()
    local peers = C.NetLogUI and C.NetLogUI.peers
    if type(peers) ~= "table" or not UnitIsGroupLeader then return false end
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do
      local u = (raid and "raid" or "party") .. i
      if UnitExists and UnitExists(u) and C.Plain(UnitIsGroupLeader(u)) then
        local nm = UnitName and UnitName(u)
        if C.Plain then nm = C.Plain(nm) end
        if type(nm) ~= "string" then return false end
        local p = peers[(nm:match("^([^%-%s]+)") or nm):lower()]
        return (p and (time() - (p.t or 0)) < 1800) and true or false
      end
    end
    return false
  end
  local function leaderOrSolo()
    if not (IsInGroup and IsInGroup()) then return true end
    return UnitIsGroupLeader and UnitIsGroupLeader("player") and true or false
  end
  local function current()
    if not IsInInstance then return end
    local inside, kind = IsInInstance()
    if inside and (kind == "party" or kind == "raid") then
      return (GetInstanceInfo and GetInstanceInfo()) or (GetRealZoneText and GetRealZoneText()) or "dungeon"
    end
  end
  local function offered()
    return C.FarmSync and C.FarmSync.Running and C.FarmSync.Running()
  end


  local function delay()
    local mine = C.Plain(UnitName("player"))
    if type(mine) ~= "string" then return IF.WAIT end
    local raid, earlier = IsInRaid and IsInRaid(), 0
    local peers = C.NetLogUI and C.NetLogUI.peers or {}
    for i=1, raid and 40 or 4 do
      local u = (raid and "raid" or "party") .. i
      if UnitExists(u) and not C.Plain(UnitIsGroupLeader(u)) then
        local nm = C.Plain(UnitName(u))
        if type(nm) == "string" and nm:lower() < mine:lower() then
          local p = peers[nm:lower():match("^[^%s%-]+") or ""]
          if p and time() - (p.t or 0) < 1800 then earlier = earlier + 1 end
        end
      end
    end
    return IF.WAIT + math.min(earlier, 4) * 5
  end
  if C.Dialogs then C.Dialogs["KINA_INSTANCE_FARM"] = {
    text = "%s", button1 = "Start farm", button2 = "Not now",
    OnAccept = function(_, data)
      if not data or data ~= current() or C.session ~= offeredSession or offered() then return end
      if C.StartSession then C.StartSession(data) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  } end
  local function check()
    if not (C.ShowPopup and C.Dialogs) then return end
    local name = current()
    if name ~= location then
      if askedFor and C.HidePopup then C.HidePopup("KINA_INSTANCE_FARM") end
      location, askedFor, waitFor, offeredSession = name, nil, nil, nil
    end
    if not name or offered() then return end
    if askedFor == name then return end
    if C.session and C.session.label == name then return end
    if not leaderOrSolo() then



      if waitFor then return end
      local ticket = {}
      waitFor = ticket
      C.After(delay(), function()
        if waitFor ~= ticket then return end
        waitFor = nil
        if current() ~= name or askedFor == name or C.session or offered() then return end
        if IF.LeaderHasKina() then return end
        askedFor, offeredSession = name, nil
        C.ShowPopup("KINA_INSTANCE_FARM", string.format("Kina: start a farm in %s?", name), nil, name)
      end)
      return
    end
    askedFor, offeredSession = name, C.session
    local text = C.session and string.format("Kina: stop the farm \"%s\" and start one in %s?", tostring(C.session.label or "farm"), name)
      or string.format("Kina: start a farm in %s?", name)
    C.ShowPopup("KINA_INSTANCE_FARM", text, nil, name)
  end
  C.On("PLAYER_ENTERING_WORLD", function() C.After(3, check) end)
  C.On("ZONE_CHANGED_NEW_AREA", function() C.After(2, check) end)
end







do
  local LE = {}
  C.LeaveEnd = LE
  function LE.On() return not (C.settings and C.settings.endOnLeave == false) end
  local inside, where
  local function inDungeon()
    if not IsInInstance then return false end
    local i, kind = IsInInstance()
    return (i and (kind == "party" or kind == "raid")) and true or false
  end
  function LE.Check()
    local was, name = inside, where
    inside = inDungeon()
    if inside then where = (GetInstanceInfo and GetInstanceInfo()) or where; return end
    where = nil
    if not was then return end
    local s = C.session
    if not s or s.paused or s.keepAfterLeave or not LE.On() then return end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    s.leftDungeon = true
    C.Print(string.format("you left |cffffd100%s|r, so the farm is over. (|cff7CFC00/kina continue|r before leaving keeps a farm going.)",
      name or "the dungeon"))
    C.StopSession(math.max(s.start or 0, math.min(C.Now(), s.last or C.Now())), "left the dungeon")
  end
  C.On("PLAYER_ENTERING_WORLD", function() LE.Check() end)
  C.On("ZONE_CHANGED_NEW_AREA", function() LE.Check() end)
  function LE.Continue()
    local s = C.session
    if not s then C.Print("no farm is running."); return end
    s.keepAfterLeave = true
    C.Print("this farm keeps going when someone leaves the dungeon.")
  end
end



C.On("PLAYER_LOGIN", function()
  if not C.After then return end
  C.After(5, function()
    local st = C.settings
    if not st then return end
    if st.autoLootWas ~= nil and SetCVar then pcall(SetCVar, "autoLootDefault", st.autoLootWas) end
    st.autoLootWas, st.leaveCloth = nil, nil
  end)
end)




do
  local snap
  local function farmIDs(s)
    local ids = {}
    for _, ev in ipairs(s and s.sync and s.sync.chain or {}) do
      if ev.kind == "L" then local id = tonumber((ev.data or ""):match("^(%d+)")); if id then ids[id] = true end end
    end
    return ids
  end
  local function count(ids)
    local out = {}
    local CC = C_Container
    for bag = 0, 4 do
      local n = (CC and CC.GetContainerNumSlots and CC.GetContainerNumSlots(bag)) or (GetContainerNumSlots and GetContainerNumSlots(bag)) or 0
      for slot = 1, n do
        local id, k
        if CC and CC.GetContainerItemInfo then
          local info = CC.GetContainerItemInfo(bag, slot)
          if info then id, k = info.itemID, info.stackCount end
        elseif GetContainerItemID then id = GetContainerItemID(bag, slot); k = 1 end
        if id and ids[id] then out[id] = (out[id] or 0) + (k or 1) end
      end
    end
    return out
  end
  C.On("UNIT_SPELLCAST_START", function(_, unit, _, spellID)
    if unit ~= "player" or spellID ~= 13262 then return end
    local s = C.session
    if not (s and s.sync) then snap = nil; return end
    local ids = farmIDs(s)
    snap = { ids = ids, n = count(ids), t = GetTime and GetTime() or 0 }
  end)
  function C.DEGearNow(s)
    if not snap or (GetTime() - snap.t) > 12 then return nil end
    if C.deGearCache then return C.deGearCache end
    local now = count(snap.ids)
    for id, k in pairs(snap.n) do
      if (now[id] or 0) < k then C.deGearCache = id; return id end
    end
  end
end




do
  local lastXP, lastMax, lastLvl

  local function read()
    local xp, mx, lv = C.Plain(UnitXP and UnitXP("player")), C.Plain(UnitXPMax and UnitXPMax("player")), C.Plain(UnitLevel and UnitLevel("player"))
    if type(xp) ~= "number" or type(mx) ~= "number" or type(lv) ~= "number" then return nil end
    return xp, mx, lv
  end
  local function snapshot() local xp, mx, lv = read(); if xp then lastXP, lastMax, lastLvl = xp, mx, lv end end
  C.On("PLAYER_ENTERING_WORLD", snapshot)
  C.On("PLAYER_XP_UPDATE", function(_, unit)
    if unit and unit ~= "player" then return end
    local xp, mx, lv = read()
    if not xp then return end
    if lastXP then
      local gained = (lv > (lastLvl or lv)) and ((lastMax or 0) - (lastXP or 0) + xp) or (xp - lastXP)
      local s = C.session
      if s and gained > 0 and gained < 1e7 and not s.paused then s.gameXP = (s.gameXP or 0) + gained end
    end
    lastXP, lastMax, lastLvl = xp, mx, lv
  end)
  function C.FmtXPH(n)
    if not n then return "" end
    if n >= 1000 then return string.format("%.1fk XP/h", n / 1000) end
    return string.format("%d XP/h", n)
  end
  function C.GameXPPerHour(s)
    if not s or not s.gameXP then return nil end
    local secs = (s.stop or C.Now()) - (s.start or C.Now()) - (s.pausedSecs or 0)
    if secs < 120 then return nil end
    return math.floor(s.gameXP * 3600 / secs)
  end
end
