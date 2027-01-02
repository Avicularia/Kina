-- Kina
















local _, C = ...
local D = C.Data
local floor, max, min = math.floor, math.max, math.min



D.skinTable = {
  { 1, 15, 2318, 1.2, 783, 0.05 },
  { 16, 25, 2319, 1.2, 4232, 0.05 },
  { 26, 35, 4234, 1.2, 4235, 0.05 },
  { 36, 45, 4304, 1.2, 8169, 0.05 },
  { 46, 63, 8170, 1.3, 8171, 0.05 },
}

D.herbTable = {
  { 1, 15, { 2447, 765 } },
  { 15, 25, { 2449, 785, 2450 } },
  { 25, 35, { 2453, 3355, 3356, 3357 } },
  { 35, 45, { 3818, 3821, 3358, 3819 } },
  { 45, 55, { 4625, 8831, 8836, 8838 } },
  { 55, 63, { 13463, 13464, 13465, 13466 } },
}
D.oreTable = {
  { 1, 20, { 2770 } }, { 20, 30, { 2771 } }, { 30, 45, { 2772, 2775 } }, { 40, 50, { 3858 } }, { 50, 63, { 10620 } },
}

D.nodesPerHour = { Herbalism = 12, Mining = 8 }

D.planProfessions = { "Skinning", "Herbalism", "Mining", "Enchanting", "Leatherworking", "Alchemy", "Tailoring", "Blacksmithing", "Engineering" }


function C.SkinSkillNeeded(level)
  if level <= 10 then return 1 elseif level <= 20 then return (level - 10) * 10 end
  return level * 5
end


function C.SkinEstimate(level, skill)
  if type(skill) == "number" and skill < C.SkinSkillNeeded(level) then return 0 end
  for _, t in ipairs(D.skinTable) do
    if level >= t[1] and level <= t[2] then
      return floor((C.MatExit(t[3]) or 0) * t[4] + (C.MatExit(t[5]) or 0) * t[6])
    end
  end
  return 0
end


local function myProfile()
  return { class = UnitClass and select(2, UnitClass("player")) or "?", level = UnitLevel and UnitLevel("player") or 1,
    profs = C.char.prof or {}, name = UnitName and UnitName("player") or "You" }
end


function C.Partner()
  local best
  local S = C.Share
  if S and S.DB and IsInGroup and IsInGroup() then
    for _, a in pairs(S.DB().authors or {}) do
      local ch = a.char
      local nm = a.name and (a.name:match("^([^%-]+)") or a.name)
      if ch and nm and C.InGroupName(a.name) and (not best or ch.t > best.t) then
        best = { class = ch.class, level = ch.level or 1, profs = ch.profs or {}, name = nm, t = ch.t, live = true }
      end
    end
  end
  if best then return best end
  local st = C.settings
  if st.partnerClass and st.partnerClass ~= "NONE" then
    return { class = st.partnerClass, level = st.partnerLevel or myProfile().level, profs = C.ParseProfs(st.partnerProfs or ""),
      name = "Partner", live = false }
  end
end


local function niceClass(c) return c and c ~= "?" and (c:sub(1, 1) .. c:sub(2):lower()) or "?" end

local TRADE = { Alchemy = 1, Blacksmithing = 1, Enchanting = 1, Engineering = 1, Herbalism = 1, Leatherworking = 1,
  Mining = 1, Skinning = 1, Tailoring = 1, Cooking = 1, ["First Aid"] = 1, Fishing = 1 }
