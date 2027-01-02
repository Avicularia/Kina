-- Kina











local ADDON, C = ...
local P = {}
C.Pockets = P
P.SPELL, P.ICON = 921, "Interface\\Icons\\INV_Misc_Bag_11"
P.REFILL = 600
P.picked = {}
local PREFIX = "KinaPick"
local SPOTS = 25
local SPOT = 0.01
local WINDOW = 4

local DEFAULT = { badges = true, plates = true, target = true, tooltip = true, pins = true, hidePicked = true, group = true,
  mode = "both", size = 16, tooltipMax = 6 }
local function clock() return GetTime and GetTime() or 0 end
local function clean(v) return C.Plain(v) end
local function guidOf(unit) return UnitExists and UnitExists(unit) and clean(UnitGUID(unit)) or nil end
local function kindOf(guid)
  local id, what = C.NPCIDFromGUID(guid)
  return what == "npc" and id or nil
end

function P.DB()
  local b = C.db.pockets
  if type(b) ~= "table" then b = {}; C.db.pockets = b end
  for _, part in ipairs({ "loot", "noPockets", "haulChars", "haulToday", "opts" }) do
    if type(b[part]) ~= "table" then b[part] = {} end
  end
  for key, v in pairs(DEFAULT) do if b.opts[key] == nil then b.opts[key] = v end end

  b.shared, b.mirrored, b.importedOld, b.uid = nil, nil, nil, nil
  b.myVer = tonumber(b.myVer) or 0
  return b
end
local function opt(key) return P.DB().opts[key] end
function P.Active() return P.on == true end





local function coinOf(e)
  local m = e.money
  return type(m) == "table" and (m.count or 0) > 0 and m.total / m.count * math.max(m.seen or 0, m.count) or 0
end
function P.Known(npc)
  local b = P.DB()
  local own = b.loot[npc]
  local k = { picks = 0, coin = 0, items = {}, hits = {}, mine = 0, others = 0 }
  if own then
    k.mine = own.picks or 0; k.picks = k.mine
    k.coin = coinOf(own)
    for id, it in pairs(own.items or {}) do k.items[id], k.hits[id] = it.qty or 0, it.seen or 0 end
  end

  local all, me = C.LootRecord and C.LootRecord(npc), C.db.loot and C.db.loot[npc]
  local theirs = all and all ~= me and (all.pp or 0) - (me and me.pp or 0) or 0
  if theirs > 0 then
    k.others = theirs; k.picks = k.picks + theirs
    k.coin = k.coin + math.max(0, (all.ppCoin or 0) - (me and me.ppCoin or 0))
    for id, q in pairs(all.ppItems or {}) do
      local more = q - (me and me.ppItems and me.ppItems[id] or 0)
      if more > 0 then k.items[id] = (k.items[id] or 0) + more end
    end
  end
  if k.picks == 0 then return nil end
  return k
end

local function each(id)
  local _, unit = C.BestRoute(id, 1)
  if not unit or unit <= 0 then unit = C.VendorPrice and C.VendorPrice(id) end
  return unit or 0
end

function P.PerPick(k)
  if not k or (k.picks or 0) <= 0 then return nil end
  local sum = k.coin or coinOf(k)
  for id, q in pairs(k.items or {}) do sum = sum + each(id) * (type(q) == "table" and (q.qty or 0) or q) end
  return sum / k.picks
end



local KINDS = { [6] = "Undead", [7] = "Humanoid" }
local words
local function hasPockets(unit)
  local word, id = UnitCreatureType(unit)
  word, id = clean(word), clean(id)
  if type(id) == "number" then return KINDS[id] ~= nil end
  if not words then
    words = {}
    for k, english in pairs(KINDS) do
      local ok, t = pcall(function() return C_CreatureInfo.GetCreatureTypeInfo(k) end)
      words[ok and type(t) == "table" and t.name or english] = true; words[english] = true
    end
  end
  return word ~= nil and words[word] == true
end