local function profList(profs)
  local ps = {}
  for n, sk in pairs(profs or {}) do if TRADE[n] then ps[#ps + 1] = n .. " " .. sk end end
  table.sort(ps)
  return ps
end

function C.YouProfile()
  local me = myProfile()
  me.className = (UnitClass and UnitClass("player")) or niceClass(me.class)
  return me
end
function C.TradeSkill(n) return TRADE[n] ~= nil end

function C.YouLines()
  local me = myProfile()
  local ps = profList(me.profs)
  local l1 = string.format("|cffffc54a%s|r %s %s   |cff9d9d9dprofessions:|r %s", me.name, niceClass(me.class), tostring(me.level or "?"),
    #ps > 0 and table.concat(ps, ", ") or "|cffff8040none read yet (open your skills window once)|r")
  if C.char.lockpicking then
    l1 = l1 .. string.format("   |cff9d9d9dlockpicking:|r %d/%d", C.char.lockpicking, C.char.lockpickingMax or C.char.lockpicking)
  elseif me.class == "ROGUE" then
    l1 = l1 .. "   |cff9d9d9dlockpicking:|r |cffff8040not read yet|r"
  end
  if C.PUBLIC then


    local m = C.Rep and C.Rep.Mine and C.Rep.Mine()
    local l2 = m and string.format("|cff9d9d9dKina level:|r %s", m.ok and C.Rep.Roman(m.level) or "|cffff8040log damaged|r") or ""
    l2 = l2 .. "   |cff9d9d9ddata sharing:|r " .. ((C.ShareData and C.ShareData()) and "|cff7CFC00on|r" or "|cffff8040off (Kina level paused)|r")
    return l1, l2
  end
  local de = C.DisenchanterText and C.DisenchanterText()
  local l2 = "|cff9d9d9ddisenchanter:|r " .. (de or "|cffff8040none (disenchant deals hidden)|r")
  local pa = C.Partner()
  if pa then
    local pps = profList(pa.profs)
    l2 = l2 .. string.format("   |cff9d9d9dpartner:|r %s %s %s%s %s", pa.name or "Partner", niceClass(pa.class), tostring(pa.level or "?"),
      #pps > 0 and (", " .. table.concat(pps, ", ")) or "", pa.live and "|cff7CFC00(synced)|r" or "|cff9d9d9d(typed below)|r")
  else
    l2 = l2 .. "   |cff9d9d9dpartner:|r none"
  end
  return l1, l2
end


function C.ParseProfs(text)
  local out = {}
  for name, sk in tostring(text or ""):gmatch("([%a][%a ]-)%s*(%d+)") do
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    name = name:sub(1, 1):upper() .. name:sub(2):lower()
    out[name] = tonumber(sk)
  end
  return out
end



local CLASS = {
  HUNTER = { kph = 70, ekph = 22, elite = 0 },
  WARLOCK = { kph = 60, ekph = 15, elite = -1 },
  MAGE = { kph = 65, ekph = 10, elite = -3 },
  ROGUE = { kph = 60, ekph = 12, elite = -2 },
  DRUID = { kph = 50, ekph = 10, elite = -2 },
  PALADIN = { kph = 45, ekph = 12, elite = -1 },
  WARRIOR = { kph = 50, ekph = 10, elite = -2 },
  PRIEST = { kph = 45, ekph = 8, elite = -3 },
  SHAMAN = { kph = 55, ekph = 12, elite = -1 },
}


function C.FarmProfile(mode)

  mode = mode or ((C.GroupSize and C.GroupSize() > 1 and C.Partner()) and "duo") or C.settings.farmMode or "solo"
  local me, mate = myProfile(), C.Partner()
  local duo = mode == "duo" and mate ~= nil
  local cm = CLASS[me.class] or { kph = 55, ekph = 10, elite = -2 }
  local base = C.settings.killsPerHour or 60
  local scale = (base ~= 60) and base / 60 or 1
  local function skill(p) return (me.profs[p]) or (duo and mate.profs[p]) or nil end
  local pf = {
    me = me, partner = mate, duo = duo, split = duo and 2 or 1,
    skinner = skill("Skinning") or (C.settings.assumeSkinning and true) or nil,
    herbalist = skill("Herbalism"), miner = skill("Mining"),
    deSkill = max(me.profs.Enchanting or 0, duo and mate.profs.Enchanting or 0, C.settings.deFriend or 0),
    bagSlots = C.settings.bagSlots or 70, tripMin = C.settings.tripMinutes or 8,
  }
  if pf.deSkill == 0 then pf.deSkill = nil end
  local lvl = duo and max(me.level, mate.level) or me.level

  pf.eliteMax = duo and (lvl + 2) or (cm.elite >= 0 and lvl + cm.elite or nil)
  pf.kph = function(elite)
    local k = (elite and cm.ekph or cm.kph) * scale
    if duo then k = k * 1.7 end
    return k
  end
  return pf
end


local baseSkill = C.DisenchantSkill



function C.Disenchanters()
  local best = {}
  local function add(name, skill)
    if skill and (not best[name] or skill > best[name]) then best[name] = skill end
  end
  for _, ch in pairs(C.db.chars or {}) do add("you", ch.prof and ch.prof.Enchanting) end
  add("friend", C.settings.deFriend)
  local mate = C.Partner()
  if mate and mate.profs then add(mate.name or "partner", mate.profs.Enchanting) end
  local S = C.Share
  if S and S.DB and C.settings.shareEnchanters ~= false then
    local now = C.Now()
    for _, a in pairs(S.DB().authors or {}) do
      local ch = a.char
      local sk = ch and ch.profs and ch.profs.Enchanting
      if sk and now - (ch.t or a.seen or 0) < 3 * 86400 then
        add(a.name and ((Ambiguate and Ambiguate(a.name, "short")) or a.name:match("^[^%-]+")) or "friend", sk)
      end
    end
  end
  local list = {}
  for name, skill in pairs(best) do list[#list + 1] = { name = name, skill = skill } end
  table.sort(list, function(a, b) return a.skill > b.skill end)
  return list
end
function C.DisenchantSkill()


  if C.deSelfOnly then return C.char and C.char.prof and tonumber(C.char.prof.Enchanting) or nil end
  local s = baseSkill and baseSkill() or nil
  for _, e in ipairs(C.Disenchanters()) do s = max(s or 0, e.skill) end
  return s
end

function C.DisenchanterText()
  local e = C.Disenchanters()[1]
  if not e then return nil end
  return string.format("%s (Enchanting %d)", e.name == "you" and "you" or e.name, e.skill)
end