local ASK = {
  { "Nothing is targeted", function(u) return not UnitExists(u) end },
  { "Only mobs have pockets to pick", function(u) return UnitIsPlayer(u) or (UnitPlayerControlled and UnitPlayerControlled(u)) end },
  { "It's friendly", function(u) return UnitCanAttack and not UnitCanAttack("player", u) end },
  { "Only humanoids and undead have pockets", function(u) return not hasPockets(u) end },
  { "This kind never has anything", function(u, npc) return npc and P.DB().noPockets[npc] end },
  { "It's dead", function(u) return UnitIsDead and UnitIsDead(u) end, now = true },
  { "It's fighting", function(u) return UnitAffectingCombat and UnitAffectingCombat(u) end, now = true },
  { "Its pockets are empty for now", function(u, _, guid) return opt("hidePicked") and P.IsPicked(guid) end, now = true },
}
function P.WhyNot(unit, ever)
  local guid = guidOf(unit)
  local npc = guid and kindOf(guid)
  for _, a in ipairs(ASK) do
    if not (ever and a.now) and a[2](unit, npc, guid) then return a[1] end
  end
end
local function pickable(unit)
  local ok, why = pcall(P.WhyNot, unit)
  return ok and why == nil
end

function P.MarkPicked(guid, again)
  if guid and not (again and P.IsPicked(guid)) then P.picked[guid] = clock() end
end
function P.IsPicked(guid)
  local t = guid and P.picked[guid]
  local left = t and t + P.REFILL - clock() or 0
  if left > 0 then return left end
  if t then P.picked[guid] = nil end
end


local units, tags, aim = {}, {}, nil
local function dress(tag)
  local n = math.floor((opt("size") or 16) + 0.5) + (tag == aim and 2 or 0)
  local words, art = opt("mode") ~= "icon", opt("mode") ~= "text"
  tag.bag:SetSize(n, n); tag.bag:SetShown(art); tag.word:SetShown(words)
  tag.word:ClearAllPoints()
  if art then tag.word:SetPoint("LEFT", tag.bag, "RIGHT", 3, 0) else tag.word:SetPoint("CENTER") end
  tag.bag:ClearAllPoints(); tag.bag:SetPoint(words and "LEFT" or "CENTER")
  tag:SetSize((art and n or 0) + (words and 46 or 0), n)
end
local function newTag(parent, over)
  local tag = CreateFrame("Frame", nil, parent)
  tag:SetFrameLevel((parent:GetFrameLevel() or 0) + 8); tag:SetPoint("BOTTOM", over, "TOP", 0, 3)
  tag.bag = tag:CreateTexture(nil, "ARTWORK"); tag.bag:SetTexture(P.ICON); tag.bag:SetTexCoord(0.1, 0.9, 0.1, 0.9)
  tag.word = C.Text(tag, "ARTWORK", "GameFontNormalSmall"); tag.word:SetText("|cffffd27aPockets|r")
  tag:Hide()
  return tag
end
function P.RefreshBadges()
  local want = P.Active() and opt("badges") and not P.quietBadges
  local lit = {}
  if want and opt("plates") and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
    for unit in pairs(units) do
      local plate = pickable(unit) and C_NamePlate.GetNamePlateForUnit(unit)
      if plate and not (plate.IsForbidden and plate:IsForbidden()) then
        if not tags[plate] then tags[plate] = newTag(plate, plate); dress(tags[plate]) end
        lit[tags[plate]] = true
      end
    end
  end
  if want and opt("target") and TargetFrame and pickable("target") then
    if not aim then
      local box = TargetFrame.TargetFrameContainer
      aim = newTag(TargetFrame, box and box.Portrait or TargetFramePortrait or TargetFrame); dress(aim)
    end
    lit[aim] = true
  end
  for _, tag in pairs(tags) do tag:SetShown(lit[tag] == true) end
  if aim then aim:SetShown(lit[aim] == true) end
end
function P.Relayout()
  for _, tag in pairs(tags) do dress(tag) end
  if aim then dress(aim) end
  P.RefreshBadges()
end


local EMPTY = { "copper", "picks", "items", "value" }
local since = {}
local function zero(t) for _, k in ipairs(EMPTY) do t[k] = t[k] or 0 end; return t end
zero(since)
function P.Takings()
  local b, me, day = P.DB(), C.charKey, date("%Y-%m-%d")
  if type(b.haulToday[me]) ~= "table" or b.haulToday[me].day ~= day then b.haulToday[me] = { day = day } end
  if type(b.haulChars[me]) ~= "table" then b.haulChars[me] = {} end
  return since, zero(b.haulToday[me]), zero(b.haulChars[me])
end
local function bank(coin, things, worth)
  for _, t in ipairs({ P.Takings() }) do
    t.picks = t.picks + 1; t.copper = t.copper + coin; t.items = t.items + things; t.value = t.value + worth
  end
end
function P.StartOver() for _, k in ipairs(EMPTY) do since[k] = 0 end end


local try

function C.PocketLootActive(source)
  if not (try and try.landed and clock() - try.at < WINDOW + 1) then return false end
  return not source or source == try.guid
end


local function window()
  local coin, things, from = nil, {}, nil
  for slot = 1, GetNumLootItems() do
    from = from or clean(GetLootSourceInfo and (GetLootSourceInfo(slot)) or nil)
    local id = C.ItemIDFromLink(GetLootSlotLink and GetLootSlotLink(slot))
    if id then
      local q = GetLootSlotInfo and select(3, GetLootSlotInfo(slot))
      things[#things + 1] = { id = id, n = (q and q > 0) and q or 1, link = GetLootSlotLink(slot) }
    else
      local c = C.CoinInSlot(slot)
      coin = c and (coin or 0) + c or coin or false
    end
  end
  return coin, things, from
end
local function noteSpot(e)
  local map, x, y = C.PlayerPos()
  map, x, y = clean(map), clean(x), clean(y)
  if not (map and x and y) or (x == 0 and y == 0) then return end
  e.locs = e.locs or {}
  for _, s in ipairs(e.locs) do
    if s.m == map and math.max(math.abs(s.x - x), math.abs(s.y - y)) < SPOT then s.n = (s.n or 1) + 1; return end
  end
  if #e.locs < SPOTS then table.insert(e.locs, { m = map, x = math.floor(x * 1000 + 0.5) / 1000, y = math.floor(y * 1000 + 0.5) / 1000, n = 1 }) end
end
local function readPick()
  local t = try
  if not t or not t.landed or t.read or clock() - t.at > WINDOW then return end
  local coin, things, from = window()
  if from and from ~= t.guid then return end
  t.read = true
  local b = P.DB()
  local e = b.loot[t.npc]
  if not e then e = { picks = 0, items = {}, money = { seen = 0, count = 0, total = 0 } }; b.loot[t.npc] = e end
  e.name, e.picks = t.name or e.name, e.picks + 1
  local count, worth, got = 0, 0, {}
  for _, x in ipairs(things) do
    local it = e.items[x.id] or { seen = 0, qty = 0 }
    e.items[x.id] = it
    if not got[x.id] then it.seen = it.seen + 1 end
    it.qty, it.link = it.qty + x.n, x.link
    got[x.id] = (got[x.id] or 0) + x.n
    count, worth = count + x.n, worth + each(x.id) * x.n
  end
  if coin ~= nil then
    local m = e.money
    m.seen = m.seen + 1
    if coin then
      m.count, m.total = m.count + 1, m.total + coin
      m.min, m.max = math.min(m.min or coin, coin), math.max(m.max or coin, coin)
    end
  end
  noteSpot(e)
  b.myVer = b.myVer + 1; e.v = b.myVer
  b.myPicks = (b.myPicks or 0) + 1
  bank(coin or 0, count, worth)

  local farm = C.session
  if farm and not farm.paused then
    local k = farm.pk or { picks = 0, coin = 0, items = {} }
    farm.pk, k.byNpc, k.seen = k, k.byNpc or {}, k.seen or {}
    k.picks, k.coin = k.picks + 1, k.coin + (coin or 0)
    k.byNpc[t.npc] = (k.byNpc[t.npc] or 0) + 1
    for id, n in pairs(got) do k.items[id] = (k.items[id] or 0) + n; k.seen[id] = (k.seen[id] or 0) + 1 end
  end
  if C.PickGoal then pcall(C.PickGoal.NotePick) end
  if C.Runs then pcall(C.Runs.Pick) end
  if P.RefreshPins then pcall(P.RefreshPins) end
  if C.RefreshWidget then C.RefreshWidget() end
end


local function groupKind()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid and IsInRaid() and "RAID" or IsInGroup and IsInGroup() and "PARTY" or nil
end
local function tellGroup(guid)
  local to = opt("group") and groupKind()
  if to and C_ChatInfo and C_ChatInfo.SendAddonMessage then pcall(C_ChatInfo.SendAddonMessage, PREFIX, guid, to) end
end


local word
local function isPickPocket(spell)
  spell = clean(spell)
  if spell == P.SPELL then return true end
  word = word or C.SpellName(P.SPELL)
  return spell ~= nil and word ~= nil and C.SpellName(spell) == word
end
local ON = {}
function ON.UNIT_SPELLCAST_SENT(_, _, _, spell)
  if not isPickPocket(spell) then return end
  local guid = guidOf("target")
  local npc = guid and kindOf(guid)
  try = npc and { guid = guid, npc = npc, name = clean(UnitName("target")), at = clock() } or nil
end
function ON.UNIT_SPELLCAST_SUCCEEDED(_, _, spell)
  if not isPickPocket(spell) then return end
  if try then try.landed, try.at = true, clock() end
  local guid = try and try.guid or guidOf("target")
  if guid then P.MarkPicked(guid); tellGroup(guid) end
  P.RefreshBadges()
end
ON.LOOT_READY, ON.LOOT_OPENED = readPick, readPick
function ON.UI_ERROR_MESSAGE(_, text)
  text = clean(text)
  local guid = text and guidOf("target")
  if not guid then return end
  if text == SPELL_FAILED_TARGET_NO_POCKETS then
    local npc = kindOf(guid)
    if npc and not P.DB().noPockets[npc] then
      P.DB().noPockets[npc] = true
      C.Print((clean(UnitName("target")) or "that mob") .. " never has anything in its pockets. Kina won't point it out again.")
    end
  elseif text == ERR_ALREADY_PICKPOCKETED then P.MarkPicked(guid, true)
  else return end
  P.RefreshBadges()
end
function ON.NAME_PLATE_UNIT_ADDED(unit) units[unit] = true; P.RefreshBadges() end
function ON.NAME_PLATE_UNIT_REMOVED(unit)
  units[unit] = nil
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if plate and tags[plate] then tags[plate]:Hide() end
end
function ON.PLAYER_TARGET_CHANGED() P.RefreshBadges() end
function ON.CHAT_MSG_ADDON(prefix, guid, _, from)
  if clean(prefix) ~= PREFIX then return end
  guid, from = clean(guid), clean(from)
  if guid and kindOf(guid) and opt("group") then
    if from and C.Heard then C.Heard(from) end
    P.MarkPicked(guid, true); P.RefreshBadges()
  end
end
local ear = CreateFrame("Frame")
ear:SetScript("OnEvent", function(_, event, ...)
  if not (P.Active() and ON[event]) then return end
  local ok, err = pcall(ON[event], ...)
  if not ok then C.LogError("pockets " .. event, err) end
end)
local beat = 0
C.GuardScript(ear, "OnUpdate", "Pockets badges", function(_, dt)
  beat = beat + dt
  if beat >= 0.3 then beat = 0; if P.Active() then P.RefreshBadges() end end
end)



function P.Start()
  local rogue = UnitClass and select(2, UnitClass("player")) == "ROGUE"
  P.on = rogue and C.char.pockets ~= false
  P.quietBadges = C.Setup and C.Setup.Other and C.Setup.Other("pockets") and true or false
  ear:UnregisterAllEvents()
  if P.on then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    for event in pairs(ON) do
      if event:find("^UNIT_SPELLCAST") then ear:RegisterUnitEvent(event, "player") else ear:RegisterEvent(event) end
    end
  end
  P.RefreshBadges()
end
C.On("PLAYER_LOGIN", function() P.Start() end)



function P.TooltipLines(npc, add)
  local bag = "|T" .. P.ICON .. ":14:14:0:0:64:64:6:58:6:58|t "
  if P.DB().noPockets[npc] then add(bag .. "Never has anything", "", 0.6, 0.6, 0.6); return true end
  local k = P.Known(npc)
  if not k then return false end
  add(bag .. "Pockets: " .. C.Money(math.floor(P.PerPick(k) + 0.5)) .. " a pick",
    k.mine .. " by you" .. (k.others > 0 and (", " .. k.others .. " by other Kinas") or ""), 1, 0.82, 0.3)
  if k.coin > 0 then add("   coin", C.Money(math.floor(k.coin / k.picks + 0.5)), 0.9, 0.9, 0.9) end
  local list = {}
  for id, q in pairs(k.items) do list[#list + 1] = { id = id, q = q, gold = each(id) * q } end
  table.sort(list, function(a, b) if a.gold ~= b.gold then return a.gold > b.gold end return a.id < b.id end)
  local most = opt("tooltipMax") or 6
  for i = 1, math.min(#list, most) do
    local x, it = list[i], C.Item(list[i].id)

    local often = k.mine > 0 and (k.hits[x.id] or 0) > 0 and k.hits[x.id] / k.mine or math.min(1, x.q / k.picks)
    add("   " .. (it and it.name or "item " .. x.id), C.Pct(often), 0.9, 0.9, 0.9)
  end
  if #list > most then add("   and " .. (#list - most) .. " more", "", 0.6, 0.6, 0.6) end
  return true
end
local function onMob(tip, info)
  if tip ~= GameTooltip or not (P.Active() and opt("tooltip")) then return end
  local guid = clean(type(info) == "table" and info.guid) or guidOf("mouseover")
  local npc = guid and kindOf(guid)
  if not npc then return end
  local known = P.TooltipLines(npc, function(l, r, cr, cg, cb) tip:AddDoubleLine(l, r, cr, cg, cb, 0.85, 0.82, 0.74) end)
  local left = P.IsPicked(guid)
  if left then tip:AddLine("   Emptied: full again in " .. math.ceil(left / 60) .. " min", 0.6, 0.6, 0.6)
  elseif not known and UnitExists("mouseover") and guidOf("mouseover") == guid and not P.WhyNot("mouseover", true) then
    tip:AddLine("|T" .. P.ICON .. ":14:14:0:0:64:64:6:58:6:58|t Pockets: you haven't picked one yet", 1, 0.82, 0.3)
  end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, C.Safe("pocket tooltip", onMob))
end


local function sayStatus()
  local b = P.DB()
  local kinds = 0
  for _ in pairs(b.loot) do kinds = kinds + 1 end
  local _, today, ever = P.Takings()
  C.Print("pockets are " .. (P.Active() and "on" or "off") .. " for this character. Today: " .. today.picks .. " picks, " .. C.Money(today.copper + today.value)
    .. ". Ever: " .. ever.picks .. " picks, " .. C.Money(ever.copper + ever.value) .. ". You've picked " .. kinds .. " kinds of mob.")
  C.Print("/kina pp on, off, why (can I pick my target?), target (what's in its pockets), again (start today's count over), forget (the kinds with nothing). The rest is in Settings.")
end
local DO = {
  on = function() C.char.pockets = true; P.Start(); sayStatus() end,
  off = function() C.char.pockets = false; P.Start(); C.Print("pockets are off for this character.") end,
  why = function() C.Print((clean(UnitName("target")) or "your target") .. ": " .. (P.WhyNot("target") or "go ahead, its pockets are full") .. ".") end,
  target = function()
    local npc = kindOf(guidOf("target"))
    if not npc or not P.TooltipLines(npc, function(l, r) C.Print(l .. (r ~= "" and ("  " .. r) or "")) end) then C.Print("target a mob you or another Kina has picked before.") end
  end,
  again = function() P.StartOver(); C.Print("counting your takings from now.") end,
  forget = function() wipe(P.DB().noPockets); wipe(P.picked); P.RefreshBadges(); C.Print("Kina will ask every kind of mob again.") end,
}
function P.Command(rest) (DO[(rest or ""):lower():match("%S+") or ""] or sayStatus)() end
